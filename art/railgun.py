"""Original railgun: two long rails with an open gap, five coils that light up
one after the other while it charges, a capacitor bank in a heavy receiver and a
finned accumulator in the stock.

The origin is at the top of the grip, forward is +Y. The grip, the trigger and the
section of the fore-end are those of the sniper rifle, so its fitted hands fit.

  bore and muzzle     (0, 0.768, 0.082)
  eye                 0.160 high (SIGHT_Z), the lens is at y 0.052
  right hand          the grip every gun has, see grip_parts()
  left hand           below the fore-end, around y 0.326, z 0.054
  end of the stock    (0, -0.304, 0.030)
  reload              the cell is held at CELL, its own origin, and drops out along -Z.
                      The lever turns around LEVER, up to 55 degrees back (+X in Godot), and its
                      knob is KNOB.
  charge              the instance shader parameter `charge`, 0 to 1, of Coils and Glow
  in Godot            (x, y, z) here is (x, z, -y) there

Vertex colour: red = worn edge, green = how open the surface is to light, and on the
parts that glow blue = when they light up, from 0 at the back to 1 at the front, and
alpha = 0 on the dark glass of the gauge.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

BORE_Z = 0.0820
SIGHT_Z = 0.1600
MUZZLE = 0.768
FRONT = 0.212
GAP = 0.0150  # Half of the space between the rails.
COILS = [0.250 + 0.062 * i for i in range(5)]
GLASS = 2.0  # Added to the order of what is dark glass at rest, not copper.
CELL = (0.0, 0.1315, -0.0700)
LEVER = (-0.0265, 0.1760, 0.0580)
KNOB = (-0.0430, 0.1760, 0.0890)


def between(side, a, b):
    return min(side * a, side * b), max(side * a, side * b)


def around_bore(way, outline):
    """Outline given as (x, distance from the bore), above it or below it."""
    return [(p[0], BORE_Z + way * p[1], *p[2:]) for p in outline]


def both(half):
    """Mirrors the right half of a section, listed from the bottom to the top."""
    return half + [(-p[0], *p[1:]) for p in reversed(half)]


def hose(name, mat, points, radius, sides=20, steps=8, ribs=0.0):
    """A soft cable through these points. ribs is the length of one ridge."""
    pts = [Vector(p) for p in points]
    pts = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    line = []
    for i in range(1, len(pts) - 2):
        a, b, c, d = pts[i - 1:i + 3]
        for k in range(steps):
            t = k / steps
            line.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    line.append(pts[-2])
    if ribs:
        # Even steps, four to a ridge.
        fine, need = [line[0]], ribs / 4
        for a, b in zip(line, line[1:]):
            while (b - fine[-1]).length > need:
                fine.append(fine[-1] + (b - fine[-1]).normalized() * need)
        line = fine
    verts = []
    side = Vector((0, 0, 1))
    for i, p in enumerate(line):
        way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        side = (side - way * side.dot(way)).normalized()
        up = way.cross(side)
        r = radius * (1.0 if not ribs else (1.0, 1.0, 0.84, 0.84)[i % 4])
        verts += [p + (side * math.cos(k / sides * math.tau) + up * math.sin(k / sides * math.tau)) * r for k in range(sides)]
    faces = grid_faces(len(line), sides, closed=True)
    faces += [tuple(reversed(range(sides))), tuple((len(line) - 1) * sides + k for k in range(sides))]
    obj = mesh_object(name, verts, faces, mat)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return finish(obj, 0)


def rails():
    """An upper and a lower rail, the same distance from the bore."""
    parts = []
    for way in (1, -1):
        def z(d):
            return BORE_Z + way * d
        rail = section("Rail", "brushed", around_bore(way, both([(0.0132, GAP + 0.0035), (0.0132, GAP + 0.0130), (0.0085, GAP + 0.0180)])), 0.200, 0.722)
        # Long grooves along the open end.
        tools = [prism("t", "brushed", slot(y0, y1, z(GAP + 0.0084), 0.0021), *between(side, 0.0116, 0.03)) for side in (1, -1) for y0, y1 in ((0.542, 0.606), (0.638, 0.702))]
        parts.append(finish(cut(rail, *tools), 0.0008, 2))
        # Sleeve in the middle of the open end.
        parts.append(finish(section("Sleeve", "steel", around_bore(way, both([(0.0146, GAP + 0.0025), (0.0146, GAP + 0.0135), (0.0092, GAP + 0.0195)])), 0.6120, 0.6320), 0.0010, 2))
        # Heavy shoe at the muzzle.
        shoe = section("Shoe", "steel", around_bore(way, both([(0.0155, GAP + 0.0025, 0.001), (0.0155, GAP + 0.0145), (0.0095, GAP + 0.0215)])), 0.712, MUZZLE)
        tools = [prism("t", "steel", [(0.742, z(0.0420)), (0.780, z(0.0420)), (0.780, z(GAP + 0.0070))], -0.03, 0.03)]
        tools += [prism("t", "steel", [(y, z(0.0215), 0.001), (y + 0.0050, z(0.0215), 0.001), (y + 0.0085, z(0.0310), 0.001), (y + 0.0035, z(0.0310), 0.001)],
                        *between(side, 0.0135, 0.03)) for side in (1, -1) for y in (0.7180, 0.7275, 0.7370)]
        parts.append(finish(cut(shoe, *tools), 0.0009, 2))
    return parts


def frames():
    """Two plates hold each coil and keep the rails apart."""
    parts = []
    for y in COILS:
        for y0, y1 in ((y - 0.0140, y - 0.0088), (y + 0.0088, y + 0.0140)):
            plate = section("Plate", "receiver", both([(0.0255, 0.0560), (0.0262, 0.0640), (0.0262, 0.1070), (0.0165, 0.1240)]), y0, y1)
            parts.append(finish(cut(plate, section("t", "receiver", rect(-0.0165, 0.0165, BORE_Z - 0.0170, BORE_Z + 0.0170, 0.002), y0 - 0.01, y1 + 0.01)), 0.0009, 2))
        for side in (1, -1):
            # A bolt through both plates.
            parts.append(finish(turned("Bolt", "steel", [(y - 0.0162, 0.0024), (y + 0.0162, 0.0024)], (side * 0.0214, 0.1050), sides=6), 0.0004, 1))
    return parts


def coils():
    """The copper windings. Every turn is a loop around both rails."""
    parts = []
    for i, y in enumerate(COILS):
        for k in range(4):
            c = y + (k - 1.5) * 0.0042
            turn = section("Turn", "charge", both([(0.0232, 0.0560), (0.0240, 0.0660), (0.0240, 0.1060), (0.0155, 0.1212)]), c - 0.0020, c + 0.0020)
            turn = finish(cut(turn, section("t", "charge", rect(-0.0165, 0.0165, BORE_Z - 0.0170, BORE_Z + 0.0170), c - 0.01, c + 0.01)), 0.0018, 3)
            parts.append(lit(turn, moment(y)))
    # Charge gauge that faces the shooter.
    for k in range(5):
        x = (k - 2) * 0.0050
        bar = section("Bar", "charge", rect(x - 0.0018, x + 0.0018, 0, 0.0014, 0.0004), -0.0060, 0.0060)
        bar.data.transform(Matrix.Translation((0, -0.0585, 0.1212)) @ Matrix.Rotation(math.radians(20), 4, "X"))
        parts.append(lit(finish(bar, 0.0003, 1), GLASS + k / 4))
    return join("Coils", parts)


def glow():
    """The inner faces of the rails, and the light between them."""
    parts = []
    rows = 24
    for way in (1, -1):
        z0, z1 = sorted((BORE_Z + way * GAP, BORE_Z + way * (GAP + 0.0045)))
        strip = section("Face", "charge", rect(-0.0075, 0.0075, z0, z1), 0.2220, MUZZLE - 0.004)
        # Cut across, so that the light can run along it.
        bm = bmesh.new()
        bm.from_mesh(strip.data)
        for i in range(1, rows):
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0.222 + (MUZZLE - 0.226) * i / rows, 0), plane_no=(0, 1, 0))
        bm.to_mesh(strip.data)
        bm.free()
        parts.append(lit(finish(strip, 0.0008, 2)))
    y0, y1 = 0.2240, MUZZLE - 0.006
    verts = [(0, y0 + (y1 - y0) * i / rows, BORE_Z + way * GAP) for i in range(rows + 1) for way in (-1, 1)]
    sheet = finish(mesh_object("Arc", verts, grid_faces(rows + 1, 2), "arc"), 0)
    parts.append(lit(sheet))
    return join("Glow", parts)


def moment(y):
    """When this place lights up. The open end follows quickly after the last coil."""
    if y < COILS[-1]:
        return max(0.0, (y - COILS[0]) / (COILS[-1] - COILS[0])) * 0.85
    return min(1.0, 0.85 + 0.15 * (y - COILS[-1]) / (MUZZLE - 0.004 - COILS[-1]))


def lit(obj, order=None):
    """Remembers when each corner lights up: all at one moment, or by its place."""
    layer = obj.data.attributes.new("Order", "FLOAT", "POINT")
    for v in obj.data.vertices:
        layer.data[v.index].value = moment(v.co.y) if order is None else order
    return obj


def fore_end():
    """The same section as the sniper rifle's, so the same left hand holds it."""
    parts = []
    outline = both([(0.0170, 0.0270, 0.004), (0.0268, 0.0400, 0.006), (0.0268, 0.0640, 0.002), (0.0245, 0.0668, 0.001)])
    fore = section("ForeEnd", "slate", outline, FRONT - 0.001, 0.470)
    tools = [section("t", "slate", rect(-0.0137, 0.0137, 0.0490, 0.08), 0.20, 0.50),
             prism("t", "slate", [(0.448, 0.02), (0.49, 0.02), (0.49, 0.050)], -0.04, 0.04)]
    for side in (1, -1):
        tools += [prism("t", "slate", slot(y, y + 0.032, 0.0520, 0.0036), *between(side, 0.0228, 0.04)) for y in [0.236 + i * 0.046 for i in range(5)]]
    parts.append(finish(cut(fore, *tools), 0.0012))
    for side in (1, -1):
        for y in (0.2245, 0.4630):
            parts.append(screw(side * 0.0266, y, 0.0520, 0.0030, side))
        for i in range(18):
            y = 0.254 + i * 0.0092
            rib = prism("Rib", "rubber", rect(y, y + 0.0052, -0.0011, 0.0011, 0.0007), -0.0050, 0.0050)
            normal = Vector((side * 0.0130, 0, -0.0098)).normalized()
            turn = Vector((0, 0, 1)).rotation_difference(normal).to_matrix().to_4x4()
            rib.data.transform(Matrix.Translation(Vector((side * 0.0219, 0, 0.0335))) @ turn)
            parts.append(finish(rib, 0.0004, 2))
    # Stop in front of the hand.
    stop = prism("Stop", "polymer", [(0.424, 0.0300, 0.002), (0.456, 0.0300, 0.002), (0.462, 0.0060, 0.006), (0.448, 0.0020, 0.006), (0.436, 0.0180, 0.014)], -0.0125, 0.0125)
    parts.append(finish(stop, 0.0022, 3))
    # Slim beam under the last coils.
    beam = prism("Beam", "slate", [(0.460, 0.0640), (0.528, 0.0640), (0.528, 0.0520, 0.003), (0.508, 0.0400, 0.006), (0.460, 0.0360, 0.002)], -0.0225, 0.0225)
    tools = [section("t", "slate", rect(-0.0137, 0.0137, 0.0490, 0.08), 0.45, 0.64)]
    tools += [prism("t", "slate", [(y, 0.0440, 0.002), (y + 0.022, 0.0440, 0.002), (y + 0.029, 0.0560, 0.002), (y + 0.007, 0.0560, 0.002)], *between(side, 0.0195, 0.03))
              for y in (0.482,) for side in (1, -1)]
    parts.append(finish(cut(beam, *tools), 0.0011, 2))
    return parts


