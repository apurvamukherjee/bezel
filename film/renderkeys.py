"""Renders the key pictures: renderkeys.py OUT [--count] [--only shot,shot] [--budget seconds]

Each key is one Cycles render with a picture per light group, denoised, saved
as a small EXR. Finished keys are skipped, so it can be stopped and resumed.
"""
from __future__ import annotations

import math
import os
import sys
import time

import numpy as np

import camera
import core
import laptop_spec as S
import shots
import timeline as T

OVERSCAN = 1.05
SIZE = (1280, 720)


# ---------------------------------------------------------------- which moments to render
def _points(t):
    lid = T.lid_angle(t)
    deck = [(x, y, 0.0) for x in (-15, -6.5, 0, 6.5, 15) for y in (-11, -6.4, -2.4, 4, 10)]
    return np.array(deck + list(S.display_corners(lid)))


def _project(cam, p):
    v = p - cam[:3]
    f = v @ cam[9:12]
    ok = f > 0.8
    g = np.where(ok, f, 1)
    uv = np.stack([cam[12] * 1920 * (v @ cam[3:6]) / g, cam[12] * 1920 * (v @ cam[6:9]) / g], 1)
    seen = ok & (np.abs(uv[:, 0]) < 1100) & (np.abs(uv[:, 1]) < 640)
    return uv, seen, np.where(ok, f, 1e3)


def moved(sh, a, b):
    """How different two moments of a shot look: movement in 1080p pixels, or an equal share of blur change."""
    (ca, fa, aa), (cb, fb, ab) = camera.solve(sh.at(a)), camera.solve(sh.at(b))
    pa, sa, da = _project(ca, _points(a))
    pb, sb, db = _project(cb, _points(b))
    both = sa & sb
    if not both.any():
        return 1e9
    shift = np.linalg.norm(pa - pb, axis=1)[both].max()
    blur = max(abs(camera.coc_px(ca, fa, aa, x, 1920) - camera.coc_px(cb, fb, ab, y, 1920)) for x, y in zip(da[both], db[both]))
    return max(shift, blur * 5)


def key_times(sh, slow=70.0, fast=170.0, longest=0.6):
    """Keys as far apart as the picture allows: closer in slow moves, looser inside a whip, where the shutter smears."""
    out, t, step = [sh.a], sh.a, 1 / T.FPS / 2
    end = sh.b - 1e-4
    while t < end:
        u = t + step
        while u < end and u - t < longest:
            pace = moved(sh, max(u - 0.02, sh.a), min(u + 0.02, end)) / 0.04   # px a second
            limit = slow + (fast - slow) * T.smooth(T.span(pace, 900, 3500))
            if moved(sh, t, u + step) > limit:
                break
            u += step
        t = min(u, end)
        out.append(t)
    if len(out) > 2 and out[-1] - out[-2] < step * 1.1:
        out.pop(-2)
    return out


def between(a, b):
    """How many steps to cut a pair of keys into while the lid turns: what it uncovers can't be found in an older picture."""
    la, lb = T.lid_angle(a), T.lid_angle(b)
    turn = abs(lb - la) / (1.0 if min(la, lb) < 12 else 2.5)
    return max(1, min(math.ceil(turn), round((b - a) * T.FPS)))


def plan():
    """[(shot index, key index, time)], where 3.5 is the picture halfway from key 3 to key 4"""
    out = []
    for i, sh in enumerate(shots.SHOTS):
        if sh.name == "mark":
            continue
        ts = key_times(sh)
        for j, t in enumerate(ts):
            n = between(t, ts[j + 1]) if j + 1 < len(ts) else 1
            out += [(i, j + k / n if k else j, t + (ts[j + 1] - t) * k / n if k else t) for k in range(n)]
    return out


def groups_for(name):
    g = ["top", "rim"]
    if name in ("edge macro", "over the lid", "lid opens"):
        g.append("front")
    if name not in ("edge macro", "over the lid"):
        g.append("screen")
    if name in ("keyboard light", "tracks", "corner", "mute", "slam", "orbit", "rise"):
        g.append("keys")
    if name in LAMPS:
        g.append("edge")
    return g


LAMPS = {"right edge": "R", "left edge": "L", "top edge": "LT", "bottom edge": "LTB", "has edges": "RLTB", "volume": "R", "brightness": "L",
         "keyboard light": "T", "tracks": "B", "slam": "RLTB", "orbit": "RLTB", "rise": "RLTB"}


