"""Brutal Defusal: a housing and power works of cast concrete, for the bomb. Where everything
is stands in brutal_bomb_plan.py; this fills the space between the ways with buildings and
draws them with the kit of the map Brutal.

    python3 art/maps/brutal_bomb.py"""
import random

import azulejo as town  # For how it cuts the space between the ways into houses.
import brutal_bomb_plan as plan
import brutal_parts
import concrete
from brutal_parts import *
from versions import *

X, Z = 31.0, 55.0
DEEP = -1.5
BOARD, PANEL, RAW, DARK = "board_concrete", "panel_concrete", "raw_concrete", "dark_concrete"
COLORS = {"A": "paint_red", "B": "paint_yellow"}
RANDOM = random.Random(23)

town.plan, town.WEST_END, town.EAST_END, town.NORTH_END, town.SOUTH_END = plan, -X, X, -Z, Z


def _bites_below(m, a, b, whole, all_bites=concrete._bites):
    """Edges are only chipped where you stand close to them."""
    return [] if min((m.origin + m.matrix @ np.asarray(v, float))[1] for v in (a, b)) > 4.2 else all_bites(m, a, b, whole)


concrete._bites = _bites_below


class Yard(Single, Works):
    def look(self, draw, name="look"):
        self.model.r = random.Random(name)
        draw(self.model)


m = Concrete((22.0, 22.0))
m.rich = True
m.mirrored = False
k = Yard("brutal_bomb", m)
count = 0


def title(name):
    global count
    count += 1
    return "%s%d" % (name.title().replace(" ", ""), count)


def ivy(m, *where, hang=ivy):
    """The same, but with flat stems: there is a lot of it here."""
    def stem(a, b, *_):
        m.face([(a[0] - .003, *a[1:]), (b[0] - .003, *b[1:]), (b[0] + .003, *b[1:]), (a[0] + .003, *a[1:])], "grass", .4)
    m.beam = stem
    hang(m, *where)
    del m.beam


def fewer_leaves(m, x, y, z, size, leaves=13, grow=brutal_parts.fern):
    grow(m, x, y, z, size, round(leaves * .65))


brutal_parts.fern = fewer_leaves


def pane(step, high):
    """A window. Far up it is simple."""
    def draw(m, w, h, d):
        m.rich = not high
        glass(step)(m, w, h, d)
        m.rich = True
    return draw


# --- The ground ---

FLOORING = {"site B": (RAW, 3.0, .88), "depot": (RAW, 4, .9), "docks": (RAW, 4, .9), "bend": (RAW, 4, .9), "mid street": (RAW, 2, .95), "pipe alley": (RAW, 2, .9), "pump yard": (RAW, 4, .92), "lobby": (RAW, 3.0, .88)}
STEPPED = ("great stairs", "terrace stairs", "plaza steps", "centre stairs")


def stair_look(m, x, y, z):
    """Cast steps with two dark grooves along the front of each."""
    m.stairs(x, y, z, RAW, 1.0, 0.12, BOARD)
    n, w = max(1, round(y / 0.12)), x / 2 - .12
    for i in range(1, n):
        h, front = y * i / n + .003, z / 2 - z * i / n
        for a, b in ((.006, .05),):
            m.quad((-w, h, front - a), (w, h, front - a), (w, h, front - b), (-w, h, front - b), DARK, .62)
        m.quad((-w, h - .035, front + .003), (w, h - .035, front + .003), (w, h - .006, front + .003), (-w, h - .006, front + .003), DARK, .75)


def ramp_look(m, x, y, z):
    """A smooth ramp with grip strips."""
    w, d = x / 2, z / 2
    m.quad((-w, 0, d), (w, 0, d), (w, y, -d), (-w, y, -d), RAW, 0.95)
    for t in np.arange(0.06, 0.97, 0.45 / z):
        a, b = t, t + 0.06 / z
        m.quad((-w + .3, y * a + .006, d - z * a), (w - .3, y * a + .006, d - z * a), (w - .3, y * b + .006, d - z * b), (-w + .3, y * b + .006, d - z * b), DARK, 0.8)


def ground():
    k.add("Ground", "Deep", (0, DEEP - 1, 0), (2 * X, 1, 2 * Z))
    for name, floor in plan.FLOORS.items():
        x0, x1, z0, z1, y = floor[:5]
        low = y if len(floor) == 5 else min(y, floor[5])
        k.add("Ground", title(name), ((x0 + x1) / 2, DEEP, (z0 + z1) / 2), (x1 - x0, low - DEEP, z1 - z0))
        if len(floor) == 5:
            mat, step, tint = FLOORING.get(name, ("paving", 4, 1.0))
            with m.at(x0, y, z1, basis=FLOOR):
                panels(m, x1 - x0, z1 - z0, mat, (), (step, step), (-x0 % step, z1 % step), "....", tint * RANDOM.uniform(.96, 1.02), (0, 0))
            continue
        end, way = floor[5:]
        wide, deep = (x1 - x0, z1 - z0) if way in (plan.NORTH, plan.SOUTH) else (z1 - z0, x1 - x0)
        ry = town.TURNS[way] + (0 if end > y else 180)
        place = ((x0 + x1) / 2, low, (z0 + z1) / 2)
        k.add("Ground", title(name), place, (wide, abs(end - y), deep), ry, True)
        with m.at(*place, ry=ry):
            (stair_look if name in STEPPED else ramp_look)(m, wide, abs(end - y), deep)


# --- Letters and arrows, painted like on a ship ---

LETTERS = {
    "A": [[(-.4, 0), (-.2, 0), (-.2, .8), (-.4, .8)], [(-.4, .8), (-.2, .8), (-.2, 1)], [(-.17, .8), (.17, .8), (.17, 1), (-.17, 1)], [(.2, 0), (.4, 0), (.4, .8), (.2, .8)], [(.2, .8), (.4, .8), (.2, 1)],
          [(-.17, .32), (.17, .32), (.17, .52), (-.17, .52)]],
    "B": [[(-.4, 0), (-.2, 0), (-.2, 1), (-.4, 1)], [(-.17, 0), (.2, 0), (.2, .2), (-.17, .2)], [(-.17, .4), (.2, .4), (.2, .6), (-.17, .6)], [(-.17, .8), (.2, .8), (.2, 1), (-.17, 1)],
          [(.2, 0), (.4, .2), (.2, .2)], [(.2, .2), (.4, .2), (.4, .4), (.2, .4)], [(.2, .4), (.4, .4), (.33, .5), (.2, .5)], [(.2, .5), (.33, .5), (.4, .6), (.2, .6)],
          [(.2, .6), (.4, .6), (.4, .8), (.2, .8)], [(.2, .8), (.4, .8), (.2, 1)]],
}


def letter(one, x, y, size, mat=None, z=.005):
    """In the plane of a wall, around the middle (x, y)."""
    for part in LETTERS[one]:
        m.face([(x + a * size, y + (b - .5) * size, z) for a, b in part], mat or COLORS[one], .97)


def arrow(x, y, size, way, mat, z=.005):
    """way in degrees from +X."""
    c, s = math.cos(math.radians(way)), math.sin(math.radians(way))
    for part in ([(-.5, -.1), (.08, -.1), (.08, .1), (-.5, .1)], [(.08, -.34), (.5, 0), (.08, .34)]):
        m.face([(x + (a * c - b * s) * size, y + (a * s + b * c) * size, z) for a, b in part], mat, .97)


