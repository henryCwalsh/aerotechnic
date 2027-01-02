"""The map Brutal Open: models/maps/brutal_open.glb, world/brutal_open.tscn and its targets.

The open version of Brutal: one wide plaza with a round sunken court. In the court two ramps
wind around each other, the Helix, and in their middle stands a monolith that is split in two.
From the top of each ramp a bridge leads to a long terrace over a gallery. Everything is
described for the red end (+Z) and is there a second time for blue, turned by 180 degrees.
The court is at the height 0, and the plaza around it at G.
"""
import map_textures
from concrete import *
from brutal_parts import *
from stage import Stage
from versions import opposite, write_scene


class Yard(Works, Stage):
    """Solids out of drawings, and plain hulls too."""

    def __init__(self, name, model, swap):
        Map.__init__(self, name, model, swap)
        self.m, self.count, self.more_nodes = model, 0, ""


m = Concrete((26.0, 20.0))
m.rich = True
k = Yard("brutal_open", m, {"paint_red": "paint_blue", "glow_red": "glow_blue"})
span, block, thing, look = k.span, k.block, k.thing, k.look

X, Z, TOP = 25, 38, 12
G, T = 1.2, 4.8
# The court: flat up to the first radius, steps up to the second.
FLAT, RIM = 13.3, 16.0
BOARD, PANEL, RAW, DARK = "board_concrete", "panel_concrete", "raw_concrete", "dark_concrete"


# --- The ground ---

def clip(poly, region):
    """The part of one convex outline of (x, z) inside of another. Both counter-clockwise."""
    for (ax, ay), (bx, by) in zip(region, region[1:] + region[:1]):
        side = lambda q: (bx - ax) * (q[1] - ay) - (by - ay) * (q[0] - ax)
        out = []
        for p, q in zip(poly, poly[1:] + poly[:1]):
            s, t = side(p), side(q)
            if s >= 0:
                out.append(p)
            if s * t < 0:
                out.append(tuple(a + (b - a) * s / (s - t) for a, b in zip(p, q)))
        poly = out
        if len(poly) < 3:
            return []
    return poly


def ccw(points):
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    return points if area > 0 else points[::-1]


def flag(m, poly, y, mat, color=1.0):
    """A flat piece of floor from (x, z) points, counter-clockwise as numbers."""
    m.face([(x, y, z) for x, z in poly][::-1], mat, color)


def ground():
    k.add("Ground", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))
    # Around the circle, up to a square, and then the rest in four large pieces.
    s = 17.0
    regions = []
    for i in range(TURN):
        a, b = toward(i), toward(i + 1)
        out = lambda d: d * s / max(abs(d[0]), abs(d[2]))
        regions.append([(p[0], p[2]) for p in (a * RIM, b * RIM, out(b), out(a))])
    regions += [[(x0, z0), (x1, z0), (x1, z1), (x0, z1)] for x0, x1, z0, z1 in ((-X, X, s, Z), (-X, X, -Z, -s), (s, X, -s, s), (-X, -s, -s, s))]
    regions = [ccw([(float(x), float(z)) for x, z in one]) for one in regions]
    for one in regions:
        k.hull([(x, y, z) for x, z in one for y in (0, G)], once=True)
    for one in regions:
        flag(m, one, G - .012, DARK, .5)
    r = random.Random(4)
    size, gap = 4.0, .016
    for i in range(-8, 8):
        for j in range(-10, 10):
            tile = [(i * size + gap, j * size + gap), ((i + 1) * size - gap, j * size + gap), ((i + 1) * size - gap, (j + 1) * size - gap), (i * size + gap, (j + 1) * size - gap)]
            tone = r.uniform(.88, .99)
            for one in regions:
                part = clip(tile, one)
                if part:
                    flag(m, part, G, "paving", tone)
    # The court: rings of slabs.
    flag(m, ccw([(d[0] * FLAT, d[2] * FLAT) for d in map(toward, range(TURN))]), -.012, DARK, .5)
    for r0, r1, step in ((0, 2.2, 6), (2.2, 5.4, 3), (5.4, 8.2, 2), (8.2, 10.8, 1), (10.8, FLAT, 1)):
        for i in range(0, TURN, step):
            # Cut at the corners of the circle, so that the outer side of a slab lies on the steps.
            ring = [toward(i + q) for q in range(step + 1)]
            shape = [(d[0] * (r1 - (gap if r1 < FLAT else 0)), d[2] * (r1 - (gap if r1 < FLAT else 0))) for d in ring]
            shape += [(d[0] * (r0 + gap), d[2] * (r0 + gap)) for d in (ring[::-1] if r0 else ring[:1])]
            a, b = toward(i), toward(i + step)
            tone = r.uniform(.9, 1.0)
            for q in range(step):
                u, v = ring[q], ring[q + 1]
                low = r0 + gap
                part = [u * low, v * low, v * (r1 - gap), u * (r1 - gap)] if r1 < FLAT else [u * low, v * low, v * r1, u * r1]
                # Room for the joint at both ends of a slab.
                side = lambda d, way: vec(d[2], 0, -d[0]) * way * gap
                part = [part[0] + side(u, 1) * (q == 0), part[1] + side(v, -1) * (q == step - 1), part[2] + side(v, -1) * (q == step - 1), part[3] + side(u, 1) * (q == 0)]
                m.face([(p[0], 0, p[2]) for p in part][::-1], RAW, tone)

    def steps(m):
        with m.unseen():
            revolve(m, [(FLAT, 0), (RIM, 0), (RIM, G)], 0, TURN, RAW, (False, False), filled=True)
        n = 8
        outline = [(FLAT, 0), (RIM, 0), (RIM, G)]
        for i in range(n, 0, -1):
            outline += [(FLAT + (RIM - FLAT) * i / n, G * i / n), (FLAT + (RIM - FLAT) * i / n, G * (i - 1) / n)]
        with m.thin():
            revolve(m, outline, 0, TURN, BOARD, (False, False), skip=(0, 1), mats={q: RAW for q in range(2, 19, 2)}, tint=1.04)
    thing("Ground", "Steps", steps, False)

    def paint(m):
        # A line around the court in the colour of the end, and one in front of the podium.
        for i in range(-5, 5):
            a, b = toward(i), toward(i + 1)
            m.face([a * (RIM + .25) + UP * (G + .004), a * (RIM + .45) + UP * (G + .004), b * (RIM + .45) + UP * (G + .004), b * (RIM + .25) + UP * (G + .004)], "paint_red", .95)
        for i in range(-6, 6):
            a, b = toward(i), toward(i + 1)
            m.face([a * 11.9 + UP * .004, a * 12.02 + UP * .004, b * 12.02 + UP * .004, b * 11.9 + UP * .004], "steel", .9)
    look(paint)


