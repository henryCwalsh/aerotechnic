"""Azulejo: a tiled town by the sea, for the bomb. Where everything is stands in
azulejo_plan.py; this fills the space between the ways with houses and draws them.

    python3 art/maps/azulejo.py"""
import random

import map_textures  # Its import tells the kit how big every texture is.
import azulejo_plan as plan
from mapkit import *
from mapkit import _f

WEST_END, EAST_END, NORTH_END, SOUTH_END = -43.0, 43.0, -50.0, 52.0
DEEP = -4.0
STOREY = 2.9
RANDOM = random.Random(11)
WHITE = (1.0, 1.0, 1.0)
PAINTS = [WHITE, WHITE, (1.0, 0.86, 0.56), (1.0, 0.76, 0.66), (0.78, 0.90, 1.0), (1.0, 0.68, 0.52), (0.84, 0.95, 0.80), WHITE, (1.0, 0.90, 0.72)]
SHUTTERS = [(0.35, 0.62, 0.62), (0.28, 0.42, 0.85), (0.45, 0.72, 0.42), (0.9, 0.40, 0.26), (0.75, 0.80, 0.86)]
FLOWERS = [(1.0, 0.30, 0.55), (1.0, 0.22, 0.16), (1.0, 0.72, 0.2), (0.85, 0.45, 1.0)]

m = Model((22.0, 20.4))
far = Model((90.0, 90.0))
k = Map("Azulejo", m)
count = 0


def title(name):
    global count
    count += 1
    return "%s%d" % (name.title().replace(" ", ""), count)


def solid(group, name, x0, x1, y0, y1, z0, z1):
    k.add(group, title(name), ((x0 + x1) / 2, y0, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))


def hull(group, name, points):
    points = [vec(*p) for p in points]
    foot = sum(points) / len(points)
    k._node(group, title(name), foot, 0, "hull", [("points", f"PackedVector3Array({', '.join(f'{v:.4g}' for p in points for v in p - foot)})")])
    k.out[-1] = k.out[-1].replace("shown = false\n", "")


def block(x0, x1, y0, y1, z0, z1, mat, color=1.0, model=None, **more):
    model = model or m
    with model.at((x0 + x1) / 2, y0, (z0 + z1) / 2):
        model.box((x1 - x0, y1 - y0, z1 - z0), mat, color, **more)


# --- The ground ---

PAVED = {
    "attackers": "calcada", "square": "calcada_wave", "site A": "calcada", "defenders": "calcada", "arcade": "flagstone", "arcade east door": "flagstone", "spawn arch": "flagstone",
    "cellar": "flagstone", "cellar link": "flagstone", "cellar link steps": "flagstone", "cellar stairs": "flagstone", "site B": "paving", "south opening": "paving", "north door": "paving",
    "alley east door": "paving", "north landing": "calcada", "short": "calcada", "short door": "calcada", "courtyard": "calcada",
}
STEPPED = ("north steps", "short steps", "arcade west steps", "cellar stairs", "B steps", "cellar link steps")
TURNS = {plan.NORTH: 0, plan.EAST: -90, plan.SOUTH: 180, plan.WEST: 90}


def patch(x0, x1, z0, z1, y, mat, color=1.0):
    m.quad((x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), mat, color)


def ground():
    solid("Ground", "Deep", WEST_END, EAST_END, DEEP, -1.5, NORTH_END, SOUTH_END)
    for name, floor in plan.FLOORS.items():
        x0, x1, z0, z1, y = floor[:5]
        mat = PAVED.get(name, "cobble")
        # The cobbles of the kit are for a dark castle.
        tone = np.multiply({"cobble": (1.0, 0.97, 0.92), "paving": (1.0, 0.92, 0.84), "flagstone": (1.0, 0.96, 0.9)}.get(mat, 1.0), RANDOM.uniform(0.95, 1.0))
        if len(floor) == 5:
            if y > -1.5:
                solid("Ground", name, x0, x1, -1.5, y, z0, z1)
            patch(x0, x1, z0, z1, y, mat, tone)
            continue
        end, way = floor[5:]
        if y > -1.5:
            solid("Ground", name, x0, x1, -1.5, y, z0, z1)
        wide, deep = (x1 - x0, z1 - z0) if way in (plan.NORTH, plan.SOUTH) else (z1 - z0, x1 - x0)
        foot = ((x0 + x1) / 2, y, (z0 + z1) / 2)
        k.add("Ground", title(name), foot, (wide, end - y, deep), TURNS[way], True) if end > y else k.add("Ground", title(name), (foot[0], end, foot[2]), (wide, y - end, deep), TURNS[way] + 180, True)
        up = end > y
        with m.at(foot[0], min(y, end), foot[2], ry=TURNS[way] + (0 if up else 180)):
            if name in STEPPED:
                m.stairs(wide, abs(end - y), deep, "stone_trim", (1.0, 0.98, 0.94), 0.15)
                # The top step ends at the ramp's end; its riser hides the gap.
            else:
                h = abs(end - y)
                m.quad((-wide / 2, 0, deep / 2), (wide / 2, 0, deep / 2), (wide / 2, h, -deep / 2), (-wide / 2, h, -deep / 2), mat, tone)


# --- Houses ---

class House:
    def __init__(self, x0, x1, z0, z1, low, top, lid=None):
        self.box = (x0, x1, z0, z1)
        self.low, self.top, self.lid = low, top, lid
        self.paint = RANDOM.choice(PAINTS)
        self.shutter = RANDOM.choice(SHUTTERS)
        self.tiles = RANDOM.choice(("azulejo", "azulejo", "azulejo_gold"))
        self.tiled = RANDOM.random() < 0.22  # All of the front, not only its foot
        self.flat = min(x1 - x0, z1 - z0) < 3.4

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
            open_ = [True] * (len(xs) - 1)
            for bottom in range(top, len(free)):
                open_ = [o and f for o, f in zip(open_, free[bottom])]
                tall, start = zs[bottom + 1] - zs[top], None
                for i, o in enumerate(open_ + [False]):
                    if o and start is None:
                        start = i
                    if not o and start is not None:
                        wide = xs[i] - xs[start]
                        # Square houses look better than long walls.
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


def near_floor(x0, x1, z0, z1):
    """The highest floor beside a rectangle."""
    spots = [(x, z) for i in range(21) for x, z in ((x0 + (x1 - x0) * i / 20, z0 - .2), (x0 + (x1 - x0) * i / 20, z1 + .2), (x0 - .2, z0 + (z1 - z0) * i / 20), (x1 + .2, z0 + (z1 - z0) * i / 20))]
    return max([plan.floor_at(*s) for s in spots if plan.floor_at(*s) is not None], default=0.0)


