"""Forged throwing star: four swept leaf blades with ground edges around a hole.
12 cm from tip to tip, 5 mm thick.

    blender -b --factory-startup -P art/shuriken.py

It lies flat in Blender's XY plane with the origin in the middle of the hole and
spins around +Z, which is Godot's +Y. One blade points forward (Godot -Z). It
turns anticlockwise seen from above (+Y), so that the swept tips lead.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

# Millimetres, one blade along +X and its upper flank. The other flank mirrors it.
NOTCH = (15.6, 15.6)
BELLY = (37.0, 12.6)
TIP = (60.5, 0.0)
GRIND = 6.0  # How far the ground edge reaches in.
HONE = 0.55  # The last, steeper bit of it.
HONE_HIGH, GRIND_HIGH, HUB_HIGH = 0.26, 1.80, 2.50
HOLE = 8.0
RIM = 0.9
SWEEP = math.radians(9.0)
PICTURE = 126.0  # Side of the texture in mm.


def bezier(a, b, c, d, count):
    t = np.linspace(0, 1, count)[:, None]
    a, b, c, d = (np.array(p, float) for p in (a, b, c, d))
    return (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * d


def flank(count):
    """The edge from the notch to the tip."""
    low = bezier(NOTCH, (NOTCH[0] + 5.6, NOTCH[1] - 5.6), (BELLY[0] - 12, BELLY[1] - 0.5), BELLY, count)
    high = bezier(BELLY, (BELLY[0] + 9, BELLY[1] + 0.15), (TIP[0] - 8, 4.4), TIP, count)
    return np.vstack([low, high[1:]])


def sweep(p, way=1.0):
    """Bends the blades, more towards the tips."""
    r = np.hypot(p[..., 0], p[..., 1])
    angle = way * SWEEP * np.clip((r - 20) / 40, 0, 1.2) ** 1.6
    c, s = np.cos(angle), np.sin(angle)
    return np.stack([p[..., 0] * c - p[..., 1] * s, p[..., 0] * s + p[..., 1] * c], axis=-1)


def grind_high(w):
    """Half the thickness this far in from the edge. A little hollow."""
    if w < HONE:
        return HONE_HIGH * w / HONE
    t = (w - HONE) / (GRIND - HONE)
    return HONE_HIGH + (GRIND_HIGH - HONE_HIGH) * (t - 0.10 * math.sin(math.pi * t))


def facets(steps):
    """Quads of the upper face of half a blade, as points, and which kind each is."""
    edge = flank(steps)
    way = np.gradient(edge, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    inward = np.column_stack([way[:, 1], -way[:, 0]])
    inward[0] = -np.array([1, 1]) / math.sqrt(2)
    depth = np.full(len(edge), GRIND)
    meets = edge[:, 1] / np.maximum(-inward[:, 1], 1e-6)
    depth = np.minimum(depth, meets)
    ridge = depth < GRIND - 1e-6
    split = int(np.argmax(ridge))  # The first column whose ground faces meet.
    columns, kinds = [], []
    for i, (e, n, w) in enumerate(zip(edge, inward, depth)):
        ws = [0.0, min(HONE, w * 0.5)] + [HONE + (w - HONE) * k / 3 if w > HONE * 2 else w * (0.5 + k / 6) for k in range(1, 4)]
        columns.append([(*(e + n * x), grind_high(x)) for x in ws])
        if i >= split:
            columns[-1][-1] = (columns[-1][-1][0], 0.0, columns[-1][-1][2])
    quads = []
    for a, b in zip(columns, columns[1:]):
        for k in range(len(a) - 1):
            quads.append(("hone" if k == 0 else "ground", (a[k], b[k], b[k + 1], a[k + 1])))
    # The dark body, from the ground line in to the hole.
    inner = columns[:split + 1]
    body = []
    for i, column in enumerate(inner):
        share = (i / split) ** 0.8
        angle = math.radians(45) * (1 - share)
        g = np.array(column[-1][:2])
        h = np.array((math.cos(angle), math.sin(angle)))
        low = column[-1][2]
        rows = [(*(g + (h * (HOLE + RIM) - g) * t), low + (HUB_HIGH - low) * step(0, 0.75, t)) for t in np.linspace(0, 1, 7)]
        for k in range(1, 5):  # Rounded into the hole.
            a = math.pi / 2 * k / 4
            rows.append((*(h * (HOLE + RIM - RIM * math.sin(a))), HUB_HIGH - RIM * (1 - math.cos(a))))
        rows.append((*(h * HOLE), 0.0))
        body.append(rows)
    for a, b in zip(body, body[1:]):
        for k in range(len(a) - 1):
            quads.append(("body" if k < 6 else "hole", (a[k], b[k], b[k + 1], a[k + 1])))
    return quads


def star(steps):
    verts, faces, kinds = [], [], []
    quads = facets(steps)
    for turn in range(4):
        c, s = [(1, 0), (0, 1), (-1, 0), (0, -1)][turn]
        for flip in (1, -1):
            for up in (1, -1):
                for kind, quad in quads:
                    base = len(verts)
                    for x, y, z in quad:
                        (x, y) = sweep(np.array([x, y * flip]))
                        verts.append((x * c - y * s, x * s + y * c, z * up))
                    order = (3, 2, 1, 0) if flip * up > 0 else (0, 1, 2, 3)
                    faces.append(tuple(base + k for k in order))
                    kinds.append(kind)
    # +X above is forward, +Y, in the game.
    verts = [(-y / 1000, x / 1000, z / 1000) for x, y, z in verts]
    mesh = bpy.data.meshes.new("Star")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material("steel"))
    obj = link(bpy.data.objects.new("Star", mesh))
    names = ["hone", "ground", "body", "hole"]
    mesh.attributes.new("kind", "INT", "FACE").data.foreach_set("value", [names.index(k) for k in kinds])
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=2e-6)
    kind = bm.faces.layers.int["kind"]
    for face in bm.faces:
        face.smooth = True
    open_edges = 0
    for edge in bm.edges:
        open_edges += len(edge.link_faces) != 2
        kinds = {f[kind] for f in edge.link_faces}
        edge.smooth = len(kinds) == 1 or kinds == {2, 3}
        if edge.calc_face_angle(0) > math.radians(16):
            edge.smooth = kinds in ({3}, {2, 3})
    print("open edges", open_edges)
    uv = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co * 1000
            loop[uv].uv = (co.x / PICTURE + 0.5, co.y / PICTURE + 0.5)
    bm.to_mesh(mesh)
    bm.free()
    mesh.attributes.remove(mesh.attributes["kind"])
    return obj


def scratches(size, count, longest):
    """Thin straight marks from 0 to 1."""
    out = np.zeros((size, size))
    for _ in range(count):
        x, y = RNG.random(2) * size
        a = RNG.random() * math.pi
        length = longest * size * RNG.random() ** 2 + 6
        t = np.arange(0, length, 0.5)
        bend = (RNG.random() - 0.5) * 0.5 / length
        xs = (x + np.cos(a + bend * t) * t).astype(int) % size
        ys = (y + np.sin(a + bend * t) * t).astype(int) % size
        out[ys, xs] = np.maximum(out[ys, xs], np.sin(np.pi * t / length) * (0.35 + 0.65 * RNG.random()))
    return out


def textures(size=1024):
    line = (np.arange(size) + 0.5) / size * PICTURE - PICTURE / 2
    gx, gy = np.meshgrid(line, line)
    # Back to the straight blade along +X that the shape was drawn as.
    x, y = gy, -gx
    turn = np.round(np.arctan2(*reversed(tuple(sweep(np.stack([x, y], -1), -1).transpose(2, 0, 1)))) / (math.pi / 2)).astype(int)
    c, s = np.cos(turn * math.pi / 2), np.sin(turn * math.pi / 2)
    p = sweep(np.stack([x * c + y * s, -x * s + y * c], -1), -1)
    p[..., 1] = np.abs(p[..., 1])
    edge = flank(110)
    length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))])
    depth, along = np.full((size, size), 1e9), np.zeros((size, size))
    for (a, b), start in zip(zip(edge, edge[1:]), length):
        way = b - a
        far = np.linalg.norm(way)
        t = np.clip(((p - a) @ way) / far ** 2, 0, 1)
        d = np.linalg.norm(p - a - t[..., None] * way, axis=-1)
        near = d < depth
        depth[near], along[near] = d[near], (start + t * far)[near]
    ridge = p[..., 1]  # Distance from the middle line of the blade.
    r = np.hypot(gx, gy)

    broad, spots, fine = noise(size, size, 7, 7, 5), noise(size, size, 44, 44, 4), noise(size, size, 300, 300, 2)
    ragged = (noise(size, size, 60, 60, 4) - 0.5)
    ground = 1 - step(GRIND - 0.16, GRIND + 0.10, depth + ragged * 0.55)
    # Lines left by the wheel, across the edge.
    key = along + 0.10 * depth + turn * 97 + (gx > 0) * 41 + 300
    wheel = np.interp(key.ravel() * 9.0, np.arange(9000), RNG.random(9000)).reshape(size, size)
    wheel = 0.55 * wheel + 0.45 * np.interp(key.ravel() * 3.7, np.arange(9000), RNG.random(9000)).reshape(size, size)
    honed = 1 - step(HONE - 0.08, HONE + 0.08, depth)
    marks = np.clip(scratches(size, 190, 0.16) + 0.6 * scratches(size, 500, 0.04), 0, 1)
    # Dark scale from the fire, rubbed through where hands and walls touch it.
    line_wear = np.exp(-np.maximum(depth - GRIND, 0) / 0.55) * (1 - ground)
    rim_wear = np.exp(-np.maximum(r - HOLE - RIM * 0.7, 0) / 0.65)
    rubbed = np.clip(line_wear * (0.25 + 1.5 * spots * broad) + rim_wear * (0.35 + 1.1 * spots), 0, 1)
    rubbed = np.maximum(rubbed, step(0.62, 0.74, spots * 0.6 + broad * 0.4 + 0.04 * fine) * 0.35)
    rubbed = np.maximum(rubbed, marks * 0.55) * (1 - ground)
    # A cut ring around the hub, and a small notch towards each blade.
    ring = np.exp(-((r - 13.2) / 0.34) ** 2)
    tick = np.exp(-(ridge / 0.34) ** 2) * step(14.6, 14.9, p[..., 0]) * (1 - step(20.2, 21.6, p[..., 0]))
    cut_in = np.clip(ring + tick, 0, 1) * (1 - ground)

    scale = 0.215 + (broad - 0.5) * 0.10 + (spots - 0.5) * 0.10 + (fine - 0.5) * 0.03
    steel = 0.80 + (wheel - 0.5) * 0.04 + (broad - 0.5) * 0.10 - step(3.8, GRIND, depth) * 0.05 + honed * 0.12
    tone = scale * (1 - rubbed) + 0.60 * rubbed
    tone = tone * (1 - 0.62 * cut_in)
    tone = tone * (1 - ground) + steel * ground
    warm = (1 - ground) * (1 - rubbed)
    albedo = np.stack([tone * (1 + 0.035 * warm), tone * (1 - 0.005 * warm), tone * (1.01 - 0.035 * warm)], axis=-1)
    rough = 0.53 + (spots - 0.5) * 0.26 + (fine - 0.5) * 0.10 - rubbed * 0.18 + cut_in * 0.2
    rough = rough * (1 - ground) + (0.25 + (wheel - 0.5) * 0.07 + (broad - 0.5) * 0.16 + marks * 0.10 - honed * 0.08) * ground
    metal = 0.86 + 0.14 * np.maximum(rubbed, ground)
    hammered = noise(size, size, 17, 17, 1)
    height = (hammered * 5.0 + spots * 1.7 + fine * 0.18 - marks * 0.25) * (1 - ground) - cut_in * 2.6
    height = height + (wheel * 0.13 - marks * 0.20) * ground
    write_png("shuriken_albedo", albedo)
    write_png("shuriken_orm", orm(1 - 0.55 * cut_in, rough, metal))
    write_png("shuriken_normal", normal_map(height, 0.8))


reset()
made = [star(13)]
save("shuriken", made)
write_scene("shuriken", made, "shuriken_")
if "--no-textures" not in sys.argv:
    textures()
