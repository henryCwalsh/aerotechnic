"""The concrete city around the map Brutal: models/maps/brutal_skyline.glb.

Every side of the yard has its own landmark, so that you know which way you look:
    north (-Z)  the Stack: two piled up towers with bridges between them
    east  (+X)  the Drop: a chasm full of piers, walkways and stairs under one long beam
    south (+Z)  the Mushrooms: three round towers on columns above a stepped plaza
    west  (-X)  the Terraces: housing in steps, with an elevated road in front
Between them stand a waffle slab (north-west), a slab with its own lift tower (north-east)
and cooling towers with silos (south-west). Simpler towers and flat silhouettes follow.

Nobody ever walks here. Faces that cannot be seen from anywhere inside the yard are left
out, so from outside it looks like a film set.
"""
import map_textures  # Fills TILE, the size of every texture.
from mapkit import *

EYES = np.array([(x, y, z) for x in (-33, 33) for y in (0, 70) for z in (-57, 57)], float)
R = np.random.default_rng(12)
FLOOR = 3.3
# The chasm in the east.
DROP_X, DROP_Z, DEEP = (44.0, 178.0), (-100.0, 215.0), -72.0
# The middle of the elevated road.
ROAD = [(-128, 420), (-104, 300), (-74, 190), (-62, 118), (-58, 60), (-57, 0), (-56, -60), (-54, -118), (-57, -170), (-78, -260), (-100, -420)]
ROAD_Y = 23.0
RUST, SOOT = vec(0.22, 0.44, 0.60), vec(0.42, 0.44, 0.46)


def pick(low, high):
    return float(R.uniform(low, high))


def chance(p):
    return R.random() < p


def ground_at(x, z):
    return DEEP if DROP_X[0] < x < DROP_X[1] and DROP_Z[0] < z < DROP_Z[1] else 0.0


class City(Model):
    """A Model without the faces nobody can see, and with corners that get darker down in
    the chasm, because no light reaches it there."""

    def seen(self, p, n):
        """p and n as they are around the current place."""
        n = self.matrix @ np.asarray(n, float)
        return float((EYES @ n).max()) > float(n @ (self.origin + self.matrix @ np.asarray(p, float)))

    def face(self, points, mat, color=1.0, grain=None, normals=None, uvs=None, flip=False):
        p = [np.asarray(q, float) for q in points]
        n = np.zeros(3)
        for i in range(1, len(p) - 1):
            a, b = p[i] - p[0], p[i + 1] - p[0]
            n += (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
        if not self.seen(p[0], -n if flip else n):
            return
        if mat not in ("window_warm", "lamp"):
            y = np.array([self.origin[1] + float(self.matrix[1] @ q) for q in p])
            if y.min() < -1:
                dark = 1 - 0.72 * np.clip(-y / 62, 0, 1) ** 0.8
                color = np.broadcast_to(np.asarray(color, float) if np.ndim(color) else np.full(3, float(color)), (len(p), 3)) * dark[:, None]
        super().face(p, mat, color, grain, normals, uvs, flip)


# --- Walls ---

def dirty(tint, w, h, dirt, rust):
    """A colour for each place on a wall: streaks that start at the top and fade downwards."""
    seed = R.random(3) * 50
    kind = SOOT * (1 - rust) + RUST * rust

    def color(x, y):
        run = 0.5 + 0.5 * math.sin(x * 1.93 + seed[0]) * math.sin(x * 0.71 + seed[1])
        long = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(x * 1.13 + seed[2]))
        down = max(0.0, 1 - (h - y) / max(1.0, h * long))
        foot = 0.10 * max(0.0, 1 - y / 9)
        return tint * (1 - dirt * run * down * kind) * (1 - foot)
    return color


def pierced(m, w, h, holes=(), mat="panel_concrete", tint=1.0, dirt=0.55, rust=0.0, step=4.0, lit=0.06):
    """A wall with real recesses. It looks to +Z and stands on the middle of its foot.
    holes are (x0, x1, y0, y1, depth, what is in it), and must not touch each other."""
    if not m.seen((0, 0, 0), (0, 0, 1)):
        return
    tint = np.ones(3) * tint
    color = dirty(tint, w, h, dirt, rust)
    cuts = lambda low, high, ends, most: _cuts([low, high] + ends, most)
    xs = cuts(-w / 2, w / 2, [q for one in holes for q in one[:2]], step)
    ys = cuts(0, h, [q for one in holes for q in one[2:4]], max(step * 2.2, h / 9))
    for x0, x1 in zip(xs, xs[1:]):
        for y0, y1 in zip(ys, ys[1:]):
            x, y = (x0 + x1) / 2, (y0 + y1) / 2
            if any(a < x < b and c < y < d for a, b, c, d, _, _ in holes):
                continue
            m.face([(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0)], mat, pick(0.93, 1.05) * np.array([color(x0, y0), color(x1, y0), color(x1, y1), color(x0, y1)]))
    for x0, x1, y0, y1, deep, what in holes:
        z = -deep
        m.quad((x0, y0, 0), (x1, y0, 0), (x1, y0, z), (x0, y0, z), mat, tint * 0.95)
        m.quad((x0, y1, z), (x1, y1, z), (x1, y1, 0), (x0, y1, 0), mat, tint * 0.42)
        m.quad((x0, y0, z), (x0, y1, z), (x0, y1, 0), (x0, y0, 0), mat, tint * 0.66)
        m.quad((x1, y0, 0), (x1, y1, 0), (x1, y1, z), (x1, y0, z), mat, tint * 0.66)
        with m.at((x0 + x1) / 2, y0, z):
            fill(m, x1 - x0, y1 - y0, deep, what, lit)


def _cuts(ends, most):
    ends = sorted({round(e, 3) for e in ends})
    out = [ends[0]]
    for a, b in zip(ends, ends[1:]):
        n = max(1, math.ceil((b - a) / most))
        out += [a + (b - a) * (i + 1) / n for i in range(n)]
    return out


def fill(m, w, h, deep, what, lit):
    """What you see at the back of a recess: around the middle of its foot, at its back."""
    back = lambda mat, tint=1.0: m.quad((-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, h, 0), (-w / 2, h, 0), mat, tint)
    if what == "win":
        back("window_warm" if chance(lit) else "window_dark")
    elif what == "glass":  # A long window: panes with bars between them, some lit.
        n = max(1, round(w / 1.7))
        for i in range(n):
            x0, x1 = -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n
            m.quad((x0, 0, 0), (x1, 0, 0), (x1, h, 0), (x0, h, 0), "window_warm" if chance(lit) else "window_dark")
            if i:
                with m.at(x0, 0, 0.02):
                    m.box((0.14, h, 0.14), "steel", 0.8, skip="-z-y+y")
    elif what == "louvre":
        back("dark_concrete", 0.45)
        n = max(2, round(h / 0.55))
        for i in range(n):
            y = h * (i + 0.15) / n
            m.quad((-w / 2, y, deep * 0.7), (w / 2, y, deep * 0.7), (w / 2, y + 0.34, deep * 0.35), (-w / 2, y + 0.34, deep * 0.35), "dark_concrete", 1.0)
    elif what == "pipes":  # Upright, with clamps.
        back("dark_concrete", 0.55)
        x = -w / 2 + 0.35
        while x < w / 2 - 0.3:
            r = pick(0.09, 0.26)
            m.tube([(x + r, 0, deep * 0.45), (x + r, h, deep * 0.45)], r, "rust" if chance(0.3) else "steel", pick(0.75, 1.0), 6, caps=False)
            x += 2 * r + pick(0.08, 0.5)
        for i in range(max(1, int(h / 5))):
            with m.at(0, (i + 0.5) * h / max(1, int(h / 5)), deep * 0.45):
                m.box((w, 0.22, 0.75), "steel", 0.7, skip="-z-x+x")
    elif what == "runs":  # Lying pipes, one above the other.
        back("dark_concrete", 0.5)
        y = 0.25
        while y < h * 0.8:
            r = pick(0.10, 0.24)
            m.tube([(-w / 2, y + r, deep * 0.5), (w / 2, y + r, deep * 0.5)], r, "rust" if chance(0.25) else "steel", pick(0.75, 1.0), 6, caps=False)
            y += 2 * r + pick(0.06, 0.35)
    elif what == "loggia":  # A balcony inside the wall.
        n = max(2, round(w / 2.2))
        for i in range(n):
            x0, x1 = -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n
            m.quad((x0, 0, 0), (x1, 0, 0), (x1, h, 0), (x0, h, 0), "window_warm" if chance(lit) else "window_dark")
            if i:
                with m.at(x0, 0, 0):
                    m.box((0.18, h, 0.18), "dark_concrete", 0.9, skip="-z-y+y")
        with m.at(0, 0, deep - 0.28):
            m.box((w, 1.05, 0.2), "raw_concrete", 0.95, skip="-y-x+x")
    else:
        back("dark_concrete", 0.4)


def body(m, w, h, d, holes=None, mat="panel_concrete", tint=1.0, dirt=0.55, rust=0.0, step=4.0, lit=0.06, roof=True, under=False, foot=0.0):
    """A block with four pierced walls, and a roof with an edge around it. holes: a function
    of (side, width) that gives the holes: 0 looks to +Z, 1 to +X, 2 to -Z and 3 to -X."""
    with m.at(0, foot, 0):
        for side in range(4):
            wide, away = (w, d / 2) if side % 2 == 0 else (d, w / 2)
            with m.at(ry=90 * side), m.at(0, 0, away):
                if m.seen((0, 0, 0), (0, 0, 1)):
                    pierced(m, wide, h, holes(side, wide) if holes else (), mat, tint, dirt, rust, step, lit)
        if under:
            m.quad((-w / 2, 0, -d / 2), (w / 2, 0, -d / 2), (w / 2, 0, d / 2), (-w / 2, 0, d / 2), mat, np.ones(3) * tint * 0.42)
        if roof:
            rim(m, w, h, d, mat, np.ones(3) * tint)


