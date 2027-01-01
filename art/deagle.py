"""Original heavy-calibre pistol. The slide, the hammer, the magazine, the trigger
and the empty case are separate.

The origin is at the top of the grip, forward is +Y. The grip fills the same space
as the one of the other guns, so the fitted right hand holds it.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pistol_parts import *

# What the game needs, in metres: (x, y, z) here is (x, z, -y) in Godot.
BORE_Z = 0.0465
MUZZLE = (0.0, 0.230, BORE_Z)
# The middle of the dots, and the back of the rear notch.
SIGHT_Z = 0.0735
REAR_SIGHT_Y = -0.0460
# The slide goes straight back this far and stays there when empty.
SLIDE_TRAVEL = 0.042
# Modelled cocked. It falls by turning this many degrees forward around the pivot,
# rotation.x = -42 in Godot. The slide pushes it 8 degrees further back.
HAMMER_PIVOT = (0.0, -0.0572, 0.0165)
HAMMER_FALL = 42.0
# Where empty cases leave: the middle of the port.
PORT = (0.012, 0.031, 0.0560)
# The magazine slides out along this, and is held at its foot.
MAGAZINE_WAY = (0.0, -0.359, -0.933)
MAGAZINE_HOLD = (0.0, -0.0520, -0.1080)
# The left palm lies here, around the fingers of the right hand.
LEFT_SUPPORT = (-0.0200, 0.0000, -0.0520)

LEAN = 0.385
HANDLE = Handle(
    front=lambda t: 0.0142 - 0.040 * t - 0.004 * math.sin(math.pi * t) + 0.0012 * math.sin(t * math.pi * 5.0 - 0.6) * (1 - 0.4 * t),
    back=lambda t: -0.0335 - 0.040 * t - 0.007 * math.sin(math.pi * min(1, t * 1.25)) - 0.004 * t,
    half=lambda t: 0.0134 + 0.0018 * math.sin(math.pi * t) + 0.0008 * t,
    height=lambda t: 0.004 - 0.104 * t)


def on_slope(y_points, depth, side, out=0.02):
    """A tool that cuts into the slanted side of the barrel shroud. y_points are
    (y, up the slope) around its middle."""
    tool = prism("t", "satin", y_points, *between(side, -depth, out))
    up = Vector((-side * 0.418, 0, 0.908))
    x = Vector((0.908, 0, side * 0.418))
    turn = Matrix(((x.x, 0, up.x, side * 0.01085), (0, 1, 0, 0), (x.z, 0, up.z, 0.0549), (0, 0, 0, 1)))
    tool.data.transform(turn)
    return tool


SLOPE = lambda side: Matrix(((0, -side * 0.418, side * 0.908), (side, 0, 0), (0, 0.908, 0.418)))


def on_shroud(side, y, up):
    """A point on the slanted side of the barrel shroud or the slide."""
    return (side * (0.01085 - 0.418 * up), y, 0.0549 + 0.908 * up)


def on_slide(side, cutters):
    """Cutters made for a side wall at x = 0, moved onto the slanted side of the slide."""
    turn = Matrix(((0.940, 0, -side * 0.3405, side * 0.01215), (0, 1, 0, 0), (side * 0.3405, 0, 0.940, 0.05625), (0, 0, 0, 1)))
    for tool in cutters:
        tool.data.transform(turn)
    return cutters


def frame():
    parts = []
    main = prism("Frame", "receiver", [
        (-0.0610, 0.0255, 0.003), (-0.0665, 0.0140, 0.016), (-0.0735, 0.0046, 0.0034), (-0.0540, -0.0044, 0.016), (-0.0360, -0.0030, 0.004), (0.0120, -0.0030, 0.004),
        (0.0200, 0.0040, 0.004), (0.1660, 0.0040, 0.003), (0.1820, 0.0130, 0.004), (0.1820, 0.0255, 0.0015)], -0.0145, 0.0145)
    tools = [
        # The magazine comes up here, and the trigger and the hammer have slots.
        prism("t", "receiver", [(-0.0235 - LEAN * 0.03, -0.03), (0.0120 - LEAN * 0.03, -0.03), (0.0120 + LEAN * 0.03, 0.03), (-0.0235 + LEAN * 0.03, 0.03)], -0.0106, 0.0106),
        prism("t", "receiver", rect(0.0, 0.0224, 0.0145, 0.03, 0.001), -0.0066, 0.0066),
        prism("t", "receiver", rect(0.028, 0.054, -0.01, 0.019, 0.002), -0.0055, 0.0055),
        prism("t", "receiver", rect(-0.09, -0.0470, 0.0070, 0.04, 0.003), -0.0047, 0.0047)]
    for i in range(5):
        y = 0.1040 + i * 0.0125
        tools.append(prism("t", "receiver", rect(y, y + 0.0056, -0.01, 0.0066, 0.0006), -0.03, 0.03))
    marks = []
    for side in (1, -1):
        tools.append(from_above("t", "receiver", [(side * 0.0145, -0.0460), (side * 0.0098, -0.0770), (side * 0.03, -0.0770), (side * 0.03, -0.0460)], -0.03, 0.05))
        # Groove under the rail in front, and a long flute above it.
        tools.append(prism("t", "receiver", rect(0.0990, 0.19, 0.0078, 0.0104, 0.0010), *between(side, 0.0128, 0.03)))
        tools.append(prism("t", "receiver", [(0.1010, 0.0138, 0.002), (0.1690, 0.0138, 0.003), (0.1720, 0.0212, 0.002), (0.1010, 0.0212, 0.002)], *between(side, 0.0137, 0.03)))
        # A shallow field above the trigger.
        tools.append(prism("t", "receiver", [(0.0580, 0.0075, 0.003), (0.0900, 0.0075, 0.003), (0.0940, 0.0205, 0.003), (0.0580, 0.0205, 0.003)],
                           *between(side, 0.0137, 0.03)))
        # A step where the slide's guides are milled in.
        tools.append(prism("t", "receiver", rect(-0.0440, 0.19, 0.0236, 0.03), *between(side, 0.0140, 0.03)))
        # Dots where the safety points: red fires.
        marks += [turned("t", "dark", outward(0, side, [(0.0143, 0.0009), (0.02, 0.0009)]), (-0.0120, z), "X", 12) for z in (0.0205, 0.0140)]
    marks += [lettering("AEROTECHNIC WORKS", (-0.0137, 0.1370, 0.0189), 0.0036, "left"), lettering("H-50   SER. 004817", (-0.0137, 0.1370, 0.0156), 0.0029, "left"),
              lettering("KEEP CLEAR OF SLIDE", (0.0137, 0.1370, 0.0175), 0.0032, "right")]
    parts.append(dress(sliced(main, [-0.030, 0.0, 0.030, 0.060, 0.0985, 0.130, 0.155]), 0.0012, tools, 0.0003, marks))

    # Lips that guide the slide and close the gap below it.
    for side in (1, -1):
        parts.append(finish(prism("Lip", "receiver", rect(-0.0275, 0.0760, 0.0245, 0.0290), *between(side, 0.0107, 0.0115)), 0.0002, 1))

    guard = prism("TriggerGuard", "receiver", [
        (0.0060, 0.0100), (0.0060, -0.0372, 0.012), (0.0880, -0.0372, 0.005), (0.0930, -0.0300, 0.006), (0.0920, -0.0150, 0.010), (0.1010, 0.0100)], -0.0068, 0.0068)
    hole = prism("t", "receiver", [
        (0.0085, 0.02), (0.0142, -0.0310, 0.010), (0.0720, -0.0310, 0.012), (0.0880, -0.0130, 0.010), (0.0890, 0.0060, 0.003), (0.0890, 0.02)], -0.02, 0.02)
    hooks = [prism("t", "receiver", rect(0.0895, 0.1, -0.0310 + i * 0.0036, -0.0296 + i * 0.0036), -0.02, 0.02) for i in range(4)]
    parts.append(dress(cut(guard, hole), 0.0014, hooks, 0.0003, segments=3))

    # Grip with a hole for the magazine, and a checkered panel on each side.
    core = HANDLE.core("receiver", 26, 48)
    core = cut(core, prism("t", "receiver", [
        (-0.0235 + LEAN * 0.03, 0.03), (0.0120 + LEAN * 0.03, 0.03), (0.0120 - LEAN * 0.13, -0.13), (-0.0235 - LEAN * 0.13, -0.13)], -0.0106, 0.0106))
    parts.append(finish(core, 0.0010, 2, 40))
    for side in (1, -1):
        rim = [(0.0, -0.0006), (0.00015, 0.0008), (0.0006, 0.0013), (0.0021, 0.0013), (0.0026, 0.0006)]
        parts.append(HANDLE.panel(
            "grip", side, 0.135, 0.955,
            lambda t: -0.84 + 0.10 * math.exp(-((t - 0.13) / 0.10) ** 2), lambda t: 0.80 - 0.22 * math.exp(-((t - 0.10) / 0.16) ** 2),
            rim, diamonds(0.0005, 0.0015), (0.0015, 0.0021)))
        for t in (0.27, 0.86):
            cup = lathe("Cup", "receiver", [(-0.001, 0.0052), (0.0016, 0.0052), (0.0019, 0.0048), (0.0019, 0.0043), (0.0016, 0.0040), (0.0011, 0.0040)], (0, 0), "X", 28, ends=(False, True))
            parts.append(HANDLE.fixed(cup, t, 0.0, side))
            parts.append(HANDLE.fixed(socket(0.0011, 0, 0, 0.0036, 1, high=0.0011), t, 0.0, side))
    # Ridges on the front of the grip, between the panels.
    for i in range(16):
        t = 0.30 + i * 0.038
        p = HANDLE.at(t, 0.999, 1)
        ridge = prism("Ridge", "receiver", rect(-0.0014, 0.0004, -0.0008, 0.0008), -0.0044, 0.0044)
        ridge.data.transform(Matrix.Translation((0, p.y, p.z)) @ Matrix.Rotation(math.radians(-20), 4, "X"))
        parts.append(dress(ridge, 0.0004, segments=1, sharp=60))
    # The head of the rod that the return spring sits on.
    parts.append(lathe("RodSeat", "receiver", [(0.1815, 0.0058), (0.1824, 0.0058), (0.1828, 0.0054), (0.1828, 0.0046), (0.1822, 0.0044)], (0, 0.0192), sides=28, ends=(False, True)))
    parts.append(lathe("Rod", "steel", [(0.1820, 0.0038), (0.1832, 0.0038), (0.1837, 0.0033), (0.1837, 0.0019), (0.1826, 0.0017)], (0, 0.0192), sides=24,
                       shape=lambda n, a: hexagon(a) if n > 2 else 1.0, ends=(False, True)))
    # Inside the slot of the hammer: the strut and the ejector.
    parts.append(finish(prism("Strut", "steel", rect(-0.0600, -0.0480, 0.0055, 0.0074), -0.0016, 0.0016), 0.0003, 1))
    parts.append(finish(prism("Ejector", "steel", [(-0.0300, 0.0240), (-0.0100, 0.0240), (-0.0100, 0.0330), (-0.0160, 0.0330)], -0.0090, -0.0072), 0.0003, 1))
    return parts


def barrel():
    """The shroud is a triangle on top of a narrow lug. The slide's two arms run
    beside the lug."""
    shroud = section("Shroud", "satin", [
        (-0.0155, 0.0405), (0.0155, 0.0405), (0.0155, 0.0448, 0.001), (0.0062, 0.0650), (-0.0062, 0.0650), (-0.0155, 0.0448, 0.001)], 0.0790, 0.2280)
    lug = section("Lug", "satin", [(-0.0108, 0.0250), (0.0108, 0.0250), (0.0108, 0.0430), (-0.0108, 0.0430)], 0.0750, 0.1900)
    nose = prism("Nose", "satin", [(0.1820, 0.0265), (0.2040, 0.0265, 0.003), (0.2240, 0.0365, 0.003), (0.2240, 0.0430), (0.1820, 0.0430)], -0.0104, 0.0104)
    tools = [turned("t", "satin", [(0.1880, 0.0078), (0.25, 0.0078)], (0, BORE_Z), sides=36),
             turned("t", "satin", [(0.2242, 0.0098), (0.25, 0.0098)], (0, BORE_Z), sides=40)]
    marks = []
    for side in (1, -1):
        # A long flute on the slope, a step below it, and three slots that let gas out.
        tools.append(on_slope(slot(0.0900, 0.1820, 0.0010, 0.0024), 0.0011, side))
        tools.append(on_slope([(0.0700, -0.0200), (0.1800, -0.0200), (0.1850, -0.0062, 0.001), (0.0700, -0.0062)], 0.0005, side))
        for i in range(3):
            y = 0.1910 + i * 0.0092
            tools.append(on_slope([(y, -0.0050, 0.0016), (y + 0.0042, -0.0050, 0.0016), (y + 0.0082, 0.0046, 0.0016), (y + 0.0040, 0.0046, 0.0016)], 0.0070, side))
        # Ring of a proof mark.
        marks.append(lettering("12.7 HV" if side < 0 else "PROOF 9K", on_shroud(side, 0.1000, 0.0058), 0.0030, depth=0.0002, turn=SLOPE(side)))
    parts = [dress(sliced(shroud, [0.110, 0.145, 0.186]), 0.0009, tools, 0.00025, marks),
             finish(lug, 0.0005, 1),
             dress(cut(nose, turned("t", "satin", [(0.1880, 0.0078), (0.25, 0.0078)], (0, BORE_Z), sides=36)), 0.0009, segments=2)]
    # The end of the barrel itself, seen inside the shroud, with its crown and grooves.
    parts.append(lathe("Crown", "steel", [(0.1885, 0.0080), (0.2235, 0.0080), (0.2238, 0.0096), (0.2260, 0.0096), (0.2266, 0.0090), (0.2268, 0.0074)], (0, BORE_Z), sides=36, ends=(False, False)))
    parts.append(rifled("Bore", "steel", 0.2268, 0.0340, 0.0062, BORE_Z, crown=0.0012))
    # Two screws hold the rail, seen on the slope.
    for side in (1, -1):
        for y in (0.1220, 0.1700):
            head = lathe("Screw", "steel", [(-0.001, 0.0017), (0.0003, 0.0017), (0.0005, 0.0014), (0.0005, 0.0009), (-0.0004, 0.0008)], (0, 0), "X", 12,
                         lambda n, a: hexagon(a) if n > 2 else 1.0, (False, True))
            turn = Vector((1, 0, 0)).rotation_difference(Vector((side * 0.908, 0, 0.418))).to_matrix().to_4x4()
            head.data.transform(Matrix.Translation(on_shroud(side, y, 0.0074)) @ turn)
            parts.append(head)
    # The chamber, seen through the port: a hood with a step and a hole that shows the round.
    chamber = section("Chamber", "bright", [
        (-0.0113, 0.0250), (0.0113, 0.0250), (0.0113, 0.0455, 0.001), (0.0071, 0.0572, 0.001), (-0.0071, 0.0572, 0.001), (-0.0113, 0.0455, 0.001)], 0.0186, 0.0810)
    parts.append(dress(chamber, 0.0006, [
        turned("t", "bright", [(0.01, 0.0065), (0.0460, 0.0065)], (0, BORE_Z), sides=32),
        prism("t", "bright", [(0.01, 0.0270), (0.0190, 0.0290), (0.0270, 0.0430), (0.01, 0.0430)], -0.0050, 0.0050),
        prism("t", "bright", rect(0.0340, 0.0362, 0.0400, 0.07), 0.0062, 0.03), prism("t", "bright", rect(0.0440, 0.0490, 0.0566, 0.07, 0.0006), -0.02, 0.02),
        prism("t", "bright", slot(0.0100, 0.0250, 0.0575, 0.0022), -0.0014, 0.0014)], 0.0002,
        [lettering("12.7", (0.0113, 0.0270, 0.0437), 0.0027, "right")], segments=2))
    # Rail for a scope, in one piece with its teeth.
    teeth_line = [(0.0815, 0.0640), (0.1870, 0.0640)]
    for i in reversed(range(11)):
        y = 0.0820 + i * 0.0100
        teeth_line += [(y + 0.0056, 0.0668), (y + 0.0056, 0.0702), (y, 0.0702), (y, 0.0668)]
    rail = prism("Rail", "receiver", teeth_line, -0.0084, 0.0084)
    for side in (1, -1):
        rail = cut(rail, section("t", "receiver", [(side * 0.0066, 0.0630), (side * 0.0066, 0.0664), (side * 0.0084, 0.0680), (side * 0.0084, 0.0688), (side * 0.0070, 0.0702), (side * 0.0070, 0.0720), (side * 0.02, 0.0720), (side * 0.02, 0.0630)], 0.07, 0.20))
    parts.append(dress(rail, 0.0004, segments=1))
    # Front sight on a ramp, with fine steps against glare and the pin that holds it.
    ramp = prism("SightRamp", "receiver", [(0.1900, 0.0640), (0.2255, 0.0640), (0.2255, 0.0664, 0.001), (0.1980, 0.0668, 0.001)], -0.0052, 0.0052)
    parts.append(dress(ramp, 0.0005, [prism("t", "receiver", [(y, 0.0675), (y + 0.0011, 0.0675), (y + 0.0002, 0.0660)], -0.01, 0.01) for y in (0.1985, 0.2000, 0.2015)], 0, segments=2))
    parts.append(dress(prism("FrontSight", "receiver", [
        (0.2020, 0.0655), (0.2235, 0.0655), (0.2225, 0.0720, 0.002), (0.2160, 0.0757, 0.001), (0.2130, 0.0757, 0.0005), (0.2115, 0.0700, 0.004)], -0.0018, 0.0018), 0.0004, segments=2))
    for side in (1, -1):
        parts.append(pin(side * 0.0018, 0.2170, 0.0685, 0.0009, side, high=0.0002, sides=12))
    parts.append(lathe("Dot", "bead", [(0.2126, 0.0012), (0.2107, 0.0012), (0.2105, 0.0010)], (0, SIGHT_Z), sides=18, ends=(False, True)))
    return parts


def controls():
    parts = []
    for side in (1, -1):
        x = side * 0.0145
        # Safety, with its lever forward under the thumb.
        parts.append(lathe("Hub", "steel", outward(x, side, [(-0.003, 0.0054), (0.0017, 0.0054), (0.0022, 0.0049), (0.0022, 0.0030), (0.0017, 0.0027)]), (-0.0380, 0.0160), "X", 28, ends=(False, True)))
        lever = prism("Safety", "steel", [(-0.0380, 0.0128, 0.002), (-0.0200, 0.0142, 0.002), (-0.0165, 0.0165, 0.0015), (-0.0165, 0.0205, 0.0015), (-0.0380, 0.0196, 0.002)],
                      *between(side, 0.0149, 0.0189))
        parts.append(dress(lever, 0.0008, small=0, segments=2, grooves=teeth("steel", side, 0.0189, -0.0285, 0.0150, 0.0212, 6, 0.0017, depth=0.0007, steep=0.5)))
        parts.append(pin(x, 0.0420, 0.0165, 0.0026, side, high=0.0007))
        parts.append(pin(x, 0.0960, 0.0165, 0.0020, side))
        parts.append(pin(side * 0.0137, HAMMER_PIVOT[1], HAMMER_PIVOT[2], 0.0022, side, high=0.0003))
        # A sunk ring around the screw.
        parts.append(lathe("Washer", "steel", outward(side * 0.0137, side, [(-0.0005, 0.0046), (0.0002, 0.0046), (0.0004, 0.0044), (0.0004, 0.0036)]), (0.0770, 0.0140), "X", 24, ends=(False, False)))
        parts.append(socket(side * 0.0137, 0.0770, 0.0140, 0.0034, side, high=0.0011))
    # Only on the left: the slide stop and the button for the magazine.
    stop = prism("SlideStop", "steel", [
        (-0.0060, 0.0166, 0.0015), (0.0100, 0.0166, 0.002), (0.0160, 0.0136, 0.003), (0.0300, 0.0136, 0.003), (0.0300, 0.0192, 0.003), (0.0180, 0.0192, 0.003), (0.0120, 0.0222, 0.002), (-0.0060, 0.0222, 0.0015)],
        -0.0174, -0.0142)
    parts.append(dress(stop, 0.0007, small=0, segments=2, grooves=teeth("steel", -1, 0.0174, -0.0052, 0.0160, 0.0230, 7, 0.0017, depth=0.0007, steep=0.5)))
    parts.append(pin(-0.0174, 0.0260, 0.0164, 0.0022, -1, high=0.0008))
    at = (0.0045, -0.0050)
    parts.append(lathe("Collar", "receiver", outward(0, -1, [(0.0110, 0.0062), (0.0144, 0.0062), (0.0148, 0.0058), (0.0148, 0.0048), (0.0140, 0.0046)]), at, "X", 28, ends=(False, True)))
    button = lathe("Release", "steel", outward(0, -1, [(0.0130, 0.0044), (0.0163, 0.0044), (0.0168, 0.0039)]), at, "X", 24, ends=(False, True))
    parts.append(button)
    # Small squares stand on the button.
    for i in range(4):
        for k in range(4):
            y, z = at[0] + (i - 1.5) * 0.0015, at[1] + (k - 1.5) * 0.0015
            if (i - 1.5) ** 2 + (k - 1.5) ** 2 < 4:
                tip = lathe("Grain", "steel", outward(0, -1, [(0.0166, 0.0008), (0.0171, 0.0004)]), (y, z), "X", 4, ends=(False, True))
                parts.append(tip)
    return parts


def body():
    return join("Body", frame() + barrel() + controls())


def slide():
    parts = []
    main = section("Slide", "satin", [
        (-0.0155, 0.0262), (0.0155, 0.0262), (0.0155, 0.0470, 0.001), (0.0088, 0.0655, 0.001), (-0.0088, 0.0655, 0.001), (-0.0155, 0.0470, 0.001)], -0.0520, 0.0783)
    hollow = section("t", "satin", [(-0.0118, 0.01), (0.0118, 0.01), (0.0118, 0.0460), (0.0076, 0.0580), (-0.0076, 0.0580), (-0.0118, 0.0460)], -0.0280, 0.09)
    # The back is cut at a slant, before its edges are rounded.
    main = cut(main, prism("t", "satin", [(-0.07, 0.0520), (-0.0520, 0.0520), (-0.0465, 0.08), (-0.07, 0.08)], -0.03, 0.03))
    tools = [hollow, prism("t", "satin", rect(-0.06, -0.0250, 0.01, 0.0368, 0.002), -0.0053, 0.0053),
             # The port is open to the right and above, and its front edge is relieved.
             prism("t", "satin", rect(0.0060, 0.0560, 0.0410, 0.08, 0.004), 0.0020, 0.04),
             prism("t", "satin", [(0.0540, 0.0400, 0.004), (0.0640, 0.0440, 0.003), (0.0640, 0.0560, 0.004), (0.0540, 0.0600, 0.004)], 0.0146, 0.03),
             # A channel for the claw that pulls cases out.
             prism("t", "satin", rect(-0.0230, 0.0080, 0.0385, 0.0438, 0.0006), 0.0142, 0.03)]
    grooves = []
    for side in (1, -1):
        grooves += teeth("satin", side, 0.0155, -0.0500, 0.0285, 0.0464, 8, 0.0034, 0.0044, 0.0016, 0.5, 0.62)
        grooves += on_slide(side, teeth("satin", side, 0.0, -0.0440, -0.0074, 0.0060, 5, 0.0034, 0.0030, 0.0014, 0.5, 0.62))
        # The lower edge steps in along the whole slide.
        tools.append(prism("t", "satin", rect(-0.0205, 0.09, 0.02, 0.0280, 0.0003), *between(side, 0.0149, 0.03)))
    # A slanted field on the side without the port.
    tools.append(prism("t", "satin", [(-0.0110, 0.0300, 0.002), (0.0660, 0.0300, 0.002), (0.0705, 0.0440, 0.002), (-0.0075, 0.0440, 0.002)], -0.03, -0.0147))
    # A long relief with raked ends on the slope above it, one under the port, and the
    # notch the slide stop falls into.
    tools += on_slide(-1, [prism("t", "satin", [(-0.0200, -0.0042, 0.001), (0.0690, -0.0042, 0.001), (0.0735, 0.0046, 0.001), (-0.0155, 0.0046, 0.001)], -0.02, 0.0007)])
    tools.append(prism("t", "satin", [(0.0100, 0.0300, 0.001), (0.0690, 0.0300, 0.001), (0.0720, 0.0366, 0.001), (0.0130, 0.0366, 0.001)], 0.0148, 0.03))
    tools.append(prism("t", "satin", rect(0.0420, 0.0480, 0.02, 0.0304, 0.0008), -0.03, -0.0132))
    # Fine grooves along the top, against glare.
    for i in range(7):
        x = (i - 3) * 0.0019
        for y0, y1 in ((-0.0270, 0.0780),):
            if x < 0.0015:
                tools.append(section("t", "satin", [(x - 0.0006, 0.0660), (x + 0.0006, 0.0660), (x, 0.0650)], y0, y1))
    marks = [lettering("AEROTECHNIC", (-0.0147, 0.0330, 0.0392), 0.0068, "left", 0.0003), lettering("H-50  HEAVY PISTOL", (-0.0147, 0.0330, 0.0336), 0.0031, "left"),
             lettering("12.7 HV", (0.0155, -0.0080, 0.0335), 0.0036, "right")]
    parts.append(dress(sliced(main, [-0.0215, 0.0020, 0.0300, 0.0580]), 0.0010, tools, 0.00013, marks, grooves=grooves))
    for side in (1, -1):
        arm = prism("Arm", "satin", [(0.0700, 0.0262), (0.1760, 0.0262, 0.003), (0.1800, 0.0320, 0.002), (0.1760, 0.0400, 0.003), (0.0700, 0.0400)], *between(side, 0.0111, 0.0155))
        grooves = teeth("satin", side, 0.0155, 0.1420, 0.0290, 0.0382, 8, 0.0034, 0.0026, 0.0013, 0.5, 0.62)
        tools = []
        tools.append(prism("t", "satin", rect(0.06, 0.1370, 0.02, 0.0280, 0.0003), *between(side, 0.0149, 0.03)))
        tools.append(prism("t", "satin", slot(0.0870, 0.1330, 0.0340, 0.0020), *between(side, 0.0149, 0.03)))
        parts.append(dress(sliced(arm, [0.1100, 0.1390]), 0.0007, tools, 0.00013, segments=2, grooves=grooves))
    # The bolt behind the port, with its teeth.
    head = lathe("Bolt", "bright", [(-0.0300, 0.0098), (0.0137, 0.0098), (0.0140, 0.0095), (0.0142, 0.0088), (0.0179, 0.0088), (0.0182, 0.0084), (0.0182, 0.0068), (0.0174, 0.0066)], (0, BORE_Z), sides=36, ends=(False, True),
                 shape=lambda n, a: 0.84 if 3 <= n <= 5 and (a / math.tau * 7) % 1.0 < 0.34 else 1.0)
    parts.append(head)
    # The claw lies in its channel outside, held by a pin.
    claw = prism("Claw", "steel", [(-0.0222, 0.0391), (0.0100, 0.0391), (0.0165, 0.0400), (0.0165, 0.0428), (-0.0222, 0.0432)], 0.0120, 0.0157)
    parts.append(dress(claw, 0.0004, [prism("t", "steel", rect(-0.0200 + i * 0.0016, -0.0192 + i * 0.0016, 0.03, 0.05), 0.0153, 0.03) for i in range(4)], 0, segments=2))
    parts.append(pin(0.0157, -0.0080, 0.0412, 0.0012, 1, "bright", 0.0002, 12))
    parts.append(pin(-0.0155, -0.0170, 0.0490 - 0.0060, 0.0013, -1, "steel", 0.0002, 12))
    # Plate at the back with the firing pin, and the end of the claw's spring.
    plate = prism("Plate", "steel", rect(-0.0527, -0.0500, 0.0385, 0.0505, 0.002), -0.0070, 0.0070)
    grooves = [section("t", "steel", [(-0.02, z - 0.0005), (0.02, z - 0.0005), (0.02, z + 0.0005), (-0.02, z + 0.0005)], -0.06, -0.0524) for z in (0.0466, 0.0480, 0.0494)]
    parts.append(dress(plate, 0.0005, grooves, 0, segments=2))
    parts.append(lathe("FiringHole", "steel", [(-0.0526, 0.0034), (-0.0530, 0.0031), (-0.0530, 0.0025), (-0.0524, 0.0024)], (0, 0.0422), sides=24, ends=(False, True)))
    parts.append(lathe("FiringPin", "bright", [(-0.0510, 0.0018), (-0.0532, 0.0018), (-0.0535, 0.0013)], (0, 0.0422), sides=16, ends=(False, True)))
    parts.append(lathe("SpringEnd", "bright", [(-0.0510, 0.0012), (-0.0521, 0.0012), (-0.0523, 0.0009)], (0.0112, 0.0412), sides=12, ends=(False, True)))
    # Rear sight with a notch and two dots.
    parts.append(dress(prism("SightBase", "receiver", [(-0.0475, 0.0648), (-0.0285, 0.0648), (-0.0285, 0.0668, 0.001), (-0.0380, 0.0690, 0.002), (-0.0465, 0.0690, 0.001)], -0.0108, 0.0108), 0.0006,
                       segments=2))
    parts.append(socket(0, -0.0330, 0.0676, 0.0020, 0, high=0.0007, sides=12))
    blade = section("Blade", "receiver", [
        (-0.0108, 0.0680), (0.0108, 0.0680), (0.0108, 0.0745, 0.0014), (0.0092, 0.0762, 0.001), (0.0026, 0.0762, 0.0004), (0.0026, 0.0712, 0.0008),
        (-0.0026, 0.0712, 0.0008), (-0.0026, 0.0762, 0.0004), (-0.0092, 0.0762, 0.001), (-0.0108, 0.0745, 0.0014)], REAR_SIGHT_Y, REAR_SIGHT_Y + 0.0052)
    lines = [section("t", "receiver", rect(-0.02, 0.02, z, z + 0.0004), -0.05, REAR_SIGHT_Y + 0.00025) for z in (0.0696, 0.0706)]
    parts.append(dress(blade, 0.0004, lines, 0, segments=2))
    parts.append(socket(0.0108, REAR_SIGHT_Y + 0.0026, 0.0712, 0.0017, 1, high=0.0007, sides=12))
    for side in (1, -1):
        parts.append(lathe("Dot", "bead", [(REAR_SIGHT_Y + 0.001, 0.0012), (REAR_SIGHT_Y - 0.0003, 0.0012), (REAR_SIGHT_Y - 0.0004, 0.0010)], (side * 0.0062, SIGHT_Z), sides=18, ends=(False, True)))
    return join("Slide", parts)


def hammer():
    """Drawn upright around its pivot, then cocked."""
    shape = prism("Hammer", "steel", [
        (0.0050, -0.0050, 0.004), (0.0045, 0.0120, 0.002), (0.0035, 0.0250, 0.002), (-0.0060, 0.0268, 0.004), (-0.0150, 0.0236, 0.002), (-0.0142, 0.0208, 0.001),
        (-0.0070, 0.0205, 0.004), (-0.0045, 0.0120, 0.006), (-0.0050, -0.0050, 0.004)], -0.0041, 0.0041)
    grooves = [prism("t", "steel", [(y, 0.0300), (y + 0.0010, 0.0300), (y + 0.0005, 0.0243 + (y + 0.0135) * 0.22)], -0.01, 0.01) for y in [-0.0138 + i * 0.0014 for i in range(8)]]
    grooves.append(turned("t", "steel", [(-0.01, 0.0025), (0.01, 0.0025)], (-0.0008, 0.0142), "X", 20))
    # Notches the trigger holds it by, and thinner sides above the pivot.
    grooves += [prism("t", "steel", [(-0.0070, z), (-0.0036, z), (-0.0052, z + 0.0016), (-0.0070, z + 0.0016)], -0.01, 0.01) for z in (-0.0030, 0.0010)]
    grooves += [prism("t", "steel", [(-0.0036, 0.0060, 0.001), (0.0034, 0.0060, 0.001), (0.0028, 0.0195, 0.002), (-0.0030, 0.0195, 0.002)], *between(side, 0.0035, 0.02)) for side in (1, -1)]
    part = dress(shape, 0.0007, grooves, 0.0002, segments=2)
    part.data.transform(Matrix.Translation(HAMMER_PIVOT) @ Matrix.Rotation(math.radians(HAMMER_FALL), 4, "X"))
    return join("Hammer", [part])


def cartridge(y, z, bullet=True):
    rows = [(-0.0000, 0.0050), (0.0002, 0.0058), (0.0008, 0.0063), (0.0018, 0.0063), (0.0024, 0.0054), (0.0034, 0.0054), (0.0040, 0.0063), (0.0258, 0.0062), (0.0260, 0.0060)]
    inside = [] if bullet else [(0.0258, 0.0056), (0.0060, 0.0052)]
    parts = [lathe("Brass", "brass", [(y + p, r) for p, r in rows + inside], (0, z), sides=28)]
    parts.append(lathe("Primer", "copper", [(y + 0.0010, 0.0023), (y - 0.0001, 0.0023), (y - 0.0003, 0.0020)], (0, z), sides=16, ends=(False, True)))
    if bullet:
        tip = [(0.0255, 0.0057), (0.0262, 0.0057), (0.0264, 0.0055), (0.0268, 0.0055), (0.0270, 0.0057), (0.0300, 0.0055), (0.0325, 0.0046), (0.0345, 0.0032), (0.0347, 0.0022), (0.0338, 0.0014)]
        parts.append(lathe("Tip", "copper", [(y + p, r) for p, r in tip], (0, z), sides=24))
    return parts


def magazine():
    """Leans like the grip. Slides out along MAGAZINE_WAY."""
    def lean(z):
        return -0.0050 + LEAN * z

    top, low = 0.0245, -0.1060
    case = prism("Box", "steel", [
        (lean(top) - 0.0180, top, 0.002), (lean(top) + 0.0165, top - 0.002, 0.002), (lean(low) + 0.0165, low, 0.001), (lean(low) - 0.0180, low, 0.001)], -0.0102, 0.0102)
    tools, marks, parts = [prism("t", "steel", rect(-0.0135, 0.03, 0.0130, 0.04), -0.0066, 0.0066)], [], []
    for side in (1, -1):
        for i in range(6):
            z = -0.0060 - i * 0.0150
            tools.append(turned("t", "steel", outward(0, side, [(0.0088, 0.0021), (0.03, 0.0021)]), (lean(z) - 0.0110, z), "X", 14))
            # The rounds shine through the holes.
            parts.append(lathe("Round", "brass", outward(0, side, [(0.0080, 0.0020), (0.0092, 0.0018), (0.0094, 0.0008)]), (lean(z) - 0.0110, z), "X", 10, ends=(False, True)))
            marks.append(lettering(str(i + 2), (side * 0.0102, lean(z) - 0.0055, z), 0.0030, "right" if side > 0 else "left"))
        tools.append(prism("t", "steel", [(lean(z) + d, z) for d, z in ((0.0020, 0.0060), (0.0040, 0.0060), (0.0040, -0.0930), (0.0020, -0.0930))], *between(side, 0.0095, 0.03)))
        # Where the button catches it, and the folded seam along the back.
        tools.append(prism("t", "steel", rect(0.0050, 0.0095, -0.0075, -0.0045, 0.0005), *between(side, 0.0088, 0.03)))
        # Lips that hold the round.
        lip = section("Lip", "steel", [(side * 0.0066, 0.0190), (side * 0.0100, 0.0190), (side * 0.0100, 0.0262, 0.0015), (side * 0.0072, 0.0284, 0.001), (side * 0.0050, 0.0285), (side * 0.0049, 0.0275), (side * 0.0068, 0.0262, 0.001)], -0.0120, 0.0060)
        parts.append(dress(lip, 0.0003, segments=1))
    parts.append(dress(case, 0.0007, tools, 0.0002, marks, segments=2))
    # The foot closes the grip and gives something to pull on.
    foot = prism("Foot", "polymer", [
        (-0.0790, -0.0950, 0.002), (-0.0215, -0.1080, 0.002), (-0.0205, -0.1165, 0.004), (-0.0290, -0.1205, 0.004), (-0.0810, -0.1070, 0.004)], -0.0158, 0.0158)
    grooves = [prism("t", "polymer", [(-0.09, -0.0985 - k * 0.0034), (-0.01, -0.1165 - k * 0.0034), (-0.01, -0.1177 - k * 0.0034), (-0.09, -0.0997 - k * 0.0034)], *between(side, 0.0151, 0.03))
               for k in range(2) for side in (1, -1)]
    parts.append(dress(foot, 0.0013, grooves, 0.0002, segments=3))
    parts += cartridge(-0.0135, 0.0225)
    return join("Magazine", parts)


def empty_case():
    """What flies out. Its middle is the origin."""
    return join("Case", cartridge(-0.0130, 0.0, False))


# What holster, hands and moving parts polish: middle, reach, strength.
RUBBED = [
    ((0, 0.2280, 0.050), (0.030, 0.035, 0.040), 0.7), ((0, 0.1780, 0.033), (0.030, 0.028, 0.016), 0.55), ((0, -0.0400, 0.040), (0.040, 0.024, 0.030), 0.6),
    ((0, -0.0240, 0.017), (0.040, 0.020, 0.010), 0.7), ((0, 0.0200, 0.018), (0.040, 0.030, 0.010), 0.5), ((0, -0.0440, -0.050), (0.040, 0.050, 0.070), 0.5),
    ((0, -0.0650, 0.008), (0.030, 0.020, 0.016), 0.6), ((0, 0.0300, 0.048), (0.0125, 0.040, 0.016), 0.6), ((0, 0.0450, -0.014), (0.010, 0.014, 0.022), 0.7),
    ((0, 0.0500, -0.036), (0.020, 0.050, 0.014), 0.4)]


if __name__ == "__main__":
    reset()
    write_fine_surface()
    save_pistol("deagle", [body(), slide(), hammer(), bladed_trigger()], [magazine(), empty_case()], {"Hammer": HAMMER_PIVOT}, spots=RUBBED)
