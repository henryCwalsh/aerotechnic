"""Harpoon, its launcher for the left forearm, and the satchel charge.

Forward is +Y, up is +Z.
Only some: blender -b --factory-startup -P art/gear.py -- launcher
Harpoon: the tip is the origin. Launcher: the middle of the tube is the origin
and the forearm runs 75 mm below it. Satchel: lies flat around the origin.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

ARM = -0.075  # Height of the forearm.


def wire(points, r, mat):
    curve = bpy.data.curves.new("Wire", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = r
    curve.bevel_resolution = 3
    line = curve.splines.new("NURBS")
    line.points.add(len(points) - 1)
    for point, at in zip(line.points, points):
        point.co = (*at, 1)
    line.use_endpoint_u = True
    line.order_u = 4
    curve.materials.append(material(mat))
    return finish(apply(link(bpy.data.objects.new("Wire", curve))), 0)


def harpoon():
    parts = [finish(turned("Shaft", "bright", [(-0.272, 0.0058), (-0.052, 0.0058), (-0.046, 0.0082), (-0.040, 0.0082)], sides=24), 0.0005, 2)]
    head = turned("Head", "bright", [(-0.044, 0.0100), (-0.036, 0.0135), (-0.0008, 0.0006)], sides=4)
    parts.append(finish(head, 0.0005, 2))
    for i in range(3):
        fin = prism("Barb", "bright", [(-0.034, 0.0060), (-0.046, 0.0050), (-0.096, 0.0230), (-0.088, 0.0255), (-0.060, 0.0165)], -0.0014, 0.0014)
        fin.data.transform(Matrix.Rotation(math.tau * i / 3, 4, "Y"))
        parts.append(finish(fin, 0.0005, 2))
    for y in (-0.110, -0.118, -0.126):
        parts.append(finish(turned("Ring", "steel", [(y, 0.0072), (y + 0.0045, 0.0072)], sides=24), 0.0006, 2))
    parts.append(finish(turned("Cap", "bead", [(-0.262, 0.0070), (-0.246, 0.0070)], sides=24), 0.0006, 2))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.0085, minor_radius=0.0022, location=(0, -0.279, 0), rotation=(0, math.pi / 2, 0),
                                     major_segments=28, minor_segments=10)
    ring = bpy.context.object
    ring.data.materials.append(material("steel"))
    parts.append(finish(apply(ring), 0))
    return join("Harpoon", parts)


def arc(r0, r1, start, end, z=ARM, steps=26):
    at = [math.radians(start + (end - start) * i / steps) for i in range(steps + 1)]
    return [(r0 * math.cos(a), z + r0 * math.sin(a)) for a in at] + [(r1 * math.cos(a), z + r1 * math.sin(a)) for a in reversed(at)]


# Each strap of the launcher: where it starts, and the sleeve it is pulled around, as
# (middle, half width, half height). STRAPPED in art/arm_paint.py holds the cloth down.
STRAPS = ((-0.092, 0.0005, 0.0485, 0.0456), (0.040, 0.0015, 0.0425, 0.0354))


def taut(middle, wide, high, out):
    """The way of a strap from one edge of the cradle under the arm to the other."""
    at = [math.radians(a) for a in range(180, 361, 6)]
    points = [(middle + (wide + out) * math.cos(a), ARM + (high + out) * math.sin(a)) for a in at]
    edge = [(x, z) for a in (26, 19, 12) for x, z in [((0.0626 + out) * math.cos(math.radians(a)), ARM + (0.0626 + out) * math.sin(math.radians(a)))]]
    points = [(-x, z) for x, z in edge] + points + edge[::-1]
    # It is tight, so it never curves inwards.
    path = []
    for p in points:
        while len(path) > 1 and (path[-1][0] - path[-2][0]) * (p[1] - path[-2][1]) <= (path[-1][1] - path[-2][1]) * (p[0] - path[-2][0]):
            path.pop()
        path.append(p)
    return path


def launcher():
    parts = [finish(section("Cradle", "polymer", arc(0.0585, 0.0625, 12, 168), -0.105, 0.075), 0.0012, 2)]
    # Foam between the cradle and the sleeve.
    parts.append(finish(section("Foam", "rubber", arc(0.0510, 0.0588, 15, 165), -0.100, 0.070), 0.0020, 2))
    for y, *arm in STRAPS:
        path = taut(*arm, 0.0)
        parts.append(finish(section("Strap", "rubber", path + taut(*arm, 0.0022)[::-1], y, y + 0.022), 0.0007, 2))
        # The buckle lies flat on the straight part beside the arm.
        (x0, z0), (x1, z1) = max(zip(path, path[1:]), key=lambda two: math.dist(*two) if two[0][0] < 0 else 0)
        buckle = prism("Buckle", "steel", rect(y - 0.002, y + 0.024, -0.011, 0.011, 0.004), -0.0040, -0.0006)
        buckle.data.transform(Matrix.Translation(((x0 + x1) / 2, 0, (z0 + z1) / 2)) @ Matrix.Rotation(math.atan2(x0 - x1, z0 - z1), 4, "Y"))
        parts.append(finish(buckle, 0.0008, 2))
    # Tube on two mounts, open along the top so the harpoon shows.
    tube = turned("Tube", "receiver", [(-0.096, 0.0190), (-0.088, 0.0205), (0.088, 0.0205), (0.092, 0.0225), (0.106, 0.0225), (0.110, 0.0205)], sides=48)
    tools = [turned("t", "receiver", [(-0.085, 0.0145), (0.12, 0.0145)], sides=36)]
    tools += [section("t", "receiver", rect(-0.0055, 0.0055, 0.008, 0.03), y, y + 0.038) for y in (-0.066, -0.016, 0.034)]
    parts.append(finish(cut(tube, *tools), 0.0008, 2))
    for y in (-0.070, 0.050):
        parts.append(finish(section("Mount", "receiver", [(-0.020, -0.0190), (0.020, -0.0190), (0.0235, 0.004, 0.004), (-0.0235, 0.004, 0.004)], y, y + 0.018), 0.0014, 2))
        for side in (1, -1):
            parts.append(screw(side * 0.0216, y + 0.009, -0.008, 0.0036, side))
    # Gas bottle and hose on the outside.
    bottle = [(-0.066, 0.0060), (-0.060, 0.0120), (-0.052, 0.0135), (0.030, 0.0135), (0.038, 0.0115), (0.042, 0.0060), (0.052, 0.0060)]
    parts.append(finish(turned("Bottle", "panel", bottle, (-0.0385, -0.0150), sides=36), 0.0006, 2))
    parts.append(finish(turned("Valve", "brass", [(0.044, 0.0082), (0.056, 0.0082)], (-0.0385, -0.0150), sides=6), 0.0008, 2))
    parts.append(wire([(-0.0385, 0.055, -0.015), (-0.040, 0.082, -0.012), (-0.034, 0.094, 0.002), (-0.018, 0.098, 0.006)], 0.0030, "rubber"))
    # Cable reel at the back.
    for x in (-0.0170, 0.0138):
        plate = turned("Cheek", "steel", [(x, 0.0280), (x + 0.0032, 0.0280)], (-0.124, -0.006), "X", 48)
        holes = [turned("t", "steel", [(x - 0.01, 0.0052), (x + 0.01, 0.0052)], (-0.124 + 0.0165 * math.cos(a), -0.006 + 0.0165 * math.sin(a)), "X", 20)
                 for a in [math.tau * k / 5 for k in range(5)]]
        parts.append(finish(cut(plate, *holes), 0.0006, 2))
    rows = []
    for i in range(9):
        x = -0.0138 + i * 0.0031
        rows += [(x, 0.0208), (x + 0.0008, 0.0222), (x + 0.0020, 0.0222), (x + 0.0028, 0.0208)]
    parts.append(finish(turned("Cable", "rubber", rows, (-0.124, -0.006), "X", 40), 0))
    parts.append(finish(turned("Axle", "bright", [(-0.0225, 0.0065), (0.0225, 0.0065)], (-0.124, -0.006), "X", 24), 0.0008, 2))
    parts.append(finish(prism("Arm", "receiver", [(-0.134, -0.012, 0.003), (-0.134, 0.000, 0.003), (-0.084, 0.012, 0.003), (-0.084, -0.016, 0.003)], 0.0172, 0.0212), 0.0010, 2))
    parts.append(finish(prism("Arm", "receiver", [(-0.134, -0.012, 0.003), (-0.134, 0.000, 0.003), (-0.084, 0.012, 0.003), (-0.084, -0.016, 0.003)], -0.0212, -0.0172), 0.0010, 2))
    parts.append(finish(turned("Mark", "bead", [(0.0965, 0.0229), (0.1010, 0.0229)], sides=48), 0.0003, 1))
    return join("Launcher", parts)


def satchel():
    parts = []
    # Three wrapped blocks held together by webbing.
    for i in range(3):
        x = -0.098 + i * 0.098
        parts.append(finish(section("Block", "canvas", rect(x - 0.0465, x + 0.0465, -0.050, 0.030, 0.012), -0.098, 0.098), 0.0060, 4))
        for y in (-0.086, 0.081):
            parts.append(finish(section("Tape", "polymer", rect(x - 0.0474, x + 0.0474, -0.0508, 0.0308, 0.0125), y, y + 0.006), 0.0005, 1))
    for y in (-0.052, 0.028):
        parts.append(finish(section("Web", "rubber", rect(-0.1480, 0.1480, -0.0530, 0.0335, 0.014), y, y + 0.026), 0.0014, 2))
    for x in (-0.118, 0.092):
        parts.append(finish(prism("Web", "rubber", rect(-0.1010, 0.1010, -0.0550, 0.0355, 0.014), x, x + 0.026), 0.0014, 2))
        parts.append(finish(section("Buckle", "steel", rect(x - 0.004, x + 0.030, 0.0330, 0.0400, 0.002), -0.050, -0.026), 0.0012, 2))
    # Detonator with a receiver dial, switch guard and aerial.
    parts.append(finish(section("Case", "receiver", rect(-0.046, 0.050, 0.030, 0.062, 0.005), -0.022, 0.050), 0.0022, 3))
    parts.append(finish(section("Face", "steel", rect(-0.038, 0.012, 0.0610, 0.0632, 0.0005), -0.012, 0.040), 0.0006, 2))
    for i in range(3):
        for k in range(3):
            parts.append(finish(section("Key", "bright", rect(-0.034 + i * 0.015, -0.0235 + i * 0.015, 0.0625, 0.0655, 0.0008), -0.008 + k * 0.0155, 0.0025 + k * 0.0155), 0.0008, 2))
    lamp = turned("Lamp", "steel", [(0.060, 0.0125), (0.066, 0.0125), (0.068, 0.0110)], sides=32)
    parts.append(finish(stand_up(lamp, 0.031, 0.016), 0.0006, 2))
    aerial = turned("Aerial", "steel", [(0.030, 0.0042), (0.072, 0.0040), (0.074, 0.0016), (0.135, 0.0012), (0.136, 0.0026), (0.140, 0.0026)], sides=16)
    parts.append(finish(stand_up(aerial, 0.058, 0.044), 0.0002, 1))
    for (x, y), side, mat in (((-0.040, -0.075), -1, "shell"), ((0.0, -0.080), 0, "bead"), ((0.040, -0.075), 1, "polymer")):
        parts.append(finish(turned("Cap", "bright", [(-0.0985 - 0.010, 0.0050), (-0.095, 0.0050)], (side * 0.098, 0.004), sides=20), 0.0006, 2))
        parts.append(wire([(side * 0.098, -0.106, 0.004), (side * 0.098, -0.128, 0.010), (x * 1.6, -0.112, 0.052), (x, y, 0.052), (x * 0.6, -0.045, 0.058), (x * 0.5, -0.020, 0.050)], 0.0024, mat))
    return join("Satchel", parts)


only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for make in (harpoon, launcher, satchel):
    if only and make.__name__ not in only:
        continue
    reset()
    name = make.__name__
    save_gun(name, [make()], 1 if name == "satchel" else 2)
