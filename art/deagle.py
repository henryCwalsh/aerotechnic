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
    for side in (1, -1):
        tools.append(from_above("t", "receiver", [(side * 0.0145, -0.0460), (side * 0.0098, -0.0770), (side * 0.03, -0.0770), (side * 0.03, -0.0460)], -0.03, 0.05))
        # Groove under the rail in front.
        tools.append(prism("t", "receiver", rect(0.0990, 0.19, 0.0078, 0.0104, 0.0010), *between(side, 0.0128, 0.03)))
        # A shallow field above the trigger.
        tools.append(prism("t", "receiver", [(0.0580, 0.0075, 0.003), (0.0900, 0.0075, 0.003), (0.0940, 0.0205, 0.003), (0.0580, 0.0205, 0.003)],
                           *between(side, 0.0137, 0.03)))
    parts.append(finish(cut(main, *tools), 0.0010))

    # Lips that guide the slide and close the gap below it.
    for side in (1, -1):
        parts.append(finish(prism("Lip", "receiver", rect(-0.0275, 0.0760, 0.0245, 0.0290), *between(side, 0.0107, 0.0115)), 0.0002, 1))

    guard = prism("TriggerGuard", "receiver", [
        (0.0060, 0.0100), (0.0060, -0.0372, 0.012), (0.0880, -0.0372, 0.005), (0.0930, -0.0300, 0.006), (0.0920, -0.0150, 0.010), (0.1010, 0.0100)], -0.0068, 0.0068)
    guard = cut(guard, prism("t", "receiver", [
        (0.0085, 0.02), (0.0142, -0.0310, 0.010), (0.0720, -0.0310, 0.012), (0.0880, -0.0130, 0.010), (0.0890, 0.0060, 0.003), (0.0890, 0.02)], -0.02, 0.02),
        *[prism("t", "receiver", rect(0.0895, 0.1, -0.0310 + i * 0.0036, -0.0296 + i * 0.0036), -0.02, 0.02) for i in range(4)])
    parts.append(finish(guard, 0.0011))

    # Grip with a hole for the magazine, and a checkered panel on each side.
    core = HANDLE.core("receiver")
    core = cut(core, prism("t", "receiver", [
        (-0.0235 + LEAN * 0.03, 0.03), (0.0120 + LEAN * 0.03, 0.03), (0.0120 - LEAN * 0.13, -0.13), (-0.0235 - LEAN * 0.13, -0.13)], -0.0106, 0.0106))
    parts.append(finish(core, 0.0010, 2, 40))
    for side in (1, -1):
        rim = [(0.0, -0.0006), (0.00015, 0.0008), (0.0006, 0.0013), (0.0021, 0.0013), (0.0026, 0.0006)]
        parts.append(HANDLE.panel(
            "grip", side, 0.135, 0.955,
            lambda t: -0.84 + 0.10 * math.exp(-((t - 0.13) / 0.10) ** 2), lambda t: 0.80 - 0.22 * math.exp(-((t - 0.10) / 0.16) ** 2),
            rim, diamonds(0.0005, 0.0015)))
        for t in (0.27, 0.86):
            cup = turned("Cup", "receiver", [(-0.001, 0.0052), (0.0019, 0.0052)], (0, 0), "X", 36)
            cup = finish(cut(cup, turned("t", "receiver", [(0.0012, 0.0040), (0.004, 0.0040)], (0, 0), "X", 32)), 0.0004, 2)
            parts.append(HANDLE.fixed(cup, t, 0.0, side))
            parts.append(HANDLE.fixed(screw(0.0011, 0, 0, 0.0036, 1), t, 0.0, side))
    # Ridges on the front of the grip, between the panels.
    for i in range(16):
        t = 0.30 + i * 0.038
        p = HANDLE.at(t, 0.999, 1)
        ridge = prism("Ridge", "receiver", rect(-0.0014, 0.0004, -0.0008, 0.0008, 0.0003), -0.0044, 0.0044)
        ridge.data.transform(Matrix.Translation((0, p.y, p.z)) @ Matrix.Rotation(math.radians(-20), 4, "X"))
        parts.append(finish(ridge, 0.0003, 1))
    return parts


