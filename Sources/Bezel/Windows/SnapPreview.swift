import AppKit
import QuartzCore

/// The translucent rectangle that shows where a window will land.
/// One panel, made on first use; its layer glides between targets.
@MainActor
final class SnapPreview {
    static let shared = SnapPreview()

    private var panel: NSPanel?
    private let box = CALayer()

    private init() {}

    /// Shows the preview at `frame` (Accessibility's top-left coordinates), or hides it for nil.
    func show(_ frame: CGRect?) {
        guard let frame else {
            panel?.orderOut(nil)
            return
        }
        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(flip(frame)) }) ?? NSScreen.main else { return }
        let panel = panel ?? makePanel()
        let wasHidden = !panel.isVisible
        if panel.frame != screen.frame { panel.setFrame(screen.frame, display: false) }
        let local = flip(frame).offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY).insetBy(dx: 6, dy: 6)
        CATransaction.begin()
        CATransaction.setDisableActions(wasHidden)
        CATransaction.setAnimationDuration(0.16)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1))
        box.frame = local
        CATransaction.commit()
        panel.orderFrontRegardless()
    }

    private func flip(_ rect: CGRect) -> CGRect {
        let height = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let view = NSView()
        view.wantsLayer = true
        box.cornerRadius = 12
        box.cornerCurve = .continuous
        box.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
        box.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.7).cgColor
        box.borderWidth = 2
        view.layer?.addSublayer(box)
        panel.contentView = view
        self.panel = panel
        return panel
    }
}
