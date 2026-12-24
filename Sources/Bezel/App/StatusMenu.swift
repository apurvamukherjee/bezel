import AppKit
import ApplicationServices
import BezelCore

/// The mark in the menu bar and its menu. Built when it opens, so nothing keeps it up to date in between.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(mark: NSImage) {
        super.init()
        item.button?.image = mark
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    /// Dimmed while the edges are off or paused, as the system dims a disabled extra.
    func refreshMark() {
        let off = !PlanStore.shared.settings.enabled || Pause.end != nil
        if item.button?.appearsDisabled != off { item.button?.appearsDisabled = off }
    }

    #if REPLAY
    func open() { item.button?.performClick(nil) }
    #endif

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = PlanStore.shared.settings
        menu.addItem(Self.map())
        addPermissionAndTrackpad(to: menu)
        menu.addItem(.separator())
        menu.addItem(ActionItem("Edges and Corners", on: settings.enabled) { [weak self] in
            Pause.cancel()
            UserDefaults.standard.set(!settings.enabled, forKey: Settings.Key.enabled.rawValue)
            self?.refreshMark()
        })
        if settings.enabled { addPause(to: menu) }
        addFrontApp(to: menu)
        menu.addItem(ActionItem("Keep This Mac Awake", on: KeepAwake.isOn) { KeepAwake.toggle() })
        menu.addItem(.separator())
        menu.addItem(ActionItem("Settings…", key: ",") { SettingsWindow.show() })
        menu.addItem(NSMenuItem(title: "Quit Bezel", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    /// The trackpad as it stands in the app in front: the quickest answer to "what does this edge do here?"
    private static func map() -> NSMenuItem {
        let item = NSMenuItem()
        item.view = TrackpadMapView(plan: PlanStore.shared.snapshot.plan)
        return item
    }

    /// A line to read, not to click.
    private func note(_ text: String) -> NSMenuItem { NSMenuItem(title: text, action: nil, keyEquivalent: "") }

    private func addPermissionAndTrackpad(to menu: NSMenu) {
        if TouchEngine.shared.deviceCount == 0 { menu.addItem(note("No trackpad found")) }
        if !AXIsProcessTrusted() {
            menu.addItem(ActionItem("Allow Accessibility…") { Permissions.requestAccessibility(openSettings: true) })
        }
    }

    private func addPause(to menu: NSMenu) {
        if let end = Pause.end {
            let time = end.formatted(date: .omitted, time: .shortened)
            menu.addItem(note(Calendar.current.isDateInToday(end) ? "Paused until \(time)" : "Paused until tomorrow, \(time)"))
            menu.addItem(ActionItem("Resume Now") { [weak self] in
                Pause.cancel()
                self?.refreshMark()
            })
            return
        }
        let pause = NSMenuItem(title: "Pause", action: nil, keyEquivalent: "")
        let choices = NSMenu()
        func add(_ title: String, _ end: @escaping () -> Date?) {
            choices.addItem(ActionItem(title) { [weak self] in
                if let end = end() { Pause.start(until: end) }
                self?.refreshMark()
            })
        }
        add("For 15 Minutes") { Date(timeIntervalSinceNow: 15 * 60) }
        add("For 1 Hour") { Date(timeIntervalSinceNow: 3600) }
        add("Until Tomorrow Morning") { Pause.tomorrowMorning }
        pause.submenu = choices
        menu.addItem(pause)
    }

    /// Resting in the app in front, without a trip to Settings.
    private func addFrontApp(to menu: NSMenu) {
        guard let app = NSWorkspace.shared.frontmostApplication, app != .current,
              let id = app.bundleIdentifier, let name = app.localizedName else { return }
        let rests = PlanStore.shared.settings.apps[id]?.rests == true
        menu.addItem(ActionItem("Off in \(name)", on: rests) { AppRules.setRests(!rests, in: id) })
    }
}

/// A menu item that runs a closure.
private final class ActionItem: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ title: String, key: String = "", on: Bool = false, run: @escaping @MainActor () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
        state = on ? .on : .off
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("built in code only") }

    @MainActor @objc private func fire() { run() }
}
