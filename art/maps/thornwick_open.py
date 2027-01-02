"""Thornwick Open: the castle school around one wide yard, for every mode without hoops or a bomb.

    python3 art/maps/thornwick_open.py

Writes models/maps/thornwick_open.glb, world/thornwick_open.tscn and world/thornwick_open_targets.tscn.
Walls, windows and furniture come from the kit of Thornwick, and so does the land behind them
(thornwick_skyline.glb). Everything is described for the red end (+Z) and turned by 180 degrees for
blue. The red half from above, 48 m wide and 36 m deep:

    x -24     -15        -5    0    5         16        24
      |blue's | .        (clock cross)     .  |  lane   |  z  0
      |stair  | hedge    \\jump         hedge |  |stair |  z  4
      | well  #                              |::terrace|  z 10
      | and   #        ( fountain )    jump> |::over   |  z 17
      | garden# cart                  crates |::a      |  z 21
      |       .                               ::cloister  z 24
      |       [stair][=== walk on arches ====]::       |  z 27
      | tent        crates       [home stair >]::      |  z 30
      |__________________[ gatehouse ]_________________|  z 36

The middle is a lawn of 31 by 50 m. In its centre stands the clock cross: eight open arches that
carry a deck, a clock on all four sides and a spire. You run through it, and a jump on each side
throws you up to the deck. The terrace is as high as the walk over the arches, and both are one
way: up from the lane or from home, along, and down again into the garden. Nothing ends blind."""
import thornwick as T
import thornwick_build as B
from thornwick_build import *
from versions import opposite, write_scene

X, Z = 24, 36
DEPTH = 9.3  # From the face of the walls to where the land of the skyline begins at the sides
CROSS, CROSS_DECK, STAGE = 4.25, 4.6, 3.4


class Stones(Sandstone):
    """Also draws what stands once, in the middle of the map, and leaves out what nobody can see
    from inside the walls."""
    whole = False
    EYES = np.array([(x, y, z) for x in (-X, X) for y in (0, 45) for z in (-Z, Z)], float)
    thinned = np.random.default_rng(4)

    def box(self, size, mat, color=1.0, bevel=0.0, *more, **named):
        """Narrow bevels, and those high up, cost more than they show."""
        super().box(size, mat, color, 0.0 if bevel <= 0.02 or self.origin[1] > 5 else bevel, *more, **named)

    def face(self, points, mat, color=1.0, **more):
        if self.tier == "Clutter" and mat in ("leaves", "grass") and self.thinned.random() < 0.6:
            return  # The kit grows its leaves for far fewer hedges and walls than there are here
        p = np.array([tuple(q) for q in points], float) @ self.matrix.T + self.origin
        n = np.cross(p[1:-1] - p[0], p[2:] - p[0]).sum(0) * (-1 if more.get("flip") else 1)
        if ((self.EYES - p[0]) @ n).max() <= 0:
            return
        if mat not in ("iron", "gold", "cloth_cream") and not self.tier:  # Slivers that are thinner than a pixel from where you stand
            high = p[:, 1].mean()
            least = 0.06 if high > 11 else 0.04 if high > 6 else 0.011
            if np.linalg.norm(n) / 2 < least * np.linalg.norm(np.roll(p, -1, 0) - p, axis=1).max():
                return
        if self.whole and not self.tier:
            mat = self.swap.get(mat, mat)
            Model.face(self, points, mat, np.multiply(color, self.WARM.get(mat, 1.0)), **more)
        else:
            super().face(points, mat, color, **more)


class Court(Yard):
    once = False

    @contextmanager
    def single(self):
        """Solids and drawings in here are not repeated for blue. What is drawn has to look the
        same from both ends, because small detail still goes to both."""
        self.once = self.model.whole = True
        try:
            yield
        finally:
            self.once = self.model.whole = False

    def _pair(self, group, name, p, ry, script, props):
        if self.once:
            self._node(group, name, p, ry, script, props)
        else:
            super()._pair(group, name, p, ry, script, props)

    def both(self, draw):
        if self.once:
            draw(self.model)
        else:
            super().both(draw)

    def _draw(self, p, ry, draw):
        if self.once:
            with self.model.at(*p, ry=ry):
                draw(self.model)
        else:
            super()._draw(p, ry, draw)


m = Stones((24.0, 18.0))
k = Court("thornwick_open", m, BLUE_SWAP)
for kit in (B, T):  # Their pieces build into this map, and know its size
    kit.m, kit.k, kit.X, kit.Z, kit.TOWER_Z = m, k, X, Z, Z - 1


def larger(q, by, draw):
    """Coarser leaves: the same size from fewer of them."""
    with q.at(scale=by):
        draw()


# --- The ground ---

TX, T0, T1 = 16.5, 3.0, 32.0  # The terrace: its edge on the yard, and its ends
W0, W1, WEST = 25.5, 28.5, -10.0  # The walk over the arches, from WEST to the terrace
LAWN = 15
# Later ones lie over earlier ones: x0, x1, z0, z1.
GROUND = [("cobble", -X, X, 0, Z), ("grass", -LAWN, LAWN, 2, 24.5), ("flagstone", -2, 2, 8, 24.5), ("flagstone", -4.5, 4.5, 12.5, 21.5), ("flagstone", TX, X, T0, T1),
          ("flagstone", WEST, TX, W0, W1), ("grass", -23.5, -16.5, 6.5, 24.5), ("flagstone", -21, -19, 6.5, 24.5), ("flagstone", -22, -18, 9, 13), ("flagstone", -8, 8, 0, 8), ("flagstone", -4, 4, W1, Z)]