def path_for(out, i, j):
    part = f"+{round(j % 1 * 100):02d}" if j % 1 else ""
    return os.path.join(out, f"{i:02d}_{shots.SHOTS[i].name.replace(' ', '-')}_{int(j):03d}{part}.exr")


# ---------------------------------------------------------------- reading keys back
class Key:
    """One rendered key: its camera and a picture per light."""

    def __init__(self, path, i, t):
        import OpenEXR
        self.t = t
        cam, focus, ap = camera.solve(shots.SHOTS[i].at(t))
        cam[12] /= OVERSCAN
        self.lens = np.array([focus, ap])
        self.cam, self.lid = cam, core.lid_cs(T.lid_angle(t))
        with OpenEXR.File(path) as f:
            ch = f.channels()
            self.g = {k: v.pixels.astype(np.float32) for k, v in ch.items()}


class Lit:
    __slots__ = ("look", "cam", "lens", "lid", "base", "spill", "keys")


class Keys:
    """Hands the compositor the two keys around a moment, lit for that moment."""

    def __init__(self, folder, scale=1):
        self.folder, self.cache, self.lit, self.scale = folder, {}, {}, scale
        self.times, self.files = {}, {}
        for i, j, t in plan():               # keys not rendered yet are left out, so a rough cut works early
            p = path_for(folder, i, j)
            if os.path.exists(p):
                self.times.setdefault(i, []).append(t)
                self.files.setdefault(i, []).append(p)

    def key(self, i, j):
        if (i, j) not in self.cache:
            while len(self.cache) > 5:
                self.cache.pop(next(iter(self.cache)))
            self.cache[i, j] = Key(self.files[i][j], i, self.times[i][j])
        return self.cache[i, j]

    def light(self, i, j, look):
        tag = (i, j)
        if tag not in self.lit or self.lit[tag].look is not look:      # the board is made afresh for every frame
            while len(self.lit) > 3:
                self.lit.pop(next(iter(self.lit)))
            self.lit.pop(tag, None)
            k, g = self.key(i, j), look["groups"]
            r = Lit()
            r.look = look
            r.cam, r.lens, r.lid = k.cam, k.lens, k.lid
            r.base = sum(k.g[n] * np.asarray(g[n], np.float32) for n in ("top", "rim", "front", "screen") if n in k.g)
            none = np.zeros((1, 1, 3), np.float32)
            r.spill = k.g["edge"] * np.asarray(g["edge"], np.float32) if "edge" in k.g else none
            r.keys = k.g["keys"] * np.asarray(g["keys"], np.float32) if "keys" in k.g and max(g["keys"]) > 0 else none
            self.lit[tag] = r
        return self.lit[tag]

    def around(self, t, look):
        i, sh = shots.shot_at(t)
        if sh.name == "mark":            # the last picture of the rise, held while its lights go down
            i -= 1
            j = len(self.times[i]) - 1
            a = self.light(i, j, look)
            return a, a, 0.0
        ts = self.times[i]
        j = int(np.clip(np.searchsorted(ts, t, "right") - 1, 0, len(ts) - 2))
        return self.light(i, j, look), self.light(i, j + 1, look), float(np.clip((t - ts[j]) / (ts[j + 1] - ts[j]), 0, 1))


