"""Original bolt-action sniper rifle for the demolition class. The bolt, the
magazine and the trigger are separate, and so is the empty case that flies out.

The origin is at the top of the grip, forward is +Y. The grip is the one every
gun has. The fore-end and the bolt knob have hands of their own, see art/grips.py.
Writes the full model and a light one for the world, see long_parts.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from long_parts import *

# The same as in SniperMotion and SniperView.
BORE_Z = 0.0820
SCOPE_Z = 0.1500
KNOB = (0.0560, -0.0060, 0.0500)
FRONT = 0.212
AT, EYE = (0, BORE_Z), (0, SCOPE_Z)
WELL = rect(0.1005, 0.1615, -0.05, 0.080, 0.003)


def action():
    """The round steel receiver. The bolt slides through it."""
    tools = [
        # Ejection port, open to the right and a little upwards, and the cut for the bolt handle.
        slab("steel", rect(0.052, 0.140, 0.0790, 0.1080, 0.006), 0.0035, 0.04),
        slab("steel", rect(-0.09, 0.0160, 0.0600, 0.1080, 0.004), 0.0060, 0.04),
        # Opening for the magazine below.
        slab("steel", rect(0.1005, 0.1615, 0.05, 0.080, 0.003), 0.0110),
        # A flat on the left for the lettering, with a groove on each side of it.
        box(-0.03, -0.0176, -0.012, 0.150, 0.0755, 0.0885),
        *[sink((-0.0180, y, BORE_Z), (-1, 0, 0), 0.0036, 0.0012) for y in (0.030, 0.1615)]]
    parts = [ring("receiver", [
        (-0.070, 0.0108), (-0.070, 0.0170), (-0.066, 0.0185), (-0.060, 0.0185), (-0.0592, 0.0179), (-0.0580, 0.0179), (-0.0572, 0.0185),
        (0.196, 0.0185), (0.198, 0.0172), (0.212, 0.0172), (0.212, 0.0070), (0.180, 0.0070), (0.180, 0.0108)], AT, sides=48, tools=tools, bevel=0.0006, small=0.0006)]
    parts += [stud((-0.0172, y, BORE_Z), (-1, 0, 0), 0.0026, "star", high=0.0010) for y in (0.030, 0.1615)]
    parts.append(letters("LR-9  LYNGE", 0.0062, (-0.0176, 0.0980, BORE_Z + 0.0004), (-1, 0, 0)))
    parts.append(letters("8.5 X 63", 0.0036, (-0.0176, 0.0120, BORE_Z + 0.0004), (-1, 0, 0)))
    # Barrel nut with notches for its wrench.
    parts.append(ring("steel", [(0.2120, 0.0150), (0.2120, 0.0184), (0.2130, 0.0190), (0.2350, 0.0190), (0.2360, 0.0184), (0.2360, 0.0150)], AT, sides=40, bevel=0.0003, tools=[
        put(box(-0.0017, 0.0017, 0.2170, 0.2400, 0.0178, 0.03), (0, 0, BORE_Z), AHEAD, (i + 0.5) * math.tau / 10) for i in range(10)]))
    # Bolt release on the left, on its pin.
    release = slab("steel", rect(-0.046, -0.018, 0.0785, 0.0860, 0.003), -0.0216, -0.0165)
    parts.append(shape(release, 0.0010, [box(-0.03, -0.0210, y, y + 0.0011, 0.07, 0.09) for y in (-0.0430, -0.0406, -0.0382, -0.0358)], 0.0003))
    parts.append(stud((-0.0216, -0.0225, 0.0822), (-1, 0, 0), 0.0016, "roll", high=0.0003))
    # Where the lugs lock, seen through the open port.
    parts.append(ring("bright", [(0.1400, 0.0107), (0.1600, 0.0107), (0.1600, 0.0060), (0.1520, 0.0060), (0.1420, 0.0098)], AT, sides=24, bevel=0))
    return parts


def chassis():
    lower = slab("olive", [
        (-0.076, 0.070, 0.004), (-0.076, 0.010, 0.010), (-0.048, 0.000, 0.004), (0.086, 0.000, 0.004),
        (0.094, -0.026, 0.004), (0.168, -0.026, 0.004), (0.180, 0.014, 0.014), (FRONT, 0.026, 0.006), (FRONT, 0.074, 0.003)], 0.0205)
    tools = [turned("t", "steel", [(-0.10, 0.0186), (0.25, 0.0186)], AT, sides=40), slab("steel", WELL, 0.0135),
             slab("steel", rect(0.028, 0.066, -0.01, 0.02, 0.002), 0.006),
             # Room for the bolt handle and the hand that works it.
             slab("steel", [(-0.09, 0.0560, 0.004), (0.020, 0.0560, 0.006), (0.020, 0.09), (-0.09, 0.09)], 0.0120, 0.03),
             *pockets([(0.103, -0.017, 0.003), (0.161, -0.017, 0.003), (0.169, 0.017, 0.004), (0.111, 0.017, 0.004)], 0.0190),
             *pockets(rect(0.032, 0.092, 0.0340, 0.0520, 0.005), 0.0185),
             *pockets([(-0.006, 0.0060, 0.003), (0.080, 0.0060, 0.003), (0.092, 0.0280, 0.004), (0.006, 0.0280, 0.006)], 0.0198),
             *pockets(rect(0.186, 0.1868, 0.02, 0.08), 0.0199),
             *[sink((side * 0.0205, y, z), (side, 0, 0), 0.0054, 0.0014) for side in (1, -1) for y, z in ((-0.058, 0.026), (0.199, 0.042))]]
    parts = [shape(lower, 0.0020, tools, 0.0006, 3, grid=0.026)]
    for side in (1, -1):
        for i in range(5):  # Bars in the well panel.
            y = 0.1115 + i * 0.0105
            bars = slab("olive", [(y, -0.0125, 0.001), (y + 0.0048, -0.0125, 0.001), (y + 0.0105, 0.0125, 0.001), (y + 0.0057, 0.0125, 0.001)], *between(side, 0.0185, 0.0199))
            parts.append(shape(bars, 0.0006, segments=1))
        # Lightening holes in the long panel.
        parts += [ring("olive", [(side * 0.0180, 0.0042), (side * 0.0180, 0.0060), (side * 0.0193, 0.0060), (side * 0.0193, 0.0042)], (y, 0.0430), "X", 20, bevel=0.0004) for y in (0.045, 0.062, 0.079)]
    lip = slab("olive", rect(0.0905, 0.1715, -0.0310, -0.0245, 0.002), 0.0222)
    parts.append(shape(lip, 0.0016, [slab("steel", rect(0.1005, 0.1615, -0.05, 0.0, 0.003), 0.0135)], 0.0012))
    # Paddle that lets go of the magazine.
    parts.append(shape(slab("steel", [(0.0905, -0.006, 0.002), (0.0965, -0.006, 0.002), (0.0945, -0.036, 0.002), (0.0890, -0.036, 0.002)], 0.0070), 0.0011,
                       [box(-0.02, 0.02, 0.07, 0.0902, z, z + 0.0012) for z in (-0.0330, -0.0300, -0.0270, -0.0240)], 0.0003))

    # Fore-end: broad and flat below, open above so the barrel touches nothing. The left
    # hand is fitted to its outside.
    fore = bar("olive", mirror([(0.0170, 0.0270, 0.004), (0.0268, 0.0400, 0.006), (0.0268, 0.0660, 0.004), (0.0215, 0.0790, 0.003)]), FRONT - 0.001, 0.478)
    tools = [turned("t", "steel", [(0.20, 0.0180), (0.50, 0.0180)], AT, sides=36),
             bar("steel", rect(-0.0180, 0.0180, 0.0800, 0.12), 0.20, 0.50),
             slab("steel", [(0.446, 0.02), (0.49, 0.02), (0.49, 0.052)], 0.04)]
    for i in range(5):
        y = 0.236 + i * 0.046
        tools += pockets(slot(y, y + 0.032, 0.0530, 0.0038), 0.0200)
        tools += pockets(slot(y - 0.0016, y + 0.0336, 0.0530, 0.0054), 0.0262)
    tools += [bar("steel", rect(-0.0038, 0.0038, 0.02, 0.0315, 0.002), y, y + 0.032) for y in (0.244 + i * 0.046 for i in range(4))]
    tools += [sink((side * 0.0268, y, 0.0530), (side, 0, 0), 0.0042, 0.0013) for side in (1, -1) for y in (0.2225, 0.4660)]
    tools += pockets(rect(0.20, 0.50, 0.0645, 0.0651), 0.0264)
    parts.append(shape(fore, 0.0016, tools, 0.0006, 3, grid=0.030))
    parts += studs(0.0256, [(0.2225, 0.0530), (0.4660, 0.0530)], 0.0032, "hex", high=0.0012)
    for side in (1, -1):
        parts.append(comb("rubber", 18, 0.0092, 0.0052, 0.0050, 0.0011, (side * 0.0219, 0.254, 0.0335), (side * 0.0130, 0, -0.0098)))
    # Screws, axles and the safety.
    parts += studs(0.0192, [(-0.058, 0.026), (0.199, 0.042)], 0.0042, "hex", high=0.0014)
    parts += studs(0.0198, [(0.048, 0.0215), (0.012, 0.014)], 0.0026, "roll", high=0.0007)
    for side in (1, -1):
        arm = slab("steel", [(-0.0345, 0.0205, 0.003), (-0.0240, 0.0200, 0.003), (-0.0120, 0.0228, 0.002), (-0.0120, 0.0268, 0.002), (-0.0330, 0.0280, 0.003)], *between(side, 0.0195, 0.0240))
        parts.append(shape(arm, 0.0011, [pocket(rect(y, y + 0.0010, 0.01, 0.04), side, 0.0234) for y in (-0.0185, -0.0162)], 0.0002))
        parts.append(stud((side * 0.0205, -0.0295, 0.0240), (side, 0, 0), 0.0040, "slot", high=0.0044, spin=0.8))
    parts.append(letters("S", 0.0038, (-0.0205, -0.0090, 0.0355), (-1, 0, 0)))
    parts.append(letters("F", 0.0038, (-0.0205, -0.0240, 0.0355), (-1, 0, 0), mat="bead"))
    parts.append(letters("NO 0093 L", 0.0036, (-0.0205, -0.0450, 0.0450), (-1, 0, 0)))
    return parts


def barrel():
    profile = turned("Barrel", "steel", [
        (0.200, 0.0160), (0.262, 0.0160), (0.300, 0.0132), (0.640, 0.0108), (0.690, 0.0104)], AT, sides=48)
    flutes = []
    for i in range(6):
        a = i / 6 * math.tau + math.radians(30)
        flute = turned("t", "steel", [(0.330, 0.0010), (0.340, 0.0034), (0.610, 0.0034), (0.620, 0.0010)], sides=12)
        flute.data.transform(Matrix.Translation((0.0138 * math.cos(a), 0, BORE_Z + 0.0138 * math.sin(a))))
        flutes.append(flute)
    parts = [shape(profile, 0.0004, flutes, 0.0006, 1)]
    # Jam nut, then the brake: hollow, with the crowned muzzle inside.
    parts.append(ring("steel", [(0.6845, 0.0100), (0.6845, 0.0120), (0.6905, 0.0120), (0.6905, 0.0100)], AT, sides=12, bevel=0.0004))
    tools = []
    for i in range(3):
        y = 0.7120 + i * 0.0200
        tools.append(slab("steel", [(y, 0.0735, 0.002), (y + 0.0110, 0.0735, 0.002), (y + 0.0070, 0.0905, 0.002), (y - 0.0040, 0.0905, 0.002)], 0.03))
    tools += [box(*between(side, 0.0136, 0.03), 0.69, 0.79, 0.05, 0.11) for side in (1, -1)]
    tools += [sink((x, y, BORE_Z + 0.012), UP, 0.0016, 0.006, 12) for y in (0.7270, 0.7470, 0.7660) for x in (-0.0050, 0.0050)]
    parts.append(ring("steel", [
        (0.6920, 0.0090), (0.6920, 0.0118), (0.6950, 0.0130), (0.7020, 0.0130), (0.7050, 0.0158), (0.7760, 0.0158), (0.7800, 0.0142),
        (0.7800, 0.0078), (0.7780, 0.0058), (0.7735, 0.0058), (0.7725, 0.0108), (0.7070, 0.0108), (0.7060, 0.0090)], AT, sides=40, tools=tools, bevel=0.0007, small=0.0005))
    parts += studs(0.0120, [(0.6985, BORE_Z)], 0.0018, "hex", high=0.0014)
    parts.append(ring("steel", [(0.6950, 0.0094), (0.7090, 0.0094), (0.7105, 0.0080), (0.7105, 0.0060), (0.7090, 0.0040), (0.6950, 0.0040)], AT, sides=28, bevel=0.0003))
    parts.append(shape(turned("Bore", "rubber", [(0.6950, 0.0043), (0.6980, 0.0043)], AT, sides=12), 0))
    return parts


def bipod():
    """Folded forwards under the barrel, ahead of the hand."""
    block = slab("steel", [(0.440, 0.0280, 0.003), (0.476, 0.0280, 0.003), (0.482, 0.0470, 0.003), (0.446, 0.0400, 0.003)], 0.0140)
    parts = [shape(block, 0.0014), lathe("steel", [(-0.0225, 0.0045), (0.0225, 0.0045)], (0.4700, 0.0360), "X", 20)]
    parts += studs(0.0222, [(0.4700, 0.0360)], 0.0038, "slot", high=0.0010)
    for side in (1, -1):
        x = side * 0.0185
        rows = [(0.464, 0.0056), (0.476, 0.0064), (0.560, 0.0064), (0.562, 0.0074), (0.572, 0.0074), (0.574, 0.0046), (0.600, 0.0046), (0.601, 0.0041),
                (0.603, 0.0041), (0.604, 0.0046), (0.616, 0.0046), (0.617, 0.0041), (0.619, 0.0041), (0.620, 0.0046), (0.640, 0.0046)]
        parts.append(shape(turned("Leg", "steel", rows, (x, 0.0370), sides=20), 0, [
            slab("steel", slot(0.485, 0.553, 0.0370, 0.0018), *between(side, 0.0225, 0.04))], 0.0003))
        parts.append(lathe("rubber", [(0.638, 0.0060), (0.642, 0.0076), (0.647, 0.0076), (0.648, 0.0068), (0.650, 0.0068), (0.651, 0.0076), (0.655, 0.0076),
                                      (0.656, 0.0068), (0.658, 0.0068), (0.659, 0.0076), (0.661, 0.0074), (0.664, 0.0052)], (x, 0.0370), sides=18, bevel=0))
        parts.append(knurled("polymer", 0.0060, 0.0095, 0.0032, (x, 0.567, 0.0370), (side, 0, 0), 16, straight=True))
        parts.append(spring("steel", (side * 0.0105, 0.4700, 0.0300), (side * 0.0140, 0.5300, 0.0330), 0.0018, 0.0005, 11))
    return parts


def stock():
    """Skeleton stock. Its top stays low, because the bolt comes back over it."""
    frame = slab("olive", [
        (-0.072, 0.066, 0.004), (-0.172, 0.0640, 0.010), (-0.190, 0.0560, 0.010), (-0.270, 0.0560, 0.004), (-0.274, -0.040, 0.006), (-0.246, -0.046, 0.010),
        (-0.206, -0.020, 0.016), (-0.160, 0.016, 0.040), (-0.094, 0.018, 0.018), (-0.072, 0.012, 0.004)], 0.0165)
    front = [(-0.112, 0.0300, 0.006), (-0.112, 0.0530, 0.006), (-0.176, 0.0510, 0.006), (-0.176, 0.0300, 0.012)]
    front_step = [(-0.1080, 0.0265, 0.008), (-0.1080, 0.0565, 0.008), (-0.1800, 0.0545, 0.008), (-0.1800, 0.0265, 0.014)]
    back = [(-0.200, 0.0400, 0.006), (-0.252, 0.0400, 0.006), (-0.254, -0.026, 0.006), (-0.246, -0.027, 0.006), (-0.200, 0.004, 0.012)]
    back_step = [(-0.1960, 0.0435, 0.008), (-0.2560, 0.0435, 0.008), (-0.2580, -0.0305, 0.008), (-0.2455, -0.0315, 0.008), (-0.1960, 0.0020, 0.014)]
    cup, hole = zip(*[sling_cup((side * 0.0160, -0.1885, 0.0230), (side, 0, 0)) for side in (1, -1)])
    tools = [slab("steel", front, 0.03), slab("steel", back, 0.03), *pockets(front_step, 0.0146), *pockets(back_step, 0.0146), *hole,
             # Steps across the top of the wrist, and a shallow line along it.
             *[box(-0.0110, 0.0110, y, y + 0.0013, 0.0642 + 0.02 * (y + 0.1), 0.08) for y in (-0.1000 - i * 0.0055 for i in range(11))],
             *pockets(rect(-0.104, -0.080, 0.0300, 0.0520, 0.004), 0.0156)]
    parts = [shape(frame, 0.0042, tools, 0.0008, 3, grid=0.026), *cup]
    parts += studs(0.0154, [(-0.0850, 0.0350), (-0.0990, 0.0470)], 0.0028, "hex", high=0.0010)
    parts += studs(0.0158, [(-0.2640, 0.0480), (-0.2665, -0.0340)], 0.0026, "star", high=0.0010)
    # Cheek rest on two posts, behind the reach of the bolt.
    for y in (-0.206, -0.250):
        post = lathe("steel", [(0.045, 0.0042), (0.0615, 0.0042), (0.0620, 0.0037), (0.0630, 0.0037), (0.0635, 0.0042), (0.078, 0.0042)], sides=16, bevel=0)
        parts.append(stand_up(post, 0.0, y))
        parts.append(stand_up(ring("steel", [(0.0550, 0.0044), (0.0550, 0.0070), (0.0585, 0.0070), (0.0585, 0.0044)], sides=20, bevel=0.0004), 0.0, y))
    cheek = bar("polymer", mirror([(0.0190, 0.0660, 0.004), (0.0195, 0.0830, 0.008), (0.0100, 0.0935, 0.008)]), -0.268, -0.186)
    parts.append(shape(cheek, 0.0036, [
        *[box(-0.0105, 0.0105, y, y + 0.0015, 0.0928, 0.11) for y in (-0.2560 + i * 0.0060 for i in range(10))],
        *pockets(rect(-0.2580, -0.1960, 0.0715, 0.0790, 0.003), 0.0184)], 0.0006, 3, grid=0.026))
    parts += studs(0.0182, [(-0.2500, 0.0752), (-0.2040, 0.0752)], 0.0022, "star", high=0.0008)
    parts.append(letters(">PA6-GF30<", 0.0032, (-0.0184, -0.2270, 0.0752), (-1, 0, 0), mat="polymer", thick=0.0003, wear=0.3))
    for side in (1, -1):
        parts.append(knurled("steel", 0.0160, 0.0215, 0.0085, (0, -0.228, 0.0490), (side, 0, 0), 28, straight=True))
        parts.append(stud((side * 0.0214, -0.228, 0.0490), (side, 0, 0), 0.0050, "slot", high=0.0006))
    # Two spacers and a ribbed pad.
    for y in (-0.2795, -0.2855):
        parts.append(shape(slab("polymer", rect(y, y + 0.0050, -0.038, 0.0620, 0.003), 0.0165), 0.0010, segments=1))
    parts.append(butt_pad([(-0.2850, 0.0730, 0.002), (-0.2985, 0.0730, 0.009), (-0.3005, 0.0400, 0.03), (-0.3005, 0.0000, 0.03), (-0.3040, -0.0460, 0.010), (-0.2850, -0.0460, 0.002)],
                          0.0185, lambda z: -0.2975 - 0.0035 * step(0.03, -0.05, z), -0.0350, 15))
    return parts


def scope():
    """Long tube with turrets. SCOPE_Z is the middle; the eye goes to its back end."""
    parts = [ring("receiver", [
        (-0.0780, 0.0183), (-0.0885, 0.0190), (-0.0900, 0.0200), (-0.0900, 0.0210), (-0.0880, 0.0222), (-0.0800, 0.0222), (-0.0794, 0.0216), (-0.0780, 0.0216), (-0.0774, 0.0222),
        (-0.0520, 0.0222), (-0.0490, 0.0212), (-0.0300, 0.0205), (-0.0060, 0.0150), (0.0600, 0.0150),
        (0.0640, 0.0178), (0.1040, 0.0178), (0.1080, 0.0150), (0.1750, 0.0150), (0.2150, 0.0270), (0.2200, 0.0282), (0.2480, 0.0282), (0.2486, 0.0275), (0.2500, 0.0275), (0.2506, 0.0282),
        (0.2780, 0.0282), (0.2800, 0.0272), (0.2800, 0.0258), (0.2740, 0.0250), (0.2736, 0.0254), (0.2700, 0.0250), (0.2696, 0.0254), (0.2660, 0.0249), (0.2560, 0.0245)], EYE, sides=48, bevel=0)]
    # Zoom ring with ridges and a lever, and its scale.
    parts.append(knurled("rubber", -0.0450, -0.0330, 0.0222, (0, 0, SCOPE_Z), sides=72, deep=0.0009, straight=True, bore=1))
    lever = shape(slab("steel", rect(-0.0420, -0.0350, 0.0190, 0.0330, 0.002), 0.0022), 0.0010)
    lever.data.transform(Matrix.Translation((0, 0, SCOPE_Z)) @ Matrix.Rotation(math.radians(-52), 4, "Y"))
    parts.append(lever)

    def around(signs, size, y, r, start, each):
        for i, sign in enumerate(signs):
            a = math.radians(start + i * each)
            way = Vector((math.cos(a), 0, math.sin(a)))
            parts.append(letters(sign, size, Vector((0, y, SCOPE_Z)) + way * r, way, up=(0, 1, 0)))
    around(("3", "5", "8", "12", "18", "25"), 0.0032, -0.0500, 0.0216, 180, -22)
    # Turrets: height on top, wind on the right, focus on the left. Clicks are numbered.
    for way, long in ((UP, 0.0385), (Vector((1, 0, 0)), 0.0364), (Vector((-1, 0, 0)), 0.0324)):
        at = (0, 0.0840, SCOPE_Z)
        parts.append(put(lathe("receiver", [(0.0150, 0.0118), (0.0190, 0.0118), (0.0196, 0.0105), (0.0230, 0.0105), (0.0235, 0.0126), (0.0282, 0.0126), (0.0286, 0.0120)], sides=32), at, way))
        parts.append(put(knurled("receiver", 0.0284, long, 0.0129, sides=40, straight=True, deep=0.0008), at, way))
        parts.append(stud(Vector(at) + way * (long - 0.0002), way, 0.0060, "slot", high=0.0006))
        across = way.orthogonal().normalized()
        for i in range(10):
            a = i / 10 * math.tau
            out = across * math.cos(a) + way.cross(across) * math.sin(a)
            parts.append(letters(str(i), 0.0028, Vector(at) + way * 0.0258 + out * 0.0126, out, up=way))
    # Rings that hold it on the rail.
    for y in (0.014, 0.134):
        hole = lambda: turned("t", "steel", [(y - 0.01, 0.0149), (y + 0.04, 0.0149)], EYE, sides=32)
        base = bar("receiver", mirror([(0.0150, 0.1035, 0.002), (0.0150, 0.1110, 0.002), (0.0110, 0.1180, 0.004), (0.0170, 0.1360, 0.004), (0.0205, SCOPE_Z - 0.0010, 0.002)]), y, y + 0.022)
        parts.append(shape(base, 0.0012, [hole(), slab("steel", [(y + 0.006, 0.1165, 0.002), (y + 0.016, 0.1165, 0.002), (y + 0.0145, 0.1310, 0.002), (y + 0.0075, 0.1310, 0.002)], 0.03)], 0.0006))
        cap = bar("receiver", mirror([(0.0205, SCOPE_Z + 0.0004, 0.002), (0.0205, SCOPE_Z + 0.0060, 0.002), (0.0120, SCOPE_Z + 0.0185, 0.006)]), y, y + 0.022)
        parts.append(shape(cap, 0.0012, [hole()], 0.0006))
        for side in (1, -1):  # Screws from above, into the lower half.
            slant = Vector((side * 0.0125, 0, 0.0085)).normalized()
            parts += [stud((side * 0.0172, y + dy, SCOPE_Z + 0.0113), slant, 0.0024, "star", high=0.0012, spin=dy * 200) for dy in (0.0055, 0.0165)]
            parts.append(stud((side * 0.0146, y + 0.011, 0.1070), (side, 0, 0), 0.0038, "hex", high=0.0024))
    parts.append(shape(turned("Eyepiece", "glass", [(-0.0850, 0.0010), (-0.0846, 0.0060), (-0.0836, 0.0110), (-0.0822, 0.0155), (-0.0808, 0.0186), (-0.0795, 0.0186)], EYE, sides=40), 0))
    parts.append(shape(turned("Front", "glass", [(0.2585, 0.0249), (0.2605, 0.0249), (0.2625, 0.0200), (0.2640, 0.0130), (0.2647, 0.0060), (0.2649, 0.0010)], EYE, sides=40), 0))
    return parts


def body():
    parts = grip() + action() + chassis() + barrel() + bipod() + stock() + scope()
    parts += rail("receiver", -0.059, 25, 0.1080, 0.0950, 0.190)
    # Open above the port, so cases get out.
    return join("Body", parts)


def bolt():
    """Closed and turned down. The game turns it around BORE_Z and pulls it back."""
    main = turned("Bolt", "bright", [(-0.060, 0.0100), (0.124, 0.0100), (0.125, 0.0084), (0.131, 0.0084)], AT, sides=36)
    flutes = []
    for i in range(6):
        a = i / 6 * math.tau
        flute = turned("t", "bright", [(0.014, 0.0008), (0.020, 0.0022), (0.112, 0.0022), (0.118, 0.0008)], sides=10)
        flute.data.transform(Matrix.Translation((0.0106 * math.cos(a), 0, BORE_Z + 0.0106 * math.sin(a))))
        flutes.append(flute)
    parts = [shape(main, 0.0004, flutes, 0.0004, 1)]
    # Head with three lugs, a claw and a sunk face.
    parts.append(ring("bright", [(0.1300, 0.0040), (0.1300, 0.0100), (0.1385, 0.0100), (0.1390, 0.0095), (0.1390, 0.0062), (0.1375, 0.0060), (0.1375, 0.0040)], AT, sides=24, bevel=0.0002, tools=[
        put(box(-0.0036, 0.0036, 0.12, 0.15, 0.0082, 0.02), (0, 0, BORE_Z), AHEAD, (i + 0.25) * math.tau / 3) for i in range(3)]))
    parts.append(shape(turned("Face", "steel", [(0.1300, 0.0050), (0.1377, 0.0050)], AT, sides=12), 0))
    parts.append(shape(slab("steel", rect(0.1180, 0.1392, BORE_Z + 0.0005, BORE_Z + 0.0045, 0.0008), 0.0080, 0.0106), 0.0005, segments=1))
    # Shroud, with a mark that shows the gun is cocked.
    parts.append(ring("steel", [(-0.0880, 0.0040), (-0.0880, 0.0070), (-0.0860, 0.0098), (-0.0790, 0.0100), (-0.0784, 0.0094), (-0.0770, 0.0094), (-0.0764, 0.0100),
                                (-0.0620, 0.0104), (-0.0600, 0.0104), (-0.0600, 0.0040)], AT, sides=32, bevel=0.0005))
    parts.append(shape(turned("Cocked", "bead", [(-0.0905, 0.0028), (-0.0900, 0.0034), (-0.0850, 0.0036)], AT, sides=16), 0))
    # Handle: a root on the bolt, an arm that sweeps down and back, and a knob.
    root, tip = Vector((0.0085, 0.0060, BORE_Z - 0.0030)), Vector(KNOB)
    way = (tip - root).normalized()
    long = (tip - root).length
    parts.append(put(lathe("bright", [(0.0, 0.0074), (0.004, 0.0072), (0.012, 0.0058), (long - 0.014, 0.0046), (long - 0.0120, 0.0056), (long - 0.0100, 0.0056)], sides=20), root, way))
    rows = [(-0.0130 + 0.0265 * i / 10, 0.0052 + 0.0050 * math.sin(math.pi * min(1.0, (i / 10) * 1.05)) ** 0.7) for i in range(11)]
    parts.append(put(lathe("steel", rows, sides=24, bevel=0), tip, way))
    parts.append(put(knurled("steel", -0.0062, 0.0062, 0.0108, sides=32, rows=7, deep=0.0005), tip, way))
    return join("Bolt", parts)


def cartridge(y, z, bullet=True):
    """A bottlenecked round, much longer than the rifle's."""
    rows = [(0.0004, 0.0016), (0.0004, 0.0020), (0.0, 0.0023), (0.0, 0.0056), (0.0006, 0.0060), (0.0016, 0.0060), (0.0022, 0.0052), (0.0030, 0.0052), (0.0036, 0.0060), (0.0360, 0.0057), (0.0410, 0.0040)]
    rows += [(0.0470, 0.0040)] if bullet else [(0.0470, 0.0040), (0.0470, 0.0036), (0.0400, 0.0034)]
    parts = [shape(turned("Brass", "brass", [(y + p, r) for p, r in rows], (0, z), sides=20), 0, sharp=35)]
    if bullet:
        tip = [(0.0460, 0.0037), (0.0520, 0.0037), (0.0560, 0.0028), (0.0590, 0.0010)]
        parts.append(shape(turned("Tip", "copper", [(y + p * 0.92, r) for p, r in tip], (0, z), sides=16), 0, sharp=35))
    return parts


