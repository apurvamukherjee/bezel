"""Draws the laptop's still textures: key legends and the speaker grille."""
import sys

import numpy as np
import skia

import laptop_spec as S

PX = 150  # pixels per centimetre


def typeface(name="Inter", weight=500, slant=skia.FontStyle.kUpright_Slant):
    tf = skia.FontMgr().matchFamilyStyle(name, skia.FontStyle(weight, 5, slant))
    if tf is None:
        raise SystemExit(f"font not found: {name}")
    return tf


def centred(c, text, font, x, y, paint):
    w = font.measureText(text)
    c.drawString(text, x - w / 2, y, font, paint)


def f_icon(c, i, x, y, s, p):
    """Function-row pictograms, drawn from simple strokes: x, y centre, s size in px."""
    st = skia.Paint(AntiAlias=True, Color=skia.ColorWHITE, Style=skia.Paint.kStroke_Style, StrokeWidth=s * 0.09,
                    StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join)

    def sun(r, ray):
        c.drawCircle(x, y, r, st)
        for k in range(8):
            a = k * np.pi / 4
            c.drawLine(x + np.cos(a) * (r + ray * .7), y + np.sin(a) * (r + ray * .7),
                       x + np.cos(a) * (r + ray * 1.5), y + np.sin(a) * (r + ray * 1.5), st)

    def tri(cx, d):
        path = skia.Path()
        path.moveTo(cx - d * s * .16, y - s * .2); path.lineTo(cx + d * s * .16, y); path.lineTo(cx - d * s * .16, y + s * .2); path.close()
        c.drawPath(path, p)

    def speaker(waves):
        path = skia.Path()
        x0 = x - s * .3
        path.moveTo(x0, y - s * .1); path.lineTo(x0 + s * .12, y - s * .1); path.lineTo(x0 + s * .3, y - s * .26)
        path.lineTo(x0 + s * .3, y + s * .26); path.lineTo(x0 + s * .12, y + s * .1); path.lineTo(x0, y + s * .1); path.close()
        c.drawPath(path, p)
        for k in range(waves):
            r = s * (.14 + .13 * k)
            c.drawArc(skia.Rect.MakeLTRB(x0 + s * .3 - r, y - r, x0 + s * .3 + r, y + r), -45, 90, False, st)

    if i == 1: sun(s * .1, s * .13)
    elif i == 2: sun(s * .15, s * .15)
    elif i == 3:
        for dx, dy, w, h in ((-.34, -.24, .3, .2), (.04, -.24, .3, .2), (-.2, .04, .4, .22)):
            c.drawRoundRect(skia.Rect.MakeXYWH(x + dx * s, y + dy * s, w * s, h * s), s * .03, s * .03, st)
    elif i == 4:
        c.drawCircle(x - s * .05, y - s * .05, s * .18, st); c.drawLine(x + s * .09, y + s * .09, x + s * .26, y + s * .26, st)
    elif i == 5:
        c.drawRoundRect(skia.Rect.MakeXYWH(x - s * .09, y - s * .28, s * .18, s * .32), s * .09, s * .09, st)
        c.drawArc(skia.Rect.MakeXYWH(x - s * .2, y - s * .22, s * .4, s * .4), 0, 180, False, st); c.drawLine(x, y + s * .18, x, y + s * .28, st)
    elif i == 6:
        path = skia.Path(); path.addCircle(x, y, s * .24); cut = skia.Path(); cut.addCircle(x + s * .13, y - s * .08, s * .2)
        c.drawPath(skia.Op(path, cut, skia.PathOp.kDifference_PathOp), p)
    elif i == 7: tri(x - s * .14, -1); tri(x + s * .16, -1)
    elif i == 8:
        tri(x - s * .14, 1); c.drawLine(x + s * .14, y - s * .18, x + s * .14, y + s * .18, st); c.drawLine(x + s * .27, y - s * .18, x + s * .27, y + s * .18, st)
    elif i == 9: tri(x - s * .16, 1); tri(x + s * .14, 1)
    elif i == 10: speaker(0)
    elif i == 11: speaker(1)
    elif i == 12: speaker(2)


