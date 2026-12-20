// Renders Bezel's promo film frame by frame with Core Graphics and hands the
// frames to ffmpeg: build/bezel-promo.mp4 (1080p) and docs/promo.gif (a teaser).
//   swift scripts/make-promo.swift        needs ffmpeg on PATH
import AppKit
import CoreText

let width = 1920, height = 1080, fps = 30
let duration = 27.0
let frames = Int(duration * Double(fps))

// MARK: - Timing

func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
/// Progress of `t` through [start, end], clamped to 0...1.
func span(_ t: Double, _ start: Double, _ end: Double) -> Double { clamp((t - start) / (end - start)) }
func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
func easeInOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
/// Overshoots a little and settles, like a spring with some bounce.
func easeBack(_ x: Double) -> Double { let c = 1.7; return 1 + (c + 1) * pow(x - 1, 3) + c * pow(x - 1, 2) }
/// Fades in over `fade` after `start` and out over `fade` before `end`.
func window(_ t: Double, _ start: Double, _ end: Double, fade: Double = 0.35) -> Double {
    min(easeOut(span(t, start, start + fade)), 1 - easeInOut(span(t, end - fade, end)))
}
func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }

// MARK: - Drawing helpers

func white(_ alpha: Double) -> CGColor { CGColor(gray: 1, alpha: alpha) }
func gray(_ level: Double, _ alpha: Double = 1) -> CGColor { CGColor(gray: level, alpha: alpha) }

enum Face { case display(NSFont.Weight), signature }

func font(_ face: Face, _ size: Double) -> CTFont {
    switch face {
    case .display(let weight): NSFont.systemFont(ofSize: size, weight: weight) as CTFont
    case .signature: CTFontCreateWithName("SnellRoundhand-Bold" as CFString, size, nil)
    }
}

/// Draws a line of text. `align` 0 is left, 0.5 centre, 1 right; `y` is the baseline.
@discardableResult
func text(_ cg: CGContext, _ string: String, _ face: Face, _ size: Double, x: Double, y: Double,
          alpha: Double = 1, align: Double = 0, tracking: Double = 0, color: Double = 1) -> Double {
    guard alpha > 0.001 else { return 0 }
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font(face, size), .foregroundColor: gray(color, alpha), .kern: tracking,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    cg.textPosition = CGPoint(x: x - width * align, y: y)
    CTLineDraw(line, cg)
    return width
}

func textWidth(_ string: String, _ face: Face, _ size: Double, tracking: Double = 0) -> Double {
    let attributes: [NSAttributedString.Key: Any] = [.font: font(face, size), .kern: tracking]
    return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes)), nil, nil, nil)
}

/// The b mark: a rounded frame for the bowl, its left edge carried up as the stem.
/// `progress` draws it on stroke by stroke.
func mark(_ cg: CGContext, centre: CGPoint, size: Double, progress: Double, alpha: Double = 1) {
    guard progress > 0, alpha > 0 else { return }
    let s = size / 600
    let bowl = CGRect(x: centre.x - 182 * s, y: centre.y - 270 * s, width: 400 * s, height: 360 * s)
    cg.saveGState()
    cg.setLineWidth(74 * s)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.setStrokeColor(white(alpha))
    // The stem first, falling from the top.
    let stemTop = centre.y + 248 * s, stemBottom = bowl.minY + 150 * s
    let stem = easeInOut(span(progress, 0, 0.4))
    cg.move(to: CGPoint(x: bowl.minX, y: stemTop))
    cg.addLine(to: CGPoint(x: bowl.minX, y: mix(stemTop, stemBottom, stem)))
    cg.strokePath()
    // Then the bowl, traced round from where the stem meets it.
    let bowlProgress = easeInOut(span(progress, 0.3, 1))
    if bowlProgress > 0 {
        let path = CGPath(roundedRect: bowl, cornerWidth: 108 * s, cornerHeight: 108 * s, transform: nil)
        let dashed = path.copy(dashingWithPhase: 0, lengths: [bowlProgress * 1600 * s, 4000 * s])
        cg.addPath(dashed)
        cg.strokePath()
    }
    cg.restoreGState()
}

