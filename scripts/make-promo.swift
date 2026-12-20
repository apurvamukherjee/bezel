// Renders bezel's promo film frame by frame with Core Graphics, scores it with a
// track synthesised here, and hands both to ffmpeg:
//   build/bezel-promo.mp4   1080p with sound      docs/promo.gif   a silent teaser
//   swift scripts/make-promo.swift                 needs ffmpeg on PATH
//   swift scripts/make-promo.swift --still 9,20    just those moments, as build/still-*.png
//
// Everything is on one grid: 120 BPM, 4 beats a bar. Scenes start on bars,
// words land on beats, and the score is placed from the same numbers.
import AppKit
import CoreText

let width = 1920, height = 1080, fps = 30
let bpm = 120.0
func beat(_ n: Double) -> Double { n * 60 / bpm }
let duration = beat(96)
let frames = Int(duration * Double(fps))

/// Section changes: a soft flash on screen and an impact in the score.
let cuts: [Double] = [8, 16, 80, 88]
/// Scene changes inside the stage: a lighter hit.
let scenes: [Double] = [24, 32, 40, 48, 56, 64, 72]
/// Drums run over these beat ranges; 72–80 is the breakdown.
let grooves: [Range<Double>] = [8 ..< 72, 80 ..< 88]

// MARK: - Timing

func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
/// Progress of `t` through [start, end], clamped to 0...1.
func span(_ t: Double, _ start: Double, _ end: Double) -> Double { clamp((t - start) / (end - start)) }
func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
func easeInOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
/// Overshoots a little and settles, like a spring with some bounce.
func easeBack(_ x: Double) -> Double { let c = 1.5; return 1 + (c + 1) * pow(x - 1, 3) + c * pow(x - 1, 2) }
/// Fades in over `fade` after `start` and out over `fade` before `end` (seconds).
func window(_ t: Double, _ start: Double, _ end: Double, fade: Double = 0.3) -> Double {
    min(easeOut(span(t, start, start + fade)), 1 - easeInOut(span(t, end - fade, end)))
}
/// The same, with `start` and `end` in beats.
func shown(_ t: Double, _ start: Double, _ end: Double, fade: Double = 0.3) -> Double {
    window(t, beat(start), beat(end), fade: fade)
}
func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }
func mix(_ a: CGRect, _ b: CGRect, _ x: Double) -> CGRect {
    CGRect(x: mix(a.minX, b.minX, x), y: mix(a.minY, b.minY, x), width: mix(a.width, b.width, x), height: mix(a.height, b.height, x))
}
func inGroove(_ b: Double) -> Bool { grooves.contains { $0.contains(b) } }

/// 1 on each beat of the groove, decaying fast.
func pulse(_ t: Double) -> Double {
    let b = t / beat(1)
    guard inGroove(b) else { return 0 }
    return exp(-(b - floor(b)) * 6)
}

func flash(_ t: Double) -> Double {
    cuts.map { cut in
        let since = t - beat(cut)
        return since >= 0 && since < 0.4 ? exp(-since * 10) : 0
    }.max() ?? 0
}

// MARK: - Drawing helpers

func white(_ alpha: Double) -> CGColor { CGColor(gray: 1, alpha: alpha) }
func gray(_ level: Double, _ alpha: Double = 1) -> CGColor { CGColor(gray: level, alpha: alpha) }
let grays = CGColorSpaceCreateDeviceGray()
func gradient(_ top: Double, _ bottom: Double, alpha: Double = 1) -> CGGradient {
    CGGradient(colorsSpace: grays, colors: [gray(top, alpha), gray(bottom, alpha)] as CFArray, locations: [0, 1])!
}
func glow(_ alpha: Double) -> CGGradient {
    CGGradient(colorsSpace: grays, colors: [white(alpha), white(0)] as CFArray, locations: [0, 1])!
}

enum Face { case display(NSFont.Weight), mono, signature }

func font(_ face: Face, _ size: Double) -> CTFont {
    switch face {
    case .display(let weight):
        return NSFont.systemFont(ofSize: size, weight: weight) as CTFont
    case .mono:
        return NSFont.monospacedSystemFont(ofSize: size, weight: .regular) as CTFont
    case .signature:
        // New York italic, as in the app.
        let base = NSFont.systemFont(ofSize: size, weight: .medium).fontDescriptor
        let serif = base.withDesign(.serif)?.withSymbolicTraits(.italic) ?? base
        return (NSFont(descriptor: serif, size: size) ?? NSFont.systemFont(ofSize: size)) as CTFont
    }
}

func line(_ string: String, _ face: Face, _ size: Double, tracking: Double, color: CGColor) -> CTLine {
    let attributes: [NSAttributedString.Key: Any] = [.font: font(face, size), .foregroundColor: color, .kern: tracking]
    return CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
}

/// Draws a line of text. `align` 0 is left, 0.5 centre, 1 right; `y` is the baseline.
@discardableResult
func text(_ cg: CGContext, _ string: String, _ face: Face, _ size: Double, x: Double, y: Double,
          alpha: Double = 1, align: Double = 0, tracking: Double = 0, color: Double = 1) -> Double {
    let built = line(string, face, size, tracking: tracking, color: gray(color, alpha))
    let width = CTLineGetTypographicBounds(built, nil, nil, nil)
    guard alpha > 0.001 else { return width }
    cg.textPosition = CGPoint(x: x - width * align, y: y)
    CTLineDraw(built, cg)
    return width
}

/// Text filled with a top-to-bottom gradient, white into silver, as on a product page.
@discardableResult
func shinyText(_ cg: CGContext, _ string: String, _ face: Face, _ size: Double, x: Double, y: Double,
               alpha: Double = 1, align: Double = 0, tracking: Double = 0) -> Double {
    let built = line(string, face, size, tracking: tracking, color: white(1))
    let width = CTLineGetTypographicBounds(built, nil, nil, nil)
    guard alpha > 0.001 else { return width }
    cg.saveGState()
    cg.setTextDrawingMode(.clip)
    cg.textPosition = CGPoint(x: x - width * align, y: y)
    CTLineDraw(built, cg)
    cg.setAlpha(alpha)
    cg.drawLinearGradient(gradient(1, 0.6), start: CGPoint(x: 0, y: y + size * 0.8), end: CGPoint(x: 0, y: y - size * 0.15), options: [])
    cg.restoreGState()
    return width
}

func textWidth(_ string: String, _ face: Face, _ size: Double, tracking: Double = 0) -> Double {
    CTLineGetTypographicBounds(line(string, face, size, tracking: tracking, color: white(1)), nil, nil, nil)
}

func roundRect(_ cg: CGContext, _ rect: CGRect, _ radius: Double, fill: CGColor? = nil, stroke: CGColor? = nil, lineWidth: Double = 1) {
    let r = min(radius, rect.width / 2, rect.height / 2)
    let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    if let fill {
        cg.addPath(path)
        cg.setFillColor(fill)
        cg.fillPath()
    }
    if let stroke {
        cg.addPath(path)
        cg.setStrokeColor(stroke)
        cg.setLineWidth(lineWidth)
        cg.strokePath()
    }
}

func shadowed(_ cg: CGContext, blur: Double, alpha: Double, y: Double = -14, _ draw: () -> Void) {
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: y), blur: blur, color: gray(0, alpha))
    draw()
    cg.restoreGState()
}

/// Runs `draw` at `alpha` as one layer, so overlapping parts don't show through each other.
func faded(_ cg: CGContext, _ alpha: Double, _ draw: () -> Void) {
    guard alpha > 0.001 else { return }
    guard alpha < 0.999 else { return draw() }
    cg.saveGState()
    cg.setAlpha(alpha)
    cg.beginTransparencyLayer(auxiliaryInfo: nil)
    draw()
    cg.endTransparencyLayer()
    cg.restoreGState()
}

/// The b mark: a rounded frame for the bowl, its left edge carried up as the stem.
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

/// SF Symbols as images (Core Text can't draw their glyphs), made once per name and size.
nonisolated(unsafe) var symbolCache: [String: CGImage] = [:]

