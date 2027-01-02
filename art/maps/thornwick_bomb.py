"""Thornwick for the bomb: a village lane that climbs into the castle school. Where everything
is stands in thornwick_bomb_plan.py; this fills the space between the ways with the buildings
of Thornwick and furnishes it. The pieces come from thornwick_parts.py and thornwick_build.py.

    python3 art/maps/thornwick_bomb.py"""
import random
import re

import azulejo as town  # Cuts the space between the ways into blocks.
import thornwick_bomb_plan as plan
import thornwick_build as kit
import thornwick_parts as parts
from thornwick import clock
from thornwick_build import *
from versions import Single, write_scene

HALF = (33.0, 57.0)
DEEP = -3.0
RANDOM = random.Random(7)
A_CLOTH, B_CLOTH = "cloth_red", "cloth_blue"
HALL = plan.FLOORS["great hall"]
EAVE, RIDGE = 7.4, 14.6  # Of the great hall
LAMPS = []


class Castle(Single, Yard):
    def hull(self, group, name, points):
        points = [vec(*p) for p in points]
        foot = sum(points) / len(points)
        self._node(group, name, foot, 0, "hull", [("points", f"PackedVector3Array({', '.join(f'{v:.4g}' for p in points for v in p - foot)})")])
        self.out[-1] = self.out[-1].replace("shown = false\n", "")


class Once(Sandstone):
    """Nothing here stands a second time at the other end."""

    def face(self, points, mat, color=1.0, **more):
        warm = self.WARM.get(self.swap.get(mat, mat))
        Model.face(self, points, mat, np.multiply(color, warm) if warm else color, **more)

    def save(self, name):
        super().save(name)
        path = os.path.join(ROOT, "models", "maps", name + ".glb")
        data = open(path, "rb").read()
        long = struct.unpack("<I", data[12:16])[0]
        head = json.loads(data[20:20 + long])
        head["nodes"] = [one for one in head["nodes"] if "rotation" not in one]
        head["scenes"][0]["nodes"] = list(range(len(head["nodes"])))
        text = json.dumps(head, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        rest = data[20 + long:]
        with open(path, "wb") as file:
            file.write(struct.pack("<IIIII", 0x46546C67, 2, 20 + len(text) + len(rest), len(text), 0x4E4F534A) + text + rest)


m = Once((22.0, 19.0))
k = Castle("thornwick_bomb", m)
kit.m, kit.k = m, k
town.m, town.plan = m, plan
town.WEST_END, town.EAST_END, town.NORTH_END, town.SOUTH_END = -HALF[0], HALF[0], -HALF[1], HALF[1]
count = 0


# --- Lighter stand-ins for pieces of the kit. This map has three times as many walls as the first ---

def light_window(q, w, h, glass="window_warm", lights=2, depth=0.09, sill=True, mat="stone_trim", color=1.0, border=0.17):
    """The window of the kit in the great hall, and one without leads and leaves of stone elsewhere."""
    if q.origin[1] < 3.4 and q.origin[0] > 11.5 and -25 < q.origin[2] < 3:  # In the great hall
        return full_window(q, w, h, glass, lights, depth, sill, mat, color, border)
    inner, outer = gothic(w, h, steps=3), gothic(w + 2 * border, h + border * 1.35, steps=3)
    sheet(q, inner, glass, vec(0.84, 1, 1) * shade(0.55, 0.9), FLUSH)
    for a, b in zip(list(zip(inner, outer)), list(zip(inner, outer))[1:]):
        q.face([(*a[0], depth), (*a[1], depth), (*b[1], depth), (*b[0], depth)], mat, color * shade(0.9))
        q.face([(*a[0], FLUSH), (*a[0], depth), (*b[0], depth), (*b[0], FLUSH)], mat, color * 0.6)
        q.face([(*a[1], depth), (*a[1], 0), (*b[1], 0), (*b[1], depth)], mat, color * 0.75)
    spring = h - 0.866 * w
    for i in range(1, lights):
        x = -w / 2 + w * i / lights
        bar(q, x - 0.05, x + 0.05, 0, spring + w * 0.3, FLUSH, 0.055, mat, color, skip="-z-y+y")
        for s in (-1, 1):
            q.beam((x, spring, 0.03), (x + s * w * 0.27, spring + w * 0.47, 0.03), 0.09, 0.05, mat, color, up=(0, 0, 1), skip="-y+y")
    for y in np.arange(0.7, spring, 0.7) if q.origin[1] < 5 else ():
        bar(q, -w / 2, w / 2, y - 0.014, y + 0.014, FLUSH, 0.02, "iron", skip="-z-x+x-y+y")
    if sill:
        bar(q, -w / 2 - border - 0.08, w / 2 + border + 0.08, -0.15, 0, 0, 0.12, mat, color, skip="-z")


def light_molding(q, inner, outer, depth, mat, color=1.0, closed=False, soft=0.35, base=0.0, vary=0.0):
    profile, dirt = [(0.0, base), (soft, base + depth), (1.0, base + depth), (1.0, base)], [0.55, 1.04, 1.0, 0.6]
    rows = [[(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, z) for t, z in profile] for a, b in zip(inner, outer)]
    for one, two in zip(rows, rows[1:] + rows[:1] if closed else rows[1:]):
        c = np.multiply(color, 1.0 - vary * R.random())
        for i in range(3):
            q.face([one[i], one[i + 1], two[i + 1], two[i]], mat, [np.ones(3) * c * dirt[j] for j in (i, i + 1, i + 1, i)])


def light_casement(q, w, h, glass=None, shutters=False):
    sheet(q, [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)], glass or ("window_warm" if R.random() < 0.45 else "window_dark"), z=FLUSH)
    f = 0.075
    for x0, x1, y0, y1 in ((-w / 2 - f, w / 2 + f, h, h + f), (-w / 2 - f, -w / 2, 0, h), (w / 2, w / 2 + f, 0, h), (-w / 2 - f, w / 2 + f, -f, 0)):
        bar(q, x0, x1, y0, y1, 0, 0.075, "timber", shade(0.9), skip="-z")
    for x0, x1, y0, y1 in ((-0.025, 0.025, 0, h), (-w / 2, w / 2, h * 0.5 - 0.02, h * 0.5 + 0.02)):
        q.quad((x0, y0, 0.03), (x1, y0, 0.03), (x1, y1, 0.03), (x0, y1, 0.03), "timber", 0.9)
    if shutters:
        for s in (-1, 1):
            x = s * (w / 2 + f + w * 0.24)
            bar(q, x - w * 0.22, x + w * 0.22, 0, h, 0, 0.035, "planks", (0.55, 0.62, 0.6), skip="-z", grain=(0, 1, 0))


def light_leaf(q, at, s, r, light=1.0, all_=False):
    """One flat leaf instead of two halves, and fewer of them."""
    if all_ or r.random() < 0.42:
        spin = turn((0, 0, 1), float(r.uniform(-70, 70)) + 180) @ turn((1, 0, 0), float(r.uniform(10, 40)))
        points = [at + spin @ vec(x * s, y * s, z * s) for x, y, z in ((0, -0.7, 0), (0.7, 0.05, 0.15), (0, 1.05, 0), (-0.7, 0.05, 0.15))]
        q.face(points, "grass" if r.random() < 0.55 else "leaves", float(r.uniform(0.6, 1.0)) * min(1.0, light))


def light_ridge(q, a, b, mat="clay", r=0.09, step=0.0):
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = max(1, round(float(np.linalg.norm(b - a)) / 2.5))
    for i in range(n):
        q.beam(a + (b - a) * i / n, a + (b - a) * (i + 1) / n, r * 2, r * 2, mat, shade(0.8), skip="+y-y")


def light_dormer(q, w=0.95, h=0.95):
    bar(q, -w / 2, w / 2, -0.3, h, -1.2, 0, "plaster", 0.9, skip="-z-y+y")
    light_casement(q, w * 0.55, h * 0.72, "window_warm")
    q.face([(-w / 2, h, 0), (w / 2, h, 0), (0, h + 0.75, 0)], "plaster", 0.9)
    for s in (-1, 1):
        e = s * (w / 2 + 0.14)
        q.face([(0, h + 0.82, 0.12), (0, h + 0.82, -1.4), (e, h - 0.12, -1.4), (e, h - 0.12, 0.12)], "slate", 0.9, flip=s > 0)
        q.beam((s * (w / 2 + 0.1), h - 0.1, 0.09), (0, h + 0.76, 0.09), 0.05, 0.12, "timber", 0.95, up=(s, 0, 0.0), skip="+y-y")


def light_lantern(q, s=0.32, h=0.46):
    with q.at(0, -h - 0.16, 0):
        q.box((s, 0.04, s), "iron")
        with q.at(0, 0.03, 0):
            q.box((s * 0.72, h * 0.72, s * 0.72), "window_warm", skip="-y+y")
            for x in (-1, 1):
                for z in (-1, 1):
                    with q.at(x * s * 0.42, 0, z * s * 0.42, ry=45):
                        q.box((0.035, h * 0.74, 0.035), "iron", skip="-y+y")
            q.lathe([(s * 0.78, h * 0.74), (s * 0.3, h * 0.96), (0.02, h * 1.12)], "iron", 1.0, 4, False, 45)