def ground_at(x, z):
    return [mat for mat, x0, x1, z0, z1 in GROUND if x0 < x < x1 and z0 < z < z1][-1]


def draw_ground():
    k.add("Shell", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))
    xs = sorted({float(v) for _, x0, x1, _, _ in GROUND for v in (x0, x1)} | {float(v) for v in range(-X, X + 1, 3)})
    zs = sorted({float(v) for _, _, _, z0, z1 in GROUND for v in (z0, z1)} | {float(v) for v in range(0, Z + 1, 2)})
    middles = lambda cuts: [(a + b) / 2 for a, b in zip(cuts, cuts[1:])]

    def draw(q):
        what = [[ground_at(x, z) for x in middles(xs)] for z in middles(zs)]
        for z0, z1, row in zip(zs, zs[1:], what):
            tone = 0.98 if int(z0) // 4 % 2 else 0.82
            for x0, x1, mat in zip(xs, xs[1:], row):
                if not (z1 <= 8 and abs(x0 + x1) < 16):  # The round of the compass lies there
                    q.quad((x0, 0, z1), (x1, 0, z1), (x1, 0, z0), (x0, 0, z0), mat, (tone if mat == "grass" else 1.0) * shade(0.94))
        for j, row in enumerate(what):  # Kerbs, wherever grass meets stone
            for i, (one, two) in enumerate(zip(row, row[1:])):
                if (one == "grass") != (two == "grass"):
                    q.beam((xs[i + 1], 0, zs[j]), (xs[i + 1], 0, zs[j + 1]), 0.24, 0.044, "stone_trim", shade(0.85), 0.008)
        for j, (one, two) in enumerate(zip(what, what[1:])):
            for i, (a, b) in enumerate(zip(one, two)):
                if (a == "grass") != (b == "grass"):
                    q.beam((xs[i], 0, zs[j + 1]), (xs[i + 1], 0, zs[j + 1]), 0.24, 0.044, "stone_trim", shade(0.85), 0.008)
        T.compass(q)
        r = np.random.default_rng(31)

        def clump(r):
            while True:
                x, z = float(r.uniform(-X, LAWN)), float(r.uniform(2, 24.4))
                if ground_at(x, z) == "grass" and (abs(x) > 8.3 or z > 8.3):
                    return x, z
        with q.only("Clutter"):
            grass(q, 900, r, clump)
    k.both(draw)


# --- The castle around it ---

def draw_walls():
    g = "Shell"
    k.span(g, "WallSide", X, X + DEEP, 0, LOW, -Z, Z)
    k.hull(g, "WallRoof", [(x, y, z) for z in (-Z, Z) for x, y in ((X, LOW), (X + 1.2, LOW + 2.1), (X + DEEP, LOW))])
    k.span(g, "WallEnd", -X, X, 0, LOW, Z, Z + DEEP)
    k.hull(g, "WallEndRoof", [(x, y, z) for x in (-X, X) for z, y in ((Z, LOW), (Z + 1.2, LOW + 2.1), (Z + DEEP, LOW))])

    def look(q):
        for i in range(6):
            with q.at(X, 0, 3 + 6 * i, ry=-90):
                T.bay(q, i, 1)
            with q.at(-X, 0, 3 + 6 * i, ry=90):
                garden_bay(q, i)
        with q.at(0, 0, Z, ry=180):
            T.hall_front(q)
            for s in (-1, 1):
                with q.at(s * (17.5 + X) / 2, 0, 0):
                    end_piece(q, X - 17.5, s)
    k.both(look)
    for s, n in ((-1, "West"), (1, "East")):
        corner_tower(g, n, s)
        gate_tower(g, n, s)
    T.gate_gable(g)
    for n, wall, at, w in (("SideLane", "East", 18, 10), ("Bell", "West", 27, 9), ("SideWorks", "West", 9, 8)):
        stand(g, n, wall, at, w)
    castle_range("East", (X + DEEP, LOW, 0), -90, 2 * Z + 6, DEPTH - DEEP, 5.2, "slate")
    castle_range("EndA", (0, LOW, Z + DEEP), 180, 2 * (X + DEPTH), 8.4, 6.6, "shingle")
    castle_range("EndB", (0, LOW, Z + DEEP + 8.4), 180, 2 * (X + DEPTH), 9.6, 4.6, "slate")