def receiver():
    parts = []
    outline = both([(0.0235, 0.0420), (0.0265, 0.0470), (0.0265, 0.0970), (0.0175, 0.1150)])
    upper = section("Upper", "receiver", outline, -0.078, FRONT)
    tools = []
    for side in (1, -1):
        # Bay for the capacitors, and slanted vents behind it.
        tools.append(prism("t", "receiver", rect(0.0180, 0.1340, 0.0530, 0.0930, 0.003), *between(side, 0.0070, 0.04)))
        tools += [prism("t", "receiver", [(y, 0.0560, 0.0015), (y + 0.0055, 0.0560, 0.0015), (y + 0.0165, 0.0900, 0.0015), (y + 0.0110, 0.0900, 0.0015)],
                        *between(side, 0.0205, 0.04)) for y in [-0.0660 + i * 0.0125 for i in range(5)]]
    parts.append(finish(cut(upper, *tools), 0.0013))
    lower = prism("Lower", "slate", [
        (-0.076, 0.0440, 0.002), (-0.076, 0.010, 0.010), (-0.048, 0.000, 0.004), (0.086, 0.000, 0.004), (0.094, -0.026, 0.004), (0.168, -0.026, 0.004),
        (0.180, 0.014, 0.014), (FRONT, 0.026, 0.006), (FRONT, 0.0440, 0.002)], -0.0225, 0.0225)
    lower = cut(lower,
                prism("t", "slate", rect(0.1005, 0.1615, -0.05, 0.030, 0.003), -0.0135, 0.0135),
                prism("t", "slate", rect(0.028, 0.066, -0.01, 0.02, 0.002), -0.006, 0.006),
                *[prism("t", "slate", [(0.104, -0.016, 0.003), (0.160, -0.016, 0.003), (0.168, 0.016, 0.004), (0.112, 0.016, 0.004)],
                        *between(side, 0.0212, 0.03)) for side in (1, -1)],
                *[prism("t", "slate", rect(0.0060, 0.0880, 0.0200, 0.0340, 0.004), *between(side, 0.0212, 0.03)) for side in (1, -1)])
    parts.append(finish(lower, 0.0013))
    lip = prism("Lip", "slate", rect(0.0905, 0.1715, -0.0310, -0.0245, 0.002), -0.0242, 0.0242)
    parts.append(finish(cut(lip, prism("t", "slate", rect(0.1005, 0.1615, -0.05, 0.0, 0.003), -0.0135, 0.0135)), 0.0012))
    parts.append(finish(prism("Paddle", "steel", [(0.0905, -0.006, 0.002), (0.0965, -0.006, 0.002), (0.0945, -0.036, 0.002), (0.0890, -0.036, 0.002)], -0.0070, 0.0070), 0.0008, 2))
    # Collar where the rails leave the receiver.
    collar = section("Collar", "steel", both([(0.0200, 0.0245), (0.0290, 0.0370), (0.0290, 0.0990), (0.0185, 0.1195)]), 0.2060, 0.2240)
    parts.append(finish(cut(collar, section("t", "steel", rect(-0.0150, 0.0150, BORE_Z - 0.0170, BORE_Z + 0.0170, 0.002), 0.2150, 0.23)), 0.0014, 2))

    for side in (1, -1):
        # Five capacitors, each with a dark sleeve and a coloured ring.
        for i in range(5):
            y = 0.0300 + i * 0.0230
            can = turned("Can", "brushed", [(0.0532, 0.0098), (0.0545, 0.0105), (0.0600, 0.0105), (0.0606, 0.0100), (0.0640, 0.0100)], sides=28)
            parts.append(finish(stand_up(can, side * 0.0150, y), 0.0004, 1))
            parts.append(finish(stand_up(turned("Sleeve", "polymer", [(0.0632, 0.0106), (0.0830, 0.0106)], sides=28), side * 0.0150, y), 0.0004, 1))
            parts.append(finish(stand_up(turned("Ring", "bead", [(0.0828, 0.0103), (0.0850, 0.0103)], sides=28), side * 0.0150, y), 0))
            parts.append(finish(stand_up(turned("CanTop", "brushed", [(0.0848, 0.0106), (0.0915, 0.0106), (0.0928, 0.0098)], sides=28), side * 0.0150, y), 0.0004, 1))
        # Strap that holds them.
        parts.append(finish(prism("Strap", "steel", rect(0.0120, 0.1400, 0.0695, 0.0765, 0.001), *between(side, 0.0252, 0.0280)), 0.0007, 2))
        for y in (0.0150, 0.1370):
            parts.append(screw(side * 0.0280, y, 0.0730, 0.0026, side))
        for y, z in ((-0.0660, 0.0290), (0.1960, 0.0350)):
            parts.append(screw(side * 0.0225, y, z, 0.0042, side))
        parts.append(finish(turned("Safety", "steel", [(side * 0.0205, 0.0046), (side * 0.0262, 0.0046)], (-0.030, 0.020), "X", 32), 0.0006, 2))
    return parts