def rim(m, w, h, d, mat, tint, deep=1.1, thick=0.45):
    """A flat roof behind a low wall."""
    x, z, a, b = w / 2, d / 2, w / 2 - thick, d / 2 - thick
    for one, two, three, four in (((-x, z), (x, z), (a, b), (-a, b)), ((x, z), (x, -z), (a, -b), (a, b)), ((x, -z), (-x, -z), (-a, -b), (a, -b)), ((-x, -z), (-x, z), (-a, b), (-a, -b))):
        m.quad(*[(q[0], h, q[1]) for q in (one, two, three, four)], mat, np.clip(tint * 1.05, 0, 1))
        m.quad((four[0], h - deep, four[1]), (three[0], h - deep, three[1]), (three[0], h, three[1]), (four[0], h, four[1]), mat, tint * 0.75, flip=True)
    m.quad((-a, h - deep, b), (a, h - deep, b), (a, h - deep, -b), (-a, h - deep, -b), "raw_concrete", tint * 0.72)


def roof_things(m, w, d, h, n=3, mast=False):
    """Lift houses, vents and pipes on a roof. They stand beside each other in a row."""
    y = h - 1.1
    x = -w / 2 + 2
    for _ in range(n):
        wide = min(pick(3, 7), w / 2 + 0 - x + w / 2 - 2.0)
        if wide < 2:
            break
        deep, high = pick(3, max(3.5, d * 0.55)), pick(2.8, 6)
        with m.at(x + wide / 2, y, pick(-0.12, 0.12) * d):
            if chance(0.6):
                body(m, wide, high, deep, lambda s, q: [(-q / 2 + 0.6, q / 2 - 0.6, 0.8, high - 0.9, 0.35, "louvre")] if chance(0.6) else [], "raw_concrete", pick(0.85, 1))
            else:
                for i in range(2):
                    with m.at(-wide / 4 + i * wide / 2, 0, 0):
                        m.lathe([(0.9, 0), (0.9, high * 0.6), (1.2, high * 0.62), (1.2, high * 0.75)], "steel", 0.9, 10)
        x += wide + pick(0.8, 2.5)
    if mast:
        m.beam((w * 0.3, y, 0), (w * 0.3, y + mast, 0), 0.35, 0.35, "steel", 0.8)
        for i in range(3):
            m.beam((w * 0.3 - 1.4, y + mast * (0.5 + 0.17 * i), 0), (w * 0.3 + 1.4, y + mast * (0.5 + 0.17 * i), 0), 0.12, 0.12, "steel", 0.8)
        with m.at(w * 0.3, y + mast, 0):
            m.sphere(0.45, "lamp", sides=6, rings=4)


def windows(w, h, wide=1.6, high=1.5, gap=1.5, foot=1.0, floor=FLOOR, deep=0.45, what="win", side=1.2, every=1.0):
    """Rows of the same window. every: the share of them that is there."""
    n = max(1, int((w - 2 * side + gap) / (wide + gap)))
    start = -(n * wide + (n - 1) * gap) / 2
    return [(start + i * (wide + gap), start + i * (wide + gap) + wide, foot + k * floor, foot + k * floor + high, deep, what)
            for k in range(int((h - foot - high - 0.6) / floor) + 1) for i in range(n) if every >= 1 or chance(every)]


def mixed(w, h):
    """The wall of a machine you live in: upright bays that each hold something else."""
    holes, x = [], -w / 2 + 0.9
    bands = h > 13 and chance(0.65)
    low = 1.0
    if bands:  # One long recess under all of them.
        holes.append((-w / 2 + 1.4, w / 2 - 1.4, 1.2, 3.6, 1.2, "runs" if chance(0.6) else "glass"))
        low = 4.8
    while x < w / 2 - 2.6:
        wide = min(pick(3.0, 7.5), w / 2 - 0.9 - x)
        if w / 2 - 0.9 - (x + wide) < 2.6:
            wide = w / 2 - 0.9 - x
        kind = R.choice(["slits", "slits", "windows", "louvre", "pipes", "loggia", "blank", "eyes"])
        a, b = x + 0.4, x + wide - 0.4
        if kind == "slits":
            y = low + pick(0, 2)
            while y < h - 1.8:
                holes.append((a, b if chance(0.6) else (a + b) / 2, y, y + 0.7, 0.6, "win"))
                y += FLOOR * int(R.integers(1, 3))
        elif kind == "windows":
            holes += [((a + b) / 2 + q[0], (a + b) / 2 + q[1], low + q[2], low + q[3], q[4], q[5]) for q in windows(b - a, h - low, side=0.2)]
        elif kind == "louvre":
            top = min(h - 1.2, low + pick(6, 14))
            holes.append((a, b, low + 0.4, top, 0.8, "louvre"))
            if h - top > 5:
                holes.append((a + 0.6, a + 2.0, top + 1.6, top + 3.0, 0.6, "win"))
        elif kind == "pipes":
            holes.append((a, min(b, a + 4.2), low, h - 1.4, 1.3, "pipes"))
        elif kind == "loggia":
            y = low
            while y < h - 3.4:
                holes.append((a, b, y, y + 2.7, 1.6, "loggia"))
                y += FLOOR + 0.2
        elif kind == "eyes":
            for y in np.arange(low + 1, h - 1.5, FLOOR * 2):
                holes.append((a + 0.3, a + 1.3, float(y), float(y) + 1.0, 0.7, "win"))
        x += wide
    return holes


# --- Things of human size, to show how big the rest is ---

def rail(m, a, b, tint=0.8, post=2.6):
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = max(1, round(float(np.linalg.norm(b - a)) / post))
    for y in (0.55, 1.1):
        m.beam(a + UP * y, b + UP * y, 0.07, 0.07, "steel", tint, skip="-y+y")
    for i in range(n + 1):
        p = a + (b - a) * i / n
        m.beam(p, p + UP * 1.1, 0.07, 0.07, "steel", tint, up=(1, 0, 0), skip="-y+y")


def walkway(m, a, b, w=2.4, doors=""):
    """A steel bridge between two points at its deck, with a lattice under it. doors: "a", "b"
    or both, for the ends that come out at a wall."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    way, long = unit(b - a), float(np.linalg.norm(b - a))
    side = unit(np.cross(way, UP)) * w / 2
    m.beam(a - UP * 0.09, b - UP * 0.09, w - 0.1, 0.14, "steel", 0.85)
    n = max(2, round(long / 3.2))
    for s in (-1, 1):
        m.beam(a + s * side - UP * 0.15, b + s * side - UP * 0.15, 0.14, 0.42, "rust", 0.9)
        rail(m, a + s * side, b + s * side)
        if long > 9:
            m.beam(a + s * side - UP * 1.7 + way * 1.5, b + s * side - UP * 1.7 - way * 1.5, 0.16, 0.16, "steel", 0.8)
            for i in range(n):
                p, q = a + way * long * i / n + s * side, a + way * long * (i + 1) / n + s * side
                low, high = (p - UP * 0.3, q - UP * 1.7) if i % 2 == 0 else (p - UP * 1.7, q - UP * 0.3)
                m.beam(low, high, 0.10, 0.10, "steel", 0.8, skip="-y+y")
    for i in range(1, max(2, round(long / 13))):
        with m.at(*(a + way * long * i / max(2, round(long / 13)) + side * 1.02 + UP * 1.15)):
            m.sphere(0.16, "lamp", sides=6, rings=4)
    for name, p, out in (("a", a, b - a), ("b", b, a - b)):
        if name in doors:
            x, z = (np.sign(out[0]), 0) if abs(out[0]) > abs(out[2]) else (0, np.sign(out[2]))
            with m.at(p[0] + x * 0.3, p[1] - 0.3, p[2] + z * 0.3, ry=math.degrees(math.atan2(x, z))):
                body(m, 3.6, 3.5, 1.8, lambda s, q: [(-0.85, 0.85, 0.32, 2.7, 0.9, "win")] if s == 0 else [], "raw_concrete", 0.95, roof=False, under=True, lit=0.5)
                m.quad((-1.8, 3.5, 0.9), (1.8, 3.5, 0.9), (1.8, 3.5, -0.9), (-1.8, 3.5, -0.9), "raw_concrete", 0.9)


def steps(m, a, b, w=1.8):
    """A long steel stair from a up to b, open below."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = max(2, round((b[1] - a[1]) / 0.26))
    way = unit(vec(b[0] - a[0], 0, b[2] - a[2]))
    side = np.cross(way, UP) * w / 2
    for s in (-1, 1):
        m.beam(a + s * side - UP * 0.1, b + s * side - UP * 0.1, 0.12, 0.40, "rust", 0.95)
        rail(m, a + s * side, b + s * side)
    run = float(np.linalg.norm((b - a) * (1, 0, 1))) / n
    for i in range(n):
        p = a + (b - a) * (i + 0.5) / n
        m.quad(p - side - way * run * 0.6, p + side - way * run * 0.6, p + side + way * run * 0.6, p - side + way * run * 0.6, "steel", 0.95)
        m.quad(p - side - way * run * 0.6 - UP * 0.08, p + side - way * run * 0.6 - UP * 0.08, p + side - way * run * 0.6, p - side - way * run * 0.6, "steel", 0.6)