# side of the wall, its place, along it, the middle's height, size, letter, which way the arrow points: 180 is left
SIGNS = [
    # At the sites
    ("+z", -32, -25.0, 4.4, 3.6, "A", None), ("+x", -29, -21.5, 4.6, 3.6, "A", None), ("-x", -10, -28.4, 4.4, 2.8, "A", None),
    ("-x", 29, -19.5, 3.4, 3.4, "B", None), ("+x", 11, -18.0, 3.4, 3.4, "B", None), ("+z", -27, 25.0, 4.6, 2.2, "B", None),
    # From the attackers' start
    ("-z", 50, -5.6, 2.7, 1.7, "A", 0), ("-z", 50, 7.6, 2.7, 1.7, "B", 180), ("+z", 39, -5.6, 2.9, 1.7, "A", 180), ("+z", 39, 7.0, 2.9, 1.7, "B", 0),
    ("+z", 31, -18.4, 3.2, 1.6, "A", 180), ("-x", -20, 12.0, 3.0, 1.6, "A", 180), ("+z", 0, -24.0, 3.0, 2.0, "A", 0), ("+z", 30, 28.0, 3.4, 1.4, "B", 180),
    ("+z", 8, 20.0, 5.6, 1.8, "B", 0), ("+x", 17, 41.5 - 5.0, 3.2, 1.6, "B", 180),
    ("+z", -2, -5.4, 3.0, 1.9, "A", 0), ("+x", 5, -5.4, 2.8, 1.3, "B", 0),
    ("+z", 22, -7.6, 3.0, 1.6, "A", 0), ("+z", 22, 8.2, 3.0, 1.4, "B", 180),
    # The crossing and the defenders' streets
    ("+x", -6, -25.3, 3.0, 1.5, "A", 180), ("-x", 8, -22.0, 3.0, 1.7, "A", 180), ("+z", -27, 1.0, 3.2, 1.7, "B", 0),
    ("+z", -50, -7.6, 4.2, 1.6, "A", 180), ("+z", -50, 7.8, 4.2, 1.6, "B", 0), ("-z", -40, -7.4, 4.2, 1.5, "A", 0), ("-z", -40, 7.0, 4.2, 1.5, "B", 180),
    ("+x", -20, -45.4, 4.2, 1.5, "A", 180), ("+z", -31, 21.5, 3.0, 1.8, "B", 180),
]


def signs():
    for side, line, along, y, size, one, way in SIGNS:
        with onto(m, side, line) as turned:
            x = turned * along
            if way is None:
                letter(one, x, y, size)
                continue
            step = size * .62 * (1 if way == 0 else -1)
            letter(one, x - step * .75, y, size)
            arrow(x + step * .75, y, size * .8, way, COLORS[one])


def sign_room(side, line, p, q):
    """What of a wall the signs need, as (from, to, low, high) in the map's own coordinates."""
    for s, at, along, y, size, _, way in SIGNS:
        half = size * (.45 if way is None else 1.0)
        if s == side and abs(at - line) < .1 and along + half > p and along - half < q:
            yield along - half - .15, along + half + .15, y - size / 2 - .15, y + size / 2 + .15


# --- Buildings ---

ribbed = lambda a0, a1, y0, y1: hole(a0, a1, y0, y1, .032, ribs(.26), "raw_concrete")
vent = lambda a, b, y0, y1: hole(a, b, y0, y1, 0.3, louvre(step=.2), "void", 0.06)
chase = lambda a, b, y0, y1, n: hole(a, b, y0, y1, 0.36, pipes(n), DARK, hard=True)

# Holes at chosen places: side, line, and the hole with its place in the map's own coordinates.
CHOSEN = [
    *[("+x", -29, hole(a, a + 2.4, 1.1, 4.0, .3, louvre(step=.2), "void", .06)) for a in (14.9, 17.8, 20.7)],
    ("-x", -20, vent(16.6, 19.6, .8, 2.4)), ("-x", -20, chase(22.0, 23.6, 0, 6.6, 5)),
    # The pump hall
    ("-x", 29, chase(-26.3, -23.4, 0, 6.9, 6)), ("-x", 29, chase(-15.6, -13.6, 0, 6.9, 5)), ("+x", 11, chase(-25.6, -22.0, 0, 6.9, 8)), ("-z", -7, chase(12.0, 15.0, 0, 6.9, 7)), ("-z", -7, vent(17.0, 19.8, .9, 2.6)),
    ("-z", -7, vent(25.8, 28.2, 3.2, 5.4)), ("+z", -27, vent(20.0, 22.6, 3.6, 5.6)), ("+x", 11, vent(-14.6, -12.0, 3.8, 5.8)), ("+z", -27, hole(20.6, 22.4, 0, 2.5, .3, door(41), "void", .12)),
    # The pipe alley
    ("+x", 5, chase(-10.6, -7.4, 0, 6.6, 7)), ("-x", 8.5, chase(-7.6, -3.0, 2.4, 4.0, 5)),
]


class Block(town.House):
    """A building, with its own concrete and its own kind of windows."""

    def __init__(self, x0, x1, z0, z1, low, top, lid=None):
        self.box, self.low, self.top, self.lid = (x0, x1, z0, z1), low, top, lid
        self.mat = RANDOM.choice((BOARD, BOARD, PANEL, PANEL, RAW))
        self.kind = RANDOM.choice(("slits", "ribbon", "deep", "slits", "ribbon"))
        self.tint = RANDOM.uniform(.94, 1.04)


def build_blocks():
    out = []
    for x0, x1, z0, z1 in town.leftovers():
        nx, nz = (max(1, round((b - a) / 13)) for a, b in ((x0, x1), (z0, z1)))
        for i in range(nx):
            for j in range(nz):
                a, b, c, d = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx, z0 + (z1 - z0) * j / nz, z0 + (z1 - z0) * (j + 1) / nz
                edge = a < -X + .1 or b > X - .1 or c < -Z + .1 or d > Z - .1
                # The outer ones hide where the city begins.
                top = RANDOM.choice((13.0, 13.8, 14.6)) if edge else town.near_floor(a, b, c, d) + RANDOM.choice((7.2, 8.4, 9.6))
                near = [lid for lid in [*plan.LIDS, (11, 29, -27, -7, 7, 8.2)] if lid[0] < b + .1 and lid[1] > a - .1 and lid[2] < d + .1 and lid[3] > c - .1]
                out.append(Block(a, b, c, d, DEEP, round(max([top] + [lid[5] + .6 for lid in near]), 2)))
    return out


