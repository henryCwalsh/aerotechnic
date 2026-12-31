"""Paints the glove and the sleeve of art/arms.py.

Every point of the glove lies on one of many small flat charts, seen straight
from the side it faces, so the picture is equally sharp everywhere. What is
painted depends only on where a point is on the resting hand, so seams and
stitches run on from chart to chart. Heights are in millimetres.
"""
import math

import numpy as np

import hand as H

# Steepest slope the pictures can hold. The same number is in the shaders.
STEEPEST = 1.6
# Width of the glove's picture in millimetres, picture_size in arm_glove.gdshader.
PICTURE_WIDTH = 580
GAP = 2.4  # Millimetres between two charts.
STITCH = 2.5  # From one stitch to the next.
THICK = 0.38  # Half the width of the thread.
RNG = np.random.default_rng(21)
LATTICE = RNG.random((64, 64, 64)).astype(np.float32)


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def line(x, width):
    return np.exp(-(x / width) ** 2)


def cloud(p, size, octaves=1):
    """Smooth noise from 0 to 1 with features of this size, which may differ per axis."""
    total, weight, amount = 0.0, 1.0, 0.0
    q = np.asarray(p, np.float32) / np.asarray(size, np.float32)
    for k in range(octaves):
        c = q * 2 ** k + 17.3 * k
        i = np.floor(c).astype(np.int64)
        f = (c - i).astype(np.float32)
        f = f * f * (3 - 2 * f)
        value = 0.0
        for corner in range(8):
            d = [(corner >> a) & 1 for a in range(3)]
            share = np.ones(len(c), np.float32)
            for a in range(3):
                share *= f[:, a] if d[a] else 1 - f[:, a]
            value = value + share * LATTICE[tuple((i[:, a] + d[a]) & 63 for a in range(3))]
        total = total + value * weight
        amount += weight
        weight *= 0.5
    return total / amount


# --- Charts ---

