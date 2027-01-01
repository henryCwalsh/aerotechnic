"""What Thornwick is built with: pieces that are solid and drawn at once, and the furniture.

Where they all go is in thornwick.py. What is only drawn is in thornwick_parts.py."""
import map_textures  # Its import tells the kit how big every texture is.
from thornwick_parts import *

X, Z, LOW = 30, 54, 12
DECK = 3.9
DEEP = 3.0  # The outer walls are this thick
RED = "cloth_red"
BLUE_SWAP = {"cloth_red": "cloth_blue", "glow_red": "glow_blue"}


class Yard(Map):
    """A Map that also knows solids with any shape."""

    def hull(self, group, name, points):
        """The solid around these points. Look only: draw it yourself."""
        points = [vec(*p) for p in points]
        foot = sum(points) / len(points)
        self._pair(group, name, foot, 0, "hull", [("points", f"PackedVector3Array({', '.join(f'{v:.4g}' for p in points for v in p - foot)})")])
        for i in (-1, -2):
            self.out[i] = self.out[i].replace("shown = false\n", "")

    def drum(self, group, name, p, r, h, sides=8, top=None, start=0.0):
        """A round solid, or a cone. Its corners lie where lathe() puts them."""
        ring = [math.radians(start + 360 * i / sides) for i in range(sides)]
        top = r if top is None else top
        p = vec(*p)
        self.hull(group, name, [p + vec(math.sin(t) * r, 0, math.cos(t) * r) for t in ring] + ([p + vec(math.sin(t) * top, h, math.cos(t) * top) for t in ring] if top > 0.01 else [p + UP * h]))

    def beam(self, group, name, a, b, w, h, mat="timber", bevel=0.02, up=(0, 1, 0), color=0.9):
        """A beam at any angle, that you can also hit."""
        a, b = vec(*a), vec(*b)
        way = unit(b - a)
        side = np.cross(way, np.array(up, float))
        side = unit(side) if np.linalg.norm(side) > 1e-3 else vec(1, 0, 0)
        over = np.cross(side, way)
        self.hull(group, name, [end + side * w / 2 * i + over * h / 2 * j for end in (a, b) for i in (-1, 1) for j in (-1, 1)])
        self.both(lambda m: m.beam(a, b, w, h, mat, np.multiply(color, shade(0.85)), bevel, up))

    def roof(self, group, name, x0, x1, y, z0, z1, h, over=0.0):
        """The solid of a roof with its ridge along X."""
        self.hull(group, name, [(x, y, z) for x in (x0, x1) for z in (z0 - over, z1 + over)] + [(x, y + h, (z0 + z1) / 2) for x in (x0, x1)])

    def _sounds(self, text):
        """Shared parts are walked on like any other, at both ends."""
        faces = self.model.faces
        here = {(*key[:3], ""): [] for key in faces if key[3] in ("", "Shared")}
        for key, some in faces.items():
            if key[3] in ("", "Shared"):
                here[(*key[:3], "")] += some + ([(p * (-1, 1, -1), *rest) for p, *rest in some] if key[3] else [])
        self.model.faces = here
        text = super()._sounds(text)
        self.model.faces = faces
        return text

    def save(self, *args, **more):
        super().save(*args, **more)
        path = os.path.join(ROOT, "world", self.name.lower() + ".tscn")
        text = open(path).read()
        open(path, "w", newline="\n").write(text.replace("[ext_resource", '[ext_resource type="Script" path="res://world/hull_block.gd" id="hull"]\n[ext_resource', 1))


class Sandstone(Model):
    """The kit's stone is grey. Thornwick is built of a warmer one."""

    WARM = {"stone": (1.0, 0.95, 0.87), "stone_trim": (1.0, 0.94, 0.85), "stone_dark": (1.0, 0.95, 0.89), "flagstone": (1.0, 0.95, 0.87), "cobble": (1.0, 0.96, 0.89)}
    TEAM = {*BLUE_SWAP, *BLUE_SWAP.values(), "shaft"}  # And what only one end has

    def face(self, points, mat, color=1.0, **more):
        mat = self.swap.get(mat, mat)
        if not self.tier and mat not in self.TEAM:
            # Both ends show the same mesh, which halves the file.
            with self.only("Shared"):
                return self.face(points, mat, color, **more)
        if self.tier and self.other_end:
            return
        warm = self.WARM.get(mat)
        if warm:
            color = np.multiply(color, warm)
        super().face(points, mat, color, **more)


m = Sandstone((36.0, 19.2))  # Two parts across and six along, so that what is behind you is not drawn
k = Yard("Thornwick", m, BLUE_SWAP)


def put(p, ry=0.0, draw=None):
    """Draws something without a solid at both ends."""
    k._draw(p, ry, draw)


def on(size, mat="stone", **more):
    return lambda q, s: stonebox(q, s, mat, **more)


# --- Walls with openings ---

def over_arch(group, name, curve, top, at, z0, z1):
    """The solid between an arch and the straight line above it, from z0 to z1. Upright pieces
    side by side: long splinters would wedge a player in."""
    for i, ((ax, ay), (bx, by)) in enumerate(zip(curve, curve[1:])):
        if abs(ax - bx) > 0.001 and max(top - ay, top - by) > 0.01:
            k.hull(group, f"{name}{i}", [at(x, y, z) for x, y in ((ax, ay), (bx, by), (bx, top), (ax, top)) for z in (z0, z1)])


def opening(at, w, top, sill=0.0, pointed=1.0, trim=True):
    """A hole in an arch_wall. at is its middle, from the start of the wall. pointed: 1 is
    Gothic, 0 is round, None is square."""
    return dict(at=at, w=w, top=top, sill=sill, pointed=pointed, trim=trim)


def arch_curve(o, steps=5):
    """The upper edge of an opening from its right foot to its left."""
    a, w, top = o["at"], o["w"], o["top"]
    if o["pointed"] is None:
        return [(a + w / 2, top), (a - w / 2, top)]
    high = arch(w, 0.0, o["pointed"], steps)[steps][1]
    # A wide one is pressed flat, or it would start at the floor. Over a way through it starts
    # above the head: a slope lower down pushes you into the ground.
    flat = min(1.0, min((top - o["sill"]) * 0.62, 9 if o["sill"] else max(0.4, top - 1.85)) / high)
    return [(a + x, top - (high - y) * flat) for x, y in arch(w, 0.0, o["pointed"], steps)]


def len_of(points):
    return sum(math.dist(a, b) for a, b in zip(points, points[1:]))


