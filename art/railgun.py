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
from pistol_parts import *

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


def around_bore(way, outline):
    """Outline given as (x, distance from the bore), above it or below it."""
    return [(p[0], BORE_Z + way * p[1], *p[2:]) for p in outline]


def both(half):
    """Mirrors the right half of a section, listed from the bottom to the top."""
    return half + [(-p[0], *p[1:]) for p in reversed(half)]


def hose(name, mat, points, radius, sides=12, steps=5, ribs=0.0):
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
    """An upper and a lower rail, the same distance from the bore. Shots have tinted
    the steel, see heat()."""
    parts = []
    for way in (1, -1):
        def z(d):
            return BORE_Z + way * d
        rail = section("Rail", "tinted", around_bore(way, both([(0.0132, GAP + 0.0035), (0.0132, GAP + 0.0130), (0.0085, GAP + 0.0180)])), 0.200, 0.722)
        # Long grooves along the open end.
        tools = [prism("t", "tinted", slot(y0, y1, z(GAP + 0.0084), 0.0021), *between(side, 0.0116, 0.03)) for side in (1, -1) for y0, y1 in ((0.542, 0.606), (0.638, 0.702))]
        # Scale of the travel, cut across the outer face.
        tools += [prism("t", "tinted", [(y, z(GAP + 0.0174)), (y + 0.0012, z(GAP + 0.0174)), (y + 0.0012, z(GAP + 0.03)), (y, z(GAP + 0.03))], -0.0050, 0.0050) for y in [0.5440 + i * 0.0100 for i in range(7)]]
        rail = sliced(rail, [0.235 + i * 0.031 for i in range(11)] + [0.575, 0.598, 0.640, 0.655, 0.670, 0.685, 0.700])
        parts.append(dress(rail, 0.0009, tools, 0.0002, segments=2))
        # Sleeve in the middle of the open end, clamped with two screws.
        sleeve = section("Sleeve", "steel", around_bore(way, both([(0.0146, GAP + 0.0025), (0.0146, GAP + 0.0135), (0.0092, GAP + 0.0195)])), 0.6120, 0.6320)
        parts.append(dress(sleeve, 0.0010, segments=2))
        for side in (1, -1):
            for y in (0.6165, 0.6275):
                parts.append(socket(side * 0.0146, y, z(GAP + 0.0080), 0.0022, side, sides=12))
        # An insulator in front of the shoe.
        parts.append(dress(section("Insulator", "panel", around_bore(way, both([(0.0149, GAP + 0.0027), (0.0149, GAP + 0.0140), (0.0093, GAP + 0.0203)])), 0.7070, 0.7125), 0.0006, segments=1))
        # Heavy shoe at the muzzle.
        shoe = section("Shoe", "steel", around_bore(way, both([(0.0155, GAP + 0.0025, 0.001), (0.0155, GAP + 0.0145), (0.0095, GAP + 0.0215)])), 0.712, MUZZLE)
        tools = [prism("t", "steel", [(y, z(0.0215), 0.001), (y + 0.0050, z(0.0215), 0.001), (y + 0.0085, z(0.0310), 0.001), (y + 0.0035, z(0.0310), 0.001)],
                       *between(side, 0.0135, 0.03)) for side in (1, -1) for y in (0.7180, 0.7275, 0.7370)]
        shoe = cut(shoe, prism("t", "steel", [(0.742, z(0.0420)), (0.780, z(0.0420)), (0.780, z(GAP + 0.0070))], -0.03, 0.03))
        parts.append(dress(shoe, 0.0011, tools, 0.0003, segments=2))
        for side in (1, -1):
            parts.append(socket(side * 0.0155, 0.7530, z(GAP + 0.0055), 0.0022, side, sides=12))
    return parts


def heat(y):
    """How much the rails are tinted here: most just behind the muzzle, and a
    little at every coil."""
    end = max(0.0, min(1.0, (y - 0.555) / 0.150)) ** 1.3 * 0.95
    return max(end, max(0.34 * math.exp(-((y - c) / 0.012) ** 2) for c in COILS))


