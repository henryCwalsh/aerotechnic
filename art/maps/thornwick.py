"""Thornwick: a castle school with a pitch in its yard. Made for Core Run.

    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" art/maps/thornwick.py

Writes models/maps/thornwick.glb, world/thornwick.tscn and world/thornwick_targets.tscn.
The routes and their measures are those of Skyring (skyring.py), which plays well. Everything
is described for the red end (+Z) and turned by 180 degrees for blue. Behind the walls stands
thornwick_skyline.glb, from a script of its own."""
import map_textures  # Its import tells the kit how big every texture is.
from thornwick_parts import *

X, Z, LOW = 30, 54, 12
HOOP, DECK, EYRIE = (0, 11.6, 37), 3.9, 12.6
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

    def save(self, *args, **more):
        super().save(*args, **more)
        path = os.path.join(ROOT, "world", self.name.lower() + ".tscn")
        text = open(path).read()
        open(path, "w", newline="\n").write(text.replace("\n\n[node", '\n[ext_resource type="Script" path="res://world/hull_block.gd" id="hull"]\n\n[node', 1))


class Sandstone(Model):
    """The kit's stone is grey. Thornwick is built of a warmer one."""

    WARM = {"stone": (1.0, 0.92, 0.80), "stone_trim": (0.94, 0.86, 0.73), "stone_dark": (1.0, 0.93, 0.85), "flagstone": (1.0, 0.92, 0.80), "cobble": (1.0, 0.94, 0.84)}

    def face(self, points, mat, color=1.0, **more):
        warm = self.WARM.get(self.swap.get(mat, mat))
        if warm:
            color = np.multiply(color, warm)
        super().face(points, mat, color, **more)


m = Sandstone((30.0, 27.0))
k = Yard("Thornwick", m, BLUE_SWAP)


def put(p, ry=0.0, draw=None):
    """Draws something without a solid at both ends."""
    k._draw(p, ry, draw)


def on(size, mat="stone", **more):
    return lambda q, s: stonebox(q, s, mat, **more)


# --- The ground ---

def ground(x, z):
    """What lies at this spot of the red half."""
    if abs(x) < 8 and z < 8:
        return None  # The round in the middle
    if x < -14 and 9 < z < 31:
        return "flagstone"  # The library
    if z < 18:
        if abs(x) < 2:
            return "flagstone"
        return "grass" if -10 < x < 14 else "cobble"
    if abs(x) < 12:
        return "flagstone"
    if 40 <= z < 47 and 18 <= abs(x) < 25:
        return "grass"
    return "cobble"


def draw_ground():
    k.add("Shell", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))
    cells = {(x, z): ground(x + 0.5, z + 0.5) for x in range(-X, X) for z in range(Z)}

    def draw(q):
        for z in range(Z):
            x = -X
            while x < X:
                what, end = cells[x, z], x + 1
                while end < X and cells[end, z] == what and end % 6:
                    end += 1
                if what:
                    q.quad((x, 0, z + 1), (end, 0, z + 1), (end, 0, z), (x, 0, z), what, shade(0.93))
                x = end
        for (x, z), what in cells.items():  # Kerbs where two kinds of ground meet
            for dx, dz in ((1, 0), (0, 1)):
                other = cells.get((x + dx, z + dz))
                if what and other and what != other and "grass" in (what, other):
                    if dx:
                        bar(q, x + 0.9, x + 1.1, -0.01, 0.022, z + 0.01, z + 0.99, "stone_trim", shade(0.8), 0.01, "-y")
                    else:
                        bar(q, x + 0.01, x + 0.99, -0.01, 0.022, z + 0.9, z + 1.1, "stone_trim", shade(0.8), 0.01, "-y")
        compass(q)
        lawn = [c for c, what in cells.items() if what == "grass"]
        grass(q, 420, R, lambda r: vec(*lawn[int(r.integers(len(lawn)))]) + r.uniform(0.15, 0.85, 2))
        for x, z in ((3.4, 10.5), (-4.6, 38.2), (4.6, 38.2), (16.5, 37), (-22, 36.5), (22, 6)):  # Drains
            bar(q, x - 0.35, x + 0.35, -0.01, 0.012, z - 0.35, z + 0.35, "iron", 0.8, skip="-y")
            for i in range(5):
                bar(q, x - 0.27, x + 0.27, 0.012, 0.017, z - 0.26 + i * 0.12, z - 0.21 + i * 0.12, "void", skip="-y")
    k.both(draw)


def compass(q):
    """Half of the paved round where the core comes down."""
    n = 32
    at = lambda r, t, y=0.0: vec(math.cos(t) * r, y, math.sin(t) * r)
    ts = [math.pi * i / n for i in range(n + 1)]
    for i, (a, b) in enumerate(zip(ts, ts[1:])):
        for r0, r1, mat, tone in ((0.0, 1.0, "stone_trim", 0.95), (1.0, 4.4, "flagstone", 0.92), (4.4, 4.8, "stone_dark", 0.9), (4.8, 6.0, "stone_trim", 0.86 + 0.1 * (i % 2)), (6.0, 6.45, "stone_dark", 0.85 + 0.12 * (i % 2))):
            q.face([at(r1, b), at(r1, a), at(r0, a), at(r0, b)] if r0 else [at(r1, b), at(r1, a), vec(0, 0, 0)], mat, tone)
        edge = lambda t: vec(math.cos(t), 0, math.sin(t)) * 8 / max(abs(math.cos(t)), abs(math.sin(t)))
        q.face([edge(b), edge(a), at(6.45, a), at(6.45, b)], "cobble", 0.95)
        for r0, r1 in ((6.02, 6.10), (6.35, 6.43), (4.42, 4.48)):  # Raised rings
            q.face([at(r1, b, 0.025), at(r1, a, 0.025), at(r0, a, 0.025), at(r0, b, 0.025)], "gold", 0.9)
            q.face([at(r1, b, 0), at(r1, a, 0), at(r1, a, 0.025), at(r1, b, 0.025)], "gold", 0.7)
            q.face([at(r0, a, 0), at(r0, b, 0), at(r0, b, 0.025), at(r0, a, 0.025)], "gold", 0.7)
    for level, (long, wide, off, y) in enumerate(((3.1, 0.55, math.pi / 4, 0.003), (4.2, 0.75, 0.0, 0.006))):
        for i in range(4):  # The star
            t = off + i * math.pi / 2
            if level == 0 and i > 1 or level == 1 and i > 2:
                continue
            tip, c = at(long, t, y), vec(0, y, 0)
            for s, mat in ((-1, "stone_dark"), (1, "cloth_red" if level else "stone_trim")):
                side = at(wide * 1.3, t + s * math.pi / 4, y)
                if (tip[2] + side[2]) / 2 < -1e-6:
                    continue
                q.face([c, tip, side] if s < 0 else [c, side, tip], mat, 0.9)
    for i in range(12):
        t = math.pi * (i + 0.5) / 12
        with q.at(*at(5.4, t, 0.003), basis=turn((1, 0, 0), -90) @ turn((0, 0, 1), 90 - math.degrees(t))):
            molding(q, circle(0.2, n=10), circle(0.27, n=10), 0.012, "stone_dark", closed=True)


# --- The walls of the yard ---

def draw_walls():
    g = "Shell"
    k.span(g, "WallSide", X, X + DEEP, 0, LOW, -Z, Z)
    k.hull(g, "WallRoof", [(x, y, z) for z in (-Z, Z) for x, y in ((X, LOW), (X + 1.2, LOW + 2.1), (X + DEEP, LOW))])
    for s, side in ((-1, "West"), (1, "East")):
        end_wall(g, s, side)
    k.span(g, "WallEnd", -17.5, 17.5, 0, LOW, Z, Z + DEEP)
    k.hull(g, "WallEndRoof", [(x, y, z) for x in (-X, X) for z, y in ((Z, LOW), (Z + 1.2, LOW + 2.1), (Z + DEEP, LOW))])

    def look(q):
        for s in (-1, 1):
            for i in range(9):
                z = 3 + 6 * i
                with q.at(s * X, 0, z, ry=-90 * s):
                    bay(q, i, s)
        with q.at(0, 0, Z, ry=180):
            hall_front(q)
    k.both(look)
    for s, n in ((-1, "West"), (1, "East")):
        corner_tower(g, n, s)


