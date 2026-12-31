"""Third weapon: a vape pen, and a butterfly knife with a cartridge for a blade.

Both stand upright with the middle of the fist at the origin and the
mouthpiece on top. The parts of the knife that swing have their pivot at their
own origin; player/view/pen_view.gd puts them in place and uses PIVOT and TOP.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

PIVOT = 0.0083  # Each pivot is this far from the middle of the open knife.
TOP = 0.048  # And this high above the middle of the fist.
DEEP = 0.0080  # Half the depth of a handle.
SMALL = 0.80  # The knife's cartridge has to fit between the handles.


def upright(name, mat, rows, bevel=0.0005, sides=56, y=0.0):
    part = turned(name, mat, rows, sides=sides)
    stand_up(part, 0.0, y)
    return finish(part, bevel, 2, 30)


def knurled(name, z0, z1, r, teeth=44):
    """A dark ring with fine grooves to hold on to."""
    part = turned(name, "receiver", [(z0, r - 0.0006), (z0 + 0.0008, r), (z1 - 0.0008, r), (z1, r - 0.0006)], sides=teeth * 4)
    stand_up(part, 0.0, 0.0)
    for v in part.data.vertices:
        far = math.hypot(v.co.x, v.co.y)
        if far > r - 0.0002 and round(math.atan2(v.co.y, v.co.x) / math.tau * teeth * 4) % 4 < 2:
            v.co.x *= 1 - 0.0007 / far
            v.co.y *= 1 - 0.0007 / far
    return finish(part, 0)


def cartridge(z, scale=1.0):
    """Lists of parts by name, standing on z."""
    s = lambda rows: [(z + h * scale, r * scale) for h, r in rows]
    solid = [
        upright("Thread", "bright", s([(-0.001, 0.0070), (0.0, 0.0084), (0.011, 0.0084), (0.012, 0.0078)])),
        knurled("RingLow", z + 0.012 * scale, z + 0.021 * scale, 0.0112 * scale),
        upright("BandLow", "rubber", s([(0.021, 0.0100), (0.0212, 0.0106), (0.0236, 0.0106), (0.0238, 0.0100)]), 0.0002),
        upright("Post", "bright", s([(0.0225, 0.0024), (0.0775, 0.0024)]), 0, 24),
        upright("Coil", "bright", s([(0.0235, 0.0050), (0.0243, 0.0056), (0.036, 0.0056), (0.0375, 0.0036)]), 0.0003, 32),
        upright("BandHigh", "rubber", s([(0.0762, 0.0100), (0.0764, 0.0106), (0.0788, 0.0106), (0.079, 0.0100)]), 0.0002),
        knurled("RingHigh", z + 0.079 * scale, z + 0.088 * scale, 0.0112 * scale),
        upright("Mouthpiece", "receiver", s([(0.088, 0.0074), (0.089, 0.0082), (0.100, 0.0080), (0.128, 0.0074), (0.1315, 0.0066), (0.132, 0.0040)]), 0.0004),
    ]
    # Four windows in the coil, where the oil goes in.
    for i in range(4):
        a = math.tau * i / 4
        hole = turned("Inlet", "rubber", s([(0.0275, 0.0014), (0.0325, 0.0014)]), sides=16)
        stand_up(hole, 0.0, 0.0)
        hole.data.transform(Matrix.Translation((0.0049 * scale * math.cos(a), 0.0049 * scale * math.sin(a), 0)))
        solid.append(finish(hole, 0))
    oil = upright("Oil", "oil", s([(0.0238, 0.0092), (0.0242, 0.0097), (0.0690, 0.0097), (0.0698, 0.0093)]), 0)
    glass = upright("Glass", "penglass", s([(0.0236, 0.0103), (0.0238, 0.0106), (0.0762, 0.0106), (0.0764, 0.0103)]), 0)
    return solid, oil, glass


def shield(y0, y1, z0, z1, r):
    """Flat on the side of the cartridge, round at the other end."""
    half = (y1 - y0) / 2
    pts = [(y1, z1 - r), (y1 - r * 0.6, z1), (y0 + r * 0.6, z1), (y0, z1 - r)]
    for i in range(17):
        a = math.pi + math.pi * i / 16
        pts.append((y0 + half + half * math.cos(a), z0 + half + half * math.sin(a)))
    return pts


def store(name, objects):
    """Every part has its own origin, so each only shades itself."""
    for obj in objects:
        bake_openness([obj])
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    save(name, objects)
    write_scene(name, objects)


# --- The pen ---
reset()
solid, oil, glass = cartridge(0.066)
R = 0.0114
body = solid + [
    upright("Battery", "brushed", [(-0.0600, R - 0.0006), (-0.0594, R), (0.0648, R), (0.0660, R - 0.0010)], 0.0004, 72),
    upright("Seam", "rubber", [(-0.0612, R - 0.0008), (-0.0598, R - 0.0008)], 0, 72),
    upright("EndCap", "brushed", [(-0.0660, R - 0.0022), (-0.0652, R - 0.0006), (-0.0640, R), (-0.0612, R)], 0.0004, 72),
]
# The button faces +X, in a dark seat.
body.append(finish(prism("Seat", "rubber", shield(-0.0062, 0.0062, 0.0425, 0.0572, 0.0016), R - 0.0030, R - 0.0004), 0.0002, 2))
button = finish(prism("Button", "bright", shield(-0.0052, 0.0052, 0.0435, 0.0562, 0.0014), R - 0.0020, R + 0.0010), 0.0005, 3)
light = finish(prism("Light", "penlight", shield(-0.0066, 0.0066, 0.0421, 0.0576, 0.0018), R - 0.0030, R - 0.0001), 0)
store("pen", [join("Body", body), oil, glass, join("Button", [button]), light])


# --- The butterfly knife ---

def handle(name, side):
    """Hangs down from its pivot at the origin. The channel is open towards side."""
    length, wide, thick = 0.128, 0.0116, 0.0024
    outline = [(-DEEP, 0.0065, 0.004), (DEEP, 0.0065, 0.004), (DEEP * 0.92, -0.050, 0.03), (DEEP, -length, 0.006), (-DEEP, -length, 0.006), (-DEEP * 0.92, -0.050, 0.03)]
    parts = []
    for s in (1, -1):
        plate = prism("Plate", "brushed", outline, min(s * wide, s * (wide - thick)), max(s * wide, s * (wide - thick)))
        holes = []
        for z in (-0.036, -0.060, -0.084, -0.108):
            oval = [(0.0036 * math.cos(math.tau * k / 40), z + 0.0082 * math.sin(math.tau * k / 40)) for k in range(40)]
            holes.append(prism("Hole", "brushed", oval, -0.03, 0.03))
        parts.append(finish(cut(plate, *holes), 0.0006, 2))
        parts.append(finish(turned("Pin", "bright", [(s * (wide - 0.001), 0.0040), (s * (wide + 0.0010), 0.0040), (s * (wide + 0.0014), 0.0032)], (0, 0), "X", 32), 0.0002, 2))
        parts.append(finish(turned("PinHole", "rubber", [(s * (wide + 0.0010), 0.0016), (s * (wide + 0.00145), 0.0016)], (0, 0), "X", 6), 0))
    # The back of the channel, dark like the rings of the cartridge.
    back = -side * (DEEP - 0.0012)
    parts.append(finish(prism("Spine", "receiver", rect(back - 0.0011, back + 0.0011, -length + 0.004, -0.012, 0.0005), -wide + thick * 0.8, wide - thick * 0.8), 0.0003, 2))
    parts.append(finish(prism("Foot", "receiver", rect(-DEEP + 0.0008, DEEP - 0.0008, -length + 0.0006, -length + 0.0070, 0.002), -wide + thick * 0.8, wide - thick * 0.8), 0.0004, 2))
    return parts


reset()
solid, oil, glass = cartridge(0.016, SMALL)
blade = solid + [
    # The tang holds both pivots, one PIVOT to each side of the middle.
    finish(prism("Tang", "receiver", [(-0.0145, -0.0045, 0.004), (0.0145, -0.0045, 0.004), (0.0135, 0.0095, 0.003), (0.0074, 0.0165, 0.002),
                                    (-0.0074, 0.0165, 0.002), (-0.0135, 0.0095, 0.003)], -0.0085, 0.0085), 0.0008),
]
# The blade turns around the pivot at +PIVOT, so that one becomes its origin.
for part in blade + [oil, glass]:
    part.data.transform(Matrix.Translation((0, -PIVOT, 0)))
fixed = handle("Handle", 1)
for s in (1, -1):
    fixed.append(finish(prism("Seat", "rubber", shield(-0.0048, 0.0048, -0.0215, -0.0085, 0.0014), min(s * 0.0106, s * 0.0121), max(s * 0.0106, s * 0.0121)), 0.0002, 2))
button = [finish(prism("Button", "bright", shield(-0.0040, 0.0040, -0.0207, -0.0093, 0.0012), min(s * 0.0110, s * 0.0131), max(s * 0.0110, s * 0.0131)), 0.0004, 3) for s in (1, -1)]
light = [finish(prism("Light", "penlight", shield(-0.0053, 0.0053, -0.0220, -0.0080, 0.0016), min(s * 0.0106, s * 0.0124), max(s * 0.0106, s * 0.0124)), 0) for s in (1, -1)]
swinging = handle("Swinging", -1)
swinging.append(finish(prism("Latch", "bright", [(-0.0030, -0.127, 0.001), (0.0030, -0.127, 0.001), (0.0024, -0.139, 0.001), (0.0060, -0.1415, 0.001), (0.0060, -0.1445, 0.001),
                                              (-0.0060, -0.1445, 0.001), (-0.0060, -0.1415, 0.001), (-0.0024, -0.139, 0.001)], -0.0030, 0.0030), 0.0005, 2))
store("butterfly", [join("Handle", fixed), join("Swinging", swinging), join("Blade", blade), oil, glass, join("Button", button), join("Light", light)])