def light_chain(q, a, b, sag=0.0, thick=0.05, link=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    q.tube([a + (b - a) * t - UP * sag * 4 * t * (1 - t) for t in np.linspace(0, 1, 6 if sag else 2)], thick * 0.4, "iron", sides=4, caps=False)


def large_hedge(q, size, seed):
    """The hedge of the kit with leaves of almost twice the size."""
    with q.at(scale=1.8, swap={"cloth_red": "leaves"}):  # Its roses would be as large as cabbages.
        hedge(q, [v / 1.8 for v in size], seed)


def light_bookcase(q, w, h, d, sides=(1,)):
    with q.at(scale=1.8):
        bookcase(q, w / 1.8, h / 1.8, d / 1.8, sides)


def light_pier(q, half, y0, y1, out, x=0.0, cap=True):
    """A flat buttress with a sloping head."""
    top = y1 - 0.3 if cap else y1
    for a, b in courses(q, y0, top, 0.8):
        bar(q, x - half, x + half, a + 0.006, b - 0.006, 0, out - float(D.uniform(0, 0.01)), "stone_trim", shade(0.84), skip="-z-y+y")
    if cap:
        e = half + 0.02
        q.quad((x - e, top, out), (x + e, top, out), (x + half, y1, 0), (x - half, y1, 0), "stone_trim", 0.95)
        for s in (-1, 1):
            q.face([(x + s * e, top, 0), (x + s * e, top, out), (x + s * half, y1, 0)], "stone_trim", 0.75, flip=s > 0)


def light_door(q, w, h):
    inner_, outer = gothic(w, h, steps=4), gothic(w + 0.44, h + 0.3, steps=4)
    spring = h - 0.866 * w
    sheet(q, inner_, "planks", (0.8, 0.66, 0.52), FLUSH, grain=(0, 1, 0))
    molding(q, inner_, outer, 0.11, "stone_trim", vary=0.14)
    for i in range(1, 6):
        x = -w / 2 + w * i / 6
        q.quad((x - 0.008, 0, 0.005), (x + 0.008, 0, 0.005), (x + 0.008, spring + 0.1, 0.005), (x - 0.008, spring + 0.1, 0.005), "void")
    for y in (0.35, spring * 0.62, spring * 0.98):
        bar(q, -w * 0.46, w * 0.46, y, y + 0.08, FLUSH, 0.036, "iron", skip="-z")
    for s in (-1, 1):
        with q.at(s * 0.14, spring * 0.52, 0.05):
            q.tube([(math.cos(t) * 0.075, math.sin(t) * 0.075, 0) for t in np.linspace(0, 2 * math.pi, 9)], 0.011, "gold", sides=4, caps=False)


full_window = window
molding = parts.molding = kit.molding = light_molding
window = parts.window = kit.window = light_window
casement = parts.casement = kit.casement = light_casement
door = light_door
parts.leaf = kit.leaf = light_leaf
ridge = kit.ridge = light_ridge
dormer = kit.dormer = light_dormer
lantern = parts.lantern = kit.lantern = light_lantern
chain = parts.chain = kit.chain = light_chain
full_dish = dish
parts.dish = lambda q, kind: full_dish(q, kind) if kind in (0, 2, 4) else None
kit.courses = lambda q, y0, y1, rise=0.8: courses(q, y0, y1, rise)


def title(name):
    global count
    count += 1
    return "%s%d" % (name.title().replace(" ", ""), count)


def solid(group, name, x0, x1, y0, y1, z0, z1):
    k.add(group, title(name), ((x0 + x1) / 2, y0, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))


def thing(name, x, z, size, turned, draw, y=None):
    """Solid and drawn, on the floor there."""
    y = plan.floor_at(x, z) if y is None else y
    k.two("Cover", title(name), (x, y, z), size, turned, draw=draw)


def lamp(x, y, z):
    LAMPS.append((x, y, z))


# --- The ground ---

GRASS, FLAGS, COBBLE, DARK = ("grass", (0.95, 1.0, 0.9)), ("flagstone", 1.0), ("cobble", 1.0), ("stone_dark", 1.0)
GROUND = {"garden": GRASS, "herb court": GRASS, "village": COBBLE, "west street": COBBLE, "east street": COBBLE, "garden gate": COBBLE, "bridge road": COBBLE, "castle ramp": COBBLE,
          "stable gate": COBBLE, "stable yard": COBBLE, "stables": COBBLE}
STEPPED = ("garden steps", "stable steps", "potions steps", "cloister east door", "kitchen steps", "herb steps", "chapter steps")
TURNS = {plan.NORTH: 0, plan.EAST: -90, plan.SOUTH: 180, plan.WEST: 90}


def patch(x0, x1, z0, z1, y, mat, color=1.0):
    """In pieces of about 3 m with tones of their own, or a large floor looks stamped."""
    nx, nz = max(1, round((x1 - x0) / 3)), max(1, round((z1 - z0) / 3))
    tone = lambda x, z: 0.86 + 0.14 * abs(math.sin(x * 12.9898 + z * 78.233))
    for i in range(nx):
        for j in range(nz):
            a, b = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx
            c, d = z0 + (z1 - z0) * j / nz, z0 + (z1 - z0) * (j + 1) / nz
            m.face([(a, y, d), (b, y, d), (b, y, c), (a, y, c)], mat, [np.multiply(color, tone(*p)) * np.ones(3) for p in ((a, d), (b, d), (b, c), (a, c))])


def ground():
    for name, floor in plan.FLOORS.items():
        x0, x1, z0, z1, y = floor[:5]
        mat, tone = GROUND.get(name, FLAGS)
        solid("Ground", name, x0, x1, DEEP, y, z0, z1)
        if len(floor) == 5:
            patch(x0, x1, z0, z1, y, mat, tone)
            continue
        end, way = floor[5:]
        # steps() and GrayboxBlock rise towards their own -Z.
        turned = TURNS[way] + (0 if end > y else 180)
        wide, deep = (x1 - x0, z1 - z0) if way in (plan.NORTH, plan.SOUTH) else (z1 - z0, x1 - x0)
        low, high = min(y, end), abs(end - y)
        if end < y:  # The solid above reaches up to the higher end.
            k.out[-1] = k.out[-1].replace("Vector3(%s)" % f"{x1 - x0:g}, {y - DEEP:g}, {z1 - z0:g}", "Vector3(%s)" % f"{x1 - x0:g}, {end - DEEP:g}, {z1 - z0:g}")
        k.two("Ground", title(name), ((x0 + x1) / 2, low, (z0 + z1) / 2), (wide, high, deep), turned, True,
              draw=flight if name in STEPPED else (lambda q, s: slope(q, s, mat)))


def flight(q, size):
    """Steps, and the floor under the lowest of them."""
    w, h, d = size
    steps(q, size, back=False, sides=False, string=False)
    deep = d / max(1, round(h / 0.126))
    q.quad((-w / 2, 0.001, d / 2), (w / 2, 0.001, d / 2), (w / 2, 0.001, d / 2 - deep), (-w / 2, 0.001, d / 2 - deep), "stone_trim", 0.85)
    # Dark stone behind them, or daylight shows under their edges.
    q.quad((-w / 2, -0.17, d / 2), (w / 2, -0.17, d / 2), (w / 2, h - 0.17, -d / 2), (-w / 2, h - 0.17, -d / 2), "stone_dark", 0.6)


def slope(q, size, mat):
    w, h, d = size
    n = round(d / 2.5)
    for i in range(n):
        a, b = i / n, (i + 1) / n
        q.quad((-w / 2, h * a, d / 2 - d * a), (w / 2, h * a, d / 2 - d * a), (w / 2, h * b, d / 2 - d * b), (-w / 2, h * b, d / 2 - d * b), mat, shade(0.88))


def path(points, wide=1.5):
    """Flat stones in the grass."""
    r = np.random.default_rng(len(points) * 7)
    for (x0, z0), (x1, z1) in zip(points, points[1:]):
        long = math.hypot(x1 - x0, z1 - z0)
        for i in range(round(long / 0.62)):
            t = (i + 0.5) * 0.62 / long
            for s in (-1, 0, 1):
                if r.random() < 0.12:
                    continue
                x = x0 + (x1 - x0) * t - (z1 - z0) / long * s * wide / 3 + float(r.normal(0, 0.03))
                z = z0 + (z1 - z0) * t + (x1 - x0) / long * s * wide / 3 + float(r.normal(0, 0.03))
                a, b, turned = float(r.uniform(0.2, 0.25)), float(r.uniform(0.24, 0.29)), math.degrees(math.atan2(x1 - x0, z1 - z0)) + float(r.normal(0, 4))
                with m.at(x, plan.floor_at(x, z) + 0.006, z, ry=turned):
                    m.face([(-a, 0, b * 0.8), (-a * 0.8, 0, b), (a * 0.8, 0, b), (a, 0, b * 0.8), (a, 0, -b * 0.8), (a * 0.8, 0, -b), (-a * 0.8, 0, -b), (-a, 0, -b * 0.8)], "stone_trim", float(r.uniform(0.62, 0.85)))


# --- The buildings ---

class House:
    def __init__(self, x0, x1, z0, z1, top, kind, low=DEEP):
        self.box, self.top, self.low, self.kind, self.lid = (x0, x1, z0, z1), top, low, kind, kind == "lid"
        self.narrow = min(x1 - x0, z1 - z0) < 3.3
        self.color = RANDOM.uniform(0.9, 1.0)

    def holds(self, x, z):
        return self.box[0] < x < self.box[1] and self.box[2] < z < self.box[3]


# Ways through under a building: the floors, how high the opening is, and the top of what is above.
PASSAGES = [("garden gate", 3.0, 6.4), ("garden arch", 3.3, 9.6), ("gatehouse", 3.9, 12.6), ("short door", 3.1, 8.2), ("clock passage", 3.3, 9.4), ("cloister west door", 3.1, 8.6),
            ("cloister east door", 3.1, 8.6), ("stable gate", 3.0, 6.4), ("stable door", 3.0, 7.4), ("potions door", 2.9, 8.2), ("kitchen door", 3.0, 8.0), ("herb gate", 3.0, 8.4), ("chapter passage", 3.4, 10.2)]
# Rooms with a flat ceiling: x0, x1, z0, z1, ceiling, top of the building.
ROOMS = [(18, 28, 5, 27, 4.7, 7.2), (10.5, 16.5, 6, 17, 6.1, 8.6), (14, 27, -36, -26, 5.3, 8.4), (12.5, 15.5, 2, 6, 5.0, 7.4)]


def buildings():
    houses = []
    for x0, x1, z0, z1 in town.leftovers():
        floor = town.near_floor(x0, x1, z0, z1)
        village = (z0 + z1) / 2 > 38.5
        step = 7.5 if village else 14.0
        nx, nz = (max(1, round((b - a) / step)) for a, b in ((x0, x1), (z0, z1)))
        for i in range(nx):
            for j in range(nz):
                a, b = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx
                c, d = z0 + (z1 - z0) * j / nz, z0 + (z1 - z0) * (j + 1) / nz
                near = town.near_floor(a, b, c, d)
                here = (c + d) / 2 > 38.5
                narrow = min(b - a, d - c) < 3.3
                high = RANDOM.uniform(6.0, 7.6) if here else 6.6 if narrow else RANDOM.choice((7.6, 8.4, 9.2))
                houses.append(House(a, b, c, d, round(max(near, 0 if here else floor - 1) + high, 2), "village" if here else "castle"))
                # What stands against the great hall ends at its eaves.
                if not here and a < HALL[1] + 1 and b > HALL[0] - 1 and c < HALL[3] + 1 and d > HALL[2] - 1:
                    houses[-1].top = EAVE + 0.7
    for name, _, top in PASSAGES:
        houses.append(House(*plan.FLOORS[name][:4], top, "lid", 0))
        houses[-1].passage = name
    for x0, x1, z0, z1, low, top in ROOMS:
        houses.append(House(x0, x1, z0, z1, top, "lid", low))
    hall = House(*HALL[:4], EAVE, "lid", EAVE)
    hall.hall = True
    houses.append(hall)
    return houses


def way_through(house):
    """A pointed vault through a building, with ribs in it."""
    name, (x0, x1, z0, z1) = house.passage, house.box
    high = next(h for n, h, _ in PASSAGES if n == name)
    floor = plan.FLOORS[name]
    base = min(floor[4:6]) if len(floor) > 5 else floor[4]
    top = high + (max(floor[4:6]) - base if len(floor) > 5 else 0)
    along_z = name not in ("short door", "cloister west door", "cloister east door", "potions door")
    wide, deep = (x1 - x0, z1 - z0) if along_z else (z1 - z0, x1 - x0)
    a, b = ((x0, (z0 + z1) / 2), (x1, (z0 + z1) / 2)) if along_z else (((x0 + x1) / 2, z0), ((x0 + x1) / 2, z1))
    o = opening(wide / 2, wide - 0.5, top, pointed=0.8)
    arch_wall("Passages", title(name), a, b, base, house.top, [o], deep, ends="", border=0.16)
    curve = arch_curve(o, 7)
    inner = [(o["at"] + o["w"] / 2, 0)] + curve + [(o["at"] - o["w"] / 2, 0)]
    outer = [(o["at"] + (x - o["at"]) * 0.94, y * 0.965) for x, y in inner]
    ry = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))
    with m.at(a[0], base, a[1], ry=ry):
        n = round(deep / 2.4)
        for i in range(1, n):
            z = -deep / 2 + deep * i / n
            m.strip(outer, inner, z - 0.14, z + 0.14, "stone_trim", 0.95)
        spots = [0.0] if deep < 6 else [-deep / 4, deep / 4]
        for z in spots if deep > 1.9 else ():
            with m.at(wide / 2, top * 0.965 - 0.05, z):
                hanging_lantern(m)
            p = m.origin + m.matrix @ vec(wide / 2, top - 1.0, z)
            lamp(*p)
    for side in ((0, 180) if along_z else (90, -90)):  # Over the arch
        room = house.top - base - top
        mid = ((x0 + x1) / 2, (z0 + z1) / 2)
        out = yaw(side) @ vec(0, 0, deep / 2)
        with m.at(mid[0] + out[0], 0, mid[1] + out[2], ry=side):
            head(wide, house.top)
            if room > 3.4 and wide > 3:
                with m.at(0, base + top + 0.75, 0):
                    window(m, 1.15, min(2.2, room - 1.5), "window_warm", 2)


