"""What the laptop's display shows, drawn fresh for every frame and driven by
the same gesture curves as the trackpad.

Logical size 1512 x 982 points, drawn at SCALE pixels a point.
"""
from __future__ import annotations

import functools
import math

import cv2
import numpy as np
import skia

import draw as D
import timeline as T

LW, LH = 1512, 982
SCALE = 1.5
W, H = int(LW * SCALE), int(LH * SCALE)
BAR_H = 38
MONO = "JetBrains Mono"


def cached(fn):
    """Still artwork is painted once, at output scale, and reused."""
    @functools.lru_cache(None)
    def wrapped(*args):
        s = skia.Surface(W, H)
        c = s.getCanvas()
        c.scale(SCALE, SCALE)
        fn(c, *args)
        return s.makeImageSnapshot()
    return wrapped


def put(c, image, a=1.0):
    c.save()
    c.resetMatrix()
    c.drawImage(image, 0, 0, skia.SamplingOptions(), D.fill(1, a))
    c.restore()


# ---------------------------------------------------------------- wallpaper
@cached
def wallpaper(c):
    """Nested trackpads, cut from graphite paper, a lamp behind the innermost."""
    c.drawPaint(skia.Paint(Shader=D.lin((0, 0), (0, LH), [(0.085, 0.088, 0.098), (0.035, 0.037, 0.042)])))
    n = 9
    for i in range(n):
        k = i / (n - 1)
        w, h = LW * T.lerp(1.42, 0.26, k ** 0.85), LH * T.lerp(1.36, 0.25, k ** 0.85)
        x, y = LW / 2 - w / 2, LH * 0.53 - h / 2
        rr = D.rrect(x, y, w, h, h * 0.12)
        D.shadow(c, rr, 26, 0.55, 10)
        v = T.lerp(0.085, 0.34, k ** 1.4)
        c.drawRRect(rr, skia.Paint(AntiAlias=True, Shader=D.lin((x, y), (x + w * 0.4, y + h),
                    [(v * 1.55, v * 1.56, v * 1.62), (v * 0.62, v * 0.63, v * 0.67)])))
        c.drawRRect(D.rrect(x + 0.6, y + 0.6, w - 1.2, h - 1.2, h * 0.12), D.stroke(1, 0.05 + 0.10 * k, 1.2))
    w, h = LW * 0.26, LH * 0.25
    c.drawRRect(D.rrect(LW / 2 - w / 2, LH * 0.53 - h / 2, w, h, h * 0.12),
                skia.Paint(AntiAlias=True, Shader=D.rad((LW / 2, LH * 0.53), w * 0.62, [(0.98, 0.93, 0.86), (0.72, 0.62, 0.53), (0.20, 0.17, 0.16)], [0, .45, 1])))


# ---------------------------------------------------------------- album covers
TRACKS = [
    ("Right Edge", (0.93, 0.36, 0.13), (0.16, 0.045, 0.02)),
    ("Sixteen Steps", (0.10, 0.62, 0.52), (0.012, 0.075, 0.075)),
    ("Round Corner", (0.86, 0.72, 0.60), (0.12, 0.085, 0.075)),
]


def cover(c, i, x, y, s):
    """Flat, printed-looking sleeves: a disc against the right edge, a stair of sixteen, a corner."""
    c.save()
    c.clipRRect(D.rrect(x, y, s, s, s * 0.035), True)
    c.translate(x, y)
    c.scale(s, s)
    if i == 0:
        c.drawPaint(D.fill((0.94, 0.38, 0.15)))
        c.drawRect(skia.Rect.MakeXYWH(0, 0, 0.115, 1), D.fill((0.97, 0.91, 0.82)))
        c.drawCircle(1.0, 0.5, 0.36, D.fill((0.09, 0.08, 0.12)))
        c.drawCircle(1.0, 0.5, 0.155, D.fill((0.97, 0.91, 0.82)))
    elif i == 1:
        c.drawPaint(D.fill((0.90, 0.88, 0.80)))
        for k in range(16):
            h = 0.06 + 0.80 * (k + 1) / 16
            c.drawRect(skia.Rect.MakeXYWH(0.08 + k * 0.0525, 0.92 - h, 0.044, h), D.fill((0.05, 0.38 + 0.012 * k, 0.33 + 0.008 * k)))
    else:
        c.drawPaint(D.fill((0.15, 0.13, 0.14)))
        for k in range(7):
            r = 0.98 - k * 0.135
            v = [(0.93, 0.80, 0.66), (0.80, 0.42, 0.30)][k % 2]
            c.drawRRect(D.rrect(1.02 - r, 1.02 - r, 1.4, 1.4, r * 0.42), D.fill(v if k < 6 else (0.15, 0.13, 0.14)))
    c.restore()


