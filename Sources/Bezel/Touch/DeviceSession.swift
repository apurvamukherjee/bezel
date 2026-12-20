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
    private var settings: Settings
    private var generation: Int
    private var recognizer: EdgeRecognizer
    private var swipes = SwipeRecognizer()
    private var touching = false
    private var front = FrontApp.State()
    /// Set at touch-down when the app in front is excluded, or is a game.
    private var paused = false

    private var control: Control?
    /// Set when the slide drives a display directly instead of posting keys.
    private var display: Display?
    private var dims = false
    private var mapper: StepMapper?
    private var level: Double?
    private var fine = false
    private var swiped = false
    /// ⌘ is held down for the system's app switcher until the finger lifts.
    private var switching = false
    /// Set once a slide has bumped into 0 or 100 %, so the limit is felt once, not every frame.
    private var atLimit = false

    /// Travel at which a bottom-edge swipe changes track.
    private static let swipeDistance = 8.0
    /// Share of an edge's length that covers the full range.
    private static let fullScale = 0.55
    private static let palmWindow: CFTimeInterval = 0.4

    init(device: MTDevice, surface: Vec2, deviceID: UInt64, isMouse: Bool) {
        self.device = device
        self.surface = surface
        self.isMouse = isMouse
        actuator = isMouse ? nil : Actuator(deviceID: deviceID)
        (settings, generation) = SettingsStore.shared.snapshot
        recognizer = EdgeRecognizer(layout: settings.layout(surface: surface, mouse: isMouse))
    }

    private var active: Bool { !paused && (isMouse ? settings.enabled && settings.magicMouse : settings.enabled) }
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
        if down > 0, !touching {
            refreshSettings()
            front = FrontApp.current
            paused = front.bundleID.map(settings.excludedApps.contains) == true || settings.pauseInGames && front.isGame
        }
        touching = down > 0
        guard active || recognizer.isSliding else { return }

        if settings.windowGestures, !isMouse {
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

    private func refreshSettings() {
        let snapshot = SettingsStore.shared.snapshot
        guard snapshot.generation != generation else { return }
        (settings, generation) = snapshot
        recognizer.layout = settings.layout(surface: surface, mouse: isMouse)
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
            begin(edge)
        case .slideMoved(_, let travel):
            move(travel)
        case .slideEnded:
            if switching {
                // Letting go of ⌘ is what switches; it must go out whenever the slide ends.
                switching = false
                Keyboard.post(55, down: false, flags: [])
            }
            SlideCounter.record()
            PointerHold.release()
            if isMouse { EventGuard.scrolls.release(now: false) }
            control = nil
            display = nil
            mapper = nil
        case .tap(_, let at):
            actuator?.tick(.light)
            (at < 1 / 3 ? SystemKey.previous : at < 2 / 3 ? .play : .next).post()
        case .doubleTap(let corner):
            EventGuard.clicks.hold()
            actuator?.tick(.strong)
            let action = settings.corners[corner] ?? .off
            let target = settings.cornerTargets[corner]
            DispatchQueue.main.async { action.perform(target: target) }
        }
    }

    private func begin(_ edge: Edge) {
        let control = settings.control(for: edge, app: front.bundleID)
        self.control = control
        let flags = CGEventSource.flagsState(.combinedSessionState)
        fine = settings.preciseSliding || flags.isSuperset(of: [.maskShift, .maskAlternate])
        mapper = StepMapper(
            edgeLength: edge.isVertical ? surface.y : surface.x,
            fraction: Self.fullScale,
            count: Self.stepCount(for: control, fine: fine),
            sensitivity: settings.sensitivity
        )
        display = nil
        level = switch control {
        case .volume: Levels.volume()
        case .brightness: brightnessLevel()
        case .backlight, .media, .apps, .tabs, .zoom, .seek: nil
        }
        swiped = false
        switching = false
        atLimit = false
        if holdsPointer { PointerHold.hold() }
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
        if control == .apps {
            switchApps(by: steps)
            return
        }
        let size = fine ? 1.0 / 64 : 1.0 / 16
        let lowest = display.map { if case .gamma = $0.route { 0 } else { dims ? Display.floor : 0 } } ?? 0
        var moved = false
        var blocked = false
        for _ in 0 ..< abs(steps) {
            if let current = level {
                let next = min(max(current + (up ? size : -size), lowest), 1)
                guard abs(next - current) > 1e-9 else {
                    blocked = true
                    continue
                }
                level = next
            }
            if let display, let level {
                display.level = level
                display.set(level)
            } else if let key = key(for: control, up: up) {
                key.post(fine: fine)
            } else if let shortcut = Self.shortcut(for: control, up: up) {
                Keyboard.press(shortcut.key, flags: shortcut.flags)
            }
            moved = true
        }
        // One tick per frame: back-to-back actuations in a fast slide blur into a buzz.
        if moved {
            atLimit = false
            actuator?.tick(settings.haptics)
        } else if blocked, !atLimit, settings.haptics != .off {
            // A firmer bump at the end of the range, as a slider meets its stop.
            atLimit = true
            actuator?.tick(.strong)
        }
        if let display, let level { showHUD(display, level) }
    }

    /// Steps through macOS's ⌘Tab switcher: the first step opens it on the previous app, as ⌘Tab does.
    private func switchApps(by steps: Int) {
        if !switching {
            switching = true
            Keyboard.post(55, down: true, flags: .maskCommand)
        }
        let flags: CGEventFlags = (steps > 0) != settings.reverseSwipe ? .maskCommand : [.maskCommand, .maskShift]
        for _ in 0 ..< abs(steps) {
            Keyboard.post(48, down: true, flags: flags)
            Keyboard.post(48, down: false, flags: flags)
        }
        actuator?.tick(settings.haptics)
    }

    /// The level of the screen under the pointer, and the display to drive if it isn't the built-in one.
    private func brightnessLevel() -> Double? {
        guard let point = CGEvent(source: nil)?.location else { return Levels.brightness() }
        switch Displays.target(at: point) {
        case .keys:
            return Levels.brightness()
        case .display(let target, let dims):
            display = target
            self.dims = dims
            return dims ? target.level : max(target.level, 0)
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

    private func key(for control: Control, up: Bool) -> SystemKey? {
        switch control {
        case .volume: up ? .volumeUp : .volumeDown
        case .brightness: up ? .brightnessUp : .brightnessDown
        case .backlight: up ? .backlightUp : .backlightDown
        case .media: up ? .next : .previous
        case .apps, .tabs, .zoom, .seek: nil
        }
    }

    /// The shortcuts apps share for tabs (⌃⇥), zoom (⌘= and ⌘-) and seeking (the arrows).
    private static func shortcut(for control: Control, up: Bool) -> (key: CGKeyCode, flags: CGEventFlags)? {
        switch control {
        case .tabs: (48, up ? .maskControl : [.maskControl, .maskShift])
        case .zoom: (up ? 24 : 27, .maskCommand)
        case .seek: (up ? 124 : 123, [])
        default: nil
        }
    }

    /// Levels move in the system's steps; a tab or a zoom level wants more travel each.
    private static func stepCount(for control: Control, fine: Bool) -> Int {
        switch control {
        case .tabs, .zoom: 8
        // About 10 mm an app on a full-size trackpad.
        case .apps: 9
        default: fine ? 64 : 16
        }
    }
}

/// Counts finished slides, so the welcome card can tick off "try it". One
/// defaults write per slide; nothing per frame.
enum SlideCounter {
    static let key = "slidesDone"

    static func record() {
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: key) < 3 else { return }
        defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
    }
}
