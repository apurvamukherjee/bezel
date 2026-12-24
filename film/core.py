"""The compositor's engine: casts a ray per pixel against the laptop's simple
solid (body, lid, floor), finds the same surface point in the two nearest
rendered keys, and lays the live graphics (display, trackpad, key legends)
onto their real surfaces.
"""
import math

import numpy as np
from numba import njit

import laptop_spec as S

BX, BY, BZ0 = S.W / 2, S.D / 2, -S.BASE_H
LY0, LY1, LZ0, LZ1 = -S.LID_D, 0.56, -0.034, S.LID_T
HX, HY, HZ = S.HINGE
FLOOR = S.FLOOR_Z
PADX0, PADX1 = S.PAD_C[0] - S.PAD_W / 2, S.PAD_C[0] + S.PAD_W / 2
PADY0, PADY1 = S.PAD_C[1] - S.PAD_H / 2, S.PAD_C[1] + S.PAD_H / 2
WX0, WY1 = S.WELL_C[0] - S.WELL_W / 2, S.WELL_C[1] + S.WELL_H / 2
DX0, DY0 = -S.DISP_W / 2, -(S.DISP_C + S.DISP_H / 2)   # display's top-left corner, lid-local
FAR = 1.0e6


@njit(cache=True, fastmath=True, inline="always")
def _box(ox, oy, oz, dx, dy, dz, x0, x1, y0, y1, z0, z1):
    """Distance to an axis-aligned box, and which axis was hit (0 x, 1 y, 2 z)."""
    ix, iy, iz = 1.0 / (dx if abs(dx) > 1e-9 else 1e-9), 1.0 / (dy if abs(dy) > 1e-9 else 1e-9), 1.0 / (dz if abs(dz) > 1e-9 else 1e-9)
    a, b = (x0 - ox) * ix, (x1 - ox) * ix
    if a > b: a, b = b, a
    tn, tf, ax = a, b, 0
    a, b = (y0 - oy) * iy, (y1 - oy) * iy
    if a > b: a, b = b, a
    if a > tn: tn, ax = a, 1
    if b < tf: tf = b
    a, b = (z0 - oz) * iz, (z1 - oz) * iz
    if a > b: a, b = b, a
    if a > tn: tn, ax = a, 2
    if b < tf: tf = b
    if tn > tf or tn < 1e-4:
        return FAR, 0
    return tn, ax


@njit(cache=True, fastmath=True, inline="always")
def _cast(ox, oy, oz, dx, dy, dz, c, s):
    """Nearest surface: (distance, id, axis). ids: 0 sky, 1 body, 2 lid, 3 floor."""
    t, ax = _box(ox, oy, oz, dx, dy, dz, -BX, BX, -BY, BY, BZ0, 0.0)
    k = 1
    # into lid space: inverse of rotate-about-x (c, s) then move to the hinge
    px, py, pz = ox - HX, oy - HY, oz - HZ
    ly, lz = c * py + s * pz, -s * py + c * pz
    ey, ez = c * dy + s * dz, -s * dy + c * dz
    t2, ax2 = _box(px, ly, lz, dx, ey, ez, -BX, BX, LY0, LY1, LZ0, LZ1)
    if t2 < t:
        t, k, ax = t2, 2, ax2
    if dz < -1e-7:
        t3 = (FLOOR - oz) / dz
        if t3 < t:
            t, k, ax = t3, 3, 2
    if t >= FAR:
        return 4.0e3, 0, 0
    return t, k, ax


