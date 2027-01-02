"""What the temples of Monolith are made of: fluted columns, entablatures, gables, arches,
jars, fires and trees. Parts that only draw take a Model first. Parts that are solid as
well take the Stage first. Their front is towards their own +Z.
"""
from stage import *

QUARTZ, BLOCKS, SMOKE, GOLD, BRONZE = "mono_quartz", "mono_blocks", "mono_smoke", "mono_gold", "mono_bronze"
# Jasper at red's end, and lapis at blue's.
TEAM, BAND, LAUREL = "mono_red", "mono_band_red", "mono_laurel_red"
SWAP = {"mono_red": "mono_blue", "mono_band_red": "mono_band_blue", "mono_laurel_red": "mono_laurel_blue"}
KEY, TILE_RED, CLAY, INK = "mono_key", "mono_tile", "mono_clay", "mono_ink"
LEAF, OLIVE, BLOOM, BARK, CRYSTAL, FLAME = "mono_leaf", "mono_olive", "mono_bloom", "mono_bark", "mono_crystal", "mono_flame"
PATTERNED = {BAND, LAUREL, KEY, FLAME, "mono_band_clay", "mono_star"}


class Stone(Model):
    """Only patterns and fire look at the UVs. Without them, faces share their corners and
    the file is a third smaller."""

    def face(self, points, mat, color=1.0, grain=None, normals=None, uvs=None, flip=False):
        points = list(points)
        super().face(points, mat, color, None, normals, uvs if mat in PATTERNED else [(0, 0)] * len(points), flip)


class Sanctuary(Stage):
    def __init__(self, name, **more):
        super().__init__(name, **more)
        self.m = self.model = Stone((24.0, 24.0))


def ring(r, count, start=0.0):
    return [(r * math.sin(a), r * math.cos(a)) for a in (start + 2 * math.pi * i / count for i in range(count))]


# --- Columns ---

def fluted(m, r0, r1, y0, y1, mat=QUARTZ, flutes=20, parts=3, rows=5, deep=.085):
    """A shaft that swells a little on its way up. Only the flutes are hollow: their edges
    lie on the round solid."""
    spots = []
    for i in range(flutes):
        for j in range(parts):
            spots.append((i, j / parts, (j + 1) / parts))
    cut = lambda u: 4 * u * (1 - u) * deep
    size = lambda t: (r0 + (r1 - r0) * t) * (1 + .022 * math.sin(math.pi * t ** .85))
    one = 2 * math.pi / flutes

    def point(i, u, t):
        a, r = one * (i + u), size(t) * (1 - cut(u))
        return vec(r * math.sin(a), y0 + (y1 - y0) * t, r * math.cos(a))

    def normal(i, u):
        a = one * (i + u)
        slope = -2.2 * (1 - 2 * u) * deep / one  # Softer than it is, or shade turns them grey.
        return vec(math.sin(a) - slope * math.cos(a), 0, math.cos(a) + slope * math.sin(a))
    shade = lambda u: 1 - .12 * 4 * u * (1 - u)
    for k in range(rows):
        t0, t1 = k / rows, (k + 1) / rows
        for i, u, v in spots:
            a, b = (shade(u),) * 3, (shade(v),) * 3
            m.face([point(i, u, t0), point(i, v, t0), point(i, v, t1), point(i, u, t1)], mat, [a, b, b, a], normals=[normal(i, u), normal(i, v)] + [normal(i, v), normal(i, u)])


def round_profile(r, y, high, steps=4):
    """Half a ring that bulges out: points for lathe()."""
    return [(r + high / 2 * math.sin(math.pi * i / steps), y + high / 2 * (1 - math.cos(math.pi * i / steps))) for i in range(steps + 1)]


def foot(m, r, sides=20):
    """Attic base: a plinth and two rolls with a hollow between them. 0.85 r high."""
    m.box((r * 2.76, r * .28, r * 2.76), SMOKE, 1.0, .015, skip="-y")
    line = round_profile(r * 1.2, r * .28, r * .26) + [(r * 1.12, r * .56)] + round_profile(r * 1.08, r * .62, r * .17) + [(r, r * .85)]
    m.lathe(line, QUARTZ, 1.0, sides, caps=False)