def barrel():
    """The shroud is a triangle on top of a narrow lug. The slide's two arms run
    beside the lug."""
    shroud = section("Shroud", "satin", [
        (-0.0155, 0.0405), (0.0155, 0.0405), (0.0155, 0.0448, 0.001), (0.0062, 0.0650), (-0.0062, 0.0650), (-0.0155, 0.0448, 0.001)], 0.0790, 0.2280)
    lug = section("Lug", "satin", [(-0.0108, 0.0250), (0.0108, 0.0250), (0.0108, 0.0430), (-0.0108, 0.0430)], 0.0750, 0.1900)
    nose = prism("Nose", "satin", [(0.1820, 0.0265), (0.2040, 0.0265, 0.003), (0.2240, 0.0365, 0.003), (0.2240, 0.0430), (0.1820, 0.0430)], -0.0104, 0.0104)
    tools = [turned("t", "satin", [(0.14, 0.0064), (0.25, 0.0064)], (0, BORE_Z), sides=48),
             turned("t", "satin", [(0.2242, 0.0092), (0.25, 0.0092)], (0, BORE_Z), sides=56)]
    for side in (1, -1):
        # A long field on the slope, and three slots that let gas out.
        tools.append(on_slope(slot(0.0920, 0.1820, -0.0030, 0.0021), 0.0008, side))
        for i in range(3):
            y = 0.1910 + i * 0.0092
            tools.append(on_slope([(y, -0.0050, 0.0016), (y + 0.0042, -0.0050, 0.0016), (y + 0.0082, 0.0046, 0.0016), (y + 0.0040, 0.0046, 0.0016)], 0.0090, side))
    parts = [finish(cut(shroud, *tools), 0.0008), finish(lug, 0.0005, 2),
             finish(cut(nose, turned("t", "satin", [(0.14, 0.0064), (0.25, 0.0064)], (0, BORE_Z), sides=48)), 0.0009, 2)]
    # The end of the barrel itself, seen inside the shroud.
    tube = turned("Crown", "steel", [(0.2180, 0.0091), (0.2256, 0.0091), (0.2266, 0.0082)], (0, BORE_Z), sides=56)
    parts.append(finish(cut(tube, turned("t", "steel", [(0.20, 0.0063), (0.24, 0.0063)], (0, BORE_Z), sides=48)), 0.0004, 2))
    # The chamber, seen through the port.
    chamber = section("Chamber", "bright", [
        (-0.0113, 0.0250), (0.0113, 0.0250), (0.0113, 0.0455, 0.001), (0.0071, 0.0572, 0.001), (-0.0071, 0.0572, 0.001), (-0.0113, 0.0455, 0.001)], 0.0186, 0.0810)
    parts.append(finish(cut(chamber, turned("t", "bright", [(0.01, 0.0065), (0.0460, 0.0065)], (0, BORE_Z), sides=48),
                            prism("t", "bright", [(0.01, 0.0270), (0.0190, 0.0290), (0.0270, 0.0430), (0.01, 0.0430)], -0.0050, 0.0050)), 0.0005, 2))
    # Rail for a scope.
    parts.append(finish(section("Rail", "receiver", [(-0.0066, 0.0640), (0.0066, 0.0640), (0.0066, 0.0672), (-0.0066, 0.0672)], 0.0815, 0.1870), 0.0004, 2))
    for i in range(11):
        y = 0.0820 + i * 0.0100
        parts.append(finish(section("Tooth", "receiver", [
            (-0.0066, 0.0664), (0.0066, 0.0664), (0.0084, 0.0680), (0.0084, 0.0688), (0.0070, 0.0702),
            (-0.0070, 0.0702), (-0.0084, 0.0688), (-0.0084, 0.0680)], y, y + 0.0056), 0.0004, 2))
    # Front sight on a ramp.
    parts.append(finish(prism("SightRamp", "receiver", [
        (0.1930, 0.0640), (0.2255, 0.0640), (0.2255, 0.0664, 0.001), (0.1980, 0.0668, 0.001)], -0.0052, 0.0052), 0.0006, 2))
    parts.append(finish(prism("FrontSight", "receiver", [
        (0.2020, 0.0655), (0.2235, 0.0655), (0.2225, 0.0720, 0.002), (0.2160, 0.0757, 0.001), (0.2130, 0.0757, 0.0005), (0.2115, 0.0700, 0.004)], -0.0018, 0.0018), 0.0004, 2))
    parts.append(finish(turned("Dot", "bead", [(0.2105, 0.0012), (0.2126, 0.0012)], (0, SIGHT_Z), sides=20), 0.0002, 1))
    return parts


