"""The sound of the machine: what the fingers, the trackpad, the lid and the camera do. All of it is made here.

Everything takes its time from timeline.py, and the camera's air is driven by how fast the camera is really moving,
so nothing can drift from the picture. Three buses: `haptic`, the ticks and clicks, which the music steps aside for;
`foley`, small dry sounds close to the microphone; `scene`, air, impacts and light.

Mute only mutes the Mac's music. In the pause the room is left: the click that did it, then nothing until the finger
comes back.
"""
from __future__ import annotations

import math

import numpy as np
from scipy import signal

import camera
import shots
import timeline as T
from score import B, N, Q, SR, TAU, Bus, butter, drive, filt, hz, pan, reverb, rng, sample, saw


# ---------------------------------------------------------------- struck things
def struck(modes, secs, contact=.0009, noise=0.0, band=(2500, 9000), noise_decay=.0012, seed="struck"):
    """Something small and solid, hit once: a handful of damped resonances set off by a contact of `contact` seconds."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    y = sum(a * np.sin(TAU * f * t) * np.exp(-t / d) for f, d, a in modes)
    p = np.sin(np.linspace(0, np.pi, max(3, int(contact * SR))))
    y = np.convolve(y, p / p.sum())[:n]
    y /= np.abs(y).max()
    if noise:
        y += noise * butter(rng(seed).normal(size=n), band, "band", 2) * np.exp(-t / noise_decay)
    y[-96:] *= np.linspace(1, 0, 96)
    return y / np.abs(y).max()


def step_tick(u, seed, edge=1.0):
    """One haptic step. The actuator throws the glass and catches it 5 ms later, which is what makes it feel crisp.
    `u` (0..1) is the level: a few percent higher and brighter towards the top, never a tune. `edge` is how much snap."""
    r = rng(f"tick{seed}")
    k = (1 + .10 * u) * (1 + r.uniform(-.012, .012))
    y = struck([(168 * k, .010, .85), (415 * k, .0065, .70), (1040 * k, .0036, .80), (2480 * k, .0019, (.55 + .2 * u) * edge), (5200 * k, .0008, .25 * edge)],
               .070, .0007, .16, seed=f"tick{seed}")
    late = int(.0052 * SR)
    y[late:] -= .42 * y[:-late]
    return y / np.abs(y).max()


def click(seed):
    """A firm click, down and back up: a deeper body, a short snap, and the glass returning 64 ms later."""
    down = struck([(118, .017, 1.0), (246, .011, .85), (640, .0062, .75), (1480, .0032, .75), (3350, .0015, .45)], .16, .0008, .30, seed=f"dn{seed}")
    up = struck([(196, .009, .8), (560, .005, .8), (1900, .0024, .8), (4300, .001, .45)], .06, .0006, .22, seed=f"up{seed}")
    i = int(.064 * SR)
    down[i:i + up.size] += .40 * up
    return down / np.abs(down).max()


def touch(seed):
    """A fingertip put down on glass: skin, almost no pitch."""
    n = int(.07 * SR)
    t = np.arange(n) / SR
    y = butter(rng(f"touch{seed}").normal(size=n), (220, 2100), "band", 2) * np.minimum(t / .0015, 1) * np.exp(-t / .0085)
    return y / np.abs(y).max() + .5 * np.sin(TAU * 104 * t) * np.exp(-t / .012)


# ---------------------------------------------------------------- things that move
def along(fn, rate=480):
    """A function of film time as a control curve, one value per sample."""
    t = np.arange(0, T.DURATION, 1 / rate)
    return np.interp(np.arange(N) / SR, t, [fn(x) for x in t])


def soften(x, secs):
    return signal.sosfiltfilt(signal.butter(2, 1 / secs, "low", fs=SR, output="sos"), x).clip(0)


def skin(position, g, lo, hi, seed):
    """A finger sliding on glass: hiss that follows its speed, with the fine flutter of skin catching and letting go."""
    v = np.abs(np.gradient(along(position, 960))) * SR
    v = soften(v, .03)
    v = v / max(v.max(), 1e-9)
    r = rng(seed)
    x = butter(r.normal(size=N), (lo, hi), "band", 2)
    flutter = butter(r.normal(size=N), (18, 95), "band", 1)
    flutter = 1 + .55 * np.clip(flutter / flutter.std(), -1.6, 1.6)
    return g * x / x.std() * v ** .8 * flutter


def camera_speed():
    """How fast the camera travels, in cm a second, and which way across the picture (-1 left, 1 right)."""
    rate = 120
    t = np.arange(0, T.bar(22), 1 / rate)
    v, side = np.zeros(t.size), np.zeros(t.size)
    for i, x in enumerate(t[:-1]):
        k, sh = shots.shot_at(x)
        a, b = min(x, sh.b - 2e-3), min(x + 1 / rate, sh.b - 1e-3)
        if b - a < 1e-3:
            continue
        ca, cb = camera.solve(sh.at(a))[0], camera.solve(sh.at(b))[0]
        d = (cb[:3] - ca[:3]) / (b - a)
        v[i], side[i] = np.linalg.norm(d), d @ ca[3:6]
    s = np.arange(N) / SR
    v = np.interp(s, t, v, right=0)
    return soften(v, .10), np.clip(np.interp(s, t, side, right=0) / 60, -1, 1)


# ---------------------------------------------------------------- the film
def effects():
    """{bus: stereo}, and the moments the music makes room for: [(time, dB down, seconds)]"""
    haptic, foley, scene, room = Bus(), Bus(), Bus(), []

    # ---- fingers: land, slide, tick, lift
    # The keyboard's light plays over the fullest part of the song, so its ticks are firmer and get more room.
    for n, (g, p, top, k, edge) in enumerate(((T.VOL, .28, False, .90, 1.0), (T.BRI, -.28, True, 1.0, 1.1), (T.KEY, 0.0, True, 1.9, 2.2))):
        foley.add(g["land"] + .04, touch(f"land{n}"), .30, p)
        steps = T.step_times(g)
        for i, s in enumerate(steps):
            u = i / (len(steps) - 1)
            side = p if g is not T.KEY else T.lerp(-.45, .45, T.slide_pos(g, s))
            last = top and i == len(steps) - 1
            haptic.add(s, step_tick(u, f"{n}{i}", edge), k * (.80 + .15 * u), side)
            if last:                                # the end of the scale: the same step, landing against something
                haptic.add(s, click(f"end{n}"), .65 * k, side)
            room.append((s, 7.0 if last or g is T.KEY else 3.5, .055 if last else .040))
        foley.add(g["lift"] + .02, touch(f"lift{n}"), .10, p)
        foley.x[:, :N] += pan(skin(lambda t, g=g: T.slide_pos(g, t) * 8, .013, 1700, 7200, f"skin{n}"), p)

    for n, (corner, a, b) in enumerate(T.TAPS):
        p = .30 if corner == "TR" else -.30
        if n % 2 == 0 or corner == "TR":
            foley.add(a - .22, touch(f"tap{n}"), .24, p)
        k = 1.0 if corner == "TR" and n == 3 else 1.6           # the one that ends the pause has silence round it
        haptic.add(a, click(f"{n}a"), .90 * k, p)
        haptic.add(b, click(f"{n}b"), 1.0 * k, p)
        room += [(a, 9.0, .080), (b, 9.0, .090)]

    # ---- the swipe: skin, air, and the next sleeve landing
    for n, s in enumerate(T.SWIPES):
        x = skin(lambda t, s=s: T.smooth(T.span(t, s - T.SWIPE_LEN, s + .05)) * 6, .055, 1500, 8200, f"swipe{n}")
        w = np.interp(np.arange(N) / SR, [s - T.SWIPE_LEN, s + .05], [-.7, .7])
        k = (w + 1) * np.pi / 4
        foley.x[:, :N] += x * np.stack([np.cos(k), np.sin(k)]) * np.sqrt(2)
        haptic.add(s, click(f"skip{n}"), 1.35, .3)
        haptic.add(s, step_tick(1.0, f"skip{n}", 2.4), 1.1, .3)
        foley.add(s + .01, struck([(142, .022, 1.0), (330, .011, .6), (860, .0045, .4)], .14, .0016, .10, (600, 3000), .004, "sleeve"), .60, .1)
        room.append((s, 9.0, .05))

    # ---- the lid: the seal lets go, the hinge turns, it settles
    a, b = T.LID_OPEN
    seal = struck([(94, .030, 1.0), (238, .014, .7), (610, .006, .5), (1350, .003, .4)], .22, .0022, .22, (900, 5000), .012, "seal")
    haptic.add(a + .30, seal, .62)
    turn = along(T.lid_angle)
    turn = soften(np.abs(np.gradient(turn)), .05)
    turn /= turn.max()
    r = rng("hinge")
    hinge = butter(r.normal(size=N), (70, 340), "band", 2)
    air = butter(r.normal(size=(2, N)), (500, 2600), "band", 2)
    foley.x[:, :N] += hinge / hinge.std() * turn ** 1.2 * .050
    foley.x[:, :N] += air / air.std() * turn ** 2 * .022
    haptic.add(b - .30, struck([(78, .045, 1.0), (186, .020, .6), (470, .008, .30)], .30, .003, .05, (300, 1500), .01, "settle"), .30)

    # ---- the display wakes: not a chime, just light arriving, on the song's own root and fifth
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    glow = sum(g * np.sin(TAU * hz(m) * t + i) * np.minimum(t / rise_, 1) ** 2 * np.exp(-t / d)
               for i, (m, g, rise_, d) in enumerate(((80, 1.0, .16, .55), (87, .7, .24, .60), (92, .45, .34, .50), (99, .22, .42, .40))))
    breath = butter(rng("wake").normal(size=n), (3000, 9000), "band", 1) * np.minimum(t / .22, 1) ** 2 * np.exp(-t / .22)
    scene.add(T.SCREEN_WAKE - .04, .036 * glow + .020 * breath, 1.0)

    # ---- the drop: every segment that lights is a relay closing, sixteen of them in a third of a second
    for e, t0 in T.IGNITE.items():
        for i in range(16):
            s = t0 - .02 + .36 * (i + 1) / 19
            u = i / 15
            p = {"R": .6, "L": -.6, "T": T.lerp(-.7, .7, u), "B": T.lerp(.7, -.7, u)}[e]
            foley.add(s, struck([(900 + 260 * u, .0030, .7), (2300 + 500 * u, .0016, 1.0), (4700 + 900 * u, .0009, .6)], .03, .0004, .12, seed=f"{e}{i}"), .42 + .34 * u, p)
        haptic.add(t0, .8 * click(f"edge{e}")[:int(.07 * SR)] + step_tick(1.0, f"edge{e}", 2.4), 1.3, {"R": .4, "L": -.4}.get(e, 0))
        room.append((t0, 6.0, .03))
    haptic.add(T.CORNERS_ON, click("corners"), 1.6)
    room.append((T.CORNERS_ON, 5.0, .03))

    # ---- the keyboard lights: a high, soft sheen that rises with the level and follows the finger across
    lv = along(lambda x: T.slide_level(T.KEY, x) if T.START["keys"] <= x < T.END["keys"] else 0.0)
    step = soften(np.gradient(lv).clip(0), .05)
    step /= max(step.max(), 1e-9)
    sheen = butter(rng("sheen").normal(size=N), (4200, 11000), "band", 2)
    k = (np.interp(np.arange(N) / SR, [T.KEY["go"], T.KEY["stop"]], [-.6, .6]) + 1) * np.pi / 4
    scene.x[:, :N] += sheen / sheen.std() * .030 * step * np.stack([np.cos(k), np.sin(k)]) * np.sqrt(2)

    # ---- air. The hand-placed ones mark a cut or a throw; under them, real camera speed moves a low bed
    def whoosh(at, before, after, g, lo=260, hi=3400, p=(-.6, .6), seed="w"):
        """Something passing the lens: a body you feel, air that brightens as it nears and falls in pitch as it leaves, and silk on top."""
        n = int((before + after) * SR)
        u = np.linspace(-before, after, n)
        shape = np.exp(-(u / np.where(u < 0, before * .40, after * .36)) ** 2)
        r = rng(f"{seed}{at:.3f}")
        away = np.where(u < 0, 1.0, 1 - .45 * T.smooth(1.0) * np.clip(u / after, 0, 1))
        mid = filt(r.normal(size=(2, n)), lo * (hi / lo) ** shape * away, 1.3, "band")
        body = filt(r.normal(size=(2, n)), (70 + 150 * shape) * away, .9, "band") * 1.7
        silk = butter(r.normal(size=(2, n)), (5200, 13000), "band", 1) * .16 * shape ** 1.5
        k = (np.linspace(p[0], p[1], n) + 1) * np.pi / 4
        ends = np.minimum(1, np.linspace(0, 30, n)) * np.minimum(1, np.linspace(30, 0, n))
        room.append((at - .10, 2.5 * min(g / .5, 1), .16))
        scene.add(at - before, (mid * shape + body * shape ** 1.4 + silk) * np.stack([np.cos(k), np.sin(k)]) * ends, g)

    whoosh(B(1), .10, .90, .16, 160, 1500, (.8, -.6))
    whoosh(B(3) + Q(2.6), .70, .60, .24, 160, 1400, (0, 0))
    whoosh(B(8), .42, .32, .62, p=(-.5, .7))
    whoosh(B(10), .42, .32, .66, p=(.8, -.8))
    whoosh(B(12), .42, .30, .60, p=(-.2, .4))
    whoosh(B(14), .38, .30, .60, p=(.3, -.4))
    whoosh(B(16), .40, .30, .64, p=(.5, -.6))
    whoosh(B(18), .38, .30, .64, p=(-.7, .7))
    for s in T.SWIPES:
        whoosh(s - .06, .24, .28, .54, 500, 5000, (-.9, .9), "s")
    # Mission Control: three windows, so three short breaths a moment apart, then they come to rest
    for i, (p, g) in enumerate(((-.6, .56), (.6, .50), (.0, .46))):
        whoosh(T.MISSION_ON + .09 + .045 * i, .10, .34, g, 320 + 90 * i, 3000 + 500 * i, (p * .3, p), f"m{i}")
    foley.add(T.MISSION_ON + .46, struck([(128, .026, 1.0), (290, .012, .5), (760, .005, .25)], .16, .003, .06, (400, 2000), .006, "rest"), .26)
    whoosh(T.MISSION_OFF + .12, .12, .28, .40, 300, 2200, (.3, -.1))
    whoosh(B(20) + Q(2), .12, .55, .44, 200, 2200, (-.8, .5))
    whoosh(B(21) + Q(2.2), .80, .70, .36, 160, 1500, (.6, 0))

    v, side = camera_speed()
    here = np.arange(N) / SR
    v = np.where((here > T.MUTE_ON) & (here < T.MUTE_OFF), 0, v)           # the pause is a pause
    drive_ = np.clip(v / 90, 0, 1) ** 1.6
    r = rng("travel")
    bed = filt(r.normal(size=(2, N)), 110 + 520 * drive_, .8, "band")
    k = (side * .6 + 1) * np.pi / 4
    scene.x[:, :N] += bed * drive_ * .16 * np.stack([np.cos(k), np.sin(k)]) * np.sqrt(2)

    # ---- impacts
    def boom(at, g, tail=2.2):
        n = int(tail * SR)
        t = np.arange(n) / SR
        sub = np.sin(TAU * np.cumsum(34 + 62 * np.exp(-t / .09)) / SR) * np.exp(-t / (tail * .22)) * np.minimum(t / .002, 1)
        scene.add(at, drive(sub, 1.4), .62 * g)
        scene.add(at, butter(sample("perc_impact1", .8), 120, "high", 2), .24 * g)
        tail_ = sample("misc_cineboom", 1.0)[:, int(1.62 * SR):int(5.2 * SR)]
        fade = np.minimum(np.linspace(1.6, 0, tail_.shape[1]), 1) ** 2
        scene.add(at, butter(tail_, 240, "low", 2) * fade, .34 * g)

    boom(B(6), .9, 1.6)
    boom(B(7), 1.0)
    boom(B(20), 1.15)
    boom(B(22), .95, 3.0)

    # Rises into the drop and the last lift, cut dead just before the hit
    def rise(a, b, g, top=9000):
        n = int((b - a) * SR)
        u = np.linspace(0, 1, n)
        x = filt(rng(f"rise{a}").normal(size=(2, n)), 220 * (top / 220) ** u ** 1.3, 1.8, "band") * u ** 2.6
        x = x + filt(saw(hz(44) * 2 ** u, n) * u ** 3 * .10, 300 + 5000 * u ** 2, 1.0)
        x[:, -int(.004 * SR):] *= np.linspace(1, 0, int(.004 * SR))
        scene.add(a, x, g)

    rise(B(4) + Q(2), B(5) + Q(3), .34)
    rise(B(21) + Q(1), B(22) - .02, .16, 6000)

    # ---- the mark: four edges snap into one line, it draws in, and the stem locks with the film's last click
    import endcard
    for i, p in enumerate((-.6, .6, -.25, .25)):
        foley.add(endcard.CLOSE[0] + .035 * i, step_tick(.2 * i, f"join{i}"), .40, p)
    haptic.add(endcard.CLOSE[1], step_tick(1.0, "joined"), .70)
    m0, m1 = endcard.MORPH
    whoosh((m0 + m1) / 2 + .05, (m1 - m0) / 2 + .1, .34, .30, 220, 2600, (0, 0), "draw")
    lock = endcard.STEM[0] + .62 * (endcard.STEM[1] - endcard.STEM[0])      # it eases out: this is where it looks home
    haptic.add(lock, click("lock"), .95)
    room.append((lock, 5.0, .10))
    whoosh(endcard.WORD + .10, .16, .50, .13, 200, 1500, (0, 0), "word")

    out = {"haptic": haptic.out.copy(), "foley": foley.out.copy(), "scene": scene.out.copy()}
    close = reverb(out["haptic"] * .16 + out["foley"] * .20, .32, bright=9000, pre=.002, low=320)     # a small, live room, close by
    big = reverb(out["scene"] * .22 + out["haptic"] * .035, 1.8, low=220)
    # In the pause the big room is gone too: the last click falls into a dead quiet studio.
    keep = np.where((here > T.MUTE_ON + .02) & (here < T.MUTE_OFF), np.exp(-(here - T.MUTE_ON) / .10), 1.0)
    out["haptic"] += close
    out["scene"] = (out["scene"] + big) * keep
    # Room tone, so silence sounds like a room and not like a fault
    out["scene"] += butter(rng("room").normal(size=(2, N)), 420, "low", 2) * 10 ** (-66 / 20) * 3
    return out, room


def make_room(moments):
    """The music's gain: it dips for a few hundredths of a second under each tick, and is back before you'd notice."""
    g = np.zeros(N)
    for t, db, secs in moments:
        a, h, r = int(.004 * SR), int(secs * SR), int(.085 * SR)
        dip = np.concatenate([np.linspace(0, 1, a), np.ones(h), .5 + .5 * np.cos(np.linspace(0, np.pi, r))]) * db
        i = int(t * SR) - a
        n = min(dip.size, N - i)
        g[i:i + n] = np.maximum(g[i:i + n], dip[:n])
    # Under the keyboard slide the song also leans back as a whole: it is at its fullest there.
    here = np.arange(N) / SR
    lean = np.interp(here, [T.KEY["go"] - .4, T.KEY["go"], T.KEY["stop"], T.KEY["stop"] + .5], [0, 3.5, 3.0, 0])
    return 10 ** (-(g + lean) / 20)