def lay_out(points, normals, faces, owner, group, rest, size):
    """Gives every face a chart and every face corner a place in the picture.
    Returns (corner places from 0 to 1, chart of each face, chart names, millimetres per texel)."""
    count = len(faces)
    uv = np.zeros((count, 4, 2))
    chart = np.zeros(count, np.int64)
    names = []
    middle, normal = points[faces].mean(1), normals[faces].mean(1)
    for g in np.unique(group):
        for b, bone in enumerate(H.BONES):
            mine = np.flatnonzero((group == g) & (owner == b))
            if not len(mine):
                continue
            m = np.eye(4) if b < 2 else rest[bone]
            n = normal[mine] @ m[:3, :3]
            ways = np.stack([n[:, 0], -n[:, 0], n[:, 2] * 1.08, -n[:, 2] * 1.08, n[:, 1] * 0.86, -n[:, 1] * 0.86], 1)
            way = ways.argmax(1)
            # Sides of the hand between the fingers would lie on top of each other.
            slot = np.zeros(len(mine), np.int64)
            if b < 2:
                slot = np.where(way < 2, np.floor((middle[mine, 0] + 70) / 11).astype(np.int64), 0)
            local = (points[faces[mine]] - m[:3, 3]) @ m[:3, :3]
            flat = np.where((way < 2)[:, None, None], local[..., [2, 1]], np.where((way < 4)[:, None, None], local[..., [0, 1]], local[..., [0, 2]]))
            for key in np.unique(way * 100 + slot):
                here = way * 100 + slot == key
                chart[mine[here]] = len(names)
                uv[mine[here]] = flat[here]
                names.append((int(g), b, int(key // 100)))
    boxes = np.array([[*uv[chart == c].min((0, 1)), *uv[chart == c].max((0, 1))] for c in range(len(names))])
    wide, tall = (boxes[:, 2] - boxes[:, 0]) + GAP, (boxes[:, 3] - boxes[:, 1]) + GAP
    order = np.argsort(-tall)

    def pack(width):
        """Skyline: each chart goes where it can lie lowest."""
        cells = np.zeros(int(width))
        spots = np.zeros((len(names), 2))
        for c in order:
            w = int(math.ceil(wide[c]))
            if w > len(cells):
                return None, 1e9
            tops = np.lib.stride_tricks.sliding_window_view(cells, w).max(1)
            x = int(tops.argmin())
            spots[c] = (x, tops[x])
            cells[x:x + w] = tops[x] + tall[c]
        return spots, cells.max()

    spots, top = pack(PICTURE_WIDTH)
    if top > PICTURE_WIDTH * size[1] / size[0]:
        raise SystemExit("The glove does not fit into its picture: make PICTURE_WIDTH larger")
    uv += (spots - boxes[:, :2] + GAP / 2)[chart][:, None]
    scale = PICTURE_WIDTH / size[0]
    return uv / (PICTURE_WIDTH, PICTURE_WIDTH * size[1] / size[0]), chart, names, scale


def rasterise(uv, chart, faces, values, size):
    """Values of the corners at every texel that a face covers."""
    width, height = size
    index = np.full((height, width), -1, np.int32)
    out = np.zeros((height, width, values.shape[1]), np.float32)
    xy = uv * size - 0.5
    clash = 0
    for f in range(len(faces)):
        for tri in ((0, 1, 2), (0, 2, 3)):
            a, b, c = xy[f, tri[0]], xy[f, tri[1]], xy[f, tri[2]]
            area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(area) < 1e-9:
                continue
            x0, x1 = max(0, math.floor(min(a[0], b[0], c[0]))), min(width - 1, math.ceil(max(a[0], b[0], c[0])))
            y0, y1 = max(0, math.floor(min(a[1], b[1], c[1]))), min(height - 1, math.ceil(max(a[1], b[1], c[1])))
            x, y = np.arange(x0, x1 + 1)[None, :], np.arange(y0, y1 + 1)[:, None]
            u = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
            v = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
            # A little beyond the edge, so that neighbours never leave a gap.
            inside = (u > -0.08) & (v > -0.08) & (u + v < 1.08)
            if not inside.any():
                continue
            ids = faces[f][list(tri)]
            made = values[ids[0]] + u[..., None] * (values[ids[1]] - values[ids[0]]) + v[..., None] * (values[ids[2]] - values[ids[0]])
            spot = (slice(y0, y1 + 1), slice(x0, x1 + 1))
            old = index[spot]
            clash += int((inside & (old >= 0) & (np.abs(out[spot][..., :3] - made[..., :3]).max(-1) > 3)).sum())
            out[spot][inside] = made[inside]
            old[inside] = chart[f]
    return index, out, clash


def spread(picture, covered):
    """Fills the empty places from what is next to them, coarse to fine."""
    levels = [(picture * covered[..., None], covered.astype(np.float32))]
    while min(levels[-1][1].shape) > 2:
        c, w = levels[-1]
        add = lambda a: a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]
        c, w = add(c), add(w)
        full = np.maximum(w, 1e-6)
        levels.append((c / full[..., None] * np.minimum(w, 1)[..., None], np.minimum(w, 1)))
    c, w = levels[-1]
    filled = c / np.maximum(w, 1e-6)[..., None]
    for c, w in reversed(levels[:-1]):
        up = filled.repeat(2, 0).repeat(2, 1)
        filled = c + up * (1 - w)[..., None]
    return filled


def slopes(height, index, scale):
    """How fast the height changes to the right and upwards, within one chart."""
    out = []
    for axis in (1, 0):
        after, before = np.roll(height, -1, axis), np.roll(height, 1, axis)
        a, b = np.roll(index, -1, axis) == index, np.roll(index, 1, axis) == index
        change = np.where(a, after - height, 0) + np.where(b, height - before, 0)
        out.append(change / np.maximum(a.astype(np.float32) + b, 1) / scale)
    return np.stack(out, -1)


# --- What is on the glove ---

LEATHER = (0.455, 0.345, 0.235)
WORN = (0.60, 0.48, 0.35)
SUEDE = (0.300, 0.225, 0.160)
KNIT = (0.255, 0.265, 0.270)
DARK_KNIT = (0.170, 0.176, 0.182)
NEOPRENE = (0.150, 0.155, 0.162)
RUBBER = (0.105, 0.107, 0.112)
WEBBING = (0.140, 0.143, 0.148)
THREAD = (0.62, 0.50, 0.35)
GREY_THREAD = (0.33, 0.335, 0.335)


class Paint:
    """Colour, height and shine of a list of points, laid on layer by layer."""

    def __init__(self, count):
        self.color = np.zeros((count, 3), np.float32)
        self.height = np.zeros(count, np.float32)
        self.rough = np.full(count, 0.8, np.float32)
        self.open = np.ones(count, np.float32)  # Less in seams and creases.
        self.cloth = np.zeros(count, np.float32)  # Which fine pattern: 0 leather, 1 knit.
        self.fold = np.zeros(count, np.float32)  # Where bending changes the folds.

    def lay(self, share, color, rough, cloth):
        share = share.astype(np.float32)
        self.color += (np.asarray(color, np.float32) - self.color) * share[:, None]
        self.rough += (rough - self.rough) * share
        self.cloth += (cloth - self.cloth) * share

    def seam(self, off, share=1.0, depth=0.55):
        """Two pieces meet at off = 0 and pull each other in."""
        self.height -= depth * line(off, 0.55) * share
        self.height += 0.16 * line(np.abs(off) - 1.5, 0.9) * share
        self.open *= 1 - 0.75 * line(off, 0.6) * share

    def stitches(self, off, along, share=1.0, thread=THREAD):
        far = np.hypot(np.maximum(np.abs((along / STITCH) % 1 - 0.5) * STITCH - 0.76, 0), off)
        on = step(THICK, THICK - 0.14, far) * share
        self.height -= 0.15 * line(off, 0.75) * share
        self.height += 0.34 * np.sqrt(np.clip(1 - (far / THICK) ** 2, 0, 1)) * share
        self.open *= 1 - 0.45 * line(far - THICK - 0.12, 0.2) * share
        self.lay(on, thread, 0.72, 0.0)
        return on


def along_edge(p, n, field):
    """A number that grows by one per millimetre along the edge of a field, however
    it winds over the hand. It jumps where the edge has turned by about 40 degrees."""
    way = np.cross(n, H.gradient(field, p))
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-6)
    ways = np.array([(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) if (i, j, k) > (0, 0, 0)], float)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    best = np.abs(way @ ways.T).argmax(1)
    return (p * ways[best]).sum(1)


def paint_glove(p, n, level, chain, across, finger):
    """level: height above the middle of the finger, towards its back.
    chain: way along the finger from the knuckle. finger is -1 on the hand, 4 for the thumb."""
    out = Paint(len(p))
    x, y, z = p.T
    on_finger, thumb = finger >= 0, finger == 4
    ends = np.array([sum(H.SHAPE[f][1]) - 0.0 for f in H.FINGERS] + [sum(H.THUMB_LENGTHS), 999.0], np.float32)
    end = ends[finger]
    wide = cloud(p, 26, 2)
    small = cloud(p, 5, 2)
    wobble = (cloud(p, 7) - 0.5) * 2
    back = step(-2, 3, level)

    # The back: a stretchy knit.
    out.lay(np.ones(len(p)), KNIT, 0.88, 1.0)
    crumple = 1 - np.abs(cloud(p + (0, 0, 40), (19, 9, 19), 2) - 0.5) * 4
    out.height += 0.42 * np.clip(crumple, 0, 1) ** 2 * back * step(-24, -8, y) * np.where(on_finger, 0.45, 1.0)
    # Between the fingers a darker strip joins back and palm.
    strip = step(3.7, 3.4, level) * np.where(on_finger & ~thumb, step(4, 12, chain) * step(8, 12, end - chain), 0)
    out.lay(strip, DARK_KNIT, 0.92, 1.0)
    out.seam(level - 3.5, strip * step(9.5, 13, end - chain), 0.4)

    # The palm and the fingertips: leather.
    edge = level + 2.6
    # The hollow of the palm is high too, but it faces the palm.
    edge -= 12 * step(0.25, 0.65, -n[:, 2]) * np.where(on_finger, step(16, 6, chain), 1.0) * np.where(thumb, 0, 1)
    tip = np.where(on_finger, end - chain - 11.5 - 0.055 * across ** 2, 40.0)
    edge = np.where(on_finger & (edge > 0), np.minimum(edge, np.maximum(tip, -9)), edge)
    leather = step(0.12, -0.12, edge) * step(-27, -25.5, y)
    out.lay(leather, LEATHER, 0.58, 0.0)
    out.height += 0.35 * step(0.3, -0.5, edge) * step(-27, -25.5, y)
    share = step(-23, -20, y)
    out.seam(edge, share)
    along = np.where(on_finger, np.where((level > 0.5) & (tip < 4), across * 1.1, chain), y * 0.95 + x * 0.25)
    out.stitches(edge + 1.9, along, share)

    # A soft panel with ribs on the back of the hand, that can flex.
    q = np.abs(np.column_stack([x - 3.0 - 0.02 * (y - 40), y - 35])) - (17.5, 17.0) + 6.0
    panel = np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(1), 0) - 6.0
    panel = np.where((z > 2) & ~on_finger, panel, 30)
    inside = step(0.2, -0.2, panel)
    out.lay(inside, NEOPRENE, 0.80, 0.55)
    out.height += 0.7 * step(0.6, -1.6, panel)
    ribs = np.abs(((y - 35 + 0.012 * (x - 3) ** 2) / 6.8 + 0.5) % 1 - 0.5) * 6.8
    grooves = line(ribs, 1.0) * step(-3.0, -5.0, panel)
    out.height -= 0.95 * grooves
    out.open *= 1 - 0.55 * grooves
    out.seam(panel, 1.0, 0.4)
    out.stitches(panel - 1.8, np.arctan2(y - 35, x - 3) * 21, 1.0, GREY_THREAD)

    # A second layer where a weapon rubs: around the crotch of the thumb.
    rest = H.bones(H.rest_pose())
    a = (rest["thumb_1"] @ np.array([5.0, 38, 0, 1]))[:3]
    b = np.array(H.SHAPE["index"][0], float) + (-9, -3, -3)
    m = (a + b) / 2 + (6, -13, 0)
    patch = H.smin(H.cone(p, a, m, 15.0, 17.0), H.cone(p, m, b, 17.0, 11.5), 6)
    patch = np.where(on_finger & ~thumb, np.maximum(patch, chain - 12), patch)
    out.lay(step(0.15, -0.15, patch), SUEDE, 0.80, 0.15)
    out.height += 0.75 * step(0.35, -0.55, patch)
    out.open *= 1 - 0.45 * line(patch - 0.55, 0.5)
    around = along_edge(p, n, lambda q: H.smin(H.cone(q, a, m, 15.0, 17.0), H.cone(q, m, b, 17.0, 11.5), 6))
    out.stitches(patch + 1.9, around, 1.0)
    out.stitches(patch + 4.1, around + 1.3, 1.0)

    # A padded heel, and pads under the knuckles.
    under = ~on_finger & (z < -2)
    e = np.hypot((x - 21) / 14.5, (y - 33) / 23)
    heel = np.where(under, (e - 1) * 17, 30)
    out.lay(step(0.15, -0.15, heel), SUEDE, 0.80, 0.15)
    out.height += (0.5 * step(0.35, -0.55, heel) + 1.0 * np.sqrt(np.clip(1 - e ** 2, 0, 1)))
    out.open *= 1 - 0.45 * line(heel - 0.55, 0.5)
    out.stitches(heel + 1.9, np.arctan2(y - 33, x - 21) * 18, step(20, 10, heel))
    for f, (cx, cy) in zip(H.FINGERS, ((-23, 77), (-6, 79), (11, 76), (26, 69))):
        e = np.hypot((x - cx) / 7.2, (y - cy) / 6.4)
        pad = np.where(under, (e - 1) * 6.8, 30)
        out.lay(step(0.12, -0.12, pad), SUEDE, 0.74, 0.0)
        out.height += 0.7 * np.sqrt(np.clip(1 - e ** 2, 0, 1)) + 0.25 * step(0.3, -0.4, pad)
        out.open *= 1 - 0.4 * line(pad - 0.4, 0.5)

    # Rubber dots for grip on the fingertips.
    u = np.stack([(across / 2.5) % 1 - 0.5, (chain / 4.33) % 1 - 0.5], 1) * (2.5, 4.33)
    w = np.stack([(across / 2.5 + 0.5) % 1 - 0.5, (chain / 4.33 + 0.5) % 1 - 0.5], 1) * (2.5, 4.33)
    dots = np.minimum(np.linalg.norm(u, axis=1), np.linalg.norm(w, axis=1))
    pulp = np.hypot(across / 6.4, (end - chain - 11) / 10)
    where = np.where(on_finger & (level < -1), step(1.0, 0.92, pulp), 0)
    out.lay(step(0.95, 0.75, dots) * where, RUBBER, 0.62, 0.0)
    out.height += 0.32 * np.sqrt(np.clip(1 - (dots / 0.98) ** 2, 0, 1)) * where

    # Folds at the joints: creases on the inside, gathered cloth on the back.
    for f in range(5):
        lengths = H.THUMB_LENGTHS if f == 4 else H.SHAPE[H.FINGERS[f]][1]
        here = finger == f
        if not here.any():
            continue
        c, l, a, k = chain[here], level[here], across[here], wobble[here]
        h, o, fo = np.zeros(len(c)), np.ones(len(c)), np.zeros(len(c))
        stiff = 1 - 0.75 * step(1.5, -1.5, patch[here])  # Two layers fold less.
        for at, inner, outer in ((lengths[0], ((-1.7, 0.55), (1.6, 0.45), (4.6, 0.2)), 3), (lengths[0] + lengths[1], ((0.0, 0.5), (2.6, 0.25)), 1)):
            for off, depth in inner:
                d = c - at - off - k * 0.8 + 0.018 * a ** 2
                mark = step(2, -2, l)
                h -= depth * 1.15 * line(d, 0.85) * mark
                h += depth * 0.45 * line(np.abs(d) - 1.9, 1.2) * mark
                o *= 1 - 0.55 * line(d, 0.9) * mark
            for i in range(-outer, outer + 1):
                d = c - at - i * 2.7 - k * 0.7 - (0.03 * a ** 2 * np.sign(i) if i else 0)
                strength = math.exp(-(i / (outer * 0.8)) ** 2) * step(-1, 4, l)
                h -= 0.55 * strength * line(d, 0.75)
                o *= 1 - 0.45 * strength * line(d, 0.8)
            fo = np.maximum(fo, step(11, 5, np.abs(c - at)))
        out.height[here] += h * stiff
        out.open[here] *= 1 - (1 - o) * stiff
        out.fold[here] = fo * stiff
    palm = under & (y > 5)
    for path, depth in ((np.hypot((x + 30) / 0.92, y - 30) - 37 + wobble * 1.4, 0.55), (y - 66 + 0.10 * x + 0.004 * x * x + wobble * 1.5, 0.45), (y - 57 - 0.35 * x + wobble * 1.5, 0.35)):
        mark = np.where(palm & (heel > 0.5) & (patch > 0.5), step(2, 14, np.abs(heel)) * step(-34, -26, x), 0)
        out.height -= depth * line(path, 0.9) * mark
        out.open *= 1 - 0.5 * line(path, 1.0) * mark
    # Where the strap pulls the glove together at the wrist.
    turn = np.arctan2(z, x)
    pleats = np.sin(turn * 17 + 2.6 * np.sin(turn * 3) + (y + 4) * 0.05)
    out.height += 0.42 * pleats * line(y + 2, 9) * ~on_finger
    out.open *= 1 - 0.25 * np.clip(-pleats, 0, 1) * line(y + 2, 9) * ~on_finger

    # Leather that has been worn: thin wrinkles across the fingers and the palm.
    thin = np.abs(cloud(p + (0, 60, 0), (15, 3.6, 15), 2) - 0.5)
    wrinkles = step(0.05, 0.0, thin) * step(0.45, 0.75, cloud(p + 90, 14)) * leather * (1 - where)
    out.height -= 0.15 * wrinkles
    out.open *= 1 - 0.14 * wrinkles

    # The cuff: ribbed, with bound edges.
    cuff = step(-24.5, -25.5, y)
    out.lay(cuff, NEOPRENE, 0.90, 0.8)
    ribs = np.abs(np.sin(turn * 27))
    out.height += (0.55 * ribs ** 0.7 - 0.2) * step(-27, -29, y) * step(-49.5, -48, y)
    out.open *= 1 - 0.45 * (1 - ribs) ** 3 * step(-27, -29, y) * step(-49.5, -48, y)
    binding = step(-49.2, -49.8, y)
    out.lay(binding, SUEDE, 0.66, 0.0)
    out.seam(y + 49.5, 1.0, 0.5)
    out.stitches(y + 51.4, turn * 30, 1.0)

    # Wear: paler and smoother where it rubs, dirt where it does not.
    hide = 1 - np.clip(out.cloth * 3, 0, 1)
    worn = step(0.50, 0.78, wide * 0.7 + small * 0.3) * hide
    out.color += (np.asarray(WORN, np.float32) - out.color) * (0.40 * worn * step(0.3, 0.5, out.color[:, 0] * 1.3))[:, None]
    out.rough -= 0.10 * worn
    out.color *= (0.84 + 0.32 * wide)[:, None]
    out.height += (small - 0.5) * 0.22 * hide
    out.color *= (1 - 0.45 * (1 - out.open))[:, None]
    return out


