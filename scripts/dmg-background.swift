// Draws the DMG window's background: a silver gradient with the brand in black
// ink, a large faint "bezel" behind, and an arrow between the two icon slots.
// Light, because Finder draws the icon labels in black whatever the art.
//   swift scripts/dmg-background.swift <out-dir>   writes background.png and background@2x.png
// The icon slots must match the positions make-dmg.sh asks Finder for.
import AppKit
import CoreText

let size = CGSize(width: 600, height: 400)
/// Where the icons' centres land, in points from the content's top left: measured
/// from a built image, since Finder settles them 35 pt below the position it is given.
let appSlot = CGPoint(x: 150, y: 240), applicationsSlot = CGPoint(x: 450, y: 240)
/// The ink everything is drawn in.
let ink: CGFloat = 0.07

let grays = CGColorSpaceCreateDeviceGray()
func gray(_ level: CGFloat, _ alpha: CGFloat = 1) -> CGColor { CGColor(gray: level, alpha: alpha) }

func font(_ size: CGFloat, weight: NSFont.Weight = .regular, serifItalic: Bool = false) -> CTFont {
    guard serifItalic else { return NSFont.systemFont(ofSize: size, weight: weight) as CTFont }
    let base = NSFont.systemFont(ofSize: size, weight: .medium).fontDescriptor
    let serif = base.withDesign(.serif)?.withSymbolicTraits(.italic) ?? base
    return (NSFont(descriptor: serif, size: size) ?? NSFont.systemFont(ofSize: size)) as CTFont
}

/// Draws `string` centred on `x` with its baseline `y` points from the top.
@discardableResult
func text(_ cg: CGContext?, _ string: String, _ font: CTFont, x: CGFloat, y: CGFloat, alpha: CGFloat,
          tracking: CGFloat = 0, align: CGFloat = 0.5) -> CGFloat {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: gray(ink, alpha), .kern: tracking]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    guard let cg else { return width }
    cg.textPosition = CGPoint(x: x - width * align, y: size.height - y)
    CTLineDraw(line, cg)
    return width
}

func render(scale: CGFloat) -> CGImage {
    let cg = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                       bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    cg.scaleBy(x: scale, y: scale)
    let top = size.height
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: top - y) }

    // Silver, lit from the top left.
    let base = CGGradient(colorsSpace: grays, colors: [gray(0.98), gray(0.83)] as CFArray, locations: [0, 1])!
    cg.drawLinearGradient(base, start: point(0, 0), end: point(size.width * 0.4, size.height),
                          options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    let light = CGGradient(colorsSpace: grays, colors: [gray(1, 0.9), gray(1, 0)] as CFArray, locations: [0, 1])!
    cg.drawRadialGradient(light, startCenter: point(110, -40), startRadius: 0, endCenter: point(110, -40), endRadius: 420, options: [])
    cg.drawRadialGradient(light, startCenter: point(300, 240), startRadius: 0, endCenter: point(300, 240), endRadius: 170, options: [])

    // The wordmark, huge and faint, sitting on the bottom edge.
    text(cg, "bezel", font(176, weight: .semibold), x: size.width / 2, y: 412, alpha: 0.06, tracking: -7)

    // The brand at the top: the b mark, the wordmark and the signature.
    // Centred as one group: mark, wordmark, signature.
    let word = font(30, weight: .semibold), signature = font(16, serifItalic: true)
    let wordWidth = text(nil, "bezel", word, x: 0, y: 0, alpha: 1, tracking: -0.9)
    let signatureWidth = text(nil, "by Apurva", signature, x: 0, y: 0, alpha: 1)
    let markWidth: CGFloat = 26, gap: CGFloat = 10
    var x = (size.width - (markWidth + gap + wordWidth + gap + signatureWidth)) / 2
    drawMark(cg, centre: point(x + 7, 54), size: 34)
    x += markWidth + gap
    text(cg, "bezel", word, x: x, y: 66, alpha: 0.95, tracking: -0.9, align: 0)
    x += wordWidth + gap
    text(cg, "by Apurva", signature, x: x, y: 66, alpha: 0.55, align: 0)

    // The arrow: dots that brighten towards a rounded chevron.
    let from = appSlot.x + 82, to = applicationsSlot.x - 82, y = appSlot.y
    let dots = 9
    for index in 0 ..< dots {
        let t = CGFloat(index) / CGFloat(dots - 1)
        let x = from + (to - 30 - from) * t
        let r = 2.2 + 0.8 * t
        cg.addEllipse(in: CGRect(x: x - r, y: top - y - r, width: r * 2, height: r * 2))
        cg.setFillColor(gray(ink, 0.15 + 0.55 * t))
        cg.fillPath()
    }
    cg.saveGState()
    cg.setStrokeColor(gray(ink, 0.85))
    cg.setLineWidth(4)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.move(to: point(to - 16, y - 14))
    cg.addLine(to: point(to, y))
    cg.addLine(to: point(to - 16, y + 14))
    cg.strokePath()
    cg.restoreGState()

    // Above y 372: a Finder with the path bar on covers the bottom 28 pt.
    text(cg, "Drag bezel to Applications", font(13, weight: .medium), x: size.width / 2, y: 352, alpha: 0.5)
    return cg.makeImage()!
}

/// The b mark from the app icon: a rounded bowl whose left edge rises as the stem.
func drawMark(_ cg: CGContext, centre: CGPoint, size: CGFloat) {
    let s = size / 600
    let bowl = CGRect(x: centre.x - 182 * s, y: centre.y - 270 * s, width: 400 * s, height: 360 * s)
    cg.saveGState()
    cg.setStrokeColor(gray(ink, 0.95))
    cg.setLineWidth(74 * s)
    cg.setLineCap(.round)
    cg.move(to: CGPoint(x: bowl.minX, y: centre.y + 248 * s))
    cg.addLine(to: CGPoint(x: bowl.minX, y: bowl.minY + 150 * s))
    cg.strokePath()
    cg.addPath(CGPath(roundedRect: bowl, cornerWidth: 108 * s, cornerHeight: 108 * s, transform: nil))
    cg.strokePath()
    cg.restoreGState()
}

let out = CommandLine.arguments.dropFirst().first ?? "build/dmg"
try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (scale, name) in [(CGFloat(1), "background.png"), (2, "background@2x.png")] {
    let url = URL(fileURLWithPath: "\(out)/\(name)")
    let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    // 72 dpi at 1x and 144 at 2x, so tiffutil pairs them as one Retina image.
    CGImageDestinationAddImage(destination, render(scale: scale), [kCGImagePropertyDPIWidth: 72 * scale, kCGImagePropertyDPIHeight: 72 * scale] as CFDictionary)
    CGImageDestinationFinalize(destination)
}
print("wrote \(out)/background.png and background@2x.png")
