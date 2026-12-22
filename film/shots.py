"""Every camera in the film. See camera.py for what a pose means.

The camera always has a reason to move: it chases the finger, follows the
light, or gets out of the way of the display. Whips carry one gesture to the
next; a slow drift keeps the rest alive.
"""
import math

import laptop_spec as S
import timeline as T
from camera import Move as M
from camera import Pose as P
from camera import Shot

b, q = T.bar, T.beat
R, L, TOP, BOT = 6.2, -6.2, -2.7, -10.1   # the pad's edges in deck cm


def lid_point(angle, along, x=0.0):
    """A point on the display, `along` cm from the hinge."""
    a = math.radians(angle)
    return (x, S.HINGE[1] - math.cos(a) * along, S.HINGE[2] + math.sin(a) * along)


SHOTS = [
    # ---- closed: skim the front edge, then race over the lid
    Shot(b(0), b(1), P((-13.5, -11.0, -0.35), -42, 9, 7.5, 50, 0, (-12.5, -11.0, -0.3), 13),
         [M(b(0), b(1), P((-3.0, -11.0, -0.45), -20, 7, 7.0, 50, -3, (-2.4, -11.0, -0.4), 13), "soft")], "edge macro"),
    Shot(b(1), b(2), P((15.6, 3.2, -0.45), 62, 8, 9.5, 45, 4, (15.6, 4.6, -0.5), 13),
         [M(b(1) - .1, b(2), P((1.5, -5.0, 0.3), 24, 27, 33, 36, 0, (3, -6, 0.4), 4.5), "arc")], "over the lid"),
    # ---- it opens: in through the gap, up and over the glass, straight down
    Shot(b(2), b(6), P((0, -10.8, 0.3), 9, 3.5, 13, 30, 0, (0, -11.0, 0.4), 5.6),
         [M(b(2), b(3) + q(1), P((0, -4.5, 2.6), -7, 9, 15, 24, 0, (0, 4, 1.5), 4), "arc"),
          M(b(3) + q(0.4), b(4) + q(1.2), P((0, -6.3, 0), 0, 88, 17.5, 32, -14, (0, -6.4, 0), 4.5), "arc"),
          M(b(4) + q(1), b(6), P((0, -6.4, 0), 0, 88, 15.4, 32, 0, (0, -6.4, 0), 4.5), "soft")], "lid opens"),
    # ---- the drop: one edge a beat, the camera running with the light
    Shot(b(6), b(6) + q(1), P((R, -9.0, 0), 24, 11, 4.6, 30, 3, (R, -8.0, 0), 20),
         [M(b(6) - .05, b(6) + q(1), P((R, -4.4, 0), 14, 14, 5.2, 30, 0, (R, -4.4, 0), 20), "out")], "right edge"),
    Shot(b(6) + q(1), b(6) + q(2), P((L + .2, -5.4, 0), -30, 12, 5.6, 30, -4, (L, -4.4, 0), 20),
         [M(b(6) + q(1) - .05, b(6) + q(2), P((L + .2, -7.6, 0), -20, 15, 5.2, 30, 0, (L, -8.2, 0), 20), "out")], "left edge"),
    Shot(b(6) + q(2), b(6) + q(3), P((-4.2, TOP, 0), -62, 10, 5.0, 30, 3, (-3.4, TOP, 0), 20),
         [M(b(6) + q(2) - .05, b(6) + q(3), P((2.8, TOP, 0), -48, 13, 5.4, 30, 0, (2.6, TOP, 0), 20), "out")], "top edge"),
    Shot(b(6) + q(3), b(7), P((4.4, BOT, 0), 64, 10, 5.0, 30, -3, (3.6, BOT, 0), 20),
         [M(b(6) + q(3) - .05, b(7), P((-2.8, BOT, 0), 50, 13, 5.6, 30, 0, (-2.6, BOT, 0), 20), "out")], "bottom edge"),
    Shot(b(7), b(8), P((0, -6.4, 0), 0, 84, 13.2, 32, 0, (0, -6.4, 0), 4),
         [M(b(7), b(7) + q(0.9), P((0, -6.4, 0), 0, 80, 16.2, 32, 2.5, (0, -6.4, 0), 4), "expo"),
          M(b(7) + q(0.9), b(8), P((0, -6.2, 0), 7, 70, 16.6, 32, 4, (0, -6.4, 0), 4), "lin"),
          M(b(8) - .42, b(8) + .30, P((R - 1.0, -7.5, 1.6), 24, 14, 15, 28, 0, (R, -8.4, 0), 7), "arc")], "has edges"),
    # ---- volume: chase the finger up the right edge, then look up at what it did
    Shot(b(8), b(10), P((R - 1.0, -7.5, 1.6), 24, 14, 15, 28, 0, (R, -8.4, 0), 7),
         [M(b(8) - .42, b(8) + .30, P((R - 0.4, -8.0, 0.9), 27, 13, 9.0, 26, 0, (R, -8.4, 0), 8), "arc"),
          M(T.VOL["go"], b(9) + q(0.3), P((3.4, 1.2, 4.6), 20, 10, 22, 20, 0, (R, -4.2, 0), 6.3), "arc"),
          M(b(9) + q(1.0), b(9) + q(2.8), P((3.6, 6.0, 9.6), 12, 4, 24, 28, 0, lid_point(112, 16, 5), 4), "arc"),
          M(b(10) - .40, b(10) + .32, P((L, -2, 4.0), -30, 16, 20, 28, 6, (L, -8.0, 0), 5.6), "arc")], "volume"),
    # ---- brightness: the same move in the dark, mirrored and from higher, until the room lights up
    Shot(b(10), b(12), P((L, -2, 4.0), -30, 16, 20, 28, 6, (L, -8.0, 0), 5.6),
         [M(b(10) - .40, b(10) + .32, P((L + 1.0, -7.4, 0.8), -34, 21, 9.5, 28, 0, (L, -8.6, 0), 8), "arc"),
          M(T.BRI["go"], T.BRI["stop"] + .1, P((L + 3.4, 1.2, 4.7), -19, 10, 22, 20, 0, (L, -4.0, 0), 6.3), "arc"),
          M(b(11) + q(0.4), b(11) + q(3.2), P((0.5, 4.5, 8.0), -9, 6, 30, 26, 0, lid_point(112, 10, 0), 4), "arc"),
          M(b(12) - .40, b(12) + .32, P((-6, 1.5, 0.6), -30, 12, 13, 26, -5, (-4, TOP, 0), 7), "arc")], "brightness"),
    # ---- keyboard light: down among the keys, running along the top edge
    Shot(b(12), b(14), P((-6, 1.5, 0.6), -30, 12, 13, 26, -5, (-4, TOP, 0), 7),
         [M(b(12) - .40, b(12) + .32, P((-4.0, -0.9, 0), -32, 15, 6.6, 24, 0, (-4.6, TOP, 0), 8), "arc"),
          M(T.KEY["go"], T.KEY["stop"], P((4.4, 0.2, 0), -22, 19, 8.2, 24, 0, (4.4, TOP + .5, 0), 8), "soft"),
          M(b(13) + q(0.8), b(13) + q(3.4), P((1.0, 3.4, 0.4), -12, 34, 21, 26, 0, (1, 3, 0), 5.6), "arc"),
          M(b(14) - .36, b(14) + .30, P((-1.5, -3, 4.0), -14, 11, 22, 28, 4, (-1.5, BOT, 0), 5.6), "arc")], "keyboard light"),
    # ---- tracks: the camera is thrown sideways by each swipe
    Shot(b(14), b(16), P((-1.5, -3, 3.0), -14, 12, 22, 28, 4, (-1.5, BOT, 0), 5.6),
         [M(b(14) - .36, b(14) + .30, P((-1.4, -4.2, 2.3), -19, 13, 18.5, 20, 0, (-2.6, BOT, 0), 7), "arc"),
          M(T.SWIPES[0] - T.SWIPE_LEN, T.SWIPES[0] + .32, P((0.8, -2.6, 3.4), 15, 14, 21.0, 20, -2, (1.0, -6, 0), 5.6), "arc"),
          M(T.SWIPES[1] - T.SWIPE_LEN - .5, T.SWIPES[1] - T.SWIPE_LEN, P((-0.6, -4.0, 2.4), 4, 13, 18.0, 20, 2, (-1.6, BOT, 0), 7), "arc"),
          M(T.SWIPES[1] - T.SWIPE_LEN, T.SWIPES[1] + .40, P((0.0, 2.2, 7.4), -12, 7, 27, 24, 0, lid_point(112, 10, -3), 4), "arc"),
          M(b(16) - .40, b(16) + .30, P((-5.6, -2.8, 0.6), -36, 34, 15, 30, -4, (-5.8, -3.1, 0), 6.3), "arc")], "tracks"),
    # ---- corner: tight on the double tap, thrown back as the windows part
    Shot(b(16), b(18), P((-5.6, -2.8, 0.6), -36, 34, 15, 30, -4, (-5.8, -3.1, 0), 6.3),
         [M(b(16) - .40, b(16) + .30, P((-3.9, -4.0, 0), -20, 40, 9.4, 28, 0, (-5.6, -3.2, 0), 7), "arc"),
          M(T.MISSION_ON - .02, T.MISSION_ON + .75, P((-0.8, 3.6, 6.6), -15, 13, 28, 26, 0, lid_point(112, 10, 0), 4), "expo"),
          M(T.MISSION_ON + .6, b(18), P((-1.0, 1.4, 5.2), -9, 15, 27, 23, 0, lid_point(112, 8, 0), 4), "soft"),
          M(b(18) - .38, b(18) + .30, P((4.6, -3.0, 0.6), 34, 30, 15, 30, 4, (5.8, -3.1, 0), 6.3), "arc")], "corner"),
    # ---- mute: the camera stops dead with the music
    Shot(b(18), b(20), P((4.6, -3.0, 0.6), 34, 30, 15, 30, 4, (5.8, -3.1, 0), 6.3),
         [M(b(18) - .38, b(18) + .30, P((3.0, 1.6, 5.6), 19, 12, 21.5, 19, 0, (5.6, -3.2, 0), 7), "arc"),
          M(T.MUTE_ON + q(1.0), T.MUTE_ON + q(3.4), P((2.0, -4.2, 0.4), 12, 38, 11.4, 26, 0, (3.0, -4.6, 0), 5.6), "arc"),
          M(T.MUTE_ON + q(3.0), b(20), P((2.2, -4.2, 0.4), 9.5, 39, 11.0, 26, 0, (3.0, -4.6, 0), 5.6), "soft")], "mute"),
    # ---- the slam back: round the whole machine, up, and straight down on it
    Shot(b(20), b(20) + q(2), P((2.2, -4.2, 0.4), 9.5, 39, 11.0, 26, 0, (3.0, -4.6, 0), 5.6),
         [M(b(20), b(20) + q(2), P((0, 1.5, 6.6), 38, 15, 60, 34, 0, (0, -4, 0), 2.8), "expo")], "slam"),
    Shot(b(20) + q(2), b(21), P((-0.5, 1.5, 7.4), -62, 5, 54, 35, -3, (0, -2, 2), 2.8),
         [M(b(20) + q(2), b(21), P((-0.5, 1.5, 7.2), -30, 9, 50, 35, 0, (0, -2, 2), 2.8), "lin")], "orbit"),
    Shot(b(21), b(22), P((0, 0.0, 5.4), 32, 22, 48, 35, 0, (0, -6, 0), 2.8),
         [M(b(21), b(22) - .05, P((0, -6.4, 0), 0, 89.5, 24, 35, 0, (0, -6.4, 0), 2.8), "arc")], "rise"),
    # ---- the lights go down around the edges, which become the mark
    Shot(b(22), b(25), P((0, -6.4, 0), 0, 89.5, 24, 35, 0, (0, -6.4, 0), 2.8), [], "mark"),
]


def shot_at(t):
    for i, s in enumerate(SHOTS):
        if s.a <= t < s.b:
            return i, s
    return len(SHOTS) - 1, SHOTS[-1]


def shake(t):
    """A short, damped knock on each impact, in radians. Nothing between them."""
    x = y = 0.0
    hits = [(b(7), 0.012), (T.MUTE_OFF, 0.012)] + [(t0, 0.007) for t0 in T.IGNITE.values()]
    for t0, a in hits:
        d = t - t0
        if 0 <= d < 0.6:
            e = a * math.exp(-d * 11)
            x += e * math.sin(d * 78)
            y += e * math.cos(d * 91)
    return x, y, 0.0