def top():
    """Rail for the sight, cooling fins in front of it and the gauge behind it."""
    parts = [finish(section("SightRail", "receiver", both([(0.0100, 0.1130), (0.0085, 0.1185)]), -0.030, 0.0900), 0.0004, 2)]
    for i in range(12):
        y = -0.029 + i * 0.01
        parts.append(finish(section("Tooth", "receiver", both([(0.0080, 0.1180), (0.0106, 0.1205), (0.0106, 0.1217), (0.0088, 0.1235)]), y, y + 0.0052), 0.0004, 2))
    parts.append(finish(section("FinBase", "steel", rect(-0.0140, 0.0140, 0.1130, 0.1165), 0.0980, 0.2020), 0.0006, 1))
    for i in range(7):
        x = (i - 3) * 0.0042
        parts.append(finish(prism("Fin", "steel", [(0.1000, 0.1150), (0.2000, 0.1150), (0.1960, 0.1235, 0.002), (0.1060, 0.1235, 0.002)], x - 0.0008, x + 0.0008), 0.0003, 1))
    parts.append(finish(prism("Gauge", "polymer", [(-0.0740, 0.1130), (-0.0360, 0.1130), (-0.0360, 0.1245, 0.002), (-0.0480, 0.1262, 0.002), (-0.0740, 0.1168, 0.001)], -0.0150, 0.0150), 0.0009, 2))
    return parts


