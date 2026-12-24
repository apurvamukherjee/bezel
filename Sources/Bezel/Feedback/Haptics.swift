import BezelCore
import Foundation

/// A device's haptic engine, driven directly. AppKit's haptic manager has no
/// strength setting and stays quiet when Bezel isn't the active app.
final class Actuator: @unchecked Sendable {
    // Only touched from its device's touch thread, after init.
    private let actuator: CFTypeRef
    private let actuate: @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32
    private let open: @convention(c) (CFTypeRef) -> Int32
    private let close: (@convention(c) (CFTypeRef) -> Int32)?

    init?(deviceID: UInt64) {
        guard let mt = Multitouch.shared, let create = mt.actuatorCreate, let open = mt.actuatorOpen,
              let actuate = mt.actuate, let actuator = create(deviceID)?.takeRetainedValue(),
              open(actuator) == 0 else { return nil }
        self.actuator = actuator
        self.actuate = actuate
        self.open = open
        close = mt.actuatorClose
    }

    deinit { _ = close?(actuator) }

    // shortcut: ids from MatMercer/mactic's map, not yet felt by hand; tune on the built-in and a Magic Trackpad.
    /// One detent. The trailing arguments shape the waveform; zeros give the stock one.
    func tick(_ strength: HapticStrength) {
        guard let id = Self.waveforms[strength] else { return }
        if actuate(actuator, id, 0, 0, 0) == 0 { return }
        // The engine can drop its connection across sleep or a Bluetooth reconnect.
        _ = close?(actuator)
        if open(actuator) == 0 { _ = actuate(actuator, id, 0, 0, 0) }
    }

    /// The tap family: 4 light, 5 medium, 6 strong. 3 is a buzz, which reads as an alert.
    private static let waveforms: [HapticStrength: Int32] = [.light: 4, .medium: 5, .strong: 6]
}