@njit(cache=True, fastmath=True)
def _halo(ox, oy, oz, dx, dy, dz, x0, x1, y0, y1, z0, z1, near, fw, focus, ap, px):
    """A solid's blurred outline. Out of focus, its edge spreads past its true shape, and that spread has to
    travel with the solid and not with what lies behind it. Finds where the ray passes closest to the solid and returns
    that distance if the blur there reaches the ray, or FAR. `near` is the true hit behind; `fw` turns distance into
    depth; `px` is a pixel's size at depth 1."""
    g = 1.2
    t, _ = _box(ox, oy, oz, dx, dy, dz, x0 - g, x1 + g, y0 - g, y1 + g, z0 - g, z1 + g)
    if t >= FAR and x0 - g < ox < x1 + g and y0 - g < oy < y1 + g and z0 - g < oz < z1 + g:
        t = 0.0
    if t >= near:
        return FAR
    b = min(near, t + 60.0)
    m = max(abs(1.0 - t * fw / focus), abs(1.0 - b * fw / focus)) * ap * 1.1 + 1.6 * px * b * fw      # it can't reach further than this
    if m < g and t > 0:
        t, _ = _box(ox, oy, oz, dx, dy, dz, x0 - m, x1 + m, y0 - m, y1 + m, z0 - m, z1 + m)
        if t >= near:
            return FAR
    a, p = t, 0.0
    for _ in range(18):                     # the distance to a box along a line has one dip: close in on it
        u, v = a + (b - a) * 0.382, a + (b - a) * 0.618
        ex, ey, ez = ox + u * dx, oy + u * dy, oz + u * dz
        p = max(x0 - ex, 0.0, ex - x1) ** 2 + max(y0 - ey, 0.0, ey - y1) ** 2 + max(z0 - ez, 0.0, ez - z1) ** 2
        ex, ey, ez = ox + v * dx, oy + v * dy, oz + v * dz
        q = max(x0 - ex, 0.0, ex - x1) ** 2 + max(y0 - ey, 0.0, ey - y1) ** 2 + max(z0 - ez, 0.0, ez - z1) ** 2
        if p < q:
            b = v
        else:
            a, p = u, q
    t = 0.5 * (a + b)
    depth = t * fw
    m = min(ap * abs(1.0 - depth / focus) * 1.1 + 1.6 * px * depth, g)
    return t if p < m * m else FAR


