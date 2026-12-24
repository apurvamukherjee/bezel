import BezelCore
import CoreGraphics
import Foundation

/// Presses keys for the person, as the keyboard would.
enum Keyboard {
    // shortcut: Spotlight is posted as ⌘Space; someone who moved Spotlight's shortcut gets ⌘Space instead.
    /// Keys go out in order on one queue, so a touch thread never waits on them.
    private static let queue = DispatchQueue(label: "bezel.shortcuts", qos: .userInteractive)

    static func press(_ combo: KeyCombo) {
        post(CGKeyCode(combo.key), down: true, flags: combo.flags)
        post(CGKeyCode(combo.key), down: false, flags: combo.flags)
    }

    /// One key going down or up, for keys held across several presses, such as ⌘ for ⌘Tab.
    static func post(_ key: CGKeyCode, down: Bool, flags: CGEventFlags) {
        queue.async {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }
}

private extension KeyCombo {
    var flags: CGEventFlags {
        var flags: CGEventFlags = []
        if modifiers.contains(.control) { flags.insert(.maskControl) }
        if modifiers.contains(.option) { flags.insert(.maskAlternate) }
        if modifiers.contains(.shift) { flags.insert(.maskShift) }
        if modifiers.contains(.command) { flags.insert(.maskCommand) }
        if modifiers.contains(.function) { flags.insert(.maskSecondaryFn) }
        return flags
    }
}