def paint_guard(p, n, chain, across, finger):
    """Moulded rubber: ridges on top, lighter where the edges are rubbed."""
    out = Paint(len(p))
    out.lay(np.ones(len(p)), RUBBER, 0.60, 0.3)
    x, y, z = p.T
    knuckle = finger < 0
    best = np.full(len(p), 1e9)
    side, ahead = np.zeros(len(p)), np.zeros(len(p))
    for f in H.FINGERS:
        base = np.array(H.SHAPE[f][0], float)
        near = np.abs(x - base[0] - 0.05 * (y - base[1]))
        mine = near < best
        best = np.where(mine, near, best)
        side, ahead = np.where(mine, x - base[0], side), np.where(mine, y - base[1], ahead)
    flat = step(0.55, 0.85, n[:, 2]) * step(6.2, 5.2, np.abs(side))
    for at in (-20.5, -16.5, -12.5):
        d = np.hypot(np.maximum(np.abs(side) - 3.4, 0), ahead - at - 0.05 * side ** 2)
        slot = step(1.25, 0.75, d) * np.where(knuckle, flat, 0)
        out.height -= 0.75 * slot
        out.open *= 1 - 0.55 * slot
    grooves = np.abs((chain / 4.4) % 1 - 0.5) * 4.4
    slot = np.where(knuckle, 0, step(0.95, 0.5, grooves))
    out.height -= 0.6 * slot
    out.open *= 1 - 0.5 * slot
    small, wide = cloud(p, 3, 2), cloud(p, 16, 2)
    out.color *= (0.85 + 0.35 * wide)[:, None]
    out.color += (0.055 * step(0.55, 0.8, small * 0.5 + wide * 0.5))[:, None]
    out.rough += 0.14 * (wide - 0.5)
    out.color *= (1 - 0.4 * (1 - out.open))[:, None]
    return out