func symbol(_ cg: CGContext, _ name: String, size: Double, centre: CGPoint, alpha: Double = 1) {
    guard alpha > 0.001 else { return }
    let key = "\(name)@\(size)"
    if symbolCache[key] == nil {
        let config = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        symbolCache[key] = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
    guard let image = symbolCache[key] else { return }
    // The image is at the screen's scale; draw it at its point size.
    let scale = NSScreen.main?.backingScaleFactor ?? 2
    let w = Double(image.width) / scale, h = Double(image.height) / scale
    cg.saveGState()
    cg.setAlpha(alpha)
    cg.draw(image, in: CGRect(x: centre.x - w / 2, y: centre.y - h / 2, width: w, height: h))
    cg.restoreGState()
}

// MARK: - Components

/// The trackpad: a glass slab with a soft top light.
func trackpad(_ cg: CGContext, _ rect: CGRect, alpha: Double = 1) {
    faded(cg, alpha) {
        shadowed(cg, blur: 60, alpha: 0.8, y: -24) { roundRect(cg, rect, 30, fill: gray(0.13)) }
        cg.saveGState()
        cg.addPath(CGPath(roundedRect: rect, cornerWidth: 30, cornerHeight: 30, transform: nil))
        cg.clip()
        cg.drawLinearGradient(gradient(0.22, 0.1), start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
        cg.drawRadialGradient(glow(0.07), startCenter: CGPoint(x: rect.midX, y: rect.maxY), startRadius: 0,
                              endCenter: CGPoint(x: rect.midX, y: rect.maxY), endRadius: rect.width * 0.7, options: [])
        cg.restoreGState()
        roundRect(cg, rect.insetBy(dx: 0.5, dy: 0.5), 30, stroke: white(0.14))
    }
}

enum Side { case left, right, top, bottom }

/// A lit edge band on a trackpad.
func band(_ cg: CGContext, _ pad: CGRect, _ side: Side, intensity: Double, t: Double) {
    guard intensity > 0 else { return }
    let inset = 0.09, thick = max(pad.width * 0.018, 7)
    let long = 1 - inset * 2
    let rect: CGRect = switch side {
    case .right: CGRect(x: pad.maxX - thick * 2.1, y: pad.minY + pad.height * inset, width: thick, height: pad.height * long)
    case .left: CGRect(x: pad.minX + thick * 1.1, y: pad.minY + pad.height * inset, width: thick, height: pad.height * long)
    case .top: CGRect(x: pad.minX + pad.width * inset, y: pad.maxY - thick * 2.1, width: pad.width * long, height: thick)
    case .bottom: CGRect(x: pad.minX + pad.width * inset, y: pad.minY + thick * 1.1, width: pad.width * long, height: thick)
    }
    cg.saveGState()
    cg.setShadow(offset: .zero, blur: 22 + 18 * pulse(t), color: white(0.75 * intensity))
    roundRect(cg, rect, thick / 2, fill: white(0.92 * intensity))
    cg.restoreGState()
}

func finger(_ cg: CGContext, at point: CGPoint, alpha: Double, pressed: Double = 0, radius: Double = 26) {
    guard alpha > 0.001 else { return }
    let r = radius * (1 - 0.12 * pressed)
    shadowed(cg, blur: 22, alpha: 0.6 * alpha, y: -8) {
        cg.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
        cg.setFillColor(gray(0.95, alpha))
        cg.fillPath()
    }
}

func ripple(_ cg: CGContext, at point: CGPoint, t: Double, start: Double, size: Double = 90) {
    let x = span(t, start, start + 0.6)
    guard x > 0, x < 1 else { return }
    let r = 20 + size * easeOut(x)
    cg.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
    cg.setStrokeColor(white((1 - x) * 0.8))
    cg.setLineWidth(4)
    cg.strokePath()
}

/// A rect inside `d` from top-left fractions, as UI is laid out.
func place(_ d: CGRect, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
    CGRect(x: d.minX + x * d.width, y: d.maxY - (y + h) * d.height, width: w * d.width, height: h * d.height)
}

/// A rounded app tile with a symbol, in greys.
func appTile(_ cg: CGContext, _ rect: CGRect, _ name: String, lift: Double = 0) {
    let radius = rect.width * 0.24
    shadowed(cg, blur: 10, alpha: 0.5, y: -4) { roundRect(cg, rect, radius, fill: gray(0.3)) }
    cg.saveGState()
    cg.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    cg.clip()
    cg.drawLinearGradient(gradient(0.44 + lift * 0.3, 0.2 + lift * 0.2), start: CGPoint(x: 0, y: rect.maxY),
                          end: CGPoint(x: 0, y: rect.minY), options: [])
    cg.restoreGState()
    symbol(cg, name, size: (rect.width * 0.42).rounded(), centre: CGPoint(x: rect.midX, y: rect.midY))
}

let dockApps = ["folder.fill", "globe", "envelope.fill", "music.note", "message.fill", "photo.fill", "calendar", "terminal.fill"]

/// A window: shadow, title bar with three dots and a title, and a body drawn by `content`.
func appWindow(_ cg: CGContext, _ rect: CGRect, title: String, alpha: Double = 1, _ content: (CGRect) -> Void = { _ in }) {
    faded(cg, alpha) {
        shadowed(cg, blur: 30, alpha: 0.6, y: -12) { roundRect(cg, rect, 12, fill: gray(0.15)) }
        let bar = CGRect(x: rect.minX, y: rect.maxY - 34, width: rect.width, height: 34)
        cg.saveGState()
        cg.addPath(CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil))
        cg.clip()
        cg.setFillColor(gray(0.19))
        cg.fill(bar)
        for index in 0 ..< 3 {
            cg.addEllipse(in: CGRect(x: rect.minX + 14 + Double(index) * 20, y: bar.midY - 6, width: 12, height: 12))
        }
        cg.setFillColor(gray(0.38))
        cg.fillPath()
        text(cg, title, .display(.semibold), 14, x: bar.midX, y: bar.midY - 5, alpha: 0.75, align: 0.5)
        content(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - 34))
        cg.restoreGState()
        roundRect(cg, rect.insetBy(dx: 0.5, dy: 0.5), 12, stroke: white(0.12))
    }
}

/// Grey blocks standing in for a page or a document; `seed` varies the layout.
func skeleton(_ cg: CGContext, _ body: CGRect, seed: Int) {
    let widths: [Double] = [0.9, 0.7, 0.82, 0.55, 0.76, 0.64, 0.88, 0.5]
    let hero = place(body, 0.06, 0.08, 0.88, 0.28 + Double(seed % 3) * 0.04)
    roundRect(cg, hero, 10, fill: gray(0.24 + Double(seed % 2) * 0.06))
    var y = 0.46 + Double(seed % 3) * 0.04
    for index in 0 ..< 6 where y < 0.92 {
        let w = widths[(index + seed * 3) % widths.count] * 0.88
        roundRect(cg, place(body, 0.06, y, w, 0.035), 5, fill: gray(0.25))
        y += 0.075
    }
}

// MARK: - The stage: a display and a trackpad

let screenRect = CGRect(x: 110, y: 330, width: 1080, height: 675)
let padRect = CGRect(x: 1300, y: 430, width: 510, height: 320)
let bigPad = CGRect(x: 480, y: 210, width: 960, height: 600)
let secondScreen = CGRect(x: 1270, y: 470, width: 570, height: 340)

/// The display's bezel, wallpaper, menu bar, notch and Dock; `content` draws the apps.
func screen(_ cg: CGContext, _ t: Double, frame: CGRect, alpha: Double, app: String, dim: Double = 0,
            notch: Bool = true, dock: Bool = true, _ content: (CGRect) -> Void) {
    let d = frame.insetBy(dx: 16, dy: 16)
    faded(cg, alpha) {
        shadowed(cg, blur: 80, alpha: 0.9, y: -30) { roundRect(cg, frame, 28, fill: gray(0.05)) }
        roundRect(cg, frame.insetBy(dx: 0.75, dy: 0.75), 28, stroke: gray(0.42, 0.5), lineWidth: 1.5)
        cg.saveGState()
        cg.addPath(CGPath(roundedRect: d, cornerWidth: 14, cornerHeight: 14, transform: nil))
        cg.clip()
        wallpaper(cg, d, t)
        content(d)
        if dock { drawDock(cg, d) }
        menuBar(cg, d, app: app)
        if dim > 0 {
            cg.setFillColor(gray(0, dim))
            cg.fill(d)
        }
        cg.restoreGState()
        if notch {
            let n = CGRect(x: d.midX - d.width * 0.085, y: d.maxY - d.height * 0.036, width: d.width * 0.17, height: d.height * 0.06)
            roundRect(cg, n, 12, fill: gray(0.05))
        }
    }
}