def sight():
    """Small hooded sight. The middle of its window is SIGHT_Z high."""
    parts = []
    low = SIGHT_Z - 0.0130
    foot = section("SightFoot", "receiver", both([(0.0148, 0.1190, 0.002), (0.0148, 0.1262, 0.002), (0.0095, 0.1310, 0.003), (0.0110, low)]), 0.0245, 0.0650)
    parts.append(finish(cut(foot, prism("t", "receiver", rect(0.0330, 0.0565, 0.1275, low - 0.0060, 0.003), -0.03, 0.03)), 0.0009, 2))
    def ring(x, z, r):
        return [(-x, SIGHT_Z - z, r), (x, SIGHT_Z - z, r), (x, SIGHT_Z + z, r), (-x, SIGHT_Z + z, r)]
    top = SIGHT_Z + 0.0160
    hood = section("Hood", "receiver", both([(0.0150, low - 0.0045), (0.0196, low), (0.0196, SIGHT_Z + 0.0105), (0.0142, top)]), 0.0220, 0.0680)
    hood = cut(hood, prism("t", "receiver", [(0.0, low - 0.010), (0.0215, low - 0.010), (0.0370, 0.20), (0.0, 0.20)], -0.04, 0.04),
               *[prism("t", "receiver", [(0.0420, SIGHT_Z - 0.0060, 0.002), (0.0540, SIGHT_Z - 0.0060, 0.002), (0.0580, SIGHT_Z + 0.0060, 0.002), (0.0460, SIGHT_Z + 0.0060, 0.002)],
                       *between(side, 0.0184, 0.03)) for side in (1, -1)])
    hood = cut(hood, section("t", "receiver", ring(0.0168, 0.0130, 0.004), 0.0, 0.09))
    parts.append(finish(hood, 0.0010, 2))
    parts.append(finish(turned("Dial", "steel", [(0.0100, 0.0050), (0.0150, 0.0050)], (0.0448, low - 0.0070), "X", 16), 0.0006, 2))
    for y in (0.0300, 0.0595):
        parts.append(screw(-0.0148, y, 0.1226, 0.0030, -1))
    return parts