def magazine():
    """Straight steel box for five. Slides out along Z."""
    low = -0.1080
    case = slab("steel", [(0.1035, 0.0240, 0.002), (0.1590, 0.0240, 0.002), (0.1590, low, 0.003), (0.1035, low, 0.003)], 0.0122)
    tools = [slab("steel", rect(0.1060, 0.1565, 0.0130, 0.05), 0.0100)]
    for side in (1, -1):
        tools += [pocket(rect(y, y + 0.0065, low + 0.014, -0.0400, 0.003), side, 0.0112) for y in (0.1120, 0.1440)]
        tools += [sink((side * 0.0122, 0.1312, -0.0480 - i * 0.0112), (side, 0, 0), 0.0022, 0.0030, 14) for i in range(5)]
        tools.append(pocket(rect(0.0, 0.20, -0.0352, -0.0344), side, 0.0117))
    parts = [shape(case, 0.0016, tools, 0.0005, grid=0.026)]
    for i in range(5):
        parts.append(stud((-0.0095, 0.1312, -0.0480 - i * 0.0112), (-1, 0, 0), 0.0021, "pin", "brass", 0.0003))
        parts.append(letters(str(i + 1), 0.0034, (-0.0122, 0.1380, -0.0480 - i * 0.0112), (-1, 0, 0)))
    # Lips over the top round, and the follower below it.
    for side in (1, -1):
        parts.append(shape(bar("steel", [(side * 0.0122, 0.0180), (side * 0.0122, 0.0245, 0.001), (side * 0.0058, 0.0262, 0.001), (side * 0.0054, 0.0250), (side * 0.0104, 0.0232), (side * 0.0104, 0.0180)], 0.1060, 0.1400), 0.0004, segments=1))
    parts.append(shape(slab("polymer", rect(0.1070, 0.1555, 0.0120, 0.0150, 0.001), 0.0095), 0.0004, segments=1))
    parts.append(shape(slab("polymer", [
        (0.1000, low + 0.006, 0.003), (0.1640, low + 0.006, 0.003), (0.1660, low - 0.008, 0.004), (0.1000, low - 0.006, 0.004)], 0.0148), 0.0020,
        pockets(slot(0.1060, 0.1590, low - 0.0004, 0.0016), 0.0141), 0.0005, 3))
    parts += cartridge(0.1042, 0.0200)
    return join("Magazine", parts)


