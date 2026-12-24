import Foundation

/// Where a window goes when a two-finger swipe on its title bar ends.
public enum SnapTarget: Sendable, Equatable, CaseIterable {
    case fill, left, right, topLeft, topRight, bottomLeft, bottomRight, restore
    /// A long sideways swipe: to the display on that side.
    case throwLeft, throwRight
}

public enum SwipeEvent: Equatable, Sendable {
    /// Two fingers started moving together. The app checks what is under the pointer.
    case began
    /// The swipe now points at a different target, or at none.
    case changed(SnapTarget?)
    case ended(SnapTarget?)
    case cancelled
}

/// Two fingers moving together, read from their midpoint. Pure and allocation-free.
public struct SwipeRecognizer: Sendable {
    /// Movement before a swipe begins, and before it points anywhere, in mm.
    public var startDistance = 4.0
    public var targetDistance = 10.0
    // shortcut: 28 mm is a starting value; tune on hardware if throws come by accident.
    /// A sideways swipe past this throws the window to the next display, in mm.
    public var throwDistance = 28.0

    private enum Phase {
        case idle
        case ignoring
        case tracking(start: Vec2)
        case swiping(start: Vec2, target: SnapTarget?)
    }

    private var phase = Phase.idle

    public init() {}

    public mutating func frame(touching: Int, midpoint: Vec2) -> SwipeEvent? {
        switch phase {
        case .idle:
            if touching == 2 { phase = .tracking(start: midpoint) } else if touching > 2 { phase = .ignoring }
            return nil
        case .ignoring:
            if touching == 0 { phase = .idle }
            return nil
        case .tracking(let start):
            guard touching == 2 else {
                phase = touching == 0 ? .idle : .ignoring
                return nil
            }
            guard (midpoint - start).length >= startDistance else { return nil }
            phase = .swiping(start: start, target: nil)
            return .began
        case .swiping(let start, let target):
            switch touching {
            case 2:
                let now = Self.target(for: midpoint - start, beyond: targetDistance, throwBeyond: throwDistance)
                phase = .swiping(start: start, target: now)
                return now == target ? nil : .changed(now)
            case 0, 1:
                // Two fingers seldom lift in the same frame; the first lift ends the swipe.
                phase = touching == 0 ? .idle : .ignoring
                return .ended(target)
            default:
                phase = .ignoring
                return .cancelled
            }
        }
    }

    /// The eight directions, 45° each, centred on right, up-right, up and so on;
    /// left and right have an outer ring that throws.
    static func target(for offset: Vec2, beyond distance: Double, throwBeyond: Double = .infinity) -> SnapTarget? {
        guard offset.length >= distance else { return nil }
        let degrees = atan2(offset.y, offset.x) * 180 / .pi
        let sector = Int(((degrees + 360 + 22.5).truncatingRemainder(dividingBy: 360)) / 45)
        let targets: [SnapTarget] = [.right, .topRight, .fill, .topLeft, .left, .bottomLeft, .restore, .bottomRight]
        let target = targets[sector]
        guard offset.length >= throwBeyond else { return target }
        return target == .right ? .throwRight : target == .left ? .throwLeft : target
    }
}
