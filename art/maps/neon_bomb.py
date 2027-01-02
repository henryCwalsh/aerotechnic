"""The map Neon Ward Defusal: models/maps/neon_bomb.glb, neon_bomb_mirror.glb and
world/neon_bomb.tscn. Where everything is stands in neon_bomb_plan.py; this fills the space
between the ways with houses and draws them with the parts of Neon Ward.

    python3 art/maps/neon_bomb.py

Amber belongs to site A, the market square under the hologram, and cyan to site B, the metro
station. Signs and lamps near a site and on the ways to it have its colour. Every other area
has something of its own: the railway over the middle street, the noodle bar in the court, the
fire stairs in the back alley, lanterns in the arcade and a big screen on the station square.
"""
import neon_bomb_plan as plan
import neon_parts
from neon_parts import *
from versions import Single, write_scene

WEST_END, EAST_END, NORTH_END, SOUTH_END = -31.5, 31.5, -55.0, 55.0
TRACK, DECK = 6.4, 5.6  # The top of the rails' bed, and its underside.
RANDOM = random.Random(23)
SITE_COLOR = {"A": "neon_amber", "B": "neon_cyan"}
COUNT = {}


class Once(Street):
    """A Street that stands once. What is small is otherwise written for two ends."""
    # This map has no twin half to share its parts with, so the smallest ones are left out.
    LEAST = 0.11

    def face(self, points, mat, *args, **more):
        if self.tier == "Clutter":
            p = np.array([tuple(q) for q in points], float)
            if np.linalg.norm(p.max(0) - p.min(0)) < self.LEAST:
                return
        super().face(points, mat, *args, **more)

    def save(self, name):
        super().save(name)
        path = os.path.join(ROOT, "models", "maps", name + ".glb")
        data = open(path, "rb").read()
        long = struct.unpack("<I", data[12:16])[0]
        head, rest = json.loads(data[20:20 + long]), data[20 + long:]
        head["nodes"] = [one for one in head["nodes"] if not one["name"].endswith("_N")]
        head["scenes"] = [{"nodes": list(range(len(head["nodes"])))}]
        text = json.dumps(head, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as file:
            file.write(data[:8] + struct.pack("<III", 20 + len(text) + len(rest), len(text), 0x4E4F534A) + text + rest)

    def rough(self, least=0.03):
        whole = Model()
        whole.flat = self.flat
        for (x, z, mat, tier), faces in self.faces.items():
            if tier != "Clutter":
                whole.faces.setdefault((x, z, mat, ""), []).extend(faces)
        return whole.rough(least)


class Ward(Single, Works):
    pass


m = Once((21.0, 22.0))
k = Ward("neon_bomb", m)


def title(name):
    COUNT[name] = COUNT.get(name, 0) + 1
    return "%s%d" % (name.title().replace(" ", ""), COUNT[name])


def thing(group, name, draw):
    k.thing(group, title(name), draw)


def plain(m, x0, x1, y0, y1, z0, z1, mat, tint=1.0, skip="", top=None, bevel=0.03, color=None):
    """A box from corner to corner."""
    with m.at((x0 + x1) / 2, y0, (z0 + z1) / 2):
        m.box((x1 - x0, y1 - y0, z1 - z0), mat, tint if color is None else color, bevel, top=top, skip=skip)


def district(x, z):
    """Whose colours a place has: those of A, of B, or of neither."""
    return "A" if x < -6.5 and z < 36 else "B" if x > 6.5 and z < 42 else ""


TUBES = {"A": ("neon_amber", "neon_amber", "neon_pink"), "B": ("neon_cyan", "neon_cyan", "neon_violet"), "": ("neon_pink", "neon_violet", "neon_green")}
# Cells of sign_wide and sign_tall whose light suits the place.
WIDE = {"A": (1, 10, 12, 5, 14, 0), "B": (5, 13, 15, 3, 6, 11), "": (0, 1, 3, 4, 5, 7, 8, 11, 12, 13, 14, 15)}
TALL = {"A": (2, 13, 9, 0), "B": (3, 5, 10, 6, 11), "": (0, 1, 3, 5, 6, 7, 8, 11, 12, 14, 15)}


# --- Lighter versions of parts of which there are very many ---

def lantern_row(m, a, b, n=5, sag=.45, mats=("neon_amber", "neon_pink")):
    pts = cable(m, a, b, sag, parts=n * 2 + 2)
    for i in range(n):
        size = .18 + .03 * (i % 2)
        with m.thin(), m.at(*(pts[2 * i + 2] - UP * (.1 + size * 2))):
            paper_lantern(m, mats[i % len(mats)], size, 8, 2)


def aircon(m):
    with hard(m, (-.42, .42, 0, .6, .06, .4)):
        put(m, 0, 0, .23, (.84, .6, .34), PAINT, (.66, .68, .68), .02)
        with m.at(-.12, .3, .402):
            disc(m, .24, "void", 1, 14)
            hoop(m, .22, .25, "steel", .8, 14, .006)
            for ry in (0, 60, 120):
                with m.at(0, 0, .004, basis=turn((0, 0, 1), ry)):
                    m.quad((-.21, -.035, 0), (.21, -.035, 0), (.21, .035, 0), (-.21, .035, 0), "steel", .55)
        for x in (-.3, .3):
            put(m, x, -.06, .2, (.05, .06, .36), "steel", .7, skip="-z")


def awning(m, w, out=1.0, drop=.35, tint=TARPS[0]):
    """A cloth roof in two tones over a shop front, as thick as it is solid."""
    n = max(2, round(w / .55))
    with m.at(0, 0, 0, ry=-90):
        for i in range(n):
            m.prism([(0, -.04), (out, -drop - .04), (out, -drop), (0, 0)], -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n, "tarp", np.multiply(tint, 1.0 if i % 2 else .55), ends=i in (0, n - 1))
    m.core([(x, y - drop * t, out * t) for x in (-w / 2 + .01, w / 2 - .01) for t in (.01, .99) for y in (-.036, -.004)])


def bundle(m, path, n=2, r=.03):
    """Black cables side by side."""
    with m.thin():
        for i in range(n):
            m.tube([vec(*path[0]) + UP * i * r * 2.3, vec(*path[-1]) + UP * i * r * 2.3], r, "steel", .35, 5, caps=False)


def crate(m, size, tint):
    """A case of plastic with a dark rim and a grip."""
    w, h, d = size
    m.box(size, "plastic", tint, .015, skip="-y")
    with m.thin():
        for s in range(4):
            a, b = (w, d) if s % 2 == 0 else (d, w)
            with m.at(ry=90 * s), m.at(0, 0, b / 2):
                put(m, 0, h - .1, .004, (a - .04, .06, .012), "plastic", np.multiply(tint, .6), skip="-z")
                put(m, 0, h * .5, .003, (.2, .06, .006), "void", skip="-z")


def stool_look(m, tint, h):
    m.cylinder(.03, h, "steel", 1, 6)
    with m.at(0, h - .01, 0):
        m.cylinder(.172, .08, "tarp", tint, 10)


# The shops of the kit have stools too.
neon_parts.stool_look = stool_look
neon_parts.grasses = lambda m, x0, x1, z0, z1, y, _many: grasses(m, x0, x1, z0, z1, y, 34)


def shutter_hole(a, b, h, seed):
    """A roller door whose slats are in the texture."""
    def draw(m, w, h, d):
        for x in (.04, w - .04):
            put(m, x, 0, -d + .04, (.08, h, .08), "steel", .8, skip="-z+y-y")
        put(m, w / 2, h - .17, -d + .055, (w, .17, .11), PAINT, .5, .02, skip="-z+y-x+x")
        put(m, w / 2, 0, -d + .02, (w - .16, .11, .04), "steel", .9, skip="-z-y-x+x")
        surround(m, w, h, .06, .018, "steel", .7, foot=False)
        if seed % 3 == 0:
            with m.at(w * .4, h * .52, -d):
                poster(m, seed % 16, .55, seed % 7 - 3, .01)
    return hole(a, b, 0, h, .08, draw, "shutter")


def pane(a, b, y0, y1, seed):
    """An upstairs window: dark, or lit warm or cold, with a blind here and there."""
    r = random.Random(f"{seed} {a:.2f} {y0:.2f}")
    dice, drop = r.random(), r.uniform(.25, .8) if r.random() < .5 else 0

    def draw(m, w, h, d):
        z = -d + .006
        if dice < .4:
            mat, c = ("window_warm", 1.0) if dice < .26 else ("lamp_cold", .45)
            m.face([(0, 0, z), (w, 0, z), (w, h, z), (0, h, z)], mat, [np.full(3, c * .4)] * 2 + [np.full(3, c)] * 2)
            if drop:
                m.face([(.05, h * (1 - drop), z + .01), (w - .05, h * (1 - drop), z + .01), (w - .05, h, z + .01), (.05, h, z + .01)], SOFT, [(.5, .46, .4)] * 2 + [(.34, .31, .27)] * 2)
        for x in (.025, w / 2, w - .025):
            put(m, x, 0, -d + .03, (.05, h, .06), PAINT, .45, skip="-z+y-y")
        for y in (0, h - .05):
            put(m, w / 2, y, -d + .03, (w, .05, .06), PAINT, .45, skip="-z-x+x")
        put(m, w / 2, -.08, .04, (w + .16, .08, .08), RAW, .8, .015, skip="-z")
    return hole(a, b, y0, y1, .09, draw, "window_dark")


# --- The ground ---

FLOORING = {
    "rail street": "asphalt", "south gate": "asphalt", "depot": "asphalt", "west street": "asphalt", "east street": "asphalt", "A gate": "asphalt", "B lane": "asphalt", "A lane": "asphalt",
    "yard": "cast_floor", "alley": "cast_floor", "alley bend": "cast_floor", "fire stairs": "cast_floor", "laundry": TILES, "pipe alley": "cast_floor", "pipe corner": "cast_floor",
    "east link": TILES, "court door": TILES, "station side": TILES, "B gate": TILES, "terrace": TILES,
}
TURNS = {plan.NORTH: 0, plan.EAST: -90}


def floors():
    k.add("Ground", "Floor", (0, -1, 0), (EAST_END - WEST_END, 1, SOUTH_END - NORTH_END))
    for name, floor in plan.FLOORS.items():
        x0, x1, z0, z1, y = floor[:5]
        mat = FLOORING.get(name, "street_tiles")
        if len(floor) == 5:
            if y > 0:
                k.add("Ground", title(name), ((x0 + x1) / 2, 0, (z0 + z1) / 2), (x1 - x0, y, z1 - z0))
            ground(m, x0, x1, z0, z1, mat, y, low=.85, high=1.0)
            continue
        end, way = floor[5:]
        wide, deep = (x1 - x0, z1 - z0) if way == plan.NORTH else (z1 - z0, x1 - x0)
        foot = ((x0 + x1) / 2, y, (z0 + z1) / 2)
        if y > 0:
            k.add("Ground", title(name), (foot[0], 0, foot[2]), (x1 - x0, y, z1 - z0))
        k.add("Ground", title(name), foot, (wide, end - y, deep), TURNS[way], True)
        with m.at(*foot, ry=TURNS[way]):
            steps(m, wide, end - y, deep, SITE_COLOR.get(district(foot[0], foot[2]), "neon_pink"))


def steps(m, w, h, d, tube):
    """Stone steps with a strip of steel on every edge, a line of light down both sides and a
    handrail in the middle of wide ones."""
    m.stairs(w, h, d, "street_tiles", .95, .15, PANEL)
    with m.thin():
        n = max(1, round(h / .15))
        for i in range(n):
            with m.at(0, h * (i + 1) / n, d / 2 - d * (i + 1) / n):
                m.quad((-w / 2, .002, .0), (w / 2, .002, .0), (w / 2, .002, -.05), (-w / 2, .002, -.05), "steel", 1.1)
        for s in (-1, 1):
            m.beam((s * (w / 2 - .02), .16, d / 2), (s * (w / 2 - .02), h + .16, -d / 2), .03, .05, tube, .8)
    m.glow((0, h / 2 + 1.0, 0), NEON[tube], .5)


def terrace_wall():
    """Under the edge of the terrace: a row of small shops that look at the square."""
    def draw(m):
        holes = [shop_hole(-28.6, -26.0, 2.5, 701, "lamp_warm", "food", y0=.6), entry(-25.5, -24.5, 3, h=2.3), shop_hole(-24.0, -21.5, 2.5, 702, "lamp_warm", "goods")]
        with wall(m, "+z", -25, -29):
            panels(m, 8, 3, TILES, [{**o, "x0": o["x0"] + 29, "x1": o["x1"] + 29} for o in holes], (0, 0), tint=.9)
            with m.thin():
                put(m, 4, 2.86, .03, (8, .14, .06), RAW, .8, .01, skip="-z-x+x")
                m.beam((0, 2.8, .05), (8, 2.8, .05), .04, .05, "neon_amber")
    thing("Ground", "TerraceWall", draw)


# --- Houses ---

class House:
    """Or, if it has a lid's height to start at, what is built over a way."""

    def __init__(self, x0, x1, z0, z1, low, top, lid=False):
        self.box, self.low, self.top, self.lid = (x0, x1, z0, z1), low, top, lid
        where = district((x0 + x1) / 2, (z0 + z1) / 2)
        self.mat, self.tint = RANDOM.choice({"A": ((PLASTER, 1.0), (TILES, .85), (PLASTER, .9), (PANEL, .85)), "B": ((PLATES, .95), (TILES, .85), (PANEL, .85), (PLATES, .8))}.get(
            where, ((TILES, .8), (PLASTER, .95), (PANEL, .8), (PLATES, .9))))
        # Brighter than in the first Neon Ward, where nobody waits in a corner.
        self.tint *= {PLATES: 1.7, PANEL: 1.35, PLASTER: 1.3}.get(self.mat, 1.1)
        self.seed = RANDOM.randrange(10000)

    def holds(self, x, z):
        return self.box[0] < x < self.box[1] and self.box[2] < z < self.box[3]


def leftovers():
    """Cuts what is between the ways into rectangles, the largest first."""
    xs = sorted({WEST_END, EAST_END, *(v for f in plan.FLOORS.values() for v in f[:2])})
    zs = sorted({NORTH_END, SOUTH_END, *(v for f in plan.FLOORS.values() for v in f[2:4])})
    free = [[plan.floor_at((a + b) / 2, (c + d) / 2) is None for a, b in zip(xs, xs[1:])] for c, d in zip(zs, zs[1:])]
    found = []
    while True:
        best = (0, None)
        for top in range(len(free)):
            clear = [True] * (len(xs) - 1)
            for bottom in range(top, len(free)):
                clear = [o and f for o, f in zip(clear, free[bottom])]
                tall, start = zs[bottom + 1] - zs[top], None
                for i, o in enumerate(clear + [False]):
                    if o and start is None:
                        start = i
                    if not o and start is not None:
                        wide = xs[i] - xs[start]
                        score = tall * wide * min(1.0, 0.4 + 2.0 * min(tall, wide) / max(tall, wide))
                        if score > best[0]:
                            best = (score, (start, i, top, bottom + 1))
                        start = None
        if best[1] is None:
            return found
        i, j, a, b = best[1]
        found.append((xs[i], xs[j], zs[a], zs[b]))
        for row in range(a, b):
            for column in range(i, j):
                free[row][column] = False


def build_houses():
    houses = []
    for x0, x1, z0, z1 in leftovers():
        nx, nz = (max(1, round(long / 9)) if long > 11 else 1 for long in (x1 - x0, z1 - z0))
        for i in range(nx):
            for j in range(nz):
                a, b = (x0 + (x1 - x0) * q / nx for q in (i, i + 1))
                c, d = (z0 + (z1 - z0) * q / nz for q in (j, j + 1))
                # Those at the end hide the foot of the city, those by the railway hold its gates.
                outer = a == WEST_END or b == EAST_END or c == NORTH_END or d == SOUTH_END
                by_rail = a < 6 and b > -6 and (abs(d) < .1 or abs(c - 37) < .1)
                ground_at = max((f[4] for f in plan.FLOORS.values() if f[0] < b + .1 and f[1] > a - .1 and f[2] < d + .1 and f[3] > c - .1), default=0)
                houses.append(House(a, b, c, d, 0.0, round(RANDOM.uniform(13.4, 15.2) if outer or by_rail else ground_at + RANDOM.uniform(8.0, 10.6), 2)))
    for x0, x1, z0, z1, high in plan.LIDS:
        tall = {4.7: 13.6, 5.0: 13.8}.get(high, high + RANDOM.uniform(1.3, 2.2) if high < 8 else high + .9)
        houses.append(House(x0, x1, z0, z1, high, round(high + .5 if high == 4.9 else tall, 2), True))
    return houses


SIDES = {"+z": (0, 1), "-z": (0, -1), "+x": (1, 0), "-x": (-1, 0)}
# Letter, side of the wall, its plane, where along it, height of the middle, size, and the way to go.
SIGNS = [
    ("A", "+z", -32, -27, 6.6, 2.4, ""), ("A", "-x", -9, -20, 4.6, 2.2, ""), ("A", "-z", -4, -19.5, 4.6, 2.2, ""), ("A", "+x", -29, -14.5, 4.8, 2.2, ""),
    ("B", "+z", -36, 14.4, 6.4, 2.2, ""), ("B", "-z", -15, 23, 6.3, 2.2, ""), ("B", "+x", 11, -29, 6.3, 2.2, ""), ("B", "+z", -6, 24.5, 4.6, 2.2, ""),
    # On the ways there. "l" and "r" are as you look at the sign.
    ("A", "-z", 49, -14, 3.6, 1.3, "r"), ("B", "-z", 49, 15, 3.6, 1.3, "l"), ("A", "-x", -19, 38.5, 3.4, 1.2, "r"), ("A", "+z", 9, -26.8, 3.4, 1.2, "u"),
    ("A", "+x", -6, 7.6, 3.7, 1.2, "l"), ("A", "+x", -10, -2.4, 3.3, 1.1, "r"), ("B", "-x", 6, 13, 3.8, 1.2, "l"), ("B", "-x", 26, 21, 3.8, 1.2, "l"), ("B", "-x", 17, 6.5, 3.5, 1.2, "l"),
    ("A", "+x", -5, -14.6, 5.0, 1.3, "l"), ("B", "-x", 7, -19.2, 5.0, 1.3, "l"), ("A", "+z", -52, -7.2, 6.3, 1.3, "l"), ("B", "+z", -52, 7.2, 6.3, 1.3, "r"),
    ("A", "+z", -48, -15.5, 6.3, 1.3, "u"), ("B", "+z", -48, 19.5, 6.3, 1.3, "u"), ("A", "+z", 37, -5, 3.9, .9, ""), ("B", "+z", 37, 5.2, 3.9, .9, ""),
]
# Where the walls stay free: side, plane, from, to along it, from, to in height.
KEEP = [(side, plane, at - size * (1.9 if way else .9) - .1, at + size * (1.9 if way else .9) + .1, y - size * .75, y + size * .75) for _, side, plane, at, y, size, way in SIGNS]
KEEP += [("+z", 0, -4.2, 4.2, 5.0, 11.5), ("-z", 37, -4.2, 4.2, 5.0, 11.5), ("-x", 29, -40, -10, 0, 20), ("-z", -15, 24.5, 29, 0, 9), ("+z", -36, 24.5, 29, 0, 9), ("-x", 28, -5, 3, 4.2, 8.6),
         ("-x", 17, 12, 15, 0, 2.3), ("+x", 11, -19.6, -16.4, 0, 6), ("-x", -9, -18.2, -13.8, 0, 2.3), ("-x", -19, 19, 22, 0, 1.6), ("+x", -24, 25.5, 28.5, 0, 1.6), ("+x", -29, 2.5, 5.5, 0, 1.6),
         ("+x", -14, -.5, 2.5, 0, 1.6), ("+x", -29, -4, 8.6, 2.7, 8)]


def place_of(side, line, p, q):
    """(x, z, turn) of the left end of a stretch of wall, seen from outside."""
    return {"+z": (p, line, 0), "-z": (q, line, 180), "+x": (line, q, 90), "-x": (line, p, -90)}[side]


def stretches(house, houses):
    """Each part of each side: (side, line, from, to, floor at its left end, floor at its right
    end, what is beside it)."""
    x0, x1, z0, z1 = house.box
    for side, (ax, az) in SIDES.items():
        a, b = (x0, x1) if az else (z0, z1)
        line = (z1 if az > 0 else z0) if az else (x1 if ax > 0 else x0)
        cuts = {a, b}
        for box in [h.box for h in houses if h is not house] + [f[:4] for f in plan.FLOORS.values()]:
            if (box[2] <= line <= box[3]) if az else (box[0] <= line <= box[1]):
                cuts |= {v for v in (box[:2] if az else box[2:4]) if a < v < b}
        cuts = sorted(cuts)
        for p, q in zip(cuts, cuts[1:]):
            at = lambda t: (t, line + az * 0.02) if az else (line + ax * 0.02, t)
            beside = [h for h in houses if h is not house and h.holds(*at((p + q) / 2))]
            lows = [plan.floor_at(*at(p + 0.01)), plan.floor_at(*at(q - 0.01))]
            if side in ("-z", "+x"):
                lows.reverse()
            yield side, line, p, q, *lows, beside


def name_at(side, line, p, q):
    ax, az = SIDES[side]
    at = ((p + q) / 2, line + az * .05) if az else (line + ax * .05, (p + q) / 2)
    return next(n for n, f in plan.FLOORS.items() if plan_inside(f, *at)), at


def plan_inside(f, x, z):
    return f[0] <= x <= f[1] and f[2] <= z <= f[3]


class Front:
    """One stretch of wall on a way, from its floor to high above it. Local x runs along it from
    the left, as seen from the street, and y is counted from its lowest floor."""

    def __init__(self, house, side, line, p, q, left, right, top):
        self.house, self.side, self.line, self.p, self.q = house, side, line, p, q
        self.low, self.long, self.high = min(left, right), q - p, top - min(left, right)
        self.sloped = abs(left - right) > .05
        self.name, self.at = name_at(side, line, p, q)
        self.r = random.Random(f"{self.name} {line} {p:.2f}")
        self.site = district(*self.at)
        self.holes, self.more = [], []

    def free(self, a, b, y0, y1):
        """Whether nothing is meant to hang here."""
        for side, plane, c, d, lo, hi in KEEP:
            if side != self.side or abs(plane - self.line) > .1:
                continue
            c, d = (c - self.p, d - self.p) if side in ("+z", "-x") else (self.q - d, self.q - c)
            if a < d and b > c and y0 + self.low < hi and y1 + self.low > lo:
                return False
        return not any(a < h["x1"] and b > h["x0"] and y0 < h["y1"] and y1 > h["y0"] for h in self.holes)

    def hang(self, x, y, draw):
        self.more.append((x, y, draw))

    def draw(self, m):
        x, z, ry = place_of(self.side, self.line, self.p, self.q)
        with m.at(x, self.low, z, ry=ry):
            mat, tint = (TILES, 1.0) if self.name in INDOORS else (self.house.mat, self.house.tint)
            panels(m, self.long, self.high, mat, self.holes, (0, 0) if mat in (TILES, PLASTER) else (4.0, 3.4), (self.p % 3, 0), tint=tint, dirt=(.2, .25), drips=max(1, int(self.long / 2)))
            for x, y, one in self.more:
                with m.at(x, y, 0):
                    one(m)


INDOORS = ("station", "laundry", "east link", "station side", "B gate", "court door", "court steps")
ALLEYS = ("yard", "alley", "alley bend", "fire stairs", "pipe alley", "pipe corner", "A gate", "A stairs", "terrace walk")


def shops(f):
    """Shops with signs over them, doors and shutters between, and windows above."""
    r, x = f.r, .45
    deep = min(f.house.box[1] - f.house.box[0], f.house.box[3] - f.house.box[2]) > 2.4 and not f.sloped
    alley = f.name in ALLEYS
    while x < f.long - 1.4 and f.high > 3.0 and not f.sloped:
        room = f.long - x - .45
        kind = r.choice(("shutter", "entry", "vents", "paper", "meters", "shutter") if alley else ("shop", "shop", "shop", "shutter", "entry", "paper"))
        wide = {"shop": min(room, r.uniform(2.6, 3.5)), "shutter": r.uniform(2.3, 2.8), "entry": 1.0, "vents": r.uniform(1.5, 2.1), "paper": 1.7, "meters": 1.1}[kind]
        # A shop is a room, so it stays away from those around the corner.
        if kind == "shop" and (not deep or x < 1.25 or room < wide + .8):
            kind, wide = ("shutter", 2.3) if x > .6 else ("entry", 1.0)
        if wide > room or not f.free(x - .1, x + wide + .1, 0, 2.9):
            x += .5
            continue
        seed = r.randrange(9999)
        if kind == "shop":
            look = r.choice(("goods", "food", "machines", "bare", "machines"))
            light = {"A": "lamp_warm", "B": "lamp_cold"}.get(f.site) or r.choice(("lamp_warm", "lamp_cold"))
            f.holes.append(shop_hole(x, x + wide, 2.7, seed, light, look, .4, y0=r.choice((.35, .5, .6))))
            if f.free(x, x + wide, 2.95, 3.75) and f.high > 4:
                h = min(.72, wide / 4.3)
                cell, tube = r.choice(WIDE[f.site]), r.choice(TUBES[f.site]) if r.random() < .5 else None
                f.hang(x + wide / 2, 3.35, lambda m, h=h, cell=cell, tube=tube: sign(m, "sign_wide", cell, h, .55, tube=tube))
        elif kind == "shutter":
            f.holes.append(shutter_hole(x, x + wide, 2.5, seed))
            if f.free(x, x + wide, 2.7, 3.5) and f.high > 3.9:
                if r.random() < .45:
                    tint = r.choice(TARPS)
                    f.hang(x + wide / 2, 3.25, lambda m, w=wide, tint=tint: awning(m, w + .2, .9, .3, tint))
                else:
                    f.hang(x + wide / 2, 2.85, lambda m, one=f.site: lamp(m, {"A": "lamp_warm", "B": "lamp_cold"}.get(one, "neon_pink")))
        elif kind == "entry":
            f.holes.append(entry(x, x + 1.0, seed % 90 + 10))
            f.hang(x + .5, 2.7, lambda m, one=f.site: lamp(m, "lamp_cold" if one == "B" else "lamp_warm"))
        elif kind == "vents":
            f.holes.append(vents(x, x + wide, r.choice((.6, 1.3)), 2.3))
        elif kind == "paper":
            f.hang(x, 0, lambda m, wide=wide: posters(m, wide, 3, 1.5))
        else:
            f.hang(x + .3, 1.1, meter)
            f.hang(x + .8, .9, lambda m: junction(m, .5, .8))
        x += wide + r.uniform(.45, .9)
    upstairs(f)


def upstairs(f):
    r = f.r
    lift = 1.6 if f.sloped else 0
    wide, gap, tall = r.choice(((1.25, 1.05, 1.45), (.9, .9, 1.5), (1.7, 1.1, 1.25)))
    n = int((f.long - .5) / (wide + gap))
    if n < 1:
        return
    start = (f.long - n * wide - (n - 1) * gap) / 2
    for y in (4.9 + lift, 7.9 + lift, 10.9 + lift):
        if y + tall + .8 > f.high:
            break
        for i in range(n):
            x = start + i * (wide + gap)
            if f.free(x - .15, x + wide + .15, y - .2, y + tall + .2):
                f.holes.append(pane(x, x + wide, y, y + tall, f.house.seed))
                if r.random() < .22 and y < 9 and f.free(x, x + wide, y - 1.0, y - .15):
                    f.hang(x + wide / 2, y - .95, lambda m: aircon(m))
    if f.long > 4 and f.high > 8 and f.name not in ("garden steps",):
        for x in (1.0, f.long - 1.0)[:1 if f.long < 7 else 2]:
            if r.random() < .55 and f.free(x - .2, x + .2, 4.4, 7.8):
                cell, h, tube = r.choice(TALL[f.site]), r.uniform(2.7, 3.4), r.choice(TUBES[f.site])
                f.hang(x, 6.1, lambda m, q=(cell, h, tube): blade(m, q[0], q[1], .7, tube=q[2]))


def dress(f):
    """What runs along a wall: a ledge over the shops, a coping, pipes and cables."""
    long, high = f.long, f.high

    def draw(m):
        with m.thin():
            put(m, long / 2, high - .3, .05, (long, .3, .1), RAW, .75, .02, skip="-z-x+x")
            if f.sloped:
                return
            if high > 4.4 and f.free(0, long, 3.75, 3.95):
                put(m, long / 2, 3.82, .06, (long, .14, .12), RAW, .75, .015, skip="-z-x+x")
            put(m, long / 2, 0, .012, (long, .16, .024), RAW, .6, .006, skip="-z-y-x+x") if not f.holes else None
            if long > 2.5 and f.r.random() < .7:
                x = f.r.choice((.18, long - .18))
                if f.free(x - .15, x + .15, 0, high):
                    pipe(m, [(x, high - .5, .1), (x, .25, .1), (x, .1, .2)], .05, "steel", .75, 3.4)
            if f.name in ALLEYS and long > 2:
                # Over the doors, from end to end.
                for y, r, mat in ((3.0, .06, "rust"), (3.2, .045, "steel")):
                    if f.free(0, long, y - .1, y + .1):
                        pipe(m, [(0, y, .1), (long, y, .1)], r, mat, .85, 3.5)
                if f.free(0, long, 3.35, 3.6):
                    bundle(m, [(0, 3.5, .03), (long, 3.5, .03)], 2, .035)
    f.hang(0, 0, draw)


def lamp(m, mat="lamp_warm", w=.5, glow=.5):
    """A small lamp over a door."""
    with m.thin():
        put(m, 0, 0, .09, (w, .14, .18), PAINT, .4, .02, skip="-z")
        put(m, 0, -.03, .09, (w - .08, .03, .13), mat, skip="+y")
    m.glow((0, -.35, .5), NEON[mat], glow)


def indoors(f):
    """Ways under a roof, and the station: tiles, a line of light and paper on the walls."""
    station, high, r = f.name == "station", f.high, f.r
    mat = SITE_COLOR.get(f.site, "neon_pink")

    def line(m):
        with m.thin():
            if f.sloped:
                return
            put(m, f.long / 2, 0, .012, (f.long, .2, .024), RAW, .6, .006, skip="-z-y-x+x")
            y = 2.75 if station else min(2.5, high - .45)
            put(m, f.long / 2, y, .03, (f.long, .22, .06), PAINT, .4, .01, skip="-z-x+x")
            m.beam((0, y + .11, .07), (f.long, y + .11, .07), .03, .07, mat)
            if not station:
                pipe(m, [(0, y + .36, .08), (f.long, y + .36, .08)], .05, "rust", .85, 3.0)
    f.hang(0, 0, line)
    if f.sloped:
        return
    x = .5
    while x < f.long - 1.6:
        kind = r.choice(("paper", "paper", "vents", "entry") if not station else ("screen", "paper", "entry", "vents", "paper"))
        wide = {"paper": 1.9, "vents": 1.6, "entry": 1.0, "screen": 2.4}[kind]
        if x + wide < f.long - .3 and f.free(x - .1, x + wide + .1, 0, 2.5):
            if kind == "paper":
                f.hang(x, 0, lambda m, wide=wide: posters(m, wide, 3, 1.5))
            elif kind == "vents":
                f.holes.append(vents(x, x + wide, .5, 1.5))
            elif kind == "entry":
                f.holes.append(entry(x, x + 1.0, r.randrange(10, 99)))
            else:
                f.hang(x + 1.2, 1.6, lambda m, cell=r.choice((1, 2, 3)): sign(m, "screen", cell, 1.15, .5))
        x += wide + r.uniform(.7, 1.6)


def over(f):
    """What one sees of a house over a way, above the opening."""
    if f.house.low < 8 and f.long > 2.5 and f.high > 1.2:
        # A band of light around the opening.
        mat = SITE_COLOR.get(f.site, "neon_pink")
        f.hang(0, 0, lambda m: m.beam((0, .05, .04), (f.long, .05, .04), .05, .07, mat) if not m.solid else None)
    if f.high > 4:
        upstairs(f)


def build():
    houses = build_houses()
    for number, house in enumerate(houses):
        x0, x1, z0, z1 = house.box

        def draw(m):
            e = .28
            if min(x1 - x0, z1 - z0) > .8 and house.top - house.low > .4:
                up = .04 if house.lid else 0
                m.core([(x, y, z) for x in (x0 + e, x1 - e) for y in (house.low + up, house.top - .04) for z in (z0 + e, z1 - e)])
            m.quad((x0, house.top, z1), (x1, house.top, z1), (x1, house.top, z0), (x0, house.top, z0), "roof_felt", .8)
            if house.lid:
                m.quad((x0, house.low, z0), (x1, house.low, z0), (x1, house.low, z1), (x0, house.low, z1), "corrugated", .85)
            for side, line, p, q, left, right, beside in stretches(house, houses):
                lid = next((h for h in beside if h.lid), None)
                solid = next((h for h in beside if not h.lid), None)
                if solid:
                    upper(m, house, side, line, p, q, max(house.low, solid.top))
                elif left is None and right is None:
                    continue  # The end of the world.
                elif house.lid:
                    if lid is None:
                        f = Front(house, side, line, p, q, house.low, house.low, house.top)
                        over(f)
                        f.draw(m)
                    else:
                        upper(m, house, side, line, p, q, max(house.low, lid.top))
                        if lid.low > house.low + .01:
                            upper(m, house, side, line, p, q, house.low, min(lid.low, house.top))
                else:
                    f = Front(house, side, line, p, q, left, right, lid.low if lid else house.top)
                    if f.name in INDOORS:
                        indoors(f)
                    else:
                        shops(f)
                        dress(f)
                    f.draw(m)
                    if lid:
                        upper(m, house, side, line, p, q, lid.top)
        k.thing("Lids" if house.lid else "Houses", "House%d" % number, draw)
        on_top(house, number)
    return houses


def upper(m, house, side, line, p, q, low, high=None):
    """A bare piece of wall over another roof."""
    high = house.top if high is None else high
    if high - low < .01:
        return
    x, z, ry = place_of(side, line, p, q)
    with m.at(x, 0, z, ry=ry):
        m.quad((0, low, 0), (q - p, low, 0), (q - p, high, 0), (0, high, 0), house.mat, house.tint * .9)


def on_top(house, number):
    """Something on the roof that breaks the straight edge."""
    x0, x1, z0, z1 = house.box
    if min(x1 - x0, z1 - z0) < 3.2 or house.top < 7:
        return
    r = random.Random(number * 7)
    with m.at(r.uniform(x0 + 1.5, x1 - 1.5), house.top, r.uniform(z0 + 1.5, z1 - 1.5), ry=r.choice((0, 90))), m.small("Beyond"):
        kind = r.choice(("tank", "mast", "mast"))
        if kind == "tank":
            tank(m, .9, 1.5, 1.0)
        else:
            antenna(m, r.uniform(3, 4.6))


# --- Under the roofs over the ways ---

def ceilings():
    def draw(m):
        for x0, x1, z0, z1, y in plan.LIDS:
            station, arcade = y > 8, y == 4.9
            along_z = z1 - z0 > x1 - x0
            mat = SITE_COLOR.get(district((x0 + x1) / 2, (z0 + z1) / 2), "neon_pink")
            with m.thin():
                step = 2.6 if station or arcade else 1.5
                a, b = (z0, z1) if along_z else (x0, x1)
                for t in np.arange(a + step / 2, b, step):
                    box = (x0, x1, t - .07, t + .07) if along_z else (t - .07, t + .07, z0, z1)
                    plain(m, box[0], box[1], y - (.34 if station else .16), y, *box[2:], "steel", .7, "+y", bevel=0)
                if not station:
                    for side in (-1, 1):
                        mid = (x0 + x1) / 2 + side * (x1 - x0) * .25 if along_z else (z0 + z1) / 2 + side * (z1 - z0) * .25
                        for t in np.arange(a + .9, b - .5, 3.0):
                            p, q = ((mid, y - .24, t), (mid, y - .24, min(b - .2, t + 1.4))) if along_z else ((t, y - .24, mid), (min(b - .2, t + 1.4), y - .24, mid))
                            light_bar(m, p, q, "lamp_cold" if mat == "neon_cyan" else "lamp_warm" if side > 0 else mat, .07)
            for t in np.arange(a + 1.4, b, 3.2):
                if not station:
                    m.glow(((x0 + x1) / 2, y - .9, t) if along_z else (t, y - .9, (z0 + z1) / 2), NEON["lamp_cold" if mat == "neon_cyan" else "lamp_warm"], .6)
    k.look(draw, "ceilings")


# --- Signs of the sites ---

STROKES = {"A": [[(-.36, -.5), (0, .5), (.36, -.5)], [(-.235, -.15), (.235, -.15)]],
           "B": [[(-.32, 0), (-.32, .5), (.08, .5), (.25, .42), (.31, .26), (.25, .09), (.1, 0), (-.32, 0), (-.32, -.5), (.12, -.5), (.3, -.41), (.37, -.25), (.3, -.08), (.1, 0)]]}


def letter(m, one, size, z=.1):
    """A letter out of a double line of bent tubes."""
    mat = SITE_COLOR[one]
    with m.thin():
        for line in STROKES[one]:
            m.tube([(x * size, y * size, z) for x, y in line], .045 * size, mat, 1.0, 7)
            m.tube([(x * size * 1.13, y * size * 1.13, z - .05) for x, y in line], .016 * size, "neon_white", .7, 5)


def site_signs():
    def draw(m):
        for one, side, plane, at, y, size, way in SIGNS:
            with wall(m, side, plane, at, y):
                w = size * (3.1 if way else 1.25)
                with m.thin():
                    put(m, 0, -size * .68, .03, (w, size * 1.36, .06), PAINT, (.10, .10, .13), .02, skip="-z")
                    edge = [(-w / 2, -size * .68, .07), (w / 2, -size * .68, .07), (w / 2, size * .68, .07), (-w / 2, size * .68, .07)]
                    for a, b in zip(edge, edge[1:] + edge[:1]):
                        m.tube([a, b], .02, SITE_COLOR[one], .8, 5)
                    shift = {"l": .72, "r": -.72, "u": -.72, "": 0}[way] * size
                    with m.at(shift, 0, 0):
                        letter(m, one, size)
                    for i in range(3 if way else 0):
                        s = .26 * size
                        if way == "u":
                            x, h = .72 * size, (i - 1) * .32 * size
                            line = [(x - s, h - s * .6, .09), (x, h + s * .4, .09), (x + s, h - s * .6, .09)]
                        else:
                            d = 1 if way == "r" else -1
                            x = d * (.38 + i * .36) * size
                            line = [(x - d * s * .5, s, .09), (x + d * s * .5, 0, .09), (x - d * s * .5, -s, .09)]
                        m.tube(line, .035 * size, SITE_COLOR[one], .6 + .2 * i, 6)
                m.glow((0, 0, .9), NEON[SITE_COLOR[one]], min(1.1, .35 + size * .3))
        # Painted in light on the ground of each site.
        for one, (x0, x1, z0, z1) in plan.SITES.items():
            y = plan.floor_at((x0 + x1) / 2, z0 + .1) + .007
            mat = SITE_COLOR[one]
            for a, b, c, d in ((x0, x1, z0, z0 + .14), (x0, x1, z1 - .14, z1), (x0, x0 + .14, z0 + .14, z1 - .14), (x1 - .14, x1, z0 + .14, z1 - .14)):
                stripe(m, a, b, c, d, mat, .55, y)
            spots = {"A": ((-20, -12.6, 2.4),), "B": ((20.9, -24.6, 2.8), (20.0, -29.4, 1.8))}[one]
            for x, z, size in spots:
                with m.at(x, y, z, basis=turn((1, 0, 0), -90)):
                    flat_letter(m, one, size, mat)
    k.look(draw, "site signs")


def flat_letter(m, one, size, mat):
    for line in STROKES[one]:
        pts = [vec(x * size, y * size, 0) for x, y in line]
        for a, b in zip(pts, pts[1:]):
            out = np.cross(vec(0, 0, 1), unit(b - a)) * size * .065
            more = unit(b - a) * size * .03
            m.face([a - out - more, b - out + more, b + out + more, a + out - more], mat, .6)


# --- The railway over the middle street ---

def viaduct():
    x0, x1, z0, z1 = -3.4, 3.4, 0.0, 37.0

    def deck(m):
        plain(m, x0, x1, DECK, TRACK, z0, z1, PLATES, .85, "-z+z+y", bevel=0)
        m.quad((x0, TRACK, z1), (x1, TRACK, z1), (x1, TRACK, z0), (x0, TRACK, z0), RAW, .7)
        m.core([(x, y, z) for x in (x0 + .05, x1 - .05) for y in (DECK + .05, TRACK - .05) for z in (z0 + .05, z1 - .05)])
        for s in (-1, 1):
            plain(m, *sorted((s * 3.26, s * 3.4)), TRACK, TRACK + .95, z0, z1, PAINT, 1, "-y-z+z", color=(.3, .33, .4), bevel=0)
        with m.thin():
            for s in (-1, 1):
                x = s * 3.4
                m.beam((x + s * .012, TRACK + .5, z0), (x + s * .012, TRACK + .5, z1), .02, .06, "neon_violet", .8)
                m.beam((x + s * .03, DECK + .06, z0), (x + s * .03, DECK + .06, z1), .09, .12, PAINT, (.34, .36, .42))
                for z in np.arange(z0 + 1, z1, 2.0):
                    plain(m, *sorted((x, x + s * .09)), DECK + .1, TRACK + .9, z - .05, z + .05, PAINT, 1, "-y", color=(.3, .32, .38), bevel=0)
                pipe(m, [(s * 2.9, DECK - .2, z0), (s * 2.9, DECK - .2, z1)], .08, "rust" if s > 0 else "steel", .8, 4)
                bundle(m, [(s * 2.6, DECK - .1, z) for z in np.linspace(z0, z1, 6)], 2, .035)
                for z in np.arange(3, 36, 5.5):
                    light_bar(m, (s * 1.6, DECK - .12, z - .8), (s * 1.6, DECK - .12, z + .8), "lamp_cold" if s > 0 else "lamp_warm", .08)
            for z in np.arange(1.4, 37, 2.8):
                plain(m, x0 + .1, x1 - .1, DECK - .2, DECK, z - .1, z + .1, "steel", .7, "+y", bevel=0)
        for z in np.arange(3, 36, 5.5):
            m.glow((-1.6, DECK - .7, z), NEON["lamp_warm"], .55)
            m.glow((1.6, DECK - .7, z), NEON["lamp_cold"], .55)
    thing("Railway", "Deck", deck)

    def train_up(m):
        with m.at(0, TRACK, 20):
            metro(m, 2.9, 24, 3.3)
    thing("Railway", "Train", train_up)

    def gates(m):
        """Where the track goes into the houses at both ends."""
        for side, z in (("+z", 0), ("-z", 37)):
            with wall(m, side, z, 0, TRACK), m.thin():
                portal(m, 6.4, 4.1)
    k.look(gates, "gates")


def portal(m, w, h):
    m.quad((-w / 2, 0, .03), (w / 2, 0, .03), (w / 2, h, .03), (-w / 2, h, .03), "void")
    for x in (-w / 2, w / 2):
        put(m, x, 0, .08, (.3, h + .3, .16), RAW, .8, .02, skip="-z-y")
    put(m, 0, h, .08, (w, .3, .16), RAW, .8, .02, skip="-z-x+x")
    m.tube([(-w / 2 + .2, 0, .1), (-w / 2 + .2, h - .2, .1), (w / 2 - .2, h - .2, .1), (w / 2 - .2, 0, .1)], .035, "neon_amber", .9, 6)


def metro(m, w, long, h):
    """A carriage along Z with its doors shut and its lights on, on the spot where it stands."""
    body, a = (.60, .63, .70), w / 2
    shape = [(-a, .28), (a, .28), (a, h - .45), (a - .1, h - .2), (a - .4, h), (-a + .4, h), (-a + .1, h - .2), (-a, h - .45)]
    m.prism(shape, -long / 2, long / 2, "enamel", body)
    with m.unseen():
        plain(m, -a, a, 0, .28, -long / 2, long / 2, "enamel", 1, "+y", bevel=0)
    m.core([(x, y, z) for x in (-a + .05, a - .05) for y in (.05, h - .5) for z in (-long / 2 + .05, long / 2 - .05)])
    with m.thin():
        plain(m, -a + .25, a - .25, 0, .28, -long / 2 + .1, long / 2 - .1, "enamel", .3, "+y-y", bevel=0)
        n = max(1, round(long / 6))
        for s in (-1, 1):
            with m.at(s * a, 0, 0, ry=90 * s):
                z = .006
                m.beam((-long / 2, .62, z), (long / 2, .62, z), .02, .09, "neon_cyan")
                m.quad((-long / 2, .72, z), (long / 2, .72, z), (long / 2, .86, z), (-long / 2, .86, z), "paint_yellow", .8)
                for i in range(n):
                    at = -long / 2 + long * (i + .5) / n
                    for x in (-.45, .45):  # The two leaves of a door.
                        m.quad((at + x - .43, .32, z * 2), (at + x + .43, .32, z * 2), (at + x + .43, 2.35, z * 2), (at + x - .43, 2.35, z * 2), "enamel", (.42, .45, .52))
                        m.quad((at + x - .28, 1.15, z * 3), (at + x + .28, 1.15, z * 3), (at + x + .28, 2.1, z * 3), (at + x - .28, 2.1, z * 3), "lamp_cold", .55)
                    put(m, at, 2.42, .03, (1.9, .07, .06), "neon_amber", .9, skip="-z")
                    for x in (-1.85, 1.85):
                        m.quad((at + x - .75, 1.15, z), (at + x + .75, 1.15, z), (at + x + .75, 2.1, z), (at + x - .75, 2.1, z), "lamp_cold", [(.28, .3, .34)] * 2 + [(.62, .64, .68)] * 2)
                        for y0, y1 in ((1.08, 1.15), (2.1, 2.17)):
                            put(m, at + x, y0, .012, (1.64, y1 - y0, .024), SOFT, (.12, .13, .16), skip="-z")
                    m.glow((at, 1.6, .8), NEON["lamp_cold"], .5)
        for s in (-1, 1):
            with m.at(0, 0, s * long / 2, ry=0 if s > 0 else 180):
                m.quad((-a + .25, 1.2, .006), (a - .25, 1.2, .006), (a - .35, 2.3, .006), (-a + .35, 2.3, .006), "window_dark")
                with m.at(0, h - .55, .01):
                    picture(m, "sign_wide", 9, 1.4, .35)
                for x in (-.95, .95):
                    put(m, x, .75, .03, (.4, .18, .06), "lamp_cold" if s > 0 else "neon_pink", .9, .02, skip="-z")


# --- What stands in the way ---

def boxed(m, w, h, d, mat, seed, light="lamp_warm", look="food", tint=.9):
    """A small house with a shop on each long side."""
    deep = min(.5, d * .3)
    side = lambda s: [shop_hole(-w / 2 + .35, w / 2 - .35, min(2.3, h - .45), seed + s, light, look, .55, y0=.85, deep=deep)]
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, mat, {"+z": side(0), "-z": side(1)}, "-y", (0, 0), tint, "roof_felt", drips=1)


