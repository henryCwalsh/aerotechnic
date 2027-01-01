"""Original pump shotgun for the demolition class. The pump is separate.

The origin is at the top of the grip, forward is +Y. The pump has the same
shape and place as the rifle's handguard, so the fitted left hand holds it.
Writes the full model and a light one for the world, see long_parts.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from long_parts import *

BORE_Z = 0.0850
TUBE_Z = 0.0565
FRONT = 0.165
SCOPE_Z = 0.1400
SIGHT_Z = 0.1095


def shell(y, x, z, way=1, sides=24):
    """A 12 gauge shell along the barrel. way is where the folded end points."""
    place = lambda rows: [(y + way * p, r) for p, r in rows]
    brass = [(0.0004, 0.0032), (0.0004, 0.0034), (0.0, 0.0038), (0.0, 0.0108), (0.0004, 0.0112), (0.0012, 0.0112), (0.0022, 0.0101),
             (0.0105, 0.0101), (0.0110, 0.0099), (0.0120, 0.0099), (0.0125, 0.0101), (0.0150, 0.0101)]
    parts = [shape(turned("Head", "brass", place(brass), (x, z), sides=sides), 0, sharp=35)]
    # The plastic ends in a star of folds.
    rows = [(0.0148, 0.0098, 0), (0.0560, 0.0098, 0), (0.0582, 0.0093, 0), (0.0590, 0.0084, 0), (0.0586, 0.0076, 0.0003), (0.0575, 0.0040, 0.0005), (0.0568, 0.0008, 0)]
    verts = []
    for p, r, fold in rows:
        for k in range(sides):
            a = k / sides * math.tau
            verts.append((x + r * math.cos(a), y + way * (p + (fold if k % 4 < 2 else -fold)), z + r * math.sin(a)))
    parts.append(rows_object("Hull", "shell", verts, len(rows), sides, [0, 0, 0.5, 0.5, 0.2, 0, 0], ends=(True, True), sharp=35))
    return parts


def standing_shell(x, y, z):
    """Brass at the bottom, as it sits in the side saddle, with its print."""
    out = shell(0.0, 0.0, 0.0, sides=20)
    for part in out:
        part.data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    way = Vector((-1, -0.55, 0)).normalized()
    out.append(letters("12-76", 0.0042, Vector((x, y, z + 0.0480)) + way * 0.0098, way, up=way.cross(UP), mat="panel"))
    return out


def scope():
    """Short and wide, on a rail on the receiver. SCOPE_Z is the middle; the eye
    goes to its back end."""
    at = (0, SCOPE_Z)
    rail = section("Rail", "receiver", [
        (-0.0085, 0.0990), (0.0085, 0.0990), (0.0085, 0.1030), (0.0108, 0.1052), (0.0092, 0.1078, 0.001),
        (-0.0092, 0.1078, 0.001), (-0.0108, 0.1052), (-0.0085, 0.1030)], -0.026, 0.150)
    rail = cut(rail, *[prism("t", "receiver", rect(-0.018 + i * 0.0100, -0.0128 + i * 0.0100, 0.1056, 0.12), -0.02, 0.02) for i in range(17)])
    parts = [finish(rail, 0.0005, 2)]
    hull = turned("Tube", "receiver", [
        (-0.0620, 0.0182), (-0.0602, 0.0198), (-0.0310, 0.0198), (-0.0285, 0.0190), (-0.0120, 0.0180), (0.0040, 0.0140), (0.0460, 0.0140),
        (0.0490, 0.0162), (0.0790, 0.0162), (0.0820, 0.0140), (0.1180, 0.0140), (0.1360, 0.0205), (0.1400, 0.0214), (0.1720, 0.0214), (0.1738, 0.0203)], at, sides=72)
    hull = cut(hull, turned("t", "receiver", [(-0.07, 0.0170), (-0.0510, 0.0162)], at, sides=56),
               turned("t", "receiver", [(0.1560, 0.0184), (0.18, 0.0190)], at, sides=56))
    parts.append(finish(hull, 0.0007, 2))
    for i in range(26):
        a = i / 26 * math.tau
        rib = prism("Zoom", "rubber", rect(-0.0265, -0.0170, -0.0010, 0.0010, 0.0004), -0.0012, 0.0012)
        rib.data.transform(Matrix.Translation((0.0190 * math.cos(a), 0, SCOPE_Z + 0.0190 * math.sin(a))) @ Matrix.Rotation(-a, 4, "Y"))
        parts.append(finish(rib, 0.0003, 1))
    knob = [(0.0140, 0.0096), (0.0205, 0.0096), (0.0210, 0.0112), (0.0290, 0.0112), (0.0302, 0.0102)]
    top = turned("Turret", "receiver", [(SCOPE_Z + p, r) for p, r in knob], sides=36)
    parts.append(finish(stand_up(top, 0.0, 0.0640), 0.0006, 2))
    parts.append(finish(turned("Turret", "receiver", knob, (0.0640, SCOPE_Z), "X", 36), 0.0006, 2))
    for y in (0.0140, 0.0900):
        ring = section("Ring", "receiver", [
            (-0.0135, 0.1010, 0.002), (0.0135, 0.1010, 0.002), (0.0135, 0.1090, 0.002), (0.0105, 0.1150, 0.003), (0.0180, 0.1300, 0.004),
            (0.0180, SCOPE_Z + 0.0060, 0.003), (0.0105, SCOPE_Z + 0.0168, 0.005), (-0.0105, SCOPE_Z + 0.0168, 0.005), (-0.0180, SCOPE_Z + 0.0060, 0.003),
            (-0.0180, 0.1300, 0.004), (-0.0105, 0.1150, 0.003), (-0.0135, 0.1090, 0.002)], y, y + 0.020)
        parts.append(finish(cut(ring, turned("t", "receiver", [(y - 0.01, 0.0139), (y + 0.04, 0.0139)], at, sides=48)), 0.0008, 2))
        for side in (1, -1):
            parts.append(screw(side * 0.0134, y + 0.010, 0.1050, 0.0032, side))
    parts.append(finish(turned("Eyepiece", "glass", [(-0.0535, 0.0165), (-0.0515, 0.0165)], at, sides=48), 0))
    parts.append(finish(turned("Front", "glass", [(0.1580, 0.0186), (0.1600, 0.0186)], at, sides=48), 0))
    return parts


def iron_sight():
    """A notch at the back, for the shotgun without the scope. The bead in front
    sits in the middle of it, SIGHT_Z high."""
    base = slab("receiver", [
        (-0.0220, 0.1000), (0.0260, 0.1000), (0.0260, 0.1022, 0.001), (0.0100, 0.1046, 0.002), (-0.0200, 0.1046, 0.001), (-0.0220, 0.1030)], 0.0095)
    parts = [shape(base, 0.0008, [box(-0.02, 0.02, y, y + 0.0010, 0.1041, 0.12) for y in (-0.0085, -0.0062, -0.0039)], 0.0002)]
    blade = bar("receiver", mirror([
        (0.0125, 0.1030), (0.0125, 0.1125, 0.0015), (0.0100, 0.1150, 0.0015), (0.0034, 0.1150, 0.0006),
        (0.0034, SIGHT_Z - 0.0010, 0.0016), (0.0018, SIGHT_Z - 0.0030, 0.0012)]), -0.0150, -0.0110)
    parts.append(shape(blade, 0.0005, [sink((side * 0.0072, -0.0150, SIGHT_Z), (0, -1, 0), 0.0016, 0.0005, 16) for side in (1, -1)], 0.0002))
    for side in (1, -1):
        parts.append(stud((side * 0.0072, -0.0146, SIGHT_Z), (0, -1, 0), 0.0012, "pin", "bead", 0.0003))
        parts.append(stud((side * 0.0060, 0.0170, 0.1033), (0, 0.15, 1), 0.0020, "slot", high=0.0004, spin=side))
    parts.append(knurled("steel", 0.0122, 0.0150, 0.0030, (0, -0.0130, 0.1068), (1, 0, 0), 14, straight=True))
    return parts


def receiver():
    """One solid block, softened at the top, with the port on the right."""
    upper = bar("receiver", mirror([
        (0.0190, 0.0448), (0.0220, 0.0490, 0.002), (0.0220, 0.0880, 0.007), (0.0120, 0.1010, 0.007)]), -0.075, FRONT)
    tools = [
        slab("steel", rect(0.050, 0.132, 0.0640, 0.0900, 0.007), 0.004, 0.04),
        slab("steel", rect(0.0475, 0.1345, 0.0615, 0.0925, 0.008), 0.0213, 0.04),
        slab("steel", [(-0.09, 0.094), (-0.09, 0.12), (-0.030, 0.12), (-0.058, 0.094, 0.02)], 0.04),
        pocket(rect(-0.058, 0.036, 0.0560, 0.0780, 0.003), 1, 0.0209),
        *pockets(rect(0.142, 0.158, 0.02, 0.0820, 0.004), 0.0208),
        # Dull grooves along the top, and steps on the slope for the thumb.
        *[box(x - 0.0006, x + 0.0006, 0.030, 0.18, 0.1002, 0.12) for x in (-0.0090, -0.0060, -0.0030, 0.0, 0.0030, 0.0060, 0.0090)],
        *[box(-0.0105, 0.0105, y, y + 0.0012, 0.0932, 0.12) for y in (-0.0720, -0.0695, -0.0670, -0.0645)]]
    parts = [shape(upper, 0.0026, tools, 0.0005, 3, grid=0.026)]
    parts.append(shape(bar("steel", rect(-0.0172, 0.0172, 0.040, 0.050), -0.070, 0.160), 0))
    parts.append(letters("HOLT 12", 0.0058, (-0.0220, -0.0530, 0.0835), (-1, 0, 0)))
    parts.append(letters("HOLT ARMS\nNO 2206 T", 0.0044, (0.0209, -0.0120, 0.0670), (1, 0, 0)))
    parts += [stud((side * 0.0208, 0.150, 0.0690), (side, 0, 0), 0.0034, "hex", high=0.0010) for side in (1, -1)]

    lower = slab("receiver", [
        (-0.072, 0.0440), (-0.072, 0.012, 0.010), (-0.048, 0.000, 0.004), (0.090, 0.000, 0.006),
        (0.112, 0.016, 0.014), (FRONT, 0.024, 0.006), (FRONT, 0.0440)], 0.0185)
    tools = [slab("steel", rect(0.028, 0.066, -0.01, 0.02, 0.002), 0.006),
             slab("steel", rect(0.104, 0.160, -0.01, 0.034, 0.004), 0.0125),
             *pockets([(-0.008, 0.0060, 0.003), (0.086, 0.0060, 0.005), (0.103, 0.0210, 0.010), (0.103, 0.0345, 0.003), (-0.008, 0.0345, 0.003)], 0.0176),
             *[sink((side * 0.0185, y, z), (side, 0, 0), 0.0046, 0.0010) for side in (1, -1) for y, z in ((-0.058, 0.030), (0.150, 0.0345))]]
    parts.append(shape(lower, 0.0022, tools, 0.0005, 3, grid=0.026))
    parts += studs(0.0176, [(-0.058, 0.030), (0.150, 0.0345)], 0.0036, "slot", high=0.0012)
    parts += studs(0.0176, [(0.014, 0.0270), (0.082, 0.0270)], 0.0032, "roll", high=0.0008)
    # Safety button through the lower part, with a red ring on the side that fires.
    parts += studs(0.0184, [(-0.022, 0.018)], 0.0046, "pin", high=0.0030)
    parts.append(ring("bead", [(-0.0200, 0.0043), (-0.0200, 0.0049), (-0.0192, 0.0049), (-0.0192, 0.0043)], (-0.022, 0.018), "X", 20, bevel=0))
    # Lever that lets the pump go, in front of the guard.
    lever = slab("steel", [(0.0935, 0.0040, 0.001), (0.0985, 0.0085, 0.001), (0.0985, -0.0060, 0.002), (0.0940, -0.0075, 0.002)], -0.0165, -0.0095)
    parts.append(shape(lever, 0.0008, [box(-0.03, 0.0, 0.0978, 0.11, z, z + 0.0009) for z in (-0.0045, -0.0024, -0.0003)], 0.0002))

    # Loading gate seen from below, and the bolt in the port with its claw and rail.
    parts.append(shape(slab("bright", [(0.106, 0.026, 0.002), (0.158, 0.030, 0.002), (0.158, 0.032), (0.106, 0.029)], 0.0112), 0.0006,
                       [box(-0.0030, 0.0030, 0.112, 0.149, 0.02, 0.05)], 0.0004))
    parts.append(lathe("bright", [(0.046, 0.0125), (0.118, 0.0125), (0.120, 0.0112), (0.137, 0.0112), (0.138, 0.0104)], (0.0050, 0.0770), bevel=0.0006, tools=[
        *[box(0.0150, 0.03, 0.057 + i * 0.0036, 0.0588 + i * 0.0036, 0.05, 0.10) for i in range(5)],
        slab("steel", [(0.080, 0.0700, 0.002), (0.096, 0.0700, 0.002), (0.104, 0.0790, 0.002), (0.088, 0.0790, 0.002)], 0.0135, 0.03)]))
    parts.append(shape(slab("steel", rect(0.092, 0.1385, 0.0745, 0.0795, 0.001), 0.0150, 0.0182), 0.0006,
                       [box(0.0176, 0.03, 0.098, 0.1095, 0.07, 0.09)], 0.0003))
    parts.append(stud((0.0168, 0.114, 0.0690), (0.9, 0, -0.45), 0.0016, "roll", high=0.0004))
    return parts


def barrels():
    """Barrel with a slotted heat shield, and the magazine tube below."""
    at, low = (0, BORE_Z), (0, TUBE_Z)
    parts = [ring("steel", [
        (0.150, 0.0095), (0.150, 0.0150), (0.184, 0.0150), (0.188, 0.0122), (0.566, 0.0118), (0.568, 0.0126), (0.570, 0.0126), (0.572, 0.0132),
        (0.606, 0.0132), (0.609, 0.0122), (0.609, 0.0106), (0.6070, 0.0096), (0.45, 0.0094), (0.45, 0.0060), (0.44, 0.0060)], at, sides=40, bevel=0.0005)]
    parts.append(shape(turned("Dark", "rubber", [(0.44, 0.0092), (0.452, 0.0092)], at, sides=16), 0))
    # The choke, with a knurled band to turn it.
    parts.append(knurled("steel", 0.5995, 0.6055, 0.0138, (0, 0, BORE_Z), sides=40, rows=5, deep=0.0004, bore=1))
    arc = [math.radians(-14 + i * 208 / 20) for i in range(21)]
    shield = section("Shield", "panel", [(0.0178 * math.cos(a), BORE_Z + 0.0178 * math.sin(a)) for a in arc]
                     + [(0.0160 * math.cos(a), BORE_Z + 0.0160 * math.sin(a)) for a in reversed(arc)], 0.172, 0.500)
    tools = []
    for i in range(7):
        y = 0.196 + i * 0.041
        tools.append(from_above("t", "steel", soft([(-0.0036, y, 0.0035), (0.0036, y, 0.0035), (0.0036, y + 0.026, 0.0035), (-0.0036, y + 0.026, 0.0035)]), 0.09, 0.12))
        tools += [slab("steel", slot(y, y + 0.026, BORE_Z + 0.0065, 0.0034), *between(side, 0.008, 0.03)) for side in (1, -1)]
    parts.append(shape(shield, 0.0005, tools, 0.0004, 1))
    # Rolled ends that keep it stiff.
    for y in (0.1735, 0.4985):
        parts.append(sweep("panel", [(0.0179 * math.cos(a), y, BORE_Z + 0.0179 * math.sin(a)) for a in arc], 0.0010, 6))
    parts += studs(0.0172, [(0.181, BORE_Z + 0.001), (0.490, BORE_Z + 0.001)], 0.0026, "star", high=0.0012)
    parts.append(lathe("steel", [(0.150, 0.0112), (0.520, 0.0112)], low, sides=32))
    parts.append(ring("steel", [(0.5190, 0.0100), (0.5190, 0.0122), (0.5225, 0.0122), (0.5225, 0.0100)], low, sides=28, bevel=0.0003))
    parts.append(knurled("steel", 0.5228, 0.5480, 0.0128, (0, 0, TUBE_Z), sides=36, rows=11, deep=0.0005))
    parts.append(lathe("steel", [(0.547, 0.0118), (0.5500, 0.0112), (0.5525, 0.0096), (0.556, 0.0060)], low, sides=28))
    parts.append(stud((0, 0.5560, TUBE_Z), AHEAD, 0.0050, "slot", high=0.0004))
    clamp = bar("receiver", mirror([
        (0.0100, 0.0430, 0.006), (0.0165, 0.0565, 0.006), (0.0128, 0.0700, 0.004), (0.0170, 0.0850, 0.007), (0.0090, 0.1005, 0.006)]), 0.502, 0.518)
    parts.append(shape(clamp, 0.0014, [*[sink((side * 0.0150, 0.510, 0.0700), (side, 0, 0), 0.0036, 0.0014) for side in (1, -1)],
                                       *[box(*between(side, 0.0100, 0.03), 0.50, 0.52, 0.0695, 0.0705) for side in (1, -1)]], 0.0004))
    parts += studs(0.0132, [(0.510, 0.0700)], 0.0030, "hex", high=0.0012)
    parts.append(sweep("steel", [(-0.0150, 0.5065, 0.0560), (-0.0205, 0.5065, 0.0550), (-0.0228, 0.5080, 0.0510), (-0.0228, 0.5120, 0.0510), (-0.0205, 0.5135, 0.0550), (-0.0150, 0.5135, 0.0560)], 0.0012))
    # A bright bead in front, on a ramp with fine steps.
    ramp = slab("steel", [(0.5735, 0.096), (0.5985, 0.096), (0.5985, 0.1076, 0.001), (0.5860, 0.1082, 0.004), (0.5735, 0.1010, 0.001)], 0.0034)
    parts.append(shape(ramp, 0.0009, [box(-0.01, 0.01, 0.5738 + i * 0.0022, 0.5745 + i * 0.0022, 0.1008 + i * 0.0013, 0.12) for i in range(5)], 0))
    parts.append(lathe("bead", [(0.5760, 0.0010), (0.5765, 0.0024), (0.5930, 0.0024), (0.5940, 0.0010)], (0, SIGHT_Z), sides=18, bevel=0))
    return parts


def saddle():
    """Spare shells, on the side you see."""
    plate = slab("polymer", rect(-0.032, 0.114, 0.0480, 0.0785, 0.005), -0.0262, -0.0215)
    parts = [shape(plate, 0.0014)]
    parts += [stud((-0.0260, y, 0.0632), (-1, 0, 0), 0.0024, "star", high=0.0008) for y in (-0.0294, 0.1114)]
    for i in range(5):
        y = -0.0155 + i * 0.0278
        cup = ring("polymer", [(0.0530, 0.0102), (0.0530, 0.0126), (0.0572, 0.0126), (0.0580, 0.0121), (0.0670, 0.0121), (0.0678, 0.0126), (0.0720, 0.0126), (0.0720, 0.0102)],
                   sides=24, bevel=0.0005)
        parts.append(stand_up(cup, -0.0372, y))
        # A tongue that lets the cup give a little.
        parts.append(shape(slab("polymer", rect(y - 0.0030, y + 0.0030, 0.0590, 0.0660, 0.001), -0.0500, -0.0480), 0.0005, segments=1))
        if i != 3:  # One is already used.
            parts += standing_shell(-0.0372, y, 0.0360)
    return parts


def stock():
    """Solid, with a soft cheek strip, a sling slot and a pad."""
    outline = [(-0.070, 0.088, 0.004), (-0.105, 0.0800, 0.030), (-0.150, 0.0880, 0.020), (-0.258, 0.0862, 0.004), (-0.266, -0.044, 0.006), (-0.236, -0.050, 0.012),
               (-0.150, 0.012, 0.050), (-0.092, 0.020, 0.020), (-0.070, 0.014, 0.004)]
    body = prism("Stock", "polymer", fillet(outline, 5), -0.0185, 0.0185, lambda y, z: 0.86 + 0.20 * step(-0.09, -0.24, y))
    panel = [(-0.244, 0.006, 0.006), (-0.244, 0.064, 0.006), (-0.160, 0.064, 0.008), (-0.176, 0.030, 0.012)]
    cup, hole = zip(*[sling_cup((side * 0.0192, -0.2340, -0.0120), (side, 0, 0)) for side in (1, -1)])
    tools = [slab("steel", slot(-0.248, -0.222, -0.0315, 0.0040), 0.04), *hole, *pockets(panel, 0.0170),
             # Seam of the mould, and the bed of the strip.
             slab("steel", [(-0.06, 0.0790), (-0.105, 0.0785), (-0.150, 0.0870), (-0.27, 0.0851), (-0.27, 0.12), (-0.06, 0.12)], 0.0003),
             from_above("t", "steel", soft([(-0.0118, -0.2480, 0.004), (0.0118, -0.2480, 0.004), (0.0118, -0.1480, 0.004), (-0.0118, -0.1480, 0.004)]), 0.0835, 0.12),
             # Steps that run into the neck.
             *[t for i in range(4) for t in pockets([(-0.0870 - i * 0.0072, 0.034), (-0.0840 - i * 0.0072, 0.034), (-0.0870 - i * 0.0072, 0.066), (-0.0900 - i * 0.0072, 0.066)], 0.0150)]]
    parts = [shape(body, 0.0062, tools, 0.0007, 4, grid=0.030), *cup]
    strip = slab("rubber", [(-0.2475, 0.080), (-0.2475, 0.0878, 0.003), (-0.1485, 0.0894, 0.003), (-0.1485, 0.080)], 0.0113)
    parts.append(shape(strip, 0.0022, [box(-0.02, 0.02, y, y + 0.0013, 0.0868 + 0.016 * (y + 0.2475), 0.12) for y in (-0.2410 + i * 0.0056 for i in range(16))], 0.0003))
    for side in (1, -1):
        for i in range(7):  # Ribs inside the panel.
            y = -0.2350 + i * 0.0100
            rib = slab("polymer", [(y, 0.0165 + max(0, i - 3) * 0.0040, 0.001), (y + 0.0045, 0.0165 + max(0, i - 3) * 0.0040, 0.001), (y + 0.0105, 0.0560, 0.001), (y + 0.0060, 0.0560, 0.001)], *between(side, 0.0160, 0.0182))
            parts.append(shape(rib, 0.0006, segments=1))
    parts.append(letters(">PA6-GF30<", 0.0036, (-0.01935, -0.2280, 0.0715), (-1, 0, 0), mat="polymer", thick=0.0003, wear=0.3))
    # Steel collar where it meets the receiver, and the pad.
    parts.append(shape(bar("steel", mirror([(0.0120, 0.0180, 0.003), (0.0176, 0.0260, 0.004), (0.0176, 0.0800, 0.005), (0.0120, 0.0905, 0.004)]), -0.0785, -0.0730), 0.0009))
    parts.append(shape(slab("steel", [(-0.2560, 0.0856, 0.002), (-0.2582, 0.0856, 0.002), (-0.2662, -0.0430, 0.002), (-0.2640, -0.0430, 0.002)], 0.0188), 0.0006))
    parts.append(butt_pad([(-0.2575, 0.0862, 0.002), (-0.2695, 0.0862, 0.008), (-0.2735, 0.0500, 0.03), (-0.2745, 0.0100, 0.03), (-0.2825, -0.0440, 0.009), (-0.2655, -0.0445, 0.002)],
                          0.0193, lambda z: -0.2690 - 0.0105 * step(0.085, -0.055, z), -0.0320, 17))
    return parts


def body():
    return join("Body", grip() + receiver() + barrels() + saddle() + stock())


def pump():
    """Slides along Y on the magazine tube. The left hand is fitted to its outside."""
    y0, y1 = 0.212, 0.430
    hull = bar("panel", mirror([(0.0150, 0.0395, 0.002), (0.0245, 0.0520, 0.003), (0.0245, 0.0760, 0.002), (0.0205, 0.0800, 0.001)]), y0, y1)
    tools = [turned("t", "panel", [(y0 - 0.01, 0.0119), (y1 + 0.01, 0.0119)], (0, TUBE_Z), sides=28),
             turned("t", "panel", [(y0 - 0.01, 0.0190), (y1 + 0.01, 0.0190)], (0, BORE_Z), sides=32),
             slab("steel", [(y1 - 0.030, 0.03), (y1 + 0.01, 0.03), (y1 + 0.01, 0.062)], 0.04)]
    for i in range(14):
        y = y0 + 0.018 + i * 0.0128
        tools += pockets([(y, 0.0560, 0.0012), (y + 0.0050, 0.0560, 0.0012), (y + 0.0080, 0.0740, 0.0012), (y + 0.0030, 0.0740, 0.0012)], 0.0229)
    tools += [sink((side * 0.0245, y, 0.0650), (side, 0, 0), 0.0036, 0.0012) for side in (1, -1) for y in (y0 + 0.0090, y1 - 0.0085)]
    parts = [shape(hull, 0.0013, tools, 0.0006)]
    parts += studs(0.0233, [(y0 + 0.0090, 0.0650), (y1 - 0.0085, 0.0650)], 0.0027, "star", high=0.0011)
    for side in (1, -1):
        parts.append(comb("rubber", 17, 0.0092, 0.0052, 0.0052, 0.0012, (side * 0.01975, 0.236, 0.04575), (side * 0.0125, 0, -0.0095)))
        # Action bars that run back into the receiver.
        parts.append(shape(slab("bright", rect(0.085, y0 + 0.012, 0.0580, 0.0660, 0.001), *between(side, 0.0145, 0.0170)), 0.0005, segments=1))
    return join("Pump", parts)


def loose_shell():
    """The empty one that flies out. Its middle is the origin."""
    return join("Shell", shell(-0.029, 0.0, 0.0, sides=28))


reset()
save_long("shotgun", [body(), pump(), trigger(), loose_shell(), join("Scope", scope()), join("Sight", iron_sight())], ("Shell",), [
    ((0, -0.05, -0.05), (0.03, 0.04, 0.06), 0.55),       # grip
    ((0, 0.32, 0.055), (0.04, 0.10, 0.03), 0.6),         # pump
    ((0, 0.33, 0.0565), (0.012, 0.17, 0.012), 0.7),      # tube it slides on
    ((0.005, 0.09, 0.077), (0.02, 0.05, 0.02), 0.7),     # bolt
    ((0, 0.132, 0.022), (0.02, 0.035, 0.012), 0.7),      # loading gate
    ((0, -0.022, 0.018), (0.03, 0.010, 0.010), 0.7),     # safety
    ((0, -0.195, 0.089), (0.02, 0.055, 0.012), 0.5),     # cheek
    ((0, 0.040, -0.010), (0.006, 0.010, 0.020), 0.7),    # trigger
    ((0, 0.60, 0.085), (0.02, 0.020, 0.02), 0.5)], unused=("Scope",))