def arch_wall(group, name, a, b, y0, y1, holes=(), thick=0.6, mat="stone", ends="ab", foot=True, top=False, tone=0.97, border=0.17, corner=0):
    """A wall between the plan points a and b with openings right through. The wall is solid
    around them, up to the curve of every arch. ends: which ends you can see. corner: 1 or
    -1 is the side where the ends are corners of a building, and get larger stones."""
    a, b = vec(a[0], 0, a[1]), vec(b[0], 0, b[1])
    long, h = float(np.linalg.norm(b - a)), y1 - y0
    ry = math.degrees(math.atan2(-(b - a)[2], (b - a)[0]))
    spin, p, t = yaw(ry), vec(a[0], y0, a[2]), thick / 2
    at = lambda x, y, z: p + spin @ vec(x, y, z)
    holes = sorted(holes, key=lambda o: o["at"])

    def block(n, x0, x1, low, high):
        if x1 - x0 > 0.01 and high - low > 0.01:
            k.hull(group, name + n, [at(x, y, z) for x in (x0, x1) for y in (low, high) for z in (-t, t)])

    x, spans, over = 0.0, [], []
    for i, o in enumerate(holes):
        x0, x1 = o["at"] - o["w"] / 2, o["at"] + o["w"] / 2
        spans.append((x, x0))
        block(f"Pier{i}", x, x0, 0, h)
        block(f"Sill{i}", x0, x1, 0, o["sill"])
        curve = arch_curve(o)
        if o["pointed"] is None:
            block(f"Over{i}", x0, x1, o["top"], h)
        else:
            over_arch(group, f"{name}Over{i}", curve, h, lambda x, y, z: at(x, y, z), -t, t)
        over.append(curve)
        x = x1
    spans.append((x, long))
    block("PierZ", x, long, 0, h)

    # Drawn with more points than the solid has: a few centimetres beside it at most.
    fine = [arch_curve(o, max(3, 2 * round(len_of(curve) / 1.7) + 1)) if o["pointed"] is not None else curve for o, curve in zip(holes, over)]
    room = lambda x: min(x1 - x0 for x0, x1 in spans if abs(x - x0) < 0.01 or abs(x - x1) < 0.01)

    def jambs(q, o, curve, flip):
        """Long and short stones at the sides of an opening, and wedges over it."""
        arch_stones(q, flip(curve), min(0.3, border + 0.1), 0.07)
        low = 0.32 if foot and o["sill"] < 0.3 else 0
        for s, x in ((1, o["at"] + o["w"] / 2), (-1, o["at"] - o["w"] / 2)):
            space = room(x)
            for i, (y0, y1) in enumerate(courses(q, max(o["sill"], low), curve[0][1])):
                wide = min(0.38 if i % 2 else 0.23, space * 0.44)
                stone(q, flip(slab(min(x, x + s * wide) - 0.005 * s, max(x, x + s * wide) - 0.005 * s, y0, y1)), 0.065 + float(D.uniform(-0.01, 0.006)), color=0.97)

    def look(q):
        with q.at(*p, ry=ry):
            for way, side in ((0, 1), (180, -1)):
                flip = lambda pts: [(-px, py) for px, py in pts[::-1]] if way else pts
                for x0, s, tag in ((0.0, 1, "a"), (long, -1, "b")):
                    if tag in ends and side == corner:
                        with q.at(ry=way), q.at(0, 0, t):
                            for i, (c, d) in enumerate(courses(q, 0.32 if foot else 0, h)):
                                wide = min(0.55 if i % 2 else 0.32, room(x0) * 0.55)
                                stone(q, flip(slab(min(x0, x0 + s * wide), max(x0, x0 + s * wide), c, d)), 0.04 + float(D.uniform(-0.008, 0.006)), b=0.024)
                        with q.at(x0, 0, 0, ry=-90 * s):  # Round the corner
                            for i, (c, d) in enumerate(courses(q, 0.32 if foot else 0, h)):
                                wide = 0.34 if i % 2 else 0.58
                                u0, u1 = sorted((side * s * (t + 0.03), side * s * (t - wide)))
                                stone(q, slab(u0, u1, c, d), 0.04 + float(D.uniform(-0.008, 0.006)), b=0.024)
            for side in (1, -1):
                f = lambda pts, c=tone: q.face([(px, py, side * t) for px, py in pts], mat, c, flip=side < 0)
                for x0, x1 in spans:
                    if x1 - x0 > 0.01:
                        f([(x0, 0), (x1, 0), (x1, h), (x0, h)])
                with q.at(ry=0 if side > 0 else 180), q.at(0, 0, t):
                    for x0, x1 in spans:
                        x0, x1 = (x0 + 0.45, x1 - 0.45) if side > 0 else (0.45 - x1, -x0 - 0.45)
                        if x1 - x0 > 0.5:
                            rough(q, x0, x1, 0.4, h)
                for o, curve in zip(holes, fine):
                    x0, x1 = o["at"] - o["w"] / 2, o["at"] + o["w"] / 2
                    if o["sill"] > 0:
                        f([(x0, 0), (x1, 0), (x1, o["sill"]), (x0, o["sill"])])
                    for (ax, ay), (bx, by) in zip(curve, curve[1:]):
                        if min(h - ay, h - by) > 0.001:
                            f([(bx, by), (ax, ay), (ax, h), (bx, h)])
            for o, curve in zip(holes, fine):
                x0, x1, s = o["at"] - o["w"] / 2, o["at"] + o["w"] / 2, o["sill"]
                path = [(x1, s)] + curve + [(x0, s)]
                if o["pointed"] is None:
                    lining(q, [pair for pair in zip(path, path[1:]) if math.dist(*pair) > 1e-3], t)
                else:
                    rows = courses(q, s, curve[0][1]) if curve[0][1] - s > 0.02 else []
                    lining(q, [[(x1, c), (x1, d)] for c, d in rows] + [curve[i:i + 3] for i in range(0, len(curve) - 2, 2)] + [[(x0, d), (x0, c)] for c, d in rows[::-1]], t)
                if s > 0:
                    q.quad((x0, s, t), (x1, s, t), (x1, s, -t), (x0, s, -t), "stone_trim", 0.95)
                if o["trim"]:
                    middle = vec(o["at"], s + (o["top"] - s) * 0.4, 0)[:2]
                    wide, tall = o["w"] / 2, o["top"] - s
                    outer = [(o["at"] + (px - o["at"]) * (1 + border / wide), py + border * 1.2 * max(0.0, (py - s) / tall)) for px, py in path]
                    for way in (0, 180):
                        with q.at(ry=way):
                            flip = lambda pts: [(-px, py) for px, py in pts[::-1]] if way else pts
                            with q.at(0, 0, t):
                                if o["pointed"] is None:
                                    molding(q, flip(path), flip(outer), 0.09, "stone_trim", vary=0.14)
                                else:
                                    jambs(q, o, curve, flip)
                                if s > 0:
                                    c = -o["at"] if way else o["at"]
                                    bar(q, c - wide - border - 0.06, c + wide + border + 0.06, s - 0.15, s, 0, 0.10, "stone_trim", 0.95, 0.03, "-z")
            if foot:
                for way in (0, 180):
                    with q.at(ry=way):
                        for x0, x1 in spans + [(o["at"] - o["w"] / 2, o["at"] + o["w"] / 2) for o in holes if o["sill"] > 0.5]:
                            if x1 - x0 > 0.45:
                                c0, c1 = (-x1, -x0) if way else (x0, x1)
                                with q.at(0, 0, t):
                                    plinth(q, c0, c1, 0.32, 0.06)
            for x0, way, tag in ((0.0, -1, "a"), (long, 1, "b")):
                if tag in ends:
                    q.quad((x0, 0, t), (x0, 0, -t), (x0, h, -t), (x0, h, t), mat, tone, flip=way < 0)
            if top:
                bar(q, -0.05, long + 0.05, h - 0.16, h, -t - 0.06, t + 0.06, "stone_trim", 0.95, 0.03)
    k.both(look)