def frames():
    """Two plates hold each coil and keep the rails apart, with a sheet of insulator
    on the side of the coil."""
    parts = []
    window = lambda mat, y0, y1: section("t", mat, rect(-0.0165, 0.0165, BORE_Z - 0.0170, BORE_Z + 0.0170, 0.002), y0 - 0.01, y1 + 0.01)
    for number, y in enumerate(COILS):
        for y0, y1 in ((y - 0.0140, y - 0.0088), (y + 0.0088, y + 0.0140)):
            plate = section("Plate", "receiver", both([(0.0255, 0.0560), (0.0262, 0.0640), (0.0262, 0.1070), (0.0165, 0.1240)]), y0, y1)
            marks = [lettering(str(number + 1), (side * 0.0262, (y0 + y1) / 2, 0.0980), 0.0042, "right" if side > 0 else "left") for side in (1, -1)] if y0 > y else ()
            parts.append(dress(cut(plate, window("receiver", y0, y1)), 0.0009, marks=marks, segments=1))
        for a, b in ((y - 0.0089, y - 0.0076), (y + 0.0076, y + 0.0089)):
            sheet = section("Insulator", "panel", both([(0.0247, 0.0565), (0.0254, 0.0640), (0.0254, 0.1066), (0.0162, 0.1228)]), a, b)
            parts.append(finish(cut(sheet, window("panel", a, b)), 0))
        for side in (1, -1):
            # A threaded rod through both plates, with a nut and a washer at each end.
            at = (side * 0.0214, 0.1050)
            parts.append(lathe("Bolt", "steel", [(y - 0.0178, 0.0013), (y - 0.0172, 0.0019), (y + 0.0172, 0.0019), (y + 0.0178, 0.0013)], at, sides=8))
            for way in (1, -1):
                nut = [(y + way * d, r) for d, r in ((0.0139, 0.0033), (0.0160, 0.0033), (0.0164, 0.0027), (0.0164, 0.0018))]
                parts.append(lathe("Nut", "steel", nut, at, sides=6, ends=(False, False)))
    return parts


def winding(y, turns=6, r=0.00122):
    """One wire, wound around both rails turn by turn. Its ends run down into the fore-end."""
    line = fillet([(x, z, 0.0045) for x, z in both([(0.0228, 0.0575), (0.0234, 0.0660), (0.0234, 0.1058), (0.0150, 0.1204)])], 3)
    # Starts below, in the middle of the lower side.
    far = [0.0]
    for a, b in zip(line, line[1:] + line[:1]):
        far.append(far[-1] + math.dist(a, b))
    spots = [(f, *p) for f, p in zip(far, line)]
    for a, b in zip(list(spots), list(spots)[1:] + [(far[-1], *line[0])]):
        if b[0] - a[0] > 0.016:  # Long straight stretches get a point between.
            spots.append(tuple((i + j) / 2 for i, j in zip(a, b)))
    spots.sort()
    path = [Vector((x, y + ((n + f / far[-1]) / turns - 0.5) * turns * 2 * r, z)) for n in range(turns) for f, x, z in spots]
    sides, verts = 6, []
    for i, p in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        out = Vector((p.x, 0, p.z - 0.088))
        side = (Vector((0, 1, 0)) - way * way.y).normalized()
        up = way.cross(side)
        verts += [p + (side * math.cos(k / sides * math.tau) + up * math.sin(k / sides * math.tau)) * r for k in range(sides)]
    faces = grid_faces(len(path), sides, closed=True) + [tuple(reversed(range(sides))), tuple((len(path) - 1) * sides + k for k in range(sides))]
    wire = outside(mesh_object("Wire", verts, faces, "charge"))
    return finish(wire, 0)