# --- The Helix and the split monolith ---

IN, OUT, LOW = 6.5, 10.2, .45
FOOT, END, LAST = -4, 5, 7


def climb(i):
    return T * min(1.0, max(.001, (i - FOOT) / (END - FOOT)))  # Not quite flat at the foot, or it has no side there.


def helix():
    under = lambda i: climb(i) - LOW

    def massive(m):
        revolve(m, lambda i: [(IN, 0), (OUT, 0), (OUT, climb(i)), (IN, climb(i))], FOOT, 2, BOARD, (False, True), (0,), {2: RAW}, filled=True, dirt=.12)
        revolve(m, lambda i: [(IN, under(i)), (OUT, under(i)), (OUT, climb(i)), (IN, climb(i))], 2, LAST, BOARD, (False, True), (), {2: RAW, 0: RAW}, filled=True)
    thing("Helix", "Ramp", massive)

    def parapet(m):
        revolve(m, lambda i: [(OUT - .24, climb(i)), (OUT, climb(i)), (OUT, climb(i) + .95), (OUT - .24, climb(i) + .95)], 0, END, BOARD, (True, True), (0,), {2: RAW}, tint=1.03)
    thing("Helix", "Parapet", parapet)

    def fins(m):
        """Flat struts below the high part, wider at the top."""
        for i in (3.7, 5.2, 6.7):
            d = toward(i)
            low = np.interp(i, range(2, 8), [under(q) for q in range(2, 8)]) - .004
            with m.at(ry=SECTOR * i - 90):  # Its own X points outwards.
                m.core([(x, y, z) for x in (IN + .9, OUT - .9) for y in (.03, low - .03) for z in (-.24, .24)])
                m.prism([(IN + .8, 0), (OUT - .8, 0), (OUT - .8, low - 1.1), (OUT - .15, low), (IN + .15, low), (IN + .8, low - 1.1)], -.27, .27, RAW, .98)
    thing("Helix", "Fins", fins)

    def trim(m):
        for i in range(FOOT, END):
            for t in (.15, .5, .85):
                a, b = toward(i + t), toward(i + t + .035)
                p, q, r, s = toward(i) * OUT + UP * climb(i), toward(i + 1) * OUT + UP * climb(i + 1), toward(i + 1) * IN + UP * climb(i + 1), toward(i) * IN + UP * climb(i)
                for r0, r1 in ((IN + .35, 7.6), (7.7, 8.7), (8.8, OUT - .45)):
                    m.face([d * rad + UP * (_height(d * rad, p, q, r, s) + .006) for d, rad in ((a, r0), (a, r1), (b, r1), (b, r0))], DARK, .85)
        # Upright ribs on the massive part, outside and inside.
        for i in range(FOOT + 1, 2):
            for t in (0, .5):
                top = climb(i + t) - .12
                for rad, ry in ((OUT, 0), (IN, 180)):
                    flat = rad * (1 if t == 0 else math.cos(math.radians(SECTOR / 2)))
                    with m.at(ry=SECTOR * (i + t)):
                        with m.at(0, 0, flat, ry=ry):
                            m.box((.14, top, .09), RAW, 1.0, .01, skip="-z-y")
        # Light and paint under the edges.
        for i in range(FOOT, LAST):
            for rad, out in ((OUT, .012), (IN, -.012)):
                a, b = toward(i) * (rad + out) + UP * (climb(i) - .2), toward(i + 1) * (rad + out) + UP * (climb(i + 1) - .2)
                if climb(i) > .4:
                    m.face([a, b, b + UP * .07, a + UP * .07], "glow_red", flip=out < 0)
                if climb(i) > .9:
                    m.face([a - UP * .23, b - UP * .23, b - UP * .08, a - UP * .08], "paint_red", .95, flip=out < 0)
        for i in (4.4, 5.9):
            with m.at(*(toward(i) * 8.3 + UP * (np.interp(i, range(2, 8), [under(q) for q in range(2, 8)]) - .03)), basis=turn((1, 0, 0), 90)):
                wall_lamp(m, .7, .25)
    look(trim)


def _height(at, p, q, r, s):
    """The height of the two triangles pqr and prs at a place."""
    for a, b, c in ((p, q, r), (p, r, s)):
        n = np.cross(b - a, c - a)
        y = a[1] - (n[0] * (at[0] - a[0]) + n[2] * (at[2] - a[2])) / n[1]
        flat = lambda u, v: (v[0] - u[0]) * (at[2] - u[2]) - (v[2] - u[2]) * (at[0] - u[0])
        sides = [flat(a, b), flat(b, c), flat(c, a)]
        if min(sides) >= -1e-6 or max(sides) <= 1e-6:
            return y
    return y


