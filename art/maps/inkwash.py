"""The map Inkwash: a garden inside an ink painting. Rice paper, grey washes, black strokes of
the brush along every edge, and one red. A stream runs through the middle, from a fall in the
west wall to a grate in the east wall. What lies beyond the walls is in inkwash_skyline.py.
Needs scipy for the rocks.
"""
from scipy.spatial import ConvexHull

from stage import *
import ink_art

GRAIN = {"grain": "world/atmosphere/grain.png"}
ink_art.draw_all()
material("ink_paper", "ink", GRAIN, foot=0.22, stain=0.12)
material("ink_ground", "ink", GRAIN, paper="#e9e2d0", stain=0.26, foot=0.0)
material("ink_raked", "ink", GRAIN, paper="#ece6d6", stain=0.08, raked=0.30, foot=0.0)
material("ink_door", "ink", GRAIN, paper="#f6efdd", stain=0.03, foot=0.0, squares=(0.5, 0.6))
material("ink_wood", "ink", GRAIN, paper="#8d8578", stain=0.35, foot=0.2)
material("ink_dark", "ink", GRAIN, paper="#4a4a52", stain=0.4, foot=0.1)
material("ink_rock", "ink", GRAIN, paper="#b4b0a8", stain=0.7, foot=0.55)
material("ink_bamboo", "ink", GRAIN, paper="#a9ab9e", stain=0.5, foot=0.5)
material("ink_red", "ink", GRAIN, paper="#cc3a2a", wash="#8a3038", stain=0.3, foot=0.3)
material("ink_bank", "ink", GRAIN, paper="#a39d90", stain=0.45, foot=0.0)
material("ink_stream", "ink_river", GRAIN)
material("ink_fall", "ink_river", GRAIN, pale="#dfe2e0", deep="#7c8896", speed=3.4, stroke=(0.10, 0.9), foamy=0.9)
material("ink_line", "brush", GRAIN)
for one in ("leaves", "blossoms", "circle"):
    material("ink_" + one, "ink", {**GRAIN, "art": f"models/maps/textures/ink_{one}.png"}, drawn=True, cut_out=True, foot=0.0, stain=0.0)
mood("inkwash", exposure=1.0, zenith="#d9d4c6", horizon="#efe8d8", below="#cfc8b8", haze=0.6, clouds=0.35, cloud_color="#c4c1ba", sun_glow="#e84a34", sun_glow_strength=0.0, sun_size=0.0,
     sun_side=-80.0, sun_height=27.0, sun_color="#fff2e4", sun_energy=0.7, sky_light=0.8, fog=0.14, fog_color="#e9e2d2", lamp_color="#fff0d8", lamp_energy=3.0, lamp_bars=False,
     shadow_tint="#7e7f84", bright_tint="#827f7a", saturation=0.95, motes=50, mote_color="#3a3a40", room_haze=0.0, ambience="open_wind", ambience_volume=-21.0)


class Drawn(Model):
    """Every flat side with straight edges gets a stroke of the brush along each of them."""
    lines = True

    def face(self, points, mat, color=1.0, **more):
        super().face(points, mat, color, **more)
        if not self.lines or len(points) != 4 or more.get("normals") is not None or mat in NO_LINES:
            return
        p = [np.asarray(q, float) for q in (points[::-1] if more.get("flip") else points)]
        n = np.cross(p[1] - p[0], p[2] - p[0])
        if np.linalg.norm(n) < 1e-6:
            return
        n = unit(n) * .004
        for i in range(4):
            a, b = p[i], p[(i + 1) % 4]
            long = float(np.linalg.norm(b - a))
            if long < .25:
                continue
            into = unit(np.cross(n, b - a))
            # Across the side it must not reach further than the middle.
            deep = min(.10, abs(float((p[(i + 2) % 4] - a) @ into)) * .4)
            u = float(abs(self.origin.sum())) + i * 7.3
            self.lines = False
            self.face([a + n, b + n, b + n + into * deep, a + n + into * deep], "ink_line", uvs=[(u, 0), (u + long, 0), (u + long, 1), (u, 1)])
            self.lines = True