def coils():
    """The copper windings: real wire on a core that fills the grooves between the turns."""
    parts = []
    for y in COILS:
        core = section("Core", "charge", both([(0.0224, 0.0572), (0.0230, 0.0660), (0.0230, 0.1056), (0.0147, 0.1200)]), y - 0.0074, y + 0.0074)
        parts.append(lit(finish(cut(core, section("t", "charge", rect(-0.0165, 0.0165, BORE_Z - 0.0170, BORE_Z + 0.0170), y - 0.02, y + 0.02)), 0.0010, 1), moment(y)))
        parts.append(lit(winding(y), moment(y)))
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
    marks = [lettering("HIGH VOLTAGE", (side * 0.0268, 0.4400, 0.0590), 0.0042, "right" if side > 0 else "left") for side in (1, -1)]
    parts.append(dress(sliced(fore, [0.26, 0.31, 0.36, 0.41, 0.445]), 0.0014, tools, 0.0004, marks, segments=2))
    for side in (1, -1):
        for y in (0.2245, 0.4630):
            parts.append(socket(side * 0.0266, y, 0.0520, 0.0030, side))
        for i in range(18):
            y = 0.254 + i * 0.0092
            rib = prism("Rib", "rubber", rect(y, y + 0.0052, -0.0011, 0.0011), -0.0050, 0.0050)
            normal = Vector((side * 0.0130, 0, -0.0098)).normalized()
            turn = Vector((0, 0, 1)).rotation_difference(normal).to_matrix().to_4x4()
            rib.data.transform(Matrix.Translation(Vector((side * 0.0219, 0, 0.0335))) @ turn)
            parts.append(dress(rib, 0.0005, segments=1))
    # Stop in front of the hand.
    stop = prism("Stop", "polymer", [(0.424, 0.0300, 0.002), (0.456, 0.0300, 0.002), (0.462, 0.0060, 0.006), (0.448, 0.0020, 0.006), (0.436, 0.0180, 0.014)], -0.0125, 0.0125)
    parts.append(finish(stop, 0.0022, 3))
    # Slim beam under the last coils.
    beam = prism("Beam", "slate", [(0.460, 0.0640), (0.528, 0.0640), (0.528, 0.0520, 0.003), (0.508, 0.0400, 0.006), (0.460, 0.0360, 0.002)], -0.0225, 0.0225)
    tools = [section("t", "slate", rect(-0.0137, 0.0137, 0.0490, 0.08), 0.45, 0.64)]
    tools += [prism("t", "slate", [(y, 0.0440, 0.002), (y + 0.022, 0.0440, 0.002), (y + 0.029, 0.0560, 0.002), (y + 0.007, 0.0560, 0.002)], *between(side, 0.0195, 0.03))
              for y in (0.482,) for side in (1, -1)]
    parts.append(dress(beam, 0.0012, tools, 0.0003, segments=2))
    return parts