def monolith():
    """One half. The cut runs across, so nobody looks through it from home to home."""
    w, d, slope, half_gap, high = 3.6, 3.0, .45, 1.1, 17.0
    lean = math.hypot(1, slope)
    cut = lambda x: -slope * x + half_gap * lean
    away = lambda x, z: (z - cut(x)) / lean
    top = lambda x, z: high - 1.3 * max(0.0, away(x, z))
    outline = [(w, cut(w)), (-w, cut(-w)), (-w, d), (w, d)]  # The first side is the cut.
    flat = 12.5

    def draw(m):
        m.core([(x * .97, y, z + (.04 if i < 2 else -.04)) for i, (x, z) in enumerate(outline) for y in (.03, top(x, z) - .2)])
        for i, (a, b) in enumerate(zip(outline, outline[1:] + outline[:1])):
            long = math.dist(a, b)
            with m.at(a[0], 0, a[1], ry=math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))):
                panels(m, long, flat, PANEL if i else "paint_red", (), (2.4, 2.5) if i else (0, 2.5), (0, 0), "....", 1.08 if i else 1.12, (.12, .14), drips=5 if long > 2 else 0)
                m.face([(0, flat, 0), (long, flat, 0), (long, top(*b), 0), (0, top(*a), 0)], PANEL if i else "paint_red", 1.0)
        for tri in ((0, 1, 2), (0, 2, 3)):
            m.face([(outline[q][0], top(*outline[q]), outline[q][1]) for q in tri][::-1], RAW, 1.05)
        # A seam of light along both edges of the cut.
        with m.thin(), m.at(outline[0][0], 0, outline[0][1], ry=math.degrees(math.atan2(-(outline[1][1] - outline[0][1]), outline[1][0] - outline[0][0]))):
            long = math.dist(*outline[:2])
            for x in (.22, long - .22):
                m.quad((x - .05, .3, .006), (x + .05, .3, .006), (x + .05, high - .25, .006), (x - .05, high - .25, .006), "glow_red")
            m.quad((.22, high - .35, .007), (long - .22, high - .35, .007), (long - .22, high - .25, .007), (.22, high - .25, .007), "glow_red")
    thing("Helix", "Monolith", draw)

    def paint(m):
        with m.at(0, 0, d):
            m.quad((-w, 2.55, .005), (w, 2.55, .005), (w, 2.85, .005), (-w, 2.85, .005), "paint_red", .95)
            with m.at(1.9, 3.25, 0):
                digits(m, 1, 1.5, "paint_red")
            spall(m, -2.2, 1.3, .6, .4, 3)
            spall(m, 2.6, 5.6, .5, .7, 2)
            crack(m, .4, 0, 2.2, 75)
        with m.at(0, 0, d):
            for x, long in ((-2.9, 2.4), (-2.5, 1.6), (-3.2, 1.8)):
                ivy(m, x, 8.0, long)
    look(paint)


# --- The terraces, with a gallery below ---

def stair_look(m, size):
    m.stairs(size[0], size[1], size[2], RAW, 1.04, .15, BOARD)
    x, y, z = size
    m.quad((x / 2, 0, -z / 2), (-x / 2, 0, -z / 2), (-x / 2, y, -z / 2), (x / 2, y, -z / 2), BOARD, .9)
    n, w = max(1, round(y / .15)), x / 2 - .12
    for i in range(1, n):
        h, front = y * i / n + .003, z / 2 - z * i / n
        for a, b in ((.01, .035), (.05, .075)):
            m.quad((-w, h, front - a), (w, h, front - a), (w, h, front - b), (-w, h, front - b), DARK, .62)


def ramp_look(m, size):
    """A smooth ramp with grip strips and a low steel edge."""
    x, y, z = size[0] / 2, size[1], size[2] / 2
    n = max(1, round(size[2] / 2.5))
    for i in range(n):
        a, b = i / n, (i + 1) / n
        m.quad((-x, y * a, z - 2 * z * a), (x, y * a, z - 2 * z * a), (x, y * b, z - 2 * z * b), (-x, y * b, z - 2 * z * b), RAW, .98 + .07 * (i % 2))
    m.quad((x, 0, -z), (-x, 0, -z), (-x, y, -z), (x, y, -z), BOARD, .9)
    for s in (-1, 1):
        m.face([(s * x, 0, z), (s * x, 0, -z), (s * x, y, -z)], BOARD, .95, flip=s < 0)
        m.beam((s * (x - .05), .01, z), (s * (x - .05), y + .01, -z), .1, .03, "steel", .9)
    for t in np.arange(.06, .97, .6 / size[2]):
        a, b, up = t, t + .06 / size[2], .006
        m.quad((-x + .3, y * a + up, z - 2 * z * a), (x - .3, y * a + up, z - 2 * z * a), (x - .3, y * b + up, z - 2 * z * b), (-x + .3, y * b + up, z - 2 * z * b), DARK, .8)


def terrace():
    g = "Terrace"
    x0, z0, z1 = 17.5, -4, 18
    block(g, "Deck", x0, X, T - .5, T, z0, z1, RAW, skip="+x", top="paving", top_grid=(4, 4), bottom=BOARD, grid=(2.5, 0), drips=8, tint=1.04)
    k.two(g, "Ramp", ((x0 + X) / 2, G, 23), (X - x0, T - G, 10), 0, True, ramp_look)
    k.two(g, "Stairs", ((x0 + X) / 2, G, -8.5), (X - x0, T - G, 9), 180, True, stair_look)

    def fins(m):
        for z in np.linspace(z0 + .6, z1 - .6, 5):
            m.core([(x, y, z + s) for x, y in ((18.05, G + .03), (19.05, G + .03), (19.05, T - .53), (18.05, T - .53)) for s in (-.24, .24)])
            with m.at(0, 0, z):
                m.prism([(18.0, G), (19.1, G), (19.1, T - 1.5), (20.6, T - .5), (17.7, T - .5), (18.0, T - 1.2)], -.27, .27, BOARD, 1.0)
                with m.thin():
                    m.prism([(20.5, T - .8), (X, T - .8), (X, T - .49), (20.0, T - .49)], -.2, .2, RAW, .9)
                    for s in (-1, 1):
                        with m.at(ry=0 if s > 0 else 180):
                            m.quad((18.0 * s if s > 0 else -19.1, G + 1.5, .274), (19.1 if s > 0 else -18.0, G + 1.5, .274), (19.1 if s > 0 else -18.0, G + 1.66, .274), (18.0 if s > 0 else -19.1, G + 1.66, .274), "paint_red", .95)
    thing(g, "Fins", fins)
    wall = lambda n, *q: block(g, n, q[0], q[1], T, T + 1.0, q[2], q[3], BOARD, skip="-y", grid=(2.5, 0), drips=1, tint=1.04)
    wall("ParapetA", x0, x0 + .35, 3.4, 8.2)
    wall("ParapetB", x0, x0 + .35, 12.2, 18)
    thing(g, "Bed", lambda m: trough(m, 23.7, X + .1, 5.4, 12.6, .75, T))

    def bridge(m):
        """Steel grating from the top of the Helix. Its end follows the round edge."""
        a = toward(END)[0] * OUT
        half = 1.5
        end = a + (OUT - a) * (1 - half / (toward(END)[2] * OUT))
        slab(m, [(x0, half), (x0, -half), (end, -half), (OUT, 0), (end, half)], T - .25, T, "grating", "steel", "rust", open_edges=(0, 2, 3), tint=.95)
        for s in (-1, 1):
            rail(m, [(OUT - .1, T, s * half), (x0, T, s * half)], s)
        with m.thin():
            for z in (-1.1, 1.1):
                m.beam((OUT, T - .36, z), (x0, T - .36, z), .16, .22, "steel", .8)
    thing(g, "Bridge", bridge)

    def lights(m):
        strip_light(m, (x0 - .005, T - .3, z0 + .05), (x0 - .005, T - .3, -1.6))
        strip_light(m, (x0 - .005, T - .3, 1.6), (x0 - .005, T - .3, z1 - .05))
        m.quad((x0 + .5, T + .005, z1 - .1), (X, T + .005, z1 - .1), (X, T + .005, z1 - .35), (x0 + .5, T + .005, z1 - .35), "paint_red", .95)
        for z in (-1.3, 4.3, 9.6, 15):
            with m.at(21.6, T - .5, z, basis=turn((1, 0, 0), 90)):
                wall_lamp(m, .7, .25)
        cable_tray(m, (23.9, z0 + .1), (23.9, z1 - .1), T - .8)
        ceiling_pipe(m, (22.9, z0 + .1), (22.9, z1 - .1), T - .8, heads=3)
    look(lights)