def noodle_bar(m, w, d, h):
    boxed(m, w, h, d, TILES, 740)
    for ry in (0, 180):
        with m.at(ry=ry), m.at(0, h - .3, d / 2):
            awning(m, w - .2, .8, .28, TARPS[0])
    with m.at(0, h, 0), m.thin():
        for ry in (0, 180):
            with m.at(ry=ry), m.at(0, .1, -.2):
                billboard(m, "sign_wide", 1, .95, .15, .8, .3, "neon_pink")
    for s in (-1, 1):
        with m.at(s * w / 2, 1.9, 0, ry=90 * s):
            sign(m, "sign_square", 0, .9, .5)


def kiosk(m, w, d, h):
    boxed(m, w, h, d, PLATES, 750, "lamp_cold", "goods")
    for s, cell in ((1, 11), (-1, 15)):
        with m.at(s * w / 2, 1.8, 0, ry=90 * s):
            sign(m, "sign_square", cell, 1.1, .5)


def booth(m, w, d, h):
    """Where tickets are sold: windows on all sides."""
    look = lambda a, seed: [shop_hole(-a / 2 + .3, a / 2 - .3, 2.1, seed, "lamp_cold", "bare", .5, y0=1.0, deep=.4)]
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, PLATES, {"+z": look(w, 760), "-z": look(w, 761), "+x": look(d, 762), "-x": look(d, 763)}, "-y", (0, 0), .95, "metal_panels", drips=0)
    with m.thin():
        for s in range(4):
            a, b = (w, d) if s % 2 == 0 else (d, w)
            with m.at(ry=90 * s), m.at(0, 2.38, b / 2):
                put(m, 0, 0, .02, (a + .08, .16, .04), "neon_cyan", .8, skip="-z")