def sloped(group, name, a, b, w, thick, mat="planks"):
    """The solid of a flat way from a to b, given along the middle of its upper side."""
    a, b = vec(*a), vec(*b)
    side = unit(np.cross(b - a, UP)) * w / 2
    k.hull(group, name, [p + side * s - UP * d for p in (a, b) for s in (-1, 1) for d in (0, thick)])


def slate_ridge(w, h, mat="slate", timber=True):
    """How to draw a SurfRamp as a long roof. Its slates lie on the very faces that you surf
    on. w and h are those of one side."""
    def draw(q, cuts):
        run, size, row = 0.0, TILE[mat], 0.24
        rows = round(math.hypot(w, h) / row)
        for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
            far = run + float(np.linalg.norm(b[0] - a[0]))
            for s in (1, 2):
                n = np.cross(b[0] - a[0], a[s] - a[0])
                n = unit(n if n[1] > 0 else -n)
                at = lambda end, t: end[0] + (end[s] - end[0]) * t
                for r in range(rows):
                    t0, t1 = r / rows, (r + 1) / rows
                    v0, v1 = r * row / size, (r + 0.995) * row / size
                    up = n * 0.016
                    pts = [at(a, t1) + up, at(b, t1) + up, at(b, t0), at(a, t0)]
                    uv = [(run / size, v1), (far / size, v1), (far / size, v0), (run / size, v0)]
                    tone = shade(0.84)
                    turned = np.cross(pts[1] - pts[0], pts[2] - pts[0]) @ n < 0
                    q.face(pts, mat, tone, uvs=uv, flip=turned)
                    q.face([at(a, t1), at(b, t1), at(b, t1) + up, at(a, t1) + up], mat, tone * 0.6, uvs=[(run / size, v1), (far / size, v1), (far / size, v1 - 0.01), (run / size, v1 - 0.01)], flip=turned)
                with q.only("Clutter"):
                    many = round(float(np.linalg.norm(b[0] - a[0])) * math.hypot(w, h) * 0.9)
                    loose(q, *((a[0], b[0], b[s], a[s]) if np.cross(b[s] - a[s], a[0] - a[s])[1] > 0 else (b[0], a[0], a[s], b[s])), many, mat, row, 0.026)
                q.beam(a[s] + vec(0, -0.07, 0), b[s] + vec(0, -0.07, 0), 0.1, 0.16, "timber", shade(0.9))  # Gutter board
            q.quad(a[1], a[2], b[2], b[1], "planks", 0.75, grain=b[0] - a[0], flip=np.cross(a[2] - a[1], b[2] - a[1])[1] > 0)
            q.beam((a[1] * 0.97 + a[2] * 0.03) - UP * 0.05, (a[2] * 0.97 + a[1] * 0.03) - UP * 0.05, 0.16, 0.1, "timber", shade(0.85))
            run = far
        for a, b in zip(cuts, cuts[1:]):
            ridge(q, a[0] + UP * 0.01, b[0] + UP * 0.01, "clay", 0.075, 0.45)
        for end, inner in ((cuts[0], cuts[1]), (cuts[-1], cuts[-2])):  # The gables
            out = unit(unit(end[0] - inner[0]) * vec(1, 0, 1))
            wide = float(np.linalg.norm(end[1] - end[2]))
            with q.at(end[0][0], end[0][1] - h, end[0][2], ry=math.degrees(math.atan2(out[0], out[2]))):
                sheet(q, [(-wide / 2, 0), (wide / 2, 0), (0, h)], "plaster", 0.95)
                for s in (-1, 1):
                    q.beam((s * wide / 2, 0.02, 0.03), (0, h - 0.03, 0.03), 0.09, 0.24, "timber", 0.95, 0.02, up=(s, 0, 0))
                    q.beam((s * 0.2, 0.2, 0.025), (s * wide * 0.21, h * 0.38, 0.025), 0.05, 0.15, "timber", 0.85)
                bar(q, -wide / 2, wide / 2, 0, 0.2, 0, 0.06, "timber", 0.9, 0.015, "-z")
                bar(q, -wide * 0.27, wide * 0.27, h * 0.38, h * 0.38 + 0.18, 0, 0.055, "timber", 0.9, 0.015, "-z")
                bar(q, -0.09, 0.09, 0.2, h - 0.4, 0, 0.05, "timber", 0.9, 0.015, "-z")
                for s in (-1, 1):
                    with q.at(s * 0.62, h * 0.435, 0):
                        casement(q, 0.5, 0.8, "window_warm")
    return draw


# --- The tops of the walls, and what stands on them ---

def top_course(q, w):
    """The row of corbels and the eaves of the yard walls."""
    course(q, -w / 2, w / 2, 11.3, 11.57, 0.12)
    for i in range(round(w / 0.6)):
        x = -w / 2 + 0.3 + i * w / round(w / 0.6)
        bar(q, x - 0.13, x + 0.13, 10.95, 11.31, 0, 0.10, "stone_trim", shade(0.85), 0, "-z+y")
    bar(q, -w / 2, w / 2, LOW - 0.14, LOW, 0, 0.12, "timber", 0.9, 0.02, "-z")


def wall_eaves(q, w):
    """Single slates on the top of a wall, along its edge and here and there."""
    down = unit(vec(0, -2.1, 1.32))
    eaves(q, (-w / 2, LOW, 0.12), (w / 2, LOW, 0.12), vec(0, down[2], -down[1]), down)
    loose(q, (-w / 2, LOW + 2.1, -1.2), (w / 2, LOW + 2.1, -1.2), (w / 2, LOW, 0.12), (-w / 2, LOW, 0.12), round(w * 2))


