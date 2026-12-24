import CoreGraphics

public enum SnapLayout {
    /// The frame a target fills inside `visible` (a screen minus menu bar and Dock),
    /// or nil for `restore`, which goes back to wherever the window was.
    public static func frame(for target: SnapTarget, in visible: CGRect) -> CGRect? {
        let halfWidth = (visible.width / 2).rounded()
        let halfHeight = (visible.height / 2).rounded()
        let left = visible.minX, right = visible.minX + halfWidth
        // Top-left origin, as Accessibility frames are.
        let top = visible.minY, bottom = visible.minY + halfHeight
        return switch target {
        case .fill: visible
        case .left, .throwLeft: CGRect(x: left, y: top, width: halfWidth, height: visible.height)
        case .right, .throwRight: CGRect(x: right, y: top, width: visible.width - halfWidth, height: visible.height)
        case .topLeft: CGRect(x: left, y: top, width: halfWidth, height: halfHeight)
        case .topRight: CGRect(x: right, y: top, width: visible.width - halfWidth, height: halfHeight)
        case .bottomLeft: CGRect(x: left, y: bottom, width: halfWidth, height: visible.height - halfHeight)
        case .bottomRight: CGRect(x: right, y: bottom, width: visible.width - halfWidth, height: visible.height - halfHeight)
        case .restore: nil
        }
    }

    /// How many sizes a target cycles through when the same swipe repeats on a window
    /// still where bezel put it: a side goes ½ → ⅔ → ⅓, fill goes to a centred column.
    public static func steps(for target: SnapTarget) -> Int {
        switch target {
        case .left, .right: 3
        case .fill: 2
        default: 1
        }
    }

    /// The frame for the `step`th size of `target`; step 0 is `frame(for:in:)`.
    public static func frame(for target: SnapTarget, in visible: CGRect, step: Int) -> CGRect? {
        let step = step % steps(for: target)
        guard step > 0 else { return frame(for: target, in: visible) }
        switch target {
        case .left, .right:
            let width = (visible.width * (step == 1 ? 2.0 / 3 : 1.0 / 3)).rounded()
            return CGRect(x: target == .left ? visible.minX : visible.maxX - width, y: visible.minY,
                          width: width, height: visible.height)
        default:
            // An ultrawide screen centres a third, any other two thirds.
            let width = (visible.width * (visible.width / visible.height >= 2 ? 1.0 / 3 : 2.0 / 3)).rounded()
            return CGRect(x: (visible.midX - width / 2).rounded(), y: visible.minY, width: width, height: visible.height)
        }
    }

    /// The screen on the given side of `screen`: one that overlaps it vertically first, then the nearest.
    public static func neighbour(of screen: CGRect, toRight: Bool, among screens: [CGRect]) -> CGRect? {
        func rank(_ other: CGRect) -> (Int, Double) {
            let overlap = min(other.maxY, screen.maxY) - max(other.minY, screen.minY)
            return (overlap > 0 ? 0 : 1, abs(other.midX - screen.midX) + abs(other.midY - screen.midY))
        }
        return screens
            .filter { $0 != screen && (toRight ? $0.minX >= screen.midX : $0.maxX <= screen.midX) }
            .min { rank($0) < rank($1) }
    }
}
