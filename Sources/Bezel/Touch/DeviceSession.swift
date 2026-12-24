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
    /// A Magic Mouse: only its sides slide, and a slide there would also scroll.
    let isMouse: Bool
    private let actuator: Actuator?
    private var now: PlanStore.Snapshot
    private var recognizer: EdgeRecognizer
    private var swipes = SwipeRecognizer()
    private var touching = false
    private var slide: SlideRunner?

    private static let palmWindow: CFTimeInterval = 0.4

    init(device: MTDevice, surface: Vec2, deviceID: UInt64, isMouse: Bool) {
        self.device = device
        self.surface = surface
        self.isMouse = isMouse
        actuator = isMouse ? nil : Actuator(deviceID: deviceID)
        now = PlanStore.shared.snapshot
        recognizer = EdgeRecognizer(layout: now.plan.layout(surface: surface, mouse: isMouse))
    }

    private var settings: Settings { now.plan.settings }
    private var active: Bool { !now.plan.rests && (!isMouse || now.plan.settings.magicMouse) }
    private var holdsPointer: Bool { settings.pointerHold && !isMouse }

    func handle(touches: UnsafeMutableRawPointer?, count: Int32, time: Double) {
        var down = 0
        var first: MTTouch?
        var second: MTTouch?
        if let touches {
            for index in 0 ..< Int(count) {
                let touch = touches.load(fromByteOffset: index * MemoryLayout<MTTouch>.stride, as: MTTouch.self)
                guard touch.isDown else { continue }
                down += 1
                if first == nil { first = touch } else if second == nil { second = touch }
            }
        }
        if down > 0, !touching { refresh() }
        let wasTouching = touching
        touching = down > 0
        if now.watched, touching || wasTouching, !isMouse { watch(first, second) }
        guard active || recognizer.isSliding else { return }

        if now.plan.settings.windowGestures, !isMouse {
            let midpoint = if let first, let second {
                Vec2(Double(first.x + second.x) / 2 * surface.x, Double(first.y + second.y) / 2 * surface.y)
            } else {
                Vec2(0, 0)
            }
            if let swipe = swipes.frame(touching: down, midpoint: midpoint) { WindowSnapper.shared.handle(swipe) }
        }

        let position = first.map { Vec2(Double($0.x) * surface.x, Double($0.y) * surface.y) } ?? Vec2(0, 0)
        guard let event = recognizer.frame(
            time: time, touching: down, id: first?.identifier ?? 0, position: position, allowed: { allowed() }
        ) else { return }
        handle(event)
    }

    /// Takes up the newest plan, once per touch-down.
    private func refresh() {
        let fresh = PlanStore.shared.snapshot
        guard fresh.generation != now.generation else { return }
        now = fresh
        recognizer.layout = now.plan.layout(surface: surface, mouse: isMouse)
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
            if holdsPointer { PointerHold.mark() }
            if tappable, EventGuard.tapToClick { EventGuard.clicks.hold() }
            if isMouse { EventGuard.scrolls.holdUntilReleased() }
        case .rejected:
            EventGuard.clicks.release()
            if isMouse { EventGuard.scrolls.release() }
        case .slideBegan(let edge):
            EventGuard.clicks.release()
            slide = SlideRunner(now.plan.job(for: edge), along: edge, length: edge.isVertical ? surface.y : surface.x, settings: settings)
            if holdsPointer { PointerHold.hold() }
        case .slideMoved(_, let travel):
            move(travel)
        case .slideEnded:
            slide?.end()
            slide = nil
            SlideCounter.record()
            PointerHold.release()
            if isMouse { EventGuard.scrolls.release(now: false) }
        case .tap(_, let at):
            feel(.light)
            (at < 1 / 3 ? SystemKey.previous : at < 2 / 3 ? .play : .next).post()
        case .doubleTap(let corner):
            EventGuard.clicks.hold()
            perform(settings.doubleTaps[corner])
        case .held(let corner):
            perform(settings.holds[corner])
        }
        if now.watched { tell(event) }
    }

    private func move(_ travel: Double) {
        switch slide?.move(travel) {
        // One tick per frame: back-to-back actuations in a fast slide blur into a buzz.
        case .step: feel(settings.haptics)
        case .bump: feel(.strong)
        case .nothing, nil: break
        }
    }

    private func perform(_ job: CornerJob?) {
        guard let job, job.action != .off else { return }
        feel(.strong)
        DispatchQueue.main.async { job.perform() }
    }

    /// Ticks, unless the person turned ticks off.
    private func feel(_ strength: HapticStrength) {
        if settings.haptics != .off { actuator?.tick(strength) }
    }

    // MARK: The settings window's live drawing

    private func watch(_ first: MTTouch?, _ second: MTTouch?) {
        let fingers = [first, second].compactMap { $0.map { CGPoint(x: Double($0.x), y: Double($0.y)) } }
        DispatchQueue.main.async { LiveTrackpad.shared.fingers = fingers }
    }

    private func tell(_ event: GestureEvent) {
        DispatchQueue.main.async { LiveTrackpad.shared.saw(event) }
    }
}

/// Counts finished slides, so the welcome card can tick off "try it". One
/// defaults write per slide, for the first three; nothing per frame.
enum SlideCounter {
    static let key = "slidesDone"

    static func record() {
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: key) < 3 else { return }
        defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
    }
}
