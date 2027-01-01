"""Paints the glove and the sleeve of art/arms.py.

Every point of the glove lies on one of many small flat charts, seen straight
from the side it faces, so the picture is equally sharp everywhere. What is
painted depends only on where a point is on the resting hand, so seams and
stitches run on from chart to chart. Heights are in millimetres.
"""
import math

import numpy as np

import glove_shape as G
import hand as H
from glove_shape import cloud, line, step

# Steepest slope the pictures can hold. The same number is in the shaders.
STEEPEST = 1.6
# Width of the glove's picture in millimetres, picture_size in arm_glove.gdshader.
PICTURE_WIDTH = 405
GAP = 2.4  # Millimetres between two charts.
STITCH = 2.5  # From one stitch to the next.
THICK = 0.38  # Half the width of the thread.
# --- Charts ---

def calm(way, faces, good, count):
    """Lets single faces look the same way as those around them, where they can."""
    ids = np.arange(len(faces))
    for _ in range(6):
        votes = np.zeros((count, 6))
        for k in range(3):
            np.add.at(votes, (faces[:, k], way), 1.0)
        around = votes[faces[:, :3]].sum(1)
        around[ids, way] += 0.5
        way = np.where(good, around, -1).argmax(1)
    return way


def islands(key, faces, count):
    """A number per face, the same for faces of one key that hang together."""
    out = np.zeros(len(faces), np.int64)
    for k in np.unique(key):
        here = np.flatnonzero(key == k)
        label = np.arange(count)
        while True:
            least = label[faces[here]].min(1)
            new = label.copy()
            for i in range(3):
                np.minimum.at(new, faces[here, i], least)
            if (new == label).all():
                break
            label = new
        out[here] = label[faces[here, 0]]
    return out