def lens():
    glass = section("Glass", "lens", [(-0.0170, SIGHT_Z - 0.0132, 0.004), (0.0170, SIGHT_Z - 0.0132, 0.004), (0.0170, SIGHT_Z + 0.0132, 0.004), (-0.0170, SIGHT_Z + 0.0132, 0.004)], 0.0520, 0.0530)
    return join("Lens", [finish(glass, 0)])


def stock():
    """A finned accumulator in front of the shoulder piece, with a strut below."""
    parts = []
    z = 0.0660
    rows = [(-0.0740, 0.0215), (-0.0880, 0.0215), (-0.0885, 0.0190)]
    for i in range(10):
        y = -0.0920 - i * 0.0088
        rows += [(y, 0.0190), (y - 0.0006, 0.0248), (y - 0.0040, 0.0248), (y - 0.0046, 0.0190)]
    rows += [(-0.1810, 0.0190), (-0.1815, 0.0232), (-0.2050, 0.0232)]
    parts.append(finish(turned("Accumulator", "steel", rows[::-1], (0, z), sides=48), 0.0005, 1))
    frame = prism("Stock", "slate", [
        (-0.1980, 0.0880, 0.004), (-0.2860, 0.0880, 0.004), (-0.2900, -0.0400, 0.006), (-0.2620, -0.0460, 0.010), (-0.2140, -0.0160, 0.020), (-0.1600, 0.0120, 0.030),
        (-0.0940, 0.0130, 0.010), (-0.0700, 0.0080, 0.004), (-0.0700, 0.0330), (-0.1780, 0.0330, 0.012), (-0.1980, 0.0480, 0.012)], -0.0175, 0.0175)
    tools = [prism("t", "slate", [(-0.2200, 0.0260, 0.006), (-0.2640, 0.0260, 0.006), (-0.2660, -0.0220, 0.006), (-0.2580, -0.0230, 0.006), (-0.2200, 0.0000, 0.010)], -0.03, 0.03)]
    for side in (1, -1):
        tools += [prism("t", "slate", [(y, 0.0420, 0.0015), (y + 0.0055, 0.0420, 0.0015), (y + 0.0125, 0.0700, 0.0015), (y + 0.0070, 0.0700, 0.0015)], *between(side, 0.0140, 0.03))
                  for y in [-0.2740 + i * 0.0130 for i in range(5)]]
    parts.append(finish(cut(frame, *tools), 0.0022))
    cheek = section("Cheek", "polymer", both([(0.0185, 0.0790, 0.003), (0.0190, 0.0880, 0.006), (0.0100, 0.0975, 0.008)]), -0.2830, -0.2060)
    parts.append(finish(cheek, 0.0028, 4))
    parts.append(finish(prism("Spacer", "polymer", rect(-0.2935, -0.2855, -0.038, 0.0840, 0.003), -0.0170, 0.0170), 0.0006, 2))
    parts.append(finish(prism("PadCore", "rubber", rect(-0.2965, -0.2900, -0.042, 0.0880, 0.003), -0.0160, 0.0160), 0.0010, 2))
    for i in range(13):
        low = -0.0440 + i * 0.0102
        parts.append(finish(prism("Pad", "rubber", rect(-0.3040, -0.2930, low, low + 0.0078, 0.003), -0.0185, 0.0185), 0.0014, 2))
    return parts


