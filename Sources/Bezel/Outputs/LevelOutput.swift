import AppKit
import ApplicationServices
import BezelCore

/// Where the steps of a level slide go. Opened on the touch thread as a slide begins, so the
/// level it starts from is the real one, whoever changed it last.
struct LevelOutput {
    private enum Route {
        /// The keyboard's own keys: macOS changes the level and draws it.
        case keys(up: SystemKey, down: SystemKey)
        /// Set by Bezel, which then draws the level too. Works without Accessibility.
        case direct(@Sendable (Double) -> Void)
    }

    /// Nil when it can't be read.
    let level: Double?
    /// Under zero for a display that dims past its darkest.
    var lowest = 0.0
    /// The display being changed, when it isn't the one the pointer's Mac is showing its menu bar on.
    var display: CGDirectDisplayID?
    private let route: Route

    /// Whether Bezel has to show the level, because macOS won't.
    var needsDrawing: Bool { if case .direct = route { true } else { false } }

    func move(by steps: Int, to level: Double?, fine: Bool) {
        switch route {
        case .keys(let up, let down):
            for _ in 0 ..< abs(steps) { (steps > 0 ? up : down).post(fine: fine) }
        case .direct(let set):
            if let level { set(level) }
        }
    }

    /// `drawn` is who the person wants to see the level from. Without Accessibility macOS
    /// ignores posted keys, so everything that can be set directly is.
    static func open(_ job: EdgeJob, drawn: LevelDisplay) -> LevelOutput? {
        let direct = drawn == .edge || !AXIsProcessTrusted()
        return switch job {
        case .volume: volume(direct: direct)
        case .brightness: brightness(direct: direct)
        case .keyboardLight: keyboardLight(direct: direct)
        case .microphone: microphone()
        default: nil
        }
    }

    private static func volume(direct: Bool) -> LevelOutput {
        let device = AudioDevice.current(.output)
        if direct, let device, let level = device.level, device.canSetLevel {
            return LevelOutput(level: device.isMuted == true ? 0 : level, route: .direct { audio((device, $0)) })
        }
        return LevelOutput(level: device?.level, route: .keys(up: .volumeUp, down: .volumeDown))
    }

    private static func microphone() -> LevelOutput? {
        guard let device = AudioDevice.current(.input), let level = device.level, device.canSetLevel else { return nil }
        return LevelOutput(level: device.isMuted == true ? 0 : level, route: .direct { audio((device, $0)) })
    }

    private static func brightness(direct: Bool) -> LevelOutput {
        let point = CGEvent(source: nil)?.location ?? .zero
        switch Displays.target(at: point) {
        case .builtIn(let display):
            if direct, let display, let level = display.current {
                return LevelOutput(level: level, display: display.id, route: .direct { display.set($0) })
            }
            return LevelOutput(level: display?.current, route: .keys(up: .brightnessUp, down: .brightnessDown))
        case .external(let display, let dims):
            let level = display.current ?? 1
            return LevelOutput(level: dims ? level : max(level, 0), lowest: dims ? display.lowest : 0, display: display.id,
                               route: .direct { display.set($0) })
        case .keys:
            return LevelOutput(level: nil, route: .keys(up: .brightnessUp, down: .brightnessDown))
        }
    }

    private static func keyboardLight(direct: Bool) -> LevelOutput {
        if direct, let light = KeyboardLight.shared {
            return LevelOutput(level: light.level, route: .direct { light.set($0) })
        }
        // Its level is still worth reading: a slide at 100 % should bump, not tick on.
        return LevelOutput(level: KeyboardLight.shared?.level, route: .keys(up: .backlightUp, down: .backlightDown))
    }

    private static let audio = LatestWins<(AudioDevice, Double)>(label: "bezel.audio") { $0.0.setLevel($0.1) }
}