@cached
def player_back(c, i):
    _, hi, lo = TRACKS[i]
    c.drawPaint(D.fill(lo))
    c.drawPaint(skia.Paint(Shader=skia.GradientShader.MakeRadial(skia.Point(LW * 0.29, LH * 0.52), LW * 0.80,
                           [D.col(hi, 0.95).toColor(), D.col(hi, 0.42).toColor(), D.col(lo, 0).toColor()], [0, .42, 1])))
    s = 520
    x, y = 150, LH / 2 - s / 2 + 14
    D.shadow(c, D.rrect(x, y, s, s, 18), 40, 0.6, 26)
    cover(c, i, x, y, s)
    tx = x + s + 92
    D.text(c, TRACKS[i][0], tx, y + 98, D.font(64, 650), D.fill(1), track=-0.02)
    D.text(c, "bezel sessions", tx, y + 144, D.font(28, 450), D.fill(1, 0.62))


def spectrum(t, i, n=40):
    """Bar heights 0..1 that move with the beat of the score."""
    b = t / T.BEAT
    kick = math.exp(-(b % 1.0) * 3.2)
    off = math.exp(-((b + 0.5) % 1.0) * 4.0)
    out = []
    for k in range(n):
        u = k / (n - 1)
        low, high = math.exp(-u * 4.0), 1 - math.exp(-u * 3.0)
        w = 0.5 + 0.5 * math.sin(k * 1.9 + t * (5.3 + i) + math.sin(k * 0.7 + t * 2.1) * 1.7)
        out.append(T.clamp(0.10 + low * kick * 0.75 + high * off * 0.42 + 0.30 * w * (0.4 + 0.6 * (low + 0.5 * high))))
    return out


def player(c, t, i, level, prev=None, slide=1.0):
    """Now Playing. `slide` runs a new sleeve in from the right; `level` scales the spectrum."""
    if prev is not None and slide < 1:
        k = T.out_expo(slide)
        put(c, player_back(prev))
        c.save()
        c.clipRect(skia.Rect.MakeLTRB(LW * (1 - k), 0, LW, LH))
        put_shift(c, player_back(i), (1 - k) * 260)
        c.restore()
    else:
        put(c, player_back(i))
    tx, base = 762, LH / 2 + 172
    n, bw = 40, 9.0
    step = 600 / n
    for k, v in enumerate(spectrum(t, i, n)):
        h = 4 + 205 * v * level
        c.drawRRect(D.rrect(tx + k * step, base - h, bw, h, 3.0), D.fill(1, 0.92))
    y = base + 46
    c.drawRRect(D.rrect(tx, y, 594, 6, 3), D.fill(1, 0.22))
    frac = 0.22 + 0.006 * ((t * 1.0) % 60)
    if i:
        since = t - T.SWIPES[i - 1]
        frac = 0.004 + 0.006 * since
    c.drawRRect(D.rrect(tx, y, 594 * frac, 6, 3), D.fill(1, 0.95))
    glyph(c, "prev", tx + 212, y + 62, 34)
    glyph(c, "pause", tx + 297, y + 62, 40)
    glyph(c, "next", tx + 382, y + 62, 34)


def put_shift(c, image, dx):
    c.save()
    c.resetMatrix()
    c.drawImage(image, dx * SCALE, 0)
    c.restore()


