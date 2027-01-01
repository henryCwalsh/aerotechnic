"""Original compact machine pistol, held one in each hand. Moving parts are separate.

The origin is at the top of the grip, forward is +Y. The grip and the trigger are
the shared ones, so the rifle's right hand fits, and its mirror image fits on the
left. The gun itself is the same on both sides: the port goes over the top and
the bolt and the handle sit in the middle. Nothing has to be mirrored.

In Blender metres (Godot is x, z, -y):
    muzzle              (0, 0.2120, 0.0480), shots go along +Y
    sight line          (0, y, 0.0940), rear hole at y -0.0665, front post at y 0.1420
    port                (0, 0.0220, 0.0760), empty cases go up and to either side
    Bolt                origin on the bore at its front face, goes back by 0.044
    Handle              origin at the foot of its knob, goes back by 0.044
    Trigger             origin is the model's, goes back by 0.004 like the others
    Magazine            origin in the part below the grip, where a hand takes it;
                        comes out along MAGAZINE_WAY, down and a little back
    Case                origin in its middle, mouth towards +Y; hide it at rest
Vertex colour: red = worn edge, green = how open the surface is to light.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

BORE_Z = 0.0480
SIGHT_Z = 0.0940
MUZZLE = 0.2120
BACK, FRONT = -0.0900, 0.1500
# Where the bolt's front is when it is closed. The barrel starts here.
BREECH = 0.0460
HANDLE = 0.1130
# The magazine leans like the grip.
LEAN = 40.0 / 104.0
MAGAZINE_WAY = Vector((0.0, -LEAN, -1.0)).normalized()
MAGAZINE_HOLD = -0.1500


def lean(z):
    """Middle of the magazine at this height."""
    return -0.0138 + (z - 0.004) * LEAN


def slanted(z0, z1, half, r=0.0, shift=0.0):
    """Side profile of something as deep as 2 * half that leans like the grip."""
    return [(lean(z) + shift + y, z, r) for y, z in ((-half, z0), (half, z0), (half, z1), (-half, z1))]


def both(low, high):
    """The same x range on the right and on the left."""
    return (low, high), (-high, -low)


def slices(obj, heights=()):
    """Cuts long walls into short pieces, so the baked shading has points to sit on."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    planes = [((0, i * 0.0180 + 0.0031, 0), (0, 1, 0)) for i in range(-5, 9)] + [((0, 0, z), (0, 0, 1)) for z in heights]
    for at, way in planes:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=way)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def bead(mat, line, r, x, height=0.0009):
    """A rib pressed out of the sheet: round ends and soft slopes. line runs along
    its middle, x is the wall, on the side the rib points to."""
    side = math.copysign(1.0, x)
    (ya, za), (yb, zb) = line(0.0), line(1.0)
    way = math.atan2(zb - za, yb - ya)
    rows = [(1.08, -0.25), (1.0, 0.0), (0.86, 0.42), (0.66, 0.80), (0.42, 1.0)]
    verts, count = [], 16
    for share, up in rows:
        for k in range(count):
            half = k // (count // 2)  # The far end first, then the near one.
            a = way + (k - half) / (count // 2 - 1) * math.pi - math.pi / 2
            y, z = (yb, zb) if half == 0 else (ya, za)
            verts.append((x + side * height * up, y + r * share * math.cos(a), z + r * share * math.sin(a)))
    faces = grid_faces(len(rows), count, closed=True) + [tuple((len(rows) - 1) * count + k for k in range(count))]
    if side < 0:
        faces = [f[::-1] for f in faces]
    obj = finish(mesh_object("Bead", verts, faces, mat), 0)
    layer = obj.data.color_attributes["Wear"]
    for loop in obj.data.loops:
        if loop.vertex_index // count in (2, 3):
            layer.data[loop.index].color = (0.7, 1.0, 0.0, 1.0)
    return obj


def receiver():
    """Pressed from sheet: a hollow box with ribs, and a lid on top."""
    parts = []
    shell = section("Shell", "stamped", [
        (-0.0205, 0.0180, 0.003), (0.0205, 0.0180, 0.003), (0.0205, 0.0750, 0.0065), (-0.0205, 0.0750, 0.0065)], BACK, FRONT)
    port = lambda: prism("t", "stamped", rect(0.0000, 0.0440, 0.0600, 0.1000, 0.0045), -0.04, 0.04)
    shell = cut(shell,
                section("t", "stamped", [
                    (-0.0188, 0.0200), (0.0188, 0.0200), (0.0188, 0.0733, 0.005), (-0.0188, 0.0733, 0.005)], BACK + 0.002, FRONT - 0.004),
                port(),
                prism("t", "stamped", slanted(0.010, 0.026, 0.0160), -0.0112, 0.0112),
                section("t", "stamped", rect(-0.0050, 0.0050, 0.070, 0.080), 0.0580, 0.1260))
    parts.append(finish(slices(shell, (0.0255, 0.0352, 0.0460, 0.0578, 0.0690)), 0.0008, 2))
    lid = section("Lid", "stamped", [
        (-0.0150, 0.0740), (0.0150, 0.0740), (0.0150, 0.0766, 0.001), (0.0125, 0.0785, 0.001), (-0.0125, 0.0785, 0.001), (-0.0150, 0.0766, 0.001)],
        BACK + 0.004, FRONT - 0.003)
    lid = cut(lid, port(), section("t", "stamped", rect(-0.0036, 0.0036, 0.070, 0.090), 0.0600, 0.1240))
    parts.append(finish(slices(lid), 0.0006, 2))
    parts.append(finish(section("Rib", "stamped", rect(-0.0050, 0.0050, 0.0775, 0.0795, 0.0009), -0.0500, -0.0060), 0.0006, 2))
    for side in (1, -1):
        for y0, y1, z in ((-0.0780, 0.0880, 0.0300), (-0.0780, 0.0880, 0.0405), (-0.0780, -0.0100, 0.0510), (0.0540, 0.1380, 0.0540),
                          (-0.0780, -0.0100, 0.0615), (0.0540, 0.1380, 0.0645)):
            parts.append(bead("stamped", lambda t: (y0 + 0.0026 + t * (y1 - y0 - 0.0052), z), 0.0026, side * 0.0205))

        # Welds along the lower edge.
        for i in range(5):
            weld = turned("Weld", "stamped", [(0.0195, 0.0016), (0.0208, 0.0016)], (-0.0660 + i * 0.0360, 0.0236), "X", 12)
            if side < 0:
                weld.data.transform(Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((0, 0.0120, 0)))
            parts.append(finish(weld, 0.0003, 1))

    # The end you look at: a thick cap with a latch in a sunk panel.
    cap = section("Cap", "steel", [
        (-0.0216, 0.0168, 0.0035), (0.0216, 0.0168, 0.0035), (0.0216, 0.0762, 0.0070), (-0.0216, 0.0762, 0.0070)], BACK - 0.0095, BACK + 0.0010)
    cap = cut(cap, section("t", "steel", rect(-0.0155, 0.0155, 0.0230, 0.0700, 0.0040), BACK - 0.02, BACK - 0.0075))
    parts.append(finish(cap, 0.0011))
    return parts


def cap_details():
    parts = [finish(turned("Latch", "bright", [
        (BACK - 0.0105, 0.0052), (BACK - 0.0100, 0.0058), (BACK - 0.0065, 0.0058)], (0, 0.0560), sides=36), 0.0004, 2)]
    ring = turned("Ring", "steel", [(BACK - 0.0092, 0.0084), (BACK - 0.0065, 0.0084)], (0, 0.0560), sides=36)
    parts.append(finish(cut(ring, turned("t", "steel", [(BACK - 0.02, 0.0064), (BACK, 0.0064)], (0, 0.0560), sides=36)), 0.0004, 2))
    for z in (0.0285, 0.0335, 0.0385, 0.0435):
        parts.append(finish(section("Rib", "steel", rect(-0.0115, 0.0115, z - 0.0012, z + 0.0012, 0.0011), BACK - 0.0090, BACK - 0.0065), 0.0005, 2))
    return parts


def grip():
    """The shared grip, with the way for the magazine cut through it."""
    way = lambda mat, z0, z1: prism("t", mat, slanted(z0, z1, 0.0158), -0.0110, 0.0110)
    parts = []
    for part in grip_parts():
        if part.name.startswith("GripBase"):
            bpy.data.objects.remove(part)
            continue
        if part.name.startswith("Grip"):
            tools = [way("grip", -0.14, 0.03)]
            for i in range(11):
                z = -0.0290 - i * 0.0058
                half = 0.0132 + 0.0022 * math.sin(math.pi * (0.004 - z) / 0.104)
                y = lean(z) - 0.0010
                for side in both(half, 0.03):
                    tools.append(prism("t", "grip", [(y - 0.0130, z + 0.0040, 0.0008), (y + 0.0130, z - 0.0010, 0.0008),
                                                     (y + 0.0130, z + 0.0012, 0.0008), (y - 0.0130, z + 0.0062, 0.0008)], *side))
            part = cut(part, *tools)
            part.data.color_attributes.remove(part.data.color_attributes["Wear"])
            part = finish(part, 0.0006, 1, 50)
        parts.append(part)
    collar = prism("Collar", "polymer", [
        (-0.0835, -0.0935, 0.003), (-0.0175, -0.1070, 0.003), (-0.0190, -0.1140, 0.002), (-0.0850, -0.1005, 0.002)], -0.0160, 0.0160)
    parts.append(finish(cut(collar, way("polymer", -0.14, -0.07)), 0.0011))
    # The magazine catch at the heel.
    parts.append(finish(prism("Catch", "steel", [
        (-0.0880, -0.0930, 0.001), (-0.0820, -0.0942, 0.001), (-0.0835, -0.1030, 0.001), (-0.0895, -0.1018, 0.001)], -0.0070, 0.0070), 0.0006, 2))
    return parts


def frame():
    """Trigger housing between the grip and the receiver."""
    lower = prism("Frame", "frame", [
        (-0.0780, 0.0205, 0.002), (-0.0780, 0.0120, 0.004), (-0.0660, 0.0000, 0.008), (0.0940, 0.0000, 0.003), (0.0940, 0.0205, 0.001)], -0.0178, 0.0178)
    lower = cut(lower, prism("t", "frame", rect(0.0270, 0.0560, -0.01, 0.03, 0.002), -0.0060, 0.0060),
                prism("t", "frame", slanted(-0.010, 0.030, 0.0158), -0.0110, 0.0110),
                *[prism("t", "frame", slot(-0.0340, 0.0020, 0.0100, 0.0036), *side) for side in both(0.0166, 0.03)])
    parts = [finish(slices(lower), 0.0011, 2)]
    for side in (1, -1):
        x = side * 0.0178
        knob = prism("Safety", "steel", slot(-0.0325, -0.0165, 0.0100, 0.0030), *sorted((x - side * 0.002, x + side * 0.0022)))
        knob = cut(knob, *[prism("t", "steel", rect(y, y + 0.0014, 0.0, 0.02), *sorted((x + side * 0.0013, x + side * 0.01))) for y in (-0.0282, -0.0252, -0.0222)])
        parts.append(finish(knob, 0.0004, 1))
        parts.append(finish(turned("Dot", "copper", [(x - side * 0.002, 0.0013), (x - side * 0.0010, 0.0013)], (-0.0040, 0.0100), "X", 16), 0))
        for y, z in ((0.0190, 0.0100), (0.0790, 0.0100)):
            parts.append(screw(x, y, z, 0.0036, side))
        parts.append(finish(turned("Pin", "steel", [(x - side * 0.002, 0.0022), (x + side * 0.0006, 0.0022)], (0.0480, 0.0135), "X", 24), 0.0003, 2))
    return parts


def handguard():
    """Moulded shell under the front of the receiver."""
    y0, y1 = 0.0955, 0.1470
    guard = section("Handguard", "panel", [
        (-0.0180, -0.0020, 0.005), (0.0180, -0.0020, 0.005), (0.0250, 0.0110, 0.006), (0.0250, 0.0480, 0.003), (-0.0250, 0.0480, 0.003), (-0.0250, 0.0110, 0.006)], y0, y1)
    tools = [section("t", "panel", rect(-0.0202, 0.0202, 0.0177, 0.06), y0 - 0.01, y1 + 0.01),
             prism("t", "panel", [(y1 - 0.016, -0.01), (y1 + 0.01, -0.01), (y1 + 0.01, 0.016)], -0.04, 0.04)]
    for i in range(6):
        y = y0 + 0.0068 + i * 0.0068
        for side in both(0.0236, 0.03):
            tools.append(prism("t", "panel", rect(y - 0.0016, y + 0.0016, 0.0140, 0.0420, 0.0014), *side))
    return [finish(cut(guard, *tools), 0.0007, 2)]


def barrel():
    """The barrel, the block that holds it and the nut you unscrew."""
    parts = [finish(section("Trunnion", "steel", [
        (-0.0192, 0.0192, 0.003), (0.0192, 0.0192, 0.003), (0.0192, 0.0736, 0.006), (-0.0192, 0.0736, 0.006)], FRONT - 0.006, FRONT + 0.0030), 0.0009, 2)]
    tube = turned("Barrel", "steel", [
        (BREECH + 0.0005, 0.0092), (0.0700, 0.0092), (0.0720, 0.0082), (0.1960, 0.0082), (0.1965, 0.0094), (0.2095, 0.0094), (MUZZLE, 0.0080)], (0, BORE_Z), sides=40)
    tube = cut(tube, turned("t", "steel", [(MUZZLE - 0.030, 0.0046), (MUZZLE + 0.01, 0.0046)], (0, BORE_Z), sides=28),
               turned("t", "steel", [(BREECH - 0.01, 0.0050), (BREECH + 0.02, 0.0050)], (0, BORE_Z), sides=28))
    parts.append(finish(tube, 0.0005, 2))
    nut = turned("Nut", "receiver", [
        (FRONT + 0.0020, 0.0165), (FRONT + 0.0150, 0.0165), (FRONT + 0.0165, 0.0150), (FRONT + 0.0200, 0.0118), (FRONT + 0.0215, 0.0112)], (0, BORE_Z), sides=60)
    tools = []
    for i in range(12):
        a = (i + 0.5) / 12 * math.tau
        tools.append(turned("t", "receiver", [(FRONT + 0.0045, 0.0021), (FRONT + 0.03, 0.0021)],
                            (0.0174 * math.cos(a), BORE_Z + 0.0174 * math.sin(a)), sides=12))
    parts.append(finish(cut(nut, *tools), 0.0005, 1))
    return parts


def ears(y0, y1, half):
    """Two wings that guard a sight."""
    parts = []
    run = y1 - y0
    for side in both(half, half + 0.0026):
        parts.append(finish(prism("Ear", "steel", [
            (y0, 0.0790), (y0 + run * 0.18, 0.0990, 0.004), (y1 - run * 0.18, 0.0990, 0.004), (y1, 0.0790)], *side), 0.0007, 2))
    base = [(-half - 0.0040, 0.0770), (half + 0.0040, 0.0770), (half + 0.0040, 0.0798, 0.001), (half + 0.0020, 0.0815, 0.001),
            (-half - 0.0020, 0.0815, 0.001), (-half - 0.0040, 0.0798, 0.001)]
    parts.append(finish(section("Base", "steel", base, y0 - 0.0010, y1 + 0.0010), 0.0006, 2))
    return parts


def sights():
    parts = ears(0.1320, 0.1480, 0.0066) + ears(-0.0780, -0.0560, 0.0088)
    parts.append(finish(section("Post", "steel", [
        (-0.0022, 0.0800), (0.0022, 0.0800), (0.0010, SIGHT_Z), (-0.0010, SIGHT_Z)], 0.1395, 0.1445), 0.0003, 2))
    parts.append(finish(turned("Dot", "bead", [(0.1388, 0.0008), (0.1397, 0.0008)], (0, SIGHT_Z - 0.0015), sides=16), 0))
    leaf = section("Leaf", "steel", [
        (-0.0072, 0.0800), (0.0072, 0.0800), (0.0072, 0.0890, 0.002), (0.0050, 0.0985, 0.0045), (-0.0050, 0.0985, 0.0045), (-0.0072, 0.0890, 0.002)], -0.0678, -0.0652)
    parts.append(finish(cut(leaf, turned("t", "steel", [(-0.08, 0.0021), (-0.05, 0.0021)], (0, SIGHT_Z), sides=28)), 0.0004, 2))
    parts.append(finish(turned("Hinge", "steel", [(-0.0085, 0.0021), (0.0085, 0.0021)], (-0.0665, 0.0828), "X", 24), 0))
    return parts


def body():
    return join("Body", receiver() + cap_details() + frame() + grip() + handguard() + barrel() + sights())


def bolt():
    """A block that fills the port while it is closed."""
    block = section("Bolt", "bright", [
        (-0.0165, 0.0360, 0.003), (0.0165, 0.0360, 0.003), (0.0165, 0.0705, 0.005), (-0.0165, 0.0705, 0.005)], -0.0400, BREECH)
    tools = [turned("t", "bright", [(BREECH - 0.0030, 0.0062), (BREECH + 0.01, 0.0062)], (0, BORE_Z), sides=28),
             section("t", "bright", rect(-0.0027, 0.0027, 0.0690, 0.08), 0.0220, BREECH + 0.01)]
    tools += [prism("t", "bright", [(y, 0.0715), (y + 0.0032, 0.0715), (y + 0.0016, 0.0693)], -0.0100, 0.0100) for y in (0.0025, 0.0067, 0.0109)]
    parts = [finish(slices(cut(block, *tools)), 0.0004, 2)]
    parts.append(finish(section("Extractor", "bright", rect(-0.0021, 0.0021, 0.0660, 0.0708, 0.0006), 0.0228, BREECH - 0.0006), 0.0004, 2))
    return join("Bolt", parts)


def handle():
    """Runs in a slot in the lid. You aim over the groove in its knob."""
    parts = [finish(section("Plate", "steel", rect(-0.0060, 0.0060, 0.0712, 0.0730), HANDLE - 0.0130, HANDLE + 0.0110), 0.0003, 1),
             finish(prism("Stem", "steel", rect(HANDLE - 0.0070, HANDLE + 0.0070, 0.0720, 0.0830, 0.002), -0.0031, 0.0031), 0.0004, 2)]
    knob = turned("Knob", "steel", [(0.0800, 0.0072), (0.0812, 0.0084), (0.0905, 0.0092), (0.0925, 0.0080)], sides=40)
    knob = stand_up(knob, 0.0, HANDLE)
    tools = [section("t", "steel", [(-0.0022, 0.0893, 0.0014), (0.0022, 0.0893, 0.0014), (0.0030, 0.11), (-0.0030, 0.11)], HANDLE - 0.02, HANDLE + 0.02)]
    for i in range(14):
        a = (i + 0.5) / 14 * math.tau
        tools.append(stand_up(turned("t", "steel", [(0.0825, 0.0012), (0.0960, 0.0012)], sides=12), 0.0096 * math.cos(a), HANDLE + 0.0096 * math.sin(a)))
    parts.append(finish(cut(knob, *tools), 0.0004, 1))
    return join("Handle", parts)


def cartridge(y, x, z):
    rows = [(y, 0.0046), (y + 0.0004, 0.0049), (y + 0.0170, 0.0048)]
    tip = [(y + 0.0165, 0.0045), (y + 0.0210, 0.0040), (y + 0.0250, 0.0026), (y + 0.0270, 0.0006)]
    return [finish(turned("Round", "brass", rows, (x, z), sides=20), 0), finish(turned("Bullet", "copper", tip, (x, z), sides=20), 0)]


def magazine():
    """Straight steel box, with holes that show the rounds below the grip."""
    top, foot = 0.0270, -0.1880
    case = prism("Box", "steel", slanted(foot, top, 0.0150), -0.0104, 0.0104)
    tools = [prism("t", "steel", slanted(-0.004, 0.05, 0.0140), -0.0094, 0.0094)]
    holes = [-0.1290 - i * 0.0150 for i in range(4)]
    for z in holes:
        for side in both(0.0084, 0.03):
            tools.append(turned("t", "steel", [(side[0], 0.0034), (side[1], 0.0034)], (lean(z) - 0.0010, z), "X", 24))
    parts = [finish(cut(case, *tools), 0.0005, 2)]
    for z in holes:
        for side in (1, -1):
            parts.append(finish(turned("Round", "brass", [(side * 0.0060, 0.0038), (side * 0.0091, 0.0038)], (lean(z) - 0.0010, z), "X", 16), 0))
    for shift in (-0.0095, 0.0075):
        for side in (1, -1):
            parts.append(bead("steel", lambda t: (lean(-0.050 + t * (foot + 0.062)) + shift, -0.050 + t * (foot + 0.062)), 0.0016, side * 0.0104, 0.0005))
    base = lambda y: foot - (y - lean(foot)) * LEAN * 0.5
    y0, y1 = lean(foot) - 0.0175, lean(foot) + 0.0185
    parts.append(finish(prism("Foot", "polymer", [
        (y0, base(y0) + 0.003, 0.002), (y1, base(y1) + 0.003, 0.002), (y1 - 0.002, base(y1) - 0.009, 0.003), (y0 - 0.002, base(y0) - 0.009, 0.003)], -0.0130, 0.0130), 0.0014))
    parts += cartridge(lean(0.0270) - 0.0137, 0.0036, 0.0270) + cartridge(lean(0.0185) - 0.0137, -0.0038, 0.0185)
    return join("Magazine", parts)


def empty_case():
    """The one that flies out."""
    case = turned("Case", "brass", [
        (-0.0096, 0.0046), (-0.0093, 0.0050), (-0.0084, 0.0050), (-0.0080, 0.0042), (-0.0070, 0.0042), (-0.0064, 0.0049), (0.0096, 0.0048)], sides=28)
    case = cut(case, turned("t", "brass", [(-0.0060, 0.0044), (0.02, 0.0044)], sides=28),
               turned("t", "brass", [(-0.02, 0.0020), (-0.0092, 0.0020)], sides=16))
    return join("Case", [finish(case, 0.0002, 1)])


def move_origin(obj, at):
    """Puts the origin here without moving the part."""
    obj.data.transform(Matrix.Translation(-Vector(at)))
    obj.location = at


reset()
gun = [body(), bolt(), handle(), trigger(), magazine()]
case = empty_case()
# The case is on its own, so nothing around it shades it. Origins move last,
# because the shading looks at the parts where they are.
bake_openness(gun)
bake_openness([case])
move_origin(gun[1], (0, BREECH, BORE_Z))
move_origin(gun[2], (0, HANDLE, 0.0785))
move_origin(gun[4], (0, lean(MAGAZINE_HOLD), MAGAZINE_HOLD))
for part in gun + [case]:
    part.data.color_attributes.active_color = part.data.color_attributes["Wear"]
save("uzi", gun + [case])
write_scene("uzi", gun + [case])
