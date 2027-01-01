"""How the map Brutal is built: cast walls, windows, pipes, rails and round towers.

What is drawn here can be recorded, and then becomes the solid as well. So what you
see and what you hit are the same, also for round things and deep windows.
"""
import random

from mapkit import *
from mapkit import _ears

# Sectors in a full turn of the towers.
TURN = 24
SECTOR = 360.0 / TURN
# Old concrete is a little warmer than the plain texture.
WARM = {"board_concrete": (1.0, 0.965, 0.90), "raw_concrete": (1.0, 0.975, 0.925), "panel_concrete": (1.0, 0.975, 0.93), "paving": (1.0, 0.98, 0.94)}
GROOVE = 0.018
EDGE = 0.04


class Concrete(Model):
    """A Model that also writes down the triangles of what is solid."""
    solid = None
    drawn = True
    cores = ()
    r = random.Random(1)

    def face(self, points, mat, color=1.0, grain=None, normals=None, uvs=None, flip=False):
        if self.solid is not None:
            p = [self.origin + self.matrix @ np.asarray(q, float) for q in points]
            p = p[::-1] if flip else p
            for i in range(1, len(p) - 1):
                if np.linalg.norm(np.cross(p[i] - p[0], p[i + 1] - p[0])) > 1e-6:
                    self.solid.append((p[0], p[i], p[i + 1]))
        if self.drawn:
            if mat in WARM:
                color = np.multiply(np.asarray(color, float)[..., None] if np.ndim(color) == 0 else np.asarray(color, float), WARM[mat])
                color = list(color) if color.ndim == 2 else color
            super().face(points, mat, color, grain, normals, uvs, flip)

    def core(self, points):
        """Fills a massive solid: these points span a block just inside of it."""
        if self.solid is not None:
            self.cores.append([self.origin + self.matrix @ np.asarray(q, float) for q in points])

    @contextmanager
    def thin(self):
        """Only looks: things thinner than a few centimetres."""
        old, self.solid = self.solid, None
        try:
            yield
        finally:
            self.solid = old

    @contextmanager
    def small(self, tier="Clutter"):
        """Only looks, and only from near. See Model.only()."""
        with self.thin(), self.only(tier):
            yield

    @contextmanager
    def unseen(self):
        """Only solid, for what is drawn in more detail elsewhere."""
        old, self.drawn = self.drawn, False
        try:
            yield
        finally:
            self.drawn = old


class Works(Map):
    """A Map that can make solids out of drawings."""

    def thing(self, group, name, draw, both=True):
        """draw(model) in the red end's coordinates. All of it is solid but thin()."""
        self.model.solid, self.model.cores = [], []
        for side in "SN" if both else "S":
            self.model.r = random.Random(name)
            with self._one(side):
                draw(self.model)
            if side == "S":
                found, self.model.solid = self.model.solid, None
        self.faces(group, name, found, both, self.model.cores)

    def look(self, draw, name="look"):
        """Only looks, for both ends."""
        for side in "SN":
            self.model.r = random.Random(name)
            with self._one(side):
                draw(self.model)

    def block(self, group, name, x0, x1, y0, y1, z0, z1, mat, both=True, **more):
        """A plain cast block. Without windows it is a simple box, the safest solid."""
        if more.get("holes"):
            return self.thing(group, name, lambda m: mass(m, x0, x1, y0, y1, z0, z1, mat, **more), both)
        if both:
            self.span(group, name, x0, x1, y0, y1, z0, z1)
            self.look(lambda m: mass(m, x0, x1, y0, y1, z0, z1, mat, **more), name)
        else:
            self.add(group, name, ((x0 + x1) / 2, y0, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))
            mass(self.model, x0, x1, y0, y1, z0, z1, mat, **more)


# --- Cast walls ---

def hole(a0, a1, y0, y1, depth=0.35, fill=None, back="window_dark", solid=None, hard=False):
    """A recess in a wall. solid: how deep it is for bodies, if that differs. hard: what
    fill draws is solid too. back None is an opening right through."""
    return dict(x0=a0, x1=a1, y0=y0, y1=y1, d=depth, fill=fill, back=back, sd=depth if solid is None else solid, hard=hard)


def _cells(lines_x, lines_y, holes):
    for x0, x1 in zip(lines_x, lines_x[1:]):
        for y0, y1 in zip(lines_y, lines_y[1:]):
            x, y = (x0 + x1) / 2, (y0 + y1) / 2
            if not any(h["x0"] < x < h["x1"] and h["y0"] < y < h["y1"] for h in holes):
                yield x0, x1, y0, y1


