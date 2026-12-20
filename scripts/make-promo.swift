// Renders bezel's promo film frame by frame with Core Graphics, scores it with a
// track synthesised here, and hands both to ffmpeg:
//   build/bezel-promo.mp4   1080p with sound      docs/promo.gif   a silent teaser
//   swift scripts/make-promo.swift                 needs ffmpeg on PATH
//
// Everything is on one grid: 120 BPM, 4 beats a bar. Scenes start on bars,
// words land on beats, and the drums and hits are placed from the same table.
import AppKit
import CoreText

let width = 1920, height = 1080, fps = 30
let bpm = 120.0
func beat(_ n: Double) -> Double { n * 60 / bpm }
let duration = beat(64)
let frames = Int(duration * Double(fps))

/// Bars where a scene starts, in beats: each gets a flash on screen and a hit in the score.
let cuts: [Double] = [8, 16, 24, 32, 40, 48, 54]
/// The groove runs from the drop to the end card.
let grooveStart = 8.0, grooveEnd = 54.0

// MARK: - Timing

func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
/// Progress of `t` through [start, end], clamped to 0...1.
func span(_ t: Double, _ start: Double, _ end: Double) -> Double { clamp((t - start) / (end - start)) }
func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
func easeInOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
/// Overshoots a little and settles, like a spring with some bounce.
func easeBack(_ x: Double) -> Double { let c = 1.7; return 1 + (c + 1) * pow(x - 1, 3) + c * pow(x - 1, 2) }
/// Fades in over `fade` after `start` and out over `fade` before `end`.
func window(_ t: Double, _ start: Double, _ end: Double, fade: Double = 0.3) -> Double {
    min(easeOut(span(t, start, start + fade)), 1 - easeInOut(span(t, end - fade, end)))
}
func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }

/// 1 on each beat of the groove, decaying fast: the picture breathes with the kick.
func pulse(_ t: Double) -> Double {
    let b = t / beat(1)
    guard b >= grooveStart, b < grooveEnd else { return 0 }
    return exp(-(b - floor(b)) * 6)
}

/// A white flash on each cut, gone in a fifth of a second.
func flash(_ t: Double) -> Double {
    cuts.map { cut in
        let since = t - beat(cut)
        return since >= 0 && since < 0.3 ? exp(-since * 14) : 0
    }.max() ?? 0
}

// MARK: - Drawing helpers

func white(_ alpha: Double) -> CGColor { CGColor(gray: 1, alpha: alpha) }
func gray(_ level: Double, _ alpha: Double = 1) -> CGColor { CGColor(gray: level, alpha: alpha) }

enum Face { case display(NSFont.Weight), signature }

func font(_ face: Face, _ size: Double) -> CTFont {
    switch face {
    case .display(let weight):
        return NSFont.systemFont(ofSize: size, weight: weight) as CTFont
    case .signature:
        // New York italic, as in the app.
        let base = NSFont.systemFont(ofSize: size, weight: .medium).fontDescriptor
        let serif = base.withDesign(.serif)?.withSymbolicTraits(.italic) ?? base
        return (NSFont(descriptor: serif, size: size) ?? NSFont.systemFont(ofSize: size)) as CTFont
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
    let stemTop = centre.y + 248 * s, stemBottom = bowl.minY + 150 * s
    let stem = easeInOut(span(progress, 0, 0.4))
    cg.move(to: CGPoint(x: bowl.minX, y: stemTop))
    cg.addLine(to: CGPoint(x: bowl.minX, y: mix(stemTop, stemBottom, stem)))
    cg.strokePath()
    let bowlProgress = easeInOut(span(progress, 0.3, 1))
    if bowlProgress > 0 {
        let path = CGPath(roundedRect: bowl, cornerWidth: 108 * s, cornerHeight: 108 * s, transform: nil)
        cg.addPath(path.copy(dashingWithPhase: 0, lengths: [bowlProgress * 1600 * s, 4000 * s]))
        cg.strokePath()
    }
    cg.restoreGState()
}

func slab(_ cg: CGContext, _ rect: CGRect) {
    let path = CGPath(roundedRect: rect, cornerWidth: 44, cornerHeight: 44, transform: nil)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -24), blur: 60, color: gray(0, 0.8))
    cg.addPath(path)
    cg.setFillColor(gray(0.16))
    cg.fillPath()
    cg.restoreGState()
    cg.saveGState()
    cg.addPath(path)
    cg.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                              colors: [gray(0.24), gray(0.12)] as CFArray, locations: [0, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    cg.restoreGState()
    cg.addPath(path)
    cg.setStrokeColor(white(0.12))
    cg.setLineWidth(2)
    cg.strokePath()
}

