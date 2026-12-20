// Draws Bezel's app icon: a glass slab whose top and right edges light up, on an electric gradient.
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
        cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: color(0x000000, 0.4))
        cg.addPath(tilePath)
        cg.setFillColor(color(0x1a0b4a))
        cg.fillPath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(tilePath)
        cg.clip()
        // Electric violet to deep blue, lit from the top right where the edges glow.
        cg.drawLinearGradient(gradient([(0x7b3cff, 1, 0), (0x3a1fd1, 1, 0.45), (0x0b1a6e, 1, 1)]),
                              start: CGPoint(x: tile.minX, y: tile.maxY), end: CGPoint(x: tile.maxX, y: tile.minY), options: [])
        cg.drawRadialGradient(gradient([(0x37e4ff, 0.55, 0), (0x37e4ff, 0, 1)]),
                              startCenter: CGPoint(x: 790, y: 800), startRadius: 0,
                              endCenter: CGPoint(x: 790, y: 800), endRadius: 520, options: [])
        cg.drawRadialGradient(gradient([(0xff4fd8, 0.35, 0), (0xff4fd8, 0, 1)]),
                              startCenter: CGPoint(x: 180, y: 170), startRadius: 0,
                              endCenter: CGPoint(x: 180, y: 170), endRadius: 460, options: [])

        // The slab: frosted glass, not a picture of a trackpad.
        let slab = CGRect(x: 222, y: 252, width: 580, height: 500)
        let slabPath = squircle(slab, radius: 78)
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: color(0x050018, 0.45))
        cg.addPath(slabPath)
        cg.setFillColor(color(0xffffff, 0.16))
        cg.fillPath()
        cg.restoreGState()
        cg.saveGState()
        cg.addPath(slabPath)
        cg.clip()
        cg.drawLinearGradient(gradient([(0xffffff, 0.22, 0), (0xffffff, 0.03, 1)]),
                              start: CGPoint(x: 0, y: slab.maxY), end: CGPoint(x: 0, y: slab.minY), options: [])
        cg.restoreGState()
        cg.addPath(slabPath)
        cg.setStrokeColor(color(0xffffff, 0.45))
        cg.setLineWidth(6)
        cg.strokePath()

        // The lit edges: one bold bracket along the top and down the right side.
        let inset = 46.0
        let bracket = CGMutablePath()
        bracket.move(to: CGPoint(x: slab.minX + 110, y: slab.maxY - inset))
        bracket.addLine(to: CGPoint(x: slab.maxX - inset - 60, y: slab.maxY - inset))
        bracket.addQuadCurve(to: CGPoint(x: slab.maxX - inset, y: slab.maxY - inset - 60),
                             control: CGPoint(x: slab.maxX - inset, y: slab.maxY - inset))
        bracket.addLine(to: CGPoint(x: slab.maxX - inset, y: slab.minY + 110))
        cg.saveGState()
        cg.setShadow(offset: .zero, blur: 40, color: color(0x5cf2ff, 0.85))
        cg.addPath(bracket)
        cg.setLineWidth(58)
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        cg.setStrokeColor(color(0x8ff6ff))
        cg.strokePath()
        cg.restoreGState()
        cg.addPath(bracket)
        cg.setLineWidth(30)
        cg.setLineCap(.round)
        cg.setStrokeColor(color(0xffffff, 0.9))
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