def receiver():
    parts = []
    outline = both([(0.0235, 0.0420), (0.0265, 0.0470), (0.0265, 0.0970), (0.0175, 0.1150)])
    upper = section("Upper", "receiver", outline, -0.078, FRONT)
    tools, marks = [], []
    for side in (1, -1):
        # Bay for the capacitors, and slanted vents behind it.
        tools.append(prism("t", "receiver", rect(0.0180, 0.1340, 0.0530, 0.0930, 0.003), *between(side, 0.0070, 0.04)))
        tools += [prism("t", "receiver", [(y, 0.0560, 0.0015), (y + 0.0055, 0.0560, 0.0015), (y + 0.0165, 0.0900, 0.0015), (y + 0.0110, 0.0900, 0.0015)],
                        *between(side, 0.0205, 0.04)) for y in [-0.0660 + i * 0.0125 for i in range(5)]]
        facing = "right" if side > 0 else "left"
        # Panel lines, a stepped lower edge, and what the makers wrote.
        tools.append(prism("t", "receiver", rect(0.1480, 0.1488, 0.0470, 0.0960), *between(side, 0.0259, 0.04)))
        tools.append(prism("t", "receiver", rect(-0.0700, 0.2040, 0.0455, 0.0463), *between(side, 0.0245, 0.04)))
        marks.append(lettering("AEROTECHNIC  R-7", (side * 0.0265, -0.0280, 0.0936), 0.0042, facing))
        if side < 0:  # The side the shooter sees.
            marks += [lettering("CAPACITOR BANK 5 x 900 V", (-0.0265, 0.0760, 0.0496), 0.0031, facing), lettering("DISCHARGE BEFORE OPENING", (-0.0265, -0.0360, 0.0500), 0.0030, facing)]
        # A bolt of lightning in a triangle.
        for outline_ in ([(-0.0058, -0.0042), (0.0058, -0.0042), (0.0, 0.0062)],):
            y, z = 0.1620 if side > 0 else 0.1590, 0.0700 if side > 0 else 0.0900
            ring = prism("t", "dark", [(y + a, z + b, 0.0006) for a, b in outline_], *between(side, 0.0263, 0.03))
            marks.append(cut(ring, prism("t", "dark", [(y + a * 0.74, z + b * 0.74) for a, b in outline_], *between(side, 0.02, 0.04))))
            marks.append(prism("t", "dark", [(y + a, z + b) for a, b in ((0.0008, 0.0026), (-0.0012, -0.0004), (-0.0001, -0.0004), (-0.0008, -0.0028), (0.0014, 0.0004), (0.0002, 0.0004))], *between(side, 0.0263, 0.03)))
    upper = sliced(upper, [-0.055, -0.010, 0.0, 0.055, 0.100, 0.1440, 0.180])
    parts.append(dress(upper, 0.0015, tools, 0.0004, marks, segments=2))
    lower = prism("Lower", "slate", [
        (-0.076, 0.0440, 0.002), (-0.076, 0.010, 0.010), (-0.048, 0.000, 0.004), (0.086, 0.000, 0.004), (0.094, -0.026, 0.004), (0.168, -0.026, 0.004),
        (0.180, 0.014, 0.014), (FRONT, 0.026, 0.006), (FRONT, 0.0440, 0.002)], -0.0225, 0.0225)
    tools = [
                prism("t", "slate", rect(0.1005, 0.1615, -0.05, 0.030, 0.003), -0.0135, 0.0135),
                prism("t", "slate", rect(0.028, 0.066, -0.01, 0.02, 0.002), -0.006, 0.006),
                *[prism("t", "slate", [(0.104, -0.016, 0.003), (0.160, -0.016, 0.003), (0.168, 0.016, 0.004), (0.112, 0.016, 0.004)],
                        *between(side, 0.0212, 0.03)) for side in (1, -1)],
                *[prism("t", "slate", rect(0.0060, 0.0880, 0.0200, 0.0340, 0.004), *between(side, 0.0212, 0.03)) for side in (1, -1)]]
    marks = [lettering("SER. 7-00391", (side * 0.0212, 0.0470, 0.0270), 0.0050, "right" if side > 0 else "left") for side in (1, -1)]
    marks += [lettering("CELL 3 x 12 mm", (side * 0.0212, 0.1360, 0.0000), 0.0042, "right" if side > 0 else "left") for side in (1, -1)]
    parts.append(dress(sliced(lower, [-0.050, 0.0, 0.050, 0.095, 0.1400, 0.180]), 0.0015, tools, 0.0004, marks, segments=2))
    lip = prism("Lip", "slate", rect(0.0905, 0.1715, -0.0310, -0.0245, 0.002), -0.0242, 0.0242)
    parts.append(finish(cut(lip, prism("t", "slate", rect(0.1005, 0.1615, -0.05, 0.0, 0.003), -0.0135, 0.0135)), 0.0012, 2))
    parts.append(finish(prism("Paddle", "steel", [(0.0905, -0.006, 0.002), (0.0965, -0.006, 0.002), (0.0945, -0.036, 0.002), (0.0890, -0.036, 0.002)], -0.0070, 0.0070), 0.0008, 2))
    # Collar where the rails leave the receiver.
    collar = section("Collar", "steel", both([(0.0200, 0.0245), (0.0290, 0.0370), (0.0290, 0.0990), (0.0185, 0.1195)]), 0.2060, 0.2240)
    parts.append(finish(cut(collar, section("t", "steel", rect(-0.0150, 0.0150, BORE_Z - 0.0170, BORE_Z + 0.0170, 0.002), 0.2150, 0.23)), 0.0014, 2))

    for side in (1, -1):
        # Five capacitors, each with a dark sleeve and a coloured ring.
        for i in range(5):
            y = 0.0300 + i * 0.0230
            at = (side * 0.0150, y)
            parts.append(upright(lathe("Can", "brushed", [(0.0530, 0.0098), (0.0545, 0.0105), (0.0600, 0.0105), (0.0606, 0.0100), (0.0640, 0.0100)], sides=16, ends=(False, False)), *at))
            parts.append(upright(lathe("Sleeve", "polymer", [(0.0632, 0.0098), (0.0635, 0.0106), (0.0825, 0.0106), (0.0828, 0.0102)], sides=16, ends=(False, False)), *at))
            parts.append(upright(lathe("Ring", "bead", [(0.0828, 0.0103), (0.0850, 0.0103)], sides=16, ends=(False, False)), *at))
            parts.append(upright(lathe("CanTop", "brushed", [(0.0848, 0.0102), (0.0850, 0.0106), (0.0915, 0.0106), (0.0928, 0.0098), (0.0928, 0.0040)], sides=16, ends=(False, False)), *at))
            # Copper joins each one to the next.
            if i < 4:
                parts.append(upright(lathe("Link", "copper", [(0.0655, 0.0030), (0.0690, 0.0030)], sides=8), side * 0.0215, y + 0.0115))
        # Strap that holds them.
        parts.append(finish(prism("Strap", "steel", rect(0.0120, 0.1400, 0.0695, 0.0765, 0.001), *between(side, 0.0252, 0.0280)), 0.0007, 2))
        for y in (0.0150, 0.1370):
            parts.append(socket(side * 0.0280, y, 0.0730, 0.0026, side))
        for y, z in ((-0.0660, 0.0290), (0.1960, 0.0350)):
            parts.append(socket(side * 0.0225, y, z, 0.0042, side, high=0.0012))
        parts.append(lathe("Safety", "steel", outward(0, side, [(0.0205, 0.0062), (0.0230, 0.0062), (0.0234, 0.0058), (0.0234, 0.0048), (0.0228, 0.0046), (0.0256, 0.0046), (0.0262, 0.0040), (0.0262, 0.0024), (0.0257, 0.0022)]), (-0.030, 0.020), "X", 24, ends=(False, True)))
    return parts


