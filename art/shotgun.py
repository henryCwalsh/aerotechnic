"""Original pump shotgun for the demolition class. The pump is separate.

The origin is at the top of the grip, forward is +Y. The pump has the same
shape and place as the rifle's handguard, so the fitted left hand holds it.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

BORE_Z = 0.0850
TUBE_Z = 0.0565
FRONT = 0.165
SCOPE_Z = 0.1400
SIGHT_Z = 0.1095


def shell(y, x, z, axis="Y", way=1):
    """A 12 gauge shell. way is where the open end points."""
    rows = [(0.0, 0.0108), (0.0012, 0.0112), (0.0022, 0.0101), (0.0150, 0.0101)]
    hull = [(0.0150, 0.0098), (0.0560, 0.0098), (0.0590, 0.0088), (0.0590, 0.0040), (0.0570, 0.0030)]
    at = {"Y": (x, z), "X": (y, z)}[axis]
    start = y if axis == "Y" else x
    place = lambda part: [(start + way * p, r) for p, r in part]
    return [finish(turned("Head", "brass", place(rows), at, axis, 28), 0.0002, 1),
            finish(turned("Hull", "shell", place(hull), at, axis, 28), 0.0004, 2)]


def standing_shell(x, y, z):
    """Brass at the bottom, as it sits in the side saddle."""
    out = []
    for part in shell(0.0, 0.0, 0.0):
        part.data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(90), 4, "X"))
        out.append(part)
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
    base = prism("Base", "receiver", [
        (-0.0220, 0.1000), (0.0260, 0.1000), (0.0260, 0.1022, 0.001), (0.0100, 0.1046, 0.002), (-0.0200, 0.1046, 0.001), (-0.0220, 0.1030)], -0.0095, 0.0095)
    parts = [finish(base, 0.0006, 2)]
    blade = section("Blade", "receiver", [
        (-0.0125, 0.1030), (0.0125, 0.1030), (0.0125, 0.1125, 0.0015), (0.0100, 0.1150, 0.0015), (0.0034, 0.1150, 0.0006),
        (0.0034, SIGHT_Z - 0.0010, 0.0016), (0.0018, SIGHT_Z - 0.0030, 0.0012), (-0.0018, SIGHT_Z - 0.0030, 0.0012), (-0.0034, SIGHT_Z - 0.0010, 0.0016),
        (-0.0034, 0.1150, 0.0006), (-0.0100, 0.1150, 0.0015), (-0.0125, 0.1125, 0.0015)], -0.0150, -0.0110)
    parts.append(finish(blade, 0.0004, 2))
    for side in (1, -1):
        parts.append(finish(turned("Dot", "bead", [(-0.0156, 0.0011), (-0.0149, 0.0011)], (side * 0.0072, SIGHT_Z), sides=20), 0))
        parts.append(screw(side * 0.0095, 0.002, 0.1022, 0.0016, side))
    return parts


def body():
    parts = grip_parts()
    # Receiver: one solid block, softened at the top, with the port on the right.
    upper = section("Upper", "receiver", [
        (-0.0190, 0.040), (0.0190, 0.040), (0.0220, 0.046), (0.0220, 0.0880, 0.007), (0.0120, 0.1010, 0.007),
        (-0.0120, 0.1010, 0.007), (-0.0220, 0.0880, 0.007), (-0.0220, 0.046)], -0.075, FRONT)
    upper = cut(upper,
                prism("t", "receiver", rect(0.050, 0.132, 0.0640, 0.0900, 0.007), 0.004, 0.04),
                prism("t", "receiver", [(-0.09, 0.094), (-0.09, 0.12), (-0.030, 0.12), (-0.058, 0.094, 0.02)], -0.04, 0.04),
                prism("t", "receiver", rect(-0.056, 0.034, 0.0560, 0.0590, 0.0014), 0.0210, 0.03),
                prism("t", "receiver", rect(0.142, 0.158, 0.02, 0.0820, 0.004), 0.0210, 0.03),
                prism("t", "receiver", rect(0.142, 0.158, 0.02, 0.0820, 0.004), -0.03, -0.0210))
    parts.append(finish(upper, 0.0016))
    lower = prism("Lower", "receiver", [
        (-0.072, 0.044, 0.002), (-0.072, 0.012, 0.010), (-0.048, 0.000, 0.004), (0.090, 0.000, 0.006),
        (0.112, 0.016, 0.014), (FRONT, 0.024, 0.006), (FRONT, 0.044, 0.002)], -0.0185, 0.0185)
    lower = cut(lower, prism("t", "receiver", rect(0.028, 0.066, -0.01, 0.02, 0.002), -0.006, 0.006),
                prism("t", "receiver", rect(0.104, 0.160, -0.01, 0.034, 0.004), -0.0125, 0.0125))
    parts.append(finish(lower, 0.0014))
    # Loading gate seen from below, and the bolt in the port.
    parts.append(finish(prism("Lifter", "bright", [(0.106, 0.026, 0.002), (0.158, 0.030, 0.002), (0.158, 0.032), (0.106, 0.029)], -0.0112, 0.0112), 0.0005, 2))
    parts.append(finish(turned("Bolt", "bright", [(0.046, 0.0125), (0.118, 0.0125), (0.120, 0.0112), (0.137, 0.0112)], (0.0050, 0.0770)), 0.0006, 2))
    parts.append(finish(prism("Extractor", "steel", rect(0.092, 0.121, 0.0745, 0.0795, 0.001), 0.0150, 0.0182), 0.0005, 2))

    # Barrel with a slotted heat shield, and the magazine tube below.
    barrel = turned("Barrel", "steel", [
        (0.150, 0.0150), (0.184, 0.0150), (0.188, 0.0122), (0.570, 0.0118), (0.572, 0.0132), (0.606, 0.0132), (0.609, 0.0122)], (0, BORE_Z), sides=64)
    parts.append(finish(cut(barrel, turned("t", "steel", [(0.45, 0.0095), (0.63, 0.0095)], (0, BORE_Z), sides=40)), 0.0006, 2))
    arc = [math.radians(a) for a in range(-14, 195, 11)]
    outer = [(0.0178 * math.cos(a), BORE_Z + 0.0178 * math.sin(a)) for a in arc]
    inner = [(0.0160 * math.cos(a), BORE_Z + 0.0160 * math.sin(a)) for a in reversed(arc)]
    shield = section("Shield", "panel", outer + inner, 0.172, 0.500)
    tools = []
    for i in range(7):
        y = 0.196 + i * 0.041
        tools.append(section("t", "panel", rect(-0.0036, 0.0036, 0.09, 0.12, 0.0), y, y + 0.026))
        for side in (1, -1):
            tools.append(prism("t", "panel", slot(y, y + 0.026, BORE_Z + 0.0065, 0.0034), min(side * 0.008, side * 0.03), max(side * 0.008, side * 0.03)))
    parts.append(finish(cut(shield, *tools), 0.0004, 2))
    for y in (0.176, 0.490):
        for side in (1, -1):
            parts.append(screw(side * 0.0176, y, BORE_Z + 0.001, 0.0026, side))
    parts.append(finish(turned("Tube", "steel", [
        (0.150, 0.0112), (0.520, 0.0112), (0.521, 0.0128), (0.548, 0.0128), (0.552, 0.0112), (0.556, 0.0060)], (0, TUBE_Z), sides=48), 0.0006, 2))
    for i in range(16):
        a = i / 16 * math.tau
        rib = prism("Knurl", "steel", rect(0.524, 0.544, -0.0008, 0.0008, 0.0003), -0.0010, 0.0010)
        rib.data.transform(Matrix.Translation((0.0128 * math.cos(a), 0, TUBE_Z + 0.0128 * math.sin(a))) @ Matrix.Rotation(-a, 4, "Y"))
        parts.append(finish(rib, 0.0002, 1))
    clamp = section("Clamp", "receiver", [
        (-0.0100, 0.0430, 0.006), (0.0100, 0.0430, 0.006), (0.0165, 0.0565, 0.006), (0.0128, 0.0700, 0.004), (0.0170, 0.0850, 0.007), (0.0090, 0.1005, 0.006),
        (-0.0090, 0.1005, 0.006), (-0.0170, 0.0850, 0.007), (-0.0128, 0.0700, 0.004), (-0.0165, 0.0565, 0.006)], 0.502, 0.518)
    parts.append(finish(clamp, 0.0010))
    for side in (1, -1):
        parts.append(screw(side * 0.0135, 0.510, 0.0700, 0.0030, side))
    # A bright bead in front.
    parts.append(finish(section("Ramp", "steel", [(-0.0042, 0.096), (0.0042, 0.096), (0.0026, 0.1080), (-0.0026, 0.1080)], 0.574, 0.598), 0.0006, 2))
    parts.append(finish(turned("Bead", "bead", [(0.5760, 0.0010), (0.5765, 0.0024), (0.5930, 0.0024), (0.5940, 0.0010)], (0, 0.1095), sides=24), 0))

    # Side saddle with spare shells, on the side you see.
    parts.append(finish(prism("Saddle", "polymer", rect(-0.030, 0.112, 0.0480, 0.0790, 0.004), -0.0262, -0.0215), 0.0010))
    for i in range(5):
        y = -0.0155 + i * 0.0278
        cup = turned("Cup", "polymer", [(0.0530, 0.0126), (0.0720, 0.0126)], sides=32)
        parts.append(finish(stand_up(cup, -0.0372, y), 0.0008, 2))
        if i != 3:  # One is already used.
            parts += standing_shell(-0.0372, y, 0.0360)

    # Stock: solid, with a cheek rest, a sling slot and a soft pad.
    stock = prism("Stock", "polymer", [
        (-0.070, 0.088, 0.004), (-0.105, 0.0800, 0.030), (-0.150, 0.0880, 0.020), (-0.262, 0.0860, 0.006), (-0.270, -0.044, 0.008), (-0.236, -0.050, 0.012),
        (-0.150, 0.012, 0.050), (-0.092, 0.020, 0.020), (-0.070, 0.014, 0.004)], -0.0185, 0.0185,
        lambda y, z: 0.86 + 0.20 * step(-0.09, -0.24, y))
    stock = cut(stock,
                prism("t", "polymer", slot(-0.246, -0.222, -0.022, 0.0040), -0.04, 0.04),
                prism("t", "polymer", [(-0.246, 0.012, 0.006), (-0.246, 0.060, 0.006), (-0.166, 0.060, 0.008), (-0.178, 0.032, 0.012)], 0.0168, 0.04),
                prism("t", "polymer", [(-0.246, 0.012, 0.006), (-0.246, 0.060, 0.006), (-0.166, 0.060, 0.008), (-0.178, 0.032, 0.012)], -0.04, -0.0168))
    parts.append(finish(stock, 0.0042, 4))
    parts.append(finish(prism("PadCore", "rubber", [(-0.2720, -0.043), (-0.2640, -0.043), (-0.2560, 0.085), (-0.2640, 0.085)], -0.0165, 0.0165), 0.0010, 2))
    for i in range(13):
        z = -0.044 + i * 0.0100
        y = -0.2700 + 0.0078 * (z + 0.044) / 0.128
        parts.append(finish(prism("Pad", "rubber", rect(y - 0.0125, y + 0.001, z, z + 0.0076, 0.003), -0.0190, 0.0190), 0.0014, 2))

    for side in (1, -1):
        x = side * 0.0185
        for y, z in ((-0.058, 0.030), (0.010, 0.022), (0.082, 0.022)):
            parts.append(finish(turned("Pin", "steel", [(x - side * 0.002, 0.0036), (x + side * 0.0008, 0.0036)], (y, z), "X", 28), 0.0004, 2))
        parts.append(finish(turned("Safety", "steel", [(x - side * 0.002, 0.0048), (x + side * 0.0034, 0.0048)], (-0.020, 0.018), "X", 32), 0.0006, 2))
    return join("Body", parts)


def pump():
    """Slides along Y on the magazine tube."""
    y0, y1 = 0.212, 0.430
    shape = section("Pump", "panel", [
        (-0.0150, 0.0395), (0.0150, 0.0395), (0.0245, 0.0520), (0.0245, 0.0760), (0.0205, 0.0800),
        (-0.0205, 0.0800), (-0.0245, 0.0760), (-0.0245, 0.0520)], y0, y1)
    tools = [turned("t", "panel", [(y0 - 0.01, 0.0119), (y1 + 0.01, 0.0119)], (0, TUBE_Z), sides=40),
             turned("t", "panel", [(y0 - 0.01, 0.0190), (y1 + 0.01, 0.0190)], (0, BORE_Z), sides=48),
             prism("t", "panel", [(y1 - 0.030, 0.03), (y1 + 0.01, 0.03), (y1 + 0.01, 0.062)], -0.04, 0.04)]
    for i in range(14):
        y = y0 + 0.018 + i * 0.0128
        for side in (1, -1):
            tools.append(prism("t", "panel", [(y, 0.0560, 0.0008), (y + 0.0050, 0.0560, 0.0008), (y + 0.0080, 0.0740, 0.0008), (y + 0.0030, 0.0740, 0.0008)],
                               min(side * 0.0232, side * 0.03), max(side * 0.0232, side * 0.03)))
    parts = [finish(cut(shape, *tools), 0.0010)]
    for side in (1, -1):
        for i in range(17):
            y = 0.236 + i * 0.0092
            rib = prism("Rib", "rubber", rect(y, y + 0.0052, -0.0012, 0.0012, 0.0008), -0.0052, 0.0052)
            normal = Vector((side * 0.0125, 0, -0.0095)).normalized()
            turn = Vector((0, 0, 1)).rotation_difference(normal).to_matrix().to_4x4()
            rib.data.transform(Matrix.Translation(Vector((side * 0.01975, 0, 0.04575))) @ turn)
            parts.append(finish(rib, 0.0004, 2))
        # Action bars that run back into the receiver.
        x0, x1 = sorted((side * 0.0145, side * 0.0170))
        parts.append(finish(prism("Bar", "bright", rect(0.085, y0 + 0.012, 0.0580, 0.0660, 0.001), x0, x1), 0.0004, 2))
    return join("Pump", parts)


def loose_shell():
    """The empty one that flies out. Its middle is the origin."""
    return join("Shell", shell(-0.029, 0.0, 0.0))


reset()
save_gun("shotgun", [body(), pump(), trigger(), loose_shell(), join("Scope", scope()), join("Sight", iron_sight())])
