import AppKit
import BezelCore

/// A part of the trackpad someone can point at.
enum TrackpadZone: Hashable {
    case edge(Edge), corner(Corner)
}

/// The trackpad, drawn from what it does now: a lit line on every edge that works, over the band
/// a slide may start in at its real width, and each corner's action where the corner is. The same
/// view is the map in the menu and the picture in Settings.
///
/// Redrawn only when something it shows changes. Fingers are layers of their own, so following
/// them moves two layers and draws nothing.
final class TrackpadMapView: NSView {
    var plan: Plan { didSet { if plan != oldValue { needsDisplay = true } } }
    var selection: TrackpadZone? { didSet { if selection != oldValue { needsDisplay = true } } }
    var sliding: Edge? { didSet { if sliding != oldValue { needsDisplay = true } } }
    var fingers: [CGPoint] = [] { didSet { if fingers != oldValue { moveFingers() } } }

    /// The built-in trackpad of a 14-inch MacBook Pro, in millimetres.
    static let surface = Vec2(142.7, 85.1)
    private static let cornerSquare = 12.0

    private let isMenu: Bool
    private var dots: [CALayer] = []

    /// For the menu: small, and only to be looked at.
    init(plan: Plan) {
        self.plan = plan
        isMenu = true
        super.init(frame: NSRect(x: 0, y: 0, width: 272, height: 166))
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(Self.description(of: plan))
    }

    /// For Settings, at any size.
    init(live plan: Plan) {
        self.plan = plan
        isMenu = false
        super.init(frame: .zero)
        wantsLayer = true
        // SwiftUI puts a labelled button over each zone.
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("built in code only") }

    /// The pad's rectangle inside `size`, and how many points make a millimetre.
    static func pad(in size: CGSize, inset: CGFloat) -> (rect: CGRect, scale: CGFloat) {
        let scale = min((size.width - 2 * inset) / surface.x, (size.height - 2 * inset) / surface.y)
        let pad = CGSize(width: surface.x * scale, height: surface.y * scale)
        return (CGRect(x: (size.width - pad.width) / 2, y: (size.height - pad.height) / 2, width: pad.width, height: pad.height), scale)
    }