def head(wide, top, color=0.95):
    """The eaves of a stone wall: a course on small corbels."""
    course(m, -wide / 2, wide / 2, top - 0.42, top, 0.12, color=color, long=5.0)
    n = round(wide / 1.6)
    for i in range(n):
        x = -wide / 2 + wide * (i + 0.5) / n
        bar(m, x - 0.12, x + 0.12, top - 0.72, top - 0.4, 0, 0.1, "stone_trim", shade(0.85), skip="-z+y")


KEEP = []  # (x, z, y0, y1, half a width): where a sign or something else hangs on a wall.


def kept(x, z, y0, y1, half):
    return any(math.hypot(x - a, z - c) < half + e and y0 < d and y1 > b for a, c, b, d, e in KEEP)


def at_wall(side, line, p, q, x):
    ax, az = town.SIDES[side]
    along = p + x if az > 0 or ax < 0 else q - x
    return (along, line) if az else (line, along)


LOW_ROOFS = ("cloister",)
ivies = 0


def castle_front(house, side, line, p, q, low, floor_name):
    """A stretch of a stone wall on a court."""
    global ivies
    long, (a, b), top = q - p, low, house.top
    sloped, foot = abs(a - b) > 0.05, min(a, b)
    base = max(a, b)
    with town.frame(side, line, p, q):
        m.face([(0, a, 0), (long, b, 0), (long, top, 0), (0, top, 0)], "stone", house.color)
        with m.at(long / 2, 0, 0):
            head(long, top)
        if long < 1.0:
            return
        under_roof = floor_name in LOW_ROOFS
        if not sloped:
            with m.at(0, base, 0):
                plinth(m, 0, long, 0.34, 0.06)
                rough(m, 0.4, long - 0.4, 0.5, 2.2, 0.05)
        ledge = base + (4.75 if under_roof else 4.1)
        if top - ledge > 2.4:
            course(m, 0, long, ledge, ledge + 0.24, 0.1, long=5.0)
        bays = max(1, round(long / 3.7))
        gap = long / bays
        for i in range(1, bays) if gap > 2.4 else ():
            x = gap * i
            if not sloped and not kept(*at_wall(side, line, p, q, x), base, base + 4, 0.3):
                with m.at(0, base, 0):
                    light_pier(m, 0.27, 0, 3.0 if under_roof else 3.9, 0.11, x=x)
        for i in range(bays):
            x = gap * (i + 0.5)
            spot = at_wall(side, line, p, q, x)
            if gap > 1.9 and not sloped and not kept(*spot, base, base + 3.6, 0.9):
                with m.at(x, base, 0):
                    what = RANDOM.random()
                    if under_roof:
                        blind_arch(m, 1.5, 2.7, columns=False)
                    elif what < 0.36:
                        blind_arch(m, 1.7, 3.3, columns=False)
                        if what < 0.16:
                            with m.at(0, 2.9, 0.03):
                                banner(m, 0.95, 2.0, "copper")
                    elif what < 0.62:
                        with m.at(0, 1.25, 0):
                            window(m, 1.15, 2.2, RANDOM.choice(("window_warm", "window_dark")), 2)
                    elif what < 0.70:
                        door(m, 1.4, 2.7)
                    elif ivies < 9 and top - base > 5:
                        ivies += 1
                        with m.at(scale=1.7):
                            ivy(m, min(gap * 0.9, 3.2) / 1.7, 3.0, 50, ivies)
            if gap > 1.5 and top - ledge > 3.0 and not kept(*spot, ledge, top, 0.7):
                with m.at(x, ledge + 0.62, 0):
                    tall = min(2.6, top - ledge - 1.65)
                    window(m, 1.05 if gap > 2.2 else 0.7, tall, "window_warm" if RANDOM.random() < 0.5 else "window_dark", 2 if gap > 2.2 else 1, 0.08)


SHUT = [(0.55, 0.62, 0.6), (0.9, 0.55, 0.4), (0.6, 0.75, 0.5), (1.0, 0.85, 0.5)]


def village_front(house, side, line, p, q, low, floor_name):
    """A half-timbered house on a foot of stone."""
    long, (a, b), top = q - p, low, house.top
    base = max(a, b)
    with town.frame(side, line, p, q):
        rise = base + 2.75
        m.face([(0, a, 0), (long, b, 0), (long, rise, 0), (0, rise, 0)], "stone", house.color * 0.96)
        if abs(a - b) < 0.05:
            with m.at(0, base, 0):
                plinth(m, 0, long, 0.3, 0.05)
        with m.at(long / 2, rise, 0):
            fachwerk(m, long, top - rise, None, max(1, round(long / 1.7)), 0.55, color=house.paint)
        bays = max(1, round(long / 2.6))
        gap = long / bays
        for i in range(bays) if gap > 1.5 and abs(a - b) < 0.05 else ():
            x = gap * (i + 0.5)
            if kept(*at_wall(side, line, p, q, x), base, base + 2.7, 0.7):
                continue
            with m.at(x, base, 0):
                if (i + house.turn) % 4 == 1:
                    door(m, 1.1, 2.25)
                else:
                    with m.at(0, 1.05, 0):
                        casement(m, 1.0, 1.15, "window_warm" if RANDOM.random() < 0.6 else "window_dark", gap > 2.4)
                    bar(m, -0.55, 0.55, 0.72, 0.95, 0, 0.11, "planks", 0.8, 0.01, "-z")


INSIDE = {"stables": ("planks", 1.0), "stable steps": ("stone", 0.95), "kitchen": ("plaster", 0.97), "potions room": ("stone", 0.92)}


