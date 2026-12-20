import AppKit

/// The settings window. Created when opened and released when closed, so it
/// holds no memory while Bezel runs in the background.
@MainActor
enum SettingsWindow {
    private static var window: NSWindow?

    static func show() {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