# ---------------------------------------------------------------- pictograms
def glyph(c, kind, x, y, s, a=1.0, v=1.0):
    p = D.fill(v, a)
    rounded = D.fill(v, a, PathEffect=skia.CornerPathEffect.Make(s * 0.05))
    st = D.stroke(v, a, s * 0.095, StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join)

    def tri(cx, d, k=0.30):
        q = skia.Path()
        q.moveTo(cx - d * s * k * .8, y - s * k); q.lineTo(cx + d * s * k * .8, y); q.lineTo(cx - d * s * k * .8, y + s * k); q.close()
        c.drawPath(q, rounded)

    if kind == "next": tri(x - s * .22, 1); tri(x + s * .24, 1)
    elif kind == "prev": tri(x + s * .22, -1); tri(x - s * .24, -1)
    elif kind == "pause":
        for d in (-1, 1): c.drawRRect(D.rrect(x + d * s * .17 - s * .085, y - s * .34, s * .17, s * .68, s * .05), p)
    elif kind.startswith("speaker"):
        n = int(kind[-1]) if kind[-1].isdigit() else 0
        q = skia.Path(); x0 = x - s * .42
        q.moveTo(x0, y - s * .13); q.lineTo(x0 + s * .15, y - s * .13); q.lineTo(x0 + s * .38, y - s * .33)
        q.lineTo(x0 + s * .38, y + s * .33); q.lineTo(x0 + s * .15, y + s * .13); q.lineTo(x0, y + s * .13); q.close()
        c.drawPath(q, rounded)
        for k in range(n):
            r = s * (.14 + .155 * k)
            c.drawArc(skia.Rect.MakeLTRB(x0 + s * .42 - r, y - r, x0 + s * .42 + r, y + r), -48, 96, False, st)
        if kind == "speakerx":
            for d in (-1, 1): c.drawLine(x + s * .10, y - d * s * .15, x + s * .40, y + d * s * .15, st)
    elif kind == "sun":
        c.drawCircle(x, y, s * .17, p)
        for k in range(8):
            q = k * math.pi / 4
            c.drawLine(x + math.cos(q) * s * .30, y + math.sin(q) * s * .30, x + math.cos(q) * s * .40, y + math.sin(q) * s * .40, st)
    elif kind == "keys":
        c.drawRRect(D.rrect(x - s * .44, y - s * .10, s * .88, s * .42, s * .08), st)
        for k in range(4): c.drawCircle(x - s * .24 + k * s * .16, y + s * .04, s * .035, p)
        c.drawLine(x - s * .18, y + s * .19, x + s * .18, y + s * .19, D.stroke(v, a, s * .07, StrokeCap=skia.Paint.kRound_Cap))
        for d in (-1, 0, 1): c.drawLine(x + d * s * .22, y - s * .24 + abs(d) * s * .03, x + d * s * .27, y - s * .36 + abs(d) * s * .05, st)
    elif kind == "wifi":
        for k in range(3):
            r = s * (.12 + .15 * k)
            c.drawArc(skia.Rect.MakeLTRB(x - r, y + s * .22 - r, x + r, y + s * .22 + r), -135, 90, False, st)
    elif kind == "battery":
        c.drawRRect(D.rrect(x - s * .5, y - s * .24, s * .9, s * .48, s * .13), D.stroke(v, a * .6, s * .06))
        c.drawRRect(D.rrect(x - s * .43, y - s * .17, s * .60, s * .34, s * .07), p)
        c.drawRRect(D.rrect(x + s * .44, y - s * .09, s * .06, s * .18, s * .03), D.fill(v, a * .6))


# ---------------------------------------------------------------- system furniture
def menubar(c, app, a=1.0, back=0.18):
    c.drawRect(skia.Rect.MakeXYWH(0, 0, LW, BAR_H), D.fill(0, back * a))
    f, y = D.font(15.5, 500, "Inter"), 25
    x = 26 + D.text(c, app, 26, y, D.font(15.5, 700, "Inter"), D.fill(1, a)) + 24
    for item in ("File", "Edit", "View", "Window", "Help"):
        x += D.text(c, item, x, y, f, D.fill(1, 0.9 * a)) + 22
    x = LW - 26 - D.text(c, "Tue 9:41", LW - 26, y, f, D.fill(1, a), align=1.0) - 26
    glyph(c, "battery", x - 4, 19.5, 25, a)
    glyph(c, "wifi", x - 42, 18.5, 24, a)
    D.draw_b(c, x - 80, 19, 26, 1, a)


