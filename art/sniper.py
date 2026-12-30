"""Original bolt-action sniper rifle for the demolition class. The bolt, the
magazine and the trigger are separate, and so is the empty case that flies out.

The origin is at the top of the grip, forward is +Y. The grip is the one every
gun has. The fore-end and the bolt knob have hands of their own, see art/grips.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

# The same as in SniperMotion and SniperView.
BORE_Z = 0.0820
SCOPE_Z = 0.1500
KNOB = (0.0560, -0.0060, 0.0500)
FRONT = 0.212


def tube(name, mat, y0, y1, outer, inner, z=BORE_Z, bevel=0.0006, sides=56):
    """A pipe along the barrel."""
    pipe = turned(name, mat, [(y0, outer), (y1, outer)], (0, z), sides=sides)
    return finish(cut(pipe, turned("t", mat, [(y0 - 0.01, inner), (y1 + 0.01, inner)], (0, z), sides=40)), bevel, 2)


def mirrored(make):
    return [make(side) for side in (1, -1)]


def between(side, a, b):
    return min(side * a, side * b), max(side * a, side * b)


def action():
    """The round steel receiver. The bolt slides through it."""
    parts = []
    ring = turned("Action", "receiver", [
        (-0.070, 0.0170), (-0.066, 0.0185), (0.196, 0.0185), (0.198, 0.0172), (0.212, 0.0172)], (0, BORE_Z), sides=72)
    ring = cut(ring,
               turned("t", "receiver", [(-0.09, 0.0108), (0.18, 0.0108)], (0, BORE_Z), sides=40),
               # Ejection port, open to the right and a little upwards.
               prism("t", "receiver", rect(0.052, 0.140, 0.0790, 0.1080, 0.006), 0.0035, 0.04),
               # Cut for the bolt handle at the back.
               prism("t", "receiver", rect(-0.09, 0.0160, 0.0600, 0.1080, 0.004), 0.0060, 0.04),
               # Opening for the magazine below.
               prism("t", "receiver", rect(0.1005, 0.1615, 0.05, 0.080, 0.003), -0.0110, 0.0110))
    parts.append(finish(ring, 0.0009))
    # Recoil lug and barrel nut.
    parts.append(finish(turned("Nut", "steel", [(0.2125, 0.0190), (0.236, 0.0190)], (0, BORE_Z), sides=20), 0.0009, 2))
    # Bolt release on the left.
    parts.append(finish(prism("Release", "steel", rect(-0.046, -0.018, 0.0785, 0.0860, 0.003), -0.0212, -0.0175), 0.0007, 2))
    for y in (0.040, 0.160):
        parts.append(screw(-0.0184, y, BORE_Z, 0.0026, -1))
    return parts


def rail():
    parts = [finish(section("Rail", "receiver", [
        (-0.0100, 0.0950), (0.0100, 0.0950), (0.0085, 0.1030), (-0.0085, 0.1030)], -0.060, 0.190), 0.0004, 2)]
    # Open above the port, so cases get out.
    parts[0] = finish(cut(parts[0], prism("t", "receiver", rect(0.054, 0.138, 0.09, 0.0985, 0.003), 0.0030, 0.03)), 0.0003, 1)
    for i in range(25):
        y = -0.059 + i * 0.01
        parts.append(finish(section("Tooth", "receiver", [
            (-0.0080, 0.1025), (0.0080, 0.1025), (0.0106, 0.1050), (0.0106, 0.1062), (0.0088, 0.1080),
            (-0.0088, 0.1080), (-0.0106, 0.1062), (-0.0106, 0.1050)], y, y + 0.0052), 0.0004, 2))
    return parts


def chassis():
    parts = []
    lower = prism("Lower", "olive", [
        (-0.076, 0.070, 0.004), (-0.076, 0.010, 0.010), (-0.048, 0.000, 0.004), (0.086, 0.000, 0.004),
        (0.094, -0.026, 0.004), (0.168, -0.026, 0.004), (0.180, 0.014, 0.014), (FRONT, 0.026, 0.006), (FRONT, 0.074, 0.003)], -0.0205, 0.0205)
    lower = cut(lower,
                turned("t", "olive", [(-0.10, 0.0186), (0.25, 0.0186)], (0, BORE_Z), sides=56),
                prism("t", "olive", rect(0.1005, 0.1615, -0.05, 0.080, 0.003), -0.0135, 0.0135),
                prism("t", "olive", rect(0.028, 0.066, -0.01, 0.02, 0.002), -0.006, 0.006),
                # Room for the bolt handle and the hand that works it.
                prism("t", "olive", [(-0.09, 0.0560, 0.004), (0.020, 0.0560, 0.006), (0.020, 0.09), (-0.09, 0.09)], 0.0120, 0.03),
                *[prism("t", "olive", [(0.104, -0.016, 0.003), (0.160, -0.016, 0.003), (0.168, 0.016, 0.004), (0.112, 0.016, 0.004)],
                        *between(side, 0.0193, 0.03)) for side in (1, -1)],
                *[prism("t", "olive", rect(0.034, 0.090, 0.0360, 0.0520, 0.005), *between(side, 0.0195, 0.03)) for side in (1, -1)])
    parts.append(finish(lower, 0.0013))
    lip = prism("Lip", "olive", rect(0.0905, 0.1715, -0.0310, -0.0245, 0.002), -0.0222, 0.0222)
    parts.append(finish(cut(lip, prism("t", "olive", rect(0.1005, 0.1615, -0.05, 0.0, 0.003), -0.0135, 0.0135)), 0.0012))
    # Paddle that lets go of the magazine.
    parts.append(finish(prism("Paddle", "steel", [(0.0905, -0.006, 0.002), (0.0965, -0.006, 0.002), (0.0945, -0.036, 0.002), (0.0890, -0.036, 0.002)], -0.0070, 0.0070), 0.0008, 2))

    # Fore-end: broad and flat below, open above so the barrel touches nothing.
    outline = [(-0.0170, 0.0270, 0.004), (0.0170, 0.0270, 0.004), (0.0268, 0.0400, 0.006), (0.0268, 0.0660, 0.004), (0.0215, 0.0790, 0.003),
               (-0.0215, 0.0790, 0.003), (-0.0268, 0.0660, 0.004), (-0.0268, 0.0400, 0.006)]
    fore = section("ForeEnd", "olive", outline, FRONT - 0.001, 0.478)
    tools = [turned("t", "olive", [(0.20, 0.0180), (0.50, 0.0180)], (0, BORE_Z), sides=48),
             section("t", "olive", rect(-0.0180, 0.0180, 0.0800, 0.12), 0.20, 0.50),
             prism("t", "olive", [(0.446, 0.02), (0.49, 0.02), (0.49, 0.052)], -0.04, 0.04)]
    for side in (1, -1):
        for i in range(5):
            y = 0.236 + i * 0.046
            tools.append(prism("t", "olive", slot(y, y + 0.032, 0.0530, 0.0038), *between(side, 0.0225, 0.04)))
    for i in range(4):
        y = 0.244 + i * 0.046
        tools.append(section("t", "olive", rect(-0.0038, 0.0038, 0.02, 0.0315, 0.002), y, y + 0.032))
    parts.append(finish(cut(fore, *tools), 0.0012))
    for side in (1, -1):
        for y in (0.222, 0.4665):
            parts.append(screw(side * 0.0266, y, 0.0530, 0.0032, side))
        # Rubber strips where the hand holds it.
        for i in range(18):
            y = 0.254 + i * 0.0092
            rib = prism("Rib", "rubber", rect(y, y + 0.0052, -0.0011, 0.0011, 0.0007), -0.0050, 0.0050)
            normal = Vector((side * 0.0130, 0, -0.0098)).normalized()
            turn = Vector((0, 0, 1)).rotation_difference(normal).to_matrix().to_4x4()
            rib.data.transform(Matrix.Translation(Vector((side * 0.0219, 0, 0.0335))) @ turn)
            parts.append(finish(rib, 0.0004, 2))
    return parts


def barrel():
    parts = []
    profile = turned("Barrel", "steel", [
        (0.200, 0.0160), (0.262, 0.0160), (0.300, 0.0132), (0.640, 0.0108), (0.700, 0.0104)], (0, BORE_Z), sides=72)
    flutes = []
    for i in range(6):
        a = i / 6 * math.tau + math.radians(30)
        flute = turned("t", "steel", [(0.330, 0.0010), (0.340, 0.0034), (0.610, 0.0034), (0.620, 0.0010)], sides=20)
        flute.data.transform(Matrix.Translation((0.0138 * math.cos(a), 0, BORE_Z + 0.0138 * math.sin(a))))
        flutes.append(flute)
    parts.append(finish(cut(profile, *flutes), 0.0005, 2))
    brake = turned("Brake", "steel", [
        (0.6920, 0.0118), (0.6950, 0.0130), (0.7020, 0.0130), (0.7050, 0.0158), (0.7760, 0.0158), (0.7800, 0.0142)], (0, BORE_Z), sides=64)
    tools = [turned("t", "steel", [(0.7000, 0.0056), (0.79, 0.0056)], (0, BORE_Z), sides=32)]
    for i in range(3):
        y = 0.7120 + i * 0.0200
        tools.append(prism("t", "steel", [(y, 0.0735, 0.002), (y + 0.0110, 0.0735, 0.002), (y + 0.0070, 0.0905, 0.002), (y - 0.0040, 0.0905, 0.002)], -0.03, 0.03))
    # Flat sides.
    tools += [prism("t", "steel", rect(0.69, 0.79, 0.05, 0.11), *between(side, 0.0136, 0.03)) for side in (1, -1)]
    parts.append(finish(cut(brake, *tools), 0.0007, 2))
    return parts


def bipod():
    """Folded forwards under the barrel, ahead of the hand."""
    parts = [finish(prism("BipodBlock", "steel", [(0.440, 0.0280, 0.003), (0.476, 0.0280, 0.003), (0.482, 0.0470, 0.003), (0.446, 0.0400, 0.003)], -0.0140, 0.0140), 0.0010, 2),
             finish(turned("BipodPin", "steel", [(-0.0230, 0.0045), (0.0230, 0.0045)], (0.4700, 0.0360), "X", 28), 0.0006, 2)]
    for side in (1, -1):
        x = side * 0.0185
        rows = [(0.464, 0.0056), (0.476, 0.0064), (0.560, 0.0064), (0.562, 0.0074), (0.572, 0.0074), (0.574, 0.0046), (0.640, 0.0046)]
        parts.append(finish(turned("Leg", "steel", rows, (x, 0.0370), sides=28), 0.0005, 2))
        parts.append(finish(turned("Foot", "rubber", [(0.638, 0.0060), (0.642, 0.0076), (0.660, 0.0076), (0.664, 0.0052)], (x, 0.0370), sides=28), 0.0008, 2))
        parts.append(finish(turned("LegLock", "polymer", [(x, 0.0030), (x + side * 0.0095, 0.0030)], (0.567, 0.0370), "X", 20), 0.0004, 2))
    return parts


def stock():
    """Skeleton stock. Its top stays low, because the bolt comes back over it."""
    parts = []
    frame = prism("Stock", "olive", [
        (-0.072, 0.066, 0.004), (-0.172, 0.0640, 0.010), (-0.190, 0.0560, 0.010), (-0.270, 0.0560, 0.006), (-0.274, -0.040, 0.008), (-0.246, -0.046, 0.010),
        (-0.206, -0.020, 0.016), (-0.160, 0.016, 0.040), (-0.094, 0.018, 0.018), (-0.072, 0.012, 0.004)], -0.0165, 0.0165)
    frame = cut(frame,
                prism("t", "olive", [(-0.112, 0.0300, 0.006), (-0.112, 0.0530, 0.006), (-0.176, 0.0510, 0.006), (-0.176, 0.0300, 0.012)], -0.03, 0.03),
                prism("t", "olive", [(-0.200, 0.0400, 0.006), (-0.252, 0.0400, 0.006), (-0.254, -0.026, 0.006), (-0.246, -0.027, 0.006), (-0.200, 0.004, 0.012)], -0.03, 0.03))
    parts.append(finish(frame, 0.0024))
    # Cheek rest on two posts, behind the reach of the bolt.
    for y in (-0.206, -0.250):
        parts.append(finish(stand_up(turned("Post", "steel", [(0.045, 0.0042), (0.078, 0.0042)], sides=24), 0.0, y), 0.0003, 1))
    cheek = section("Cheek", "polymer", [
        (-0.0190, 0.0660, 0.004), (0.0190, 0.0660, 0.004), (0.0195, 0.0830, 0.008), (0.0100, 0.0935, 0.008), (-0.0100, 0.0935, 0.008), (-0.0195, 0.0830, 0.008)], -0.268, -0.186)
    parts.append(finish(cheek, 0.0030, 4))
    parts.append(finish(turned("Wheel", "steel", [(0.0160, 0.0085), (0.0215, 0.0085)], (-0.228, 0.0490), "X", 18), 0.0008, 2))
    # Two spacers and a ribbed pad.
    for y in (-0.2795, -0.2855):
        parts.append(finish(prism("Spacer", "polymer", rect(y, y + 0.0050, -0.038, 0.0620, 0.003), -0.0165, 0.0165), 0.0006, 2))
    parts.append(finish(prism("PadCore", "rubber", rect(-0.2960, -0.2850, -0.044, 0.0700, 0.004), -0.0155, 0.0155), 0.0010, 2))
    for i in range(12):
        z = -0.046 + i * 0.0100
        parts.append(finish(prism("Pad", "rubber", rect(-0.3040, -0.2920, z, z + 0.0076, 0.003), -0.0185, 0.0185), 0.0014, 2))
    return parts


def scope():
    """Long tube with turrets. SCOPE_Z is the middle; the eye goes to its back end."""
    at = (0, SCOPE_Z)
    parts = []
    hull = turned("Tube", "receiver", [
        (-0.0900, 0.0205), (-0.0880, 0.0222), (-0.0520, 0.0222), (-0.0490, 0.0212), (-0.0300, 0.0205), (-0.0060, 0.0150), (0.0600, 0.0150),
        (0.0640, 0.0178), (0.1040, 0.0178), (0.1080, 0.0150), (0.1750, 0.0150), (0.2150, 0.0270), (0.2200, 0.0282), (0.2780, 0.0282), (0.2800, 0.0270)], at, sides=80)
    hull = cut(hull, turned("t", "receiver", [(-0.10, 0.0190), (-0.0780, 0.0180)], at, sides=56),
               turned("t", "receiver", [(0.2560, 0.0245), (0.29, 0.0252)], at, sides=56))
    parts.append(finish(hull, 0.0007, 2))
    # Rubber zoom ring with ridges, and a lever on it.
    for i in range(30):
        a = i / 30 * math.tau
        rib = prism("Zoom", "rubber", rect(-0.0440, -0.0330, -0.0010, 0.0010, 0.0004), -0.0012, 0.0012)
        rib.data.transform(Matrix.Translation((0.0212 * math.cos(a), 0, SCOPE_Z + 0.0212 * math.sin(a))) @ Matrix.Rotation(-a, 4, "Y"))
        parts.append(finish(rib, 0.0003, 1))
    lever = finish(prism("Lever", "steel", rect(-0.0420, -0.0350, 0.0190, 0.0330, 0.002), -0.0022, 0.0022), 0.0007, 2)
    lever.data.transform(Matrix.Translation((0, 0, SCOPE_Z)) @ Matrix.Rotation(math.radians(-52), 4, "Y"))
    parts.append(lever)
    # Turrets: height on top, wind on the right, focus on the left.
    knob = [(0.0150, 0.0105), (0.0230, 0.0105), (0.0235, 0.0128), (0.0370, 0.0128), (0.0385, 0.0116)]
    top = turned("Turret", "receiver", [(SCOPE_Z + p, r) for p, r in knob], sides=40)
    parts.append(finish(stand_up(top, 0.0, 0.0840), 0.0006, 2))
    for side, long in ((1, 0.0350), (-1, 0.0310)):
        rows = [(side * p, r) for p, r in knob[:3]] + [(side * long, 0.0124), (side * (long + 0.0014), 0.0112)]
        parts.append(finish(turned("Turret", "receiver", rows, (0.0840, SCOPE_Z), "X", 40), 0.0006, 2))
    for i in range(20):
        a = i / 20 * math.tau
        for way in ("top", "right", "left"):
            rib = prism("Knurl", "steel", rect(-0.0050, 0.0050, -0.0006, 0.0006), -0.0007, 0.0007)
            spin = Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0.0128, 0, 0))
            lay = {"top": Matrix.Translation((0, 0.0840, SCOPE_Z + 0.0305)) @ Matrix.Rotation(math.radians(90), 4, "X"),
                   "right": Matrix.Translation((0.0290, 0.0840, SCOPE_Z)) @ Matrix.Rotation(math.radians(90), 4, "Z"),
                   "left": Matrix.Translation((-0.0270, 0.0840, SCOPE_Z)) @ Matrix.Rotation(math.radians(90), 4, "Z")}[way]
            rib.data.transform(lay @ spin)
            parts.append(finish(rib, 0))
    # Rings that hold it on the rail.
    for y in (0.014, 0.134):
        base = section("RingBase", "receiver", [
            (-0.0150, 0.1035, 0.002), (0.0150, 0.1035, 0.002), (0.0150, 0.1110, 0.002), (0.0110, 0.1180, 0.004), (0.0170, 0.1360, 0.004), (0.0205, SCOPE_Z - 0.0010, 0.002),
            (-0.0205, SCOPE_Z - 0.0010, 0.002), (-0.0170, 0.1360, 0.004), (-0.0110, 0.1180, 0.004), (-0.0150, 0.1110, 0.002)], y, y + 0.022)
        parts.append(finish(cut(base, turned("t", "receiver", [(y - 0.01, 0.0149), (y + 0.04, 0.0149)], at, sides=48)), 0.0008, 2))
        cap = section("RingCap", "receiver", [
            (-0.0205, SCOPE_Z + 0.0004, 0.002), (0.0205, SCOPE_Z + 0.0004, 0.002), (0.0205, SCOPE_Z + 0.0060, 0.002), (0.0120, SCOPE_Z + 0.0185, 0.006),
            (-0.0120, SCOPE_Z + 0.0185, 0.006), (-0.0205, SCOPE_Z + 0.0060, 0.002)], y, y + 0.022)
        parts.append(finish(cut(cap, turned("t", "receiver", [(y - 0.01, 0.0149), (y + 0.04, 0.0149)], at, sides=48)), 0.0008, 2))
        parts.append(screw(0.0149, y + 0.011, 0.1070, 0.0036, 1))
    parts.append(finish(turned("Eyepiece", "glass", [(-0.0815, 0.0183), (-0.0795, 0.0183)], at, sides=48), 0))
    parts.append(finish(turned("Front", "glass", [(0.2585, 0.0247), (0.2605, 0.0247)], at, sides=48), 0))
    return parts


def body():
    parts = grip_parts() + action() + rail() + chassis() + barrel() + bipod() + stock() + scope()
    for side in (1, -1):
        x = side * 0.0205
        for y, z in ((-0.058, 0.026), (0.196, 0.040)):
            parts.append(screw(x, y, z, 0.0042, side))
        for y, z in ((0.048, 0.024), (0.012, 0.014)):
            parts.append(finish(turned("Pin", "steel", [(x - side * 0.002, 0.0026), (x + side * 0.0006, 0.0026)], (y, z), "X", 24), 0.0003, 2))
        parts.append(finish(turned("Safety", "steel", [(x - side * 0.002, 0.0046), (x + side * 0.0036, 0.0046)], (-0.030, 0.024), "X", 32), 0.0006, 2))
    return join("Body", parts)


def bolt():
    """Closed and turned down. The game turns it around BORE_Z and pulls it back."""
    at = (0, BORE_Z)
    main = turned("Bolt", "bright", [(-0.060, 0.0100), (0.137, 0.0100), (0.139, 0.0086)], at, sides=48)
    flutes = []
    for i in range(6):
        a = i / 6 * math.tau
        flute = turned("t", "bright", [(0.014, 0.0008), (0.020, 0.0022), (0.112, 0.0022), (0.118, 0.0008)], sides=16)
        flute.data.transform(Matrix.Translation((0.0106 * math.cos(a), 0, BORE_Z + 0.0106 * math.sin(a))))
        flutes.append(flute)
    parts = [finish(cut(main, *flutes), 0.0005, 2)]
    parts.append(finish(turned("Shroud", "steel", [(-0.0880, 0.0070), (-0.0860, 0.0098), (-0.0600, 0.0104)], at, sides=40), 0.0008, 2))
    parts.append(finish(turned("Cocked", "bead", [(-0.0905, 0.0030), (-0.0870, 0.0036)], at, sides=20), 0.0004, 1))
    # Handle: a root on the bolt, an arm that sweeps down and back, and a knob.
    root, tip = Vector((0.0085, 0.0060, BORE_Z - 0.0030)), Vector(KNOB)
    way = (tip - root).normalized()
    turn = Vector((0, 1, 0)).rotation_difference(way).to_matrix().to_4x4()
    long = (tip - root).length
    arm = turned("Arm", "bright", [(0.0, 0.0072), (0.012, 0.0058), (long - 0.014, 0.0046), (long - 0.006, 0.0050)], sides=32)
    arm.data.transform(Matrix.Translation(root) @ turn)
    parts.append(finish(arm, 0.0006, 2))
    rows = [(-0.0130 + 0.0265 * i / 14, 0.0052 + 0.0050 * math.sin(math.pi * min(1.0, (i / 14) * 1.05)) ** 0.7) for i in range(15)]
    knob = turned("Knob", "steel", rows, sides=36)
    knob.data.transform(Matrix.Translation(tip) @ turn)
    parts.append(finish(knob, 0.0008, 2))
    for i in range(14):
        a = i / 14 * math.tau
        rib = prism("Knurl", "steel", rect(-0.0060, 0.0060, -0.0007, 0.0007), -0.0008, 0.0008)
        rib.data.transform(Matrix.Translation(tip) @ turn @ Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0.0101, 0, 0)))
        parts.append(finish(rib, 0))
    return join("Bolt", parts)


def cartridge(y, z, bullet=True):
    """A bottlenecked round, much longer than the rifle's."""
    rows = [(0.0, 0.0056), (0.0010, 0.0060), (0.0022, 0.0052), (0.0034, 0.0060), (0.0360, 0.0057), (0.0410, 0.0040), (0.0470, 0.0040)]
    parts = [finish(turned("Brass", "brass", [(y + p, r) for p, r in rows], (0, z), sides=28), 0.0002, 1)]
    if bullet:
        tip = [(0.0460, 0.0037), (0.0520, 0.0037), (0.0560, 0.0028), (0.0590, 0.0010)]
        parts.append(finish(turned("Tip", "copper", [(y + p * 0.92, r) for p, r in tip], (0, z), sides=24), 0))
    return parts