func wallpaper(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    cg.drawLinearGradient(gradient(0.2, 0.05), start: CGPoint(x: d.minX, y: d.maxY), end: CGPoint(x: d.maxX, y: d.minY), options: [])
    let blobs: [(Double, Double, Double, Double)] = [(0.25, 0.3, 0.55, 0.16), (0.78, 0.62, 0.5, 0.12), (0.5, 1.0, 0.7, 0.1)]
    for (index, blob) in blobs.enumerated() {
        let drift = sin(t * 0.3 + Double(index) * 2) * 0.05
        let centre = CGPoint(x: d.minX + (blob.0 + drift) * d.width, y: d.maxY - blob.1 * d.height)
        cg.drawRadialGradient(glow(blob.3), startCenter: centre, startRadius: 0, endCenter: centre, endRadius: blob.2 * d.width, options: [])
    }
}

func menuBar(_ cg: CGContext, _ d: CGRect, app: String) {
    let bar = place(d, 0, 0, 1, 0.042)
    cg.setFillColor(gray(0, 0.32))
    cg.fill(bar)
    let y = bar.midY - 5
    mark(cg, centre: CGPoint(x: bar.minX + 26, y: bar.midY + 1), size: 22, progress: 1, alpha: 0.9)
    var x = bar.minX + 48
    x += text(cg, app, .display(.bold), 13, x: x, y: y, alpha: 0.92) + 18
    for item in ["File", "Edit", "View", "Window", "Help"] {
        x += text(cg, item, .display(.regular), 13, x: x, y: y, alpha: 0.8) + 18
    }
    let clock = text(cg, "Tue 9:41", .display(.medium), 13, x: bar.maxX - 16, y: y, alpha: 0.9, align: 1)
    symbol(cg, "battery.75percent", size: 13, centre: CGPoint(x: bar.maxX - 40 - clock, y: bar.midY), alpha: 0.85)
    symbol(cg, "wifi", size: 12, centre: CGPoint(x: bar.maxX - 76 - clock, y: bar.midY), alpha: 0.85)
}

func drawDock(_ cg: CGContext, _ d: CGRect) {
    let tile = (d.height * 0.058).rounded(), gap = (tile * 0.28).rounded()
    let total = Double(dockApps.count) * tile + Double(dockApps.count - 1) * gap
    let shelf = CGRect(x: d.midX - total / 2 - gap, y: d.minY + 8, width: total + gap * 2, height: tile + gap * 2)
    roundRect(cg, shelf, shelf.height * 0.32, fill: white(0.1), stroke: white(0.14))
    for (index, name) in dockApps.enumerated() {
        appTile(cg, CGRect(x: shelf.minX + gap + Double(index) * (tile + gap), y: shelf.minY + gap, width: tile, height: tile), name)
    }
}

/// The on-screen HUD: a capsule under the menu bar, with a bar or a name.
func screenHUD(_ cg: CGContext, _ d: CGRect, symbol name: String, level: Double?, label: String? = nil, alpha: Double, pop: Double = 1) {
    guard alpha > 0.001 else { return }
    let base = place(d, 0.66, 0.062, 0.31, 0.085)
    let scale = mix(0.9, 1, pop)
    let rect = CGRect(x: base.midX - base.width * scale / 2, y: base.midY - base.height * scale / 2,
                      width: base.width * scale, height: base.height * scale)
    faded(cg, alpha) {
        shadowed(cg, blur: 24, alpha: 0.5, y: -8) { roundRect(cg, rect, rect.height / 2, fill: gray(0.1, 0.9)) }
        roundRect(cg, rect.insetBy(dx: 0.5, dy: 0.5), rect.height / 2, stroke: white(0.14))
        symbol(cg, name, size: 19, centre: CGPoint(x: rect.minX + 34, y: rect.midY))
        if let level {
            let track = CGRect(x: rect.minX + 62, y: rect.midY - 4, width: rect.width - 90, height: 8)
            roundRect(cg, track, 4, fill: white(0.18))
            roundRect(cg, CGRect(x: track.minX, y: track.minY, width: track.width * clamp(level), height: 8), 4, fill: white(0.95))
        }
        if let label { text(cg, label, .display(.semibold), 17, x: rect.minX + 62, y: rect.midY - 6) }
    }
}

/// Eyebrow, headline and caption under the display.
func feature(_ cg: CGContext, _ t: Double, start: Double, end: Double, eyebrow: String, headline: [String], caption: String) {
    guard t > beat(start) - 0.5, t < beat(end) + 0.1 else { return }
    let x = screenRect.minX + 6
    text(cg, eyebrow, .display(.semibold), 26, x: x, y: 262, alpha: shown(t, start, end) * 0.55)
    words(cg, headline, size: 78, x: x, y: 172, t: t, start: start + 0.5, end: end, every: 0.5)
    text(cg, caption, .display(.regular), 30, x: x, y: 116, alpha: shown(t, start + 2, end) * 0.6)
}

/// A gesture legend under the trackpad.
func legend(_ cg: CGContext, _ name: String, _ label: String, alpha: Double) {
    guard alpha > 0.001 else { return }
    let w = textWidth(label, .display(.medium), 22) + 70
    let rect = CGRect(x: padRect.midX - w / 2, y: padRect.minY - 84, width: w, height: 46)
    faded(cg, alpha) {
        roundRect(cg, rect, 23, fill: white(0.07), stroke: white(0.12))
        symbol(cg, name, size: 17, centre: CGPoint(x: rect.minX + 26, y: rect.midY), alpha: 0.8)
        text(cg, label, .display(.medium), 22, x: rect.minX + 48, y: rect.midY - 8, alpha: 0.8)
    }
}

/// Words that land one per `every` beats from `start`, filled silver.
func words(_ cg: CGContext, _ list: [String], size: Double, x: Double, y: Double, t: Double,
           start: Double, end: Double, every: Double = 1, weight: NSFont.Weight = .semibold, align: Double = 0) {
    let face = Face.display(weight)
    let tracking = -size * 0.022
    let space = textWidth(" ", face, size)
    let total = list.map { textWidth($0, face, size, tracking: tracking) }.reduce(0, +) + space * Double(list.count - 1)
    var cursor = x - total * align
    for (index, word) in list.enumerated() {
        let lands = beat(start + Double(index) * every)
        let appear = easeBack(span(t, lands - 0.1, lands + 0.35))
        let alpha = min(clamp(appear * 1.5), 1 - easeInOut(span(t, beat(end) - 0.3, beat(end))))
        let w = shinyText(cg, word, face, size, x: cursor, y: y - (1 - appear) * size * 0.35, alpha: alpha, tracking: tracking)
        cursor += w + space
    }
}

// MARK: - Scenes (times in beats)

let centre = CGPoint(x: Double(width) / 2, y: Double(height) / 2)
let icon = NSImage(contentsOfFile: "Resources/AppIcon.png")?.cgImage(forProposedRect: nil, context: nil, hints: nil)

/// A fixed grain, tiled at a jittered offset each frame: film, not flat digital black.
let grain: CGImage = {
    var noise = Noise()
    let side = 256
    var bytes = [UInt8](repeating: 0, count: side * side)
    for index in bytes.indices { bytes[index] = UInt8(127 + noise.next() * 127) }
    let provider = CGDataProvider(data: Data(bytes) as CFData)!
    return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side, space: grays,
                   bitmapInfo: CGBitmapInfo(rawValue: 0), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}()

