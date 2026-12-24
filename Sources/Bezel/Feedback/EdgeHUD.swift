import AppKit
import BezelCore
import QuartzCore

/// The level, growing out of the screen's own edge beside the finger: slide the right edge of
/// the trackpad and the right edge of the display swells to hold the bar. It is black, like
/// the glass around the picture, so on a MacBook the bezel itself seems to move, and at the
/// top it flows out of the notch.
///
/// One panel, built on first use and reused. The swell is a shape layer the window server
/// animates; the bar's length is set with animations off, so it follows the finger exactly.
@MainActor
final class EdgeHUD {
    static let shared = EdgeHUD()

    private var panel: NSPanel?
    private let shape = CAShapeLayer()
    /// Cuts what is on the swell to its outline, so nothing shows outside it while it grows.
    private let cutout = CAShapeLayer()
    private let track = CALayer()
    private let fill = CALayer()
    private let content = NSView()
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let fade = Fade()
    /// Where the swell is now, or was last.
    private var edge = Edge.right
    private var body = Swell.Size(length: 0, depth: 0)
    private var isOut = false

    private static let closing: TimeInterval = 0.22
    /// Room around the swell for its shadow.
    private static let margin: CGFloat = 36

    private init() {}

    func show(_ content: HUD.Content, at edge: Edge, on screen: NSScreen) {
        let panel = panel ?? makePanel()
        let layout = Layout(content, edge: edge, notch: edge == .top ? screen.safeAreaInsets.top : 0)
        let frame = Self.frame(for: layout.size, at: edge, of: screen.frame)
        // Where the outline starts from: flat, unless it is already out here in some form.
        var start = Start.flat
        if panel.isVisible, edge == self.edge, screen == panel.screen {
            start = layout.size == body ? (isOut ? .settled : .retreating) : .size(body)
        }
        if panel.frame != frame { panel.setFrame(frame, display: false) }
        self.edge = edge
        body = layout.size
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arrange(content, layout)
        swell(from: start)
        CATransaction.commit()
        isOut = true
        panel.orderFrontRegardless()
        fade.after(content.visibleFor) { [weak self] in self?.retract() }
    }

    /// Goes a moment after the finger has.
    func letGo() { fade.after(HUD.afterLift) { [weak self] in self?.retract() } }

    // MARK: Contents

    private func arrange(_ content: HUD.Content, _ layout: Layout) {
        guard let view = panel?.contentView else { return }
        shape.frame = view.bounds
        cutout.frame = view.bounds
        self.content.frame = view.bounds
        icon.image = content.image(.init(pointSize: layout.symbolSize, weight: .medium))
        icon.frame = place(layout.icon, layout)
        label.stringValue = content.text
        label.isHidden = layout.label == nil
        if let rect = layout.label { label.frame = place(rect, layout) }
        let named = content.level == nil
        label.font = named ? .systemFont(ofSize: 13, weight: .semibold) : .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        label.textColor = named ? .white : .white.withAlphaComponent(0.7)
        label.alignment = named ? .left : .center
        track.isHidden = layout.bar == nil
        if let bar = layout.bar, let level = content.level {
            track.frame = place(bar, layout)
            let upright = layout.edge.isVertical
            fill.frame = CGRect(x: 0, y: 0, width: upright ? track.bounds.width : track.bounds.width * level,
                                height: upright ? track.bounds.height * level : track.bounds.height)
        }
    }

    /// From a swell's own box, whose bottom left is where its body starts, to the panel.
    private func place(_ rect: CGRect, _ layout: Layout) -> CGRect {
        guard let bounds = panel?.contentView?.bounds else { return rect }
        let origin = switch layout.edge {
        case .right: CGPoint(x: bounds.maxX - layout.size.depth, y: bounds.midY - layout.size.length / 2)
        case .left: CGPoint(x: 0, y: bounds.midY - layout.size.length / 2)
        case .top: CGPoint(x: bounds.midX - layout.size.length / 2, y: bounds.maxY - layout.size.depth)
        case .bottom: CGPoint(x: bounds.midX - layout.size.length / 2, y: 0)
        }
        return rect.offsetBy(dx: origin.x, dy: origin.y)
    }

    // MARK: Motion

    private enum Start {
        case flat, retreating, settled
        case size(Swell.Size)
    }