/// A lit edge band: a soft glow and a bright core that swells on the beat.
func band(_ cg: CGContext, _ rect: CGRect, intensity: Double, t: Double) {
    guard intensity > 0 else { return }
    let r = min(rect.width, rect.height) / 2
    cg.saveGState()
    cg.setShadow(offset: .zero, blur: 30 + 24 * pulse(t), color: white(0.8 * intensity))
    cg.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    cg.setFillColor(white(0.95 * intensity))
    cg.fillPath()
    cg.restoreGState()
}

func finger(_ cg: CGContext, at point: CGPoint, alpha: Double, pressed: Double = 0) {
    guard alpha > 0 else { return }
    let r = 34.0 * (1 - 0.1 * pressed)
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

/// A headline whose words slam in one per beat from `start` (in beats).
func headline(_ cg: CGContext, _ words: [String], size: Double, x: Double, y: Double, t: Double,
              start: Double, end: Double, every: Double = 1, weight: NSFont.Weight = .bold, align: Double = 0) {
    let face = Face.display(weight)
    let space = textWidth(" ", face, size)
    let total = words.map { textWidth($0, face, size, tracking: -size * 0.03) }.reduce(0, +) + space * Double(words.count - 1)
    var cursor = x - total * align
    for (index, word) in words.enumerated() {
        let lands = beat(start + Double(index) * every)
        let appear = easeBack(span(t, lands - 0.12, lands + 0.3))
        let alpha = min(clamp(appear * 1.4), 1 - easeInOut(span(t, beat(end) - 0.3, beat(end))))
        let rise = (1 - appear) * size * 0.5
        let w = text(cg, word, face, size, x: cursor, y: y - rise, alpha: alpha, tracking: -size * 0.03)
        cursor += w + space
    }
}

func caption(_ cg: CGContext, _ string: String, x: Double, y: Double, t: Double, start: Double, end: Double, align: Double = 0) {
    text(cg, string, .display(.regular), 38, x: x, y: y, alpha: window(t, beat(start), beat(end)) * 0.6, align: align)
}

// MARK: - Scenes (times in beats)

let centre = CGPoint(x: Double(width) / 2, y: Double(height) / 2)
let pad = CGRect(x: 360, y: 250, width: 760, height: 470)
let icon = NSImage(contentsOfFile: "Resources/AppIcon.png")?.cgImage(forProposedRect: nil, context: nil, hints: nil)

func background(_ cg: CGContext, _ t: Double) {
    cg.setFillColor(gray(0.02))
    cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let drift = sin(t * 0.35) * 160
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                          colors: [gray(0.16 + 0.06 * pulse(t)), gray(0.02, 0)] as CFArray, locations: [0, 1])!
    cg.drawRadialGradient(glow, startCenter: CGPoint(x: 420 + drift, y: 900), startRadius: 0,
                          endCenter: CGPoint(x: 420 + drift, y: 900), endRadius: 1100 + 80 * pulse(t), options: [])
}

