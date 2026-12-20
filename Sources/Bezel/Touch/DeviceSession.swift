import AppKit
import BezelCore
import CoreGraphics

/// One trackpad, driven from its own touch thread.
///
/// Every frame lands in `handle`. The common case, a finger nowhere near an
/// edge, costs a loop over a few touches and one switch: no allocation, no
/// locks, no logging, no main-thread hop.
final class DeviceSession: @unchecked Sendable {
    // Everything below is touched only on this device's touch thread, after init.
    let device: MTDevice
    let surface: Vec2
    private let actuator: Actuator?
    private var settings: Settings
    private var generation: Int
    private var recognizer: EdgeRecognizer
    private var touching = false

    private var control: Control?
    /// Set when the slide drives a display directly instead of posting keys.
    private var display: Display?
    private var mapper: StepMapper?
    private var level: Double?
    private var fine = false
    private var swiped = false

    /// Travel at which a bottom-edge swipe changes track.
    private static let swipeDistance = 8.0
    /// Share of an edge's length that covers the full range.
    private static let fullScale = 0.55
    private static let palmWindow: CFTimeInterval = 0.4

    init(device: MTDevice, surface: Vec2, deviceID: UInt64) {
        self.device = device
        self.surface = surface
        actuator = Actuator(deviceID: deviceID)
        (settings, generation) = SettingsStore.shared.snapshot
        recognizer = EdgeRecognizer(layout: settings.layout(surface: surface))
    }

    func handle(touches: UnsafeMutableRawPointer?, count: Int32, time: Double) {
        var down = 0
        var first: MTTouch?
        if let touches {
            for index in 0 ..< Int(count) {
                let touch = touches.load(fromByteOffset: index * MemoryLayout<MTTouch>.stride, as: MTTouch.self)
                guard touch.isDown else { continue }
                down += 1
                if first == nil { first = touch }
            }
        }
        if down > 0, !touching { refreshSettings() }
        touching = down > 0
        guard settings.enabled || recognizer.isSliding else { return }

        let position = first.map { Vec2(Double($0.x) * surface.x, Double($0.y) * surface.y) } ?? Vec2(0, 0)
        guard let event = recognizer.frame(
            time: time, touching: down, id: first?.identifier ?? 0, position: position, allowed: { allowed() }
        ) else { return }
        handle(event)
    }

    private func refreshSettings() {
        let snapshot = SettingsStore.shared.snapshot
        guard snapshot.generation != generation else { return }
        (settings, generation) = snapshot
        recognizer.layout = settings.layout(surface: surface)
    }

    /// Asked once, when a lone finger lands in a band.
    private func allowed() -> Bool {
        if CGEventSource.buttonState(.combinedSessionState, button: .left) { return false }
        if settings.palmRejection,
           CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < Self.palmWindow {
            return false
        }
        let flags = CGEventSource.flagsState(.combinedSessionState)
        return switch settings.requiredModifier {
        case .none: true
        case .fn: flags.contains(.maskSecondaryFn)
        case .option: flags.contains(.maskAlternate)
        }
    }

    private func handle(_ event: GestureEvent) {
        switch event {
        case .armed(let tappable):
            if settings.pointerHold { PointerHold.mark() }
            if tappable, ClickGuard.tapToClick { ClickGuard.shared.hold() }
        case .rejected:
            ClickGuard.shared.release()
        case .slideBegan(let edge):
            ClickGuard.shared.release()
            begin(edge)
        case .slideMoved(_, let travel):
            move(travel)
        case .slideEnded:
            PointerHold.release()
            control = nil
            display = nil
            mapper = nil
        case .tap(_, let at):
            actuator?.tick(.light)
            (at < 1 / 3 ? SystemKey.previous : at < 2 / 3 ? .play : .next).post()
        case .doubleTap(let corner):
            ClickGuard.shared.hold()
            actuator?.tick(.strong)
            let action = settings.corners[corner] ?? .off
            let shortcut = settings.cornerShortcuts[corner]
            DispatchQueue.main.async { action.perform(shortcut: shortcut) }
        }
    }

    private func begin(_ edge: Edge) {
        let control = settings.control(for: edge)
        self.control = control
        let flags = CGEventSource.flagsState(.combinedSessionState)
        fine = settings.preciseSliding || flags.isSuperset(of: [.maskShift, .maskAlternate])
        mapper = StepMapper(
            edgeLength: edge.isVertical ? surface.y : surface.x,
            fraction: Self.fullScale,
            count: fine ? 64 : 16,
            sensitivity: settings.sensitivity
        )
        display = nil
        level = switch control {
        case .volume: Levels.volume()
        case .brightness: brightnessLevel()
        case .backlight, .media: nil
        }
        swiped = false
        if settings.pointerHold { PointerHold.hold() }
    }

    private func move(_ travel: Double) {
        guard let control else { return }
        if control == .media {
            guard !swiped, abs(travel) >= Self.swipeDistance else { return }
            swiped = true
            actuator?.tick(.strong)
            ((travel > 0) != settings.reverseSwipe ? SystemKey.next : .previous).post()
            return
        }
        guard let steps = mapper?.steps(for: travel), steps != 0 else { return }
        let up = steps > 0
        let size = fine ? 1.0 / 64 : 1.0 / 16
        let lowest = display.map { if case .gamma = $0.route { 0 } else { Display.floor } } ?? 0
        for _ in 0 ..< abs(steps) {
            if let current = level {
                let next = min(max(current + (up ? size : -size), lowest), 1)
                guard abs(next - current) > 1e-9 else { continue }
                level = next
            }
            if let display, let level {
                display.level = level
                display.set(level)
            } else {
                key(for: control, up: up).post(fine: fine)
            }
            actuator?.tick(settings.haptics)
        }
        if let display, let level { showHUD(display, level) }
    }

    /// The level of the screen under the pointer, and the display to drive if it isn't the built-in one.
    private func brightnessLevel() -> Double? {
        guard let point = CGEvent(source: nil)?.location else { return Levels.brightness() }
        switch Displays.target(at: point) {
        case .keys:
            return Levels.brightness()
        case .display(let target):
            display = target
            return target.level
        }
    }

    private func showHUD(_ display: Display, _ level: Double) {
        let id = display.id
        let dimmed = level < 0
        DispatchQueue.main.async {
            let screen = NSScreen.screens.first {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
            }
            // Past zero the bar shows how much light the dimming leaves.
            LevelHUD.shared.show(dimmed ? 1 - level / Display.floor : level,
                                 symbol: dimmed ? "moon.fill" : "sun.max.fill",
                                 on: screen,
                                 text: dimmed ? "Dim" : nil)
        }
    }

    private func key(for control: Control, up: Bool) -> SystemKey {
        switch control {
        case .volume: up ? .volumeUp : .volumeDown
        case .brightness: up ? .brightnessUp : .brightnessDown
        case .backlight: up ? .backlightUp : .backlightDown
        case .media: up ? .next : .previous
        }
    }
}
