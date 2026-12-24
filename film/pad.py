"""What is lit under the trackpad's glass, drawn fresh for every frame.

One 8-bit grey picture of the pad, PPC pixels to the centimetre. The edges are
16 separate segments, because the app moves levels in 16 whole steps.
"""
from __future__ import annotations

import math

import numpy as np
import skia

import draw as D
import laptop_spec as S
import timeline as T

PPC = 200
W, H = round(S.PAD_W * PPC), round(S.PAD_H * PPC)
INSET, THICK, PADEND = 0.30, 0.17, 1.05   # matches model.EDGE
SEG = 16
GAPCM = 0.075
FINGER = 0.40


def edge_point(edge, u):
    """A point u (0..1) along an edge's bar, in pad cm from the top-left. Side edges run front to back, the others left to right."""
    if edge in "RL":
        y = S.PAD_H - PADEND - u * (S.PAD_H - 2 * PADEND)
        return (S.PAD_W - INSET if edge == "R" else INSET), y
    x = PADEND + u * (S.PAD_W - 2 * PADEND)
    return x, (INSET if edge == "T" else S.PAD_H - INSET)


def world(edge, u):
    """The same point in deck coordinates."""
    x, y = edge_point(edge, u)
    return S.PAD_C[0] - S.PAD_W / 2 + x, S.PAD_C[1] + S.PAD_H / 2 - y


def segments(c, edge, levels):
    """levels: 16 brightnesses 0..1."""
    long = (S.PAD_H if edge in "RL" else S.PAD_W) - 2 * PADEND
    step = long / SEG
    for i, v in enumerate(levels):
        if v <= 0.002:
            continue
        x, y = edge_point(edge, (i + 0.5) / SEG)
        a, b = (THICK, step - GAPCM) if edge in "RL" else (step - GAPCM, THICK)
        c.drawRRect(D.rrect(x - a / 2, y - b / 2, a, b, 0.035), D.fill(v))


def finger(c, x, y, a, press=0.0):
    """The fingertip's contact patch: a crisp disc with a hairline ring, no blur."""
    if a <= 0.003:
        return
    r = FINGER * (1 - 0.10 * press) * (0.75 + 0.25 * a)
    c.drawCircle(x, y, r + 0.075, D.fill(0.0, a))
    c.drawCircle(x, y, r, D.fill(0.80 + 0.2 * press, a))
    c.drawCircle(x, y, r + 0.115, D.stroke(0.62, a, 0.022))


def ring(c, x, y, x01):
    """A tap's mark on the glass: one thin ring that opens and is gone."""
    if 0 < x01 < 1:
        r = FINGER + 1.5 * T.out_cubic(x01)
        c.drawCircle(x, y, r, D.stroke(0.75 * (1 - x01) ** 1.5, 1, 0.035 * (1 - x01) + 0.008))


def label(c, s, x, y, size, a, stretch=1.0, align=0.5, weight=600, track=-0.02):
    """Type printed on the glass. `stretch` lengthens it away from the camera, like lettering on a road."""
    if a <= 0.003:
        return
    c.save()
    c.translate(x, y)
    c.scale(1, stretch)
    D.text(c, s, 0, 0, D.font(size, weight), D.fill(a), align=align, track=track)
    c.restore()


def level_segments(g, t, base=0.10):
    """Unlit steps stay readable; the newest step flashes, then settles."""
    lit = T.slide_level(g, t, ease=0.05) * T.STEPS
    out = []
    for i in range(SEG):
        on = T.clamp(lit - i)
        out.append(base + (0.92 - base) * on)
    return out


