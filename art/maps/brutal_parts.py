"""Small things on the concrete of Brutal: what rain, people and builders left there.

Nothing here is solid, so it lies within a few centimetres of something that is. Flat
things on a wall are drawn in its XY plane and face +Z: use onto() to get there.
"""
from concrete import *

FLOOR, CEILING = turn((1, 0, 0), -90), turn((1, 0, 0), 90)


@contextmanager
def onto(m, side, at, y=0.0):
    """The plane of a wall that faces this way. X then runs to the right, and is the
    map's own x or z, or its negative, as in mass()."""
    p, ry = {"+x": ((at, y, 0), 90), "-x": ((at, y, 0), -90), "+z": ((0, y, at), 0), "-z": ((0, y, at), 180)}[side]
    with m.at(*p, ry=ry):
        yield {"+x": -1, "-x": 1, "+z": 1, "-z": -1}[side]


def blob(r, n, rough=.25):
    """A ragged round outline with the radius 1."""
    turns = [2 * math.pi * (i + r.uniform(-.3, .3)) / n for i in range(n)]
    return [(math.cos(t) * s, math.sin(t) * s) for t, s in ((t, r.uniform(1 - rough, 1 + rough)) for t in turns)]


def spall(m, x, y, w, h, bars=1, lying=False, z=.004):
    """Where concrete broke away. It is flat, but shaded like a hollow: from above dark,
    at its lower rim light, with the steel rods that burst it."""
    r = dice(m, f"spall{x:.2f}{y:.2f}")
    with m.small():
        rim = blob(r, 13, .22)
        rings = [(1.0, 1.0, .2), (.9, .8, 1.0), (.72, .82, .45), (.0, .92, 0)]
        for (s0, c0, t0), (s1, c1, t1) in zip(rings, rings[1:]):
            for (ax, ay), (bx, by) in zip(rim, rim[1:] + rim[:1]):
                pts = [(ax * s0, ay * s0), (bx * s0, by * s0), (bx * s1, by * s1), (ax * s1, ay * s1)]
                tone = lambda c, v: np.clip(np.full(3, c * (1 - .22 * v)), 0, 1)
                colors = [tone(c0, ay), tone(c0, by), tone(c1, by), tone(c1, ay)]
                normals = [(-ax * t0, -ay * t0, 1), (-bx * t0, -by * t0, 1), (-bx * t1, -by * t1, 1), (-ax * t1, -ay * t1, 1)]
                keep = [0, 1, 2, 3] if s1 else [0, 1, 2]
                m.face([(x + pts[q][0] * w / 2, y + pts[q][1] * h / 2, z + .001 * (1 - s0)) for q in keep], "raw_concrete", [colors[q] for q in keep], normals=[normals[q] for q in keep])
        for i in range(bars):
            t = (i + .5) / bars * 2 - 1
            t = t * .6 + r.uniform(-.1, .1)
            half = math.sqrt(1 - t * t) * .8
            a, b = ((-half, t), (half, t + r.uniform(-.06, .06))) if lying else ((t, -half), (t + r.uniform(-.06, .06), half))
            m.tube([(x + a[0] * w / 2, y + a[1] * h / 2, z + .003), (x + b[0] * w / 2, y + b[1] * h / 2, z + .003)], .0075, "rust", .9, 5, caps=False)


def crack(m, x, y, long, way=0.0, mat="dark_concrete", z=.003, wide=.007, seed=0):
    """A thin dark line that wanders, and forks now and then. way in degrees from +X."""
    r = dice(m, f"crack{x:.2f}{y:.2f}{seed}")
    with m.small():
        p, t, left = vec(x, y), math.radians(way), long
        while left > 0:
            step, t2 = r.uniform(.08, .22), t + r.uniform(-.55, .55)
            q = p + vec(math.cos(t2), math.sin(t2)) * step
            n = vec(-math.sin(t2), math.cos(t2)) / 2
            w0, w1 = (max(.0025, wide * min(1, s / long * 1.6)) for s in (left, left - step))
            m.face([(*(p - n * w0), z), (*(q - n * w1), z), (*(q + n * w1), z), (*(p + n * w0), z)], mat, .34)
            if r.random() < .16 and left > .5 and seed < 2:
                crack(m, *q, left * .45, math.degrees(t2) + r.choice((-50, 50)), mat, z, wide * .7, seed + 1)
            p, left = q, left - step
            t += r.uniform(-.2, .2)