def pillar(m, w, d, h):
    h = 8.6 - 3.0 if h > 5.5 else h
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, TILES, None, "-y+y", (0, 0), .95, drips=0)
    with m.thin():
        for s in range(4):
            with m.at(ry=90 * s), m.at(0, 0, w / 2):
                put(m, 0, 2.75, .02, (w + .08, .2, .04), "neon_cyan", .8, skip="-z")
                put(m, 0, 0, .012, (w + .05, .25, .024), RAW, .6, .005, skip="-z-y")
                if s % 2 == 0:
                    with m.at(0, 1.55, 0):
                        poster(m, m.r.randrange(15), .62)


def pier(m, w, d, h):
    mass(m, -w / 2, w / 2, 0, DECK, -d / 2, d / 2, PANEL, None, "-y+y", (0, 0), .9, drips=1)
    plain(m, -2.6, 2.6, DECK - .5, DECK - .01, -.9, .9, PANEL, .85, "+y", bevel=.06)
    with m.thin():
        for s in range(4):
            with m.at(ry=90 * s), m.at(0, 0, w / 2):
                for i in range(5):
                    put(m, -w / 2 + w * (i + .5) / 5, .02, .004, (w / 10, .5, .008), "paint_yellow", .9, skip="-z")
                m.beam((-w / 2, 2.7, .02), (w / 2, 2.7, .02), .03, .06, ("neon_pink", "neon_violet")[s % 2])
                with m.at(m.r.uniform(-.25, .25), 1.5, 0):
                    poster(m, m.r.randrange(16), .62, m.r.uniform(-3, 3))
    m.glow((1.4, 2.6, 0), NEON["neon_pink"], .35)
    m.glow((-1.4, 2.6, 0), NEON["neon_violet"], .35)