def upper_windows(block, length, base, top, r):
    """Rows of windows for one stretch of wall, from a storey up."""
    out, y = [], base + 4.6
    while y + 2.2 < top - .5:
        if block.kind == "slits":
            n = int((length - 1.0) / 1.25)
            out += [hole(x, x + .5, y, y + 1.9, .35, pane(2, True)) for x in (length / 2 + 1.25 * (i - (n - 1) / 2) - .25 for i in range(n))]
        elif block.kind == "ribbon":
            n = int((length - .8) / 2.5)
            out += [hole(x, x + 1.9, y + .2, y + 1.4, .35, pane(.95, y > 6), "window_warm" if r.random() < .08 else "window_dark") for x in (length / 2 + 2.5 * (i - (n - 1) / 2) - .95 for i in range(n))]
        else:
            n = int((length - .8) / 1.9)
            out += [hole(x, x + 1.2, y, y + 1.5, .5, pane(1.2, y > 6), "window_warm" if r.random() < .08 else "window_dark") for x in (length / 2 + 1.9 * (i - (n - 1) / 2) - .6 for i in range(n))]
        y += 2.9
    return out


def lower_things(length, r, tall):
    """What is at eye height: doors, grilles, pipes and ribs, each with room around it."""
    out, carved, x = [], [], r.uniform(.5, 1.6)
    while x < length - 1.4:
        what, left = r.random(), length - x - .4
        if what < .2:
            out.append(hole(x, x + 1.2, 0, 2.3, .3, door(r.randrange(11, 99), r.choice(("paint_red", "paint_yellow", "steel"))), "void", .12))
            x += 1.2
        elif what < .42 and left > 2.2:
            wide = min(left, r.uniform(1.8, 3.0))
            out.append(vent(x, x + wide, .8, 2.3))
            x += wide
        elif what < .54 and left > 1.6:
            out.append(chase(x, x + 1.5, 0, min(4.2, tall - .6), 5))
            x += 1.5
        elif left > 1.2:
            wide = min(left, r.uniform(1.4, 4.2))
            carved.append(ribbed(x, x + wide, .35, min(3.2, tall - .3)))
            x += wide
        x += r.uniform(.9, 2.6)
    return out, carved


def crosses(o, room, gap=0.0):
    return o["x0"] < room[1] + gap and o["x1"] > room[0] - gap and o["y0"] < room[3] + gap and o["y1"] > room[2] - gap


def stretch(block, blocks, side, p, q, low, others, line):
    """Where one part of a wall is, what is in it and how its ends look."""
    lid = next((h for h in others if h.lid), None)
    beside = next((h for h in others if not h.lid), None)
    ax, az = town.SIDES[side]
    name = side[1] + side[0]
    if low[0] is None and low[1] is None:
        if beside is None or beside.top > block.top - .01:
            return None
        return dict(side=name, p=p, q=q, line=line, y0=beside.top, y1=block.top, holes=[], carved=[], ends="...c", floor=None, lid=None)
    a, b = (v if v is not None else w for v, w in (low, low[::-1]))
    flat, y0, length = abs(a - b) < .05, min(a, b), q - p
    way = 1 if az > 0 or ax < 0 else -1
    local = lambda o: {**o, "x0": min((o["x0"] - (p if way > 0 else q)) * way, (o["x1"] - (p if way > 0 else q)) * way), "x1": max((o["x0"] - (p if way > 0 else q)) * way, (o["x1"] - (p if way > 0 else q)) * way), "y0": o["y0"] - y0, "y1": o["y1"] - y0}
    r = random.Random(f"{name} {line} {p:.2f}")
    chosen = [local(o) for s, at, o in CHOSEN if s == name and abs(at - line) < .1 and o["x0"] > p - .01 and o["x1"] < q + .01]
    taken = [(x["x0"], x["x1"], x["y0"], x["y1"]) for x in (local(dict(x0=u, x1=v, y0=c, y1=d)) for u, v, c, d in sign_room(name, line, p, q))]
    holes, carved = [], []
    if length > 1.9:
        if flat:
            holes, carved = lower_things(length, r, (lid.low if lid else block.top) - y0)
        if not lid:
            holes += upper_windows(block, length, max(a, b) - y0, block.top - y0, r)
    clear = lambda o: not any(crosses(o, t) for t in taken) and not any(crosses(o, (c["x0"], c["x1"], c["y0"], c["y1"]), .25) for c in chosen)
    holes, carved = [o for o in holes if clear(o)] + chosen, [o for o in carved if clear(o)]
    # Corners of a building are cut off where both of its walls are seen.
    x0, x1, z0, z1 = block.box
    out = []
    for t, far in ((p, -1), (q, 1)):
        corner = abs(t - ((x0 if far < 0 else x1) if az else (z0 if far < 0 else z1))) < .01
        here = (t + far * .05, line - az * .1) if az else (line - ax * .1, t + far * .05)
        out.append(("c" if az else "i") if corner and plan.floor_at(*here) is not None else ".")
    return dict(side=name, p=p, q=q, line=line, y0=y0, y1=block.top, holes=holes, carved=carved, ends="".join(out if way > 0 else out[::-1]) + ".c", floor=(a, b) if way > 0 else (b, a), lid=lid, flat=flat, taken=taken)


def face_of(one):
    """Places the model so that x runs along this stretch as seen from in front of it."""
    ry = {"+z": 0, "-z": 180, "+x": 90, "-x": -90}[one["side"]]
    at = {"+z": (one["p"], one["line"]), "-z": (one["q"], one["line"]), "+x": (one["line"], one["q"]), "-x": (one["line"], one["p"])}[one["side"]]
    return m.at(at[0], one["y0"], at[1], ry=ry)


def draw_wall(block, one):
    grid = {BOARD: (2.5, 3.0), PANEL: (2.5, 2.5), RAW: (4.0, 3.0)}[block.mat]
    start = one["p"] if one["side"] in ("+z", "-x") else -one["q"]
    with face_of(one):
        panels(m, one["q"] - one["p"], one["y1"] - one["y0"], block.mat, one["holes"] + [{**o, "carved": True} for o in one["carved"]], grid, (-start % grid[0], -one["y0"] % grid[1]), one["ends"], block.tint,
               (.22, .18), drips=round((one["q"] - one["p"]) / 4))


def wear(one):
    """Pipes, cracks, lamps and grass on one stretch of a wall on a way."""
    length = one["q"] - one["p"]
    r = random.Random(f"wear {one['side']} {one['line']} {one['p']:.2f}")
    if one["floor"] is None or not one["flat"] or length < 1.6:
        return
    top = (one["lid"].low if one["lid"] else one["y1"]) - one["y0"]
    free = lambda x0, x1, y0, y1: not any(crosses(dict(x0=x0, x1=x1, y0=y0, y1=y1), t, .08) for t in [(o["x0"], o["x1"], o["y0"], o["y1"]) for o in one["holes"] + one["carved"]] + one["taken"])
    with face_of(one):
        for _ in range(round(length / 7)):
            x = r.uniform(.3, length - .3)
            if free(x - .12, x + .12, 0, top):
                downpipe(m, x, 0, min(top, 8.0), r.choice(("steel", "rust")))
                break
        for x in np.arange(r.uniform(1.0, 2.5), length - .6, 6.5):
            if free(x - .2, x + .2, 2.55, 2.95) and top > 3.2:
                with m.at(x, 2.75, 0):
                    wall_lamp(m)
                if free(x - .05, x + .05, 1.2, 2.5):
                    conduit(m, [(x, 2.66), (x, 1.45)], boxes=(-1,))
        for _ in range(round(length / 5)):
            x, y = r.uniform(.5, length - .5), r.uniform(.5, 3)
            if free(x - .4, x + .4, y - .4, y + .4):
                spall(m, x, y, r.uniform(.3, .6), r.uniform(.3, .6), r.choice((1, 2, 3)))
        for _ in range(round(length / 5)):
            x, y = r.uniform(.5, length - .5), r.uniform(0, 2.4)
            if free(x - .5, x + .5, y, y + 1.2):
                crack(m, x, y, r.uniform(.8, 1.9), r.uniform(60, 120))
        if r.random() < .3 and not one["lid"]:
            x0 = r.uniform(.4, max(.5, length - 3))
            for i in range(5):
                x = x0 + r.uniform(0, 2.4)
                long = r.uniform(1.0, 3.0)
                if x < length - .2 and free(x - .1, x + .1, 4.4 - long, 4.5):
                    ivy(m, x, 4.5, long, i)
        if not one["lid"]:
            for _ in range(round(length * .18)):
                tuft(m, r.uniform(.1, length - .1), .05, r.uniform(.05, .15), r.randrange(3, 6))