def bay(q, i, s):
    """Six metres of the long walls. s is -1 for the wall with the rampart."""
    z0, w = 6 * i, 6.0
    stairs = s < 0 and 6 <= z0 < 36  # The rampart stands in front of this
    low = EYRIE * (36 - z0) / 30 if stairs else 0.0
    q.quad((-3, 0, 0), (3, 0, 0), (3, LOW, 0), (-3, LOW, 0), "stone", shade(0.95))
    bar(q, -3, 3, 0, 0.42, 0, 0.09, "stone_dark", shade(0.9), 0.03, "-z-y") if not stairs else None
    if low < 4.6 and not stairs:
        bar(q, -3, 3, 5.3, 5.52, 0, 0.11, "stone_trim", shade(0.92), 0.03, "-z")
    for y in (10.95,):
        bar(q, -3, 3, y + 0.35, y + 0.62, 0, 0.12, "stone_trim", shade(0.92), 0.03, "-z")
        for x in np.arange(-2.7, 3, 0.6):
            bar(q, x - 0.13, x + 0.13, y, y + 0.36, 0, 0.10, "stone_trim", shade(0.85), 0, "-z+y")
    bar(q, -3, 3, LOW - 0.14, LOW, 0, 0.12, "timber", 0.9, 0.02, "-z")
    q.face([(-3, LOW, 0.12), (3, LOW, 0.12), (3, LOW, 0), (-3, LOW, 0)], "timber")
    # A pier between two bays
    with q.at(-3 if s > 0 else 3, 0, 0):
        y0 = max(0.42, low + 0.0)
        bar(q, -0.42, 0.42, y0, 5.3, 0, 0.115, "stone_trim", shade(0.88), 0.03, "-z") if y0 < 4.9 else None
        bar(q, -0.34, 0.34, max(5.52, y0), 10.95, 0, 0.105, "stone_trim", shade(0.88), 0.03, "-z") if y0 < 10.5 else None
        if 10.6 - low > 5 and i % 2 == 0 and i:
            with q.at(0, 10.5, 0.105):
                banner(q, 1.05, 4.3, RED if i > 2 else "cloth_cream", out=0.015)
    launch_here = s > 0 and 18 <= z0 < 30
    if not stairs and not launch_here and i:
        for x in (-1.32, 1.32):
            with q.at(x, 0.42, 0):
                kind = (i * 2 + (x > 0) + (s > 0)) % 5
                if kind == 0:
                    window(q, 1.75, 4.0, "window_dark")
                elif kind == 3:
                    window(q, 1.75, 4.0, "window_warm")
                elif kind == 2 and x > 0:
                    with q.at(0, -0.42, 0):
                        door(q, 1.75, 3.6)
                    with q.at(0, 4.2, 0):
                        wall_lantern(q)
                else:
                    blind_arch(q, 1.75, 4.0)
        with q.at(0, 3.2, 0):
            wall_lantern(q)
    if low < 5.4 or not stairs:
        for x in (-1.25, 1.25):
            with q.at(x, 6.15, 0):
                window(q, 1.5, 4.3, "window_warm" if (i + (x > 0)) % 3 == 0 else "window_dark")
    elif low < 9.5:
        for x in (-1.25, 1.25):
            with q.at(x, 8.6 if low > 6.5 else 7.6, 0):
                rose(q, 0.62, "window_warm", petals=6, depth=0.08)
    if not stairs and (i * 3 + (s > 0)) % 4 == 1:
        with q.at(1.6, 0, 0):
            ivy(q, 2.6, 8.5, 420, seed=i * 7 + s)
    # The tiled top of the wall, and what stands on it
    tiled(q, (-3, LOW + 2.1, -1.2), (3, LOW + 2.1, -1.2), (3, LOW, 0.12), (-3, LOW, 0.12), "slate")
    tiled(q, (3, LOW + 2.1, -1.2), (-3, LOW + 2.1, -1.2), (-3, LOW, -DEEP), (3, LOW, -DEEP), "slate")
    q.quad((3, 4, -DEEP), (-3, 4, -DEEP), (-3, LOW, -DEEP), (3, LOW, -DEEP), "stone", 0.9)
    ridge(q, (-3, LOW + 2.1, -1.2), (3, LOW + 2.1, -1.2))


def hall_front(q):
    """The wall behind the hoop: a great window over the deck. X runs to the west here."""
    q.quad((-17.5, 0, 0), (17.5, 0, 0), (17.5, LOW, 0), (-17.5, LOW, 0), "stone", 0.97)
    with q.at(0, DECK + 0.8, 0):
        window(q, 4.6, 6.4, "window_warm", 3, 0.11, border=0.3)
    for s in (-1, 1):
        with q.at(s * 4.6, DECK + 1.1, 0):
            window(q, 1.7, 5.2, "window_warm", 2)
        with q.at(s * 6.4, DECK + 3.1, 0):
            wall_lantern(q)
        with q.at(s * 7.7, DECK + 7.3, 0):
            banner(q, 1.6, 5.6, RED)
        for x, glass in ((10.6, "window_dark"), (13.4, "window_warm"), (16.0, "window_dark")):
            with q.at(s * x, 5.9, 0):
                window(q, 1.6, 4.6, glass)
        for x in (9.1, 12.0, 14.75, 17.35):
            bar(q, s * x - 0.24, s * x + 0.24, 0, 10.95, 0, 0.11, "stone_trim", shade(0.88), 0.03, "-z-y")
        bar(q, min(s * 9.1, s * 17.5), max(s * 9.1, s * 17.5), 5.25, 5.47, 0, 0.12, "stone_trim", 0.93, 0.03, "-z")
    top_course(q, 35)
    wall_top(q, 35)


def top_course(q, w):
    """The row of corbels and the eaves of the yard walls."""
    bar(q, -w / 2, w / 2, 11.3, 11.57, 0, 0.12, "stone_trim", 0.92, 0.03, "-z")
    for i in range(round(w / 0.6)):
        x = -w / 2 + 0.3 + i * w / round(w / 0.6)
        bar(q, x - 0.13, x + 0.13, 10.95, 11.31, 0, 0.10, "stone_trim", shade(0.85), 0, "-z+y")
    bar(q, -w / 2, w / 2, LOW - 0.14, LOW, 0, 0.12, "timber", 0.9, 0.02, "-z")


def wall_top(q, w):
    tiled(q, (-w / 2, LOW + 2.1, -1.2), (w / 2, LOW + 2.1, -1.2), (w / 2, LOW, 0.12), (-w / 2, LOW, 0.12))
    tiled(q, (w / 2, LOW + 2.1, -1.2), (-w / 2, LOW + 2.1, -1.2), (-w / 2, LOW, -DEEP), (w / 2, LOW, -DEEP))
    q.quad((w / 2, 4, -DEEP), (-w / 2, 4, -DEEP), (-w / 2, LOW, -DEEP), (w / 2, LOW, -DEEP), "stone", 0.9)
    ridge(q, (-w / 2, LOW + 2.1, -1.2), (w / 2, LOW + 2.1, -1.2))


# No deeper than a player is wide, so that nobody gets behind the line of the wall.
NICHES, NICHE_W, NICHE_H, NICHE_D = (19.6, 23.4, 27.2), 1.7, 3.5, 0.4


def end_wall(g, s, side):
    """The end wall beside the hall: suits of armour in niches. The solid is cut out as well,
    up to the arch."""
    edges = [17.5]
    for x in NICHES:
        edges += [x - NICHE_W / 2, x + NICHE_W / 2]
    edges.append(X)
    low, high = lambda a, b: min(s * a, s * b), lambda a, b: max(s * a, s * b)
    for i in range(0, len(edges), 2):
        k.span(g, f"End{side}Pier{i}", low(edges[i], edges[i + 1]), high(edges[i], edges[i + 1]), 0, NICHE_H, Z, Z + DEEP)
    k.span(g, f"End{side}Top", low(17.5, X), high(17.5, X), NICHE_H, LOW, Z, Z + DEEP)
    spring = NICHE_H - 0.866 * NICHE_W
    curve = arch(NICHE_W, spring, 1.0, 5)
    for n, x in enumerate(NICHES):
        k.span(g, f"End{side}Niche{n}", s * x - NICHE_W / 2, s * x + NICHE_W / 2, 0, NICHE_H, Z + NICHE_D, Z + DEEP)
        for i, (a, b) in enumerate(zip(curve, curve[1:])):
            k.hull(g, f"End{side}Arch{n}{i}", [(s * x + px, y, z) for px, y in (a, b, (b[0], NICHE_H + 0.02), (a[0], NICHE_H + 0.02)) for z in (Z, Z + NICHE_D)])
        k.span(g, f"End{side}Plinth{n}", s * x - 0.39, s * x + 0.39, 0, 0.2, Z - 0.22, Z + 0.38)
        k.hull(g, f"End{side}Armour{n}", [(s * x + a, y, Z + 0.08 + b) for y, wide, deep in ((0.2, 0.2, 0.12), (1.3, 0.36, 0.16), (1.55, 0.33, 0.12), (1.92, 0.1, 0.1)) for a in (-wide, wide) for b in (-deep * 1.5, deep)])

    def look(q):
        with q.at(s * (17.5 + X) / 2, 0, Z, ry=180):
            w = X - 17.5
            here = lambda x: -(s * x - s * (17.5 + X) / 2)
            q.quad((-w / 2, NICHE_H, 0), (w / 2, NICHE_H, 0), (w / 2, LOW, 0), (-w / 2, LOW, 0), "stone", 0.97)
            for i in range(0, len(edges), 2):
                a, b = sorted((here(edges[i]), here(edges[i + 1])))
                q.quad((a, 0, 0), (b, 0, 0), (b, NICHE_H, 0), (a, NICHE_H, 0), "stone", 0.97)
                bar(q, a, b, 0, 0.42, 0, 0.09, "stone_dark", 0.9, 0.03, "-z-y")
            for n, x in enumerate(NICHES):
                with q.at(here(x), 0, 0):
                    niche(q, spring, curve)
                    with q.at(0, 0, -0.08, swap={} if n == 1 else {"steel": "stone_trim"}):
                        armour(q)
                with q.at(here(x), 6.0, 0):
                    window(q, 1.7, 4.5, "window_warm" if n != 1 else "window_dark")
            for x in (21.5, 25.3, 29.1):
                bar(q, here(x) - 0.3, here(x) + 0.3, 0.42, 10.95, 0, 0.11, "stone_trim", shade(0.88), 0.03, "-z")
                with q.at(here(x), 3.7, 0.11):
                    wall_lantern(q)
            bar(q, -w / 2, w / 2, 5.1, 5.32, 0, 0.12, "stone_trim", 0.93, 0.03, "-z")
            top_course(q, w)
            wall_top(q, w)
            with q.at(here(25.3), 0, 0.10):
                ivy(q, 0.5, 5.0, 170, seed=9 + s, spread=-0.24)
    k.both(look)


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