def head_doric(m, r, y, sides=24):
    """From the top of the shaft up. 0.95 r high."""
    m.lathe([(r, y), (r, y + r * .12), (r * 1.05, y + r * .14), (r * 1.05, y + r * .2), (r * 1.22, y + r * .36), (r * 1.4, y + r * .5), (r * 1.46, y + r * .58), (r * 1.4, y + r * .62)], QUARTZ, 1.0, sides, caps=False)
    m.lathe([(r * 1.07, y + r * .13), (r * 1.09, y + r * .17), (r * 1.07, y + r * .21)], GOLD, 1.0, sides, caps=False)
    with m.at(0, y + r * .6, 0):
        m.box((r * 3.0, r * .35, r * 3.0), QUARTZ, 1.0, .02)


def spiral(r, turns=2.1, steps=20):
    return [(r * (1 - .86 * (i / steps) ** .8) * math.cos(a), r * (1 - .86 * (i / steps) ** .8) * math.sin(a)) for i, a in ((i, math.pi / 2 - 2 * math.pi * turns * i / steps) for i in range(steps + 1))]


def head_ionic(m, r, y):
    """Scrolls that look to +Z and -Z. 1.1 r high."""
    m.lathe([(r, y), (r * 1.06, y + r * .04), (r, y + r * .12), (r * 1.18, y + r * .42), (r * 1.28, y + r * .56)], QUARTZ, 1.0, 20, caps=False)
    for i in range(10):
        a = 2 * math.pi * i / 10
        with m.at(r * 1.17 * math.sin(a), y + r * .4, r * 1.17 * math.cos(a)):
            m.sphere(r * .14, QUARTZ, .95, 5, 3)
    with m.at(0, y + r * .5, 0):
        m.box((r * 2.5, r * .36, r * 2.1), QUARTZ, 1.0, .01)
    for s in (-1, 1):
        x, up, q = s * r * 1.22, y + r * .36, r * .5
        for z0, z1 in ((-r * 1.1, 0), (0, r * 1.1)):  # The cushion between two scrolls is slim in its middle.
            with m.at(x, up, 0, basis=turn((1, 0, 0), 90)):
                m.lathe([(q * (.72 if z == 0 else .97), z) for z in (z0, z1)], QUARTZ, .95, 12, caps=False)
        for side in (-1, 1):
            z = side * r * 1.1
            m.face([(x + q * .97 * math.cos(a), up + q * .97 * math.sin(a), z) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], QUARTZ, .86, flip=side < 0)
            m.tube([(x + s * px * .96, up + py * .96, z) for px, py in spiral(q)], r * .065, QUARTZ, sides=4)
            with m.at(x, up, z):
                m.sphere(r * .12, GOLD, 1.0, 6, 4)
    with m.at(0, y + r * .86, 0):
        m.box((r * 2.9, r * .24, r * 2.5), QUARTZ, 1.0, .015)


def column(k, x, z, r, y0, y1, order="doric", based=True, sides=10, flutes=20, parts=3, ry=0.0, once=False, rows=5):
    """A whole column from y0 to y1: what stands on it starts there."""
    top = r * .84
    low = r * .85 if based else 0.0
    high = y1 - y0 - top * (.95 if order == "doric" else 1.1)
    points = []
    for q, y in ((r, low), (top, high)):
        points += [(a * .97 * q, y, b * .97 * q) for a, b in ring(1, sides)]
    if not based:
        points = points[:sides] + points[sides:]

    def draw(m):
        if based:
            foot(m, r, 12 if r < .35 else 16 if flutes < 20 else 24)
        fluted(m, r, top, low, high, QUARTZ, flutes, parts, rows)
        head_doric(m, top, high, 12 if r < .35 else 24) if order == "doric" else head_ionic(m, top, high)
    k.hull(points, draw, (x, y0, z), ry, once)
    if based:
        k.hull([(a * r * 1.34, y, b * r * 1.34) for a, b in ring(1, 8, math.pi / 8) for y in (0, low)], None, (x, y0, z), ry, once)
    wide, deep = (1.5, 1.5) if order == "doric" else (1.62, 1.25)
    k.hull([(sx * top * wide, y, sz * top * deep) for sx in (-1, 1) for sz in (-1, 1) for y in (high + top * .5, y1 - y0)], None, (x, y0, z), ry, once)