def bracket(y0, y1, out, wide, thick=0.6):
    m.prism([(-0.1, y0), (0, y0), (out, y1), (out - thick, y1), (0, y0 + thick), (-0.1, y0 + thick)], -wide / 2, wide / 2, RAW)


def crown(block, one):
    """The upper storey sticks out, held by struts."""
    length, r = one["q"] - one["p"], random.Random(f"crown {one['line']} {one['p']:.2f}")
    a, b, tall, out = 1.0, length - 1.0, one["y1"] - one["y0"], r.choice((.9, 1.1))
    low = tall - 3.4
    wins = [hole(x, x + 1.6, low + 1.1, low + 2.0, .3, pane(.8, True)) for x in np.arange(a + .5, b - 1.9, 2.5)]

    def draw(m):
        with face_of(one):
            mass(m, a, b, low, tall + .5, -.05, out, BOARD, holes={"+z": wins}, skip="-z", grid=(2.5, 3), drips=3)
            for x in np.linspace(a + .7, b - .7, max(2, round((b - a) / 3.4))):
                with m.at(x, 0, 0, ry=-90):
                    bracket(low - 1.3, low + .02, out - .1, .4)
    k.thing("Blocks", title("Crown"), draw)


def build():
    blocks = build_blocks()
    lids = [Block(*box, lid="flat") for box in plan.LIDS] + [Block(11, 29, -27, -7, 7.0, 8.2, "hall")]
    everything = blocks + lids
    for block in blocks:
        x0, x1, z0, z1 = block.box
        walls = [one for one in (stretch(block, blocks, *edge) for edge in town.edges(block, everything)) if one]
        deep = .03 + max([o["sd"] for one in walls for o in one["holes"]], default=0)

        def draw(m):
            for one in walls:
                draw_wall(block, one)
            with m.at(x0, block.top, z1, basis=FLOOR):
                panels(m, x1 - x0, z1 - z0, RAW, (), (4, 4), (0, 0), "iiii", .9, (0, 0))
            m.core([(x, y, z) for x in (x0 + deep, x1 - deep) for y in (DEEP, block.top - .03) for z in (z0 + deep, z1 - deep)])
        if any(one["holes"] for one in walls) and min(x1 - x0, z1 - z0) > 2 * deep + .2:
            k.thing("Blocks", title("Block"), draw)
        else:
            for one in walls:
                one["holes"] = []
            k.add("Blocks", title("Block"), ((x0 + x1) / 2, DEEP, (z0 + z1) / 2), (x1 - x0, block.top - DEEP, z1 - z0))
            draw(m)
        for one in walls:
            wear(one)
            ax, az = town.SIDES[one["side"][::-1]]
            mid = (one["p"] + one["q"]) / 2
            out = [(mid, one["line"] + az * v) if az else (one["line"] + ax * v, mid) for v in (1, 4, 6)]
            if one["floor"] and not one["lid"] and one["q"] - one["p"] > 7 and one["y1"] - one["y0"] > 9.9 and all(plan.floor_at(*o) is not None for o in out):
                crown(block, one)
    for lid in lids[:-1]:
        bridge(lid)
    hall_roof()


def bridge(lid):
    """A part of a building across a way."""
    x0, x1, z0, z1 = lid.box
    y0, y1 = lid.low, lid.top
    open_ = [s for s, at in (("+z", (None, z1 + .1)), ("-z", (None, z0 - .1)), ("+x", (x1 + .1, None)), ("-x", (x0 - .1, None)))
             if plan.floor_at(at[0] if at[0] is not None else (x0 + x1) / 2, at[1] if at[1] is not None else (z0 + z1) / 2) is not None]
    holes = {}
    for s in open_:
        a, b = (x0, x1) if s[1] == "z" else (z0, z1)
        line = {"+z": z1, "-z": z0, "+x": x1, "-x": x0}[s]
        n = max(1, int((b - a - .6) / 1.5))
        # A row of windows, with room for a sign below them.
        holes[s] = [hole(t, t + 1.0, y1 - 1.9, y1 - .8, .35, pane(1, True)) for t in ((a + b) / 2 + 1.5 * (i - (n - 1) / 2) - .5 for i in range(n))] if y1 - y0 > 2.6 else []
    skip = "".join(s for s in ("+x", "-x", "+z", "-z") if s not in open_)
    k.thing("Bridges", title("Bridge"), lambda m: mass(m, x0, x1, y0, y1, z0, z1, lid.mat, holes=holes, skip=skip, bottom=BOARD, drips=3, grid=(2.5, 3)))

    def under(m):
        long_z = z1 - z0 > x1 - x0
        mid = ((x0 + x1) / 2, (z0 + z1) / 2)
        for t in np.arange(1.5, max(x1 - x0, z1 - z0) - .5, 3.0):
            with m.at(mid[0] if long_z else x0 + t, y0, z0 + t if long_z else mid[1], ry=90 if long_z else 0, basis=CEILING):
                wall_lamp(m, .3, .9)
        a, b = ((x0 + .5, z0), (x0 + .5, z1)) if long_z else ((x0, z0 + .5), (x1, z0 + .5))
        cable_tray(m, a, b, y0)
        a, b = ((x1 - .4, z0), (x1 - .4, z1)) if long_z else ((x0, z1 - .4), (x1, z1 - .4))
        ceiling_pipe(m, a, b, y0, heads=3)
    k.look(under, "under")


# --- The pump hall ---

ROWS = [(-24.4, -21.6), (-18.6, -15.4), (-12.6, -9.8)]