def wall_top(q, w):
    wall_eaves(q, w)
    tiled(q, (-w / 2, LOW + 2.1, -1.2), (w / 2, LOW + 2.1, -1.2), (w / 2, LOW, 0.12), (-w / 2, LOW, 0.12))
    tiled(q, (w / 2, LOW + 2.1, -1.2), (-w / 2, LOW + 2.1, -1.2), (-w / 2, LOW, -DEEP), (w / 2, LOW, -DEEP))
    q.quad((w / 2, 4, -DEEP), (-w / 2, 4, -DEEP), (-w / 2, LOW, -DEEP), (w / 2, LOW, -DEEP), "stone", 0.9)
    ridge(q, (-w / 2, LOW + 2.1, -1.2), (w / 2, LOW + 2.1, -1.2))


# No deeper than a player is wide, so that nobody gets behind the line of the wall.
NICHES, NICHE_W, NICHE_H, NICHE_D = (19.6, 23.4, 27.2), 1.7, 3.5, 0.36


def niche(q, spring, curve):
    w, d = NICHE_W, NICHE_D
    sheet(q, gothic(w, NICHE_H, steps=5), "stone_dark", 0.95, -d)
    q.quad((-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, 0, -d), (-w / 2, 0, -d), "flagstone", 0.9)
    path = [(w / 2, 0)] + curve + [(-w / 2, 0)]
    for (ax, ay), (bx, by) in zip(path, path[1:]):
        q.quad((ax, ay, -d), (ax, ay, 0), (bx, by, 0), (bx, by, -d), "stone_trim", shade(0.84))
    for (ax, ay), (bx, by) in zip(curve, curve[1:]):
        q.quad((bx, by, 0), (ax, ay, 0), (ax, NICHE_H, 0), (bx, NICHE_H, 0), "stone", 0.97)
    molding(q, path, gothic(w + 0.4, NICHE_H + 0.27, steps=5), 0.10, "stone_trim", vary=0.14)


def spire_solid(group, name, p, r, h, sides, start):
    """The solid of spire(): it flares out at the foot."""
    k.drum(group, name + "Foot", p, r * 1.16, h * 0.13, sides, r * 0.86, start)
    k.drum(group, name, (p[0], p[1] + h * 0.13, p[2]), r * 0.86, h * 0.87, sides, 0, start)


def corner_tower(g, n, s):
    """A round stair tower in each corner of the yard."""
    c = (s * (X + 0.7), 0, Z + 0.7)
    r, h, sides = 2.3, 18.5, 12
    k.drum(g, f"Tower{n}", c, r, h, sides)
    k.drum(g, f"TowerTop{n}", (c[0], h, c[2]), r + 0.25, 1.1, sides)
    spire_solid(g, f"TowerRoof{n}", (c[0], h + 1.1, c[2]), r + 0.15, 8.5, sides, 0)

    def look(q):
        q.lathe([(r + 0.09, 0), (r + 0.09, 0.4), (r, 0.5), (r, h)], "stone", 1.0, sides, False, caps=False)
        for y in (5.2, 11.4, 16.0):
            q.lathe([(r, y), (r + 0.09, y + 0.05), (r + 0.09, y + 0.2), (r, y + 0.27)], "stone_trim", 0.93, sides, False, caps=False)
        q.lathe([(r, h - 0.3), (r + 0.25, h), (r + 0.25, h + 1.1), (0, h + 1.1)], "stone_trim", 0.95, sides, False, caps=False)
        for i in range(sides):
            t = 360 * (i + 0.5) / sides
            flat = r * math.cos(math.pi / sides)
            with q.at(ry=t):
                with q.at(0, 0, flat):
                    if i % 2:
                        for y in (2.2, 7.4, 13.0):
                            with q.at(0, y, 0):
                                window(q, 0.42, 1.5, "window_warm" if (i + int(y)) % 3 == 0 else "window_dark", 1, 0.07, border=0.12)
                with q.at(0, h + 0.18, (r + 0.25) * math.cos(math.pi / sides)):
                    sheet(q, gothic(0.6, 0.78, steps=4), "window_dark", z=FLUSH)
                    molding(q, gothic(0.6, 0.78, steps=4), gothic(0.8, 0.9, steps=4), 0.05, "stone_trim")
        with q.at(0, h + 1.1, 0):
            spire(q, r + 0.15, 8.5, sides, start=0, vane=True)
    put(c, 0, look)


def stand(g, n, wall, at, w, h=5.0, rise=4.6):
    """A timber gallery for those who watch, high on the wall and hung with cloth. Its front
    goes on where the wall ends."""
    ry = {"East": -90, "West": 90, "End": 180}[wall]
    spin = yaw(ry)
    base = {"East": vec(X, LOW, at), "West": vec(-X, LOW, at), "End": vec(at, LOW, Z)}[wall]
    p = lambda x, y, z: base + spin @ vec(x, y, z)
    k.hull(g, f"Stand{n}", [p(x, y, z) for x in (-w / 2, w / 2) for y in (0, h) for z in (0, -DEEP)])
    k.hull(g, f"StandRoof{n}", [p(x, y, z) for x in (-w / 2 - 0.25, w / 2 + 0.25) for y, z in ((h, 0.12), (h, -DEEP - 0.1), (h + rise, -DEEP / 2))])

    def look(q):
        bays = round(w / 1.9)
        fachwerk(q, w, 1.25, None, bays * 2, 0)
        with q.at(0, 1.2, 0):
            q.quad((-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, h - 1.2, 0), (-w / 2, h - 1.2, 0), "plaster", 0.93)
            for i in range(bays):
                x = -w / 2 + w * (i + 0.5) / bays
                with q.at(x, 0.25, 0):
                    window(q, w / bays * 0.62, h - 2.3, "window_warm" if R.random() < 0.4 else "window_dark", 2, 0.08, mat="timber", border=0.12)
            for i in range(bays + 1):
                x = min(w / 2 - 0.12, max(-w / 2 + 0.12, -w / 2 + w * i / bays))
                bar(q, x - 0.12, x + 0.12, 0, h - 1.2, 0, 0.09, "timber", shade(0.85), 0.02, "-z", (0, 1, 0))
        bar(q, -w / 2 - 0.05, w / 2 + 0.05, -0.12, 0.16, 0, 0.12, "timber", 0.95, 0.03, "-z", (1, 0, 0))
        bar(q, -w / 2, w / 2, 1.1, 1.32, 0, 0.12, "timber", 0.95, 0.03, "-z", (1, 0, 0))
        bar(q, -w / 2 - 0.2, w / 2 + 0.2, h - 0.25, h, 0, 0.12, "timber", 0.95, 0.03, "-z", (1, 0, 0))
        with q.at(0, 1.1, 0.055):
            drape(q, w - 0.3, 1.0, RED, bays)
        for s in (-1, 1):
            with q.at(s * w / 2, 0, -DEEP / 2, ry=90 * s):
                fachwerk(q, DEEP, h, None, 2, 0.8)
                with q.at(0, h, 0.25):
                    sheet(q, [(-DEEP / 2 - 0.1, 0), (DEEP / 2 + 0.1, 0), (0, rise)], "plaster", 0.92)
                    for t in (-1, 1):
                        q.beam((t * (DEEP / 2 + 0.1), 0.0, 0.03), (0, rise - 0.05, 0.03), 0.1, 0.2, "timber", 0.9, 0.02, up=(t, 0, 0))
                    bar(q, -DEEP / 2, DEEP / 2, 0, 0.18, 0, 0.06, "timber", 0.9, 0.01, "-z")
                    bar(q, -0.09, 0.09, 0.1, rise - 0.5, 0, 0.05, "timber", 0.9, 0.01, "-z")
                    bar(q, -0.8, 0.8, 1.7, 1.86, 0, 0.055, "timber", 0.9, 0.01, "-z")
        W = w / 2 + 0.25
        f, b, t = (h, 0.14), (h, -DEEP - 0.12), (h + rise, -DEEP / 2)
        tiled(q, (-W, *t), (W, *t), (W, *f), (-W, *f), "shingle" if n.startswith("Side") else "slate")
        tiled(q, (W, *t), (-W, *t), (-W, *b), (W, *b), "shingle" if n.startswith("Side") else "slate")
        q.quad((-W, h, 0.14), (-W, h, -DEEP), (W, h, -DEEP), (W, h, 0.14), "timber", 0.7, flip=True)
        q.quad((w / 2, -8, -DEEP), (-w / 2, -8, -DEEP), (-w / 2, h, -DEEP), (w / 2, h, -DEEP), "plaster", 0.85)
        ridge(q, (-W, *t), (W, *t), "copper", 0.1)
        for s in (-1, 1):
            with q.at(s * (W - 0.1), h + rise - 0.05, -DEEP / 2):
                finial(q, 0.14, vane=s > 0)
        for i in range(max(1, round(w / 4))):  # Dormers
            x = -w / 2 + w * (i + 0.5) / max(1, round(w / 4))
            with q.at(x, h + rise * 0.30, -DEEP / 2 * 0.34):
                dormer(q)
    put(base, ry, look)


