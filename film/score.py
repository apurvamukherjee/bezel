"""The film's song, written and synthesised here.

A flat major, 100 BPM, 25 bars. One four-note motif (A flat, E flat, F, C), a
note for each edge of the trackpad, runs from the first piano note to the last.
The music obeys the picture: the volume slide turns it up in the same sixteen
steps, the brightness slide opens its filter, a swipe skips it to another
arrangement, and mute really mutes it. sound.py mixes it with the effects.

Synths, voice and reverb are made from scratch. The drums are one-shots from
the CC0 set that Sonic Pi ships (Ubuntu package sonic-pi-samples), the piano
and strings come from the MIT-licensed MuseScore General soundfont.
"""
from __future__ import annotations

import os
import subprocess
import tempfile
import zlib

import numpy as np
import soundfile as sf
from numba import njit
from scipy import signal

import timeline as T

SR = 48000
N = int(round(T.DURATION * SR))
TAU = 2 * np.pi
SAMPLES = "/usr/share/sonic-pi/samples"
FONT = "/usr/share/sounds/sf3/MuseScore_General_Full.sf3"
B, Q, S16 = T.bar, T.beat, T.BEAT / 4


def rng(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# ---------------------------------------------------------------- signal tools
@njit(cache=True)
def svf(x, fc, q, mode, sr):
    """State-variable filter with a cutoff per sample. mode 0 low, 1 band, 2 high."""
    a = b = 0.0
    y = np.empty_like(x)
    k = 1.0 / q
    for i in range(x.size):
        g = np.tan(np.pi * min(max(fc[i], 15.0), sr * 0.45) / sr)
        h = 1.0 / (1.0 + g * (g + k))
        v3 = x[i] - b
        v1 = h * a + g * h * v3
        v2 = b + g * h * a + g * g * h * v3
        a = 2 * v1 - a
        b = 2 * v2 - b
        y[i] = v2 if mode == 0 else v1 if mode == 1 else x[i] - k * v1 - v2
    return y


def filt(x, fc, q=0.707, mode="low"):
    m = {"low": 0, "band": 1, "high": 2}[mode]
    fc = np.broadcast_to(np.asarray(fc, float), x.shape[-1:]).copy()
    if x.ndim == 1:
        return svf(x, fc, q, m, SR)
    return np.stack([svf(c, fc, q, m, SR) for c in x])


def butter(x, f, kind, order=4):
    return signal.sosfilt(signal.butter(order, f, kind, fs=SR, output="sos"), x, axis=-1)


@njit(cache=True)
def _saw(freq, phase, sr):
    out = np.empty_like(freq)
    p = phase
    for i in range(freq.size):
        d = freq[i] / sr
        v = 2 * p - 1
        if p < d:
            t = p / d
            v -= t + t - t * t - 1
        elif p > 1 - d:
            t = (p - 1) / d
            v -= t * t + t + t + 1
        out[i] = v
        p += d
        if p >= 1:
            p -= 1
    return out


def saw(f, n, phase=0.0):
    return _saw(np.broadcast_to(np.asarray(f, float), (n,)).copy(), phase, SR)


def env(n, a, d, s, r, hold):
    """Attack, decay, sustain level, release, in seconds; `hold` is when the note is let go."""
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-6)))
    off = t > hold
    lvl = np.interp(hold, t, e)
    e[off] = lvl * np.exp(-(t[off] - hold) / max(r, 1e-6))
    e[-64:] *= np.linspace(1, 0, 64)
    return e


def pan(x, p):
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)]) * np.sqrt(2)


class Bus:
    def __init__(self):
        self.x = np.zeros((2, N + SR * 4))

    def add(self, t, y, g=1.0, p=0.0):
        if y.ndim == 1:
            y = pan(y, p)
        i = int(round(t * SR))
        if i < 0:
            y, i = y[:, -i:], 0
        n = min(y.shape[1], self.x.shape[1] - i)
        if n > 0:
            self.x[:, i:i + n] += g * y[:, :n]

    @property
    def out(self):
        return self.x[:, :N]


_IR = {}


