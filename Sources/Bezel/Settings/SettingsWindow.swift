import AppKit
import SwiftUI

/// The settings window. Built when opened and released when closed, so it
/// holds no memory while Bezel runs in the background.
@MainActor
enum SettingsWindow {
    static let size = CGSize(width: 800, height: 680)

    private static var window: NSWindow?
    private static var closeObserver: NSObjectProtocol?

    static func show(_ pane: SettingsPane? = nil) {
        if let pane { UserDefaults.standard.set(pane.rawValue, forKey: "settingsPane") }
        if window == nil {
            let content = NSHostingController(rootView: SettingsView())
            content.sizingOptions = []
            let window = NSWindow(contentViewController: content)
            window.title = "Bezel"
            // The sidebar's gradient and the pane's ground run up under a clear titlebar; settings windows don't minimise.
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            // They sit on the graphite sidebar, which is dark in Light too.
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window.standardWindowButton(button)?.appearance = NSAppearance(named: .darkAqua)
            }
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.setContentSize(size)
            window.center()
            closeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main
            ) { _ in
                MainActor.assumeIsolated { close() }
            }
            LiveTrackpad.shared.open()
            NSApp.mainMenu = MainMenu.make()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private static func close() {
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        closeObserver = nil
        LiveTrackpad.shared.close()
        AppRules.forgetApps()
        NSApp.mainMenu = nil
        // Drop the window after it finishes closing, not inside its own notification.
        DispatchQueue.main.async { MainActor.assumeIsolated { window = nil } }
    }
}

/// Never seen, as Bezel has no Dock icon, but it is what makes ⌘C, ⌘V and ⌘W work in the settings window.
/// Only there while that window is: macOS adds its own items to an Edit menu, and loads hundreds of libraries to do it.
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