def dormer(q, w=0.95, h=0.95):
    """A small gable that looks out of a steep roof."""
    bar(q, -w / 2, w / 2, -0.3, h, -1.2, 0, "plaster", 0.9, skip="-z-y+y")
    with q.at(0, 0.05, 0):
        casement(q, w * 0.55, h * 0.72)
    for s in (-1, 1):
        bar(q, s * w / 2 - 0.06, s * w / 2 + 0.06, -0.3, h, -0.06, 0.05, "timber", 0.9, 0.01, "-z")
    q.face([(-w / 2, h, 0), (w / 2, h, 0), (0, h + 0.75, 0)], "plaster", 0.9)
    for s in (-1, 1):
        a, b, c, d = (0, h + 0.82, -1.4), (0, h + 0.82, 0.12), (s * (w / 2 + 0.14), h - 0.12, 0.12), (s * (w / 2 + 0.14), h - 0.12, -1.4)
        tiled(q, *((b, a, d, c) if s > 0 else (a, b, c, d)), "slate", piece=9)
        q.beam((s * (w / 2 + 0.1), h - 0.1, 0.09), (0, h + 0.76, 0.09), 0.05, 0.12, "timber", 0.95, up=(s, 0, 0.0))
    ridge(q, (0, h + 0.82, 0.12), (0, h + 0.82, -1.3), "copper", 0.05)


TOWER_X, TOWER_Z, TOWER_W, TOWER_H = 7.0, 53.0, 3.0, 21.0


def tower_body(q, size):
    w, h, d = size
    q.box((w, h, d), "stone", 1.0, skip="+y-y")
    band(q, w, d, 0, 0.6, 0.1, "stone_dark", 0.95, 0.05, "-y")
    for y in (5.2, 10.2, 14.4, 19.6):
        band(q, w, d, y, 0.24, 0.1)
    quoins(q, w, d, 0.6, h, out=0.06)

    def side(wide, i):
        if i == 0:  # Behind the wall of the yard, where nobody comes
            with q.at(0, 15.2, 0):
                window(q, 1.25, 3.9, "window_dark")
            return
        with q.at(0, 0.6, 0):
            blind_arch(q, 1.3, 3.9)
        rough(q, -wide / 2 + 0.55, wide / 2 - 0.55, 0.8, 10)
        for y, tall, glass in ((5.9, 3.7, "window_warm" if i % 2 else "window_dark"), (10.9, 3.1, "window_dark" if i % 2 else "window_warm"), (15.2, 3.9, "window_dark")):
            with q.at(0, y, 0):
                window(q, 1.25, tall, glass)
    around(q, w, d, side)


def gate_tower(g, n, s):
    """One of the two towers of the gate: 36 m to its tip."""
    p = (s * TOWER_X, 0, TOWER_Z)
    k.two(g, "Gate" + n, p, (TOWER_W, TOWER_H, TOWER_W), draw=lambda q, size: tower_body(q, size))
    k.two(g, "GateTop" + n, (p[0], TOWER_H, p[2]), (TOWER_W + 0.5, 1.0, TOWER_W + 0.5))
    spire_solid(g, "GateSpire" + n, (p[0], TOWER_H + 1, p[2]), TOWER_W * 0.5 * 1.05, 13, 8, 22.5)

    def top(q):
        w = TOWER_W + 0.5
        q.box((w, 1.0, w), "stone_trim", 0.95, 0.03, skip="-y")
        with q.at(0, -0.02, 0):
            q.quad((-w / 2, 0.02, w / 2), (-w / 2, 0.02, -w / 2), (w / 2, 0.02, -w / 2), (w / 2, 0.02, w / 2), "stone_trim", 0.7)

        def side(wide, i):
            for j in range(5):
                x = -wide / 2 + wide * (j + 0.5) / 5
                with q.at(x, 0.16, 0):
                    blind_arch(q, 0.42, 0.7, "stone_dark", 0.05, 0.07, False)
                bar(q, x - 0.1, x + 0.1, -0.42, 0, -0.25, -0.02, "stone_trim", shade(0.85), 0, "-z+y")
        around(q, w, w, side)
        for x in (-1, 1):
            for z in (-1, 1):
                with q.at(x * (w / 2 - 0.2), 1.0, z * (w / 2 - 0.2)):
                    pinnacle(q, 0.42, 3.4)
        with q.at(0, 1.0, 0):
            spire(q, TOWER_W * 0.5 * 1.05, 13, 8, vane=True)
            for ry in (0, 90, 180, 270):
                with q.at(0, 2.2, 0, ry=ry):
                    with q.at(0, 0, 1.12):
                        dormer(q, 0.6, 0.7)
    put((p[0], TOWER_H, p[2]), 0, top)
    for i, (a, b) in enumerate(((-1, -1), (-1, 1), (1, -1), (1, 1))):
        x, z = p[0] + a * (TOWER_W / 2 + 0.05), p[2] + b * (TOWER_W / 2 + 0.05)
        k.hull(g, f"Pinnacle{n}{i}", [(x + u, TOWER_H + y, z + v) for y, w in ((1.0, 0.21), (2.4, 0.25), (4.35, 0.03)) for u in (-w, w) for v in (-w, w)])
    for i, z in enumerate((-1, 1)):
        put((p[0] + s * TOWER_W / 2, 14.7, p[2] + z * 0.75), 90 * s, lambda q: gargoyle(q, 0.85))


