"""Mixes and masters the film's sound: sound.py out.wav [--stems DIR]

The song comes from score.py, everything else from effects.py. The song makes room for every tick and click.
"""
from __future__ import annotations

import os
import sys

import numpy as np
import soundfile as sf
from numba import njit
from scipy import signal

import effects
import score
from score import N, SR, TAU, butter

MUSIC, HAPTIC, FOLEY, SCENE = .60, .46, .62, .62


@njit(cache=True)
def limiter(x, ceiling, look, rel):
    n = x.shape[1]
    need = np.ones(n)
    for i in range(n):
        p = max(abs(x[0, i]), abs(x[1, i]))
        if p > ceiling:
            need[i] = ceiling / p
    g = np.ones(n)
    # look ahead: the gain is already down when the peak arrives
    cur = 1.0
    for i in range(n - 1, -1, -1):
        cur = min(need[i], cur + (1 - cur) / look)
        g[i] = cur
    cur = 1.0
    for i in range(n):
        cur = min(g[i], cur + (1 - cur) * rel)
        g[i] = cur
    return x * g


def glue(x, thresh=-17.0, ratio=1.8, att=.02, rel=.18):
    """Gentle bus compression."""
    e = np.sqrt(signal.sosfilt(signal.butter(1, 1 / (TAU * .03), "low", fs=SR, output="sos"), (x ** 2).mean(0)).clip(1e-12))
    db = 20 * np.log10(e)
    over = np.maximum(db - thresh, 0) * (1 - 1 / ratio)
    a, r = np.exp(-1 / (att * SR)), np.exp(-1 / (rel * SR))
    return x * 10 ** (-_follow(over, a, r) / 20)


@njit(cache=True)
def _follow(x, a, r):
    y = np.empty_like(x)
    c = 0.0
    for i in range(x.size):
        k = a if x[i] > c else r
        c = k * c + (1 - k) * x[i]
        y[i] = c
    return y


def master(x, lufs=-13.5, peak=-1.2):
    import pyloudnorm as pyln
    x = butter(x, 27, "high", 2)
    low = butter(x, 130, "low", 2)
    x = x - low + np.stack([low.mean(0)] * 2)              # bass in the middle
    mud = butter(x, (190, 420), "band", 1)
    x = x - .20 * mud + .30 * butter(x, (2200, 6500), "band", 1) + .55 * butter(x, 7500, "high", 1)
    x = glue(x)
    meter = pyln.Meter(SR)
    src, gain = x, lufs - meter.integrated_loudness(x.T)
    for _ in range(4):                                     # find the drive that lands on target, always from the clean mix
        up = signal.resample_poly(src * 10 ** (gain / 20), 2, 1, axis=1)
        up = limiter(up, 10 ** (peak / 20), .0025 * SR * 2, 1 / (.09 * SR * 2))
        x = signal.resample_poly(up, 1, 2, axis=1)[:, :N]
        gain += lufs - meter.integrated_loudness(x.T)
    fade = np.ones(N)
    k = int(1.3 * SR)
    fade[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 1.5
    fade[:int(.02 * SR)] = np.linspace(0, 1, int(.02 * SR))
    x = np.clip(x * fade, -.985, .985)
    return x, meter.integrated_loudness(x.T)


def main():
    music, kicks, stems = score.mix_music()
    fx, room = effects.effects()
    music = music * effects.make_room(room)
    parts = {"music": music * MUSIC, "haptic": fx["haptic"] * HAPTIC, "foley": fx["foley"] * FOLEY, "scene": fx["scene"] * SCENE}
    if "--stems" in sys.argv:
        d = sys.argv[sys.argv.index("--stems") + 1]
        os.makedirs(d, exist_ok=True)
        for k, v in {**{f"song-{k}": v for k, v in stems.items()}, **parts}.items():
            sf.write(f"{d}/{k}.wav", v.T.astype(np.float32), SR)
    x, l = master(sum(parts.values()))
    sf.write(sys.argv[1], x.T, SR, subtype="PCM_24")
    print(f"{x.shape[1] / SR:.2f} s, {l:.1f} LUFS, peak {20 * np.log10(np.abs(x).max()):.2f} dB")


if __name__ == "__main__":
    main()