func background(_ cg: CGContext, _ t: Double) {
    cg.setFillColor(gray(0.015))
    cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let drift = sin(t * 0.25) * 200
    let top = CGGradient(colorsSpace: grays, colors: [gray(0.13 + 0.03 * pulse(t)), gray(0.015, 0)] as CFArray, locations: [0, 1])!
    cg.drawRadialGradient(top, startCenter: CGPoint(x: 700 + drift, y: 1050), startRadius: 0,
                          endCenter: CGPoint(x: 700 + drift, y: 1050), endRadius: 1300, options: [])
    cg.drawRadialGradient(glow(0.05), startCenter: CGPoint(x: 1500, y: -200), startRadius: 0,
                          endCenter: CGPoint(x: 1500, y: -200), endRadius: 900, options: [])
}

func overlayGrain(_ cg: CGContext, _ frame: Int) {
    cg.saveGState()
    cg.setAlpha(0.04)
    cg.setBlendMode(.overlay)
    cg.draw(grain, in: CGRect(x: -Double((frame * 73) % 256), y: -Double((frame * 41) % 256), width: 256, height: 256), byTiling: true)
    cg.restoreGState()
}

func opening(_ cg: CGContext, _ t: Double) {
    let alpha = 1 - easeInOut(span(t, beat(7.4), beat(8)))
    guard alpha > 0 else { return }
    let drawn = span(t, beat(0.5), beat(3))
    let slide = easeInOut(span(t, beat(3), beat(4)))
    let markCentre = CGPoint(x: centre.x - 270 * slide, y: centre.y + 10)
    mark(cg, centre: markCentre, size: mix(420, 300, slide), progress: drawn, alpha: alpha)
    let word = easeBack(span(t, beat(4), beat(4.8)))
    shinyText(cg, "bezel", .display(.semibold), 230, x: centre.x - 120 + (1 - word) * 60, y: centre.y - 50,
              alpha: clamp(word) * alpha, tracking: -9)
    let write = easeInOut(span(t, beat(5), beat(6.5)))
    if write > 0 {
        cg.saveGState()
        cg.clip(to: CGRect(x: centre.x - 110, y: centre.y - 200, width: 460 * write, height: 140))
        text(cg, "by Apurva", .signature, 64, x: centre.x - 100, y: centre.y - 150, alpha: alpha * 0.8)
        cg.restoreGState()
    }
    text(cg, "FOR THE MAC", .display(.medium), 24, x: centre.x, y: 170, alpha: shown(t, 5.5, 8) * 0.4, align: 0.5, tracking: 8)
}

func claim(_ cg: CGContext, _ t: Double) {
    guard t < beat(12.2) else { return }
    words(cg, ["Your", "trackpad"], size: 140, x: centre.x, y: centre.y + 70, t: t, start: 8, end: 12, weight: .light, align: 0.5)
    words(cg, ["has", "edges."], size: 180, x: centre.x, y: centre.y - 140, t: t, start: 10, end: 12, weight: .bold, align: 0.5)
}

/// The trackpad grows in, each edge lights on its beat with what it does, then it moves aside for the display.
func edgesIntro(_ cg: CGContext, _ t: Double) {
    let appear = easeOut(span(t, beat(11.8), beat(12.6)))
    guard appear > 0, t < beat(16.5) else { return }
    let morph = easeInOut(span(t, beat(15.5), beat(16.5)))
    let start = bigPad.insetBy(dx: 60 * (1 - appear), dy: 40 * (1 - appear))
    let pad = mix(start, padRect, morph)
    trackpad(cg, pad, alpha: appear)
    let labelAlpha = 1 - morph
    let labels: [(Side, Double, String, CGPoint, Double)] = [
        (.right, 12.5, "volume", CGPoint(x: bigPad.maxX + 40, y: bigPad.midY - 10), 0),
        (.left, 13, "brightness", CGPoint(x: bigPad.minX - 40, y: bigPad.midY - 10), 1),
        (.top, 13.5, "tabs · zoom · seek", CGPoint(x: bigPad.midX, y: bigPad.maxY + 34), 0.5),
        (.bottom, 14, "tracks · apps", CGPoint(x: bigPad.midX, y: bigPad.minY - 56), 0.5),
    ]
    for (side, lights, label, at, align) in labels {
        let on = easeOut(span(t, beat(lights) - 0.05, beat(lights) + 0.25))
        band(cg, pad, side, intensity: on * (1 - morph * 0.85), t: t)
        text(cg, label, .display(.medium), 34, x: at.x, y: at.y, alpha: on * labelAlpha * 0.8, align: align)
    }
    let cornersOn = easeOut(span(t, beat(14.5), beat(14.8)))
    for (x, y) in [(0.06, 0.9), (0.94, 0.9), (0.06, 0.1), (0.94, 0.1)] {
        let point = CGPoint(x: pad.minX + x * pad.width, y: pad.minY + y * pad.height)
        let r = 9.0 * cornersOn
        cg.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
        cg.setFillColor(white(0.9 * cornersOn * labelAlpha))
        cg.fillPath()
    }
    text(cg, "and four corners", .display(.medium), 30, x: bigPad.maxX + 40, y: bigPad.maxY - 30, alpha: cornersOn * labelAlpha * 0.6)
}

// MARK: Stage scenes

func volumeLevel(_ t: Double) -> Double { mix(0.25, 0.94, easeInOut(span(t, beat(17), beat(22)))) }
func brightnessLevel(_ t: Double) -> Double { mix(0.2, 1, easeInOut(span(t, beat(25), beat(30)))) }

/// The display's contents across the stage scenes, picked by beat.
func stageScreen(_ cg: CGContext, _ t: Double) {
    let b = t / beat(1)
    let alpha = min(easeOut(span(t, beat(15.6), beat(16.6))), 1 - easeInOut(span(t, beat(71.5), beat(72.2))))
    guard alpha > 0 else { return }
    let rise = (1 - easeOut(span(t, beat(15.6), beat(16.8)))) * 60
    let frame = screenRect.offsetBy(dx: 0, dy: -rise)
    let apps = ["Music", "Photos", "Browser", "Notes", "Music", "Browser", "Terminal"]
    let scene = min(max(Int((b - 16) / 8), 0), 6)
    let dim = scene == 1 ? 0.62 * (1 - brightnessLevel(t)) : 0
    screen(cg, t, frame: frame, alpha: alpha, app: apps[scene], dim: dim) { d in
        switch scene {
        case 0: volumeScreen(cg, d, t)
        case 1: brightnessScreen(cg, d)
        case 2: tabsScreen(cg, d, t)
        case 3: missionScreen(cg, d, t)
        case 4: outputScreen(cg, d, t)
        case 5: windowsScreen(cg, d, t)
        default: switcherScreen(cg, d, t)
        }
    }
    if scene == 1 {
        // The HUD sits above the dimming, as the real one does.
        screenHUD(cg, frame.insetBy(dx: 16, dy: 16), symbol: "sun.max.fill", level: brightnessLevel(t),
                  alpha: shown(t, 25, 31.6) * alpha, pop: easeBack(span(t, beat(25), beat(25.6))))
    }
}

func player(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    appWindow(cg, place(d, 0.2, 0.2, 0.46, 0.5), title: "Music") { body in
        let art = CGRect(x: body.minX + 24, y: body.minY + 24, width: body.height - 48, height: body.height - 48)
        cg.saveGState()
        cg.addPath(CGPath(roundedRect: art, cornerWidth: 12, cornerHeight: 12, transform: nil))
        cg.clip()
        cg.drawLinearGradient(gradient(0.62, 0.12), start: CGPoint(x: art.minX, y: art.maxY), end: CGPoint(x: art.maxX, y: art.minY), options: [])
        for ring in 1 ... 6 {
            let r = art.width * 0.07 * Double(ring)
            cg.addEllipse(in: CGRect(x: art.midX - r, y: art.midY - r, width: r * 2, height: r * 2))
        }
        cg.setStrokeColor(white(0.12))
        cg.setLineWidth(2)
        cg.strokePath()
        cg.restoreGState()
        let x = art.maxX + 26
        text(cg, "Night Drive", .display(.semibold), 26, x: x, y: art.maxY - 34)
        text(cg, "bezel sessions", .display(.regular), 18, x: x, y: art.maxY - 62, alpha: 0.55)
        let track = CGRect(x: x, y: art.minY + 70, width: body.maxX - x - 28, height: 5)
        roundRect(cg, track, 2.5, fill: white(0.16))
        roundRect(cg, CGRect(x: track.minX, y: track.minY, width: track.width * (0.3 + 0.004 * t), height: 5), 2.5, fill: white(0.85))
        symbol(cg, "backward.fill", size: 20, centre: CGPoint(x: track.midX - 64, y: art.minY + 28), alpha: 0.8)
        symbol(cg, "pause.fill", size: 26, centre: CGPoint(x: track.midX, y: art.minY + 28))
        symbol(cg, "forward.fill", size: 20, centre: CGPoint(x: track.midX + 64, y: art.minY + 28), alpha: 0.8)
    }
}

