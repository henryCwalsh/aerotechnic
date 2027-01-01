"""The map Inkwash: a garden inside an ink painting. Rice paper, grey washes, black strokes of
the brush along every edge, and one red. Needs scipy for the rocks.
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
material("ink_stream", "ink", GRAIN, paper="#7f8898", wash="#3a4256", stain=0.8, foot=0.0)
material("ink_line", "brush", GRAIN)
material("ink_hills", "ink", {**GRAIN, "art": "models/maps/textures/ink_hills.png"}, drawn=True, foot=0.0, stain=0.05)
for one in ("leaves", "blossoms", "circle"):
    material("ink_" + one, "ink", {**GRAIN, "art": f"models/maps/textures/ink_{one}.png"}, drawn=True, cut_out=True, foot=0.0, stain=0.0)
mood("inkwash", exposure=1.0, zenith="#d9d4c6", horizon="#efe8d8", below="#cfc8b8", haze=0.6, clouds=0.35, cloud_color="#c4c1ba", sun_glow="#e84a34", sun_glow_strength=0.0, sun_size=3.4,
     sun_side=-80.0, sun_height=27.0, sun_color="#fff2e4", sun_energy=1.35, sky_light=0.8, fog=0.14, fog_color="#e9e2d2", lamp_color="#fff0d8", lamp_energy=3.0, lamp_bars=False,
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


NO_LINES = {"ink_line", "ink_leaves", "ink_blossoms", "ink_circle", "ink_hills", "ink_ground", "ink_raked", "ink_stream", "ink_bamboo"}
k = Stage("Inkwash", sounds=dict.fromkeys(("ink_wood", "ink_dark", "ink_red", "ink_bamboo"), "Color(0.72, 0.62, 0.48, 1)"))
k.m = k.model = Drawn((24.0, 24.0))
P, F, W, D, R, S = "ink_paper", "ink_ground", "ink_wood", "ink_dark", "ink_red", "ink_rock"
X, Z, TOP = 21.0, 28.0, 11.0
k.shell(X, Z, TOP, P, floor=F)


def hills(m):
    e = .006
    for a, b, u0, u1 in (((X - e, Z), (X - e, -Z), 0, 1.0), ((X, Z - e), (-X, Z - e), .35, 1.1)):
        m.quad((a[0], 0, a[1]), (b[0], 0, b[1]), (b[0], TOP, b[1]), (a[0], TOP, a[1]), "ink_hills", uvs=[(u0, 1), (u1, 1), (u1, 0), (u0, 0)])
k.look(hills)


def cap(m):
    """The wall ends in a row of dark tiles."""
    with m.at(X - .2, TOP - .3, 0):
        m.box((.5, .34, 2 * Z), D, skip="-z+z")
    with m.at(0, TOP - .3, Z - .2):
        m.box((2 * X, .34, .5), D, skip="-x+x")
k.look(cap)

# --- The stream, from one side to the other, and the bridge over it ---
k.look(lambda m: m.quad((-X, .006, 2.6), (X, .006, 2.6), (X, .006, 0), (-X, .006, 0), "ink_stream"))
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
k.look(lambda m: [m.tube([(x, curve(z) + .92, z) for z in np.linspace(LONG * .86, 0, 9)], .06, R, sides=6, caps=False) for x in (-1.6, 1.6)])


# --- Rocks ---
def rock(x, z, size, high, seed):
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
    k.hull([tuple(p) for p in q[hull.vertices]], draw, (x, 0, z))
for args in ((-6.4, 4.6, 1.7, 2.1, 1), (-8.2, 5.4, 1.1, 1.2, 2), (5.6, 20.4, 1.5, 1.6, 3), (-12.6, 19.4, 1.9, 2.6, 4), (-10.6, 20.6, 1.0, 1.0, 5), (7.0, 3.8, 1.2, 1.3, 6), (18.6, 18.8, 1.6, 2.0, 7)):
    rock(*args)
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
    k.column(-17.9, z, .16, 0, G - .3, D, 8)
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
tree(18.4, 2.2, 4.6, 3)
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

k.write(start=(0, 0, 19.4), spawns=[(-18.6, 0, 26), (17.6, 0, 25.4), (-4.6, .6, 26), (4.6, 0, 11.6), (-19, G, 11), (19.4, 0, 14), (-6.2, 0, 9.4)],
        home=[(-10, 0, 26), (10, 0, 26), (-4.6, .6, 26), (4.6, .6, 26)], hills=[(0, HIGH, 0), (13, .8, 10.4), (-13, .8, -10.4), (0, 0, 14.4), (0, 0, -14.4)],
        flag=(0, .6, 25.4), half=(X + 1, Z + 1), targets=[((0, .01, 12.0), 1, ""), ((3.0, .01, 8), 1, "strafes = true\n"), ((0, HIGH + .01, 0), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