def cables():
    """Thick leads from the accumulator to the coils, one along each shoulder."""
    parts = []
    r = 0.0050
    for side in (1, -1):
        x = side * 0.0272
        parts.append(hose("Lead", "cable", [
            (side * 0.0215, -0.1930, 0.0740), (side * 0.0330, -0.1750, 0.0840), (side * 0.0345, -0.1300, 0.0960), (side * 0.0290, -0.0850, 0.1080), (x, -0.0500, 0.1095),
            (x, 0.0500, 0.1095), (x, 0.1500, 0.1095), (x, 0.1960, 0.1095)], r))
        # Socket on the accumulator, in line with the start of the cable.
        way = (Vector((side * 0.0330, -0.1750, 0.0840)) - Vector((side * 0.0215, -0.1930, 0.0740))).normalized()
        socket = turned("Socket", "steel", [(-0.0060, 0.0084), (0.0040, 0.0084), (0.0050, 0.0072), (0.0130, 0.0066)], sides=24)
        socket.data.transform(Matrix.Translation((side * 0.0215, -0.1930, 0.0740)) @ Vector((0, 1, 0)).rotation_difference(way).to_matrix().to_4x4())
        parts.append(finish(socket, 0.0007, 2))
        # Plug in the collar and clips on the receiver.
        parts.append(finish(turned("Plug", "steel", [(0.1860, 0.0062), (0.1880, 0.0070), (0.2010, 0.0070), (0.2030, 0.0080), (0.2160, 0.0080)], (x, 0.1095), sides=24), 0.0006, 2))
        for y in (-0.0300, 0.0700, 0.1480):
            parts.append(finish(turned("Clip", "steel", [(y, 0.0064), (y + 0.0090, 0.0064)], (x, 0.1095), sides=24), 0.0008, 2))
    return parts


