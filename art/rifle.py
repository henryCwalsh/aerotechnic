"""Original compact rifle, slightly futuristic. Every moving part is separate.

The origin is at the top of the grip, forward is +Y. Writes the full model for your
own hands and a light one for the world, see long_parts.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from long_parts import *


BARREL_Z = 0.070
# The same as WeaponView.SIGHT.
SIGHT_Z = 0.144
LOW, HIGH = SIGHT_Z - 0.0145, SIGHT_Z + 0.0145
WELL = rect(0.1005, 0.1615, -0.05, 0.030, 0.003)
WELL_PANEL = [(0.101, -0.021, 0.003), (0.160, -0.021, 0.003), (0.166, 0.013, 0.004), (0.107, 0.013, 0.004)]


def upper():
    parts = []
    shell = bar("receiver", mirror([
        (0.0190, 0.0452), (0.0225, 0.0500, 0.002), (0.0225, 0.0780, 0.005), (0.0135, 0.0945, 0.003)]), -0.075, 0.205)
    tools = [
        # Port on the right, with a low step around it, and the way of the handle on the left.
        slab("steel", rect(0.048, 0.126, 0.0585, 0.0800, 0.004), 0.0, 0.04),
        slab("steel", rect(0.0455, 0.1285, 0.0560, 0.0825, 0.005), 0.0219, 0.04),
        slab("steel", slot(0.040, 0.158, 0.0690, 0.0042), -0.04, 0.0),
        slab("steel", slot(0.0365, 0.1615, 0.0690, 0.0066), -0.04, -0.0218),
        # Room around the tube at the back.
        turned("t", "steel", [(-0.08, 0.0172), (-0.0728, 0.0172)], (0, 0.064), sides=40)]
    tools += pockets(rect(-0.061, 0.028, 0.0570, 0.0750, 0.003), 0.0213)
    for side in (1, -1):
        # Where the rail bridge sits on it, and two slanted cuts in front.
        tools.append(prism("t", "steel", rect(-0.09, 0.22, 0.0805, 0.0813), *between(side, 0.0196, 0.03)))
        for y in (0.172, 0.180):
            tools.append(prism("t", "steel", [(y, 0.04), (y + 0.0022, 0.04), (y + 0.0102, 0.0800), (y + 0.008, 0.0800)], *between(side, 0.0214, 0.03)))
        # Slanted pockets in the slanted top.
        for i in range(4):
            y = 0.072 + i * 0.027
            tools.append(milled([(y, -0.0050, 0.002), (y + 0.019, -0.0050, 0.002), (y + 0.0235, 0.0050, 0.002), (y + 0.0045, 0.0050, 0.002)],
                                (side * 0.0178, 0, 0.0874), (side * 0.0165, 0, 0.0090), 0.0012))
    parts.append(shape(shell, 0.0016, tools, 0.0004, grid=0.026))
    # The seam between both halves, and what is behind it.
    parts.append(shape(bar("steel", rect(-0.0172, 0.0172, 0.040, 0.050), -0.070, 0.198), 0))
    # Dark tube the bolt slides in, with the back of the barrel at its end.
    parts.append(shape(turned("Tunnel", "steel", [(0.02, 0.0118), (0.150, 0.0118)], (0, BARREL_Z), sides=28), 0))
    parts.append(ring("steel", [(0.147, 0.0150), (0.160, 0.0150), (0.160, 0.0060), (0.153, 0.0060), (0.147, 0.0112)], (0, BARREL_Z), sides=28))
    # Left: what it is. Right: the cover of the port hangs open on its rod and spring.
    parts.append(letters("VARN 6", 0.0076, (-0.0213, -0.0350, 0.0665), (-1, 0, 0)))
    parts.append(letters("5.8 X 41\nNO 0417 K", 0.0036, (-0.0213, 0.0080, 0.0662), (-1, 0, 0)))
    parts.append(letters("KEEP CLEAR OF BOLT", 0.0030, (0.0213, -0.0165, 0.0660), (1, 0, 0)))
    parts.append(lathe("steel", [(0.045, 0.0011), (0.129, 0.0011)], (0.0238, 0.0563), sides=10, bevel=0))
    parts.append(spring("steel", (0.0238, 0.076, 0.0563), (0.0238, 0.096, 0.0563), 0.0017, 0.0004, 8))
    parts.append(shape(slab("receiver", rect(0.049, 0.1255, 0.0355, 0.0552, 0.002), 0.0234, 0.0246), 0.0005,
                       [slab("steel", rect(0.053, 0.1215, 0.0395, 0.0512, 0.002), 0.0241, 0.03)], 0.0003))
    lump = from_above("Deflector", "receiver", soft([(0.018, 0.0330), (0.0262, 0.0400, 0.002), (0.0262, 0.0425, 0.001), (0.018, 0.0435)]), 0.0600, 0.0790)
    parts.append(shape(lump, 0.0012))
    return parts


def lower():
    parts = []
    frame = slab("receiver", [
        (-0.072, 0.0442), (-0.072, 0.012, 0.010), (-0.048, 0.000, 0.004), (0.016, 0.000, 0.004), (0.084, 0.000, 0.004),
        (0.092, -0.030, 0.003), (0.168, -0.030, 0.004), (0.176, 0.012, 0.012), (0.200, 0.030, 0.006), (0.200, 0.0442)], 0.0185)
    tools = [slab("steel", WELL, 0.0135), slab("steel", rect(0.028, 0.066, -0.01, 0.02, 0.002), 0.006)]
    tools += pockets(WELL_PANEL, 0.0174)
    # Lighter above the trigger, between the lever and the catch.
    tools += pockets([(-0.001, 0.0065, 0.003), (0.066, 0.0065, 0.003), (0.066, 0.0360, 0.004), (0.008, 0.0360, 0.008)], 0.0177)
    tools += pockets(rect(0.1000, 0.1660, 0.0205, 0.0212), 0.0180)
    tools += [sink((side * 0.0185, y, z), (side, 0, 0), 0.0052, 0.0012) for side in (1, -1) for y, z in ((-0.058, 0.033), (0.186, 0.037))]
    parts.append(shape(frame, 0.0020, tools, 0.0004, grid=0.026))
    for side in (1, -1):
        # Slanted ribs on the well for a hand that pushes a magazine in.
        for i in range(6):
            y = 0.1085 + i * 0.0092
            rib = slab("receiver", [(y, -0.0165, 0.001), (y + 0.0042, -0.0165, 0.001), (y + 0.0100, 0.0085, 0.001), (y + 0.0058, 0.0085, 0.001)], *between(side, 0.0170, 0.0182))
            parts.append(shape(rib, 0.0005, segments=1))
        # Magazine catch in a raised fence.
        fence = slab("receiver", rect(0.0735, 0.0965, 0.0055, 0.0265, 0.004), *between(side, 0.0170, 0.0198))
        parts.append(shape(fence, 0.0008, [pocket(rect(0.0777, 0.0923, 0.0097, 0.0223, 0.003), side, 0.0160)], 0.0003))
        parts.append(shape(slab("steel", rect(0.0782, 0.0918, 0.0102, 0.0218, 0.003), *between(side, 0.0150, 0.0203)), 0.0006,
                           [pocket(rect(0.070, 0.10, z, z + 0.0011), side, 0.0198) for z in (0.0128, 0.0154, 0.0180)], 0.0002))
        # Fire lever: a hub with a coin slot, a tapered arm and its three places.
        x = side * 0.0185
        arm = slab("steel", [(-0.0345, 0.0230, 0.003), (-0.0215, 0.0222, 0.003), (-0.0060, 0.0258, 0.002), (-0.0060, 0.0305, 0.002), (-0.0330, 0.0305, 0.003)], *between(side, 0.0190, 0.0226))
        parts.append(shape(arm, 0.0010, [pocket(rect(y, y + 0.0011, 0.02, 0.04), side, 0.0219) for y in (-0.0150, -0.0125, -0.0100)], 0.0002))
        parts.append(stud((x, -0.028, 0.0265), (side, 0, 0), 0.0058, "slot", high=0.0050, spin=0.5))
    parts.append(letters("S", 0.0040, (-0.0185, 0.0000, 0.0395), (-1, 0, 0)))
    parts.append(letters("1", 0.0040, (-0.0185, -0.0135, 0.0395), (-1, 0, 0), mat="bead"))
    parts.append(letters("A", 0.0040, (-0.0185, -0.0285, 0.0395), (-1, 0, 0), mat="bead"))
    # Bolt catch on the left.
    paddle = slab("steel", [(0.108, 0.0240, 0.002), (0.121, 0.0240, 0.002), (0.121, 0.0340, 0.002), (0.146, 0.0355, 0.002), (0.146, 0.0410, 0.002), (0.108, 0.0410, 0.002)], -0.0214, -0.0175)
    parts.append(shape(paddle, 0.0009, [box(-0.03, -0.0209, 0.10, 0.1212, z, z + 0.0010) for z in (0.0260, 0.0283, 0.0306, 0.0329)], 0.0002))
    parts.append(stud((-0.0214, 0.1400, 0.0383), (-1, 0, 0), 0.0016, "roll", high=0.0003))
    # Lip of the well.
    lip = slab("receiver", rect(0.0905, 0.1705, -0.0345, -0.0285, 0.0025), 0.0205)
    funnel = slab("steel", rect(0.1005, 0.1615, -0.05, 0.0, 0.003), 0.0135)
    parts.append(shape(lip, 0.0016, [funnel], 0.0012, 3))
    # Takedown pins, axles of the trigger, and the grip screw.
    parts += studs(0.0174, [(-0.058, 0.033), (0.186, 0.037)], 0.0042, "slot", high=0.0014)
    parts += studs(0.0177, [(0.048, 0.030), (0.010, 0.014)], 0.0026, "roll", high=0.0008)
    parts += studs(0.0185, [(0.184, 0.0225)], 0.0015, "pin", high=0.0004)
    return parts


def hand_guard():
    """Angular shell with slanted vents, over a visible barrel. The left hand is fitted
    to it: its outside stays where it is."""
    parts = []
    hull = [(0.0150, 0.0395, 0.002), (0.0245, 0.0520, 0.003), (0.0245, 0.0800, 0.003), (0.0150, 0.0930, 0.002)]
    shell = bar("panel", mirror(hull), 0.2065, 0.432)
    tools = [bar("steel", mirror([(0.0120, 0.0440), (0.0207, 0.0545), (0.0207, 0.0775), (0.0120, 0.0885)]), 0.19, 0.45)]
    for i in range(5):
        y = 0.232 + i * 0.039
        tools.append(slab("steel", [(y, 0.0585, 0.003), (y + 0.021, 0.0585, 0.003), (y + 0.0285, 0.0745, 0.003), (y + 0.0075, 0.0745, 0.003)], 0.04))
    for i in range(4):
        y = 0.250 + i * 0.042
        tools.append(bar("steel", rect(-0.0052, 0.0052, 0.030, 0.050, 0.003), y, y + 0.024))
    tools.append(slab("steel", [(0.40, 0.03), (0.44, 0.03), (0.44, 0.058)], 0.04))
    for side in (1, -1):
        slant = Vector((side * 0.0130, 0, 0.0095)).normalized()
        for i in range(5):
            tools.append(sink((side * 0.01975, 0.2545 + i * 0.039, 0.0865), slant, 0.0036, 0.012, 16))
        for y in (0.2175, 0.4215):
            tools.append(sink((side * 0.0245, y, 0.066), (side, 0, 0), 0.0042, 0.0012))
        # A line along the side, as left by the mould.
        tools.append(prism("t", "steel", rect(0.20, 0.44, 0.0783, 0.0789), *between(side, 0.0241, 0.03)))
    parts.append(shape(shell, 0.0013, tools, 0.0006, grid=0.030))
    parts += studs(0.0234, [(0.2175, 0.066), (0.4215, 0.066)], 0.0032, "hex", high=0.0012)
    # Dark band where it meets the receiver.
    parts.append(shape(bar("steel", mirror([(0.0170, 0.0415), (0.0232, 0.0510, 0.002), (0.0232, 0.0790, 0.003), (0.0145, 0.0925, 0.002)]), 0.2030, 0.2080), 0.0006, segments=1))
    # Ribbed strips for the hand.
    for side in (1, -1):
        parts.append(comb("rubber", 17, 0.0092, 0.0052, 0.0052, 0.0012, (side * 0.01975, 0.236, 0.04575), (side * 0.0125, 0, -0.0095)))
    return parts


def barrel():
    at = (0, BARREL_Z)
    parts = [lathe("steel", [(0.19, 0.0125), (0.236, 0.0125), (0.240, 0.0100), (0.395, 0.0092), (0.400, 0.0088), (0.4700, 0.0082),
                             (0.4710, 0.0090), (0.4745, 0.0090), (0.4760, 0.0082), (0.490, 0.0082)], at),
             lathe("steel", [(0.20, 0.0036), (0.415, 0.0036)], (0, BARREL_Z + 0.0135), sides=12, bevel=0)]
    # Gas block: pinned, with a knob to set it.
    block = bar("steel", mirror([(0.0110, 0.0585, 0.004), (0.0110, 0.0790, 0.003), (0.0060, 0.0885, 0.003)]), 0.4000, 0.4220)
    parts.append(shape(block, 0.0010, [box(-0.02, 0.02, 0.4100, 0.4112, 0.05, 0.064)], 0.0003))
    parts += studs(0.0110, [(0.4045, 0.0640), (0.4175, 0.0640)], 0.0014, "roll", high=0.0003)
    parts.append(knurled("steel", 0.4215, 0.4290, 0.0040, (0, 0, BARREL_Z + 0.0135), sides=16, straight=True))
    # Crush washer, then the brake: hollow, with the crowned muzzle inside.
    parts.append(ring("bright", [(0.4800, 0.0085), (0.4806, 0.0112), (0.4834, 0.0112), (0.4840, 0.0085)], at, sides=28, bevel=0.0002))
    brake = ring("steel", [
        (0.4840, 0.0080), (0.4840, 0.0118), (0.4880, 0.0132), (0.4900, 0.0132), (0.4915, 0.0122), (0.4940, 0.0122), (0.4955, 0.0136),
        (0.5480, 0.0136), (0.5520, 0.0122), (0.5520, 0.0074), (0.5502, 0.0052), (0.5470, 0.0052), (0.5460, 0.0098), (0.5010, 0.0098), (0.5000, 0.0080)],
        at, sides=32, tools=[
            *[slab("steel", [(y, 0.064, 0.0015), (y + 0.0078, 0.064, 0.0015), (y + 0.0098, 0.0765, 0.0015), (y + 0.002, 0.0765, 0.0015)], 0.03)
              for y in (0.5030, 0.5175, 0.5320)],
            *[bar("steel", rect(-0.0024, 0.0024, 0.076, 0.10, 0.001), y, y + 0.0065) for y in (0.507, 0.5215, 0.536)],
            # Flats for a wrench.
            *[box(*between(side, 0.0121, 0.03), 0.4868, 0.4912, 0.05, 0.09) for side in (1, -1)]], bevel=0.0006)
    parts.append(brake)
    parts.append(ring("steel", [(0.4900, 0.0084), (0.5030, 0.0084), (0.5042, 0.0072), (0.5042, 0.0052), (0.5030, 0.0031), (0.4900, 0.0031)], at, sides=28, bevel=0.0003))
    parts.append(shape(turned("Bore", "rubber", [(0.4900, 0.0034), (0.4930, 0.0034)], at, sides=12), 0))
    return parts


def folded_sight():
    """Backup rear sight, folded flat so it stays out of the red dot sight."""
    base = bar("steel", mirror([(0.0125, 0.0985), (0.0125, 0.1035, 0.001), (0.0080, 0.1056, 0.001)]), -0.052, -0.026)
    parts = [shape(base, 0.0009, [box(-0.0040, 0.0040, -0.044, -0.02, 0.1046, 0.12)], 0.0003)]
    parts.append(lathe("steel", [(-0.0110, 0.0030), (0.0110, 0.0030)], (-0.047, 0.1062), "X", 16))
    parts.append(knurled("steel", 0.0108, 0.0150, 0.0042, (0, -0.047, 0.1062), (1, 0, 0), 20, straight=True))
    parts.append(stud((-0.0110, -0.047, 0.1062), (-1, 0, 0), 0.0024, "slot", high=0.0008))
    leaf = slab("steel", rect(-0.0470, -0.0170, 0.1050, 0.1080, 0.0012), 0.0085)
    parts.append(shape(leaf, 0.0008, [
        sink((0, -0.0245, 0.1080), UP, 0.0030, 0.006, 20), sink((0, -0.0245, 0.1080), UP, 0.0052, 0.0007, 24),
        *[box(-0.02, 0.02, y, y + 0.0011, 0.1075, 0.12) for y in (-0.0420, -0.0396, -0.0372, -0.0348)]], 0.0003))
    return parts


def red_dot_sight():
    """Open sight on a riser. The middle of its window is SIGHT_Z high; the game
    puts exactly that point in front of the eye. The dot is drawn by the lens."""
    foot = bar("receiver", mirror([
        (0.0150, 0.0975, 0.001), (0.0150, 0.1040, 0.002), (0.0100, 0.1090, 0.003), (0.0092, 0.1160, 0.004), (0.0110, LOW - 0.0060, 0.002)]), 0.014, 0.066)
    # The riser is hollow, which keeps it light.
    parts = [shape(foot, 0.0012, [
        slab("steel", [(0.026, 0.1075, 0.0025), (0.054, 0.1075, 0.0025), (0.058, LOW - 0.0085, 0.0025), (0.022, LOW - 0.0085, 0.0025)], 0.03),
        box(-0.0062, 0.0062, 0.01, 0.0152, 0.1115, 0.1205),
        *[sink((0.0150, y, 0.1010), (1, 0, 0), 0.0042, 0.0010) for y in (0.026, 0.054)],
        *[box(*between(-1, 0.0140, 0.02), y, y + 0.0012, 0.09, 0.1032) for y in (0.020, 0.0395, 0.059)]], 0.0005, grid=0.022)]
    parts.append(letters("RD-2", 0.0030, (0, 0.0152, 0.1160), (0, -1, 0)))
    deck = bar("receiver", mirror([(0.0165, LOW - 0.0070, 0.002), (0.0185, LOW - 0.0020, 0.0015), (0.0150, LOW, 0.001)]), 0.006, 0.070)
    parts.append(shape(deck, 0.0012, [
        # Ridges against glare, the well of the lamp, the battery door.
        *[box(-0.0125, 0.0125, 0.0205 + i * 0.0024, 0.0217 + i * 0.0024, LOW - 0.0006, LOW + 0.01) for i in range(10)],
        bar("steel", rect(-0.0055, 0.0055, LOW - 0.0035, LOW + 0.01, 0.001), 0.0095, 0.0175),
        bar("steel", rect(-0.0108, 0.0108, LOW - 0.0057, LOW - 0.0014, 0.0008), 0.0, 0.0068)], 0.0004, grid=0.022))
    parts.append(stud((0, 0.0135, LOW - 0.0035), (0, 0.25, 1), 0.0024, "roll", "bright", 0.0016))
    parts.append(shape(bar("polymer", rect(-0.0103, 0.0103, LOW - 0.0052, LOW - 0.0019, 0.0008), 0.0063, 0.009), 0.0004, segments=1))
    parts += [stud((x, 0.0063, LOW - 0.0035), (0, -1, 0), 0.0013, "slot", high=0.0003, spin=x * 90) for x in (-0.0082, 0.0082)]
    frame = bar("receiver", mirror([(0.0205, LOW - 0.0045, 0.003), (0.0225, SIGHT_Z, 0.010), (0.0205, HIGH + 0.0026, 0.006)]), 0.045, 0.060)
    window = mirror([(0.0180, LOW, 0.004), (0.0198, SIGHT_Z, 0.010), (0.0182, HIGH, 0.006)])
    cheeks = [box(*between(side, 0.0216, 0.03), 0.0478 + i * 0.0035, 0.0492 + i * 0.0035, SIGHT_Z - 0.0085, SIGHT_Z + 0.0085) for side in (1, -1) for i in range(3)]
    parts.append(shape(frame, 0.0014, [bar("steel", soft(window, 3), 0.03, 0.08), *cheeks], 0.0006, 3))
    parts.append(stud((0, 0.0525, HIGH + 0.0024), UP, 0.0026, "slot", high=0.0004))
    # Brightness, battery cap, the clamp on the rail.
    for y in (0.018, 0.027):
        parts.append(stud((-0.0172, y, LOW - 0.0035), (-1, 0, 0), 0.0029, "pin", "rubber", 0.0022))
    parts.append(letters("+    -", 0.0042, (-0.0151, 0.0225, 0.1005), (-1, 0, 0)))
    parts.append(knurled("steel", 0.0165, 0.0200, 0.0046, (0, 0.024, LOW - 0.0036), (1, 0, 0), 24, straight=True))
    parts.append(stud((0.0199, 0.024, LOW - 0.0036), (1, 0, 0), 0.0034, "slot", high=0.0004))
    parts += [stud((0.0140, y, 0.1010), (1, 0, 0), 0.0032, "hex", high=0.0022) for y in (0.026, 0.054)]
    return parts


def stock():
    """Skeleton frame on a tube, with a cheek rest and a soft pad."""
    at = (0, 0.064)
    parts = [lathe("steel", [(-0.200, 0.0125), (-0.090, 0.0125)], at, tools=[
        box(-0.0025, 0.0025, -0.122, -0.0925, 0.070, 0.08)])]
    # Nut with notches, and a plate with a sling loop.
    nut = ring("steel", [(-0.0885, 0.0120), (-0.0885, 0.0150), (-0.0875, 0.0160), (-0.0800, 0.0160), (-0.0800, 0.0120)], at, sides=36, tools=[
        put(box(-0.0022, 0.0022, -0.0890, -0.0850, 0.0142, 0.02), (0, 0, 0.064), AHEAD, i * math.tau / 7) for i in range(7)])
    parts.append(nut)
    plate = bar("steel", mirror([(0.0100, 0.0440, 0.004), (0.0168, 0.0520, 0.005), (0.0168, 0.0760, 0.007), (0.0090, 0.0835, 0.004)]), -0.0800, -0.0735)
    parts.append(shape(plate, 0.0009))
    parts.append(sweep("steel", [(-0.0150, -0.0770, 0.0580), (-0.0230, -0.0790, 0.0570), (-0.0268, -0.0815, 0.0545), (-0.0268, -0.0840, 0.0490),
                                 (-0.0240, -0.0840, 0.0465), (-0.0165, -0.0790, 0.0480), (-0.0120, -0.0770, 0.0500)], 0.0013))

    frame = slab("panel", [
        (-0.125, 0.082, 0.006), (-0.252, 0.088, 0.004), (-0.258, -0.032, 0.006), (-0.232, -0.036, 0.008), (-0.180, 0.030, 0.020), (-0.125, 0.042, 0.006)], 0.0170)
    cup, hole = zip(*[sling_cup((side * 0.0166, -0.1365, 0.0610), (side, 0, 0)) for side in (1, -1)])
    hollow = [(-0.198, 0.040, 0.005), (-0.242, 0.044, 0.005), (-0.246, -0.016, 0.006), (-0.236, -0.017, 0.005)]
    step_in = [(-0.1925, 0.0455, 0.006), (-0.2455, 0.0485, 0.006), (-0.2500, -0.0215, 0.007), (-0.2335, -0.0230, 0.007)]
    tools = [slab("steel", hollow, 0.03), *pockets(step_in, 0.0150), *hole]
    tools += pockets(slot(-0.222, -0.152, 0.0610, 0.0062), 0.0145)
    # The seam of the mould, over the top and along the lower edge.
    tools.append(slab("steel", [(-0.10, 0.0803), (-0.27, 0.0883), (-0.27, 0.10), (-0.10, 0.10)], 0.0003))
    frame = shape(frame, 0.0040, tools, 0.0007, 3, grid=0.022)
    parts += [frame, *cup]
    for side in (1, -1):
        out = (side, 0, 0)
        # Steps of its length, seen through the slot.
        for i in range(7):
            parts.append(stud((side * 0.0143, -0.217 + i * 0.0100, 0.0610), out, 0.0021, "roll", high=0.0008))
        parts.append(stud((side * 0.0168, -0.2395, 0.0640), out, 0.0036, "hex", high=0.0010))
    parts.append(letters(">PA6-GF30<", 0.0036, (-0.01695, -0.2170, 0.0515), (-1, 0, 0), mat="panel", thick=0.0004, wear=0.3))
    # Cheek rest, clipped over the top.
    rest = bar("polymer", mirror([(0.0177, 0.0715, 0.002), (0.0172, 0.0830, 0.005), (0.0110, 0.0898, 0.006)]), -0.2385, -0.1480)
    rest = shape(rest, 0.0026, [
        bar("steel", mirror([(0.0166, 0.050), (0.0160, 0.0800, 0.004), (0.0090, 0.0860, 0.004)]), -0.26, -0.13),
        *[box(-0.0125, 0.0125, y, y + 0.0016, 0.0892, 0.10) for y in [-0.2290 + i * 0.0060 for i in range(13)]]], 0.0006, 3, grid=0.018)
    parts.append(rest)
    parts += studs(0.0172, [(-0.2300, 0.0765), (-0.1565, 0.0765)], 0.0026, "star", high=0.0008)

    # Plate, then a soft pad with grooves that lets air out.
    parts.append(shape(slab("polymer", [(-0.2505, 0.0858, 0.003), (-0.2545, 0.0860, 0.003), (-0.2608, -0.0312, 0.003), (-0.2560, -0.0320, 0.003)], 0.0162), 0.0008))
    pad = slab("rubber", [(-0.2535, 0.0862, 0.002), (-0.2640, 0.0862, 0.007), (-0.2668, 0.0500, 0.03), (-0.2665, 0.0150, 0.03), (-0.2700, -0.0300, 0.008), (-0.2592, -0.0318, 0.002)], 0.0170)
    tools = [box(-0.03, 0.03, -0.29, -0.2632 - 0.0045 * step(0.05, -0.03, z), z, z + 0.0014) for z in [-0.0205 + i * 0.0068 for i in range(15)]]
    parts.append(shape(pad, 0.0045, tools, 0.0004, 3))
    return parts


def body():
    parts = upper() + lower() + grip() + hand_guard() + barrel() + folded_sight() + red_dot_sight() + stock()
    parts += rail("receiver", -0.068, 49, 0.1016, 0.0920, 0.4260)
    return join("Body", parts)


def lens():
    glass = section("Glass", "lens", [
        (-0.0182, LOW - 0.0002, 0.004), (0.0182, LOW - 0.0002, 0.004), (0.0200, SIGHT_Z, 0.010), (0.0184, HIGH + 0.0002, 0.006),
        (-0.0184, HIGH + 0.0002, 0.006), (-0.0200, SIGHT_Z, 0.010)], 0.0520, 0.0532)
    return join("Lens", [shape(glass, 0)])


def magazine():
    """Curved box, hollow, with windows that show the rounds. Slides out along Z."""
    def lean(z):
        return 0.10 * z * abs(z) * 6.0  # Gentle forward curve towards the bottom.

    def outline(low, high, back, front, count=14):
        heights = [high - (high - low) * i / (count - 1) for i in range(count)]
        return [(front - lean(z), z) for z in heights] + [(back - lean(z), z) for z in reversed(heights)]

    case = prism("Case", "polymer", outline(-0.1508, 0.024, 0.1030, 0.1590, 12), -0.0122, 0.0122)
    tools = [prism("t", "steel", outline(-0.145, 0.0150, 0.1055, 0.1565, 8), -0.0102, 0.0102),
             # Its lips hold the top round.
             slab("steel", rect(0.1062, 0.1562, 0.010, 0.04, 0.001), 0.0079), box(-0.02, 0.02, 0.1440, 0.17, 0.0170, 0.04)]
    windows = [-0.052 - i * 0.0225 for i in range(4)]
    for z in windows:
        middle = 0.1315 - lean(z)
        tools.append(slab("steel", rect(middle - 0.0120, middle + 0.0120, z - 0.0078, z + 0.0078, 0.003), 0.03))
        tools += pockets(rect(middle - 0.0140, middle + 0.0140, z - 0.0096, z + 0.0096, 0.004), 0.0116)
    for y in (0.1085, 0.1535):
        points = [(y - lean(z) - 0.0014, z) for z in (-0.040, -0.07, -0.10, -0.138)] + [(y - lean(z) + 0.0014, z) for z in (-0.138, -0.10, -0.07, -0.040)]
        tools += pockets(points, 0.0112)
    # Steps for the fingers in front and at the back.
    for i in range(10):
        z = -0.049 - i * 0.0092
        tools += [box(-0.02, 0.02, 0.1582 - lean(z), 0.18, z, z + 0.0032), box(-0.02, 0.02, 0.08, 0.1038 - lean(z), z, z + 0.0032)]
    parts = [shape(case, 0.0020, tools, 0.0005)]
    for z, count in zip(windows, (10, 20, 30, 40)):
        parts.append(letters(str(count), 0.0036, (-0.0122, 0.1472 - lean(z), z), (-1, 0, 0), mat="satin"))
    foot = -0.1508
    base = slab("polymer", [
        (0.0975 - lean(foot), foot + 0.004, 0.003), (0.1650 - lean(foot), foot + 0.004, 0.003),
        (0.1665 - lean(foot), foot - 0.010, 0.004), (0.0975 - lean(foot), foot - 0.007, 0.004)], 0.0148)
    middle = 0.131 - lean(foot)
    parts.append(shape(base, 0.0020, [
        *[pocket(slot(middle - 0.026, middle + 0.026, foot - 0.0022, 0.0016), side, 0.0141) for side in (1, -1)],
        *[box(-0.010, 0.010, middle - 0.022 + i * 0.006, middle - 0.019 + i * 0.006, -0.18, foot - 0.0078) for i in range(8)]], 0.0005, 3))
    parts.append(stud((0, middle, foot - 0.0078), (0, -0.04, -1), 0.0036, "roll", high=0.0010))
    # Rounds: only those one can see, in the windows and between the lips.
    case_line = [(0.0, 0.0044), (0.0007, 0.0049), (0.0016, 0.0049), (0.0021, 0.0042), (0.0030, 0.0042), (0.0036, 0.0049), (0.0350, 0.0048), (0.0385, 0.0034), (0.0420, 0.0034)]
    tip_line = [(0.0415, 0.0031), (0.0455, 0.0026), (0.0490, 0.0014), (0.0502, 0.0003)]
    for i in range(24):
        z = 0.0196 - i * 0.0072
        if i < 3 or min(abs(z - w) for w in windows) < 0.0125:
            way = -1 if i % 2 == 0 else 1
            parts += rounds("brass", "copper", case_line if i < 2 else case_line[5:], tip_line, way * 0.0040, 0.1062 - lean(z), z)
    return join("Magazine", parts)


def bolt():
    """Bolt seen through the port, with a handle on the left. Slides along Y."""
    at = (0.0085, BARREL_Z)
    carrier = lathe("bright", [(0.040, 0.0100), (0.042, 0.0114), (0.128, 0.0114), (0.131, 0.0095), (0.136, 0.0095)], at, sides=36, bevel=0.0006, tools=[
        *[box(0.0165, 0.03, 0.056 + i * 0.0036, 0.0578 + i * 0.0036, 0.05, 0.09) for i in range(7)],
        slab("steel", [(0.090, 0.0670, 0.002), (0.112, 0.0670, 0.002), (0.122, 0.0735, 0.002), (0.100, 0.0735, 0.002)], 0.0155, 0.03)])
    # Its head turns in the barrel: lugs, a claw and the face.
    head = ring("bright", [(0.134, 0.0040), (0.134, 0.0078), (0.1385, 0.0078), (0.1385, 0.0095), (0.1455, 0.0095), (0.1460, 0.0090), (0.1460, 0.0056), (0.1445, 0.0054), (0.1445, 0.0040)],
                at, sides=24, bevel=0.0002, tools=[
        put(box(-0.0013, 0.0013, 0.1380, 0.15, 0.0078, 0.02), (at[0], 0, at[1]), AHEAD, (i + 0.5) * math.tau / 8) for i in range(8)])
    parts = [carrier, head]
    parts.append(shape(slab("steel", [(0.1330, 0.0680, 0.0005), (0.1462, 0.0680, 0.0005), (0.1462, 0.0720, 0.0005), (0.1330, 0.0720, 0.0005)], 0.0160, 0.0186), 0.0005, segments=1))
    parts.append(stud((0.0193, 0.118, 0.0645), (0.95, 0, -0.3), 0.0016, "roll", high=0.0005))
    parts.append(shape(slab("steel", rect(0.146, 0.1555, 0.0655, 0.0725, 0.002), -0.0300, -0.006), 0.0009))
    parts.append(lathe("steel", [
        (-0.0265, 0.0052), (-0.0290, 0.0066), (-0.0310, 0.0060), (-0.0330, 0.0066), (-0.0350, 0.0060), (-0.0370, 0.0066),
        (-0.0390, 0.0060), (-0.0410, 0.0066), (-0.0430, 0.0052)], (0.1508, 0.0690), "X", 24))
    parts.append(stud((-0.0428, 0.1508, 0.0690), (-1, 0, 0), 0.0034, "slot", high=0.0004))
    return join("Bolt", parts)


reset()
save_long("rifle", [body(), magazine(), bolt(), trigger(), lens()], ("Magazine",), [
    ((0, -0.05, -0.05), (0.03, 0.04, 0.06), 0.55),       # grip
    ((0, 0.33, 0.060), (0.04, 0.10, 0.03), 0.5),         # hand guard
    ((0, 0.13, -0.10), (0.03, 0.05, 0.06), 0.45),        # magazine
    ((0, 0.13, 0.015), (0.02, 0.03, 0.02), 0.7),         # its mouth
    ((-0.022, 0.10, 0.069), (0.01, 0.07, 0.010), 0.65),  # way of the handle
    ((-0.036, 0.151, 0.069), (0.012, 0.012, 0.012), 0.9),
    ((0.0085, 0.09, 0.070), (0.02, 0.06, 0.02), 0.7),    # bolt
    ((0, -0.020, 0.027), (0.03, 0.020, 0.010), 0.6),     # lever
    ((0, 0.085, 0.016), (0.03, 0.013, 0.013), 0.6),      # catch
    ((0, -0.195, 0.089), (0.02, 0.050, 0.012), 0.5),     # cheek
    ((0, 0.040, -0.010), (0.006, 0.010, 0.020), 0.7),    # trigger
    ((0, 0.54, 0.070), (0.02, 0.020, 0.02), 0.5)])       # muzzle