# --- Floors, stairs, ramps ---

def leg(g, n, x, z, w=1.0, h=DECK - 0.4, braces=True):
    """A stone pier under a deck, with four wooden arms."""
    k.two(g, n, (x, 0, z), (w, h, w), draw=lambda q, s: stonebox(q, s, cap=0.2, plinth=0.3, quoin=False, trim="stone_trim"))
    if braces:
        for i, (dx, dz) in enumerate(((1, 0), (-1, 0), (0, 1), (0, -1))):
            a, b = (x + dx * w / 2, h - 0.95, z + dz * w / 2), (x + dx * (w / 2 + 0.85), h - 0.06, z + dz * (w / 2 + 0.85))
            k.beam(g, f"{n}Arm{i}", a, b, 0.18, 0.2)


def ramp(g, n, p, size, ry, **more):
    k.two(g, n, p, size, ry, True, draw=lambda q, s: steps(q, s, **more))


def launch(n, p, ry, w, h, top=0.4, **more):
    k.launch("Launch", n, p, ry, w, h, top, draw=lambda q, line, wide: kicker(q, line, wide, **more))


def parapet(q, size, deep=0.045):
    """A low wall with round openings that are closed at the back."""
    w, h, d = size
    q.box((w, h - 0.08, d), "stone", 0.97, skip="+y-y")
    band(q, w, d, h - 0.15, 0.15, 0.05, bevel=0.03)
    band(q, w, d, 0, 0.13, 0.045, bevel=0.03, skip="-y")

    def side(wide, i):
        if wide > 0.9:
            n = round(wide / 0.95)
            for j in range(n):
                with q.at(-wide / 2 + wide * (j + 0.5) / n, 0.13 + (h - 0.28) / 2, 0):
                    r = min(0.3, (h - 0.34) / 2)
                    q.face([(x, y, FLUSH) for x, y in circle(r, n=12)], "stone_dark", 0.9)
                    molding(q, circle(r - 0.05, n=12), circle(r + 0.03, n=12), deep, "stone_trim", closed=True)
                    for t in range(4):
                        with q.at(basis=turn((0, 0, 1), 45 + 90 * t)):
                            bar(q, 0.03, r - 0.04, -0.03, 0.03, FLUSH, deep - 0.01, "stone_trim", bevel=0.01, skip="-z")
    around(q, w, d, side)


def oak_post(g, n, p, w, h, arms=()):
    """A post under something, with braces towards arms, given as (x, z) steps."""
    k.two(g, n, p, (w, h, w), draw=lambda q, s: (q.box(s, "timber", 0.95, 0.025, (0, 1, 0), skip="-y+y"), band(q, w, w, 0, 0.22, 0.05, "stone_trim", bevel=0.02, skip="-y")))
    for i, (dx, dz) in enumerate(arms):
        reach = math.hypot(dx, dz)
        ux, uz = dx / reach, dz / reach
        k.beam(g, f"{n}Arm{i}", (p[0] + ux * w * 0.4, p[1] + h - reach * 1.05, p[2] + uz * w * 0.4), (p[0] + dx, p[1] + h - 0.03, p[2] + dz), w * 0.42, w * 0.45)


# --- Furniture ---

def hanging_lantern(q):
    chain(q, (0, -0.35, 0), (0, 0, 0), thick=0.03)
    with q.at(0, -0.33, 0):
        lantern(q)


def chest_row(q, size):
    """Two or three chests of the same height beside each other."""
    w, h, d = size
    n = round(w / 1.0)
    for i in range(n):
        with q.at(-w / 2 + w * (i + 0.5) / n):
            chest(q, (w / n - 0.015, h, d), (1, shade(0.88), shade(0.8)))


def reading_table(q, size):
    """A desk with drawers, open books and a candle."""
    w, h, d = size
    q.box((w - 0.08, h - 0.07, d - 0.08), "planks", 0.8, skip="-y", grain=(0, 1, 0))
    with q.at(0, h - 0.08, 0):
        q.box((w, 0.08, d), "timber", 1.0, 0.02, (1, 0, 0))
    band(q, w - 0.08, d - 0.08, 0, 0.12, 0.035, "timber", bevel=0.01, skip="-y")

    def side(wide, i):
        n = max(2, round(wide / 0.7))
        for j in range(n):
            a, b = -wide / 2 + wide * j / n + 0.05, -wide / 2 + wide * (j + 1) / n - 0.05
            for y0, y1 in ((0.18, 0.62), (0.68, h - 0.13)):
                bar(q, a, b, y0, y1, 0, 0.03, "timber", shade(0.85), 0.012, "-z", (1, 0, 0))
                with q.at((a + b) / 2, (y0 + y1) / 2, 0.035):
                    q.sphere(0.025, "gold", sides=6, rings=4)
    around(q, w - 0.08, d - 0.08, side)
    with q.at(0, h, 0):
        for x, z, ry in ((-0.6, 0.45, 12), (0.55, 0.3, -20), (0.1, -0.55, 170)):
            with q.at(x, 0.003, z, ry=ry):
                bar(q, -0.24, 0.24, 0, 0.015, -0.17, 0.17, "timber", 0.8, skip="-y")
                for s in (-1, 1):
                    q.face([(0, 0.02, 0.155), (s * 0.12, 0.05, 0.155), (s * 0.12, 0.05, -0.155), (0, 0.02, -0.155)], "cloth_cream", flip=s < 0)
                    q.face([(s * 0.12, 0.05, 0.155), (s * 0.225, 0.02, 0.155), (s * 0.225, 0.02, -0.155), (s * 0.12, 0.05, -0.155)], "cloth_cream", 0.95, flip=s < 0)
                    q.face([(0, 0.015, 0.155), (s * 0.225, 0.015, 0.155), (s * 0.12, 0.05, 0.155)], "cloth_cream", 0.8, flip=s < 0)
        with q.at(-0.1, 0, 0.1):
            q.lathe([(0.1, 0), (0.1, 0.012), (0.03, 0.03)], "gold", 1.0, 10)
            with q.at(0, 0.025, 0):
                candle(q, 0.2, 0.028)
        for x, z in ((0.9, -0.6), (-0.95, -0.5)):
            y = 0.0
            for _ in range(4):
                t = shade(0.04, 0.07)
                with q.at(x, y, z, ry=float(R.uniform(-25, 25))):
                    q.box((0.26, t, 0.34), BOOKS[int(R.integers(8))], shade(0.6), 0.006, skip="-y")
                y += t