def controls():
    parts = []
    for side in (1, -1):
        x = side * 0.0145
        # Safety, with its lever forward under the thumb.
        parts.append(finish(turned("Hub", "steel", [(x - side * 0.003, 0.0054), (x + side * 0.0022, 0.0054)], (-0.0380, 0.0160), "X", 36), 0.0006, 2))
        parts.append(finish(prism("Safety", "steel", [(-0.0380, 0.0128, 0.002), (-0.0200, 0.0142, 0.002), (-0.0165, 0.0165, 0.0015), (-0.0165, 0.0205, 0.0015), (-0.0380, 0.0196, 0.002)],
                                  *between(side, 0.0149, 0.0186)), 0.0008, 2))
        for i in range(4):
            y = -0.0262 + i * 0.0026
            parts.append(finish(prism("Ridge", "steel", rect(y, y + 0.0013, 0.0152, 0.0192, 0.0004), *between(side, 0.0180, 0.0192)), 0.0003, 1))
        parts.append(finish(turned("Pin", "steel", [(x - side * 0.002, 0.0026), (x + side * 0.0007, 0.0026)], (0.0420, 0.0165), "X", 28), 0.0004, 2))
        parts.append(finish(turned("Pin", "steel", [(x - side * 0.002, 0.0020), (x + side * 0.0006, 0.0020)], (0.0960, 0.0165), "X", 24), 0.0003, 2))
        parts.append(finish(turned("HammerPin", "steel", [(side * 0.0110, 0.0022), (side * 0.0140, 0.0022)], (HAMMER_PIVOT[1], HAMMER_PIVOT[2]), "X", 24), 0.0003, 2))
        parts.append(screw(side * 0.0137, 0.0770, 0.0140, 0.0034, side))
    # Only on the left: the slide stop and the button for the magazine.
    parts.append(finish(prism("SlideStop", "steel", [
        (-0.0060, 0.0166, 0.0015), (0.0100, 0.0166, 0.002), (0.0160, 0.0136, 0.003), (0.0300, 0.0136, 0.003), (0.0300, 0.0192, 0.003), (0.0180, 0.0192, 0.003), (0.0120, 0.0222, 0.002), (-0.0060, 0.0222, 0.0015)],
        -0.0172, -0.0142), 0.0007, 2))
    parts.append(finish(turned("Pin", "steel", [(-0.0140, 0.0022), (-0.0180, 0.0022)], (0.0260, 0.0164), "X", 24), 0.0004, 2))
    for i in range(5):
        y = -0.0048 + i * 0.0026
        parts.append(finish(prism("Ridge", "steel", rect(y, y + 0.0013, 0.0176, 0.0212, 0.0004), -0.0178, -0.0168), 0.0003, 1))
    parts.append(finish(turned("Collar", "receiver", [(-0.0110, 0.0062), (-0.0147, 0.0062)], (0.0045, -0.0050), "X", 40), 0.0006, 2))
    parts.append(finish(cut(turned("Release", "steel", [(-0.0110, 0.0045), (-0.0168, 0.0045)], (0.0045, -0.0050), "X", 36),
                            *[prism("t", "steel", rect(-0.002, 0.012, -0.0083 + i * 0.0020, -0.0075 + i * 0.0020), -0.02, -0.0162) for i in range(4)]), 0.0003, 2))
    return parts


def body():
    return join("Body", frame() + barrel() + controls())


