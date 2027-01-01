"""Shape and joints of the right hand in its glove. The left hand is its mirror image.

Hand space, in millimetres: wrist at the origin, fingers along +Y, palm facing
-Z, thumb on the -X side. Every joint bends around its own X axis.
"""
import math

import numpy as np

FINGERS = ("index", "middle", "ring", "little")
# Knuckle position, bone lengths, radii at the knuckle and after each bone.
SHAPE = {
    "index": ((-27, 91, 3), (45, 27, 23), (11.0, 10.0, 9.2, 7.9)),
    "middle": ((-6.5, 95, 5), (49, 31, 24), (11.2, 10.2, 9.4, 8.0)),
    "ring": ((13.5, 90, 3), (45, 29, 24), (10.8, 9.7, 8.9, 7.7)),
    "little": ((31.5, 80, -1), (36, 22, 21), (9.8, 8.7, 8.0, 7.0)),
}
THUMB_BASE = np.array([-19.0, 20.0, -9.0])
THUMB_LENGTHS = (46, 35, 28)
THUMB_RADII = (14.2, 12.0, 10.9, 8.7)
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
    starts = ((-14, 10, 1.0), (-5, 8, 2.5), (5, 8, 2.0), (14, 9, -0.5))
    for start, f in zip(starts, FINGERS):
        end = np.array(SHAPE[f][0], float) - (0, 4, 0.8)
        c = cone(p, start, end, 13.2, 11.0 if f != "little" else 9.8)
        d = c if d is None else smin(d, c, 8)
    # Heads of the hand bones: the arc of knuckles, with valleys between them.
    for f in FINGERS:
        base, r = np.array(SHAPE[f][0], float), SHAPE[f][2][0]
        d = smin(d, ellipsoid(p, base + (0, -2, 2.6), (r * 0.86, r * 1.15, r * 0.98)), 4)
    d = smin(d, cone(p, (18, 15, -6.5), (30, 58, -6), 13, 11), 9)  # Heel, little finger side.
    d = smin(d, ellipsoid(p, (-15, 34, -7.5), (13, 27, 12.5)), 10)  # Ball of the thumb.
    d = smin(d, cone(p, (-25, 82, -5), (28, 73, -6), 9.5, 9.5), 7)  # Pad below the fingers.
    d = smin(d, np.maximum(forearm(p), p[:, 1] - 4), 14)
    return d


# How far the outline is out, along each bone, as shares of the radius there:
# to the sides, to the back and to the palm. Joints are wide and bony, between
# them the back is flat and the palm side carries a pad.
AT = (0.0, 0.18, 0.5, 0.82, 1.0)
OUTLINE = (
    ((0.98, 0.97, 0.94, 0.98, 1.04), (0.96, 0.90, 0.84, 0.92, 1.03), (0.90, 0.97, 1.02, 0.95, 0.88)),
    ((1.04, 0.98, 0.93, 0.98, 1.02), (1.03, 0.90, 0.82, 0.90, 0.98), (0.88, 0.97, 1.03, 0.95, 0.86)),
    ((1.02, 1.00, 1.03, 1.04, 0.98), (0.98, 0.88, 0.84, 0.86, 0.86), (0.86, 0.96, 1.05, 1.06, 1.00)))
THUMB_OUTLINE = (
    ((1.00, 0.98, 0.93, 0.97, 1.04), (0.95, 0.90, 0.86, 0.94, 1.03), (0.95, 1.00, 1.02, 0.95, 0.90)),
    ((1.04, 0.98, 0.94, 0.99, 1.04), (1.03, 0.90, 0.83, 0.90, 0.98), (0.90, 0.98, 1.02, 0.95, 0.88)),
    ((1.04, 1.06, 1.14, 1.14, 1.06), (0.98, 0.86, 0.80, 0.80, 0.80), (0.88, 0.98, 1.06, 1.06, 0.98)))


def _smooth_table(values):
    """Many samples of the outline, with the corners rounded off."""
    t = np.linspace(0, 1, 65)
    v = np.interp(t, AT, values)
    for _ in range(14):
        v[1:-1] = v[1:-1] * 0.5 + (v[:-2] + v[2:]) * 0.25
    return t, v