NO_LINES = {"ink_line", "ink_leaves", "ink_blossoms", "ink_circle", "ink_ground", "ink_raked", "ink_bank", "ink_stream", "ink_fall", "ink_bamboo"}
k = Stage("Inkwash", sounds=dict.fromkeys(("ink_wood", "ink_dark", "ink_red", "ink_bamboo"), "Color(0.72, 0.62, 0.48, 1)"))
k.m = k.model = Drawn((24.0, 24.0))
P, F, W, D, R, S = "ink_paper", "ink_ground", "ink_wood", "ink_dark", "ink_red", "ink_rock"
X, Z, TOP = 21.0, 28.0, 5.0
# The bed of the stream: flat up to BED from the middle, then a slope up to BANK.
BED, BANK, LOW, WATER = 2.1, 3.0, -.4, -.14
# Where the stream goes through the walls: from, to, seen along the wall (see wall_face).
GAP = (-.9, 2.1)

# --- The ground, and the walls: plaster over dark boards, with a roof of tiles along the top ---
k.box(-X - 1, X + 1, -1.4, 0, BANK, Z + 1, F, bevel=0, skip="+x-x-y+z-z")
k.box(-X - 1, X + 1, -1.4, LOW, -BED, BED, "ink_bank", bevel=0, skip="+x-x-y+z-z", once=True)
k.hull([(x, y, z) for x in (-X - 1, X + 1) for y, z in ((0, BANK), (LOW, BED), (-1.4, BED), (-1.4, BANK))],
       lambda m: [m.face([(x, LOW, BED), (x, 0, BANK), (x + 1, 0, BANK), (x + 1, LOW, BED)], "ink_bank", [(.45,) * 3, (1.0,) * 3, (1.0,) * 3, (.45,) * 3]) for x in range(-22, 22)])
k.box(-X - 1, X + 1, -1.4, TOP, Z, Z + 1, P, look=False)
k.box(X, X + 1, -1.4, TOP, -Z, Z, P, look=False)


def wall_face(m, half, hole=None):
    """The side of a wall that faces the garden, drawn along X. hole: (from, to, low, high)."""
    a, b, low, high = hole or (0, 0, 0, 0)
    parts = [(-half, half, LOW - .05, TOP)] if not hole else [(-half, a, LOW - .05, TOP), (b, half, LOW - .05, TOP), (a, b, high, TOP)] + [(a, b, LOW - .05, low)] * (low > LOW)
    m.lines = False
    for x0, x1, y0, y1 in parts:
        m.quad((x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), P)
    m.lines = True
    # Boards at the foot, but not where the stream is, and a post every few metres.
    spans = [(-half, half)] if not hole else [(-half, -BANK - .1), (BANK + .1, half)]
    for x0, x1 in spans:
        with m.at((x0 + x1) / 2, 0, .02):
            m.box((x1 - x0, 1.15, .04), D, skip="-z-y+x-x")
        with m.at((x0 + x1) / 2, 1.15, .035):
            m.box((x1 - x0, .09, .07), W, skip="-z")
    count = round(half * 2 / 7)
    for i in range(count + 1):
        x = -half + .1 + i * (2 * half - .2) / count
        if hole and abs(x) < BANK + .2:
            continue
        with m.at(x, 0, .04):
            m.box((.18, TOP, .08), D, skip="-z-y+y")
    # Two thin lines below the eaves, as temple walls have them.
    if not hole:
        for y in (3.9, 4.25):
            with m.at(0, y, .008):
                m.lines = False
                m.box((2 * half, .05, .016), D, skip="-z")
                m.lines = True


def walls(m):
    with m.at(0, 0, Z, ry=180):
        wall_face(m, X)
k.look(walls)


def hollow(m, low, high):
    """The dark inside of a channel, and a frame of stone around its mouth."""
    a, b = GAP
    m.lines = False
    for p, q in (((a, low), (a, high)), ((a, high), (b, high)), ((b, high), (b, low))):
        m.face([(*p, 0), (*q, 0), (*q, -1.7), (*p, -1.7)], D, .45, flip=True)
    m.quad((a, low, -1.7), (b, low, -1.7), (b, high, -1.7), (a, high, -1.7), D, .2)
    m.lines = True
    for x in (a - .14, b + .14):
        with m.at(x, low, .03):
            m.box((.28, high - low + .28, .1), S, .8, skip="-z")
    with m.at((a + b) / 2, high, .03):
        m.box((b - a, .28, .1), S, .85, skip="-z+x-x")