def build_houses():
    houses = []
    for x0, x1, z0, z1 in leftovers():
        nx, nz = max(1, round((x1 - x0) / 7.5)), max(1, round((z1 - z0) / 7.5))
        if x1 - x0 < 9.5:
            nx = 1
        if z1 - z0 < 9.5:
            nz = 1
        for i in range(nx):
            for j in range(nz):
                a, b = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx
                c, d = z0 + (z1 - z0) * j / nz, z0 + (z1 - z0) * (j + 1) / nz
                storeys = RANDOM.choice((2, 2, 2, 3))
                houses.append(House(a, b, c, d, DEEP, round(near_floor(a, b, c, d) + storeys * STOREY + RANDOM.uniform(0.1, 0.6), 2)))
    for x0, x1, z0, z1, high, form in plan.LIDS:
        workshop = form == "flat" and high == 6.0
        houses.append(House(x0, x1, z0, z1, high, high + (0.55 if workshop else RANDOM.uniform(1.6, 2.6)), form))
    return houses


SIDES = {"z+": (0, 1), "z-": (0, -1), "x+": (1, 0), "x-": (-1, 0)}


def edges(house, houses):
    """Every stretch of every side, with what is in front of it:
    (side, from, to, kind, floor at from, floor at to, other)."""
    x0, x1, z0, z1 = house.box
    for side, (ax, az) in SIDES.items():
        a, b = (x0, x1) if az else (z0, z1)
        line = (z1 if az > 0 else z0) if az else (x1 if ax > 0 else x0)
        cuts = {a, b}
        for box in [h.box for h in houses] + [f[:4] for f in plan.FLOORS.values()]:
            if (box[2] <= line <= box[3]) if az else (box[0] <= line <= box[1]):
                cuts |= {v for v in (box[:2] if az else box[2:4]) if a < v < b}
        cuts = sorted(cuts)
        for p, q in zip(cuts, cuts[1:]):
            at = lambda t: (t, line + az * 0.02) if az else (line + ax * 0.02, t)
            mid = at((p + q) / 2)
            others = [h for h in houses if h is not house and h.holds(*mid)]
            low = [plan.floor_at(*at(p + 0.01)), plan.floor_at(*at(q - 0.01))]
            yield side, p, q, low, others, line


def frame(side, line, p, q):
    """Places the model so that x runs along this stretch of wall as seen from outside, from 0, and +z is outwards."""
    ax, az = SIDES[side]
    if az > 0:
        return m.at(p, 0, line, ry=0)
    if az < 0:
        return m.at(q, 0, line, ry=180)
    if ax > 0:
        return m.at(line, 0, q, ry=90)
    return m.at(line, 0, p, ry=-90)


def wall(x0, x1, y0, y1, mat, color, z=0.0):
    """y0 may be a pair, for a foot that slopes."""
    a, b = y0 if isinstance(y0, tuple) else (y0, y0)
    m.face([(x0, a, z), (x1, b, z), (x1, y1, z), (x0, y1, z)], mat, color)


def strip(x0, x1, y0, h, out, mat, color=1.0):
    """A ledge along a wall, whose foot may slope."""
    a, b = y0 if isinstance(y0, tuple) else (y0, y0)
    m.face([(x0, a, out), (x1, b, out), (x1, b + h, out), (x0, a + h, out)], mat, color)
    m.face([(x0, a + h, out), (x1, b + h, out), (x1, b + h, 0), (x0, a + h, 0)], mat, np.multiply(color, 1.0))
    m.face([(x0, a, 0), (x1, b, 0), (x1, b, out), (x0, a, out)], mat, np.multiply(color, 0.8))


def window(x, y, w, h, house, shutters=True, pot=False, bars=False):
    with m.at(x, y, 0):
        m.quad((-w / 2, 0, .012), (w / 2, 0, .012), (w / 2, h, .012), (-w / 2, h, .012), "window_dark")
        t = 0.11
        for a, b, c, d in ((-w / 2 - t, -w / 2, -t, h + t), (w / 2, w / 2 + t, -t, h + t), (-w / 2, w / 2, h, h + t), (-w / 2, w / 2, -t, 0)):
            block(a, b, c, d, 0, 0.05, "stone_trim", (1.0, 0.98, 0.95), skip="-z")
        for bar in ((-.02, .02, 0, h), (-w / 2, w / 2, h * 0.62, h * 0.62 + .04)):
            block(*bar, 0.0, 0.035, "limewash", skip="-z")
        if shutters:
            for s in (-1, 1):
                a = s * (w / 2 + t + w * 0.25)
                block(a - w * .24, a + w * .24, -0.02, h + 0.02, 0.0, 0.045, "planks", np.clip(np.multiply(house.shutter, 1.7), 0, 1), skip="-z", grain=(0, 1, 0))
        if bars:
            for i in range(5):
                a = -w / 2 + w * (i + .5) / 5
                block(a - .012, a + .012, 0, h, 0.04, 0.065, "iron", skip="-z")
        if pot:
            block(-w / 2, w / 2, -0.30, -0.10, 0.02, 0.24, "clay", (1.0, 0.8, 0.7))
            flower = RANDOM.choice(FLOWERS)
            for i in range(6):
                with m.at(-w / 2 + w * (i + .5) / 6, -0.06, 0.15 + RANDOM.uniform(-.03, .05), ry=RANDOM.uniform(0, 90)):
                    m.sphere(RANDOM.uniform(.07, .12), "limewash" if i % 2 else "leaves", flower if i % 2 else (1, 1, 1), 6, 4)


def door(x, y, w, h, house):
    with m.at(x, y, 0):
        t = 0.16
        m.quad((-w / 2, 0, .012), (w / 2, 0, .012), (w / 2, h, .012), (-w / 2, h, .012), "planks", np.clip(np.multiply(house.shutter, 1.5), 0, 1), grain=(0, 1, 0))
        for a, b, c, d in ((-w / 2 - t, -w / 2, 0, h + t), (w / 2, w / 2 + t, 0, h + t), (-w / 2, w / 2, h, h + t)):
            block(a, b, c, d, 0, 0.06, "stone_trim", (1.0, 0.98, 0.95), skip="-z-y")
        block(-.02, .02, 0, h, 0, 0.03, "iron", skip="-z-y")
        for a in (-.10, .10):
            with m.at(a, h * .48, .035):
                m.sphere(.035, "gold", 1.0, 6, 4)


def balcony(side, line, p, q, x, y, w):
    """Out of reach, but bullets hit it."""
    d = 0.55
    with m.at(x, y, 0):
        block(-w / 2, w / 2, -0.14, 0, 0, d, "stone_trim", (1.0, .98, .95), skip="-z")
        for i in range(13):
            a = -w / 2 + .03 + (w - .06) * i / 12
            block(a - .01, a + .01, 0, .9, d - .05, d - .03, "iron", skip="-y")
        for a in (-w / 2 + .01, w / 2 - .03):
            for c in (.15, .35):
                block(a, a + .02, 0, .9, c - .01, c + .01, "iron", skip="-y")
            block(a, a + .03, .88, .92, 0, d - .02, "iron", skip="-z")
        block(-w / 2, w / 2, .88, .92, d - .06, d - .02, "iron")
    ax, az = SIDES[side]
    along = {"z+": p + x, "z-": q - x, "x+": q - x, "x-": p + x}[side]
    out = line + (ax + az) * d / 2
    k.add("Balconies", title("Balcony"), (along, y - .14, out) if az else (out, y - .14, along), (w, 1.06, d) if az else (d, 1.06, w))


