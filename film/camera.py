"""Cameras. Each shot is a start pose and a list of moves that add up, the way
a motion-control rig is programmed: a slow drift underneath, quick arcs on top.

A pose: T aim point, az and el in degrees around it (az 0 is in front of the
laptop, el 90 straight above), r distance in cm, lens in mm, roll in degrees,
F the point in focus, n the f-number of a real lens at this real size.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field

import numpy as np

import timeline as T

SENSOR = 36.0


@dataclass(frozen=True)
class Pose:
    T: tuple
    az: float
    el: float
    r: float
    lens: float = 35
    roll: float = 0
    F: tuple | None = None
    n: float = 5.6

    def vec(self):
        return np.array([*self.T, self.az, self.el, self.r, self.lens, self.roll, *(self.F or self.T), self.n], float)


@dataclass(frozen=True)
class Move:
    a: float
    b: float
    to: Pose
    ease: str = "arc"


EASE = {
    "lin": lambda x: x,
    "arc": T.smoother,
    "soft": T.smooth,
    "out": T.out_cubic,
    "in": lambda x: x ** 3,
    "expo": T.out_expo,
}


@dataclass
class Shot:
    a: float
    b: float
    start: Pose
    moves: list = field(default_factory=list)
    name: str = ""

    def at(self, t):
        v = self.start.vec()
        prev = v.copy()
        for m in self.moves:
            to = m.to.vec()
            v = v + (to - prev) * EASE[m.ease](T.span(t, m.a, m.b))
            prev = to
        return v


def solve(v, shake=(0.0, 0.0, 0.0)):
    """Pose vector to the engine's camera: position, right, up, forward, focal/width, focus distance, aperture radius."""
    aim = v[:3]
    az, el, r, lens, roll = math.radians(v[3]), math.radians(v[4]), v[5], v[6], math.radians(v[7])
    out = np.array([math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)])
    pos = aim + r * out
    f = -out
    # The level right vector follows the azimuth, so looking straight down has no flip.
    right = np.array([math.cos(az), math.sin(az), 0.0])
    up = np.cross(right, f)
    right, up = math.cos(roll) * right + math.sin(roll) * up, math.cos(roll) * up - math.sin(roll) * right
    if any(shake):
        f = f + right * shake[0] + up * shake[1]
        f /= np.linalg.norm(f)
        right = right - f * np.dot(right, f)
        right /= np.linalg.norm(right)
        up = np.cross(right, f)
    focus = max(float(np.dot(v[8:11] - pos, f)), 0.5)
    ap = (lens / 10) / (2 * v[11])               # aperture radius in cm, as is the model
    return np.array([*pos, *right, *up, *f, lens / SENSOR]), focus, ap


def coc_px(cam, focus, ap, depth, W):
    """Blur circle radius in pixels for a point `depth` along the view axis."""
    return ap * abs(1.0 / depth - 1.0 / focus) * cam[12] * W
