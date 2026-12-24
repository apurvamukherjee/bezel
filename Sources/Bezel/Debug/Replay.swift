#if REPLAY
import AppKit
import BezelCore

/// Plays touches on a trackpad that isn't there, so the whole app can be run, pictured and
/// checked on a Mac without one, such as the build machine. Only in builds made with
/// `REPLAY=1 scripts/build-app.sh`; the app people download has none of this.
///
///     echo 'slide right 20 60 0.6' | build/Bezel-replay.app/Contents/MacOS/Bezel --replay
///
/// Reads one command a line. Positions are millimetres along the edge.
///
///     slide right 20 60 0.6     one finger along an edge, from, to, seconds
///     press right 20 60 0.6     the same, leaving the finger down
///     lift
///     tap topRight 2            taps in a corner
///     hold topRight 0.7         a finger resting in a corner
///     pointer 400 60            puts the pointer there, from the top left of the screen
///     swipe 0 20                two fingers across the middle, by so many millimetres
///     drag 0 20                 the same, leaving them down
///     front com.apple.Safari    as if that app came to the front
///     settings trackpad         opens the settings window on a pane
///     menu                      opens the menu
///     wait 0.5
///     quit
enum Replay {
    private static let surface = Vec2(142.7, 85.1)

    @MainActor static func runFromArguments() {
        guard CommandLine.arguments.contains("--replay") else { return }
        let session = DeviceSession(device: MTDevice.allocate(byteCount: 8, alignment: 8), surface: surface, deviceID: 0, isMouse: false)
        let thread = Thread {
            let player = Player(session: session)
            while let line = readLine() {
                player.play(line.split(separator: " ").map(String.init))
                print("done", line)
                fflush(stdout)
            }
        }
        thread.name = "bezel.replay"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private final class Player {
        private let session: DeviceSession
        private var time = 0.0

        init(session: DeviceSession) { self.session = session }

        func play(_ words: [String]) {
            func number(_ index: Int, _ fallback: Double) -> Double { words.count > index ? Double(words[index]) ?? fallback : fallback }
            switch words.first {
            case "slide", "press":
                guard words.count > 3, let edge = Edge(words[1]) else { return }
                move(from: point(edge, number(2, 0)), to: point(edge, number(3, 0)), seconds: number(4, 0.5))
                if words[0] == "slide" { frame(nil) }
            case "lift": frame(nil)
            case "tap":
                guard words.count > 1, let corner = Corner(words[1]) else { return }
                for _ in 0 ..< Int(number(2, 1)) {
                    move(from: point(corner), to: point(corner), seconds: 0.06)
                    frame(nil)
                    Thread.sleep(forTimeInterval: 0.09)
                    time += 0.09
                }
            case "hold":
                guard words.count > 1, let corner = Corner(words[1]) else { return }
                move(from: point(corner), to: point(corner), seconds: number(2, 0.7))
                frame(nil)
            case "pointer": CGWarpMouseCursorPosition(CGPoint(x: number(1, 0), y: number(2, 0)))
            case "swipe", "drag":
                let start = Vec2(surface.x / 2, surface.y / 2)
                move(from: start, to: Vec2(start.x + number(1, 0), start.y + number(2, 0)), seconds: 0.4, fingers: 2)
                if words[0] == "swipe" { frame(nil) }
            default: tell(words)
            }
        }

        /// The commands that aren't touches.
        private func tell(_ words: [String]) {
            let word = words.count > 1 ? words[1] : nil
            switch words.first {
            case "wait": Thread.sleep(forTimeInterval: word.flatMap(Double.init) ?? 0.5)
            case "front": PlanStore.shared.set(app: FrontApp(bundleID: word))
            case "settings":
                let pane = word.flatMap(SettingsPane.init)
                DispatchQueue.main.sync { MainActor.assumeIsolated {
                    SettingsWindow.show(pane)
                    // Nobody clicked, so macOS would leave the window behind and grey.
                    NSApp.activate(ignoringOtherApps: true)
                } }
            case "menu": DispatchQueue.main.async { MainActor.assumeIsolated { (NSApp.delegate as? AppDelegate)?.openMenu() } }
            case "quit": DispatchQueue.main.async { MainActor.assumeIsolated { NSApp.terminate(nil) } }
            default: print("what is", words)
            }
        }

        private func move(from start: Vec2, to end: Vec2, seconds: Double, fingers: Int = 1) {
            let frames = max(Int(seconds * 125), 1)
            for step in 0 ... frames {
                // Eases in and out, as a finger does.
                let t = Double(step) / Double(frames), eased = t * t * (3 - 2 * t)
                frame(Vec2(start.x + (end.x - start.x) * eased, start.y + (end.y - start.y) * eased), fingers: fingers)
                Thread.sleep(forTimeInterval: 0.008)
            }
        }

        private func frame(_ point: Vec2?, fingers: Int = 1) {
            time += 0.008
            guard let point else { return session.handle(touches: nil, count: 0, time: time) }
            var touches = (0 ..< fingers).map { finger in
                MTTouch(
                    frame: 0, timestamp: time, identifier: Int32(finger + 1), state: 4, fingerID: 1, handID: 1,
                    // Two fingers sit 20 mm apart.
                    x: Float((point.x + Double(finger) * 20) / surface.x), y: Float(point.y / surface.y),
                    velocityX: 0, velocityY: 0, total: 1, pressure: 0, angle: 0, majorAxis: 9, minorAxis: 8,
                    absoluteX: 0, absoluteY: 0, absoluteVelocityX: 0, absoluteVelocityY: 0, field14: 0, field15: 0, density: 1
                )
            }
            touches.withUnsafeMutableBytes { session.handle(touches: $0.baseAddress, count: Int32(fingers), time: time) }
        }

        private func point(_ edge: Edge, _ along: Double) -> Vec2 {
            switch edge {
            case .left: Vec2(2, along)
            case .right: Vec2(surface.x - 2, along)
            case .top: Vec2(along, surface.y - 2)
            case .bottom: Vec2(along, 2)
            }
        }

        private func point(_ corner: Corner) -> Vec2 {
            let left = corner == .topLeft || corner == .bottomLeft, top = corner == .topLeft || corner == .topRight
            return Vec2(left ? 5 : surface.x - 5, top ? surface.y - 5 : 5)
        }
    }
}

private extension Edge {
    init?(_ name: String) {
        guard let found = Edge.allCases.first(where: { "\($0)" == name }) else { return nil }
        self = found
    }
}

private extension Corner {
    init?(_ name: String) {
        guard let found = Corner.allCases.first(where: { "\($0)" == name }) else { return nil }
        self = found
    }
}
#endif
