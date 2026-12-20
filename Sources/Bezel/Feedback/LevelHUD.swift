import AppKit
import QuartzCore

/// Bezel's own level display, for the controls macOS draws no HUD for:
/// external monitors, dimming below zero and the microphone.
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
    private var hide: DispatchWorkItem?

    private static let size = NSSize(width: 252, height: 50)
    private static let barWidth: CGFloat = 150
    private static let visibleFor: TimeInterval = 1.3

    private init() {}

    /// Shows `level` (0…1) with `symbol` on `screen`; `text` replaces the percentage.
    /// With no level, the HUD is a name only, such as the sound output just picked.
    func show(_ level: Double?, symbol: String, on screen: NSScreen?, text: String? = nil) {
        let panel = panel ?? makePanel()
        let screen = screen ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.maxX - Self.size.width - 12, y: frame.maxY - Self.size.height - 10))
        }
        if icon.image?.name() != symbol {
            icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            icon.image?.setName(symbol)
        }
        let named = level == nil
        bar.isHidden = named
        label.frame = named ? NSRect(x: 50, y: 15, width: Self.size.width - 66, height: 18)
            : NSRect(x: 50 + Self.barWidth + 6, y: 15, width: 40, height: 18)
        label.alignment = named ? .left : .right
        label.font = named ? .systemFont(ofSize: 13, weight: .medium) : .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        label.textColor = named ? .labelColor : .secondaryLabelColor
        let clamped = min(max(level ?? 1, 0), 1)
        label.stringValue = text ?? "\(Int((clamped * 100).rounded())) %"
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fill.frame.size.width = Self.barWidth * clamped
        CATransaction.commit()

        if !panel.isVisible || panel.alphaValue < 1 { pop(panel) }
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        hide?.cancel()
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.fadeOut() } }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.visibleFor, execute: work)
    }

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
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.size))
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = Self.size.height / 2
        background.layer?.cornerCurve = .continuous
        background.layer?.masksToBounds = true

        icon.frame = NSRect(x: 16, y: 13, width: 24, height: 24)
        icon.symbolConfiguration = .init(pointSize: 17, weight: .medium)
        icon.contentTintColor = .labelColor

        bar.frame = NSRect(x: 50, y: (Self.size.height - 6) / 2, width: Self.barWidth, height: 6)
        bar.wantsLayer = true
        track.frame = bar.bounds
        track.cornerRadius = 3
        track.backgroundColor = NSColor.labelColor.withAlphaComponent(0.18).cgColor
        fill.frame = NSRect(x: 0, y: 0, width: 0, height: 6)
        fill.cornerRadius = 3
        fill.backgroundColor = NSColor.labelColor.cgColor
        bar.layer?.addSublayer(track)
        bar.layer?.addSublayer(fill)

        label.lineBreakMode = .byTruncatingTail

        for view in [icon, bar, label] as [NSView] { background.addSubview(view) }
        panel.contentView = background
        self.panel = panel
        return panel
    }
}
