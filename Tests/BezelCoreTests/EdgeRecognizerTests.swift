import Testing
@testable import BezelCore

/// A built-in trackpad's surface, as the MacBook this was written on reports it.
let surface = Vec2(142.7, 85.1)

/// Replays a straight-line touch at 125 Hz and collects what the recognizer emits.
struct Trace {
    var recognizer: EdgeRecognizer
    var time = 0.0
    var events: [GestureEvent] = []
    var allowed = true

    init(layout: Layout = Layout(surface: surface, tapEdges: [.bottom])) {
        recognizer = EdgeRecognizer(layout: layout)
    }

    mutating func touch(id: Int32 = 1, from start: Vec2, to end: Vec2, frames: Int, fingers: Int = 1) {
        for step in 0 ... frames {
            let t = Double(step) / Double(max(frames, 1))
            let point = Vec2(start.x + (end.x - start.x) * t, start.y + (end.y - start.y) * t)
            feed(fingers: fingers, id: id, at: point)
        }
    }

    mutating func lift() { feed(fingers: 0, id: 0, at: Vec2(0, 0)) }

    mutating func wait(_ seconds: Double) { time += seconds }

    mutating func feed(fingers: Int, id: Int32, at point: Vec2) {
        let allow = allowed
        if let event = recognizer.frame(time: time, touching: fingers, id: id, position: point, allowed: { allow }) {
            events.append(event)
        }
        time += 0.008
    }