def notch(c):
    """The camera housing: black glass, not lit."""
    w, h = 184, 33
    q = skia.Path()
    x = LW / 2 - w / 2
    q.moveTo(x - 7, -1); q.quadTo(x, -1, x, 7); q.lineTo(x, h - 11); q.quadTo(x, h, x + 11, h)
    q.lineTo(x + w - 11, h); q.quadTo(x + w, h, x + w, h - 11); q.lineTo(x + w, 7); q.quadTo(x + w, -1, x + w + 7, -1); q.close()
    c.drawPath(q, D.fill(0))


def hud(c, kind, level, a, pop=1.0):
    """The system's level display under the menu bar's right end, drawn large enough to read on film."""
    if a <= 0.003:
        return
    w, h = 470, 92
    x, y = LW - w - 26, BAR_H + 22
    c.save()
    k = T.lerp(0.92, 1.0, pop)
    c.translate(x + w / 2, y + h / 2); c.scale(k, k); c.translate(-x - w / 2, -y - h / 2)
    rr = D.rrect(x, y, w, h, h / 2)
    D.shadow(c, rr, 24, 0.45 * a, 12)
    c.drawRRect(rr, D.fill(0.085, 0.88 * a))
    c.drawRRect(D.rrect(x + 0.8, y + 0.8, w - 1.6, h - 1.6, h / 2), D.stroke(1, 0.22 * a, 1.6))
    glyph(c, kind, x + 56, y + h / 2, 46, a)
    tx, tw = x + 104, w - 104 - 42
    c.drawRRect(D.rrect(tx, y + h / 2 - 6, tw, 12, 6), D.fill(1, 0.20 * a))
    if level > 0:
        c.drawRRect(D.rrect(tx, y + h / 2 - 6, max(tw * level, 12), 12, 6), D.fill(1, 0.98 * a))
    c.restore()


def lights(c, x, y):
    for k, v in enumerate(((1.0, .37, .34), (1.0, .74, .18), (.16, .78, .25))):
        c.drawCircle(x + k * 21, y, 6.4, D.fill(v))


def app_window(c, x, y, w, h, title, body, bar=0.150, back=0.110):
    rr = D.rrect(x, y, w, h, 13)
    D.shadow(c, rr, 34, 0.55, 22)
    c.save()
    c.clipRRect(rr, True)
    c.drawRRect(rr, D.fill((back, back, back * 1.05)))
    c.drawRect(skia.Rect.MakeXYWH(x, y, w, 44), D.fill((bar, bar, bar * 1.05)))
    lights(c, x + 24, y + 22)
    if title:
        D.text(c, title, x + w / 2, y + 27.5, D.font(15.5, 600, "Inter"), D.fill(1, 0.82), align=0.5)
    c.save()
    c.translate(x, y + 44)
    body(c, w, h - 44)
    c.restore()
    c.restore()
    c.drawRRect(D.rrect(x + .5, y + .5, w - 1, h - 1, 13), D.stroke(1, 0.14, 1))


# Real code from the app: Sources/BezelCore/StepMapper.swift
CODE = [
    [("/// The signed number of steps crossed since the last call,", 0)],
    [("/// for `travel` mm since the slide began.", 0)],
    [("public mutating func ", 1), ("steps", 2), ("(for travel: ", 3), ("Double", 4), (") -> ", 3), ("Int", 4), (" {", 3)],
    [("    let ", 1), ("position = travel / stepTravel", 3)],
    [("    let ", 1), ("threshold = ", 3), ("0.5", 5), (" + hysteresis / ", 3), ("2", 5)],
    [("    let ", 1), ("before = index", 3)],
    [("    while ", 1), ("position >= ", 3), ("Double", 4), ("(index) + threshold { index += ", 3), ("1", 5), (" }", 3)],
    [("    while ", 1), ("position <= ", 3), ("Double", 4), ("(index) - threshold { index -= ", 3), ("1", 5), (" }", 3)],
    [("    return ", 1), ("index - before", 3)],
    [("}", 3)],
]
INK = [(.45, .50, .55), (.98, .42, .60), (.55, .80, 1.0), (.90, .91, .93), (.62, .86, .78), (.95, .78, .48)]