def bolt(m, x, y, z=0.0, size=.011):
    with m.at(x, y, z, basis=CEILING):
        with m.at(0, 0, 0, basis=turn((1, 0, 0), 0)):
            m.lathe([(size, 0), (size, size * .8), (0, size)], "steel", 1.0, 6, smooth=False, caps=False)


def downpipe(m, x, y0, y1, mat="steel", r=.045, out=.03):
    """A rain pipe on a wall, half sunk in, with sleeves and clamps."""
    with m.thin():
        m.tube([(x, y0 + .12, out), (x, y1, out)], r, mat, .95, 10, caps=False)
    with m.small():
        m.tube([(x, y0 + .2, out), (x, y0 + .1, out + .005), (x, y0 + .03, out + .03)], r * 1.12, mat, .85, 10)
        for y in np.arange(y0 + .9, y1 - .1, 1.9):
            m.tube([(x, y, out), (x, y + .09, out)], r * 1.16, mat, .85, 10)
            with m.at(x, y + .5, 0):
                m.box((.17, .035, .014), "steel", .9, skip="-z")
                m.tube([(0, 0, out), (0, .035, out)], r * 1.12, "steel", .8, 10)
            for s in (-1, 1):
                bolt(m, x + s * .07, y + .5175, .014, .009)


def conduit(m, points, r=.011, boxes=(0, -1), mat="steel"):
    """A thin pipe for wires along (x, y) points of a wall, with clips and flat boxes."""
    with m.small():
        pts = [(x, y, r) for x, y in points]
        for a, b in zip(pts, pts[1:]):
            m.tube([a, b], r, mat, 1.0, 6, caps=False)
            long = math.dist(a, b)
            for t in np.arange(.4, long - .1, .9):
                x, y = (a[i] + (b[i] - a[i]) * t / long for i in (0, 1))
                flat = abs(a[1] - b[1]) > abs(a[0] - b[0])
                with m.at(x, y - .01, .004):
                    m.box((.06, .02, .022) if flat else (.02, .05, .022), mat, .8, skip="-z")
        for i in boxes:
            with m.at(pts[i][0], pts[i][1] - .055, .02):
                m.box((.11, .11, .04), mat, 1.0, .006, skip="-z")
                with m.at(0, .012, .02):
                    m.box((.085, .085, .004), mat, .8, skip="-z")


def joint_cover(m, x, y0, y1):
    """A steel strip over the gap between two sections of a building."""
    with m.thin():
        with m.at(x, y0, .006):
            m.box((.075, y1 - y0, .012), "steel", .95, .004, skip="-z-y+y")
    with m.small():
        for y in np.arange(y0 + .25, min(y1, 6.0), .55):
            for s in (-1, 1):
                bolt(m, x + s * .024, y, .012, .007)


def cabinet(m, x, y, w=.55, h=.8, louvred=True):
    """A flat steel box on a wall, with a door, hinges and a lock."""
    with m.small():
        with m.at(x, y, .025):
            m.box((w, h, .05), "steel", 1.0, .006, skip="-z")
            with m.at(0, .02, .025):
                m.box((w - .05, h - .04, .008), "steel", .85, .003, skip="-z")
                for q in (.12, h - .22):
                    with m.at(-w / 2 + .03, q, .008):
                        m.cylinder(.008, .07, "steel", 1.0, 6)
                with m.at(w / 2 - .07, h / 2 - .04, .008):
                    m.box((.03, .08, .012), "dark_concrete", .6, .003, skip="-z")
                if louvred:
                    for q in range(5):
                        m.quad((-w * .28, .07 + q * .03, .02), (w * .28, .07 + q * .03, .02), (w * .28, .09 + q * .03, .009), (-w * .28, .09 + q * .03, .009), "steel", .7)
                m.quad((-.05, h - .2, .0095), (.05, h - .2, .0095), (0, h - .11, .0095), (0, h - .11, .0095), "paint_yellow", 1.0)


def sign(m, x, y, kind="up", size=.42):
    """An enamel plate with an arrow or steps, for people who are lost. Same for both ends."""
    s = size
    with m.small():
        with m.at(x, y, .008):
            m.box((s, s, .012), "paint_yellow", .95, .004, skip="-z")
            for a in (-1, 1):
                for b in (.06, .94):
                    bolt(m, a * s * .44, b * s, .006, .008)
        z, flat = .0165, lambda pts: m.face([(x + a * s, y + b * s, z) for a, b in pts], "dark_concrete", .35)
        if kind == "up":
            flat([(-.06, .15), (.06, .15), (.06, .55), (-.06, .55)])
            flat([(-.24, .52), (.24, .52), (0, .84)])
        elif kind == "side":
            flat([(-.32, .44), (.1, .44), (.1, .56), (-.32, .56)])
            flat([(.08, .28), (.34, .5), (.08, .72)])
        else:
            for i in range(4):
                flat([(-.32 + .16 * i, .2), (-.16 + .16 * i, .2), (-.16 + .16 * i, .34 + .13 * i), (-.32 + .16 * i, .34 + .13 * i)])


