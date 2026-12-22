"""Puts a frame together: key renders, live graphics, lens, film."""
from __future__ import annotations

import functools
import math
import os

import cv2
import numpy as np
from PIL import Image

import camera
import core
import endcard
import laptop_spec as S
import pad
import screens
import shots
import timeline as T

HERE = os.path.dirname(os.path.abspath(__file__))
SCREEN_GAIN, PAD_GAIN, LEGEND_GAIN = 1.5, 3.4, 1.5
TOP, RIM = 4.4, 2.0   # overall balance of the two studio lights
LUT_PAD, LUT_SCR = core.srgb_lut(), core.srgb_lut()
NONE = np.zeros((1, 1, 3), np.float32)


@functools.lru_cache(None)
def legends():
    a = np.array(Image.open(os.path.join(HERE, "tex", "legends.png")).convert("L"))
    a = cv2.GaussianBlur(a, (0, 0), 0.8)
    return np.ascontiguousarray(a), a.shape[1] / S.WELL_W


def disc(img, r):
    """A lens-shaped blur of radius r pixels, run small when it is large."""
    if r < 0.45:
        return img
    k = 1
    while r / k > 9:
        k *= 2
    src = cv2.resize(img, None, fx=1 / k, fy=1 / k, interpolation=cv2.INTER_AREA) if k > 1 else img
    q = r / k
    n = int(math.ceil(q)) + 1
    y, x = np.mgrid[-n:n + 1, -n:n + 1]
    ker = np.clip(q + 0.5 - np.sqrt(x * x + y * y), 0, 1).astype(np.float32)
    out = cv2.filter2D(src, -1, ker / ker.sum(), borderType=cv2.BORDER_REPLICATE)
    if k > 1:
        out = cv2.resize(out, (img.shape[1], img.shape[0]), interpolation=cv2.INTER_CUBIC)
        np.maximum(out, 0, out=out)
    return out


LEVELS = [0.0, 1.5, 3.0, 6.0, 12.0, 24.0, 48.0, 96.0]


def focus_blur(layer, coc):
    """Depth of field for a flat layer: blends disc blurs by each pixel's circle of confusion (radius, px)."""
    lum = layer if layer.ndim == 2 else layer.max(2)
    on = lum > 1e-4
    if not on.any():
        return layer
    lo, hi = float(coc[on].min()), float(coc[on].max())
    if hi < 0.45:
        return layer
    # Light spreads past the layer's edge, where the plane's own blur still applies.
    c = np.clip(coc, lo, hi)
    out = np.zeros_like(layer)
    a = max(i for i, v in enumerate(LEVELS) if v <= lo)
    z = min((i for i, v in enumerate(LEVELS) if v >= min(hi, LEVELS[-1])), default=len(LEVELS) - 1)
    for i in range(a, z + 1):
        w = np.ones_like(c)
        if i > a:
            w = np.minimum(w, (c - LEVELS[i - 1]) / (LEVELS[i] - LEVELS[i - 1]))
        if i < z:
            w = np.minimum(w, (LEVELS[i + 1] - c) / (LEVELS[i + 1] - LEVELS[i]))
        w = np.clip(w, 0, 1)
        if w.max() <= 0:
            continue
        out += disc(layer, LEVELS[i]) * (w if layer.ndim == 2 else w[..., None])
    return out


def plane_coc(cam, focus, ap, W, H, point, normal):
    """Blur radius (px) of an endless plane at every pixel; computed small, it is smooth."""
    h, w = H // 8, W // 8
    F = cam[12] * w
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    sx, sy = (x + .5 - w / 2) / F, -(y + .5 - h / 2) / F
    d = [cam[9 + i] + sx * cam[3 + i] + sy * cam[6 + i] for i in range(3)]
    dn = d[0] * normal[0] + d[1] * normal[1] + d[2] * normal[2]
    num = sum((point[i] - cam[i]) * normal[i] for i in range(3))
    with np.errstate(divide="ignore", invalid="ignore"):
        depth = num / dn
    depth = np.where((depth > 0.3) & np.isfinite(depth), depth, 400.0)
    c = ap * np.abs(1 / depth - 1 / focus) * cam[12] * W
    return cv2.resize(np.minimum(c, 160).astype(np.float32), (W, H), interpolation=cv2.INTER_LINEAR)


def tone(x):
    """A film-like curve: straight in the shadows, long soft shoulder, colours keep their hue."""
    x = np.maximum(x, 0)
    peak = x.max(2, keepdims=True)
    a, b, c, d, e = 2.51, 0.03, 2.43, 0.59, 0.14

    def f(v):
        v = v * 0.62
        return v * (a * v + b) / (v * (c * v + d) + e)

    by_peak = x / np.maximum(peak, 1e-6) * f(peak)
    per = f(x)
    y = 0.55 * by_peak + 0.45 * per
    y = np.clip(y, 0, 1)
    return y + 0.10 * y * (1 - y) * (2 * np.sqrt(y) - 0.9)      # a touch of print contrast