def ticket_gates(m, w, d, h):
    n = 5
    for i in range(n):
        x = -w / 2 + .18 + (w - .36) * i / (n - 1)
        put(m, x, 0, 0, (.34, h, d), PAINT, (.55, .6, .66), .03, skip="-y")
        with m.thin():
            put(m, x, h - .002, 0, (.2, .012, d * .8), "neon_cyan", .7)
            for s in (-1, 1):
                put(m, x, h * .6, s * (d / 2 + .003), (.16, .16, .01), "neon_green" if i % 2 else "neon_amber", .8)
        if i + 1 < n:
            put(m, x + (w - .36) / (n - 1) / 2, .1, 0, ((w - .36) / (n - 1) - .34, h - .25, .08), PAINT, (.16, .3, .36), skip="-x+x")
    m.glow((0, 1.7, 1.0), NEON["neon_cyan"], .4)


def projector(m, w, d, h):
    """The plinth in the market square. The picture stands in the air, over every head."""
    o = lambda r, y0, y1, mat, c: m.lathe([(r, y0), (r, y1)], mat, c, 8, False, 22.5)
    o(w / 2 * 1.05, 0, h - .25, PANEL, .8)
    o(w / 2 * .95, h - .25, h, PAINT, (.3, .32, .38))
    m.core([(math.sin(t) * 1.15, y, math.cos(t) * 1.15) for t in np.linspace(0, 2 * math.pi, 8, endpoint=False) for y in (.05, h - .05)])
    with m.thin():
        m.lathe([(w / 2 * 1.06, h - .33), (w / 2 * 1.06, h - .26)], "neon_amber", 1, 8, False, 22.5, caps=False)
        with m.at(0, h + .004, 0, basis=turn((1, 0, 0), -90)):
            for r, mat in ((1.0, "neon_cyan"), (.7, "neon_amber"), (.4, "neon_cyan")):
                hoop(m, r - .07, r, mat, .9, 20)
        for ry in (20, 110):
            with m.at(0, 7.0, 0, ry=ry):
                picture(m, "hologram", 0, 8.0, 4.5)
    m.glow((0, 5.6, .3), (0.35, 0.8, 1.0), 1.0)
    for s in (-1, 1):
        m.glow((s * 2.0, 2.2, 0), NEON["neon_amber"], .8)