func opening(_ cg: CGContext, _ t: Double) {
    let alpha = 1 - easeInOut(span(t, beat(7.4), beat(8)))
    let drawn = span(t, beat(0.5), beat(3))
    let slide = easeInOut(span(t, beat(3), beat(4)))
    let markCentre = CGPoint(x: centre.x - 270 * slide, y: centre.y + 10)
    mark(cg, centre: markCentre, size: mix(420, 300, slide), progress: drawn, alpha: alpha)
    let word = easeBack(span(t, beat(4), beat(4.8)))
    text(cg, "bezel", .display(.semibold), 230, x: centre.x - 120 + (1 - word) * 60, y: centre.y - 50,
         alpha: clamp(word) * alpha, tracking: -9)
    let write = easeInOut(span(t, beat(5), beat(6.5)))
    if write > 0 {
        cg.saveGState()
        cg.clip(to: CGRect(x: centre.x - 110, y: centre.y - 200, width: 460 * write, height: 140))
        text(cg, "by Apurva", .signature, 64, x: centre.x - 100, y: centre.y - 150, alpha: alpha * 0.8)
        cg.restoreGState()
    }
}

func claim(_ cg: CGContext, _ t: Double) {
    headline(cg, ["your", "trackpad"], size: 150, x: centre.x, y: centre.y + 70, t: t, start: 8, end: 16, weight: .light, align: 0.5)
    headline(cg, ["has", "edges."], size: 190, x: centre.x, y: centre.y - 150, t: t, start: 10, end: 16, weight: .heavy, align: 0.5)
}

func volume(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, beat(16), beat(24))
    guard alpha > 0 else { return }
    cg.setAlpha(alpha)
    slab(cg, pad)
    let slide = easeInOut(span(t, beat(17), beat(22)))
    band(cg, CGRect(x: pad.maxX - 26, y: pad.minY + 50, width: 12, height: pad.height - 100), intensity: window(t, beat(16.6), beat(23.4)), t: t)
    finger(cg, at: CGPoint(x: pad.maxX - 20, y: mix(pad.minY + 90, pad.maxY - 90, slide)), alpha: window(t, beat(16.6), beat(22.8)))
    hud(cg, centre: CGPoint(x: 1500, y: 560), level: mix(0.25, 0.94, slide), symbol: "speaker.wave.3.fill", alpha: window(t, beat(17), beat(23.6)))
    cg.setAlpha(1)
    headline(cg, ["slide", "for", "volume."], size: 96, x: 360, y: 860, t: t, start: 16, end: 24)
    caption(cg, "in the mac's own steps, with a tick on each.", x: 362, y: 800, t: t, start: 19, end: 24)
}

func brightness(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, beat(24), beat(32))
    guard alpha > 0 else { return }
    let slide = easeInOut(span(t, beat(25), beat(30)))
    cg.setFillColor(white(0.10 * slide * alpha))
    cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    cg.setAlpha(alpha)
    let moved = pad.offsetBy(dx: 440, dy: 0)
    slab(cg, moved)
    band(cg, CGRect(x: moved.minX + 14, y: moved.minY + 50, width: 12, height: moved.height - 100), intensity: window(t, beat(24.6), beat(31.4)), t: t)
    finger(cg, at: CGPoint(x: moved.minX + 20, y: mix(moved.minY + 90, moved.maxY - 90, slide)), alpha: window(t, beat(24.6), beat(30.8)))
    hud(cg, centre: CGPoint(x: 420, y: 560), level: mix(0.3, 1, slide), symbol: "sun.max.fill", alpha: window(t, beat(25), beat(31.6)))
    cg.setAlpha(1)
    headline(cg, ["brightness."], size: 96, x: 800, y: 860, t: t, start: 24, end: 32)
    caption(cg, "on every screen, external monitors too.", x: 802, y: 800, t: t, start: 26, end: 32)
}