func volumeScreen(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    player(cg, d, t)
    screenHUD(cg, d, symbol: "speaker.wave.3.fill", level: volumeLevel(t), alpha: shown(t, 17, 23.6),
              pop: easeBack(span(t, beat(17), beat(17.6))))
}

func brightnessScreen(_ cg: CGContext, _ d: CGRect) {
    appWindow(cg, place(d, 0.14, 0.14, 0.6, 0.66), title: "Photos") { body in
        let photo = body.insetBy(dx: 18, dy: 18)
        cg.saveGState()
        cg.clip(to: photo)
        cg.drawLinearGradient(gradient(0.72, 0.3), start: CGPoint(x: 0, y: photo.maxY), end: CGPoint(x: 0, y: photo.minY), options: [])
        let sun = CGPoint(x: photo.minX + photo.width * 0.7, y: photo.minY + photo.height * 0.62)
        cg.addEllipse(in: CGRect(x: sun.x - 40, y: sun.y - 40, width: 80, height: 80))
        cg.setFillColor(white(0.92))
        cg.fillPath()
        for (level, offset, peak) in [(0.4, 0.0, 0.62), (0.22, 0.35, 0.45), (0.1, 0.1, 0.28)] {
            cg.move(to: CGPoint(x: photo.minX, y: photo.minY))
            for step in 0 ... 12 {
                let x = Double(step) / 12
                let y = peak * (0.55 + 0.45 * sin((x + offset) * 7.5))
                cg.addLine(to: CGPoint(x: photo.minX + x * photo.width, y: photo.minY + y * photo.height))
            }
            cg.addLine(to: CGPoint(x: photo.maxX, y: photo.minY))
            cg.closePath()
            cg.setFillColor(gray(level))
            cg.fillPath()
        }
        cg.restoreGState()
    }
}

let tabNames = ["Inbox", "Pull requests", "Docs", "Dashboard"]
let hosts = ["mail.example.com", "code.example.com/pulls", "docs.example.com", "metrics.example.com"]

func tabsScreen(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    let active = min(max(Int(floor((t - beat(35)) / beat(1))) + 1, 0), 3)
    appWindow(cg, place(d, 0.06, 0.08, 0.88, 0.78), title: "") { body in
        let bar = CGRect(x: body.minX, y: body.maxY - 46, width: body.width, height: 46)
        cg.setFillColor(gray(0.12))
        cg.fill(bar)
        let tabWidth = (body.width - 120) / 4
        for (index, name) in tabNames.enumerated() {
            let tab = CGRect(x: body.minX + 100 + Double(index) * tabWidth, y: bar.minY + 8, width: tabWidth - 8, height: 30)
            if index == active { roundRect(cg, tab, 9, fill: gray(0.25)) }
            text(cg, name, .display(.medium), 14, x: tab.minX + 14, y: tab.midY - 5, alpha: index == active ? 0.95 : 0.5)
        }
        let address = CGRect(x: body.midX - 220, y: bar.minY - 40, width: 440, height: 28)
        roundRect(cg, address, 8, fill: gray(0.2))
        text(cg, hosts[active], .display(.regular), 13, x: address.midX, y: address.midY - 5, alpha: 0.6, align: 0.5)
        skeleton(cg, CGRect(x: body.minX, y: body.minY, width: body.width, height: body.height - 92), seed: active)
    }
}

/// Three windows that spread into Mission Control when the corner is tapped.
func missionScreen(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    let spread = easeInOut(span(t, beat(42.4), beat(43.4))) * (1 - easeInOut(span(t, beat(46.4), beat(47.4))))
    if spread > 0 {
        cg.setFillColor(gray(0, 0.4 * spread))
        cg.fill(d)
    }
    let rests = [place(d, 0.12, 0.14, 0.5, 0.55), place(d, 0.36, 0.22, 0.52, 0.56), place(d, 0.22, 0.3, 0.46, 0.5)]
    let grid = [place(d, 0.05, 0.12, 0.42, 0.34), place(d, 0.53, 0.12, 0.42, 0.34), place(d, 0.29, 0.52, 0.42, 0.34)]
    let titles = ["Notes", "Browser", "Music"]
    for index in 0 ..< 3 {
        let rect = mix(rests[index], grid[index], spread)
        appWindow(cg, rect, title: titles[index]) { body in skeleton(cg, body, seed: index + 1) }
        text(cg, titles[index], .display(.medium), 15, x: rect.midX, y: rect.minY - 22, alpha: spread * 0.8, align: 0.5)
    }
}

let outputs: [(String, String)] = [("headphones", "Headphones"), ("laptopcomputer", "Built-in Speakers"), ("homepod.fill", "Living Room")]
let outputTaps: [Double] = [49, 51, 53]

func outputScreen(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    player(cg, d, t)
    guard let last = outputTaps.lastIndex(where: { t >= beat($0) }) else { return }
    screenHUD(cg, d, symbol: outputs[last].0, level: nil, label: outputs[last].1, alpha: shown(t, 49, 55.6),
              pop: easeBack(span(t, beat(outputTaps[last]), beat(outputTaps[last]) + 0.3)))
}

let snaps: [Double] = [57, 58, 59]

/// Where the window is at `t`: a half, two thirds, a third, then thrown to the next display.
func windowFrame(_ t: Double) -> CGRect {
    let d = screenRect.insetBy(dx: 16, dy: 16)
    let full = place(d, 0, 0.042, 1, 0.83)
    let goals = [
        CGRect(x: full.minX, y: full.minY, width: full.width / 2, height: full.height),
        CGRect(x: full.minX, y: full.minY, width: full.width * 2 / 3, height: full.height),
        CGRect(x: full.minX, y: full.minY, width: full.width / 3, height: full.height),
    ]
    var frame = place(d, 0.22, 0.12, 0.56, 0.66)
    for (at, goal) in zip(snaps, goals) { frame = mix(frame, goal, easeBack(span(t, beat(at), beat(at) + 0.35))) }
    let target = secondScreen.insetBy(dx: 16, dy: 16)
    let landing = CGRect(x: target.minX, y: target.minY, width: target.width / 2, height: target.height * 0.93)
    return mix(frame, landing, easeInOut(span(t, beat(61.5), beat(62.5))))
}

func thrownWindow(_ cg: CGContext, _ t: Double) {
    appWindow(cg, windowFrame(t), title: "Browser") { body in skeleton(cg, body, seed: 2) }
}

func windowsScreen(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    // Before the throw the window lives on this display; the flight is drawn above both.
    guard t < beat(61.5) else { return }
    for at in snaps {
        let preview = shown(t, at - 0.35, at + 0.1, fade: 0.08)
        if preview > 0 {
            roundRect(cg, windowFrame(beat(at) + 0.5).insetBy(dx: 6, dy: 6), 12, fill: white(0.08 * preview),
                      stroke: white(0.5 * preview), lineWidth: 2)
        }
    }
    thrownWindow(cg, t)
}

let switcherApps = ["globe", "envelope.fill", "music.note", "message.fill", "terminal.fill", "photo.fill"]
let switcherNames = ["Browser", "Mail", "Music", "Messages", "Terminal", "Photos"]
let switcherSteps: [Double] = [65, 66, 67]