TABLES = {id(part): [[_smooth_table(v) for v in row] for row in part] for part in (OUTLINE, THUMB_OUTLINE)}


def phalanx(q, length, ra, rb, table):
    """One bone with its flesh. q is in the space of the bone."""
    t = np.clip(q[:, 1], 0, length)
    r = ra + (rb - ra) * t / length
    side, back, front = (np.interp(t / length, *row) * r for row in table)
    deep = np.where(q[:, 2] > 0, back, front)
    v = np.column_stack([q[:, 0], q[:, 1] - t, q[:, 2]])
    s = np.sqrt((v[:, 0] / side) ** 2 + (v[:, 1] / (side * 0.5 + deep * 0.5)) ** 2 + (v[:, 2] / deep) ** 2)
    far = np.linalg.norm(v, axis=1)
    return np.where(s > 1e-3, (s - 1) * far / np.maximum(s, 1e-3), -r)


def finger(p, name, b, bump=True, count=3):
    """The first count bones of a finger. Without bump it is plain cones."""
    lengths, r = (THUMB_LENGTHS, THUMB_RADII) if name == "thumb" else SHAPE[name][1:]
    tables = TABLES[id(THUMB_OUTLINE if name == "thumb" else OUTLINE)]
    d = None
    for i in range(count):
        m = b[f"{name}_{i + 1}"]
        q = (p - m[:3, 3]) @ m[:3, :3]
        length = lengths[i] - (r[3] * 0.55 if i == 2 else 0)
        c = phalanx(q, length, r[i], r[i + 1], tables[i]) if bump else cone(q, (0, 0, 0), (0, length, 0), r[i], r[i + 1])
        d = c if d is None else smin(d, c, 2.5)
    return d


# How far along the first bones the skin between two fingers reaches.
WEBS = (("index", "middle", 17, 16), ("middle", "ring", 16, 17), ("ring", "little", 17, 15))


def webs(p, b, of=None):
    """The folds of skin between the fingers, or only those of one finger."""
    d = np.full(len(p), 60.0)
    for f, g, along, other in WEBS:
        if of in (None, f, g):
            m, n = b[f + "_1"], b[g + "_1"]
            start = (m @ np.array([SHAPE[f][2][0] * 0.62, along, -2.5, 1]))[:3]
            end = (n @ np.array([-SHAPE[g][2][0] * 0.62, other, -2.5, 1]))[:3]
            d = np.minimum(d, cone(p, start, end, 5.0, 5.0))
    return d


def crotch(p, b):
    """The fold of skin between the thumb and the index finger."""
    start = (b["thumb_1"] @ np.array([4.0, 33, 1.0, 1]))[:3]
    end = np.array(SHAPE["index"][0], float) + (-3, -13, -5)
    middle = (start + end) / 2 + (2.0, -5.0, 0.0)
    return smin(cone(p, start, middle, 8.0, 6.5), cone(p, middle, end, 6.5, 7.5), 4)


def hand(p, b, bump=True):
    d = smin(palm(p), finger(p, "thumb", b, bump), 13)
    d = smin(d, crotch(p, b), 10)
    fingers = np.min([finger(p, f, b, bump) for f in FINGERS], axis=0)
    return smin(d, smin(fingers, webs(p, b), 6), 6)


def bent(p, part, bone, b):
    """What a point of this part should lie on once the fingers are bent. Fingers
    next to each other press flat, and nothing grows together where it only touches."""
    if part == "hand":
        d = smin(palm(p), finger(p, "thumb", b, count=1), 13)
        d = smin(d, crotch(p, b), 10)
        first = np.min([finger(p, f, b, count=1) for f in FINGERS], axis=0)
        return smin(d, smin(first, webs(p, b), 6), 6)
    own = finger(p, part, b)
    if part == "thumb":
        return smin(smin(palm(p), own, 13), crotch(p, b), 10) if bone < 2 else own
    at = FINGERS.index(part)
    for other in FINGERS[max(0, at - 1):at] + FINGERS[at + 1:at + 2]:
        own = np.maximum(own, (own - finger(p, other, b)) * 0.5 + 0.2)
    return smin(palm(p), smin(own, webs(p, b, part), 6), 6) if bone < 2 else own