def shelter(m, w, d, h):
    """Where buses stop: a wall with a screen, a bench and a roof."""
    plain(m, -w / 2, w / 2, 0, h, -d / 2, -d / 2 + .16, PLATES, .9, "-y")
    plain(m, -w / 2, w / 2, h - .1, h + .06, -d / 2, d / 2 + .3, PAINT, 1, color=(.32, .34, .4))
    for s in (-1, 1):
        plain(m, *sorted((s * w / 2, s * (w / 2 - .08))), 0, h - .1, -d / 2 + .16, d / 2, PAINT, 1, "-y", color=(.3, .33, .4))
    with m.at(0, 0, .05):
        bench(m, 2.6)
    with m.at(0, 1.55, -d / 2 + .16):
        sign(m, "screen", 1, 1.0, .6)
    with m.at(0, 1.4, -d / 2, ry=180):
        sign(m, "sign_wide", 2, .7, .6, tube="neon_cyan")
    with m.thin():
        light_bar(m, (-1.6, h - .2, .1), (1.6, h - .2, .1), "lamp_cold", .07, .6)


def crate_row(m, w, d, h):
    """Cases in two layers, as wide as the plan says."""
    if d > w:
        with m.at(ry=90):
            return crate_row(m, d, w, h)
    n = max(1, round(w / .85))
    for row, (y, high) in enumerate(((0, .58), (.58, h - .58))):
        for i in range(n):
            with m.at(-w / 2 + w * (i + .5) / n, y, 0):
                crate(m, (w / n - .02 - .03 * ((i + row) % 2), high, d - .04 * ((i + row) % 3)), m.r.choice(((.62, .66, .68), (.5, .42, .6), (.7, .5, .35), (.35, .5, .55))))


