import AppKit
import CoreAudio
// Lab only.  dark 0|1   size   modes   hidpi <width>   wallpaper <file>
let args = CommandLine.arguments
func arg(_ i: Int) -> String { args.count > i ? args[i] : "" }
switch arg(1) {
case "dark":
    let h = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    unsafeBitCast(dlsym(h, "SLSSetAppearanceThemeLegacy"), to: (@convention(c) (Bool) -> Void).self)(arg(2) == "1")
case "size": print(NSScreen.main?.frame ?? .zero, NSScreen.main?.backingScaleFactor ?? 0)
case "modes", "hidpi":
    let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
    let modes = CGDisplayCopyAllDisplayModes(CGMainDisplayID(), options) as? [CGDisplayMode] ?? []
    if arg(1) == "modes" { for m in modes { print("\(m.width)x\(m.height) pixels \(m.pixelWidth)x\(m.pixelHeight)") }; break }
    guard let m = modes.filter({ $0.pixelWidth == 2 * $0.width && $0.width <= Int(arg(2))! }).max(by: { $0.width < $1.width }) else { print("no hidpi"); break }
    var c: CGDisplayConfigRef?
    CGBeginDisplayConfiguration(&c); CGConfigureDisplayWithDisplayMode(c, CGMainDisplayID(), m, nil)
    print("hidpi", m.width, m.height, CGCompleteDisplayConfiguration(c, .permanently).rawValue)
case "wallpaper":
    // Drawn here: a soft grey-blue light, so nothing of Apple's ends up in the pictures.
    let size = CGSize(width: 2880, height: 1800)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: 2880, height: 1800, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    func c(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: [c(0.78, 0.82, 0.88), c(0.42, 0.48, 0.58)] as CFArray, locations: nil)!,
                           start: CGPoint(x: 0, y: size.height), end: CGPoint(x: size.width, y: 0), options: [])
    for (x, y, r, col) in [(500.0, 1500.0, 1300.0, c(0.95, 0.93, 0.9, 0.75)), (2500, 1200, 1100, c(0.62, 0.68, 0.78, 0.8)), (1500, 100, 1200, c(0.3, 0.35, 0.45, 0.7))] {
        ctx.drawRadialGradient(CGGradient(colorsSpace: space, colors: [col, col.copy(alpha: 0)!] as CFArray, locations: nil)!,
                               startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
    }
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let url = URL(fileURLWithPath: arg(2))
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    for s in NSScreen.screens { try? NSWorkspace.shared.setDesktopImageURL(url, for: s, options: [:]) }
case "muted":
    var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
    var id = AudioObjectID(0), n = UInt32(4)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &id)
    var m = UInt32(9); n = 4
    var b = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioObjectPropertyScopeInput, mElement: 0)
    AudioObjectGetPropertyData(id, &b, 0, nil, &n, &m); print(m)
case "backdrop": // the picture as a window at desktop level, where macOS shows no wallpaper of its own
    let app = NSApplication.shared; app.setActivationPolicy(.accessory)
    let f = NSScreen.screens.first!.frame
    let w = NSWindow(contentRect: f, styleMask: .borderless, backing: .buffered, defer: false)
    w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1); w.collectionBehavior = [.canJoinAllSpaces, .stationary]
    w.ignoresMouseEvents = true
    let v = NSImageView(frame: f); v.image = NSImage(contentsOfFile: arg(2)); v.imageScaling = .scaleAxesIndependently
    w.contentView = v; w.orderFrontRegardless(); app.run()
case "front": // the frontmost window of an app, as "<w>x<h> <x>,<y>"
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    if let w = list.first(where: { ($0[kCGWindowOwnerName as String] as? String) == arg(2) && ($0[kCGWindowLayer as String] as? Int) == 0 }),
       let b = w[kCGWindowBounds as String] as? [String: Double] {
        print("\(Int(b["Width"]!))x\(Int(b["Height"]!)) \(Int(b["X"]!)),\(Int(b["Y"]!))")
    }
case "click":
    let p = CGPoint(x: Double(arg(2))!, y: Double(arg(3))!)
    for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap); usleep(80_000)
    }
    CGWarpMouseCursorPosition(CGPoint(x: 5, y: 700))
default: break
}