# --- Surface from a distance field ---

def in_parts(field, p, size=200000):
    """Many points a part at a time, which needs less memory."""
    return np.concatenate([field(p[i:i + size]) for i in range(0, len(p), size)])


def slope(field, p, e=0.25):
    """How fast the field changes, seen from four sides."""
    ways = np.array([(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)], float)
    return sum(in_parts(field, p + way * e)[:, None] * way for way in ways) / (4 * e)


def gradient(field, p, e=0.25):
    g = np.stack([field(p + np.eye(3)[i] * e) - field(p - np.eye(3)[i] * e) for i in range(3)], axis=1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def surface(field, low, high, cell):
    """Surface nets, then a few steps onto the exact surface."""
    # Blocks of points first by their middle: only those near the surface are needed.
    side = 6
    counts = [int(math.ceil((h - l) / cell / side)) for l, h in zip(low, high)]
    shape = tuple(c * side for c in counts)
    axes = [l + np.arange(s) * cell for l, s in zip(low, shape)]
    middles = [a.reshape(-1, side).mean(1) for a in axes]
    blocks = np.stack(np.meshgrid(*middles, indexing="ij"), -1).reshape(-1, 3)
    rough = in_parts(field, blocks)
    values = np.broadcast_to(rough.reshape(counts)[:, None, :, None, :, None], (counts[0], side, counts[1], side, counts[2], side)).astype(np.float32)
    near = np.argwhere(np.abs(rough).reshape(counts) < side * cell * 0.87 * 1.35 + 2.0)
    inner = (np.stack(np.meshgrid(*[np.arange(side)] * 3, indexing="ij"), -1).reshape(-1, 3) * cell)
    corner = np.array(low, float) + near * side * cell
    made = in_parts(field, (corner[:, None] + inner[None]).reshape(-1, 3)).reshape(-1, side, side, side)
    values[near[:, 0], :, near[:, 1], :, near[:, 2], :] = made
    values = values.reshape(shape)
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
    return settle(field, verts, 4, cell), faces


def settle(field, points, rounds, most):
    """Moves points onto the surface, by at most this much each time."""
    for _ in range(rounds):
        value = in_parts(field, points)
        steep = slope(field, points)
        size = np.linalg.norm(steep, axis=1)
        way = steep / np.maximum(size, 1e-9)[:, None]
        points = points - way * np.clip(value / np.maximum(size, 0.7), -most, most)[:, None] * 0.8
    return points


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
    # The skin between two fingers goes half with each.
    belongs = np.exp(-(near - near.min(1, keepdims=True)) / 1.3)
    belongs /= belongs.sum(1, keepdims=True)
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
        s1 = ramp(-9, 10, _along(p, b[f"{f}_1"], REST_BEND[0]))
        parts = _chain(p, f, b, (0, 5.5, 5.0))
        for i in range(3):
            w[:, at[f"{f}_{i + 1}"]] += belongs[:, k] * left * s1 * parts[i]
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


def finger_place(p, f, b):
    """(way along the finger from its knuckle, across it, above its middle) for
    points on the resting hand. Runs on smoothly around the joints."""
    lengths = THUMB_LENGTHS if f == "thumb" else SHAPE[f][1]
    out, before = np.zeros((len(p), 3)), 0.0
    for i, share in enumerate(_chain(p, f, b, (0, 5.0, 4.5))):
        m = b[f"{f}_{i + 1}"]
        q = (p - m[:3, 3]) @ m[:3, :3]
        q[:, 1] += before
        out += q * share[:, None]
        before += lengths[i]
    return out[:, 1], out[:, 0], out[:, 2]


def deform(points, skin, rest, posed):
    """Moves points the same way the game engine will. rest/posed: bone name to matrix."""
    change = np.stack([posed[n] @ np.linalg.inv(rest[n]) for n in BONES])
    mixed = np.einsum("vb,bij->vij", skin, change)
    out = np.einsum("vij,vj->vi", mixed[:, :3, :3], points) + mixed[:, :3, 3]
    return out, mixed
