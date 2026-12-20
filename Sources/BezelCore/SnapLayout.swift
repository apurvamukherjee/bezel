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
        case .left: CGRect(x: left, y: top, width: halfWidth, height: visible.height)
        case .right: CGRect(x: right, y: top, width: visible.width - halfWidth, height: visible.height)
        case .topLeft: CGRect(x: left, y: top, width: halfWidth, height: halfHeight)
        case .topRight: CGRect(x: right, y: top, width: visible.width - halfWidth, height: halfHeight)
        case .bottomLeft: CGRect(x: left, y: bottom, width: halfWidth, height: visible.height - halfHeight)
        case .bottomRight: CGRect(x: right, y: bottom, width: visible.width - halfWidth, height: visible.height - halfHeight)
        case .restore: nil
        }
    }
}