def lay_out(points, normals, faces, owner, group, rest, size, larger):
    """Gives every face a chart and every face corner a place in the picture.
    larger says which groups are drawn how many times larger than the others.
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
            way = calm(ways.argmax(1), faces[mine], ways > np.minimum(0.45, ways.max(1, keepdims=True) - 1e-6), len(points))
            # Sides of the hand between the fingers would lie on top of each other.
            slot = np.zeros(len(mine), np.int64)
            if b < 2:
                slot = np.where(way < 2, np.floor((middle[mine, 0] + 70) / 11).astype(np.int64), 0)
            local = (points[faces[mine]] - m[:3, 3]) @ m[:3, :3]
            flat = np.where((way < 2)[:, None, None], local[..., [2, 1]], np.where((way < 4)[:, None, None], local[..., [0, 1]], local[..., [0, 2]]))
            hang = islands(way * 100 + slot, faces[mine], len(points))
            for key, island in np.unique(np.column_stack([way * 100 + slot, hang]), axis=0):
                here = (way * 100 + slot == key) & (hang == island)
                chart[mine[here]] = len(names)
                uv[mine[here]] = flat[here] * larger.get(int(g), 1.0)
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
    print("PACKED", len(names), "charts, %.0f of %.0f mm high" % (top, PICTURE_WIDTH * size[1] / size[0]))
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

LEATHER = (0.375, 0.285, 0.205)
POLISHED = (0.290, 0.215, 0.150)
WORN = (0.520, 0.420, 0.320)
SUEDE = (0.215, 0.200, 0.185)
KNIT = (0.232, 0.240, 0.246)
DARK_KNIT = (0.140, 0.145, 0.150)
RIB = (0.165, 0.170, 0.176)
RUBBER = (0.128, 0.130, 0.134)
SCUFFED = (0.300, 0.298, 0.290)
WEBBING = (0.150, 0.153, 0.156)
THREAD = (0.47, 0.41, 0.31)
GREY_THREAD = (0.30, 0.305, 0.305)
DUST = (0.43, 0.395, 0.345)
GRIME = (0.085, 0.070, 0.056)
FLESH = (0.655, 0.490, 0.390)
BLUSH = (0.640, 0.400, 0.320)
PALE = (0.735, 0.585, 0.475)
NAIL = (0.715, 0.530, 0.440)
# Where the leather of the palm ends at the wrist.
WRIST = 16.0
# The fine patterns, see arm_glove.gdshader: 0 leather, 0.5 none, 1 knit.
NONE = 0.5


class Paint:
    """Colour, height and shine of a list of points, laid on layer by layer."""

    def __init__(self, count):
        self.color = np.zeros((count, 3), np.float32)
        self.height = np.zeros(count, np.float32)
        self.rough = np.full(count, 0.8, np.float32)
        self.open = np.ones(count, np.float32)  # Less in seams and creases.
        self.cloth = np.zeros(count, np.float32)  # Which fine pattern.
        self.fold = np.zeros(count, np.float32)  # Where bending changes the folds.
        self.skin = np.zeros(count, np.float32)  # Bare skin, or a nail above 0.9.

    def tint(self, share, color):
        self.color += (np.asarray(color, np.float32) - self.color) * np.asarray(share, np.float32)[:, None]

    def lay(self, share, color, rough, cloth):
        share = share.astype(np.float32)
        self.tint(share, color)
        self.rough += (rough - self.rough) * share
        self.cloth += (cloth - self.cloth) * share

    def seam(self, off, share=1.0, depth=0.55):
        """Two pieces meet at off = 0 and pull each other in."""
        self.height -= depth * line(off, 0.5) * share
        self.height += 0.20 * line(np.abs(off) - 1.4, 0.9) * share
        self.open *= 1 - 0.75 * line(off, 0.55) * share

    def stitches(self, off, along, share=1.0, thread=THREAD, pucker=1.0):
        """Each stitch goes into the cloth at both ends and pulls it down, so the cloth
        beside the row swells up between them."""
        n = np.floor(along / STITCH)
        odd = np.sin(n * 12.9898) * 43758.5453 % 1 - 0.5  # No stitch is like the last one.
        s = (along / STITCH - n - 0.5) * STITCH
        across = off + s * odd * 0.16
        far = np.hypot(np.maximum(np.abs(s) - 0.72, 0), across)
        on = step(THICK, THICK - 0.16, far) * share
        hole = np.hypot((np.abs(s) - STITCH / 2) / 0.42, off / 0.36)
        self.height -= (0.30 * line(off, 0.85) + 0.32 * line(hole, 1.0)) * share * pucker
        self.height += 0.16 * pucker * np.cos(s * 2 * np.pi / STITCH) * line(np.abs(off) - 1.3, 1.1) * (1 + odd) * share
        self.height += 0.36 * np.sqrt(np.clip(1 - (far / THICK) ** 2, 0, 1)) * (1 - 0.35 * np.abs(s)) * share
        twist = 0.5 + 0.5 * np.sin((s + across * 1.3) * 2 * np.pi / 0.42)
        self.height += 0.05 * twist * on
        self.open *= 1 - (0.50 * line(far - THICK - 0.10, 0.22) + 0.5 * line(hole, 0.8)) * share
        self.lay(on, thread, 0.74, NONE)
        self.color *= (1 - on * (0.22 * (1 - twist) + 0.25 * np.abs(odd)))[:, None]


def along_edge(p, n, field):
    """A number that grows by one per millimetre along the edge of a field, however
    it winds over the hand. It jumps where the edge has turned by about 40 degrees."""
    way = np.cross(n, H.gradient(field, p))
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-6)
    ways = np.array([(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) if (i, j, k) > (0, 0, 0)], float)
    ways /= np.linalg.norm(ways, axis=1, keepdims=True)
    best = np.abs(way @ ways.T).argmax(1)
    return (p * ways[best]).sum(1)


def laid_flat(p, n, field):
    """Distance to the edge of a field, measured on the cloth however it is turned."""
    steep = H.slope(field, p)
    along = steep - n * (steep * n).sum(1, keepdims=True)
    return field(p) / np.clip(np.linalg.norm(along, axis=1), 0.3, 1.0)


def paint_skin(p, n, level, chain, across, finger):
    """A bare fingertip: joint, pad and nail. Redder where the blood is near the skin."""
    out = Paint(len(p))
    wide, small = cloud(p, 9, 2), cloud(p, 2.2, 2)
    out.skin[:] = 0.8
    out.lay(np.ones(len(p)), FLESH, 0.56, NONE)
    for k, f in enumerate(G.NAMES):
        here = np.flatnonzero(finger == k)
        if not len(here):
            continue
        q, c, a, l = p[here], chain[here], across[here], level[here]
        lengths, r = G.sizes(f)
        joint, e = c - sum(lengths[:2]), sum(lengths) - c
        up = step(-0.45, 0.30, l / r[3])
        d, way = G.nail(f, c, a, l)
        part = Paint(len(here))
        part.color[:], part.rough[:], part.cloth[:], part.skin[:] = out.color[here], 0.56, NONE, 0.8
        # Colour zones.
        part.tint(0.70 * line(joint, 5.0) * up * step(0.2, 0.7, wide[here] * 0.5 + 0.35), BLUSH)
        tip = step(13, 1, e)
        part.tint(0.75 * tip * (1 - up) * step(0.25, 0.7, wide[here]), BLUSH)
        part.tint(0.55 * line(d - 1.0, 1.6) * up, BLUSH)
        part.tint(0.45 * (1 - up) * line(e - 8, 4.0) * line(a, 3.6), PALE)  # Pressed.
        part.tint(0.30 * (1 - up) * line(joint - 3, 4), PALE)
        part.color *= (0.90 + 0.20 * wide[here])[:, None]
        part.color *= (1 + 0.10 * (small[here] - 0.5) * np.array([0.6, 1.2, 1.2])[:, None]).T
        # Skin is a net of fine lines. On the back they run around the joint.
        bent = (cloud(q + 30, 3.0) - 0.5) * 1.6
        one = np.abs(((joint + a * 0.55 + bent) / 0.72) % 1 - 0.5) * 2
        two = np.abs(((joint - a * 0.62 - bent) / 0.80) % 1 - 0.5) * 2
        net = np.maximum(step(0.45, 0.0, one), step(0.45, 0.0, two))
        skin = step(0.3, 0.9, d) * up
        part.height -= 0.022 * net * skin
        part.open *= 1 - 0.07 * net * skin
        # Wrinkles of loose skin on the joint, deeper in the middle.
        bow = a * a * 0.024
        for i, at in enumerate((-4.6, -3.3, -2.1, -0.9, 0.3, 1.4, 2.6, 4.0)):
            off = joint - at - bow * np.sign(at + 0.4) - (cloud(q + i * 9, 3.5) - 0.5) * 1.7
            deep = np.exp(-(at / 3.4) ** 2) * step(0.25, 0.6, cloud(q + i * 31, 4.5)) * step(0.2, 0.8, up)
            part.height -= 0.26 * deep * line(off, 0.30)
            part.height += 0.10 * deep * line(off - 0.6, 0.4)
            part.open *= 1 - 0.42 * deep * line(off, 0.32)
            part.tint(0.35 * deep * line(off, 0.4), BLUSH)
        # The two lines inside the joint.
        for at, deep in ((-1.0, 1.0), (1.0, 0.65), (4.6, 0.25), (-4.4, 0.25)):
            off = joint - at + bow * 0.6 - (cloud(q + at * 7, 5) - 0.5) * 1.4
            there = deep * step(0.7, 0.15, up)
            part.height -= 0.24 * there * line(off, 0.28)
            part.open *= 1 - 0.50 * there * line(off, 0.32)
            part.tint(0.55 * there * line(off, 0.5), (0.56, 0.31, 0.25))
        # Fingerprint: ridges that loop around the middle of the pad.
        bx, by = a + 0.6, (e - 7.5) * 0.72
        loop = np.hypot(bx, np.maximum(by, by * 0.35)) + (cloud(q + 70, 5) - 0.5) * 1.8
        ridges = np.cos(loop * 2 * np.pi / 0.50)
        pulp = (1 - step(0.25, 0.6, up)) * step(2.0, 4.0, joint)
        part.height += 0.013 * ridges * pulp
        part.open *= 1 - 0.04 * (1 - ridges) * pulp
        # A hair-thin scar here, dry skin there, and dirt that stays in the lines.
        part.rough += 0.10 * (small[here] - 0.5) + 0.12 * (wide[here] - 0.5)
        part.rough -= 0.07 * pulp * tip
        dirt = (1 - part.open) * 0.9 + 0.22 * step(0.55, 0.8, cloud(q + 11, 6, 3)) * (1 - 0.5 * up)
        part.tint(np.clip(dirt, 0, 0.55) * 0.55, (0.30, 0.19, 0.145))
        # The nail.
        plate = step(0.18, -0.18, d)
        half = 7.0 if f == "thumb" else r[3] * 0.70
        part.height *= 1 - plate
        part.open = part.open * (1 - plate) + plate
        part.tint(plate, NAIL)
        part.tint(plate * 0.45 * step(0.22, 0.10, way + 0.05 * (a / half) ** 2 * 4), (0.86, 0.72, 0.66))  # The moon.
        part.tint(plate * 0.35 * line(way - 0.80, 0.10), BLUSH)
        edge = 0.875 + 0.02 * np.sin(a * 1.9 + k)
        part.tint(plate * step(edge - 0.015, edge + 0.02, way) * 0.9, (0.800, 0.735, 0.640))
        part.tint(plate * 0.75 * step(0.955, 0.99, way), (0.33, 0.25, 0.19))  # Dirt below the edge.
        part.height += plate * (0.009 * np.sin(a * 5.3 + k) * np.sin(a * 2.1) + 0.02 * small[here])
        part.rough = part.rough * (1 - plate) + plate * (0.33 + 0.10 * small[here])
        part.skin += plate * 0.2
        rim = line(d - 0.15, 0.30) * (l > 0) * step(0.97, 0.85, way)
        part.open *= 1 - 0.38 * rim
        part.open *= 1 - 0.55 * (l > 0) * step(0.96, 1.0, way) * step(2.0, 0.6, d)
        part.tint(0.36 * rim, (0.42, 0.22, 0.17))
        cuticle = line(d - 0.5, 0.35) * step(0.25, 0.05, way) * (l > 0)
        part.tint(0.45 * cuticle, (0.86, 0.70, 0.60))
        part.rough += 0.12 * cuticle
        # Dark under the edge of the glove.
        part.open *= 1 - 0.65 * step(1.8, 0.0, G.past_hem(f, c, a, l))
        for layer, value in vars(part).items():
            getattr(out, layer)[here] = value
    out.color *= (1 - 0.30 * (1 - out.open))[:, None]
    return out


def paint_glove(p, n, level, chain, across, finger, shells):
    """level: height above the middle of the finger, towards its back.
    chain: way along the finger from the knuckle. finger is -1 on the hand, 4 for the thumb.
    shells: distance to the knuckle guard's shells."""
    out = Paint(len(p))
    x, y, z = p.T
    on_finger, thumb = finger >= 0, finger == 4
    wide = cloud(p, 26, 2)
    small = cloud(p, 5, 2)
    nap = cloud(p, 0.55, 2)
    wobble = (cloud(p, 7) - 0.5) * 2
    past = np.full(len(p), -99.0)
    for k, f in enumerate(G.NAMES):
        here = finger == k
        past[here] = G.past_hem(f, chain[here], across[here], level[here])

    def suede(share, color=SUEDE):
        """Short nap: dull, brushed lighter and darker in patches."""
        out.lay(share, color, 0.90, NONE)
        brushed = cloud(p, (9, 5, 9), 3)
        out.color *= (1 + share * (0.55 * (brushed - 0.5) + 0.35 * (nap - 0.5)))[:, None]
        out.height += 0.05 * nap * share

    # The back: a stretchy knit.
    out.lay(np.ones(len(p)), KNIT, 0.90, 1.0)
    # Between the fingers a darker, thinner strip joins back and palm.
    strip = step(3.7, 3.4, level) * np.where(on_finger & ~thumb, step(4, 12, chain), 0)
    out.lay(strip, DARK_KNIT, 0.93, 1.0)
    out.seam(level - 3.5, strip, 0.4)

    # The palm: leather.
    edge = level + 2.6
    # The hollow of the palm is high too, but it faces the palm.
    edge -= 12 * step(0.25, 0.65, -n[:, 2]) * np.where(on_finger, step(16, 6, chain), 1.0) * np.where(thumb, 0, 1)
    # It ends where the wrist begins, and the wrist is knit all around.
    wrist = np.where(on_finger & ~thumb, -99.0, WRIST - y - 0.006 * x * x + 14 * step(-15, -25, x))
    across_it = wrist > edge
    edge = np.maximum(edge, wrist)
    leather = step(0.12, -0.12, edge)
    out.lay(leather, LEATHER, 0.68, 0.0)
    out.height += 0.35 * step(0.3, -0.5, edge)
    share = step(-4.2, -5.2, past)
    out.seam(edge, share)
    along = np.where(on_finger, chain, np.where(across_it, x, y * 0.95 + x * 0.25))
    out.stitches(edge + 1.7, along, share)
    hide = leather.copy()

    # The knuckle guard sits on a yoke of suede with a double row of stitches.
    back = (z > 2) & ~(on_finger & (chain > 16))
    yoke = shells - 7.5
    yoke = np.where(back & ~thumb, np.maximum(yoke, np.where(on_finger, chain - 5, -20)), 30)
    suede(step(0.15, -0.15, yoke))
    out.height += 0.55 * step(0.3, -0.5, yoke)
    out.open *= 1 - 0.45 * line(yoke - 0.45, 0.45)
    for row in (1.5, 3.3):
        out.stitches(yoke + row, x * 1.1 + y * 0.35 + row, 1.0, GREY_THREAD)
    # A stretch panel in the middle of the back: soft ribs that are sewn in.
    q = np.abs(np.column_stack([x - 3.0 - 0.02 * (y - 34), y - 33])) - (9.5, 13.0) + 4.0
    panel = np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(1), 0) - 4.0
    panel = np.where((z > 2) & ~on_finger, panel, 30)
    inside = step(0.2, -0.2, panel)
    out.lay(inside, DARK_KNIT, 0.92, 1.0)
    ribs = np.abs(np.sin((y - 33 + 0.6 * wobble + 0.01 * (x - 3) ** 2) * np.pi / 3.1))
    out.height += (0.75 * ribs ** 0.6 - 0.45) * inside * step(0, -2.0, panel)
    out.open *= 1 - 0.50 * (1 - ribs) ** 3 * step(0, -2.0, panel)
    out.seam(panel, 1.0, 0.45)
    out.stitches(panel - 1.6, along_edge(p, n, lambda q: box_edge(q)), 1.0, GREY_THREAD)

    # A second layer where a weapon rubs: around the crotch of the thumb.
    rest = G.REST
    a = (rest["thumb_1"] @ np.array([5.0, 38, 0, 1]))[:3]
    b = np.array(H.SHAPE["index"][0], float) + (-9, -3, -3)
    m = (a + b) / 2 + (6, -13, 0)
    crotch = lambda q: H.smin(H.cone(q, a, m, 15.0, 17.0), H.cone(q, m, b, 17.0, 11.5), 6)
    patch = laid_flat(p, n, crotch)
    patch = np.where(on_finger & ~thumb, np.maximum(patch, chain - 12), patch)
    suede(step(0.15, -0.15, patch), (0.245, 0.195, 0.150))
    hide *= 1 - step(0.15, -0.15, patch)
    out.height += 0.75 * step(0.35, -0.55, patch)
    out.open *= 1 - 0.45 * line(patch - 0.55, 0.5)
    around = along_edge(p, n, crotch)
    out.stitches(patch + 1.7, around, 1.0)
    out.stitches(patch + 3.7, around + 1.3, 1.0)

    # A padded heel, and pads under the knuckles.
    under = ~on_finger & (z < -2)
    e = np.hypot((x - 21) / 14.5, (y - 33) / 23)
    heel = np.where(under, (e - 1) * 17, 30)
    suede(step(0.15, -0.15, heel), (0.245, 0.195, 0.150))
    hide *= 1 - step(0.15, -0.15, heel)
    out.height += 0.5 * step(0.35, -0.55, heel) + 0.9 * np.sqrt(np.clip(1 - e ** 2, 0, 1))
    out.open *= 1 - 0.45 * line(heel - 0.55, 0.5)
    share = step(20, 10, heel)
    out.stitches(heel + 1.7, np.arctan2(y - 33, x - 21) * 18, share)
    out.stitches(heel + 3.7, np.arctan2(y - 33, x - 21) * 16, share)
    for f, (cx, cy) in zip(H.FINGERS, ((-23, 77), (-6, 79), (11, 76), (26, 69))):
        e = np.hypot((x - cx) / 7.2, (y - cy) / 6.4)
        pad = np.where(under, (e - 1) * 6.8, 30)
        out.height += 0.6 * np.sqrt(np.clip(1 - e ** 2, 0, 1)) 
        out.open *= 1 - 0.12 * line(pad, 1.2)

    # Where each finger is cut off the edge is turned in and sewn down with two rows.
    hem = step(-G.HEM_WIDE - 0.25, -G.HEM_WIDE + 0.15, past)
    out.open *= 1 - 0.50 * line(past + G.HEM_WIDE + 0.3, 0.45)
    out.height += 0.22 * hem
    radius = np.hypot(across, level)
    turn = np.arctan2(level, across) * np.maximum(radius, 5)
    out.stitches(past + 2.7, turn, hem, GREY_THREAD)
    fray = step(-0.55, 0.05, past + 0.5 * (cloud(p, 0.8, 2) - 0.5))
    out.tint(0.18 * fray, DUST)
    out.rough += 0.08 * fray
    out.open *= 1 - 0.7 * line(past - 0.3, 0.45)

    # Creases inside the joints. What is large about the folds is in the shape.
    for k, f in enumerate(G.NAMES):
        here = finger == k
        if not here.any():
            continue
        c, l, a_, w = chain[here], level[here], across[here], wobble[here]
        h, o = np.zeros(len(c)), np.ones(len(c))
        stiff = 1 - 0.75 * step(1.5, -1.5, patch[here])  # Two layers fold less.
        at = G.sizes(f)[0][0]
        mark = step(2, -2, l)
        for off, depth in ((-2.6, 0.22), (0.3, 0.40), (2.0, 0.22), (4.0, 0.34), (6.4, 0.15)):
            d = c - at - off - w * 0.9 + 0.014 * a_ ** 2
            h -= depth * line(d, 0.55) * mark
            h += depth * 0.35 * line(np.abs(d) - 1.4, 0.8) * mark
            o *= 1 - 0.8 * depth * line(d, 0.7) * mark
        out.height[here] += h * stiff
        out.open[here] *= 1 - (1 - o) * stiff
        out.fold[here] = step(11, 5, np.abs(c - at)) * stiff

    # Leather that has been worn: thin wrinkles across the fingers and the palm.
    for size, deep, number in (((11, 3.2, 11), 0.10, 0), ((5, 8, 5), 0.08, 120), ((4, 2.2, 4), 0.07, 240)):
        thin = np.abs(cloud(p + (number, 60, 0), size, 2) - 0.5)
        wrinkles = step(0.055, 0.0, thin) * step(0.40, 0.70, cloud(p + 90 + number, 14)) * hide
        out.height -= deep * wrinkles
        out.open *= 1 - 1.2 * deep * wrinkles

    # The cuff: ribbed knit that hangs in soft waves, with a folded tape around its edge.
    turn = np.arctan2(z, x)
    cuff = step(-24.5, -25.5, y)
    out.lay(cuff, RIB, 0.93, 1.0)
    slant = turn * 27 + 0.35 * np.sin(y * 0.16 + turn * 3) + 0.5 * wobble
    ribs = np.abs(np.sin(slant))
    there = step(-26, -28, y) * step(-49.0, -47.5, y)
    out.height += (0.50 * ribs ** 0.7 - 0.2) * there
    out.open *= 1 - 0.45 * (1 - ribs) ** 3 * there
    tape = step(-48.6, -49.0, y + 0.3 * wobble)
    suede(tape, (0.150, 0.148, 0.146))
    out.seam(y + 48.6, 1.0, 0.45)
    out.stitches(y + 50.2, turn * 32, 1.0, GREY_THREAD)

    # Polish where things are gripped: the finger pads, the edge of the palm and along
    # its lines. There the leather is dark and smooth. Elsewhere it is scuffed pale.
    grip = np.where(on_finger, step(1, -5, level) * (0.55 + 0.45 * line(np.abs(chain % 27 - 13), 7)), step(-3, -9, z) * (0.45 + 0.35 * step(20, 45, y)))
    grip = np.clip(grip * (0.35 + 1.1 * wide), 0, 1) * hide
    out.tint(0.60 * grip, POLISHED)
    out.rough -= 0.20 * grip
    worn = step(0.55, 0.80, small * 0.6 + wide * 0.4) * hide * (1 - grip)
    out.tint(0.40 * worn, WORN)
    out.rough += 0.10 * worn
    out.height += (small - 0.5) * 0.22 * hide
    # Sweat and oil darken the hems and the crotch of the thumb, dust stays in the
    # knit of the back and on top of the folds.
    out.tint(0.45 * step(0.35, 0.75, wide * 0.5 + small * 0.5) * np.maximum(step(-9, -1, past), 0.7 * step(2, -9, patch)), GRIME)
    dusty = step(0.48, 0.80, cloud(p + 200, (17, 23, 17), 3)) * step(0, 5, z) * (1 - hide)
    out.tint(0.24 * dusty, DUST)
    out.color *= (0.84 + 0.32 * wide)[:, None]
    out.tint(0.35 * (1 - out.open), GRIME)
    out.color *= (1 - 0.35 * (1 - out.open))[:, None]
    return out


