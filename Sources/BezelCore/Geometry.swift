/// A point or offset on the trackpad, in millimetres, origin at the bottom left.
public struct Vec2: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    public var length: Double { (x * x + y * y).squareRoot() }
}

public enum Edge: Int, Sendable, CaseIterable {
    case left, right, top, bottom

    public var isVertical: Bool { self == .left || self == .right }

    /// Movement along the edge: up on the side edges, rightward on the top and bottom.
    func along(_ offset: Vec2) -> Double { isVertical ? offset.y : offset.x }
    func across(_ offset: Vec2) -> Double { isVertical ? offset.x : offset.y }
}

public struct EdgeSet: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public init(_ edge: Edge) { rawValue = 1 << edge.rawValue }

    public static let left = EdgeSet(.left)
    public static let right = EdgeSet(.right)
    public static let top = EdgeSet(.top)
    public static let bottom = EdgeSet(.bottom)
    public static let all: EdgeSet = [.left, .right, .top, .bottom]
}

public enum Corner: Int, Sendable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
}

public struct CornerSet: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public init(_ corner: Corner) { rawValue = 1 << corner.rawValue }
}

/// How much of a side edge a slide may start in, measured from the bottom (or the top).
public enum ActiveArea: Int, Sendable, CaseIterable {
    case all, threeQuarters, half, quarter

    public var fraction: Double {
        switch self {
        case .all: 1
        case .threeQuarters: 0.75
        case .half: 0.5
        case .quarter: 0.25
        }
    }
}

/// Where the edge bands and corner squares sit on one device's surface.
public struct Layout: Sendable, Equatable {
    public var surface: Vec2
    public var band: Double
    public var corner: Double
    public var slideEdges: EdgeSet
    public var tapEdges: EdgeSet
    /// Corners that answer a double-tap, and those that answer a finger held on them.
    public var corners: CornerSet
    public var holdCorners: CornerSet
    public var activeArea: ActiveArea
    public var activeFromTop: Bool

    public init(
        surface: Vec2,
        band: Double = 6,
        corner: Double = 12,
        slideEdges: EdgeSet = .all,
        tapEdges: EdgeSet = [],
        corners: CornerSet = [CornerSet(.topLeft), CornerSet(.topRight)],
        holdCorners: CornerSet = [],
        activeArea: ActiveArea = .all,
        activeFromTop: Bool = false
    ) {
        self.surface = surface
        self.band = band
        self.corner = corner
        self.slideEdges = slideEdges
        self.tapEdges = tapEdges
        self.corners = corners
        self.holdCorners = holdCorners
        self.activeArea = activeArea
        self.activeFromTop = activeFromTop
    }

    public func length(of edge: Edge) -> Double { edge.isVertical ? surface.y : surface.x }

    func inBand(_ point: Vec2, _ edge: Edge) -> Bool {
        switch edge {
        case .left: point.x <= band
        case .right: point.x >= surface.x - band
        case .bottom: point.y <= band
        case .top: point.y >= surface.y - band
        }
    }

    /// Enabled slide edges whose band holds `point`.
    func slideEdges(at point: Vec2) -> EdgeSet {
        var found: EdgeSet = []
        for edge in Edge.allCases where slideEdges.contains(EdgeSet(edge)) && inBand(point, edge) {
            if edge.isVertical, !inActiveArea(point) { continue }
            found.insert(EdgeSet(edge))
        }
        return found
    }

    func tapEdge(at point: Vec2) -> Edge? {
        Edge.allCases.first { tapEdges.contains(EdgeSet($0)) && inBand(point, $0) }
    }

    /// The corner whose square holds `point`, if it answers to anything.
    func corner(at point: Vec2) -> Corner? {
        let left = point.x <= corner, right = point.x >= surface.x - corner
        let bottom = point.y <= corner, top = point.y >= surface.y - corner
        let found: Corner? = switch (left, right, top, bottom) {
        case (true, _, true, _): .topLeft
        case (_, true, true, _): .topRight
        case (true, _, _, true): .bottomLeft
        case (_, true, _, true): .bottomRight
        default: nil
        }
        guard let found, corners.union(holdCorners).contains(CornerSet(found)) else { return nil }
        return found
    }

    private func inActiveArea(_ point: Vec2) -> Bool {
        let reach = surface.y * activeArea.fraction
        return activeFromTop ? point.y >= surface.y - reach : point.y <= reach
    }
}