def code_body(size=19.0, lead=33.0, first=28):
    def body(c, w, h):
        f = D.font(size, 500, MONO)
        for k, line in enumerate(CODE):
            y = 50 + k * lead
            D.text(c, str(first + k), 52, y, f, D.fill(1, 0.24), align=1.0)
            x = 78
            for s, ink in line:
                D.text(c, s, x, y, f, D.fill(INK[ink]))
                x += f.measureText(s)
    return body


def page_body(c, w, h):
    c.drawRect(skia.Rect.MakeWH(w, h), D.fill(0.955))
    D.draw_b(c, w / 2, 98, 116, 0.06)
    D.text(c, "bezel", w / 2, 214, D.font(52, 650), D.fill(0.06), align=.5, track=-0.03)
    D.text(c, "Your trackpad has edges.", w / 2, 256, D.font(25, 500), D.fill(0.36), align=.5)
    rows = [("Right edge", "Volume"), ("Left edge", "Brightness"), ("Top edge", "Keyboard light"), ("Bottom edge", "Tracks"), ("Corners", "Double-tap")]
    for k, (a, b) in enumerate(rows):
        y = 312 + k * 44
        c.drawRect(skia.Rect.MakeXYWH(w * .16, y - 28, w * .68, 1.2), D.fill(0, 0.10))
        D.text(c, a, w * .16, y, D.font(19, 600, "Inter"), D.fill(0.10))
        D.text(c, b, w * .84, y, D.font(19, 450, "Inter"), D.fill(0.40), align=1.0)


def music_body(c, w, h):
    c.drawRect(skia.Rect.MakeWH(w, h), D.fill((0.135, 0.06, 0.04)))
    s = h - 72
    cover(c, 0, 36, 36, s)
    x = 36 + s + 34
    D.text(c, "Right Edge", x, 88, D.font(34, 650), D.fill(1), track=-0.015)
    D.text(c, "bezel sessions", x, 120, D.font(19, 450), D.fill(1, .6))
    y = h - 92
    c.drawRRect(D.rrect(x, y, w - x - 40, 5, 2.5), D.fill(1, .22))
    c.drawRRect(D.rrect(x, y, (w - x - 40) * .42, 5, 2.5), D.fill(1, .95))
    m = x + (w - x - 40) / 2
    glyph(c, "prev", m - 66, y + 42, 26); glyph(c, "pause", m, y + 42, 32); glyph(c, "next", m + 66, y + 42, 26)


WINDOWS = [("StepMapper.swift", 860, 440, code_body()), ("bezel", 660, 590, page_body), ("Music", 700, 340, music_body)]
REST = [(70, 330, 1.0), (770, 110, 1.0), (430, 560, 1.0)]
GRID = [(92, 150, 0.80), (900, 128, 0.76), (470, 610, 0.86)]


def desktop(c, t, spread):
    put(c, wallpaper())
    if spread > 0:
        c.drawPaint(D.fill(0, 0.42 * spread))
    for (title, w, h, body), r, g in zip(WINDOWS, REST, GRID):
        x, y, k = (T.lerp(r[j], g[j], spread) for j in range(3))
        c.save()
        c.translate(x, y)
        c.scale(k, k)
        app_window(c, 0, 0, w, h, title, body)
        c.restore()
        if spread > 0:
            D.text(c, title, x + w * k / 2, y + h * k + 30, D.font(17, 600, "Inter"), D.fill(1, 0.92 * spread), align=.5)