def corner_tower(g, n, s):
    """A round stair tower in each corner of the yard."""
    c = (s * (X + 0.7), 0, Z + 0.7)
    r, h, sides = 2.3, 18.5, 12
    k.drum(g, f"Tower{n}", c, r, h, sides)
    k.drum(g, f"TowerTop{n}", (c[0], h, c[2]), r + 0.25, 1.1, sides)
    k.drum(g, f"TowerRoof{n}", (c[0], h + 1.1, c[2]), r * 1.12, 8.5, sides, 0)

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


# --- The goal: a court around the hoop, between the towers of the gate ---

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


def draw_goal():
    g, zh = "Goal", HOOP[2]
    front, back = zh - 4.2, zh + 4.2
    k.span(g, "FrontDeck", -11, 11, DECK - 0.4, DECK, 20, front, draw=lambda q, s: deck(q, s, "z"))
    ramp(g, "WayUp", (0, 0, 15.3), (8, DECK, 9.4), 180, runner=(RED, 2.6))
    ramp(g, "WayUpEast", (15.5, 0, 25), (5, DECK, 9), 90)
    for i, (x, z) in enumerate(((-10, 21.2), (10, 21.2), (-10, front - 1), (10, front - 1), (-5.2, 25.5), (5.2, 25.5))):
        leg(g, f"Leg{i}", x, z)
    k.span(g, "RailWest", -11, -10.6, DECK, DECK + 1, 27, front, draw=lambda q, s: parapet(q, s))
    k.span(g, "RailEast", 10.6, 11, DECK, DECK + 1, 28.4, front, draw=lambda q, s: parapet(q, s))
    k.span(g, "CoverWest", -10.4, -8.4, DECK, DECK + 1.1, 24.6, 25.2, draw=lambda q, s: chest_row(q, s))
    k.span(g, "CoverEast", 5.2, 8.2, DECK, DECK + 1.1, 20.2, 20.8, draw=lambda q, s: chest_row(q, s))
    launch("Front", (0, DECK, front), 180, 6, 3, cloth=RED)
    k.span(g, "BackDeck", -7, 7, DECK - 0.4, DECK, back, Z, draw=lambda q, s: deck(q, s, "x"))
    for i, x in enumerate((-5.6, 0, 5.6)):
        leg(g, f"BackLeg{i}", x, 48.5)
    ramp(g, "BackWayEast", (12, 0, 51), (5.6, DECK, 10), 90)
    ramp(g, "BackWayWest", (-12, 0, 51), (5.6, DECK, 10), -90)
    launch("Back", (0, DECK, back), 0, 6, 3, cloth=RED)
    for s, n in ((-1, "West"), (1, "East")):
        k.two(g, "Bastion" + n, (s * 9, 0, zh), (4, 5.2, 4), draw=bastion)
        launch("Bastion" + n, (s * 11, 0, zh), 90 * s, 4, 3.4, 0.05)
        gate_tower(g, n, s)
    crown(g)
    gallery(g)

    def chains(q):  # They hold the hoop
        for s in (-1, 1):
            c = math.sqrt(0.5) * 3.2
            chain(q, (s * 5.5, 17.5, 43.0), (s * c, HOOP[1] + c, zh), 0.25, 0.09)
            chain(q, (s * 7.3, 5.3, zh), (s * c, HOOP[1] - c, zh), 0.15, 0.09)
            with q.at(s * 7.3, 5.2, zh):
                ring_bolt(q)
            with q.at(s * 5.5, 17.5, 43.0, ry=-90 * s):
                bar(q, -0.14, 0.14, -0.14, 0.14, 0, 0.05, "iron", bevel=0.015, skip="-z")
    k.both(chains)
    for i, x in enumerate((-2.6, -1.7, 1.75, 2.65)):  # The cellar under the court
        r, h = 0.41 - 0.02 * (i % 2), 1.05 - 0.08 * (i % 2)
        k.drum(g, f"Cask{i}", (x, 0, 20.5), r * 0.96, h, 12)
        put((x, 0, 20.5), 0, lambda q: barrel(q, r, h))
    put((0, 0, 20), 0, lambda q: door(q, 1.5, 2.8))
    for x, z in ((-7.6, 23.4), (7.6, 23.4), (0, 24.5), (0, 29.5), (-7.6, 29.5), (7.6, 29.5), (0, 45.6), (-3, 51), (3, 51)):
        put((x, DECK - 0.4, z), 0, hanging_lantern)
    put((0, DECK, 24.6), 0, lambda q: rug(q, 6.4, 4.4))
    put((0, DECK, 50.4), 0, lambda q: rug(q, 4.6, 3.4))


def hanging_lantern(q):
    chain(q, (0, -0.35, 0), (0, 0, 0), thick=0.03)
    with q.at(0, -0.33, 0):
        lantern(q)


def ring_bolt(q):
    q.lathe([(0.16, 0), (0.14, 0.04), (0.05, 0.06), (0.04, 0.1)], "iron", 1.0, 8)


def chest_row(q, size):
    """Two or three chests of the same height beside each other."""
    w, h, d = size
    n = round(w / 1.0)
    for i in range(n):
        with q.at(-w / 2 + w * (i + 0.5) / n):
            chest(q, (w / n - 0.015, h, d), (1, shade(0.88), shade(0.8)))


def bastion(q, size):
    w, h, d = size
    stonebox(q, size, cap=0.3, plinth=0.45)
    band(q, w, d, 2.3, 0.18, 0.05)
    with q.at(0, h, 0):  # The top is a floor of flags
        q.quad((-w / 2, 0.003, d / 2), (w / 2, 0.003, d / 2), (w / 2, 0.003, -d / 2), (-w / 2, 0.003, -d / 2), "flagstone", 0.95)

    def side(wide, i):
        if i in (0, 2):
            for x in (-0.95, 0.95):
                with q.at(x, 2.75, 0):
                    window(q, 0.6, 1.7, "window_warm" if x > 0 else "window_dark", 1, 0.08, border=0.14)
            with q.at(0, 4.6, 0):
                banner(q, 0.85, 2.0, RED)
            with q.at(0, 0.45, 0):
                blind_arch(q, 1.1, 1.7, border=0.13)
        else:
            with q.at(0, 4.7, 0):
                banner(q, 1.3, 1.25, RED)
    around(q, w, d, side)


TOWER_X, TOWER_Z, TOWER_W, TOWER_H = 7.0, 43.8, 3.0, 21.0


def gate_tower(g, n, s):
    """One of the two towers of the gate: 36 m to its tip."""
    p = (s * TOWER_X, 0, TOWER_Z)
    k.two(g, "Gate" + n, p, (TOWER_W, TOWER_H, TOWER_W), draw=lambda q, size: tower_body(q, size))
    k.two(g, "GateTop" + n, (p[0], TOWER_H, p[2]), (TOWER_W + 0.5, 1.0, TOWER_W + 0.5))
    k.drum(g, "GateSpire" + n, (p[0], TOWER_H + 1, p[2]), TOWER_W * 0.5 * 1.16 * 1.05, 13, 8, 0, 22.5)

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


