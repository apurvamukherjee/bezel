import AppKit
import BezelCore
import os

/// One slide's work, from the finger claiming an edge to it lifting. Made, driven and
/// ended on the device's touch thread.
struct SlideRunner {
    /// What the finger should feel.
    enum Feel {
        case nothing, step
        /// Something whole happened, such as a new track, or the level met its end.
        case bump
    }

    /// Share of an edge's length that covers a level's full range.
    private static let fullScale = 0.55
    /// Travel at which a slide changes track, in millimetres.
    private static let trackDistance = 8.0

    private let job: EdgeJob
    private let edge: Edge
    private let direction: Double
    private let fine: Bool
    private let shows: LevelDisplay
    private var mapper: StepMapper
    private var output: LevelOutput?
    private var level: LevelSlide?
    /// A track changes once per slide, however far the finger goes on.
    private var skipped = false

    init(_ job: EdgeJob, along edge: Edge, length: Double, settings: Settings) {
        self.job = job
        self.edge = edge
        direction = settings.reversed.contains(EdgeSet(edge)) ? -1 : 1
        shows = settings.levelDisplay
        let held = CGEventSource.flagsState(.combinedSessionState)
        fine = settings.preciseSliding || held.isSuperset(of: [.maskShift, .maskAlternate])

        var steps = job.stepsPerRange
        if let output = LevelOutput.open(job, drawn: settings.levelDisplay) {
            self.output = output
            // A level Bezel sets itself follows the finger in quarter steps, and ticks on whole ones.
            let smooth = fine || output.needsDrawing
            steps = smooth ? 64 : 16
            level = LevelSlide(level: output.level, resolution: steps, stepsPerTick: smooth && !fine ? 4 : 1, lowest: output.lowest)
        } else if job.needsKeys {
            Permissions.explain()
        }
        mapper = StepMapper(edgeLength: length, fraction: Self.fullScale, count: steps, sensitivity: settings.sensitivity)
    }

    /// `travel` is millimetres since the slide began: up and right are positive.
    mutating func move(_ travel: Double) -> Feel {
        let travel = travel * direction
        if job == .tracks { return skip(travel) }
        let steps = mapper.steps(for: travel)
        guard steps != 0 else { return .nothing }
        if output != nil { return move(by: steps) }
        let forward = steps > 0
        switch job {
        case .apps:
            AppSwitcher.step(by: steps)
        case .keys(let back, let ahead):
            guard let combo = forward ? ahead : back else { return .nothing }
            for _ in 0 ..< abs(steps) { Keyboard.press(combo) }
        default:
            guard let combo = Self.combo(for: job, forward: forward) else { return .nothing }
            for _ in 0 ..< abs(steps) { Keyboard.press(combo) }
        }
        return .step
    }

    func end() {
        if job == .apps { AppSwitcher.release() }
        if output?.needsDrawing == true { DispatchQueue.main.async { HUD.letGo() } }
    }

    private mutating func skip(_ travel: Double) -> Feel {
        guard !skipped, abs(travel) >= Self.trackDistance else { return .nothing }
        skipped = true
        let forward = travel > 0
        (forward ? SystemKey.next : .previous).post()
        if shows == .edge {
            let edge = edge
            DispatchQueue.main.async {
                HUD.symbol(forward ? "forward.end.fill" : "backward.end.fill", name: forward ? "Next track" : "Previous track", at: edge)
            }
        }
        return .bump
    }

    private mutating func move(by steps: Int) -> Feel {
        guard let output, let outcome = level?.move(by: steps) else { return .nothing }
        let now = level?.level
        let feel: Feel
        switch outcome {
        case .none: return .nothing
        case .blocked: feel = .bump
        case .moved(let steps, let ticks):
            output.move(by: steps, to: now, fine: fine)
            feel = ticks ? .step : .nothing
        }
        if output.needsDrawing, let now {
            let job = job, edge = edge, display = output.display
            DispatchQueue.main.async { HUD.level(now, of: job, at: edge, on: display, held: true) }
        }
        return feel
    }

    /// The shortcuts apps share for each job.
    private static func combo(for job: EdgeJob, forward: Bool) -> KeyCombo? {
        switch job {
        case .tabs: KeyCombo(48, forward ? .control : [.control, .shift])
        case .zoom: KeyCombo(forward ? 24 : 27, .command)
        case .arrows: KeyCombo(forward ? 124 : 123)
        case .desktops: KeyCombo(forward ? 124 : 123, [.control, .function])
        case .undo: KeyCombo(6, forward ? [.command, .shift] : .command)
        default: nil
        }
    }
}

/// macOS's ⌘Tab switcher, held open while a finger slides. Like the pointer, ⌘ is always given
/// back: by the slide ending, and by anything that stops the trackpad in the middle of one.
enum AppSwitcher {
    private static let held = OSAllocatedUnfairLock(initialState: false)
    private static let command: CGKeyCode = 55
    private static let tab: CGKeyCode = 48

    /// The first step opens it on the previous app, as ⌘Tab does.
    static func step(by steps: Int) {
        let opens = held.withLock { held -> Bool in
            defer { held = true }
            return !held
        }
        if opens { Keyboard.post(command, down: true, flags: .maskCommand) }
        let flags: CGEventFlags = steps > 0 ? .maskCommand : [.maskCommand, .maskShift]
        for _ in 0 ..< abs(steps) {
            Keyboard.post(tab, down: true, flags: flags)
            Keyboard.post(tab, down: false, flags: flags)
        }
    }

    /// Letting go of ⌘ is what switches.
    static func release() {
        let wasHeld = held.withLock { held -> Bool in
            defer { held = false }
            return held
        }
        if wasHeld { Keyboard.post(command, down: false, flags: []) }
    }
}