/// The ⌘Tab selection: it opens on the next app, then steps once a beat to Terminal.
func switcherPosition(_ t: Double) -> Double {
    let raw = (t - beat(65)) / beat(1)
    let whole = floor(raw)
    let to = min(max(whole + 2, 1), 4), from = min(max(whole + 1, 1), 4)
    return mix(from, to, easeBack(clamp((raw - whole) / 0.4)))
}

func switcherScreen(_ cg: CGContext, _ d: CGRect, _ t: Double) {
    let landed = easeOut(span(t, beat(69), beat(69.6)))
    appWindow(cg, place(d, 0.1, 0.12, 0.5, 0.5), title: "Browser", alpha: 1 - landed * 0.4) { body in skeleton(cg, body, seed: 0) }
    if landed > 0 {
        appWindow(cg, place(d, 0.24, mix(0.24, 0.16, landed), 0.56, 0.6), title: "Terminal", alpha: landed) { body in
            let lines = ["$ swift build -c release", "Compiling bezel…", "Build complete!  (2.41s)", "$ open build/Bezel.app", "$ _"]
            for (index, entry) in lines.enumerated() {
                text(cg, entry, .mono, 17, x: body.minX + 24, y: body.maxY - 40 - Double(index) * 30,
                     alpha: shown(t, 69.3 + Double(index) * 0.25, 72, fade: 0.05) * 0.85)
            }
        }
    }
    let visible = shown(t, 64.9, 69.1, fade: 0.15)
    guard visible > 0 else { return }
    let tile = (d.height * 0.13).rounded(), gap = (tile * 0.3).rounded()
    let total = Double(switcherApps.count) * tile + Double(switcherApps.count - 1) * gap
    let panel = CGRect(x: d.midX - total / 2 - gap, y: d.midY - tile / 2 - gap, width: total + gap * 2, height: tile + gap * 2)
    let position = switcherPosition(t)
    let selected = Int(position.rounded())
    faded(cg, visible) {
        shadowed(cg, blur: 40, alpha: 0.6, y: -12) { roundRect(cg, panel, 26, fill: gray(0.12, 0.92)) }
        roundRect(cg, panel.insetBy(dx: 0.5, dy: 0.5), 26, stroke: white(0.14))
        let highlight = CGRect(x: panel.minX + gap * 0.5 + position * (tile + gap), y: panel.minY + gap * 0.5, width: tile + gap, height: tile + gap)
        roundRect(cg, highlight, 20, fill: white(0.16))
        for (index, name) in switcherApps.enumerated() {
            let rect = CGRect(x: panel.minX + gap + Double(index) * (tile + gap), y: panel.minY + gap, width: tile, height: tile)
            appTile(cg, rect, name, lift: index == selected ? 0.3 : 0)
        }
        text(cg, switcherNames[selected], .display(.medium), 16, x: d.midX, y: panel.minY - 26, alpha: 0.85, align: 0.5)
    }
}

/// The trackpad half of the stage: which edge is lit and what the finger does.
func stagePad(_ cg: CGContext, _ t: Double) {
    let b = t / beat(1)
    guard b >= 16.5, b < 72.5 else { return }
    let leave = 1 - easeInOut(span(t, beat(71.5), beat(72.2)))
    let swap = easeInOut(span(t, beat(59.6), beat(60.4))) * (1 - easeInOut(span(t, beat(63.4), beat(64.2))))
    secondDisplay(cg, t, alpha: swap * leave)
    faded(cg, leave * (1 - swap)) { padScene(cg, t, b) }
}

func padScene(_ cg: CGContext, _ t: Double, _ b: Double) {
    let pad = padRect
    trackpad(cg, pad)
    let inset = pad.height * 0.16
    if b < 24 {
        let slide = easeInOut(span(t, beat(17), beat(22)))
        band(cg, pad, .right, intensity: shown(t, 16.6, 23.4), t: t)
        finger(cg, at: CGPoint(x: pad.maxX - 20, y: mix(pad.minY + inset, pad.maxY - inset, slide)), alpha: shown(t, 16.6, 22.8))
        legend(cg, "arrow.up.and.down", "Slide the right edge", alpha: shown(t, 16.6, 24))
    } else if b < 32 {
        let slide = easeInOut(span(t, beat(25), beat(30)))
        band(cg, pad, .left, intensity: shown(t, 24.6, 31.4), t: t)
        finger(cg, at: CGPoint(x: pad.minX + 20, y: mix(pad.minY + inset, pad.maxY - inset, slide)), alpha: shown(t, 24.6, 30.8))
        legend(cg, "arrow.up.and.down", "Slide the left edge", alpha: shown(t, 24.2, 32))
    } else if b < 40 {
        let slide = easeInOut(span(t, beat(34.6), beat(37.4)))
        band(cg, pad, .top, intensity: shown(t, 32.6, 39.4), t: t)
        finger(cg, at: CGPoint(x: mix(pad.minX + inset, pad.maxX - inset, slide), y: pad.maxY - 20), alpha: shown(t, 33.6, 38.6))
        legend(cg, "arrow.left.and.right", "Slide the top edge", alpha: shown(t, 32.2, 40))
    } else if b < 48 {
        let corner = CGPoint(x: pad.minX + 34, y: pad.maxY - 34)
        ripple(cg, at: corner, t: t, start: beat(42))
        ripple(cg, at: corner, t: t, start: beat(42.25))
        let tap = max(shown(t, 41.95, 42.1, fade: 0.04), shown(t, 42.2, 42.35, fade: 0.04))
        finger(cg, at: corner, alpha: shown(t, 41.2, 43.4, fade: 0.2), pressed: tap)
        legend(cg, "hand.tap.fill", "Double-tap a corner", alpha: shown(t, 40.2, 48))
    } else if b < 56 {
        let corner = CGPoint(x: pad.maxX - 34, y: pad.maxY - 34)
        for at in outputTaps {
            ripple(cg, at: corner, t: t, start: beat(at), size: 70)
            ripple(cg, at: corner, t: t, start: beat(at + 0.25), size: 70)
        }
        finger(cg, at: corner, alpha: shown(t, 48.5, 54, fade: 0.2))
        legend(cg, "hand.tap.fill", "Double-tap the top right", alpha: shown(t, 48.2, 56))
    } else if b < 64 {
        // Two fingers, swiping left once a beat on the title bar.
        for at in snaps {
            let move = easeInOut(span(t, beat(at) - 0.3, beat(at) + 0.05))
            let visible = shown(t, at - 0.4, at + 0.15, fade: 0.08)
            for offset in [-24.0, 24] {
                finger(cg, at: CGPoint(x: pad.midX + 90 - 180 * move + offset, y: pad.midY + 20), alpha: visible, radius: 22)
            }
        }
        legend(cg, "hand.draw.fill", "Two fingers on a title bar", alpha: shown(t, 56.2, 60))
    } else {
        let slide = easeInOut(span(t, beat(64.6), beat(67.4)))
        band(cg, pad, .bottom, intensity: shown(t, 64.4, 69.2), t: t)
        finger(cg, at: CGPoint(x: mix(pad.minX + inset, pad.maxX - inset, slide), y: pad.minY + 20), alpha: shown(t, 64.4, 69))
        legend(cg, "arrow.left.and.right", "Slide the bottom edge", alpha: shown(t, 64.2, 72))
    }
}

/// The external display the window is thrown to.
func secondDisplay(_ cg: CGContext, _ t: Double, alpha: Double) {
    guard alpha > 0.001 else { return }
    let stand = CGRect(x: secondScreen.midX - 50, y: secondScreen.minY - 70, width: 100, height: 72)
    faded(cg, alpha) {
        roundRect(cg, stand, 6, fill: gray(0.12))
        roundRect(cg, CGRect(x: stand.midX - 110, y: stand.minY - 8, width: 220, height: 12), 6, fill: gray(0.14))
    }
    screen(cg, t, frame: secondScreen, alpha: alpha, app: "Browser", notch: false, dock: false) { _ in
        if t >= beat(62.5) { thrownWindow(cg, t) }
    }
    if t >= beat(61.5) && t < beat(62.5) { thrownWindow(cg, t) }
}