def machine_row(m, w, d, h):
    """Drink machines side by side; back to back where there is room."""
    if d > w:
        with m.at(ry=90 if m.turned else -90):
            return machine_row(m, d, w, h)
    n = max(1, int(w / 1.05))
    for ry in (0, 180) if d > 1.5 else (0,):
        with m.at(ry=ry):
            for i in range(n):
                with m.at((i - (n - 1) / 2) * 1.06, 0, 0 if d > 1.5 else -d / 2 + .02):
                    vending(m, f"{m.origin[0]:.1f} {i} {ry}", i * 3 + (ry > 0))
            m.glow((0, 1.3, 1.2), NEON["lamp_cold"], .45)


def containers(m, w, d, h):
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, "corrugated", None, "-y", (0, 0), 1.0, "metal_panels", drips=1)
    with m.thin():
        for x in (-w / 2, w / 2):
            for z in (-d / 2, d / 2):
                plain(m, x - .05, x + .05, 0, h + .02, z - .05, z + .05, PAINT, 1, "-y", color=(.6, .4, .2), bevel=.01)
    with m.at(0, 1.2, d / 2), m.thin():
        poster(m, 11, .6)


def metro_here(m, w, d, h):
    metro(m, w, d, h)


def along(draw):
    """For parts that are made with their long side along X."""
    def turned(m, w, d, h):
        with m.at(ry=90 if d > w else 0):
            draw(m, max(w, d), min(w, d), h)
    return turned


