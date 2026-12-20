import Foundation

/// A device's haptic engine, driven directly. AppKit's haptic manager has no
/// strength setting and stays quiet when Bezel isn't the active app.
final class Actuator: @unchecked Sendable {
    // Only touched from its device's touch thread, after init.
    private let actuator: CFTypeRef
    private let actuate: @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32
    private let close: (@convention(c) (CFTypeRef) -> Int32)?

    init?(deviceID: UInt64) {
        guard let mt = Multitouch.shared, let create = mt.actuatorCreate, let open = mt.actuatorOpen,
              let actuate = mt.actuate, let actuator = create(deviceID)?.takeRetainedValue(),
              open(actuator) == 0 else { return nil }
        self.actuator = actuator
        self.actuate = actuate
        close = mt.actuatorClose
    }

    deinit { _ = close?(actuator) }

    /// One detent. The ids are waveforms the trackpad knows, from a light tap to a firm click.
    // shortcut: ids taken from other open projects and not yet felt by hand; tune on the built-in and a Magic Trackpad.
    func tick(_ strength: HapticStrength) {
        guard let id = Self.waveforms[strength] else { return }
        _ = actuate(actuator, id, 0, 0, 2)
    }

    private static let waveforms: [HapticStrength: Int32] = [.light: 3, .medium: 4, .strong: 6]
}