def lever():
    """Unlocks the cell. Turns around its lower end; the knob is what a hand pulls."""
    x, y, z = LEVER
    parts = [finish(turned("Hub", "steel", [(x - 0.0065, 0.0085), (x + 0.0015, 0.0085)], (y, z), "X", 36), 0.0010, 2),
             finish(turned("HubPin", "brushed", [(x - 0.0078, 0.0040), (x - 0.0060, 0.0040)], (y, z), "X", 6), 0.0005, 2)]
    parts.append(finish(prism("Arm", "steel", [(y - 0.0060, z, 0.001), (y + 0.0060, z, 0.001), (KNOB[1] + 0.0042, KNOB[2] + 0.0050, 0.004), (KNOB[1] - 0.0042, KNOB[2] + 0.0050, 0.004)], x - 0.0055, x - 0.0012), 0.0010, 2))
    parts.append(finish(turned("Knob", "brushed", [
        (x - 0.0045, 0.0044), (x - 0.0062, 0.0060), (x - 0.0090, 0.0060), (x - 0.0100, 0.0050), (x - 0.0120, 0.0050), (x - 0.0130, 0.0064), (x - 0.0200, 0.0064), (x - 0.0215, 0.0050)], (KNOB[1], KNOB[2]), "X", 32), 0.0008, 2))
    parts.append(finish(turned("Tip", "bead", [(x - 0.0205, 0.0046), (x - 0.0226, 0.0046)], (KNOB[1], KNOB[2]), "X", 32), 0.0007, 2))
    return at_origin(join("Lever", parts), LEVER)


def cell():
    """Power cell with the slugs in it. As wide as the sniper rifle's magazine."""
    low = -0.1080
    case = prism("Case", "polymer", [(0.1035, 0.0240, 0.002), (0.1590, 0.0240, 0.002), (0.1590, low, 0.003), (0.1035, low, 0.003)], -0.0122, 0.0122)
    tools = [prism("t", "polymer", rect(0.1110, 0.1515, -0.0960, -0.0400, 0.004), *between(side, 0.0080, 0.03)) for side in (1, -1)]
    tools.append(prism("t", "polymer", rect(0.1070, 0.1555, 0.0150, 0.05), -0.0085, 0.0085))
    parts = [finish(cut(case, *tools), 0.0011)]
    for side in (1, -1):
        for i in range(2):
            can = turned("Tube", "brushed", [(-0.0958, 0.0080), (-0.0402, 0.0080)], sides=28)
            parts.append(finish(stand_up(can, side * 0.0030, 0.1215 + i * 0.0195), 0))
            parts.append(finish(stand_up(turned("Band", "bead", [(-0.0560, 0.0083), (-0.0500, 0.0083)], sides=28), side * 0.0030, 0.1215 + i * 0.0195), 0))
    # Contacts and the next slug at the top.
    for x in (-0.0052, 0.0052):
        parts.append(finish(prism("Contact", "copper", rect(0.1110, 0.1180, 0.0140, 0.0262, 0.001), x - 0.0016, x + 0.0016), 0.0004, 1))
    parts.append(finish(turned("Slug", "bright", [(0.1220, 0.0046), (0.1230, 0.0052), (0.1430, 0.0052), (0.1540, 0.0012)], (0, 0.0190), sides=24), 0.0003, 1))
    parts.append(finish(prism("Foot", "slate", [
        (0.1000, low + 0.006, 0.003), (0.1640, low + 0.006, 0.003), (0.1660, low - 0.010, 0.004), (0.1000, low - 0.008, 0.004)], -0.0150, 0.0150), 0.0014))
    return at_origin(join("Cell", parts), CELL)


def at_origin(obj, place):
    obj.data.transform(Matrix.Translation(-Vector(place)))
    obj.location = place
    return obj


def body():
    return join("Body", grip_parts() + receiver() + top() + sight() + stock() + fore_end() + rails() + frames() + cables())


if __name__ == "__main__":
    reset()
    objects = [body(), coils(), glow(), trigger(), cell(), lever(), lens()]
    # Shading in the gaps, with every part in its place.
    for obj in objects:
        obj.data.transform(Matrix.Translation(obj.location))
    bake_openness(objects)
    for obj in objects:
        obj.data.transform(Matrix.Translation(-obj.location))
        wear = obj.data.color_attributes["Wear"]
        order = obj.data.attributes.get("Order")
        if order:
            for loop in obj.data.loops:
                c, when = wear.data[loop.index].color, order.data[loop.vertex_index].value
                glass = when >= GLASS
                wear.data[loop.index].color = (c[0], c[1], when - GLASS if glass else when, 0.0 if glass else 1.0)
            obj.data.attributes.remove(order)
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    save("railgun", objects)
    write_scene("railgun", objects)
