import AppKit
import QuartzCore

/// A pill where macOS puts its own level display, for what macOS draws nothing for:
/// external monitors, dimming below zero, the microphone and a few words now and then.
///
/// One panel, built on first use and reused. The bar is a layer whose width
/// is set with animations off, so it follows the finger exactly; only the
/// fade-out is animated, by the window server.
@MainActor
final class LevelHUD {
    static let shared = LevelHUD()

    private var panel: NSPanel?
    private let fill = CALayer()
    private let track = CALayer()
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let bar = NSView()
    private let fade = Fade()

    private static let size = NSSize(width: 252, height: 50)
    private static let barWidth: CGFloat = 150

    /// A mask rather than a corner radius, because the window's shadow follows only a mask.
    private static let outline: NSImage = {
        let radius = size.height / 2
        let image = NSImage(size: NSSize(width: size.height + 1, height: size.height), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: 0, left: radius, bottom: 0, right: radius)
        image.resizingMode = .stretch
        return image
    }()

    private init() {}

    /// Without a level, the pill is a name only, such as the sound output just picked.
    func show(_ content: HUD.Content, on screen: NSScreen) {
        let panel = panel ?? makePanel()
        let named = content.level == nil
        label.font = named ? .systemFont(ofSize: 13, weight: .medium) : .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        label.alignment = named ? .left : .right
        label.stringValue = content.text
        label.textColor = named ? .labelColor : .secondaryLabelColor
        // Long names widen the pill rather than lose their end.
        let width = named ? min(max(label.intrinsicContentSize.width + 72, Self.size.width), 420) : Self.size.width
        let frame = screen.visibleFrame
        panel.setFrame(NSRect(x: frame.maxX - width - 12, y: frame.maxY - Self.size.height - 10, width: width, height: Self.size.height),
                       display: false)
        icon.image = content.image(.init(pointSize: 17, weight: .medium))
        bar.isHidden = named
        label.frame = named ? NSRect(x: 50, y: 15, width: width - 66, height: 18)
            : NSRect(x: 50 + Self.barWidth + 6, y: 15, width: 40, height: 18)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Layer colours don't follow Light and Dark by themselves.
        panel.effectiveAppearance.performAsCurrentDrawingAppearance {
            track.backgroundColor = NSColor.labelColor.withAlphaComponent(0.18).cgColor
            fill.backgroundColor = NSColor.labelColor.cgColor
        }
        fill.frame.size.width = Self.barWidth * (content.level ?? 1)
        CATransaction.commit()

        if !panel.isVisible || panel.alphaValue < 1 { pop(panel) }
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        panel.invalidateShadow()
        fade.after(content.visibleFor) { [weak self] in self?.fadeOut() }
    }

    /// Goes a moment after the finger has.
    func letGo() { fade.after(HUD.afterLift) { [weak self] in self?.fadeOut() } }

    /// A small spring as the HUD appears; the window server runs it, so it costs bezel nothing.
    private func pop(_ panel: NSPanel) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let layer = panel.contentView?.layer else { return }
        let spring = CASpringAnimation(perceptualDuration: 0.32, bounce: 0.18)
        spring.keyPath = "transform"
        // AppKit anchors a view's layer at its corner, so scale about the centre by hand.
        let centre = CGPoint(x: layer.bounds.midX, y: layer.bounds.midY)
        var start = CATransform3DMakeTranslation(centre.x, centre.y, 0)
        start = CATransform3DScale(start, 0.9, 0.9, 1)
        start = CATransform3DTranslate(start, -centre.x, -centre.y, 0)
        spring.fromValue = NSValue(caTransform3D: start)
        spring.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        layer.add(spring, forKey: "pop")
    }

    private func fadeOut() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { if panel.alphaValue == 0 { panel.orderOut(nil) } }
        })
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel.overlay(level: .statusBar)
        panel.setContentSize(Self.size)
        panel.hasShadow = true

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.size))
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.maskImage = Self.outline

        icon.frame = NSRect(x: 16, y: 13, width: 24, height: 24)
        icon.contentTintColor = .labelColor

        bar.frame = NSRect(x: 50, y: (Self.size.height - 6) / 2, width: Self.barWidth, height: 6)
        bar.wantsLayer = true
        track.frame = bar.bounds
        track.cornerRadius = 3
        fill.frame = NSRect(x: 0, y: 0, width: 0, height: 6)
        fill.cornerRadius = 3
        bar.layer?.addSublayer(track)
        bar.layer?.addSublayer(fill)

        label.lineBreakMode = .byTruncatingTail

        for view in [icon, bar, label] as [NSView] { background.addSubview(view) }
        panel.contentView = background
        self.panel = panel
        return panel
    }
}
