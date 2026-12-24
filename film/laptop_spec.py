"""Measurements of the modelled laptop, in centimetres. Shared by the 3D model,
the textures and the compositor's projections. Deck surface is z = 0, +y is
towards the hinge."""
import math

W, D = 31.2, 22.1                 # footprint
BASE_H = 1.15
CORNER_R = 1.15
PAD_W, PAD_H, PAD_R = 13.0, 8.0, 0.72
PAD_C = (0.0, -6.4)               # centre of the trackpad
PAD_Z = -0.018
WELL_W, WELL_H, WELL_R = 27.3, 10.95, 0.42
WELL_C = (0.0, 3.82)
WELL_Z = -0.24
KEY_TOP = -0.03
HINGE = (0.0, 10.55, 0.11)
LID_T = 0.36                      # lid thickness
LID_D = 21.6                      # hinge line to the lid's front edge
DISP_W, DISP_H, DISP_R = 30.1, 19.55, 0.62
DISP_C = 1.35 + DISP_H / 2        # distance from the hinge to the display's centre
DISP_Z = 0.005                    # display plane below the hinge line, lid closed
FLOOR_Z = -1.24

UNIT = (WELL_W - 0.27) / 14.5     # one key unit
GAP = 0.27
ROW = (WELL_H - 0.27) / 6

# (label, secondary, width in units); rows from the top
ROWS = [
    [("esc", "", 1.5)] + [(f"F{i}", "", 1) for i in range(1, 13)] + [("id", "", 1)],
    [("`", "~", 1), ("1", "!", 1), ("2", "@", 1), ("3", "#", 1), ("4", "$", 1), ("5", "%", 1), ("6", "^", 1),
     ("7", "&", 1), ("8", "*", 1), ("9", "(", 1), ("0", ")", 1), ("-", "_", 1), ("=", "+", 1), ("delete", "", 1.5)],
    [("tab", "", 1.5)] + [(c, "", 1) for c in "QWERTYUIOP"] + [("[", "{", 1), ("]", "}", 1), ("\\", "|", 1)],
    [("caps lock", "", 1.75)] + [(c, "", 1) for c in "ASDFGHJKL"] + [(";", ":", 1), ("'", '"', 1), ("return", "", 1.75)],
    [("shift", "", 2.25)] + [(c, "", 1) for c in "ZXCVBNM"] + [(",", "<", 1), (".", ">", 1), ("/", "?", 1), ("shift", "", 2.25)],
    [("fn", "", 1), ("control", "⌃", 1), ("option", "⌥", 1), ("command", "⌘", 1.25), ("space", "", 5),
     ("command", "⌘", 1.25), ("option", "⌥", 1), ("◀", "", 1), ("▲▼", "", 1), ("▶", "", 1)],
]


def keys():
    """Yields (label, secondary, x0, y0, x1, y1) in deck coordinates, y0 < y1."""
    left = WELL_C[0] - WELL_W / 2 + 0.27 / 2
    top = WELL_C[1] + WELL_H / 2 - 0.27 / 2
    for r, row in enumerate(ROWS):
        x = left
        y1 = top - r * ROW - GAP / 2
        y0 = top - (r + 1) * ROW + GAP / 2
        for label, second, w in row:
            x0, x1 = x + GAP / 2, x + w * UNIT - GAP / 2
            mid = (y0 + y1) / 2
            if label == "▲▼":
                yield "▲", "", x0, mid + 0.03, x1, y1
                yield "▼", "", x0, y0, x1, mid - 0.03
            elif label in "◀▶":
                yield label, "", x0, y0, x1, mid - 0.03
            else:
                yield label, second, x0, y0, x1, y1
            x += w * UNIT


def lid_matrix(angle_deg: float):
    """4x4 row-major matrix taking lid-local points (closed pose, hinge at origin) to the world."""
    a = -math.radians(angle_deg)
    c, s = math.cos(a), math.sin(a)
    hx, hy, hz = HINGE
    return [[1, 0, 0, hx], [0, c, -s, hy], [0, s, c, hz], [0, 0, 0, 1]]


def display_corners(angle_deg: float):
    """World corners of the display: top left, top right, bottom right, bottom left, as the viewer sees them."""
    m = lid_matrix(angle_deg)
    pts = [(-DISP_W / 2, -(DISP_C + DISP_H / 2)), (DISP_W / 2, -(DISP_C + DISP_H / 2)),
           (DISP_W / 2, -(DISP_C - DISP_H / 2)), (-DISP_W / 2, -(DISP_C - DISP_H / 2))]
    out = []
    for x, y in pts:
        v = (x, y, DISP_Z, 1)
        out.append(tuple(sum(m[r][k] * v[k] for k in range(4)) for r in range(3)))
    return out


def pad_corners(margin: float = 0.0):
    """World corners of the pad (grown by `margin` cm): back left, back right, front right, front left."""
    cx, cy = PAD_C
    w, h = PAD_W / 2 + margin, PAD_H / 2 + margin
    return [(cx - w, cy + h, PAD_Z), (cx + w, cy + h, PAD_Z), (cx + w, cy - h, PAD_Z), (cx - w, cy - h, PAD_Z)]