    private var isCalm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func swell(from start: Start) {
        let old: CGPath? = switch start {
        case .settled: nil
        case .flat: Swell.path(body.flat, at: edge, in: shape.bounds)
        // Caught on its way back, it turns round from where it is.
        case .retreating: shape.presentation()?.path ?? shape.path
        case .size(let size): Swell.path(size, at: edge, in: shape.bounds)
        }
        guard let old else { return }
        shape.opacity = 1
        let spring = CASpringAnimation(perceptualDuration: 0.36, bounce: 0.2)
        morph(from: old, to: Swell.path(body, at: edge, in: shape.bounds), spring)
        if case .size = start, isOut { return }
        fade(in: true, content.layer, after: isCalm ? 0 : 0.05)
        if isCalm { fade(in: true, shape, after: 0) }
    }

    private func retract() {
        guard isOut else { return }
        isOut = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fade(in: false, content.layer, after: 0)
        if isCalm {
            fade(in: false, shape, after: 0)
        } else {
            let close = CABasicAnimation()
            close.duration = Self.closing
            close.timingFunction = CAMediaTimingFunction(name: .easeIn)
            morph(from: shape.presentation()?.path ?? shape.path, to: Swell.path(body.flat, at: edge, in: shape.bounds), close)
        }
        CATransaction.commit()
        fade.after(Self.closing) { [weak self] in self?.panel?.orderOut(nil) }
    }

    private func morph(from old: CGPath?, to new: CGPath, _ animation: CABasicAnimation) {
        animation.keyPath = "path"
        animation.fromValue = old
        animation.toValue = new
        for layer in [shape, cutout] {
            layer.path = new
            if !isCalm { layer.add(animation, forKey: "path") }
        }
    }

    private func fade(in appears: Bool, _ layer: CALayer?, after delay: TimeInterval) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = appears ? 0 : 1
        fade.toValue = appears ? 1 : 0
        fade.duration = appears ? 0.16 : 0.12
        fade.beginTime = CACurrentMediaTime() + delay
        fade.fillMode = .backwards
        layer?.opacity = appears ? 1 : 0
        layer?.add(fade, forKey: "fade")
    }

    // MARK: Panel

    private static func frame(for size: Swell.Size, at edge: Edge, of screen: CGRect) -> CGRect {
        let long = size.length + 2 * (Swell.ear + margin), deep = size.depth + margin
        let frame = switch edge {
        case .right: CGRect(x: screen.maxX - deep, y: screen.midY - long / 2, width: deep, height: long)
        case .left: CGRect(x: screen.minX, y: screen.midY - long / 2, width: deep, height: long)
        case .top: CGRect(x: screen.midX - long / 2, y: screen.maxY - deep, width: long, height: deep)
        case .bottom: CGRect(x: screen.midX - long / 2, y: screen.minY, width: long, height: deep)
        }
        return frame.integral
    }

    private func makePanel() -> NSPanel {
        // Over the menu bar and the Dock, both of which an edge can run under.
        let panel = NSPanel.overlay(level: .screenSaver)
        // Black in Light and Dark alike, as the display's own border is.
        panel.appearance = NSAppearance(named: .darkAqua)
        let view = NSView()
        view.wantsLayer = true
        shape.fillColor = .black
        shape.strokeColor = NSColor.white.withAlphaComponent(0.1).cgColor
        shape.lineWidth = 0.5
        shape.shadowOpacity = 0.35
        shape.shadowRadius = 14
        shape.shadowOffset = .zero
        view.layer?.addSublayer(shape)
        content.wantsLayer = true
        content.layer?.mask = cutout
        track.backgroundColor = NSColor.white.withAlphaComponent(0.2).cgColor
        track.cornerRadius = Layout.barWidth / 2
        track.masksToBounds = true
        fill.backgroundColor = .white
        track.addSublayer(fill)
        content.layer?.addSublayer(track)
        icon.contentTintColor = .white
        icon.imageScaling = .scaleNone
        label.lineBreakMode = .byTruncatingTail
        for subview in [icon, label] as [NSView] { content.addSubview(subview) }
        view.addSubview(content)
        panel.contentView = view
        self.panel = panel
        return panel
    }

    // MARK: Layout

    /// Where the parts sit in a swell's own box: `length` along the screen's edge, `depth` out from it.
    private struct Layout {
        static let barWidth: CGFloat = 8

        let edge: Edge
        let size: Swell.Size
        let icon: CGRect
        var bar: CGRect?
        var label: CGRect?
        let symbolSize: CGFloat

        init(_ content: HUD.Content, edge: Edge, notch: CGFloat) {
            self.edge = edge
            if edge.isVertical {
                symbolSize = 17
                if content.level == nil {
                    // Words don't fit upright; the symbol says enough.
                    size = Swell.Size(length: 72, depth: 52)
                    icon = CGRect(x: 0, y: 0, width: 52, height: 72)
                    return
                }
                size = Swell.Size(length: 236, depth: 52)
                // The bar and symbol sit a little inward, clear of the curve at the screen's edge.
                icon = CGRect(x: 0, y: 14, width: 52, height: 26)
                bar = CGRect(x: 26 - Self.barWidth / 2, y: 50, width: Self.barWidth, height: 146)
                label = CGRect(x: 2, y: 204, width: 48, height: 16)
                return
            }
            // A notch is already black, so the swell starts under it and only what hangs below is seen.
            let depth: CGFloat = 46
            symbolSize = 16
            if content.level == nil {
                let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
                let text = min((content.text as NSString).size(withAttributes: [.font: font]).width.rounded(.up) + 6, 360)
                size = Swell.Size(length: max(18 + 26 + 8 + text + 18, notch > 0 ? 220 : 0), depth: depth + notch)
                let start = (size.length - (26 + 8 + text)) / 2
                icon = CGRect(x: start, y: 10, width: 26, height: 26)
                label = CGRect(x: start + 34, y: 14, width: text, height: 18)
            } else {
                size = Swell.Size(length: 312, depth: depth + notch)
                icon = CGRect(x: 14, y: 10, width: 28, height: 26)
                bar = CGRect(x: 52, y: 23 - Self.barWidth / 2, width: 196, height: Self.barWidth)
                label = CGRect(x: 254, y: 15, width: 48, height: 16)
            }
        }
    }
}