def box_edge(p):
    """Outline of the stretch panel, for its stitches."""
    q = np.abs(np.column_stack([p[:, 0] - 3.0 - 0.02 * (p[:, 1] - 34), p[:, 1] - 33])) - (9.5, 13.0) + 4.0
    return np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(1), 0) - 4.0


def moulded(out, p, top):
    """Rubber from a mould: fine stipple, rubbed smooth and pale on top, dust in the corners."""
    small, wide = cloud(p, 2.6, 3), cloud(p, 15, 2)
    stipple = cloud(p, 0.5)
    out.height += 0.05 * stipple * (1 - 0.7 * top)
    out.rough += 0.16 * (wide - 0.5) + 0.06 * (stipple - 0.5)
    out.color *= (0.86 + 0.28 * wide)[:, None]
    rubbed = top * step(0.42, 0.72, small * 0.6 + wide * 0.4)
    out.tint(0.42 * rubbed, SCUFFED)
    out.rough -= 0.10 * top * (1 - rubbed)
    # Scratches lie mostly across the hand, in bundles.
    for i, (cx, cy) in enumerate(((1.0, 0.22), (0.9, -0.15), (1.0, 0.5))):
        off = np.abs(cloud(np.column_stack([(p[:, 0] * cx + p[:, 1] * cy) / 14, (p[:, 1] * cx - p[:, 0] * cy) / 0.9, p[:, 2] * 0 + i * 5]), 1.0) - 0.5)
        cut = step(0.035, 0.0, off) * step(0.52, 0.72, cloud(p + 60 * (i + 1), 7)) * top
        out.height -= 0.07 * cut
        out.tint(0.35 * cut, SCUFFED)
    dust = step(0.45, 0.75, wide * 0.4 + small * 0.6)
    out.tint(0.40 * (1 - out.open) * dust, DUST)
    out.color *= (1 - 0.35 * (1 - out.open))[:, None]
    return out