func stageText(_ cg: CGContext, _ t: Double) {
    feature(cg, t, start: 16, end: 24, eyebrow: "Right edge", headline: ["Volume,", "by", "the", "step."],
            caption: "The same 16 steps as the keys, with a tick you can feel.")
    feature(cg, t, start: 24, end: 32, eyebrow: "Left edge", headline: ["Brightness,", "any", "screen."],
            caption: "The display under your pointer. External monitors too.")
    feature(cg, t, start: 32, end: 40, eyebrow: "Top edge", headline: ["It", "follows", "the", "app."],
            caption: "Tabs in your browser. Zoom in design tools. Seeking in players.")
    feature(cg, t, start: 40, end: 48, eyebrow: "Corners", headline: ["Double-tap", "a", "corner."],
            caption: "Mission Control, mute, lock, a shortcut, an app or a link.")
    feature(cg, t, start: 48, end: 56, eyebrow: "Sound output", headline: ["Hop", "between", "speakers."],
            caption: "Each tap moves the sound to the next output.")
    feature(cg, t, start: 56, end: 64, eyebrow: "Title bar", headline: ["Snap.", "Cycle.", "Throw."],
            caption: "A half, then ⅔ and ⅓. Swipe further for the next display.")
    feature(cg, t, start: 64, end: 72, eyebrow: "Bottom edge", headline: ["Switch", "apps", "in", "a", "slide."],
            caption: "Step through your apps, lift to land.")
}

// MARK: Closing scenes

let details: [(String, String, String)] = [
    ("hand.tap.fill", "Haptic ticks", "Every step, felt in the glass."),
    ("gamecontroller.fill", "Out of your way", "Pauses in games and apps you pick."),
    ("keyboard", "Palm aware", "Ignores the edges right after you type."),
    ("cursorarrow", "Pointer stays put", "Slide an edge, the cursor doesn't move."),
    ("display.2", "Every display", "Brightness over DDC, on the screen you're on."),
    ("lock.shield.fill", "Private by design", "No network code. No analytics. Open source."),
]

func bento(_ cg: CGContext, _ t: Double) {
    let out = 1 - easeInOut(span(t, beat(79.4), beat(80)))
    guard t > beat(72), out > 0 else { return }
    words(cg, ["The", "details."], size: 96, x: centre.x, y: 880, t: t, start: 72.5, end: 80, align: 0.5)
    let cols = 3, tileW = 540.0, tileH = 290.0, gap = 28.0
    let left = centre.x - (Double(cols) * tileW + Double(cols - 1) * gap) / 2
    for (index, item) in details.enumerated() {
        let col = Double(index % cols), row = Double(index / cols)
        let lands = beat(73.5 + Double(index) * 0.5)
        let appear = easeBack(span(t, lands, lands + 0.45))
        let rect = CGRect(x: left + col * (tileW + gap), y: 470 - row * (tileH + gap) - (1 - appear) * 40, width: tileW, height: tileH)
        faded(cg, clamp(appear * 1.4) * out) {
            roundRect(cg, rect, 34, fill: gray(0.075))
            cg.saveGState()
            cg.addPath(CGPath(roundedRect: rect, cornerWidth: 34, cornerHeight: 34, transform: nil))
            cg.clip()
            cg.drawRadialGradient(glow(0.07), startCenter: CGPoint(x: rect.minX, y: rect.maxY), startRadius: 0,
                                  endCenter: CGPoint(x: rect.minX, y: rect.maxY), endRadius: rect.width, options: [])
            cg.restoreGState()
            roundRect(cg, rect.insetBy(dx: 0.5, dy: 0.5), 34, stroke: white(0.1))
            symbol(cg, item.0, size: 46, centre: CGPoint(x: rect.minX + 68, y: rect.maxY - 72))
            shinyText(cg, item.1, .display(.semibold), 40, x: rect.minX + 36, y: rect.minY + 92, tracking: -0.8)
            text(cg, item.2, .display(.regular), 24, x: rect.minX + 36, y: rect.minY + 46, alpha: 0.55)
        }
    }
}

func numbers(_ cg: CGContext, _ t: Double) {
    let out = 1 - easeInOut(span(t, beat(87.4), beat(88)))
    guard t > beat(79.8), out > 0 else { return }
    text(cg, "Runs all day. Costs nothing.", .display(.semibold), 34, x: centre.x, y: 800, alpha: shown(t, 80, 88) * 0.55, align: 0.5)
    let stats: [(String, String, Double)] = [("0.0%", "CPU at rest", 80), ("11 MB", "of memory", 81), ("0", "timers, 0 polling", 82)]
    for (index, stat) in stats.enumerated() {
        let x = centre.x + Double(index - 1) * 560
        let appear = easeBack(span(t, beat(stat.2) - 0.1, beat(stat.2) + 0.35))
        let alpha = clamp(appear * 1.3) * out
        shinyText(cg, stat.0, .display(.bold), 190, x: x, y: 470 - (1 - appear) * 50, alpha: alpha, align: 0.5, tracking: -7)
        text(cg, stat.1, .display(.regular), 36, x: x, y: 400, alpha: alpha * 0.6, align: 0.5)
    }
    roundRect(cg, CGRect(x: centre.x - 840, y: 330, width: 1680, height: 1), 0, fill: white(0.12 * shown(t, 83, 88)))
    text(cg, "Touches are read only while a finger is down. Between gestures, bezel does nothing at all.",
         .display(.regular), 28, x: centre.x, y: 270, alpha: shown(t, 83, 88) * 0.5, align: 0.5)
}

func ending(_ cg: CGContext, _ t: Double) {
    let appear = easeBack(span(t, beat(88), beat(89.4)))
    guard appear > 0 else { return }
    if let icon {
        let size = 300 * mix(0.7, 1, clamp(appear))
        shadowed(cg, blur: 60, alpha: 0.8, y: -20) {
            cg.setAlpha(clamp(appear * 1.2))
            cg.draw(icon, in: CGRect(x: centre.x - size / 2, y: 680 - size / 2, width: size, height: size))
        }
    }
    let word = easeOut(span(t, beat(89), beat(90.2)))
    shinyText(cg, "bezel", .display(.semibold), 150, x: centre.x, y: 370 - (1 - word) * 30, alpha: word, align: 0.5, tracking: -6)
    let write = easeInOut(span(t, beat(90), beat(91.5)))
    if write > 0 {
        cg.saveGState()
        cg.clip(to: CGRect(x: centre.x - 200, y: 240, width: 400 * write, height: 110))
        text(cg, "by Apurva", .signature, 50, x: centre.x, y: 292, alpha: 0.8, align: 0.5)
        cg.restoreGState()
    }
    let cta = easeOut(span(t, beat(91), beat(92.2)))
    if cta > 0 {
        let label = "Download for Mac"
        let w = textWidth(label, .display(.semibold), 28) + 64
        let pill = CGRect(x: centre.x - w / 2, y: 150 - (1 - cta) * 16, width: w, height: 62)
        roundRect(cg, pill, 31, fill: white(0.94 * cta))
        text(cg, label, .display(.semibold), 28, x: centre.x, y: pill.minY + 21, alpha: cta, align: 0.5, color: 0.05)
    }
    text(cg, "Free and open source  ·  github.com/apurvamukherjee/bezel", .display(.regular), 26, x: centre.x, y: 86,
         alpha: easeOut(span(t, beat(92), beat(93.2))) * 0.5, align: 0.5)
}