def stump(k, x, z, r, high, y0=0.0):
    """A column that broke off, with its jagged edge."""
    tops = [high * (1 - .10 * abs(math.sin(i * 1.7 + x))) for i in range(12)]

    def draw(m):
        foot(m, r)
        fluted(m, r, r * .97, r * .85, high * .9, rows=2)
        rim = [vec(a * r * .955, t, b * r * .955) for (a, b), t in zip(ring(1, 12), tops)]
        low = [vec(a * r * .965, high * .9, b * r * .965) for a, b in ring(1, 12)]
        mid = vec(0, high * .96, 0)
        for i in range(12):
            j = (i + 1) % 12
            m.face([low[i], low[j], rim[j], rim[i]], QUARTZ, .9)
            m.face([rim[i], rim[j], mid], SMOKE, 1.0)
    k.hull([(a * r, y, b * r) for a, b in ring(1, 10) for y in (0, high * .95)], draw, (x, y0, z))
    k.hull([(a * r * 1.34, y, b * r * 1.34) for a, b in ring(1, 8, math.pi / 8) for y in (0, r * .85)], None, (x, y0, z))


def fallen(k, x, z, r, long, ry):
    """Two drums of a column on their side, a hand apart."""
    for a, b, tilt in ((-long / 2, -.12, 0), (.12, long / 2, 5)):
        span = b - a

        def draw(m, a=a, span=span, tilt=tilt):
            with m.at(a, r, 0, basis=turn((0, 1, 0), tilt) @ turn((0, 0, 1), -90)):
                fluted(m, r, r * .96, 0, span, rows=2)
                for y, way, s in ((0, True, r), (span, False, r * .96)):
                    m.face([(p * s, y, q * s) for p, q in ring(1, 20)], SMOKE, 1.0, flip=way)
        spin = turn((0, 1, 0), tilt)
        k.hull([spin @ vec(d, p * r * .97, q * r * .97) + vec(a, r, 0) for p, q in ring(1, 10) for d in (0, span)], draw, (x, 0, z), ry)


# --- What lies on columns and walls ---

def band(m, x0, x1, y0, y1, z, mat=BAND, color=1.0, lean=0.0, fit=16 / 11):
    """A strip with a pattern, as often as it fits."""
    repeats = max(1, round(abs(x1 - x0) / ((y1 - y0) * fit) * 2)) / 2
    m.face([(x0, y0, z), (x1, y0, z), (x1, y1, z + lean), (x0, y1, z + lean)], mat, color, uvs=[(0, 1), (repeats, 1), (repeats, 0), (0, 0)])


def floor_band(m, a, b, wide, y=.006, mat=BAND, fit=16 / 11):
    """The same on a floor, from (x, z) to (x, z)."""
    a, b = vec(a[0], y, a[1]), vec(b[0], y, b[1])
    way = unit(b - a)
    side = np.cross(way, UP) * wide / 2
    repeats = max(1, round(float(np.linalg.norm(b - a)) / (wide * fit)))
    m.face([a + side, b + side, b - side, a - side], mat, uvs=[(0, 1), (repeats, 1), (repeats, 0), (0, 0)])


def rosette(m, x, y, z, r, petals=8, mat=GOLD):
    with m.at(x, y, z, basis=turn((1, 0, 0), 90)):
        m.lathe([(r * .28, 0), (r * .24, r * .14), (0, r * .18)], mat, 1.0, 6, caps=False)
    for i in range(petals):
        a = 2 * math.pi * i / petals
        c, s = math.cos(a), math.sin(a)
        put = lambda d, w, h: (x + c * d - s * w, y + s * d + c * w, z + h)
        for w in (-1, 1):
            m.face([put(r * .25, 0, r * .10), put(r * .7, w * r * .30, .004), put(r, 0, r * .05)], mat, 1.0, flip=w > 0)