def paint_strap(p, n, tab, loop):
    """Webbing. tab is the distance to the edge of the end that closes the strap."""
    out = Paint(len(p))
    out.lay(np.ones(len(p)), WEBBING, 0.86, 0.85)
    x, y, z = p.T
    turn = np.arctan2(z, x)
    along = turn * 30
    on_tab = step(0.4, -0.2, tab)
    weave = np.abs(np.sin(along * 2.4)) * 0.5 + 0.5 * np.abs(np.sin(y * 2.6))
    out.height += 0.16 * weave
    for edge in (7.4, -7.4):
        out.stitches(y + 15 - edge, along, np.where(loop, 0, 1 - on_tab), GREY_THREAD)
    # The tab is sewn on with a box and a cross, and its far end is rough.
    out.lay(on_tab, (0.185, 0.190, 0.196), 0.93, 0.6)
    out.stitches(tab + 1.7, np.where(np.abs(y + 15) > 6, x, y), on_tab * ~loop, GREY_THREAD)
    for sign in (1, -1):
        cross = ((y + 15) - sign * (x + 12) * 0.75) * 0.8
        box = step(6.8, 6.2, np.abs(x + 12)) * step(5.6, 5.0, np.abs(y + 15))
        out.stitches(cross, x * 1.25, box * on_tab * ~loop, GREY_THREAD)
    out.stitches(np.abs(x + 12) - 7.0, y, step(5.6, 5.0, np.abs(y + 15)) * on_tab * ~loop, GREY_THREAD)
    out.color *= (0.82 + 0.36 * cloud(p, 18, 2))[:, None]
    out.color *= (1 - 0.4 * (1 - out.open))[:, None]
    return out


