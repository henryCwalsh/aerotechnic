"""The dagger for the melee key: a double-edged blade of 18 cm with a groove down
the middle, a steel crossguard and a handle wrapped in leather.

The handle has the shape and place of the katana's, so the hand that was closed
around that one fits here too. The guard sits at the origin, the blade points up
and one edge faces forward.
    blender -b --factory-startup -P art/dagger.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

BLADE = 0.182
START = 0.004
WIDTH = 0.0150  # Half of it, at the guard.
THICK = 0.0031
HANDLE = 0.262  # The katana's, whose waist this follows.
BOTTOM = -0.134


def lean(z):
    """The katana's handle is not quite straight."""
    return 0.02 * z - z * z / (2 * 0.71 ** 2 / (8 * 0.016))


def oval(angle, x, y, power=2.3):
    c, s = math.cos(angle), math.sin(angle)
    return (x * math.copysign(abs(c) ** (2 / power), c), y * math.copysign(abs(s) ** (2 / power), s))


def blade():
    # From one edge to the other: share of the width, share of the thickness
    # with the groove and without.
    half = [(0.0, 0.42, 1.0), (0.07, 0.45, 0.965), (0.14, 0.56, 0.93), (0.19, 0.74, 0.905), (0.225, 0.885, 0.885), (0.26, 0.868, 0.868)]
    half += [(0.26 + 0.74 * i / 7, max(0.868 * (1 - i / 7), 0.03), max(0.868 * (1 - i / 7), 0.03)) for i in range(1, 8)]
    side = [(-f, a, b) for f, a, b in reversed(half)] + half[1:]
    ring = [(f, a, b, 1) for f, a, b in side] + [(f, a, b, -1) for f, a, b in reversed(side)]
    verts, uvs = [], []
    stations = [i / 60 for i in range(54)] + [0.9 + 0.1 * (i / 16) for i in range(17)]
    for s in stations:
        # Nearly straight, then a long point.
        width = WIDTH * (1 - 0.16 * s) * max(1 - max(0.0, (s - 0.52) / 0.48) ** 2.1, 0.006)
        thick = THICK * (1 - 0.30 * s) * max(1 - max(0.0, (s - 0.80) / 0.20) ** 2.0, 0.03)
        groove = 1 - min(1, max(0, (s - 0.56) / 0.12))
        groove = groove * groove * (3 - 2 * groove)
        for f, a, b, way in ring:
            verts.append((way * thick * (a * groove + b * (1 - groove)), f * width, START + s * BLADE))
            # Only the plain part of the katana's steel, without its wavy line.
            uvs.append((0.04 + s * 0.24, 0.36 + 0.12 * abs(f)))
    faces = [tuple(reversed(f)) for f in grid_faces(len(stations), len(ring))]
    obj = mesh_object("Blade", verts, faces, "steel", uvs)
    smooth(obj, 11)
    return obj


def lathe(name, mat, rows, sides=48, power=2.3, tile=1.0, wrap=None, caps=(False, False)):
    """Stacks ovals: rows of (z, half x, half y), from top to bottom."""
    verts, uvs, length = [], [], 0.0
    for i, (z, hx, hy) in enumerate(rows):
        length += math.dist(rows[i], rows[i - 1]) if i else 0.0
        for k in range(sides + 1):
            deep = wrap(z, k / sides) if wrap else 0.0
            x, y = oval(k / sides * math.tau, hx - deep, hy - deep, power)
            verts.append((x, lean(z) + y, z))
            uvs.append((length * tile, k / sides * 0.1 * tile))
    faces = [tuple(reversed(f)) for f in grid_faces(len(rows), sides + 1)]
    for wanted, row in zip(caps, (0, len(rows) - 1)):
        if wanted:
            face = [row * (sides + 1) + k for k in range(sides)]
            faces.append(tuple(face if row == 0 else reversed(face)))
    obj = mesh_object(name, verts, faces, mat, uvs)
    smooth(obj, 38)
    return obj


def drum(z0, z1, hx, hy, r, steps=4):
    """A short piece with round rims."""
    rows = [(z0 - r * (1 - math.cos(a)), hx - r * (1 - math.sin(a)), hy - r * (1 - math.sin(a)))
            for a in (math.pi / 2 * i / steps for i in range(steps + 1))]
    return rows + [(z1 + r * (1 - math.sin(a)), hx - r * (1 - math.cos(a)), hy - r * (1 - math.cos(a)))
                   for a in (math.pi / 2 * i / steps for i in range(steps + 1))]


def guard():
    """A bar across, thicker at the ends, which reach a little towards the blade."""
    verts, uvs, cols = [], [], 24
    stations = [-1 + 2 * i / 48 for i in range(49)]
    stations = [-1.0] + [math.copysign(1 - (1 - abs(s)) ** 1.25, s) for s in stations[1:-1]] + [1.0]
    for s in stations:
        far = abs(s)
        close = math.sqrt(max(0.0, 1 - max(0.0, (far - 0.88) / 0.12) ** 2))  # Round ends.
        half_x = (0.0098 - 0.0045 * far + 0.0030 * max(0, far - 0.6) / 0.4) * max(close, 0.02)
        half_z = (0.0040 + 0.0016 * max(0, far - 0.55) / 0.45) * max(close, 0.02)
        for k in range(cols + 1):
            x, z = oval(k / cols * math.tau, half_x, half_z, 3.0)
            verts.append((x, s * 0.040, 0.0005 + 0.0075 * far ** 2.4 + z))
            uvs.append((s * 0.45, k / cols * 0.4))
    obj = mesh_object("Guard", verts, grid_faces(len(stations), cols + 1), "iron", uvs)
    smooth(obj, 50)
    return obj


def handle():
    top, low = -0.0035, -0.0175
    parts = [lathe("Ferrule", "iron", drum(top, low, 0.0148, 0.0206, 0.0014), tile=9),
             lathe("Line", "brass", drum(-0.0118, -0.0140, 0.0152, 0.0210, 0.0005), tile=9)]
    rows = []
    for i in range(121):
        z = low + 0.001 + (BOTTOM - low - 0.001) * i / 120
        t = (-0.0169 - z) / (HANDLE - 0.0169)
        size = (1 - 0.075 * math.sin(math.pi * min(1, max(0, t) * 1.02)) ** 1.2) * (1 + 0.02 * t)
        rows.append((z, 0.0141 * size, 0.0198 * size))

    def strap(z, around):
        # A strip wound around in a spiral, with a narrow gap between the turns.
        at = (z / 0.0086 + around) % 1.0
        return 0.0009 * max(0.0, abs(at - 0.5) * 2 - 0.62) / 0.38

    parts.append(lathe("Strap", "leather", rows, tile=14, wrap=strap))
    parts.append(lathe("Collar", "brass", drum(BOTTOM + 0.001, BOTTOM - 0.0022, 0.0147, 0.0206, 0.0005), tile=9))
    end = [(BOTTOM - 0.0020, 0.0125, 0.0180), (BOTTOM - 0.0045, 0.0130, 0.0186)]
    for i in range(13):
        a = math.pi * (0.16 + 0.84 * i / 12)
        end.append((BOTTOM - 0.0145 + 0.0108 * math.cos(a), max(0.0158 * math.sin(a) ** 0.75, 0.0006), max(0.0206 * math.sin(a) ** 0.75, 0.0006)))
    parts.append(lathe("Pommel", "iron", end, tile=9, caps=(False, True)))
    return parts


reset()
save("dagger", [join("Dagger", [blade(), guard()] + handle())])