def leaf_flat(m, x, y, z, a, long, wide, mat=GOLD, high=None):
    """A raised leaf on a wall, with a ridge along its middle."""
    c, s = math.cos(a), math.sin(a)
    h = high or wide * .35
    put = lambda d, w, o: (x + c * d - s * w, y + s * d + c * w, z + o)
    for w in (-1, 1):
        m.face([put(0, 0, 0), put(long * .4, w * wide, 0), put(long, 0, 0), put(long * .45, 0, h)], mat, 1.0, flip=w > 0)


def wreath(m, x, y, z, r, leaves=13, mat=GOLD):
    """Two branches of laurel that almost meet at the top."""
    for s in (-1, 1):
        for i in range(leaves):
            a = -math.pi / 2 + s * (.12 + 2.72 * i / (leaves - 1))
            px, py = x + r * math.cos(a), y + r * math.sin(a)
            for side in (-1, 1):
                leaf_flat(m, px, py, z, a + s * (math.pi / 2 - side * .55), r * .36, r * .085, mat)
    with m.at(x, y - r, z, basis=turn((1, 0, 0), 90)):
        m.lathe([(r * .11, 0), (r * .09, r * .07), (0, r * .09)], mat, 1.0, 10, caps=False)


def palmette(m, x, y, z, high, mat=GOLD, thick=.06):
    """The fan of leaves that stands on the corners of a temple. Seen from both sides."""
    for i in range(9):
        a = math.pi / 2 + (i - 4) * .35
        long = high * (1 - .03 * abs(i - 4) ** 1.6)
        c, s = math.cos(a), math.sin(a)
        put = lambda d, w, o: (x + c * d - s * w, y + high * .1 + s * d + c * w, z + o)
        for o in (-1, 1):
            for w in (-1, 1):
                m.face([put(0, 0, 0), put(long * .8, w * high * .125, 0), put(long * .94, w * high * .085, 0), put(long, 0, 0), put(long * .8, 0, o * thick)], mat, 1.0, flip=(w > 0) == (o > 0))
    with m.at(x, y, z):
        m.box((high * .55, high * .14, thick * 2.4), mat, .9, .01)


def frieze(m, wide, y0, high, every=None, guttae=False, flowers=True):
    """Architrave, triglyphs and metopes on a face from -wide / 2 to wide / 2. The cornice
    above is a box of its own."""
    arch, tri = high * .46, high * .44
    for i, out in enumerate((.018, .036)):
        with m.at(0, y0 + arch * (.34 + .3 * i), out / 2):
            m.box((wide, arch * (.3 if i == 0 else .2), out), QUARTZ, 1.0, skip="-z-y")
    with m.at(0, y0 + arch * .86, .035):
        m.box((wide, arch * .14, .07), GOLD, 1.0, skip="-z")
    low = y0 + arch
    each = every or tri * 1.75
    count = max(2, round(wide / each) + 1)
    broad = tri * .62
    for i in range(count):
        x = -wide / 2 + broad / 2 + (wide - broad) * i / (count - 1)
        for j in (-1, 0, 1):
            with m.at(x + j * broad * .345, low, .03):
                m.box((broad * .27, tri * .9, .06), TEAM, 1.0, skip="-z-y")
        with m.at(x, low + tri * .9, .04):
            m.box((broad * 1.04, tri * .1, .08), TEAM, 1.0, skip="-z")
        m.quad((x - broad / 2, low, .012), (x + broad / 2, low, .012), (x + broad / 2, low + tri, .012), (x - broad / 2, low + tri, .012), TEAM, .55)
        if guttae:
            for j in range(5):
                with m.at(x + (j - 2) * broad * .21, y0 + arch * .74, .045):
                    m.box((broad * .11, arch * .12, .05), GOLD, 1.0, skip="-z")
        if flowers and i + 1 < count:
            rosette(m, x + (wide - broad) / (count - 1) / 2, low + tri * .5, .004, tri * .34)


