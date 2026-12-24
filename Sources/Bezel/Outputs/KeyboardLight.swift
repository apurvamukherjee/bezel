import BezelCore
import Foundation

/// The keyboard's light, through the private client Control Centre uses. Nil on a Mac
/// without one, or on a macOS that has changed the client: slides then press the keys.
final class KeyboardLight: @unchecked Sendable {
    static let shared = KeyboardLight()

    private typealias Read = @convention(c) (NSObject, Selector, UInt64) -> Float
    private typealias Write = @convention(c) (NSObject, Selector, Float, UInt64) -> Bool

    private static let readSelector = NSSelectorFromString("brightnessForKeyboard:")
    private static let writeSelector = NSSelectorFromString("setBrightness:forKeyboard:")

    // Immutable after init, and the client itself only sends messages to a system service.
    private let client: NSObject
    private let keyboard: UInt64
    private let read: Read
    private let write: Write
    private var send: LatestWins<Double>?

    private init?() {
        let ids = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY) != nil,
              let type = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = type.init()
        guard client.responds(to: ids), client.responds(to: Self.readSelector), client.responds(to: Self.writeSelector),
              let found = client.perform(ids)?.takeRetainedValue() as? [NSNumber], let first = found.first else { return nil }
        self.client = client
        keyboard = first.uint64Value
        read = unsafeBitCast(client.method(for: Self.readSelector), to: Read.self)
        write = unsafeBitCast(client.method(for: Self.writeSelector), to: Write.self)
        send = LatestWins(label: "bezel.keyboardLight") { [unowned self] level in
            _ = write(self.client, Self.writeSelector, Float(level), keyboard)
        }
    }

    var level: Double { Double(read(client, Self.readSelector, keyboard)) }

    func set(_ level: Double) { send?(level) }
}