def east(m):
    """The stream leaves through a low arch with bars. Solid like the wall, since nobody fits through."""
    with m.at(X, 0, 0, ry=-90):
        wall_face(m, Z, (*GAP, LOW - .05, 1.15))
        hollow(m, LOW - .05, 1.15)
        for x in np.arange(GAP[0] + .25, GAP[1], .25):
            with m.at(x, LOW, -.06):
                m.box((.06, 1.55, .06), D, .7, skip="-y+y")
k.look(east, once=True)


def west(m):
    """It comes in through a hole higher up, over a sill of stone."""
    with m.at(-X, 0, 0, ry=90):
        wall_face(m, Z, (*GAP, 1.95, 2.95))
        hollow(m, 1.95, 2.95)
        m.quad((GAP[0], 2.2, -1.6), (GAP[1], 2.2, -1.6), (GAP[1], 2.95, -1.6), (GAP[0], 2.95, -1.6), D, .25)


k.look(west, once=True)


def cap(length):
    """A small roof along the top of a wall, over its own X. Solid, and too steep to stand on."""
    half = length / 2
    section = [(.35, TOP - .06), (.35, TOP + .06), (-.5, TOP + .85), (-1.0, TOP + .4), (-1.0, TOP - .06)]

    def draw(m):
        m.lines = False
        for (z0, y0), (z1, y1), mat, shade in zip(section, section[1:], (D, D, D), (.6, 1.0, .9)):
            m.face([(-half, y0, z0), (half, y0, z0), (half, y1, z1), (-half, y1, z1)], mat, shade)
        m.face([(-half, TOP - .06, .35), (half, TOP - .06, .35), (half, TOP - .06, 0), (-half, TOP - .06, 0)], W, .6, flip=True)
        # Ridges between the rows of tiles.
        for x in np.arange(-half + .25, half, .5):
            m.face([(x - .045, TOP + .07, .362), (x + .045, TOP + .07, .362), (x + .045, TOP + .862, -.49), (x - .045, TOP + .862, -.49)], D, .45)
        with m.at(0, TOP + .80, -.5):
            m.box((length, .12, .2), D, .7)
        m.lines = True
        m.face([(-half, TOP + .061, .353), (half, TOP + .061, .353), (half, TOP + .15, .262), (-half, TOP + .15, .262)], "ink_line", uvs=[(0, 0), (length, 0), (length, 1), (0, 1)])
    return [(x, y, z) for x in (-half, half) for z, y in section], draw
k.hull(*cap(2 * Z + 2), (X, 0, 0), -90)
# The roof of the tea house goes over the wall, so there the cap stops.
for middle in (-1, 1):
    k.hull(*cap(X + 1 - 7.7), (middle * (X + 1 + 7.7) / 2, 0, Z), 180)

# --- The stream ---
ROCKS = ((-11.6, 1.45, .75, 1.0, 21), (-10.4, 1.9, .5, .75, 22), (4.9, 1.75, .6, .85, 23), (12.4, .9, .8, .95, 24), (-3.6, 1.9, .55, .8, 25), (16.2, 1.8, .6, .8, 26))
POSTS = [(s * x, s * z, .16) for s in (-1, 1) for x, z in ((-1.35, 1.7), (1.35, 1.7), (-17.9, 1.6))]
ROUND = [(s * x, s * z, size * .8) for s in (-1, 1) for x, z, size, *_ in ROCKS] + POSTS


def bent(x, z):
    """The way along the stream and across it at a place, in metres, as the water goes around
    the rocks: a flow around cylinders, and around their mirror images behind the banks."""
    at = complex(x, z)
    out = at
    for a, b, r in ROUND:
        for c in (complex(a, b), complex(a, math.copysign(5.4, b) - b)):
            d = at - c
            if abs(d) < .6 * r:
                d = d / max(abs(d), 1e-6) * .6 * r
            out += r * r / d
    return out.real, out.imag