def top():
    """Rail for the sight, cooling fins in front of it and the gauge behind it."""
    line = [(-0.030, 0.1130), (0.0905, 0.1130)]
    for i in reversed(range(12)):
        y = -0.029 + i * 0.01
        line += [(y + 0.0052, 0.1196), (y + 0.0052, 0.1235), (y, 0.1235), (y, 0.1196)]
    rail = prism("SightRail", "receiver", line, -0.0106, 0.0106)
    for side in (1, -1):
        rail = cut(rail, section("t", "receiver", [(side * 0.0100, 0.1120), (side * 0.0085, 0.1180), (side * 0.0106, 0.1205), (side * 0.0106, 0.1217), (side * 0.0088, 0.1235), (side * 0.0088, 0.1250), (side * 0.03, 0.1250), (side * 0.03, 0.1120)], -0.05, 0.11))
    parts = [dress(rail, 0.0004, segments=1)]
    parts.append(finish(section("FinBase", "steel", rect(-0.0140, 0.0140, 0.1130, 0.1165), 0.0980, 0.2020), 0.0006, 1))
    for i in range(7):
        x = (i - 3) * 0.0042
        parts.append(finish(prism("Fin", "steel", [(0.1000, 0.1150), (0.2000, 0.1150), (0.1960, 0.1235, 0.002), (0.1060, 0.1235, 0.002)], x - 0.0008, x + 0.0008), 0.0003, 1))
    gauge = prism("Gauge", "polymer", [(-0.0740, 0.1130), (-0.0360, 0.1130), (-0.0360, 0.1245, 0.002), (-0.0480, 0.1262, 0.002), (-0.0740, 0.1168, 0.001)], -0.0150, 0.0150)
    tilt = Matrix.Rotation(math.radians(20), 3, "X")
    parts.append(dress(gauge, 0.0010, marks=[lettering("CHARGE", Vector((0, -0.0585, 0.1221)) + tilt @ Vector((0, -0.0088, 0)), 0.0032, turn=tilt)], segments=2))
    return parts