def castle_range(n, p, ry, long, deep, rise, mat):
    """A long house behind the walls: its roof is what you see of it. p is the middle of its
    eaves on the side of the yard."""
    spin, c = yaw(ry), vec(*p)
    k.hull("Shell", "Range" + n, [c + spin @ vec(x, y, z) for x in (-long / 2, long / 2) for y, z in ((0, 0), (rise, -deep / 2), (0, -deep), (-LOW, 0), (-LOW, -deep))])

    def look(q):
        w, half = long / 2, deep / 2
        tiled(q, (-w, rise, -half), (w, rise, -half), (w, 0, 0), (-w, 0, 0), mat, row=0.42, piece=6)
        q.quad((w, rise, -half), (-w, rise, -half), (-w, 0, -deep), (w, 0, -deep), mat, 0.9)
        q.quad((w, -LOW - 6, -deep), (-w, -LOW - 6, -deep), (-w, 0, -deep), (w, 0, -deep), "stone", 0.9)
        for s in (-1, 1):
            q.face([(s * w, -LOW - 6, 0), (s * w, -LOW - 6, -deep), (s * w, 0, -deep), (s * w, rise, -half), (s * w, 0, 0)], "stone", 0.92, flip=s < 0)
        ridge(q, (-w, rise, -half), (w, rise, -half), "copper", 0.1, 3.0)
        count = round(long / 7)
        for i in range(count):
            x = -w + long * (i + 0.5) / count
            if i % 3 == 1:  # Chimneys
                with q.at(x, rise * 0.72, -half - 0.6):
                    q.box((1.3, 3.6, 0.9), "stone", 0.95, skip="-y")
                    band(q, 1.3, 0.9, 3.3, 0.3, 0.09)
                    for t in (-0.33, 0.33):
                        with q.at(t, 3.6, 0):
                            q.lathe([(0.17, 0), (0.13, 0.55), (0.1, 0.55)], "clay", shade(), 8)
            else:
                with q.at(x, rise * 0.42, -half * 0.42 + 0.25):
                    dormer(q, 1.2, 1.2)
    put(p, ry, look)


def garden_bay(q, i):
    """Six metres of the wall behind the garden."""
    q.quad((-3, 0, 0), (3, 0, 0), (3, LOW, 0), (-3, LOW, 0), "stone", shade(0.95))
    plinth(q, -3, 3, 0.42, 0.09)
    course(q, -3, 3, 5.3, 5.52, 0.115)
    for y0, y1 in ((0.4, 5.2), (5.6, 10.8)):
        rough(q, -2.5, 2.5, y0, y1, 0.16, lambda x0, x1, *_: x0 > -0.35 and x1 < 0.35)
    with q.at(0, 0, 0):
        top_course(q, 6), wall_top(q, 6)
    with q.at(3, 0, 0):
        pier(q, 0.42, 0.42, 5.3, 0.115)
        pier(q, 0.34, 5.52, 10.95, 0.105)
        if i % 2 == 0 and i:
            with q.at(0, 10.7, 0.105):
                banner(q, 1.05, 4.3, RED, out=0.015)
    for x in (-1.32, 1.32):
        if i:  # The first lies behind a stair
            with q.at(x, 0.42, 0):
                if i == 3 and x > 0:
                    with q.at(0, -0.42, 0):
                        door(q, 1.6, 4.0)
                elif (i + (x > 0)) % 3 == 0:
                    window(q, 1.75, 4.0, "window_warm")
                else:
                    blind_arch(q, 1.75, 4.0)
        with q.at(x, 6.15, 0):
            window(q, 1.5, 4.3, "window_warm" if (i + (x > 0)) % 2 else "window_dark")
    if i:
        with q.at(0, 3.1, 0):
            wall_lantern(q)
    if i in (2, 4):
        with q.at(-0.4, 0, 0):
            larger(q, 1.3, lambda: ivy(q, 2.6, 6.9, 180, seed=i))


def end_piece(q, w, s):
    """Between the front of the gatehouse and the corner tower."""
    q.quad((-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, LOW, 0), (-w / 2, LOW, 0), "stone", 0.97)
    plinth(q, -w / 2, w / 2, 0.42, 0.09)
    course(q, -w / 2, w / 2, 5.25, 5.47, 0.12)
    rough(q, -w / 2, w / 2, 0.4, 5.1, 0.12, lambda x0, x1, *_: min(abs(x0 - s * -0.9), abs(x1 - s * -0.9)) > 1.3)
    with q.at(-s * 0.9, 0, 0):
        door(q, 1.9, 3.4)
        with q.at(0, 5.9, 0):
            window(q, 1.6, 4.6, "window_warm")
        with q.at(1.7, 2.7, 0):
            wall_lantern(q)
    top_course(q, w), wall_top(q, w)
    with q.at(s * 1.2, 0, 0):
        larger(q, 1.3, lambda: ivy(q, 1.2, 5.4, 95, seed=40 + s))


# --- The clock cross in the middle ---

def octagon(r, y=0.0, start=22.5):
    return [vec(math.sin(math.radians(start + 45 * i)) * r, y, math.cos(math.radians(start + 45 * i)) * r) for i in range(8)]