def tower_body(q, size):
    w, h, d = size
    q.box((w, h, d), "stone", 1.0, skip="+y-y")
    band(q, w, d, 0, 0.6, 0.1, "stone_dark", 0.95, 0.05, "-y")
    for y in (5.2, 10.2, 14.4, 19.6):
        band(q, w, d, y, 0.24, 0.1)
    quoins(q, w, d, 0.6, h, out=0.06)

    def side(wide, i):
        with q.at(0, 0.6, 0):
            blind_arch(q, 1.3, 3.9)
        for y, tall, glass in ((5.9, 3.7, "window_warm" if i % 2 else "window_dark"), (10.9, 3.1, "window_dark" if i % 2 else "window_warm"), (15.2, 3.9, "window_dark")):
            with q.at(0, y, 0):
                window(q, 1.25, tall, glass)
    around(q, w, d, side)


def crown(g):
    """The wall between the towers with its round window, over an open arch."""
    x1, y0, y1, half = TOWER_X - TOWER_W / 2, 13.0, 19.4, 0.5
    z0, z1 = TOWER_Z - half, TOWER_Z + half
    k.span(g, "Crown", -x1, x1, y0, y1, z0, z1)
    tip = 26.4
    k.hull(g, "CrownGable", [(x, y, z) for z in (z0, z1) for x, y in ((-x1, y1), (x1, y1), (0, tip))])
    curve = arch(2 * x1, 9.2, 0.0, 10)  # A flat arch: nobody shall hit his head behind the hoop
    curve = [(x, 9.2 + (y - 9.2) * (y0 - 9.2) / x1) for x, y in curve]
    for i, (a, b) in enumerate(zip(curve, curve[1:])):
        if (a[0] + b[0]) / 2 > 0.8 or (a[0] + b[0]) / 2 < -0.8:
            k.hull(g, f"CrownArch{i}", [(x, y, z) for x, y in (a, b, (b[0], y0 + 0.02), (a[0], y0 + 0.02)) for z in (z0, z1)])

    def look(q):
        for a, b in zip(curve, curve[1:]):
            q.quad((*a, z1), (*b, z1), (*b, z0), (*a, z0), "stone_trim", shade(0.84))
        for ry in (0, 180):
            with q.at(0, 0, TOWER_Z, ry=ry):
                with q.at(0, 0, half):
                    for a, b in zip(curve, curve[1:]):
                        q.quad((*b, 0), (*a, 0), (a[0], y0 + 0.5, 0), (b[0], y0 + 0.5, 0), "stone")
                    q.quad((-x1, y0 + 0.5, 0), (x1, y0 + 0.5, 0), (x1, y1, 0), (-x1, y1, 0), "stone")
                    q.face([(-x1, y1, 0), (x1, y1, 0), (0, tip, 0)], "stone")
                    out = [(x * 1.0, y + 0.42) for x, y in curve]
                    molding(q, curve, out, 0.11, "stone_trim", vary=0.14)
                    with q.at(0, 16.75, 0):
                        rose(q, 2.1)
                    for s in (-1, 1):
                        with q.at(s * 3.9, 14.3, 0):
                            window(q, 1.15, 3.9, "window_warm")
                        q.beam((s * x1, y1 + 0.02, 0.04), (0, tip, 0.04), 0.16, 0.34, "stone_trim", 0.93, 0.03, up=(s, 0, 0))
                    bar(q, -x1, x1, y1 - 0.15, y1 + 0.1, 0, 0.1, "stone_trim", 0.93, 0.03, "-z")
                    with q.at(0, 20.1, 0):
                        window(q, 1.9, 3.7, "window_warm")
                    for s in (-1, 1):
                        with q.at(s * 2.2, 19.9, 0):
                            window(q, 0.8, 1.9, "window_dark", 1, 0.08)
        for s in (-1, 1):  # The slopes of the gable with leaves of stone
            q.quad((s * x1, y1, z1), (s * x1, y1, z0), (0, tip, z0), (0, tip, z1), "stone_trim", 0.95, flip=s < 0)
            for i in range(1, 9):
                t = i / 9
                x, y = s * x1 * (1 - t), y1 + (tip - y1) * t
                with q.at(x, y, TOWER_Z, basis=turn((0, 0, 1), -s * 52)):
                    q.lathe([(0.09, 0), (0.07, 0.16), (0.17, 0.26), (0.12, 0.36), (0, 0.42)], "stone_trim", 0.9, 6, caps=False)
        with q.at(0, tip - 0.1, TOWER_Z):
            finial(q, 0.2)
    k.both(look)


def gallery(g):
    """A covered timber gallery on chains from the towers, over the way to the hoop."""
    k.two(g, "Eave", (0, 14.6, 30), (7, 2, 2), draw=hanging_gallery)
    k.hull(g, "EaveRoof", [(x, y, z) for x in (-3.75, 3.75) for y, z in ((16.6, 28.75), (16.6, 31.25), (19.0, 30))])

    def chains(q):
        for s in (-1, 1):
            chain(q, (s * 5.6, 20.6, 42.3), (s * 3.3, 18.2, 30.4), 0.5, 0.13)
            chain(q, (s * 6.6, 20.6, 42.3), (s * 3.5, 14.9, 31.05), 0.4, 0.10)
    k.both(chains)


def hanging_gallery(q, size):
    w, h, d = size
    around(q, w, d, lambda wide, i: fachwerk(q, wide, h, None, 5 if i % 2 == 0 else 2, 1.0, beam=0.14))
    q.box((w, 0.05, d), "planks", 0.8, skip="+y+x-x+z-z")
    for x in np.linspace(-w / 2 + 0.3, w / 2 - 0.3, 6):
        q.beam((x, -0.05, -d / 2), (x, -0.05, d / 2), 0.16, 0.1, "timber")
    for ry in (0, 180):
        with q.at(ry=ry):
            with q.at(0, 0.02, d / 2 + 0.05):
                drape(q, w, 0.75, RED, 5)
            tiled(q, (-3.75, h + 2.4, 0), (3.75, h + 2.4, 0), (3.75, h, 1.27), (-3.75, h, 1.27), "shingle")
            with q.at(w / 2 + 0.2, h, 0, ry=90):
                q.face([(-1.2, 0, 0), (1.2, 0, 0), (0, 2.3, 0)], "plaster", 0.95)
                for s in (-1, 1):
                    q.beam((s * 1.2, 0, 0.03), (0, 2.32, 0.03), 0.08, 0.16, "timber", up=(s, 0, 0))
                bar(q, -1.1, 1.1, 0, 0.14, 0, 0.05, "timber", skip="-z")
                bar(q, -0.07, 0.07, 0.1, 2.1, 0, 0.05, "timber", skip="-z")
        q.quad((-3.75, h, 1.25), (3.75, h, 1.25), (3.75, h, 0), (-3.75, h, 0), "timber", 0.7, flip=True) if ry == 0 else q.quad((-3.75, h, 0), (3.75, h, 0), (3.75, h, -1.25), (-3.75, h, -1.25), "timber", 0.7, flip=True)
    ridge(q, (-3.75, h + 2.4, 0), (3.75, h + 2.4, 0), "copper", 0.08)
    for s in (-1, 1):
        with q.at(s * 3.7, h + 2.35, 0):
            finial(q, 0.12)


# --- The works: a library below, a hall without a roof above it ---