def paint_guard(p, n, shells):
    """The knuckle guard, and the grip at the end of the strap."""
    out = Paint(len(p))
    out.lay(np.ones(len(p)), RUBBER, 0.62, NONE)
    x, y, z = p.T
    knuckle = y > 20
    best = np.full(len(p), 1e9)
    side, ahead = np.zeros(len(p)), np.zeros(len(p))
    for f in H.FINGERS:
        base = np.array(H.SHAPE[f][0], float)
        near = np.abs(x - base[0] - 0.05 * (y - base[1]))
        mine = near < best
        best = np.where(mine, near, best)
        side, ahead = np.where(mine, x - base[0], side), np.where(mine, y - base[1], ahead)
    # Slim vents in each shell, behind the knuckle.
    flat = step(0.45, 0.75, n[:, 2]) * step(-2.6, -3.2, shells) * knuckle
    for at, long in ((-2.3, 1.6), (0.0, 2.8), (2.3, 1.6)):
        d = np.hypot(side - at, np.maximum(np.abs(ahead + 14.5) - long, 0))
        slot = step(0.75, 0.40, d) * flat
        out.height -= 0.8 * slot
        out.open *= 1 - 0.7 * slot
    # A line from the mould runs around every shell, and stitches through the flange.
    out.open *= 1 - 0.45 * line(shells - 0.5, 0.7) * knuckle
    out.stitches(shells - 1.9, x * 1.1 + y * 0.35, step(0.4, 0.8, n[:, 2]) * knuckle, GREY_THREAD, 0.6)
    return moulded(out, p, step(-2.0, -5.0, shells) * knuckle)