def lamp_post(m, x, z, y=0.0, h=6.0):
    with m.at(x, y, z):
        m.cylinder(0.11, h, "steel", 0.7, 6, caps=False)
        for a in (0, 120, 240):
            with m.at(ry=a), m.at(0, h, 0.75):
                m.beam((0, -0.3, -0.7), (0, -0.05, 0), 0.08, 0.08, "steel", 0.7)
                m.sphere(0.34, "lamp", sides=8, rings=5)


def tree(m, x, z, y=0.0, h=7.0):
    with m.at(x, y, z, ry=pick(0, 360)):
        m.cylinder(0.22, h * 0.55, "dark_concrete", (0.8, 0.65, 0.5), 5, top=0.12, caps=False)
        for i in range(4):
            r = h * pick(0.17, 0.27)
            with m.at(pick(-1, 1) * h * 0.15, h * (0.5 + 0.11 * i), pick(-1, 1) * h * 0.15):
                m.sphere(r, "leaves", pick(0.8, 1.0), 7, 4)


def planter(m, x, z, w, d, y=0.0, trees=1):
    with m.at(x, y, z):
        m.box((w, 0.9, d), "board_concrete", pick(0.85, 1), skip="-y")
        with m.at(0, 0.9, 0):
            m.box((w - 0.7, 0.25, d - 0.7), "leaves", 0.8, skip="-y")
        for i in range(trees):
            tree(m, (i + 0.5) / trees * w - w / 2, 0, 0.9, pick(5, 8.5))


def porthole(m, r, long=0.8, lit=0.1):
    """A round window in a thick ring, looking to +Z."""
    with m.at(basis=turn((1, 0, 0), 90)):
        m.lathe([(r * 1.3, -0.4), (r * 1.3, long), (r, long), (r, 0.3)], "raw_concrete", 0.95, 14, smooth=False, caps=False)
    m.face([(r * math.cos(t), r * math.sin(t), 0.4) for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)], "window_warm" if chance(lit) else "window_dark")


def bracket(m, x, y, out, drop, w=1.7, thick=1.9, tint=0.9):
    """A strut from the wall behind (z 0) to the underside of what hangs out over it at y."""
    m.beam((x, y - drop, -0.6), (x, y + 0.2, out), w, thick, "board_concrete", tint, skip="+y-y")


# --- North: the Stack ---

def stacked(m, core, height, blocks):
    """A tower of blocks that hang out from a core. blocks: (x, z, width, depth, from, to)."""
    w, d = core
    body(m, w, height, d, lambda s, q: mixed(q, height), "board_concrete", 0.86, 0.7)
    roof_things(m, w, d, height, 3, mast=15)
    for i, (x, z, bw, bd, y0, y1) in enumerate(blocks):
        mat, tint = (("panel_concrete", "raw_concrete", "board_concrete")[i % 3], pick(0.88, 1.0))
        with m.at(x, 0, z):
            body(m, bw, y1 - y0, bd, lambda s, q: mixed(q, y1 - y0), mat, tint, 0.65, rust=pick(0, 0.4), under=y0 > 0, foot=y0)
        if y0 <= 0:
            continue
        # Struts below what hangs out, on each side that hangs out far enough.
        for side, (wide, half, out) in enumerate(((min(w, bw), d / 2, z + bd / 2 - d / 2), (min(d, bd), w / 2, x + bw / 2 - w / 2), (0, 0, 0), (min(d, bd), w / 2, bw / 2 - x - w / 2))):
            if out < 2.5:
                continue
            with m.at(ry=90 * side), m.at(0, 0, half):
                n = max(2, round(wide / 5.5))
                for k in range(n):
                    bracket(m, -wide / 2 + wide * (k + 0.5) / n, y0, out * 0.8, min(9, out * 1.15))