def sight():
    """Small hooded sight. The middle of its window is SIGHT_Z high."""
    parts = []
    low = SIGHT_Z - 0.0130
    foot = section("SightFoot", "receiver", both([(0.0148, 0.1190, 0.002), (0.0148, 0.1262, 0.002), (0.0095, 0.1310, 0.003), (0.0110, low)]), 0.0245, 0.0650)
    parts.append(dress(foot, 0.0010, [prism("t", "receiver", rect(0.0330, 0.0565, 0.1275, low - 0.0060, 0.003), -0.03, 0.03)], 0.0004, segments=2))
    def ring(x, z, r):
        return [(-x, SIGHT_Z - z, r), (x, SIGHT_Z - z, r), (x, SIGHT_Z + z, r), (-x, SIGHT_Z + z, r)]
    top = SIGHT_Z + 0.0160
    hood = section("Hood", "receiver", both([(0.0150, low - 0.0045), (0.0196, low), (0.0196, SIGHT_Z + 0.0105), (0.0142, top)]), 0.0220, 0.0680)
    hood = cut(hood, prism("t", "receiver", [(0.0, low - 0.010), (0.0215, low - 0.010), (0.0370, 0.20), (0.0, 0.20)], -0.04, 0.04),
               *[prism("t", "receiver", [(0.0420, SIGHT_Z - 0.0060, 0.002), (0.0540, SIGHT_Z - 0.0060, 0.002), (0.0580, SIGHT_Z + 0.0060, 0.002), (0.0460, SIGHT_Z + 0.0060, 0.002)],
                       *between(side, 0.0184, 0.03)) for side in (1, -1)])
    hood = cut(hood, section("t", "receiver", ring(0.0168, 0.0130, 0.004), 0.0, 0.09))
    parts.append(finish(hood, 0.0011, 2))
    parts.append(lathe("Dial", "steel", [(0.0100, 0.0050), (0.0146, 0.0050), (0.0150, 0.0046), (0.0150, 0.0020), (0.0145, 0.0018)], (0.0448, low - 0.0070), "X", 32, lambda n, a: 0.93 if n in (0, 1) and (a / math.tau * 16) % 1.0 >= 0.5 else 1.0, (True, True), 30))
    for y in (0.0300, 0.0595):
        parts.append(socket(-0.0148, y, 0.1226, 0.0030, -1))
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
        rows += [(y, 0.0190), (y - 0.0006, 0.0243), (y - 0.0011, 0.0248), (y - 0.0035, 0.0248), (y - 0.0040, 0.0243), (y - 0.0046, 0.0190)]
    rows += [(-0.1810, 0.0190), (-0.1815, 0.0232), (-0.2050, 0.0232)]
    parts.append(lathe("Accumulator", "steel", rows[::-1], (0, z), sides=24))
    frame = prism("Stock", "slate", [
        (-0.1980, 0.0880, 0.004), (-0.2860, 0.0880, 0.004), (-0.2900, -0.0400, 0.006), (-0.2620, -0.0460, 0.010), (-0.2140, -0.0160, 0.020), (-0.1600, 0.0120, 0.030),
        (-0.0940, 0.0130, 0.010), (-0.0700, 0.0080, 0.004), (-0.0700, 0.0330), (-0.1780, 0.0330, 0.012), (-0.1980, 0.0480, 0.012)], -0.0175, 0.0175)
    tools = [prism("t", "slate", [(-0.2200, 0.0260, 0.006), (-0.2640, 0.0260, 0.006), (-0.2660, -0.0220, 0.006), (-0.2580, -0.0230, 0.006), (-0.2200, 0.0000, 0.010)], -0.03, 0.03)]
    for side in (1, -1):
        tools += [prism("t", "slate", [(y, 0.0420, 0.0015), (y + 0.0055, 0.0420, 0.0015), (y + 0.0125, 0.0700, 0.0015), (y + 0.0070, 0.0700, 0.0015)], *between(side, 0.0140, 0.03))
                  for y in [-0.2740 + i * 0.0130 for i in range(5)]]
    marks = [lettering("AEROTECHNIC", (side * 0.0175, -0.2440, 0.0785), 0.0062, "right" if side > 0 else "left") for side in (1, -1)]
    parts.append(dress(cut(frame, tools[0]), 0.0024, tools[1:], 0.0004, marks))
    for side in (1, -1):
        for y, z in ((-0.2780, 0.0330), (-0.2780, -0.0280), (-0.1880, 0.0240), (-0.0820, 0.0230)):
            parts.append(socket(side * 0.0175, y, z, 0.0032, side, sides=12))
    cheek = section("Cheek", "polymer", both([(0.0185, 0.0790, 0.003), (0.0190, 0.0880, 0.006), (0.0100, 0.0975, 0.008)]), -0.2830, -0.2060)
    parts.append(dress(cheek, 0.0028))
    parts.append(finish(prism("Spacer", "polymer", rect(-0.2935, -0.2855, -0.038, 0.0840, 0.003), -0.0170, 0.0170), 0.0006, 2))
    parts.append(finish(prism("PadCore", "rubber", rect(-0.2965, -0.2900, -0.042, 0.0880, 0.003), -0.0160, 0.0160), 0.0010, 2))
    for i in range(13):
        low = -0.0440 + i * 0.0102
        parts.append(finish(prism("Pad", "rubber", rect(-0.3040, -0.2930, low, low + 0.0078), -0.0185, 0.0185), 0.0024, 1))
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
        # with a nut, a ribbed sleeve that takes the bend, and a ring.
        gland = [(-0.0060, 0.0088), (0.0010, 0.0088), (0.0016, 0.0082), (0.0020, 0.0076), (0.0030, 0.0076)]
        for i in range(5):
            gland += [(0.0034 + i * 0.0026, 0.0072 - i * 0.0003), (0.0048 + i * 0.0026, 0.0072 - i * 0.0003), (0.0050 + i * 0.0026, 0.0060 - i * 0.0001), (0.0058 + i * 0.0026, 0.0060 - i * 0.0001)]
        plug = lathe("Gland", "steel", gland[:5], sides=14, shape=lambda n, a: hexagon(a) * 0.97 if n in (0, 1) else 1.0)
        boot = lathe("Boot", "rubber", gland[5:], sides=14, ends=(False, False))
        socket_ = join("Socket", [plug, boot])
        socket_.data.transform(Matrix.Translation((side * 0.0215, -0.1930, 0.0740)) @ Vector((0, 1, 0)).rotation_difference(way).to_matrix().to_4x4())
        parts.append(socket_)
        # Plug in the collar and clips on the receiver.
        front = [(0.1780, 0.0058)]
        for i in range(4):
            front += [(0.1782 + i * 0.0026, 0.0066), (0.1796 + i * 0.0026, 0.0066), (0.1798 + i * 0.0026, 0.0058), (0.1806 + i * 0.0026, 0.0058)]
        parts.append(lathe("Boot", "rubber", front, (x, 0.1095), sides=14, ends=(False, False)))
        parts.append(lathe("Plug", "steel", [(0.1884, 0.0060), (0.1886, 0.0074), (0.1950, 0.0074), (0.1954, 0.0070), (0.1960, 0.0070), (0.1962, 0.0080), (0.2156, 0.0080), (0.2160, 0.0076)], (x, 0.1095), sides=14,
                           shape=lambda n, a: hexagon(a) * 0.98 if n in (1, 2) else 1.0, ends=(False, True)))
        for y in (-0.0300, 0.0700, 0.1480):
            # A clamp: a band with a rubber lining and a screw on a foot.
            parts.append(lathe("Lining", "rubber", [(y - 0.0008, 0.0052), (y - 0.0006, 0.0060), (y + 0.0096, 0.0060), (y + 0.0098, 0.0052)], (x, 0.1095), sides=14, ends=(False, False)))
            parts.append(lathe("Clip", "steel", [(y, 0.0060), (y + 0.0004, 0.0066), (y + 0.0086, 0.0066), (y + 0.0090, 0.0060)], (x, 0.1095), sides=14, ends=(False, False)))
            parts.append(socket(x + side * 0.0062, y + 0.0045, 0.1095, 0.0021, side, sides=12))
        # A white band with the number of the line.
        parts.append(lathe("Tag", "panel", [(0.0180, 0.0050), (0.0182, 0.0053), (0.0270, 0.0053), (0.0272, 0.0050)], (x, 0.1095), sides=14, ends=(False, False)))
    return parts