def entablature(k, x0, x1, z0, z1, y0, y1, sides="+x-x+z-z", out=.3, once=False, every=None, guttae=False, flowers=True, skip=""):
    """A beam around a building, as solid as it looks. Its upper eighth or so is a cornice."""
    high = y1 - y0
    cornice = high * .17
    k.box(x0, x1, y0, y1 - cornice, z0, z1, QUARTZ, once=once, bevel=.01, skip="+y" + skip)
    k.box(x0 - out, x1 + out, y1 - cornice, y1, z0 - out, z1 + out, QUARTZ, once=once, bevel=.03, skip=skip)
    places = {"+z": ((x0 + x1) / 2, z1, 0, x1 - x0), "-z": ((x0 + x1) / 2, z0, 180, x1 - x0), "+x": (x1, (z0 + z1) / 2, 90, z1 - z0), "-x": (x0, (z0 + z1) / 2, -90, z1 - z0)}

    def draw(m):
        for side, (x, z, ry, wide) in places.items():
            if side not in sides:
                continue
            with m.at(x, 0, z, ry=ry):
                frieze(m, wide, y0, high - cornice, every, guttae, flowers)
                # Teeth under the cornice, and a bead of gold along its top.
                count = int(wide / (cornice * .9))
                for i in range(count):
                    with m.at(-wide / 2 + wide * (i + .5) / count, y1 - cornice * 1.28, .09):
                        m.box((cornice * .5, cornice * .28, .18), QUARTZ, .97, skip="-z+y")
                with m.at(0, y1 - cornice * .36, out + .012):
                    m.box((wide + out * 2, cornice * .2, .024), GOLD, 1.0, skip="-z")
    k.look(draw, once)


def gable(k, x, y, z, ry, half, rise, deep, fronts=(1,), tiles=True, over=.0, once=False, wreathed=True, crown=True):
    """A roof with a pediment at its own +Z (1) and -Z (-1). half is half its width."""
    points = [(s * half, 0, d) for s in (-1, 1) for d in (-deep / 2, deep / 2)] + [(0, rise, d) for d in (-deep / 2, deep / 2)]
    slope = math.hypot(half, rise)

    def draw(m):
        d = deep / 2
        for s in (-1, 1):
            m.face([(0, rise, d), (s * half, 0, d), (s * half, 0, -d), (0, rise, -d)], TILE_RED if tiles else QUARTZ, .92, flip=s < 0)
            if tiles:  # Rows of round cover tiles from the ridge down to the eaves.
                rows = round(deep / .62)
                n = unit(vec(s * rise, half, 0))
                for i in range(rows + 1):
                    c = -d + .14 + (deep - .28) * i / rows
                    a, b = vec(0, rise, c), vec(s * half, 0, c)
                    line = [(-.085, 0), (-.05, .065), (.05, .065), (.085, 0)]
                    for (u0, h0), (u1, h1) in zip(line, line[1:]):
                        m.face([a + n * h0 + vec(0, 0, u0), b + n * h0 + vec(0, 0, u0), b + n * h1 + vec(0, 0, u1), a + n * h1 + vec(0, 0, u1)], TILE_RED, 1.0 - .08 * (i % 3), flip=s > 0)
                    with m.at(s * (half + .01), .0, c, ry=90 * s):
                        m.face([(-.13, 0, 0), (.13, 0, 0), (.11, .2, 0), (0, .32, 0), (-.11, .2, 0)], GOLD)
                        m.face([(-.13, 0, -.03), (.13, 0, -.03), (.11, .2, -.03), (0, .32, -.03), (-.11, .2, -.03)], GOLD, flip=True)
        if tiles:
            m.beam((0, rise, -d), (0, rise, d), .26, .2, TILE_RED, .85, .03)
        for s in (-1, 1):
            with m.at(0, 0, s * d, ry=0 if s > 0 else 180):
                m.face([(-half, 0, 0), (half, 0, 0), (0, rise, 0)], QUARTZ)
                if s not in fronts:
                    continue
                inset = rise * .17
                q = half - inset * half / rise * 1.15
                m.face([(-q, .02, .006), (q, .02, .006), (0, rise * q / half, .006)], TEAM)
                for e in (-1, 1):
                    a, b = vec(e * (half + .1), -.02, .14), vec(0, rise + .02, .14)
                    up = unit(vec(e * rise, half, 0))
                    m.beam(a - up * inset * .42, b - up * inset * .42, .28, inset * .84, QUARTZ, 1.0, .02, up=up)
                    m.beam(a - up * inset * .1, b - up * inset * .1, .34, inset * .18, GOLD, 1.0, up=up)
                if wreathed:
                    c = rise * .40
                    wreath(m, 0, c, .02, rise * .26, 11)
                    with m.at(0, c, .006, basis=turn((1, 0, 0), 90)):
                        m.lathe([(rise * .14, 0), (rise * .13, .05), (rise * .05, .09), (0, .1)], GOLD, 1.0, 20, caps=False)
                    for e in (-1, 1):  # Branches that fill the corners.
                        for i in range(6):
                            x0 = e * (rise * .62 + i * (q - rise * 1.0) / 6.2)
                            size = rise * .21 * (1 - .115 * i)
                            for side in (-1, 1):
                                leaf_flat(m, x0, rise * .155, .01, (0 if e > 0 else math.pi) + side * .6, size, size * .22)
                if crown:
                    palmette(m, 0, rise, .1, rise * .42)
                    for e in (-1, 1):
                        palmette(m, e * (half - .1), .1, .1, rise * .27)
    k.hull(points, draw, (x, y, z), ry, once)