def closed_bridge(m, a, b, w, h, lit=0.15):
    """A bridge you walk inside of, held by frames that go all around it."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    long, mid = float(np.linalg.norm(b - a)), (a + b) / 2
    way = unit(b - a)
    with m.at(*mid, ry=math.degrees(math.atan2(-way[2], way[0]))):
        n = max(2, round(long / 7.5))
        bay = long / n
        holes = lambda s, q: [h_ for i in range(n) for h_ in ((-q / 2 + i * bay + 0.8, -q / 2 + (i + 1) * bay - 0.8, h * 0.52, h * 0.80, 0.7, "glass"),
                                                              (-q / 2 + i * bay + 0.8, -q / 2 + (i + 1) * bay - 0.8, h * 0.10, h * 0.36, 0.9, "runs"))] if s % 2 == 0 else []
        body(m, long, h, w, holes, "panel_concrete", 0.95, 0.7, lit=lit, under=True)
        for i in range(n + 1):
            x = -long / 2 + min(max(i * bay, 0.7), long - 0.7)
            for z in (-1, 1):
                with m.at(x, -0.9, z * (w / 2 + 0.25)):
                    m.box((1.2, h + 1.5, 0.9), "raw_concrete", 0.92)
            with m.at(x, -0.9, 0):
                m.box((1.2, 0.9, w), "raw_concrete", 0.75, skip="+y+z-z")


def gallery(m, long, y, out=3.2):
    """A balcony for pipes along a wall that looks to +Z, with struts, pipes and a rail."""
    with m.at(0, y, out / 2 - 0.2):
        m.box((long, 0.7, out), "raw_concrete", 0.9)
    for i in range(max(2, round(long / 6))):
        n = max(2, round(long / 6))
        bracket(m, -long / 2 + long * (i + 0.5) / n, y, out * 0.8, 3.6, 0.8, 0.9)
    for i, r in enumerate((0.34, 0.2, 0.26)):
        m.tube([(-long / 2, y + 1.05 + i * 0.05, 0.6 + i * 0.75), (long / 2, y + 1.05 + i * 0.05, 0.6 + i * 0.75)], r, "rust" if i == 1 else "steel", 0.9, 7)
    rail(m, (-long / 2, y + 0.7, out - 0.35), (long / 2, y + 0.7, out - 0.35))


def north(m):
    with m.at(-31, 0, -126):
        stacked(m, (20, 20), 112, [(0, 1, 30, 30, 0, 17), (4, 4, 24, 26, 27, 45), (-2, 7, 27, 24, 54, 70), (5, 3, 29, 26, 82, 101)])
    with m.at(33, 0, -118):
        stacked(m, (18, 19), 86, [(1, 2, 28, 27, 0, 22), (-3, 6, 24, 23, 31, 47), (2, 3, 27, 25, 58, 78)])
    closed_bridge(m, (-15.8, 57, -119), (18.4, 59, -114), 7, 8.5)
    closed_bridge(m, (-14.8, 32, -127), (19.4, 34, -122), 5.5, 6)
    # The low part between the towers, with pipe galleries.
    with m.at(1, 0, -122):
        body(m, 33, 26, 18, lambda s, q: mixed(q, 26), "board_concrete", 0.9, 0.7)
        roof_things(m, 33, 18, 26, 4)
        with m.at(0, 0, 9):
            gallery(m, 31, 13.5)
    with m.at(4, 0, -110):
        body(m, 17, 11, 6, lambda s, q: mixed(q, 11), "panel_concrete", 0.95)
    with m.at(-31, 0, -110):
        gallery(m, 28, 11.3, 3.6)
    # Pipes that climb along the front of the right tower.
    for i, r in enumerate((0.55, 0.4, 0.28, 0.4)):
        x = 21.5 + i * 1.35
        path = smooth([(x, 22, -102.8), (x, 50, -105.2 + 1.2), (x, 56.5, -104.6)], 1)
        m.tube([(x, 21, -104.3), (x, 29.4, -104.3), (x, 30.6, -102.6), (x, 31, -99.4), (x, 48, -99.4), (x, 48.8, -100.5), (x, 49.2, -107.8), (x, 58.4, -107.8)], r, "rust" if i == 1 else "steel", 0.9, 7)
    for y in (34, 39, 44):
        with m.at(23.6, y, -99.7):
            m.box((6.4, 0.35, 1.1), "steel", 0.7)
    # The court in front of it: a street, and pipes on trestles beside it.
    with m.at(-0.2, -0.1, -87):
        m.box((86.4, 0.2, 9), "dark_concrete", 0.95, skip="-y")
    for z in (-81.8, -92.2):
        with m.at(-0.2, -0.1, z):
            m.box((86.4, 0.45, 1.4), "raw_concrete", 0.95, skip="-y")
    for i, r in enumerate((0.55, 0.35, 0.45)):
        m.tube([(-40, 3.6 + r, -66 - i * 1.4), (30, 3.6 + r, -66 - i * 1.4), (31.5, 3.6 + r, -67 - i * 1.4), (31.5, 3.6 + r, -104)][:3 if i else 4], r, "rust" if i == 1 else "steel", 0.95, 8)
    for x in range(-38, 32, 10):
        with m.at(x, 0, -67.4):
            m.box((0.7, 3.4, 0.9), "raw_concrete", 0.9, skip="-y")
            with m.at(0, 3.3, 0):
                m.box((0.9, 0.35, 4.6), "raw_concrete", 0.95)
    for x, w in ((-22, 9), (-4, 7), (12, 10)):
        planter(m, x, -76, w, 3, trees=2)
    for x in (-34, -14, 6, 26):
        lamp_post(m, x, -70)


# --- South: the Mushrooms ---

def drum(m, profile, mat, sides=36, tint=1.0):
    """A lathe in upright strips, each with its own shade, like the boards it was cast in."""
    for i in range(sides):
        m.lathe(profile, mat, tint * pick(0.86, 1.02), 1, start=360 * i / sides, sweep=360 / sides, caps=False)
    r, y = profile[-1]
    if r > 0.01:
        m.face([(r * math.sin(t), y, r * math.cos(t)) for t in np.linspace(0, 2 * math.pi, sides, endpoint=False)], "raw_concrete", 0.8)


def fins(m, r, y, h, n, wide=0.5, out=0.6, mat="board_concrete", tint=0.9):
    for i in range(n):
        with m.at(ry=360 * i / n), m.at(0, y, r + out / 2 - 0.15):
            m.box((wide, h, out + 0.3), mat, tint * pick(0.94, 1.05), skip="-y-z")


def mushroom(m, rc, height, rd, hd, second=0, ribs=22):
    """A round tower: a column, a drum on top with a dark gap in it, and maybe one lower down."""
    neck = height - hd
    drum(m, [(rc, 0), (rc, neck - 3)], "board_concrete", 28, 0.95)
    fins(m, rc, 0, ribs, 26, 0.55, 0.6)
    y = ribs + 6.0
    while y < neck - 8:
        m_band = [(rc + 0.02, y), (rc + 0.18, y), (rc + 0.18, y + 0.35), (rc + 0.02, y + 0.35)]
        with m.at():
            m.lathe(m_band, "dark_concrete", 0.8, 28, smooth=False, caps=False)
        y += 9
    # Underside in steps, the lower ring, the gap with its fins, and the big drum.
    gap = neck + hd * 0.30
    drum(m, [(rc + 0.1, neck - 5), (rc + 1.6, neck - 4.2), (rc + 1.6, neck - 2.2), (rd * 0.72, neck - 1.2), (rd * 0.72, neck), (rd * 0.93, neck + 0.6), (rd * 0.93, gap - 1.5), (rd * 0.80, gap - 1.5)], "board_concrete", 40, 0.92)
    m.lathe([(rd * 0.80, gap - 1.5), (rd * 0.80, gap + 1.3)], "dark_concrete", 0.55, 40, caps=False)
    fins(m, rd * 0.80, gap - 1.5, 2.8, 64, 0.22, 0.8, "raw_concrete", 0.8)
    drum(m, [(rd * 0.80, gap + 1.2), (rd, gap + 1.2), (rd, height), (rd - 0.6, height), (rd - 0.6, height - 1.2)], "board_concrete", 44)
    for a in (-38, 22, 150):  # Framed windows that stick out of the drum.
        with m.at(ry=180 + a), m.at(0, gap + 2.2, rd - 0.5):
            with m.at(0, 0, 0.5):
                body(m, 6, 3, 2.2, lambda s, q: [(-q / 2 + 0.5, q / 2 - 0.5, 0.5, 2.5, 0.8, "glass")] if s == 0 else [], "raw_concrete", 1.0, under=True, lit=0.4)
    for i in range(int((neck - ribs - 14) / 8)):
        with m.at(ry=172), m.at(0, ribs + 10 + 8 * i, rc):
            porthole(m, 0.75)
    if second:
        r2, y0, y1 = second
        drum(m, [(rc + 0.1, y0 - 3), (rc + 2, y0 - 2.4), (rc + 2, y0 - 1), (r2 * 0.8, y0 - 0.6), (r2 * 0.8, y0 + 0.4), (r2, y0 + 1), (r2, y1), (r2 - 0.6, y1), (r2 - 0.6, y1 - 1), (rc + 0.1, y1 - 1)], "board_concrete", 44, 0.96)
        for i in range(24):
            with m.at(ry=i * 15), m.at(0, (y0 + y1) / 2 + 0.6, r2 - 0.12):
                porthole(m, 1.25, 0.9, 0.25)


def spiral(m, r0, r1, y0, y1, turns, start):
    """A ramp that winds up around a tower, with a high concrete side."""
    n = round(turns * 28)
    at = lambda i, r, up=0.0: (r * math.sin(start + i / n * turns * 2 * math.pi), y0 + (y1 - y0) * i / n + up, r * math.cos(start + i / n * turns * 2 * math.pi))
    for i in range(n):
        j, t = i + 1, pick(0.9, 1.03)
        m.quad(at(i, r1, -1.1), at(j, r1, -1.1), at(j, r1, 1.5), at(i, r1, 1.5), "board_concrete", t)
        m.quad(at(i, r1, 1.5), at(j, r1, 1.5), at(j, r1 - 0.4, 1.5), at(i, r1 - 0.4, 1.5), "board_concrete", t)
        m.quad(at(j, r1 - 0.4, 0), at(i, r1 - 0.4, 0), at(i, r1 - 0.4, 1.5), at(j, r1 - 0.4, 1.5), "board_concrete", t * 0.8)
        m.quad(at(i, r0), at(i, r1 - 0.4), at(j, r1 - 0.4), at(j, r0), "raw_concrete", 0.85)
        m.quad(at(j, r0, -1.1), at(j, r1, -1.1), at(i, r1, -1.1), at(i, r0, -1.1), "raw_concrete", 0.5)
        if i % 5 == 2:
            m.beam(np.array(at(i, r0 - 0.4, -4)), np.array(at(i, r1 - 0.8, -1)), 0.8, 1.0, "raw_concrete", 0.8)


def south(m):
    with m.at(-33, 0, 106):
        mushroom(m, 6.2, 76, 17, 19, second=(15.5, 23, 34), ribs=19)
    with m.at(9, 0, 128):
        mushroom(m, 6.6, 104, 15.5, 21, ribs=30)
    with m.at(27, 0, 101):
        mushroom(m, 5.4, 82, 12.5, 18, ribs=26)
        spiral(m, 5.3, 12.5, 1.1, 27, 1.6, 0.8)
    # The heavy box that hangs on the two columns, with one slanted end and a huge round window.
    with m.at(0, 0, 0):
        z0, z1, y0, y1 = 98.6, 133.4, 42.0, 56.0
        side = [(-6, y1), (-6, y0 + 9), (4, y0), (40, y0), (40, y1)]
        m.prism([(x, y) for x, y in side], z0, z1, "panel_concrete", 0.9, ends=False)
        with m.at(17, y0, z0, ry=180):  # Its front, as seen from the yard: x runs the other way.
            with m.at(-9.5, 0, 0):
                pierced(m, 27, 14, [(-12.8, -6.6, 9.6, 11.4, 0.9, "glass"), (5.6, 12.8, 9.6, 11.4, 0.9, "glass"), (-12.2, -7.2, 2, 7.4, 1.0, "louvre")], "panel_concrete", 0.95, 0.7)
            with m.at(2.6, 5.4, 0):
                porthole(m, 2.7, 2.4, 0)
            m.face([(4, 0, 0), (13, 0, 0), (23, 9, 0), (23, 14, 0), (4, 14, 0)], "board_concrete", 0.93)
        with m.at(17, y1, 116):
            rim(m, 46, 1.2, 34.8, "panel_concrete", np.ones(3) * 0.95)
            for s, (a, b) in enumerate((((-23, 17.4), (23, 17.4)), ((23, 17.4), (23, -17.4)), ((23, -17.4), (-23, -17.4)), ((-23, -17.4), (-23, 17.4)))):
                m.quad((a[0], 0, a[1]), (b[0], 0, b[1]), (b[0], 1.2, b[1]), (a[0], 1.2, a[1]), "panel_concrete", 0.95)
            with m.at(-16, 1.2, -12):
                m.box((2.4, 9, 7), "board_concrete", 0.95, skip="-y")
    # A curved row of flats behind, with arms to the first tower at every other floor.
    for i, (x, z, a) in enumerate(((-60, 143, 160), (-40, 149, 172), (-19.5, 149.5, 184))):
        with m.at(x, 0, z, ry=a):
            body(m, 19.4, 62 - 5 * i, 14, lambda s, q: [(-q / 2 + 0.7, q / 2 - 0.7, 3 + 4.4 * k, 5.4 + 4.4 * k, 1.8, "loggia") for k in range(12 - i)], "board_concrete", 0.93, 0.6, lit=0.12)
            roof_things(m, 20, 14, 62 - 5 * i, 2)
    for k in range(5):
        m.beam((-34, 40.5 + 4.4 * k - 3, 111), (-37, 40.5 + 4.4 * k - 3, 143), 3.2, 1.9, "board_concrete", 0.9)
    # The plaza: round steps, a pool with a ring of fins in it, stairs, trees.
    with m.at(-33, 0, 106):
        for i in range(4):
            drum(m, [(17 - i * 1.6, 0.45 * i - 0.1), (17 - i * 1.6, 0.45 * (i + 1))], "paving", 36)
    with m.at(2, 0, 80):
        drum(m, [(10.5, -0.1), (10.5, 1.0), (9.6, 1.0), (9.6, 0.5)], "raw_concrete", 32)
        m.face([(9.6 * math.sin(t), 0.6, 9.6 * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 32, endpoint=False)], "window_dark")
        m.cylinder(2.6, 2.6, "dark_concrete", 0.8, 20)
        fins(m, 3.2, 1.4, 2.4, 30, 0.35, 1.2, "raw_concrete", 0.95)
    for x in (-20, 14):
        planter(m, x, 68, 12, 3.2, trees=3)
    for x in (-40, -12, 18, 34):
        lamp_post(m, x, 73)


# --- East: the Drop ---

def stained_box(m, w, h, d, tint=0.95, rust=0.8, mat="panel_concrete", holes=None, roof=False):
    body(m, w, h, d, holes, mat, tint, 0.95, rust, step=3.4, roof=roof)
    if not roof:
        m.quad((-w / 2, h, d / 2), (w / 2, h, d / 2), (w / 2, h, -d / 2), (-w / 2, h, -d / 2), "raw_concrete", tint * 0.95)


def lattice(m, h, w=2.4):
    """An open steel mast."""
    n = max(1, round(h / (w * 1.4)))
    for x in (-1, 1):
        for z in (-1, 1):
            m.beam((x * w / 2, 0, z * w / 2), (x * w / 2, h, z * w / 2), 0.22, 0.22, "steel", 0.75, skip="-y+y")
    for i in range(n):
        y0, y1, s = h * i / n, h * (i + 1) / n, 1 if i % 2 else -1
        for a, b in (((-s, -1), (s, -1)), ((-s, 1), (s, 1)), ((-1, -s), (-1, s)), ((1, -s), (1, s))):
            m.beam((a[0] * w / 2, y0, a[1] * w / 2), (b[0] * w / 2, y1, b[1] * w / 2), 0.12, 0.12, "steel", 0.7, skip="-y+y")


def pier(m, x, z, w, d, ledge, top, split=0.0, crown=0.0, pipes=0):
    """A pier out of the deep: a wide foot up to ledge, and a shaft up to top. split is the
    width of a gap in the shaft with a lattice in it. pipes is the way their wall looks: 0 is
    west, 90 south and -90 north."""
    with m.at(x, DEEP, z):
        stained_box(m, w + 9, ledge - DEEP, d + 9, pick(0.85, 0.98), 0.85)
        with m.at(0, ledge - DEEP, 0):
            for sx in (-1, 1):
                for sz in (-1, 1):
                    with m.at(sx * (w / 2 + 3.6), 0.3, sz * (d / 2 + 3.6)):
                        m.sphere(0.3, "lamp", sides=6, rings=4)
            for s in (-1, 1):
                rail(m, (s * (w / 2 + 4.2), 0, -d / 2 - 4.2), (s * (w / 2 + 4.2), 0, d / 2 + 4.2))
            high = top - ledge
            slits = lambda s, q: [(-0.9, 0.9, y, y + 1.3, 0.8, "win") for y in np.arange(6, high - 6, 9.9)] if q > 9 else []
            if split:
                for s in (-1, 1):
                    with m.at(0, 0, s * (split + d) / 4):
                        stained_box(m, w, high, (d - split) / 2, pick(0.9, 1.0), 0.9, roof=True)
                with m.at(-w / 2 + 2.2, 0, 0):
                    lattice(m, high - 2, min(2.6, split - 0.6))
                with m.at(w / 2 - 2.5, 0, 0):
                    m.box((1.0, high - 1, split), "dark_concrete", 0.55, skip="-z+z-y")
                for y in np.arange(12, high, 14):
                    with m.at(0, float(y), 0):
                        m.box((w - 1.2, 1.6, split), "board_concrete", 0.85, skip="-z+z")
            else:
                stained_box(m, w, high, d, pick(0.88, 1.0), 0.8, "board_concrete" if chance(0.4) else "panel_concrete", slits, roof=True)
                # Pipes up the side you see.
                away, along = (d / 2, -w / 2) if pipes else (w / 2, -d / 2)
                with m.at(ry=pipes):
                    for i, r in enumerate((0.4, 0.28, 0.5)):
                        q = along + 1.4 + i * 1.2
                        m.tube([(-away - 0.7, 0, q), (-away - 0.7, high - 2 - i * 2.5, q), (-away + 0.4, high - 1.4 - i * 2.5, q)], r, "rust" if i == 1 else "steel", 0.9, 7)
            if crown:
                with m.at(0, high, 0):
                    body(m, w + 5, crown, d + 5, lambda s, q: [(-q / 2 + 1.2, q / 2 - 1.2, crown * 0.4, crown * 0.72, 1.1, "glass")], "board_concrete", 0.95, 0.8, 0.5, under=True, lit=0.14)
                    roof_things(m, w + 4, d + 4, crown, 2)


def east(m):
    x0, x1, z0, z1 = *DROP_X, *DROP_Z
    deep = -DEEP
    # The walls of the chasm, with ribs, ledges and pipes that open into it.
    def cliff(long, n, short=0.0):  # short: how much the ledges stay out of the corners.
        holes = []
        bay = long / n
        for i in range(n):
            c = -long / 2 + bay * (i + 0.5)
            for y in (deep - 9, deep - 21, deep - 34):
                if chance(0.7):
                    holes.append((c - 4.5, c + 4.5, y, y + 3.2, 1.4, "glass" if chance(0.6) else "louvre"))
        pierced(m, long, deep, holes, "panel_concrete", 0.9, 0.8, 0.6, 6, lit=0.3)
        for i in range(1, n) if short else range(n + 1):
            c = min(max(-long / 2 + bay * i, -long / 2 + 1.5), long / 2 - 1.5)
            with m.at(c, 0, 1.4):
                m.box((2.6, deep - 1.5, 3.4), "board_concrete", pick(0.82, 0.95), skip="-y-z")
        for y in (deep - 15, deep - 40):
            with m.at(0, y, 1.0):
                m.box((long - short, 1.0, 2.6), "raw_concrete", 0.85, skip="-z-x+x")
            rail(m, (-(long - short) / 2, y + 1.0, 2.1), ((long - short) / 2, y + 1.0, 2.1), post=5)
        with m.at(0, deep - 0.4, 0.2):
            m.box((long - short * 0.38, 1.8, 1.4), "raw_concrete", 0.95, skip="-x+x")
    with m.at(x1, DEEP, (z0 + z1) / 2, ry=-90):
        cliff(z1 - z0, 19)
    with m.at((x0 + x1) / 2, DEEP, z0):
        cliff(x1 - x0, 8, 4.8)
    with m.at((x0 + x1) / 2, DEEP, z1, ry=180):
        cliff(x1 - x0, 8, 4.8)
    # The edge on the side of the yard.
    with m.at(x0 - 0.4, -1.5, (z0 + z1) / 2):
        m.box((1.4, 2.6, z1 - z0), "raw_concrete", 0.95)
    m.quad((x0, DEEP, z1), (x1, DEEP, z1), (x1, DEEP, z0), (x0, DEEP, z0), "dark_concrete", 0.4)

    pier(m, 72, -66, 13, 16, -12, 47, crown=9, pipes=90)
    pier(m, 66, -14, 12, 18, 6, 66, split=4.6)
    pier(m, 70, 40, 15, 15, -4, 34, pipes=-90)
    pier(m, 78, 92, 13, 18, 9, 58, split=4.6)
    pier(m, 112, -44, 16, 16, 4, 61)
    pier(m, 112, 14, 16, 16, 12, 61, pipes=90)
    pier(m, 112, 72, 16, 16, 2, 61)
    pier(m, 112, 130, 16, 16, 14, 61)
    pier(m, 152, -72, 18, 20, -20, 88, split=5)
    pier(m, 150, -8, 18, 18, -8, 74, crown=11)
    pier(m, 154, 48, 20, 24, 0, 104, split=6)
    pier(m, 150, 112, 18, 18, -14, 82, crown=12)
    pier(m, 84, 158, 14, 16, -10, 72, crown=8)
    pier(m, 146, 178, 18, 18, 4, 92, split=5)
    # The long beam that lies on the second row of piers.
    with m.at(112, 61, 43, ry=-90):
        n = 21
        body(m, 214, 12, 13, lambda s, q: [(-q / 2 + 1.4 + i * q / n, -q / 2 + (i + 1) * q / n - 1.4, 6.4, 8.8, 1.2, "glass") for i in range(n)]
             + [(-q / 2 + 1.4 + i * q / n, -q / 2 + (i + 1) * q / n - 1.4, 1.6, 4.4, 1.4, "runs") for i in range(n)] if s == 0 else [], "panel_concrete", 0.97, 0.9, 0.55, lit=0.2, under=True)
        for i in range(n + 1):
            with m.at(-107 + 0.8 + i * (212.4 / n), -0.8, 6.7):
                m.box((1.3, 13, 1.0), "raw_concrete", 0.93)
        for x in (-80, -20, 45, 90):
            with m.at(x, 0, 0):
                roof_things(m, 16, 11, 12, 2)
    for z in range(-84, 100, 23):
        lamp_post(m, 40, z)
    rail(m, (42.4, 1.1, -99), (42.4, 1.1, 100), post=3.3)
    # Ways across, at every height. The ends lie on ledges, roofs and walls.
    walkway(m, (43.5, 1.0, -14), (55.6, 6, -14))
    walkway(m, (66, 28, -5.2), (68, 28, 33), doors="ab")
    walkway(m, (72, 34, 47.3), (77, 40, 83.2), doors="b")
    walkway(m, (70, 41, -57.8), (67, 41, -22.8), doors="ab")
    walkway(m, (79, 26, -62), (104.2, 26, -46), doors="ab")
    walkway(m, (72, 47, -10), (104.2, 50, 10), doors="ab")
    walkway(m, (84.3, 45, 92), (104.2, 48, 76), doors="ab")
    walkway(m, (112, 30, 22), (112, 30, 64), doors="ab")
    walkway(m, (112, 38, -36), (112, 38, 6), doors="ab")
    walkway(m, (120, 40, 14), (144, 44, 38), doors="ab")
    walkway(m, (120, 22, -44), (141.2, 22, -12), doors="ab")
    walkway(m, (151, 58, 1), (152.5, 58, 36.2), doors="ab")
    walkway(m, (43.5, 1.0, 40), (58.2, -4, 40))
    walkway(m, (78, -4, 78.6), (72, -4, 51.8), doors="a")
    # Stairs that climb the piers, from the ledge to a landing at the wall.
    for x, z, ledge, w, d, high in ((66, -14, 6, 12, 18, 22), (70, 40, -4, 15, 15, 32), (72, -66, -12, 13, 16, 38), (78, 92, 9, 13, 18, 31), (112, 14, 12, 16, 16, 38)):
        zig(m, x - w / 2 - 1.25, z, ledge, d, high)


def zig(m, x, z, ledge, d, high):
    """Flights of stairs up the wall of a pier that looks at the yard, with a landing at each turn."""
    run = d - 3.6
    flights = max(1, round(high / (run * 0.8)))
    rise = high / flights
    for i in range(flights):
        way = 1 if i % 2 == 0 else -1
        a, b = (x, ledge + rise * i, z - way * run / 2), (x, ledge + rise * (i + 1), z + way * run / 2)
        steps(m, a, b)
        with m.at(x + 0.05, b[1] - 0.2, b[2] + way * 0.95):
            m.box((2.3, 0.2, 1.9), "steel", 0.9)
        rail(m, (x - 1.05, b[1], b[2] + way * 0.05), (x - 1.05, b[1], b[2] + way * 1.85), post=1.8)
        rail(m, (x - 1.05, b[1], b[2] + way * 1.85), (x + 1.1, b[1], b[2] + way * 1.85), post=2)
        m.beam((x + 1.2, b[1] - 2.2, b[2] + way * 0.95), (x - 0.9, b[1] - 0.2, b[2] + way * 0.95), 0.16, 0.16, "steel", 0.8)


# --- West: the Terraces and the road ---

def terraces(m, bays, floors, bay=7.0, back=1.7, deep=14.0):
    """Flats in steps, each with a garden on the roof of the one below. Looks to +Z."""
    w = bays * bay
    high = FLOOR + 0.1
    for k in range(floors):
        y, z = k * high, -k * back
        for i in range(bays):
            x = (i - (bays - 1) / 2) * bay
            if i % 6 == 5:
                continue  # A stair tower stands here.
            t = pick(0.88, 1.04)
            with m.at(x, y, z):
                # The front of the garden is a planter that leans out.
                out = 0.55
                m.quad((-bay / 2, -0.35, 0), (bay / 2, -0.35, 0), (bay / 2, 1.0, out), (-bay / 2, 1.0, out), "board_concrete", t)
                m.quad((-bay / 2, 1.0, out), (bay / 2, 1.0, out), (bay / 2, 1.0, out - 0.9), (-bay / 2, 1.0, out - 0.9), "raw_concrete", t)
                if chance(0.55):
                    a, b = sorted((pick(-3.1, 3.1), pick(-3.1, 3.1)))
                    if b - a > 1:
                        with m.at((a + b) / 2, 0.9, out - 0.40):
                            m.box((b - a, pick(0.35, 0.9), 0.75), "leaves", pick(0.8, 1.0), skip="-y")
                        if chance(0.5):  # And hangs over the edge.
                            m.quad((a + 0.2, 0.25, out * 0.5 + 0.2), (b - 0.3, 0.25, out * 0.5 + 0.2), (b, 1.05, out + 0.16), (a, 1.05, out + 0.16), "leaves", 0.85)
                m.quad((-bay / 2, 0.02, 0), (bay / 2, 0.02, 0), (bay / 2, 0.02, -2.6), (-bay / 2, 0.02, -2.6), "raw_concrete", 0.7)
                if k:  # The ceiling of the balcony below.
                    m.quad((-bay / 2, -0.35, -1.0), (bay / 2, -0.35, -1.0), (bay / 2, -0.35, 0), (-bay / 2, -0.35, 0), "raw_concrete", 0.42)
                with m.at(0, 0, -2.6):
                    pierced(m, bay, high - 0.35, [(-3.0, 0.4, 0.15, 2.5, 0.35, "glass"), (1.2, 2.9, 0.9, 2.4, 0.35, "win")], "raw_concrete", t * 0.72, 0.1, lit=0.08)
                with m.at(-bay / 2, 0, -1.4):  # The wall between two neighbours.
                    m.box((0.35, high - 0.35, 2.7), "board_concrete", 0.88, skip="-y+y-z")
    # Stair towers, the solid ends and what stands on top.
    for i in range(5, bays, 6):
        x = (i - (bays - 1) / 2) * bay
        for k in range(0, floors + 1, 4):
            top = min(floors, k + 4) * high + 4.5
            thick = 4 * back if k + 4 <= floors else deep  # Each slice ends where the next begins.
            with m.at(x, 0, -k * back - thick / 2 + 1.6):
                body(m, bay - 0.02, top, thick, lambda s, q: [(-1.0, 1.0, y, y + 2.3, 0.6, "win") for y in np.arange(max(1, k * high + 0.8), top - 3, high)] if s == 0 else [], "board_concrete", 0.95, 0.7, 0.2, lit=0.35)
    for s in (-1, 1):
        x = s * w / 2
        edge = []
        for k in range(floors):
            edge += [(-(-k * back + 0.9), k * high - 0.35), (-(-k * back + 0.9), (k + 1) * high - 0.35)]
        outline = [(-q[0], q[1]) for q in edge]
        outline = [(z, max(0, y)) for z, y in outline]
        with m.at(x, 0, 0, ry=-90):  # Here x is the old z.
            shape = outline + [(-floors * back - deep, floors * high), (-floors * back - deep, 0)]
            m.prism([(p[0], p[1]) for p in _clean(shape)], -0.7, 0.7, "board_concrete", 0.93)
    with m.at(0, floors * high - 0.35, -floors * back - deep / 2):
        with m.at(0, 0, 0):
            body(m, w - 1.6, 5.5, deep - 3, lambda s, q: windows(q, 5.5, 4.4, 2.2, 2.6, 1.6, what="glass"), "panel_concrete", 0.95, lit=0.2)
        roof_things(m, w * 0.9, deep - 3, 5.5, 9)
    m.quad((-w / 2, floors * high - 0.4, -floors * back + 0.8), (w / 2, floors * high - 0.4, -floors * back + 0.8), (w / 2, floors * high - 0.4, -floors * back - deep), (-w / 2, floors * high - 0.4, -floors * back - deep), "raw_concrete", 0.8)


def _clean(shape):
    out = []
    for q in shape:
        if not out or abs(q[0] - out[-1][0]) + abs(q[1] - out[-1][1]) > 1e-6:
            out.append(q)
    return out


def road(m):
    """The elevated road: a hollow beam on pillars that split in two arms."""
    line = [vec(x, ROAD_Y, z) for x, z in smooth(ROAD, 9)]
    shape = [(-6.6, 1.15), (-6.6, -0.5), (-3.2, -2.3), (3.2, -2.3), (6.6, -0.5), (6.6, 1.15), (6.2, 1.15), (6.2, 0), (-6.2, 0), (-6.2, 1.15)]
    tone = [0.95, 0.6, 0.5, 0.6, 0.95, 1.0, 0.75, 0.6, 0.75, 1.0]
    cuts = []
    for i, p in enumerate(line):
        way = unit(line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)])
        side = np.cross(way, UP)
        cuts.append([p + side * x + UP * y for x, y in shape])
    for one, two in zip(cuts, cuts[1:]):
        shade = pick(0.92, 1.03)
        for k in range(len(shape)):
            j = (k + 1) % len(shape)
            m.quad(one[k], one[j], two[j], two[k], "dark_concrete" if k == 7 else "panel_concrete", tone[k] * shade, flip=True)
    since = 14.0
    for a, b in zip(line, line[1:]):
        since += float(np.linalg.norm(b - a))
        if since < 30 or abs(a[2]) > 300:
            continue
        since = 0.0
        way = unit(b - a)
        with m.at(a[0], 0, a[2], ry=math.degrees(math.atan2(-way[2], way[0])) + 90):
            m.box((3.4, 10.5, 2.4), "board_concrete", 0.92, skip="-y")
            for s in (-1, 1):
                m.beam((s * 0.7, 9.2, 0), (s * 4.6, ROAD_Y - 1.2, 0), 2.2, 1.9, "board_concrete", 0.9, up=(0, 0, 1))
            with m.at(0, ROAD_Y + 1.1, 0):
                for s in (-1, 1):
                    m.beam((s * 6.4, 0, 0), (s * 6.4, 8, 0), 0.2, 0.2, "steel", 0.75, up=(0, 0, 1))
                    m.beam((s * 6.4, 7.9, 0), (s * 3.9, 8.5, 0), 0.16, 0.16, "steel", 0.75)
                    with m.at(s * 3.7, 8.35, 0):
                        m.box((1.2, 0.16, 0.4), "lamp")
    # A bridge for signs over it, and the old street below.
    for s in (-1, 1):
        m.beam((-57.4 + s * 6.4, ROAD_Y + 1, 20), (-57.4 + s * 6.4, ROAD_Y + 8, 20), 0.4, 0.4, "steel", 0.8, up=(0, 0, 1))
    m.beam((-63.9, ROAD_Y + 7.6, 20), (-50.9, ROAD_Y + 7.6, 20), 0.5, 0.7, "steel", 0.8)
    for x, w in ((-60.6, 3.6), (-54.6, 3.6)):
        m.beam((x, ROAD_Y + 6.2, 20.5), (x + 0.01, ROAD_Y + 8.4, 20.5), w, 0.2, "steel", 0.6, up=(0, 0, 1))
    for a, b, one, two in zip(line, line[1:], cuts, cuts[1:]):
        if abs(a[2]) < 215:
            for x0, x1, y, mat, tint in ((-8, 8, 0.05, "dark_concrete", 0.95), (-10.6, -8, 0.3, "raw_concrete", 0.95), (8, 10.6, 0.3, "raw_concrete", 0.95)):
                low = lambda p, cut, x: vec(p[0], y, p[2]) + (cut[5] - cut[0]) / 13.2 * x
                m.quad(low(a, one, x0), low(a, one, x1), low(b, two, x1), low(b, two, x0), mat, tint)


def west(m):
    with m.at(-86, 0, 2, ry=90):
        terraces(m, 17, 21)
    road(m)
    for z in (-34, -8, 18, 40):
        planter(m, -41, z, 9, 3.2, trees=2)
    # Low halls, stairs and beds between the street and the flats.
    for z, w, d, h in ((-46, 9, 16, 5), (-14, 7, 12, 4.2), (30, 10, 20, 5.4), (56, 7, 9, 7)):
        with m.at(-76, 0, z):
            body(m, w, h, d, lambda s, q: [(-q / 2 + 0.7, q / 2 - 0.7, 0.8, h - 1.7, 0.6, "glass")], "raw_concrete", 0.95, lit=0.15)
            roof_things(m, w, d * 0.6, h, 2)
    for z in (-30, 4, 14, 46):
        planter(m, -74, z, 10, 5, trees=2)
    for z in (-46, -20, 6, 30, 52):
        lamp_post(m, -46, z)


# --- The corners ---

def waffle(m, w, h, d):
    """A slab of deep square frames on pillars. Looks to +Z."""
    foot = 10.0
    nx, ny = round(w / 4.2), round(h / 3.6)
    bx, by = w / nx, h / ny
    grid = [(-w / 2 + i * bx + 0.42, -w / 2 + (i + 1) * bx - 0.42, k * by + 0.42, (k + 1) * by - 0.42, 1.3, "win") for i in range(nx) for k in range(ny)]
    ends = lambda q: [(-1.1, 1.1, 2 + 3.6 * k, 4.3 + 3.6 * k, 0.8, "win") for k in range(ny - 1)]
    body(m, w, h, d, lambda s, q: grid if s in (0, 2) else ends(q), "raw_concrete", 1.0, 0.45, step=5, lit=0.08, under=True, foot=foot)
    for i in range(round(w / 11) + 1):
        for z in (-1, 1):
            m.prism([(-w / 2 + 1.6 + i * (w - 3.2) / round(w / 11) + q[0], q[1]) for q in ((-0.7, 0), (0.7, 0), (1.5, foot), (-1.5, foot))], z * d * 0.3 - 0.9, z * d * 0.3 + 0.9, "board_concrete", 0.88)
    with m.at(0, 0, -1):  # The glass hall below.
        body(m, w * 0.6, foot - 0.15, d * 0.45, lambda s, q: [(-q / 2 + 0.4, q / 2 - 0.4, 0.4, 6, 0.3, "glass")], "dark_concrete", 0.8, lit=0.35, roof=False)
    with m.at(0, foot + h - 1.1, 0):
        for i, x in enumerate((-w * 0.36, -w * 0.1, w * 0.2, w * 0.37)):
            with m.at(x, 0, 0):
                m.prism([(-3, 0), (3, 0), (3, 3 + i % 2 * 2.5), (-1, 6 + i % 2 * 2.5), (-3, 6 + i % 2 * 2.5)], -3, 3, "board_concrete", 0.95)


def lift_slab(m, w, h, d):
    """A slab with its lifts in a slim tower beside it, joined by bridges at every third floor."""
    rows = []
    for k in range(int((h - 6) / FLOOR)):
        rows.append((-w / 2 + 1, w / 2 - 1, 4 + k * FLOOR, 5.7 + k * FLOOR, 0.6, "glass") if k % 3 else (-w / 2 + 1, w / 2 - 1, 4 + k * FLOOR, 6.4 + k * FLOOR, 1.5, "loggia"))
    body(m, w, h, d, lambda s, q: rows if s in (0, 2) else windows(q, h, 1.4, 1.4, 5), "panel_concrete", 0.97, 0.7, lit=0.09)
    roof_things(m, w, d, h, 4)
    with m.at(-w / 2 - 10.5, 0, 0):
        tall = h + 13
        body(m, 9, tall, 9, lambda s, q: [(-0.5, 0.5, y, y + 6.5, 0.6, "win") for y in np.arange(4, tall - 16, 9.9)], "board_concrete", 0.95, 0.7, 0.3, lit=0.5)
        with m.at(0, tall - 9, 0):  # The boiler house that hangs out on top.
            body(m, 13, 8, 12, lambda s, q: [(-q / 2 + 1, q / 2 - 1, 3, 5.4, 0.9, "glass")], "raw_concrete", 0.95, under=True, lit=0.3)
        for x in (-1.6, 1.2):
            with m.at(x, tall - 1.5, 0):
                m.cylinder(0.8, 9, "steel", 0.8, 10)
        for k in range(1, int((h - 8) / (FLOOR * 3))):
            with m.at(7.5, 3 + k * FLOOR * 3, 0):
                body(m, 6.2, 3, 3.2, lambda s, q: [(-q / 2 + 0.6, q / 2 - 0.6, 1.0, 2.3, 0.3, "glass")] if q > 4 else [], "raw_concrete", 0.9, under=True, lit=0.3)


def cooling_tower(m, h, r):
    """Round, wide at the foot and slim at two thirds, on crossed legs."""
    legs = h * 0.10
    curve = lambda t: r * math.sqrt(0.36 + 0.64 * ((0.72 - t) / 0.72) ** 2) if t < 0.72 else r * math.sqrt(0.36 + 0.5 * (t - 0.72) ** 2)
    profile = [(curve(i / 11), legs + (h - legs) * i / 11) for i in range(12)]
    sides = 44
    for i in range(sides):
        t = pick(0.88, 1.02)
        m.lathe(profile, "board_concrete", (t, t * 0.985, t * 0.96), 1, start=360 * i / sides, sweep=360 / sides, caps=False)
        with m.at(ry=360 * i / sides):
            for a, b in zip(profile, profile[1:]):
                m.beam((0, a[1], a[0] + 0.1), (0, b[1], b[0] + 0.1), 0.35, 0.5, "raw_concrete", 0.85, skip="-y+y-z", up=(0, 0, 1))
            if i % 2 == 0:
                for s in (-1, 1):
                    q = math.radians(360 / sides)
                    m.beam((0, 0, r * 1.05), (math.sin(s * q) * profile[0][0], legs + 0.6, math.cos(s * q) * profile[0][0]), 0.9, 0.9, "raw_concrete", 0.85, skip="-y+y")
    r1, y1 = profile[-1]
    m.lathe([(r1 + 0.05, y1 - 1.6), (r1 + 0.9, y1 - 1.2), (r1 + 0.9, y1), (r1 - 0.5, y1)], "raw_concrete", 0.95, sides, smooth=False, caps=False)
    m.lathe([(r * 0.97, -0.1), (r * 0.8, legs + 3)], "dark_concrete", 0.35, 24, caps=False)


def silos(m, n, r, h):
    """A row of silos with a head house and pipes."""
    for i in range(n):
        with m.at((i - (n - 1) / 2) * r * 2.02, 0, 0):
            for k in range(20):
                m.lathe([(r, 0), (r, h)], "raw_concrete", pick(0.85, 1.0), 1, start=18 * k, sweep=18, caps=False)
            for y in np.arange(6, h, 7):
                m.lathe([(r + 0.02, y), (r + 0.16, y), (r + 0.16, y + 0.4), (r + 0.02, y + 0.4)], "rust", 0.9, 20, smooth=False, caps=False)
            m.face([(r * math.sin(t), h, r * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 20, endpoint=False)], "raw_concrete", 0.8)
    with m.at(0, h, 0):
        body(m, n * r * 2.02 + 1.5, 7, r * 1.5, lambda s, q: windows(q, 7, 1.4, 1.6, 2.2, 2.4), "panel_concrete", 0.95, 0.7, 0.5, under=True, lit=0.25)
    with m.at(n * r * 1.01 + 3.2, 0, 0):
        body(m, 6, h + 14, 6.5, lambda s, q: [(-0.6, 0.6, y, y + 1.6, 0.5, "win") for y in np.arange(4, h + 10, 6.6)], "board_concrete", 0.92, 0.8, 0.5, lit=0.3)


def corners(m):
    with m.at(-104, 0, -130, ry=38):
        waffle(m, 76, 58, 15)
    with m.at(92, 0, -142, ry=-28):
        lift_slab(m, 40, 92, 14)
    with m.at(-112, 0, 116):
        cooling_tower(m, 88, 25)
    with m.at(-146, 0, 170):
        cooling_tower(m, 96, 27)
    with m.at(-84, 0, 86, ry=118):
        silos(m, 4, 5.2, 37)
    # Pipe bridge from the silos over to the cooling tower.
    for i, r in enumerate((0.7, 0.5, 0.6)):
        m.tube([(-85 - i * 1.7, 1, 100), (-85 - i * 1.7, 28, 100), (-86 - i * 1.5, 30, 101.5), (-93.5 - i, 30, 107.5 + i)], r, "rust" if i == 1 else "steel", 0.9, 8)


# --- Further away ---

def simple_slab(m, w, h, d):
    rows = int((h - 5) / FLOOR)
    holes = lambda s, q: [(-q / 2 + 1.2, q / 2 - 1.2, 4 + 2 * FLOOR * k, 6.2 + 2 * FLOOR * k, 0.9, "win") for k in range(rows // 2)] if s % 2 == 0 else [(-1, 1, 5, h - 4, 0.9, "win")]
    body(m, w, h, d, holes, "panel_concrete", pick(0.85, 1), 0.5, step=9, lit=0)
    roof_things(m, w, d, h, 2)


def grid_tower(m, w, h, d):
    wide = pick(2.4, 3.4)
    holes = lambda s, q: windows(q, h, wide, 2.6, 1.6, 4, FLOOR * 1.5, 0.7, side=1.4)
    body(m, w, h, d, holes, "raw_concrete", pick(0.85, 1), 0.5, step=9, lit=0.05)
    roof_things(m, w, d, h, 2, mast=pick(8, 16) if chance(0.5) else False)


def barbican(m, w, h, d):
    """A tower in upright slices of different heights, toothed with balconies."""
    n = 5
    for i in range(n):
        top = h * (1 - 0.13 * abs(i - 1.6)) + (5 if i == 2 else 0)
        sw = w / n
        out = d * (0.75 + 0.25 * ((i + 1) % 2))
        with m.at((i - (n - 1) / 2) * sw, 0, 0):
            body(m, sw - 0.02, top, out, lambda s, q: [(-q / 2 + 0.8, q / 2 - 0.8, 5, top - 3, 0.9, "win")] if s % 2 == 0 else [], "board_concrete", pick(0.86, 1.0), 0.4, step=9, lit=0)
            for k in range(int((top - 8) / (FLOOR * 1.5))):
                for s in (-1, 1):
                    with m.at(0, 5 + k * FLOOR * 1.5, s * (out / 2 + 0.4)):
                        m.box((sw * 0.86, 1.3, 1.9), "raw_concrete", 0.95, skip="-z" if s > 0 else "+z")


def chimneys(m, w, h, d):
    body(m, w, h * 0.32, d, lambda s, q: windows(q, h * 0.32, 5, 4, 2.5, 4, 6.5, 0.8), "panel_concrete", 0.92, 0.7, 0.4, step=9, lit=0.1)
    for i in range(3):
        with m.at((i - 1) * w * 0.3, h * 0.32 - 1.1, 0):
            m.lathe([(3.4, 0), (2.5, h * 0.62), (2.8, h * 0.63), (2.8, h * 0.66)], "raw_concrete", 0.95 - 0.05 * i, 16, smooth=False)
            m.lathe([(2.72, h * 0.5), (2.72, h * 0.54)], "rust", 0.9, 16, caps=False)


def cross_block(m, w, h, d):
    """Big boxes piled up, each turned against the one below."""
    y = 0.0
    for i in range(int(R.integers(3, 5))):
        high = h * pick(0.22, 0.34)
        a, b = (w * 1.1, d * 0.8) if i % 2 else (w * 0.75, d * 1.25)
        body(m, a, high, b, lambda s, q: [(-q / 2 + 1.5, q / 2 - 1.5, high * t, high * t + 2.4, 1.0, "win") for t in (0.2, 0.48, 0.76)], "panel_concrete" if i % 2 else "board_concrete", pick(0.85, 1), 0.5, step=9, lit=0.05, under=i > 0, foot=y)
        y += high
    roof_things(m, w * 0.6, d * 0.6, y, 1)


def middle(m):
    """Simpler blocks from 130 to 250 m. They stay clear of the road, the chasm and each other."""
    taken = [(-31, -126, 26), (33, -118, 24), (-104, -130, 44), (88, -142, 34), (-112, 116, 30), (-146, 170, 33), (-84, 86, 26), (-40, 148, 34), (9, 128, 24), (27, 101, 20)]
    taken += [(x, z, 30) for x in (-106, -126) for z in range(-60, 71, 20)]
    line = smooth(ROAD, 9)
    kinds = [simple_slab, grid_tower, barbican, cross_block, simple_slab, grid_tower, barbican, chimneys]
    done = 0
    for far in (168, 205, 243):
        for i in range(26 if far < 200 else 32):
            a = 2 * math.pi * (i + pick(-0.3, 0.3)) / (26 if far < 200 else 32)
            x, z = (far + pick(-14, 14)) * math.sin(a), (far + pick(-14, 14)) * math.cos(a)
            w, d = pick(20, 34), pick(14, 22)
            r = math.hypot(w, d) / 2 + 1.5
            if any(math.hypot(x - q[0], z - q[1]) < r + q[2] for q in taken) or min(math.hypot(x - q[0], z - q[1]) for q in line) < r + 9:
                continue
            if DROP_X[0] - r < x < DROP_X[1] + r and DROP_Z[0] - r < z < DROP_Z[1] + r:
                continue
            taken.append((x, z, r))
            kind = kinds[done % len(kinds)]
            done += 1
            with m.at(x, -0.3, z, ry=math.degrees(math.atan2(-x, -z)) + pick(-28, 28), tint=(0.97, 0.985, 1.0)):
                kind(m, w, pick(45, 85) * (1 + 0.45 * (far > 190)) * (1.25 if kind in (grid_tower, barbican) else 0.9), d)
    print("middle ring:", done, "buildings")


def far_away(m):
    """Three rows of flat shapes, paler with the distance. The last one is closed, so that
    the end of the ground is never seen. Everything stays within 440 m: a player at one
    end of the yard sees 500 m far."""
    for row, (far, tint, n) in enumerate(((292, 0.92, 48), (345, 0.86, 52), (398, 0.98, 56))):
        tone = np.ones(3) * tint
        swap = {"far_concrete": "far_haze_cool", "far_roof": "far_mist_cool"} if row else {"far_concrete": "far_mist_cool", "far_roof": "far_concrete"}
        for i in range(n):
            a = 2 * math.pi * (i + pick(-0.25, 0.25)) / n
            x, z = far * math.sin(a), far * math.cos(a)
            if min(math.hypot(x - q[0], z - q[1]) for q in smooth(ROAD, 9)) < 24 and row < 2:
                continue
            hill = 0.5 + 0.5 * math.sin(a * 3 + row * 1.7) * math.sin(a * 5 + 1)
            h = pick(42, 78) + 40 * hill + (pick(40, 85) if chance(0.27) else 0) + row * 12
            w, d = pick(18, 34), pick(14, 22)
            shade = tone * pick(0.94, 1.0)
            with m.at(x, -1, z, ry=math.degrees(math.atan2(-x, -z)) + pick(-25, 25), swap=swap):
                gap = pick(5, 8)
                holes = (lambda s, q: [(-q / 2 + 2, q / 2 - 2, y, y + 2.2, 0.8, "") for y in np.arange(8, h - 5, gap)]) if row == 0 else (
                    lambda s, q: [(-q / 2 + 2 + k * 6, -q / 2 + 5 + k * 6, 6, h - 5, 0.8, "") for k in range(int((q - 2) / 6))]) if row == 1 else None
                far_block(m, w, h, d, holes, shade)
                kind = i % 4
                if kind == 0:
                    with m.at(pick(-3, 3), h, 0):
                        far_block(m, w * 0.55, h * 0.16, d * 0.6, None, shade * 0.98)
                elif kind == 1:  # A slice beside it that is lower.
                    with m.at(w * 0.5 + 5, 0, 1.3):
                        far_block(m, 10, h * 0.78, d * 0.8, None, shade * 0.95)
                elif kind == 2:  # Water tower.
                    with m.at(0, h, 0):
                        m.lathe([(2, 0), (2, h * 0.12), (6.5, h * 0.17), (6.5, h * 0.25)], "far_concrete", shade, 12)
                else:
                    with m.at(w * 0.2, h, 0):
                        far_block(m, 1.2, h * 0.24, 1.2, None, shade * 0.9)
                    with m.at(-w * 0.2, h, 0):
                        far_block(m, 5, 5, 6, None, shade * 0.95)
    n = 64
    for i in range(n):  # The closed row at the end.
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        r, h = 418 + 5 * (i % 2), 62 + 18 * math.sin(i * 1.7) * math.sin(i * 0.6) + pick(-4, 6)
        p, q = vec(math.sin(a - 0.004) * r, -2, math.cos(a - 0.004) * r), vec(math.sin(b + 0.004) * r, -2, math.cos(b + 0.004) * r)
        m.quad(q, p, p + UP * h, q + UP * h, "far_haze_cool", pick(0.96, 1.0))


def far_block(m, w, h, d, holes, tint):
    with_dark = holes or (lambda s, q: [])
    for side in range(4):
        wide, away = (w, d / 2) if side % 2 == 0 else (d, w / 2)
        with m.at(ry=90 * side), m.at(0, 0, away):
            if not m.seen((0, 0, 0), (0, 0, 1)):
                continue
            ys, x = [0.0], wide / 2
            hs = with_dark(side, wide)
            pierced_far(m, wide, h, hs, tint)
    m.quad((-w / 2, h, d / 2), (w / 2, h, d / 2), (w / 2, h, -d / 2), (-w / 2, h, -d / 2), "far_concrete", tint)


def pierced_far(m, w, h, holes, tint):
    """Dark bands with nothing but a back, for shapes far away."""
    xs, ys = _cuts([-w / 2, w / 2] + [q for o in holes for q in o[:2]], 999), _cuts([0, h] + [q for o in holes for q in o[2:4]], 999)
    for x0, x1 in zip(xs, xs[1:]):
        for y0, y1 in zip(ys, ys[1:]):
            x, y = (x0 + x1) / 2, (y0 + y1) / 2
            dark = any(a < x < b and c < y < d for a, b, c, d, _, _ in holes)
            m.quad((x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), "far_roof" if dark else "far_concrete", 0.8 if dark else tint)


def ground(m):
    """Goes a little under the walls of the yard, so that there is never a gap."""
    y = -0.12
    ends = [-440.0, 440.0]
    xs = _cuts(ends + [-30.5, 30.5, *DROP_X, -150, 150, -300, 300], 48)
    zs = _cuts(ends + [-54.5, 54.5, *DROP_Z, -150, 150, -300, 300], 48)
    for x0, x1 in zip(xs, xs[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            x, z = (x0 + x1) / 2, (z0 + z1) / 2
            if (abs(x) < 30.5 and abs(z) < 54.5) or ground_at(x, z) < 0 or math.hypot(x, z) > 470:
                continue
            near = math.hypot(x, z) < 215
            m.quad((x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), "paving" if near else "far_concrete", pick(0.86, 0.94) if near else 0.70)


if __name__ == "__main__":
    model = City((150, 150))
    for part in (ground, north, east, south, west, corners, middle, far_away):
        before = model.count()
        part(model)
        print(f"{part.__name__}: {model.count() - before}")
    model.save("brutal_skyline")