def draw_works():
    g = "Works"
    k.span(g, "Floor", -26, -14, DECK - 0.4, DECK, 9, 31, draw=lambda q, s: deck(q, s, "z"))
    k.span(g, "Bridge", -14, -11, DECK - 0.4, DECK, 22, 26, draw=lambda q, s: deck(q, s, "x"))
    ramp(g, "StairsUp", (-23, 0, 5), (6, DECK, 8), 180)
    ramp(g, "StairsBack", (-17, 0, 35), (4, DECK, 8), 0)
    wall = lambda q, s: library_wall(q, s)
    k.span(g, "InnerLow", -14.4, -14, 0, DECK - 0.4, 9, 15, draw=wall)
    k.span(g, "InnerFar", -14.4, -14, 0, DECK - 0.4, 19, 24, draw=wall)
    k.span(g, "WindowLow", -14.4, -14, DECK, DECK + 1, 15.2, 18.6, draw=parapet)
    k.span(g, "WindowLowB", -14.4, -14, DECK, DECK + 1, 20.6, 21, draw=parapet)
    k.span(g, "WindowPostB", -14.4, -14, DECK, DECK + 3, 18.6, 20.6, draw=window_wall)
    k.span(g, "Divider", -21, -18.4, 0, DECK - 0.4, 14.6, 15, draw=lambda q, s: bookcase(q, *s, sides=(1, -1)))
    k.span(g, "DividerB", -26, -22.8, 0, DECK - 0.4, 22, 22.4, draw=lambda q, s: bookcase(q, *s, sides=(1, -1)))
    k.span(g, "ShelfLow", -26, -25.65, 0, DECK - 0.4, 9.6, 14.4)
    k.span(g, "ShelfFar", -26, -25.65, 0, DECK - 0.4, 15.6, 21.4)
    for z, w in ((12.0, 4.8), (18.5, 5.8)):
        put((-25.825, 0, z), 90, lambda q: bookcase(q, w, DECK - 0.4, 0.35))
    for i, z in enumerate((11.0, 17.0, 20.0, 25.0, 28.4)):
        k.span(g, f"Beam{i}", -26, -14, DECK - 0.68, DECK - 0.4, z - 0.15, z + 0.15, draw=lambda q, s: q.box(s, "timber", 0.95, 0.03, (1, 0, 0), skip="+y"))
    k.two(g, "CrateA", (-17, 0, 20.5), (2.4, 1.3, 2), draw=lambda q, s: reading_table(q, s))
    k.two(g, "CrateB", (-23.5, 0, 26.5), (2, 2, 2), draw=lambda q, s: cargo(q, s, 4))
    k.two(g, "CrateC", (-18.5, DECK, 14), (2.4, 1.3, 2.4), draw=lambda q, s: cargo(q, s, 8))
    k.two(g, "CrateD", (-22, DECK, 22.5), (3, 2.2, 1.2), draw=lambda q, s: bookcase(q, *s, sides=(1, -1)))
    k.two(g, "CrateE", (-16.5, DECK, 29), (1.4, 1.2, 2.6), draw=lambda q, s: feast(q, s, RED))
    for i, (x, z) in enumerate(((-25.3, 30.4), (-14.6, 30.4), (-20, 30.4))):
        h = DECK - 0.4
        k.two(g, f"PostFoot{i}", (x, 0, z), (0.8, 0.35, 0.8), draw=lambda q, s: q.box(s, "stone_trim", 0.93, 0.04, skip="-y"))
        k.two(g, f"PostHead{i}", (x, h - 0.3, z), (0.8, 0.3, 0.8), draw=lambda q, s: q.box(s, "stone_trim", 0.93, 0.05, skip="+y"))
        k.drum(g, f"Post{i}", (x, 0.35, z), 0.32, h - 0.65, 10)
        put((x, 0.35, z), 0, lambda q: q.lathe([(0.38, 0), (0.38, 0.08), (0.32, 0.16), (0.32, h - 1.0), (0.36, h - 0.94), (0.33, h - 0.88), (0.38, h - 0.65)], "stone_trim", 0.9, 10, caps=False))

    def lights(q):
        for x, z in ((-20, 12.6), (-20.5, 18.5), (-19.8, 26.6)):
            with q.at(x, DECK - 0.4, z):
                chandelier(q, 0.6, 0.85)
        r = np.random.default_rng(3)
        for i in range(16):  # Candles that float over the hall
            with q.at(float(r.uniform(-25, -15)), float(r.uniform(8.2, 10.8)), float(r.uniform(13, 29))):
                candle(q, float(r.uniform(0.22, 0.4)), 0.035)
    k.both(lights)
    put((-19.5, DECK, 18), 0, lambda q: rug(q, 3.4, 5.0))
    put((-21.4, 0, 18.5), 0, lambda q: rug(q, 2.6, 4.2, "cloth_blue"))
    # Things to read by, and to sit on
    k.two(g, "BenchA", (-17, 0, 18.75), (2.0, 0.45, 0.45), draw=bench)
    k.two(g, "BenchB", (-21.6, 0, 11.6), (2.4, 0.45, 0.45), draw=bench)
    globe(g)
    hearth(g)


def library_wall(q, size):
    """Stone with windows. It is drawn on both sides."""
    w, h, d = size
    q.box((w, h, d), "stone", 1.0, skip="+y-y")
    band(q, w, d, 0, 0.3, 0.05, "stone_dark", 0.95, skip="-y")
    band(q, w, d, h - 0.25, 0.22, 0.05)

    def side(wide, i):
        if wide < 1:
            return
        n = round(wide / 1.7)
        for j in range(n):
            with q.at(-wide / 2 + wide * (j + 0.5) / n, 0.85, 0):
                window(q, 0.95, 2.05, "window_warm", 2, border=0.13)
    around(q, w, d, side)


def window_wall(q, size):
    """A free piece of wall with one big window, a rest of the old hall."""
    w, h, d = size
    stonebox(q, size, cap=0.2, plinth=0.25)

    def side(wide, i):
        if wide > 1:
            with q.at(0, 0.55, 0):
                window(q, 1.15, 2.1, "window_warm", 2, border=0.13)
    around(q, w, d, side)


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


def globe(g):
    p = (-24.6, 0, 29.3)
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


def hearth(g):
    """A fireplace on the wall of the rampart, in the hall upstairs."""
    z, x = 12.4, -26.0
    for s, n in ((-1, "A"), (1, "B")):
        k.span(g, "Hearth" + n, x, x + 0.42, DECK, DECK + 1.5, z + s * 1.0 - 0.25, z + s * 1.0 + 0.25)
    k.span(g, "HearthTop", x, x + 0.42, DECK + 1.5, DECK + 2.1, z - 1.35, z + 1.35)
    k.hull(g, "HearthHood", [(x, DECK + 2.1, z - 0.9), (x, DECK + 2.1, z + 0.9), (x + 0.36, DECK + 2.1, z - 0.9), (x + 0.36, DECK + 2.1, z + 0.9), (x, DECK + 4.0, z - 0.6), (x, DECK + 4.0, z + 0.6)])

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
    put((x, DECK, z), 90, look)


# --- The way along the wall up to the belfry ---

def draw_rampart():
    g = "Works"
    k.two(g, "Rampart", (-28, 0, 21), (4, EYRIE, 30), 0, True, draw=lambda q, s: steps(q, s, rise=0.128, arches=False))
    # Its long side, over the library and seen from the hall
    high = lambda z: EYRIE * (36 - z) / 30

    def look(q):
        with q.at(-26, 0, 0, ry=90):  # Here X runs to -Z
            for i, z in enumerate((7.6, 16.0, 18.9)):
                room = high(z + 0.8) - DECK - 1.0
                if room > 1.4:
                    with q.at(-z, DECK + 0.55, 0):
                        window(q, 1.2, min(3.6, room), "window_warm" if i != 1 else "window_dark")
            for z in (10.2, 14.6):
                with q.at(-z, high(z) - 0.75, 0):
                    banner(q, 1.1, 3.4, RED)
            for z in (17.4, 21.2):
                with q.at(-z, DECK + 1.45, 0):
                    wall_lantern(q, 0.36)
            for z in (24.2, 27.0, 29.6):
                with q.at(-z, 0.3, 0):
                    blind_arch(q, 1.3, min(2.7, high(z + 0.8) - 1.0))
            with q.at(-33.0, 0, 0):
                ivy(q, 3.0, 1.0, 120, seed=5)
        with q.at(-28, 0, 6, ry=180):  # The end that looks over the stairs
            band_y = (4.2, 8.4)
            for y in band_y:
                bar(q, -2, 2, y, y + 0.22, 0, 0.1, "stone_trim", 0.93, 0.03, "-z")
            for y, tall in ((4.9, 2.9), (9.1, 2.5)):
                with q.at(0, y, 0):
                    window(q, 1.4, tall, "window_warm")
            with q.at(0, 0, 0):
                door(q, 1.7, 3.3)
            with q.at(1.35, 3.0, 0):
                wall_lantern(q, 0.34)
            ivy(q, 3.6, 7, 260, seed=77)
    k.both(look)


