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
        // Drop the window after it finishes closing, not inside its own notification.
        DispatchQueue.main.async { MainActor.assumeIsolated { window = nil } }
    }
}
