// Draws Bezel's app icon: a lowercase b built from a bezel, white on graphite.
//   swift scripts/make-icon.swift    writes Resources/AppIcon.icns and Resources/AppIcon.png
import AppKit

let master = 1024.0

/// A continuous-corner rectangle: Apple's squircle, close enough to the system mask that the
/// edge never shows a seam.
func squircle(_ rect: CGRect, radius: Double) -> CGPath {
    let path = CGMutablePath()
    let r = min(radius, min(rect.width, rect.height) / 2)
    // Control points pulled in from a plain arc give the smooth curvature onset.
    let k = 0.5523 * 1.28
    let (x0, y0, x1, y1) = (rect.minX, rect.minY, rect.maxX, rect.maxY)
    path.move(to: CGPoint(x: x0 + r * 1.28, y: y0))
    path.addLine(to: CGPoint(x: x1 - r * 1.28, y: y0))
    path.addCurve(to: CGPoint(x: x1, y: y0 + r * 1.28),
                  control1: CGPoint(x: x1 - r * 1.28 + r * k, y: y0), control2: CGPoint(x: x1, y: y0 + r * 1.28 - r * k))
    path.addLine(to: CGPoint(x: x1, y: y1 - r * 1.28))
    path.addCurve(to: CGPoint(x: x1 - r * 1.28, y: y1),
                  control1: CGPoint(x: x1, y: y1 - r * 1.28 + r * k), control2: CGPoint(x: x1 - r * 1.28 + r * k, y: y1))
    path.addLine(to: CGPoint(x: x0 + r * 1.28, y: y1))
    path.addCurve(to: CGPoint(x: x0, y: y1 - r * 1.28),
                  control1: CGPoint(x: x0 + r * 1.28 - r * k, y: y1), control2: CGPoint(x: x0, y: y1 - r * 1.28 + r * k))
    path.addLine(to: CGPoint(x: x0, y: y0 + r * 1.28))
    path.addCurve(to: CGPoint(x: x0 + r * 1.28, y: y0),
                  control1: CGPoint(x: x0, y: y0 + r * 1.28 - r * k), control2: CGPoint(x: x0 + r * 1.28 - r * k, y: y0))
    path.closeSubpath()
    return path
}

func color(_ hex: UInt32, _ alpha: Double = 1) -> CGColor {
    CGColor(srgbRed: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ stops: [(UInt32, Double, Double)]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
               colors: stops.map { color($0.0, $0.1) } as CFArray,
               locations: stops.map { CGFloat($0.2) })!
}

func draw(_ size: Double) -> Data {
    let scale = size / master
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
        guard let cg = NSGraphicsContext.current?.cgContext else { return false }
        cg.scaleBy(x: scale, y: scale)

        // The macOS grid: an 824 pt tile inside 1024, with room for the shadow.
        let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
        let tilePath = squircle(tile, radius: 150)
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: color(0x000000, 0.45))
        cg.addPath(tilePath)
        cg.setFillColor(color(0x0b0b0c))
        cg.fillPath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(tilePath)
        cg.clip()
        // Graphite, lit softly from the top left like brushed glass.
        cg.drawLinearGradient(gradient([(0x2c2c2e, 1, 0), (0x161617, 1, 0.55), (0x050505, 1, 1)]),
                              start: CGPoint(x: tile.minX, y: tile.maxY), end: CGPoint(x: tile.maxX, y: tile.minY), options: [])
        cg.drawRadialGradient(gradient([(0xffffff, 0.10, 0), (0xffffff, 0, 1)]),
                              startCenter: CGPoint(x: 260, y: 860), startRadius: 0,
                              endCenter: CGPoint(x: 260, y: 860), endRadius: 560, options: [])
        cg.restoreGState()
        cg.addPath(squircle(tile.insetBy(dx: 2, dy: 2), radius: 148))
        cg.setStrokeColor(color(0xffffff, 0.10))
        cg.setLineWidth(4)
        cg.strokePath()

        // The mark: a lowercase b whose bowl is a bezel, a rounded frame, and whose
        // stem is that frame's left edge carried up.
        let weight = 74.0
        let bowl = CGRect(x: 318, y: 262, width: 400, height: 360)
        let mark = CGMutablePath()
        mark.addPath(squircle(bowl, radius: 108))
        mark.move(to: CGPoint(x: bowl.minX, y: bowl.minY + 150))
        mark.addLine(to: CGPoint(x: bowl.minX, y: 780))
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 24, color: color(0x000000, 0.6))
        cg.addPath(mark)
        cg.setLineWidth(weight)
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        cg.setStrokeColor(color(0xffffff))
        cg.strokePath()
        cg.restoreGState()
        return true
    }
    let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
    return rep.representation(using: .png, properties: [:])!
}

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Bezel.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try draw(Double(points)).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try draw(Double(points * 2)).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
try FileManager.default.createDirectory(at: URL(fileURLWithPath: "Resources"), withIntermediateDirectories: true)
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
try draw(512).write(to: URL(fileURLWithPath: "Resources/AppIcon.png"))
try draw(32).write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("bezel-icon-32.png"))
print(iconutil.terminationStatus == 0 ? "wrote Resources/AppIcon.icns" : "iconutil failed")