def draw_belfry():
    g = "Works"
    k.span(g, "Eyrie", -30, -22, EYRIE - 0.6, EYRIE, -4, 6, draw=lambda q, s: deck(q, s, "x"))
    for n, x in (("A", -22.7), ("B", -29.4)):
        k.two(g, "EyrieLeg" + n, (x, 0, -3.3), (1, EYRIE - 0.6, 1), draw=tall_leg)
    for i, (a, b) in enumerate((((-23.2, 10.3, -3.3), (-24.9, 11.95, -3.3)), ((-28.9, 10.3, -3.3), (-27.2, 11.95, -3.3)), ((-22.7, 10.3, -2.8), (-22.7, 11.95, -1.1)),
                                ((-29.4, 10.3, -2.8), (-29.4, 11.95, -1.1)), ((-26.0, 9.2, 5.6), (-23.2, 11.95, 5.6)))):
        k.beam(g, f"EyrieArm{i}", a, b, 0.28, 0.3)
    top, eaves = EYRIE + 4.6, 0.45
    posts = ((-22.35, -3.65), (-29.65, -3.65), (-22.35, 5.65), (-29.65, 5.65))
    for i, (x, z) in enumerate(posts):
        k.two(g, f"BellPost{i}", (x, EYRIE, z), (0.42, 4.6, 0.42), draw=lambda q, s: bell_post(q, s))
    for i, (a, b) in enumerate((((-22.35, -3.65), (-29.65, -3.65)), ((-22.35, 5.65), (-29.65, 5.65)), ((-22.35, -3.65), (-22.35, 5.65)), ((-29.65, -3.65), (-29.65, 5.65)))):
        k.beam(g, f"BellBeam{i}", (a[0], top - 0.2, a[1]), (b[0], top - 0.2, b[1]), 0.36, 0.4)
        way = unit(vec(b[0] - a[0], 0, b[1] - a[1]))
        for j, (p, s) in enumerate(((a, 1), (b, -1))):
            k.beam(g, f"BellArm{i}{j}", vec(p[0], top - 1.7, p[1]) + way * s * 0.2, vec(p[0], top - 0.4, p[1]) + way * s * 1.5, 0.2, 0.2)
    k.beam(g, "BellYoke", (-22.35, top - 0.22, 1), (-29.65, top - 0.22, 1), 0.4, 0.42)
    x0, x1, z0, z1 = -30, -22 + eaves, -4 - eaves, 6 + eaves
    c = (-26, 1)
    low = [(x0, top, z0), (x1, top, z0), (x1, top, z1), (x0, top, z1)]
    k.hull(g, "BellRoof", low + [(c[0] - 0.7, top + 6.2, c[1] - 1.3), (c[0] + 0.7, top + 6.2, c[1] - 1.3), (c[0] + 0.7, top + 6.2, c[1] + 1.3), (c[0] - 0.7, top + 6.2, c[1] + 1.3)])
    k.two(g, "BellCap", (c[0], top + 6.2, c[1]), (1.4, 1.5, 2.6))
    k.hull(g, "BellCapRoof", [(c[0] + x, top + 7.7, c[1] + z) for x in (-0.85, 0.85) for z in (-1.45, 1.45)] + [(c[0], top + 11.4, c[1])])

    def look(q):
        up = [(c[0] - 0.7, top + 6.2, c[1] - 1.3), (c[0] + 0.7, top + 6.2, c[1] - 1.3), (c[0] + 0.7, top + 6.2, c[1] + 1.3), (c[0] - 0.7, top + 6.2, c[1] + 1.3)]
        for i in range(4):
            j = (i + 1) % 4
            tiled(q, up[j], up[i], low[i], low[j], "slate")
            q.tube([low[i], up[i]], 0.07, "copper", 0.9, 5)
        q.face([low[0], low[1], low[2], low[3]], "planks", 0.75)
        with q.at(c[0], top + 6.2, c[1]):
            q.box((1.4, 1.5, 2.6), "plaster", 0.95, skip="-y+y")
            around(q, 1.4, 2.6, lambda w, i: fachwerk(q, w, 1.5, None, 2 if w < 2 else 3, 1.0, beam=0.12))
            with q.at(0, 1.5, 0):
                p = [(-0.85, 0, -1.45), (0.85, 0, -1.45), (0.85, 0, 1.45), (-0.85, 0, 1.45)]
                for i in range(4):
                    a, b = p[(i + 1) % 4], p[i]
                    tiled(q, (0, 3.7, 0), (0, 3.7, 0), b, a, "slate", piece=9)
                    q.tube([b, (0, 3.7, 0)], 0.045, "copper", 0.9, 4)
                q.face(p, "timber", 0.7)
                with q.at(0, 3.55, 0):
                    finial(q, 0.17, True)
        with q.at(c[0], top - 0.42, c[1]):  # Out of reach of heads
            bar(q, -0.7, 0.7, -0.12, 0.02, -0.12, 0.12, "iron", bevel=0.02)
            with q.at(0, -0.1, 0):
                bell(q, 0.62, 1.05)
        for x in (-28.2, -23.8):
            with q.at(x, top - 0.42, 1):
                bar(q, -0.4, 0.4, -0.08, 0.02, -0.08, 0.08, "iron", bevel=0.02)
                with q.at(0, -0.06, 0):
                    bell(q, 0.34, 0.6)
        with q.at(-22, EYRIE - 0.65, 1, ry=90):
            drape(q, 8.6, 0.8, RED, 5)
    k.both(look)


def tall_leg(q, size):
    w, h, d = size
    stonebox(q, size, cap=0.25, plinth=0.5)
    for y in (3.4, 6.8):
        band(q, w, d, y, 0.18, 0.06)
    around(q, w, d, lambda wide, i: [blind_at(q, y) for y in (0.8, 3.9, 7.3)])


def blind_at(q, y):
    with q.at(0, y, 0):
        blind_arch(q, 0.36, 2.2, "stone_dark", 0.05, 0.08, False)


def bell_post(q, size):
    w, h, d = size
    q.box(size, "timber", 0.95, 0.03, (0, 1, 0), skip="-y+y")
    band(q, w, d, 0, 0.3, 0.06, "stone_trim", skip="-y")
    band(q, w, d, h * 0.58, 0.08, 0.02, "iron", bevel=0.01)


# --- The runs through the air ---

