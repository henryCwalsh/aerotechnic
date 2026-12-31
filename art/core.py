"""The core of Core Run: a ball of energy in a machined cage.

Three armoured rings cross at six hubs, so it looks the same from every side
while it spins. Two thin rings turn inside, around the bright middle. The
origin is the centre and the outside is 0.28 m from it.
Vertex colour: red = worn edge, green = how open the surface is to light.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

ENERGY_R = 0.158
GIMBAL_R = 0.190
HUB_SIDES = 20
PLATE_FROM, PLATE_TO = math.radians(17.5), math.radians(72.5)


def build(name, mat, verts, faces, wear=None, out=None):
    """A mesh with its normals outwards and a worn share for every point. An
    open piece has no inside, so out says where it is looked at from."""
    obj = mesh_object(name, verts, faces, mat)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if out and sum((f.normal * f.calc_area() for f in bm.faces), Vector()).dot(Vector(out)) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        layer.data[loop.index].color = (wear[loop.vertex_index] if wear else 0.0, 1.0, 0.0, 1.0)
    return obj


def on_ring(turn, side, r):
    """A point on the ring around X: turn along it, side across it."""
    return Vector((side, r * math.cos(turn), r * math.sin(turn)))


def arc(name, mat, profile, start, end, steps):
    """Pushes a cross-section of (side, radius, wear) along the ring."""
    n = len(profile)
    verts, wear = [], []
    for i in range(steps + 1):
        turn = start + (end - start) * i / steps
        for side, r, worn in profile:
            verts.append(on_ring(turn, side, r))
            wear.append(1.0 if i in (0, steps) else worn)
    faces = grid_faces(steps + 1, n, closed=True)
    faces += [tuple(range(n)), tuple(steps * n + k for k in range(n))]
    return build(name, mat, verts, faces, wear)


def box_on_ring(name, mat, turn, half_turn, half_side, low, high):
    """A small block that sits on the ring, without a bottom."""
    low_points = [on_ring(turn + a * half_turn, s * half_side, low) for a, s in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    high_points = [on_ring(turn + a * half_turn, s * half_side, high) for a, s in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    faces = [(4, 5, 6, 7)] + [(k, (k + 1) % 4, 4 + (k + 1) % 4, 4 + k) for k in range(4)]
    return build(name, mat, low_points + high_points, faces, [0.0] * 4 + [1.0] * 4, on_ring(turn, 0, 1.0))


def bolt(place, out, r, high, mat="brass"):
    """Hex head with a chamfer."""
    turn = Vector((0, 0, 1)).rotation_difference(out)
    rows = [(r, -0.002, 0.2), (r, high * 0.65, 1.0), (r * 0.74, high, 1.0)]
    verts, wear = [], []
    for size, z, worn in rows:
        for k in range(6):
            a = k * math.tau / 6
            verts.append(place + turn @ Vector((size * math.cos(a), size * math.sin(a), z)))
            wear.append(worn)
    return build("Bolt", mat, verts, grid_faces(3, 6, closed=True) + [tuple(range(12, 18))], wear, out)


def plate():
    """A quarter of a ring: armour with a channel of glowing vents."""
    parts = [arc("Plate", "shell", [
        (-0.0365, 0.2440, 0.0), (-0.0365, 0.2600, 0.4), (-0.0310, 0.2690, 1.0), (-0.0140, 0.2730, 1.0),
        (-0.0120, 0.2625, 0.0), (0.0120, 0.2625, 0.0),
        (0.0140, 0.2730, 1.0), (0.0310, 0.2690, 1.0), (0.0365, 0.2600, 0.4), (0.0365, 0.2440, 0.0),
    ], PLATE_FROM, PLATE_TO, 10)]
    # The dark keel under it, seen through the windows.
    parts.append(arc("Keel", "dark", [
        (-0.0290, 0.2460, 0.0), (0.0290, 0.2460, 0.0), (0.0170, 0.2260, 0.8), (-0.0170, 0.2260, 0.8),
    ], PLATE_FROM, PLATE_TO, 6))
    middle = (PLATE_FROM + PLATE_TO) / 2
    for i in range(4):
        parts.append(box_on_ring("Vent", "glow", middle + math.radians(-13.5 + 9.0 * i), math.radians(3.1), 0.0085, 0.2620, 0.2638))
    for i in range(3):
        parts.append(box_on_ring("Bridge", "dark", middle + math.radians(-9.0 + 9.0 * i), math.radians(1.1), 0.0125, 0.2620, 0.2708))
    for a in (-1, 1):
        parts.append(box_on_ring("Clamp", "dark", middle + a * math.radians(20.5), math.radians(2.0), 0.0375, 0.2560, 0.2752))
        for side in (-1, 1):
            turn = middle + a * math.radians(15.0)
            parts.append(bolt(on_ring(turn, side * 0.0232, 0.2708), on_ring(turn, 0, 1.0), 0.0042, 0.0028))
    return parts


def lathe(name, mat, rows, sides=HUB_SIDES, up=1):
    """Rows of (radius, height, wear) around Z. The last one is closed. up is -1
    for a piece that is seen from below."""
    verts, wear = [], []
    for r, z, worn in rows:
        for k in range(sides):
            a = math.tau * (k + 0.5) / sides
            verts.append((r * math.cos(a), r * math.sin(a), z))
            wear.append(worn)
    end = (len(rows) - 1) * sides
    return build(name, mat, verts, grid_faces(len(rows), sides, closed=True) + [tuple(end + k for k in range(sides))], wear, (0, 0, up))


def hub():
    """Where two rings cross. Points along Z."""
    parts = [
        lathe("Flange", "shell", [
            (0.0820, 0.2400, 0.0), (0.0885, 0.2460, 0.4), (0.0885, 0.2570, 1.0), (0.0845, 0.2612, 1.0),
            (0.0560, 0.2660, 0.6), (0.0550, 0.2600, 0.0), (0.0480, 0.2600, 0.0)]),
        lathe("Boss", "dark", [
            (0.0370, 0.2580, 0.0), (0.0370, 0.2735, 1.0), (0.0335, 0.2775, 1.0), (0.0190, 0.2795, 1.0), (0.0175, 0.2740, 0.0)]),
        lathe("Under", "dark", [(0.0800, 0.2420, 0.0), (0.0480, 0.2260, 0.8), (0.0300, 0.2230, 0.4)], 16, -1)]
    # A ring of light around the boss, and one in its middle.
    ring = []
    for r in (0.0555, 0.0365):
        ring += [(r * math.cos(math.tau * (k + 0.5) / HUB_SIDES), r * math.sin(math.tau * (k + 0.5) / HUB_SIDES), 0.2622) for k in range(HUB_SIDES)]
    parts.append(build("Light", "glow", ring, grid_faces(2, HUB_SIDES, closed=True), None, (0, 0, 1)))
    parts.append(build("Eye", "glow", [(0.0176 * math.cos(math.tau * k / 12), 0.0176 * math.sin(math.tau * k / 12), 0.2752) for k in range(12)], [tuple(range(12))], None, (0, 0, 1)))
    for k in range(3):
        # Three dark claws hold the boss across the light.
        a = math.tau * (k + 0.25) / 3
        turn = Matrix.Rotation(a, 3, "Z")
        points = [turn @ Vector(p) for p in (
            (0.030, -0.0055, 0.258), (0.062, -0.0055, 0.258), (0.062, 0.0055, 0.258), (0.030, 0.0055, 0.258),
            (0.030, -0.0040, 0.2715), (0.059, -0.0040, 0.2685), (0.059, 0.0040, 0.2685), (0.030, 0.0040, 0.2715))]
        parts.append(build("Claw", "dark", points, [(4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], [0.0] * 4 + [1.0] * 4, (0, 0, 1)))
    for k in range(4):
        # A dark seam between two bolts, right where a plate goes under.
        turn = Matrix.Rotation(math.tau * k / 4, 3, "Z")
        points = [turn @ Vector(p) for p in (
            (0.0600, -0.0110, 0.262), (0.0850, -0.0150, 0.258), (0.0850, 0.0150, 0.258), (0.0600, 0.0110, 0.262),
            (0.0620, -0.0095, 0.2668), (0.0825, -0.0130, 0.2634), (0.0825, 0.0130, 0.2634), (0.0620, 0.0095, 0.2668))]
        parts.append(build("Seam", "dark", points, [(4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], [0.0] * 4 + [1.0] * 4, (0, 0, 1)))
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        parts.append(bolt(Vector((0.0715 * math.cos(a), 0.0715 * math.sin(a), 0.2632)), Vector((0, 0, 1)), 0.0058, 0.0040))
    return parts


def turned_by(parts, turn):
    for part in parts:
        part.data.transform(turn.to_4x4())
    return parts


def cage():
    parts = []
    # Around X, around Y and around Z.
    for turn in (Matrix.Identity(3), Matrix.Rotation(math.pi / 2, 3, "Z"), Matrix.Rotation(math.pi / 2, 3, "Y")):
        for quarter in range(4):
            parts += turned_by(plate(), turn @ Matrix.Rotation(quarter * math.pi / 2, 3, "X"))
    for out in ((0, 0, 1), (0, 0, -1), (0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0)):
        parts += turned_by(hub(), Vector((0, 0, 1)).rotation_difference(Vector(out)).to_matrix() if out[2] != -1 else Matrix.Rotation(math.pi, 3, "X"))
    return join("Cage", parts)


def gimbal():
    """Two thin rings that cross, with small weights on them."""
    parts = []
    for i in range(2):
        r = GIMBAL_R + 0.012 * i
        ring = arc("Ring", "gimbal_brass" if i == 0 else "gimbal_dark", [(-0.0055, r - 0.004, 0.6), (-0.0055, r + 0.004, 1.0), (0.0055, r + 0.004, 1.0), (0.0055, r - 0.004, 0.6)],
                   0.0, math.tau, 40)
        weights = [box_on_ring("Weight", "gimbal_dark", math.tau * (k + 0.5) / 4, math.radians(4.0), 0.0085, r - 0.004, r + 0.0085) for k in range(4)]
        parts += turned_by([ring] + weights, Matrix.Rotation(math.radians(38 if i == 0 else -52), 3, "Y") @ Matrix.Rotation(math.radians(35), 3, "Z"))
    return join("Gimbal", parts)


def energy():
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=ENERGY_R)
    ball = bpy.context.object
    ball.name = "Energy"
    ball.data.materials.append(material("energy"))
    layer = ball.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for one in layer.data:
        one.color = (0.0, 1.0, 0.0, 1.0)
    return ball


def add_halo():
    """The soft light around it is a square that faces the camera. It is made in Godot."""
    path = os.path.join(ROOT, "models", "core.tscn")
    with open(path) as f:
        text = f.read()
    text = text.replace('[node name="CoreModel"', '\n'.join([
        '[ext_resource type="Material" path="res://models/materials/core_halo.tres" id="halo"]', '',
        '[sub_resource type="QuadMesh" id="square"]', 'material = ExtResource("halo")', 'size = Vector2(2, 2)', '',
        '[node name="CoreModel"']), 1).replace('id="shell"]\n\n[ext', 'id="shell"]\n[ext')
    text += '\n'.join(['', '[node name="Halo" type="MeshInstance3D" parent="." index="3"]', 'cast_shadow = 0',
                       'extra_cull_margin = 2.0', 'mesh = SubResource("square")', ''])
    with open(path, "w", newline="\n") as f:
        f.write(text)


reset()
parts = [cage(), gimbal(), energy()]
bake_openness(parts[:2], 0.05)
for part in parts:
    smooth(part, 60 if part.name == "Energy" else 26)
    part.data.color_attributes.active_color = part.data.color_attributes["Wear"]
save("core", parts)
write_scene("core", parts, prefix="core_", layer=1)
add_halo()
print("TOTAL", sum(len(p.data.loop_triangles) for p in parts), "triangles, furthest point",
      round(max(v.co.length for p in parts for v in p.data.vertices), 4))