def hall_roof():
    """Deep beams, and between them three rows of roof lights under steel bars."""
    y, top = 7.0, 7.6
    edges = [-27.0, *(v for row in ROWS for v in row), -7.0]
    for z0, z1 in zip(edges[::2], edges[1::2]):
        k.block("Hall", title("Roof"), 11, 29, y, top, z0, z1, RAW, skip="+x-x" + ("-z" if z0 == -27 else "") + ("+z" if z1 == -7 else ""), bottom=BOARD, grid=(2.5, 0), drips=0)
    for z0, z1 in ROWS:
        for x0, x1, side in ((11, 13, "-x"), (27, 29, "+x")):
            k.block("Hall", title("Roof"), x0, x1, y, top, z0, z1, RAW, skip="+z-z" + side, bottom=BOARD, grid=None, drips=0)
        for x in np.arange(13.4, 27, .88):
            m.beam((x, top - .1, z0), (x, top - .1, z1), .04, .09, "steel", .9)
        m.beam((13, top - .16, (z0 + z1) / 2), (27, top - .16, (z0 + z1) / 2), .09, .12, "steel", .8)
        # Cowls that catch the light from the north, like those of a mill.
        k.thing("Hall", title("Cowl"), lambda m: mass(m, 12.6, 27.4, top, 10.2, z1, z1 + .5, BOARD, skip="-y", grid=(2.5, 0), drips=4))
    for x in (15.5, 24.5):
        k.block("Hall", title("Beam"), x - .3, x + .3, 6.2, y, -27, -7, BOARD, skip="+y+z-z", grid=None, drips=0)
    for z in (-20.0, -14.0):
        k.block("Hall", title("Beam"), 11, 29, 6.5, y, z - .25, z + .25, BOARD, skip="+y+x-x", grid=None, drips=0)

    def crane(m):
        """Runs across the hall on two rails, over the pumps."""
        for x in (13.2, 27.0):
            m.beam((x, 5.9, -26.9), (x, 5.9, -7.1), .18, .3, "steel", .9)
            for z in (-25.5, -20.0, -14.0, -8.5):
                m.beam((11 if x < 20 else 29, 5.66, z), (x, 5.66, z), .2, .18, "steel", .8)
        for z in (-18.4, -17.3):
            m.beam((13.0, 6.16, z), (27.2, 6.16, z), .26, .3, "paint_yellow")
        with m.at(21.6, 5.5, -17.85):
            m.box((1.3, .8, 1.5), "paint_yellow", .95, .05)
        m.tube([(21.6, 5.5, -17.85), (21.6, 4.3, -17.85)], .03, "steel", .6, 6)
        with m.at(21.6, 4.0, -17.85):
            m.box((.3, .36, .22), "paint_yellow", .9, .03)
    k.thing("Hall", "Crane", crane)

    def pipework(m):
        for z, r, mat in ((-8.0, .2, "steel"), (-8.55, .14, "rust"), (-26.2, .2, "steel"), (-25.7, .13, "paint_yellow")):
            m.tube([(11, 4.9 + r, z), (29, 4.9 + r, z)], r, mat, .9, 12, caps=False)
            for x in np.arange(12.4, 28.5, 3.1):
                m.tube([(x, 4.9 + r, z), (x + .07, 4.9 + r, z)], r * 1.35, mat, .8, 12)
                m.tube([(x + .1, 4.9 + r, z), (x + .17, 4.9 + r, z)], r * 1.35, mat, .8, 12)
    k.thing("Hall", "Pipework", pipework)


# --- Things in the way. Each is drawn around its foot, and is solid as it is drawn ---

def planter(m, w, d, h):
    x, z, y = w / 2, d / 2, h - .12
    mass(m, -x, x, 0, y, -z, z, BOARD, skip="-y+y", grid=None, drips=0)
    for a, b, c, e in ((-x + EDGE, x - EDGE, -z + EDGE, -z + .18), (-x + EDGE, x - EDGE, z - .18, z - EDGE), (-x + EDGE, -x + .18, -z + .18, z - .18), (x - .18, x - EDGE, -z + .18, z - .18)):
        m.quad((a, y, e), (b, y, e), (b, y, c), (a, y, c), RAW)
    a, b = x - .18, z - .18
    m.quad((-a, y - .1, b), (a, y - .1, b), (a, y - .1, -b), (-a, y - .1, -b), "leaves", 0.5)
    for p, q in (((-a, b), (-a, -b)), ((-a, -b), (a, -b)), ((a, -b), (a, b)), ((a, b), (-a, b))):
        m.quad((q[0], y - .1, q[1]), (p[0], y - .1, p[1]), (p[0], y, p[1]), (q[0], y, q[1]), RAW, 0.8, flip=True)
    bed(m, -a + .03, a - .03, -b + .03, b - .03, y - .1, .7)
    for side, at, half in (("+z", z, x), ("-z", z, x), ("+x", x, z), ("-x", x, z)):
        with onto(m, side, at if side[0] == "+" else -at):
            r = dice(m, side)
            for i in range(round(half * 1.2)):
                ivy(m, r.uniform(-half + .2, half - .2), y + .01, r.uniform(.2, .75), i)


def slab_(m, w, d, h):
    """A free wall with hammered ribs on both sides and a painted number."""
    along_x = w > d
    sides = ("+z", "-z") if along_x else ("+x", "-x")
    half = max(w, d) / 2
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, BOARD, skip="-y", grid=None, drips=1, top=RAW, carved={s: [ribbed(-half + .25, half - .25, .3, h - .75)] for s in sides})
    with m.thin():
        for s in sides:
            with onto(m, s, (1 if s[0] == "+" else -1) * min(w, d) / 2):
                m.quad((-half + .1, h - .5, .005), (half - .1, h - .5, .005), (half - .1, h - .36, .005), (-half + .1, h - .36, .005), "paint_yellow", .9)


def bench(m, w, d, h):
    mass(m, -w / 2, w / 2, 0, h - .03, -d / 2, d / 2, RAW, skip="-y", grid=None, drips=0)
    slats(m, -w / 2 + .06, w / 2 - .06, h - .03, -d / 2 + .06, d / 2 - .06)


def barrier(m, w, d, h):
    """A road block with stripes."""
    if d > w:
        with m.at(ry=90):
            return barrier(m, d, w, h)
    with m.at(ry=90):
        m.prism([(-d / 2, 0), (d / 2, 0), (d / 2, .2), (d * .32, .42), (d * .25, h), (-d * .25, h), (-d * .32, .42), (-d / 2, .2)], -w / 2, w / 2, RAW)
        m.core([(x, y, z) for z in (-w / 2 + .03, w / 2 - .03) for x, y in ((-d * .28, .03), (d * .28, .03), (-d * .22, h - .03), (d * .22, h - .03))])
    with m.thin():
        for s in (-1, 1):
            with m.at(ry=0 if s > 0 else 180):
                for i in range(int(w / .5)):
                    x, slope = -w / 2 + .1 + i * .5, lambda y: d * (.32 + (.25 - .32) * (y - .42) / (h - .42)) + .005
                    m.face([(x, .6, slope(.6)), (x + .25, .6, slope(.6)), (x + .4, .85, slope(.85)), (x + .15, .85, slope(.85))], "paint_yellow" if i % 2 == 0 else DARK, .95)


def crates(m, w, d, h):
    """Two steel cases, the upper one a little smaller."""
    low = h * .55
    for y, tall, inset, mat in ((0, low, 0, "steel"), (low, h - low, .08, "paint_yellow")):
        x, z = w / 2 - inset, d / 2 - inset
        mass(m, -x, x, y, y + tall, -z, z, mat, skip="-y", grid=None, drips=0, dirt=(0, .2), tint=.95)
        with m.small():
            for ry, a, b in ((0, x, z), (90, z, x), (180, x, z), (270, z, x)):
                with m.at(0, y, 0, ry=ry):
                    for c in (-a * .55, a * .55):
                        with m.at(c, .05, b):
                            m.box((.1, tall - .1, .025), "steel", .7, skip="-z-y")
                    with m.at(0, tall * .6, b):
                        m.box((.22, .1, .04), DARK, .6, .01, skip="-z")