def _lines(length, step, start):
    if not step:
        return [0.0, length]
    inner = [start + step * k for k in range(int(-start // step) - 1, int((length - start) // step) + 2)]
    return [0.0] + [v for v in inner if 0.3 < v < length - 0.3] + [length]


def panels(m, w, h, mat, holes=(), grid=(2.5, 2.5), start=(0.0, 0.0), ends="....", tint=1.0, dirt=(0.16, 0.10), drips=0, varied=0.10):
    """A wall in the XY plane that faces +Z, cast in panels with joints between them.
    ends: left, right, bottom, top. "." runs on, "c" draws a cut-off corner, "i" leaves room for one."""
    holes = [dict(o) for o in holes]
    if m.solid is not None:
        with m.unseen():
            xs = sorted({0.0, w, *(v for o in holes for v in (o["x0"], o["x1"]))})
            ys = sorted({0.0, h, *(v for o in holes for v in (o["y0"], o["y1"]))})
            for x0, x1, y0, y1 in _cells(xs, ys, holes):
                m.quad((x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), mat)
            for o in holes:
                _recess(m, o, o["sd"], mat, 1.0)
    shade = lambda y: tint * (1 - dirt[0] * math.exp(-(h - y) / 1.1)) * (1 - dirt[1] * math.exp(-y / 0.7))
    with m.thin():
        px, py = _lines(w, grid[0], start[0]), _lines(h, grid[1], start[1])
        for i, (x0, x1) in enumerate(zip(px, px[1:])):
            for j, (y0, y1) in enumerate(zip(py, py[1:])):
                tone = 1 - varied / 2 + varied * m.r.random()
                near = [o for o in holes if o["x0"] < x1 and o["x1"] > x0 and o["y0"] < y1 and o["y1"] > y0]
                xs = sorted({x0, x1, *(v for o in near for v in (o["x0"], o["x1"]) if x0 < v < x1)})
                ys = sorted({y0, y1, *(v for o in near for v in (o["y0"], o["y1"]) if y0 < v < y1)})
                kinds = (ends[0] if i == 0 else "g", ends[1] if i == len(px) - 2 else "g", ends[2] if j == 0 else "g", ends[3] if j == len(py) - 2 else "g")
                for a0, a1, b0, b1 in _cells(xs, ys, near):
                    k = [kinds[0] if a0 == x0 else ".", kinds[1] if a1 == x1 else ".", kinds[2] if b0 == y0 else ".", kinds[3] if b1 == y1 else "."]
                    _piece(m, a0, a1, b0, b1, k, mat, lambda y: tone * shade(y))
        for o in holes:
            _recess(m, o, o["d"], mat, 0.86 * shade((o["y0"] + o["y1"]) / 2))
        for o in holes:
            if o["y0"] > 0.7 and o["back"]:
                for x in (o["x0"] + 0.1, o["x1"] - 0.1):
                    _drip(m, x, o["y0"], w, holes, mat, shade)
        for i in range(drips):
            _drip(m, m.r.uniform(0.3, w - 0.3), h - (EDGE if ends[3] != "." else 0.0), w, holes, mat, shade)
    for o in holes:
        if o["fill"]:
            with m.at(o["x0"], o["y0"], 0):
                if o["hard"]:
                    o["fill"](m, o["x1"] - o["x0"], o["y1"] - o["y0"], o["d"])
                else:
                    with m.thin():
                        o["fill"](m, o["x1"] - o["x0"], o["y1"] - o["y0"], o["d"])


def _piece(m, x0, x1, y0, y1, k, mat, shade):
    """One flat part of a wall, with its joints (g) or cut corners (c)."""
    room = {"g": GROOVE, "c": EDGE, "i": EDGE, ".": 0.0}
    l, r, b, t = (room[q] for q in k)
    low, high = np.full(3, shade(y0)), np.full(3, shade(y1))
    m.face([(x0 + l, y0 + b, 0), (x1 - r, y0 + b, 0), (x1 - r, y1 - t, 0), (x0 + l, y1 - t, 0)], mat, [low, low, high, high])
    # Where a joint ends: in the corner of the panel, or on the cut-off corner.
    past = lambda kind, size: {"g": 0.0, "c": EDGE - GROOVE, "i": EDGE - GROOVE, ".": 0.0}[kind] if size == GROOVE else {"g": 0.0, "c": EDGE, "i": EDGE, ".": 0.0}[kind]
    for side, size in ((0, l), (1, r), (2, b), (3, t)):
        if k[side] not in "gc" or size == 0:
            continue
        dark = 0.62 if k[side] == "g" else 1.05
        if side < 2:
            x, out = (x0, 1) if side == 0 else (x1, -1)
            p = [(x + out * size, y0 + b, 0), (x + out * size, y1 - t, 0), (x, y1 - past(k[3], size), -size), (x, y0 + past(k[2], size), -size)]
            # A cut-off corner is shaded from one wall to the other, and looks round.
            soft = [(0, 0, 1)] * 2 + [(-out, 0, 0)] * 2 if k[side] == "c" else None
            m.face(p, mat, [low * dark, high * dark, high * dark, low * dark], normals=soft, flip=side == 1)
        else:
            y, out, tone = (y0, 1, low) if side == 2 else (y1, -1, high)
            p = [(x0 + l, y + out * size, 0), (x1 - r, y + out * size, 0), (x1 - past(k[1], size), y, -size), (x0 + past(k[0], size), y, -size)]
            soft = [(0, 0, 1)] * 2 + [(0, -out, 0)] * 2 if k[side] == "c" else None
            m.face(p, mat, np.clip(tone * dark, 0, 1), normals=soft, flip=side == 2)
    for a, x, sx in ((0, x0, 1), (1, x1, -1)):
        for c, y, sy in ((2, y0, 1), (3, y1, -1)):
            if k[a] == "c" and k[c] == "c":
                m.face([(x, y + sy * EDGE, -EDGE), (x + sx * EDGE, y + sy * EDGE, 0), (x + sx * EDGE, y, -EDGE)], mat, low, normals=[(-sx, 0, 0), (0, 0, 1), (0, -sy, 0)], flip=sx * sy < 0)


def _recess(m, o, d, mat, tone):
    x0, x1, y0, y1 = o["x0"], o["x1"], o["y0"], o["y1"]
    if d > 0:
        m.quad((x0, y0, 0), (x0, y0, -d), (x0, y1, -d), (x0, y1, 0), mat, tone)
        m.quad((x1, y0, 0), (x1, y0, -d), (x1, y1, -d), (x1, y1, 0), mat, tone, flip=True)
        low = max(y0, 0.003)  # Not in the plane of the floor.
        m.quad((x0, low, 0), (x1, low, 0), (x1, low, -d), (x0, low, -d), mat, tone * 0.95)
        m.quad((x0, y1, 0), (x1, y1, 0), (x1, y1, -d), (x0, y1, -d), mat, tone * 0.85, flip=True)
    if o["back"]:
        m.quad((x0, y0, -d), (x1, y0, -d), (x1, y1, -d), (x0, y1, -d), o["back"], tone if o["back"] != "window_dark" else 1.0)


def _drip(m, x, y, w, holes, mat, shade):
    """Dirty water that ran down from a ledge: dark in the middle, gone at the edges."""
    wide, long = m.r.uniform(0.07, 0.2), min(y - 0.05, m.r.uniform(0.6, 2.4))
    rusty = m.r.random() < 0.3
    if long < 0.3 or x - wide < 0.05 or x + wide > w - 0.05:
        return
    if any(o["x0"] < x + wide and o["x1"] > x - wide and o["y0"] < y - 0.02 and o["y1"] > y - long for o in holes):
        return
    dark = vec(0.74, 0.56, 0.42) if rusty else vec(0.62, 0.60, 0.57)
    rows = [(y, dark), (y - long * 0.45, dark * 0.6 + 0.4), (y - long, np.ones(3))]
    for (ya, ca), (yb, cb) in zip(rows, rows[1:]):
        for s in (-1, 1):
            ea, eb = np.full(3, shade(ya)), np.full(3, shade(yb))
            m.face([(x, yb, 0.004), (x + s * wide, yb, 0.004), (x + s * wide, ya, 0.004), (x, ya, 0.004)], mat, [cb * eb, eb, ea, ca * ea], flip=s < 0)


def mass(m, x0, x1, y0, y1, z0, z1, mat, holes=None, skip="", grid=(2.5, 2.5), tint=1.0, top=None, bottom=None, top_grid=None, dirt=(0.16, 0.10), drips=1, over=0.0):
    """A cast block from corner to corner. holes: {"+x": [hole(from, to, ...)]} with the
    places given in the map's own coordinates. Joints lie on whole steps of the grid."""
    holes = holes or {}
    has = lambda s: s not in skip
    deep = {s: 0.03 + max([o["sd"] for o in holes.get(s, ()) if o["back"]], default=0.0) for s in ("+x", "-x", "+y", "-y", "+z", "-z")}
    inside = ((x0 + deep["-x"], x1 - deep["+x"]), (y0 + deep["-y"], y1 - deep["+y"]), (z0 + deep["-z"], z1 - deep["+z"]))
    if min(b - a for a, b in inside) > 0.2:
        m.core([(x, y, z) for x in inside[0] for y in inside[1] for z in inside[2]])
    local = lambda list_, a, way: [{**o, "x0": min((o["x0"] - a) * way, (o["x1"] - a) * way), "x1": max((o["x0"] - a) * way, (o["x1"] - a) * way),
                                    "y0": max(0.0, o["y0"] - y0), "y1": o["y1"] - y0} for o in list_]
    b = "c" if has("-y") and y0 > 0.02 else "."
    t = "c" if has("+y") else "."
    step = grid or (0, 0)
    for side, at, ry, w, a, way, ends in (("+z", (x0, y0, z1), 0, x1 - x0, x0, 1, ("-x", "+x")), ("-z", (x1, y0, z0), 180, x1 - x0, x1, -1, ("+x", "-x")),
                                         ("+x", (x1, y0, z1), 90, z1 - z0, z1, -1, ("+z", "-z")), ("-x", (x0, y0, z0), -90, z1 - z0, z0, 1, ("-z", "+z"))):
        if not has(side):
            continue
        cut = "c" if side[1] == "z" else "i"
        with m.at(*at, ry=ry):
            panels(m, w, y1 - y0, mat, local(holes.get(side, ()), a, way), step, ((-a) * way % step[0] if step[0] else 0, -y0 % step[1] if step[1] else 0),
                   (cut if has(ends[0]) else ".") + (cut if has(ends[1]) else ".") + b + t, tint, dirt, drips)
    flat = lambda l, r, f, k: "".join("i" if has(s) else "." for s in (l, r, f, k))
    if has("+y"):
        g = top_grid or (0, 0)
        with m.at(x0, y1, z1, basis=turn((1, 0, 0), -90)):
            panels(m, x1 - x0, z1 - z0, top or mat, [dict(o, y0=z1 - o["y1"], y1=z1 - o["y0"], x0=o["x0"] - x0, x1=o["x1"] - x0) for o in holes.get("+y", ())], g, (-x0 % g[0] if g[0] else 0, z1 % g[1] if g[1] else 0), flat("-x", "+x", "+z", "-z"), tint, (0, 0))
    if has("-y") and y0 > 0.02:
        with m.at(x0, y0, z0, basis=turn((1, 0, 0), 90)):
            panels(m, x1 - x0, z1 - z0, bottom or mat, (), step, (-x0 % step[0] if step[0] else 0, -z0 % step[1] if step[1] else 0), flat("-x", "+x", "-z", "+z"), tint * 0.9, (0, 0))


def slab(m, points, y0, y1, top, side=None, bottom=None, open_edges=(), tint=1.0):
    """A floor with any outline of (x, z) points, either way around. open_edges: numbers
    of the sides that touch another floor."""
    outline = [(float(x), -float(z)) for x, z in points]
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1])) < 0:
        outline = outline[::-1]
        open_edges = [(len(outline) - 2 - i) % len(outline) for i in open_edges]
    for tri in _ears(outline):
        m.face([(x, y1, -q) for x, q in tri], top, tint)
        m.face([(x, y0, -q) for x, q in tri], bottom or side or top, tint * 0.85, flip=True)
    for i, (a, b) in enumerate(zip(outline, outline[1:] + outline[:1])):
        if i not in open_edges:
            m.face([(a[0], y0, -a[1]), (b[0], y0, -b[1]), (b[0], y1, -b[1]), (a[0], y1, -a[1])], side or top, tint * 0.94)