def legends(path):
    w, h = round(S.WELL_W * PX), round(S.WELL_H * PX)
    surf = skia.Surface(w, h)
    c = surf.getCanvas()
    c.clear(skia.ColorBLACK)
    ox, oy = S.WELL_C[0] - S.WELL_W / 2, S.WELL_C[1] + S.WELL_H / 2
    p = skia.Paint(AntiAlias=True, Color=skia.ColorWHITE)
    tf = typeface("Inter", 500)
    for label, second, x0, y0, x1, y1 in S.keys():
        X0, X1 = (x0 - ox) * PX, (x1 - ox) * PX
        Y0, Y1 = (oy - y1) * PX, (oy - y0) * PX
        cx, cy = (X0 + X1) / 2, (Y0 + Y1) / 2
        m = 0.17 * PX
        if label in ("space", "id"):
            continue
        if label[0] == "F" and label[1:].isdigit():
            f_icon(c, int(label[1:]), cx, cy - 0.13 * PX, 0.62 * PX, p)
            centred(c, label, skia.Font(tf, 0.21 * PX), cx, Y1 - m * 0.95, p)
        elif label in "◀▶▲▼":
            s = 0.15 * PX
            path_ = skia.Path()
            a = {"▶": 0, "▼": 90, "◀": 180, "▲": 270}[label] * np.pi / 180
            for k, (px, py) in enumerate(((s, 0), (-s * .7, -s), (-s * .7, s))):
                q = (cx + px * np.cos(a) - py * np.sin(a), cy + px * np.sin(a) + py * np.cos(a))
                path_.moveTo(*q) if k == 0 else path_.lineTo(*q)
            path_.close()
            c.drawPath(path_, p)
        elif len(label) > 1:  # word keys sit in the lower outside corner
            f = skia.Font(tf, 0.25 * PX)
            right = label in ("delete", "return") or (label in ("shift", "option", "command") and x0 > 0)
            tw = f.measureText(label)
            c.drawString(label, X1 - m - tw if right else X0 + m, Y1 - m, f, p)
            if second:
                f2 = skia.Font(tf, 0.31 * PX)
                tw = f2.measureText(second)
                c.drawString(second, X0 + m if right else X1 - m - tw, Y0 + m + 0.2 * PX, f2, p)
        elif second:
            f = skia.Font(tf, 0.40 * PX)
            centred(c, second, f, cx, cy - 0.10 * PX, p)
            centred(c, label, f, cx, cy + 0.42 * PX, p)
        else:
            centred(c, label, skia.Font(tf, 0.56 * PX), cx, cy + 0.20 * PX, p)
    surf.makeImageSnapshot().save(path, skia.kPNG)


def grille(path, w_cm=1.15, h_cm=10.6, pitch=0.105, r=0.034, px=220):
    """White dots on black: the perforated speaker strip."""
    w, h = round(w_cm * px), round(h_cm * px)
    surf = skia.Surface(w, h)
    c = surf.getCanvas()
    c.clear(skia.ColorBLACK)
    p = skia.Paint(AntiAlias=True, Color=skia.ColorWHITE)
    rows = int(h_cm / (pitch * 0.866))
    for j in range(rows):
        y = (j + 0.5) * pitch * 0.866
        for i in range(int(w_cm / pitch) + 1):
            x = (i + (0.5 if j % 2 else 0.0) + 0.25) * pitch
            if x + r > w_cm or x - r < 0:
                continue
            c.drawCircle(x * px, y * px, r * px, p)
    surf.makeImageSnapshot().save(path, skia.kPNG)


if __name__ == "__main__":
    out = sys.argv[1]
    legends(f"{out}/legends.png")
    grille(f"{out}/grille.png")
