import BezelCore
import SwiftUI

/// The trackpad drawn from the current settings: lit bands where the edges
/// work, at their real width, labelled with what each does, and a dot on
/// every corner that has an action. Redrawn only when a setting changes.
struct TrackpadPreview: View {
    typealias Key = Settings.Key

    @AppStorage(Key.edgeRight.rawValue) private var edgeRight = true
    @AppStorage(Key.edgeLeft.rawValue) private var edgeLeft = true
    @AppStorage(Key.edgeTop.rawValue) private var edgeTop = true
    @AppStorage(Key.edgeBottom.rawValue) private var edgeBottom = true
    @AppStorage(Key.swapSides.rawValue) private var swapSides = false
    @AppStorage(Key.bandWidth.rawValue) private var bandWidth = 6.0
    @AppStorage(Key.enabled.rawValue) private var enabled = true
    @AppStorage(Key.cornerTopLeft.rawValue) private var topLeft = CornerAction.missionControl.rawValue
    @AppStorage(Key.cornerTopRight.rawValue) private var topRight = CornerAction.mute.rawValue
    @AppStorage(Key.cornerBottomLeft.rawValue) private var bottomLeft = CornerAction.off.rawValue
    @AppStorage(Key.cornerBottomRight.rawValue) private var bottomRight = CornerAction.off.rawValue

    /// The built-in trackpad of a 14-inch MacBook Pro, in millimetres.
    private static let surface = CGSize(width: 142.7, height: 85.1)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.surface.width, size.height / Self.surface.height)
            let pad = CGRect(x: (size.width - Self.surface.width * scale) / 2, y: (size.height - Self.surface.height * scale) / 2,
                             width: Self.surface.width * scale, height: Self.surface.height * scale)
            let shape = Path(roundedRect: pad, cornerRadius: 14 * scale, style: .continuous)
            context.fill(shape, with: .linearGradient(Gradient(colors: [Color(white: 0.26), Color(white: 0.14)]),
                                                      startPoint: CGPoint(x: pad.midX, y: pad.minY),
                                                      endPoint: CGPoint(x: pad.midX, y: pad.maxY)))
            context.stroke(shape, with: .color(.white.opacity(0.14)), lineWidth: 1)

            let band = bandWidth * scale
            for (on, rect, label) in bands(in: pad, band: band) where on {
                var glow = context
                glow.addFilter(.blur(radius: 6))
                glow.fill(Path(roundedRect: rect, cornerRadius: band / 2), with: .color(Color.white.opacity(enabled ? 0.35 : 0.1)))
                context.fill(Path(roundedRect: rect.insetBy(dx: band * 0.3, dy: band * 0.3), cornerRadius: band / 2),
                             with: .color(Color.white.opacity(enabled ? 0.95 : 0.3)))
                let text = Text(label).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.85))
                context.draw(text, at: labelPoint(for: rect, in: pad, band: band))
            }

            for (action, point) in corners(in: pad, inset: 12 * scale) where action != CornerAction.off.rawValue {
                let dot = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                var glow = context
                glow.addFilter(.blur(radius: 4))
                glow.fill(Path(ellipseIn: dot.insetBy(dx: -3, dy: -3)), with: .color(Color.white.opacity(0.5)))
                context.fill(Path(ellipseIn: dot), with: .color(.white))
            }
        }
        .frame(height: 170)
        .accessibilityElement()
        .accessibilityLabel("A picture of the trackpad showing which edges and corners are active")
    }

    private func bands(in pad: CGRect, band: Double) -> [(Bool, CGRect, String)] {
        let span = 0.72
        let vertical = pad.height * span, horizontal = pad.width * span
        return [
            (edgeRight, CGRect(x: pad.maxX - band, y: pad.midY - vertical / 2, width: band, height: vertical),
             swapSides ? "Brightness" : "Volume"),
            (edgeLeft, CGRect(x: pad.minX, y: pad.midY - vertical / 2, width: band, height: vertical),
             swapSides ? "Volume" : "Brightness"),
            (edgeTop, CGRect(x: pad.midX - horizontal / 2, y: pad.minY, width: horizontal, height: band), "Keyboard light · tabs"),
            (edgeBottom, CGRect(x: pad.midX - horizontal / 2, y: pad.maxY - band, width: horizontal, height: band), "Tracks"),
        ]
    }

    private func labelPoint(for rect: CGRect, in pad: CGRect, band: Double) -> CGPoint {
        if rect.height > rect.width {
            let inward = rect.midX > pad.midX ? -band - 30 : band + 34
            return CGPoint(x: rect.midX + inward, y: rect.midY)
        }
        let inward = rect.midY > pad.midY ? -band - 8 : band + 8
        return CGPoint(x: rect.midX, y: rect.midY + inward)
    }

    private func corners(in pad: CGRect, inset: Double) -> [(String, CGPoint)] {
        [(topLeft, CGPoint(x: pad.minX + inset, y: pad.minY + inset)),
         (topRight, CGPoint(x: pad.maxX - inset, y: pad.minY + inset)),
         (bottomLeft, CGPoint(x: pad.minX + inset, y: pad.maxY - inset)),
         (bottomRight, CGPoint(x: pad.maxX - inset, y: pad.maxY - inset))]
    }
}