# --- The home end ---

P = G + 1.5


def home():
    g = "Home"
    block(g, "Podium", -11, 11, G, P, 31.5, Z, BOARD, skip="-y+z", top="paving", top_grid=(4, 4), grid=(2.5, 0), drips=3, tint=1.05)
    k.two(g, "Stairs", (0, G, 30), (14, 1.5, 3), 0, True, stair_look)
    for s, n in ((1, "East"), (-1, "West")):
        k.two(g, "Ramp" + n, (s * 13, G, 34.75), (6.5, 1.5, 4), 90 * s, True, ramp_look)
    thing(g, "Beds", lambda m: [trough(m, a, b, 31.7, 32.8, .9, P) for a, b in ((-10.6, -7.6), (7.6, 10.6))])

    def over(m):
        """A great block that hangs over the podium."""
        x0, x1, y0, y1, z0 = -9, 9, 8.4, 13.4, 33.6
        front = [hole(x0 + .9 + 2.5 * i, x0 + 2.6 + 2.5 * i, 11.0, 12.1, .45, glass(.85), "window_warm" if i in (1, 5) else "window_dark") for i in range(7)]
        side = [hole(34.3 + 1.2 * i, 35.0 + 1.2 * i, 9.6, 12.2, .4, glass(.8)) for i in range(3)]
        mass(m, x0, x1, y0, y1, z0, Z + .1, BOARD, holes={"-z": front, "+x": side, "-x": side}, skip="+z", grid=(2.5, 2.5), bottom=RAW, top=RAW, drips=12, dirt=(.24, 0), tint=1.04)
        for x in (-7.6, -2.6, 2.6, 7.6):
            with m.at(x, 0, Z, ry=90):
                bracket(m, 5.6, 8.42, 3.9, .5)
    thing(g, "Over", over)

    def paint(m):
        m.quad((9, 8.75, 33.594), (-9, 8.75, 33.594), (-9, 9.35, 33.594), (9, 9.35, 33.594), "paint_red", .98)
        strip_light(m, (-8.9, 8.36, 33.64), (8.9, 8.36, 33.64), size=.08)
        for x in (-5.1, 0, 5.1):
            with m.at(x, 8.4, 35.6, basis=turn((1, 0, 0), 90)):
                wall_lamp(m, .9, .3)
        for a, b in ((-11, -7), (7, 11)):
            m.quad((a, P + .005, 31.75), (b, P + .005, 31.75), (b, P + .005, 31.55), (a, P + .005, 31.55), "paint_red", .95)
    look(paint)

    # A free wall to run along. It also hides home from home.
    def run(m):
        mass(m, 2.2, 12.2, G, G + 5.4, 24.75, 25.25, BOARD, skip="+y-y", grid=(2.5, 2.7), drips=8, tint=1.05)
        with m.at(0, 0, 25):
            m.prism([(2.2, G + 5.4), (12.2, G + 5.4), (12.2, G + 5.401), (2.2, G + 5.401)], -.25, .25, RAW)
        with m.at(ry=-90):
            m.prism([(24.75, G + 5.4), (25.25, G + 5.4), (25, G + 5.85)], -12.2, -2.2, RAW)
        with m.thin():
            for s in (-1, 1):
                m.beam((2.3, G + .5, 25 + s * .255), (12.1, G + .5, 25 + s * .255), .16, .012, "paint_red", up=(0, 0, 1))
                m.beam((2.3, G + 5.1, 25 + s * .255), (12.1, G + 5.1, 25 + s * .255), .05, .03, "glow_red", up=(0, 0, 1))
    thing(g, "RunWall", run)


def bracket(m, y0, y1, out, wide, thick=.7):
    """A slanting strut out of a wall, along +X, under something at the height y1."""
    m.prism([(-.1, y0), (0, y0), (out, y1), (out - thick, y1), (0, y0 + thick), (-.1, y0 + thick)], -wide / 2, wide / 2, RAW)