def slide():
    parts = []
    main = section("Slide", "satin", [
        (-0.0155, 0.0262), (0.0155, 0.0262), (0.0155, 0.0470, 0.001), (0.0088, 0.0655, 0.001), (-0.0088, 0.0655, 0.001), (-0.0155, 0.0470, 0.001)], -0.0520, 0.0783)
    tools = [section("t", "satin", [(-0.0118, 0.01), (0.0118, 0.01), (0.0118, 0.0460), (0.0076, 0.0580), (-0.0076, 0.0580), (-0.0118, 0.0460)], -0.0280, 0.09),
             prism("t", "satin", rect(-0.06, -0.0250, 0.01, 0.0368, 0.002), -0.0053, 0.0053),
             # The port is open to the right and above.
             prism("t", "satin", rect(0.0060, 0.0560, 0.0410, 0.08, 0.004), 0.0020, 0.04),
             # The back is cut at a slant.
             prism("t", "satin", [(-0.07, 0.0520), (-0.0520, 0.0520), (-0.0465, 0.08), (-0.07, 0.08)], -0.03, 0.03)]
    for side in (1, -1):
        for i in range(7):
            y = -0.0478 + i * 0.0041
            tools.append(prism("t", "satin", [(y, 0.0290), (y + 0.0018, 0.0290), (y + 0.0063, 0.0462), (y + 0.0045, 0.0462)], *between(side, 0.0144, 0.03)))
    # A slanted field on the side without the port.
    tools.append(prism("t", "satin", [(-0.0060, 0.0300, 0.002), (0.0660, 0.0300, 0.002), (0.0705, 0.0440, 0.002), (-0.0025, 0.0440, 0.002)], -0.03, -0.0146))
    parts.append(finish(cut(main, *tools), 0.0005, 2))
    for side in (1, -1):
        arm = prism("Arm", "satin", [(0.0700, 0.0262), (0.1760, 0.0262, 0.003), (0.1800, 0.0320, 0.002), (0.1760, 0.0400, 0.003), (0.0700, 0.0400)], *between(side, 0.0111, 0.0155))
        parts.append(finish(cut(arm, *[prism("t", "satin", [(y, 0.0285), (y + 0.0016, 0.0285), (y + 0.0040, 0.0378), (y + 0.0024, 0.0378)], *between(side, 0.0146, 0.03))
                                       for y in [0.1440 + i * 0.0041 for i in range(6)]]), 0.0004, 2))
    # The bolt behind the port, with its teeth and the claw that pulls cases out.
    head = turned("Bolt", "bright", [(-0.0300, 0.0098), (0.0140, 0.0098), (0.0142, 0.0088), (0.0182, 0.0088)], (0, BORE_Z), sides=48)
    parts.append(finish(cut(head, *[prism("t", "bright", rect(0.0140, 0.03, BORE_Z + 0.0062, 0.08), x - 0.0011, x + 0.0011) for x in (-0.0040, 0.0010, 0.0056)]), 0.0004, 2))
    parts.append(finish(prism("Claw", "steel", rect(0.0010, 0.0196, 0.0438, 0.0478, 0.0006), 0.0080, 0.0109), 0.0004, 2))
    # Plate at the back, with the firing pin.
    parts.append(finish(prism("Plate", "steel", rect(-0.0526, -0.0500, 0.0385, 0.0505, 0.002), -0.0070, 0.0070), 0.0004, 2))
    parts.append(finish(turned("FiringPin", "bright", [(-0.0534, 0.0018), (-0.0510, 0.0018)], (0, 0.0420), sides=20), 0.0003, 1))
    # Rear sight with a notch and two dots.
    parts.append(finish(prism("SightBase", "receiver", [(-0.0475, 0.0648), (-0.0285, 0.0648), (-0.0285, 0.0668, 0.001), (-0.0380, 0.0690, 0.002), (-0.0465, 0.0690, 0.001)], -0.0108, 0.0108), 0.0006, 2))
    blade = section("Blade", "receiver", [
        (-0.0108, 0.0680), (0.0108, 0.0680), (0.0108, 0.0745, 0.0014), (0.0092, 0.0762, 0.001), (0.0026, 0.0762, 0.0004), (0.0026, 0.0712, 0.0008),
        (-0.0026, 0.0712, 0.0008), (-0.0026, 0.0762, 0.0004), (-0.0092, 0.0762, 0.001), (-0.0108, 0.0745, 0.0014)], REAR_SIGHT_Y, REAR_SIGHT_Y + 0.0052)
    parts.append(finish(blade, 0.0004, 2))
    for side in (1, -1):
        parts.append(finish(turned("Dot", "bead", [(REAR_SIGHT_Y - 0.0004, 0.0012), (REAR_SIGHT_Y + 0.001, 0.0012)], (side * 0.0062, SIGHT_Z), sides=20), 0.0002, 1))
    return join("Slide", parts)