# --- What is in the windows ---

def glass(step=1.1, bar=0.05, mat="steel"):
    """Bars that divide a pane. The pane is the back of the hole."""
    def draw(m, w, h, d):
        n = max(1, round(w / step))
        for i in range(n + 1):
            x = min(max(w * i / n, bar / 2), w - bar / 2)
            with m.at(x, 0, -d + 0.04):
                m.box((bar, h, 0.08), mat, 0.8, skip="-z+y-y")
        for y in (bar / 2, h - bar / 2) + ((h * 0.62,) if h > 1.6 else ()):
            with m.at(w / 2, y - bar / 2, -d + 0.035):
                m.box((w, bar, 0.07), mat, 0.75, skip="-z-x+x")
    return draw


def louvre(mat="steel", step=0.13):
    """Sloping blades, one above the other. Give the hole back="void" and solid=0.06."""
    def draw(m, w, h, d):
        n = max(2, round(h / step))
        for i in range(n):
            y = h * i / n
            tone = 0.85 + 0.2 * m.r.random()
            m.quad((0, y, -0.04), (w, y, -0.04), (w, y + step - 0.02, -0.13), (0, y + step - 0.02, -0.13), mat, tone)
            m.quad((0, y + 0.018, -0.04), (w, y + 0.018, -0.04), (w, y, -0.04), (0, y, -0.04), mat, tone * 1.1, flip=True)
            m.quad((0, y, -0.041), (w, y, -0.041), (w, y + step - 0.025, -0.135), (0, y + step - 0.025, -0.135), mat, tone * 0.5, flip=True)
        for x in [0.02, w - 0.02] + [w * i / round(w / 1.2) for i in range(1, round(w / 1.2))]:
            with m.at(x, 0, -0.05):
                m.box((0.04, h, 0.05), mat, 0.8, skip="+y-y")
    return draw