def draw_launch(m, outline, width):
    w = width / 2
    for i, ((za, ya), (zb, yb)) in enumerate(zip(outline, outline[1:])):
        m.quad((-w, ya, za), (w, ya, za), (w, yb, zb), (-w, yb, zb), "steel" if i == len(outline) - 2 else RAW, .96 if i % 2 else 1.03)
        for s in (-1, 1):
            m.face([(s * w, 0, za), (s * w, 0, zb), (s * w, yb, zb), (s * w, ya, za)], BOARD, 1.0, flip=s < 0)
    m.quad((w, 0, 0), (-w, 0, 0), (-w, outline[-1][1], 0), (w, outline[-1][1], 0), BOARD, 1.0)
    # A painted lip, and arrows that show the way up.
    for j in [len(outline) - 3] + list(range(2, len(outline) - 5, 3)):
        (za, ya), (zb, yb) = outline[j], outline[j + 1]
        n = unit(vec(0, za - zb, yb - ya)) * .004
        if j == len(outline) - 3:
            m.face([vec(-w, ya, za) + n, vec(w, ya, za) + n, vec(w, yb, zb) + n, vec(-w, yb, zb) + n], "paint_red")
            continue
        for x in np.arange(-w + 1.0, w - .9, 1.0):
            for s in (-1, 1):
                p = [vec(x + s * .3, ya, za), vec(x + s * .3, ya * .65 + yb * .35, za * .65 + zb * .35), vec(x, yb, zb), vec(x, ya * .35 + yb * .65, za * .35 + zb * .65)]
                m.face([q + n for q in p], "paint_red", 1.0, flip=s < 0)


# --- What stands on the plaza: few things, 6 to 10 m apart ---

def trough(m, x0, x1, z0, z1, h, y=G, tall=.8):
    """A cast trough full of plants, with ivy over its edge."""
    mass(m, x0, x1, y, y + h, z0, z1, BOARD, skip="-y+y", grid=None, drips=0, tint=1.05)
    with m.at(0, y, 0):
        for a, b, c, d in ((x0 + EDGE, x1 - EDGE, z0 + EDGE, z0 + .18), (x0 + EDGE, x1 - EDGE, z1 - .18, z1 - EDGE), (x0 + EDGE, x0 + .18, z0 + .18, z1 - .18), (x1 - .18, x1 - EDGE, z0 + .18, z1 - .18)):
            m.quad((a, h, d), (b, h, d), (b, h, c), (a, h, c), RAW)
        a, b, c, d = x0 + .18, x1 - .18, z0 + .18, z1 - .18
        m.quad((a, h - .1, d), (b, h - .1, d), (b, h - .1, c), (a, h - .1, c), "leaves", .5)
        for p, q in (((a, d), (a, c)), ((a, c), (b, c)), ((b, c), (b, d)), ((b, d), (a, d))):
            m.quad((q[0], h - .1, q[1]), (p[0], h - .1, p[1]), (p[0], h, p[1]), (q[0], h, q[1]), RAW, .8, flip=True)
        bed(m, a + .03, b - .03, c + .03, d - .03, h - .1, tall)
        for side, at, lo, hi in (("+z", z1, x0, x1), ("-z", z0, x0, x1), ("+x", x1, z0, z1), ("-x", x0, z0, z1)):
            with onto(m, side, at) as way:
                r = dice(m, side + str(x0))
                for i in range(round((hi - lo) * 1.1)):
                    ivy(m, way * r.uniform(lo + .2, hi - .2), h + .01, r.uniform(.2, .6), i)
        litter(m, x0 - .2, z1 + .2, .35, 12)
        litter(m, x1 + .2, z0 - .2, .35, 8)


def plaza():
    g = "Plaza"
    k.launch(g, "Launch", (-12, G, 20), 0, 4, 3, draw=draw_launch)
    k.launch(g, "LaunchEnd", (-19.5, G, Z), 180, 4, 3.2, draw=draw_launch)
    thing(g, "Troughs", lambda m: [trough(m, *q) for q in ((-5.6, -1.6, 21.6, 22.8, 1.0), (17.4, 22.0, 32.6, 33.8, 1.0), (15.0, 16.0, 19.4, 22.4, 1.05))])

    def cube(m):
        """A solid block to climb on, stepped like the towers."""
        mass(m, -16.6, -13.4, G, G + 1.3, 27.4, 30.6, BOARD, skip="-y", grid=None, top=RAW, drips=2, tint=1.06)
        mass(m, -16.6, -14.4, G + 1.3, G + 2.6, 28.4, 30.6, BOARD, skip="-y", grid=None, top=RAW, drips=2, tint=1.0)
    thing(g, "Cube", cube)
    wall = lambda n, *q: block(g, n, q[0], q[1], G, G + 1.1, q[2], q[3], BOARD, skip="-y", grid=(2.5, 0), drips=1, tint=1.05)
    wall("BenchLane", -19.2, -18.5, 15.0, 18.4)
    look(lambda m: slats(m, -19.17, -18.53, G + 1.1, 15.1, 18.3))

    def crest(m):
        """Two curved low walls on the edge of the court."""
        for a, b in ((-3, -1), (3, 5)):
            revolve(m, [(RIM + .6, G), (RIM + .95, G), (RIM + .95, G + 1.0), (RIM + .6, G + 1.0)], a, b, BOARD, (True, True), (0,), {2: RAW}, tint=1.05, filled=True)
    thing(g, "Crest", crest)

    def posts(m):
        for x, z in ((-7.8, 26.6), (14.6, 30.2), (-20.6, 31.6), (8.2, 18.6)):
            with m.at(x, G, z):
                lamp_post(m, 3.6)
    thing(g, "Lamps", posts)

    def slope(m):
        """The outer wall leans: run or slide along it. Both of its ends slope as well."""
        x0, x1, y1, a, b = -X, -X + 3.4, G + 4.6, 15.0, 31.0
        foot = [(x1, a), (x1, b)]
        top = [(x0 + .05, a + 1.6), (x0 + .05, b - 1.6)]
        p, q = (vec(x, G, z) for x, z in foot)
        r, s = (vec(x, y1, z) for x, z in top)
        c, d = vec(x0 + .05, G, a), vec(x0 + .05, G, b)
        m.core([v + vec(-.02, -.03 if v[1] > G + 1 else .02, 0) for v in (p, q, r, s, c, d)])
        n = 6
        mix = lambda u, v, t: u + (v - u) * t
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            edge = .008
            m.face([mix(p, q, t0 + edge * (i > 0) * .2), mix(r, s, t0 + edge * (i > 0) * .2), mix(r, s, t1), mix(p, q, t1)], RAW, .97 + .07 * (i % 2))
        m.face([p, c, r], BOARD)
        m.face([q, s, d], BOARD)
        m.quad(vec(-X, y1, a + 1.6), vec(-X, y1, b - 1.6), s, r, RAW)
        with m.thin():
            out = unit(np.cross(q - p, r - p))
            out = out if out[1] > 0 else -out
            for i in range(1, n):
                u, v = mix(p, q, i / n) + out * .004, mix(r, s, i / n) + out * .004
                m.face([u + vec(0, 0, .02), u - vec(0, 0, .02), v - vec(0, 0, .02), v + vec(0, 0, .02)], DARK, .5)
            for t0, t1, mat in ((.70, .78, "paint_red"), (.05, .08, "steel")):
                u, v, w, e = mix(p, r, t0), mix(q, s, t0), mix(q, s, t1), mix(p, r, t1)
                m.face([one + out * .006 for one in (u, e, w, v)], mat, .95)
    thing(g, "Slope", slope)