def empty_case():
    """What flies out. Its middle is the origin."""
    return join("Case", cartridge(-0.0235, 0.0, False))


if __name__ == "__main__":
    reset()
    save_long("sniper", [body(), bolt(), magazine(), trigger(), empty_case()], ("Magazine", "Case"), [
        ((0, -0.05, -0.05), (0.03, 0.04, 0.06), 0.55),        # grip
        ((0, 0.34, 0.045), (0.04, 0.10, 0.03), 0.5),          # fore-end
        ((0.030, 0.0, 0.066), (0.035, 0.014, 0.030), 0.85),   # bolt handle
        ((0, 0.04, BORE_Z), (0.011, 0.10, 0.011), 0.7),       # bolt
        ((0, 0.13, -0.05), (0.03, 0.05, 0.07), 0.45),         # magazine
        ((0, 0.13, -0.025), (0.03, 0.04, 0.012), 0.6),        # its mouth
        ((0, -0.022, 0.024), (0.03, 0.016, 0.010), 0.6),      # safety
        ((0, -0.225, 0.092), (0.02, 0.045, 0.010), 0.5),      # cheek
        ((0, 0.084, SCOPE_Z + 0.030), (0.045, 0.014, 0.030), 0.4),  # turrets
        ((0, 0.040, -0.010), (0.006, 0.010, 0.020), 0.7),     # trigger
        ((0, 0.77, BORE_Z), (0.02, 0.025, 0.02), 0.5)])       # muzzle