# ---------------------------------------------------------------- the photograph
@functools.lru_cache(None)
def photo():
    """A ridge line at first light, grown from noise: sky, sun, haze and seven ranges with their own light."""
    rng = np.random.default_rng(11)
    w, h = W, H
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h

    def noise1(n, octs, rough):
        x = np.linspace(0, 1, w)
        out = np.zeros(w)
        amp = 1.0
        for o in range(octs):
            k = n * 2 ** o
            pts = rng.normal(size=k + 4)
            i = x * k
            j = i.astype(int)
            f = i - j
            f = f * f * (3 - 2 * f)
            out += amp * (pts[j] * (1 - f) + pts[j + 1] * f)
            amp *= rough
        return out / 2.0

    def noise2(n, octs, rough, sx=1.0):
        out = np.zeros((h, w), np.float32)
        amp = 1.0
        for o in range(octs):
            k = n * 2 ** o
            g = rng.normal(size=(k + 3, int(k * sx) + 3)).astype(np.float32)
            out += amp * cv2.resize(g, (w, h), interpolation=cv2.INTER_CUBIC)
            amp *= rough
        return out / 2.0

    sx, sy = 0.655, 0.435
    d = np.sqrt(((u - sx) * w / h) ** 2 + (v - sy) ** 2)
    top, mid, low = np.array([0.030, 0.075, 0.19]), np.array([0.30, 0.30, 0.42]), np.array([1.05, 0.52, 0.22])
    k = np.clip(v / 0.5, 0, 1)[..., None]
    sky = top * (1 - k) ** 1.4 + mid * (k * (1 - k) * 2.0) + low * k ** 2.6
    sky = sky + np.exp(-d / 0.16)[..., None] * np.array([1.6, 0.80, 0.34]) + np.exp(-(d / 0.032) ** 4)[..., None] * np.array([7.0, 5.6, 3.8])
    cl = np.clip(noise2(4, 6, 0.55, 0.45) * 1.3 - 0.15, 0, 1) * np.exp(-((v - 0.24) / 0.13) ** 2)
    sky = sky * (1 - 0.35 * cl[..., None]) + cl[..., None] * np.array([1.0, 0.50, 0.34]) * np.exp(-d * 1.6)[..., None]
    img = sky
    haze = np.array([0.92, 0.50, 0.30])
    tex = noise2(16, 5, 0.62, 1.5)
    for i in range(7):
        q = i / 6
        crest = 0.465 + 0.073 * i + (0.028 + 0.030 * q) * noise1(3 + i, 8, 0.52)
        depth = v - crest[None, :]
        m = np.clip(depth * h / 1.6, 0, 1)[..., None]
        body = np.array([0.30, 0.20, 0.22]) * (1 - q) ** 1.5 + np.array([0.010, 0.013, 0.020])
        glow = np.exp(-np.abs(u - sx) * 2.4)[..., None]
        fog = np.clip(depth / 0.11, 0, 1)[..., None]
        shade = body * (0.85 + 0.16 * tex[..., None] * (1 - 0.6 * q)) + fog * haze * glow * (1 - q) ** 1.3 * 0.62
        rim = np.exp(-np.clip(depth, 0, 1) * h / 3.0)[..., None] * glow ** 2 * (1 - q) * np.array([1.3, 0.6, 0.25])
        img = img * (1 - m) + (shade + rim) * m
    img = img / (1 + 0.30 * img)
    img = np.clip(img, 0, 1) ** (1 / 2.2)
    img += rng.normal(scale=0.006, size=(h, w, 1))
    rgba = np.dstack([np.clip(img, 0, 1), np.ones((h, w))])
    arr = np.ascontiguousarray((rgba * 255).astype(np.uint8))
    return skia.Image.fromarray(arr, colorType=skia.kRGBA_8888_ColorType).withDefaultMipmaps()


@cached
def photo_view(c):
    c.drawImageRect(photo(), skia.Rect.MakeWH(LW, LH), skia.SamplingOptions(skia.CubicResampler.Mitchell()))
    c.drawRect(skia.Rect.MakeXYWH(0, 0, LW, 150), skia.Paint(Shader=skia.GradientShader.MakeLinear(
        [skia.Point(0, 0), skia.Point(0, 150)], [D.col(0, .45).toColor(), D.col(0, 0).toColor()])))


