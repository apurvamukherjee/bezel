"""Small Skia toolkit shared by the display, the trackpad and the end card."""
from __future__ import annotations

import functools

import numpy as np
import skia

_MGR = skia.FontMgr()


@functools.lru_cache(None)
def face(name="Inter Display", weight=600, italic=False):
    slant = skia.FontStyle.kItalic_Slant if italic else skia.FontStyle.kUpright_Slant
    tf = _MGR.matchFamilyStyle(name, skia.FontStyle(weight, 5, slant))
    if tf is None:
        raise RuntimeError(f"font not installed: {name}")
    return tf


@functools.lru_cache(None)
def font(size, weight=600, name="Inter Display", italic=False):
    f = skia.Font(face(name, weight, italic), size)
    f.setSubpixel(True)
    f.setEdging(skia.Font.Edging.kAntiAlias)
    f.setHinting(skia.FontHinting.kNone)
    return f


def col(v, a=1.0):
    """A grey level or an (r, g, b) in 0..1, with alpha."""
    r, g, b = (v, v, v) if isinstance(v, (int, float)) else v
    return skia.Color4f(r, g, b, a)


def fill(v, a=1.0, **kw):
    return skia.Paint(Color4f=col(v, a), AntiAlias=True, **kw)


def stroke(v, a, w, **kw):
    return skia.Paint(Color4f=col(v, a), AntiAlias=True, Style=skia.Paint.kStroke_Style, StrokeWidth=w, **kw)


def rrect(x, y, w, h, r):
    return skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(x, y, w, h), r, r)


def width(s, f, track=0.0):
    return f.measureText(s) + track * f.getSize() * max(len(s) - 1, 0)


def text(c, s, x, y, f, p, align=0.0, track=0.0):
    """Draws `s` with its baseline at y. `track` is letter spacing in ems. Returns the width."""
    w = width(s, f, track)
    x -= w * align
    if not track:
        c.drawString(s, x, y, f, p)
        return w
    glyphs = f.textToGlyphs(s)
    adv = f.getWidths(glyphs)
    pos, cur = [], x
    for a in adv:
        pos.append(skia.Point(cur, y))
        cur += a + track * f.getSize()
    c.drawTextBlob(skia.TextBlob.MakeFromPosText(s, pos, f), 0, 0, p)
    return w


def shadow(c, rr, blur, a, dy):
    c.save()
    c.translate(0, dy)
    c.drawRRect(rr, skia.Paint(Color4f=col(0, a), AntiAlias=True, MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur)))
    c.restore()


def lin(p0, p1, colors, pos=None):
    return skia.GradientShader.MakeLinear([skia.Point(*p0), skia.Point(*p1)], [col(*x).toColor() if isinstance(x, tuple) and len(x) == 2 else col(x).toColor() for x in colors], pos)


def rad(c0, r, colors, pos=None):
    return skia.GradientShader.MakeRadial(skia.Point(*c0), r, [col(*x).toColor() if isinstance(x, tuple) and len(x) == 2 else col(x).toColor() for x in colors], pos)


def b_mark(progress=1.0):
    """The b as a stroke path on a 1024 grid: stem and rounded-frame bowl, from the app icon."""
    bowl = skia.Path()
    bowl.addRRect(rrect(318, 402, 400, 360, 140))
    stem = skia.Path()
    stem.moveTo(318, 244)
    stem.lineTo(318, 610)
    return stem, bowl


def draw_b(c, cx, cy, size, v=1.0, a=1.0):
    """The finished mark centred on (cx, cy); size is the icon's side."""
    c.save()
    c.translate(cx, cy)
    c.scale(size / 1024, size / 1024)
    c.translate(-518, -503)
    p = stroke(v, a, 74, StrokeCap=skia.Paint.kRound_Cap)
    for q in b_mark():
        c.drawPath(q, p)
    c.restore()


def to_array(surface):
    """RGBA bytes as a numpy view copy."""
    return surface.toarray(colorType=skia.kRGBA_8888_ColorType)
