/// A keyboard shortcut: a key by its position on the keyboard, and what is held with it.
/// Stored as text, such as `cmd+shift+6`, so the preferences file stays readable.
public struct KeyCombo: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: UInt8
        public init(rawValue: UInt8) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1)
        public static let option = Modifiers(rawValue: 2)
        public static let shift = Modifiers(rawValue: 4)
        public static let command = Modifiers(rawValue: 8)
        public static let function = Modifiers(rawValue: 16)

        /// In the order macOS writes them.
        fileprivate static let named: [(modifier: Modifiers, name: String, symbol: String)] = [
            (.function, "fn", "fn "), (.control, "ctrl", "⌃"), (.option, "opt", "⌥"),
            (.shift, "shift", "⇧"), (.command, "cmd", "⌘"),
        ]

        public var symbols: String { Self.named.filter { contains($0.modifier) }.map(\.symbol).joined() }
    }

    public var key: UInt16
    public var modifiers: Modifiers

    public init(_ key: UInt16, _ modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }

    /// The name of a key that types nothing, the same on every layout; nil for a letter, digit or sign.
    public var specialKeyName: String? { Self.special[key] }

    /// A key on its own would take a letter away from typing; those need a modifier. Arrows, F-keys and the like don't.
    public var isUsable: Bool { specialKeyName != nil || !modifiers.subtracting(.shift).isEmpty }

    private static let special: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 71: "⌧", 76: "⌤", 117: "⌦",
        123: "←", 124: "→", 125: "↓", 126: "↑", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10",
        103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]
}

extension KeyCombo: RawRepresentable {
    public var rawValue: String {
        (Modifiers.named.filter { modifiers.contains($0.modifier) }.map(\.name) + ["\(key)"]).joined(separator: "+")
    }

    public init?(rawValue: String) {
        var parts = rawValue.split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        // Key codes are seven bits on every Mac keyboard.
        guard let last = parts.popLast(), let key = UInt16(last), key < 128 else { return nil }
        var modifiers: Modifiers = []
        for part in parts {
            guard let named = Modifiers.named.first(where: { $0.name == part }) else { return nil }
            modifiers.insert(named.modifier)
        }
        self.init(key, modifiers)
    }
}