def magazine():
    """Straight steel box for five. Slides out along Z."""
    low = -0.1080
    case = prism("Case", "steel", [(0.1035, 0.0240, 0.002), (0.1590, 0.0240, 0.002), (0.1590, low, 0.003), (0.1035, low, 0.003)], -0.0122, 0.0122)
    tools = []
    for side in (1, -1):
        for y in (0.1120, 0.1440):
            tools.append(prism("t", "steel", rect(y, y + 0.0065, low + 0.014, -0.0400, 0.003), *between(side, 0.0112, 0.03)))
        for i in range(5):
            z = -0.0480 - i * 0.0112
            tools.append(turned("t", "steel", [(side * 0.0105, 0.0022), (side * 0.03, 0.0022)], (0.1312, z), "X", 20))
    tools.append(prism("t", "steel", rect(0.1060, 0.1565, 0.0150, 0.05), -0.0095, 0.0095))
    parts = [finish(cut(case, *tools), 0.0010)]
    parts.append(finish(prism("Foot", "polymer", [
        (0.1000, low + 0.006, 0.003), (0.1640, low + 0.006, 0.003), (0.1660, low - 0.008, 0.004), (0.1000, low - 0.006, 0.004)], -0.0148, 0.0148), 0.0014))
    parts += cartridge(0.1042, 0.0200)
    return join("Magazine", parts)


def empty_case():
    """What flies out. Its middle is the origin."""
    return join("Case", cartridge(-0.0235, 0.0, False))


if __name__ == "__main__":
    reset()
    save_gun("sniper", [body(), bolt(), magazine(), trigger(), empty_case()])
