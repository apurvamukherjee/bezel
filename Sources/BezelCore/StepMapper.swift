/// Turns travel along an edge into whole steps, with a dead band at each step
/// boundary so a finger resting on a boundary never flips the level back and forth.
public struct StepMapper: Sendable {
    /// Millimetres of travel per step.
    public let stepTravel: Double
    /// Width of the dead band, in steps.
    public let hysteresis: Double
    private(set) var index = 0

    public init(stepTravel: Double, hysteresis: Double = 0.35) {
        precondition(stepTravel > 0 && (0 ..< 1).contains(hysteresis))
        self.stepTravel = stepTravel
        self.hysteresis = hysteresis
    }

    /// Steps of `count` that fit in `fraction` of an edge `length` long, scaled by `sensitivity`.
    public init(edgeLength: Double, fraction: Double, count: Int, sensitivity: Double, hysteresis: Double = 0.35) {
        self.init(stepTravel: edgeLength * fraction / Double(count) / sensitivity, hysteresis: hysteresis)
    }

    /// The signed number of steps crossed since the last call, for `travel` mm since the slide began.
    public mutating func steps(for travel: Double) -> Int {
        let position = travel / stepTravel
        let threshold = 0.5 + hysteresis / 2
        let before = index
        while position >= Double(index) + threshold { index += 1 }
        while position <= Double(index) - threshold { index -= 1 }
        return index - before
    }
}