def draw_cross():
    g = "Cross"
    corner = 1 / math.cos(math.radians(22.5))
    low, rim = CROSS_DECK - 0.4, CROSS + 0.45
    with k.single():
        posts = octagon(CROSS * corner)
        for i, (a, b) in enumerate(zip(posts, posts[1:] + posts[:1])):
            long = math.dist(a, b)
            arch_wall(g, f"Arch{i}", a[[0, 2]], b[[0, 2]], 0, low, [opening(long / 2, 2.4, 3.45, pointed=0.8)], 0.6, ends="", foot=False)
        for i, p in enumerate(posts):
            k.drum(g, f"Pier{i}", p, 0.56, low, 8, None, 22.5)
            put(tuple(p), 22.5, lambda q: T.big_column(q, 0.56, low))
            k.hull(g, f"Pin{i}", [p * 0.985 + vec(u, CROSS_DECK + y, v) for y, w in ((0, 0.25), (1.5, 0.3), (3.9, 0.03)) for u in (-w, w) for v in (-w, w)])
            put(tuple(p * 0.985 + UP * CROSS_DECK), 0, lambda q: pinnacle(q, 0.5, 4.0))
            # The ribs from there to the clock. A player fits under them.
            far = unit(p) * (STAGE / 2 - 0.02) / max(abs(unit(p)[0]), abs(unit(p)[2]))
            ends = [p * 0.985 + UP * (CROSS_DECK + 2.25), (p + far) / 2 + UP * (CROSS_DECK + 2.95), far + UP * (CROSS_DECK + 4.1)]
            for j, (a, b) in enumerate(zip(ends, ends[1:])):
                k.beam(g, f"Rib{i}{j}", a, b, 0.24, 0.34, "stone_trim", 0.03)
        k.hull(g, "Deck", octagon(rim * corner, low) + octagon(rim * corner, CROSS_DECK))
        for i in (1, 3, 5, 7):  # A low wall on every second side
            t = math.radians(45 * i)
            k.two(g, f"Rail{i}", (math.sin(t) * (rim - 0.2), CROSS_DECK, math.cos(t) * (rim - 0.2)), (2.7, 0.95, 0.3), 45 * i, draw=parapet)
        put((0, 0, 0), 0, cross_deck)
        clock_stage(g)


def cross_deck(q):
    corner = 1 / math.cos(math.radians(22.5))
    low, rim, half = CROSS_DECK - 0.4, CROSS + 0.45, STAGE / 2
    outer, inner = octagon(rim * corner), octagon((rim - 0.5) * corner)
    for i in range(8):
        a, b, c, d = outer[i], outer[(i + 1) % 8], inner[(i + 1) % 8], inner[i]
        top = UP * CROSS_DECK
        q.face([a + top, b + top, c + top, d + top], "stone_trim", shade(0.92))
        q.face([d + top, c + top, top], "flagstone", 0.95)
        q.face([b + UP * low, a + UP * low, UP * low], "planks", shade(0.8), grain=b - a)
        q.quad(a + UP * low, b + UP * low, b + top, a + top, "stone_trim", 0.95)
        out = unit((a + b) / 2)
        for y, t in ((low + 0.06, 0.12), (CROSS_DECK - 0.07, 0.14)):
            q.beam(a + UP * y + out * 0.03, b + UP * y + out * 0.03, 0.08, t, "stone_trim", shade(0.88), 0.02)
        foot = octagon(CROSS * corner)[i]
        q.tube(smooth([tuple(foot * 0.9 + UP * 2.6), tuple(foot * 0.72 + UP * 3.65), tuple(foot * 0.4 + UP * 4.05), (0, 4.12, 0)], 3), 0.1, "stone_trim", 0.9, 6)
    with q.at(0, low - 0.02, 0):
        q.lathe([(0, -0.3), (0.14, -0.24), (0.2, -0.12), (0.34, 0.0)], "gold", 0.95, 8, caps=False)
        with q.at(0, -0.3, 0):
            chandelier(q, 0.7, 0.55)


def clock_stage(g):
    y0, h = CROSS_DECK, 5.6
    k.two(g, "Stage", (0, y0, 0), (STAGE, h, STAGE))
    k.two(g, "Cornice", (0, y0 + h, 0), (STAGE + 0.5, 0.5, STAGE + 0.5))
    spire_solid(g, "Spire", (0, y0 + h + 0.5, 0), 1.75, 8.4, 8, 22.5)
    for i, (sx, sz) in enumerate(((1, 1), (1, -1), (-1, -1), (-1, 1))):
        k.hull(g, f"Tip{i}", [(sx * 1.72 + u, y0 + h + 0.5 + y, sz * 1.72 + v) for y, w in ((0, 0.19), (1.2, 0.22), (2.95, 0.02)) for u in (-w, w) for v in (-w, w)])

    def side(wide, i):
        for s in (-1, 1):
            with m.at(s * 0.68, 0.45, 0):
                blind_arch(m, 0.85, 1.7, "stone_dark", 0.07, 0.12, False)
        with m.at(0, 3.75, 0):
            dial(m, 1.2)

    def look(q):
        with q.at(0, y0, 0):
            q.box((STAGE, h, STAGE), "stone", 1.0, skip="+y-y")
            band(q, STAGE, STAGE, 0, 0.34, 0.09, "stone_dark", 0.95, 0.04, "-y")
            band(q, STAGE, STAGE, 2.32, 0.2, 0.09)
            quoins(q, STAGE, STAGE, 0.34, h, out=0.05)
            around(q, STAGE, STAGE, side)
            with q.at(0, h, 0):
                q.box((STAGE + 0.5, 0.5, STAGE + 0.5), "stone_trim", 0.78, 0.05)
                for sx in (-1, 1):
                    for sz in (-1, 1):
                        with q.at(sx * 1.72, 0.5, sz * 1.72):
                            pinnacle(q, 0.38, 3.0)
                with q.at(0, 0.5, 0):
                    spire(q, 1.75, 8.4, 8, vane=True)
    put((0, 0, 0), 0, look)
    for s, cloth in ((1, "cloth_red"), (-1, "cloth_blue")):  # Each side shows the colour of its end
        t = math.radians(0 if s > 0 else 180)
        for x in (-1.76, 1.76):
            put((x, CROSS_DECK - 0.5, s * (CROSS + 0.33)), math.degrees(t), lambda q: banner(q, 0.62, 2.2, cloth, out=0.24))


