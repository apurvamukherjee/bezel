import AppKit

/// The keys on the keyboard's top row, posted as the keyboard posts them. macOS
/// then changes the level, plays its own HUD and moves in its own steps, so a
/// slide behaves exactly like holding the key, on every output device.
enum SystemKey: Int32, Sendable {
    case volumeUp = 0
    case volumeDown = 1
    case brightnessUp = 2
    case brightnessDown = 3
    case mute = 7
    case play = 16
    case next = 17
    case previous = 18
    case backlightUp = 21
    case backlightDown = 22

    /// Keys go out in order on one queue; posting never blocks the touch thread.
    private static let queue = DispatchQueue(label: "bezel.keys", qos: .userInteractive)

    /// `fine` adds ⇧⌥, which macOS reads as a quarter step for volume and brightness.
    func post(fine: Bool = false) {
        let code = rawValue
        Self.queue.async {
            let flags: NSEvent.ModifierFlags = fine ? [.shift, .option] : []
            for down in [true, false] {
                let event = NSEvent.otherEvent(
                    with: .systemDefined,
                    location: .zero,
                    modifierFlags: NSEvent.ModifierFlags(rawValue: (down ? 0xA00 : 0xB00) | flags.rawValue),
                    timestamp: 0,
                    windowNumber: 0,
                    context: nil,
                    subtype: 8,
                    data1: Int((code << 16) | ((down ? 0xA : 0xB) << 8)),
                    data2: -1
                )
                event?.cgEvent?.post(tap: .cghidEventTap)
            }
        }
    }
}