func slab(_ cg: CGContext, _ rect: CGRect, alpha: Double = 1) {
    let path = CGPath(roundedRect: rect, cornerWidth: 44, cornerHeight: 44, transform: nil)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -24), blur: 60, color: gray(0, 0.8 * alpha))
    cg.addPath(path)
    cg.setFillColor(gray(0.16, alpha))
    cg.fillPath()
    cg.restoreGState()
    cg.saveGState()
    cg.addPath(path)
    cg.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                              colors: [gray(0.24, alpha), gray(0.12, alpha)] as CFArray, locations: [0, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    cg.restoreGState()
    cg.addPath(path)
    cg.setStrokeColor(white(0.12 * alpha))
    cg.setLineWidth(2)
    cg.strokePath()
}

/// A lit edge band: a soft glow and a bright core.
func band(_ cg: CGContext, _ rect: CGRect, intensity: Double) {
    guard intensity > 0 else { return }
    let r = min(rect.width, rect.height) / 2
    cg.saveGState()
    cg.setShadow(offset: .zero, blur: 30, color: white(0.8 * intensity))
    cg.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    cg.setFillColor(white(0.95 * intensity))
    cg.fillPath()
    cg.restoreGState()
}

func finger(_ cg: CGContext, at point: CGPoint, alpha: Double, pressed: Double = 0) {
    guard alpha > 0 else { return }
    let r = 34.0 * (1 - 0.08 * pressed)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10), blur: 26, color: gray(0, 0.7 * alpha))
    cg.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
    cg.setFillColor(gray(0.96, alpha))
    cg.fillPath()
    cg.restoreGState()
}

/// An SF Symbol, drawn as an image: Core Text can't render the symbol glyphs.
func symbolImage(_ cg: CGContext, _ name: String, size: Double, centre: CGPoint, alpha: Double) {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config),
          let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
    let w = image.size.width, h = image.size.height
    cg.saveGState()
    cg.setAlpha(alpha)
    cg.draw(cgImage, in: CGRect(x: centre.x - w / 2, y: centre.y - h / 2, width: w, height: h))
    cg.restoreGState()
}

/// A HUD pill like the system's: a symbol and a segmented bar.
func hud(_ cg: CGContext, centre: CGPoint, level: Double, symbol: String, alpha: Double) {
    guard alpha > 0 else { return }
    let rect = CGRect(x: centre.x - 190, y: centre.y - 120, width: 380, height: 240)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -16), blur: 40, color: gray(0, 0.7 * alpha))
    cg.addPath(CGPath(roundedRect: rect, cornerWidth: 48, cornerHeight: 48, transform: nil))
    cg.setFillColor(gray(0.17, 0.96 * alpha))
    cg.fillPath()
    cg.restoreGState()
    symbolImage(cg, symbol, size: 76, centre: CGPoint(x: centre.x, y: centre.y + 30), alpha: alpha)
    let segments = 16, gap = 5.0, barWidth = 290.0
    let segment = (barWidth - gap * Double(segments - 1)) / Double(segments)
    let lit = Int((level * Double(segments)).rounded())
    for index in 0 ..< segments {
        let x = centre.x - barWidth / 2 + Double(index) * (segment + gap)
        cg.addPath(CGPath(roundedRect: CGRect(x: x, y: centre.y - 70, width: segment, height: 14),
                          cornerWidth: 3, cornerHeight: 3, transform: nil))
        cg.setFillColor(white((index < lit ? 0.95 : 0.16) * alpha))
        cg.fillPath()
    }
}

/// A headline whose words rise into place one after another.
func headline(_ cg: CGContext, _ words: [String], size: Double, x: Double, y: Double, t: Double,
              start: Double, end: Double, weight: NSFont.Weight = .bold, align: Double = 0) {
    let face = Face.display(weight)
    let space = textWidth(" ", face, size)
    let total = words.map { textWidth($0, face, size, tracking: -size * 0.03) }.reduce(0, +) + space * Double(words.count - 1)
    var cursor = x - total * align
    for (index, word) in words.enumerated() {
        let appear = easeBack(span(t, start + Double(index) * 0.12, start + Double(index) * 0.12 + 0.55))
        let alpha = min(clamp(appear * 1.4), 1 - easeInOut(span(t, end - 0.35, end)))
        let rise = (1 - appear) * size * 0.45
        let w = text(cg, word, face, size, x: cursor, y: y - rise, alpha: alpha, tracking: -size * 0.03)
        cursor += w + space
    }
}

// MARK: - Scenes

let centre = CGPoint(x: Double(width) / 2, y: Double(height) / 2)
let pad = CGRect(x: 360, y: 250, width: 760, height: 470)
let icon = NSImage(contentsOfFile: "Resources/AppIcon.png")?.cgImage(forProposedRect: nil, context: nil, hints: nil)