func tabs(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, beat(32), beat(40))
    guard alpha > 0 else { return }
    cg.setAlpha(alpha)
    let bar = CGRect(x: 360, y: 640, width: 1200, height: 96)
    cg.addPath(CGPath(roundedRect: bar, cornerWidth: 26, cornerHeight: 26, transform: nil))
    cg.setFillColor(gray(0.11))
    cg.fillPath()
    let names = ["inbox", "pull requests", "docs", "dashboard"]
    // One tab per beat, on the beat.
    let active = min(max(Int((t - beat(34)) / beat(1)) + 1, 0), 3)
    let tabWidth = 270.0
    for (index, name) in names.enumerated() {
        let x = bar.minX + 40 + Double(index) * (tabWidth + 12)
        if index == active {
            cg.addPath(CGPath(roundedRect: CGRect(x: x, y: bar.minY + 18, width: tabWidth, height: 60), cornerWidth: 16, cornerHeight: 16, transform: nil))
            cg.setFillColor(white(0.92))
            cg.fillPath()
        }
        text(cg, name, .display(.medium), 30, x: x + 26, y: bar.minY + 38, color: index == active ? 0.05 : 0.75)
    }
    let small = CGRect(x: 660, y: 150, width: 600, height: 400)
    slab(cg, small)
    band(cg, CGRect(x: small.minX + 60, y: small.maxY - 26, width: small.width - 120, height: 12), intensity: window(t, beat(32.6), beat(39.4)), t: t)
    let slide = easeInOut(span(t, beat(33.5), beat(37)))
    finger(cg, at: CGPoint(x: mix(small.minX + 90, small.maxX - 90, slide), y: small.maxY - 20), alpha: window(t, beat(32.6), beat(38.6)))
    cg.setAlpha(1)
    headline(cg, ["tabs.", "zoom.", "seek."], size: 96, x: 360, y: 900, t: t, start: 32, end: 40)
    caption(cg, "the top edge follows the app in front.", x: 362, y: 840, t: t, start: 35, end: 40)
}

func corners(_ cg: CGContext, _ t: Double) {
    let alpha = window(t, beat(40), beat(48))
    guard alpha > 0 else { return }
    cg.setAlpha(alpha)
    let rect = pad.offsetBy(dx: 120, dy: -120)
    slab(cg, rect)
    let corner = CGPoint(x: rect.minX + 60, y: rect.maxY - 60)
    // The double-tap lands on beat 42 and the "and" after it.
    for (index, start) in [beat(42), beat(42.5)].enumerated() {
        let ripple = span(t, start, start + 0.7)
        guard ripple > 0, ripple < 1 else { continue }
        let r = 30 + 110 * easeOut(ripple)
        cg.addEllipse(in: CGRect(x: corner.x - r, y: corner.y - r, width: r * 2, height: r * 2))
        cg.setStrokeColor(white((1 - ripple) * (index == 0 ? 0.9 : 0.7)))
        cg.setLineWidth(5)
        cg.strokePath()
    }
    let tap = max(window(t, beat(42) - 0.06, beat(42) + 0.12, fade: 0.06), window(t, beat(42.5) - 0.06, beat(42.5) + 0.12, fade: 0.06))
    finger(cg, at: corner, alpha: window(t, beat(41.2), beat(43.4), fade: 0.2), pressed: tap)
    let pill = easeBack(span(t, beat(43), beat(43.8)))
    if pill > 0 {
        let label = CGRect(x: rect.minX + 110, y: rect.maxY - 150 - (1 - pill) * 30, width: 470, height: 100)
        cg.addPath(CGPath(roundedRect: label, cornerWidth: 50, cornerHeight: 50, transform: nil))
        cg.setFillColor(gray(0.92, clamp(pill)))
        cg.fillPath()
        text(cg, "mission control", .display(.semibold), 44, x: label.midX, y: label.minY + 34, alpha: clamp(pill), align: 0.5, color: 0.06)
    }
    cg.setAlpha(1)
    headline(cg, ["double-tap", "a", "corner."], size: 96, x: 1560, y: 880, t: t, start: 40, end: 48, align: 1)
    caption(cg, "mission control, mute, lock, an app, a link.", x: 1560, y: 820, t: t, start: 44, end: 48, align: 1)
}