def bench(q, size):
    """Boards on two solid cheeks, closed in front, so that it is as solid as it looks."""
    w, h, d = size
    q.box((w - 0.1, h - 0.06, d - 0.08), "planks", 0.7, skip="-y")
    with q.at(0, h - 0.07, 0):
        q.box((w, 0.07, d), "timber", 1.0, 0.015, (1, 0, 0))
    for s in (-1, 1):
        with q.at(s * (w / 2 - 0.16), 0, 0):
            q.box((0.1, h - 0.07, d), "timber", 0.9, 0.015, skip="-y+y")


def globe(g, p):
    k.drum(g, "Globe", p, 0.36, 1.2, 8)

    def look(q):
        q.lathe([(0.34, 0), (0.34, 0.06), (0.08, 0.14), (0.06, 0.4), (0.12, 0.46)], "timber", 0.95, 8)
        with q.at(0, 0.84, 0, basis=turn((0, 0, 1), 23)):
            q.sphere(0.32, "copper", 1.0, 14, 9)
            ring = [(math.cos(t) * 0.36, math.sin(t) * 0.36, 0) for t in np.linspace(0, 2 * math.pi, 25)]
            q.tube(ring, 0.014, "gold", sides=5, caps=False)
            ring = [(math.cos(t) * 0.36, 0, math.sin(t) * 0.36) for t in np.linspace(0, 2 * math.pi, 25)]
            q.tube(ring, 0.012, "gold", sides=5, caps=False)
    put(p, 0, look)


def hearth(g, x, y, z):
    """A fireplace on a wall that looks to +X."""
    for s, n in ((-1, "A"), (1, "B")):
        k.span(g, "Hearth" + n, x, x + 0.42, y, y + 1.5, z + s * 1.0 - 0.25, z + s * 1.0 + 0.25)
    k.span(g, "HearthTop", x, x + 0.42, y + 1.5, y + 2.1, z - 1.35, z + 1.35)
    k.hull(g, "HearthHood", [(x, y + 2.1, z - 0.9), (x, y + 2.1, z + 0.9), (x + 0.36, y + 2.1, z - 0.9), (x + 0.36, y + 2.1, z + 0.9), (x, y + 4.0, z - 0.6), (x, y + 4.0, z + 0.6)])

    def look(q):
        for s in (-1, 1):
            bar(q, s - 0.25, s + 0.25, 0, 1.5, 0, 0.42, "stone_trim", shade(0.92), 0.03, "-z-y+y")
            with q.at(s, 0, 0.42):
                blind_arch(q, 0.24, 1.2, "stone_dark", 0.03, 0.05, False)
        bar(q, -1.35, 1.35, 1.5, 2.1, 0, 0.42, "stone_trim", 0.95, 0.03, "-z")
        with q.at(0, 1.8, 0.42):
            emblem(q, 0.24)
        a, b, c, d = (-0.9, 2.1, 0.36), (0.9, 2.1, 0.36), (0.6, 4.0, 0), (-0.6, 4.0, 0)
        q.face([a, b, c, d], "stone")
        q.face([b, (0.9, 2.1, 0), c], "stone", 0.9)
        q.face([(-0.9, 2.1, 0), a, d], "stone", 0.9)
        sheet(q, [(-0.75, 0), (0.75, 0), (0.75, 1.5), (-0.75, 1.5)], "void", z=FLUSH)
        for i, x in enumerate((-0.3, 0.0, 0.28)):
            with q.at(x, 0, 0.16):
                q.tube([(-0.28, 0.06 + 0.08 * (i == 1), -0.05 + 0.05 * i), (0.28, 0.07 + 0.08 * (i == 1), 0.08 - 0.05 * i)], 0.055, "timber", 0.6, 7)
        for x, t in ((-0.32, 0.34), (-0.12, 0.55), (0.1, 0.46), (0.3, 0.3), (0.0, 0.3)):
            with q.at(x, 0.1, 0.16):
                flame(q, t)
        for s in (-1, 1):
            with q.at(s * 1.12, 2.1, 0.24):
                candle(q, 0.24)
    put((x, y, z), 90, look)


def dais(q, size, seed=0):
    """A round of stone to hop on, in a square one."""
    w, h, d = size
    stonebox(q, size, "stone_dark" if seed % 2 else "stone", cap=0.2, plinth=0.12, quoin=False)
    with q.at(0, h + 0.003, 0, basis=turn((1, 0, 0), -90)):
        q.face([(x, y, 0) for x, y in circle(1.45, n=20)], "flagstone", 0.95)
        molding(q, circle(1.3, n=20), circle(1.45, n=20), 0.014, "stone_trim", closed=True)
        q.face([(x, y, 0.003) for x, y in circle(0.75, n=16)], "stone_dark", 0.9)
        with q.at(0, 0, 0.004):
            emblem(q, 0.62, "gold")

    def side(wide, i):
        for x in np.linspace(-wide / 2 + 0.4, wide / 2 - 0.4, 6):
            bar(q, x - 0.17, x + 0.17, 0.14, 0.28, 0, 0.03, "stone_trim", shade(0.85), 0.012, "-z")
    around(q, w, d, side)


def stage(q, size):
    """Boards on a frame, for whoever has to speak loudly."""
    w, h, d = size
    with q.at(0, h, 0):
        boards(q, w, d, along="x")
    q.box((w, h - 0.01, d), "planks", 0.75, skip="+y-y", grain=(0, 1, 0))

    def side(wide, i):
        bar(q, -wide / 2, wide / 2, h - 0.16, h - 0.01, 0, 0.05, "timber", 0.9, 0.012, "-z", (1, 0, 0))
        bar(q, -wide / 2, wide / 2, 0, 0.12, 0, 0.045, "timber", 0.9, 0.012, "-z-y", (1, 0, 0))
        for x in np.linspace(-wide / 2 + 0.06, wide / 2 - 0.06, 5):
            bar(q, x - 0.06, x + 0.06, 0.12, h - 0.16, 0, 0.04, "timber", 0.9, 0.012, "-z", (0, 1, 0))
    around(q, w, d, side)