def paint_pad(p, n, side, along, edge):
    """The plate on the back of a finger."""
    out = Paint(len(p))
    out.lay(np.ones(len(p)), RUBBER, 0.62, NONE)
    top = step(-2.0, -2.8, edge)
    out.open *= 1 - 0.35 * line(edge + 1.1, 0.6)
    return moulded(out, p, top)


def paint_strap(p, n, tab, loop):
    """Webbing. tab is the distance to the edge of the end that closes the strap."""
    out = Paint(len(p))
    out.lay(np.ones(len(p)), WEBBING, 0.84, NONE)
    x, y, z = p.T
    turn = np.arctan2(z, x)
    along = np.where(loop, y, turn * 32)
    across = np.where(loop, x, y)
    on_tab = step(0.4, -0.2, tab) * ~loop
    # Thick threads over and under each other, in a basket of 1.7 by 1.1 millimetres.
    row = np.floor(across / 1.1)
    bump = np.abs(np.sin((along / 1.7 + (row % 2) * 0.5) * np.pi)) * np.sqrt(np.abs(np.sin(across / 1.1 * np.pi)))
    plain = 1 - on_tab
    out.height += 0.30 * bump * plain
    out.open *= 1 - 0.40 * (1 - bump) ** 2 * plain
    for edge in (7.9, -7.9):
        out.stitches(y + 15 - edge, turn * 32, np.where(loop, 0, plain), GREY_THREAD)
    # The tab is suede on top. It is sewn on with a box and a cross.
    nap, brushed = cloud(p, 0.55, 2), cloud(p, (9, 5, 9), 3)
    out.lay(on_tab, SUEDE, 0.91, NONE)
    out.color *= (1 + on_tab * (0.5 * (brushed - 0.5) + 0.3 * (nap - 0.5)))[:, None]
    out.height += 0.05 * nap * on_tab
    out.stitches(tab + 1.5, np.where(np.abs(y + 15) > 6, x, y), on_tab, GREY_THREAD)
    middle = np.abs(x + 12) - 6.2
    for sign in (1, -1):
        cross = ((y + 15) - sign * (x + 12) * 0.85) * 0.76
        box = step(0.2, -0.4, middle) * step(5.6, 5.0, np.abs(y + 15))
        out.stitches(cross, x * 1.3, box * on_tab, GREY_THREAD)
    out.stitches(middle, y, step(6.0, 5.6, np.abs(y + 15)) * on_tab, GREY_THREAD)
    wide = cloud(p, 18, 2)
    out.color *= (0.82 + 0.36 * wide)[:, None]
    # Rubbed pale along its edges.
    rubbed = step(0.35, 0.65, cloud(p, 4, 3))
    out.tint(0.35 * rubbed * np.maximum(line(tab, 0.8) * ~loop, line(np.abs(y + 15) - 9.6, 0.7) * plain * ~loop), DUST)
    out.tint(0.30 * (1 - out.open), GRIME)
    out.color *= (1 - 0.35 * (1 - out.open))[:, None]
    return out