# --- The walls around it, and the blocks behind them ---

CROWNS = {"East": [(5.5, 16.5, 9.4, 1.1), (27.5, 36.5, 8.6, 1.4)], "West": [(.5, 9.5, 9.6, 1.0), (15.5, 30, 9.0, 1.3)]}


def slits(z0, z1, y0, y1, wide=.5, gap=1.25, depth=.35):
    return [hole(z, z + wide, y0, y1, depth, glass(2), "window_dark") for z in np.arange(z0, z1 - wide + .01, gap)]


def side_wall(name, x, windows, carved):
    s = 1 if x > 0 else -1
    side = "-x" if s > 0 else "+x"
    a, b = sorted((x, x + s))
    thing("Shell", name, lambda m: mass(m, a, b, G, TOP, 0, Z, PANEL, holes={side: windows}, skip="-y-z+y+z" + ("+x" if s > 0 else "-x"), drips=20, dirt=(.2, .16), tint=1.05, carved={side: carved}))
    span("Shell", name + "Back", *sorted((x + s * .62, x + s)), 0, TOP, 0, Z)

    def crown(m):
        for z0, z1, y0, out in CROWNS[name]:
            c, d = sorted((x + s * .05, x - s * out))
            row = [hole(q, q + 1.5, y0 + 1.0, y0 + 1.7, .3, glass(.8)) for q in np.arange(z0 + .7, z1 - 1.9, 2.5)]
            mass(m, c, d, y0, TOP + .6, z0, z1, BOARD, holes={side: row}, skip="+x" if s > 0 else "-x", grid=(2.5, 3), drips=5)
            for z in np.linspace(z0 + .8, z1 - .8, max(2, round((z1 - z0) / 3.4))):
                with m.at(x, 0, z, ry=180 if s > 0 else 0):
                    bracket(m, y0 - 1.5, y0 + .02, out - .1, .42, .55)
        at = 0.0
        for z0, z1, _, _ in CROWNS[name] + [(Z + 1.0, 0, 0, 0)]:
            if z0 - at > .2:
                mass(m, *sorted((x - s * .14, x + s * 1.06)), TOP - .02, TOP + .3, at, z0, RAW, grid=(2.5, 0), drips=0)
            at = z1
    thing("Shell", name + "Crown", crown)


def shell():
    vent = lambda a, b, y0, y1: hole(a, b, y0, y1, .3, louvre(), "void", .06)
    chase = lambda a, b, y0, y1, n: hole(a, b, y0, y1, .36, pipes(n), DARK, hard=True)
    entry = lambda a, b, n: hole(a, b, G, G + 2.4, .3, door(n), "void", .12)
    side_wall("East", X, [entry(1.0, 3.2, 21), vent(4.6, 7.4, 2.0, 3.3), vent(9.6, 12.4, 2.0, 3.3), entry(13.8, 15.0, 22), chase(.4, 2.2, T + .02, 11.9, 5), hole(6.4, 15.6, 6.4, 7.6, .36, glass(1.2)), *slits(18, 26.5, 6.6, 9.6),
                          entry(29.0, 31.2, 23), chase(32.0, 33.8, G, 8.0, 5), vent(34.6, 37.2, 2.0, 3.5)], [])
    side_wall("West", -X, [*slits(.9, 9, 6.2, 8.4), chase(10.6, 12.4, 5.2, 11.9, 5), hole(17, 29, 7.0, 7.9, .36, glass(1.2)), entry(32.2, 34.4, 24), chase(35.4, 37.2, G, 11.9, 5)], [])
    row = [hole(a, a + 1.5, 7.0, 8.0, .4, glass(.75)) for a in (*np.arange(-23.5, -10.5, 2.5), *np.arange(12.5, 22.5, 2.5))]
    holes = row + [entry(-15.6, -14.4, 11), vent(-24.2, -22.2, 2.0, 3.5), entry(17.6, 19.8, 12), vent(21.4, 23.8, 2.0, 3.5), chase(10.4, 11.8, 4.4, 11.9, 4), hole(-1.1, 1.1, P, P + 2.4, .3, door(1), "void", .12),
                   *slits(12.9, 24, 9.0, 11.4), *slits(-23.6, -12, 9.0, 11.4)]
    thing("Shell", "End", lambda m: mass(m, -X, X, G, TOP, Z, Z + 1, PANEL, holes={"-z": holes}, skip="-y-x+x+y+z", carved={"-z": [ribbed(-8.5, -2.2, P + .4, 5.4), ribbed(2.2, 8.5, P + .4, 5.4)]}, drips=26, dirt=(.2, .16), tint=1.05))
    span("Shell", "EndBack", -X - 1, X + 1, 0, TOP, Z + .62, Z + 1)
    thing("Shell", "EndCrown", lambda m: [mass(m, a, b, TOP - .02, TOP + .3, Z - .14, Z + 1.06, RAW, grid=(2.5, 0), drips=0) for a, b in ((-X - 1.06, -9.02), (9.02, X + 1.06))])

    def lamps(m):
        for x, z, ry, y in ((X, 28.2, -90, 4.2), (X, 31.6, -90, 4.2), (-X, 32.0, 90, 4.2), (-X, 34.8, 90, 4.2), (X, 3.6, -90, 3.6), (X, 13.2, -90, 3.6), (X, 4.4, -90, 7.4), (X, 17, -90, 7.4)):
            with m.at(x, y, z, ry=ry):
                wall_lamp(m)
        for x in (-16.4, -13.6, 16.8, 20.6, -4, 4):
            with m.at(x, 4.2 if abs(x) > 5 else P + 2.9, Z, ry=180):
                wall_lamp(m)
        for a, b in (((X - .02, 5.9, 28.2), (X - .02, 5.9, 37.9)), ((-X + .02, 5.9, 31.2), (-X + .02, 5.9, 35.3)), ((-24.9, 5.9, Z - .02), (-9.1, 5.9, Z - .02)), ((11.9, 5.9, Z - .02), (24.9, 5.9, Z - .02))):
            strip_light(m, a, b)
    look(lamps)