def lever():
    """Unlocks the cell. Turns around its lower end; the knob is what a hand pulls."""
    x, y, z = LEVER
    parts = [lathe("Hub", "steel", [(x - 0.0065, 0.0060), (x - 0.0065, 0.0076), (x - 0.0056, 0.0085), (x + 0.0015, 0.0085)], (y, z), "X", 28),
             socket(x - 0.0065, y, z, 0.0042, -1, "brushed", 0.0013)]
    parts.append(finish(prism("Arm", "steel", [(y - 0.0060, z, 0.001), (y + 0.0060, z, 0.001), (KNOB[1] + 0.0042, KNOB[2] + 0.0050, 0.004), (KNOB[1] - 0.0042, KNOB[2] + 0.0050, 0.004)], x - 0.0055, x - 0.0012), 0.0010, 2))
    knob = [(x - 0.0045, 0.0044), (x - 0.0055, 0.0056), (x - 0.0062, 0.0060), (x - 0.0090, 0.0060), (x - 0.0100, 0.0050), (x - 0.0120, 0.0050), (x - 0.0126, 0.0060), (x - 0.0133, 0.0064), (x - 0.0197, 0.0064), (x - 0.0206, 0.0060), (x - 0.0215, 0.0050)]
    parts.append(lathe("Knob", "brushed", knob, (KNOB[1], KNOB[2]), "X", 36, lambda n, a: 0.965 if n in (7, 8) and (a / math.tau * 18) % 1.0 >= 0.5 else 1.0, sharp=30))
    parts.append(lathe("Tip", "bead", [(x - 0.0205, 0.0046), (x - 0.0220, 0.0046), (x - 0.0226, 0.0038)], (KNOB[1], KNOB[2]), "X", 24, ends=(False, True)))
    return at_origin(join("Lever", parts), LEVER)


