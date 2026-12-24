/// The 1-Euro filter (Casiez et al., CHI 2012): heavy smoothing while the finger
/// moves slowly, almost none while it moves fast, so slow slides don't shimmer
/// and fast ones don't lag.
public struct OneEuroFilter: Sendable {
    public var minCutoff: Double
    public var beta: Double
    public var derivativeCutoff: Double

    private var last: Double?
    private var lastDerivative = 0.0
    private var lastTime = 0.0

    public init(minCutoff: Double = 1.0, beta: Double = 0.05, derivativeCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.derivativeCutoff = derivativeCutoff
    }

    public mutating func reset() { last = nil }

    public mutating func filter(_ value: Double, at time: Double) -> Double {
        guard let previous = last, time > lastTime else {
            last = value
            lastTime = time
            return value
        }
        let dt = time - lastTime
        let derivative = (value - previous) / dt
        let smoothedDerivative = lastDerivative + Self.alpha(dt, derivativeCutoff) * (derivative - lastDerivative)
        let cutoff = minCutoff + beta * abs(smoothedDerivative)
        let result = previous + Self.alpha(dt, cutoff) * (value - previous)
        last = result
        lastDerivative = smoothedDerivative
        lastTime = time
        return result
    }

    private static func alpha(_ dt: Double, _ cutoff: Double) -> Double {
        let tau = 1 / (2 * Double.pi * cutoff)
        return 1 / (1 + tau / dt)
    }
}