def city():
    """Blocks and roofs between the walls and the skyline of Brutal. Nobody gets there."""
    roof = 11.6
    for n, x0, x1, z0, z1 in (("East", X + 1, 31, 0, 55), ("West", -31, -X - 1, 0, 55), ("End", -X - 1, X + 1, Z + 1, 55)):
        span("City", "Roof" + n, x0, x1, 0, roof, z0, z1)
        look(lambda m, q=(x0, x1, z0, z1): m.quad((q[0], roof, q[3]), (q[1], roof, q[3]), (q[1], roof, q[2]), (q[0], roof, q[2]), DARK, 1.3))
    windows = lambda a, b, y0, y1, wide, step: [hole(q, q + wide, y, y + 1.3, .4, glass(1.0), "window_warm" if (round(q * 7) + round(y * 3)) % 11 == 0 else "window_dark")
                                               for q in np.arange(a + .8, b - wide - .5, wide + .9) for y in np.arange(y0 + 1.2, y1 - 1.8, step)]
    for i, (x0, x1, z0, z1, y1, mat, wide) in enumerate(((26, 31, 4, 17, 17.5, BOARD, 1.6), (26.6, 31, 20, 30, 21.5, PANEL, 1.1), (-31, -26, 9, 21, 19.0, PANEL, 1.6), (-31, -26.5, 25, 36, 15.8, BOARD, 1.6),
                                                        (7, 21, 41, 50, 22.5, PANEL, 1.6), (-5, 6, 40, 49, 17.2, BOARD, 1.1), (-30, -20.5, 42, 52, 16.2, PANEL, 1.6))):
        inner = {"-z": windows(x0, x1, roof, y1, wide, 2.7), ("-x" if x0 > 0 else "+x"): windows(z0, z1, roof, y1, wide, 2.7), "+z": windows(x0, x1, roof, y1, wide, 2.7)}
        if x1 - x0 < 6:
            inner = {("-x" if x0 > 0 else "+x"): windows(z0, z1, roof, y1, wide, 2.7)}
        block("City", f"Block{i}", x0, x1, roof, y1, z0, z1, mat, holes=inner, skip="-y", top=RAW, drips=8, dirt=(.24, .1), tint=1.05)

    def tower(m):
        """A round one, like the two of Brutal."""
        with m.at(-13, roof, 47.5):
            revolve(m, [(0, 0), (3.6, 0), (3.6, 8), (0, 8)], 0, TURN, BOARD, (False, False), (0, 2, 3), filled=True, dirt=.15)
            revolve(m, [(3.6, 7.6), (4.6, 7.6), (4.6, 7.9), (5.7, 7.9), (5.7, 8.5), (6.3, 8.5), (6.3, 9.2), (3.6, 9.2)], 0, TURN, RAW, (False, False), mats={5: BOARD})
            for j in range(TURN):
                if j % 2:
                    port_wall(m, j, 6.0, 6.3, 9.2, 13.4, 11.2, .6, BOARD)
                else:
                    revolve(m, [(6.0, 9.2), (6.3, 9.2), (6.3, 13.4), (6.0, 13.4)], j, j + 1, BOARD, (False, False), (0, 2))
            revolve(m, [(0, 13.4), (6.6, 13.4), (6.6, 14.3), (0, 14.3)], 0, TURN, BOARD, (False, False), (3,), {2: RAW})
            with m.thin():
                revolve(m, [(5.7, 9.3), (5.8, 9.3), (5.8, 13.3), (5.7, 13.3)], 0, TURN, "window_dark", (False, False), (0, 2, 3))
                for j in range(TURN):
                    with m.at(ry=SECTOR * j):
                        with m.at(0, 0, 3.59):
                            m.box((.16, 7.6, .08), RAW, 1, skip="-z-y")
                revolve(m, [(6.31, 9.0), (6.34, 9.0), (6.34, 9.07), (6.31, 9.07)], 0, TURN, "glow_red", (False, False), (3,))
    thing("City", "Tower", tower)


def cables():
    """Yellow hoists on a cable between masts, for the grapple."""
    a, b = vec(-X - .5, 16.6, 19), vec(X + .5, 16.6, 19)

    def draw(m):
        for x in (-15.5, -2.0, 12.5):
            t = (x - a[0]) / (b[0] - a[0])
            p = a + (b - a) * t
            with m.at(p[0], p[1] - 1.3, p[2]):
                m.box((1.5, .95, 1.3), "paint_yellow", 1, .06)
                with m.thin():
                    for s in (-1, 1):
                        with m.at(s * .45, .95, 0):
                            m.box((.2, .42, .26), "steel", .8, .02, skip="-y")
                        for q in (0, 180):
                            with m.at(ry=q):
                                with m.at(s * .5, .2, .65):
                                    m.box((.12, .55, .03), DARK, .8, skip="-z")
                    with m.at(0, 0, 0, basis=turn((1, 0, 0), 90)):
                        wall_lamp(m, .8, .5)
        for p in (a, b):
            with m.at(p[0], TOP, p[2]):
                m.box((.45, 5.0, .45), "steel", .85, .03, skip="-y")
        with m.thin():
            for up in (0, .18):
                m.tube([a + UP * up, b + UP * up], .025, "steel", .6, 6)
    thing("Grapple", "Hoists", draw)