func background(_ cg: CGContext, _ t: Double) {
    cg.setFillColor(gray(0.02))
    cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    // A slow light drifting across the top left, so the black is never flat.
    let drift = sin(t * 0.35) * 160
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                          colors: [gray(0.16), gray(0.02, 0)] as CFArray, locations: [0, 1])!
    cg.drawRadialGradient(glow, startCenter: CGPoint(x: 420 + drift, y: 900), startRadius: 0,
                          endCenter: CGPoint(x: 420 + drift, y: 900), endRadius: 1100, options: [])
}

func opening(_ cg: CGContext, _ t: Double) {
    let alpha = 1 - easeInOut(span(t, 3.6, 4.1))
    let drawn = span(t, 0.2, 1.6)
    let slide = easeInOut(span(t, 1.6, 2.3))
    let markCentre = CGPoint(x: centre.x - 270 * slide, y: centre.y + 10)
    mark(cg, centre: markCentre, size: mix(420, 300, slide), progress: drawn, alpha: alpha)
    let word = easeOut(span(t, 1.9, 2.6))
    text(cg, "bezel", .display(.semibold), 230, x: centre.x - 120 + (1 - word) * 60, y: centre.y - 50,
         alpha: word * alpha, tracking: -9)
    // The signature writes itself on, left to right.
    let write = easeInOut(span(t, 2.5, 3.4))
    if write > 0 {
        cg.saveGState()
        cg.clip(to: CGRect(x: centre.x - 110, y: centre.y - 200, width: 460 * write, height: 140))
        text(cg, "by Apurva", .signature, 92, x: centre.x - 100, y: centre.y - 160, alpha: alpha * 0.85)
        cg.restoreGState()
    }
}

func claim(_ cg: CGContext, _ t: Double) {
    headline(cg, ["your", "trackpad"], size: 150, x: centre.x, y: centre.y + 70, t: t, start: 4.1, end: 6.9,
             weight: .light, align: 0.5)
    headline(cg, ["has", "edges."], size: 190, x: centre.x, y: centre.y - 150, t: t, start: 4.8, end: 6.9,
             weight: .heavy, align: 0.5)
}

func volume(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, 6.9, 10.6)
    guard alpha > 0 else { return }
    cg.setAlpha(alpha)
    slab(cg, pad)
    let slide = easeInOut(span(t, 7.7, 9.6))
    let lit = window(t, 7.4, 10.3, fade: 0.3)
    band(cg, CGRect(x: pad.maxX - 26, y: pad.minY + 50, width: 12, height: pad.height - 100), intensity: lit)
    finger(cg, at: CGPoint(x: pad.maxX - 20, y: mix(pad.minY + 90, pad.maxY - 90, slide)), alpha: window(t, 7.4, 10.0))
    hud(cg, centre: CGPoint(x: 1500, y: 560), level: mix(0.25, 0.94, slide), symbol: "speaker.wave.3.fill", alpha: window(t, 7.6, 10.4))
    cg.setAlpha(1)
    headline(cg, ["slide", "for", "volume."], size: 96, x: 360, y: 860, t: t, start: 7.1, end: 10.6)
    text(cg, "in the mac's own steps, with a tick on each.", .display(.regular), 38, x: 362, y: 800,
         alpha: window(t, 7.9, 10.6) * 0.6)
}

func brightness(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, 10.6, 14.0)
    guard alpha > 0 else { return }
    let slide = easeInOut(span(t, 11.3, 13.0))
    // The whole frame brightens with the slide.
    cg.setFillColor(white(0.10 * slide * alpha))
    cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    cg.setAlpha(alpha)
    slab(cg, pad.offsetBy(dx: 440, dy: 0))
    let moved = pad.offsetBy(dx: 440, dy: 0)
    band(cg, CGRect(x: moved.minX + 14, y: moved.minY + 50, width: 12, height: moved.height - 100), intensity: window(t, 11.0, 13.7, fade: 0.3))
    finger(cg, at: CGPoint(x: moved.minX + 20, y: mix(moved.minY + 90, moved.maxY - 90, slide)), alpha: window(t, 11.0, 13.4))
    hud(cg, centre: CGPoint(x: 420, y: 560), level: mix(0.3, 1, slide), symbol: "sun.max.fill", alpha: window(t, 11.2, 13.8))
    cg.setAlpha(1)
    headline(cg, ["brightness."], size: 96, x: 800, y: 860, t: t, start: 10.8, end: 14.0)
    text(cg, "on every screen, external monitors too.", .display(.regular), 38, x: 802, y: 800,
         alpha: window(t, 11.5, 14.0) * 0.6)
}