def archivolt(m, wide, top, z, mat=QUARTZ, thick=.07, broad=.3, stones=13, key=True, steps=1, y0=0.0):
    """The stones around a round arch on a wall, with its keystone and a bead of gold."""
    r = wide / 2
    spring = top - r
    for i in range(stones):
        a, b = (math.pi * (i + e) / stones for e in (.03, .97))
        pts = lambda q: [(q * math.cos(a + (b - a) * j / 2), spring + q * math.sin(a + (b - a) * j / 2)) for j in range(3)]
        m.strip(pts(r), pts(r + broad), z, z + thick * (1 + .25 * (i % 2)), mat, .93 + .07 * ((i * 7) % 3) / 2)
    line = [(r + broad + .03) * vec(math.cos(a), math.sin(a), 0) + vec(0, spring, z + .02) for a in np.linspace(0, math.pi, 15)]
    m.tube(line, .028, GOLD, sides=4)
    if key:
        m.prism([(-.15, top - .04), (.15, top - .04), (.24, top + broad + .16), (-.24, top + broad + .16)], z, z + .17, mat)
        rosette(m, 0, top + broad * .5 + .05, z + .172, .13, 6)
    for s in (-1, 1):  # Small capitals that the arch rests on.
        with m.at(s * (r + broad / 2), spring - .2, z + .06):
            m.box((broad + .1, .2, .14), mat, 1.0, .015)
        with m.at(s * (r + broad / 2), y0, z + .03):
            m.box((broad * .8, spring - .2 - y0, .07), mat, .97, skip="-y-z")


# --- Things ---

