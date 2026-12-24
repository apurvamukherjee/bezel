/// One slide over a level, from the value it had when the finger claimed the edge.
/// Counts in fine steps and says when to tick, so a bar can follow the finger
/// smoothly while the trackpad still clicks at each of the system's sixteenths.
public struct LevelSlide: Sendable {
    public enum Move: Equatable, Sendable {
        case none
        /// The level moved by `steps`; `ticks` when it passed a detent.
        case moved(steps: Int, ticks: Bool)
        /// The finger ran on past the end. Said once each time the level gets there.
        case blocked
    }

    /// Nil when the level can't be read: every step then counts, and there is no end to run into.
    public private(set) var level: Double?
    private let lowest: Double
    private let size: Double
    private let stepsPerTick: Int
    private var sinceTick = 0
    private var bumped = false

    /// `resolution` steps cover 0 to 1, and every `stepsPerTick` of them ticks. `lowest` is under
    /// zero for a display that dims past its darkest.
    public init(level: Double?, resolution: Int, stepsPerTick: Int = 1, lowest: Double = 0) {
        self.level = level
        self.lowest = lowest
        size = 1 / Double(resolution)
        self.stepsPerTick = stepsPerTick
    }

    public mutating func move(by steps: Int) -> Move {
        guard steps != 0 else { return .none }
        var moved = steps
        if let current = level {
            let next = min(max(current + Double(steps) * size, lowest), 1)
            guard abs(next - current) > 1e-9 else {
                defer { bumped = true }
                return bumped ? .none : .blocked
            }
            // The last step before an end is often a short one, and still counts as a step.
            moved = Int((abs(next - current) / size - 1e-6).rounded(.up)) * steps.signum()
            level = next
        }
        bumped = false
        sinceTick += abs(moved)
        let ticks = sinceTick >= stepsPerTick
        if ticks { sinceTick %= stepsPerTick }
        return .moved(steps: moved, ticks: ticks)
    }
}