def reverb(x, secs=2.6, bright=6500, pre=0.018, low=180):
    """Convolution with a made-up room: noise that decays faster the higher it is, a few early taps, no resonance."""
    key = (secs, bright, pre)
    if key not in _IR:
        r = rng(f"room{key}")
        n = int(secs * 1.25 * SR)
        t = np.arange(n) / SR
        ir = np.zeros((2, n))
        for f0, f1, k in ((80, 400, 1.15), (400, 1600, 1.0), (1600, 5000, 0.70), (5000, 14000, 0.38)):
            band = signal.sosfilt(signal.butter(2, (f0, f1), "band", fs=SR, output="sos"), r.normal(size=(2, n)))
            ir += band * np.exp(-6.9 * t / (secs * k)) * (0.35 if f1 > bright else 1.0)
        ir *= np.minimum(t / 0.03, 1) ** 0.7
        for k in range(9):
            i = int((0.004 + 0.055 * r.random()) * SR)
            ir[k % 2, i] += r.choice([-1, 1]) * 3.0 * np.exp(-i / SR / 0.05)
        ir = np.concatenate([np.zeros((2, int(pre * SR))), ir], 1)
        _IR[key] = ir / np.sqrt((ir ** 2).sum(1, keepdims=True))
    wet = np.stack([signal.oaconvolve(x[c], _IR[key][c])[:x.shape[1]] for c in (0, 1)])
    return butter(wet, low, "high", 2)


def echo(x, time, fb=0.42, tone=3800, n=6):
    """Ping-pong delay, darker with each repeat."""
    out, y, d = np.zeros_like(x), x[::-1].copy(), int(time * SR)
    for k in range(1, n + 1):
        y = butter(y, tone, "low", 1)[::-1] * (1 if k == 1 else fb)
        if d * k < x.shape[1]:
            out[:, d * k:] += y[:, :-d * k]
    return out


def drive(x, g):
    return np.tanh(x * g) / np.tanh(g)


# ---------------------------------------------------------------- harmony: D flat, E flat, F minor, A flat
CHORDS = [  # bass, pad voicing, arpeggio notes
    (37, (53, 56, 60, 63), (65, 68, 72, 75)),
    (39, (55, 58, 63, 65), (67, 70, 75, 77)),
    (41, (56, 60, 63, 67), (68, 72, 75, 79)),
    (44, (56, 60, 63, 70), (68, 72, 75, 82)),
]
ORDER = {0: 0, 1: 0, 2: 1, 3: 2, 4: 0, 5: 1, 6: 0, 7: 0, 8: 0, 9: 1, 10: 2, 11: 3, 12: 0, 13: 1, 14: 2, 15: 3, 16: 0, 17: 1, 18: 2,
         19: 2, 20: 0, 21: 1, 22: 3, 23: 3, 24: 3}
MOTIF = (68, 75, 77, 84)                      # one note per edge


def chord(b):
    return CHORDS[ORDER[int(b)]]


# ---------------------------------------------------------------- instruments
def pad_chord(notes, dur, seed, voices=7, spread=0.11, rel=0.9):
    r = rng(f"pad{seed}")
    n = int((dur + rel * 4) * SR)
    out = np.zeros((2, n))
    for m in notes:
        for v in range(voices):
            det = (v - (voices - 1) / 2) / ((voices - 1) / 2) * spread
            drift = 0.02 * np.sin(TAU * (0.13 + 0.09 * r.random()) * np.arange(n) / SR + r.random() * 6)
            out += pan(saw(hz(m + det + drift), n, r.random()), 0.85 * np.sin(v * 2.4 + m))
    return out / (len(notes) * voices) ** 0.6 * env(n, 0.35, 1.5, 0.85, rel, dur)


