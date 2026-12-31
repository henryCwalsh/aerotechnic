"""The golden core: a ball with golden scrollwork and two thin wings.

A second look for the core of Core Run, next to core.py. The ball is made to the
same size, 0.28 m, because that is how it bounces. The wings are only for show
and move in core_wing.gdshader. Forwards is +Y, the wings are at -X and +X.
Vertex colour: red = worn edge, green = how open the surface is to light. On the
wings red is the way across a feather and blue the way along it.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

BALL_R = 0.2690
SCROLL = 0.0062
## Where a wing starts, and the way across it: up and a little back. The same
## numbers are in core_wing.gdshader.
ROOT_X, ROOT_Z = 0.262, 0.070
ACROSS = Vector((0.0, -0.64, 0.768))


def build(name, mat, verts, faces, colors):
    obj = mesh_object(name, verts, faces, mat)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        layer.data[loop.index].color = colors[loop.vertex_index]
    return obj


def outwards(obj):
    """Turns every face away from the middle of the ball."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for face in bm.faces:
        if face.normal.dot(face.calc_center_median()) < 0:
            face.normal_flip()
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def ball():
    bpy.ops.mesh.primitive_uv_sphere_add(segments=72, ring_count=36, radius=BALL_R)
    obj = bpy.context.object
    obj.name = "Ball"
    obj.data.materials.append(material("gold_deep"))
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for one in layer.data:
        one.color = (0.0, 1.0, 0.0, 1.0)
    return obj


def ribbon(points, widths, mat="gold", high=SCROLL):
    """A raised, rounded line on the ball through these directions."""
    verts, colors, n = [], [], len(points)
    profile = ((-1.0, -0.003, 0.0), (-0.62, high * 0.8, 0.9), (0.0, high, 1.0), (0.62, high * 0.8, 0.9), (1.0, -0.003, 0.0))
    for i, p in enumerate(points):
        way = (points[min(i + 1, n - 1)] - points[max(i - 1, 0)]).normalized()
        side = p.cross(way).normalized()
        for across, up, worn in profile:
            tip = 0.35 + 0.65 * min(1.0, widths[i] / 0.006)
            verts.append(p * (BALL_R + up * (tip if up > 0 else 1.0)) + side * across * widths[i])
            colors.append((worn, 1.0, 0.0, 1.0))
    return outwards(build("Scroll", mat, verts, grid_faces(n, len(profile)), colors))


def grid_faces(rows, columns):
    return [(i * columns + k, i * columns + k + 1, (i + 1) * columns + k + 1, (i + 1) * columns + k)
            for i in range(rows - 1) for k in range(columns - 1)]


def on_ball(middle, right, up, x, y):
    """A point of a flat drawing, wrapped around the ball. In radians."""
    far = math.hypot(x, y)
    if far < 1e-6:
        return middle.copy()
    way = (right * x + up * y) / far
    return middle * math.cos(far) + way * math.sin(far)