def pipes(count, r=0.07, mat="steel", second="rust", across=False):
    """A bundle of pipes with flanges and brackets in a chase. Use hard=True."""
    def draw(m, w, h, d):
        length, room = (w, h) if across else (h, w)
        x = room / count / 2
        for i in range(count):
            size = min(room / count * 0.42, r * (0.7 + 0.8 * m.r.random()))
            place = room * (i + 0.5) / count
            deep = -d + 0.06 + size
            end = lambda s: (s, place, deep) if across else (place, s, deep)
            which = second if m.r.random() < 0.35 else mat
            tone = 0.85 + 0.3 * m.r.random()
            m.tube([end(0), end(length)], size, which, min(1, tone), sides=8, caps=False)
            with m.thin():
                for s in np.arange(m.r.uniform(0.4, 1.2), length - 0.2, 2.2):
                    m.tube([end(s), end(s + 0.05)], size * 1.35, which, 0.8, sides=8)
                    m.tube([end(s + 0.07), end(s + 0.12)], size * 1.35, which, 0.8, sides=8)
        with m.thin():
            for s in np.arange(0.9, length - 0.3, 1.9):
                a, b = ((s, 0, -d + .03), (s, room, -d + .03)) if across else ((0, s, -d + .03), (room, s, -d + .03))
                m.beam(a, b, 0.07, 0.06, "steel", 0.7, up=(0, 0, 1))
    return draw