    var kinds: [String] {
        events.map {
            switch $0 {
            case .armed: "armed"
            case .slideBegan(let edge): "began \(edge)"
            case .slideMoved: "moved"
            case .slideEnded(let edge): "ended \(edge)"
            case .tap(let edge, _): "tap \(edge)"
            case .doubleTap(let corner): "double \(corner)"
            case .held(let corner): "held \(corner)"
            case .rejected: "rejected"
            }
        }.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

@Test func slideUpTheRightEdge() {
    var trace = Trace()
    trace.touch(from: Vec2(140, 20), to: Vec2(140, 60), frames: 40)
    trace.lift()
    #expect(trace.kinds == ["armed", "began right", "moved", "ended right"])
    #expect(trace.events.first == .armed(tappable: false))
    guard case .slideMoved(.right, let travel) = trace.events.dropLast().last else {
        Issue.record("no final move")
        return
    }
    #expect(travel > 30 && travel <= 40)
}

@Test func slideDownTheLeftEdgeIsNegative() {
    var trace = Trace()
    trace.touch(from: Vec2(2, 60), to: Vec2(2, 20), frames: 40)
    guard case .slideMoved(.left, let travel) = trace.events.last else {
        Issue.record("no move")
        return
    }
    #expect(travel < -30)
}

@Test func slideAlongTheTopIsSideways() {
    var trace = Trace()
    trace.touch(from: Vec2(40, 83), to: Vec2(90, 83), frames: 40)
    #expect(trace.kinds.prefix(2) == ["armed", "began top"])
}

@Test func movingInwardFromTheEdgeIsNotASlide() {
    var trace = Trace()
    trace.touch(from: Vec2(141, 40), to: Vec2(100, 42), frames: 30)
    trace.lift()
    #expect(trace.kinds == ["armed", "rejected"])
}

@Test func aFingerDraggedOntoTheEdgeNeverArms() {
    var trace = Trace()
    trace.touch(from: Vec2(100, 40), to: Vec2(141, 40), frames: 30)
    trace.touch(from: Vec2(141, 40), to: Vec2(141, 80), frames: 30)
    #expect(trace.events.isEmpty)
}

@Test func twoFingersFromTheRightEdgeAreLeftToTheSystem() {
    var trace = Trace()
    trace.touch(from: Vec2(141, 40), to: Vec2(110, 40), frames: 30, fingers: 2)
    #expect(trace.events.isEmpty)
}

@Test func aSecondFingerEndsTheSlide() {
    var trace = Trace()
    trace.touch(from: Vec2(140, 20), to: Vec2(140, 50), frames: 30)
    trace.feed(fingers: 2, id: 1, at: Vec2(140, 50))
    trace.touch(from: Vec2(140, 50), to: Vec2(140, 70), frames: 10)
    #expect(trace.kinds == ["armed", "began right", "moved", "ended right"])
}

@Test func aBlockedLandingIsIgnoredUntilLift() {
    var trace = Trace()
    trace.allowed = false
    trace.touch(from: Vec2(140, 20), to: Vec2(140, 60), frames: 30)
    trace.lift()
    trace.allowed = true
    trace.touch(from: Vec2(140, 20), to: Vec2(140, 60), frames: 30)
    #expect(trace.kinds.prefix(2) == ["armed", "began right"])
}

@Test func activeAreaLimitsWhereSideSlidesStart() {
    var trace = Trace(layout: Layout(surface: surface, activeArea: .half))
    trace.touch(from: Vec2(140, 70), to: Vec2(140, 80), frames: 20)
    trace.lift()
    #expect(trace.events.isEmpty)
    trace.touch(from: Vec2(140, 20), to: Vec2(140, 40), frames: 20)
    #expect(trace.kinds.prefix(2) == ["armed", "began right"])
}

@Test func doubleTapInACorner() {
    var trace = Trace()
    trace.touch(from: Vec2(138, 82), to: Vec2(138.3, 82), frames: 8)
    trace.lift()
    trace.wait(0.12)
    trace.touch(from: Vec2(137, 81), to: Vec2(137, 81), frames: 8)
    trace.lift()
    #expect(trace.events.first == .armed(tappable: true))
    #expect(trace.events.last == .doubleTap(.topRight))
}

@Test func twoSlowTapsAreNotADoubleTap() {
    var trace = Trace()
    trace.touch(from: Vec2(4, 82), to: Vec2(4, 82), frames: 8)
    trace.lift()
    trace.wait(0.8)
    trace.touch(from: Vec2(4, 82), to: Vec2(4, 82), frames: 8)
    trace.lift()
    #expect(!trace.events.contains(.doubleTap(.topLeft)))
}

@Test func aLongPressIsNotATap() {
    var trace = Trace()
    trace.touch(from: Vec2(70, 2), to: Vec2(70, 2), frames: 60)
    trace.lift()
    #expect(trace.kinds == ["armed", "rejected"])
}

@Test func tapOnTheBottomStripReportsWhere() {
    var trace = Trace()
    trace.touch(from: Vec2(130, 2), to: Vec2(130, 2), frames: 8)
    trace.lift()
    guard case .tap(.bottom, let at) = trace.events.last else {
        Issue.record("no tap")
        return
    }
    #expect(at > 0.85)
}

@Test func cornerSlideStillWorks() {
    var trace = Trace()
    trace.touch(from: Vec2(140, 83), to: Vec2(140, 40), frames: 40)
    #expect(trace.kinds.prefix(2) == ["armed", "began right"])
}

private let holdable = Layout(surface: surface, corners: CornerSet(.topRight), holdCorners: [CornerSet(.topRight), CornerSet(.bottomLeft)])

@Test func holdingACornerFiresOnceWhileTheFingerIsDown() {
    var trace = Trace(layout: holdable)
    trace.touch(from: Vec2(138, 82), to: Vec2(138.4, 82), frames: 120)
    #expect(trace.kinds == ["armed", "held topRight"])
    #expect(trace.events.count == 2)
    trace.lift()
    #expect(trace.events.count == 2)
}

@Test func aCornerCanStillBeDoubleTappedWhenItCanBeHeld() {
    var trace = Trace(layout: holdable)
    for _ in 0 ..< 2 {
        trace.touch(from: Vec2(138, 82), to: Vec2(138, 82), frames: 8)
        trace.lift()
        trace.wait(0.1)
    }
    #expect(trace.events.last == .doubleTap(.topRight))
}

@Test func aSlideOutOfAHoldCornerIsStillASlide() {
    var trace = Trace(layout: holdable)
    trace.touch(from: Vec2(140, 82), to: Vec2(140, 40), frames: 40)
    #expect(trace.kinds.prefix(2) == ["armed", "began right"])
}

@Test func aHoldOnlyCornerLeavesTapsAlone() {
    var trace = Trace(layout: holdable)
    for _ in 0 ..< 2 {
        trace.touch(from: Vec2(4, 4), to: Vec2(4, 4), frames: 8)
        trace.lift()
        trace.wait(0.1)
    }
    #expect(trace.events.first == .armed(tappable: false), "a tap there should still click")
    #expect(!trace.events.contains(.doubleTap(.bottomLeft)))
}

@Test func aWanderingFingerIsNotAHold() {
    var trace = Trace(layout: holdable)
    trace.touch(from: Vec2(4, 4), to: Vec2(6, 6), frames: 40)
    trace.touch(from: Vec2(6, 6), to: Vec2(6, 6), frames: 60)
    trace.lift()
    #expect(!trace.kinds.contains("held bottomLeft"))
}