def inner(house, side, line, p, q, low, high, name):
    """A stretch of wall in a room."""
    long, (a, b) = q - p, low
    base = max(a, b)
    mat, tone = INSIDE.get(name, ("stone", 0.97))
    with town.frame(side, line, p, q):
        m.face([(0, a, 0), (long, b, 0), (long, high, 0), (0, high, 0)], mat, tone, grain=(0, 1, 0) if mat == "planks" else None)
        if long < 0.9 or abs(a - b) > 0.05:
            return
        with m.at(0, base, 0):
            plinth(m, 0, long, 0.3, 0.05)
            tall = high - base
            bays = max(1, round(long / 3.25))
            gap = long / bays
            if name in ("stables", "kitchen"):
                for i in range(bays + 1):
                    x = min(long - 0.12, max(0.12, gap * i))
                    bar(m, x - 0.12, x + 0.12, 0.3, tall, 0, 0.1, "timber", shade(0.85), 0.015, "-z", (0, 1, 0))
                for y in (1.5, tall - 0.3):
                    bar(m, 0, long, y, y + 0.18, 0, 0.08, "timber", shade(0.85), 0.01, "-z", (1, 0, 0))
                return
            if name != "great hall":
                return
            course(m, 0, long, 1.35, 1.55, 0.09, long=5.0)
            for i in range(1, bays):
                light_pier(m, 0.28, 0, tall, 0.11, x=gap * i, cap=False)
            for i in range(bays):
                spot = at_wall(side, line, p, q, gap * (i + 0.5))
                if kept(*spot, base, base + tall, 0.9):
                    continue
                with m.at(gap * (i + 0.5), 0, 0):
                    if i % 2 == 0:
                        with m.at(0, 2.1, 0):
                            window(m, 1.5, 3.4, "window_warm", 2)
                    else:
                        with m.at(0, 3.2, 0):
                            shield(m, 0.95)


def roof(house):
    """Steep, of slates, with the ridge along the longer side."""
    x0, x1, z0, z1 = house.box
    top, village = house.top, house.kind == "village"
    if house.narrow or getattr(house, "passage", None):
        m.quad((x0, top, z1), (x1, top, z1), (x1, top, z0), (x0, top, z0), "stone_trim", 0.8)
        if house.kind == "lid" and min(x1 - x0, z1 - z0) < 1.9:
            return
        # A parapet with teeth
        solid("Roofs", "Parapet", x0, x1, top, top + 0.55, z0, z1)
        bar(m, x0, x1, top, top + 0.55, z0, z1, "stone", 0.95, skip="-y")
        long, along = max(x1 - x0, z1 - z0), x1 - x0 > z1 - z0
        n = max(1, round(long / 2.6))
        for i in range(n):
            c = long * (i + 0.5) / n
            a = (x0 + c - 0.42, x0 + c + 0.42, z0, z1) if along else (x0, x1, z0 + c - 0.42, z0 + c + 0.42)
            solid("Roofs", "Tooth", a[0], a[1], top + 0.55, top + 1.3, a[2], a[3])
            bar(m, a[0], a[1], top + 0.55, top + 1.3, a[2], a[3], "stone_trim", shade(0.88), skip="-y")
        return
    along = x1 - x0 >= z1 - z0
    wide, long = (z1 - z0, x1 - x0) if along else (x1 - x0, z1 - z0)
    mat = RANDOM.choice(("clay", "clay", "shingle")) if village else "slate"
    over, h = 0.3, wide / 2 * (1.0 if village else 1.05)
    w, l = wide / 2 + over, long / 2
    drop = over * h / (wide / 2)
    c = ((x0 + x1) / 2, top, (z0 + z1) / 2)
    spin = yaw(0 if along else 90)
    k.hull("Roofs", title("Roof"), [vec(*c) + spin @ vec(x, y, z) for x in (-l, l) for y, z in ((0, -wide / 2), (0, wide / 2), (h, 0))])
    with m.at(*c, ry=0 if along else 90):
        for s in (-1, 1):
            out = m.matrix @ vec(0, 0, s)
            slates = [(-s * l, h, 0), (s * l, h, 0), (s * l, -drop, s * w), (-s * l, -drop, s * w)]
            if c[0] * out[0] > 29 or c[2] * out[2] > 53:  # Nobody sees the far side of the outer wings.
                m.face(slates[::-1], mat, 0.9)
            else:
                tiled(m, *slates, mat, piece=6.0, row=0.7, lift=0.03)
        m.quad((-l, -drop - 0.02, -w), (l, -drop - 0.02, -w), (l, -drop - 0.02, w), (-l, -drop - 0.02, w), "timber", 0.7)
        ridge(m, (-l, h, 0), (l, h, 0), "clay" if village else "copper", 0.1, 1.6)
        for s in (-1, 1):
            with m.at(s * l, 0, 0, ry=90 * s):
                sheet(m, [(-wide / 2, 0), (wide / 2, 0), (0, h)], "plaster" if village else "stone", house.color)
                for t in (-1, 1):
                    m.beam((t * w, -drop, 0.04), (0, h, 0.04), 0.1, 0.22, "timber" if village else "stone_trim", 0.9, 0.02, up=(t, 0, 0))
                if h > 2.2:
                    with m.at(0, h * 0.25, 0):
                        casement(m, 0.7, 0.9) if village else window(m, 0.8, min(1.8, h * 0.45), "window_warm", 1, 0.07)
        if not village and wide > 4:
            for i in range(round(long / 9)):  # Dormers towards both sides
                x = -l + long * (i + 0.5) / round(long / 9)
                for s in (0, 180):
                    with m.at(ry=s), m.at(x, h * 0.32, wide / 2 * 0.68 + 0.25):
                        dormer(m)
        if village and RANDOM.random() < 0.6:
            x = RANDOM.uniform(-0.3, 0.3) * long
            bar(m, x - 0.35, x + 0.35, h * 0.4, h + 0.9, -0.95, -0.25, "stone", 0.9, skip="-y")
            p = vec(*c) + spin @ vec(x, h * 0.4, -0.6)
            solid("Roofs", "Chimney", p[0] - 0.35, p[0] + 0.35, p[1], top + h + 0.9, p[2] - 0.35, p[2] + 0.35)


def ceiling(house):
    x0, x1, z0, z1 = house.box
    y = house.low
    m.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), "planks", 0.8, grain=(0, 0, 1))
    n = round((z1 - z0) / 2.2)
    for i in range(n):
        z = z0 + (z1 - z0) * (i + 0.5) / n
        bar(m, x0, x1, y - 0.24, y, z - 0.13, z + 0.13, "timber", shade(0.85), 0.02, "+y-x+x", (1, 0, 0))


def fill():
    """Every building, and every side of it that can be seen."""
    houses = buildings()
    for i, house in enumerate(houses):
        house.turn, house.paint = i, RANDOM.choice((1.0, (1.0, 0.94, 0.84), (1.0, 0.88, 0.74), (0.94, 0.97, 0.9)))
    for house in houses:
        x0, x1, z0, z1 = house.box
        if getattr(house, "hall", False):
            great_roof()
            continue
        if getattr(house, "passage", None):
            way_through(house)
            roof(house)
        else:
            solid("Lids" if house.lid else "Houses", "House", x0, x1, house.low, house.top, z0, z1)
            roof(house)
            if house.lid:
                ceiling(house)
        for side, p, q, low, others, line in town.edges(house, houses):
            lid = next((h for h in others if h.lid), None)
            beside = next((h for h in others if not h.lid), None)
            if side in ("z-", "x+"):
                low = low[::-1]
            if low[0] is None and low[1] is None:
                if beside is not None and beside.top < house.top - 0.01:
                    upper(house, side, line, p, q, max(beside.top, house.low))
                continue
            low = [low[0] if low[0] is not None else low[1], low[1] if low[1] is not None else low[0]]
            ax, az = town.SIDES[side]
            spot = ((p + q) / 2, line + az * 0.05) if az else (line + ax * 0.05, (p + q) / 2)
            name = next(n for n, f in plan.FLOORS.items() if plan.inside(f, *spot))
            if getattr(house, "passage", None):
                continue  # Its own walls are drawn with it.
            if lid is None:
                if house.lid:  # The front of a room over its open side
                    upper(house, side, line, p, q, house.low)
                else:
                    (village_front if house.kind == "village" else castle_front)(house, side, line, p, q, low, name)
            else:
                if house.lid:
                    if lid.top < house.top - 0.01 or getattr(lid, "hall", False):
                        upper(house, side, line, p, q, max(house.low, min(lid.top, house.top)))
                    continue
                if not getattr(lid, "passage", None):
                    inner(house, side, line, p, q, low, lid.low, name)
                if lid.top < house.top - 0.01:
                    upper(house, side, line, p, q, lid.top)
    return houses


def upper(house, side, line, p, q, y):
    if house.top - y < 0.02:
        return
    with town.frame(side, line, p, q), m.at((q - p) / 2, 0, 0):
        w = (q - p) / 2
        village = house.kind == "village"
        sheet(m, [(-w, y), (w, y), (w, house.top), (-w, house.top)], "plaster" if village else "stone", house.color)
        if not village and house.top - y > 0.8:
            head(2 * w, house.top)


# --- The great hall, site B ---

