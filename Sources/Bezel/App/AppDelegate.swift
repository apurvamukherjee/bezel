import AppKit
import ApplicationServices

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var observers: [NSObjectProtocol] = []
    private var signalSources: [DispatchSourceSignal] = []
    /// When a timed pause ends; the one work item it holds is the only timer bezel ever sets.
    private var pausedUntil: Date?
    private var resume: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = SettingsStore.shared
        makeStatusItem()
        observers.append(NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                SettingsStore.shared.reload()
                // Dimmed while the edges are off, as the system dims a disabled extra.
                self?.statusItem?.button?.appearsDisabled = !SettingsStore.shared.snapshot.settings.enabled
            }
        })
        // macOS posts this when any app's Accessibility grant changes; the
        // database is written a moment later.
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                MainActor.assumeIsolated {
                    let trusted = AXIsProcessTrusted()
                    Log.app.info("accessibility now \(trusted)")
                    if !trusted {
                        EventGuard.clicks.invalidate()
                        EventGuard.scrolls.invalidate()
                        EventGuard.pointer.invalidate()
                    }
                }
            }
        })
        handleQuitSignals()
        if !UserDefaults.standard.bool(forKey: "onboarded") {
            UserDefaults.standard.set(true, forKey: "onboarded")
            SettingsWindow.show()
        }
        // No cold prompt at launch: the welcome card and the menu explain the grant first.
        // A monitor plugged in, unplugged or rearranged: its DDC port and gamma may have changed.
        CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
            if flags.contains(.beginConfigurationFlag) { return }
            Displays.invalidate()
        }, nil)
        Displays.warm()
        FrontApp.start()
        TouchEngine.shared.start()
        if !TouchEngine.shared.isAvailable { Log.app.error("MultitouchSupport is unavailable on this macOS") }
    }

    func applicationWillTerminate(_ notification: Notification) {
        TouchEngine.shared.stop()
        // Undo any dimming past zero.
        CGDisplayRestoreColorSyncSettings()
    }

    /// `kill` and Ctrl-C skip applicationWillTerminate; the pointer and gamma must still be given back.
    private func handleQuitSignals() {
        for number in [SIGTERM, SIGINT] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signalSources.append(source)
        }
    }

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = MenuBarMark.image()
        item.button?.appearsDisabled = !SettingsStore.shared.snapshot.settings.enabled
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    /// The menu is built when it opens, so nothing keeps it up to date in between.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = SettingsStore.shared.snapshot.settings
        let toggle = NSMenuItem(title: "Edges and corners on", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.state = settings.enabled ? .on : .off
        toggle.target = self
        menu.addItem(toggle)
        if let pausedUntil, !settings.enabled {
            let time = pausedUntil.formatted(date: .omitted, time: .shortened)
            menu.addItem(NSMenuItem(title: "Paused until \(time)", action: nil, keyEquivalent: ""))
        } else if settings.enabled {
            let pause = NSMenuItem(title: "Pause for 1 Hour", action: #selector(pauseForAnHour), keyEquivalent: "")
            pause.target = self
            menu.addItem(pause)
        }
        if !AXIsProcessTrusted() {
            let grant = NSMenuItem(title: "Allow Accessibility…", action: #selector(grantAccessibility), keyEquivalent: "")
            grant.target = self
            menu.addItem(grant)
        }
        if TouchEngine.shared.deviceCount == 0 {
            menu.addItem(NSMenuItem(title: "No trackpad found", action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Bezel", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func toggleEnabled() {
        let key = Settings.Key.enabled.rawValue
        endPause()
        UserDefaults.standard.set(!UserDefaults.standard.bool(forKey: key), forKey: key)
    }

    @objc private func pauseForAnHour() {
        endPause()
        UserDefaults.standard.set(false, forKey: Settings.Key.enabled.rawValue)
        pausedUntil = Date(timeIntervalSinceNow: 3600)
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.pausedUntil = nil
                UserDefaults.standard.set(true, forKey: Settings.Key.enabled.rawValue)
            }
        }
        resume = work
        // Wall-clock, so the pause ends on time across sleep.
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + 3600, execute: work)
    }

    private func endPause() {
        resume?.cancel()
        resume = nil
        pausedUntil = nil
    }

    @objc private func grantAccessibility() { Permissions.requestAccessibility(openSettings: true) }

    @objc private func openSettings() { SettingsWindow.show() }
}

enum Permissions {
    /// From macOS 27.3, apps that aren't assistive get this access under
    /// "System & App Protection Override", and asking may show no prompt at all.
    static var usesProtectionOverride: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0))
    }

    static var explanation: String {
        usesProtectionOverride
            ? "In Privacy & Security, open System & App Protection Override, click +, and add Bezel. "
                + "It's needed to post the volume and brightness keys, hold the pointer still and snap windows."
            : "Needed to change levels, hold the pointer still and run corner actions."
    }

    /// Asks macOS to prompt; from the Allow button, also opens the pane the grant lives in.
    static func requestAccessibility(openSettings: Bool = false) {
        // The value of kAXTrustedCheckOptionPrompt, which Swift 6 won't read as a global.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        // macOS prompts only once per app, so the button also opens the pane.
        guard openSettings else { return }
        // The override pane has no documented anchor yet, so 27.3 lands on Privacy & Security itself.
        let anchor = usesProtectionOverride ? "" : "?Privacy_Accessibility"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security" + anchor) {
            NSWorkspace.shared.open(url)
        }
    }
}