def curl(x, y, heading, long, turns, both=1, steps=64):
    """A line that rolls up at both ends, through (x, y) in its middle. both is 1
    for an S and -1 for a C."""
    def half(way):
        px, py, a, out = x, y, heading + (0.0 if way > 0 else math.pi), []
        bend = turns * math.tau * 3.2
        for i in range(steps // 2):
            t = (i + 0.5) / (steps // 2)
            a += bend * t ** 2.2 / (steps // 2) * (1 if way > 0 or both > 0 else -1)
            px += math.cos(a) * long / steps
            py += math.sin(a) * long / steps
            out.append((px, py))
        return out
    return half(-1)[::-1] + [(x, y)] + half(1)


def scrolls():
    """Eight panels of curling lines and leaves, each the mirror of its neighbours."""
    parts = []
    for k in range(4):
        for half in (1, -1):
            turn = math.tau * (k + 0.5) / 4
            lat = math.radians(36) * half
            middle = Vector((math.cos(lat) * math.cos(turn), math.cos(lat) * math.sin(turn), math.sin(lat)))
            east = Vector((-math.sin(turn), math.cos(turn), 0.0))
            right, up = east * (1 if k % 2 == 0 else -1), middle.cross(east) * half

            def line(pts, wide):
                n = len(pts)
                parts.append(ribbon([on_ball(middle, right, up, x, y) for x, y in pts],
                                    [max(0.0013, wide * math.sin(math.pi * i / (n - 1)) ** 0.45) for i in range(n)]))

            line(curl(-0.02, 0.02, math.radians(48), 1.75, 1.15), 0.0066)
            line(curl(0.30, -0.27, math.radians(12), 1.15, 1.0, -1), 0.0050)
            line(curl(-0.26, 0.30, math.radians(20), 0.95, 0.95), 0.0046)
            for x, y, a, long in ((-0.05, -0.12, -2.0, 0.22), (0.05, 0.12, 2.2, 0.20), (0.47, 0.06, 1.3, 0.20), (-0.50, -0.03, 2.0, 0.18)):
                pts = [(x + long * t * math.cos(a + 0.9 * t), y + long * t * math.sin(a + 0.9 * t)) for t in [i / 10 for i in range(11)]]
                parts.append(ribbon([on_ball(middle, right, up, *one) for one in pts], [0.0012 + 0.0100 * math.sin(math.pi * i / 10) ** 0.8 for i in range(11)]))
    return parts


def band():
    """The seam around the middle: two raised rims with a line of light."""
    parts, sides = [], 96
    around = lambda lat: [Vector((math.cos(a) * math.cos(lat), math.sin(a) * math.cos(lat), math.sin(lat)))
                          for a in [math.tau * i / sides for i in range(sides + 1)]]
    for lat in (0.040, -0.040):
        parts.append(ribbon(around(lat), [0.0062] * (sides + 1), high=0.0100))
    parts.append(ribbon(around(0.0), [0.0062] * (sides + 1), "glow", 0.0022))
    for half in (1, -1):
        # A collar around each pole with a jewel of light in it.
        lat = half * math.radians(76)
        parts.append(ribbon(around(lat), [0.0050] * (sides + 1), high=0.0075))
        parts.append(ribbon(around(half * math.radians(82.5)), [0.0085] * (sides + 1), "glow", 0.0018))
    return parts


def turned_on(way, rows, mat, sides=28):
    """Rows of (radius, distance from the middle, wear) around a direction."""
    turn = Vector((0, 0, 1)).rotation_difference(way)
    verts, colors = [], []
    for r, z, worn in rows:
        for k in range(sides + 1):
            a = math.tau * k / sides
            verts.append(turn @ Vector((r * math.cos(a), r * math.sin(a), z)))
            colors.append((worn, 1.0, 0.0, 1.0))
    obj = outwards(build("Joint", mat, verts, grid_faces(len(rows), sides + 1), colors))
    return obj


def joints():
    """The socket a wing comes out of."""
    parts = []
    for side in (-1, 1):
        way = Vector((side * ROOT_X, 0.0, ROOT_Z)).normalized()
        parts.append(turned_on(way, [(0.044, 0.262, 0.0), (0.043, 0.2735, 1.0), (0.037, 0.2765, 1.0), (0.031, 0.2735, 0.8), (0.029, 0.266, 0.0)], "gold"))
        parts.append(turned_on(way, [(0.029, 0.268, 0.0), (0.018, 0.2775, 0.8), (0.010, 0.2795, 1.0), (0.0001, 0.2800, 1.0)], "gold_deep"))
    return parts


def wing(side):
    """Long thin feathers that fan out from a bent golden arm."""
    parts = []
    lift = Vector((0, 0.768, 0.64))  # Straight away from the wing.
    at = lambda s, h, off=0.0: Vector((side * (ROOT_X + s), 0, ROOT_Z)) + ACROSS * h + lift * off
    arm = lambda t: (0.235 * t, 0.135 * math.sin(t * 1.75))
    count = 10
    for f in range(count):
        t = f / (count - 1)
        s0, h0 = arm(0.10 + 0.90 * t)
        a = math.radians(-30 + 54 * t)
        long = 0.23 + 0.165 * math.sin(math.pi * (0.18 + 0.50 * t))
        wide = 0.0215 + 0.007 * t
        verts, colors, steps = [], [], 14
        for i in range(steps + 1):
            u = i / steps
            turn = a - 0.24 * u * u  # The tips bend back down.
            s, h = s0 + long * u * math.cos(turn), h0 + long * u * math.sin(turn)
            size = wide * (0.40 + 0.60 * math.sin(math.pi * min(1.0, 0.12 + u * 0.75))) * math.sqrt(max(0.0, 1.0 - u ** 5))
            for across in (-1.0, 0.0, 1.0):
                verts.append(at(s - math.sin(turn) * across * size, h + math.cos(turn) * across * size, 0.0022 * f + (0.0022 if across == 0 else 0.0)))
                colors.append((across * 0.5 + 0.5, 1.0, u, 1.0))
        parts.append(build("Feather", "wing", verts, grid_faces(steps + 1, 3), colors))
    # The arm along the front edge, a thin round rod.
    verts, colors, steps, sides = [], [], 18, 8
    for i in range(steps + 1):
        t = i / steps
        s, h = arm(t)
        s2, h2 = arm(t + 0.01)
        n = Vector((-(h2 - h), s2 - s)).normalized()
        r = 0.0100 * (1.0 - 0.72 * t)
        for k in range(sides + 1):
            b = math.tau * k / sides
            verts.append(at(s + n.x * r * math.cos(b), h + n.y * r * math.cos(b), 0.010 + r * math.sin(b)))
            colors.append((0.5, 1.0, 0.0, 1.0))
    parts.append(build("Arm", "wing_arm", verts, grid_faces(steps + 1, sides + 1), colors))
    return parts


def add_halo():
    """The soft light around it is a square that faces the camera. It is made in Godot."""
    path = os.path.join(ROOT, "models", "snitch.tscn")
    with open(path) as f:
        text = f.read()
    text = text.replace('\n[node name="SnitchModel"', '\n'.join([
        '[ext_resource type="Material" path="res://models/materials/core_halo.tres" id="halo"]', '',
        '[sub_resource type="QuadMesh" id="square"]', 'material = ExtResource("halo")', 'size = Vector2(2, 2)', '',
        '[node name="SnitchModel"']), 1)
    text += '\n'.join(['', '[node name="Halo" type="MeshInstance3D" parent="." index="2"]', 'cast_shadow = 0',
                       'extra_cull_margin = 2.0', 'mesh = SubResource("square")', ''])
    with open(path, "w", newline="\n") as f:
        f.write(text)


reset()
body = join("Ball", [ball()] + scrolls() + band() + joints())
wings = join("Wings", wing(-1) + wing(1))
bake_openness([body], 0.03)
for part in (body, wings):
    smooth(part, 50)
    part.data.color_attributes.active_color = part.data.color_attributes["Wear"]
save("snitch", [body, wings])
write_scene("snitch", [body, wings], prefix="core_", layer=1)
add_halo()
print("TOTAL", sum(len(p.data.loop_triangles) for p in (body, wings)), "triangles, ball",
      round(max(v.co.length for v in body.data.vertices), 4), "wing tip", round(max(abs(v.co.x) for v in wings.data.vertices), 3))
