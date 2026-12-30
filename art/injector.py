"""Speed shot: an auto-injector for the left fist.

It stands upright around the origin: needle down, plunger up at the thumb.
The middle is as thick as the pistol grip, so the closed hand fits it.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

THICK = 1.30  # The body is deeper than it is wide, like the grip.


def upright(name, mat, rows, bevel=0.0007, deep=THICK, sides=48):
    """Lathe part from rows of (height, radius), in metres."""
    part = turned(name, mat, rows, sides=sides)
    stand_up(part, 0.0, 0.0)
    for v in part.data.vertices:
        v.co.y *= deep
    return finish(part, bevel, 2, 30)


reset()
body = [
    upright("Handle", "polymer", [(-0.052, 0.0135), (-0.050, 0.0150), (0.040, 0.0150), (0.043, 0.0138)]),
    upright("Collar", "bright", [(-0.064, 0.0120), (-0.062, 0.0142), (-0.052, 0.0142), (-0.051, 0.0130)]),
    upright("Stripe", "bead", [(-0.0715, 0.0098), (-0.0700, 0.0126), (-0.0640, 0.0132), (-0.0635, 0.0120)]),
    upright("Nose", "polymer", [(-0.088, 0.0040), (-0.086, 0.0062), (-0.074, 0.0108), (-0.0710, 0.0108)]),
    upright("Needle", "bright", [(-0.114, 0.0003), (-0.108, 0.0010), (-0.087, 0.0010)], 0, 1.0, 16),
    upright("Seat", "bright", [(0.042, 0.0142), (0.043, 0.0150), (0.049, 0.0150), (0.050, 0.0142)]),
    upright("Cap", "bright", [(0.090, 0.0136), (0.091, 0.0146), (0.097, 0.0146), (0.098, 0.0128)]),
]
# Four posts hold the cap and protect the glass.
for i in range(4):
    a = math.tau * (i + 0.5) / 4
    post = turned("Post", "polymer", [(0.048, 0.0014), (0.092, 0.0014)], sides=12)
    stand_up(post, 0.0, 0.0)
    post.data.transform(Matrix.Translation((0.0128 * math.cos(a), 0.0128 * THICK * math.sin(a), 0)))
    body.append(finish(post, 0))
# Ribs so the handle does not slip.
for side in (1, -1):
    for i in range(5):
        z = -0.040 + i * 0.0045
        body.append(finish(prism("Rib", "polymer", rect(-0.009, 0.009, z, z + 0.0022, 0.0008),
                                 min(side * 0.0125, side * 0.0158), max(side * 0.0125, side * 0.0158)), 0.0003, 2))
parts = [
    join("Body", body),
    upright("Glass", "glass", [(0.049, 0.0112), (0.050, 0.0116), (0.090, 0.0116), (0.091, 0.0112)], 0),
    # Stands on z = 0 so that it can be squeezed from above.
    upright("Fluid", "fluid", [(0.0, 0.0096), (0.0005, 0.0100), (0.0385, 0.0100), (0.039, 0.0096)], 0),
    join("Plunger", [
        upright("Rod", "bright", [(-0.030, 0.0030), (0.022, 0.0030)], 0, 1.0, 20),
        upright("Button", "bead", [(0.019, 0.0095), (0.020, 0.0108), (0.025, 0.0108), (0.027, 0.0090)], 0.0006)]),
]
save_gun("injector", parts)
