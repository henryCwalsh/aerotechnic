"""Gloved arms: one skinned mesh per side, and how each hand holds each weapon.

    blender -b --factory-startup -P art/arms.py            everything
    ... -P art/arms.py -- --no-textures                    keep the textures

Writes models/arms.glb and models/arm_poses/*.tres. Run it again after changing
the shape of a grip or handle, so the fingers close on the new surface.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

import grips
import hand as H
from common import ROOT, link, material, reset, write_png

CELL = 1.5
CUFF = -36.0
# For the sniper rifle the right hand is the one on the bolt knob; on the pistol
# grip it is the rifle's.
GRIPS = ("katana", "rifle", "sniper")
# The left hand has nothing to do with these.
RIGHT_GRIPS = ("pen", "butterfly")
# What the left hand holds during a reload, how it aims the launcher, and a ledge.
LEFT_GRIPS = ("magazine", "bolt", "shell", "fist", "ledge")
# Where the open knife's handles hang, see player/view/pen_view.gd.
KNIFE_PARTS = {"Handle": (0, 0.0083, 0.048), "Swinging": (0, -0.0083, 0.048)}
MIRROR = np.diag([-1.0, 1, 1, 1])
# Blender axes to Godot axes.
GODOT = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1.0]])


def smax(a, b, k):
    return -H.smin(-a, -b, k)


# --- Parts, each its own closed surface ---

def glove(p, rest):
    hem = 1.3 * np.exp(-((p[:, 1] - CUFF - 2.5) / 2.2) ** 4)
    return smax(H.hand(p, rest) - hem, CUFF - p[:, 1], 1.2)


def skin(p):
    return np.maximum(np.maximum(H.palm(p) + 1.4, p[:, 1] + 20), -190 - p[:, 1])


def strap(p):
    band = np.abs(p[:, 1] + 17) - 9
    # The end of the strap lies on the back of the wrist as a second layer.
    tab = np.maximum(np.maximum(np.abs(p[:, 0] - 4) - 15, np.abs(p[:, 1] + 17) - 8), -p[:, 2])
    d = H.palm(p)
    return np.minimum(smax(d - 1.7, band, 1.0), smax(d - 3.1, tab, 1.0))


def guard(p, rest):
    """Moulded pads over the knuckles, joined by a thinner plate."""
    region = None
    for f in H.FINGERS:
        base = np.array(H.SHAPE[f][0], float)
        r = H.SHAPE[f][2][0]
        pad = H.ellipsoid(p, base + (0, -13, r * 0.9), (r * 0.95, 19, 8))
        region = pad if region is None else H.smin(region, pad, 9)
    return smax(H.palm(p) - 3.0, region, 1.6)


def finger_pad(p, rest, f):
    m = rest[f + "_1"]
    q = (p - m[:3, 3]) @ m[:3, :3]
    r = H.SHAPE[f][2][0]
    length = H.SHAPE[f][1][0]
    region = H.ellipsoid(q, (0, length * 0.55, r * 0.95), (r * 0.62, length * 0.27, 6))
    return smax(H.finger(p, f, rest) - 2.0, region, 1.4)


def sleeve(p):
    y = p[:, 1]
    angle = np.arctan2(p[:, 2], p[:, 0])
    fold = 1.5 * np.sin(y * 0.16 + 1.8 * np.sin(angle + 0.6)) + 0.9 * np.sin(y * 0.31 + 3 * angle)
    loose = 6.0 + fold * H.ramp(-186, -205, y)
    # Rolled up twice, so the edge is thick.
    roll = 3.2 * np.sqrt(np.clip(1 - ((y + 172) / 11) ** 2, 0, 1))
    roll += 2.4 * np.sqrt(np.clip(1 - ((y + 187) / 9) ** 2, 0, 1))
    return smax(H.forearm(p) - loose - roll, np.maximum(y + 161, -480 - y), 2.5)


def build_parts():
    rest = H.bones(H.rest_pose())
    fields = [
        ("arm_skin", lambda p: skin(p), (-56, -196, -52), (56, -14, 52), 1.9),
        ("arm_glove", lambda p: glove(p, rest), (-88, -44, -76), (80, 206, 44), CELL),
        ("arm_strap", strap, (-46, -34, -38), (46, 0, 38), 1.0),
        ("arm_guard", lambda p: guard(p, rest), (-46, 50, -4), (50, 104, 32), 1.0),
        ("arm_sleeve", sleeve, (-68, -488, -66), (68, -152, 66), 2.6),
    ]
    for f in H.FINGERS:
        c = (rest[f + "_1"] @ np.array([0, 25, 8, 1]))[:3]
        fields.append(("arm_guard", lambda p, f=f: finger_pad(p, rest, f), c - 24, c + 24, 0.9))
    verts, faces, names, normals, rigid = [], [], [], [], []
    count = 0
    for i, (name, field, lo, hi, cell) in enumerate(fields):
        v, f = H.surface(field, lo, hi, cell)
        n = H.gradient(field, v)
        verts.append(v)
        faces.append(f + count)
        normals.append(n)
        names += [name] * len(f)
        count += len(v)
        rigid += [{3: "hand"}.get(i, H.FINGERS[i - 5] + "_1" if i >= 5 else "")] * len(v)
        print("SURFACE", name, len(v))
    return rest, np.concatenate(verts), np.concatenate(faces), names, np.concatenate(normals), np.array(rigid)


# --- Skin, grips and the shape fix for each grip ---

def skin_weights(verts, rigid, rest):
    w = H.weights(verts, rest)
    for name in set(rigid) - {""}:
        w[rigid == name] = np.eye(len(H.BONES))[H.BONES.index(name)]
    low = verts[:, 1] < -40
    w[low] = np.eye(len(H.BONES))[0]
    # The game engine blends four bones at most.
    small = np.sort(w, axis=1)[:, -4][:, None]
    w = np.where(w >= small, w, 0)
    w[w < 0.004] = 0
    return w / w.sum(1, keepdims=True)


def neighbours(faces, count):
    edges = np.concatenate([faces[:, [i, (i + 1) % 4]] for i in range(4)])
    edges = np.concatenate([edges, edges[:, ::-1]])
    total = np.bincount(edges[:, 0], minlength=count)
    return edges, np.maximum(total, 1)


def soften(values, links, rounds):
    edges, total = links
    for _ in range(rounds):
        average = np.stack([np.bincount(edges[:, 0], values[edges[:, 1], i], len(values)) for i in range(3)], 1)
        values = values * 0.5 + average / total[:, None] * 0.5
    return values


def corrected(posed, mixed, w, m, bones, solids, faces, is_glove, links):
    """Rest-space offsets that give bent fingers their full shape back and
    press the glove flat against the weapon instead of into it."""
    inv = np.linalg.inv(m)
    local = posed @ inv[:3, :3].T + inv[:3, 3]
    owner = np.array([n.split("_")[0] for n in H.BONES])[w.argmax(1)]
    wanted = local.copy()
    for part in H.FINGERS + ("hand", "thumb"):
        chosen = is_glove & (owner == part) & (w[:, 0] < 0.02)
        if not chosen.any():
            continue
        if part in H.FINGERS:
            field = lambda p: H.smin(H.palm(p), H.finger(p, part, bones), 6)
        else:
            field = lambda p: H.smin(H.palm(p), H.finger(p, "thumb", bones), 15)
        q = local[chosen]
        for _ in range(5):
            q = q - H.gradient(field, q) * np.clip(field(q), -1.5, 1.5)[:, None] * 0.8
        wanted[chosen] = q
    offset = wanted - local
    size = np.linalg.norm(offset, axis=1, keepdims=True)
    offset *= np.minimum(1, 5.0 / np.maximum(size, 1e-6))
    offset = soften(offset, links, 3) * is_glove[:, None]
    target = (local + offset) @ m[:3, :3].T + m[:3, 3]
    pushed, deepest = 0, 0.0
    for i in np.flatnonzero(is_glove):
        for solid in solids:
            p = Vector(target[i])
            where, normal, _, distance = solid.tree.find_nearest(p)
            if distance < 9 and solid.inside(p):
                target[i] = np.array(where + normal * 0.25)
                pushed += 1
                deepest = max(deepest, distance)
    print("PRESSED", pushed, "points, deepest %.1f mm" % deepest)
    return np.linalg.solve(mixed[:, :3, :3], (target - posed)[..., None])[..., 0]


def carried(verts, offsets, is_glove, rigid):
    """Pads and strap follow the glove right under them."""
    ids = np.flatnonzero(is_glove)
    tree = KDTree(len(ids))
    for i in ids:
        tree.insert(verts[i], int(i))
    tree.balance()
    out = offsets.copy()
    for name in set(rigid) - {""}:
        mine = np.flatnonzero(rigid == name)
        moves = np.array([offsets[tree.find(verts[i])[1]] for i in mine])
        out[mine] = moves
    return out


# --- Output ---

def rounded(values):
    return ", ".join("%.6g" % v for v in values)


def write_pose(name, side, m, rest, bones, variations):
    """Turns are how far each bone rotates from rest, in the axes of the arm model.
    variations are other finger poses of the same grip."""
    flip = MIRROR if side == "left" else np.eye(4)
    to_godot = GODOT @ flip
    place = to_godot @ m @ np.linalg.inv(to_godot)
    b = place[:3, :3]
    lines = ['[gd_resource type="Resource" script_class="ArmPose" format=3]', "",
             '[ext_resource type="Script" path="res://player/view/arm_pose.gd" id="1"]', "", "[resource]",
             'script = ExtResource("1")',
             "hand = Transform3D(%s, %s)" % (rounded(b.ravel()), rounded(place[:3, 3] / 1000))]
    for title, shown in {"turns": bones, **{k: H.bones(v) for k, v in variations.items()}}.items():
        rows = []
        for bone in H.BONES[2:]:
            change = to_godot @ shown[bone] @ np.linalg.inv(rest[bone]) @ np.linalg.inv(to_godot)
            q = Matrix(change[:3, :3].tolist()).to_quaternion()
            rows.append('"%s": Quaternion(%s)' % (bone, rounded((q.x, q.y, q.z, q.w))))
        lines += [title + " = {", ",\n".join(rows), "}"]
    lines.append("")
    folder = os.path.join(ROOT, "models", "arm_poses")
    os.makedirs(folder, exist_ok=True)
    with open(os.path.join(folder, f"{name}_{side}.tres"), "w", newline="\n") as f:
        f.write("\n".join(lines))


def make_arm(side, parts, w, side_value, light, shapes):
    rest, verts, faces, names, normals, _ = parts
    flip = np.array([-1.0, 1, 1]) if side == "left" else np.ones(3)
    title = side.capitalize()
    mesh = bpy.data.meshes.new(title + "Arm")
    order = faces[:, ::-1] if side == "left" else faces
    mesh.from_pydata((verts * flip / 1000).tolist(), [], order.tolist())
    used = sorted(set(names))
    for n in used:
        mesh.materials.append(material(n))
    mesh.polygons.foreach_set("material_index", [used.index(n) for n in names])
    mesh.polygons.foreach_set("use_smooth", [True] * len(faces))
    # The materials paint by the place on the resting right hand, in decimetres.
    corner = order.ravel()
    for layer, values in (("Place", verts[:, :2]), ("PlaceZ", np.column_stack([verts[:, 2], side_value]))):
        mesh.uv_layers.new(name=layer).data.foreach_set("uv", (values / 100)[corner].ravel())
    color = mesh.color_attributes.new("Rest", "FLOAT_COLOR", "POINT")
    color.data.foreach_set("color", np.column_stack([normals * 0.5 + 0.5, light]).ravel())
    mesh.update()
    obj = link(bpy.data.objects.new(title + "Arm", mesh))
    for i, bone in enumerate(H.BONES):
        group = obj.vertex_groups.new(name=bone)
        for v in np.flatnonzero(w[:, i]):
            group.add([int(v)], float(w[v, i]), "REPLACE")
    obj.shape_key_add(name="Basis")
    for name, offsets in shapes.items():
        key = obj.shape_key_add(name=name)
        key.data.foreach_set("co", ((verts + offsets) * flip / 1000).ravel())
        key.value = 0

    rig = link(bpy.data.objects.new(title + "Rig", bpy.data.armatures.new(title + "Rig")))
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    ends = {name: (a, b) for name, a, b, _, _ in H.segments(rest)}
    ends["hand"] = (np.zeros(3), np.array([0, 60.0, 0]))
    ends["wrist"] = (np.zeros(3), np.array([0, -200.0, 0]))
    for bone in ("hand", "wrist") + H.BONES[2:]:
        e = rig.data.edit_bones.new(bone)
        e.head, e.tail = (Vector(p * flip / 1000) for p in ends[bone])
        stem, _, number = bone.partition("_")
        if bone != "hand":
            e.parent = made[f"{stem}_{int(number) - 1}" if number in ("2", "3") else "hand"]
        made[bone] = e
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.parent = rig
    obj.modifiers.new("Rig", "ARMATURE").object = rig
    return rig, obj


def weapon_parts(name):
    if name in grips.SOURCES:
        if grips.SOURCES[name] is None:
            return []
        name, wanted_parts = grips.SOURCES[name]
        return [o for o in weapon_parts(name) if o.name.split(".")[0] in wanted_parts]
    with bpy.data.libraries.load(os.path.join(ROOT, "art", name + ".blend")) as (source, wanted):
        wanted.objects = source.objects
    parts = [o for o in wanted.objects if o.type == "MESH" and o.name != "Case"]
    if name == "butterfly":
        parts = [o for o in parts if o.name.split(".")[0] in KNIFE_PARTS]
        for o in parts:
            o.data.transform(Matrix.Translation(KNIFE_PARTS[o.name.split(".")[0]]))
    return parts


# --- Textures. All repeat without a seam. ---

def ripples(n, size, spread=0.6, stretch=1.0, seed=1):
    """Repeating noise with features about size pixels wide, from 0 to 1."""
    rng = np.random.default_rng(seed)
    fy, fx = np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n), indexing="ij")
    f = np.hypot(fx * stretch, fy) * size
    band = np.exp(-(np.log(np.maximum(f, 1e-6)) / spread) ** 2)
    out = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * band).real
    return np.clip(0.5 + out / out.std() * 0.17, 0, 1)


def patches(n, cells, seed, jitter=0.9):
    """Distance to the border between random patches, and a value per patch."""
    rng = np.random.default_rng(seed)
    offset = 0.5 + (rng.random((cells, cells, 2)) - 0.5) * jitter
    tone = rng.random((cells, cells))
    y, x = np.meshgrid(np.arange(n) * cells / n, np.arange(n) * cells / n, indexing="ij")
    cy, cx = y.astype(int), x.astype(int)
    first, second, value = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            gy, gx = (cy + dy) % cells, (cx + dx) % cells
            d = np.hypot(cy + dy + offset[gy, gx, 0] - y, cx + dx + offset[gy, gx, 1] - x)
            closer = d < first
            second = np.where(closer, first, np.minimum(second, d))
            value = np.where(closer, tone[gy, gx], value)
            first = np.where(closer, d, first)
    return second - first, value


def textures():
    n = 1024
    # Red is height, green is broad colour change, blue is fine colour change.
    lines, tone = patches(n, 56, 3)
    fine, _ = patches(n, 120, 4)
    pores = H.ramp(0.80, 0.93, ripples(n, 9, 0.35, seed=5))
    height = 0.55 * H.ramp(0, 0.30, lines) + 0.3 * H.ramp(0, 0.35, fine) + 0.15 * tone - 0.35 * pores
    write_png("arm_skin", np.stack([height, ripples(n, 330, 0.7, seed=6), 0.6 * ripples(n, 40, 0.8, seed=7) + 0.4 * (1 - pores)], -1))
    # Close knit: rows of small slanted loops.
    v, u = np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij")
    k = 64 * 2 * np.pi
    loop = np.abs(np.sin(u * k * 0.5)) ** 0.6 * (0.55 + 0.45 * np.cos(v * k + 1.9 * np.abs(((u * 64) % 1) * 2 - 1) * np.pi))
    write_png("arm_knit", np.stack([loop * 0.9 + 0.1 * ripples(n, 5, seed=8), ripples(n, 300, 0.8, seed=9), ripples(n, 7, 0.6, seed=10)], -1))
    grain, tone = patches(n, 44, 11)
    write_png("arm_leather", np.stack([
        0.75 * H.ramp(0, 0.38, grain) + 0.15 * tone + 0.1 * ripples(n, 12, seed=12),
        ripples(n, 300, 0.8, seed=13), 0.5 * tone + 0.5 * ripples(n, 30, seed=14)], -1))
    # Twill for the sleeve: diagonal threads.
    twill = 0.5 + 0.5 * np.sin((u + v) * 72 * 2 * np.pi)
    thread = 0.5 + 0.5 * np.sin((u - v) * 144 * 2 * np.pi)
    write_png("arm_twill", np.stack([twill * (0.7 + 0.3 * thread), ripples(n, 260, 0.8, seed=15), ripples(n, 6, 0.7, 3.0, seed=16)], -1))


def main():
    reset()
    parts = build_parts()
    rest, verts, faces, names, normals, rigid = parts
    w = skin_weights(verts, rigid, rest)
    full_rest = {"wrist": np.eye(4), "hand": np.eye(4), **rest}
    # How far each point is towards the back of its own finger, for the seams.
    side_value = sum(w[:, i] * ((verts - full_rest[b][:3, 3]) @ full_rest[b][:3, 2] + (4 if i < 2 else 0))
                     for i, b in enumerate(H.BONES))
    is_glove = np.zeros(len(verts), bool)
    is_glove[np.unique(faces[np.array([n == "arm_glove" for n in names])])] = True
    probe = lambda reach: np.clip(H.hand(verts + normals * reach, rest) / reach, 0, 1)
    light = np.where(verts[:, 1] > -30, 0.25 + 0.75 * probe(7.0), 1.0)
    links = neighbours(faces, len(verts))
    weapons = {name: weapon_parts(name) for name in GRIPS + RIGHT_GRIPS + LEFT_GRIPS}
    out = []
    for side in ("right", "left"):
        shapes = {}
        for name in GRIPS + (RIGHT_GRIPS if side == "right" else LEFT_GRIPS):
            m, pose, solids = grips.solve(name, side, weapons[name])
            bones = H.bones(pose)
            write_pose(name, side, m, rest, bones, grips.variations(name, side, m, pose, solids, weapons[name]))
            posed, mixed = H.deform(verts, w, full_rest, {"wrist": m, "hand": m, **{b: m @ x for b, x in bones.items()}})
            offsets = corrected(posed, mixed, w, m, bones, solids, faces, is_glove, links)
            shapes[name] = carried(verts, offsets, is_glove, rigid)
        out += make_arm(side, parts, w, side_value, light, shapes)
    save_arms(out)
    if "--no-textures" not in sys.argv:
        textures()


def save_arms(objects):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art", "arms.blend"), compress=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(ROOT, "models", "arms.glb"), export_format="GLB", use_selection=True,
        export_yup=True, export_apply=False, export_tangents=False, export_animations=False,
        export_morph=True, export_morph_normal=True, export_skins=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    for obj in objects:
        if obj.type == "MESH":
            print("PART", obj.name, sum(len(p.vertices) - 2 for p in obj.data.polygons), "triangles")


main()
