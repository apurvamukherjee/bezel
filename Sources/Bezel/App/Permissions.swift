import AppKit
import ApplicationServices

enum Permissions {
    /// macOS posts this when any app's Accessibility grant changes, a moment before the grant itself is written.
    static let changed = Notification.Name("com.apple.accessibility.api")
    static let settleTime: TimeInterval = 0.5

    /// From macOS 27.3, apps that aren't assistive get this access under
    /// "System & App Protection Override", and asking may show no prompt at all.
    static var usesProtectionOverride: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0))
    }

    static var explanation: String {
        usesProtectionOverride
            ? "In Privacy & Security, open System & App Protection Override, click +, and add Bezel. "
                + "It's needed to press keys for you, hold the pointer still and snap windows."
            : "Needed to press keys for you, hold the pointer still and snap windows. Volume and brightness work without it."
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

    /// Says why nothing happened, when a slide or a corner needed keys macOS won't let Bezel press.
    static func explain() {
        guard !AXIsProcessTrusted() else { return }
        DispatchQueue.main.async { HUD.message("Allow Accessibility in Bezel's menu", symbol: "hand.raised.fill") }
    }
}