func render(_ t: Double, frame: Int, into cg: CGContext) {
    background(cg, t)
    opening(cg, t)
    claim(cg, t)
    edgesIntro(cg, t)
    stageScreen(cg, t)
    stagePad(cg, t)
    stageText(cg, t)
    bento(cg, t)
    numbers(cg, t)
    ending(cg, t)
    let light = flash(t) * 0.1
    if light > 0 {
        cg.setFillColor(white(light))
        cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    overlayGrain(cg, frame)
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

    func chord(at time: Double, length: Double, notes: [Double], gain: Double = 0.07, cutoff: Double = 1100) {
        for (index, note) in notes.enumerated() {
            for detune in [-0.004, 0.004] {
                saw(at: time, length: length, frequency: note * (1 + detune), cutoff: cutoff, gain: gain,
                    attack: 0.35, release: 0.6, pan: detune > 0 ? 0.4 : -0.4 + Double(index) * 0.05)
            }
        }
    }

    /// A soft bell, for the breakdown.
    func bell(at time: Double, frequency: Double, gain: Double = 0.08) {
        add(at: time, length: 1.2, gain: gain, pan: 0.2) { t in
            (sin(2 * .pi * frequency * t) + 0.3 * sin(2 * .pi * frequency * 2.01 * t)) * exp(-t * 3.5)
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

    /// Air moving past: noise swept up and back down, for a window flying.
    func whoosh(at time: Double, length: Double, gain: Double = 0.22) {
        var low = 0.0
        add(at: time, length: length, gain: gain, pan: 0.2) { t in
            let x = t / length
            let cutoff = 300 + 3500 * sin(.pi * x)
            low += (1 - exp(-2 * .pi * cutoff / sampleRate)) * (self.noise.next() - low)
            return low * sin(.pi * x)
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

    /// A small dry tick, like the trackpad's haptic one.
    func tick(at time: Double, gain: Double = 0.25) {
        add(at: time, length: 0.03, gain: gain, pan: -0.2) { t in sin(2 * .pi * 2400 * t) * exp(-t * 180) }
    }
}

/// The times a level crosses each 1/16 step, so the haptic ticks are heard where the bar moves.
func stepCrossings(_ level: (Double) -> Double, from start: Double, to end: Double) -> [Double] {
    var times: [Double] = []
    var last = Int(level(start) * 16)
    var t = start
    while t < end {
        let now = Int(level(t) * 16)
        if now != last { times.append(t) }
        last = now
        t += 1 / 120
    }
    return times
}

func score() -> Track {
    let track = Track(seconds: duration)
    // A minor, F, C, G: one chord a bar, bass an octave and more below.
    let progression: [(bass: Double, notes: [Double])] = [
        (55.0, [220, 261.63, 329.63]), (43.65, [174.61, 220, 261.63]),
        (65.41, [261.63, 329.63, 392]), (49.0, [196, 246.94, 293.66]),
    ]
    for bar in 0 ..< 24 {
        let first = Double(bar * 4)
        let start = beat(first)
        let chord = progression[bar % 4]
        let breakdown = first >= 72 && first < 80
        let quiet = bar < 2 || bar >= 22 || breakdown
        track.chord(at: start, length: beat(4) - 0.05, notes: chord.notes, gain: quiet ? 0.085 : 0.05, cutoff: breakdown ? 700 : 1100)
        if breakdown {
            for step in 0 ..< 4 { track.bell(at: beat(first + Double(step)), frequency: chord.notes[step % 3] * 2) }
        }
        for step in 0 ..< 8 where inGroove(first) {
            let time = start + beat(Double(step) * 0.5)
            let octave = step % 2 == 1 ? 2.0 : 1.0
            track.saw(at: time + 0.03, length: beat(0.5) - 0.06, frequency: chord.bass * octave, cutoff: 380, gain: 0.32)
        }
    }
    for index in 0 ..< 96 {
        let b = Double(index)
        let time = beat(b)
        if inGroove(b) {
            track.kick(at: time)
            if index % 4 == 1 || index % 4 == 3 { track.clap(at: time) }
            track.hat(at: time + beat(0.5), open: index % 4 == 3)
            track.hat(at: time, gain: 0.08)
        } else if b >= 72 && b < 80 {
            track.hat(at: time + beat(0.5), gain: 0.07)
        }
    }
    // Builds: claps doubling up into the numbers and into the end card.
    for step in 0 ..< 16 { track.clap(at: beat(76 + Double(step) * 0.25), gain: 0.08 + Double(step) * 0.018) }
    for step in 0 ..< 16 { track.clap(at: beat(84 + Double(step) * 0.25), gain: 0.1 + Double(step) * 0.02) }
    track.riser(from: beat(4), to: beat(8))
    track.riser(from: beat(76), to: beat(80))
    track.riser(from: beat(84), to: beat(88))
    track.impact(at: beat(0.5), gain: 0.5)
    track.impact(at: beat(4), gain: 0.45)
    for cut in cuts { track.impact(at: beat(cut)) }
    for scene in scenes { track.impact(at: beat(scene), gain: 0.35) }
    // The picture's own sounds.
    for at in [12.5, 13, 13.5, 14] { track.tick(at: beat(at), gain: 0.35) }
    for time in stepCrossings(volumeLevel, from: beat(17), to: beat(22.2)) { track.tick(at: time, gain: 0.22) }
    for time in stepCrossings(brightnessLevel, from: beat(25), to: beat(30.2)) { track.tick(at: time, gain: 0.22) }
    for step in 0 ..< 3 { track.tick(at: beat(35 + Double(step)), gain: 0.3) }
    for at in [42.0] + outputTaps {
        track.tick(at: beat(at), gain: 0.45)
        track.tick(at: beat(at + 0.25), gain: 0.45)
    }
    track.whoosh(at: beat(42.4), length: 0.5, gain: 0.14)
    for at in snaps { track.whoosh(at: beat(at) - 0.15, length: 0.3, gain: 0.16) }
    track.whoosh(at: beat(61.5), length: 0.55, gain: 0.3)
    for at in switcherSteps { track.tick(at: beat(at), gain: 0.3) }
    track.chord(at: beat(88), length: beat(7), notes: [110, 220, 261.63, 329.63], gain: 0.09)
    return track
}

func writeWave(_ track: Track, to path: String) throws {
    let fadeStart = Int((duration - 1.5) * sampleRate)
    let peak = zip(track.left, track.right).map { max(abs(tanh($0 * 1.1)), abs(tanh($1 * 1.1))) }.max() ?? 1
    var pcm = Data()
    pcm.reserveCapacity(track.left.count * 4)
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

let stills = CommandLine.arguments.drop(while: { $0 != "--still" }).dropFirst().first?
    .split(separator: ",").compactMap { Double($0) } ?? []

try FileManager.default.createDirectory(at: URL(fileURLWithPath: "build"), withIntermediateDirectories: true)
let bytesPerRow = width * 4
let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

if !stills.isEmpty {
    for moment in stills {
        context.saveGState()
        render(moment, frame: Int(moment * Double(fps)), into: context)
        context.restoreGState()
        let url = URL(fileURLWithPath: "build/still-\(moment).png")
        let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        CGImageDestinationFinalize(destination)
    }
    print("wrote \(stills.count) stills")
    exit(0)
}

try writeWave(score(), to: "build/bezel-score.wav")
print("wrote build/bezel-score.wav")

let film = try run(["-f", "rawvideo", "-pix_fmt", "bgra", "-s", "\(width)x\(height)", "-r", "\(fps)", "-i", "-",
                    "-i", "build/bezel-score.wav",
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-preset", "slow",
                    "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", "build/bezel-promo.mp4"])
let pipe = Pipe()
film.standardInput = pipe
try film.run()
for frame in 0 ..< frames {
    context.saveGState()
    render(Double(frame) / Double(fps), frame: frame, into: context)
    context.restoreGState()
    pipe.fileHandleForWriting.write(Data(bytes: context.data!, count: bytesPerRow * height))
    if frame % 240 == 0 { print("frame \(frame)/\(frames)") }
}
try pipe.fileHandleForWriting.close()
film.waitUntilExit()
print(film.terminationStatus == 0 ? "wrote build/bezel-promo.mp4" : "ffmpeg failed")

// The readme teaser: the edges, volume and brightness on the stage, small, silent and looping.
let gif = try run(["-ss", "5.8", "-t", "10.2", "-i", "build/bezel-promo.mp4", "-filter_complex",
                   "[0:v]fps=10,scale=680:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=48:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4",
                   "docs/promo.gif"])
try gif.run()
gif.waitUntilExit()
print(gif.terminationStatus == 0 ? "wrote docs/promo.gif" : "gif failed")
