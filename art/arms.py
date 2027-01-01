"""Gloved arms: one skinned mesh per side, and how each hand holds each weapon.

    blender -b --factory-startup -P art/arms.py            everything
    ... -P art/arms.py -- --no-textures                    keep the textures
    ... -P art/arms.py -- --draft                          small, quick textures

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

import arm_paint as P
import glove_shape as G
import grips
import hand as H
from common import ROOT, apply, link, material, reset, write_png

CELL = 0.8
CUFF = -57.0
STRAP = -15.0
# What a part is, for the painter.
GLOVE, GUARD, PAD, STRAPS, SLEEVE, SKIN = range(6)
PICTURE = (2048, 2048)
# Skin is drawn larger: it has the finest lines.
SKIN_SCALE = 1.7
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

def flare(p):
    """The cuff widens so that it goes over the sleeve. The strap pulls it in. Cloth
    that hangs free is never quite round."""
    y = p[:, 1]
    turn = np.arctan2(p[:, 2], p[:, 0])
    loose = H.ramp(-24, -44, y)
    hem = 0.7 * H.ramp(-48.2, -49.2, y) * np.sqrt(np.clip(1 - ((np.minimum(y, CUFF + 2.5) - CUFF - 2.5) / 2.5) ** 2, 0, 1))
    waves = 0.9 * np.sin(turn * 2 + 0.7) + 0.6 * np.sin(turn * 5 + 2 + y * 0.05) + 1.3 * G.fold(turn * 1.4324 + 0.3 * np.sin(turn) + y * 0.012)
    squeezed = 0.9 * G.fold(y / 7.5 + 0.45 * np.sin(turn * 2) + 0.2 * np.sin(turn * 5)) * np.exp(-((y + 31) / 5) ** 2)
    return 5.6 * H.ramp(-20, -46, y) + hem + waves * loose + squeezed - 0.8 * np.exp(-((y - STRAP) / 9) ** 2)


def plain(p):
    """The glove without its folds, for everything that lies on it."""
    return H.palm(p) - 5.6 * H.ramp(-20, -46, p[:, 1]) + 0.8 * np.exp(-((p[:, 1] - STRAP) / 9) ** 2)


def glove(p, rest):
    d = H.hand(p, rest)
    near = np.abs(d) < 8
    d[near] -= G.coat(p[near])
    return smax(d - flare(p), CUFF - p[:, 1], 0.9)


def box(x, y, half_x, half_y, corner):
    q = np.abs(np.column_stack([x, y])) - (half_x - corner, half_y - corner)
    return np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(1), 0) - corner


def tab(p):
    """The end of the strap, a second layer on the back of the wrist."""
    return np.maximum(box(p[:, 0] - 1.0, p[:, 1] - STRAP, 21, 9.0, 3.0), -p[:, 2])


def strap(p):
    """Stiff webbing: it lies flat, and its free end lifts a little."""
    d = plain(p) + 0.25 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 7)
    band = np.abs(p[:, 1] - STRAP) - 9.8
    lifts = 0.9 * H.ramp(12, 22, p[:, 0])
    return np.minimum(smax(d - 1.9, band, 0.5), smax(d - 3.4 - lifts, tab(p), 0.5))


def strap_tip(p):
    """Moulded grip at the end of the strap, to pull it open with gloves on."""
    d = plain(p)
    region = np.maximum(box(p[:, 0] - 19.0, p[:, 1] - STRAP, 5.0, 8.0, 2.0), -p[:, 2])
    ribs = 0.45 * np.cos((p[:, 0] - 19.0) * 2 * np.pi / 2.5) * H.ramp(-0.6, -1.6, region)
    return smax(d - 5.0 - ribs, region, 0.6)


def pull_loop(p):
    """Webbing sewn into the hem under the wrist, to pull the glove on."""
    y, away = p[:, 1] + 63, H.forearm(p) - 7.0
    ring = np.abs(np.hypot(np.maximum(np.abs(y) - 9.0, 0), away) - 2.2) - 0.65
    return smax(smax(ring, np.abs(p[:, 0] - 3) - 5.5, 0.4), p[:, 2], 0.4)


def guard_base(p):
    """Distance to the outline of the four shells over the knuckles, seen from above."""
    flat, region = p * (1, 1, 0), None
    for f in H.FINGERS:
        base, r = np.array(H.SHAPE[f][0], float), H.SHAPE[f][2][0]
        near = H.cone(flat, (base[0] * 0.96, base[1] - 19, 0), (base[0], base[1] - 0.5, 0), r * 0.50, r * 0.70)
        region = near if region is None else H.smin(region, near, 2.2)
    return region


def guard(p, rest):
    """One moulded piece over the knuckles: a thin flange that is sewn down, and four
    shells with steep sides and a flatter top standing up from it."""
    shells = guard_base(p)
    joined = None
    for f, g in zip(H.FINGERS, H.FINGERS[1:]):
        a, b = np.array(H.SHAPE[f][0], float), np.array(H.SHAPE[g][0], float)
        c = H.cone(p * (1, 1, 0), (a[0], a[1] - 11, 0), (b[0], b[1] - 11, 0), 6.5, 6.5)
        joined = c if joined is None else H.smin(joined, c, 4)
    region = np.maximum(H.smin(shells - 3.4, joined, 4), 1 - p[:, 2])
    rise = 1.4 * H.ramp(0.5, -0.9, shells) + 1.1 * H.ramp(-0.5, -6.0, shells) + 0.6 * H.ramp(-2.4, -3.0, shells)
    return smax(H.palm(p) - 2.1 - rise, region, 0.5)


def pad_place(p, rest, f):
    """Place on the plate on the back of the first bone of a finger: (across, along, edge)."""
    bone = 2 if f == "thumb" else 1
    m = rest[f"{f}_{bone}"]
    q = (p - m[:3, 3]) @ m[:3, :3]
    lengths, r = G.sizes(f)
    length, r = lengths[bone - 1], r[bone - 1]
    middle, reach = (0.42, 0.20) if f == "thumb" else (0.57, 0.20)
    along = q[:, 1] - length * middle
    # Narrower towards the fingertip.
    return q[:, 0], along, np.maximum(box(q[:, 0] * (1 + along * 0.010), along, r * 0.62, length * reach, r * 0.30), 1 - q[:, 2])


def finger_pad(p, rest, f):
    """A small armour plate, moulded like the guard."""
    _, _, edge = pad_place(p, rest, f)
    return smax(H.finger(p, f, rest) - 1.2 - 0.8 * H.ramp(-1.0, -1.8, edge) - 0.45 * H.ramp(-2.9, -3.5, edge), edge, 0.5)


def grid_sleeve(left=False):
    """Rings of points around the arm, from the elbow to the wrist, and a lid."""
    around = 92
    rows = np.concatenate([np.linspace(P.SLEEVE_END, -330, 26), np.linspace(-325, P.BAND - 4, 53), np.array([-1.6, 0.2, 2.0, 10.0]) + P.BAND, np.linspace(P.BAND + 22, P.SLEEVE_TOP - 4, 4)])
    turn, y = np.meshgrid(np.arange(around) / around * 2 * np.pi, rows)
    at = (-300, -230, -180, -130, -80, -40, -10, 20)
    rx, rz = np.interp(y, at, (43, 45, 43.5, 39, 33, 29.5, 28.5, 28)), np.interp(y, at, (42, 41, 37.5, 32, 25.5, 21, 19.5, 19))
    # Rounded off at the elbow, where the upper arm of a body goes over it.
    out = P.sleeve_offset(turn, y, left) - 30 * (1 - np.sqrt(np.clip(1 - (np.clip(-452 - y, 0, 32) / 34) ** 2, 0, 1)))
    x = (rx + out) * np.cos(turn) - 3 * np.exp(-((y + 175) / 60) ** 2)
    verts = np.stack([x, y, (rz + out) * np.sin(turn)], -1).reshape(-1, 3)
    faces, places = [], []
    place = lambda r, c: ((c / around + 0.25), (rows[r] - P.SLEEVE_END) / (P.SLEEVE_TOP - P.SLEEVE_END))
    for r in range(len(rows) - 1):
        for c in range(around):
            d = (c + 1) % around
            faces.append((r * around + c, (r + 1) * around + c, (r + 1) * around + d, r * around + d))
            places.append((place(r, c), place(r + 1, c), place(r + 1, c + 1), place(r, c + 1)))
    middle = len(verts)
    verts = np.vstack([verts, [0, P.SLEEVE_END, 0]])
    for c in range(0, around, 2):
        faces.append((middle, c, c + 1, (c + 2) % around))
        places.append((place(0, c + 1), place(0, c), place(0, c + 1), place(0, c + 2)))
    normals = np.zeros_like(verts)
    faces = np.array(faces)
    a, b, c = (verts[faces[:, i]] for i in (0, 1, 3))
    each = np.cross(b - a, c - a)
    for i in range(4):
        np.add.at(normals, faces[:, i], each)
    return verts, faces, normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9), np.array(places)


def thin_out(verts, faces, field, wanted):
    """Fewer triangles, most of them where the surface bends. Triangles are written
    as faces of four with the last corner twice."""
    mesh = bpy.data.meshes.new("Part")
    mesh.from_pydata(verts.tolist(), [], faces.tolist())
    obj = link(bpy.data.objects.new("Part", mesh))
    mod = obj.modifiers.new("Thin", "DECIMATE")
    mod.ratio = min(1.0, wanted / (len(faces) * 2))
    mod.use_collapse_triangulate = True
    done = apply(obj)
    done.data.calc_loop_triangles()
    v = np.array([p.co for p in done.data.vertices])
    f = np.array([t.vertices for t in done.data.loop_triangles])
    bpy.data.objects.remove(done)
    return H.settle(field, v, 2, 0.4), f[:, [0, 1, 2, 2]]


class Parts:
    """Everything of one arm. Each face has a material, a kind, and its places in the
    pictures; each point belongs to one bone or, with "", to several."""


def build_parts():
    rest = H.bones(H.rest_pose())
    shell = lambda p: glove(p, rest)
    fields = [
        ("arm_glove", GLOVE, "", shell, (-90, CUFF - 6, -80), (82, 208, 46), CELL, 24000),
        ("arm_strap", STRAPS, "", strap, (-48, -30, -40), (48, 1, 40), 0.8, 2400),
        ("arm_strap", STRAPS, "wrist", pull_loop, (-6, -80, -46), (12, -46, -18), 0.6, 600),
        ("arm_guard", GUARD, "", strap_tip, (10, -26, 12), (28, -4, 36), 0.5, 600),
        ("arm_guard", GUARD, "hand", lambda p: guard(p, rest), (-46, 48, 0), (50, 112, 36), 0.6, 3400),
    ]
    for f in G.NAMES:
        name = f"{f}_{2 if f == 'thumb' else 1}"
        c = (rest[name] @ np.array([0, 16 if f == "thumb" else 25, 8, 1]))[:3]
        fields.append(("arm_guard", PAD, name, lambda p, f=f: finger_pad(p, rest, f), c - 22, c + 22, 0.6, 320))
    fields = {(kind, bone): (name, field, lo, hi, cell, wanted) for name, kind, bone, field, lo, hi, cell, wanted in fields}
    verts, faces, names, kinds, normals, rigid = [], [], [], [], [], []
    count = 0
    sleeve_v, sleeve_f, sleeve_n, sleeve_places = grid_sleeve()
    for (kind, bone), (name, field, lo, hi, cell, wanted) in fields.items():
        v, f = H.surface(field, lo, hi, cell)
        # Nobody sees what is under the glove, what the strap and the guard hide for
        # good, or the lid of the cuff inside the sleeve.
        if kind != GLOVE:
            hidden = shell(v) < -0.9
        else:
            hidden = (v[:, 1] < CUFF + 1.5) & (H.forearm(v) < 0.5) | (strap(v) < -0.9) | (np.maximum(guard(v, rest), guard(v + (0, 9, 0), rest)) < -0.9)
        f = f[~hidden[f].all(1)]
        used = np.unique(f)
        at = np.full(len(v), -1)
        at[used] = np.arange(len(used))
        v, f = thin_out(v[used], at[f], field, wanted)
        n = H.slope(field, v)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        verts.append(v)
        faces.append(f + count)
        normals.append(n)
        names += [name] * len(f)
        kinds += list(np.where(past_hem(v[f].mean(1)) > 0.1, SKIN, kind)) if kind == GLOVE else [kind] * len(f)
        rigid += [bone] * len(v)
        count += len(v)
        print("SURFACE", name, bone, len(f), "triangles")
    print("SURFACE arm_sleeve", len(sleeve_f) * 2, "triangles")
    out = Parts()
    out.rest, out.fields = rest, {key: made[1] for key, made in fields.items()}
    out.verts = np.concatenate(verts + [sleeve_v])
    out.faces = np.concatenate(faces + [sleeve_f + count])
    out.normals = np.concatenate(normals + [sleeve_n])
    out.names = names + ["arm_sleeve"] * len(sleeve_f)
    out.kinds = np.array(kinds + [SLEEVE] * len(sleeve_f))
    out.rigid = np.array(rigid + ["wrist"] * len(sleeve_v))
    out.places = np.zeros((len(out.faces), 4, 2))
    out.places[len(names):] = sleeve_places
    # The left sleeve is held down by the launcher's straps.
    out.left = out.verts.copy()
    out.left[count:] = grid_sleeve(True)[0]
    return out


def past_hem(p):
    """Millimetres past the cut edge of the nearest finger of the resting glove."""
    near = np.stack([H.finger(p, f, G.REST, False) for f in G.NAMES], 1).argmin(1)
    out = np.zeros(len(p))
    for k, f in enumerate(G.NAMES):
        out[near == k] = G.past_hem(f, *H.finger_place(p[near == k], f, G.REST))
    return out


def shaded_normals(verts, faces):
    """The normals the game will see, before any picture is added."""
    mesh = bpy.data.meshes.new("Shaded")
    mesh.from_pydata(verts.tolist(), [], [list(dict.fromkeys(f)) for f in faces.tolist()])
    out = np.zeros(len(verts) * 3, np.float32)
    mesh.vertex_normals.foreach_get("vector", out)
    bpy.data.meshes.remove(mesh)
    return out.reshape(-1, 3)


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


def corrected(posed, mixed, w, m, bones, solids, is_glove, links, above):
    """Rest-space offsets that give bent fingers their full shape back and
    press the glove flat against the weapon instead of into it. Also returns where
    the points end up, in the space of the hand. above is how far each point is off
    the plain hand at rest: folds, hems and nails stay as high as they were."""
    inv = np.linalg.inv(m)
    local = posed @ inv[:3, :3].T + inv[:3, 3]
    owner = w.argmax(1)
    wanted = local.copy()
    for i, name in enumerate(H.BONES[1:], 1):
        chosen = is_glove & (owner == i) & (w[:, 0] < 0.02)
        if not chosen.any():
            continue
        part, _, number = name.partition("_")
        field = lambda p: H.bent(p, part, int(number or 0), bones)
        q = local[chosen]
        for _ in range(6):
            q = q - H.gradient(field, q) * np.clip(field(q) - above[chosen], -1.5, 1.5)[:, None] * 0.8
        wanted[chosen] = q
    offset = wanted - local
    size = np.linalg.norm(offset, axis=1, keepdims=True)
    offset *= np.minimum(1, 6.0 / np.maximum(size, 1e-6))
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
    return np.linalg.solve(mixed[:, :3, :3], (target - posed)[..., None])[..., 0], target @ inv[:3, :3].T + inv[:3, 3]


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
    rest, faces, names, normals = parts.rest, parts.faces, parts.names, parts.normals
    verts = parts.left if side == "left" else parts.verts
    flip = np.array([-1.0, 1, 1]) if side == "left" else np.ones(3)
    title = side.capitalize()
    mesh = bpy.data.meshes.new(title + "Arm")
    order = faces[:, ::-1] if side == "left" else faces
    mesh.from_pydata((verts * flip / 1000).tolist(), [], [list(dict.fromkeys(f)) for f in order.tolist()])
    used = sorted(set(names))
    for n in used:
        mesh.materials.append(material(n))
    mesh.polygons.foreach_set("material_index", [used.index(n) for n in names])
    mesh.polygons.foreach_set("use_smooth", [True] * len(faces))
    # The materials paint by the place on the resting right hand, in decimetres.
    # The third layer is the place in the painted pictures.
    keep = np.ones(order.shape, bool)
    keep[:, 1] = order[:, 1] != order[:, 0]  # The corner that is there twice.
    keep[:, 3] = order[:, 3] != order[:, 2]
    corner = order[keep]
    for layer, values in (("Place", verts[:, :2]), ("PlaceZ", np.column_stack([verts[:, 2], side_value]))):
        mesh.uv_layers.new(name=layer).data.foreach_set("uv", (values / 100)[corner].ravel())
    places = parts.places[:, ::-1] if side == "left" else parts.places
    mesh.uv_layers.new(name="Picture").data.foreach_set("uv", places[keep].ravel())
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


# --- Pictures ---

def paint(parts, w, side_value, size, draw=True):
    """Lays the glove out flat and paints it."""
    verts, faces, rest = parts.verts, parts.faces, parts.rest
    mine = np.flatnonzero(parts.kinds != SLEEVE)
    owner = w[faces[mine]].mean(1).argmax(1)
    owner[owner == 1] = 0
    fixed = {bone: i for i, bone in enumerate(H.BONES)}
    kinds = parts.kinds[mine]
    first = parts.rigid[faces[mine, 0]]
    for bone in set(first) - {"", "hand", "wrist"}:
        owner[first == bone] = fixed[bone]
    group = kinds * 2 + (first == "wrist")
    # Folds would tear the charts apart, so those go by the hand without them.
    smooth = parts.normals.copy()
    glove_points = np.unique(faces[mine[np.isin(kinds, (GLOVE, SKIN))]])
    smooth[glove_points] = H.gradient(lambda p: H.hand(p, rest), verts[glove_points], 1.0)
    steep = (smooth * parts.normals).sum(1) < 0.55
    smooth[steep] = parts.normals[steep]
    places, chart, names, scale = P.lay_out(verts, smooth, faces[mine], owner, group, rest, size, {SKIN * 2: SKIN_SCALE})
    parts.places[mine] = places
    if not draw:
        return
    shaded = np.zeros_like(verts)
    used = np.unique(faces[mine])
    at = np.full(len(verts), -1)
    at[used] = np.arange(len(used))
    shaded[used] = shaded_normals(verts[used], at[faces[mine]])
    values = np.column_stack([verts, parts.normals, side_value, shaded])
    index, at, clash = P.rasterise(places, chart, faces[mine], values, size)
    covered = index >= 0
    print("PAINT", len(names), "charts, %.1f texels per mm, %.0f%% used, %d texels twice" % (1 / scale, covered.mean() * 100, clash))
    charts, at = index[covered], at[covered]
    p, n, level, seen = at[:, :3].astype(float), at[:, 3:6], at[:, 6], at[:, 7:10]
    group, bone = np.array(names)[charts, 0], np.array(names)[charts, 1]
    way, grown = np.array(names)[charts, 2], np.where(group == SKIN * 2, SKIN_SCALE, 1.0)
    finger = np.where(bone < 2, -1, (bone - 2) // 3)
    chain, across = np.zeros(len(p), np.float32), np.zeros(len(p), np.float32)
    for k, f in enumerate(G.NAMES):
        here = finger == k
        chain[here], across[here], high = H.finger_place(p[here], f, rest)
        level[here] = high
    whole = P.Paint(len(p))
    # What the triangles are too coarse for: the real shape against how it is shaded.
    bumps, hollow = np.zeros((len(p), 2), np.float32), np.ones(len(p), np.float32)
    for key in np.unique(group):
        for b in np.unique(bone[group == key]):
            here = np.flatnonzero((group == key) & (bone == b))
            kind = key // 2
            field = parts.fields.get((GLOVE if kind == SKIN else kind, H.BONES[b] if kind == PAD else "wrist" if key % 2 else ""))
            if kind == GUARD:
                knuckles = p[here, 1] > 20
                for some, name in ((here[knuckles], "hand"), (here[~knuckles], "")):
                    _bumps(parts.fields[kind, name], some, p, seen, way, np.eye(3), bumps, hollow)
            else:
                _bumps(field, here, p, seen, way, rest[H.BONES[b]][:3, :3] if b > 1 else np.eye(3), bumps, hollow)
    for kind in (GLOVE, GUARD, PAD, STRAPS, SKIN):
        here = group // 2 == kind
        if kind == GLOVE:
            made = P.paint_glove(p[here], n[here], level[here], chain[here], across[here], finger[here], guard_base(p[here]))
            # Dark along the edge of whatever lies on it.
            for field, reach in ((strap, 2.6), (lambda q: guard(q, rest), 2.2)):
                made.open *= 0.45 + 0.55 * P.step(-0.3, reach, field(p[here]))
        elif kind == SKIN:
            made = P.paint_skin(p[here], n[here], level[here], chain[here], across[here], finger[here])
        elif kind == STRAPS:
            made = P.paint_strap(p[here], n[here], tab(p[here]), group[here] % 2 == 1)
        elif kind == PAD:
            sides, along, edge = (np.zeros(here.sum()) for _ in range(3))
            for k, f in enumerate(G.NAMES):
                some = finger[here] == k
                sides[some], along[some], edge[some] = pad_place(p[here][some], rest, f)
            made = P.paint_pad(p[here], n[here], sides, along, edge)
        else:
            made = P.paint_guard(p[here], n[here], guard_base(p[here]))
        for layer, value in vars(made).items():
            getattr(whole, layer)[here] = value
    whole.open *= 0.45 + 0.55 * hollow
    whole.color *= (0.80 + 0.20 * hollow)[:, None]
    height = np.zeros(index.shape, np.float32)
    height[covered] = whole.height
    slope = P.slopes(height, index, scale)
    slope[covered] += bumps / grown[:, None]
    fill = lambda values: P.spread(values, covered)
    write_png("arm_glove_shape", np.dstack([P.pack_slope(fill(slope)), np.ones(index.shape)]))
    color = np.zeros((*index.shape, 4), np.float32)
    color[covered] = np.column_stack([whole.color, whole.skin])
    write_png("arm_glove_color", fill(color))
    marks = np.zeros((*index.shape, 4), np.float32)
    marks[covered] = np.stack([whole.open, whole.rough, whole.cloth, whole.fold], -1)
    write_png("arm_glove_marks", fill(marks))
    print("SLOPE", np.percentile(np.abs(slope[covered]), (50, 95, 99.5)).round(2))


def _bumps(field, here, p, seen, way, axes, bumps, hollow):
    """Writes the slopes along both sides of each chart that turn the normals of the
    triangles into those of the field, and how closed in each point is."""
    if not len(here):
        return
    true = H.slope(field, p[here], 0.12)
    true /= np.maximum(np.linalg.norm(true, axis=1, keepdims=True), 1e-6)
    m = seen[here] / np.maximum(np.linalg.norm(seen[here], axis=1, keepdims=True), 1e-6)
    facing = np.maximum((true * m).sum(1), 0.35)[:, None]
    rise = m - true / facing
    for k, (u, v, out) in enumerate(((2, 1, 0), (0, 1, 2), (0, 2, 1))):
        some = way[here] // 2 == k
        if not some.any():
            continue
        depth = m[some] @ axes[:, out]
        depth = np.where(depth < 0, -1, 1) * np.maximum(np.abs(depth), 0.4)
        for i, side in enumerate((u, v)):
            step = axes[:, side] - axes[:, out] * ((m[some] @ axes[:, side]) / depth)[:, None]
            bumps[here[some], i] = (rise[some] * step).sum(1)
    hollow[here] = np.clip(H.in_parts(field, p[here] + true * 1.5) / 1.5, 0, 1)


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


def fine_pattern(name, height, deep, tile):
    """A pattern that repeats every tile millimetres: how it slopes, and its height.
    Pictures are read from the top, so up is down."""
    n = len(height)
    change = lambda axis: (np.roll(height, -1, axis) - np.roll(height, 1, axis)) * deep / (2 * tile / n)
    write_png(name, np.dstack([P.pack_slope(change(1)), P.pack_slope(-change(0)), height]))


def patterns():
    n = 1024
    v, u = np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij")
    # Close knit: rows of small slanted loops.
    count = 60
    column = (u * count) % 1 * 2 - 1
    loop = np.sqrt(np.clip(1 - column ** 2, 0, 1)) * (0.62 + 0.38 * np.cos((v * count * 1.5 + 0.55 * np.abs(column)) * 2 * np.pi))
    fine_pattern("arm_knit", loop * 0.92 + 0.08 * ripples(n, 5, seed=8), 0.24, 50)
    # Leather: small and larger grains with fine lines between them.
    grain, tone = patches(n, 58, 11)
    broad, _ = patches(n, 21, 12)
    pores = H.ramp(0.80, 0.95, ripples(n, 8, 0.35, seed=5))
    fine_pattern("arm_leather", np.clip(0.58 * H.ramp(0, 0.34, grain) + 0.20 * H.ramp(0, 0.22, broad) + 0.14 * tone + 0.08 * ripples(n, 12, seed=12) - 0.2 * pores, 0, 1), 0.13, 50)
    # Twill for the sleeve: diagonal threads.
    twill = 0.5 + 0.5 * np.sin((u + v) * 64 * 2 * np.pi)
    thread = 0.5 + 0.5 * np.sin((u - v) * 128 * 2 * np.pi)
    fine_pattern("arm_twill", twill * (0.7 + 0.3 * thread) * 0.85 + 0.15 * ripples(n, 6, 0.7, 3.0, seed=16), 0.13, 40)


def paint_sleeve(size):
    across, up, open_, shade = P.paint_sleeve(size)
    write_png("arm_sleeve_shape", np.dstack([P.pack_slope(across), P.pack_slope(up), open_, np.clip(shade * 0.6, 0, 1)]))


def main():
    reset()
    parts = build_parts()
    rest, verts, faces, rigid = parts.rest, parts.verts, parts.faces, parts.rigid
    w = skin_weights(verts, rigid, rest)
    above = H.in_parts(lambda p: H.hand(p, rest), verts)
    full_rest = {"wrist": np.eye(4), "hand": np.eye(4), **rest}
    # How far each point is towards the back of its own finger, for the seams.
    side_value = sum(w[:, i] * ((verts - full_rest[b][:3, 3]) @ full_rest[b][:3, 2] + (4 if i < 2 else 0))
                     for i, b in enumerate(H.BONES))
    is_glove = np.zeros(len(verts), bool)
    is_glove[np.unique(faces[np.isin(parts.kinds, (GLOVE, SKIN))])] = True
    if "--no-textures" in sys.argv:  # The layout is the same as last time.
        paint(parts, w, side_value, PICTURE, False)
    else:
        size = tuple(v // 4 for v in PICTURE) if "--draft" in sys.argv else PICTURE
        paint(parts, w, side_value, size)
        paint_sleeve((size[0] // 2, size[1]))
        patterns()
    hand_only = verts[:, 1] > CUFF + 4
    probe = lambda p, n, bones, reach: np.clip(H.hand(p + n * reach, bones) / reach, 0, 1)
    light = np.minimum(probe(verts, parts.normals, rest, 6.0), probe(verts, parts.normals, rest, 14.0) * 0.6 + 0.4)
    light = np.where(hand_only, light, 1.0)
    links = neighbours(faces, len(verts))
    weapons = {name: weapon_parts(name) for name in GRIPS + RIGHT_GRIPS + LEFT_GRIPS}
    held, all_shapes = [], {}
    for side in ("right", "left"):
        shapes = all_shapes[side] = {}
        for name in GRIPS + (RIGHT_GRIPS if side == "right" else LEFT_GRIPS):
            m, pose, solids = grips.solve(name, side, weapons[name])
            bones = H.bones(pose)
            write_pose(name, side, m, rest, bones, grips.variations(name, side, m, pose, solids, weapons[name]))
            posed, mixed = H.deform(verts, w, full_rest, {"wrist": m, "hand": m, **{b: m @ x for b, x in bones.items()}})
            offsets, ends = corrected(posed, mixed, w, m, bones, solids, is_glove, links, above)
            shapes[name] = carried(verts, offsets, is_glove, rigid)
            turned = np.einsum("vij,vj->vi", np.linalg.inv(m)[:3, :3] @ mixed[:, :3, :3], parts.normals)
            held.append(probe(ends, turned, bones, 5.0))
    # Fingers are pressed together in most grips, so their sides are always dark.
    light = np.where(hand_only, np.minimum(light, 0.25 + 0.75 * np.mean(held, 0)), 1.0)
    cloth = np.unique(faces[parts.kinds == SLEEVE])
    light[cloth] = 0.25 + 0.75 * H.ramp(CUFF + 2, CUFF - 7, verts[cloth, 1])
    out = []
    for side in ("right", "left"):
        out += make_arm(side, parts, w, side_value, 0.2 + 0.8 * light, all_shapes[side])
    save_arms(out)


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


if __name__ == "__main__":
    main()
