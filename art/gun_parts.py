"""Tools and shared parts for the guns. Every gun uses the same grip, trigger
and hand position, so the fitted hands work on all of them.

Vertex colour: red = worn edge, green = how open the surface is to light.
"""
import math
import os

import bmesh
from common import *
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


def grip_parts():
    """Trigger guard, grip and beavertail."""
    parts = []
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
    return parts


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


def stand_up(obj, x, y):
    """Turns a lathe part from pointing forward to pointing up."""
    obj.data.transform(Matrix(((1, 0, 0, x), (0, 0, 1, y), (0, 1, 0, 0), (0, 0, 0, 1))))
    obj.data.flip_normals()  # The swap mirrors it.
    return obj


def save_gun(name, objects, layer=2):
    bake_openness(objects)
    for obj in objects:
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    save(name, objects)
    write_scene(name, objects, layer=layer)


def write_scene(name, objects, prefix="gun_", layer=2):
    """Gives every part its game material from models/materials. Layer 2 is held
    in front of your own eyes, layer 1 stands in the world."""
    used = sorted({m.name for o in objects for m in o.data.materials})
    lines = ["[gd_scene format=3]", "", f'[ext_resource type="PackedScene" path="res://models/{name}.glb" id="1"]']
    lines += [f'[ext_resource type="Material" path="res://models/materials/{prefix}{m}.tres" id="{m}"]' for m in used]
    lines += ["", f'[node name="{name.capitalize()}Model" instance=ExtResource("1")]']
    for i, obj in enumerate(sorted(objects, key=lambda o: o.name)):
        lines += ["", f'[node name="{obj.name}" parent="." index="{i}"]']
        lines += ["layers = 2", "cast_shadow = 0"] if layer == 2 else []
        lines += [f'surface_material_override/{k} = ExtResource("{m.name}")' for k, m in enumerate(obj.data.materials)]
    with open(os.path.join(ROOT, "models", name + ".tscn"), "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