def dial(q, r):
    """A clock face in a stone ring."""
    q.face([(x, y, FLUSH) for x, y in circle(r, n=28)], "window_warm", 0.95)
    molding(q, circle(r, n=28), circle(r * 1.2, n=28), 0.1, "stone_trim", closed=True, vary=0.1)
    molding(q, circle(r * 0.94, n=28), circle(r, n=28), 0.06, "gold", closed=True, base=FLUSH)
    molding(q, circle(r * 0.64, n=28), circle(r * 0.67, n=28), 0.03, "iron", closed=True, base=FLUSH)
    for i in range(12):
        with q.at(basis=turn((0, 0, 1), -30 * i)):
            thick = 0.035 if i % 3 else 0.06
            bar(q, -thick, thick, r * 0.7, r * 0.91, FLUSH, 0.035, "iron", skip="-z")
    for turned, long, wide in ((-52, 0.55, 0.05), (-186, 0.84, 0.036)):
        with q.at(basis=turn((0, 0, 1), turned)):
            q.prism([(-wide * r, -0.15 * r), (wide * r, -0.15 * r), (wide * 1.6 * r, long * 0.6 * r), (0, long * r), (-wide * 1.6 * r, long * 0.6 * r)], 0.04, 0.07, "iron")
    q.prism(circle(r * 0.08, n=10), FLUSH, 0.09, "gold")


# --- The terrace over the cloister, and the walk over the arches ---

def stone_floor(g, n, x0, x1, z0, z1, edges, along="x"):
    """A stone floor at the height of the terrace on beams. edges: which sides you can see."""
    k.span(g, n, x0, x1, DECK - 0.4, DECK, z0, z1)
    low = DECK - 0.4

    def look(q):
        nx, nz = max(1, round((x1 - x0) / 2.5)), max(1, round((z1 - z0) / 2.5))
        for i in range(nx):
            for j in range(nz):
                a, b, c, d = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx, z0 + (z1 - z0) * j / nz, z0 + (z1 - z0) * (j + 1) / nz
                q.quad((a, DECK, d), (b, DECK, d), (b, DECK, c), (a, DECK, c), "flagstone", shade(0.92))
        q.quad((x0, low, z0), (x1, low, z0), (x1, low, z1), (x0, low, z1), "planks", 0.8)
        wide, long = (x1 - x0, z1 - z0) if along == "x" else (z1 - z0, x1 - x0)
        for i in range(round(long / 1.5)):
            t = (i + 0.5) * long / round(long / 1.5)
            a, b = ((x0, low - 0.06, z0 + t), (x1, low - 0.06, z0 + t)) if along == "x" else ((x0 + t, low - 0.06, z0), (x0 + t, low - 0.06, z1))
            q.beam(a, b, 0.2, 0.12, "timber", shade(0.8), 0.012, skip="+z")
        for side in edges:
            p, r, out = {"w": ((x0, z0), (x0, z1), (-1, 0)), "e": ((x1, z1), (x1, z0), (1, 0)), "s": ((x0, z1), (x1, z1), (0, 1)), "n": ((x1, z0), (x0, z0), (0, -1))}[side]
            q.quad((p[0], low, p[1]), (r[0], low, r[1]), (r[0], DECK, r[1]), (p[0], DECK, p[1]), "stone_trim", 0.95)
            o = vec(out[0], 0, out[1]) * 0.03
            q.beam(vec(p[0], DECK - 0.07, p[1]) + o, vec(r[0], DECK - 0.07, r[1]) + o, 0.08, 0.14, "stone_trim", shade(0.9), 0.02)
    k.both(look)