def pluck(m, dur=0.22, bright=1.0, seed=0, body=0.5):
    n = int((dur + 0.5) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    x = 0.55 * saw(f * 1.003, n, 0.1) + 0.45 * saw(f * 0.997, n, 0.6) + body * np.sin(TAU * f * t)
    x = filt(x, 220 + f * 1.2 + 5200 * bright * np.exp(-t / 0.055), 1.1)
    return x * env(n, 0.002, 0.16, 0.0, 0.08, dur)


def glass(m, dur=1.6, bright=1.0):
    """A struck-glass FM tone."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(m)
    mod = 1.6 * bright * np.exp(-t / 0.14) * np.sin(TAU * f * 3.004 * t)
    x = np.sin(TAU * f * t + mod) + 0.22 * np.sin(TAU * f * 2.001 * t) * np.exp(-t / 0.5)
    return x * np.exp(-t / (dur * 0.24)) * np.minimum(t / 0.002, 1) * np.linspace(1, 0, n) ** 0.3


def bass(m, dur, bite=1.0):
    n = int((dur + 0.08) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    e = env(n, 0.004, 0.5, 0.75, 0.018, dur)
    sub = np.sin(TAU * f * t)
    mid = saw(f, n) + saw(f * 1.006, n, 0.4)
    mid = drive(filt(mid, 180 + 900 * bite * np.exp(-t / 0.09), 1.3) * 0.7, 1.8)
    return (0.85 * sub + 0.42 * butter(mid, 95, "high", 2)) * e


def lead(m, dur, glide=None):
    n = int((dur + 0.35) * SR)
    t = np.arange(n) / SR
    base = hz(m) * 2 ** ((0.0 if glide is None else (glide - m) * np.exp(-t / 0.028)) / 12)
    f = base * (1 + 0.0035 * np.sin(TAU * 5.2 * t) * np.minimum(t / 0.35, 1))
    x = saw(f, n) + 0.8 * saw(f * 1.006, n, .3) + 0.8 * saw(f * 0.994, n, .7) + 0.35 * saw(f * 0.5, n, .2)
    x = filt(x, 900 + 4200 * np.exp(-t / 0.22) + 900, 0.9)
    return x * env(n, 0.006, 0.4, 0.55, 0.10, dur) * 0.4


_SAMPLE = {}


def sample(name, rate=1.0, cut=None):
    key = (name, rate)
    if key not in _SAMPLE:
        x, sr = sf.read(f"{SAMPLES}/{name}.flac", always_2d=True)
        x = np.repeat(x, 2, 1).T if x.shape[1] == 1 else x.T
        up = signal.resample_poly(x, 160, 147, axis=1) if sr == 44100 else x
        if rate != 1.0:
            idx = np.arange(0, up.shape[1] - 1, rate)
            up = np.stack([np.interp(idx, np.arange(up.shape[1]), c) for c in up])
        _SAMPLE[key] = up / np.abs(up).max()
    x = _SAMPLE[key].copy()
    if cut:
        n = min(int(cut * SR), x.shape[1])
        x = x[:, :n] * np.minimum(1, np.linspace(1, 0, n) * 6)
    return x


def kick(punch=1.0):
    """A synthesised kick under a sampled front edge."""
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    f = 46 + 150 * np.exp(-t / 0.018) + 46 * np.exp(-t / 0.07)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.13) * np.minimum(t / 0.0008, 1)
    x = drive(x, 1.6)
    top = butter(sample("bd_tek", 1.1, 0.12).mean(0), 700, "high", 2)[:n]
    x[:top.size] += 0.35 * punch * top
    return x


def clap():
    a, b = sample("sn_dolf", 1.12, 0.26), sample("perc_snap", 1.0, 0.22)
    n = max(a.shape[1], b.shape[1])
    y = np.zeros((2, n))
    y[:, :a.shape[1]] += 0.75 * butter(a, 180, "high", 2)
    y[:, :b.shape[1]] += 0.5 * b
    return y


def hat(open_=False, g=1.0):
    r = rng("hat" + str(open_))
    n = int((0.26 if open_ else 0.055) * SR)
    t = np.arange(n) / SR
    sq = sum(np.sign(np.sin(TAU * f * t)) for f in (3140, 4270, 5520, 6330, 8210, 9170)) / 6
    x = butter(0.6 * sq + 0.8 * r.normal(size=n) * 0.5, 7200, "high", 4)
    return g * x * np.exp(-t / (0.075 if open_ else 0.014))


# ---------------------------------------------------------------- the voice: a speech synthesiser through a vocoder
def say(text, speed=150):
    """Plain robot speech, trimmed: only its mouth shapes are used."""
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "v.wav")
        subprocess.run(["espeak-ng", "-v", "en-us", "-s", str(speed), "-p", "40", "-w", p, text], check=True)
        x, sr = sf.read(p)
    x = signal.resample_poly(x, SR, sr)
    on = np.flatnonzero(np.abs(x) > 0.01)
    return x[on[0]:on[-1]] / np.abs(x).max()


def fit(x, secs):
    """Speech made to last `secs` without changing its vowels (overlap-add)."""
    n = int(secs * SR)
    w = 1536
    hop = w // 4
    win = np.hanning(w)
    out, norm = np.zeros(n + w), np.zeros(n + w)
    for i in range(0, n, hop):
        j = int(i / n * max(x.size - w, 1))
        out[i:i + w] += x[j:j + w] * win
        norm[i:i + w] += win
    return out[:n] / np.maximum(norm[:n], 0.1)


def vocoder(voice, notes, bands=32, air=0.30, spread=0.09):
    n = voice.size
    r = rng("voc")
    car = np.zeros((2, n))
    for m in notes:
        for k, d in enumerate((-spread, 0.0, spread)):
            car += pan(saw(hz(m + d), n, r.random()), (-0.7, 0, 0.7)[k])
    car = car / np.sqrt(len(notes) * 3) + 0.10 * r.normal(size=(2, n))
    noise = r.normal(size=(2, n))
    pre = np.append(voice[0], voice[1:] - 0.94 * voice[:-1])       # lift consonants before measuring
    edges = np.geomspace(110, 11000, bands + 1)
    out = np.zeros((2, n))
    sm = signal.butter(2, 38, "low", fs=SR, output="sos")
    for lo, hi in zip(edges[:-1], edges[1:]):
        sos = signal.butter(3, (lo, min(hi, SR * .45)), "band", fs=SR, output="sos")
        e = np.maximum(signal.sosfiltfilt(sm, np.abs(signal.sosfilt(sos, pre))), 0)
        src = car if lo < 3800 else car * 0.55 + noise * air * 1.7
        c = signal.sosfilt(sos, src)
        out += c * e / (np.sqrt((c ** 2).mean()) + 1e-6)
    return out / np.abs(out).max()


# ---------------------------------------------------------------- piano and strings from the soundfont
def midi(notes, program, gain=0.6):
    """notes: (start seconds, length, pitch, velocity). Rendered by FluidSynth, dry."""
    import mido
    mf = mido.MidiFile(ticks_per_beat=960)
    tr = mido.MidiTrack()
    mf.tracks.append(tr)
    tr.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(T.BPM)))
    tr.append(mido.Message("program_change", program=program))
    ev = []
    for s, d, p, v in notes:
        ev += [(s, 1, p, v), (s + d, 0, p, 0)]
    last = 0
    for s, on, p, v in sorted(ev):
        tick = round(s / T.BEAT * 960)
        tr.append(mido.Message("note_on" if on else "note_off", note=int(p), velocity=int(v), time=tick - last))
        last = tick
    with tempfile.TemporaryDirectory() as d:
        a, b = os.path.join(d, "a.mid"), os.path.join(d, "a.wav")
        mf.save(a)
        subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-r", str(SR), "-g", str(gain), "-F", b, "-T", "wav", "-O", "float", FONT, a],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        x, _ = sf.read(b, always_2d=True)
    y = np.zeros((2, N + SR * 4))
    n = min(x.shape[0], y.shape[1])
    y[:, :n] = x[:n].T
    return y


# ---------------------------------------------------------------- the arrangement
def groove_bars():
    """Which bars carry the full beat."""
    return [7, 8, 9, 16, 17, 18, 20, 21]


def music():
    buses = {k: Bus() for k in ("pad", "arp", "bass", "drums", "lead", "vox", "glass")}
    kicks = []
    r = rng("arrange")

    # Pad: always there, opening with the lid
    for b in list(range(0, 6)) + list(range(7, 14)) + [16, 17, 18, 20, 21]:
        _, v, _ = chord(b)
        length = Q(3.0) if b == 5 else T.BAR
        buses["pad"].add(B(b), pad_chord(v, length, b, rel=0.12 if b in (5, 13, 18) else 0.5), 0.8)
    buses["pad"].add(B(6), pad_chord(CHORDS[0][1], T.BAR, 60, rel=.3), .35)
    buses["pad"].add(B(22), pad_chord((44, 56, 60, 63, 70, 72), B(1.9), 22, rel=1.0), 0.9)

    # The four-note motif as glass: slow at first, then each edge's own strike
    for b, k in ((0, 0), (0.5, 1), (1, 2), (1.5, 3)):
        buses["glass"].add(B(b) + (Q(.5) if b == 0 else 0), glass(MOTIF[k] , 2.4, .6), .22, (-.3, .3, -.15, .15)[k])
    for (e, t), m in zip(T.IGNITE.items(), MOTIF):
        buses["glass"].add(t, glass(m, 2.2, 1.5), .42, {"R": .7, "L": -.7, "T": 0, "B": 0}[e])
        buses["glass"].add(t, glass(m + 12, 1.6, 1.0), .16)

    # Arpeggio in sixteenths
    pattern = (0, 2, 1, 3, 2, 0, 3, 1, 0, 2, 3, 1, 2, 3, 1, 3)
    for b in [2, 3, 4, 5, 7, 8, 9, 10, 11, 16, 17, 18, 20, 21]:
        notes = chord(b)[2]
        for k in range(16):
            if b == 5 and k >= 12:
                continue
            m = notes[pattern[k]] + (12 if k in (7, 14) and b >= 7 else 0)
            acc = (1.0, .5, .68, .5)[k % 4] * (0.9 + 0.2 * r.random())
            buses["arp"].add(B(b) + k * S16, pluck(m, .16, bright=.55 + .75 * acc), .22 * acc, -.45 + .9 * ((k * 5) % 16) / 15)

    # Keyboard light: no arpeggio, one bright note for every step of the slide, climbing the scale
    climb = [56, 60, 63, 65, 68, 70, 72, 75, 77, 80, 82, 84, 87, 89, 92, 96]
    for t, m in zip(T.step_times(T.KEY), climb):
        buses["glass"].add(t, glass(m, 1.5, 1.2), .24, r.uniform(-.6, .6))
        buses["arp"].add(t, pluck(m, .2, 1.0), .20, r.uniform(-.6, .6))

    # Drums and bass
    d, bs = buses["drums"], buses["bass"]
    K, C, Hc, Ho = kick(), clap(), hat(), hat(True)

    def k_(t, g=1.0):
        kicks.append((t, g))
        d.add(t, K, .92 * g)

    for t in T.IGNITE.values():                       # the drop: four single hits with air between
        k_(t, 1.0)
        d.add(t, C, .30)
        bs.add(t, bass(CHORDS[0][0] - 12, .30, 1.4), .8)
    for b in groove_bars():
        root = chord(b)[0] - (12 if chord(b)[0] > 40 else 0)
        big = b in (7, 20, 21)
        stop = 8 if b == 18 else 16                   # mute arrives on the third beat
        for k in range(stop):
            t = B(b) + k * S16
            if k % 4 == 0:
                k_(t)
            if k in (4, 12):
                d.add(t, C, .78)
            if k % 4 == 2:
                d.add(t, Ho, .46, .12)
            d.add(t, Hc, .27 * (1.0, .55, .8, .65)[k % 4] * (0.85 + .3 * r.random()), .22)
            if k in (7, 15) and big:
                d.add(t, sample("elec_hi_snare", 1.3, .09), .16, -.3)
        for k, ln, up in ((0, 1.6, 0), (3, .8, 0), (6, 1.6, 12), (8, 1.4, 0), (11, .8, 0), (13, .8, 12), (14, 1.6, 7)):
            if k < stop:
                bs.add(B(b) + k * S16, bass(root + up, ln * S16, 1.0 if big else .75), .60)

    # Chorus only: a shaker and the arpeggio doubled an octave up, wide
    sh = butter(rng("shaker").normal(size=int(.05 * SR)), 5200, "high", 3) * np.hanning(int(.05 * SR)) ** .7
    for b in (20, 21):
        notes = chord(b)[2]
        for k in range(16):
            d.add(B(b) + k * S16 - .008, sh, .13 * (1.0, .5, .75, .5)[k % 4], -.55)
            buses["arp"].add(B(b) + k * S16, pluck(notes[pattern[(k + 5) % 16]] + 12, .12, .9), .10, .8 * (-1) ** k)

    # Brightness: half time, wide open spaces
    for b in (10, 11):
        root = chord(b)[0] - (12 if chord(b)[0] > 40 else 0)
        k_(B(b), .95)
        k_(B(b) + 10 * S16, .7)
        d.add(B(b) + 8 * S16, C, .62)
        for k in range(0, 16, 2):
            d.add(B(b) + k * S16, Hc, .12 * (1 if k % 4 else .6), .25)
        bs.add(B(b), bass(root, Q(1.9), .35), .62)
        bs.add(B(b) + Q(2.5), bass(root, Q(1.3), .5), .58)

    # Keyboard light: hush, a low pulse
    for b in (12, 13):
        root = chord(b)[0] - (12 if chord(b)[0] > 40 else 0)
        for k in (0, 8):
            k_(B(b) + k * S16, .5)
        bs.add(B(b), bass(root, T.BAR * .92, .15), .30)

    # Tracks: three records at one tempo, cut together by the swipes
    s1, s2 = T.SWIPES
    for k in range(int(round((s1 - B(14)) / S16))):    # 1: the main groove
        t = B(14) + k * S16
        if k % 4 == 0: k_(t)
        if k % 8 == 4: d.add(t, C, .62)
        if k % 4 == 2: d.add(t, Ho, .30, .12)
        d.add(t, Hc, .12, .2)
        buses["arp"].add(t, pluck(chord(14)[2][pattern[k % 16]], .16, .8), .20, -.4 + .8 * (k % 3) / 2)
        if k in (0, 3, 6): bs.add(t, bass(41 - 12 + (12 if k == 6 else 0), S16 * 1.4), .6)
    steps = int(round((s2 - s1) / S16))                # 2: broken beat, short organ stabs
    for k in range(steps):
        t = s1 + k * S16
        if k in (0, 5, 10): k_(t, .95)
        if k in (4, 11): d.add(t, sample("elec_hi_snare", .92, .2), .55, .05)
        if k % 2 == 1: d.add(t, Hc, .20, -.2)
        if k in (2, 9): d.add(t, sample("elec_wood", 1.7, .12), .24, .4)
        if k in (0, 3, 6, 10):
            for m in (60, 63, 68, 70):
                y = pluck(m, .11, .55, body=1.0)
                buses["arp"].add(t, y, .17, .35 if m % 2 else -.35)
        if k in (0, 3, 5, 8, 10): bs.add(t, bass(32 + (12 if k in (3, 8) else 0), S16 * .85, 1.6), .62)
    for k in range(int(round((B(16) - s2) / S16))):    # 3: soft keys, slow and warm
        t = s2 + k * S16
        if k in (0, 7): k_(t, .85)
        if k in (4,): d.add(t, sample("sn_generic", 1.0, .3), .34)
        if k % 2 == 0: d.add(t + (0.022 if k % 4 else 0), Hc, .13, .25)
        if k == 0:
            for j, m in enumerate((56, 60, 63, 67, 70)):
                buses["glass"].add(t + j * .018, glass(m, 3.0, .35), .20, -.4 + .2 * j)
            bs.add(t, bass(32, Q(1.7), .1), .60)
        if k == 8:
            for j, m in enumerate((55, 58, 63, 65, 70)):
                buses["glass"].add(t + j * .018, glass(m, 1.6, .35), .18, .4 - .2 * j)
            bs.add(t, bass(27, Q(.9), .1), .55)

    # The hook: the motif sung by the lead, full in the drop bar and in the chorus
    hook = {20: ((0, 68, 3), (3, 75, 3), (6, 77, 4), (10, 84, 4), (14, 82, 2)), 21: ((0, 79, 3), (3, 77, 3), (6, 75, 4), (10, 82, 3), (13, 80, 3)),
            16: ((0, 68, 3), (3, 75, 3), (6, 77, 6)), 17: ((0, 79, 3), (3, 77, 3), (6, 75, 6))}
    for b, line in hook.items():
        prev = None
        for k, m, ln in line:
            g = .46 if b >= 20 else .24
            buses["lead"].add(B(b) + k * S16, lead(m, ln * S16 * .92, prev), g, .08)
            if b >= 20:
                buses["lead"].add(B(b) + k * S16, lead(m - 12, ln * S16 * .92), g * .55, -.15)
            prev = m

    # The voice speaks the film's lines on the words' own beats
    v = buses["vox"]
    v.add(B(4) + Q(1.0), vocoder(fit(say("you only use"), Q(.95)), (53, 60, 65)), .62)
    v.add(B(4) + Q(2.0), vocoder(fit(say("the middle"), Q(.95)), (56, 63, 68)), .62)
    v.add(B(7), vocoder(fit(say("your trackpad"), Q(.95)), (56, 63, 68, 72)), .95)
    v.add(B(7) + Q(1), vocoder(fit(say("has edges"), Q(.95)), (56, 65, 68, 77)), .95)
    chop = fit(say("edge"), .30)[:int(.17 * SR)]
    chop = chop * np.minimum(1, np.linspace(1, 0, chop.size) * 5)
    for b, hits in ((7, ((10, 72), (12, 75), (13, 75), (15, 77))), (20, ((2, 68), (5, 72), (8, 75), (11, 77), (15, 72))),
                    (21, ((2, 70), (5, 75), (8, 77), (11, 79), (15, 75)))):
        for k, m in hits:
            v.add(B(b) + k * S16, vocoder(chop, (m, m - 12)), .48, .5 * (-1) ** k)
    v.add(B(22) + Q(4.0), vocoder(fit(say("bezel"), Q(1.3)), (56, 63, 68, 72)), .75)

    # Felt piano and strings
    p = []
    for b, m, vel in ((0.125, 68, 44), (0.625, 75, 40), (1.0, 77, 46), (1.5, 84, 42), (2.0, 75, 48), (2.375, 79, 44), (3.0, 72, 50), (3.375, 77, 46), (3.75, 75, 42)):
        p.append((B(b), 2.2, m, vel))
    for b in (0, 2, 3):
        p.append((B(b) + .01, 4.4 if b == 0 else 2.2, chord(b)[0] + 12, 40))
    for b in (12, 13):
        for j, m in enumerate(chord(b)[1]):
            p.append((B(b) + j * .012, 2.3, m, 40))
    end = B(22)
    for j, m in enumerate((32, 44, 56, 60, 63)):
        p.append((end + j * .01, 5.5, m, 62 - 4 * j))
    for j, m in enumerate(MOTIF):                      # the motif once more, as the edges become the mark
        p.append((end + Q(j), 4.5 - j * .5, m, 66))
        p.append((end + Q(j), 4.5 - j * .5, m + 12, 40))
        buses["glass"].add(end + Q(j), glass(m + 12, 2.6, .8), .16, (.5, -.5, .2, 0)[j])
    p += [(B(23) + Q(2), 3.4, 60, 46), (B(23) + Q(2), 3.4, 72, 44), (B(24) + Q(0), 2.4, 56, 42), (B(24) + Q(0), 2.4, 68, 44), (B(24) + Q(0), 2.4, 75, 36)]
    piano = midi(p, 0, .9)
    st = []
    for b in (20, 21):
        st += [(B(b), 2.45, m + 12, 78) for m in chord(b)[1][1:]] + [(B(b), 2.45, chord(b)[0] + 12, 70)]
    st += [(end, 4.6, m, 60) for m in (44, 56, 63, 68, 72, 75)] + [(B(3), 2.4, m, 40) for m in (60, 63, 67, 72)] + [(B(4), 2.4, m, 44) for m in (65, 68, 72)] + [(B(5), 1.8, m, 56) for m in (63, 67, 70, 75)]
    strings = midi(st, 48, .8)
    return buses, kicks, piano, strings


# ---------------------------------------------------------------- mix
def curve(points):
    """A line through (seconds, value) points, one value per sample."""
    t, v = zip(*points)
    return np.interp(np.arange(N) / SR, t, v)


def duck(kicks, depth=0.62, rel=0.24):
    g = np.ones(N)
    shape = 1 - depth * np.exp(-np.linspace(0, 5, int(rel * 2 * SR)))
    shape[:int(.004 * SR)] = np.linspace(1, shape[int(.004 * SR)], int(.004 * SR))
    for t, a in kicks:
        i = int(t * SR)
        n = min(shape.size, N - i)
        if n > 0:
            g[i:i + n] = np.minimum(g[i:i + n], 1 - (1 - shape[:n]) * a)
    return g


def level_curve(g, fn):
    """Samples a gesture's level finely enough to hear its steps."""
    t = np.arange(0, T.DURATION, 0.005)
    return np.interp(np.arange(N) / SR, t, [fn(T.slide_level(g, x)) for x in t])


def mix_music():
    buses, kicks, piano, strings = music()
    side = duck(kicks)
    ride = curve([(0, .62), (B(2), .60), (B(5), .66), (B(5) + Q(3), .85), (B(6) - .01, .85), (B(6), 1.0), (60, 1.0)])
    x = {k: b.out.copy() for k, b in buses.items()}
    x["piano"], x["strings"] = piano[:, :N], strings[:, :N]

    x["pad"] = filt(x["pad"], curve([(0, 260), (B(2), 420), (B(3) + Q(2), 2600), (B(4), 1500), (B(5), 1900), (B(5) + Q(3), 5200), (B(6), 900), (B(7), 5200),
                                      (B(12), 5200), (B(12) + .1, 900), (B(14), 1600), (B(16), 4200), (B(20), 4600), (B(20) + .1, 7500), (B(22), 7000), (B(24), 1400), (60, 500)]), .8)
    x["pad"] = butter(x["pad"], 150, "high", 2) * side * .30
    x["arp"] = filt(x["arp"], curve([(0, 300), (B(2), 350), (B(4), 1400), (B(5), 1700), (B(5) + Q(3), 9000), (B(7), 14000), (60, 14000)]), .8)
    x["arp"] = butter(x["arp"], 220, "high", 2) * (0.35 + .65 * side) * curve([(0, 0), (B(2), .0), (B(3), .9), (B(6), 1.1), (60, 1.1)])
    x["bass"] = x["bass"] * (0.15 + .85 * side) * .62
    x["lead"] = butter(x["lead"], 250, "high", 2) * (.5 + .5 * side) * .85
    x["vox"] = butter(x["vox"], 160, "high", 2) * (.6 + .4 * side)
    x["piano"] = filt(x["piano"], 3600, .7) * 1.9
    x["strings"] = butter(x["strings"], 200, "high", 2) * (.4 + .6 * side) * 1.0
    x["glass"] = x["glass"] * .8
    x["drums"] = drive(x["drums"] * .82, 1.15) * .74

    dry = sum(x.values())
    room = reverb(x["pad"] * .35 + x["arp"] * .35 + x["lead"] * .45 + x["vox"] * .35 + x["glass"] * .7 + x["strings"] * .5 + x["piano"] * .5, 3.0)
    small = reverb(butter(x["drums"], 300, "high", 2) * .16, .7, pre=.005, low=300)
    taps = echo(x["arp"] * .32 + x["glass"] * .30 + x["lead"] * .30 + x["vox"] * .22, Q(.75))
    y = dry + room * .85 * (.55 + .45 * side) + small + taps * (.5 + .5 * side)

    # What the gestures do to it
    t = np.arange(N) / SR
    top = T.VOL["hi"] / T.STEPS
    vol = level_curve(T.VOL, lambda v: (v / top) ** 1.6)
    in_vol = (t >= B(8) - .02) & (t < B(10))
    g = np.where(in_vol, vol, 1.0)
    fc = np.where(in_vol, 420 * 2 ** (5.5 * np.clip(vol, 0, 1)), 20000.0)
    bri = level_curve(T.BRI, lambda v: v)
    in_bri = (t >= B(10)) & (t < B(12))
    fc = np.where(in_bri, 260 * 2 ** (6.2 * bri), fc)
    g = np.where(in_bri, .72 + .28 * bri, g)
    g = np.where((t >= T.MUTE_ON) & (t < T.MUTE_OFF), 0.0, g)          # mute is mute
    n = int(.006 * SR)
    g = np.convolve(np.pad(g, (n // 2, n - n // 2 - 1), "edge"), np.ones(n) / n, "valid")
    live = fc < 19000
    lo = filt(y, np.minimum(fc, 19000), .75)
    y = np.where(live, lo, y) * g * ride
    return y, kicks, x
