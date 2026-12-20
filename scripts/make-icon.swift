// Draws Bezel's app icon: a trackpad whose edges glow.
//   swift scripts/make-icon.swift    writes Resources/AppIcon.icns
import AppKit

let master = 1024.0

func draw(_ size: Double) -> Data {
    let scale = size / master
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
        guard let context = NSGraphicsContext.current?.cgContext else { return false }
        context.scaleBy(x: scale, y: scale)

        // The macOS icon grid: an 824 pt squircle inside 1024, with room for the shadow.
        let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
        let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
        context.addPath(tilePath)
        context.setFillColor(NSColor(calibratedWhite: 0.08, alpha: 1).cgColor)
        context.fillPath()
        context.restoreGState()

        context.saveGState()
        context.addPath(tilePath)
        context.clip()
        let background = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [NSColor(calibratedRed: 0.16, green: 0.17, blue: 0.21, alpha: 1).cgColor,
                     NSColor(calibratedRed: 0.05, green: 0.05, blue: 0.07, alpha: 1).cgColor] as CFArray,
            locations: [0, 1]
        )!
        context.drawLinearGradient(background, start: CGPoint(x: 0, y: tile.maxY), end: CGPoint(x: 0, y: tile.minY), options: [])

        // The trackpad.
        let pad = CGRect(x: 232, y: 300, width: 560, height: 424)
        let padPath = CGPath(roundedRect: pad, cornerWidth: 54, cornerHeight: 54, transform: nil)
        context.addPath(padPath)
        context.setFillColor(NSColor(calibratedRed: 0.22, green: 0.23, blue: 0.27, alpha: 1).cgColor)
        context.fillPath()
        context.addPath(padPath)
        context.setStrokeColor(NSColor(calibratedWhite: 1, alpha: 0.10).cgColor)
        context.setLineWidth(4)
        context.strokePath()

        // Glowing strips on the right and top edges: the controls.
        let glow = NSColor(calibratedRed: 0.36, green: 0.78, blue: 1.0, alpha: 1)
        context.setShadow(offset: .zero, blur: 36, color: glow.cgColor)
        context.setFillColor(glow.cgColor)
        let right = CGRect(x: pad.maxX - 44, y: pad.minY + 70, width: 18, height: pad.height - 140)
        context.addPath(CGPath(roundedRect: right, cornerWidth: 9, cornerHeight: 9, transform: nil))
        context.fillPath()
        let top = CGRect(x: pad.minX + 90, y: pad.maxY - 44, width: pad.width - 180, height: 18)
        context.setFillColor(glow.withAlphaComponent(0.55).cgColor)
        context.addPath(CGPath(roundedRect: top, cornerWidth: 9, cornerHeight: 9, transform: nil))
        context.fillPath()
        context.restoreGState()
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
print(iconutil.terminationStatus == 0 ? "wrote Resources/AppIcon.icns" : "iconutil failed")