func numbers(_ cg: CGContext, _ t: Double) {
    let rows: [(String, String, Double)] = [("0.0%", "cpu while idle", 48), ("11 mb", "of memory", 49), ("0", "timers. 0 polling.", 50)]
    for (index, row) in rows.enumerated() {
        let y = 760 - Double(index) * 250
        let appear = easeBack(span(t, beat(row.2) - 0.1, beat(row.2) + 0.35))
        let alpha = min(clamp(appear * 1.3), 1 - easeInOut(span(t, beat(53.4), beat(54))))
        let w = text(cg, row.0, .display(.heavy), 200, x: 360 + (1 - appear) * -80, y: y, alpha: alpha, tracking: -8)
        text(cg, row.1, .display(.light), 72, x: 400 + w, y: y + 12, alpha: alpha * 0.7)
    }
}

func ending(_ cg: CGContext, _ t: Double) {
    let appear = easeBack(span(t, beat(54), beat(55.4)))
    guard appear > 0 else { return }
    if let icon {
        let size = 300 * mix(0.7, 1, clamp(appear))
        cg.setAlpha(clamp(appear * 1.2))
        cg.draw(icon, in: CGRect(x: centre.x - size / 2, y: 650 - size / 2, width: size, height: size))
        cg.setAlpha(1)
    }
    let word = easeOut(span(t, beat(55), beat(56.2)))
    text(cg, "bezel", .display(.semibold), 150, x: centre.x, y: 330 - (1 - word) * 30, alpha: word, align: 0.5, tracking: -6)
    let write = easeInOut(span(t, beat(56), beat(57.5)))
    if write > 0 {
        cg.saveGState()
        cg.clip(to: CGRect(x: centre.x - 200, y: 200, width: 400 * write, height: 110))
        text(cg, "by Apurva", .signature, 50, x: centre.x, y: 250, alpha: 0.8, align: 0.5)
        cg.restoreGState()
    }
    text(cg, "free and open source  ·  github.com/apurvamukherjee/bezel", .display(.regular), 32, x: centre.x, y: 130,
         alpha: easeOut(span(t, beat(57), beat(58.5))) * 0.6, align: 0.5)
}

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
    let light = flash(t) * 0.22
    if light > 0 {
        cg.setFillColor(white(light))
        cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    let fade = max(1 - span(t, 0, 0.3), span(t, duration - 1.2, duration))
    if fade > 0 {
        cg.setFillColor(gray(0, fade))
        cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
}

// MARK: - Score

let sampleRate = 44_100.0

/// A repeatable noise source, so every render sounds the same.
struct Noise {
    var state: UInt32 = 0x9E37_79B9
    mutating func next() -> Double {
        state ^= state << 13
        state ^= state >> 17
        state ^= state << 5
        return Double(state) / Double(UInt32.max) * 2 - 1
    }
}

final class Track {
    var left: [Double], right: [Double]
    var noise = Noise()

    init(seconds: Double) {
        left = [Double](repeating: 0, count: Int(seconds * sampleRate))
        right = left
    }

    /// Mixes `voice(t)` in from `start` for `length` seconds; `pan` -1 is left, 1 right.
    func add(at start: Double, length: Double, gain: Double, pan: Double = 0, _ voice: (Double) -> Double) {
        let first = Int(start * sampleRate)
        let count = Int(length * sampleRate)
        let l = gain * min(1, 1 - pan), r = gain * min(1, 1 + pan)
        for n in 0 ..< count where first + n < left.count && first + n >= 0 {
            let value = voice(Double(n) / sampleRate)
            left[first + n] += value * l
            right[first + n] += value * r
        }
    }

    func kick(at time: Double, gain: Double = 1) {
        var phase = 0.0
        add(at: time, length: 0.45, gain: gain) { t in
            phase += 2 * .pi * (44 + 120 * exp(-t * 32)) / sampleRate
            return sin(phase) * exp(-t * 7.5) + (t < 0.004 ? 0.4 : 0)
        }
    }

    func clap(at time: Double, gain: Double = 0.5) {
        var previous = 0.0
        add(at: time, length: 0.3, gain: gain) { t in
            let raw = self.noise.next()
            let bright = raw - previous
            previous = raw
            let bursts = [0, 0.011, 0.022].map { exp(-max(t - $0, 0) * 90) * (t >= $0 ? 1 : 0) }.reduce(0, +)
            return bright * (bursts * 0.6 + exp(-t * 13) * 0.5)
        }
    }

    func hat(at time: Double, open: Bool = false, gain: Double = 0.16) {
        var previous = 0.0
        add(at: time, length: open ? 0.3 : 0.07, gain: gain, pan: 0.3) { t in
            let raw = self.noise.next()
            defer { previous = raw }
            return (raw - previous) * exp(-t * (open ? 12 : 70))
        }
    }

    /// A saw through a one-pole low-pass: the bass and, stacked, the chords.
    func saw(at time: Double, length: Double, frequency: Double, cutoff: Double, gain: Double,
             attack: Double = 0.005, release: Double = 0.03, pan: Double = 0) {
        var phase = 0.0, low = 0.0
        let alpha = 1 - exp(-2 * .pi * cutoff / sampleRate)
        add(at: time, length: length + release, gain: gain, pan: pan) { t in
            phase += frequency / sampleRate
            let wave = 2 * (phase - floor(phase + 0.5))
            low += alpha * (wave - low)
            let envelope = min(t / attack, 1) * (t > length ? max(1 - (t - length) / release, 0) : 1)
            return low * envelope
        }
    }

    func chord(at time: Double, length: Double, notes: [Double], gain: Double = 0.07) {
        for (index, note) in notes.enumerated() {
            for detune in [-0.004, 0.004] {
                saw(at: time, length: length, frequency: note * (1 + detune), cutoff: 1100, gain: gain,
                    attack: 0.35, release: 0.6, pan: detune > 0 ? 0.4 : -0.4 + Double(index) * 0.05)
            }
        }
    }

    /// Filtered noise that rises into a downbeat.
    func riser(from start: Double, to end: Double, gain: Double = 0.35) {
        var low = 0.0
        let length = end - start
        add(at: start, length: length, gain: gain) { t in
            let x = t / length
            let cutoff = 200 * pow(40, x)
            low += (1 - exp(-2 * .pi * cutoff / sampleRate)) * (self.noise.next() - low)
            return low * x * x
        }
    }

    /// A cut: a deep kick and a long breath of noise.
    func impact(at time: Double, gain: Double = 0.9) {
        kick(at: time, gain: gain)
        var low = 0.0
        add(at: time, length: 1.4, gain: gain * 0.5) { t in
            low += 0.08 * (self.noise.next() - low)
            return low * exp(-t * 3)
        }
    }

    /// A small dry tick, for taps and tab steps.
    func tick(at time: Double, gain: Double = 0.25) {
        add(at: time, length: 0.03, gain: gain, pan: -0.2) { t in sin(2 * .pi * 2400 * t) * exp(-t * 180) }
    }
}

func score() -> Track {
    let track = Track(seconds: duration)
    // A minor, F, C, G: one chord a bar, bass an octave and more below.
    let progression: [(bass: Double, notes: [Double])] = [
        (55.0, [220, 261.63, 329.63]), (43.65, [174.61, 220, 261.63]),
        (65.41, [261.63, 329.63, 392]), (49.0, [196, 246.94, 293.66]),
    ]
    for bar in 0 ..< 16 {
        let start = beat(Double(bar * 4))
        let chord = progression[bar % 4]
        track.chord(at: start, length: beat(4) - 0.05, notes: chord.notes, gain: bar < 2 || bar >= 14 ? 0.08 : 0.05)
        for step in 0 ..< 8 where Double(bar * 4) >= grooveStart && Double(bar * 4) < grooveEnd {
            let time = start + beat(Double(step) * 0.5)
            let octave = step % 2 == 1 ? 2.0 : 1.0
            track.saw(at: time + 0.03, length: beat(0.5) - 0.06, frequency: chord.bass * octave, cutoff: 380, gain: 0.32)
        }
    }
    for index in 0 ..< 64 {
        let b = Double(index)
        guard b >= grooveStart, b < grooveEnd else { continue }
        let time = beat(b)
        track.kick(at: time)
        if index % 4 == 1 || index % 4 == 3 { track.clap(at: time) }
        track.hat(at: time + beat(0.5), open: index % 4 == 3)
        track.hat(at: time, gain: 0.08)
    }
    // The build before the end card: claps doubling up over the last bars.
    for step in 0 ..< 16 { track.clap(at: beat(50 + Double(step) * 0.25), gain: 0.12 + Double(step) * 0.02) }
    track.riser(from: beat(4), to: beat(8))
    track.riser(from: beat(50), to: beat(54))
    track.impact(at: beat(0.5), gain: 0.5)
    track.impact(at: beat(4), gain: 0.45)
    for cut in cuts { track.impact(at: beat(cut)) }
    // The picture's own sounds: the corner double-tap and each tab step.
    track.tick(at: beat(42), gain: 0.5)
    track.tick(at: beat(42.5), gain: 0.5)
    for step in 0 ..< 3 { track.tick(at: beat(35 + Double(step)), gain: 0.3) }
    track.chord(at: beat(54), length: beat(9), notes: [110, 220, 261.63, 329.63], gain: 0.09)
    return track
}

func writeWave(_ track: Track, to path: String) throws {
    let fadeStart = Int((duration - 1.5) * sampleRate)
    let peak = zip(track.left, track.right).map { max(abs(tanh($0 * 1.1)), abs(tanh($1 * 1.1))) }.max() ?? 1
    var pcm = Data()
    for n in 0 ..< track.left.count {
        let fade = n > fadeStart ? 1 - Double(n - fadeStart) / Double(track.left.count - fadeStart) : 1
        for value in [track.left[n], track.right[n]] {
            let sample = Int16(max(-1, min(1, tanh(value * 1.1) / peak * 0.89 * fade)) * Double(Int16.max))
            withUnsafeBytes(of: sample.littleEndian) { pcm.append(contentsOf: $0) }
        }
    }
    var header = Data()
    func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { header.append(contentsOf: $0) } }
    header.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + pcm.count))
    header.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(2))
    append(UInt32(sampleRate)); append(UInt32(sampleRate) * 4); append(UInt16(4)); append(UInt16(16))
    header.append(contentsOf: Array("data".utf8)); append(UInt32(pcm.count))
    try (header + pcm).write(to: URL(fileURLWithPath: path))
}

