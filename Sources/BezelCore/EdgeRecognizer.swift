/// Thresholds for the edge recognizer. Distances in millimetres, times in seconds.
public struct Tuning: Sendable, Equatable {
    public var claimDistance = 2.5
    /// A slide must move at least this many times further along the edge than across it.
    public var directionRatio = 2.0
    public var tapMaxDuration = 0.18
    public var tapMaxMovement = 1.5
    public var doubleTapGap = 0.3
    public var doubleTapDistance = 6.0
    /// How long a still finger rests in a corner before it counts as held.
    public var holdDuration = 0.45

    public init() {}
}

public enum GestureEvent: Equatable, Sendable {
    /// A finger came down where a gesture could start. The app records the pointer here.
    /// `tappable` when it landed in a corner or tap strip, where tap-to-click would also click.
    case armed(tappable: Bool)
    /// The finger moved along `edge` far enough to count: freeze the pointer, read the level.
    case slideBegan(Edge)
    /// Filtered travel along the edge since the slide began, in mm: up or rightward is positive.
    case slideMoved(Edge, travel: Double)
    case slideEnded(Edge)
    /// A short tap in a tap-enabled edge band, `at` from 0 (left or bottom) to 1.
    case tap(Edge, at: Double)
    case doubleTap(Corner)
    /// A finger came down in a corner and stayed there. Sent while it is still down.
    case held(Corner)
    /// What the finger did can no longer become a gesture.
    case rejected
}

/// One finger on one device, frame by frame. Pure and allocation-free: the
/// touch thread calls `frame` up to 125 times a second.
public struct EdgeRecognizer: Sendable {
    public var layout: Layout
    public var tuning: Tuning

    private struct Arm {
        let id: Int32
        let start: Vec2
        let startTime: Double
        let edges: EdgeSet
        let corner: Corner?
        let tapEdge: Edge?
        var maxMove = 0.0
    }

    private struct Slide {
        let id: Int32
        let edge: Edge
        let origin: Vec2
        var filter = OneEuroFilter()
    }

    private struct LastTap {
        let corner: Corner
        let time: Double
        let position: Vec2
    }

    private enum Phase {
        case idle
        /// Fingers are down that can't make a gesture; wait for every one to lift.
        case ignoring
        case armed(Arm)
        case sliding(Slide)
    }

    private var phase = Phase.idle
    private var lastTap: LastTap?

    public init(layout: Layout, tuning: Tuning = Tuning()) {
        self.layout = layout
        self.tuning = tuning
    }

    public var isSliding: Bool {
        if case .sliding = phase { return true }
        return false
    }

    /// Feeds one frame: how many fingers touch, and the first one's id and position.
    /// `allowed` is asked once, when a lone finger lands in a band (palm, button, modifier checks).
    public mutating func frame(
        time: Double, touching: Int, id: Int32, position: Vec2, allowed: () -> Bool
    ) -> GestureEvent? {
        switch phase {
        case .idle:
            guard touching == 1 else {
                if touching > 1 { phase = .ignoring }
                return nil
            }
            return land(time: time, id: id, position: position, allowed: allowed)
        case .ignoring:
            if touching == 0 { phase = .idle }
            return nil
        case .armed(var arm):
            if touching == 0 {
                phase = .idle
                return lift(arm, time: time)
            }
            guard touching == 1, id == arm.id else {
                phase = .ignoring
                return .rejected
            }
            let offset = position - arm.start
            arm.maxMove = max(arm.maxMove, offset.length)
            if let edge = claimedEdge(arm, offset) {
                var slide = Slide(id: id, edge: edge, origin: position)
                _ = slide.filter.filter(0, at: time)
                phase = .sliding(slide)
                return .slideBegan(edge)
            }
            if arm.maxMove > max(tuning.claimDistance * 2, tuning.tapMaxMovement) {
                phase = .ignoring
                return .rejected
            }
            // Frames keep coming while a finger rests, so holding needs no timer.
            if let corner = arm.corner, layout.holdCorners.contains(CornerSet(corner)),
               time - arm.startTime >= tuning.holdDuration, arm.maxMove <= tuning.tapMaxMovement {
                phase = .ignoring
                return .held(corner)
            }
            phase = .armed(arm)
            return nil
        case .sliding(var slide):
            guard touching == 1, id == slide.id else {
                phase = touching == 0 ? .idle : .ignoring
                return .slideEnded(slide.edge)
            }
            let travel = slide.filter.filter(slide.edge.along(position - slide.origin), at: time)
            phase = .sliding(slide)
            return .slideMoved(slide.edge, travel: travel)
        }
    }

    /// Ends whatever is in progress, as if every finger had lifted.
    public mutating func cancel() -> GestureEvent? {
        defer { phase = .idle }
        if case .sliding(let slide) = phase { return .slideEnded(slide.edge) }
        return nil
    }

    private mutating func land(time: Double, id: Int32, position: Vec2, allowed: () -> Bool) -> GestureEvent? {
        let edges = layout.slideEdges(at: position)
        let corner = layout.corner(at: position)
        let tapEdge = layout.tapEdge(at: position)
        guard !edges.isEmpty || corner != nil || tapEdge != nil, allowed() else {
            phase = .ignoring
            return nil
        }
        phase = .armed(Arm(id: id, start: position, startTime: time, edges: edges, corner: corner, tapEdge: tapEdge))
        // Only a tap that would also click needs guarding; a finger held down never clicks.
        let taps = corner.map { layout.corners.contains(CornerSet($0)) } ?? false
        return .armed(tappable: taps || tapEdge != nil)
    }

    private func claimedEdge(_ arm: Arm, _ offset: Vec2) -> Edge? {
        for edge in Edge.allCases where arm.edges.contains(EdgeSet(edge)) {
            let along = abs(edge.along(offset)), across = abs(edge.across(offset))
            if along >= tuning.claimDistance, along >= across * tuning.directionRatio { return edge }
        }
        return nil
    }

    private mutating func lift(_ arm: Arm, time: Double) -> GestureEvent? {
        guard time - arm.startTime <= tuning.tapMaxDuration, arm.maxMove <= tuning.tapMaxMovement else {
            return .rejected
        }
        if let corner = arm.corner, layout.corners.contains(CornerSet(corner)) {
            if let last = lastTap, last.corner == corner,
               time - last.time <= tuning.doubleTapGap + tuning.tapMaxDuration,
               (arm.start - last.position).length <= tuning.doubleTapDistance {
                lastTap = nil
                return .doubleTap(corner)
            }
            lastTap = LastTap(corner: corner, time: time, position: arm.start)
            return nil
        }
        if let edge = arm.tapEdge {
            let at = edge.isVertical ? arm.start.y / layout.surface.y : arm.start.x / layout.surface.x
            return .tap(edge, at: min(max(at, 0), 1))
        }
        return .rejected
    }
}