def jar(k, x, z, size, y=0.0, ry=0.0, solid=True):
    """An amphora, as high as size, with a black band and two handles."""
    line = [(.10, 0), (.12, .03), (.075, .07), (.17, .24), (.245, .42), (.27, .56), (.235, .68), (.14, .76), (.085, .81), (.08, .92), (.125, .955), (.13, 1.0), (.09, 1.0)]
    at = lambda h: float(np.interp(h, [q[1] for q in line[:-1]], [q[0] for q in line[:-1]]))

    def draw(m):
        with m.at(scale=size):
            curve = smooth(line[:-1], 2)
            m.lathe(curve, CLAY, 1.0, 20, caps=False)
            m.lathe([(.13, 1.0), (.09, .99), (.05, .9)], INK, 1.0, 20, caps=False)
            for a, b in ((.03, .10), (.27, .295), (.66, .70), (.955, .985)):
                m.lathe([(at(h) + .004, h) for h in np.linspace(a, b, 4)], INK, 1.0, 24, caps=False)
            hs = np.linspace(.44, .64, 5)
            for h0, h1 in zip(hs, hs[1:]):
                for i in range(24):
                    a0, a1 = (2 * math.pi * (i + e) / 24 for e in (0, 1))
                    v = lambda h: 1 - (h - .44) / .2
                    pts = [(a0, h0), (a1, h0), (a1, h1), (a0, h1)]
                    m.face([((at(h) + .005) * math.sin(a), h, (at(h) + .005) * math.cos(a)) for a, h in pts], "mono_band_clay", normals=[(math.sin(a), 0, math.cos(a)) for a, _ in pts], uvs=[(a / (2 * math.pi) * 6, v(h)) for a, h in pts])
            for s in (-1, 1):
                m.tube(smooth([(s * .08, .90, 0), (s * .19, .92, 0), (s * .235, .82, 0), (s * .19, .71, 0)], 4), .022, INK, sides=7)
    points = [(a * r * size, h * size, b * r * size) for a, b in ring(1, 8) for r, h in ((.12, 0), (.27, .5), (.12, 1.0))]
    if solid:
        k.hull(points, draw, (x, y, z), ry)
    else:
        k._draw((x, y, z), ry, draw)