// MARK: - Render

func run(_ arguments: [String]) throws -> Process {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["ffmpeg", "-y", "-loglevel", "error"] + arguments
    return process
}

try FileManager.default.createDirectory(at: URL(fileURLWithPath: "build"), withIntermediateDirectories: true)
try writeWave(score(), to: "build/bezel-score.wav")
print("wrote build/bezel-score.wav")

let film = try run(["-f", "rawvideo", "-pix_fmt", "bgra", "-s", "\(width)x\(height)", "-r", "\(fps)", "-i", "-",
                    "-i", "build/bezel-score.wav",
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "16", "-preset", "slow",
                    "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", "build/bezel-promo.mp4"])
let pipe = Pipe()
film.standardInput = pipe
try film.run()
let bytesPerRow = width * 4
let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
for frame in 0 ..< frames {
    context.saveGState()
    render(Double(frame) / Double(fps), into: context)
    context.restoreGState()
    pipe.fileHandleForWriting.write(Data(bytes: context.data!, count: bytesPerRow * height))
    if frame % 120 == 0 { print("frame \(frame)/\(frames)") }
}
try pipe.fileHandleForWriting.close()
film.waitUntilExit()
print(film.terminationStatus == 0 ? "wrote build/bezel-promo.mp4" : "ffmpeg failed")

// The readme teaser: the opening, the claim and volume, small, silent and looping.
let gif = try run(["-t", "12", "-i", "build/bezel-promo.mp4", "-filter_complex",
                   "[0:v]fps=10,scale=680:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=48:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4",
                   "docs/promo.gif"])
try gif.run()
gif.waitUntilExit()
print(gif.terminationStatus == 0 ? "wrote docs/promo.gif" : "gif failed")