def draw_terrace():
    g, low = "Terrace", DECK - 0.4
    stone_floor(g, "Deck", TX, X, T0, T1, "wsn")
    gate = lambda z, w=3.6, top=3.15: opening(z - T0, w, top, pointed=0.6)
    arch_wall(g, "Arcade", (TX + 0.3, T0), (TX + 0.3, T1), 0, low, [gate(6), gate(10.6), gate(20.6), gate(27, 1.8, 2.9)], 0.6)
    arch_wall(g, "EndNorth", (TX + 0.6, T0 + 0.3), (19.4, T0 + 0.3), 0, low, [opening(1.4, 1.9, 2.9, pointed=0.6)], 0.6, ends="")
    arch_wall(g, "EndSouth", (TX + 0.6, T1 - 0.3), (X, T1 - 0.3), 0, low, [opening(1.9, 2.6, 3.1, pointed=0.6), opening(5.1, 2.6, 3.1, pointed=0.6)], 0.6, ends="")
    ramp(g, "StairNorth", (21.7, 0, T0 - 3.75), (4.6, DECK, 7.5), 180)
    for i, z in enumerate((8.3, 13.0, 18.3, 23.0)):
        k.drum(g, f"Column{i}", (20.4, 0, z), 0.34, low, 8, None, 22.5)
        put((20.4, 0, z), 22.5, lambda q: T.big_column(q, 0.34, low))
    for i, (z0, z1) in enumerate(((3.2, 7.4), (9.0, 12.6), (19.4, 22.2), (23.2, 25.3))):
        k.span(g, f"Rail{i}", TX, TX + 0.35, DECK, DECK + 1, z0, z1, draw=parapet)
    k.span(g, "RailNorth", TX + 0.35, 19.4, DECK, DECK + 1, T0, T0 + 0.35, draw=parapet)
    k.span(g, "RailSouth", TX + 0.9, 21.6, DECK, DECK + 1, T1 - 0.35, T1, draw=parapet)
    launch("Terrace", (TX - 0.05, 0, 15.6), -90, 4.0, 3.5, cloth=RED)
    k.two(g, "Cargo", (23.2, DECK, 13.2), (1.6, 1.3, 2.4), draw=lambda q, s: cargo(q, s, 5))
    k.two(g, "Chests", (18.6, DECK, 21.0), (1.0, 1.1, 2.0), draw=lambda q, s: cargo(q, s, 17))
    k.two(g, "Bench", (23.77, DECK, 25.2), (2.0, 0.45, 0.45), -90, draw=bench)
    k.two(g, "Under", (23.15, 0, 15.8), (1.7, 1.35, 2.2), draw=lambda q, s: cargo(q, s, 9))

    def lights(q):
        for z in (5.6, 10.6, 15.6, 20.6, 25.4, 30.0):
            for x in (18.6, 22.3):
                with q.at(x, low - 0.12, z):
                    hanging_lantern(q)
        for z in (8.3, 22.9):
            with q.at(TX, 2.7, z, ry=-90):
                wall_lantern(q)
        for z in (24.9, 3.7):
            with q.at(TX, 3.45, z, ry=-90):
                banner(q, 0.9, 2.4, RED)
    k.both(lights)


def draw_walk():
    """The cloister walk between the yard and the home court. Its arches on both sides never
    stand in one line, so that nobody shoots from home to home."""
    g, low = "Walk", DECK - 0.4
    stone_floor(g, "Deck", WEST, TX, W0, W1, "nsw", "z")
    front = [opening(x - WEST, 3.0, 3.15, pointed=0.6) for x in (-7.3, -2.4, 7.4, 12.6)]
    back = [opening(x - WEST, 2.8, 3.1, pointed=0.6) for x in (-4.9, 2.2, 7.3)]
    arch_wall(g, "Front", (WEST, W0 + 0.3), (TX, W0 + 0.3), 0, low, front, 0.6, ends="a")
    arch_wall(g, "Back", (WEST, W1 - 0.3), (TX, W1 - 0.3), 0, low, back, 0.6, ends="a")
    ramp(g, "StairGarden", (WEST - 3.75, 0, (W0 + W1) / 2), (W1 - W0, DECK, 7.5), -90)
    ramp(g, "StairHome", (TX - 3.5, 0, W1 + 1.7), (3.4, DECK, 7.0), -90, runner=(RED, 1.7))
    for i, (x0, x1, z) in enumerate(((-9.2, -5.6, W0), (-1.8, 2.6, W0), (6.2, 10.4, W0), (-7.0, -2.6, W1 - 0.35), (2.4, 6.6, W1 - 0.35))):
        k.span(g, f"Rail{i}", x0, x1, DECK, DECK + 1, z, z + 0.35, draw=parapet)
    k.two(g, "Cargo", (4.2, DECK, 27.0), (1.8, 1.2, 1.0), draw=lambda q, s: cargo(q, s, 23))

    def lights(q):
        for x in (-7.3, -2.4, 2.4, 7.4, 12.6):
            with q.at(x, low - 0.12, 27):
                hanging_lantern(q)
        for x in (-4.85, 2.5, 10.0):
            with q.at(x, 3.4, W0, ry=180):
                banner(q, 1.0, 2.5, RED)
        for x in (0.3, 4.7):
            with q.at(x, 2.6, W0, ry=180):
                wall_lantern(q)
        for x in (-1.3, 4.75):
            with q.at(x, 2.7, W1):
                wall_lantern(q)
    k.both(lights)


# --- What stands in the yard ---