def well(g, p):
    r, sides = 1.05, 12
    for i in range(sides):  # A ring, so that you can look into it
        a, b = (math.radians(360 * j / sides) for j in (i, i + 1))
        k.hull(g, f"Well{i}", [vec(p[0] + math.sin(t) * q, y, p[2] + math.cos(t) * q) for t in (a, b) for q in (r, r - 0.28) for y in (0, 0.95)])
    k.drum(g, "WellWater", p, r - 0.2, 0.3, sides)
    for s in (-1, 1):
        k.two(g, f"WellPost{s + 1}", (p[0], 0.95, p[2] + s * 0.9), (0.16, 1.55, 0.16), draw=lambda q, size: q.box(size, "timber", 0.95, 0.015, (0, 1, 0), skip="-y+y"))
    k.hull(g, "WellRoof", [(p[0] + x, y, p[2] + z) for z in (-1.35, 1.35) for x, y in ((-1.05, 2.4), (1.05, 2.4), (0, 3.6))])

    def look(q):
        q.lathe([(r + 0.06, 0), (r + 0.06, 0.18), (r, 0.22), (r, 0.8)], "stone", 1.0, sides, False, caps=False)
        q.lathe([(r, 0.78), (r + 0.06, 0.8), (r + 0.06, 0.95), (r - 0.3, 0.95), (r - 0.3, 0.8), (r - 0.28, 0.78), (r - 0.28, 0.3)], "stone_trim", 0.95, sides, False, caps=False)
        with q.at(0, 0.3, 0):
            q.lathe([(r - 0.25, 0), (0, 0.0)], "water", 1.0, sides, False, caps=False)
        q.tube([(0, 2.05, -1.05), (0, 2.05, 1.05)], 0.07, "timber", 0.95, 8)
        with q.at(0, 2.05, 0, basis=turn((1, 0, 0), 90)):
            q.lathe([(0.11, -0.4), (0.12, 0.4)], "cloth_cream", 0.8, 9)
        q.tube([(0, 2.05, 1.05), (0, 1.8, 1.09), (0, 1.8, 1.25)], 0.02, "iron", sides=5)
        q.tube([(0.1, 2.0, 0.1), (0.1, 1.35, 0.1)], 0.014, "cloth_cream", 0.8, 5)
        with q.at(0.1, 1.0, 0.1):
            q.lathe([(0.13, 0), (0.17, 0.3), (0.15, 0.3), (0.12, 0.03), (0, 0.03)], "planks", 0.9, 10, caps=False)
            q.tube([(-0.16, 0.29, 0), (0, 0.42, 0), (0.16, 0.29, 0)], 0.01, "iron", sides=4)
        for s in (-1, 1):
            a, b, c, d = (0, 3.6, s * 1.35), (0, 3.6, -s * 1.35), (s * 1.07, 2.38, -s * 1.35), (s * 1.07, 2.38, s * 1.35)
            tiled(q, a, b, c, d, "shingle", piece=1.4)
            q.face([(-1.05, 2.4, s * 1.33), (1.05, 2.4, s * 1.33), (0, 3.58, s * 1.33)], "planks", 0.85, flip=s < 0, grain=(0, 1, 0))
        q.quad((-1.05, 2.4, 1.33), (-1.05, 2.4, -1.33), (1.05, 2.4, -1.33), (1.05, 2.4, 1.33), "planks", 0.7)
        ridge(q, (0, 3.6, -1.35), (0, 3.6, 1.35), "clay", 0.06)
    put(p, 0, look)


def cart(g, p):
    """A cart with a load of barrels and sacks. Under it is a crate, so that nobody gets stuck."""
    ry = 14
    k.two(g, "Cart", p, (1.7, 1.15, 3.0), ry, draw=cart_look)
    spin = yaw(ry)
    for i, (x, z, r, h) in enumerate(((-0.4, -0.95, 0.38, 0.95), (0.42, -0.9, 0.36, 0.9), (0.0, -0.2, 0.36, 0.9))):
        at = vec(*p) + spin @ vec(x, 1.15, z)
        k.drum(g, f"CartBarrel{i}", at, r * 0.96, h, 12)
        put(tuple(at), 0, lambda q: barrel(q, r, h))


def cart_look(q, size):
    w, h, d = size
    q.box((w - 0.12, h - 0.55, d - 0.2), "planks", 0.6, skip="-y+y")  # The boards between the wheels
    with q.at(0, h - 0.56, 0):
        q.box((w, 0.5, d), "planks", 0.92, 0.02, (0, 0, 1))
        for z in (-d / 2 + 0.12, 0, d / 2 - 0.12):
            for s in (-1, 1):
                bar(q, s * w / 2 - 0.03, s * w / 2 + 0.03, -0.05, 0.56, z - 0.05, z + 0.05, "timber", 0.9, 0.01)
        band(q, w, d, 0.46, 0.1, 0.025, "timber", bevel=0.012)
    for s in (-1, 1):
        with q.at(s * (w / 2 + 0.06), 0.56, 0.55, ry=90):
            wheel(q, 0.55, 0.09)
        with q.at(s * (w / 2 + 0.06), 0.45, -0.95, ry=90):
            wheel(q, 0.44, 0.09)
        q.beam((s * 0.4, 0.5, d / 2), (s * 0.36, 0.06, d / 2 + 1.5), 0.08, 0.08, "timber", 0.95, 0.01)


def floating_light(q, size):
    """A great lantern that hangs in the air by itself. Its lid is flat: you can stand on it."""
    w, h, d = size
    with q.at(0, 0.12, 0):
        q.box((w - 0.09, h - 0.26, d - 0.09), "window_warm", skip="+y-y")
    band(q, w - 0.02, d - 0.02, 0, 0.13, 0.01, "iron", bevel=0.03)
    band(q, w - 0.02, d - 0.02, h - 0.15, 0.15, 0.01, "iron", bevel=0.03)
    with q.at(0, h, 0):
        q.quad((-0.6, 0.004, 0.6), (0.6, 0.004, 0.6), (0.6, 0.004, -0.6), (-0.6, 0.004, -0.6), "planks", 0.9)
    for sx in (-1, 1):
        for sz in (-1, 1):
            with q.at(sx * (w / 2 - 0.05), 0.12, sz * (d / 2 - 0.05)):
                q.box((0.1, h - 0.26, 0.1), "iron", bevel=0.015, skip="-y+y")
            with q.at(sx * (w / 2 - 0.09), h, sz * (d / 2 - 0.09)):
                candle(q, float(R.uniform(0.16, 0.3)), 0.045)

    def side(wide, i):
        with q.at(0, 0, -0.045):
            for x in (-0.36, 0.0, 0.36):
                bar(q, x - 0.02, x + 0.02, 0.12, h - 0.14, 0, 0.04, "iron", skip="-z-y+y")
            bar(q, -wide / 2 + 0.1, wide / 2 - 0.1, h * 0.46, h * 0.46 + 0.04, 0, 0.045, "iron", skip="-z+x-x")
            with q.at(0, h * 0.49, 0.045):
                emblem(q, 0.26)
    around(q, w, d, side)
    q.lathe([(0, -0.62), (0.05, -0.5), (0.1, -0.44), (0.05, -0.36), (0.16, -0.24), (0.42, -0.06), (0.7, 0.0)], "iron", 1.0, 4, False, 45, caps=False)
    with q.at(0, -0.62, 0):
        q.sphere(0.07, "gold", sides=8, rings=5)