def container(m, w, d, h):
    mat = "paint_blue" if m.origin[0] < 0 else "paint_red"
    with m.at(swap={RAW: mat}):
        mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, mat, skip="-y", grid=None, drips=0, tint=.85, dirt=(.1, .3),
             carved={"+x": [hole(-d / 2 + .15, d / 2 - .15, .2, h - .2, .03, ribs(.24))], "-x": [hole(-d / 2 + .15, d / 2 - .15, .2, h - .2, .03, ribs(.24))], "-z": [hole(-w / 2 + .15, w / 2 - .15, .2, h - .2, .03, ribs(.24))]})
    with m.thin():
        for s in (-1, 1):
            with m.at(s * w * .24, .1, d / 2):
                m.box((w * .44, h - .2, .02), mat, .8, skip="-z")
            for x in (.12, .38):
                m.tube([(s * w * x, .1, d / 2 + .03), (s * w * x, h - .1, d / 2 + .03)], .018, "steel", .9, 6)


def truck(m, w, d, h):
    """A box on wheels. Its sides reach far down, so that nobody looks under it."""
    x, z = w / 2, d / 2
    mass(m, -x, x, .95, h, -z + 2.0, z, "steel", grid=(1.2, 0), drips=0, tint=1.15, dirt=(0, .1))
    mass(m, -x + .12, x - .12, .12, .97, -z + .3, z - .05, DARK, skip="+y", grid=None, drips=0, tint=.55)
    with m.at(ry=-90):  # The cab, from the side
        m.prism([(-z, .35), (-z + 1.85, .35), (-z + 1.85, 2.7), (-z + .55, 2.7), (-z, 1.55)], -x + .08, x - .08, "paint_red", .9)
        m.core([(a, b, c) for a, b in ((-z + .05, .4), (-z + 1.8, .4), (-z + 1.8, 2.6), (-z + .6, 2.6), (-z + .05, 1.5)) for c in (-x + .12, x - .12)])
        with m.thin():
            for s in (-1, 1):
                m.face([(-z + .35, 1.55, s * (x - .075)), (-z + 1.5, 1.55, s * (x - .075)), (-z + 1.5, 2.45, s * (x - .075)), (-z + .7, 2.45, s * (x - .075))], "window_dark", flip=s < 0)
    with m.thin():
        n = unit(vec(0, .55, -1.15))
        m.face([vec(a, b, c) + n * .006 for a, b, c in ((x - .25, 1.68, -z + .0622), (-x + .25, 1.68, -z + .0622), (-x + .25, 2.6, -z + .5022), (x - .25, 2.6, -z + .5022))], "window_dark")
        for s in (-1, 1):
            with m.at(s * (x - .5), .75, -z):
                m.box((.34, .2, .03), "lamp", .8, skip="+z")
            for a in (-z + 1.0, z - 2.2, z - 1.1):
                with m.at(s * (x - .2), .5, a, basis=turn((0, 0, 1), -90 * s)):
                    m.cylinder(.5, .22, DARK, .45, 18)
                    with m.at(0, .2, 0):
                        m.cylinder(.26, .035, "steel", .9, 12)
        with m.at(x + .003, 1.5, 1.0, ry=90):
            digits(m, 74, .9, "paint_red")
        with m.at(-x - .003, 1.5, 1.0, ry=-90):
            digits(m, 74, .9, "paint_red")


def dock(m, w, d, h):
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, RAW, skip="-y-x", grid=(0, 0), drips=4, top="paving", top_grid=(2, 2))
    with m.thin():
        m.quad((w / 2 - .25, h + .005, d / 2 - .05), (w / 2 - .06, h + .005, d / 2 - .05), (w / 2 - .06, h + .005, -d / 2 + .05), (w / 2 - .25, h + .005, -d / 2 + .05), "paint_yellow", .95)
        for z in (-3.8, -2.0, -.9, .9, 2.0, 3.8):
            with m.at(w / 2, .35, z):
                m.box((.1, .6, .22), DARK, .4, .02, skip="-x")


def spool(m, w, d, h):
    r = w / 2
    m.lathe([(r, 0), (r, .1), (r * .62, .1), (r * .74, .3), (r * .78, h * .5), (r * .74, h - .3), (r * .62, h - .1), (r, h - .1), (r, h)], "timber", 1.0, 18, smooth=False)
    m.core([toward(i) * r * .6 + UP * y for i in range(0, TURN, 2) for y in (.02, h - .03)])
    with m.thin():
        for y in np.arange(.2, h - .2, .07):
            m.tube([toward(i) * r * (.76 + .03 * math.sin(y * 3)) + UP * y for i in range(0, TURN + 1, 2)], .035, DARK, .5, 5, caps=False)


def pump(m, w, d, h):
    """A great round machine on a cast foot, with its motor on top and pipes up to the crane rails."""
    r = w / 2 - .12
    mass(m, -w / 2, w / 2, 0, .35, -d / 2, d / 2, RAW, skip="-y", grid=None, drips=0)
    mat = "paint_yellow" if w > 2.6 else "steel"
    m.lathe([(r * .9, .35), (r, .5), (r, 1.05), (r * 1.06, 1.05), (r * 1.06, 1.25), (r, 1.25), (r * .96, 1.75), (r * .6, 2.05), (r * .45, 2.1), (r * .45, h), (0, h + .12)], mat, .92, 24)
    m.core([toward(i) * r * .85 + UP * y for i in range(TURN) for y in (.1, 1.7)])
    m.core([toward(i) * r * .4 + UP * y for i in range(TURN) for y in (1.7, h)])
    for a in (20, 200):
        with m.at(ry=a):
            m.tube([(0, 1.5, r * .8), (0, 1.9, r * .95), (0, 2.5, r * .97), (0, 4.9, r * .97)], .17, "steel", .9, 12)
            with m.thin():
                for y in (2.5, 3.6, 4.7):
                    m.tube([(0, y, r * .97), (0, y + .1, r * .97)], .24, "steel", .8, 12)
    with m.small():
        for i in range(TURN):
            d_ = toward(i) * r * 1.03 + UP * 1.25
            with m.at(*d_):
                m.cylinder(.03, .05, "steel", .9, 6)
        with m.at(0, 1.35, r, ry=0):
            m.box((.5, .3, .04), "steel", 1, .01, skip="-z")
            for x in (-.13, .13):
                with m.at(x, .15, .025, basis=turn((1, 0, 0), 90)):
                    m.cylinder(.09, .015, "lamp", .9, 14)


