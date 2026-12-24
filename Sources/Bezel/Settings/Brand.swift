import SwiftUI

/// Bezel's look, black and white like the Mac itself: graphite, white, and
/// the lowercase wordmark with its signature.
enum Brand {
    static let ink = Color(white: 0.04)
    static let graphite = Color(white: 0.13)
    static let slate = Color(white: 0.22)
    static let light = Color.white

    static let signatureInk = LinearGradient(colors: [.white, Color(white: 0.62)], startPoint: .leading, endPoint: .trailing)

    /// New York italic, the system serif: a signature that stays legible at any size, with nothing to bundle.
    static func signature(_ size: CGFloat) -> Font { .system(size: size, weight: .medium, design: .serif).italic() }

    /// The icon from the bundle itself: the system's icon cache can lag a rebuild.
    @MainActor static var icon: NSImage { Bundle.main.image(forResource: "AppIcon") ?? NSApp.applicationIconImage }

    /// The wordmark is always lowercase: "bezel".
    static func wordmark(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .default) }
}

/// The background behind the sidebar: graphite lit softly from the top left,
/// a static mesh on macOS 15 and later, a linear gradient on 14, and flat ink
/// when Reduce Transparency is on. Nothing animates, so an open window costs no frames.
struct BrandBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            Brand.ink
        } else if #available(macOS 15, *) {
            MeshGradient(
                width: 3, height: 3,
                points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.45, 0.4], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
                colors: [Color(white: 0.42), Color(white: 0.22), Color(white: 0.12),
                         Color(white: 0.22), Color(white: 0.11), Color(white: 0.05),
                         Color(white: 0.07), Color(white: 0.04), Color(white: 0.02)]
            )
        } else {
            LinearGradient(colors: [Color(white: 0.26), Color(white: 0.08), Color(white: 0.02)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

/// The app icon, the wordmark and the signature, at the top of the sidebar.
struct BrandHeader: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: Brand.icon)
                .resizable()
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 0) {
                Text("bezel").font(Brand.wordmark(26)).tracking(-0.8).foregroundStyle(.white).fixedSize()
                Text("by Apurva").font(Brand.signature(14)).foregroundStyle(Brand.signatureInk).fixedSize()
            }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bezel, by Apurva")
    }
}

/// A pane's title and one line about it, above its settings.
struct PaneHeader: View {
    let pane: SettingsPane

    var body: some View {
        HStack(spacing: 12) {
            PaneIcon(pane: pane, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(pane.title).font(.system(size: 22, weight: .bold, design: .rounded))
                Text(pane.blurb).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 4)
    }
}

/// A pane's symbol on a tinted rounded square, as System Settings draws them.
struct PaneIcon: View {
    let pane: SettingsPane
    var size: CGFloat = 22

    var body: some View {
        Image(systemName: pane.symbol)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: [Color(white: 0.34), Color(white: 0.12)], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).strokeBorder(.white.opacity(0.12)))
    }
}

/// A line under a section. Some versions of macOS set these flush right.
struct Footnote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The detail pane's ground: neutral graphite or paper, never the wallpaper-tinted window colour.
struct PaneBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        scheme == .dark ? Color(white: 0.11) : Color(white: 0.965)
    }
}

/// The menu-bar mark: the icon's lowercase b, as a template image macOS tints.
enum MenuBarMark {
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let weight = 1.9
            let bowl = NSRect(x: 4.2, y: 2.6, width: 9.6, height: 8.6)
            let path = NSBezierPath(roundedRect: bowl, xRadius: 3.1, yRadius: 3.1)
            path.move(to: NSPoint(x: bowl.minX, y: bowl.minY + 3.5))
            path.line(to: NSPoint(x: bowl.minX, y: 15.6))
            path.lineWidth = weight
            path.lineCapStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Bezel"
        return image
    }
}