def cell():
    """Power cell with the slugs in it. As wide as the sniper rifle's magazine."""
    low = -0.1080
    case = prism("Case", "polymer", [(0.1035, 0.0240, 0.002), (0.1590, 0.0240, 0.002), (0.1590, low, 0.003), (0.1035, low, 0.003)], -0.0122, 0.0122)
    tools = [prism("t", "polymer", rect(0.1110, 0.1515, -0.0960, -0.0400, 0.004), *between(side, 0.0080, 0.03)) for side in (1, -1)]
    tools.append(prism("t", "polymer", rect(0.1070, 0.1555, 0.0150, 0.05), -0.0085, 0.0085))
    marks = [lettering("LIVE", (side * 0.0122, 0.1180, -0.0345), 0.0038, "right" if side > 0 else "left") for side in (1, -1)]
    parts = [dress(case, 0.0012, tools, 0.0004, marks, segments=2)]
    for side in (1, -1):
        for i in range(2):
            at = (side * 0.0030, 0.1215 + i * 0.0195)
            parts.append(upright(lathe("Tube", "brushed", [(-0.0958, 0.0080), (-0.0900, 0.0080), (-0.0897, 0.0076), (-0.0885, 0.0076), (-0.0882, 0.0080), (-0.0470, 0.0080), (-0.0467, 0.0076), (-0.0455, 0.0076), (-0.0452, 0.0080), (-0.0402, 0.0080)], sides=20), *at))
            parts.append(upright(lathe("Band", "bead", [(-0.0560, 0.0083), (-0.0500, 0.0083)], sides=20), *at))
    # Contacts and the next slug at the top.
    for x in (-0.0052, 0.0052):
        parts.append(finish(prism("Contact", "copper", rect(0.1110, 0.1180, 0.0140, 0.0262, 0.001), x - 0.0016, x + 0.0016), 0.0004, 1))
    parts.append(lathe("Slug", "bright", [(0.1220, 0.0046), (0.1226, 0.0052), (0.1290, 0.0052), (0.1293, 0.0048), (0.1305, 0.0048), (0.1308, 0.0052), (0.1430, 0.0052), (0.1540, 0.0012)], (0, 0.0190), sides=20))
    parts.append(finish(prism("Foot", "slate", [
        (0.1000, low + 0.006, 0.003), (0.1640, low + 0.006, 0.003), (0.1660, low - 0.010, 0.004), (0.1000, low - 0.008, 0.004)], -0.0150, 0.0150), 0.0014, 2))
    return at_origin(join("Cell", parts), CELL)


def at_origin(obj, place):
    obj.data.transform(Matrix.Translation(-Vector(place)))
    obj.location = place
    return obj


# What hands and moving parts polish: middle, reach, strength.
RUBBED = [
    ((0, 0.3300, 0.045), (0.040, 0.090, 0.030), 0.45), ((0, -0.0440, -0.050), (0.040, 0.050, 0.070), 0.5), ((0, -0.0300, 0.020), (0.035, 0.018, 0.014), 0.7),
    ((0, 0.1310, -0.030), (0.035, 0.050, 0.020), 0.5), ((0, 0.1310, -0.100), (0.030, 0.050, 0.030), 0.6), ((KNOB[0], KNOB[1], KNOB[2]), (0.020, 0.014, 0.014), 0.8),
    ((-0.030, 0.1600, 0.075), (0.008, 0.030, 0.030), 0.4), ((0, -0.2450, 0.095), (0.030, 0.050, 0.016), 0.6), ((0, MUZZLE, BORE_Z), (0.030, 0.040, 0.060), 0.6),
    ((0, 0.0450, 0.160), (0.030, 0.035, 0.022), 0.4), ((0, 0.0450, -0.014), (0.010, 0.014, 0.022), 0.7)]


def body():
    return join("Body", shared_grip(diamonds(0.0001, 0.00045), step=(0.0032, 0.0044)) + receiver() + top() + sight() + stock() + fore_end() + rails() + frames() + cables())


if __name__ == "__main__":
    reset()
    objects = [body(), coils(), glow(), bladed_trigger(), cell(), lever(), lens()]
    # Shading in the gaps, with every part in its place.
    for obj in objects:
        obj.data.transform(Matrix.Translation(obj.location))
    bake(objects, RUBBED, rays=24)
    for obj in objects:
        obj.data.transform(Matrix.Translation(-obj.location))
        wear = obj.data.color_attributes["Wear"]
        order = obj.data.attributes.get("Order")
        for poly in obj.data.polygons:
            if obj.data.materials[poly.material_index].name == "tinted":
                for i in poly.loop_indices:
                    c, y = wear.data[i].color, (obj.data.vertices[obj.data.loops[i].vertex_index].co + obj.location).y
                    wear.data[i].color = (c[0], c[1], heat(y), 1.0)
        if order:
            for loop in obj.data.loops:
                c, when = wear.data[loop.index].color, order.data[loop.vertex_index].value
                glass = when >= GLASS
                wear.data[loop.index].color = (c[0], c[1], when - GLASS if glass else when, 0.0 if glass else 1.0)
            obj.data.attributes.remove(order)
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    save_light("railgun", objects)
    write_scene("railgun", objects)