def writer(c, t):
    """A page at night: the reason to reach for the keyboard's light."""
    c.drawPaint(D.fill((0.030, 0.031, 0.034)))
    f = D.font(33, 450, "Noto Serif")
    lines = ["The room went dark an hour ago", "and nobody got up for the switch.", "", "The page was bright enough.", "The keys were not."]
    typed = int(60 + (t - T.START["keys"]) * 17)
    y = 300
    for s in lines:
        shown = s[:max(typed, 0)]
        typed -= len(s)
        D.text(c, shown, 330, y, f, D.fill((0.86, 0.84, 0.80)))
        if typed < 0:
            if (t * 1.7) % 1 < 0.6:
                c.drawRect(skia.Rect.MakeXYWH(332 + f.measureText(shown), y - 32, 2.6, 42), D.fill((1.0, 0.76, 0.35)))
            break
        y += 58


# ---------------------------------------------------------------- per frame
def draw(t):
    """Returns (RGB uint8 array, backlight 0..1)."""
    s = skia.Surface(W, H)
    c = s.getCanvas()
    c.scale(SCALE, SCALE)
    sc = T.scene_at(t)
    back = 1.0

    def level_hud(g, kind, level):
        first = T.step_times(g)[0]
        a = T.window(t, first - 0.02, g["lift"] + 0.55, 0.10, 0.3)
        hud(c, kind, level, a, T.out_back(T.span(t, first - 0.02, first + 0.24)))

    if sc in ("lid", "open", "glide", "edges"):
        put(c, wallpaper())
        k = T.span(t, T.SCREEN_WAKE, T.SCREEN_WAKE + 0.9)
        back = T.smooth(k)
        menubar(c, "Desktop", T.smooth(T.span(t, T.SCREEN_WAKE + 0.6, T.SCREEN_WAKE + 1.1)))
    elif sc == "volume":
        lv = T.slide_level(T.VOL, t)
        player(c, t, 0, 0.12 + 0.95 * lv ** 1.3)
        menubar(c, "Music")
        level_hud(T.VOL, "speaker3" if lv > .66 else "speaker2" if lv > .33 else "speaker1", lv)
    elif sc == "bright":
        put(c, photo_view())
        menubar(c, "Photos")
        lv = T.slide_level(T.BRI, t)
        back = 0.012 + 0.988 * lv ** 2.0
        level_hud(T.BRI, "sun", lv)
    elif sc == "keys":
        writer(c, t)
        menubar(c, "Notes", 0.8, 0.0)
        level_hud(T.KEY, "keys", T.slide_level(T.KEY, t))
        back = 0.55
    elif sc == "tracks":
        i = T.track_index(t)
        prev, sl = None, 1.0
        if i:
            sl = T.span(t, T.SWIPES[i - 1], T.SWIPES[i - 1] + 0.42)
            prev = i - 1
        player(c, t, i, 1.0, prev, sl)
        menubar(c, "Music")
    elif sc == "corner":
        spread = T.out_expo(T.span(t, T.MISSION_ON, T.MISSION_ON + 0.55)) * (1 - T.smoother(T.span(t, T.MISSION_OFF, T.MISSION_OFF + 0.35)))
        desktop(c, t, spread)
        menubar(c, "Editor")
    else:  # mute, hero, mark
        quiet = T.out_expo(T.span(t, T.MUTE_ON, T.MUTE_ON + 0.25)) if t < T.MUTE_OFF else 1 - T.out_expo(T.span(t, T.MUTE_OFF, T.MUTE_OFF + 0.12))
        player(c, t if t < T.MUTE_ON or t >= T.MUTE_OFF else T.MUTE_ON, 0, 1 - quiet)
        menubar(c, "Music")
        a = T.window(t, T.MUTE_ON - 0.01, T.MUTE_ON + 2.0, 0.08, 0.4)
        hud(c, "speakerx", 0.0, a, T.out_back(T.span(t, T.MUTE_ON, T.MUTE_ON + 0.24)))
        a = T.window(t, T.MUTE_OFF - 0.01, T.MUTE_OFF + 1.4, 0.06, 0.4)
        hud(c, "speaker3", T.VOL["hi"] / T.STEPS, a, T.out_back(T.span(t, T.MUTE_OFF, T.MUTE_OFF + 0.24)))
        back = T.lerp(1.0, 0.42, quiet)
    notch(c)
    a = D.to_array(s)
    return np.ascontiguousarray(a[..., :3]), back