# ---------------------------------------------------------------- rendering
def main():
    out = sys.argv[1]
    opt = lambda k, d=None: sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d
    todo = plan()
    if "--count" in sys.argv:
        n = {}
        for i, _, _ in todo:
            n[i] = n.get(i, 0) + 1
        for i, c in n.items():
            print(f"{i:2d} {shots.SHOTS[i].name:15s} {shots.SHOTS[i].b - shots.SHOTS[i].a:5.2f} s {c:4d} keys")
        print(len(todo), "keys")
        return
    os.makedirs(out, exist_ok=True)
    size = (int(opt("--width", SIZE[0])), int(opt("--width", SIZE[0])) * 9 // 16)
    only = opt("--only")
    every = int(opt("--every", 1))      # coarse pass first: every nth key, then the rest
    if only:
        todo = [k for k in todo if shots.SHOTS[k[0]].name in only.split(",")]
    if "--mid" in sys.argv:             # one from the middle of each shot, to judge the look
        last = {i: int(j) for i, j, _ in todo}
        todo = [k for k in todo if k[1] == round(last[k[0]] * 0.55)]
    todo = [k for k in todo if int(k[1]) % every == 0 and not os.path.exists(path_for(out, k[0], k[1]))]
    budget, t0 = float(opt("--budget", 1e9)), time.time()

    import bpy
    import OpenEXR
    import oidn
    here = os.path.dirname(os.path.abspath(__file__))
    bpy.ops.wm.open_mainfile(filepath=os.path.join(here, "laptop.blend"))
    sc, vl = bpy.context.scene, bpy.context.view_layer
    data = bpy.data.cameras.new("film")
    cam = bpy.data.objects.new("film", data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    data.sensor_width, data.clip_start, data.clip_end = camera.SENSOR * OVERSCAN, 0.05, 3000
    data.dof.use_dof = True
    data.dof.aperture_blades = 0
    cy, r = sc.cycles, sc.render
    cy.device, cy.samples = "CPU", int(opt("--spp", 16))
    cy.use_adaptive_sampling, cy.adaptive_threshold, cy.adaptive_min_samples = True, 0.04, 8
    cy.use_denoising = False
    cy.max_bounces, cy.diffuse_bounces, cy.glossy_bounces, cy.transmission_bounces, cy.transparent_max_bounces = 3, 1, 2, 0, 4
    cy.sample_clamp_indirect, cy.sample_clamp_direct = 3.0, 30.0
    cy.caustics_reflective = cy.caustics_refractive = False
    cy.blur_glossy = 0.5
    r.use_persistent_data = True
    r.resolution_x, r.resolution_y = size
    r.image_settings.media_type = "MULTI_LAYER_IMAGE" if hasattr(r.image_settings, "media_type") else None
    r.image_settings.file_format = "OPEN_EXR_MULTILAYER"
    r.image_settings.color_depth, r.image_settings.exr_codec = "32", "NONE"
    vl.cycles.denoising_store_passes = True
    lid = bpy.data.objects["lid"]
    clean = oidn.Denoiser()
    from mathutils import Matrix
    tmp = f"/dev/shm/key_{os.getpid()}.exr"
    by = {n: [o for o in bpy.data.objects if getattr(o, "lightgroup", "") == n] for n in ("top", "rim", "front", "screen", "keys")}
    done = 0
    for i, j, t in todo:
        if time.time() - t0 > budget:
            break
        t1 = time.time()
        sh = shots.SHOTS[i]
        want = groups_for(sh.name)
        for n, obs in by.items():
            for o in obs:
                o.hide_render = n not in want
        for e in "RLTB":
            bpy.data.objects["e" + e].hide_render = e not in LAMPS.get(sh.name, "")
        c, focus, ap = camera.solve(sh.at(t))
        m = Matrix.Identity(4)
        for k in range(3):
            m[k][0], m[k][1], m[k][2], m[k][3] = c[3 + k], c[6 + k], -c[9 + k], c[k]
        cam.matrix_world = m
        data.lens = c[12] * camera.SENSOR
        data.dof.focus_distance = focus
        data.dof.aperture_fstop = data.lens * 1e-3 / (2 * ap)
        lid.rotation_euler.x = -math.radians(T.lid_angle(t))
        r.filepath = tmp
        bpy.ops.render.render(write_still=True)
        t2 = time.time()
        with OpenEXR.File(tmp, separate_channels=True) as f:
            ch = {k: v.pixels for part in f.parts for k, v in part.channels.items()}

        def grab(name, axes="RGB"):
            hit = [[k for k in ch if k.endswith(f"{name}.{a}")] for a in axes]
            if not all(hit):
                raise KeyError(f"{name} not in {sorted(ch)}")
            return np.ascontiguousarray(np.stack([ch[h[0]] for h in hit], -1).astype(np.float32))

        t3 = time.time()
        pics = clean({n: grab(f"Combined_{n}") for n in want}, grab("Denoising Albedo"), grab("Denoising Normal", "XYZ"))
        head = {"compression": OpenEXR.DWAA_COMPRESSION, "type": OpenEXR.scanlineimage, "dwaCompressionLevel": 20.0}
        part = path_for(out, i, j) + ".part"
        OpenEXR.File(head, {n: np.ascontiguousarray(np.maximum(p, 0).astype(np.float16)) for n, p in pics.items()}).write(part)
        os.replace(part, path_for(out, i, j))
        done += 1
        print(f"{i:02d}/{j:06.2f} {sh.name} t={t:.2f} {time.time() - t1:.1f}s (render {t2 - t1:.1f}, clean {time.time() - t3:.1f})  {done}/{len(todo)}", flush=True)
    if os.path.exists(tmp):
        os.remove(tmp)


if __name__ == "__main__":
    main()