def wear():
    """What rain and people left."""
    def walls(m):
        r = dice(m, "walls")
        for side, at, pipe, joints, free in (("-x", X, (3.9, 28.4, 37.8), (8.2, 17.2, 27.2), (28.5, 31.6, 34.2)), ("+x", -X, (10.1, 31.4, 37.8), (9.9, 30.5), (31.0, 34.9)),):
            with onto(m, side, at, 0) as way:
                for q in pipe:
                    downpipe(m, way * q, G if q > 20 else T, TOP, r.choice(("steel", "rust")))
                for q in joints:
                    joint_cover(m, way * q, T if q < 20 else G, TOP)
                for q in free:  # Between the doors.
                    spall(m, way * q, r.uniform(1.8, 5), r.uniform(.3, .5), r.uniform(.25, .6), 2)
                    crack(m, way * q, G, r.uniform(1, 2.2), r.uniform(60, 120))
        with onto(m, "-z", Z) as way:
            for q in (-24.7, -11.5, 12.2, 24.7):
                downpipe(m, way * q, G, TOP, "rust" if q < 0 else "steel")
            for q in (-17, 16.2):
                joint_cover(m, way * q, G, TOP)
            sign(m, way * 20.6, 2.9, "side")
            sign(m, way * -13.7, 2.9, "stairs", .36)
            for q in (-23, -21.6, 14.2, 20.7, 24.3):
                spall(m, way * q, r.uniform(1.6, 4.8), r.uniform(.3, .6), r.uniform(.3, .6), 2)
                crack(m, way * q, G, r.uniform(.8, 2), r.uniform(60, 120))
        for side, at, lo, hi, y in (("-z", 24.75, 2.6, 11.8, G), ("+z", 25.25, 2.6, 11.8, G), ("-z", 31.5, 7.3, 10.8, G), ("-z", 31.5, -10.8, -7.3, G)):
            with onto(m, side, at) as way:
                crack(m, way * r.uniform(lo, hi), y, 1.2, r.uniform(70, 110))
                spall(m, way * r.uniform(lo + .3, hi - .3), y + .8, .5, .35, 2)
        for side, at in (("-z", 24.75), ("+z", 25.25)):
            with onto(m, side, at) as way:
                for i in range(9):
                    ivy(m, way * r.uniform(9.4, 12.0), G + 5.35, r.uniform(.6, 2.6), i)
        with onto(m, "-x", 17.5) as way:
            for i in range(14):
                ivy(m, way * r.uniform(5, 16), T + (1.0 if i % 2 else 0), r.uniform(.3, .9), i)
    look(walls, "wear")

    def floor(m):
        r = dice(m, "ground")
        with m.at(0, G, 0, basis=FLOOR):
            for _ in range(50):
                x, z = r.uniform(-24, 24), r.uniform(2, 37)
                if math.hypot(x, z) > 18.5 and not (abs(x) < 15 and z > 27):
                    crack(m, x, -z, r.uniform(.6, 2.0), r.uniform(0, 360), wide=.009)
        with m.at(0, 0, 0, basis=FLOOR):
            for _ in range(14):
                crack(m, r.uniform(-9, 9), -r.uniform(1, 9), r.uniform(.5, 1.8), r.uniform(0, 360), wide=.008)
        with m.at(0, G, 0):
            for x, z in ((-16.5, 24.5), (4.5, 20.0), (18.0, 30.6)):
                manhole(m, x, z)
            for x, z in ((-20.4, 25.0), (24.4, 29), (-8.6, 30.6), (16.4, 36.9), (21, 2)):
                gully(m, x, z)
            feet = [((24.95, 28.4), (24.95, 37.9)), ((15.2, 37.95), (24.9, 37.95)), ((-15, 37.95), (-17, 37.95)), ((-21.55, 15.2), (-21.55, 30.8)), ((-24.95, 31.2), (-24.95, 37.8)), ((2.4, 24.7), (12, 24.7)), ((2.4, 25.3), (12, 25.3)), ((17.45, 18.4), (17.45, 27.5)),
                    ((24.95, -3.8), (24.95, 17.8)), ((7.2, 31.45), (11, 31.45)), ((-11, 31.45), (-7.2, 31.45))]
            for a, b in feet:
                for _ in range(round(math.dist(a, b) * 1.5)):
                    t, lot = r.random(), r.random()
                    x, z = (a[q] + (b[q] - a[q]) * t for q in (0, 1))
                    if lot < .5:
                        tuft(m, x, z, r.uniform(.05, .17), r.randrange(4, 9))
                    elif lot > .8:
                        litter(m, x, z, .12, 5)
        for _ in range(26):
            d = toward(r.uniform(-6, 6)) * (FLAT - .1)
            tuft(m, d[0], d[2], r.uniform(.04, .12), 5)
    look(floor, "ground")


ground()
helix()
monolith()
terrace()
home()
plaza()
shell()
city()
cables()
wear()
m.save("brutal_open")

red_home = [(-8.6, P, 34.6), (8.6, P, 34.6), (-4.6, P, 35.4), (4.6, P, 35.4), (-22.6, G, 33.6), (23.4, G, 35.4)]
places = [(0, P, 33.5), (21.4, T, 14.6), (-18.6, G, 21.5), (-16.4, G, 34.6), (14.4, G, 28.0), (22.2, G, 5.4), (4.2, 0, 11.9)]
both = lambda spots: [p for one in spots for p in (one, opposite(one))]
SITE_LANE, SITE_HIGH = (-17.8, G, 24.4), (20.9, T, 8.8)
write_scene(k, ["brutal_open", "brutal_skyline"], (0, G, 27), (X + 1, Z + 1), red_home, spawns=both(places), hills=[(0, 0, 0), *both([SITE_HIGH, (-4.5, G, 25.4)])], flags=((0, P, 35.6), (0, P, -35.6)),
            zones=[(-4.5, G, 25.4), (0, 0, 0), (4.5, G, -25.4)], sites=([SITE_LANE, SITE_HIGH], [opposite(SITE_LANE), opposite(SITE_HIGH)]),
            targets=[("Stationary", (-6, G + .01, 19), 1, ""), ("Strafing", (-18, G + .01, 29), 1, "strafes = true\n"), ("Shooting", (0, P + .01, -33), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
