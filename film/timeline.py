"""The film's one source of truth: tempo, scene times and every gesture curve.

Picture (screens, pad, compositor) and score both read these numbers, so a
haptic tick is heard on the frame where the level moves.
Times are seconds unless a name says beats or bars.
"""
from __future__ import annotations

import math

BPM = 100.0
BEAT = 60.0 / BPM          # 0.6 s
BAR = 4 * BEAT             # 2.4 s
FPS = 30
BARS = 25
DURATION = BARS * BAR      # 60 s
FRAMES = round(DURATION * FPS)
STEPS = 16                 # the app moves levels in the system's 16 steps


def bar(n: float) -> float:
    return n * BAR


def beat(n: float) -> float:
    return n * BEAT


# name, first bar, last bar (exclusive)
SCENES = [
    ("lid", 0, 2),         # closed, a strip of light crosses the edge
    ("open", 2, 4),        # the lid opens, the screen wakes
    ("glide", 4, 6),       # straight down on the glass: "You only use the middle."
    ("edges", 6, 8),       # the drop: "Your trackpad has edges."
    ("volume", 8, 10),
    ("bright", 10, 12),
    ("keys", 12, 14),
    ("tracks", 14, 16),
    ("corner", 16, 18),
    ("mute", 18, 20),       # the music really stops
    ("hero", 20, 22),
    ("mark", 22, 25),      # the edges become the b
]
START = {n: bar(a) for n, a, _ in SCENES}
END = {n: bar(b) for n, _, b in SCENES}


def scene_at(t: float) -> str:
    for name, a, b in SCENES:
        if bar(a) <= t < bar(b):
            return name
    return SCENES[-1][0]


# ---------------------------------------------------------------- easing
def clamp(x: float, a: float = 0.0, b: float = 1.0) -> float:
    return a if x < a else b if x > b else x


def span(t: float, a: float, b: float) -> float:
    return clamp((t - a) / (b - a))


def smooth(x: float) -> float:
    return x * x * (3 - 2 * x)


def smoother(x: float) -> float:
    return x * x * x * (x * (6 * x - 15) + 10)


def out_cubic(x: float) -> float:
    return 1 - (1 - x) ** 3


def out_expo(x: float) -> float:
    return 1.0 if x >= 1 else 1 - 2 ** (-10 * x)


def out_back(x: float, c: float = 1.2) -> float:
    return 1 + (c + 1) * (x - 1) ** 3 + c * (x - 1) ** 2


def lerp(a: float, b: float, x: float) -> float:
    return a + (b - a) * x


def window(t: float, a: float, b: float, fin: float = 0.25, fout: float = 0.25) -> float:
    return smooth(span(t, a, a + fin)) * (1 - smooth(span(t, b - fout, b)))


# ---------------------------------------------------------------- gestures
# Every slide: finger lands, moves, lifts. `pos` runs 0..1 along the edge.
VOL = dict(land=bar(8) + beat(0.5), go=bar(8) + beat(1), stop=bar(9) + beat(1.5), lift=bar(9) + beat(2.5), lo=3, hi=15)
BRI = dict(land=bar(10) + beat(0.5), go=bar(10) + beat(1), stop=bar(11) + beat(1), lift=bar(11) + beat(2), lo=1, hi=16)
KEY = dict(land=bar(12) + beat(0.5), go=bar(12) + beat(1), stop=bar(13) + beat(1), lift=bar(13) + beat(2), lo=0, hi=16)


def slide_pos(g: dict, t: float) -> float:
    """Finger position along the edge, 0..1: it sits at the head of the lit steps."""
    x = span(t, g["go"], g["stop"])
    return lerp(max(g["lo"], 0.5), g["hi"] - 0.5, 0.5 - 0.5 * math.cos(math.pi * x)) / STEPS


def slide_step(g: dict, t: float) -> int:
    """The level in whole 1/16 steps, as the app moves it."""
    x = 0.5 - 0.5 * math.cos(math.pi * span(t, g["go"], g["stop"]))
    return int(math.floor(lerp(g["lo"], g["hi"], x) + 0.5))


def step_times(g: dict) -> list[float]:
    """When each step is crossed: the haptic ticks."""
    out, last, t = [], g["lo"], g["go"]
    while t <= g["stop"] + 0.01:
        s = slide_step(g, t)
        if s != last:
            out.append(t)
            last = s
        t += 1 / 480
    return out


_STEP_CACHE: dict[int, list[float]] = {}


def slide_level(g: dict, t: float, ease: float = 0.09) -> float:
    """The level 0..1 as macOS draws it: whole steps, each eased over `ease` seconds."""
    times = _STEP_CACHE.setdefault(id(g), step_times(g))
    v = float(g["lo"])
    for s in times:
        if t < s:
            break
        v += out_cubic(span(t, s, s + ease))
    return v / STEPS


# Track skips: a swipe along the bottom edge, and the beat where the new track lands.
SWIPES = [bar(14) + beat(2), bar(15) + beat(1)]
SWIPE_LEN = beat(0.55)


def swipe_pos(t: float) -> float | None:
    for s in SWIPES:
        x = span(t, s - SWIPE_LEN, s + 0.05)
        if 0 < x < 1:
            return lerp(0.22, 0.80, smooth(x))
    return None


def track_index(t: float) -> int:
    return sum(t >= s for s in SWIPES)


# Double taps: (corner, first tap, second tap)
TAP_GAP = 0.17
MISSION_ON = bar(16) + beat(2)
MISSION_OFF = bar(17) + beat(2.5)
MUTE_ON = bar(18) + beat(2)
MUTE_OFF = bar(20)
TAPS = [
    ("TL", MISSION_ON - TAP_GAP, MISSION_ON),
    ("TL", MISSION_OFF - TAP_GAP, MISSION_OFF),
    ("TR", MUTE_ON - TAP_GAP, MUTE_ON),
    ("TR", MUTE_OFF - TAP_GAP, MUTE_OFF),
]

# The drop: each edge catches light on its own beat.
IGNITE = {"R": bar(6), "L": bar(6) + beat(1), "T": bar(6) + beat(2), "B": bar(6) + beat(3)}
CORNERS_ON = bar(7)

LID_OPEN = (bar(2) + beat(0.2), bar(3) + beat(1.6))
SCREEN_WAKE = bar(2) + beat(2.4)


def lid_angle(t: float) -> float:
    """Degrees from closed."""
    a, b = LID_OPEN
    return 112.0 * smoother(span(t, a, b))


def muted(t: float) -> bool:
    return MUTE_ON <= t < MUTE_OFF


if __name__ == "__main__":
    print(f"{DURATION:.1f} s, {FRAMES} frames")
    for n, a, b in SCENES:
        print(f"{n:8s} {bar(a):6.2f} {bar(b):6.2f}")
    for n, g in (("VOL", VOL), ("BRI", BRI), ("KEY", KEY)):
        print(n, [round(x, 2) for x in step_times(g)])