def fountain(g, p):
    """A round basin to jump over, with two bowls in its middle."""
    r, sides = 2.5, 16
    at = lambda t, q, y: vec(p[0] + math.sin(t) * q, y, p[2] + math.cos(t) * q)
    ts = [2 * math.pi * i / sides for i in range(sides + 1)]
    for i, (a, b) in enumerate(zip(ts, ts[1:])):
        k.hull(g, f"Basin{i}", [at(t, q, y) for t in (a, b) for q in (r, r - 0.4) for y in (0, 0.75)])
    k.drum(g, "Water", p, r - 0.2, 0.42, sides)
    k.drum(g, "Stem", (p[0], 0.42, p[2]), 0.42, 1.5, 8)
    k.drum(g, "Bowl", (p[0], 1.8, p[2]), 0.45, 0.5, 12, 1.25)
    k.drum(g, "StemHigh", (p[0], 2.3, p[2]), 0.2, 1.2, 8)
    k.drum(g, "BowlHigh", (p[0], 3.4, p[2]), 0.2, 0.3, 12, 0.6)
    k.drum(g, "Tip", (p[0], 3.7, p[2]), 0.16, 0.9, 8, 0.05)

    def look(q):
        q.lathe([(r + 0.07, 0), (r + 0.07, 0.16), (r, 0.22), (r, 0.58), (r + 0.07, 0.62), (r + 0.07, 0.75), (r - 0.42, 0.75), (r - 0.42, 0.62), (r - 0.4, 0.58), (r - 0.4, 0.42)], "stone_trim", 0.95, sides, False, caps=False)
        with q.at(0, 0.425, 0):
            q.lathe([(r - 0.38, 0), (0, 0.0)], "water", 1.0, sides, False, caps=False)
        q.lathe([(0.62, 0.42), (0.62, 0.55), (0.42, 0.7), (0.3, 1.0), (0.42, 1.3), (0.34, 1.6), (0.45, 1.8), (0.9, 1.98), (1.25, 2.24), (1.25, 2.32), (1.14, 2.32), (1.0, 2.2)], "stone_trim", 1.0, 16, caps=False)
        with q.at(0, 2.24, 0):
            q.lathe([(1.08, 0), (0, 0.0)], "water", 1.0, 16, False, caps=False)
        q.lathe([(0.24, 2.24), (0.24, 2.4), (0.13, 2.6), (0.2, 3.0), (0.14, 3.25), (0.2, 3.4), (0.45, 3.52), (0.6, 3.66), (0.6, 3.71), (0.52, 3.71), (0.48, 3.66), (0, 3.66)], "stone_trim", 1.0, 12, caps=False)
        with q.at(0, 3.62, 0):
            finial(q, 0.13)
        for i in range(8):
            with q.at(ry=45 * i + 22.5):
                with q.at(0, 0.3, r + 0.005):
                    emblem(q, 0.16, "stone_dark")
                for a, h, b in ((0.58, 3.66, 0.95), (1.22, 2.3, 1.75)):  # Threads of water
                    low = 2.24 if h > 3 else 0.43
                    q.tube([(0, h - (h - low) * t * t, a + (b - a) * t) for t in np.linspace(0, 1, 7)], 0.016 if h < 3 else 0.011, "cloth_cream", (0.72, 0.86, 0.95), 5, caps=False)
    put(p, 0, look)


def garden_wall(g):
    """Old and broken at its lower end. Long enough to run along."""
    x = -15.2
    arch_wall(g, "Garden", (x, 8.0), (x, 22.5), 0, 3.4, [opening(4.4, 2.6, 2.9, pointed=0.6), opening(10.6, 2.6, 2.9, pointed=0.6)], 0.6, top=True)
    for i, (z0, z1, h) in enumerate(((7.2, 8.0, 2.3), (6.5, 7.2, 1.3), (22.5, 23.2, 2.4), (23.2, 23.8, 1.2))):
        k.span(g, f"GardenEnd{i}", x - 0.3, x + 0.3, 0, h, z0, z1, draw=lambda q, s: stonebox(q, s, cap=0.16, plinth=0.3, quoin=False))
    for side, ry in ((0.3, 90), (-0.3, -90)):
        for z, w in ((15.5, 2.2), (9.6, 1.6)):
            put((x + side, 0, z), ry, lambda q: larger(q, 1.2, lambda: ivy(q, w / 1.2, 2.9, 62, seed=int(z * 3) + (ry > 0))))


