import Testing
@testable import BezelCore

@Test func stepsCountWholeStepsAndKeepTheirSign() {
    var mapper = StepMapper(stepTravel: 3)
    #expect(mapper.steps(for: 1) == 0)
    #expect(mapper.steps(for: 2.1) == 1)
    #expect(mapper.steps(for: 9.1) == 2)
    #expect(mapper.steps(for: -2.1) == -4)
}

@Test func aFingerRestingOnABoundaryDoesNotChatter() {
    var mapper = StepMapper(stepTravel: 3)
    var total = 0
    // Jitters ±0.3 mm around the first boundary (1.5 mm) for a second.
    for frame in 0 ..< 125 {
        total += mapper.steps(for: 1.5 + (frame.isMultiple(of: 2) ? 0.3 : -0.3))
    }
    #expect(total == 0)
}

@Test func fullScaleTravelGivesEveryStep() {
    var mapper = StepMapper(edgeLength: 85.1, fraction: 0.55, count: 16, sensitivity: 1)
    #expect(mapper.steps(for: 85.1 * 0.55) == 16)
}

@Test func filterSettlesOnAStillFinger() {
    var filter = OneEuroFilter()
    var value = 0.0
    for frame in 0 ..< 250 {
        value = filter.filter(10 + (frame.isMultiple(of: 2) ? 0.2 : -0.2), at: Double(frame) * 0.008)
    }
    #expect(abs(value - 10) < 0.1)
}
