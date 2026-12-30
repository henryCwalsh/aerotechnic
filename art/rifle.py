"""Original compact rifle, slightly futuristic. Every moving part is separate.

The origin is at the top of the grip, forward is +Y.
Vertex colour: red = worn edge, green = how open the surface is to light.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
import bmesh
from mathutils.bvhtree import BVHTree


def fillet(points, steps=6):
    """Rounds corners. Each point is (y, z) or (y, z, radius)."""
    out = []
    n = len(points)
    for i, p in enumerate(points):
        radius = p[2] if len(p) > 2 else 0.0
        here = Vector(p[:2])
        if radius <= 0:
            out.append(tuple(here))
            continue
        a, b = Vector(points[i - 1][:2]) - here, Vector(points[(i + 1) % n][:2]) - here
        half = a.angle(b) / 2
        reach = min(radius / math.tan(half), a.length * 0.49, b.length * 0.49)
        r = reach * math.tan(half)
        a.normalize()
        b.normalize()
        centre = here + (a + b).normalized() * (r / math.sin(half))
        start, end = here + a * reach - centre, here + b * reach - centre
        angle = math.atan2(start.x * end.y - start.y * end.x, start.dot(end))
        for k in range(steps + 1):
            t = angle * k / steps
            c, s = math.cos(t), math.sin(t)
            out.append((centre.x + start.x * c - start.y * s, centre.y + start.x * s + start.y * c))
    return out


def prism(name, mat, outline, x0, x1, taper=None):
    """Side profile pushed out between x0 and x1. taper(y, z) scales x."""
    pts = fillet(outline)
    area = sum(pts[i - 1][0] * p[1] - p[0] * pts[i - 1][1] for i, p in enumerate(pts))
    if area < 0:
        pts.reverse()
    n = len(pts)
    scale = taper or (lambda y, z: 1.0)
    verts = [(x0 * scale(y, z), y, z) for y, z in pts] + [(x1 * scale(y, z), y, z) for y, z in pts]
    faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return mesh_object(name, verts, faces, mat)


def rect(y0, y1, z0, z1, r=0.0):
    return [(y0, z0, r), (y1, z0, r), (y1, z1, r), (y0, z1, r)]


def slot(y0, y1, z, r):
    return rect(y0, y1, z - r, z + r, r * 0.999)


def section(name, mat, outline, y0, y1):
    """Cross-section (x, z) pushed out along the barrel."""
    pts = fillet(outline)
    area = sum(pts[i - 1][0] * p[1] - p[0] * pts[i - 1][1] for i, p in enumerate(pts))
    if area < 0:
        pts.reverse()
    n = len(pts)
    verts = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
    faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
    faces += [((i + 1) % n, i, n + i, n + (i + 1) % n) for i in range(n)]
    return mesh_object(name, verts, faces, mat)


def turned(name, mat, rows, centre=(0.0, 0.0), axis="Y", sides=56):
    """Lathe part: rows of (position, radius) along an axis."""
    verts = []
    for pos, r in rows:
        for k in range(sides):
            a = k / sides * math.tau
            u, v = centre[0] + r * math.cos(a), centre[1] + r * math.sin(a)
            verts.append((u, pos, v) if axis == "Y" else (pos, u, v))
    faces = grid_faces(len(rows), sides, closed=True)
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(rows) - 1) * sides + k for k in range(sides)))
    obj = mesh_object(name, verts, faces, mat)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def cut(obj, *tools):
    for tool in tools:
        mod = obj.modifiers.new("cut", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        mod.object = tool
    new = apply(obj)
    for tool in tools:
        bpy.data.objects.remove(tool)
    return new


def finish(obj, bevel=0.0010, segments=3, angle=28):
    """Bevels the edges and marks them as places where the finish wears off."""
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    if bevel > 0:
        mesh.materials.append(material("worn"))
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(angle)
        mod.use_clamp_overlap = True
        mod.harden_normals = True
        mod.material = 1
        obj = apply(obj)
        mesh = obj.data
    worn = [p.material_index == 1 for p in mesh.polygons]
    layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for poly in mesh.polygons:
        for loop in poly.loop_indices:
            layer.data[loop].color = (1.0 if worn[poly.index] else 0.0, 1.0, 0.0, 1.0)
        poly.material_index = 0
    if len(mesh.materials) > 1:
        mesh.materials.pop(index=1)
    return obj


def screw(x, y, z, r=0.0032, side=1):
    """Hex screw on the side of the gun."""
    h = 0.0011
    head = turned("Screw", "steel", [(x - side * 0.002, r), (x + side * h * 0.6, r), (x + side * h, r * 0.86)],
                  (y, z), "X", 28)
    hexagon = [(y + r * 0.5 * math.cos(k * math.tau / 6), z + r * 0.5 * math.sin(k * math.tau / 6)) for k in range(6)]
    tool = prism("Hex", "steel", hexagon, min(x, x + side * 0.003), max(x, x + side * 0.003))
    return finish(cut(head, tool), 0.00025, 2)


BARREL_Z = 0.070


def body():
    parts = []
    # Upper receiver: ejection port on the right, slot for the handle on the left.
    upper = section("Upper", "receiver", [
        (-0.0190, 0.044), (0.0190, 0.044), (0.0225, 0.050), (0.0225, 0.078), (0.0135, 0.0945),
        (-0.0135, 0.0945), (-0.0225, 0.078), (-0.0225, 0.050)], -0.075, 0.205)
    upper = cut(upper,
                prism("t", "receiver", rect(0.048, 0.126, 0.0585, 0.0800, 0.004), 0.0, 0.04),
                prism("t", "receiver", slot(0.040, 0.158, 0.0690, 0.0042), -0.04, 0.0),
                prism("t", "receiver", rect(-0.060, 0.030, 0.0575, 0.0745, 0.003), 0.0215, 0.03),
                prism("t", "receiver", rect(-0.060, 0.022, 0.0575, 0.0745, 0.003), -0.03, -0.0215),
                prism("t", "receiver", [(0.172, 0.04), (0.1735, 0.04), (0.1835, 0.10), (0.182, 0.10)], -0.03, -0.0217),
                prism("t", "receiver", [(0.172, 0.04), (0.1735, 0.04), (0.1835, 0.10), (0.182, 0.10)], 0.0217, 0.03))
    parts.append(finish(upper, 0.0011))
    # Dark inner tube the bolt slides in.
    parts.append(finish(turned("Tunnel", "steel", [(0.02, 0.0118), (0.20, 0.0118)], (0.0, BARREL_Z)), 0))

    lower = prism("Lower", "receiver", [
        (-0.072, 0.046, 0.002), (-0.072, 0.012, 0.010), (-0.048, 0.000, 0.004), (0.016, 0.000, 0.004), (0.084, 0.000, 0.004),
        (0.092, -0.030, 0.003), (0.168, -0.030, 0.004), (0.176, 0.012, 0.012), (0.200, 0.030, 0.006), (0.200, 0.046, 0.002)],
        -0.0185, 0.0185)
    lower = cut(lower,
                prism("t", "receiver", rect(0.1005, 0.1615, -0.05, 0.030, 0.003), -0.0135, 0.0135),
                prism("t", "receiver", [(0.100, -0.020, 0.003), (0.160, -0.020, 0.003), (0.166, 0.012, 0.004), (0.106, 0.012, 0.004)], 0.0175, 0.03),
                prism("t", "receiver", [(0.100, -0.020, 0.003), (0.160, -0.020, 0.003), (0.166, 0.012, 0.004), (0.106, 0.012, 0.004)], -0.03, -0.0175),
                prism("t", "receiver", rect(0.028, 0.066, -0.01, 0.02, 0.002), -0.006, 0.006))
    parts.append(finish(lower, 0.0011))
    # Magazine well lip.
    lip = prism("Lip", "receiver", rect(0.0905, 0.1705, -0.0345, -0.0285, 0.002), -0.0205, 0.0205)
    parts.append(finish(cut(lip, prism("t", "receiver", rect(0.1005, 0.1615, -0.05, 0.0, 0.003), -0.0135, 0.0135)), 0.0012))

    # Trigger guard, wide enough for a gloved finger.
    guard = prism("TriggerGuard", "receiver", [
        (0.004, 0.004), (0.010, -0.034, 0.012), (0.072, -0.034, 0.014), (0.0925, -0.012), (0.0925, 0.004)], -0.0062, 0.0062)
    parts.append(finish(cut(guard, prism("t", "receiver", [
        (0.0085, 0.010), (0.0142, -0.0302, 0.010), (0.070, -0.0302, 0.012), (0.0885, -0.011), (0.0885, 0.010)], -0.02, 0.02)), 0.0012))

    # Grip: rounded, narrower at the neck, with finger swells.
    front, back = [], []
    for i in range(25):
        t = i / 24
        z = 0.004 - 0.104 * t
        lean = -0.040 * t
        swell = 0.0016 * math.sin(t * math.pi * 5.0 - 0.6) * (1 - 0.4 * t)
        front.append((0.0145 + lean - 0.004 * math.sin(math.pi * t) + swell, z))
        back.append((-0.0335 + lean - 0.007 * math.sin(math.pi * min(1, t * 1.25)) - 0.004 * t, z))
    verts, sides = [], 48
    for (yf, z), (yb, _) in zip(front, back):
        t = (0.004 - z) / 0.104
        half = 0.0140 + 0.0022 * math.sin(math.pi * t) + 0.0006 * t
        for k in range(sides):
            a = k / sides * math.tau
            c, s = math.cos(a), math.sin(a)
            verts.append((half * math.copysign(abs(c) ** 0.78, c),
                          (yf + yb) / 2 + (yf - yb) / 2 * math.copysign(abs(s) ** 0.86, s), z - 0.012 * t * s * 0.5))
    faces = [tuple(reversed(f)) for f in grid_faces(25, sides, closed=True)]
    faces += [tuple(range(sides)), tuple(reversed(range(24 * sides, 25 * sides)))]
    parts.append(finish(mesh_object("Grip", verts, faces, "grip"), 0.0018, 3, 50))
    parts.append(finish(prism("GripBase", "polymer", [
        (-0.0815, -0.0965, 0.003), (-0.0190, -0.1080, 0.003), (-0.0200, -0.1125, 0.002), (-0.0820, -0.1010, 0.002)], -0.0152, 0.0152), 0.0010))
    # Beavertail over the web of the hand.
    parts.append(finish(prism("Tail", "receiver", [
        (-0.030, 0.012), (-0.030, -0.002, 0.004), (-0.050, -0.0045, 0.006), (-0.068, 0.004, 0.004), (-0.066, 0.016)], -0.0120, 0.0120), 0.0022))

    # Handguard: angular shell with slanted vents, over a visible barrel.
    shell = section("Handguard", "panel", [
        (-0.0150, 0.0395), (0.0150, 0.0395), (0.0245, 0.0520), (0.0245, 0.0800), (0.0150, 0.0930),
        (-0.0150, 0.0930), (-0.0245, 0.0800), (-0.0245, 0.0520)], 0.2065, 0.432)
    tools = [section("t", "panel", [
        (-0.0120, 0.0440), (0.0120, 0.0440), (0.0205, 0.0545), (0.0205, 0.0775), (0.0120, 0.0885),
        (-0.0120, 0.0885), (-0.0205, 0.0775), (-0.0205, 0.0545)], 0.19, 0.45)]
    for i in range(5):
        y = 0.232 + i * 0.039
        tools.append(prism("t", "panel", [
            (y, 0.0585, 0.003), (y + 0.021, 0.0585, 0.003), (y + 0.0285, 0.0745, 0.003), (y + 0.0075, 0.0745, 0.003)], -0.04, 0.04))
    for i in range(4):
        y = 0.250 + i * 0.042
        tools.append(section("t", "panel", rect(-0.0052, 0.0052, 0.030, 0.050, 0.003), y, y + 0.024))
    tools.append(prism("t", "panel", [(0.40, 0.03), (0.44, 0.03), (0.44, 0.058)], -0.04, 0.04))
    parts.append(finish(cut(shell, *tools), 0.0011))
    # Dark band where the handguard meets the receiver.
    parts.append(finish(section("Band", "steel", [
        (-0.0170, 0.0415), (0.0170, 0.0415), (0.0232, 0.0510), (0.0232, 0.0790), (0.0145, 0.0925),
        (-0.0145, 0.0925), (-0.0232, 0.0790), (-0.0232, 0.0510)], 0.2030, 0.2080), 0.0006))
    # Ribbed grip strips below.
    for side in (1, -1):
        for i in range(17):
            y = 0.236 + i * 0.0092
            rib = prism("Rib", "rubber", rect(y, y + 0.0052, -0.0012, 0.0012, 0.0008), -0.0052, 0.0052)
            normal = Vector((side * 0.0125, 0, -0.0095)).normalized()
            turn = Vector((0, 0, 1)).rotation_difference(normal).to_matrix().to_4x4()
            rib.data.transform(Matrix.Translation(Vector((side * 0.01975, 0, 0.04575))) @ turn)
            parts.append(finish(rib, 0.0004, 2))

    # Barrel, gas block and muzzle brake.
    parts.append(finish(turned("Barrel", "steel", [
        (0.19, 0.0125), (0.236, 0.0125), (0.240, 0.0100), (0.395, 0.0092), (0.400, 0.0088), (0.500, 0.0082)], (0, BARREL_Z)), 0.0005, 2))
    parts.append(finish(turned("GasTube", "steel", [(0.20, 0.0036), (0.415, 0.0036)], (0, BARREL_Z + 0.0135), sides=28), 0))
    parts.append(finish(section("GasBlock", "steel", [
        (-0.0110, 0.0585, 0.004), (0.0110, 0.0585, 0.004), (0.0110, 0.0790, 0.003), (0.0060, 0.0885, 0.003),
        (-0.0060, 0.0885, 0.003), (-0.0110, 0.0790, 0.003)], 0.4000, 0.4220), 0.0008))
    brake = turned("Brake", "steel", [
        (0.4840, 0.0118), (0.4880, 0.0132), (0.4900, 0.0132), (0.4915, 0.0122), (0.4940, 0.0122), (0.4955, 0.0136),
        (0.5480, 0.0136), (0.5520, 0.0122)], (0, BARREL_Z), sides=64)
    tools = [turned("t", "steel", [(0.4980, 0.0046), (0.56, 0.0046)], (0, BARREL_Z), sides=32)]
    for i in range(3):
        y = 0.5030 + i * 0.0145
        tools.append(prism("t", "steel", [(y, 0.064, 0.0015), (y + 0.0078, 0.064, 0.0015), (y + 0.0098, 0.0765, 0.0015), (y + 0.002, 0.0765, 0.0015)], -0.03, 0.03))
    for y in (0.507, 0.5215, 0.536):
        tools.append(section("t", "steel", rect(-0.0024, 0.0024, 0.076, 0.10, 0.001), y, y + 0.0065))
    parts.append(finish(cut(brake, *tools), 0.0006, 2))

    # Top rail with one tooth every 10 mm.
    parts.append(finish(section("Rail", "receiver", [
        (-0.0078, 0.0920), (0.0078, 0.0920), (0.0078, 0.0962), (-0.0078, 0.0962)], -0.070, 0.4260), 0.0004, 2))
    for i in range(49):
        y = -0.068 + i * 0.01
        parts.append(finish(section("Tooth", "receiver", [
            (-0.0078, 0.0958), (0.0078, 0.0958), (0.0106, 0.0986), (0.0106, 0.0998), (0.0088, 0.1016),
            (-0.0088, 0.1016), (-0.0106, 0.0998), (-0.0106, 0.0986)], y, y + 0.0052), 0.0004, 2))

    # Sights: rear ring and hooded front post.
    parts.append(finish(section("RearBase", "steel", [
        (-0.0125, 0.0985), (0.0125, 0.0985), (0.0125, 0.1035), (0.0080, 0.1060), (-0.0080, 0.1060), (-0.0125, 0.1035)], -0.052, -0.026), 0.0008))
    ring = section("RearSight", "steel", [
        (-0.0085, 0.1040), (0.0085, 0.1040), (0.0098, 0.1170, 0.005), (0.0045, 0.1265, 0.004), (-0.0045, 0.1265, 0.004), (-0.0098, 0.1170, 0.005)], -0.0430, -0.0370)
    parts.append(finish(cut(ring, turned("t", "steel", [(-0.06, 0.0044), (-0.02, 0.0044)], (0, 0.1172), sides=40)), 0.0007))
    parts.append(finish(section("FrontBase", "steel", [
        (-0.0125, 0.0985), (0.0125, 0.0985), (0.0125, 0.1035), (0.0080, 0.1060), (-0.0080, 0.1060), (-0.0125, 0.1035)], 0.392, 0.418), 0.0008))
    hood = section("FrontSight", "steel", [
        (-0.0110, 0.1040), (0.0110, 0.1040), (0.0125, 0.1200, 0.004), (0.0080, 0.1270, 0.003), (-0.0080, 0.1270, 0.003), (-0.0125, 0.1200, 0.004)], 0.4000, 0.4110)
    hood = cut(hood, section("t", "steel", [(-0.0085, 0.1075, 0.002), (0.0085, 0.1075, 0.002), (0.0096, 0.1195, 0.003), (0.0050, 0.14), (-0.0050, 0.14), (-0.0096, 0.1195, 0.003)], 0.39, 0.42))
    parts.append(finish(hood, 0.0007))
    parts.append(finish(section("Post", "steel", [(-0.0011, 0.1060), (0.0011, 0.1060), (0.0008, 0.1172), (-0.0008, 0.1172)], 0.4040, 0.4070), 0.0002, 2))

    # Stock: skeleton frame on a tube, soft shoulder pad.
    parts.append(finish(turned("Tube", "steel", [(-0.200, 0.0125), (-0.090, 0.0125), (-0.088, 0.0155), (-0.074, 0.0155)], (0, 0.064)), 0.0008))
    frame = prism("Stock", "panel", [
        (-0.125, 0.082, 0.006), (-0.252, 0.088, 0.006), (-0.258, -0.032, 0.008), (-0.232, -0.036, 0.008), (-0.180, 0.030, 0.020), (-0.125, 0.042, 0.006)],
        -0.0170, 0.0170)
    frame = cut(frame,
                prism("t", "panel", [(-0.198, 0.040, 0.005), (-0.242, 0.044, 0.005), (-0.246, -0.016, 0.006), (-0.236, -0.017, 0.005)], -0.03, 0.03),
                prism("t", "panel", slot(-0.190, -0.140, 0.064, 0.0055), 0.0155, 0.03),
                prism("t", "panel", slot(-0.190, -0.140, 0.064, 0.0055), -0.03, -0.0155))
    parts.append(finish(frame, 0.0022))
    for i in range(12):
        z = -0.030 + i * 0.0098
        y = -0.2575 + 0.0058 * (z + 0.03) / 0.118
        parts.append(finish(prism("Pad", "rubber", rect(y - 0.0125, y + 0.001, z, z + 0.0076, 0.003), -0.0165, 0.0165), 0.0012, 2))
    parts.append(finish(prism("PadCore", "rubber", [(-0.2660, -0.028), (-0.2570, -0.028), (-0.2510, 0.084), (-0.2600, 0.084)], -0.0145, 0.0145), 0.0006, 2))

    # Controls: selector, magazine catch, pins and screws on both sides.
    for side in (1, -1):
        x = side * 0.0185
        parts.append(finish(turned("Hub", "steel", [(x - side * 0.002, 0.0062), (x + side * 0.0030, 0.0062)], (-0.028, 0.026), "X", 36), 0.0006, 2))
        parts.append(finish(prism("Selector", "steel", [(-0.031, 0.0235, 0.002), (-0.006, 0.0262, 0.002), (-0.006, 0.0305, 0.002), (-0.031, 0.0300, 0.002)],
                                  min(x + side * 0.0010, x + side * 0.0046), max(x + side * 0.0010, x + side * 0.0046)), 0.0008, 2))
        catch = prism("Catch", "steel", rect(0.078, 0.092, 0.010, 0.022, 0.003), min(x, x + side * 0.0030), max(x, x + side * 0.0030))
        parts.append(finish(catch, 0.0007, 2))
        for y, z in ((-0.058, 0.033), (0.186, 0.037)):
            parts.append(screw(x, y, z, 0.0042, side))
        for y, z in ((0.048, 0.030), (0.010, 0.014)):
            parts.append(finish(turned("Pin", "steel", [(x - side * 0.002, 0.0026), (x + side * 0.0006, 0.0026)], (y, z), "X", 24), 0.0003, 2))
        for y in (0.2175, 0.4215):
            parts.append(screw(side * 0.0245, y, 0.066, 0.0030, side))
        parts.append(screw(side * 0.0170, -0.236, 0.066, 0.0036, side))
    return join("Body", parts)


def magazine():
    """Curved box with windows that show the rounds. Slides out along Z."""
    def lean(z):
        return 0.10 * z * abs(z) * 6.0  # Gentle forward curve towards the bottom.

    front = [(0.1590 - lean(z), z) for z in [0.024 - 0.0092 * i for i in range(20)]]
    back = [(0.1030 - lean(z), z) for z in [0.024 - 0.0092 * i for i in range(20)]]
    case = prism("Case", "polymer", front + back[::-1], -0.0122, 0.0122)
    tools = []
    for i in range(4):
        z = -0.052 - i * 0.0225
        shift = -lean(z)
        for x0, x1 in ((0.0098, 0.03), (-0.03, -0.0098)):
            tools.append(prism("t", "polymer", rect(0.1195 + shift, 0.1435 + shift, z - 0.0078, z + 0.0078, 0.003), x0, x1))
    for y in (0.1095, 0.1525):
        for x0, x1 in ((0.0113, 0.03), (-0.03, -0.0113)):
            points = [(y - lean(z) - 0.0016, z) for z in (-0.044, -0.07, -0.10, -0.132)]
            points += [(y - lean(z) + 0.0016, z) for z in (-0.132, -0.10, -0.07, -0.044)]
            tools.append(prism("t", "polymer", points, x0, x1))
    parts = [finish(cut(case, *tools), 0.0010)]
    foot = -0.1508
    parts.append(finish(prism("Foot", "polymer", [
        (0.0975 - lean(foot), foot + 0.004, 0.003), (0.1650 - lean(foot), foot + 0.004, 0.003),
        (0.1665 - lean(foot), foot - 0.010, 0.004), (0.0975 - lean(foot), foot - 0.007, 0.004)], -0.0148, 0.0148), 0.0014))
    # Rounds: seen through the windows and at the top.
    for i in range(16):
        z = 0.0265 - i * 0.0108
        y = 0.1060 - lean(min(z, 0.02))
        x = 0.0045 if i % 2 else -0.0045
        if i > 0 and x > 0:
            x = 0.0050
        rows = [(y, 0.0045), (y + 0.0010, 0.0050), (y + 0.0350, 0.0049), (y + 0.0385, 0.0034), (y + 0.0420, 0.0034)]
        parts.append(finish(turned("Round", "brass", rows, (x, z), sides=24), 0))
        tip = [(y + 0.0415, 0.0031), (y + 0.0455, 0.0026), (y + 0.0490, 0.0014), (y + 0.0502, 0.0003)]
        parts.append(finish(turned("Bullet", "copper", tip, (x, z), sides=24), 0))
    return join("Magazine", parts)


def bolt():
    """Bolt seen through the port, with a handle on the left. Slides along Y."""
    parts = [finish(cut(
        turned("Carrier", "bright", [(0.040, 0.0100), (0.042, 0.0114), (0.134, 0.0114), (0.137, 0.0095), (0.146, 0.0095)], (0.0085, BARREL_Z)),
        prism("t", "bright", rect(0.060, 0.064, 0.05, 0.09), 0.0170, 0.03),
        prism("t", "bright", rect(0.068, 0.072, 0.05, 0.09), 0.0170, 0.03),
        prism("t", "bright", rect(0.108, 0.128, 0.066, 0.073, 0.002), 0.0165, 0.03)), 0.0006, 2)]
    parts.append(finish(prism("Stem", "steel", rect(0.146, 0.1555, 0.0655, 0.0725, 0.002), -0.0300, -0.006), 0.0006, 2))
    parts.append(finish(turned("Knob", "steel", [
        (-0.0265, 0.0052), (-0.0290, 0.0066), (-0.0310, 0.0062), (-0.0330, 0.0066), (-0.0350, 0.0062), (-0.0370, 0.0066),
        (-0.0390, 0.0062), (-0.0410, 0.0066), (-0.0430, 0.0052)], (0.1508, 0.0690), "X", 40), 0.0004, 2, 20))
    return join("Bolt", parts)


def trigger():
    outer = [(0.0400 + 0.0065 * math.sin(math.pi * t) - 0.004 * t, 0.012 - 0.036 * t) for t in [i / 14 for i in range(15)]]
    inner = [(y - 0.0050 - 0.002 * (1 - i / 14), z) for i, (y, z) in enumerate(outer)]
    part = prism("Trigger", "bright", outer + inner[::-1], -0.0040, 0.0040)
    return join("Trigger", [finish(part, 0.0011)])


def bake_openness(objects, reach=0.035, rays=28):
    """Stores how much each point can see around it, for soft shading in gaps."""
    verts, faces = [], []
    for obj in objects:
        base = len(verts)
        verts += [v.co.copy() for v in obj.data.vertices]
        faces += [tuple(base + i for i in p.vertices) for p in obj.data.polygons]
    tree = BVHTree.FromPolygons(verts, faces)
    golden = math.pi * (3 - math.sqrt(5))
    dirs = []
    for i in range(rays):
        z = math.sqrt((i + 0.5) / rays)
        r = math.sqrt(1 - z * z)
        dirs.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
    up = Vector((0, 0, 1))
    for obj in objects:
        mesh = obj.data
        layer = mesh.color_attributes["Wear"]
        for poly in mesh.polygons:
            pass
        open_share = []
        for v in mesh.vertices:
            turn = up.rotation_difference(v.normal)
            start = v.co + v.normal * 0.0004
            lost = 0.0
            for d in dirs:
                hit = tree.ray_cast(start, turn @ d, reach)
                if hit[0] is not None:
                    lost += 1 - hit[3] / reach
            open_share.append(1 - lost / rays)
        for loop in mesh.loops:
            c = layer.data[loop.index].color
            layer.data[loop.index].color = (c[0], open_share[loop.vertex_index], 0.0, 1.0)


reset()
objects = [body(), magazine(), bolt(), trigger()]
bake_openness(objects)
for obj in objects:
    obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
save("rifle", objects)