def great_roof():
    """Two slopes of slate on open trusses, with holes that let the sun in."""
    x0, x1, z0, z1 = HALL[:4]
    c, half, thick = (x0 + x1) / 2, (x1 - x0) / 2, 0.3
    y = lambda t: RIDGE + (EAVE - RIDGE) * t  # t: 0 at the ridge, 1 at the eaves
    bays = 8
    step = (z1 - z0) / bays

    def piece(s, t0, t1, a, b):
        corner = lambda t, z, down: (c + s * half * t, y(t) - down, z)
        k.hull("Hall", title("Slope"), [corner(t, z, d) for t in (t0, t1) for z in (a, b) for d in (0, thick)])
        tl, tr, br, bl = corner(t0, a, 0), corner(t0, b, 0), corner(t1, b, 0), corner(t1, a, 0)
        tiled(m, *((tr, tl, bl, br) if s > 0 else (tl, tr, br, bl)), "slate", piece=3.3)
        under = [corner(t0, a, thick), corner(t0, b, thick), corner(t1, b, thick), corner(t1, a, thick)]
        m.face(under, "planks", 0.9, grain=(0, 0, 1), flip=s > 0)
        for p, q in (((t0, a), (t1, a)), ((t1, b), (t0, b)), ((t0, b), (t0, a)), ((t1, a), (t1, b))):
            m.face([corner(*p, thick), corner(*q, thick), corner(*q, 0), corner(*p, 0)], "timber", 0.9, flip=s > 0)
    for s in (-1, 1):
        piece(s, 0.0, 0.3, z0, z1)
        piece(s, 0.72, 1.0, z0, z1)
        for i in range(bays):
            a, b = z0 + step * i, z0 + step * (i + 1)
            if i % 2:  # Open, with a frame of wood
                for z in (a + step / 3, a + 2 * step / 3):
                    m.beam((c + s * half * 0.3, y(0.3) - 0.14, z), (c + s * half * 0.72, y(0.72) - 0.14, z), 0.09, 0.12, "timber", 0.9)
            else:
                piece(s, 0.3, 0.72, a, b)
    ridge(m, (c, RIDGE, z0), (c, RIDGE, z1), "copper", 0.12, 1.6)
    for z, out in ((z0, -1), (z1, 1)):  # The gables
        points = [(x0, EAVE), (x1, EAVE), (c, RIDGE - 0.02)]
        k.hull("Hall", title("Gable"), [(x, h, z + d * out) for x, h in points for d in (0, 0.5)])
        for d, turned in ((0, 180 if out > 0 else 0), (0.5, 0 if out > 0 else 180)):
            with m.at(c, 0, z + d * out, ry=turned):
                sheet(m, [(-half, EAVE), (half, EAVE), (0, RIDGE)], "stone", 0.96)
                with m.at(0, 10.2, 0):
                    rose(m, 1.25, petals=10)
                for s in (-1, 1):
                    with m.at(s * 3.6, 8.1, 0):
                        window(m, 0.9, 2.1, "window_warm", 1)
    g = "Hall"
    for i in range(1, bays):
        z = z0 + step * i
        n = title("Truss")
        for s in (-1, 1):
            k.beam(g, f"{n}Rafter{s + 1}", (c + s * (half - 0.05), EAVE - 0.35, z), (c, RIDGE - 0.5, z), 0.26, 0.3)
            k.beam(g, f"{n}Brace{s + 1}", (c + s * (half - 0.02), 5.6, z), (c + s * 4.6, EAVE - 0.05, z), 0.24, 0.26)
        k.beam(g, f"{n}Tie", (x0, EAVE - 0.05, z), (x1, EAVE - 0.05, z), 0.3, 0.36)
        k.beam(g, f"{n}King", (c, EAVE, z), (c, RIDGE - 0.4, z), 0.24, 0.24)
        k.beam(g, f"{n}Collar", (c - 3.6, 11.0, z), (c + 3.6, 11.0, z), 0.22, 0.26)
        for x in (c - 4.6, c + 4.6):
            lamp(x, 5.6, z)
        if i % 2 == 0:
            for x in (c - 3.6, c + 3.6):
                with m.at(x, EAVE - 0.2, z):
                    chandelier(m, 0.85, 1.2, 9)


# --- Letters: the sites are seen from afar ---