def console(m, w, d, h):
    """A row of cabinets with small lights."""
    along_x = w > d
    s, half, at = "+z" if along_x else "-x", max(w, d) / 2, min(w, d) / 2
    n = max(2, round(half * 2 / .9))
    wide = half * 2 / n
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, "steel", skip="-y", grid=(wide, 0), drips=0, tint=1.15, dirt=(0, .15),
         holes={s: [hole(-half + wide * i + .12, -half + wide * (i + 1) - .12, .15, .6, .1, louvre(step=.1), "void", .05) for i in range(n)]})
    with m.thin(), onto(m, s, at if s[0] == "+" else -at):
        for i in range(n):
            x = -half + wide * (i + .5)
            m.quad((x - .3, .7, .006), (x + .3, .7, .006), (x + .3, .98, .006), (x - .3, .98, .006), "window_dark")
            for j, mat in enumerate(("glow_red", "lamp", "paint_yellow", "lamp")):
                m.quad((x - .22 + .13 * j, .8, .01), (x - .16 + .13 * j, .8, .01), (x - .16 + .13 * j, .86, .01), (x - .22 + .13 * j, .86, .01), mat)


def tank(m, w, d, h):
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, "paint_red", skip="-y", grid=None, drips=0, tint=.9, dirt=(.1, .2), holes={"-x": [hole(-1.1, -.15, .4, 1.9, .12, louvre(), "void", .06), hole(.15, 1.1, .4, 1.9, .12, louvre(), "void", .06)]})


def column(m, w, d, h):
    mass(m, -w / 2, w / 2, 0, h, -d / 2, d / 2, RAW, skip="-y+y", grid=None, drips=1)
    with m.thin():
        for s in range(4):
            with m.at(ry=90 * s), m.at(0, 0, w / 2):
                m.quad((-w / 2 + EDGE, 0, .004), (w / 2 - EDGE, 0, .004), (w / 2 - EDGE, .22, .004), (-w / 2 + EDGE, .22, .004), DARK, .85)
                m.quad((-w / 2 + EDGE, 1.6, .004), (w / 2 - EDGE, 1.6, .004), (w / 2 - EDGE, 1.74, .004), (-w / 2 + EDGE, 1.74, .004), "paint_yellow", .95)


def sculpture(m, w, d, h):
    """A ring of cast concrete on a plinth, seen from everywhere on the plaza. Its inside is red."""
    mass(m, -w / 2, w / 2, 0, .9, -d / 2, d / 2, BOARD, skip="-y", grid=None, drips=0, top=RAW)
    big, small, half, y, n = 2.05, 1.05, .75, .9 + 1.95, 32
    with m.at(0, y, 0, ry=35):
        ring = [(math.cos(2 * math.pi * (i + .5) / n), math.sin(2 * math.pi * (i + .5) / n)) for i in range(n + 1)]
        for (a, b), (c, e) in zip(ring, ring[1:]):
            m.face([(a * big, b * big, half), (a * big, b * big, -half), (c * big, e * big, -half), (c * big, e * big, half)], BOARD, flip=True, normals=[(a, b, 0), (a, b, 0), (c, e, 0), (c, e, 0)])
            m.face([(a * small, b * small, half * .6), (a * small, b * small, -half * .6), (c * small, e * small, -half * .6), (c * small, e * small, half * .6)], "paint_red", .95, normals=[(-a, -b, 0), (-a, -b, 0), (-c, -e, 0), (-c, -e, 0)])
            for s in (-1, 1):  # Hollowed towards the eye
                m.face([(a * small, b * small, s * half * .6), (a * big, b * big, s * half), (c * big, e * big, s * half), (c * small, e * small, s * half * .6)], RAW, flip=s < 0)
            m.core([(p * r, q * r, z) for p, q in ((a, b), (c, e)) for r, t in ((small + .04, .55), (big - .04, .94)) for z in (-half * t, half * t)])
    # A leaning blade beside it.
    with m.at(-.9, .9, .95, ry=35), m.at(basis=turn((0, 0, 1), 9)):
        mass(m, -.35, .35, -.1, 5.2, -.17, .17, BOARD, skip="-y", grid=None, drips=0)


def drum(m, w, d, h):
    """The round tower in the middle: a shaft between fins under a wider head."""
    r, head = w / 2 - .1, 4.5
    top = lambda i: 15.0 + 1.6 * (1 + math.cos(math.radians(SECTOR * (i - 15))))
    shape = lambda i: [(r, 0), (r, 9.2), (r + .35, 9.2), (head - .5, 10.3), (head, 10.3), (head, 11.0), (head - .15, 11.0), (head - .15, 11.3), (head, 11.3), (head, top(i)), (0, 16.6), (0, 0)]
    revolve(m, shape, 0, TURN, BOARD, (False, False), skip=(10, 11), mats={1: RAW, 2: RAW, 4: RAW, 5: DARK, 6: DARK, 7: DARK, 9: DARK})
    for y0, y1, a in ((.02, 9.2, r - .06), (11.4, 14.9, head - .25), (10.3, 11.4, head - .3), (9.3, 10.3, r)):
        m.core([toward(i) * a + UP * y for i in range(TURN) for y in (y0, y1)])
    with m.thin():
        for i in range(TURN):
            with m.at(ry=SECTOR * i):
                for y0, y1 in ((0, 3.9), (4.3, 9.1)):
                    with m.at(0, y0, r - .01):
                        m.box((.2, y1 - y0, .11), RAW, .9 + .12 * m.r.random(), .02, skip="-z-y")
            with m.at(ry=SECTOR * (i + .5)):
                flat = math.cos(math.radians(SECTOR / 2))
                if i % 2:
                    with m.at(0, 12.1, head * flat - .01):
                        m.box((.5, 1.5, .03), "window_warm" if i % 10 == 1 else "window_dark", 1, skip="-z")
                    for x in (-.31, .31):
                        with m.at(x, 12.0, head * flat):
                            m.box((.1, 1.7, .14), RAW, .95, skip="-z")
                if i % 3 == 0:
                    for y in (5.2, 7.2):
                        with m.at(0, y, r * flat - .01):
                            m.box((.34, 1.1, .03), "window_dark", 1, skip="-z")
        revolve(m, [(r - .05, 3.95), (r + .1, 3.95), (r + .1, 4.25), (r - .05, 4.25)], 0, TURN, "paint_yellow", (False, False), skip=(3,), tint=.9)
        revolve(m, [(r - .05, 0), (r + .1, 0), (r + .1, .12), (r - .05, .12)], 0, TURN, DARK, (False, False), skip=(0, 3))
        for i in (0, 6, 12, 18):
            with m.at(0, 1.3, 0, ry=SECTOR * (i + .5)):
                with m.at(0, 0, r - .02):
                    m.box((1.1, 1.5, .14), "paint_yellow", .95, .01, skip="-z")
                    with m.at(0, .3, .135 / 2):
                        digits(m, 7, .9, DARK, .5)
    with m.at(0, 15.6, 0):
        m.cylinder(.05, 4.2, "steel", .8, 8)
        for y in (2.4, 3.1, 3.8):
            m.beam((-.6, y, 0), (.6, y, 0), .03, .03, "steel", .8)


DRAWN = {"slab": slab_}


def things():
    for name, x, z, w, d, h, turned in plan.COVERS:
        draw = DRAWN.get(name) or globals()[name]
        y = plan.floor_at(x, z)

        def put(m):
            with m.at(x, y, z, ry=turned):
                draw(m, w, d, h)
        k.thing("Things", title(name), put)


# --- The sites, and what stands above the roofs ---