def cable_tray(m, a, b, y, wide=.28, count=5):
    """Under a ceiling at the height y, from (x, z) to (x, z): steel with cables in it."""
    a, b = vec(a[0], y, a[1]), vec(b[0], y, b[1])
    way = unit(b - a)
    side = np.cross(way, UP)
    r = dice(m, f"tray{a}")
    with m.small():
        for s in (-1, 1):
            m.beam(a + side * s * wide / 2 - UP * .075, b + side * s * wide / 2 - UP * .075, .008, .05, "steel", .95)
        for t in np.arange(.15, math.dist(a, b), .3):
            p = a + way * t - UP * .095
            m.beam(p - side * wide / 2, p + side * wide / 2, .03, .008, "steel", .9)
        for t in np.arange(.5, math.dist(a, b), 1.6):
            for s in (-1, 1):
                p = a + way * t + side * s * (wide / 2 + .012)
                m.beam(p - UP * .1, p, .02, .012, "steel", .8, up=way)
        for i in range(count):
            q = side * ((i + .5) / count - .5) * (wide - .03) - UP * .078
            # A little slack between the rungs.
            line = [a + way * t + q + UP * r.uniform(0, .012) for t in np.linspace(0, math.dist(a, b), max(2, round(math.dist(a, b) / 1.2)))]
            m.tube(line, r.uniform(.009, .016), r.choice(("dark_concrete", "dark_concrete", "rust")), r.uniform(.35, .7), 6, caps=False)


def ceiling_pipe(m, a, b, y, r=.035, mat="rust", heads=0):
    """A pipe under a ceiling, in rings. heads: metres between sprinklers."""
    a, b = vec(a[0], y - r - .03, a[1]), vec(b[0], y - r - .03, b[1])
    way, long = unit(b - a), math.dist(a, b)
    with m.small():
        m.tube([a, b], r, mat, .9, 8)
        for t in np.arange(.4, long, 1.9):
            p = a + way * t
            m.tube([p, p + way * .025], r * 1.25, "steel", .85, 8)
            m.beam(p + UP * r, p + UP * (r + .03), .02, .02, "steel", .8, up=way)
            m.tube([p + way * .7, p + way * .76], r * 1.2, mat, .8, 8)
        if heads:
            for t in np.arange(heads / 2, long, heads):
                with m.at(*(a + way * t - UP * (r + .05))):
                    m.lathe([(.022, 0), (.006, .008), (.01, .02), (.01, .055)], "steel", 1.0, 8, smooth=False, caps=False)


def drip_groove(m, x0, x1, y, z0, z1, gap=.09, sides="-x+x-z+z"):
    """The groove under the rim of a ledge at the height y that makes water fall. Shaded
    like a hollow."""
    lines = {"-x": ((x0 + gap, z0 + gap), (x0 + gap, z1 - gap), (1, 0)), "+x": ((x1 - gap, z0 + gap), (x1 - gap, z1 - gap), (1, 0)),
             "-z": ((x0 + gap, z0 + gap), (x1 - gap, z0 + gap), (0, 1)), "+z": ((x0 + gap, z1 - gap), (x1 - gap, z1 - gap), (0, 1))}
    with m.thin():
        for name, (a, b, (ox, oz)) in lines.items():
            if name not in sides:
                continue
            for s, tone in ((-1, .30), (1, .5)):
                pts = [(a[0], y - .003, a[1]), (b[0], y - .003, b[1]), (b[0] + ox * .014 * s, y - .003, b[1] + oz * .014 * s), (a[0] + ox * .014 * s, y - .003, a[1] + oz * .014 * s)]
                n = np.cross(vec(*pts[1]) - vec(*pts[0]), vec(*pts[2]) - vec(*pts[0]))
                m.face(pts, "raw_concrete", tone, normals=[(-ox * s * .8, -1, -oz * s * .8)] * 4 if n[1] < 0 else [(-ox * s * .8, -1, -oz * s * .8)] * 4, flip=n[1] > 0)