def under_sign(side, line, p, q, x, y):
    """A window here would be behind one of the signs."""
    ax, az = SIDES[side]
    along = p + x if az > 0 or ax < 0 else q - x
    for _, sx, sy, sz, _, size in SIGNS:
        across, at = (sx, sz) if az else (sz, sx)
        if abs(at - line) < .1 and abs(across - along) < size / 2 + 1.3 and y < sy + size / 2 and sy - size / 2 < y + STOREY:
            return True
    return False


def front(house, side, line, p, q, low):
    """One stretch of a house on the street."""
    long, (a, b) = q - p, low
    if side in ("z-", "x+"):
        a, b = b, a
    a, b = a if a is not None else b, b if b is not None else a
    top, sloped = house.top, abs(a - b) > 0.05
    foot = 1.05
    over_lid = house.lid is not None
    with frame(side, line, p, q):
        if over_lid:
            wall(0, long, house.low, top, "limewash", house.paint)
        elif house.tiled and not sloped:
            wall(0, long, (a, b), a + STOREY, house.tiles, 1.0)
            wall(0, long, a + STOREY, top, "limewash", house.paint)
            strip(0, long, a + STOREY, .12, .05, "stone_trim")
        else:
            m.face([(0, a, 0), (long, b, 0), (long, b + foot, 0), (0, a + foot, 0)], house.tiles)
            wall(0, long, (a + foot, b + foot), top, "limewash", house.paint)
            strip(0, long, (a + foot, b + foot), .07, .03, "stone_trim")
        strip(0, long, (a, b), .14, .03, "stone_trim", .85) if not over_lid else None
        strip(0, long, top - .28, .28, .12, "stone_trim")
        base = house.low - 2.4 if over_lid else max(a, b)
        bays = int((long - 0.5) / 2.5)
        if long < 1.9 or (over_lid and top - house.low < 2.0):
            return
        bays = max(1, bays)
        gap = long / bays
        level = 0
        while base + (level + 1) * STOREY - .3 < top:
            for i in range(bays):
                x, y = gap * (i + .5), base + level * STOREY
                if under_sign(side, line, p, q, x, y):
                    continue
                if level == 0:
                    if over_lid or sloped:
                        continue
                    what = RANDOM.random()
                    if what < 0.42:
                        door(x, a, 1.15, 2.2, house)
                    elif what < 0.85 and not house.tiled:
                        window(x, y + 1.25, .9, 1.15, house, shutters=gap > 2.3, bars=RANDOM.random() < .5)
                elif RANDOM.random() < 0.9:
                    high = RANDOM.random() < 0.28 and not over_lid and gap > 2.2
                    window(x, y + (.1 if high else .85), .95, 2.0 if high else 1.3, house, shutters=gap > 2.2, pot=not high and RANDOM.random() < .4)
                    if high:
                        balcony(side, line, p, q, x, y + .08, 1.9)
            level += 1


INSIDE = {"cellar": ("stone", (1.5, 1.4, 1.25)), "site B": ("limewash", WHITE), "arcade": ("limewash", WHITE)}


def inner(house, side, line, p, q, low, high):
    """A stretch of wall under a roof."""
    a, b = low
    if side in ("z-", "x+"):
        a, b = b, a
    mid = (p + q) / 2
    ax, az = SIDES[side]
    spot = (mid, line + az * .05) if az else (line + ax * .05, mid)
    name = next(n for n, f in plan.FLOORS.items() if plan.inside(f, *spot))
    mat, color = INSIDE.get(name, ("limewash", (1.0, .93, .84)))
    with frame(side, line, p, q):
        if name in ("site B", "arcade"):
            h = 1.9 if name == "site B" else 1.3
            wall(0, q - p, (a, b), a + h, "azulejo" if name == "site B" else "azulejo_gold", 1.0)
            wall(0, q - p, a + h, high, mat, color)
            strip(0, q - p, a + h, .08, .03, "stone_trim")
        else:
            wall(0, q - p, (a, b), high, mat, color)


def roof(house):
    x0, x1, z0, z1 = house.box
    top = house.top
    if house.flat or house.lid:
        m.quad((x0, top, z1), (x1, top, z1), (x1, top, z0), (x0, top, z0), "clay" if not house.lid else "stone_trim", (1, .85, .75))
        return
    over, tilt = 0.32, 0.36
    a, b, c, d = x0 - over, x1 + over, z0 - over, z1 + over
    wide, deep = b - a, d - c
    h = min(wide, deep) / 2 * tilt
    if wide >= deep:
        r0, r1 = (a + deep / 2, top + h, (c + d) / 2), (b - deep / 2, top + h, (c + d) / 2)
        sides = [[(a, top, d), (b, top, d), r1, r0], [(b, top, c), (a, top, c), r0, r1], [(b, top, d), (b, top, c), r1], [(a, top, c), (a, top, d), r0]]
    else:
        r0, r1 = ((a + b) / 2, top + h, c + wide / 2), ((a + b) / 2, top + h, d - wide / 2)
        sides = [[(b, top, d), (b, top, c), r0, r1], [(a, top, c), (a, top, d), r1, r0], [(a, top, d), (b, top, d), r1], [(b, top, c), (a, top, c), r0]]
    tone = np.multiply((1.0, 0.93, 0.86), RANDOM.uniform(.88, 1.0))
    for face in sides:
        way = np.subtract(face[1], face[0])
        m.face(face, "clay", tone, grain=way)
    m.face([(a, top, c), (b, top, c), (b, top, d), (a, top, d)], "timber", 1.0)
    m.beam(r0, r1, .22, .14, "clay", np.multiply(tone, .9)) if math.dist(r0, r1) > .1 else None
    hull("Roofs", "Roof", [(x, top, z) for x in (a, b) for z in (c, d)] + [r0, r1])
    if RANDOM.random() < .55:
        x, z = x0 + (x1 - x0) * RANDOM.uniform(.25, .75), z0 + (z1 - z0) * RANDOM.uniform(.25, .75)
        block(x - .3, x + .3, top, top + h + .9, z - .3, z + .3, "limewash", WHITE)
        block(x - .38, x + .38, top + h + .9, top + h + 1.0, z - .38, z + .38, "clay")
        solid("Roofs", "Chimney", x - .3, x + .3, top, top + h + 1.0, z - .3, z + .3)