def van(m, w, d, h):
    with m.at(ry=90 if w > d else 180):
        box_van(m, m.r.choice(((.62, .5, .42), (.5, .56, .62), (.6, .6, .56))), m.r.choice((3, 11, 12)))


DRAWN = {
    "projector": projector, "booth": booth, "pillar": pillar, "gates": ticket_gates, "train": metro_here, "pier": pier, "bar": noodle_bar, "containers": containers, "kiosk": kiosk, "shelter": shelter,
    "crates": crate_row, "machines": machine_row, "van": van, "planter": along(lambda m, w, d, h: planter(m, w, d, h)), "skip": along(lambda m, w, d, h: skip(m, w)),
    "cart": along(lambda m, w, d, h: stall(m, 808, w, d, h)),
}
# Stalls sell to the middle of their square or street.
FACING = {(-14, -18.5): -90, (-25.5, -9.5): 180, (-26.5, -20): 90, (23.9, 36): -90, (20.6, 29): 90}


def covers():
    for i, (name, x, z, w, d, h, turned) in enumerate(plan.COVERS):
        y = plan.floor_at(x, z)
        y = plan.floor_at(x - .6, z) if y is None else y

        def draw(m):
            if name == "machines":
                # Their backs are to the wall: east of them, or west.
                m.turned = plan.floor_at(x - .7, z) is None
            with m.at(x, y, z, ry=0 if name != "stall" else FACING[x, z]):
                stall(m, 800 + i, w, d, h, "lamp_cold" if x > 6 else "lamp_warm") if name == "stall" else DRAWN[name](m, w, d, h)
        thing("Covers", name, draw)


# --- What hangs and stands in each area ---

def lantern_line(m, a, b, n=6, mats=("neon_amber", "neon_pink"), sag=.5, strength=.5):
    lantern_row(m, a, b, n, sag, mats)
    m.glow((np.add(a, b)) / 2 - UP * (sag + .6), NEON[mats[0]], strength)