    private var geometry: (rect: CGRect, scale: CGFloat) { Self.pad(in: bounds.size, inset: isMenu ? 12 : 6) }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let (pad, scale) = geometry
        let shape = NSBezierPath(roundedRect: pad, xRadius: 9 * scale, yRadius: 9 * scale)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -2), blur: isMenu ? 4 : 10, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        NSColor(white: 0.13, alpha: 1).setFill()
        shape.fill()
        context.restoreGState()
        NSGradient(starting: NSColor(white: 0.25, alpha: 1), ending: NSColor(white: 0.11, alpha: 1))?.draw(in: shape, angle: -90)

        context.saveGState()
        shape.addClip()
        for edge in Edge.allCases { drawEdge(edge, pad, scale, context) }
        context.restoreGState()
        for edge in Edge.allCases { drawLabel(edge, pad, scale) }
        for corner in Corner.allCases { drawCorner(corner, pad, scale) }

        NSColor.white.withAlphaComponent(0.16).setStroke()
        let rim = NSBezierPath(roundedRect: pad.insetBy(dx: 0.5, dy: 0.5), xRadius: 9 * scale, yRadius: 9 * scale)
        rim.lineWidth = 1
        rim.stroke()
    }

    /// How strongly a zone shows: everything but the one being changed steps back.
    private func strength(_ zone: TrackpadZone) -> CGFloat {
        let base: CGFloat = plan.rests ? 0.35 : 1
        guard let selection, selection != zone else { return base }
        return base * 0.62
    }

    private func drawEdge(_ edge: Edge, _ pad: CGRect, _ scale: CGFloat, _ context: CGContext) {
        let zone = TrackpadZone.edge(edge)
        let works = plan.job(for: edge) != .nothing
        let band = Self.band(edge, in: pad, scale: scale, settings: plan.settings)
        let isSelected = selection == zone, isSliding = sliding == edge
        if works || isSelected {
            NSColor.white.withAlphaComponent(isSliding ? 0.24 : isSelected ? 0.15 : 0.06 * strength(zone)).setFill()
            band.fill()
        }
        // The light itself, hugging the rim.
        let gap: CGFloat = isMenu ? 3 : 4, width: CGFloat = isMenu ? 2.5 : 3.5
        var line = band
        switch edge {
        case .left: line = CGRect(x: pad.minX + gap, y: band.minY, width: width, height: band.height)
        case .right: line = CGRect(x: pad.maxX - gap - width, y: band.minY, width: width, height: band.height)
        case .top: line = CGRect(x: band.minX, y: pad.maxY - gap - width, width: band.width, height: width)
        case .bottom: line = CGRect(x: band.minX, y: pad.minY + gap, width: band.width, height: width)
        }
        let ends = 14 * scale
        if edge.isVertical {
            let low = max(line.minY, pad.minY + ends), high = min(line.maxY, pad.maxY - ends)
            line = CGRect(x: line.minX, y: low, width: line.width, height: max(high - low, 8))
        } else {
            line = line.insetBy(dx: ends, dy: 0)
        }
        context.saveGState()
        if works {
            let alpha = strength(zone)
            context.setShadow(offset: .zero, blur: isSliding ? 18 : 9, color: NSColor.white.withAlphaComponent(0.7 * alpha).cgColor)
            NSColor.white.withAlphaComponent(alpha).setFill()
            NSBezierPath(roundedRect: line, xRadius: width / 2, yRadius: width / 2).fill()
        } else {
            NSColor.white.withAlphaComponent(0.13).setFill()
            NSBezierPath(roundedRect: line, xRadius: width / 2, yRadius: width / 2).fill()
        }
        context.restoreGState()
    }

    /// The strip of glass a slide may start in, as wide as it really is.
    static func band(_ edge: Edge, in pad: CGRect, scale: CGFloat, settings: Settings) -> CGRect {
        let width = settings.bandWidth * scale
        switch edge {
        case .top: return CGRect(x: pad.minX, y: pad.maxY - width, width: pad.width, height: width)
        case .bottom: return CGRect(x: pad.minX, y: pad.minY, width: pad.width, height: width)
        case .left, .right:
            let reach = pad.height * settings.activeArea.fraction
            return CGRect(x: edge == .left ? pad.minX : pad.maxX - width, y: settings.activeFromTop ? pad.maxY - reach : pad.minY,
                          width: width, height: reach)
        }
    }

    private func drawLabel(_ edge: Edge, _ pad: CGRect, _ scale: CGFloat) {
        let job = plan.job(for: edge)
        guard job != .nothing else { return }
        let colour = NSColor.white.withAlphaComponent(0.92 * strength(.edge(edge)))
        let font = NSFont.systemFont(ofSize: isMenu ? 10.5 : 12.5, weight: .semibold)
        let text = NSAttributedString(string: job.label, attributes: [.font: font, .foregroundColor: colour])
        let size = text.size()
        let icon = symbol(job.symbol, points: isMenu ? 11 : 14, colour)
        let iconSize = icon?.size ?? .zero
        let clear = plan.settings.bandWidth * scale + (isMenu ? 7 : 10)
        if edge.isVertical {
            // Symbol over name, both hugging the edge they belong to. Symbols differ in height, so each
            // gets the same room, or the names on the two sides wouldn't line up.
            let room: CGFloat = isMenu ? 14 : 18, y = pad.midY - (room + 3 + size.height) / 2
            let left = edge == .left
            text.draw(at: CGPoint(x: left ? pad.minX + clear : pad.maxX - clear - size.width, y: y))
            icon?.draw(at: CGPoint(x: left ? pad.minX + clear : pad.maxX - clear - iconSize.width,
                                   y: y + size.height + 3 + (room - iconSize.height) / 2),
                       from: .zero, operation: .sourceOver, fraction: 1)
        } else {
            let width = iconSize.width + 5 + size.width, height = max(iconSize.height, size.height)
            let y = edge == .top ? pad.maxY - clear - height : pad.minY + clear
            let x = pad.midX - width / 2
            icon?.draw(at: CGPoint(x: x, y: y + (height - iconSize.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
            text.draw(at: CGPoint(x: x + iconSize.width + 5, y: y + (height - size.height) / 2))
        }
    }

    private func drawCorner(_ corner: Corner, _ pad: CGRect, _ scale: CGFloat) {
        let zone = TrackpadZone.corner(corner)
        let taps = plan.settings.doubleTaps[corner]?.action ?? .off, held = plan.settings.holds[corner]?.action ?? .off
        let square = Self.square(corner, in: pad, scale: scale)
        let centre = CGPoint(x: square.midX, y: square.midY)
        let alpha = strength(zone)
        let radius: CGFloat = isMenu ? 9.5 : 14
        let ring = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
        if selection == zone {
            NSColor.white.withAlphaComponent(0.22).setFill()
            NSBezierPath(ovalIn: ring.insetBy(dx: -2, dy: -2)).fill()
        }
        let action = taps != .off ? taps : held
        guard action != .off else {
            NSColor.white.withAlphaComponent(0.2).setFill()
            NSBezierPath(ovalIn: CGRect(x: centre.x - 2, y: centre.y - 2, width: 4, height: 4)).fill()
            return
        }
        if held != .off {
            // A ring says the corner can be held.
            let path = NSBezierPath(ovalIn: ring)
            path.lineWidth = isMenu ? 1 : 1.5
            NSColor.white.withAlphaComponent(0.55 * alpha).setStroke()
            path.stroke()
        }
        guard let icon = symbol(action.symbol, points: isMenu ? 10 : 14, NSColor.white.withAlphaComponent(0.92 * alpha)) else { return }
        let origin = CGPoint(x: centre.x - icon.size.width / 2, y: centre.y - icon.size.height / 2)
        icon.draw(at: origin, from: .zero, operation: .sourceOver, fraction: 1)
    }

    /// A corner's square, moved a little inward so what is drawn in it clears the curve.
    static func square(_ corner: Corner, in pad: CGRect, scale: CGFloat) -> CGRect {
        let side = cornerSquare * scale, nudge = 2.2 * scale
        let left = corner == .topLeft || corner == .bottomLeft, top = corner == .topLeft || corner == .topRight
        return CGRect(x: left ? pad.minX + nudge : pad.maxX - side - nudge, y: top ? pad.maxY - side - nudge : pad.minY + nudge,
                      width: side, height: side)
    }

    private func symbol(_ name: String, points: CGFloat, _ colour: NSColor) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: points, weight: .semibold).applying(.init(paletteColors: [colour])))
    }

    // MARK: Fingers

    private func moveFingers() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let (pad, scale) = geometry
        while dots.count < fingers.count {
            let dot = Self.makeDot(diameter: 11 * scale)
            layer?.addSublayer(dot)
            dots.append(dot)
        }
        for (index, dot) in dots.enumerated() {
            dot.isHidden = index >= fingers.count
            guard index < fingers.count else { continue }
            dot.position = CGPoint(x: pad.minX + fingers[index].x * pad.width, y: pad.minY + fingers[index].y * pad.height)
        }
        CATransaction.commit()
    }

    private static func makeDot(diameter: CGFloat) -> CALayer {
        let dot = CAGradientLayer()
        dot.type = .radial
        dot.colors = [NSColor.white.withAlphaComponent(0.95).cgColor, NSColor.white.withAlphaComponent(0.55).cgColor,
                      NSColor.white.withAlphaComponent(0).cgColor]
        dot.locations = [0, 0.35, 1]
        dot.startPoint = CGPoint(x: 0.5, y: 0.5)
        dot.endPoint = CGPoint(x: 1, y: 1)
        dot.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        return dot
    }

    private static func description(of plan: Plan) -> String {
        Edge.allCases.map { "\($0.title): \(plan.job(for: $0).title)" }.joined(separator: ", ")
    }
}
