import Testing
@testable import BezelCore

private func swipe(_ offset: Vec2, fingers: Int = 2, liftOneFirst: Bool = false) -> [SwipeEvent] {
    var recognizer = SwipeRecognizer()
    var events: [SwipeEvent] = []
    let start = Vec2(70, 40)
    for step in 0 ... 30 {
        let t = Double(step) / 30
        let point = Vec2(start.x + offset.x * t, start.y + offset.y * t)
        if let event = recognizer.frame(touching: fingers, midpoint: point) { events.append(event) }
    }
    if liftOneFirst, let event = recognizer.frame(touching: 1, midpoint: start) { events.append(event) }
    if let event = recognizer.frame(touching: 0, midpoint: start) { events.append(event) }
    return events
}

@Test func swipeUpFills() {
    #expect(swipe(Vec2(0, 20)) == [.began, .changed(.fill), .ended(.fill)])
}

@Test func everyDirectionHasItsTarget() {
    let cases: [(Vec2, SnapTarget)] = [
        (Vec2(20, 0), .right), (Vec2(-20, 0), .left), (Vec2(0, 20), .fill), (Vec2(0, -20), .restore),
        (Vec2(15, 15), .topRight), (Vec2(-15, 15), .topLeft), (Vec2(15, -15), .bottomRight), (Vec2(-15, -15), .bottomLeft),
    ]
    for (offset, target) in cases {
        #expect(swipe(offset).last == .ended(target), "\(offset)")
    }
}

@Test func aShortSwipePointsNowhere() {
    #expect(swipe(Vec2(0, 7)) == [.began, .ended(nil)])
}

@Test func liftingOneFingerFirstStillCommits() {
    #expect(swipe(Vec2(-20, 0), liftOneFirst: true).last == .ended(.left))
}

@Test func threeFingersAreNotASwipe() {
    #expect(swipe(Vec2(0, 20), fingers: 3).isEmpty)
}

@Test func twoStillFingersNeverBegin() {
    #expect(swipe(Vec2(0, 2)).isEmpty)
}

@Test func aLongSidewaysSwipeThrows() {
    #expect(swipe(Vec2(32, 0)) == [.began, .changed(.right), .changed(.throwRight), .ended(.throwRight)])
    #expect(swipe(Vec2(-32, 0)).last == .ended(.throwLeft))
    #expect(swipe(Vec2(0, 32)).last == .ended(.fill))
}
