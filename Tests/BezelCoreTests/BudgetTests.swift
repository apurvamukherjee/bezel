import Testing
@testable import BezelCore

/// The touch path's share of the power budget in PLAN.md §4, measured per frame.
/// Debug builds are several times slower, so they get ten times the room.
#if DEBUG
private let slack = 10.0
#else
private let slack = 1.0
#endif

private func nanosecondsPerFrame(frames: Int, _ body: (Int) -> Void) -> Double {
    let clock = ContinuousClock()
    let elapsed = clock.measure { for frame in 0 ..< frames { body(frame) } }
    let (seconds, attoseconds) = elapsed.components
    return (Double(seconds) * 1e9 + Double(attoseconds) / 1e9) / Double(frames)
}

@Test func aFingerAwayFromTheEdgesCostsUnderTwoMicroseconds() {
    var recognizer = EdgeRecognizer(layout: Layout(surface: surface))
    let cost = nanosecondsPerFrame(frames: 200_000) { frame in
        let point = Vec2(40 + Double(frame % 500) * 0.1, 40)
        _ = recognizer.frame(time: Double(frame) * 0.008, touching: 1, id: 1, position: point, allowed: { true })
    }
    #expect(cost < 2_000 * slack, "\(cost) ns per frame")
}

@Test func slidingCostsUnderFiftyMicroseconds() {
    var recognizer = EdgeRecognizer(layout: Layout(surface: surface))
    var mapper = StepMapper(edgeLength: surface.y, fraction: 0.55, count: 64, sensitivity: 1)
    let cost = nanosecondsPerFrame(frames: 200_000) { frame in
        let point = Vec2(140, 10 + Double(frame % 6_000) * 0.01)
        if case .slideMoved(_, let travel) = recognizer.frame(
            time: Double(frame) * 0.008, touching: 1, id: 1, position: point, allowed: { true }
        ) {
            _ = mapper.steps(for: travel)
        }
    }
    #expect(cost < 50_000 * slack, "\(cost) ns per frame")
}

@Test func aFingerRestingInACornerCostsUnderTwoMicroseconds() {
    var layout = Layout(surface: surface, holdCorners: CornerSet(.topRight))
    layout.corners = [CornerSet(.topRight)]
    var recognizer = EdgeRecognizer(layout: layout)
    let cost = nanosecondsPerFrame(frames: 200_000) { frame in
        // Lifts every tenth frame, so most frames are spent waiting to become a hold.
        let down = frame % 10 == 0 ? 0 : 1
        _ = recognizer.frame(time: Double(frame) * 0.008, touching: down, id: 1, position: Vec2(138, 82), allowed: { true })
    }
    #expect(cost < 2_000 * slack, "\(cost) ns per frame")
}