def letter(one, size, mat="gold", color=1.0, z=0.0, thick=0.0):
    """A large letter around its middle, in the plane of the wall."""
    h, t = size / 2, size * 0.17
    strokes = []
    if one == "A":
        w = size * 0.40
        slant = t * 1.06
        strokes = [[(-w - t * 0.5, -h), (-w - t * 0.5 + slant, -h), (slant / 2, h), (-slant / 2, h)], [(w + t * 0.5 - slant, -h), (w + t * 0.5, -h), (slant / 2, h), (-slant / 2, h)], [(-w * 0.62, -h * 0.34), (w * 0.62, -h * 0.34), (w * 0.42, -h * 0.34 + t * 0.85), (-w * 0.42, -h * 0.34 + t * 0.85)]]
        for s in (-1, 1):  # Feet
            strokes.append([(s * w - t * 0.95, -h), (s * w + t * 0.95, -h), (s * w + t * 0.95, -h + t * 0.4), (s * w - t * 0.95, -h + t * 0.4)])
    else:
        w = -size * 0.30
        strokes = [[(w, -h), (w + t, -h), (w + t, h), (w, h)], [(w - t * 0.35, -h), (w + t * 0.5, -h), (w + t * 0.5, -h + t * 0.4), (w - t * 0.35, -h + t * 0.4)], [(w - t * 0.35, h - t * 0.4), (w + t * 0.5, h - t * 0.4), (w + t * 0.5, h), (w - t * 0.35, h)]]
        for middle, r, reach in ((h * 0.47, h * 0.53, 0.50), (-h * 0.47, h * 0.53, 0.60)):
            bow = lambda q, far: [(w + t * 0.9 + far * math.cos(a), middle + q * math.sin(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 11)]
            outer, inner_ = bow(r, size * reach), bow(r - t * 0.75, size * reach - t)
            strokes += [[a, c, d, b] for a, b, c, d in zip(inner_, inner_[1:], outer, outer[1:])]
    for i, points in enumerate(strokes):
        m.face([(x, y, z + 0.0015 * (i % 3)) for x, y in points], mat, color)


def site_banner(one, x, y, z, turned, wide=2.0, high=3.8):
    """A long cloth in the colour of the site, with its letter. y is its upper edge."""
    with m.at(x, y, z, ry=turned):
        banner(m, wide, high, A_CLOTH if one == "A" else B_CLOTH, sign=False)
        with m.at(0, -high * 0.40, 0.088):
            letter(one, wide * 0.72, "cloth_cream", 1.0)
            for s in (-1, 1):
                r = wide * 0.55
                m.face([(-wide * 0.36, s * r - 0.02, 0), (wide * 0.36, s * r - 0.02, 0), (wide * 0.36, s * r + 0.02, 0), (-wide * 0.36, s * r + 0.02, 0)], "gold")


def tablet(one, x, y, z, turned, way=0, size=0.95):
    """A carved stone that shows the way: the letter, and an arrow to the left (-1), right (1) or ahead (0)."""
    with m.at(x, y, z, ry=turned):
        w, h = size * 0.62, size * 0.9
        bar(m, -w, w, -h, h * 0.85, 0, 0.1, "stone_trim", 1.0, 0.03, "-z")
        bar(m, -w + 0.08, w - 0.08, -h + 0.08, h * 0.85 - 0.08, 0.1, 0.106, A_CLOTH if one == "A" else B_CLOTH, 0.95, skip="-z")
        with m.at(0, size * 0.16, 0.112):
            letter(one, size * 0.86, "cloth_cream")
        turned = {0: 90, 1: 0, -1: 180}[way]
        with m.at(0, -h + size * 0.27, 0.112, basis=turn((0, 0, 1), turned)):
            s = size * 0.2
            m.face([(0, -s * 0.8, 0), (s * 1.1, 0, 0), (0, s * 0.8, 0)], "gold")
            m.face([(-s * 1.2, -s * 0.28, 0), (0, -s * 0.28, 0), (0, s * 0.28, 0), (-s * 1.2, s * 0.28, 0)], "gold")


def site_floor(one, letters, size):
    """A border of pale stone and gold around the place for the bomb, and letters in the floor."""
    x0, x1, z0, z1 = plan.SITES[one]
    y = plan.floor_at(x0 + 0.1, z0 + 0.1)
    cloth = A_CLOTH if one == "A" else B_CLOTH
    for a, t, mat, up in ((0.0, 0.42, "stone_trim", 0.006), (0.13, 0.16, cloth, 0.010)):
        u0, u1, v0, v1 = x0 + a, x1 - a, z0 + a, z1 - a
        for p, q, r, s in ((u0, u1, v0, v0 + t), (u0, u1, v1 - t, v1), (u0, u0 + t, v0 + t, v1 - t), (u1 - t, u1, v0 + t, v1 - t)):
            m.quad((p, y + up, s), (q, y + up, s), (q, y + up, r), (p, y + up, r), mat, 0.95)
    for x, z, turned in letters:
        with m.at(x, y + 0.006, z, ry=turned), m.at(basis=turn((1, 0, 0), -90)):
            m.face([(px, py, 0) for px, py in circle(size * 0.82, n=28)], "stone_trim", 0.95)
            molding(m, circle(size * 0.74, n=28), circle(size * 0.79, n=28), 0.004, "gold", closed=True, base=0.003)
            letter(one, size, cloth, z=0.005)


# --- Things in the way ---

def oak(x, z, y):
    """The old oak of the court: a ring of stone around a trunk, and a crown over the roofs."""
    ring, sides = 1.65, 8
    k.drum("Cover", "OakRing", (x, y, z), ring, 0.9, sides, start=22.5)
    k.drum("Cover", "OakTrunk", (x, y + 0.9, z), 0.85, 1.6, 8, 0.62, 22.5)
    k.drum("Cover", "OakTrunkTop", (x, y + 2.5, z), 0.62, 3.6, 8, 0.5, 22.5)
    r = np.random.default_rng(3)
    with m.at(x, y, z):
        m.lathe([(ring + 0.05, 0), (ring + 0.05, 0.16), (ring, 0.2), (ring, 0.74)], "stone", 1.0, sides, False, 22.5, caps=False)
        m.lathe([(ring, 0.72), (ring + 0.05, 0.75), (ring + 0.05, 0.9), (ring - 0.42, 0.9), (ring - 0.42, 0.8)], "stone_trim", 0.97, sides, False, 22.5, caps=False)
        m.lathe([(ring - 0.4, 0.84), (0, 0.9)], "grass", 0.9, sides, False, 22.5, caps=False)
        for i in range(8):
            with m.at(ry=45 * i), m.at(0, 0.22, ring * math.cos(math.pi / 8)):
                molding(m, circle(0.15, 0, 0.25, 10), circle(0.21, 0, 0.25, 10), 0.03, "stone_trim", closed=True)
                m.face([(a, b, FLUSH) for a, b in circle(0.15, 0, 0.25, 10)], "stone_dark")
        bark = (0.95, 0.86, 0.74)
        for i in range(9):  # Strands wind around each other
            t0 = 2 * math.pi * i / 9
            pts = [(math.sin(t0 + h * 0.13) * q, h, math.cos(t0 + h * 0.13) * q) for h, q in ((0.72, 0.84), (1.15, 0.62), (1.9, 0.47), (3.0, 0.38), (4.4, 0.34), (5.9, 0.36))]
            m.tube(smooth(pts, 2), 0.25, "timber", np.multiply(bark, shade(0.8)), 7, caps=False)
        tips = []
        for i in range(9):
            t = 2 * math.pi * i / 9 + 0.3 * (i % 2)
            reach, high = float(r.uniform(3.0, 5.0)), float(r.uniform(7.2, 10.4))
            bend = [(0, 4.6, 0), (math.sin(t) * reach * 0.35, 6.3, math.cos(t) * reach * 0.35), (math.sin(t) * reach * 0.75, high * 0.82, math.cos(t) * reach * 0.75), (math.sin(t) * reach, high, math.cos(t) * reach)]
            pts = smooth(bend, 3)
            for j, (a, b) in enumerate(zip(pts, pts[1:])):
                m.tube([a, b], 0.27 - 0.022 * j, "timber", np.multiply(bark, 0.9), 6, caps=False)
            tips.append(vec(*bend[-1]))
            tips.append(vec(*bend[2]) + vec(0, 0.9, 0))
        tips += [vec(0, 10.8, 0), vec(1.6, 11.4, 0.8), vec(-1.5, 11.2, -1.0), vec(0.2, 9.2, 0.4)]
        for tip in tips:
            size = float(r.uniform(1.25, 1.85))
            with m.at(*tip, ry=float(r.uniform(0, 360)), basis=np.diag((1.0, 0.72, 1.0))):
                m.sphere(size * 0.74, "grass", 0.75, 9, 6)
            for _ in range(150):
                way = unit(r.normal(0, 1, 3))
                p = tip + way * size * vec(1.0, 0.72, 1.0) * float(r.uniform(0.82, 1.1))
                with m.at(*p, basis=facing(way)):
                    light_leaf(m, vec(0, 0, 0), float(r.uniform(0.3, 0.46)), r, 0.85 + 0.35 * way[1], True)


def statue(x, z, y):
    """The founder, in stone, on a tall foot."""
    k.two("Cover", "StatueFoot", (x, y, z), (2.9, 0.5, 2.9), draw=on((0, 0, 0), plinth=0.1, quoin=False))
    k.two("Cover", "StatueBlock", (x, y + 0.5, z), (1.7, 1.9, 1.7), draw=lambda q, s: (stonebox(q, s, "stone", quoin=False), around(q, 1.7, 1.7, lambda w, i: put_emblem(q))))
    k.drum("Cover", "StatueBody", (x, y + 2.4, z), 0.62, 3.1, 8, 0.4)
    with m.at(x, y + 2.35, z, ry=0, scale=1.5, swap={"steel": "stone_trim", "cloth_red": "stone_trim", "timber": "stone_trim", "void": "stone_dark"}):
        armour(m)


def put_emblem(q):
    with q.at(0, 1.0, 0):
        emblem(q, 0.42)


def fountain(x, z, y):
    k.drum("Cover", "Fountain", (x, y, z), 1.4, 0.85, 12)
    k.drum("Cover", "FountainStem", (x, y + 0.85, z), 0.55, 1.5, 8, 0.25)
    with m.at(x, y, z):
        m.lathe([(1.46, 0), (1.46, 0.14), (1.38, 0.2), (1.38, 0.66), (1.46, 0.7), (1.46, 0.85), (1.16, 0.85), (1.16, 0.62)], "stone_trim", 0.92, 12, False, caps=False)
        with m.at(0, 0.7, 0):
            m.lathe([(1.18, 0), (0, 0.001)], "water", 1.0, 12, False, caps=False)
        m.lathe([(0.42, 0.6), (0.3, 0.9), (0.2, 1.2), (0.26, 1.4), (0.72, 1.62), (0.78, 1.72), (0.66, 1.7), (0.16, 1.62), (0.12, 2.0), (0.2, 2.1), (0, 2.4)], "stone_trim", 0.95, 12, caps=False)
        with m.at(0, 2.42, 0):
            m.sphere(0.13, "gold")


def hay(q, size):
    """Bales in layers."""
    w, h, d = size
    rows = round(h / 0.55)
    straw = (0.72, 0.68, 0.53)
    for j in range(rows):
        n = round(w / 1.0) if j % 2 == 0 else max(1, round(w / 1.4))
        for i in range(n):
            a, b = -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n
            bar(q, a + 0.01, b - 0.01, h * j / rows, h * (j + 1) / rows - 0.01, -d / 2, d / 2, "cloth_cream", np.multiply(straw, shade(0.85)), 0.06, "" if j else "-y", (1, 0, 0))
            for x in (a + (b - a) * 0.28, a + (b - a) * 0.72):
                for s in (-1, 1):
                    bar(q, x - 0.012, x + 0.012, h * j / rows + 0.03, h * (j + 1) / rows - 0.04, s * d / 2 - 0.01, s * d / 2 + 0.01, "timber", 1.0, skip="-y+y-x+x")
    r = np.random.default_rng(5)
    with q.only("Clutter"):
        for _ in range(int(w * d * 60)):
            x, z, t = float(r.uniform(-w / 2, w / 2)), float(r.uniform(-d / 2, d / 2)), float(r.uniform(0, 3.1))
            v = vec(math.cos(t), 0.1, math.sin(t)) * 0.12
            side = vec(-math.sin(t), 0, math.cos(t)) * 0.008
            p = vec(x, h + 0.01, z)
            q.face([p - v - side, p + v - side, p + v + side, p - v + side], "cloth_cream", straw, flip=True)


def stall(q, size):
    """A partition of boards between two horses."""
    w, h, d = size
    n = round(w / 0.3)
    for i in range(n):
        bar(q, -w / 2 + w * i / n + 0.004, -w / 2 + w * (i + 1) / n - 0.004, 0.0, h - 0.1, -d / 2 + 0.07, d / 2 - 0.07, "planks", shade(0.8), 0.008, "-y", (0, 1, 0))
    for y in (0.3, 1.1, h - 0.16):
        bar(q, -w / 2, w / 2, y, y + 0.16, -d / 2 + 0.02, d / 2 - 0.02, "timber", shade(0.85), 0.012, "", (1, 0, 0))
    for s in (-1, 1):
        bar(q, s * (w / 2 - 0.13) - 0.13, s * (w / 2 - 0.13) + 0.13, 0, h, -d / 2, d / 2, "timber", 0.9, 0.02, "-y", (0, 1, 0))


def wagon(q, size):
    """A cart with a load up to the top of its solid."""
    w, h, d = size
    cart_look(q, (w, 1.15, d))
    with q.at(0, 1.15, 0):
        cargo(q, (w - 0.16, h - 1.15, d - 0.3), 31)


def tent(q, size):
    """A market stall with a striped roof."""
    w, h, d = size
    bar(q, -w / 2, w / 2, 0, 1.0, -d / 2, d / 2, "planks", 0.85, 0.02, "-y", (0, 1, 0))
    bar(q, -w / 2 + 0.1, w / 2 - 0.1, 1.0, h - 0.2, -d / 2 + 0.1, d / 2 - 0.1, "planks", 0.55, skip="-y")
    for a in (-1, 1):
        for b in (-1, 1):
            bar(q, a * (w / 2 - 0.07) - 0.07, a * (w / 2 - 0.07) + 0.07, 1.0, h, b * (d / 2 - 0.07) - 0.07, b * (d / 2 - 0.07) + 0.07, "timber", 0.9, 0.01, "-y")

    def side(wide, i):
        n = 8
        for j in range(n):
            a, b = -wide / 2 + wide * j / n, -wide / 2 + wide * (j + 1) / n
            mat = "cloth_cream" if j % 2 else "copper"
            q.quad((a * 1.1, h - 0.28, 0.14), (b * 1.1, h - 0.28, 0.14), (b * 1.1, h, 0.14), (a * 1.1, h, 0.14), mat)
            q.face([(a * 1.1, h, 0.14), (b * 1.1, h, 0.14), (0, h + 1.1, -wide / 2)], mat, 0.95)
        for j in range(5):
            x = (j - 2) * wide * 0.18
            with q.at(x, 1.02, -0.02):
                q.sphere(0.1, ("leaves", "copper", "gold")[j % 3], (1, 0.8, 0.5), 7, 5)
    around(q, w, d, side)


def tomb(q, size):
    w, h, d = size
    stonebox(q, (w, h - 0.18, d), "stone", quoin=False, cap=0.14)
    around(q, w, d, lambda wide, i: [with_at(q, x, lambda: blind_arch(q, 0.34, 0.5, "stone_dark", 0.03, 0.05, False)) for x in np.linspace(-wide / 2 + 0.35, wide / 2 - 0.35, 5 if wide > 2 else 2)])
    with q.at(0, h - 0.18, 0):  # A sleeping knight, hinted at by his sword
        q.box((w * 0.94, 0.14, d * 0.84), "stone_trim", 0.95, 0.05, skip="-y")
        q.beam((-w * 0.34, 0.15, 0), (w * 0.3, 0.15, 0), 0.09, 0.03, "iron", 1.0)
        q.beam((w * 0.18, 0.15, -0.2), (w * 0.18, 0.15, 0.2), 0.05, 0.04, "gold", 1.0)


def with_at(q, x, draw):
    with q.at(x, 0.24, 0):
        draw()


def barrels(x, z, y, w):
    for i, (a, b) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        r, h = w * 0.25, 1.1 - 0.08 * (i % 2)
        at = (x + a * r, y, z + b * r)
        k.drum("Cover", title("Barrel"), at, r * 0.97, h, 12)
        with m.at(*at):
            barrel(m, r, h)


def things():
    for name, x, z, w, d, h, turned in plan.COVERS:
        y, size = plan.floor_at(x, z), (w, h, d)
        if name == "oak":
            oak(x, z, y)
        elif name == "statue":
            statue(x, z, y)
        elif name == "fountain":
            fountain(x, z, y)
        elif name == "well":
            well("Cover", (x, y, z))
        elif name == "barrels":
            barrels(x, z, y, w)
        elif name == "armour":
            thing(name, x, z, (0.8, 2.1, 0.7), 0, lambda q, s: armour(q))
        elif name == "table":
            thing(name, x, z, size, 0, lambda q, s: feast(q, s, B_CLOTH))
            for s in (-1, 1):
                thing("bench", x + s * 1.1, z, (0.42, 0.45, d - 0.6), 0, long_bench)
        elif name not in ("oak ring", "arcade", "corner"):
            seed = count
            draw = {"hedge": lambda q, s: large_hedge(q, s, seed), "cargo": lambda q, s: cargo(q, s, seed), "crate": lambda q, s: cargo(q, s, seed), "bookcase": lambda q, s: light_bookcase(q, *s, sides=(1, -1)),
                    "chests": lambda q, s: chest_row(q, s) if s[0] > s[2] else with_turn(q, s, chest_row), "tomb": tomb, "cart": wagon, "hay": hay, "stall": stall, "desk": reading_table, "tent": tent}[name]
            if name == "cart" and turned == 90:
                size = (d, h, w)
            thing(name, x, z, size, turned, draw)


def long_bench(q, size):
    with_turn(q, size, bench)


def with_turn(q, size, draw):
    w, h, d = size
    with q.at(ry=90):
        draw(q, (d, h, w))


# --- The cloister ---

def cloister():
    """Four walks under lean-to roofs around a well."""
    x0, x1, z0, z1, y = plan.FLOORS["cloister"]
    top, gx, gz0, gz1 = 5.1, 6.0, -23.0, -15.0
    for n, z, corner in (("North", gz0, 1), ("South", gz1, -1)):
        holes = [opening(1.45, 1.9, 2.75)] + [opening(6.25 + i * 2.25, 1.75, 2.75, 0.9) for i in (-1, 0, 1)] + [opening(11.05, 1.9, 2.75)]
        arch_wall("Cloister", n, (-6.25, z), (6.25, z), y, top, holes, 0.5, border=0.12)
    for n, x in (("West", -gx), ("East", gx)):
        holes = [opening(1.05, 1.6, 2.75), opening(3.75, 2.2, 2.75, 0.9), opening(6.45, 1.6, 2.75)]
        arch_wall("Cloister", n, (x, gz0 + 0.25), (x, gz1 - 0.25), y, top, holes, 0.5, ends="", border=0.12)
    a, b = (-gx - 0.35 + 0.7, gx + 0.35 - 0.7, gz0 - 0.35 + 0.7, gz1 + 0.35 - 0.7), (x0, x1, z0, z1)  # Inner and outer edge
    low, high, thick = top, 6.5, 0.22
    corners = lambda r, h: [(r[0], h, r[2]), (r[1], h, r[2]), (r[1], h, r[3]), (r[0], h, r[3])]
    inside_, outside = corners(a, low), corners(b, high)
    for i in range(4):
        j = (i + 1) % 4
        quad = [outside[i], outside[j], inside_[j], inside_[i]]
        k.hull("Cloister", title("Walk"), [(px, py - d, pz) for px, py, pz in quad for d in (0, thick)])
        tiled(m, outside[j], outside[i], inside_[i], inside_[j], "slate", piece=3.0)
        m.face([(px, py - thick, pz) for px, py, pz in quad], "planks", 0.85, flip=False)
        p, q = vec(*inside_[i]), vec(*inside_[j])
        m.face([p, q, q - UP * thick, p - UP * thick], "timber", 0.9, flip=False)
        m.face([p, q, q - UP * thick, p - UP * thick], "timber", 0.9, flip=True)
    for x, z in ((-7.5, -24.5), (0, -24.5), (7.5, -24.5), (-7.5, -19), (7.5, -21), (-7.5, -13.5), (0, -13.5), (7.5, -13.5)):
        with m.at(x, 5.5, z):
            hanging_lantern(m)
        lamp(x, 4.7, z)


# --- The clock tower ---

def clock_tower():
    x, z, w = -4.75, -7.0, 7.4
    y0, y1, y2 = 9.0, 15.4, 20.6
    solid("Tower", "Shaft", x - w / 2, x + w / 2, y0, y1, z - w / 2, z + w / 2)
    solid("Tower", "Clock", x - w / 2, x + w / 2, y1, y2, z - w / 2, z + w / 2)
    solid("Tower", "Rim", x - w / 2 - 0.3, x + w / 2 + 0.3, y2, y2 + 0.9, z - w / 2 - 0.3, z + w / 2 + 0.3)
    spire_solid("Tower", "Spire", (x, y2 + 0.9, z), w * 0.44, 11, 8, 22.5)
    with m.at(x, y0, z):
        m.box((w, y2 - y0, w), "stone", 1.0, skip="+y-y")
        quoins(m, w, w, 0, y2 - y0, out=0.05)
        for y in (0.9, y1 - y0 - 0.2):
            band(m, w, w, y, 0.26, 0.1)

        def side(wide, i):
            for s in (-1, 1):
                with m.at(s * 1.55, 1.7, 0):
                    window(m, 1.15, 3.6, "window_warm" if (i + s) % 2 else "window_dark")
            with m.at(0, y1 - y0, 0, scale=w / 9.0):
                clock(m)
        around(m, w, w, side)
        with m.at(0, y2 - y0, 0):
            m.box((w + 0.6, 0.9, w + 0.6), "stone_trim", 0.95, 0.04)
            around(m, w + 0.6, w + 0.6, lambda wide, i: [with_at(m, (j - 4) * 0.84, lambda: blind_arch(m, 0.4, 0.55, "stone_dark", 0.04, 0.06, False)) for j in range(9)])
            with m.at(0, 0.9, 0):
                spire(m, w * 0.44, 11, 8, vane=True)
            for a in (-1, 1):
                for b in (-1, 1):
                    with m.at(a * w / 2, 0.9, b * w / 2):
                        pinnacle(m, 0.55, 3.6)


# --- What hangs and stands around ---

SIGNS = [  # letter, x, upper edge, z, which way it looks (0 is south), width, height
    ("A", -19.5, 8.2, -24.97, 0, 2.5, 4.6), ("A", -27.97, 8.0, -15.5, 90, 2.3, 4.2), ("A", -11.03, 8.0, -7.6, -90, 2.0, 3.8),
    ("B", 21.9, 7.0, -23.97, 0, 2.3, 4.2), ("B", 27.97, 6.9, -14.1, -90, 2.1, 4.0), ("B", 12.03, 6.9, -9.4, 90, 2.1, 4.0), ("B", 19.6, 6.9, 1.97, 180, 2.0, 3.8),
]
TABLETS = [  # letter, x, middle, z, which way it looks, where the arrow points
    ("A", -14.2, 2.1, 41.97, 0, -1), ("B", 14.7, 2.1, 41.97, 0, 1), ("A", -4.5, 2.1, 40.97, 0, -1), ("B", 1.3, 2.1, 40.97, 0, 1), ("A", -21.8, 2.1, 13.97, 0, -1),
    ("B", 22.8, 2.0, 10.97, 0, 1), ("A", -8.97, 4.0, 3.0, 90, 1), ("B", 8.97, 4.0, 14.8, -90, -1), ("A", -8.97, 4.0, -19.0, 90, -1), ("B", 8.97, 4.0, -18.7, -90, -1),
    ("A", -11.97, 5.1, -41.2, 90, 1), ("B", 11.97, 5.1, -41.2, -90, -1), ("A", -17.8, 4.0, -26.97, 180, -1), ("B", 19.3, 3.2, -26.03, 180, 1),
]
LANTERNS = [  # x, y, z, which way
    (-18.8, 2.9, 41.97, 0), (19.4, 2.9, 41.97, 0), (8.4, 2.9, 40.97, 0), (2.6, 2.9, 40.97, 0), (-19.9, 2.9, 13.97, 0), (2.7, 4.7, 20.0, 180), (8.3, 4.7, 20.0, 180),
    (-6.9, 4.7, -2.0, 0), (-2.6, 4.7, -2.0, 0), (-28.0, 4.6, -4.5, 90), (-28.0, 4.6, -21.0, 90), (-11.0, 4.6, -12.0, -90), (-23, 4.6, -25.0, 0), (-9.0, 4.6, 8.0, 90), (9.0, 4.6, 9.0, -90),
    (-12.0, 5.7, -49.5, 90), (12.0, 5.7, -49.5, -90), (-27.0, 4.6, -30.0, 90), (-13.0, 4.6, -34.0, -90), (14.0, 2.9, 31.0, 90), (28.0, 2.9, 34.5, -90), (-28.0, 2.9, 27.0, 90), (-13.0, 2.9, 33.0, -90),
    (-28, 2.9, 44.5, 90), (28, 2.9, 44.5, -90), (-3.0, 5.7, -52, 0), (3.0, 5.7, -52, 0),
]


def keep():
    for _, x, top, z, _, w, h in SIGNS:
        KEEP.append((x, z, top - h, top, w / 2 + 0.1))
    for _, x, y, z, *_ in TABLETS:
        KEEP.append((x, z, y - 0.9, y + 0.9, 0.7))
    for x, y, z, _ in LANTERNS:
        KEEP.append((x, z, y - 0.5, y + 0.3, 0.2))


def dress():
    for one in SIGNS:
        site_banner(*one)
    for one in TABLETS:
        tablet(*one)
    for x, y, z, turned in LANTERNS:
        with m.at(x, y, z, ry=turned):
            wall_lantern(m)
    site_floor("A", [(-20, -18.9 + 0.45, 0), (-20, -12.35, 0)], 1.9)
    site_floor("B", [(20, -17.0, 0), (20, -11.0, 0)], 2.0)
    y = HALL[4]
    for z in (-20.9, -1.2):  # Carpets where no letter lies
        with m.at(20, y, z):
            rug(m, 5.0, 2.0, B_CLOTH)
    path([(-16.7, 39), (-17.4, 35), (-22.0, 33), (-21.6, 26.6), (-19.8, 22.2), (-19.2, 17), (-24.2, 15.6), (-24.7, 14)])
    path([(-20.5, -37), (-20.8, -33.6), (-16.0, -30.6), (-15.1, -27)])
    r = np.random.default_rng(8)
    spot = lambda a, b, c, d: lambda q: (float(q.uniform(a, b)), float(q.uniform(c, d)))
    with m.only("Clutter"):
        grass(m, 100, r, spot(-27.8, -13.2, 14.3, 38.8))
        with m.at(0, 2.0, 0):
            grass(m, 50, r, spot(-26.8, -13.2, -36.8, -27.3))
    for a, b, y, seed in (((-28, 39), (-28, 14), 0, 1), ((-13, 14), (-13, 39), 0, 2), ((-28, 3), (-28, -25), 2, 3), ((-11, -25), (-11, -18), 2, 4), ((-11, -14), (-11, -2), 2, 5), ((-28, -25), (-17, -25), 2, 6), ((-9, 20), (-9, 2.2), 2, 7), ((9, -2), (9, 11), 2, 8),
                          ((14, 27), (14, 39), 0, 9), ((12, 52), (-11, 52), 0, 12), ((-28, 47.5), (-28, 42), 0, 13)):
        with m.at(0, y, 0):
            litter(m, a, b, seed, 0.15, 0.9)
    # The compass of the yard, smaller, in front of the founder
    with m.at(-2.5, 2.006, 14.6, basis=turn((1, 0, 0), -90)):
        m.face([(x, y, 0) for x, y in circle(2.6, n=32)], "stone_trim", 0.85)
        molding(m, circle(2.2, n=32), circle(2.45, n=32), 0.005, "stone_dark", closed=True, base=0.002)
        for i in range(8):
            with m.at(basis=turn((0, 0, 1), 45 * i)):
                far = 2.1 if i % 2 == 0 else 1.4
                m.face([(0, 0, 0.004 + 0.001 * (i % 2)), (0.3, 0.3, 0.004 + 0.001 * (i % 2)), (0, far, 0.004 + 0.001 * (i % 2))], "stone_dark", 0.9)
                m.face([(0, 0, 0.004 + 0.001 * (i % 2)), (0, far, 0.004 + 0.001 * (i % 2)), (-0.3, 0.3, 0.004 + 0.001 * (i % 2))], "copper", 0.8)
    rooms()


def rooms():
    for x, z in ((20.6, 24.5), (25.4, 24.5), (20.6, 14), (25.4, 14), (25.5, 8)):
        with m.at(x, 4.45, z):
            hanging_lantern(m)
        lamp(x, 3.7, z)
    for x, z in ((13.5, 14.3), (13.5, 8.6)):
        with m.at(x, 5.85, z):
            chandelier(m, 0.5, 0.7, 6)
        lamp(x, 5.0, z)
    for x, z in ((17.3, -31), (23.8, -31)):
        with m.at(x, 5.05, z):
            chandelier(m, 0.6, 0.8, 8)
        lamp(x, 4.1, z)
    # Shelves along the walls of the potions room, and bottles that glow
    for x, z, w, turned in ((16.27, 11.0, 5.0, -90), (12.0, 16.77, 2.4, 180)):
        thing("shelf", x, z, (w, 2.5, 0.42), turned, lambda q, s: light_bookcase(q, *s))
    r = np.random.default_rng(4)
    with m.at(13.6, 3.1, 11.2):
        for i in range(9):
            with m.at(float(r.uniform(-0.55, 0.55)), 0, float(r.uniform(-1.35, 1.35))):
                s = float(r.uniform(0.8, 1.3))
                m.lathe([(0.05 * s, 0), (0.08 * s, 0.04 * s), (0.08 * s, 0.1 * s), (0.025 * s, 0.17 * s), (0.025 * s, 0.24 * s), (0.035 * s, 0.25 * s)], ("leaves", "copper", "glow_blue", "window_warm", "gold")[i % 5], 1.0, 9)
    k.drum("Cover", "Cauldron", (11.5, 2.0, 7.2), 0.55, 0.95, 10)
    with m.at(11.5, 2.0, 7.2):
        m.lathe([(0.2, 0), (0.42, 0.12), (0.55, 0.42), (0.5, 0.75), (0.45, 0.82), (0.55, 0.95), (0.44, 0.95), (0.42, 0.8)], "iron", 1.0, 14, caps=False)
        with m.at(0, 0.8, 0):
            m.lathe([(0.44, 0), (0, 0.001)], "grass", (0.7, 1.0, 0.5), 14, caps=False)
        for i in range(5):
            with m.at(0.22 * math.cos(i * 1.4), 0.82, 0.22 * math.sin(i * 1.7)):
                m.sphere(0.05 + 0.01 * i, "grass", (0.8, 1.0, 0.6), 7, 5)
    hearth("Kitchen", 14.0, 1.2, -32.5)
    lamp(15.4, 3.4, -32.5)
    for i, x in enumerate(np.linspace(19.4, 26.2, 9)):  # Hams and herbs over the kitchen table
        with m.at(float(x), 5.02, -33.6):
            m.tube([(0, 0, 0), (0, -0.35, 0)], 0.01, "iron", sides=4)
            with m.at(0, -0.7, 0):
                m.lathe([(0, 0), (0.1, 0.06), (0.12, 0.18), (0.05, 0.34), (0.02, 0.4)], "clay" if i % 2 else "grass", 0.9, 8, caps=False)
    # Life in the village
    cart_wheel_spots = ((-26.9, 41.97), (26.0, 41.97))
    for x, z in cart_wheel_spots:
        with m.at(x, 0.55, z + 0.09, basis=turn((1, 0, 0), -6)):
            wheel(m, 0.55)
    for a, b in (((-11, 6.2, 44), (11, 6.0, 43.6)), ((-10.5, 6.6, 50), (10.5, 6.3, 48)), ((3, 6.4, 37), (8, 6.3, 36.4))):
        flags(a, b)


def flags(a, b):
    """Small cloths on a rope across the street."""
    a, b = vec(*a), vec(*b)
    at = lambda t: a + (b - a) * t - UP * 0.9 * 4 * t * (1 - t)
    m.tube([at(t) for t in np.linspace(0, 1, 15)], 0.012, "timber", sides=4, caps=False)
    n = round(float(np.linalg.norm(b - a)) / 0.55)
    along = unit(b - a)
    for i in range(1, n):
        p = at(i / n)
        points = [p - UP * 0.42, p + along * 0.16, p - along * 0.16]
        for back in (False, True):
            m.face(points, ("cloth_cream", "copper", "cloth_cream", "gold")[i % 4], shade(0.85), flip=back)


# --- Writing it down ---

def mood():
    """That of Thornwick, with the lamps of this map."""
    text = open(os.path.join(ROOT, "world", "moods", "thornwick.tres")).read()
    spots = ", ".join(_numbers(p) for p in LAMPS)
    text = re.sub(r"more_lamps = .*", f"more_lamps = PackedVector3Array({spots})", text)
    open(os.path.join(ROOT, "world", "moods", "thornwick_bomb.tres"), "w", newline="\n").write(text)


def _numbers(p):
    return ", ".join(f"{float(v):.3g}" for v in p)


def main():
    keep()
    ground()
    fill()
    cloister()
    clock_tower()
    things()
    dress()
    on_floor = lambda x, z: (x, plan.floor_at(x, z), z)
    spots = lambda places: [on_floor(*p) for p in places]
    write_scene(k, ["thornwick_bomb", "thornwick_skyline"], (0, 0, 45), HALF, spots(plan.ATTACKERS), spots(plan.DEFENDERS), spots(plan.ATTACKERS + plan.DEFENDERS),
                spots([(-4, 8), (-17.5, -12), (20, -13), (0, -46)]), (on_floor(0, 46.5), on_floor(0, -48)),
                bomb_sites=[(*box, plan.floor_at(box[0] + 0.1, box[2] + 0.1)) for box in plan.SITES.values()],
                targets=[("CourtTarget", on_floor(-4, 6), 1, ""), ("GardenTarget", on_floor(-21, 26), 1, "strafes = true\n"), ("SiteATarget", on_floor(-16, -18), 1, ""), ("SiteBTarget", on_floor(20, -18), 1, ""), ("Shooting", on_floor(20, -22.5), 2, "")])
    mood()
    m.save("thornwick_bomb")
    print({tier: sum(len(f[0]) - 2 for key, one in m.faces.items() if key[3] == tier for f in one) for tier in {key[3] for key in m.faces}})


if __name__ == "__main__":
    main()