# --- The sleeve, painted around and along the arm ---

SLEEVE_TOP, SLEEVE_END = -40.0, -484.0
SLEEVE_ROUND = 285.0  # About how far it is around the arm.
BAND = -92.0  # The jacket's own cuff ends here.


def wrap(turn, y, scale, seed, octaves=2):
    """Noise that runs around the arm without a seam. scale = (around, along) in mm."""
    r = 42.0
    q = np.column_stack([np.cos(turn).ravel() * r / scale[0], np.sin(turn).ravel() * r / scale[0], y.ravel() / scale[1] + seed * 7.7])
    return cloud(q, 1.0, octaves).reshape(turn.shape)


def folds(turn, y):
    """Big folds in the cloth: they run around the arm at a slant, pile up behind the
    band and near the elbow, and fade in and out."""
    warp = (wrap(turn, y, (45, 60), 1) - 0.5) * 2
    out = np.zeros_like(y)
    for number, (length, slant, high) in enumerate(((36, 0.9, 4.4), (27, -1.3, 3.2), (48, 1.9, 3.4))):
        phase = y / length + slant * np.sin(turn + 1.7 * number) * 0.42 + warp * 0.55 + number * 0.37
        wave = 1 - np.abs((phase % 1) * 2 - 1)  # Sharp valleys, broad backs.
        there = step(0.38, 0.62, wrap(turn, y, (55, 75), 5 + number))
        out += high * (np.sin(np.clip(wave, 0, 1) * np.pi / 2) - 0.55) * there
    loose = step(BAND - 2, BAND - 26, y)
    piled = 0.75 + 0.55 * np.exp(-((y - BAND + 34) / 30) ** 2) + 0.4 * step(-330, -420, y)
    return out * loose * piled * step(-482, -440, y)  # Smooth at the elbow.