def areas():
    def market(m):
        for z in (-22, -18, -11, -7):
            lantern_line(m, (-29, 5.6, z), (-9, 5.8, z + 1), 9, ("neon_amber", "neon_pink"), .9, .7)
        for x, z, ry in ((-27.8, -5.2, 135), (-10.2, -23.8, -45)):
            with m.at(x, 0, z, ry=ry):
                street_lamp(m, mat="lamp_warm")
    thing("Areas", "Market", market)

    def terrace(m):
        # A rail beside the planter; the rest of the edge is open.
        rail(m, [(-29, 3, -25), (-26.6, 3, -25)], -1, PAINT, .5)
        with m.at(-28.4, 3, -31.5):
            barrel(m, (.6, .42, .3))
        lantern_line(m, (-29, 7.2, -29), (-21, 7.0, -29), 5)
    thing("Areas", "Terrace", terrace)

    def station(m):
        y, low = 8.6, 3.0
        with m.thin():
            for x in (14, 18.7, 23.5):
                for z in np.arange(-34.5, -17, 3.6):
                    light_bar(m, (x, y - .5, z), (x, y - .5, z + 2.4), "lamp_cold", .1)
            stripe(m, 25.75, 25.95, -35.9, -15.1, "paint_yellow", 1, low + .006)
            stripe(m, 25.5, 25.56, -35.9, -15.1, "neon_cyan", .7, low + .006)
            for s, z in (("+z", -36), ("-z", -15)):
                with wall(m, s, z, 27.3, low):
                    portal(m, 3.1, 3.7)
            pipe(m, [(12.2, y - .6, -35.9), (12.2, y - .6, -15.1)], .12, "steel")
            duct(m, [(21.2, y - .6, -35.9), (21.2, y - .6, -15.1)], .6, .4)
        for x in (14, 18.7, 23.5):
            for z in (-33, -27.5, -22, -17):
                m.glow((x, y - 1.2, z), NEON["lamp_cold"], .8)
        # A board with the next trains, over the middle.
        for ry in (0, 180):
            with m.at(20.3, 6.3, -21.2, ry=ry), m.at(0, 0, .02):
                sign(m, "screen", 2, 1.5, .5, .12)
        with m.thin():
            for x in (19.4, 21.2):
                m.tube([(x, 7.0, -21.2), (x, y, -21.2)], .025, "steel", .6, 6)
        with m.at(11.3, low, -27.5, ry=90):
            bench(m, 2.0)
        with m.at(20.4, low, -35.7):
            bench(m, 2.0)
    thing("Areas", "Station", station)

    def square(m):
        with m.at(28, 6.4, -1, ry=-90):
            sign(m, "screen", 1, 3.6, 1.2, .3, tube="neon_cyan")
        for x, z, ry in ((11.6, -5.2, 45), (27.3, 3.4, -135)):
            with m.at(x, 0, z, ry=ry):
                street_lamp(m, mat="lamp_cold")
        with m.at(17, 7.9, -5.9):
            sign(m, "sign_wide", 15, .9, .8, tube="neon_cyan")
        # Flush lights that lead to the stairs.
        for x in (14.3, 19.7):
            stripe(m, x - .05, x + .05, -5.9, 3.8, "neon_cyan", .6, .006)
    thing("Areas", "Square", square)

    def court(m):
        for z in (-25.4, -21, -16, -9):
            lantern_line(m, (-5, 6.3, z), (7, 6.5, z + .6), 6, ("neon_pink", "lamp_warm"), .6, .6)
        for x, z in ((.9, -14.2), (3.1, -14.2), (5.1, -14.2)):
            with m.at(x, 1.5, z):
                stool(m, TARPS[int(x) % 5])
        with m.at(-4.2, 1.5, -26.2, ry=45):
            street_lamp(m, mat="lamp_warm")
    thing("Areas", "Court", court)

    def garden(m):
        # Beds with tall grass by the walls, and a gate of light in front of the steps.
        for x, z, ry in ((6.3, -37, 90), (-4.5, -38.6, 90), (-8.2, -51.3, 0), (8.0, -51.3, 0), (0, -51.4, 0)):
            with m.at(x, 3, z, ry=ry):
                planter(m, 2.4, .8, .7)
        for x in (-4.85, -.65):
            plain(m, x - .1, x + .1, 3, 6.4, -33.2, -33.0, PAINT, .5, "-y")
        plain(m, -5, -.5, 6.0, 6.25, -33.2, -33.0, PAINT, .5)
        with m.thin():
            for z, s in ((-33.0, 1), (-33.2, -1)):
                m.tube([(-4.7, 3.1, z + s * .03), (-4.7, 5.9, z + s * .03), (-.8, 5.9, z + s * .03), (-.8, 3.1, z + s * .03)], .03, "neon_pink", 1, 6)
        m.glow((-2.7, 4.8, -33.1), NEON["neon_pink"], .6)
        for a, b in (((-9, 8.4, -50), (9, 8.2, -46)), ((-9, 8.2, -44), (9, 8.4, -49)), ((-5, 7.8, -36), (7, 7.8, -37))):
            lantern_line(m, a, b, 8, ("lamp_warm", "neon_pink"), .8, .7)
        for x in (-5.5, 0, 5.5):
            m.glow((x, 6.0, -47), NEON["lamp_warm"], .7)
    thing("Areas", "Garden", garden)

    def street(m):
        for x, z, ry in ((-5.6, 2.6, 90), (5.6, 21.5, -90), (-5.6, 28.5, 90), (5.6, 5.8, -90)):
            with m.at(x, 0, z, ry=ry):
                street_lamp(m, mat="lamp_warm" if x < 0 else "lamp_cold")
        for z in np.arange(1.5, 36, 2.6):
            for x in (-3.6, 3.6):
                stripe(m, x - .06, x + .06, z, z + 1.4, "road_paint", (.95, .66, .16))
        for x in np.arange(-5.2, 5.6, 1.1):
            stripe(m, x - .27, x + .27, 8.2, 10.6, "road_paint", .9)
        for x, z in ((-4.6, 16), (4.4, 12), (2.2, 29), (-3.9, 33), (2, 46), (-22, 41)):
            with m.at(x, 0, z):
                manhole(m)
        for x, z0, z1 in ((-5.7, 15, 26), (5.7, 17, 23), (-28.6, 35, 44), (-19.3, 23, 31), (-25.0, -2, 8)):
            stripe(m, x - .14, x + .14, z0, z1, "grating", .7, .006)
    thing("Areas", "Street", street)

    def alley(m):
        """The fire stairs: landings and flights along the western wall, over every head."""
        x0, x1 = -29.0, -27.5
        for y, a, b in ((3.1, 4.6, 8.4), (5.9, -2.4, .4)):
            grated_deck(m, x0, x1, y, a, b, mat=PAINT)
            with m.unseen():
                plain(m, x0, x1, y - .25, y, a, b, PAINT, bevel=0)
            rail(m, [(x1, y, b), (x1, y, a)], -1, PAINT, .5)
            with m.thin():
                for z in (a + .4, b - .4):
                    m.beam((x0 + .02, y - 1.1, z), (x1 - .2, y - .3, z), .08, .1, "steel", .7, up=(0, 0, 1))
                light_bar(m, (-28.2, y - .42, (a + b) / 2 - .8), (-28.2, y - .42, (a + b) / 2 + .8), "lamp_warm")
            m.glow((-27.8, y - .9, (a + b) / 2), NEON["lamp_warm"], .6)
        with m.at(-28.3, 3.1, 2.5):
            steel_stairs(m, 1.2, 2.8, 4.2, PAINT)
        for z, y in ((22, 7.6), (30, 7.9)):
            lantern_line(m, (-24, y, z), (-19, y - .2, z - .5), 4)
        for z in (-1, 6):
            lantern_line(m, (-29, 8.3, z), (-24.5, 8.2, z), 4)
        lantern_line(m, (-29, 7.9, 40), (-19, 7.6, 41), 6)
        lantern_line(m, (-14, 7.0, 2), (-10, 7.0, -1), 3)
        for x, z, ry, seed in ((-23.95, 17, 90, "n2"), (-28.95, 36, 90, "n4")):
            with m.at(x, 0, z, ry=ry):
                bags(m, seed, 2)
        for x, z in ((-19.5, 32), (-28.5, 13.4), (-10.4, -3.4)):
            with m.at(x, 0, z):
                barrel(m, (.55, .4, .3))
        # Steps to the roof, and washing on a line.
        p = cable(m, (-24, 5.6, 24.5), (-19, 5.8, 25.5), .25)
        with m.thin():
            for i, c in ((3, TARPS[1]), (5, (.7, .68, .64)), (7, TARPS[0]), (9, TARPS[3])):
                with m.at(*p[i], ry=10):
                    for flip in (False, True):
                        m.face([(-.3, -.75, 0), (.3, -.75, 0), (.3, 0, 0), (-.3, 0, 0)], "tarp", c, flip=flip)
    thing("Areas", "Alley", alley)

    def arcade(m):
        for z in np.arange(28, 43, 3.6):
            lantern_line(m, (19, 4.6, z), (26, 4.6, z), 4, ("neon_cyan", "neon_violet"), .35, .5)
        for a, b in (((11.5, 7.0, 15), (17, 7.0, 16)), ((13, 7.2, 18.2), (25, 7.2, 23.5))):
            lantern_line(m, a, b, 5, ("neon_cyan", "neon_violet"))
        with m.at(25.6, 0, 44.6, ry=-135):
            street_lamp(m, mat="lamp_cold")
    thing("Areas", "Arcade", arcade)

    def depot(m):
        for x, z, ry in ((-8.4, 42, 45), (10.3, 42, -45), (-8.4, 51.3, 135), (10.3, 51.3, -135), (-18, 48.3, 180), (18, 48.3, 180)):
            with m.at(x, 0, z, ry=ry):
                street_lamp(m, mat="lamp_warm" if x < 0 else "lamp_cold")
        for x in (-7, 9):
            stripe(m, x - .08, x + .08, 42.5, 51.5, "paint_yellow", .9)
        stripe(m, -7, 9, 51.3, 51.46, "paint_yellow", .9)
        for a, b in (((-9, 8.0, 46), (11, 8.2, 44)), ((-9, 8.2, 50), (11, 8.0, 51))):
            lantern_line(m, a, b, 8, ("neon_pink", "neon_violet"), .8, .7)
    thing("Areas", "Depot", depot)

    def lanes(m):
        """The streets of the defenders beside their start."""
        for a, b in (((-25, 7.6, -46), (-9, 7.6, -45)), ((-25, 7.4, -38), (-21, 7.4, -37)), ((-18, 6.6, -38.5), (-13, 6.6, -39))):
            lantern_line(m, a, b, 5)
        lantern_line(m, (9, 7.6, -46), (22, 7.6, -45), 6, ("neon_cyan", "neon_violet"))
        for x, z, ry, mat in ((-24.4, -47.4, 45, "lamp_warm"), (21.4, -47.4, -45, "lamp_cold"), (-9.6, -47.4, -45, "lamp_warm")):
            with m.at(x, 3, z, ry=ry):
                street_lamp(m, mat=mat)
    thing("Areas", "Lanes", lanes)


def strongest(glows, most=130):
    """Lights of one colour that stand close together become one."""
    kept = []
    for at, color, strong in sorted(glows, key=lambda g: -g[2]):
        near = [q for q in kept if q[1] == color and np.linalg.norm(q[0] - at) < 3.5]
        if near:
            near[0][2] = min(1.2, near[0][2] + strong * .3)
        else:
            kept.append([at, color, strong])
    kept = sorted(kept, key=lambda g: -g[2])[:most]
    print(f"{len(glows)} lights, {len(kept)} kept")
    return kept


if __name__ == "__main__":
    floors()
    terrace_wall()
    build()
    ceilings()
    site_signs()
    viaduct()
    covers()
    areas()
    m.flat = {"asphalt", "cast_floor", "road_paint", "street_tiles", "posters", "screen", "sign_square", "sign_tall", "sign_wide", "hologram", "glass", "window_warm",
              "lamp", "lamp_cold", "lamp_warm", "neon_amber", "neon_cyan", "neon_green", "neon_pink", "neon_violet", "neon_white"}
    m.save("neon_bomb")
    m.rough().save("neon_bomb_mirror")
    on_floor = lambda spots: [(x, plan.floor_at(x, z), z) for x, z in spots]
    attackers, defenders = on_floor(plan.ATTACKERS), on_floor(plan.DEFENDERS)
    write_scene(k, ["neon_bomb", "neon_skyline"], (0, 0, 46), (EAST_END, SOUTH_END), attackers, defenders, attackers + defenders,
                on_floor([(3.2, 18), (-17, -13), (20, -28), (1, -22)]), on_floor([(3, 46), (3, -46)]), bomb_sites=[(*box, plan.floor_at(box[0] + .1, box[2] + .1)) for box in plan.SITES.values()],
                glows=strongest(m.glows), scenes=[("Traffic", "world/neon_traffic.tscn")],
                targets=[("Street", (-3.5, .01, 14), 1, ""), ("Market", (-17, .01, -12), 1, "strafes = true\n"), ("Station", (20.5, 3.01, -33), 1, ""), ("Court", (-3, 1.51, -23), 1, ""), ("Shooting", (-22, .01, -6), 2, "")])