def slats(m, x0, x1, y, z0, z1):
    """Boards to sit on, screwed to a block of concrete."""
    along_x = x1 - x0 > z1 - z0
    lo, hi, a, b = (z0, z1, x0, x1) if along_x else (x0, x1, z0, z1)
    n = round((hi - lo) / .1)
    r = dice(m, f"slats{x0}{z0}")
    with m.small():
        for i in range(n):
            q, tone = lo + (hi - lo) * (i + .5) / n, r.uniform(.7, 1)
            p = [(a, y + .012, q), (b, y + .012, q)] if along_x else [(q, y + .012, a), (q, y + .012, b)]
            m.beam(*p, (hi - lo) / n - .014, .026, "timber", tone, bevel=.005)


# --- On the floor. These are drawn at the height 0 of where m is ---

def gully(m, x, z, size=.42, ry=0):
    """A small drain with bars in a steel frame."""
    with m.small(), m.at(x, 0, z, ry=ry):
        s = size / 2
        m.quad((-s, .0035, s), (s, .0035, s), (s, .0035, -s), (-s, .0035, -s), "void")
        for a, b in (((-s, -s), (s, -s)), ((s, -s), (s, s)), ((s, s), (-s, s)), ((-s, s), (-s, -s))):
            m.beam((a[0], .004, a[1]), (b[0], .004, b[1]), .045, .016, "steel", .9)
        for q in np.linspace(-s, s, 9)[1:-1]:
            m.beam((-s, .004, q), (s, .004, q), .02, .012, "steel", .95)


def manhole(m, x, z, r=.34):
    with m.small(), m.at(x, 0, z):
        m.lathe([(r + .06, 0), (r + .055, .007), (r + .01, .007), (r + .004, .001), (r - .004, .001), (r - .01, .007), (0, .007)], "rust", .55, 24, smooth=False, caps=False)
        for i in range(-3, 4):
            half = math.sqrt(max(0, (r - .05) ** 2 - (i * .09) ** 2))
            m.beam((-half, .008, i * .09), (half, .008, i * .09), .035, .008, "rust", .75)
        for s in (-1, 1):
            m.quad((s * (r - .07) - .02, .0125, .02), (s * (r - .07) + .02, .0125, .02), (s * (r - .07) + .02, .0125, -.02), (s * (r - .07) - .02, .0125, -.02), "void")


def tuft(m, x, z, h=.12, blades=7, y=0.0):
    """Grass out of a gap."""
    r = dice(m, f"tuft{x:.2f}{z:.2f}")
    with m.small(), m.at(x, y, z):
        for _ in range(blades):
            with m.at(r.uniform(-.05, .05), 0, r.uniform(-.05, .05), ry=r.uniform(0, 360)):
                blade(m, r.uniform(.004, .008), h * r.uniform(.5, 1.2), h * r.uniform(.3, .9), r.uniform(.6, 1))


def blade(m, w, h, lean, tone, mat="grass"):
    """A leaf that bends over under its own weight."""
    pts = [(0, 0, 1), (h * .6, lean * .28, .9), (h * .95, lean * .68, .6), (h * .93, lean, 0)]
    for (ya, za, a), (yb, zb, b) in zip(pts, pts[1:]):
        for flip in (False, True):
            m.face([(-w * a, ya, za), (w * a, ya, za), (w * b, yb, zb), (-w * b, yb, zb)], mat, [np.full(3, tone * c) for c in (.45 + .55 * ya / h, .45 + .55 * ya / h, .45 + .55 * yb / h, .45 + .55 * yb / h)],
                   normals=[(0, .8, .5)] * 4, flip=flip)


def moss(m, x, z, w, d, y=.004):
    """A flat cushion of moss, ragged at its rim."""
    r = dice(m, f"moss{x:.2f}{z:.2f}")
    with m.small():
        for _ in range(5):
            cx, cz, s = x + r.uniform(-.5, .5) * w, z + r.uniform(-.5, .5) * d, r.uniform(.25, .6)
            rim = [(cx + a * w * s / 2, cz + b * d * s / 2) for a, b in blob(r, 9, .45)]
            tone = r.uniform(.45, .8)
            for a, b in zip(rim, rim[1:] + rim[:1]):
                m.face([(cx, y + .007, cz), (a[0], y, a[1]), (b[0], y, b[1])], "leaves", [np.full(3, tone), np.full(3, tone * .6), np.full(3, tone * .6)], flip=True)