def vault(house):
    """The round ceiling of a way through, solid up to its curve."""
    x0, x1, z0, z1 = house.box
    along_x = house.lid == "x"
    w, long = (z1 - z0, x1 - x0) if along_x else (x1 - x0, z1 - z0)
    rise = min(1.1, w * .28)
    spin = -90 if along_x else 0
    half = w / 2
    r = (half * half + rise * rise) / (2 * rise)
    steps = 8
    curve = [(half - w * i / steps, house.low - rise + math.sqrt(r * r - (half - w * i / steps) ** 2) - (r - rise)) for i in range(steps + 1)]
    mid = vec((x0 + x1) / 2, 0, (z0 + z1) / 2)
    place = lambda x, y, z: mid + yaw(spin) @ vec(x, y, z)
    with m.at(*mid, ry=spin):
        for (ax, ay), (bx, by) in zip(curve, curve[1:]):
            m.face([(bx, by, long / 2), (ax, ay, long / 2), (ax, ay, -long / 2), (bx, by, -long / 2)], "limewash", (1.0, .94, .86), flip=True)
            for s in (1, -1):
                z = s * long / 2
                m.face([(bx, by, z), (ax, ay, z), (ax, house.low, z), (bx, house.low, z)], "limewash", house.paint, flip=s < 0)
                out = z + s * .06
                lift = .26
                m.face([(bx, by, out), (ax, ay, out), (ax * 1.03, ay + lift, out), (bx * 1.03, by + lift, out)], "stone_trim", (1, .98, .95), flip=s < 0)
                m.face([(ax, ay, out), (bx, by, out), (bx, by, z), (ax, ay, z)], "stone_trim", .85, flip=s < 0)
                m.face([(bx * 1.03, by + lift, out), (ax * 1.03, ay + lift, out), (ax * 1.03, ay + lift, z), (bx * 1.03, by + lift, z)], "stone_trim", 1.0, flip=s < 0)
    for (ax, ay), (bx, by) in zip(curve, curve[1:]):
        if max(house.low - ay, house.low - by) > .02:
            hull("Vaults", "Vault", [place(x, y, z) for z in (-long / 2, long / 2) for x, y in ((ax, ay), (bx, by), (bx, house.low), (ax, house.low))])


def ceiling(house):
    x0, x1, z0, z1 = house.box
    y = house.low
    m.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), "planks", .9, grain=(0, 0, 1))
    for i in range(int((x1 - x0) / 1.5)):
        x = x0 + 1.5 * (i + .5)
        block(x - .09, x + .09, y - .2, y, z0, z1, "timber", 1.3, skip="+y-z+z", grain=(0, 0, 1))


def town():
    houses = build_houses()
    for house in houses:
        x0, x1, z0, z1 = house.box
        solid("Houses" if house.lid is None else "Lids", "House", x0, x1, house.low, house.top, z0, z1)
        roof(house)
        if house.lid == "flat":
            ceiling(house)
        elif house.lid:
            vault(house)
        for side, p, q, low, others, line in edges(house, houses):
            lid = next((h for h in others if h.lid), None)
            beside = next((h for h in others if not h.lid), None)
            if low[0] is None and low[1] is None:
                if beside is None:
                    continue  # The end of the world
                if beside.top < house.top - .01:
                    with frame(side, line, p, q):
                        wall(0, q - p, max(beside.top, house.low), house.top, "limewash", house.paint)
            elif lid is None:
                front(house, side, line, p, q, low)
            else:
                if house.lid is None:
                    inner(house, side, line, p, q, low, lid.low)
                if lid.top < house.top - .01:
                    with frame(side, line, p, q):
                        wall(0, q - p, max(lid.top, house.low), house.top, "limewash", house.paint)
                if house.lid and lid.low > house.low + .01:
                    with frame(side, line, p, q):
                        wall(0, q - p, house.low, min(lid.low, house.top), "limewash", house.paint)
    return houses


# --- Things in the way. Each is drawn around its foot, inside its solid ---

def crate(w, d, h):
    m.box((w, h, d), "planks", (1.0, .92, .8), grain=(1, 0, 0))
    t = .07
    for sx in (-1, 1):
        for sz in (-1, 1):
            block(sx * w / 2 - t, sx * w / 2 + t, 0, h + .01, sz * d / 2 - t, sz * d / 2 + t, "timber", 1.5, skip="-y", grain=(0, 1, 0))
    for y in (0, h - .1):
        for s in (-1, 1):
            block(-w / 2, w / 2, y, y + .1, s * d / 2 - .02, s * d / 2 + .02, "timber", 1.5, grain=(1, 0, 0))
            block(s * w / 2 - .02, s * w / 2 + .02, y, y + .1, -d / 2, d / 2, "timber", 1.5, grain=(0, 0, 1))


def crates(w, d, h):
    low = h * .55
    crate(w, d, low)
    with m.at(0, low, 0):
        crate(w, d, h - low)


def planter(w, d, h):
    block(-w / 2, w / 2, 0, h - .32, -d / 2, d / 2, "azulejo_gold", skip="-y+y")
    for a, b, c, e in ((-w / 2 - .04, w / 2 + .04, -d / 2 - .04, -d / 2 + .1), (-w / 2 - .04, w / 2 + .04, d / 2 - .1, d / 2 + .04), (-w / 2 - .04, -w / 2 + .1, -d / 2 + .1, d / 2 - .1), (w / 2 - .1, w / 2 + .04, -d / 2 + .1, d / 2 - .1)):
        block(a, b, h - .32, h - .22, c, e, "stone_trim")
    bush(w - .15, d - .15, h - .3, .32)


def bush(w, d, y, h):
    block(-w / 2, w / 2, y, y + h * .7, -d / 2, d / 2, "leaves", 1.3, bevel=.1, skip="-y")
    flower = RANDOM.choice(FLOWERS)
    for i in range(int(w * d * 14)):
        x, z = RANDOM.uniform(-w / 2, w / 2), RANDOM.uniform(-d / 2, d / 2)
        with m.at(x, y + h * .62, z, ry=RANDOM.uniform(0, 90)):
            m.sphere(RANDOM.uniform(.06, .13), "limewash" if i % 3 == 0 else "leaves", flower if i % 3 == 0 else 1.5, 6, 4)


def kiosk(w, d, h):
    block(-w / 2, w / 2, 0, h - .45, -d / 2, d / 2, "azulejo", skip="-y+y")
    for s in range(4):
        with m.at(ry=90 * s):
            block(-w / 2 - .05, w / 2 + .05, 0, .2, d / 2 - .1, d / 2 + .05, "stone_trim", skip="-y")
            block(-w * .32, w * .32, 1.05, 2.1, d / 2, d / 2 + .03, "planks", np.multiply((.35, .62, .62), 1.5), skip="-z", grain=(0, 1, 0))
            block(-w * .36, w * .36, .97, 1.05, d / 2, d / 2 + .14, "stone_trim", skip="-z")
            m.face([(-w * .4, 2.25, d / 2 + .6), (w * .4, 2.25, d / 2 + .6), (w * .4, 2.6, d / 2), (-w * .4, 2.6, d / 2)], "cloth_cream")
            m.face([(-w * .4, 2.25, d / 2 + .6), (w * .4, 2.25, d / 2 + .6), (w * .4, 2.6, d / 2), (-w * .4, 2.6, d / 2)], "cloth_cream", .7, flip=True)
    block(-w / 2 - .1, w / 2 + .1, h - .45, h - .2, -d / 2 - .1, d / 2 + .1, "stone_trim")
    o = w / 2 + .25
    for s in range(4):
        with m.at(ry=90 * s):
            m.face([(-o, h - .2, o), (o, h - .2, o), (0, h + 1.0, 0)], "clay")
    with m.at(0, h + .95, 0):
        m.sphere(.14, "gold")