@njit(cache=True, fastmath=True, inline="always")
def _bil(img, u, v, out):
    """Bilinear sample at pixel centre coordinates; False when outside."""
    h, w = img.shape[0], img.shape[1]
    u -= 0.5
    v -= 0.5
    if u < -0.5 or v < -0.5 or u > w - 0.5 or v > h - 0.5:
        return False
    u = min(max(u, 0.0), w - 1.001)
    v = min(max(v, 0.0), h - 1.001)
    x, y = int(u), int(v)
    fx, fy = u - x, v - y
    a, b, c, d = (1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy
    for k in range(3):
        out[k] = a * img[y, x, k] + b * img[y, x + 1, k] + c * img[y + 1, x, k] + d * img[y + 1, x + 1, k]
    return True


@njit(cache=True, fastmath=True, inline="always", boundscheck=False)
def _cubic(img, u, v, out):
    """Catmull-Rom sample, for taking the key renders up to full size without going soft."""
    h, w = img.shape[0], img.shape[1]
    u -= 0.5
    v -= 0.5
    if u < 1.0 or v < 1.0 or u > w - 3.0 or v > h - 3.0:
        return _bil(img, u + 0.5, v + 0.5, out)
    x, y = int(u), int(v)
    f, g = np.float32(u - x), np.float32(v - y)
    k, o, t, d = np.float32(0.5), np.float32(1.0), np.float32(2.5), np.float32(1.5)
    e = np.float32(2.0)
    a0, a1, a2, a3 = f * (-k + f * (o - k * f)), o + f * f * (-t + d * f), f * (k + f * (e - d * f)), f * f * (-k + k * f)
    b0, b1, b2, b3 = g * (-k + g * (o - k * g)), o + g * g * (-t + d * g), g * (k + g * (e - d * g)), g * g * (-k + k * g)
    r0 = r1 = r2 = np.float32(0.0)
    for j, wy in ((y - 1, b0), (y, b1), (y + 1, b2), (y + 2, b3)):
        r0 += wy * (a0 * img[j, x - 1, 0] + a1 * img[j, x, 0] + a2 * img[j, x + 1, 0] + a3 * img[j, x + 2, 0])
        r1 += wy * (a0 * img[j, x - 1, 1] + a1 * img[j, x, 1] + a2 * img[j, x + 1, 1] + a3 * img[j, x + 2, 1])
        r2 += wy * (a0 * img[j, x - 1, 2] + a1 * img[j, x, 2] + a2 * img[j, x + 1, 2] + a3 * img[j, x + 2, 2])
    out[0], out[1], out[2] = max(r0, 0.0), max(r1, 0.0), max(r2, 0.0)
    return True


@njit(cache=True, fastmath=True, inline="always")
def _lookup(P, k, cam, lens, c, s, kw, kh, hit, sure):
    """Where surface point P (lid-local when k is 2) sits in a key's picture, and how far to trust it:
    0 if that key didn't see it, fading up from the picture's border so no seam shows where one key runs out.
    `sure` skips the test for things in the way. Returns the trust, and whether nothing is in the way."""
    x, y, z = P[0], P[1], P[2]
    if k == 2:
        x, y, z = HX + x, HY + c * y - s * z, HZ + s * y + c * z
    vx, vy, vz = x - cam[0], y - cam[1], z - cam[2]
    r = vx * cam[3] + vy * cam[4] + vz * cam[5]
    u = vx * cam[6] + vy * cam[7] + vz * cam[8]
    f = vx * cam[9] + vy * cam[10] + vz * cam[11]
    if f < 1e-3:
        return 0.0, False
    hit[0] = (0.5 + cam[12] * r / f) * kw
    hit[1] = (0.5 * kh / kw - cam[12] * u / f) * kw
    e = min(hit[0], kw - hit[0], hit[1], kh - hit[1]) / (0.14 * kw)
    if e <= 0:
        e = 0.0
    else:
        e = 1.0 if e >= 1 else e * e * (3 - 2 * e) + 1e-4
    if sure:
        return e, True
    clear = True
    d = math.sqrt(vx * vx + vy * vy + vz * vz)
    if k != 2:
        # Under the lid's soft edge this key shows some lid, not this surface: use it only if nothing better.
        px, py, pz = cam[0] - HX, cam[1] - HY, cam[2] - HZ
        dx, dy, dz = vx / d, vy / d, vz / d
        if _halo(px, c * py + s * pz, -s * py + c * pz, dx, c * dy + s * dz, -s * dy + c * dz, -BX, BX, LY0, LY1, LZ0, LZ1,
                 d, f / d, lens[0], lens[1], 1.6 / (cam[12] * kw)) < d - 0.3:
            e *= 1e-5
            clear = False
    if k == 0:
        return e, clear
    t, j, _ = _cast(cam[0], cam[1], cam[2], vx / d, vy / d, vz / d, c, s)
    if t > d * 0.985 - 0.25:
        return e, clear
    return 0.0, False


@njit(cache=True, fastmath=True, inline="always")
def _again(ox, oy, oz, dx, dy, dz, c, s, k, ax):
    """Distance to a surface already known: solid `k`, the side facing us on axis `ax`."""
    if k == 0:
        return 4.0e3
    if k == 3:
        return (FLOOR - oz) / dz
    if k == 1:
        if ax == 0:
            return ((-BX if dx > 0 else BX) - ox) / dx
        if ax == 1:
            return ((-BY if dy > 0 else BY) - oy) / dy
        return ((BZ0 if dz > 0 else 0.0) - oz) / dz
    py, pz = oy - HY, oz - HZ
    if ax == 0:
        return ((-BX if dx > 0 else BX) - (ox - HX)) / dx
    if ax == 1:
        e = c * dy + s * dz
        return ((LY0 if e > 0 else LY1) - (c * py + s * pz)) / e
    e = -s * dy + c * dz
    return ((LZ0 if e > 0 else LZ1) - (-s * py + c * pz)) / e


MIRROR = 68.0      # how far the studio lights stand from the laptop


@njit(cache=True, fastmath=True, inline="always")
def _plate(k, ax, x, y, z, lx, ly, lz, dz):
    """Which flat, featureless piece this point is on: 1 the trackpad, 2 the lid's back, 0 none."""
    if ax != 2:
        return 0
    if k == 1 and dz < 0:
        return 1 if PADX0 < x < PADX1 and PADY0 < y < PADY1 else 0
    elif k == 2 and lz > 0.5 * (LZ0 + LZ1):
        return 2
    return 0


@njit(cache=True, fastmath=True, inline="always")
def _mirror(plate, x, y, dx, dy, dz, cam, lens, c, s, kw, kh, hit):
    """What shows in a smooth surface is the lights' mirror image, which slides over it as the camera moves. Finds where a
    key saw that same piece of the image, and how far to use it instead of the surface point: not at all if it had already
    left the surface there, or near the rim. For the lid, x, y and the ray are in the lid's own space."""
    ox, oy, oz = cam[0], cam[1], cam[2]
    if plate == 2:
        px, py, pz = ox - HX, oy - HY, oz - HZ
        ox, oy, oz = px, c * py + s * pz, -s * py + c * pz - LZ1
        x0, x1, y0, y1 = -BX, BX, LY0, LY1
    else:
        x0, x1, y0, y1 = PADX0, PADX1, PADY0, PADY1
    if oz < 0.05:
        return 0.0
    mx, my, mz = x + dx * MIRROR, y + dy * MIRROR, dz * MIRROR
    h = oz / (oz - mz)
    qx, qy = ox + (mx - ox) * h, oy + (my - oy) * h
    room = min(x - x0, x1 - x, y - y0, y1 - y, qx - x0, x1 - qx, qy - y0, y1 - qy) - 0.42
    if room <= 0:
        return 0.0
    qz = 0.0
    if plate == 2:
        qx, qy, qz = HX + qx, HY + c * qy - s * LZ1, HZ + s * qy + c * LZ1
    vx, vy, vz = qx - cam[0], qy - cam[1], qz - cam[2]
    f = vx * cam[9] + vy * cam[10] + vz * cam[11]
    if f < 1e-3:
        return 0.0
    hit[0] = (0.5 + cam[12] * (vx * cam[3] + vy * cam[4] + vz * cam[5]) / f) * kw
    hit[1] = (0.5 * kh / kw - cam[12] * (vx * cam[6] + vy * cam[7] + vz * cam[8]) / f) * kw
    room -= lens[1] * abs(1.0 - f / lens[0])          # out of focus, the rim is smeared this far in
    e = min(hit[0], kw - hit[0], hit[1], kh - hit[1]) / (0.03 * kw)
    e = min(e, room / 0.25, 1.0)
    return e * e * (3 - 2 * e) if e > 0 else 0.0


TILE = 16


@njit(cache=True, fastmath=True)
def frame(W, H, jx, jy, cam, lens, lid, camA, lensA, lidA, baseA, spillA, keysA, camB, lensB, lidB, baseB, spillB, keysB, mix, has_keys,
          beauty, over_pad, over_scr, pad_tex, pad_ppc, pad_m, legends, leg_ppc, leg_level, wave, scr, lut, lit, flat):
    """Adds one sub-frame into `beauty`, `over_pad` and `over_scr` (H, W, 3 float32).

    cam: position, right, up, forward, focal length over sensor width. lid: (cos, sin).
    lit: the lit stretch of each edge, rows R L T B of (from, to) in cm along the edge.
    """
    c, s = lid[0], lid[1]
    F = cam[12] * W
    buf, tmp, hit, P = np.zeros(3), np.zeros(3), np.zeros(2), np.zeros(3)
    kh, kw = baseA.shape[0], baseA.shape[1]
    sh, sw = scr.shape[0], scr.shape[1]
    ph, pw = pad_tex.shape[0], pad_tex.shape[1]
    lh, lw = legends.shape[0], legends.shape[1]
    # Tile by tile: if all round a tile's rim there is one surface with nothing before it, here and in both keys, the
    # inside is that surface too, since neither solid is ever small enough to hide in it.
    for q0 in range(((H + TILE - 1) // TILE) * ((W + TILE - 1) // TILE) * 2):
        ty, tx, inner = q0 // 2 // ((W + TILE - 1) // TILE) * TILE, q0 // 2 % ((W + TILE - 1) // TILE) * TILE, q0 % 2
        if inner == 0:
            one, k0, ax0 = has_keys, -1, -1
        y1, x1 = min(ty + TILE, H), min(tx + TILE, W)
        for y in range(ty + inner, y1 - inner):
          sy = -(y + jy - 0.5 * H) / F
          for x in range(tx + inner, x1 - inner, 1 if inner or y == ty or y == y1 - 1 else max(x1 - tx - 1, 1)):
            sure = one and inner == 1
            sx = (x + jx - 0.5 * W) / F
            dx = cam[9] + sx * cam[3] + sy * cam[6]
            dy = cam[10] + sx * cam[4] + sy * cam[7]
            dz = cam[11] + sx * cam[5] + sy * cam[8]
            n = 1.0 / math.sqrt(dx * dx + dy * dy + dz * dz)
            dx *= n; dy *= n; dz *= n
            if sure:
                t, k, ax = _again(cam[0], cam[1], cam[2], dx, dy, dz, c, s, k0, ax0), k0, ax0
            else:
                t, k, ax = _cast(cam[0], cam[1], cam[2], dx, dy, dz, c, s)
            wx, wy, wz = cam[0] + t * dx, cam[1] + t * dy, cam[2] + t * dz
            # The point to look up in the keys: usually this one, or the solid whose soft edge reaches here.
            th, kh_ = t, k
            if has_keys and k != 2 and not sure:
                fw = dx * cam[9] + dy * cam[10] + dz * cam[11]
                py, pz = cam[1] - HY, cam[2] - HZ
                e = _halo(cam[0] - HX, c * py + s * pz, -s * py + c * pz, dx, c * dy + s * dz, -s * dy + c * dz,
                          -BX, BX, LY0, LY1, LZ0, LZ1, t, fw, lens[0], lens[1], 1.0 / F)
                if e < FAR:
                    th, kh_ = e, 2
                elif k != 1:
                    e = _halo(cam[0], cam[1], cam[2], dx, dy, dz, -BX, BX, -BY, BY, BZ0, 0.0, t, fw, lens[0], lens[1], 1.0 / F)
                    if e < FAR:
                        th, kh_ = e, 1
            hx, hy, hz = cam[0] + th * dx, cam[1] + th * dy, cam[2] + th * dz
            if kh_ == 2:
                qy, qz = hy - HY, hz - HZ
                P[0], P[1], P[2] = hx - HX, c * qy + s * qz, -s * qy + c * qz
            else:
                P[0], P[1], P[2] = hx, hy, hz

            if has_keys:
                ga, ca = _lookup(P, kh_, camA, lensA, lidA[0], lidA[1], kw, kh, hit, sure)
                au, av = hit[0], hit[1]
                gb, cb = _lookup(P, kh_, camB, lensB, lidB[0], lidB[1], kw, kh, hit, sure)
                bu, bv = hit[0], hit[1]
                if inner == 0 and one:
                    if k0 < 0:
                        k0, ax0 = k, ax
                    one = ca and cb and k == k0 and ax == ax0 and kh_ == k
                wa, wb = (1 - mix) * ga, mix * gb
                if wa + wb < 1e-7:  # neither saw it: take whichever has a picture there
                    wa, wb = 1 - mix, mix
                q = 1.0 / (wa + wb)
                wa *= q; wb *= q
                buf[:] = 0
                ma = mb = cover = gu = gv = 0.0
                plate = _plate(k, ax, wx, wy, wz, P[0], P[1], P[2], dz) if kh_ == k else 0
                if plate == 2 and (abs(lidA[0] - c) > 1e-6 or abs(lidB[0] - c) > 1e-6):
                    plate = 0           # a lid on the move turns its mirror image too: the keys are close enough there
                if plate:
                    gx, gy, ex, ey, ez = wx, wy, dx, dy, dz
                    if plate == 2:
                        gx, gy, ey, ez = P[0], P[1], c * dy + s * dz, -s * dy + c * dz
                    if wa > 0.002:
                        ma = _mirror(plate, gx, gy, ex, ey, ez, camA, lensA, c, s, kw, kh, hit)
                        gu, gv = hit[0], hit[1]
                    if wb > 0.002:
                        mb = _mirror(plate, gx, gy, ex, ey, ez, camB, lensB, c, s, kw, kh, hit)
                    # If only one key still had this piece of the image, it speaks for both.
                    cover = max(ma, mb)
                    if cover > 0:
                        q = cover / (wa * ma + wb * mb)
                        if ma > 0 and _cubic(baseA, gu, gv, tmp):
                            for i in range(3): buf[i] += q * wa * ma * tmp[i]
                        if mb > 0 and _cubic(baseB, hit[0], hit[1], tmp):
                            for i in range(3): buf[i] += q * wb * mb * tmp[i]
                if wa > 0.002 and cover < 0.999 and _cubic(baseA, au, av, tmp):
                    for i in range(3): buf[i] += wa * (1 - cover) * tmp[i]
                if wb > 0.002 and cover < 0.999 and _cubic(baseB, bu, bv, tmp):
                    for i in range(3): buf[i] += wb * (1 - cover) * tmp[i]
                if spillA.shape[0] > 1:
                    # How far this point is from the lit stretch of each edge: spill follows the finger.
                    m = 0.0
                    for e in range(4):
                        if lit[e, 1] <= lit[e, 0]:
                            continue
                        along = wy if e < 2 else wx
                        over = max(lit[e, 0] - along, along - lit[e, 1], 0.0)
                        g = math.exp(-(over * over) / 1.1)
                        if g > m: m = g
                    if m > 0.003:
                        if wa > 0.002 and _bil(spillA, au, av, tmp):
                            for i in range(3): buf[i] += m * wa * tmp[i]
                        if wb > 0.002 and _bil(spillB, bu, bv, tmp):
                            for i in range(3): buf[i] += m * wb * tmp[i]
                if keysA.shape[0] > 1:
                    g = wave[0] + wave[1] * math.exp(-((wx - wave[2]) ** 2) / 14.0)
                    if g > 0.002:
                        if wa > 0.002 and _bil(keysA, au, av, tmp):
                            for i in range(3): buf[i] += g * wa * tmp[i]
                        if wb > 0.002 and _bil(keysB, bu, bv, tmp):
                            for i in range(3): buf[i] += g * wb * tmp[i]
                for i in range(3):
                    beauty[y, x, i] += buf[i]
            else:
                g = flat[k]
                if k == 1:
                    if ax != 2:
                        g *= 0.4
                    elif PADX0 < wx < PADX1 and PADY0 < wy < PADY1:
                        g *= 0.45
                    elif abs(wx) < -WX0 and WY1 - S.WELL_H < wy < WY1:
                        fx, fy = (wx - WX0) / 1.863, (WY1 - wy) / 1.78
                        g *= 0.35 if (fx - int(fx)) > 0.12 and (fy - int(fy)) > 0.12 else 0.12
                beauty[y, x, 0] += g; beauty[y, x, 1] += g; beauty[y, x, 2] += g

            if k == 1 and ax == 2 and dz < 0:
                if PADX0 - pad_m < wx < PADX1 + pad_m and PADY0 - pad_m < wy < PADY1 + pad_m:
                    u, v = (wx - PADX0 + pad_m) * pad_ppc - 0.5, (PADY1 + pad_m - wy) * pad_ppc - 0.5
                    ix, iy = int(u), int(v)
                    if 0 <= ix < pw - 1 and 0 <= iy < ph - 1 and u >= 0 and v >= 0:
                        fx, fy = u - ix, v - iy
                        g = ((1 - fy) * ((1 - fx) * lut[pad_tex[iy, ix]] + fx * lut[pad_tex[iy, ix + 1]])
                             + fy * ((1 - fx) * lut[pad_tex[iy + 1, ix]] + fx * lut[pad_tex[iy + 1, ix + 1]]))
                        over_pad[y, x] += g
                elif leg_level > 0 and wy > PADY1:
                    u, v = (wx - WX0) * leg_ppc - 0.5, (WY1 - wy) * leg_ppc - 0.5
                    if 0 <= u < lw - 1 and 0 <= v < lh - 1:
                        ix, iy = int(u), int(v)
                        fx, fy = u - ix, v - iy
                        g = ((1 - fy) * ((1 - fx) * legends[iy, ix] + fx * legends[iy, ix + 1])
                             + fy * ((1 - fx) * legends[iy + 1, ix] + fx * legends[iy + 1, ix + 1])) / 255.0
                        over_pad[y, x] += leg_level * g * (wave[0] + wave[1] * math.exp(-((wx - wave[2]) ** 2) / 14.0))
            elif k == 2 and ax == 2 and P[2] < 0.02:
                u, v = (P[0] - DX0) / S.DISP_W * sw - 0.5, (P[1] - DY0) / S.DISP_H * sh - 0.5
                if 0 <= u < sw - 1 and 0 <= v < sh - 1:
                    ix, iy = int(u), int(v)
                    fx, fy = u - ix, v - iy
                    for i in range(3):
                        over_scr[y, x, i] += ((1 - fy) * ((1 - fx) * lut[scr[iy, ix, i]] + fx * lut[scr[iy, ix + 1, i]])
                                              + fy * ((1 - fx) * lut[scr[iy + 1, ix, i]] + fx * lut[scr[iy + 1, ix + 1, i]]))


def srgb_lut(gain=1.0):
    v = np.arange(256) / 255.0
    return (gain * np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)).astype(np.float32)


def lid_cs(angle_deg):
    a = -math.radians(angle_deg)
    return np.array([math.cos(a), math.sin(a)], np.float64)