def sleeve_offset(turn, y):
    """How far the cloth is off the arm, in millimetres."""
    band = step(BAND - 1.2, BAND + 0.6, y)
    loose = 2.2 + 3.6 * step(BAND + 1, BAND - 26, y) + 1.5 * step(-150, -300, y)
    return loose + 1.3 * band + folds(turn, y)


def paint_sleeve(size):
    """Returns the slopes, how open and how bright the cloth is. Rows go up the picture
    from the elbow to the wrist."""
    width, height = size
    turn, y = np.meshgrid((np.arange(width) + 0.5) / width * 2 * np.pi - np.pi / 2,
                          SLEEVE_END + (np.arange(height) + 0.5) / height * (SLEEVE_TOP - SLEEVE_END))
    round_way = turn * 42
    h, shade, open_ = np.zeros_like(y), np.ones_like(y), np.ones_like(y)
    # Small folds. The big ones are in the mesh.
    warp = (wrap(turn, y, (22, 30), 11) - 0.5) * 2
    for number, (length, high) in enumerate(((14.0, 1.15), (8.5, 0.50))):
        phase = y / length + 1.1 * np.sin(turn * 2 + number) * 0.5 + warp * 0.9
        wave = np.sin((1 - np.abs((phase % 1) * 2 - 1)) * np.pi / 2)
        there = step(0.42, 0.66, wrap(turn, y, (30, 24), 15 + number)) * step(BAND, BAND - 14, y)
        h += high * wave * there
        open_ *= 1 - 0.30 * there * (1 - wave) ** 2
    # The cloth is gathered into the band.
    gather = step(BAND + 0.5, BAND - 1.5, y) * step(BAND - 34, BAND - 3, y)
    pleat = np.sin(turn * 15 + 1.6 * np.sin(turn * 4) + 0.02 * (y - BAND))
    h += 0.95 * pleat * gather
    open_ *= 1 - 0.42 * np.clip(-pleat, 0, 1) * gather
    big = folds(turn, y)
    open_ *= 1 - 0.40 * step(-0.6, -2.6, big)

    def seam(off, share, depth=0.45):
        nonlocal h, open_
        h = h - depth * line(off, 0.6) * share
        open_ = open_ * (1 - 0.6 * line(off, 0.7) * share)

    def stitches(off, along, share):
        nonlocal h, open_, shade
        far = np.hypot(np.maximum(np.abs((along / STITCH) % 1 - 0.5) * STITCH - 0.76, 0), off)
        h = h + (0.32 * np.sqrt(np.clip(1 - (far / THICK) ** 2, 0, 1)) - 0.22 * line(off, 0.9)) * share
        open_ = open_ * (1 - 0.35 * line(far - THICK - 0.12, 0.25) * share)
        shade = shade * (1 + 0.5 * step(THICK, THICK - 0.14, far) * share)

    seam(y - BAND, 1.0, 0.7)
    for off in (2.2, 4.4):
        stitches(y - BAND - off, round_way, 1.0)
    # A felled seam along the outside of the arm: one edge lies on the other.
    way = (turn - 0.12 - 0.05 * np.sin(y / 60)) * 42
    ridge = step(-0.4, 0.4, way) * step(9.0, 8.0, way)
    behind = step(BAND, BAND - 1, y)
    h += 0.55 * ridge * behind
    seam(way + 0.3, behind, 0.25)
    for off in (1.8, 6.6):
        stitches(way - off, y, behind)
    h += 0.20 * np.sin(y / 3.1 + 2 * warp) * line(way - 4, 7) * behind  # It puckers a little.
    # The tab that closes the band.
    middle = 2.35
    q = np.abs(np.stack([(turn - middle) * 36, y - (BAND + 19)], -1)) - (19.0, 9.5) + 3.0
    tab = np.hypot(*np.moveaxis(np.maximum(q, 0), -1, 0)) + np.minimum(q.max(-1), 0) - 3.0
    h += 1.1 * step(0.4, -0.4, tab)
    open_ *= 1 - 0.5 * line(tab - 0.7, 0.8)
    stitches(tab + 2.0, np.where(np.abs(y - BAND - 19) > 7, round_way, y), step(8, 4, np.abs(tab)))
    wide = wrap(turn, y, (40, 60), 31, 3)
    shade *= 0.86 + 0.28 * wide
    # Rubbed paler on top of the folds, darker in them.
    shade *= 1 + 0.10 * step(0.4, 2.6, big) - 0.12 * (1 - open_)
    around, along = SLEEVE_ROUND / width, (SLEEVE_TOP - SLEEVE_END) / height
    across = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * around)
    up = np.gradient(h, axis=0) / along
    return across, up, open_, shade


def pack_slope(slope):
    return np.clip(slope / STEEPEST * 0.5 + 0.5, 0, 1)