def hammer():
    """Drawn upright around its pivot, then cocked."""
    shape = prism("Hammer", "steel", [
        (0.0050, -0.0050, 0.004), (0.0045, 0.0120, 0.002), (0.0035, 0.0250, 0.002), (-0.0060, 0.0268, 0.004), (-0.0150, 0.0236, 0.002), (-0.0142, 0.0208, 0.001),
        (-0.0070, 0.0205, 0.004), (-0.0045, 0.0120, 0.006), (-0.0050, -0.0050, 0.004)], -0.0041, 0.0041)
    grooves = [prism("t", "steel", [(y, 0.0300), (y + 0.0008, 0.0300), (y + 0.0004, 0.0245 + (y + 0.0135) * 0.22)], -0.01, 0.01) for y in [-0.0135 + i * 0.0018 for i in range(5)]]
    ring = turned("t", "steel", [(-0.01, 0.0021), (0.01, 0.0021)], (-0.0008, 0.0140), "X", 24)
    part = finish(cut(shape, ring, *grooves), 0.0005, 2)
    part.data.transform(Matrix.Translation(HAMMER_PIVOT) @ Matrix.Rotation(math.radians(HAMMER_FALL), 4, "X"))
    return join("Hammer", [part])


def cartridge(y, z, bullet=True):
    rows = [(0.0, 0.0058), (0.0008, 0.0063), (0.0018, 0.0063), (0.0024, 0.0054), (0.0034, 0.0054), (0.0040, 0.0063), (0.0260, 0.0062)]
    inside = [] if bullet else [(0.0260, 0.0055), (0.0060, 0.0052)]
    parts = [finish(turned("Brass", "brass", [(y + p, r) for p, r in rows + inside], (0, z), sides=36), 0.0002, 1)]
    if bullet:
        tip = [(0.0255, 0.0057), (0.0290, 0.0057), (0.0325, 0.0046), (0.0345, 0.0032), (0.0347, 0.0022), (0.0338, 0.0014)]
        parts.append(finish(turned("Tip", "copper", [(y + p, r) for p, r in tip], (0, z), sides=32), 0.0002, 1))
    else:
        parts.append(finish(turned("Primer", "copper", [(y - 0.0002, 0.0023), (y + 0.0010, 0.0023)], (0, z), sides=24), 0.0002, 1))
    return parts


def magazine():
    """Leans like the grip. Slides out along MAGAZINE_WAY."""
    def lean(z):
        return -0.0050 + LEAN * z

    top, low = 0.0245, -0.1060
    case = prism("Box", "steel", [
        (lean(top) - 0.0180, top, 0.002), (lean(top) + 0.0165, top - 0.002, 0.002), (lean(low) + 0.0165, low, 0.001), (lean(low) - 0.0180, low, 0.001)], -0.0102, 0.0102)
    tools = [prism("t", "steel", rect(-0.0135, 0.03, 0.0130, 0.04), -0.0066, 0.0066)]
    for side in (1, -1):
        for i in range(6):
            z = -0.0060 - i * 0.0150
            tools.append(turned("t", "steel", [(side * 0.0085, 0.0022), (side * 0.03, 0.0022)], (lean(z) - 0.0110, z), "X", 24))
        tools.append(prism("t", "steel", [(lean(z) + d, z) for d, z in ((0.0020, 0.0060), (0.0040, 0.0060), (0.0040, -0.0930), (0.0020, -0.0930))], *between(side, 0.0095, 0.03)))
    parts = [finish(cut(case, *tools), 0.0007, 2)]
    # The foot closes the grip and gives something to pull on.
    foot = prism("Foot", "polymer", [
        (-0.0790, -0.0950, 0.002), (-0.0215, -0.1080, 0.002), (-0.0205, -0.1165, 0.004), (-0.0290, -0.1205, 0.004), (-0.0810, -0.1070, 0.004)], -0.0158, 0.0158)
    grooves = [prism("t", "polymer", [(-0.09, -0.0985 - k * 0.0034), (-0.01, -0.1165 - k * 0.0034), (-0.01, -0.1177 - k * 0.0034), (-0.09, -0.0997 - k * 0.0034)], *between(side, 0.0151, 0.03))
               for k in range(2) for side in (1, -1)]
    parts.append(finish(cut(foot, *grooves), 0.0010, 2))
    parts += cartridge(-0.0135, 0.0225)
    return join("Magazine", parts)


def empty_case():
    """What flies out. Its middle is the origin."""
    return join("Case", cartridge(-0.0130, 0.0, False))


if __name__ == "__main__":
    reset()
    write_fine_surface()
    save_pistol("deagle", [body(), slide(), hammer(), trigger()], [magazine(), empty_case()], {"Hammer": HAMMER_PIVOT})
