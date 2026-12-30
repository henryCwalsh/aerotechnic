"""Shape and joints of the gloved right hand. The left hand is its mirror image.

Hand space, in millimetres: wrist at the origin, fingers along +Y, palm facing
-Z, thumb on the -X side. Every joint bends around its own X axis.
"""
import math

import numpy as np

FINGERS = ("index", "middle", "ring", "little")
# Knuckle position, bone lengths, radii at the knuckle and after each bone.
SHAPE = {
    "index": ((-27, 91, 3), (45, 27, 23), (11.2, 10.4, 9.8, 8.6)),
    "middle": ((-6.5, 95, 5), (49, 31, 24), (11.4, 10.6, 10.0, 8.7)),
    "ring": ((13.5, 90, 3), (45, 29, 24), (11.0, 10.1, 9.5, 8.4)),
    "little": ((31.5, 80, -1), (36, 22, 21), (10.0, 9.1, 8.6, 7.7)),
}
THUMB_BASE = np.array([-19.0, 20.0, -9.0])
THUMB_LENGTHS = (46, 35, 28)
THUMB_RADII = (14.5, 12.4, 10.9, 9.0)
REST_SPLAY = {"index": 14, "middle": 4, "ring": -7, "little": -19}
REST_BEND = (22, 30, 18)
REST_THUMB = (0.0, 0.0, 0.0, 14, 18)


def turn(axis, degrees):
    a = math.radians(degrees)
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    i, j = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    m[i, i], m[i, j], m[j, i], m[j, j] = c, -s, s, c
    return m


def move(v):
    m = np.eye(4)
    m[:3, 3] = v
    return m


def spin(vector):
    """Rotation from an axis times degrees."""
    angle = float(np.linalg.norm(vector))
    m = np.eye(4)
    if angle < 1e-9:
        return m
    x, y, z = np.asarray(vector) / angle
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    a = math.radians(angle)
    m[:3, :3] = np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k
    return m


def thumb_frame():
    y = np.array([-0.62, 0.70, -0.36])
    y /= np.linalg.norm(y)
    z = np.array([-0.78, -0.35, 0.52])
    z -= y * z.dot(y)
    z /= np.linalg.norm(z)
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2] = np.cross(y, z), y, z
    m[:3, 3] = THUMB_BASE
    return m


def rest_pose():
    return {**{f: (REST_SPLAY[f],) + REST_BEND for f in FINGERS}, "thumb": REST_THUMB}


def bones(pose):
    """Bone name to 4x4 matrix in hand space, origin at the joint, +Y along it."""
    out = {}
    for f in FINGERS:
        base, lengths, _ = SHAPE[f]
        splay, *bend = pose[f]
        m = move(base) @ turn("z", splay)
        for i in range(3):
            m = m @ turn("x", -bend[i])
            out[f"{f}_{i + 1}"] = m
            m = m @ move((0, lengths[i], 0))
    a, b, c, bend2, bend3 = pose["thumb"]
    m = thumb_frame() @ spin((a, b, c))
    out["thumb_1"] = m
    m = m @ move((0, THUMB_LENGTHS[0], 0)) @ turn("x", -bend2)
    out["thumb_2"] = m
    out["thumb_3"] = m @ move((0, THUMB_LENGTHS[1], 0)) @ turn("x", -bend3)
    return out


def segments(pose_bones):
    """(bone, start, end, start radius, end radius) for every finger bone."""
    out = []
    for f in FINGERS + ("thumb",):
        lengths, radii = (THUMB_LENGTHS, THUMB_RADII) if f == "thumb" else SHAPE[f][1:]
        for i in range(3):
            m = pose_bones[f"{f}_{i + 1}"]
            length = lengths[i] - (radii[3] * 0.55 if i == 2 else 0)
            out.append((f"{f}_{i + 1}", m[:3, 3], (m @ np.array([0, length, 0, 1]))[:3], radii[i], radii[i + 1]))
    return out


# --- Distance fields. Negative is inside. p is an (n, 3) array. ---