/// The outline of the screen's edge pushed inward: straight sides that flare into the edge,
/// so it reads as one piece with it.
enum Swell {
    /// How far the flare runs along the screen's edge on each side.
    static let ear: CGFloat = 16
    private static let corner: CGFloat = 22

    struct Size: Equatable {
        var length: CGFloat
        var depth: CGFloat

        /// Before it has come out: a shorter stretch of edge, no depth at all.
        var flat: Size { Size(length: length * 0.55, depth: 0) }
    }

    /// Every size gives the same number of points, so Core Animation can morph one into another.
    static func path(_ size: Size, at edge: Edge, in bounds: CGRect) -> CGPath {
        let half = size.length / 2
        let ear = min(Self.ear, size.depth / 2), corner = min(Self.corner, size.depth / 2)
        /// `along` the edge from its middle, and `out` from it.
        func at(_ along: CGFloat, _ out: CGFloat) -> CGPoint {
            switch edge {
            case .right: CGPoint(x: bounds.maxX - out, y: bounds.midY + along)
            case .left: CGPoint(x: bounds.minX + out, y: bounds.midY + along)
            case .top: CGPoint(x: bounds.midX + along, y: bounds.maxY - out)
            case .bottom: CGPoint(x: bounds.midX + along, y: bounds.minY + out)
            }
        }
        // Starting just off screen hides the outline where the swell meets the edge.
        let off: CGFloat = -2
        let path = CGMutablePath()
        path.move(to: at(-half - ear, off))
        path.addLine(to: at(-half - ear, 0))
        path.addCurve(to: at(-half, ear), control1: at(-half - ear * 0.35, 0), control2: at(-half, ear * 0.35))
        path.addLine(to: at(-half, size.depth - corner))
        path.addCurve(to: at(-half + corner, size.depth), control1: at(-half, size.depth - corner * 0.35),
                      control2: at(-half + corner * 0.35, size.depth))
        path.addLine(to: at(half - corner, size.depth))
        path.addCurve(to: at(half, size.depth - corner), control1: at(half - corner * 0.35, size.depth),
                      control2: at(half, size.depth - corner * 0.35))
        path.addLine(to: at(half, ear))
        path.addCurve(to: at(half + ear, 0), control1: at(half, ear * 0.35), control2: at(half + ear * 0.35, 0))
        path.addLine(to: at(half + ear, off))
        path.closeSubpath()
        return path
    }
}