def cart(w, d, h):
    """A wagon with a round canvas. The sides reach the ground, so that nobody looks under it."""
    if w > d:
        with m.at(ry=90):
            return cart(d, w, h)
    block(-w / 2 + .12, w / 2 - .12, 0, .45, -d / 2, d / 2, "timber", 1.2, skip="-y", grain=(0, 0, 1))
    block(-w / 2, w / 2, .45, 1.05, -d / 2, d / 2, "planks", (.55, .8, .95), grain=(0, 0, 1))
    half, r = [], h - 1.05
    half = [(w / 2 * math.cos(t), 1.05 + r * math.sin(t)) for t in np.linspace(0, math.pi, 9)]
    m.prism(half, -d / 2, d / 2, "cloth_cream")
    for s in (-1, 1):
        for z in (-d * .3, d * .3):
            with m.at(s * (w / 2 - .06), .42, z, basis=turn((0, 0, 1), 90)):
                with m.at(0, -.05, 0):
                    m.cylinder(.42, .1, "timber", 1.6, 14)
                    m.cylinder(.1, .13, "iron", 1.0, 8)


def stall(w, d, h):
    if d > w:
        with m.at(ry=90):
            return stall(d, w, h)
    block(-w / 2, w / 2, 0, .95, -d / 2, d / 2, "planks", (.9, .95, 1.0), grain=(0, 1, 0), skip="-y")
    block(-w / 2 - .04, w / 2 + .04, .95, 1.0, -d / 2 - .04, d / 2 + .04, "timber", 1.6)
    block(-w / 2 + .05, w / 2 - .05, 1.0, h - .3, -d / 2 + .3, d / 2 - .3, "planks", (.55, .95, 1.5), skip="-y", grain=(0, 1, 0))
    for x in np.linspace(-w / 2 + .1, w / 2 - .1, max(2, int(w / 1.1) + 1)):
        block(x - .05, x + .05, 1.0, h - .3, -d / 2 + .25, d / 2 - .25, "timber", 1.7, skip="-y")
    fruit = [(1.0, .55, .12), (1.0, .85, .2), (.6, .85, .25), (1.0, .25, .15)]
    for s in (-1, 1):
        for i in range(int(w / .22)):
            with m.at(-w / 2 + .15 + i * .22, 1.06, s * (d / 2 - .14)):
                m.sphere(.09, "limewash", fruit[i // 3 % 4], 7, 5)
    n = 8
    for i in range(n):
        a, b = -w / 2 - .1 + (w + .2) * i / n, -w / 2 - .1 + (w + .2) * (i + 1) / n
        mat = "cloth_cream" if i % 2 else "cloth_blue"
        for s in (-1, 1):
            e = d / 2 + .22
            pts = [(a, h - .3, s * e), (b, h - .3, s * e), (b, h + .15, 0), (a, h + .15, 0)]
            for flip in (False, True):
                m.face(pts, mat, 1.0 if (s > 0) != flip else .7, flip=flip)


def barrel(r, h, mat="planks"):
    m.lathe([(r * .82, 0), (r * .97, h * .3), (r, h * .5), (r * .97, h * .7), (r * .82, h)], mat, (.95, .8, .65), 14)
    for y in (.1, .3, .7, .9):
        rr = r * (.86 if y in (.1, .9) else .975)
        with m.at(0, h * y - .03, 0):
            m.cylinder(rr + .012, .06, "iron", 1.0, 14, caps=False)


def barrels(w, d, h):
    r = min(w, d) * .27
    for x, z in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        with m.at(x * (w / 2 - r), 0, z * (d / 2 - r), ry=RANDOM.uniform(0, 90)):
            barrel(r, h)
    block(-w * .2, w * .2, 0, h * .9, -d / 2 + r, d / 2 - r, "timber", skip="-y")
    block(-w / 2 + r, w / 2 - r, 0, h * .9, -d * .2, d * .2, "timber", skip="-y")


def casks(w, d, h):
    """Large barrels of wine on their sides, in two layers."""
    r = h / 4
    n = round(d / (2 * r))
    step = d / n
    for row in range(2):
        for i in range(n):
            with m.at(w / 2, r + row * 2 * r, -d / 2 + step * (i + .5), basis=turn((0, 0, 1), 90)):
                barrel(min(r, step / 2), w)
    block(-w / 2 + .3, w / 2 - .3, 0, h - r, -d / 2 + .1, d / 2 - .1, "timber", skip="-y")


def rack(w, d, h):
    """Shelves with tiles and bowls."""
    if w > d:
        with m.at(ry=90):
            return rack(d, w, h)
    block(-.04, .04, 0, h, -d / 2, d / 2, "planks", .8, skip="-y", grain=(0, 0, 1))
    for z in (-d / 2 + .05, d / 2 - .05):
        block(-w / 2, w / 2, 0, h, z - .05, z + .05, "timber", 1.5, skip="-y", grain=(0, 1, 0))
    for i in range(4):
        y = h * i / 3.0 if i < 3 else h - .05
        block(-w / 2, w / 2, max(0, y), max(0, y) + .05, -d / 2, d / 2, "planks", grain=(0, 0, 1))
        if i == 3:
            continue
        for s in (-1, 1):
            z = -d / 2 + .3
            while z < d / 2 - .3:
                with m.at(s * w * .27, y + .05, z, ry=RANDOM.uniform(-8, 8)):
                    if RANDOM.random() < .6:
                        t = RANDOM.uniform(.2, .48)
                        m.box((w * .36, t, .34), RANDOM.choice(("azulejo", "azulejo_gold", "clay", "limewash")))
                    else:
                        c = RANDOM.choice([(1, 1, 1), (.35, .5, .95), (1.0, .8, .4)])
                        m.lathe([(.07, 0), (.15, .12), (.16, .22), (.08, .34), (.1, .4)], "limewash", c, 10)
                z += .46


def bench(w, d, h):
    block(-w / 2 + .08, w / 2 - .08, 0, h - .25, -d / 2 + .08, d / 2 - .08, "planks", .85, skip="-y", grain=(0, 1, 0))
    block(-w / 2, w / 2, h - .25, h - .17, -d / 2, d / 2, "timber", 1.7, grain=(0, 0, 1))
    n = int(max(w, d) / .5)
    for i in range(n):
        t = -max(w, d) / 2 + .3 + i * .5
        with m.at(*((t, h - .17, 0) if w > d else (0, h - .17, t)), ry=RANDOM.uniform(-12, 12)):
            m.box((.4, RANDOM.uniform(.06, .17), .4), RANDOM.choice(("azulejo", "azulejo_gold", "limewash")))


def pallet(w, d, h):
    block(-w / 2, w / 2, 0, .12, -d / 2, d / 2, "timber", 1.6, skip="-y")
    for i in range(3):
        for j in range(2):
            x, z = -w / 2 + w * (i + .5) / 3, -d / 2 + d * (j + .5) / 2
            block(x - w / 6 + .02, x + w / 6 - .02, .12, h, z - d / 4 + .02, z + d / 4 - .02, "azulejo" if (i + j) % 2 else "azulejo_gold", skip="-y")


def oven(w, d, h):
    block(-w / 2, w / 2, 0, .9, -d / 2, d / 2, "stone", (1, .93, .84), skip="-y")
    block(-w / 2, w / 2, .9, h, -d / 2, d / 2, "azulejo", skip="-y+y")
    block(-w / 2 - .06, w / 2 + .06, .85, .95, -d / 2 - .06, d / 2 + .06, "stone_trim")
    block(-w / 2 - .06, w / 2 + .06, h - .1, h, -d / 2 - .06, d / 2 + .06, "stone_trim")
    for s in (0, 180):
        with m.at(ry=s):
            mouth = arch(1.1, 1.35, 0.0, 5)
            m.prism([(-.55, .95), (.55, .95)] + mouth, d / 2, d / 2 + .012, "void", sides=False)
            m.strip(mouth, arch(1.5, 1.35, 0.0, 5), d / 2, d / 2 + .08, "stone_trim")
            block(-.5, .5, .96, 1.0, d / 2 + .005, d / 2 + .02, "flame")
    with m.at(0, h, 0):
        m.lathe([(1.35, 0), (1.15, .45), (.7, .8), (.36, 1.0), (.33, 4.9), (.45, 4.9), (.45, 5.1), (.33, 5.1)], "limewash", WHITE, 16)
    hull("Cover", "Dome", [(-27.5 + math.sin(t) * r, y, -18 + math.cos(t) * r) for y, r in ((h, 1.35), (h + .45, 1.15), (h + .9, .5)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]])
    hull("Cover", "Flue", [(-27.5 + math.sin(t) * .34, y, -18 + math.cos(t) * .34) for y in (h + .8, h + 5.1) for t in np.linspace(0, 2 * math.pi, 9)[:-1]])


def fountain(w, d, h):
    r = w / 2
    turn_ = 22.5
    ring = r / math.cos(math.pi / 8) * .98
    m.lathe([(ring, 0), (ring, .12), (ring * .96, .12), (ring * .96, h - .55)], "stone_trim", 1.0, 8, False, turn_, caps=False)
    m.lathe([(ring * .96, h - .55), (ring * .96, h - .5)], "stone_trim", 1.0, 8, False, turn_, caps=False)
    m.lathe([(ring * .955, .12), (ring * .955, h - .5)], "azulejo", 1.0, 8, False, turn_, caps=False)
    m.lathe([(ring, h - .5), (ring, h - .38), (ring * .84, h - .38), (ring * .84, h - .62)], "stone_trim", 1.0, 8, False, turn_, caps=False)
    with m.at(0, h - .55, 0):
        m.lathe([(ring * .86, 0), (0, .001)], "water", 1.0, 8, False, turn_, caps=False)
    m.lathe([(.42, 0), (.42, h), (.3, h + .1), (.24, h + .7), (.95, h + 1.0), (1.05, h + 1.12), (.9, h + 1.1), (.2, h + 1.05), (.16, h + 1.6), (.4, h + 1.75), (0, h + 1.8)], "stone_trim", 1.0, 14)
    with m.at(0, h + 1.85, 0):
        m.sphere(.16, "gold")


def well(w, d, h):
    r = w / 2
    m.lathe([(r, 0), (r, h - .15), (r + .06, h - .15), (r + .06, h), (r - .22, h), (r - .22, h - .6), (0, h - .6)], "stone", (1, .94, .86), 16, False, caps=False)
    with m.at(0, h - .58, 0):
        m.cylinder(r - .2, .01, "water", 1.0, 16)
    for s in (-1, 1):
        block(s * (r - .1) - .04, s * (r - .1) + .04, h, h + 1.3, -.04, .04, "iron", skip="-y")
    block(-r + .06, r - .06, h + 1.25, h + 1.33, -.04, .04, "iron")


def pillar(w, d, h):
    block(-w / 2, w / 2, 0, .35, -d / 2, d / 2, "stone_trim", skip="-y")
    m.lathe([(w * .42, .35), (w * .36, .45), (w * .34, h - .5), (w * .42, h - .38), (w * .48, h - .3)], "stone_trim", (1, .97, .92), 14)
    block(-w / 2, w / 2, h - .3, h, -d / 2, d / 2, "stone_trim", skip="+y")


def post(w, d, h):
    block(-w / 2, w / 2, 0, 1.9, -d / 2, d / 2, "azulejo", skip="-y+y")
    block(-w / 2, w / 2, 1.9, h, -d / 2, d / 2, "limewash", WHITE, skip="-y+y")
    block(-w / 2 - .03, w / 2 + .03, 1.88, 1.96, -d / 2 - .03, d / 2 + .03, "stone_trim")


ROUND = {"fountain": 8, "well": 12}


def things():
    for name, x, z, w, d, h, turned in plan.COVERS:
        y = plan.floor_at(x, z)
        if name in ROUND:
            n = ROUND[name]
            r = w / 2 / math.cos(math.pi / n) * .98
            hull("Cover", name, [(x + math.sin(t) * r, y + v, z + math.cos(t) * r) for v in (0, h - .38 if name == "fountain" else h) for t in (math.pi / n + 2 * math.pi * i / n for i in range(n))])
            if name == "fountain":
                solid("Cover", "Column", x - .4, x + .4, y, y + h + 1.8, z - .4, z + .4)
        else:
            k.add("Cover", title(name), (x, y, z), (w, h, d), turned)
        with m.at(x, y, z, ry=turned):
            globals()[name](w, d, h)


# --- What hangs around ---

def cable(a, b, sag):
    a, b = vec(*a), vec(*b)
    return [a + (b - a) * t - UP * sag * 4 * t * (1 - t) for t in np.linspace(0, 1, 13)]


def washing(a, b):
    path = cable(a, b, .35)
    m.tube(path, .012, "iron", 1.0, 4, caps=False)
    along = unit(path[-1] - path[0])
    for p in path[2:-2]:
        if RANDOM.random() < .25:
            continue
        w, h = RANDOM.uniform(.35, .8), RANDOM.uniform(.5, 1.0)
        mat, color = RANDOM.choice((("cloth_cream", 1.3), ("cloth_cream", 1.3), ("limewash", (.6, .78, 1.0)), ("limewash", (1, .6, .55)), ("limewash", (1, .88, .5))))
        pts = [p - along * w / 2 - UP * h, p + along * w / 2 - UP * h, p + along * w / 2, p - along * w / 2]
        m.face(pts, mat, color)
        m.face(pts, mat, np.multiply(color, .9), flip=True)


def bunting(a, b):
    """Paper flags, as for the feasts in June."""
    path = cable(a, b, .7)
    fine = [p + (q - p) * t for p, q in zip(path, path[1:]) for t in (0, .33, .66)]
    m.tube(path, .01, "cloth_cream", 1.0, 4, caps=False)
    colors = [(1.0, .35, .3), (1.0, .82, .25), (.35, .6, 1.0), (.5, .85, .45), (1.0, .55, .8)]
    along = unit(path[-1] - path[0])
    for i, p in enumerate(fine[1:-1]):
        pts = [p - UP * .32, p + along * .13, p - along * .13]
        m.face(pts, "limewash", colors[i % 5])
        m.face(pts, "limewash", colors[i % 5], flip=True)


def panel(letter, x, y, z, ry, size=1.5):
    """A picture of tiles on a wall. y is its middle."""
    h = size / 2
    with m.at(x, y, z, ry=ry):
        m.face([(-h, -h, .02), (h, -h, .02), (h, h, .02), (-h, h, .02)], "sign_" + letter.lower(), uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
        for a, b, c, d in ((-h - .08, h + .08, h, h + .08), (-h - .08, h + .08, -h - .08, -h), (-h - .08, -h, -h, h), (h, h + .08, -h, h)):
            block(a, b, c, d, 0, .06, "stone_trim", skip="-z")


def site(letter, ring, at, size):
    """Stones of another colour show where the bomb may be put down."""
    x0, x1, z0, z1 = ring
    y = plan.floor_at((x0 + x1) / 2, (z0 + z1) / 2) + .006
    t = .32
    for a, b, c, d in ((x0, x1, z0, z0 + t), (x0, x1, z1 - t, z1), (x0, x0 + t, z0 + t, z1 - t), (x1 - t, x1, z0 + t, z1 - t)):
        patch(a, b, c, d, y, "azulejo", (1, 1, 1))
    x, z = at
    h = size / 2
    m.face([(x - h, y, z + h), (x + h, y, z + h), (x + h, y, z - h), (x - h, y, z - h)], "sign_" + letter.lower(), uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])


def lantern(x, y, z, ry):
    with m.at(x, y, z, ry=ry):
        block(-.02, .02, .25, .29, 0, .4, "iron", skip="-z")
        block(-.02, .02, 0, .3, 0, .03, "iron", skip="-z")
        block(-.11, .11, -.2, .14, .28, .5, "lamp", .9)
        block(-.14, .14, .14, .2, .25, .53, "iron")
        block(-.13, .13, -.24, -.2, .26, .52, "iron")


def tower(x, z):
    """The church tower: seen from nearly everywhere, so you always know where you are."""
    w = 2.3
    solid("Houses", "Tower", x - w, x + w, 4, 20, z - w, z + w)
    block(x - w, x + w, 4, 20, z - w, z + w, "limewash", WHITE, skip="-y+y")
    for s in range(4):
        with m.at(x, 0, z, ry=90 * s):
            for a in (-w - .03, w - .37):
                block(a, a + .4, 4, 20, w - .1, w + .05, "stone_trim", skip="-z-y")
            for y in (12.6, 19.6):
                block(-w - .2, w + .2, y, y + .45, w - .1, w + .25, "stone_trim")
            bell = arch(1.5, 16.6, 0.0, 6)
            m.prism([(-.75, 14.2), (.75, 14.2)] + bell, w, w + .015, "void", sides=False)
            m.strip([(.75, 14.2)] + bell + [(-.75, 14.2)], [(1.0, 14.2)] + arch(2.0, 16.6, 0.0, 6) + [(-1.0, 14.2)], w, w + .1, "stone_trim")
            m.face([(-.9, 9.2, w + .02), (.9, 9.2, w + .02), (.9, 11.6, w + .02), (-.9, 11.6, w + .02)], "azulejo")
    with m.at(x, 20.05, z):
        m.lathe([(w * 1.02, 0), (w * 1.02, .5), (w * .95, 1.3), (w * .7, 2.3), (w * .3, 3.1), (.25, 3.3), (.25, 4.0), (0, 4.4)], "azulejo", 1.0, 16)
    with m.at(x, 24.5, z):
        m.sphere(.2, "gold")
        block(-.04, .04, .1, 1.1, -.04, .04, "gold")
        block(-.3, .3, .65, .73, -.04, .04, "gold")


def outside():
    """Roofs up the hill, and the sea in the west."""
    far.face([(-400, -7, 300), (-46, -7, 300), (-46, -7, -300), (-400, -7, -300)], "water", (1, 1, 1))
    r = random.Random(4)
    for ring in range(5):
        for i in range(44):
            t = -2.2 + 4.4 * (i + r.uniform(-.3, .3)) / 44  # Not where the sea is
            away = 58 + ring * 13 + r.uniform(-4, 4)
            x, z = math.cos(t) * away * .96, math.sin(t) * away * 1.15
            if abs(x) < 50 and abs(z) < 57:
                continue
            base = ring * 4.2 - 2 + max(0, math.cos(t)) * ring * 1.6
            w, d, h = r.uniform(7, 11), r.uniform(7, 10), r.uniform(6, 9)
            with far.at(x, base - 6, z, ry=math.degrees(-t) + r.choice((0, 90)) + r.uniform(-8, 8)):
                color = r.choice(PAINTS)
                far.box((w, h + 6, d), "limewash", color, skip="-y+y")
                y, a, b = h + 6, w / 2 + .3, d / 2 + .3
                top = y + b * .42
                far.face([(-a, y, b), (a, y, b), (a, top, 0), (-a, top, 0)], "clay")
                far.face([(a, y, -b), (-a, y, -b), (-a, top, 0), (a, top, 0)], "clay")
                far.face([(a, y, b), (a, y, -b), (a, top, 0)], "limewash", color)
                far.face([(-a, y, -b), (-a, y, b), (-a, top, 0)], "limewash", color)
                for s in (1, -1):
                    for c in range(3):
                        for e in range(2):
                            p, q = -w / 3 + c * w / 3, 6 + 1.2 + e * 2.9
                            far.face([(p - .45, q, s * (d / 2 + .02)), (p + .45, q, s * (d / 2 + .02)), (p + .45, q + 1.3, s * (d / 2 + .02)), (p - .45, q + 1.3, s * (d / 2 + .02))], "window_dark", flip=s < 0)
    for i in range(40):
        t0, t1 = -2.4 + 4.8 * i / 40, -2.4 + 4.8 * (i + 1) / 40
        for a, b, y0, y1 in ((47, 140, -5, 16), (140, 230, 16, 46)):
            p = [(math.cos(t) * q * .98, y, math.sin(t) * q * 1.16) for t, q, y in ((t0, a, y0), (t1, a, y0), (t1, b, y1), (t0, b, y1))]
            far.face(p, "grass", (1.0, .95, .8), flip=True)


def decorate(houses):
    for a, b in (((-10, 6.4, 7), (8, 6.2, -2)), ((-10, 6.0, -4), (8, 6.5, 8)), ((-7, 6.6, 12), (6, 6.4, -6))):
        bunting(a, b)
    for a, b in (((13, 7.4, -12), (36, 7.0, -20)), ((15, 7.2, -25), (34, 7.4, -9))):
        bunting(a, b)
    for a, b in (((28, 5.2, 21), (35, 5.0, 20)), ((28, 5.4, 12), (35, 5.2, 13)), ((-16, 5.0, -5), (-12, 5.1, -4)), ((-16, 5.2, -14), (-12, 5.0, -15)), ((5, 5.2, 31), (11, 5.3, 30)),
                 ((-5, 5.1, 18), (2.5, 5.2, 17)), ((-32, 4.9, 21), (-28, 5.0, 20)), ((14.5, 6.6, -29), (19, 6.5, -30)), ((-26, 5.0, -33), (-19, 5.1, -32))):
        washing(a, b)
    (ax0, ax1, az0, az1), (bx0, bx1, bz0, bz1) = plan.SITES["A"], plan.SITES["B"]
    site("A", (ax0, ax1, az0, az1), (22.3, -18.2), 2.6)
    site("B", (bx0, bx1, bz0, bz1), (-25, -15.8), 2.2)
    for one in SIGNS:
        panel(*one)
    for one in LANTERNS:
        lantern(*one)
    tower(18, 14)


# letter, where its middle is, which way it looks (0 is south), size
SIGNS = [
    ("A", 27.0, 4.6, -24.98, 0, 2.4), ("A", 35.98, 4.6, -16, -90, 2.0), ("B", -35.98, 4.0, -18, 90, 2.0), ("B", -22.0, 4.2, -9.02, 180, 1.6),
    # On the ways there
    ("A", 21.5, 3.0, 41.98, 180, 1.5), ("B", -14.0, 3.0, 41.98, 180, 1.5), ("A", 30.2, 3.0, 24.98, 180, 1.2), ("A", 7.98, 3.0, -3.6, -90, 1.2), ("B", -9.98, 3.0, 2.6, 90, 1.2),
    ("B", -30.0, 3.1, 24.02, 0, 1.2), ("A", 11.0, 4.6, -33.02, 180, 1.4), ("B", -9.98, 4.6, -34.6, 90, 1.4), ("A", 7.98, 4.4, -26.6, -90, 1.2), ("B", -15.98, 2.9, -10.6, 90, 1.2),
]
LANTERNS = [
    (-9.95, 3.3, 9.6, 90), (7.95, 3.3, 4.6, -90), (3.3, 3.3, 11.95, 180), (4.95, 3.4, 33, 90), (34.95, 3.2, 15, -90), (28.05, 3.2, 7, 90), (-15.95, 3.0, -8.4, 90),
    (-22.05, 3.2, 30, -90), (13.05, 4.7, -12, 90), (-25.95, 3.2, -31, 90),
]


def save(houses):
    k.save(["azulejo", "azulejo_skyline"], (0, 0, 39.5), [(0, 0, 0)], [(0, 0, 0)], [(0, 0, 0)], (0, 0, 0), (0, 0, 0), (EAST_END + .5, SOUTH_END + .5))
    path = os.path.join(ROOT, "world", "azulejo.tscn")
    text = open(path).read()
    at = lambda spots: "Array[Vector3]([" + ", ".join("Vector3(%s)" % _f((x, plan.floor_at(x, z) + .05, z)) for x, z in spots) + "])"
    lines = []
    for line in text.split("\n"):
        if line.startswith("spawns = "):
            line = "spawns = " + at(plan.ATTACKERS + plan.DEFENDERS)
        elif line.startswith("home_spawns_1"):
            line = "home_spawns_1 = " + at(plan.ATTACKERS)
        elif line.startswith("home_spawns_2"):
            line = "home_spawns_2 = " + at(plan.DEFENDERS)
        elif line.startswith("hills = "):
            line = "hills = Array[Vector3]([%s])" % ", ".join("Vector3(%s)" % _f((x, plan.floor_at(x, z), z)) for x, z in ((-4.5, 5.5), (28, -15), (-25, -16), (1, -27)))
        elif line.startswith("flag_1"):
            line = "flag_1 = Vector3(3, 0, 38)"
        elif line.startswith("flag_2"):
            line = "flag_2 = Vector3(1, 1.5, -36.5)"
        elif line.startswith("core_start"):
            boxes = ["AABB(%s)" % _f((b[0], plan.floor_at((b[0] + b[1]) / 2, b[2] + .1), b[2], b[1] - b[0], 3, b[3] - b[2])) for b in plan.SITES.values()]
            line += "\nbomb_sites = Array[AABB]([%s])" % ", ".join(boxes)
        lines.append(line)
    text = "\n".join(lines)
    text = text[:text.index('\n[node name="HoopRed"')] + text[text.index('\n[node name="SkyWalls"'):]
    for one in ("launch", "surf", "hoop"):
        text = "\n".join(l for l in text.split("\n") if not (l.startswith("[ext_resource") and l.endswith('id="%s"]' % one)))
    text = text.replace("[ext_resource", '[ext_resource type="Script" path="res://world/hull_block.gd" id="hull"]\n[ext_resource', 1)
    open(path, "w", newline="\n").write(text)
    t = '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="res://world/target_dummy.tscn" id="1"]\n[ext_resource type="PackedScene" path="res://world/shooting_dummy.tscn" id="2"]\n\n[node name="Targets" type="Node3D"]\n'
    for name, x, z, kind, extra in (("SquareTarget", -4, 8, 1, ""), ("LongTarget", 31.5, 6, 1, "strafes = true\n"), ("CellarTarget", -28.5, 8, 1, ""), ("SiteATarget", 29, -20, 1, ""), ("SiteBTarget", -25, -24, 1, ""), ("Shooting", 17, -23, 2, "")):
        t += f'\n[node name="{name}" parent="." instance=ExtResource("{kind}")]\nposition = Vector3({_f((x, plan.floor_at(x, z) + .01, z))})\n{extra}'
    open(os.path.join(ROOT, "world", "azulejo_targets.tscn"), "w", newline="\n").write(t)


if __name__ == "__main__":
    ground()
    everything = town()
    things()
    decorate(everything)
    outside()
    save(everything)
    m.save("azulejo")
    far.save("azulejo_skyline")