func tabs(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, 14.0, 17.6)
    guard alpha > 0 else { return }
    cg.setAlpha(alpha)
    let bar = CGRect(x: 360, y: 640, width: 1200, height: 96)
    cg.addPath(CGPath(roundedRect: bar, cornerWidth: 26, cornerHeight: 26, transform: nil))
    cg.setFillColor(gray(0.11))
    cg.fillPath()
    let names = ["inbox", "pull requests", "docs", "dashboard"]
    let slide = span(t, 14.8, 16.8)
    let active = min(Int(slide * 4), 3)
    let tabWidth = 270.0
    for (index, name) in names.enumerated() {
        let x = bar.minX + 40 + Double(index) * (tabWidth + 12)
        if index == active {
            cg.addPath(CGPath(roundedRect: CGRect(x: x, y: bar.minY + 18, width: tabWidth, height: 60),
                              cornerWidth: 16, cornerHeight: 16, transform: nil))
            cg.setFillColor(white(0.92))
            cg.fillPath()
        }
        text(cg, name, .display(.medium), 30, x: x + 26, y: bar.minY + 38, color: index == active ? 0.05 : 0.75)
    }
    let small = CGRect(x: 660, y: 150, width: 600, height: 400)
    slab(cg, small)
    band(cg, CGRect(x: small.minX + 60, y: small.maxY - 26, width: small.width - 120, height: 12), intensity: window(t, 14.5, 17.3, fade: 0.3))
    finger(cg, at: CGPoint(x: mix(small.minX + 90, small.maxX - 90, easeInOut(slide)), y: small.maxY - 20), alpha: window(t, 14.5, 17.1))
    cg.setAlpha(1)
    headline(cg, ["tabs.", "zoom.", "seek."], size: 96, x: 360, y: 900, t: t, start: 14.2, end: 17.6)
    text(cg, "the top edge follows the app in front.", .display(.regular), 38, x: 362, y: 840,
         alpha: window(t, 15.0, 17.6) * 0.6)
}

func corners(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, 17.6, 21.0)
    guard alpha > 0 else { return }
    cg.setAlpha(alpha)
    let rect = pad.offsetBy(dx: 120, dy: -120)
    slab(cg, rect)
    let corner = CGPoint(x: rect.minX + 60, y: rect.maxY - 60)
    for (index, start) in [18.3, 18.55].enumerated() {
        let ripple = span(t, start, start + 0.7)
        guard ripple > 0, ripple < 1 else { continue }
        let r = 30 + 110 * easeOut(ripple)
        cg.addEllipse(in: CGRect(x: corner.x - r, y: corner.y - r, width: r * 2, height: r * 2))
        cg.setStrokeColor(white((1 - ripple) * (index == 0 ? 0.9 : 0.7)))
        cg.setLineWidth(5)
        cg.strokePath()
    }
    let tap = max(window(t, 18.2, 18.45, fade: 0.08), window(t, 18.45, 18.7, fade: 0.08))
    finger(cg, at: corner, alpha: window(t, 18.0, 19.0, fade: 0.2), pressed: tap)
    let pill = easeBack(span(t, 18.8, 19.3))
    if pill > 0 {
        let rect = CGRect(x: rect.minX + 110, y: rect.maxY - 150 - (1 - pill) * 30, width: 470, height: 100)
        cg.addPath(CGPath(roundedRect: rect, cornerWidth: 50, cornerHeight: 50, transform: nil))
        cg.setFillColor(gray(0.92, clamp(pill)))
        cg.fillPath()
        text(cg, "mission control", .display(.semibold), 44, x: rect.midX, y: rect.minY + 34, alpha: clamp(pill), align: 0.5, color: 0.06)
    }
    cg.setAlpha(1)
    headline(cg, ["double-tap", "a", "corner."], size: 96, x: 1560, y: 880, t: t, start: 17.9, end: 21.0, align: 1)
    text(cg, "mission control, mute, lock, an app, a link.", .display(.regular), 38, x: 1560, y: 820,
         alpha: window(t, 18.6, 21.0) * 0.6, align: 1)
}

