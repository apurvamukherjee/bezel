"""The last seven seconds: the four lit edges close into one line, and the line becomes the b."""
import math

import numpy as np
import skia

import draw as D
import laptop_spec as S
import pad
import timeline as T

b0 = T.bar(22)
CLOSE = (b0 + T.beat(1.0), b0 + T.beat(1.35))
MORPH = (b0 + T.beat(1.9), b0 + T.beat(2.85))
STEM = (b0 + T.beat(2.75), b0 + T.beat(3.35))
RISE = (b0 + T.beat(3.3), b0 + T.beat(4.25))
WORD = b0 + T.beat(4)
SIGN = b0 + T.beat(5.5)
LINES = b0 + T.beat(7)


def pad_share(t):
    """How much of the segmented edges is still on the glass."""
    return 1 - T.smooth(T.span(t, CLOSE[0], CLOSE[1]))


def _frame(cam, W, H):
    """The line through the edge bars, in picture pixels: centre x, centre y, width, height."""
    i = pad.INSET
    pts = []
    for x, y in ((-S.PAD_W / 2 + i, S.PAD_H / 2 - i), (S.PAD_W / 2 - i, -S.PAD_H / 2 + i)):
        v = np.array([S.PAD_C[0] + x, S.PAD_C[1] + y, S.PAD_Z]) - cam[:3]
        f = v @ cam[9:12]
        pts.append((W / 2 + cam[12] * W * (v @ cam[3:6]) / f, H / 2 - cam[12] * W * (v @ cam[6:9]) / f))
    (x0, y0), (x1, y1) = pts
    return (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, (x1 - x0) / (S.PAD_W - 2 * i)


def layer(t, cam, W, H):
    """Grey float picture (H, W) to add to the frame, or None."""
    if t < CLOSE[0]:
        return None
    s = skia.Surface(W, H)
    c = s.getCanvas()
    u = H / 1080
    show = T.smooth(T.span(t, CLOSE[0], CLOSE[1]))
    cx, cy, w, h, cm = _frame(cam, W, H)
    m = T.smoother(T.span(t, *MORPH))
    up = T.smoother(T.span(t, *RISE))
    big, small = 640 * u / 1024, 330 * u / 1024          # the mark's scale: alone, then above its name
    k = T.lerp(big, small, up)
    mx, my = W / 2, T.lerp(H / 2, H * 0.315, up)
    # icon coordinates of the bowl: 318..718 by 402..762, on a mark centred at (518, 503)
    bx, by = mx + (518 - 518) * k, my + (582 - 503) * k
    X, Y = T.lerp(cx, bx, m), T.lerp(cy, by, m)
    bw, bh = T.lerp(w, 400 * k, m), T.lerp(h, 360 * k, m)
    r = T.lerp(0.62 * cm, 140 * k, m)
    sw = T.lerp(pad.THICK * cm, 74 * k, m)
    p = D.stroke(1, show, sw, StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join)
    c.drawRRect(D.rrect(X - bw / 2, Y - bh / 2, bw, bh, r), p)
    g = T.out_cubic(T.span(t, *STEM))
    if g > 0:
        x, y0 = X - bw / 2, Y + 28 * k
        c.drawLine(x, y0, x, T.lerp(y0, my + (244 - 503) * k, g), p)

    x0 = W / 2
    a = T.out_expo(T.span(t, WORD, WORD + 0.7))
    if a > 0:
        c.save()
        base = H * 0.655
        c.clipRect(skia.Rect.MakeLTRB(0, base - 190 * u, W, base + 46 * u))
        D.text(c, "bezel", x0, base + (1 - a) * 200 * u, D.font(190 * u, 650), D.fill(1), align=.5, track=-0.035)
        c.restore()
    a = T.smooth(T.span(t, SIGN, SIGN + 0.6))
    if a > 0:
        f = D.font(56 * u, 500, "Noto Serif", True)
        D.text(c, "by Apurva", x0, H * 0.655 + 98 * u, f, D.fill(0.66, a), align=.5)
    for i, (line, v) in enumerate((("Free and open source, for macOS 14 and later", 0.72), ("github.com/apurvamukherjee/bezel", 0.72))):
        a = T.smooth(T.span(t, LINES + i * T.beat(0.5), LINES + i * T.beat(0.5) + 0.5))
        if a > 0:
            D.text(c, line, x0, H * 0.866 + i * 50 * u, D.font(34 * u, 500 if i else 450), D.fill(v, a), align=.5, track=0.002)
    out = 1 - T.smooth(T.span(t, T.DURATION - 0.75, T.DURATION - 0.10))
    grey = D.to_array(s)[..., 0].astype(np.float32) / 255
    return np.where(grey <= 0.04045, grey / 12.92, ((grey + 0.055) / 1.055) ** 2.4) * 2.1 * out