def draw(t):
    """Returns (grey uint8 array, lit spans per edge R L T B in deck cm for the spill)."""
    surf = skia.Surface(W, H)
    c = surf.getCanvas()
    c.scale(PPC, PPC)
    c.clipRRect(D.rrect(0, 0, S.PAD_W, S.PAD_H, S.PAD_R), True)
    spans = np.zeros((4, 2))
    sc = T.scene_at(t)
    cx = S.PAD_W / 2

    def lit(edge, u0, u1):
        k = 0 if edge in "RL" else 0
        a, b = world(edge, u0), world(edge, u1)
        ax = 1 if edge in "RL" else 0
        spans["RLTB".index(edge)] = (a[ax] - k, b[ax] + k)

    if sc == "glide":
        a = T.window(t, T.bar(4) + T.beat(1.0), T.bar(6) - 0.05, 0.35, 0.05)
        label(c, "You only use", cx, 3.75, 1.45, a)
        label(c, "the middle.", cx, 5.25, 1.45, T.window(t, T.bar(4) + T.beat(2.0), T.bar(6) - 0.05, 0.35, 0.05))
    elif sc == "edges":
        for e, t0 in T.IGNITE.items():
            run = T.span(t, t0 - 0.02, t0 + 0.34)
            back = e in "LB"
            levels = []
            for i in range(SEG):
                k = (SEG - 1 - i) if back else i
                x = run * (SEG + 3) - k
                levels.append(T.clamp(x) * (1.0 if x < 3 else 0.9))
            segments(c, e, levels)
            if run > 0:
                lit(e, 1 - run if back else 0, 1 if back else run)
        k = T.out_expo(T.span(t, T.CORNERS_ON, T.CORNERS_ON + 0.3))
        if k > 0:
            for x in (0.72, S.PAD_W - 0.72):
                for y in (0.72, S.PAD_H - 0.72):
                    c.drawCircle(x, y, 0.15 * k, D.fill(0.95))
        out = 1 - T.smooth(T.span(t, T.bar(8) - 0.35, T.bar(8) - 0.05))
        label(c, "Your trackpad", cx, 3.75, 1.45, T.smooth(T.span(t, T.CORNERS_ON - 0.04, T.CORNERS_ON + 0.10)) * out)
        label(c, "has edges.", cx, 5.25, 1.45, T.smooth(T.span(t, T.CORNERS_ON + T.beat(1) - 0.04, T.CORNERS_ON + T.beat(1) + 0.10)) * out)
    elif sc in ("volume", "bright", "keys"):
        g, e = {"volume": (T.VOL, "R"), "bright": (T.BRI, "L"), "keys": (T.KEY, "T")}[sc]
        t0, t1 = T.START[sc], T.END[sc]
        on = T.smooth(T.span(t, t0, t0 + 0.2)) * (1 - T.smooth(T.span(t, t1 - 0.3, t1)))
        segments(c, e, [v * on for v in level_segments(g, t)])
        lit(e, 0, T.slide_level(g, t))
        x, y = edge_point(e, T.slide_pos(g, t))
        finger(c, x, y, T.window(t, g["land"], g["lift"], 0.10, 0.16))
        word = {"volume": "Volume", "bright": "Brightness", "keys": "Keyboard light"}[sc]
        lx, ly, size, st, al = {"volume": (S.PAD_W - 1.35, 6.3, 1.7, 1.9, 1.0), "bright": (1.35, 6.3, 1.7, 1.9, 0.0),
                                "keys": (cx, 3.1, 1.35, 1.75, 0.5)}[sc]
        label(c, word, lx, ly, size, 0.62 * T.window(t, t0 + 0.25, t1 - 0.05, 0.25, 0.3), st, al)
    elif sc == "tracks":
        t0, t1 = T.START[sc], T.END[sc]
        on = T.smooth(T.span(t, t0, t0 + 0.2)) * (1 - T.smooth(T.span(t, t1 - 0.3, t1)))
        levels = [0.10] * SEG
        for s in T.SWIPES:
            x = T.span(t, s - T.SWIPE_LEN, s + 0.05)
            head = T.lerp(0.22, 0.80, T.smooth(x)) * SEG
            decay = math.exp(-max(t - s, 0) * 5.5) if x > 0 else 0
            for i in range(SEG):
                if x > 0 and i <= head and i >= 0.2 * SEG:
                    levels[i] = max(levels[i], 0.95 * decay * (0.35 + 0.65 * T.clamp(1 - (head - i) / 9)))
        segments(c, "B", [v * on for v in levels])
        m = max(levels)
        if m > 0.12:
            lit("B", 0.2, 0.2 + 0.62 * m)
        p = T.swipe_pos(t)
        if p is not None:
            s = min(T.SWIPES, key=lambda q: abs(q - T.SWIPE_LEN / 2 - t))
            finger(c, *edge_point("B", p), T.window(t, s - T.SWIPE_LEN - 0.02, s + 0.08, 0.07, 0.07))
        label(c, "Next track", cx, 5.0, 1.7, 0.62 * T.window(t, t0 + 0.25, t1 - 0.05, 0.25, 0.3), 1.6)
    elif sc in ("corner", "mute"):
        t0, t1 = T.START[sc], T.END[sc]
        cc, x = ("TL", 0.72) if sc == "corner" else ("TR", S.PAD_W - 0.72)
        y = 0.72
        on = T.smooth(T.span(t, t0, t0 + 0.2)) * (1 - T.smooth(T.span(t, t1 - 0.25, t1)))
        c.drawCircle(x, y, 0.15, D.fill(0.85 * on))
        for corner, a, b in T.TAPS:
            if corner != cc:
                continue
            land = T.window(t, a - 0.30, b + 0.45, 0.14, 0.2)
            press = max(T.window(t, a - 0.03, a + 0.09, 0.03, 0.05), T.window(t, b - 0.03, b + 0.09, 0.03, 0.05))
            hover = 1 - 0.55 * (1 - press)
            finger(c, x, y, land * hover, press)
            ring(c, x, y, (t - a) / 0.45)
            ring(c, x, y, (t - b) / 0.55)
        if sc == "corner":
            label(c, "Double-tap", 1.6, 2.9, 1.5, 0.62 * T.window(t, t0 + 0.25, t1 - 0.05, 0.25, 0.3), 1.35, 0.0)
            label(c, "a corner", 1.6, 5.0, 1.5, 0.62 * T.window(t, t0 + 0.45, t1 - 0.05, 0.25, 0.3), 1.35, 0.0)
        else:
            label(c, "Mute", S.PAD_W - 1.6, 3.0, 1.7, 0.62 * T.window(t, t0 + 0.25, T.MUTE_ON + T.beat(1.2), 0.25, 0.4), 1.35, 1.0)
            a = T.window(t, T.MUTE_ON + T.beat(2), T.MUTE_OFF - 0.02, 0.6, 0.02)
            label(c, "0.0% CPU", S.PAD_W - 1.6, 3.6, 1.7, 0.85 * a, 1.35, 1.0)
            label(c, "when you’re not touching it", S.PAD_W - 1.6, 4.75, 0.62, 0.55 * T.window(t, T.MUTE_ON + T.beat(3), T.MUTE_OFF - 0.02, 0.6, 0.02), 1.35, 1.0, 500, 0)
    elif sc in ("hero", "mark"):
        k = T.smooth(T.span(t, T.MUTE_OFF, T.MUTE_OFF + 0.08))
        for n, e in enumerate("RLTB"):
            levels = []
            for i in range(SEG):
                b = (t - T.MUTE_OFF) / T.BEAT * 4  # a chase in sixteenths, then a steady glow
                chase = 0.55 + 0.4 * math.exp(-(((i + n * 4 - b) % SEG) / 2.2))
                hold = T.span(t, T.bar(21), T.bar(21) + 0.4)
                levels.append(k * T.lerp(chase, 0.92, hold))
            segments(c, e, levels)
            lit(e, 0, 1)
        for x in (0.72, S.PAD_W - 0.72):
            for y in (0.72, S.PAD_H - 0.72):
                c.drawCircle(x, y, 0.15, D.fill(0.9 * k))
    a = D.to_array(surf)
    return np.ascontiguousarray(a[..., 0]), spans