def site(one, at, size):
    """Painted stripes show where the bomb may be put down."""
    x0, x1, z0, z1 = plan.SITES[one]
    y, t, mat = plan.floor_at(x0 + .1, z0 + .1), .28, COLORS[one]
    with m.at(0, y, 0, basis=FLOOR):
        flat = lambda a, b, c, d, color=mat: m.quad((a, -d, .005), (b, -d, .005), (b, -c, .005), (a, -c, .005), color, .95)
        for a, b, c, d in ((x0, x1, z0, z0 + t), (x0, x1, z1 - t, z1), (x0, x0 + t, z0 + t, z1 - t), (x1 - t, x1, z0 + t, z1 - t)):
            flat(a, b, c, d)
        # Thick corners
        for a, b in ((x0 + t, 1), (x1 - t, -1)):
            for c, d in ((z0 + t, 1), (z1 - t, -1)):
                flat(*sorted((a, a + b * 1.5)), *sorted((c, c + d * .28)))
                flat(*sorted((a, a + b * .28)), *sorted((c + d * .28, c + d * 1.5)))
        letter(one, at[0], -at[1], size)


def lift_tower(x, z, y0, y1, size, number, warm=False):
    """A square tower for the lifts, with a number that is seen from far."""
    s = size / 2

    def draw(m):
        slit = lambda a: [hole(a - .25, a + .25, y, y + 1.7, .35, pane(2, True), "window_dark") for y in np.arange(y0 + .8, y1 - 5.2, 2.6)]
        mass(m, x - s, x + s, y0, y1, z - s, z + s, BOARD, holes={"+z": slit(x - s * .55), "-z": slit(x + s * .55), "+x": slit(z - s * .55), "-x": slit(z + s * .55)}, skip="-y", grid=(2.5, 3), drips=5)
        mass(m, x - s - .5, x + s + .5, y1 - .02, y1 + 1.9, z - s - .5, z + s + .5, RAW, grid=(2.5, 0), drips=4)
        with m.thin():
            for side, at in (("+z", z + s), ("-z", z - s), ("+x", x + s), ("-x", x - s)):
                with onto(m, side, at) as way:
                    with m.at(way * (x if side[1] == "z" else z), y1 - 3.0, 0):
                        digits(m, number, 2.4, "paint_red")
    k.thing("Towers", title("Lift"), draw)


def stair_tower(x, z, y0, y1, r, number):
    """Round, with a band of windows that climbs around it."""
    def draw(m):
        with m.at(x, 0, z):
            revolve(m, [(r, y0), (r, y1), (r + .35, y1 + .4), (r + .35, y1 + 1.5), (0, y1 + 2.2), (0, y0)], 0, TURN, PANEL, (False, False), skip=(4, 5), mats={1: RAW, 2: RAW, 3: DARK})
            m.core([toward(i) * (r - .08) + UP * y for i in range(TURN) for y in (y0, y1)])
            with m.thin():
                for i in range(2 * TURN):
                    y = y0 + 1 + i * .32
                    if y + 1.1 < y1:
                        with m.at(ry=SECTOR * (i + .5)), m.at(0, y, r * math.cos(math.radians(SECTOR / 2)) - .01):
                            m.box((r * .2, .9, .03), "window_dark", 1, skip="-z")
                for a in (0, 90, 180, 270):
                    with m.at(ry=a + SECTOR / 2), m.at(0, y1 - 1.6, r * math.cos(math.radians(SECTOR / 2)) + .0):
                        m.box((.95, 1.35, .05), "paint_yellow", .95, skip="-z")
                        with m.at(0, .2, .025):
                            digits(m, number, .95, DARK, .5)
    k.thing("Towers", title("Stairs"), draw)


def top_at(blocks, x, z):
    return next(b.top for b in blocks if b.holds(x, z))


def decorate():
    site("A", (-22.9, -19.2), 2.6)
    site("B", (18.2, -14.9), 2.2)
    signs()
    lift_tower(13.0, 15.0, 6.0, 19.5, 4.6, 3)
    stair_tower(-14.6, 16.0, 6.0, 17.0, 2.5, 2)
    stair_tower(12.6, -38.6, 6.0, 15.0, 1.9, 5)
    lift_tower(-12.6, -37.5, 6.0, 17.5, 3.6, 4)
    lift_tower(-11.0, 35.0, 6.0, 15.5, 3.2, 1)

    def posts(m):
        for x, z in ((-7.6, 46.5), (9.6, 46.5), (-7.8, 19.8), (-27.6, -30.4), (-11.4, -20.0 - 4.2), (18.2, 46.4), (27.8, 28.9 + 2.4), (-27.6, 46.4), (25.6, -32.4)):
            with m.at(x, plan.floor_at(x, z), z):
                lamp_post(m, 3.6)
    k.thing("Things", "Lamps", posts)

    def ground_wear(m):
        r = dice(m, "ground")
        for name, floor in plan.FLOORS.items():
            if len(floor) > 5:
                continue
            x0, x1, z0, z1, y = floor
            size = (x1 - x0) * (z1 - z0)
            with m.at(0, y, 0):
                with m.at(0, 0, 0, basis=FLOOR):
                    for _ in range(round(size / 40)):
                        crack(m, r.uniform(x0 + .3, x1 - .3), -r.uniform(z0 + .3, z1 - .3), r.uniform(.5, 2.0), r.uniform(0, 360), wide=.009)
                spots = [(x, z) for x, z in ((r.uniform(x0 + .8, x1 - .8), r.uniform(z0 + .8, z1 - .8)) for _ in range(40)) if plan.PLAN.cover_at(x, z, .5) == 0]
                for i, (x, z) in enumerate(spots[:round(size / 85)]):
                    manhole(m, x, z) if i % 5 == 0 else gully(m, x, z)
                if name not in ("site B", "lobby"):
                    for x, z in spots[20:20 + round(size / 40)]:
                        tuft(m, x, z, r.uniform(.03, .08), 4)
                        litter(m, x + .5, z + .3, .3, 5)
    k.look(ground_wear, "ground")


def save():
    at = lambda spots: [(x, plan.floor_at(x, z), z) for x, z in spots]
    boxes = [(x0, x1, z0, z1, plan.floor_at(x0 + .1, z0 + .1)) for x0, x1, z0, z1 in plan.SITES.values()]
    target = lambda name, x, z, kind=1, more="": (name, (x, plan.floor_at(x, z) + .01, z), kind, more)
    write_scene(k, ["brutal_bomb", "brutal_skyline"], (1, 0, 41.5), (X, Z), at(plan.ATTACKERS), at(plan.DEFENDERS), at(plan.ATTACKERS + plan.DEFENDERS), at([(-5.5, 12), (-16.5, -19), (22.6, -14.6), (22, 11), (-24.5, 5)]),
                at([(1, 41.5), (1, -42)]), bomb_sites=boxes,
                targets=[target("CourtTarget", -6, 8), target("DocksTarget", -23.5, 17, 1, "strafes = true\n"), target("TerraceTarget", 22.5, 12), target("SiteATarget", -17, -19), target("SiteBTarget", 22.8, -14.4),
                         target("Shooting", 2, -24, 2)])


if __name__ == "__main__":
    ground()
    build()
    things()
    decorate()
    save()
    m.save("brutal_bomb")