def water_marks(x, z):
    """What ink_river.gdshader wants to know: foam, bank and darkness, from 0 to 1."""
    foam = .9 * math.exp(-max(0, x + X - .7) / 1.1) * (1 - .8 * soft(1.7, 2.6, abs(z + .6)))
    for a, b, r in ROUND:
        dx, dz = x - a, z - b
        d = math.hypot(dx, dz)
        foam += .75 * math.exp(-max(0, d - r) / .10) * (1.0 if r > .3 else .6)
        if dx > 0:  # The wake: two lines that open, and calm water between them.
            foam += .62 * math.exp(-dx / (4.5 * r + .3)) * math.exp(-((abs(dz) - r * (.95 + .22 * dx)) / (.10 + .05 * dx)) ** 2)
    edge = abs(z) / 2.69
    foam += .55 * soft(.955, .995, edge)
    dark = soft(X - .2, X + 1.2, x)
    return foam, soft(.62, 1.0, edge), dark


def soft(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def marks(values):
    """The shader gets colours linear, so they are bent the other way first."""
    return [float(np.clip(12.92 * v if v <= .0031308 else 1.055 * v ** (1 / 2.4) - .055, 0, 1)) for v in np.clip(values, 0, 1)]


def water(m):
    xs, zs = np.linspace(-X, X + 1.6, 285), np.linspace(-2.72, 2.72, 41)
    spot = {(i, j): ((x, WATER, z), bent(x, z), marks(water_marks(x, z))) for i, x in enumerate(xs) for j, z in enumerate(zs)}
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            if xs[i] > X and not GAP[0] - .15 < zs[j] < GAP[1]:
                continue
            four = [spot[q] for q in ((i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j))]
            m.face([q[0] for q in four], "ink_stream", [q[2] for q in four], uvs=[q[1] for q in four])
k.look(water, once=True)


def fall(m):
    """From the hole over the sill and down."""
    line = [(-X - 1.5, 2.28), (-X - .2, 2.27), (-X + .28, 2.24)] + [(-X + .30 + .34 * t, 2.22 - (2.22 - WATER + .03) * t * t) for t in np.linspace(.08, 1, 12)]
    a, b = -GAP[1] + .02, -GAP[0] - .02
    zs = np.linspace(a, b, 13)
    run = 0.0
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        go = math.hypot(x1 - x0, y1 - y0)
        for z0, z1 in zip(zs, zs[1:]):
            sway = lambda z, x: x + (.05 * math.sin(z * 5.1) + .03 * math.sin(z * 11)) * soft(2.2, 1.2, y0 if x == x0 else y1)
            put = lambda z, y, u: marks((.25 + .55 * soft(.8, -.1, y) + .3 * soft(.25, 0, min(z - a, b - z)), 0, soft(-X + .0, -X - 1.2, x0)))
            m.face([(sway(z0, x0), y0, z0), (sway(z0, x1), y1, z0), (sway(z1, x1), y1, z1), (sway(z1, x0), y0, z1)], "ink_fall",
                   [put(z0, y0, run), put(z0, y1, run), put(z1, y1, run), put(z1, y0, run)], uvs=[(run, z0), (run + go, z0), (run + go, z1), (run, z1)], flip=True)
        run += go
k.look(fall, once=True)
k.box(-X, -X + .3, 1.95, 2.2, -GAP[1] - .1, -GAP[0] + .1, S, once=True, skip="-x")

# --- The bridge ---
N, LONG, HIGH = 10, 7.6, 2.5
curve = lambda z: HIGH * (1 - (z / LONG) ** 2)
for i in range(N):
    a, b = LONG - i * LONG / N, LONG - (i + 1) * LONG / N
    y0, y1 = curve(a), curve(b)
    low0, low1 = max(0.0, y0 - .32), max(0.0, y1 - .32)
    if i == 0:
        y0 = 0.0
    points = [(x, y, z) for x in (-1.7, 1.7) for y, z in ((y0, a), (y1, b), (low0, a), (low1, b))]

    def deck(m, a=a, b=b, y0=y0, y1=y1, low0=low0, low1=low1):
        m.quad((-1.7, y0, a), (1.7, y0, a), (1.7, y1, b), (-1.7, y1, b), W, .95 + .1 * (i % 2))
        m.quad((1.7, low0, a), (-1.7, low0, a), (-1.7, low1, b), (1.7, low1, b), W, .8)
        m.lines = False
        for s in (-1, 1):
            m.face([(s * 1.7, low0, a), (s * 1.7, low1, b), (s * 1.7, y1, b), (s * 1.7, y0, a)], R, flip=s < 0)
        m.lines = True
    k.hull(points, deck)
    if i % 3 == 1:
        for x in (-1.6, 1.6):
            k.box(x - .08, x + .08, y1 - .05, y1 + .95, b - .08, b + .08, R)
for x in (-1.35, 1.35):  # Its feet stand in the stream.
    k.column(x, 1.7, .16, LOW - .05, curve(1.7) - .30, R, 8)
k.look(lambda m: [m.tube([(x, curve(z) + .92, z) for z in np.linspace(LONG * .86, 0, 9)], .06, R, sides=6, caps=False) for x in (-1.6, 1.6)])


# --- Rocks ---
def rock(x, z, size, high, seed, y=0.0, once=False):
    rng = np.random.default_rng(seed)
    q = rng.normal(size=(22, 3))
    q /= np.linalg.norm(q, axis=1, keepdims=True)
    q *= rng.uniform(.82, 1.0, (22, 1))
    q = np.round(np.stack([q[:, 0] * size, np.maximum(0, (q[:, 1] * .62 + .38)) * high, q[:, 2] * size * .8], axis=1), 3)
    hull = ConvexHull(q)

    def draw(m):
        m.lines = False
        middle = q.mean(0)
        for (a, b, c), plane in zip(hull.simplices, hull.equations):
            if plane[1] < -.9:
                continue
            tri = [q[a], q[b], q[c]]
            out = np.cross(tri[1] - tri[0], tri[2] - tri[0]) @ plane[:3] > 0
            m.face(tri, S, float(np.clip(.82 + .28 * plane[1], .5, 1.1)), flip=not out)
        m.lines = True
    k.hull([tuple(p) for p in q[hull.vertices]], draw, (x, y, z), once=once)
for args in ((-6.4, 4.6, 1.7, 2.1, 1), (-8.2, 5.4, 1.1, 1.2, 2), (5.6, 20.4, 1.5, 1.6, 3), (-12.6, 19.4, 1.9, 2.6, 4), (-10.6, 20.6, 1.0, 1.0, 5), (7.0, 4.1, 1.2, 1.3, 6), (18.6, 18.8, 1.6, 2.0, 7)):
    rock(*args)
for args in ROCKS:
    rock(*args, y=LOW - .05)
for args in ((-20.4, -2.5, .62, 1.0, 31), (-20.5, 1.35, .6, .85, 32)):  # At the foot of the fall.
    rock(*args, y=LOW - .05, once=True)
k.look(lambda m: m.quad((-16.4, .005, 22.6), (-8.4, .005, 22.6), (-8.4, .005, 16.6), (-16.4, .005, 16.6), "ink_raked"))


# --- A pavilion on the right: dark posts, and a roof that can be walked on ---
def roof(x0, x1, z0, z1, y, high, out, inset):
    """Four slopes up to a flat ridge, with eaves."""
    a = [(x0 - out, y, z0 - out), (x1 + out, y, z0 - out), (x1 + out, y, z1 + out), (x0 - out, y, z1 + out)]
    b = [(x0 + inset, y + high, z0 + inset), (x1 - inset, y + high, z0 + inset), (x1 - inset, y + high, z1 - inset), (x0 + inset, y + high, z1 - inset)]
    c = [(p[0], y - .22, p[2]) for p in a]

    def draw(m):
        for i in range(4):
            j = (i + 1) % 4
            m.face([a[j], a[i], b[i], b[j]], D)
            m.face([c[j], c[i], a[i], a[j]], W)
        m.face(b[::-1], D)
        m.face(c, W, .9)
    k.hull(a + b + c, draw)


k.box(8.6, 17.4, 0, .8, 5.0, 13.4, W, top=P)
k.ramp(13.0, 0, 14.9, 3.2, .8, 3.0, W, steps=.2)
k.ramp(7.4, 0, 9.2, 3.0, .8, 2.4, W, ry=-90, steps=.2)
for x in (9.2, 13.0, 16.8):
    for z in (5.6, 12.8):
        k.column(x, z, .2, .8, 4.6, R, 8)
roof(8.6, 17.4, 5.0, 13.4, 4.82, 1.9, 1.0, 2.6)
k.box(14.8, 15.0, .8, 3.6, 7.0, 11.4, "ink_door")
k.box(10.8, 12.4, .8, 1.4, 8.4, 9.8, D)

# --- A gallery along the left wall ---
G = 3.5
k.box(-X, -17.6, G - .3, G, 1.0, 15.0, W, skip="-x")
k.ramp(-19.3, 0, 19.6, 3.0, G, 9.2, W, steps=.25)
for z in (1.6, 6.0, 10.4, 14.6):
    k.column(-17.9, z, .16, LOW - .05 if z < BANK else 0, G - .3, D, 8)
for a, b in ((2.0, 6.2), (9.4, 13.6)):
    k.box(-17.75, -17.6, G, G + 1.0, a, b, R)
k.box(-X, -19.2, G, G + 1.3, 7.2, 7.6, "ink_door", skip="-x")

# --- Bamboo ---
rng = np.random.default_rng(3)
placed = []
while len(placed) < 22:
    x, z = rng.uniform(-15.6, -9.0), rng.uniform(7.0, 15.2)
    if all(math.hypot(x - a, z - b) > 1.25 for a, b in placed):
        placed.append((x, z))
for i, (x, z) in enumerate(placed):
    high, r = rng.uniform(7.5, 10.4), rng.uniform(.08, .12)

    def draw(m, high=high, r=r, i=i):
        m.cylinder(r, high, "ink_bamboo", .75 + .25 * ((i * 7) % 5) / 4, 7, top=r * .8)
        for y in np.arange(.5, high, .62):
            m.lathe([(r * 1.16, y - .015), (r * 1.16, y + .02)], D, 1, 7, caps=False)
        for j in range(4):
            with m.at(0, high * (.55 + .14 * j), 0, ry=i * 50 + j * 97):
                w = 1.25
                m.quad((-w, -w, .0), (w, -w, .0), (w, w * .8, .0), (-w, w * .8, .0), "ink_leaves", uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
    k.column(x, z, r, 0, high, "ink_bamboo", 7, top=r * .8, draw=draw)


# --- The red gate, and the tea house behind it ---
for x in (-3.3, 3.3):
    k.column(x, 17.4, .34, 0, 6.2, R, 10, top=.28)
    k.column(x, 17.4, .5, 0, .5, D, 10)
k.box(-4.0, 4.0, 4.6, 5.05, 17.2, 17.6, R)
k.prism([(-5.0, 6.45), (-4.2, 6.2), (4.2, 6.2), (5.0, 6.45), (5.3, 7.0), (-5.3, 7.0)], -.35, .35, D, (0, 0, 17.4))
k.box(-.3, .3, 5.05, 6.2, 17.28, 17.52, R)

k.box(-7.0, 7.0, 0, .6, 22.4, Z, W, top=P, skip="+z")
k.ramp(0, 0, 21.3, 4.0, .6, 2.2, W, steps=.2)
k.wall((-6.4, 23.6), (6.4, 23.6), 3.8, .16, "ink_door", [(6.4, 3.6, 2.9, "flat")], y0=.6)
k.wall((6.3, 23.6), (6.3, Z), 3.8, .16, "ink_door", [(2.2, 1.8, 2.9, "flat")], y0=.6)
k.wall((-6.3, 23.6), (-6.3, Z), 3.8, .16, "ink_door", [(2.2, 1.8, 2.9, "flat")], y0=.6)
for x in (-6.6, -2.0, 2.0, 6.6):
    k.column(x, 23.0, .15, .6, 3.8, D, 8)
roof(-6.8, 6.8, 23.2, Z + 2.2, 4.0, 2.2, .9, 2.4)
k.look(lambda m: m.quad((1.6, .9, Z - .02), (-1.6, .9, Z - .02), (-1.6, 3.9, Z - .02), (1.6, 3.9, Z - .02), "ink_circle", uvs=[(0, 1), (1, 1), (1, 0), (0, 0)]))


# --- Trees with red blossoms ---
def tree(x, z, high, seed):
    rng = np.random.default_rng(seed)

    def draw(m):
        m.lines = False
        trunk = [(0, 0, 0), (.1, high * .25, .05), (-.15, high * .5, 0), (.12, high * .72, .1)]
        m.tube(trunk, .24, D, .8, 7)
        for i in range(7):
            a = i * 2.4 + seed
            foot = np.array(trunk[2 if i < 3 else 3], float)
            tip = foot + vec(math.cos(a) * rng.uniform(1.0, 1.9), rng.uniform(.5, 1.5), math.sin(a) * rng.uniform(1.0, 1.9))
            m.tube([foot, (foot + tip) / 2 + vec(0, .25, 0), tip], .07, D, .8, 5)
            for j in range(2):
                with m.at(*((foot + tip * 2) / 3 if j else tip), ry=rng.uniform(0, 360)):
                    w = rng.uniform(.8, 1.3)
                    m.quad((-w, -w, 0), (w, -w, 0), (w, w, 0), (-w, w, 0), "ink_blossoms", uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
        m.lines = True
    k.hull([(dx, y, dz) for dx in (-.2, .2) for dz in (-.2, .2) for y in (0, high * .6)], draw, (x, 0, z))
tree(9.6, 17.6, 5.2, 1)
tree(-14.6, 24.4, 5.6, 2)
tree(19.5, 3.75, 4.6, 3)
# Stone lanterns.
for x, z in ((3.4, 9.4), (-3.4, 12.6), (-7.6, 16.4)):
    k.column(x, z, .22, 0, 1.0, S, 6)
    k.box(x - .36, x + .36, 1.0, 1.5, z - .36, z + .36, P)
    k.column(x, z, .6, 1.5, 1.95, D, 6, top=.12)
# The wave to run up, and low walls.
k.launch_ramp(14.6, 21.4, 90, D, 3.0, 3.0, trim=P)
k.box(-4.4, -1.0, 0, 1.2, 13.8, 14.2, P, top=D)
k.box(4.4, 7.4, 0, 1.2, 14.8, 15.2, P, top=D)
for x, y, z in ((6.0, 12.5, 15.0), (-9.0, 14.0, 3.0)):
    k.box(x - 1, x + 1, y, y + .5, z - 1, z + 1, D)

import inkwash_skyline
inkwash_skyline.build()
# Nobody gets onto the walls: from their eaves up the air is solid for players.
k.more_nodes = f'\n[node name="SkyEaves" type="StaticBody3D" parent="."]\nposition = Vector3(0, {TOP + .06:g}, 0)\nscript = ExtResource("sky")\nhalf_size = Vector2({X - .35:g}, {Z - .35:g})\n'
k.more_nodes += f'\n[node name="RiverSound" type="AudioStreamPlayer3D" parent="."]\nscript = ExtResource("river_sound")\nfrom = Vector3({-X + .5:g}, 0.3, 0)\nto = Vector3({X:g}, 0.3, 0)\n'
k.write(start=(0, 0, 19.4), spawns=[(-18.6, 0, 26), (17.6, 0, 25.4), (-4.6, .6, 26), (4.6, 0, 11.6), (-19, G, 11), (19.4, 0, 14), (-6.2, 0, 9.4)],
        home=[(-10, 0, 26), (10, 0, 26), (-4.6, .6, 26), (4.6, .6, 26)], hills=[(0, HIGH, 0), (13, .8, 10.4), (-13, .8, -10.4), (0, 0, 14.4), (0, 0, -14.4)],
        flag=(0, .6, 25.4), half=(X + 1, Z + 1), looks=("inkwash_skyline",), targets=[((0, .01, 12.0), 1, ""), ((3.0, .01, 8), 1, "strafes = true\n"), ((0, HIGH + .01, 0), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
# The stream is heard.
scene = os.path.join(ROOT, "world", "inkwash.tscn")
text = open(scene).read().replace('\n[node name="Inkwash"', '[ext_resource type="Script" path="res://world/river_sound.gd" id="river_sound"]\n\n[node name="Inkwash"', 1)
open(scene, "w", newline="\n").write(text)
