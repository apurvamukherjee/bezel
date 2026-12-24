import AppKit
import ApplicationServices
import BezelCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menu = StatusMenu(mark: MenuBarMark.image())
    private var observers: [NSObjectProtocol] = []
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Before anyone listens for changed preferences: carrying old ones forward changes them.
        _ = PlanStore.shared
        NSApp.mainMenu = MainMenu.make()
        observers.append(NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                PlanStore.shared.reload()
                self?.menu.refreshMark()
            }
        })
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: Permissions.changed, object: nil, queue: .main
        ) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + Permissions.settleTime) {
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
        Pause.apply()
        menu.refreshMark()
        if !UserDefaults.standard.bool(forKey: "onboarded") {
            UserDefaults.standard.set(true, forKey: "onboarded")
            // Everything is new to a new person; the news is for those who had an older version.
            UserDefaults.standard.set(FirstRun.news, forKey: FirstRun.newsKey)
            SettingsWindow.show()
        }
        // No cold prompt at launch: the welcome card and the menu explain the grant first.
        // A monitor plugged in, unplugged or rearranged: its DDC port and gamma may have changed.
        CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
            if flags.contains(.beginConfigurationFlag) { return }
            Displays.invalidate()
        }, nil)
        Displays.warm()
        AppWatcher.start()
        TouchEngine.shared.start()
        if !TouchEngine.shared.isAvailable { Log.app.error("MultitouchSupport is unavailable on this macOS") }
        #if REPLAY
        Replay.runFromArguments()
        #endif
    }

    #if REPLAY
    func openMenu() { menu.open() }
    #endif

    /// Opening the app again, from Finder or Spotlight, is asking to see it: the menu-bar mark may be hidden behind a notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        SettingsWindow.show()
        return false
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
}

/// Never seen, as Bezel has no Dock icon, but it is what makes ⌘C, ⌘V and ⌘W work in the settings window.
@MainActor
private enum MainMenu {
    static func make() -> NSMenu {
        let main = NSMenu()
        add(to: main, "Bezel", [("Quit Bezel", #selector(NSApplication.terminate(_:)), "q")])
        add(to: main, "Edit", [
            ("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"),
            ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        add(to: main, "Window", [("Close", #selector(NSWindow.performClose(_:)), "w")])
        return main
    }

    private static func add(to main: NSMenu, _ title: String, _ items: [(String, Selector, String)]) {
        let menu = NSMenu(title: title)
        for (name, action, key) in items { menu.addItem(withTitle: name, action: action, keyEquivalent: key) }
        let item = NSMenuItem()
        item.submenu = menu
        main.addItem(item)
    }
}