def litter(m, x, z, spread, count, y=.005):
    """Dry leaves that the wind left."""
    r = dice(m, f"litter{x:.2f}{z:.2f}")
    with m.small():
        for _ in range(count):
            with m.at(x + r.gauss(0, spread), y + r.uniform(0, .006), z + r.gauss(0, spread), ry=r.uniform(0, 360), basis=turn((1, 0, .4), r.uniform(-14, 14))):
                s = r.uniform(.02, .045)
                for flip in (False, True):
                    m.face([(-s, 0, 0), (0, .004, s * .55), (s, 0, 0), (0, .004, -s * .55)], r.choice(("rust", "rust", "leaves")), r.uniform(.5, 1), flip=flip)


# --- Plants ---

def fern(m, x, y, z, size, leaves=13):
    r = dice(m, f"fern{x:.2f}{z:.2f}")
    with m.thin(), m.at(x, y, z):
        for i in range(leaves):
            with m.at(ry=360 * i / leaves + r.uniform(-14, 14)):
                blade(m, size * r.uniform(.045, .07), size * r.uniform(.6, 1.0), size * r.uniform(.35, .9), r.uniform(.8, 1))


def shrub(m, x, y, z, rx, h, rz, count=120):
    """Small leaves around an egg, shaded as one round thing."""
    r = dice(m, f"shrub{x:.2f}{z:.2f}")
    with m.thin(), m.at(x, y, z):
        for _ in range(count):
            a, up = r.uniform(0, 2 * math.pi), r.uniform(-.55, 1)
            n = vec(math.cos(a) * math.sqrt(1 - up * up), up, math.sin(a) * math.sqrt(1 - up * up))
            deep = r.uniform(.68, 1.05)
            p = n * vec(rx, h / 2, rz) * deep + UP * h * .45
            t = unit(np.cross(n, vec(r.uniform(-1, 1), r.uniform(-.3, 1), r.uniform(-1, 1))))
            b = unit(np.cross(n, t) + n * r.uniform(-.5, .5))
            long, wide = r.uniform(.05, .085), r.uniform(.022, .036)
            tone = max(.35, (.8 + .3 * up) * r.uniform(.8, 1.2) * (.5 + .5 * (deep - .68) / .37))
            pts = [p - b * long, p + t * wide, p + b * long, p - t * wide]
            for flip in (False, True):
                m.face(pts, "leaves", min(1, tone), normals=[n] * 4, flip=flip)


def ivy(m, x, y, long, seed=0):
    """Hangs down a wall from (x, y)."""
    r = dice(m, f"ivy{x:.2f}{y:.2f}{seed}")
    with m.small():
        p, t = vec(x, y), 0.0
        while p[1] > y - long:
            q = p + vec(math.sin(t) * .07, -.07)
            m.beam((*p, .012), (*q, .012), .006, .006, "grass", .4)
            for s in (-1, 1):
                if r.random() < .95:
                    size, turn_ = r.uniform(.03, .055), r.uniform(-.5, .5)
                    c, d = vec(s * math.cos(turn_), math.sin(turn_) - .5), vec(.5, s * .9) * .5
                    a = q + c * .008
                    z = r.uniform(.016, .035)
                    m.face([(*a, z), (*(a + c * size - d * size), z + .006), (*(a + c * size * 2.1), z), (*(a + c * size + d * size), z + .006)], "leaves", r.uniform(.7, 1), normals=[(c[0] * .4, .5, 1)] * 4, flip=np.cross(c, d) < 0)
            p, t = q, t * .8 + r.uniform(-.5, .5)


def bed(m, x0, x1, z0, z1, y, tall=.8):
    """A trough full of plants: shrubs, ferns and long grass, with earth between them."""
    r = dice(m, f"bed{x0:.2f}{z0:.2f}")
    long_x = x1 - x0 > z1 - z0
    length, wide = (x1 - x0, z1 - z0) if long_x else (z1 - z0, x1 - x0)
    at, kind = .0, r.randrange(3)
    while at < length - .2:
        size = min(r.uniform(.42, .62), length - at)
        u, v = at + size / 2, wide / 2 + r.uniform(-.08, .08)
        x, z = (x0 + u, z0 + v) if long_x else (x0 + v, z0 + u)
        if kind == 0:
            rx, rz = (size * .55, wide * .46) if long_x else (wide * .46, size * .55)
            shrub(m, x, y, z, rx, tall * r.uniform(.7, .95), rz, round(170 * size * wide / .35))
        else:
            for s in (-1, 1) if wide > .5 else (0,):
                away = s * wide * .22
                fern(m, x + (0 if long_x else away), y, z + (away if long_x else 0), tall * r.uniform(.8, 1.1) * (1 if kind == 1 else .8), 13 if kind == 1 else 20)
        at, kind = at + size * .9, (kind + r.choice((1, 2))) % 3