def grille(gap=0.16, bar=0.03, mat="steel"):
    def draw(m, w, h, d):
        n = round(w / gap)
        for i in range(1, n):
            with m.at(w * i / n, 0, -0.06):
                m.box((bar, h, bar), mat, 0.9, skip="+y-y")
        for y in np.arange(0.3, h - 0.1, 0.8):
            with m.at(w / 2, y, -0.075):
                m.box((w, 0.05, 0.02), mat, 0.8, skip="+x-x")
    return draw


SEGMENTS = {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd", 4: "fgbc", 5: "afgcd", 6: "afgedc", 7: "abc", 8: "abcdefg", 9: "abcdfg"}


def digits(m, number, size, mat, tint=1.0):
    """Painted numbers out of plain bars, around the middle of their foot, facing +Z."""
    text = [int(c) for c in str(number)]
    w, t = size * 0.5, size * 0.13
    for i, n in enumerate(text):
        x = (i - (len(text) - 1) / 2) * (w + t * 2) - (w * 0.37 if n == 1 else 0)
        for s in SEGMENTS[n]:
            cx, cy, sx, sy = {"a": (0, size - t / 2, w, t), "g": (0, size / 2, w - 2 * t, t), "d": (0, t / 2, w, t), "f": (-w / 2 + t / 2, size * .75, t, size / 2 - t), "b": (w / 2 - t / 2, size * .75, t, size / 2 - t),
                              "e": (-w / 2 + t / 2, size * .25, t, size / 2 - t), "c": (w / 2 - t / 2, size * .25, t, size / 2 - t)}[s]
            m.quad((x + cx - sx / 2, cy - sy / 2, 0.006), (x + cx + sx / 2, cy - sy / 2, 0.006), (x + cx + sx / 2, cy + sy / 2, 0.006), (x + cx - sx / 2, cy + sy / 2, 0.006), mat, tint)


def door(number=None, mat="paint_red", solid_leaf=True):
    """A steel door in its frame, for a hole with back="void" and solid=0.12."""
    def draw(m, w, h, d):
        for x in (0.05, w - 0.05):
            with m.at(x, 0, -0.1):
                m.box((0.1, h, 0.12), "steel", 0.85, skip="-y+y")
        with m.at(w / 2, h - 0.1, -0.1):
            m.box((w - 0.2, 0.1, 0.12), "steel", 0.85, skip="-x+x+y")
        leaves = 2 if w > 1.6 else 1
        size = (w - 0.2) / leaves
        for i in range(leaves):
            with m.at(0.1 + size * (i + 0.5), 0.02, -0.14):
                m.box((size - 0.02, h - 0.13, 0.05), mat, 0.9, bevel=0.01, skip="-z")
                with m.at(0, 0, 0.025):
                    with m.at(0, 0.18, 0.004):
                        m.box((size * 0.8, 0.32, 0.008), "steel", 0.95, skip="-z")
                    side = (size / 2 - 0.13) * (1 if i == 0 else -1)
                    m.tube([(side, 1.0, 0.0), (side, 1.0, 0.05), (side, 1.28, 0.05), (side, 1.28, 0.0)], 0.013, "steel", 1.0, sides=6)
                    with m.at(0, h - 0.85, 0):
                        if i == 0 and number is not None:
                            digits(m, number, 0.34, "lamp", 0.8)
    return draw


# --- Steel ---

def rail(m, points, inside=1, mat="steel", tint=1.0, toe=True, ends=(True, True)):
    """A handrail along points on the floor. inside: which side people walk on, seen
    along the way: 1 is right. The bars there are smooth, so nobody gets caught."""
    points = [np.asarray(p, float) for p in points]
    for n, (a, b) in enumerate(zip(points, points[1:])):
        way = unit(vec(b[0] - a[0], 0, b[2] - a[2]))
        out = np.cross(way, UP) * -inside
        a2, b2 = a + out * 0.05, b + out * 0.05
        m.beam(a2 + UP * 1.02, b2 + UP * 1.02, 0.07, 0.05, mat, tint)
        for y in (0.42, 0.72):
            m.beam(a2 + UP * y, b2 + UP * y, 0.03, 0.03, mat, tint * 0.9)
        if toe:
            m.beam(a2 + UP * 0.06, b2 + UP * 0.06, 0.02, 0.12, mat, tint * 0.85)
        long = float(np.linalg.norm(b - a))
        count = max(1, round(long / 1.7))
        for i in range(count + 1):
            if (i == 0 and n > 0) or (i == 0 and not ends[0]) or (i == count and n == len(points) - 2 and not ends[1]):
                continue
            p = a + (b - a) * min(max(i / count, 0.03 / long), 1 - 0.03 / long) + out * 0.075
            with m.thin():
                m.beam(p - UP * 0.12, p + UP * 1.0, 0.045, 0.045, mat, tint * 0.8, up=way)


def steel_stairs(m, width, height, depth, mat="steel"):
    """A closed steel stair that rises towards -Z, open below. The origin is the middle of
    its foot. The solid is a sloping plate whose top touches the front of every step."""
    slope = math.hypot(height, depth)
    thick = 0.34 * slope / depth
    w = width / 2
    low = thick * depth / height
    side = [(depth / 2, 0), (-depth / 2, height), (-depth / 2, height - thick), (depth / 2 - low, 0)]
    with m.unseen():
        with m.at(ry=-90):
            m.prism(side, -w, w, mat)
    with m.thin():
        with m.at(ry=-90):
            for x0, x1 in ((-w, -w + 0.06), (w - 0.06, w)):
                m.prism(side, x0, x1, mat, 0.95)
        # Cast concrete between steel ribs: one dark sheet looks like a hole from below.
        # The ribs lie a little inside the solid.
        top, foot = vec(0, height - thick, -depth / 2), vec(0, 0, depth / 2 - low)
        inward = unit(vec(0, depth, height)) * 0.05
        side_to = vec(w - .06, 0, 0)
        m.quad(top - side_to + inward, top + side_to + inward, foot + side_to + inward, foot - side_to + inward, "raw_concrete", 0.9)
        ribs = max(2, round(slope / 1.2))
        for i in range(1, ribs):
            at = top + (foot - top) * i / ribs + inward * 0.5
            m.beam(at - side_to, at + side_to, 0.05, 0.09, mat, 0.95, up=inward)
        n = max(2, round(height / 0.14))
        for i in range(n):
            y, z = height * (i + 1) / n, depth / 2 - depth * (i + 1) / n
            y0, run = height * i / n, depth / n
            shade = 0.9 + 0.2 * m.r.random()
            # The front edge of a step touches the slope.
            m.quad((-w + .06, y0, z + run), (w - .06, y0, z + run), (w - .06, y0, z), (-w + .06, y0, z), "grating", shade) if i else None
            m.quad((-w + .06, y0, z), (w - .06, y0, z), (w - .06, y, z), (-w + .06, y, z), mat, 0.55)
            m.quad((-w + .06, y - .05, z + .003), (w - .06, y - .05, z + .003), (w - .06, y - .004, z + .003), (-w + .06, y - .004, z + .003), "paint_yellow", 0.9)


def grated_deck(m, x0, x1, y1, z0, z1, thick=0.25, skip="", mat="steel"):
    """The look of a steel walkway: grating in a frame, with beams below. Its solid is a box."""
    with m.thin():
        m.quad((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0), "grating", 1.0, grain=(1, 0, 0) if z1 - z0 > x1 - x0 else (0, 0, 1))
        with m.at((x0 + x1) / 2, y1 - thick, (z0 + z1) / 2):
            m.box((x1 - x0, thick, z1 - z0), mat, 0.95, skip="+y-y" + skip)
        y0 = y1 - thick
        m.quad((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), "rust", 1.0)
        long_z = z1 - z0 > x1 - x0
        n = max(1, round((z1 - z0 if long_z else x1 - x0) / 1.3))
        for i in range(n + 1):
            t = min(max(i / n, 0.04), 0.96)
            a, b = ((x0 + .1, z0 + (z1 - z0) * t), (x1 - .1, z0 + (z1 - z0) * t)) if long_z else ((x0 + (x1 - x0) * t, z0 + .1), (x0 + (x1 - x0) * t, z1 - .1))
            m.beam((a[0], y1 - thick - 0.05, a[1]), (b[0], y1 - thick - 0.05, b[1]), 0.08, 0.1, mat, 0.7)
    for k in (0.18, 0.82):
        a, b = ((x0 + (x1 - x0) * k, z0 + .02), (x0 + (x1 - x0) * k, z1 - .02)) if long_z else ((x0 + .02, z0 + (z1 - z0) * k), (x1 - .02, z0 + (z1 - z0) * k))
        with m.thin():
            m.beam((a[0], y1 - thick - 0.14, a[1]), (b[0], y1 - thick - 0.14, b[1]), 0.09, 0.1, mat, 0.8)


def lamp_post(m, h=3.4, globes=3):
    """Round lamps on a stalk, like on a square of the seventies."""
    m.cylinder(0.055, h, "steel", 0.8, sides=8)
    with m.thin():
        m.lathe([(0.2, 0), (0.2, 0.04), (0.1, 0.12), (0.055, 0.14)], "steel", 0.7, 10)
    for i in range(globes):
        a = 2 * math.pi * i / globes
        x, z = (0.42 * math.sin(a), 0.42 * math.cos(a)) if globes > 1 else (0, 0)
        with m.thin():
            if globes > 1:
                m.tube([(0, h - 0.25, 0), (x * .7, h - 0.22, z * .7), (x, h - 0.1, z), (x, h, z)], 0.022, "steel", 0.8, sides=6)
            with m.at(x, h - 0.02, z):
                m.cylinder(0.07, 0.05, "steel", 0.7, 8)
        with m.at(x, h + 0.2, z):
            m.sphere(0.2, "lamp", 0.95, 12, 7)


def wall_lamp(m, w=0.32, h=0.18):
    """A small caged light on a wall, around the middle of its back. Faces +Z."""
    with m.thin():
        with m.at(0, -h / 2, 0.02):
            m.box((w, h, 0.04), "steel", 0.8, 0.01, skip="-z")
        with m.at(0, -h * .33, 0.06):
            m.box((w * .8, h * .66, 0.05), "lamp", 1.0, 0.015, skip="-z")
        for x in (-w * .22, w * .22):
            with m.at(x, -h / 2, 0.095):
                m.box((0.015, h, 0.012), "steel", 0.7)


def strip_light(m, a, b, mat="glow_red", size=0.05):
    """A thin bar of light in the colour of the end, on a dark back."""
    with m.thin():
        m.beam(a, b, size, size * 0.6, mat)


def grasses(m, x0, x1, z0, z1, y, per_square=55):
    """Long blades that lean over, in a bed at the height y."""
    with m.thin():
        for i in range(int((x1 - x0) * (z1 - z0) * per_square)):
            with m.at(m.r.uniform(x0, x1), y, m.r.uniform(z0, z1), ry=m.r.uniform(0, 360)):
                w, h, lean = m.r.uniform(.02, .045), m.r.uniform(.3, .85), m.r.uniform(.05, .35)
                tone = m.r.uniform(.7, 1.0)
                for flip in (False, True):
                    m.face([(-w, 0, 0), (w, 0, 0), (w * .8, h * .6, lean * .4), (-w * .8, h * .6, lean * .4)], "grass", tone * .75, flip=flip)
                    m.face([(-w * .8, h * .6, lean * .4), (w * .8, h * .6, lean * .4), (0, h, lean)], "grass", tone, flip=flip)


# --- Round things ---

def toward(i):
    t = math.radians(SECTOR * i)
    return vec(math.sin(t), 0, math.cos(t))


def revolve(m, outline, first, last, mat, caps=(True, True), skip=(), mats=None, tint=1.0, soft=True, dirt=0.0, filled=False):
    """Turns a closed outline of (radius, height) points, counter-clockwise, around the Y axis
    from sector to sector. outline may be a function of the sector, for spirals. skip and
    mats go by the number of the side that starts at that point."""
    at = outline if callable(outline) else lambda i: outline
    mats = mats or {}
    count = len(at(first))
    widest = max(r for r, _ in at(first))
    size0 = TILE.get(m.swap.get(mat, mat), 2.0)
    for i in range(first, last):
        a, b, da, db = at(i), at(i + 1), toward(i), toward(i + 1)
        if filled:
            m.core([d * max(0.0, r - 0.03) + UP * max(0.01, y - 0.03) for d, one in ((da, a), (db, b)) for r, y in one])
        tone = tint * (0.96 + 0.08 * random.Random(i * 7 + count).random())
        for k in range(count):
            if k in skip:
                continue
            j = (k + 1) % count
            (r0, y0), (r1, y1) = a[k], a[j]
            (s0, v0), (s1, v1) = b[k], b[j]
            if abs(r0 - r1) + abs(y0 - y1) < 1e-6 and abs(s0 - s1) + abs(v0 - v1) < 1e-6:
                continue
            one = mats.get(k, mat)
            size = TILE.get(m.swap.get(one, one), 2.0)
            flat = abs(y1 - y0) < 0.3 * abs(r1 - r0)
            pts = [da * r0 + UP * y0, db * s0 + UP * v0, db * s1 + UP * v1, da * r1 + UP * y1]
            if flat:
                uvs = [(q[0] / size, q[2] / size) for q in pts]
                normals = None
            else:
                around = max(1, round(2 * math.pi * max(r0, r1) / size)) / TURN
                uvs = [(i * around, -y0 / size), ((i + 1) * around, -v0 / size), ((i + 1) * around, -v1 / size), (i * around, -y1 / size)]
                n = unit(vec(y1 - y0, r0 - r1, 0))
                normals = [d * n[0] + UP * n[1] for d in (da, db, db, da)] if soft else None
            color = tone
            if dirt and not flat:
                low, high = (0, 1) if y1 > y0 else (1, 0)
                c = [tone, tone * (1 - dirt)]
                color = [np.full(3, c[q]) for q in (low, low, high, high)]
            keep = [0, 1, 2, 3] if min(r0, r1) > 1e-6 else ([0, 1, 2] if r1 <= 1e-6 else [0, 2, 3])
            m.face([pts[q] for q in keep], one, [color[q] for q in keep] if isinstance(color, list) else color, normals=[normals[q] for q in keep] if normals else None, uvs=[uvs[q] for q in keep])
    for wanted, i, back in ((caps[0], first, True), (caps[1], last, False)):
        if wanted:
            d = toward(i)
            clean = []
            for q in at(i):
                if not clean or abs(q[0] - clean[-1][0]) + abs(q[1] - clean[-1][1]) > 1e-5:
                    clean.append(q)
            for tri in _ears(clean):
                m.face([d * r + UP * y for r, y in tri], mat, tint * 0.95, flip=not back)


def port_wall(m, i, inner, outer, y0, y1, cy, r, mat, ring="raw_concrete", tint=1.0):
    """One sector of a round wall with a round window through it."""
    half = math.radians(SECTOR / 2)
    with m.at(ry=SECTOR * (i + 0.5)):
        for radius, way in ((outer, 1), (inner, -1)):
            w, z = 2 * radius * math.sin(half), radius * math.cos(half)
            bend = lambda x: vec(math.sin(x / radius), 0, math.cos(x / radius)) * way
            _holed(m, w, y0, y1, cy, r, z, mat, tint, way < 0, bend)
        a, b = inner * math.cos(half), outer * math.cos(half)
        n = 20
        for k in range(n):
            t0, t1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
            p = [(math.cos(t) * r, cy + math.sin(t) * r, z) for t, z in ((t0, a), (t1, a), (t1, b), (t0, b))]
            m.face(p, ring, 0.85, normals=[(-math.cos(t), -math.sin(t), 0) for t in (t0, t1, t1, t0)], flip=True)
        with m.at(0, cy, b, basis=turn((1, 0, 0), 90)):
            m.lathe([(r + 0.17, 0.0), (r + 0.17, 0.10), (r + 0.13, 0.14), (r, 0.14), (r, 0.0)], ring, tint * 0.95, n, smooth=False, caps=False)


def _holed(m, w, y0, y1, cy, r, z, mat, tint, flip, bend):
    corners = [math.atan2(y - cy, x) for x in (-w / 2, w / 2) for y in (y0, y1)]
    turns = sorted([2 * math.pi * k / 20 - math.pi for k in range(20)] + corners)
    clean = [turns[0]]
    for t in turns[1:]:
        if t - clean[-1] > 1e-4:
            clean.append(t)

    def edge(t):
        c, s = math.cos(t), math.sin(t)
        k = min((w / 2) / max(1e-9, abs(c)), ((y1 - cy) if s > 0 else (cy - y0)) / max(1e-9, abs(s)))
        return (c * k, cy + s * k, z)
    for a, b in zip(clean, clean[1:] + [clean[0] + 2 * math.pi]):
        p = [(math.cos(a) * r, cy + math.sin(a) * r, z), edge(a), edge(b), (math.cos(b) * r, cy + math.sin(b) * r, z)]
        m.face(p, mat, tint, normals=[bend(q[0]) for q in p], flip=flip)