def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def cone(p, a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


def ellipsoid(p, c, r):
    q = (p - np.asarray(c, float)) / np.asarray(r, float)
    n = np.linalg.norm(q, axis=1)
    return (n - 1) * min(r) * 0.6 + (n - 1) * max(r) * 0.4


def forearm(p):
    """Flat at the wrist, round and full towards the elbow."""
    y = p[:, 1]
    at = (-300, -230, -180, -130, -80, -40, -10, 20)
    rx = np.interp(y, at, (43, 45, 43.5, 39, 33, 29.5, 28.5, 28))
    rz = np.interp(y, at, (42, 41, 37.5, 32, 25.5, 21, 19.5, 19))
    # The two bones and the muscle on the thumb side shift the outline a little.
    x = p[:, 0] + 3 * np.exp(-((y + 175) / 60) ** 2)
    n = np.sqrt((x / rx) ** 2 + (p[:, 2] / rz) ** 2)
    d = (n - 1) * np.minimum(rx, rz)
    tendon = np.exp(-((p[:, 0] - 1) / 3.2) ** 2) * 1.1 + np.exp(-((p[:, 0] + 8) / 3.0) ** 2) * 0.8
    d -= tendon * (p[:, 2] < 0) * np.exp(-((y + 45) / 32) ** 2)
    return smin(d, ellipsoid(p, (22, -14, 9), (9, 12, 9)), 7)  # Wrist bone.


def palm(p):
    d = None
    starts = ((-15, 8, 0), (-5, 8, 1.5), (5, 8, 1), (15, 8, -1.5))
    for start, f in zip(starts, FINGERS):
        end = np.array(SHAPE[f][0], float) - (0, 5, 0)
        c = cone(p, start, end, 14.0, 11.6 if f != "little" else 10.4)
        d = c if d is None else smin(d, c, 9)
    d = smin(d, cone(p, (17, 16, -7), (29, 62, -7), 13, 11), 9)  # Heel, little finger side.
    d = smin(d, cone(p, (-25, 82, -5), (28, 73, -6), 9.5, 9.5), 7)  # Pad below the fingers.
    d = smin(d, np.maximum(forearm(p), p[:, 1] - 4), 14)
    return d


def finger(p, name, b, bump=True):
    lengths, r = (THUMB_LENGTHS, THUMB_RADII) if name == "thumb" else SHAPE[name][1:]
    d = None
    for i in range(3):
        m = b[f"{name}_{i + 1}"]
        q = (p - m[:3, 3]) @ m[:3, :3]
        q = q * np.array([1, 1, 1.05])
        length = lengths[i] - (r[3] * 0.55 if i == 2 else 0)
        c = cone(q, (0, 0, 0), (0, length, 0), r[i], r[i + 1])
        if bump and i < 2:  # Flesh between the joints, on the palm side.
            c = smin(c, ellipsoid(q, (0, length * 0.5, -r[i] * 0.22), (r[i] * 0.90, length * 0.46, r[i] * 0.86)), 6)
        if bump and i == 2:
            c = smin(c, ellipsoid(q, (0, length * 0.58, -r[3] * 0.20), (r[3] * 0.96, length * 0.52, r[3] * 0.90)), 5)
        if bump and i > 0:  # Knuckle on the back.
            c = smin(c, ellipsoid(q, (0, 0, r[i] * 0.22), (r[i] * 0.90, r[i] * 1.2, r[i] * 0.88)), 5)
        d = c if d is None else smin(d, c, 4)
    return d


def hand(p, b, bump=True):
    core = palm(p)
    thumb = finger(p, "thumb", b, bump)
    d = smin(core, thumb, 15)
    fingers = np.min([finger(p, f, b, bump) for f in FINGERS], axis=0)
    return smin(d, fingers, 6)


# --- Surface from a distance field ---

def gradient(field, p, e=0.25):
    g = np.stack([field(p + np.eye(3)[i] * e) - field(p - np.eye(3)[i] * e) for i in range(3)], axis=1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def surface(field, low, high, cell):
    """Surface nets, then a few steps onto the exact surface."""
    axes = [np.arange(l, h + cell, cell) for l, h in zip(low, high)]
    shape = tuple(len(a) for a in axes)
    values = np.empty(shape, np.float32)
    yz = np.stack(np.meshgrid(axes[1], axes[2], indexing="ij"), -1).reshape(-1, 2)
    for start in range(0, shape[0], 16):
        xs = axes[0][start:start + 16]
        block = np.concatenate([np.column_stack([np.full(len(yz), x), yz]) for x in xs])
        values[start:start + 16] = field(block).reshape(len(xs), shape[1], shape[2])
    inside = values < 0
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cells = tuple(s - 1 for s in shape)
    pick = lambda a, c: a[c[0]:c[0] + cells[0], c[1]:c[1] + cells[1], c[2]:c[2] + cells[2]]
    count = sum(pick(inside, c).astype(np.int8) for c in corners)
    active = (count > 0) & (count < 8)
    index = np.full(cells, -1, np.int64)
    where = np.argwhere(active)
    index[active] = np.arange(len(where))
    total, crossings = np.zeros((len(where), 3)), np.zeros(len(where))
    val = {c: pick(values, c)[active] for c in corners}
    for a in corners:
        for axis in range(3):
            if a[axis] == 0:
                b = tuple(1 if i == axis else a[i] for i in range(3))
                va, vb = val[a], val[b]
                cross = (va < 0) != (vb < 0)
                t = np.where(cross, va / np.where(cross, va - vb, 1), 0)
                point = np.array(a, float) + np.eye(3)[axis] * t[:, None]
                total += point * cross[:, None]
                crossings += cross
    verts = np.array(low, float) + (where + total / crossings[:, None]) * cell
    faces = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        lo = [slice(None)] * 3
        hi = [slice(None)] * 3
        lo[axis], hi[axis] = slice(0, -1), slice(1, None)
        change = inside[tuple(lo)] != inside[tuple(hi)]
        edges = np.argwhere(change)
        edges = edges[(edges[:, u] > 0) & (edges[:, v] > 0) & (edges[:, u] < cells[u]) & (edges[:, v] < cells[v])]
        out = inside[tuple(lo)][tuple(edges.T)]
        quad = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = edges.copy()
            c[:, u] -= du
            c[:, v] -= dv
            quad.append(index[tuple(c.T)])
        quad = np.stack(quad, 1)
        quad[~out] = quad[~out][:, ::-1]
        faces.append(quad)
    faces = np.concatenate(faces)
    for _ in range(4):
        verts = verts - gradient(field, verts) * np.clip(field(verts), -cell, cell)[:, None] * 0.8
    return verts, faces


# --- Which bone moves what ---

def ramp(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


BONES = ("wrist", "hand") + tuple(f"{f}_{i}" for f in FINGERS + ("thumb",) for i in (1, 2, 3))


def weights(p, b):
    """(n, bones) weights for points on the resting hand."""
    w = np.zeros((len(p), len(BONES)))
    at = {name: i for i, name in enumerate(BONES)}
    near = np.stack([finger(p, f, b, False) for f in FINGERS], 1)
    closest = near.argmin(1)
    left = np.ones(len(p))
    # The thumb takes over gradually across the ball of the thumb.
    thumb_near = finger(p, "thumb", b, False)
    m = b["thumb_1"]
    along = (p - m[:3, 3]) @ m[:3, 1]
    share = ramp(-9, 9, np.minimum(palm(p), near.min(1)) - thumb_near) * ramp(-8, 24, along)
    parts = _chain(p, "thumb", b, (0, 7.5, 6.0))
    for i in range(3):
        w[:, at[f"thumb_{i + 1}"]] = share * (parts[i] if i else parts[0])
    left -= share
    for k, f in enumerate(FINGERS):
        mine = closest == k
        s1 = ramp(-9, 10, _along(p, b[f"{f}_1"], REST_BEND[0]))
        parts = _chain(p, f, b, (0, 5.5, 5.0))
        for i in range(3):
            w[:, at[f"{f}_{i + 1}"]] += np.where(mine, left * s1 * parts[i], 0)
    rest = 1 - w.sum(1)
    to_hand = ramp(-30, 16, p[:, 1])
    w[:, at["hand"]] = rest * to_hand
    w[:, at["wrist"]] = rest * (1 - to_hand)
    return w


def _along(p, m, bend):
    """Distance past a joint, measured halfway between the two bones."""
    middle = (m @ turn("x", bend * 0.5))[:3, 1]
    return (p - m[:3, 3]) @ middle


def _chain(p, f, b, soft):
    bend = (REST_THUMB[3], REST_THUMB[4]) if f == "thumb" else REST_BEND[1:]
    s2 = ramp(-soft[1], soft[1], _along(p, b[f"{f}_2"], bend[0]))
    s3 = ramp(-soft[2], soft[2], _along(p, b[f"{f}_3"], bend[1]))
    s3 = np.minimum(s2, s3)
    return 1 - s2, s2 - s3, s3


def deform(points, skin, rest, posed):
    """Moves points the same way the game engine will. rest/posed: bone name to matrix."""
    change = np.stack([posed[n] @ np.linalg.inv(rest[n]) for n in BONES])
    mixed = np.einsum("vb,bij->vij", skin, change)
    out = np.einsum("vij,vj->vi", mixed[:, :3, :3], points) + mixed[:, :3, 3]
    return out, mixed