def draw_yard():
    g = "Yard"
    fountain(g, (0, 0, 17))
    way = (0.68, -0.73)
    T.slanted("Cross", -7.4 * way[0] - 0.2, 0, -7.4 * way[1], way, 4.0, 3.5, cloth=RED)
    garden_wall(g)
    hedges = ((10.8, 7.6, 4.2, 1.25, 52), (-11.3, 2.6, 3.4, 1.25, 84), (7.6, 12.8, 3.0, 1.25, -32), (-9.8, 21.4, 4.0, 1.25, 8), (-23.65, 15.0, 4.4, 1.1, 90), (-17.4, 18.6, 3.6, 1.1, 90))
    for i, (x, z, w, h, ry) in enumerate(hedges):
        k.two(g, f"Hedge{i}", (x, 0, z), (w, h, 0.7), ry, draw=lambda q, s: larger(q, 1.4, lambda: hedge(q, np.divide(s, 1.4), 50 + i)))
        for s in (0, 180):
            put((x, 0, z), ry + s, lambda q: litter(q, (-w / 2, 0.36), (w / 2, 0.36), 160 + i, 0.5, 1.5, 0.1))
    well(g, (-20, 0, 11))
    cart(g, (-9.0, 0, 13.2))
    for n, x, z, size, seed in (("A", 9.6, 20.4, (2.4, 1.4, 1.6), 12), ("B", -4.6, 31.4, (2.2, 1.4, 1.6), 21), ("C", 5.4, 30.9, (1.5, 1.4, 2.0), 19), ("D", -13.4, 35.3, (2.4, 1.4, 1.4), 31)):
        k.two(g, "Cargo" + n, (x, 0, z), size, draw=lambda q, s: cargo(q, s, seed))
    T.tent(g, "Tent", (-20.0, 0, 32.0), RED, "cloth_cream")
    k.two(g, "Hop", (-17.8, 0, 7.6), (2.4, 0.5, 2.4), draw=lambda q, s: dais(q, s, 0))
    for i, (x, z, r, h) in enumerate(((8.0, 21.6, 0.4, 1.0), (-6.3, 31.0, 0.42, 1.05), (23.5, 17.45, 0.4, 1.0), (23.57, 30.8, 0.42, 1.05), (22.7, 30.9, 0.36, 0.9), (-11.75, 35.57, 0.4, 1.0), (15.4, 35.57, 0.42, 1.05))):
        k.drum(g, f"Barrel{i}", (x, 0, z), r * 0.96, h, 12)
        put((x, 0, z), 0, lambda q: barrel(q, r, h))
    for i, (x, z, ry) in enumerate(((11.2, 35.77, 0), (-2.9, 24.0, 0), (-23.77, 21.6, 90))):
        k.two(g, f"Bench{i}", (x, 0, z), (1.9, 0.45, 0.45), ry, draw=bench)
    for n, p in (("Lawn", (-8.5, 13.5, 11)), ("Fountain", (4.5, 14.5, 20)), ("Garden", (-19.5, 12.5, 18)), ("Terrace", (16.0, 13.0, 9)), ("Home", (9, 13.5, 31))):
        k.two("Grapple", "Float" + n, p, (1.5, 1, 1.5), draw=floating_light)

    def candles(q):
        r = np.random.default_rng(12)
        for i in range(20):  # Small ones between the great lanterns
            t, d = float(r.uniform(0, math.pi)), float(r.uniform(5, 13))
            with q.at(math.cos(t) * d, float(r.uniform(11.5, 16)), 2 + math.sin(t) * d * 1.8):
                candle(q, float(r.uniform(0.25, 0.45)), 0.04)
    k.both(candles)


def draw_litter():
    """What grows along the walls. The wall is on the left of every line from a to b."""
    lines = [((23.9, 3.5), (23.9, 31.5), 0.5, 0.4), ((-23.9, 35.5), (-23.9, 5), 1, 1), ((23, 35.9), (8.6, 35.9), 0.8, 0.8), ((5.4, 35.9), (2.2, 35.9), 0.8, 0.8), ((-2.2, 35.9), (-5.4, 35.9), 0.8, 0.8),
             ((-8.6, 35.9), (-23, 35.9), 0.8, 0.8), ((TX - 0.05, 32), (TX - 0.05, 28.9), 0.5, 0.5), ((TX - 0.05, 18.8), (TX - 0.05, 17.7), 1, 1), ((TX - 0.05, 13.5), (TX - 0.05, 12.5), 1, 1),
             ((-15.55, 22.4), (-15.55, 20.1), 1, 1.2), ((-15.55, 17.2), (-15.55, 13.8), 1, 1.2), ((-14.85, 13.8), (-14.85, 17.2), 1, 1.2), ((-14.85, 20.0), (-14.85, 23.0), 1, 1.2), ((-14.85, 7), (-14.85, 11), 1, 1.2)]
    for i, (a, b, thick, green) in enumerate(lines):
        put((0, 0, 0), 0, lambda q: litter(q, a, b, 60 + i, thick * 0.8, green, 0.4))


def main():
    draw_ground()
    draw_walls()
    draw_cross()
    draw_terrace()
    draw_walk()
    draw_yard()
    draw_litter()
    m.save("thornwick_open")
    both = lambda some: [*some, *(opposite(p) for p in some)]
    home = [(-2.6, 0, 33.6), (3.2, 0, 33.4), (-9.6, 0, 32.6), (-13.6, 0, 30.6), (12.6, 0, 33.6), (20.4, 0, 33.9)]
    spawns = [(-2.2, 0, 30.0), (-16.0, 0, 33.6), (-20.2, 0, 23.4), (20.3, DECK, 28.6), (18.4, 0, 8.3), (13.6, 0, 22.4)]
    write_scene(k, ["thornwick_open", "thornwick_skyline"], start=(5, 0, 23), half=(X + 1, Z + 1), home_1=home, spawns=both(spawns),
                hills=[(0, 0, 0), (20.6, DECK, 17.5), (-20.6, DECK, -17.5), (-19.8, 0, 18.5), (19.8, 0, -18.5)], flags=((0.6, 0, 31.6), (-0.6, 0, -31.6)),
                zones=[(0, 0, 0), (-20, 0, 18.5), (20, 0, -18.5)], sites=([(-20, 0, 21.5), (20.4, DECK, 9.8)], [(20, 0, -21.5), (-20.4, DECK, -9.8)]),
                targets=(("Stationary", (-4, 0.01, 10), 1, ""), ("Strafing", (11, 0.01, -9), 1, "strafes = true\n"), ("Shooting", (3, 0.01, -23), 2, "rotation_degrees = Vector3(0, 180, 0)\n")))


if __name__ == "__main__":
    main()