func numbers(_ cg: CGContext, _ t: Double) {
    let rows: [(String, String, Double)] = [("0.0%", "cpu while idle", 21.2), ("11 mb", "of memory", 21.6), ("0", "timers. 0 polling.", 22.0)]
    for (index, row) in rows.enumerated() {
        let y = 760 - Double(index) * 250
        let appear = easeBack(span(t, row.2, row.2 + 0.6))
        let alpha = min(clamp(appear * 1.3), 1 - easeInOut(span(t, 23.8, 24.2)))
        let w = text(cg, row.0, .display(.heavy), 200, x: 360 + (1 - appear) * -80, y: y, alpha: alpha, tracking: -8)
        text(cg, row.1, .display(.light), 72, x: 400 + w, y: y + 12, alpha: alpha * 0.7)
        _ = index
    }
}

func ending(_ cg: CGContext, _ t: Double) {
    let appear = easeBack(span(t, 24.1, 24.9))
    guard appear > 0 else { return }
    let alpha = clamp(appear * 1.2)
    if let icon {
        let size = 300 * mix(0.7, 1, clamp(appear))
        cg.setAlpha(alpha)
        cg.draw(icon, in: CGRect(x: centre.x - size / 2, y: 560 - size / 2 + 90, width: size, height: size))
        cg.setAlpha(1)
    }
    let word = easeOut(span(t, 24.5, 25.2))
    text(cg, "bezel", .display(.semibold), 150, x: centre.x, y: 330 - (1 - word) * 30, alpha: word, align: 0.5, tracking: -6)
    let write = easeInOut(span(t, 25.0, 25.8))
    if write > 0 {
        cg.saveGState()
        cg.clip(to: CGRect(x: centre.x - 200, y: 200, width: 400 * write, height: 110))
        text(cg, "by Apurva", .signature, 66, x: centre.x, y: 240, alpha: 0.85, align: 0.5)
        cg.restoreGState()
    }
    text(cg, "free and open source  ·  github.com/apurvamukherjee/bezel", .display(.regular), 32, x: centre.x, y: 120,
         alpha: easeOut(span(t, 25.6, 26.2)) * 0.6, align: 0.5)
}

// MARK: - Render

func render(_ t: Double, into cg: CGContext) {
    background(cg, t)
    opening(cg, t)
    claim(cg, t)
    volume(cg, t)
    brightness(cg, t)
    tabs(cg, t)
    corners(cg, t)
    numbers(cg, t)
    ending(cg, t)
    // Fade from and to black.
    let fade = max(1 - span(t, 0, 0.3), span(t, duration - 0.5, duration))
    if fade > 0 {
        cg.setFillColor(gray(0, fade))
        cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
}

func encode(_ arguments: [String]) throws -> Process {
    let ffmpeg = Process()
    ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    ffmpeg.arguments = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgra",
                        "-s", "\(width)x\(height)", "-r", "\(fps)", "-i", "-"] + arguments
    ffmpeg.standardInput = Pipe()
    try ffmpeg.run()
    return ffmpeg
}

try FileManager.default.createDirectory(at: URL(fileURLWithPath: "build"), withIntermediateDirectories: true)
let film = try encode(["-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "16", "-preset", "slow",
                       "-movflags", "+faststart", "build/bezel-promo.mp4"])
guard let pipe = film.standardInput as? Pipe else { fatalError("no pipe to ffmpeg") }
let bytesPerRow = width * 4
let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
for frame in 0 ..< frames {
    let t = Double(frame) / Double(fps)
    context.saveGState()
    render(t, into: context)
    context.restoreGState()
    pipe.fileHandleForWriting.write(Data(bytes: context.data!, count: bytesPerRow * height))
    if frame % 90 == 0 { print("frame \(frame)/\(frames)") }
}
try pipe.fileHandleForWriting.close()
film.waitUntilExit()
print(film.terminationStatus == 0 ? "wrote build/bezel-promo.mp4" : "ffmpeg failed")

// The readme teaser: the opening, the claim and volume, small and looping.
let gif = Process()
gif.executableURL = URL(fileURLWithPath: "/usr/bin/env")
gif.arguments = ["ffmpeg", "-y", "-loglevel", "error", "-t", "10.4", "-i", "build/bezel-promo.mp4", "-filter_complex",
                 "[0:v]fps=12,scale=760:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=bayer:bayer_scale=4",
                 "docs/promo.gif"]
try gif.run()
gif.waitUntilExit()
print(gif.terminationStatus == 0 ? "wrote docs/promo.gif" : "gif failed")
