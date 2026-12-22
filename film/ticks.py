"""Can every tick and click be heard over the music, on a laptop's and a phone's speakers? ticks.py STEMDIR"""
import sys

import numpy as np
import soundfile as sf
from scipy import signal

import endcard
import timeline as T

d = sys.argv[1]
load = lambda k: sf.read(f"{d}/{k}.wav")[0].mean(1)
hap, foley, rest = load("haptic"), load("foley"), load("music") + load("scene")
SR, n = 48000, 1024
events = [(k, t) for k, g in (("volume", T.VOL), ("brightness", T.BRI), ("keys", T.KEY)) for t in T.step_times(g)]
events += [("swipe", s) for s in T.SWIPES] + [(f"tap {c}", x) for c, a, b in T.TAPS for x in (a, b)] + [("edge " + e, t) for e, t in T.IGNITE.items()]
events += [("corners", T.CORNERS_ON), ("mark lock", endcard.STEM[0] + .62 * (endcard.STEM[1] - endcard.STEM[0]))]
f = np.fft.rfftfreq(n, 1 / SR)
edges = 250 * 2 ** (np.arange(0, 16) / 3)
w = np.hanning(n)


def third(x, t):
    i = int(t * SR) - 160
    p = np.abs(np.fft.rfft(x[i:i + n] * w)) ** 2
    return np.array([p[(f >= a) & (f < b)].sum() + 1e-12 for a, b in zip(edges, edges[1:])])


out = {}
for k, t in events:
    r = 10 * np.log10(third(hap, t) / third(rest, t))
    late = np.argmax(np.abs(hap[int((t - .004) * SR):int((t + .02) * SR)]) > .3 * np.abs(hap[int(t * SR):int((t + .02) * SR)]).max()) / SR * 1000 - 4
    out.setdefault(k, []).append((np.sort(r)[-3], np.sort(r[edges[:-1] >= 600])[-2], late))
fx = {"join volume": T.bar(8), "join bright": T.bar(10), "join keys": T.bar(12), "join tracks": T.bar(14), "join corner": T.bar(16), "join mute": T.bar(18),
      "swipe air": T.SWIPES[0] - .06, "windows": T.MISSION_ON + .14, "over lid": T.bar(1) + .1, "over glass": T.bar(3) + T.beat(2.6), "orbit": T.bar(20) + T.beat(2)}
scene, music = load("scene"), load("music")
print("air over the song at its peak, best third-octaves:", "  ".join(f"{k} {np.sort(10 * np.log10(sum(third(scene, t + q) for q in (-.03, 0, .03)) / sum(third(music, t + q) for q in (-.03, 0, .03))))[-3]:.0f}" for k, t in fx.items()))
wide = lambda x, t: 10 * np.log10((x[int((t - .06) * SR):int((t + .06) * SR)] ** 2).mean() + 1e-12)
print("air against the song, whole band:", "  ".join(f"{k} {wide(scene, t) - wide(music, t):.0f}" for k, t in fx.items()))
print("relays over the song:", "  ".join(f"{e} {np.sort(10 * np.log10(third(foley, t + .2) / third(rest, t + .2)))[-3]:.0f}" for e, t in T.IGNITE.items()))
print("over the music, dB in the best third-octaves (laptop / phone); heard from about +0, clear from +6. onset error in ms")
for k, v in out.items():
    v = np.array(v)
    print(f"{k:12s} laptop min {v[:, 0].min():5.1f} median {np.median(v[:, 0]):5.1f}   phone min {v[:, 1].min():5.1f} median {np.median(v[:, 1]):5.1f}   onset {v[:, 2].min():.1f}..{v[:, 2].max():.1f}   n={len(v)}")