# --- The sleeve, painted around and along the arm ---

SLEEVE_TOP, SLEEVE_END = -40.0, -484.0
SLEEVE_ROUND = 285.0  # About how far it is around the arm.
BAND = -92.0  # The jacket's own cuff ends here.
# The points of its mesh: so many around the arm, in rows at these places along it.
AROUND = 80
ROWS = np.concatenate([np.linspace(SLEEVE_END, -330, 21), np.linspace(-324, BAND - 4, 44), np.array([-1.6, 0.2, 2.0, 10.0]) + BAND, np.linspace(BAND + 22, SLEEVE_TOP - 4, 4)])


def wrap(turn, y, scale, seed, octaves=2):
    """Noise that runs around the arm without a seam. scale = (around, along) in mm."""
    r = 42.0
    q = np.column_stack([np.cos(turn).ravel() * r / scale[0], np.sin(turn).ravel() * r / scale[0], y.ravel() / scale[1] + seed * 7.7])
    return cloud(q, 1.0, octaves).reshape(turn.shape)


def folds(turn, y):
    """Big folds in the cloth. They run around the arm at a slant, sharp on top with
    broad valleys between them, and run into each other. They pile up behind the band
    and at the elbow, where the arm bends, and are pulled long in the middle."""
    warp = (wrap(turn, y, (45, 60), 1) - 0.5) * 2
    rows = []
    for number, (length, slant, high) in enumerate(((37, 1.25, 1.0), (29, -1.75, 0.85), (58, 3.0, 1.0))):
        phase = y / length + slant * np.sin(turn + 1.7 * number) * 0.42 + warp * 1.05 + number * 0.37
        there = step(0.40, 0.66, wrap(turn, y, (40, 52), 5 + number))
        rows.append(G.fold(phase) * there * high)
    out = G.both(G.both(rows[0], rows[1], 0.16), rows[2], 0.16)
    loose = step(BAND - 2, BAND - 24, y)
    gathered = np.exp(-((y - BAND + 30) / 26) ** 2)
    # Right behind the band the cloth hangs over in folds that run along the arm too.
    bag = G.fold(turn * 1.4324 + 0.5 * np.sin(turn * 2 + 1) + warp * 0.5 + y * 0.008) * np.exp(-((y - BAND + 12) / 12) ** 2)
    piled = 5.4 + 2.8 * gathered + 2.6 * step(-330, -420, y)
    return ((out - 0.30) * piled + 2.4 * bag) * loose * step(-482, -440, y)  # Smooth at the elbow.