def slab(n, a, b, y, h):
    """A long timber-framed wall to run along, from a to b seen from above."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    long, ry = math.hypot(dx, dz), math.degrees(math.atan2(dx, dz))
    x, z = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    k.two("HighRun", n, (x, y, z), (0.5, h, long), ry, draw=run_wall)
    spin = yaw(ry)
    c = vec(x, y + h, z)
    k.hull("HighRun", n + "Roof", [c + spin @ vec(sx * 0.32 * (yy < 0.1), yy, sz * (long / 2 + 0.1)) for sz in (-1, 1) for sx, yy in ((-1, 0), (1, 0), (0, 0.55))])


def run_wall(q, size):
    w, h, d = size
    around(q, w, d, lambda wide, i: fachwerk(q, wide, h, None, 8 if wide > 1 else 1, 0.75))
    q.box((w, 0.02, d), "timber", 0.8, skip="+y+x-x+z-z")
    with q.at(0, h, 0):
        for s in (-1, 1):
            a, b, c, e = (0, 0.55, s * (d / 2 + 0.1)), (0, 0.55, -s * (d / 2 + 0.1)), (s * 0.33, 0, -s * (d / 2 + 0.1)), (s * 0.33, 0, s * (d / 2 + 0.1))
            tiled(q, a, b, c, e, "clay", row=0.2)
            q.face([(-0.32, 0, s * (d / 2 + 0.1)), (0.32, 0, s * (d / 2 + 0.1)), (0, 0.55, s * (d / 2 + 0.1))], "timber", 0.9, flip=s < 0)
        q.quad((-0.32, 0, d / 2 + 0.1), (-0.32, 0, -d / 2 - 0.1), (0.32, 0, -d / 2 - 0.1), (0.32, 0, d / 2 + 0.1), "timber", 0.8)
        ridge(q, (0, 0.55, -d / 2 - 0.1), (0, 0.55, d / 2 + 0.1), "clay", 0.06)
    for ry in (90, -90):
        with q.at(ry=ry):
            for x in (-6.8, 0.0, 6.8):
                with q.at(x, h * 0.56, w / 2 + 0.05):
                    banner(q, 1.0, 2.6, RED, out=0.012)


def oak_post(g, n, p, w, h, arms=()):
    """A post under something, with braces towards arms, given as (x, z) steps."""
    k.two(g, n, p, (w, h, w), draw=lambda q, s: (q.box(s, "timber", 0.95, 0.025, (0, 1, 0), skip="-y+y"), band(q, w, w, 0, 0.22, 0.05, "stone_trim", bevel=0.02, skip="-y")))
    for i, (dx, dz) in enumerate(arms):
        reach = math.hypot(dx, dz)
        ux, uz = dx / reach, dz / reach
        k.beam(g, f"{n}Arm{i}", (p[0] + ux * w * 0.4, p[1] + h - reach * 1.05, p[2] + uz * w * 0.4), (p[0] + dx, p[1] + h - 0.03, p[2] + dz), w * 0.42, w * 0.45)


def draw_high_run():
    g = "HighRun"
    a, b = (-13.9, 16.8), (-5.9, 33)
    slab("Wall", a, b, 6.8, 5.8)
    way = unit(vec(b[0] - a[0], 0, b[1] - a[1]))
    along = (way[0], way[2])
    arm = lambda s: (along[0] * s, along[1] * s)
    oak_post(g, "WallLegA", (-13.6, DECK, 17.4), 0.5, 2.9, (arm(1.3),))
    oak_post(g, "WallLegB", (-6.4, DECK, 32), 0.5, 2.9, (arm(-1.3),))
    oak_post(g, "WallLegC", (-9.9, DECK + 1.1, 24.9), 0.44, 1.8, (arm(1.0), arm(-1.0)))
    P = -12.4
    k.two(g, "Perch", (P, 0, 0), (4, DECK, 4), draw=perch)
    ramp(g, "PerchUp", (P, 0, -6), (4, DECK, 8), 180)
    k.span(g, "Road", P - 2, P + 2, DECK - 0.4, DECK, 2, 9, draw=lambda q, s: deck(q, s, "x"))
    k.span(g, "RoadEnd", -14, P + 2, DECK - 0.4, DECK, 9, 15, draw=lambda q, s: deck(q, s, "x"))
    k.span(g, "RoadBend", P + 2, -6, DECK - 0.4, DECK, 9, 20, draw=lambda q, s: deck(q, s, "z"))
    leg(g, "RoadBendLeg", -6.7, 9.7, 0.8)
    leg(g, "RoadBendLegB", -6.7, 17.6, 0.8)
    k.two(g, "RoadRail", (P + 1.8, DECK, 3), (0.4, 1, 6), draw=parapet)
    leg(g, "RoadLeg", P - 0.6, 14.4, 0.8)
    leg(g, "RoadLegB", P - 1.0, 6.6, 0.8)
    launch("Run", (P, DECK, 14.8), 180, 3.6, 2.4)


def perch(q, size):
    """A squat gatehouse at the foot of the road."""
    w, h, d = size
    stonebox(q, size, cap=0.25, plinth=0.4)
    with q.at(0, h, 0):
        q.quad((-w / 2, 0.003, d / 2), (w / 2, 0.003, d / 2), (w / 2, 0.003, -d / 2), (-w / 2, 0.003, -d / 2), "flagstone")

    def side(wide, i):
        if i == 1 or i == 3:
            with q.at(0, 0, 0):
                door(q, 1.4, 2.7)
            for x in (-1.25, 1.25):
                with q.at(x, 1.0, 0):
                    window(q, 0.55, 1.8, "window_warm", 1, 0.08, border=0.12)
            with q.at(1.0 if i == 1 else -1.0, 3.35, 0):
                wall_lantern(q)
    around(q, w, d, side)


RIDGE = [(25, 13.8, 4.2), (24.4, 12.2, 9), (21.8, 9.8, 15), (16.8, 9, 20.5), (11.2, 10.2, 25.8), (7, 12.6, 31.6)]
RIDGE_W, RIDGE_H = 3.2, 4.6


def soffit(x, z):
    """How high the underside of the ridge is over this spot."""
    line = smooth(RIDGE, 5)
    best = None
    for (ax, ay, az), (bx, by, bz) in zip(line, line[1:]):
        dx, dz = bx - ax, bz - az
        t = min(1.0, max(0.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
        far = math.hypot(ax + dx * t - x, az + dz * t - z)
        if best is None or far < best[0]:
            best = far, ay + (by - ay) * t - RIDGE_H
    return best[1]


def ridge_look(q, cuts):
    """The long slate roof. Its slates lie on the very faces that you surf on."""
    run, size, row = 0.0, TILE["slate"], 0.24
    slope = math.hypot(RIDGE_W, RIDGE_H)
    rows = round(slope / row)
    for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
        far = run + float(np.linalg.norm(b[0] - a[0]))
        for s in (1, 2):
            foot = (b[s] - a[s])
            n = unit(np.cross(b[0] - a[0], a[s] - a[0])) * (1 if s == 1 else -1)
            n = -n if n[1] < 0 else n
            at = lambda end, t: end[0] + (end[s] - end[0]) * t
            for r in range(rows):
                t0, t1 = r / rows, (r + 1) / rows
                v0, v1 = r * row / size, (r + 0.995) * row / size
                up = n * 0.016
                pts = [at(a, t1) + up, at(b, t1) + up, at(b, t0), at(a, t0)]
                uv = [(run / size, v1), (far / size, v1), (far / size, v0), (run / size, v0)]
                tone = shade(0.84)
                turned = np.cross(pts[1] - pts[0], pts[2] - pts[0]) @ n < 0
                q.face(pts, "slate", tone, uvs=uv, flip=turned)
                q.face([at(a, t1), at(b, t1), at(b, t1) + up, at(a, t1) + up], "slate", tone * 0.6, uvs=[(run / size, v1), (far / size, v1), (far / size, v1 - 0.01), (run / size, v1 - 0.01)], flip=turned)
            q.beam(a[s] + vec(0, -0.07, 0), b[s] + vec(0, -0.07, 0), 0.1, 0.16, "timber", shade(0.9))  # Gutter board
        q.quad(a[1], a[2], b[2], b[1], "planks", 0.75, grain=b[0] - a[0], flip=np.cross(a[2] - a[1], b[2] - a[1])[1] > 0)
        q.beam((a[1] * 0.97 + a[2] * 0.03) - UP * 0.05, (a[2] * 0.97 + a[1] * 0.03) - UP * 0.05, 0.16, 0.1, "timber", shade(0.85))
        run = far
    for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
        ridge(q, a[0] + UP * 0.01, b[0] + UP * 0.01, "clay", 0.075, 0.45)
    for end, inner in ((cuts[0], cuts[1]), (cuts[-1], cuts[-2])):  # The gables
        out = unit(end[0] - inner[0]) * vec(1, 0, 1)
        out = unit(out)
        wide = float(np.linalg.norm(end[1] - end[2]))
        ry = math.degrees(math.atan2(out[0], out[2]))
        with q.at(end[0][0], end[0][1] - RIDGE_H, end[0][2], ry=ry):
            sheet(q, [(-wide / 2, 0), (wide / 2, 0), (0, RIDGE_H)], "plaster", 0.95)
            for s in (-1, 1):
                q.beam((s * wide / 2, 0.02, 0.03), (0, RIDGE_H - 0.03, 0.03), 0.09, 0.24, "timber", 0.95, 0.02, up=(s, 0, 0))
                q.beam((s * 0.2, 0.2, 0.025), (s * 1.35, 1.75, 0.025), 0.05, 0.15, "timber", 0.85)
            bar(q, -wide / 2, wide / 2, 0, 0.2, 0, 0.06, "timber", 0.9, 0.015, "-z")
            bar(q, -1.75, 1.75, 1.75, 1.93, 0, 0.055, "timber", 0.9, 0.015, "-z")
            bar(q, -0.09, 0.09, 0.2, RIDGE_H - 0.4, 0, 0.05, "timber", 0.9, 0.015, "-z")
            for s in (-1, 1):
                with q.at(s * 0.62, 2.0, 0):
                    casement(q, 0.5, 0.8, "window_warm")


def draw_ridge():
    k.surf("Surf", "Ridge", smooth(RIDGE, 5), RIDGE_W, RIDGE_H, draw=ridge_look)
    house("Surf")
    x, z = 16.4, 20.9
    top = soffit(x, z)
    k.two("Surf", "RidgePier", (x, 0, z), (1, 2.6, 1), draw=lambda q, s: stonebox(q, s, cap=0.22, plinth=0.35))
    k.two("Surf", "RidgePost", (x, 2.6, z), (0.6, top - 2.55, 0.6), draw=lambda q, s: q.box(s, "timber", 0.95, 0.03, (0, 1, 0), skip="-y+y"))
    way = unit(vec(5.6, 0, -5.3))
    for i, d in enumerate((way * 1.5, -way * 1.5, np.cross(way, UP) * 1.3, -np.cross(way, UP) * 1.3)):
        end = vec(x, 0, z) + d
        k.beam("Surf", f"RidgeArm{i}", vec(x, 2.9, z) + unit(d) * 0.25, vec(end[0], soffit(end[0], end[2]) - 0.04, end[2]), 0.22, 0.24)
    for i, z in enumerate((28.65, 30.7)):
        top = soffit(10.8, z)
        k.two("Surf", f"RailPost{i}", (10.8, DECK + 1, z), (0.34, top - DECK - 0.97, 0.34), draw=lambda q, s: (q.box(s, "timber", 0.95, 0.025, (0, 1, 0), skip="-y+y"), band(q, 0.34, 0.34, 0, 0.16, 0.05, "stone_trim", bevel=0.02, skip="-y")))
        end = vec(9.3, 0, z + 0.3)
        k.beam("Surf", f"RailArm{i}", (10.7, top - 1.5, z), (end[0], soffit(end[0], end[2]) - 0.04, end[2]), 0.17, 0.18)


HOUSE, HOUSE_RY = (24.3, 9.4), 16.0


def house(g):
    """A crooked timber house that has the big roof for a hat."""
    w, d, low = 3.3, 4.2, 3.0
    spin = yaw(-HOUSE_RY)
    c = vec(HOUSE[0], 0, HOUSE[1])
    at = lambda x, y, z: c + spin @ vec(x, y, z)
    k.two(g, "House", tuple(c), (w, low, d), -HOUSE_RY, draw=house_stone)
    W, D = w + 0.5, d + 0.5
    tops = {(sx, sz): soffit(*(at(sx * W / 2, 0, sz * D / 2)[[0, 2]])) for sx in (-1, 1) for sz in (-1, 1)}
    k.hull(g, "HouseUp", [at(sx * W / 2, low, sz * D / 2) for sx, sz in tops] + [at(sx * W / 2, h, sz * D / 2) for (sx, sz), h in tops.items()])

    def look(q):
        with q.at(0, low, 0):
            q.box((W, 0.02, D), "planks", 0.7, skip="+y+x-x+z-z")
            for ry, wide, deep, left, right in ((0, W, D, (-1, 1), (1, 1)), (90, D, W, (1, 1), (1, -1)), (180, W, D, (1, -1), (-1, -1)), (270, D, W, (-1, -1), (-1, 1))):
                with q.at(ry=ry):
                    with q.at(0, 0, deep / 2):
                        fachwerk(q, wide, tops[left] - low - 0.02, tops[right] - low - 0.02, 3, 0.9)
                        for i in range(7):  # The ends of the floor beams
                            x = -wide / 2 + 0.2 + (wide - 0.4) * i / 6
                            bar(q, x - 0.08, x + 0.08, -0.16, 0, -0.25, 0.05, "timber", shade(0.85), 0.015, "-z")
            for sx in (-1, 1):
                for sz in (-1, 1):
                    bar(q, *sorted((sx * (W / 2 - 0.12), sx * (W / 2 + 0.057))), 0, tops[sx, sz] - low, *sorted((sz * (D / 2 - 0.12), sz * (D / 2 + 0.057))), "timber", 0.95, 0.015, "-y+y", (0, 1, 0))
        with q.at(-w / 2 - 0.25, low + 0.3, 1.2, ry=-90):  # The sign of the inn
            q.tube([(0, 0, 0), (0, 0, 1.0)], 0.022, "iron", sides=6)
            q.tube(smooth([(0, -0.5, 0), (0, -0.35, 0.4), (0, 0, 0.75)], 3), 0.014, "iron", sides=5)
            for z in (0.35, 0.85):
                chain(q, (0, 0, z), (0, -0.2, z), thick=0.025)
            with q.at(0, -0.62, 0.6, ry=90):
                bar(q, -0.34, 0.34, -0.12, 0.42, -0.025, 0.025, "timber", 1.0, 0.012)
                for ry in (0, 180):
                    with q.at(0, 0.18, 0, ry=ry):
                        with q.at(0, 0, 0.026):
                            emblem(q, 0.2)
    put(tuple(c), -HOUSE_RY, look)


def house_stone(q, size):
    w, h, d = size
    q.box((w, h, d), "stone", 1.0, skip="+y-y")
    band(q, w, d, 0, 0.35, 0.07, "stone_dark", 0.95, 0.04, "-y")
    quoins(q, w, d, 0.35, h - 0.2)

    def side(wide, i):
        if i in (1, 3):
            with q.at(-0.7, 0, 0):
                door(q, 1.1, 2.3)
            with q.at(0.95, 1.0, 0):
                window(q, 0.9, 1.5, "window_warm", 2, 0.08, border=0.13)
            with q.at(0.18, 2.35, 0):
                wall_lantern(q, 0.34)
        else:
            for x in (-0.75, 0.75):
                with q.at(x, 0.95, 0):
                    window(q, 0.85, 1.6, "window_warm" if x < 0 else "window_dark", 2, 0.08, border=0.13)
    around(q, w, d, side)


# --- The fast lane, the corners and the middle ---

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


def draw_lane():
    g = "FastLane"
    for i, (x, z) in enumerate(((17, 8), (21, 13.5), (26.2, 17.6), (23, 26), (27.4, 32))):
        k.two(g, f"Hop{i}", (x, 0, z), (3.4, 0.5, 3.4), draw=(lambda q, s, n=i: stage(q, s) if n % 2 else dais(q, s, n)))
    launch("Lane", (X, 0, 25), -90, 8, 4, 0.05)
    k.two(g, "CrateA", (18, 0, 31.5), (3, 1.4, 1.4), draw=lambda q, s: cargo(q, s, 12))
    for s, n in ((-1, "West"), (1, "East")):
        k.two(g, "CornerWall" + n, (s * 21, 0, 43), (5, 2.6, 0.6), draw=lambda q, s_, seed=s: hedge(q, s_, 5 + seed))
        k.two(g, "CornerCrate" + n, (s * 26, 0, 48), (2.4, 1.4, 2.4), draw=lambda q, s_, seed=s: cargo(q, s_, 20 + seed))
    well(g, (27.9, 0, 40.8))
    cart(g, (-27.4, 0, 43.0))
    for i, (x, z, r, h) in enumerate(((13.2, 32.6, 0.42, 1.05), (12.4, 33.4, 0.38, 0.95), (-29.2, 38.4, 0.42, 1.05), (-13.3, 27.6, 0.4, 1.0), (28.9, 13.2, 0.42, 1.05), (29.1, 12.2, 0.36, 0.9), (27.3, 46.4, 0.4, 1.0), (-14.8, 8.3, 0.42, 1.05), (22.0, 10.9, 0.36, 0.9))):
        k.drum(g, f"Barrel{i}", (x, 0, z), r * 0.96, h, 12)
        put((x, 0, z), 0, lambda q: barrel(q, r, h))
    for i, (x, z, r) in enumerate(((14.0, 33.3, 0.36), (-28.6, 39.1, 0.4), (-27.9, 38.5, 0.33), (-25.6, 45.6, 0.38), (-26.3, 45.9, 0.34), (29.2, 14.2, 0.38), (18.9, 29.9, 0.4), (-22.0, 28.9, 0.38), (-21.3, 28.4, 0.33), (22.6, 47.9, 0.36))):
        k.hull(g, f"Sack{i}", [(x + math.sin(t) * r * wide, y * r * 2.3, z + math.cos(t) * r * wide) for t in np.arange(8) * math.pi / 4 for y, wide in ((0, 0.8), (0.16, 1), (0.42, 0.97), (0.8, 0.3), (0.98, 0.3))])
        put((x, 0, z), float(i * 40), lambda q: sack(q, r, r * 2.3))
    for i, (x, z, ry) in enumerate(((13.0, 47.0, 0), (-13.0, 47.0, 0), (-28.9, 47.5, 90))):
        k.two(g, f"Bench{i}", (x, 0, z), (1.9, 0.45, 0.45), ry, draw=bench)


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


def draw_middle():
    g = "Middle"
    k.two(g, "LowA", (5.5, 0, 6.6), (3, 1.1, 0.6), draw=parapet)
    k.two(g, "LowB", (-8.6, 0, 3.8), (0.6, 1.1, 3), draw=parapet)
    k.two(g, "Pillar", (9.2, 0, 4.4), (1.4, 3.4, 1.4), draw=pillar)
    for n, p in (("Mid", (11, 16, 0)), ("Way", (3, 16, 14)), ("Works", (-19, 13, 16)), ("Lane", (20, 13, 32)), ("CornerW", (-17, 13, 46)), ("CornerE", (17, 13, 46))):
        k.two("Grapple", "Float" + n, p, (1.5, 1, 1.5), draw=floating_light)


def pillar(q, size):
    w, h, d = size
    stonebox(q, size, "stone_trim", cap=0.3, plinth=0.5, out=0.07, quoin=False)

    def side(wide, i):
        with q.at(0, 0.62, 0):
            blind_arch(q, 0.7, 2.2, "stone_dark", 0.07, 0.11)
            with q.at(0, 1.05, FLUSH):
                emblem(q, 0.28)
    around(q, w, d, side)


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


def places():
    """Where players start, and what the modes need. The same as on Skyring."""
    home = [(-8.4, DECK, 32), (8.4, DECK, 32), (8.2, 0, 33.8), (-12.6, 0, 31), (-17.5, 0, 27.5), (20, 0, 25.6)]
    spawns = [(-8.4, DECK, 31), (0, DECK, 50), (23, 0, 46), (-23, 0, 46), (-19, 0, 18), (-19.6, DECK, 27), (24, 0, 29.5), (20, 0, 4)]
    hills = [(0, 0, 0), (0, DECK, 24), (0, DECK, -24), (-19.5, DECK, 18), (19.5, DECK, -18)]
    return {"start": (0, DECK, 24), "spawns": spawns, "home": home, "hills": hills, "flag": (0, 0, HOOP[2])}


def main():
    draw_ground()
    draw_walls()
    for n, wall, at in (("SideLane", "East", 25), ("SideWorks", "West", 25), ("SideBell", "West", 1)):
        stand("Shell", n, wall, at, 11 if n == "SideBell" else 10)
    stand("Shell", "Hall", "End", 0, 17, 6.0, 7.5)
    draw_goal()
    draw_works()
    draw_rampart()
    draw_belfry()
    draw_high_run()
    draw_ridge()
    draw_lane()
    draw_middle()
    m.save("thornwick")
    k.save(["thornwick", "thornwick_skyline"], hoop=HOOP, half_size=(X + 1, Z + 1), targets=(("Stationary", (-4, 0.01, 8), 1, ""), ("Strafing", (20, 0.01, 4.5), 1, "strafes = true\n"),
                                                                       ("Shooting", (0, DECK + 0.01, -24), 2, "rotation_degrees = Vector3(0, 180, 0)\n")), **places())


if __name__ == "__main__":
    main()