def brazier(k, x, z, high=1.35, y=0.0):
    """A bronze bowl with a fire on three legs."""
    def draw(m):
        for i in range(3):
            a = 2 * math.pi * i / 3
            way = lambda r, h: (r * math.sin(a), h, r * math.cos(a))
            m.tube(smooth([way(.42, .0), way(.30, .12), way(.24, high * .5), way(.36, high * .78)], 4), .035, BRONZE, sides=6)
            with m.at(*way(.42, 0)):
                m.sphere(.07, GOLD, 1.0, 8, 5)
        for h, r in ((high * .3, .255), (high * .62, .275)):
            m.tube([(r * a, h, r * b) for a, b in ring(1, 16)] + [(0, h, r)], .018, GOLD, sides=5)
        m.lathe([(.05, high * .66), (.22, high * .68), (.40, high * .8), (.5, high * .98), (.53, high), (.49, high), (.36, high * .86), (.0, high * .84)], BRONZE, 1.0, 24, caps=False)
        m.lathe([(.47, high * .9), (.5, high * .93), (.49, high * .96)], GOLD, 1.0, 24, caps=False)
        for i in range(3):
            a = math.pi * i / 3
            c, s = math.cos(a) * .48, math.sin(a) * .48
            m.face([(-c, high * .9, -s), (c, high * .9, s), (c, high + 1.0, s), (-c, high + 1.0, -s)], FLAME, uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
    k.hull([(a * r, h, b * r) for a, b in ring(1, 8) for r, h in ((.42, 0), (.42, high * .7), (.53, high))], draw, (x, y, z))


def crystals(m, x, y, z, size, count=7, down=False, seed=0, lean=.75):
    """A bunch of clear quartz: six-sided, with a point."""
    own = np.random.default_rng(seed + 40)
    with m.at(x, y, z, basis=turn((1, 0, 0), 180) if down else None):
        for i in range(count):
            a = 2 * math.pi * i / count + own.uniform(-.3, .3)
            tilt = 0 if i == 0 else own.uniform(.2, lean)
            high = size * (1 if i == 0 else own.uniform(.35, .8))
            r = high * own.uniform(.13, .18)
            way = vec(math.sin(a) * math.sin(tilt), math.cos(tilt), math.cos(a) * math.sin(tilt))
            side = unit(np.cross(way, (1, .1, .2)))
            with m.at(*(vec(math.sin(a), 0, math.cos(a)) * r * (0 if i == 0 else 1.3)), basis=np.stack([side, way, np.cross(side, way)], axis=1)):
                m.lathe([(r, -r), (r * .94, high * .72), (0, high)], CRYSTAL, 1.0 - .1 * (i % 3), 6, smooth=False, caps=False)


def leaves(m, middle, size, count, long, wide, mat, rnd, up=.0, shade=.35):
    """Single leaves in the skin of an egg, lit as if it were whole."""
    middle, size = vec(*middle), vec(*size)
    for _ in range(count):
        n = unit(rnd.normal(0, 1, 3))
        p = middle + n * size * rnd.uniform(.72, 1.0)
        way = unit(rnd.normal(0, 1, 3) * (1 - up) + UP * up * 1.6 + n * .4)
        side = unit(np.cross(way, n + rnd.normal(0, .3, 3)))
        l, w = long * rnd.uniform(.7, 1.2), wide * rnd.uniform(.8, 1.2)
        tone = (1 - shade * (1 - (n[1] + 1) / 2)) * rnd.uniform(.8, 1.05)
        m.face([p, p + way * l * .5 + side * w, p + way * l, p + way * l * .5 - side * w], mat, tone, normals=[unit(n + UP * .3)] * 4)


def cypress(m, x, y, z, high, r, rnd, count=420, size=1.0):
    """Slim and dark, pointed like a flame."""
    line = [(.10, .0), (.62, .07), (.95, .2), (1.0, .34), (.86, .55), (.55, .78), (.22, .93), (.0, 1.0)]
    at = lambda h: float(np.interp(h, [q[1] for q in line], [q[0] for q in line]))
    with m.at(x, y, z):
        m.cylinder(r * .16, high * .1, BARK, 1.0, 7, caps=False)
        with m.at(0, high * .05, 0):
            m.lathe([(r * q * .84, h * high * .93) for q, h in line], LEAF, .42, 10, caps=False)
            for _ in range(count):
                h, a = rnd.random() ** 1.25 * .97, rnd.uniform(0, 2 * math.pi)
                n = vec(math.sin(a), .25, math.cos(a))
                d = r * (at(h) * rnd.uniform(.8, 1.06) + .02)
                p = vec(math.sin(a) * d, h * high * .93, math.cos(a) * d)
                way = unit(UP * 1.0 + n * vec(1, 0, 1) * rnd.uniform(.05, .42) + rnd.normal(0, .12, 3))
                side = unit(np.cross(way, n))
                l, w = rnd.uniform(.35, .6) * size, rnd.uniform(.07, .12) * size
                m.face([p, p + way * l * .45 + side * w, p + way * l, p + way * l * .45 - side * w], LEAF, rnd.uniform(.7, 1.05), normals=[unit(n)] * 4)


def olive(m, x, y, z, high, rnd, count=1100, size=1.0):
    """A twisted old trunk below a silver crown."""
    with m.at(x, y, z):
        crowns = []
        for i in range(3):
            a = i * 2.1 + rnd.uniform(-.3, .3)
            tip = vec(math.sin(a) * high * .24, high * rnd.uniform(.55, .68), math.cos(a) * high * .24)
            mid = vec(math.sin(a + 1.0) * high * .07, high * .28, math.cos(a + 1.0) * high * .07)
            path = [vec(math.sin(a) * high * .035, -.05, math.cos(a) * high * .035), mid, tip]
            line = [vec(*q) for q in smooth(path, 4)]
            for j, (p, q) in enumerate(zip(line, line[1:])):
                m.tube([p, q + (q - p) * .08], high * (.052 - .0045 * j), BARK, sides=7, caps=False)
            crowns.append(tip)
        crowns.append(vec(0, high * .8, 0))
        for i, tip in enumerate(crowns):
            leaves(m, tip + UP * high * .04, vec(1, .68, 1) * high * (.27 if i < 3 else .24), count // 4, .26 * size, .038 * size, OLIVE, rnd, .25)