# The launcher's two straps on the left arm, in arm space, see art/gear.py.
STRAPS = ((-267.0, -245.0), (-135.0, -113.0))
STRAPPED = 4.2


def strapped(turn, y):
    """(how far under a strap of the launcher, 0 to 1; how close beside it)."""
    lower = step(0.45, 0.10, np.sin(turn))
    under = sum(step(a - 2.5, a + 1, y) * step(b + 2.5, b - 1, y) for a, b in STRAPS) * lower
    near = sum(np.exp(-((y - (a + b) / 2) / 24) ** 2) for a, b in STRAPS) * lower
    return under, near


def sleeve_offset(turn, y, left=False):
    """How far the cloth is off the arm, in millimetres."""
    band = step(BAND - 1.2, BAND + 0.6, y)
    loose = 2.2 + 3.6 * step(BAND + 1, BAND - 26, y) + 1.5 * step(-150, -300, y)
    # Nothing that is sewn from two layers of cloth is quite round.
    uneven = (0.7 * np.sin(turn * 2 + 1) + 0.5 * np.sin(turn * 5 + y * 0.06)) * step(-300, BAND, y)
    out = loose + 1.3 * band + folds(turn, y) + uneven
    if left:
        under, near = strapped(turn, y)
        # It swells up beside a strap and is gathered towards it.
        pleats = G.fold(turn * 2.8648 + 0.4 * np.sin(turn * 3))
        out = out + near * (1.4 + 1.8 * pleats)
        out = out + (np.minimum(out, STRAPPED) - out) * under
    return out