def encode(x):
    return np.where(x <= 0.0031308, 12.92 * x, 1.055 * np.power(np.maximum(x, 1e-8), 1 / 2.4) - 0.055)


BLOOM = 0.04


def bloom(img, amount=BLOOM):
    """Light scattering in the lens: a small share of the picture spread wide, no threshold and no halo ring."""
    h, w = img.shape[:2]
    s = cv2.resize(img, (w // 4, h // 4), interpolation=cv2.INTER_AREA)
    s = np.minimum(s, 6.0)
    acc = np.zeros_like(s)
    for sig, k in ((2.2, .45), (7, .30), (22, .17), (60, .08)):
        f = 1 if sig < 10 else 4
        q = cv2.resize(s, (s.shape[1] // f, s.shape[0] // f), interpolation=cv2.INTER_AREA) if f > 1 else s
        q = cv2.GaussianBlur(q, (0, 0), sig / f)
        acc += k * (cv2.resize(q, (s.shape[1], s.shape[0]), interpolation=cv2.INTER_LINEAR) if f > 1 else q)
    acc = cv2.resize(acc, (w, h), interpolation=cv2.INTER_LINEAR)
    return img * (1 - amount) + acc * amount


@functools.lru_cache(4)
def vignette(W, H):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    r2 = ((x / W - .5) * 1.78) ** 2 + (y / H - .5) ** 2
    return (1 / (1 + 0.42 * r2) ** 2).astype(np.float32)[..., None]


def grain(frame_no, W, H, amount=0.016):
    rng = np.random.default_rng(9000 + frame_no)
    n = rng.standard_normal((H // 2 + 2, W // 2 + 2), dtype=np.float32)
    f = rng.standard_normal((H, W), dtype=np.float32)
    n = cv2.resize(n, (W, H), interpolation=cv2.INTER_CUBIC)
    return ((0.6 * n + 0.55 * f) * amount)[..., None]


def cam_at(t):
    i, sh = shots.shot_at(t)
    cam, focus, ap = camera.solve(sh.at(t), shots.shake(t))
    return i, cam, focus, ap


def speed(t, W):
    """Largest movement of the picture around time t, in pixels a second."""
    i, sh = shots.shot_at(t)
    d = 1 / 240
    a, b = max(t - d, sh.a), min(t + d, sh.b - 1e-6)
    ca, _, _ = camera.solve(sh.at(a))
    cb, _, _ = camera.solve(sh.at(b))
    lid = T.lid_angle(t)
    pts = [(x, y, 0) for x in (-6.5, 0, 6.5) for y in (-10.4, -6.4, -2.4, 4)] + list(S.display_corners(lid))
    m = 0.0
    for p in pts:
        uv = []
        for c in (ca, cb):
            v = np.array(p) - c[:3]
            f = float(v @ c[9:12])
            if f < 1.0:
                break
            uv.append((c[12] * W * float(v @ c[3:6]) / f, c[12] * W * float(v @ c[6:9]) / f))
        if len(uv) == 2 and abs(uv[1][0]) < W * 0.6 and abs(uv[1][1]) < W * 0.35:
            m = max(m, math.dist(*uv) / max(b - a, 1e-6))
    return m


def subframes(t, W):
    """Enough samples across a half-open shutter that a whip smears instead of stuttering."""
    px = speed(t, W) * 0.5 / T.FPS
    return int(min(max(4, math.ceil(px / 4.0)), 14))


HALTON = [(0.5, 0.5)] + [((i * 0.7548776662) % 1, (i * 0.5698402909) % 1) for i in range(1, 64)]


WARM = np.array([1.0, 0.985, 0.965], np.float32)
_x = np.linspace(0, 1, 4096) ** 2 * 12.0
SHOWN = _x, encode(tone(np.repeat(_x[:, None, None], 3, 2)))[:, 0, 0]     # how bright a white of strength x ends up


def finish(img, light, gain):
    """Lens and film for the picture `img` and the white light drawn on the trackpad.

    The lettering is far brighter than film white, and a letter's edge that is a third covered would already clip
    and turn to stairs. So it scatters in the lens like any light, but its own shape is exposed apart and its edges
    are averaged as they will be seen.
    """
    if light.max() < 1e-4:
        return encode(tone(bloom(img) * gain))
    glow = np.maximum(bloom(img + light[..., None] * WARM) - (1 - BLOOM) * light[..., None] * WARM, 0)
    base = encode(tone(glow * gain))
    seen = np.interp(light * gain[..., 0], *SHOWN).astype(np.float32)
    seen = cv2.GaussianBlur(seen, (0, 0), 0.62 * img.shape[0] / 1080)
    return base + seen[..., None] * WARM ** 0.45 * (1 - np.minimum(base, 1))


def assemble(t, W, H, keys=None, sub=None, frame_no=0, raw=False):
    """One finished frame as uint8 RGB. `keys` is a renderkeys.Keys, or None for a flat-shaded animatic."""
    n = sub or subframes(t, W)
    if t > DARK and keys is not None:        # every lamp is out: only the mark is left
        n = 0
    beauty = np.zeros((H, W, 3), np.float32)
    ov_pad = np.zeros((H, W), np.float32)
    ov_scr = np.zeros((H, W, 3), np.float32)
    ptex, spans = pad.draw(t)
    stex, back = screens.draw(t)
    mean = (LUT_SCR[stex[::16, ::16]].reshape(-1, 3).mean(0) * back).astype(np.float64)
    look = lights(t, mean)
    # The display is far finer than the frame: average it down first or it shimmers.
    leg, ppc = legends()
    lit = spans
    i0, sh = shots.shot_at(t)
    flat = np.array([0.0008, 0.16, 0.06, 0.02])
    for k in range(n):
        tt = min(max(t + (k / n - 0.5 + 0.5 / n) * 0.5 / T.FPS, sh.a), sh.b - 1e-5)
        _, cam, focus, ap = cam_at(tt)
        lid = core.lid_cs(T.lid_angle(tt))
        jx, jy = HALTON[k]
        if keys is None:
            core.frame(W, H, jx, jy, cam, np.array([focus, ap]), lid, cam, np.ones(2), lid, NONE, NONE, NONE, cam, np.ones(2), lid, NONE, NONE, NONE, 0.0, False,
                       beauty, ov_pad, ov_scr, ptex, float(pad.PPC), 0.0, leg, ppc, look["legends"], look["wave"], stex, LUT_SCR, lit, flat)
        else:
            A, B, mix = keys.around(tt, look)
            core.frame(W, H, jx, jy, cam, np.array([focus, ap]), lid, A.cam, A.lens, A.lid, A.base, A.spill, A.keys, B.cam, B.lens, B.lid, B.base, B.spill, B.keys, mix, True,
                       beauty, ov_pad, ov_scr, ptex, float(pad.PPC), 0.0, leg, ppc, look["legends"], look["wave"], stex, LUT_SCR, lit, flat)
    if n:
        beauty /= n
        ov_pad /= n
        ov_scr /= n
    _, cam, focus, ap = cam_at(t)
    ov_pad *= PAD_GAIN * look["pad"]
    ov_scr *= SCREEN_GAIN * back
    ov_pad = focus_blur(ov_pad, plane_coc(cam, focus, ap, W, H, (0, 0, 0), (0, 0, 1)))
    a = math.radians(T.lid_angle(t))
    ov_scr = focus_blur(ov_scr, plane_coc(cam, focus, ap, W, H, S.HINGE, (0, math.sin(a), math.cos(a))))
    if T.scene_at(t) == "mark":
        ov_pad *= endcard.pad_share(t)
        card = endcard.layer(t, cam, W, H)
        if card is not None:
            ov_pad = ov_pad + card
    img = beauty + ov_scr
    if raw:
        return img + ov_pad[..., None] * WARM
    out = finish(img, ov_pad, vignette(W, H) * look["expose"])
    out = out + grain(frame_no, W, H) * (0.35 + 0.65 * np.sqrt(np.clip(out, 0, 1))) * (1 - 0.6 * out)
    return (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)


# ---------------------------------------------------------------- the lighting board
DARK = endcard.MORPH[0] + 0.35         # by now the last light on the laptop has followed the mark away
SOFT = {"glide", "volume", "bright", "keys", "tracks", "corner", "mute"}     # scenes the camera flies into without a cut


def lights(t, screen_mean):
    """The board at time t. Where one scene runs into the next, its studio lights are eased across the join."""
    sc = T.scene_at(t)
    now = board(sc, t, screen_mean)
    names = [n for n, _, _ in T.SCENES]
    i, half = names.index(sc), 0.24
    other = None
    if sc in SOFT and t - T.START[sc] < half:
        other, x = names[i - 1], 0.5 - 0.5 * (t - T.START[sc]) / half
    elif i + 1 < len(names) and names[i + 1] in SOFT and T.END[sc] - t < half:
        other, x = names[i + 1], 0.5 - 0.5 * (T.END[sc] - t) / half
    if other:
        o, x = board(other, t, screen_mean), T.smooth(x)
        for n in ("top", "rim", "front", "keys"):
            now["groups"][n] = now["groups"][n] * (1 - x) + o["groups"][n] * x
        now["legends"] = T.lerp(now["legends"], o["legends"], x)
    return now


def board(sc, t, screen_mean):
    """What every light group does in scene `sc`: a colour each, plus the key legends and exposure."""
    w = np.array([1.0, 1.0, 1.0])
    k = dict(top=1.0, rim=1.0)
    legends_, wave = 0.0, np.array([1.0, 0.0, 0.0])
    expose = 1.0
    pad_on = edge_on = 1.0
    ease = lambda a, b_: T.smooth(T.span(t, a, b_))
    if sc == "lid":
        k = dict(top=0.55 * ease(T.bar(1) - 0.1, T.bar(1) + 1.2), rim=0.10 + 0.95 * ease(0.5, 2.2), front=1.9 * ease(0.05, 0.9))
    elif sc == "open":
        up, over = ease(T.bar(2) + 0.5, T.bar(3)), ease(T.bar(3) - 0.4, T.bar(3) + 0.9)
        k = dict(top=T.lerp(0.55, 1.10, up), rim=T.lerp(1.0, 1.3, up) * (1 - 0.45 * over), front=1.9 * (1 - ease(T.bar(2) + 0.7, T.SCREEN_WAKE + 0.5)))
        screen_mean = screen_mean * 4.0       # the wallpaper is dark; its lamp still has to reach the keys
    elif sc == "glide":
        k = dict(top=0.95, rim=0.7)
    elif sc == "edges":
        k = dict(top=0.38, rim=0.7) if t < T.bar(7) else dict(top=0.85, rim=0.8)
    elif sc == "volume":
        k = dict(top=0.50, rim=0.85)
    elif sc == "bright":
        up = T.slide_level(T.BRI, t)
        k = dict(top=T.lerp(0.10, 0.34, up), rim=T.lerp(0.28, 0.8, up))
    elif sc == "keys":
        lv = T.slide_level(T.KEY, t)
        d = ease(T.START["keys"], T.START["keys"] + 0.4)
        k = dict(top=T.lerp(0.34, 0.085, d), rim=T.lerp(0.8, 0.30, d))
        u = T.slide_pos(T.KEY, t)
        x = S.PAD_C[0] - S.PAD_W / 2 + 1.05 + u * (S.PAD_W - 2.1)
        run = T.window(t, T.KEY["go"], T.KEY["stop"] + 0.4, 0.2, 0.5)
        wave = np.array([1.0 - 0.35 * run, 0.9 * run, x * 2.0])
        legends_ = LEGEND_GAIN * lv ** 1.3
    elif sc == "tracks":
        d = ease(T.START["tracks"], T.START["tracks"] + 0.4)
        k = dict(top=T.lerp(0.10, 0.34, d), rim=T.lerp(0.3, 0.9, d))
        legends_ = LEGEND_GAIN * 0.35
    elif sc in ("corner", "hero"):
        k = dict(top=0.42, rim=1.0)
        legends_ = LEGEND_GAIN * 0.35
    elif sc == "mute":
        q = T.smooth(T.span(t, T.MUTE_ON, T.MUTE_ON + 0.12))
        k = dict(top=T.lerp(0.42, 0.13, q), rim=T.lerp(1.0, 0.30, q))
        legends_ = LEGEND_GAIN * 0.35 * (1 - q)
    elif sc == "mark":
        d = 1 - ease(T.bar(22) - 0.1, T.bar(22) + 0.55)
        k = dict(top=0.42 * d, rim=1.0 * d * d)
        legends_ = LEGEND_GAIN * 0.35 * d
        screen_mean = screen_mean * d
        edge_on = 1 - ease(endcard.CLOSE[1], DARK)
    k["top"] *= TOP
    k["rim"] *= RIM
    g = {n: k.get(n, 0.0) * w for n in ("top", "rim", "front")}
    g["screen"] = np.asarray(screen_mean) * SCREEN_GAIN
    g["keys"] = np.array([1.0, 0.985, 0.96]) * legends_ * 0.6
    g["edge"] = np.array([1.0, 0.985, 0.965]) * edge_on
    return dict(groups=g, legends=legends_, wave=wave, expose=expose, pad=pad_on)


if __name__ == "__main__":  # comp.py out.png W t [t ...]: animatic stills
    import sys
    out, W = sys.argv[1], int(sys.argv[2])
    H = W * 9 // 16
    ts = [float(eval(x, {"b": T.bar, "q": T.beat})) for x in sys.argv[3:]]
    cols = min(6, len(ts))
    rows = math.ceil(len(ts) / cols)
    sheet = np.zeros((rows * H, cols * W, 3), np.uint8)
    for i, t in enumerate(ts):
        im = assemble(t, W, H, sub=2)
        cv2.putText(im, f"{t:.2f}", (6, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (255, 190, 90), 1, cv2.LINE_AA)
        r, c = divmod(i, cols)
        sheet[r * H:(r + 1) * H, c * W:(c + 1) * W] = im
    Image.fromarray(sheet).save(out)