def sharper(turn, y, around, along):
    """The slopes of the big folds that the triangles are too coarse for."""
    whole = sleeve_offset(turn, y)
    exact = (np.roll(whole, -1, 1) - np.roll(whole, 1, 1)) / (2 * around), np.gradient(whole, axis=0) / along
    at, rows = np.meshgrid(np.arange(AROUND) / AROUND * 2 * np.pi, ROWS)
    points = sleeve_offset(at, rows)
    seen = (np.roll(points, -1, 1) - np.roll(points, 1, 1)) / (2 * SLEEVE_ROUND / AROUND), np.gradient(points, ROWS, axis=0)
    # How the mesh is shaded: evenly from point to point.
    u = (turn / (2 * np.pi) * AROUND) % AROUND
    v = np.interp(y, ROWS, np.arange(len(ROWS)))
    i, k = np.floor(u).astype(int) % AROUND, np.minimum(np.floor(v).astype(int), len(ROWS) - 2)
    fu, fv, j = u - np.floor(u), v - k, (i + 1) % AROUND
    between = lambda a: (a[k, i] * (1 - fu) + a[k, j] * fu) * (1 - fv) + (a[k + 1, i] * (1 - fu) + a[k + 1, j] * fu) * fv
    return [whole_slope - between(part) for whole_slope, part in zip(exact, seen)]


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
        wave = G.fold(phase)
        there = step(0.42, 0.66, wrap(turn, y, (30, 24), 15 + number)) * step(BAND, BAND - 14, y)
        h += high * wave * there
        open_ *= 1 - 0.30 * there * (1 - wave) ** 2
    # The cloth is gathered into the band.
    gather = step(BAND + 0.5, BAND - 1.5, y) * step(BAND - 34, BAND - 3, y)
    pleat = np.sin(turn * 15 + 1.6 * np.sin(turn * 4) + 0.02 * (y - BAND))
    h += 0.55 * (G.fold((turn * 15 + 1.6 * np.sin(turn * 4) + 0.02 * (y - BAND)) / (2 * np.pi)) * 2 - 0.8) * gather
    open_ *= 1 - 0.22 * np.clip(-pleat, 0, 1) * gather
    big = folds(turn, y)
    open_ *= 1 - 0.30 * step(0.6, -2.2, big)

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
    shade *= 1 + 0.12 * step(2.2, 4.8, big) * (0.5 + wide) - 0.10 * (1 - open_)
    around, along = SLEEVE_ROUND / width, (SLEEVE_TOP - SLEEVE_END) / height
    across = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * around)
    up = np.gradient(h, axis=0) / along
    more = sharper(turn, y, around, along)
    return across + more[0], up + more[1], open_, shade


def pack_slope(slope):
    return np.clip(slope / STEEPEST * 0.5 + 0.5, 0, 1)
