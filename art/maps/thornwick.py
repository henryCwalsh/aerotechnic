"""Thornwick: a castle school with a pitch in its yard. Made for Core Run.

    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" art/maps/thornwick.py

Writes models/maps/thornwick.glb, world/thornwick.tscn and world/thornwick_targets.tscn. Behind
the walls stands thornwick_skyline.glb, from a script of its own. Everything is described for the
red end (+Z) and turned by 180 degrees for blue.

The pitch is a long oval of grass, open to the sky. The castle runs around it as one ring of
roofs, and that ring is how you travel. From above, the red half and a bit of the blue one:

    x -30      -17        0         10   15    21   26  30
      | walk|HALL |  jump     core        |  covered bridge  |  z -6   (blue's hall begins)
      | bridge    |         ( 0 )         |     |BRIDGE|     |  z  0
      |walk|HALL  |                       stairs|CLOCK   |g  |  z 10
      |    |roof  |<jump  scoreboard      grass |TOWER   |a  |  z 18
      |    |to    |                       bank  |tent|gar|l  |  z 24
      |    |surf  |                   jump>|bridge|den  |l  |  z 29
      |____|______|     jump\\  /jump       |tent |     |e   |  z 35
      | gallery       ( O hoop )          tunnel out    |ry  |  z 38
      |ramp   \\      jump/  \\jump        /        ramp  |
      |        \\__ curved surf roof ___/                jump|  z 48
      |            [ gatehouse front ]                       |  z 54

What each way is for, as an attacker of the red hoop:
 1 Pitch: straight up the grass, past the scoreboard, and up one of two slanted timber jumps.
 2 Great hall, inside: run through it, in or out by its windows; comes out behind the hoop,
   at the two jumps back.
 3 The ring of roofs: from the top of your own clock tower onto the covered bridge, along the
   roof of the hall and around the curved roof without a gap, then off it to score from behind.
   A jump on the pitch joins it halfway.
 4 Hall beams and the walk behind the ridge: the quiet high ways.
 5 Tunnel: from the foot of the clock tower under the bank, out behind the hoop.
 6 Bank and tents: up the grass bank or over the rope bridges, and off the jump on the bank.
 7 Gallery: along the outer wall to the walk under the curved roof. The corner jump leads back.
 8 Lanterns over the grass, for hooks."""
from thornwick_build import *

HOOP = (0, 11.0, 37)
SECOND, TOP = 7.6, 12.6  # The upper floors of the clock tower
WALK = 6.6
RISE = 13 / 9  # Of every roof you surf on: 55 degrees

# --- The ground ---

A, B, ROUND = 14.0, 44.5, 2.4


def edge(z):
    """Half the width of the grass at z."""
    return A * max(0.0, 1 - (min(abs(z), B) / B) ** ROUND) ** (1 / ROUND)


def paving(x, z):
    """What lies beside the grass at this spot of the red half."""
    if x < -16.6 and 6 < z < 34:
        return "flagstone"  # The hall
    if 9 < z < 18.5 and 17 < x < 26:
        return "flagstone"
    if 18.5 <= z < 41 and 17 < x < 21.6:
        return "flagstone"  # The tunnel
    if 18.5 <= z < 36 and 21.6 < x < 26:
        return "grass" if abs(x - 23.8) > 0.7 else "flagstone"
    if x > 26 and 9 < z < 40 or z > 36 and abs(x) < 23:
        return "flagstone"
    return "cobble"


def draw_ground():
    k.add("Shell", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))

    def draw(q):
        for z in range(Z):
            e0, e1 = edge(z), edge(z + 1)
            tone = (0.98 if z // 4 % 2 else 0.80)
            cuts = np.linspace(-1, 1, 7)
            for a, b in zip(cuts, cuts[1:]):
                if z >= 8:
                    if max(e0, e1) > 0.01:
                        q.face([(a * e1, 0, z + 1), (b * e1, 0, z + 1), (b * e0, 0, z), (a * e0, 0, z)], "grass", tone * shade(0.95))
            for s in (-1, 1):
                if z < 8:
                    pts = [(s * 8, 0, z + 1), (s * e1, 0, z + 1), (s * e0, 0, z), (s * 8, 0, z)]
                    q.face(pts, "grass", tone, flip=s < 0)
                out = math.ceil(max(e0, e1) + 0.01)
                q.face([(s * e1, 0, z + 1), (s * out, 0, z + 1), (s * out, 0, z), (s * e0, 0, z)], paving(s * (out - 0.5), z + 0.5), shade(0.93), flip=s < 0)
                x = out
                while x < X:
                    what, end = paving(s * (x + 0.5), z + 0.5), x + 1
                    while end < X and paving(s * (end + 0.5), z + 0.5) == what and end % 6:
                        end += 1
                    if not (s > 0 and 10 <= x and end <= 17 and 12 <= z < 37):  # Under the bank
                        q.face([(s * x, 0, z + 1), (s * end, 0, z + 1), (s * end, 0, z), (s * x, 0, z)], what, shade(0.93), flip=s < 0)
                    x = end
        compass(q)
        # The kerb around the grass, and the white line in it
        zs = [z for z in np.linspace(0, 40, 41)] + [40.9, 41.7, 42.4, 43, 43.5, 43.9, 44.2, 44.4, B]
        for s in (-1, 1):
            for z0, z1 in zip(zs, zs[1:]):
                a, b = vec(s * edge(z0), 0, z0), vec(s * edge(z1), 0, z1)
                if s > 0 and a[0] > 9.3 and z1 > 11:
                    continue
                q.beam(a, b, 0.24, 0.044, "stone_trim", shade(0.85), 0.008)
                c, d = (vec(p[0] - s * 0.7 * min(1, edge(p[2]) / 6), 0.004, p[2] * 0.985) for p in (a, b))
                side = unit(np.cross(d - c, UP)) * 0.05
                q.face([c + side, d + side, d - side, c - side], "cloth_cream", 0.9, flip=np.cross(d - c, -2 * side)[1] < 0)
        ring = [vec(math.cos(t) * 7.4, 0.004, HOOP[2] - math.sin(t) * 7.4) for t in np.linspace(0.12, math.pi - 0.12, 25)]
        for a, b in zip(ring, ring[1:]):  # The keeper's half circle
            n = lambda p: unit(p - vec(0, 0.004, HOOP[2])) * 0.05
            q.face([a - n(a), a + n(a), b + n(b), b - n(b)], "cloth_cream", 0.9, flip=np.cross(2 * n(a), b - a)[1] < 0)

        def spot(r):
            while True:
                x, z = float(r.uniform(-A, A)), float(r.uniform(0.5, 43.5))
                if abs(x) < edge(z) - 0.2 and math.hypot(x, z) > 9 and not (x > 9 and z > 11):
                    return x, z
        r = np.random.default_rng(77)
        patches = [spot(r) for _ in range(150)]

        def clump(r):  # In patches, and the rest anywhere
            x, z = patches[int(r.integers(150))] if r.random() < 0.7 else spot(r)
            return x + float(r.normal(0, 0.35)), z + float(r.normal(0, 0.35))
        with q.only("Clutter"):
            grass(q, 1100, r, clump)
            for s in (-1, 1):  # Along the kerb, where nobody mows
                for z in r.uniform(1, 43, 260):
                    if s < 0 or z < 11:
                        with q.at(s * (edge(z) + float(r.choice((-0.2, 0.17)))), 0, z):
                            grass(q, 1, r, lambda r: (0.0, 0.0), 1.2)
        for x, z in ((-15.3, 8.0), (-15.3, 26.0), (16.4, 4.5), (24.5, 46.4), (-22, 46.4)):  # Drains
            bar(q, x - 0.35, x + 0.35, -0.01, 0.012, z - 0.35, z + 0.35, "iron", 0.8, skip="-y")
            for i in range(5):
                bar(q, x - 0.27, x + 0.27, 0.012, 0.017, z - 0.26 + i * 0.12, z - 0.21 + i * 0.12, "void", skip="-y")
    k.both(draw)


def compass(q):
    """Half of the paved round where the core comes down."""
    n = 32
    at = lambda r, t, y=0.0: vec(math.cos(t) * r, y, math.sin(t) * r)
    ts = [math.pi * i / n for i in range(n + 1)]
    for i, (a, b) in enumerate(zip(ts, ts[1:])):
        for r0, r1, mat, tone in ((0.0, 1.0, "stone_trim", 0.95), (1.0, 4.4, "flagstone", 0.92), (4.4, 4.8, "stone_dark", 0.9), (4.8, 6.0, "stone_trim", 0.86 + 0.1 * (i % 2)), (6.0, 6.45, "stone_dark", 0.85 + 0.12 * (i % 2))):
            q.face([at(r1, b), at(r1, a), at(r0, a), at(r0, b)] if r0 else [at(r1, b), at(r1, a), vec(0, 0, 0)], mat, tone)
        edge = lambda t: vec(math.cos(t), 0, math.sin(t)) * 8 / max(abs(math.cos(t)), abs(math.sin(t)))
        q.face([edge(b), edge(a), at(6.45, a), at(6.45, b)], "grass", 0.95)
        for r0, r1 in ((6.02, 6.10), (6.35, 6.43), (4.42, 4.48)):  # Raised rings
            q.face([at(r1, b, 0.025), at(r1, a, 0.025), at(r0, a, 0.025), at(r0, b, 0.025)], "gold", 0.9)
            q.face([at(r1, b, 0), at(r1, a, 0), at(r1, a, 0.025), at(r1, b, 0.025)], "gold", 0.7)
            q.face([at(r0, a, 0), at(r0, b, 0), at(r0, b, 0.025), at(r0, a, 0.025)], "gold", 0.7)
    for level, (long, wide, off, y) in enumerate(((3.1, 0.55, math.pi / 4, 0.003), (4.2, 0.75, 0.0, 0.006))):
        for i in range(4):  # The star
            t = off + i * math.pi / 2
            if level == 0 and i > 1 or level == 1 and i > 2:
                continue
            tip, c = at(long, t, y), vec(0, y, 0)
            for s, mat in ((-1, "stone_dark"), (1, "cloth_red" if level else "stone_trim")):
                side = at(wide * 1.3, t + s * math.pi / 4, y)
                if (tip[2] + side[2]) / 2 < -1e-6:
                    continue
                q.face([c, tip, side] if s < 0 else [c, side, tip], mat, 0.9)
    for i in range(12):
        t = math.pi * (i + 0.5) / 12
        with q.at(*at(5.4, t, 0.003), basis=turn((1, 0, 0), -90) @ turn((0, 0, 1), 90 - math.degrees(t))):
            molding(q, circle(0.2, n=10), circle(0.27, n=10), 0.012, "stone_dark", closed=True)


# --- The walls of the yard ---

def draw_walls():
    g = "Shell"
    k.span(g, "WallSide", X, X + DEEP, 0, LOW, -Z, Z)
    k.hull(g, "WallRoof", [(x, y, z) for z in (-Z, Z) for x, y in ((X, LOW), (X + 1.2, LOW + 2.1), (X + DEEP, LOW))])
    for s, side in ((-1, "West"), (1, "East")):
        end_wall(g, s, side)
    k.span(g, "WallEnd", -17.5, 17.5, 0, LOW, Z, Z + DEEP)
    k.hull(g, "WallEndRoof", [(x, y, z) for x in (-X, X) for z, y in ((Z, LOW), (Z + 1.2, LOW + 2.1), (Z + DEEP, LOW))])

    def look(q):
        for s in (-1, 1):
            for i in range(9):
                with q.at(s * X, 0, 3 + 6 * i, ry=-90 * s):
                    bay(q, i, s)
        with q.at(0, 0, Z, ry=180):
            hall_front(q)
    k.both(look)
    for s, n in ((-1, "West"), (1, "East")):
        corner_tower(g, n, s)
        gate_tower(g, n, s)
    gate_gable(g)


def bay(q, i, s):
    """Six metres of the long walls. s is -1 for the wall behind the great hall."""
    hall, gallery = s < 0 and 1 <= i <= 5, s > 0 and 1 <= i <= 6
    ramped, jump = s < 0 and i >= 6, s > 0 and i == 8
    q.quad((-3, 0, 0), (3, 0, 0), (3, LOW, 0), (-3, LOW, 0), "stone", shade(0.95))
    plinth(q, -3, 3, 0.42, 0.09)
    if not hall:
        plain = not i or ramped or jump  # Without windows
        course(q, -3, 3, 5.3, 5.52, 0.115)
        rough(q, -2.5, 2.5, 0.4, 5.2, 0.16, lambda x0, x1, y0, y1: plain or x0 > -0.3 and x1 < 0.3)
    rough(q, -2.5, 2.5, 5.6, 10.8, 0.16, lambda x0, x1, y0, y1: x0 > -0.35 and x1 < 0.35)
    course(q, -3, 3, 11.3, 11.57, 0.12)
    for x in np.arange(-2.7, 3, 0.6):
        bar(q, x - 0.13, x + 0.13, 10.95, 11.31, 0, 0.10, "stone_trim", shade(0.85), 0, "-z+y")
    bar(q, -3, 3, LOW - 0.14, LOW, 0, 0.12, "timber", 0.9, 0.02, "-z")
    q.face([(-3, LOW, 0.12), (3, LOW, 0.12), (3, LOW, 0), (-3, LOW, 0)], "timber")
    with q.at(-3 if s > 0 else 3, 0, 0):  # A pier between two bays
        if not hall:
            pier(q, 0.42, 0.42, 5.3, 0.115)
        pier(q, 0.34, 5.52, 10.95, 0.105)
        if i % 2 == 0 and i:
            with q.at(0, 10.7, 0.105):
                banner(q, 1.05, 3.4 if hall else 4.3, RED if i > 2 else "cloth_cream", out=0.015)
    if i and not (ramped or jump):
        tall = 2.75 if gallery else 4.0
        for x in (-1.32, 1.32):
            with q.at(x, 0.42, 0):
                kind = (i * 2 + (x > 0) + (s > 0)) % 5
                if hall:
                    if not 17 < 3 + 6 * i + x < 23:  # The hearth
                        blind_arch(q, 1.75, 4.4)
                elif kind == 0:
                    window(q, 1.75, tall, "window_dark")
                elif kind == 3:
                    window(q, 1.75, tall, "window_warm")
                elif kind == 2 and x > 0:
                    with q.at(0, -0.42, 0):
                        door(q, 1.6, tall + 0.1)
                else:
                    blind_arch(q, 1.75, tall)
        with q.at(0, 2.6 if gallery else 3.2, 0):
            wall_lantern(q)
    for x in (-1.25, 1.25):
        with q.at(x, 7.5 if hall or s < 0 and i in (0, 6) else 6.15, 0):
            window(q, 1.5, 3.1 if hall or s < 0 and i in (0, 6) else 4.3, "window_warm" if (i + (x > 0)) % 3 == 0 else "window_dark")
    if (i * 3 + (s > 0)) % 4 == 1 and not hall and not gallery:
        with q.at(1.6, 0, 0):
            ivy(q, 2.6, 8.5, 330, seed=i * 7 + s)
    if gallery and i % 3 == 1:
        with q.at(-1.2, DECK, 0):
            ivy(q, 2.4, 6.5, 240, seed=i * 7 + s)
    # The tiled top of the wall
    wall_eaves(q, 6)
    tiled(q, (-3, LOW + 2.1, -1.2), (3, LOW + 2.1, -1.2), (3, LOW, 0.12), (-3, LOW, 0.12), "slate")
    tiled(q, (3, LOW + 2.1, -1.2), (-3, LOW + 2.1, -1.2), (-3, LOW, -DEEP), (3, LOW, -DEEP), "slate")
    q.quad((3, 4, -DEEP), (-3, 4, -DEEP), (-3, LOW, -DEEP), (3, LOW, -DEEP), "stone", 0.9)
    ridge(q, (-3, LOW + 2.1, -1.2), (3, LOW + 2.1, -1.2))


GATE = TOWER_X - TOWER_W / 2  # Half the width between the towers of the gatehouse


def hall_front(q):
    """The front of the gatehouse, behind the hoop. X runs to the west here."""
    q.quad((-17.5, 0, 0), (17.5, 0, 0), (17.5, LOW, 0), (-17.5, LOW, 0), "stone", 0.97)
    with q.at(0, 0, 0):  # The great gate is shut
        door(q, 3.6, 4.4)
    for s in (-1, 1):
        for x, y, tall in ((3.6, 0.9, 3.2), (3.6, 6.2, 4.4), (1.25, 6.2, 4.4)):
            with q.at(s * x, y, 0):
                window(q, 1.5, tall, "window_warm")
        with q.at(s * 2.4, 3.3, 0):
            wall_lantern(q)
        for x, glass in ((10.6, "window_dark"), (13.4, "window_warm"), (16.0, "window_dark")):
            with q.at(s * x, 5.9, 0):
                window(q, 1.6, 4.6, glass)
            with q.at(s * x, 0.42, 0):
                blind_arch(q, 1.7, 3.9)
        for x in (9.1, 12.0, 14.75, 17.35):
            pier(q, 0.24, 0, 10.95, 0.11, x=s * x)
        course(q, min(s * 8.5, s * 17.5), max(s * 8.5, s * 17.5), 5.25, 5.47, 0.12)
        with q.at(s * (17.5 + GATE) / 2, 0, 0):
            top_course(q, 17.5 - GATE)
            wall_top(q, 17.5 - GATE)
    course(q, -GATE, GATE, 5.25, 5.47, 0.12)
    rough(q, -GATE, GATE, 0.4, 5.2, 0.3, lambda x0, x1, y0, y1: 4.55 < min(abs(x0), abs(x1)) and max(abs(x0), abs(x1)) < GATE)


def gate_gable(g):
    """The tall wall between the towers: a round window over the hoop's head, and a gable."""
    y1, tip = 19.4, 26.4
    k.span(g, "Gable", -GATE, GATE, LOW, y1, Z, Z + 1.4)
    k.hull(g, "GableTop", [(x, y, z) for z in (Z, Z + 1.4) for x, y in ((-GATE, y1), (GATE, y1), (0, tip))])

    def look(q):
        for ry, deep in ((180, 0), (0, 1.4)):
            with q.at(0, 0, Z + deep, ry=ry):
                q.quad((-GATE, LOW, 0), (GATE, LOW, 0), (GATE, y1, 0), (-GATE, y1, 0), "stone")
                q.face([(-GATE, y1, 0), (GATE, y1, 0), (0, tip, 0)], "stone")
                bar(q, -GATE, GATE, LOW - 0.1, LOW + 0.15, 0, 0.1, "stone_trim", 0.93, 0.03, "-z")
                with q.at(0, 15.7, 0):
                    rose(q, 2.3)
                for s in (-1, 1):
                    with q.at(s * 4.1, 13.2, 0):
                        window(q, 1.15, 4.4, "window_warm")
                    q.beam((s * GATE, y1 + 0.02, 0.04), (0, tip, 0.04), 0.16, 0.34, "stone_trim", 0.93, 0.03, up=(s, 0, 0))
                    with q.at(s * 2.2, 19.9, 0):
                        window(q, 0.8, 1.9, "window_dark", 1, 0.08)
                bar(q, -GATE, GATE, y1 - 0.15, y1 + 0.1, 0, 0.1, "stone_trim", 0.93, 0.03, "-z")
                with q.at(0, 20.1, 0):
                    window(q, 1.9, 3.7, "window_warm")
        for s in (-1, 1):  # The slopes of the gable with leaves of stone
            q.quad((s * GATE, y1, Z + 1.4), (s * GATE, y1, Z), (0, tip, Z), (0, tip, Z + 1.4), "stone_trim", 0.95, flip=s < 0)
            for i in range(1, 9):
                with q.at(s * GATE * (1 - i / 9), y1 + (tip - y1) * i / 9, Z + 0.7, basis=turn((0, 0, 1), -s * 52)):
                    q.lathe([(0.09, 0), (0.07, 0.16), (0.17, 0.26), (0.12, 0.36), (0, 0.42)], "stone_trim", 0.9, 6, caps=False)
        with q.at(0, tip - 0.1, Z + 0.7):
            finial(q, 0.2)
    k.both(look)


def end_wall(g, s, side):
    """The end wall beside the hall: suits of armour in niches. The solid is cut out as well,
    up to the arch."""
    edges = [17.5]
    for x in NICHES:
        edges += [x - NICHE_W / 2, x + NICHE_W / 2]
    edges.append(X)
    low, high = lambda a, b: min(s * a, s * b), lambda a, b: max(s * a, s * b)
    for i in range(0, len(edges), 2):
        k.span(g, f"End{side}Pier{i}", low(edges[i], edges[i + 1]), high(edges[i], edges[i + 1]), 0, NICHE_H, Z, Z + DEEP)
    k.span(g, f"End{side}Top", low(17.5, X), high(17.5, X), NICHE_H, LOW, Z, Z + DEEP)
    spring = NICHE_H - 0.866 * NICHE_W
    curve = arch(NICHE_W, spring, 1.0, 5)
    for n, x in enumerate(NICHES):
        k.span(g, f"End{side}Niche{n}", s * x - NICHE_W / 2, s * x + NICHE_W / 2, 0, NICHE_H, Z + NICHE_D, Z + DEEP)
        for i, (a, b) in enumerate(zip(curve, curve[1:])):
            k.hull(g, f"End{side}Arch{n}{i}", [(s * x + px, y, z) for px, y in (a, b, (b[0], NICHE_H + 0.02), (a[0], NICHE_H + 0.02)) for z in (Z, Z + NICHE_D)])
        k.span(g, f"End{side}Plinth{n}", s * x - 0.39, s * x + 0.39, 0, 0.2, Z - 0.22, Z + 0.38)
        k.hull(g, f"End{side}Armour{n}", [(s * x + a, y, Z + 0.08 + b) for y in (0, 1.95) for a in (-0.6, 0.6) for b in (-0.12, 0.27)])  # Leaves no room beside it: players got stuck there

    def look(q):
        with q.at(s * (17.5 + X) / 2, 0, Z, ry=180):
            w = X - 17.5
            here = lambda x: -(s * x - s * (17.5 + X) / 2)
            q.quad((-w / 2, NICHE_H, 0), (w / 2, NICHE_H, 0), (w / 2, LOW, 0), (-w / 2, LOW, 0), "stone", 0.97)
            for i in range(0, len(edges), 2):
                a, b = sorted((here(edges[i]), here(edges[i + 1])))
                q.quad((a, 0, 0), (b, 0, 0), (b, NICHE_H, 0), (a, NICHE_H, 0), "stone", 0.97)
                plinth(q, a, b, 0.42, 0.09)
            for n, x in enumerate(NICHES):
                with q.at(here(x), 0, 0):
                    niche(q, spring, curve)
                    with q.at(0, 0, -0.08, swap={} if n == 1 else {"steel": "stone_trim"}):
                        armour(q)
                with q.at(here(x), 6.0, 0):
                    window(q, 1.7, 4.5, "window_warm" if n != 1 else "window_dark")
            for x in (21.5, 25.3, 29.1):
                pier(q, 0.3, 0.42, 10.95, 0.11, x=here(x))
                with q.at(here(x), 3.7, 0.11):
                    wall_lantern(q)
            course(q, -w / 2, w / 2, 5.1, 5.32, 0.12)
            top_course(q, w)
            wall_top(q, w)
            with q.at(here(25.3), 0, 0.10):
                ivy(q, 0.5, 5.0, 170, seed=9 + s, spread=-0.24)
    k.both(look)


# --- The goal: grass, a hoop on two curved arms, and four jumps that cross under it ---

def slanted(n, x, y, z, way, w, h, top=0.4, **more):
    """A launch ramp that throws you along way = (x, z)."""
    launch(n, (x, y, z), math.degrees(math.atan2(-way[0], -way[1])), w, h, top, **more)


def draw_goal():
    g, zh = "Goal", HOOP[2]
    for s, n in ((-1, "West"), (1, "East")):
        slanted("Front" + n, s * 3.3, 0, 33.9, (-s * 0.55, 0.835), 4, 4, cloth=RED)
        slanted("Back" + n, s * 3.2, 0, 39.6, (-s * 0.55, -0.835), 3.6, 3.4, cloth=RED)
        arm = [(s * 5.3, 0.0, zh), (s * 5.2, 2.4, zh), (s * 4.7, 4.6, zh), (s * 3.75, 6.8, zh), (s * 2.35, 8.6, zh)]
        for i, (a, b) in enumerate(zip(arm, arm[1:])):
            k.beam(g, f"Arm{n}{i}", a, b, 0.34 - 0.04 * i, 0.4 - 0.04 * i, "iron", 0.04, (0, 0, 1), 1.0)
        k.two(g, "ArmFoot" + n, (s * 5.3, 0, zh), (0.9, 0.55, 0.9), draw=lambda q, size: stonebox(q, size, cap=0.14, plinth=0.16, quoin=False))

        def gilt(q):
            for a in arm[1:]:
                with q.at(*a, basis=turn((0, 0, 1), s * 22)):
                    q.lathe([(0.2, -0.07), (0.27, -0.04), (0.27, 0.04), (0.2, 0.07)], "gold", 1.0, 10)
            with q.at(s * 2.35, 8.6, zh):
                q.sphere(0.24, "gold")
            q.tube(smooth([(s * 4.75, 4.6, zh), (s * 5.35, 5.6, zh), (s * 5.25, 6.5, zh), (s * 4.85, 6.3, zh)], 4), 0.045, "gold", sides=6)
        k.both(gilt)


# --- The curved roof around the end, on two walks one above the other ---

BAYS = 8
WIDE = 2.6
OVAL = 22.0  # So that it begins in line with the ridge of the hall
START, END = 179.8, 35.0


def bend(t, out=0.0):
    """A point of the plan of the curved roof. out: metres away from the pitch."""
    t = math.radians(t)
    p = vec(OVAL * math.cos(t), 0, 34 + 14 * math.sin(t))
    return p + unit(vec(14 * math.cos(t), 0, OVAL * math.sin(t))) * out


def reach(out, z, west):
    """The angle where that line crosses z."""
    low, high = (90.0, 180.0) if west else (0.0, 90.0)
    for _ in range(40):
        t = (low + high) / 2
        if (bend(t, out)[2] > z) == west:
            low = t
        else:
            high = t
    return low


def rim_points(out):
    a, b = reach(out, 40, True), reach(out, 40, False)
    return [bend(a + (b - a) * i / BAYS, out) for i in range(BAYS + 1)]


def eaves_over(x):
    """The underside of the curved roof."""
    return 8.6 + (0.6 if x < 0 else -0.3) * min(1.0, abs(x) / 21.5)


def draw_bend():
    g = "Bend"
    line = [(*(bend(t)[[0]]), eaves_over(bend(t)[0]) + 4.6, bend(t)[2]) for t in np.linspace(START, END, 27)]
    k.surf("Surf", "Bend", line, 3.2, 4.6, draw=slate_ridge(3.2, 4.6))
    inner, outer = rim_points(-WIDE), rim_points(WIDE)
    for i in range(BAYS):
        a, b, c, d = inner[i], inner[i + 1], outer[i + 1], outer[i]
        k.hull(g, f"Floor{i}", [p + UP * y for p in (a, b, c, d) for y in (DECK - 0.4, DECK)])
    for i, p in enumerate(inner):
        q0 = p + unit(bend(0) * 0 + (outer[i] - p)) * 0.3
        k.drum(g, f"PierIn{i}", q0, 0.44, DECK - 0.4, 8)
        put(tuple(q0), 0, lambda q: big_column(q, 0.44, DECK - 0.4))
        high = eaves_over(p[0]) - DECK
        k.drum(g, f"PostIn{i}", q0 + UP * DECK, 0.2, high, 8)
        put(tuple(q0 + UP * DECK), 0, lambda q: big_column(q, 0.2, high))
    for i, p in enumerate(outer):
        q0 = p + unit(inner[i] - p) * 0.4
        k.drum(g, f"PierOut{i}", q0, 0.44, DECK - 0.4, 8)
        put(tuple(q0), 0, lambda q: big_column(q, 0.44, DECK - 0.4))
        high = eaves_over(p[0]) - DECK
        k.drum(g, f"PostOut{i}", q0 + UP * DECK, 0.2, high, 8)
        put(tuple(q0 + UP * DECK), 0, lambda q: big_column(q, 0.2, high))
    for i in range(BAYS):
        a, b = inner[i], inner[i + 1]
        way = unit(b - a)
        off = np.cross(way, UP)
        off = off if off @ (outer[i] - a) > 0 else -off
        a, b = a + off * 0.3, b + off * 0.3
        long = float(np.linalg.norm(b - a))
        arch_wall(g, f"Arcade{i}", a[[0, 2]], b[[0, 2]], 0, DECK - 0.4, [opening(long / 2, long - 1.3, 3.15, pointed=0.6)], 0.4, ends="", foot=False)
        if i in (1, 3, 4, 6):  # A rail in some of the bays, for cover
            mid, ry = (a + b) / 2, math.degrees(math.atan2(-way[2], way[0]))
            k.two(g, f"Rail{i}", (mid[0], DECK, mid[2]), (long - 0.5, 1.0, 0.3), ry, draw=parapet)

    def look(q):
        for i in range(BAYS):
            a, b, c, d = inner[i], inner[i + 1], outer[i + 1], outer[i]
            for u0, u1 in ((0.0, 0.12), (0.12, 0.88), (0.88, 1.0)):
                p = [a + (d - a) * u0, a + (d - a) * u1, b + (c - b) * u1, b + (c - b) * u0]
                q.face([v + UP * DECK for v in p], "flagstone" if u0 == 0.12 else "stone_trim", shade(0.92), flip=np.cross(p[1] - p[0], p[2] - p[0])[1] < 0)
            p = [v + UP * (DECK - 0.4) for v in (a, b, c, d)]
            q.face(p, "planks", 0.9, grain=b - a, flip=np.cross(p[1] - p[0], p[2] - p[0])[1] > 0)
            drop = vec(0, -0.05, 0)
            for u in (0.12, 0.31, 0.5, 0.69, 0.88):  # Joists from arch to arch, on a heavy beam at each pair of piers
                q.beam(p[0] + (p[3] - p[0]) * u + drop, p[1] + (p[2] - p[1]) * u + drop, 0.15, 0.1, "timber", shade(0.8), 0.012, skip="+z")
            q.beam(p[0] + drop * 1.5, p[3] + drop * 1.5, 0.3, 0.15, "timber", shade(0.9), 0.02, skip="+z")
            for u, v in ((a, b), (c, d)):
                away = unit((u + v) / 2 - (a + b + c + d) / 4)
                pts = [u + UP * (DECK - 0.4), v + UP * (DECK - 0.4), v + UP * DECK, u + UP * DECK]
                q.face(pts, "stone_trim", 0.95, flip=np.cross(pts[1] - pts[0], pts[2] - pts[0]) @ away < 0)
                q.beam(u + UP * (DECK - 0.08) + away * 0.03, v + UP * (DECK - 0.08) + away * 0.03, 0.08, 0.14, "stone_trim", shade(0.9), 0.02)
            mid = (a + b + c + d) / 4
            for y in (DECK - 0.4, eaves_over(mid[0])):
                with q.at(mid[0], y, mid[2]):
                    hanging_lantern(q)
    k.both(look)


def big_column(q, r, h):
    """A round pier that is as thick as its solid all the way up."""
    tone = shade(0.86)
    joints = [float(y) for y in np.arange(0.85, h - 0.75, 0.62)]  # It is built of drums
    parts = [(r * 1.12, 0), (r * 1.12, 0.18), (r, 0.26)]
    for y in joints:
        q.lathe([*parts, (r, y - 0.012)], "stone_trim", tone * float(D.uniform(0.9, 1)), 8, False, caps=False)
        q.lathe([(r, y - 0.012), (r - 0.014, y), (r, y + 0.012)], "stone_trim", tone * 0.5, 8, False, caps=False)
        parts = [(r, y + 0.012)]
    q.lathe([*parts, (r, h - 0.42), (r * 1.1, h - 0.36), (r * 1.02, h - 0.28), (r * 1.2, h - 0.08), (r * 1.2, h)], "stone_trim", tone, 8, False, caps=False)


def draw_links():
    """The decks where the curved roof, the hall and the gallery meet, and the ramps up to them."""
    g = "Bend"
    west, east = rim_points(-WIDE)[0][0], rim_points(-WIDE)[-1][0]
    k.span(g, "DeckWest", -X, west, DECK - 0.4, DECK, 34, 40, draw=lambda q, s: deck(q, s, "z"))
    k.span(g, "DeckEast", east, X, DECK - 0.4, DECK, 37, 40, draw=lambda q, s: deck(q, s, "x"))
    ramp(g, "RampWest", (-28, 0, 44.25), (4, DECK, 8.5), 0)
    ramp(g, "RampEast", (24.4, 0, 44.25), (3.8, DECK, 8.5), 0)
    ramp(g, "RampWalk", (-28.5, DECK, 36.6), (3, WALK - DECK, 5.2), 0, arches=False)
    for i, (x, z) in enumerate(((-24.6, 39.2), (west - 0.6, 36.6), (26.5, 39.4), (21.9, 39.4))):
        leg(g, f"Leg{i}", x, z, 0.8, braces=False)
    for x, z in ((-22, 36.6), (28, 38.5), (19.3, 38.5)):
        put((x, DECK - 0.4, z), 0, hanging_lantern)
    k.two(g, "ChestWest", (-19.4, DECK, 34.5), (2.4, 1.1, 0.7), draw=chest_row)
    k.two(g, "ChestEast", (28.6, DECK, 38.9), (2.0, 1.1, 0.8), draw=chest_row)


# --- The great hall ---

RX, RY = -22.0, 13.8  # Its ridge
HALL0, HALL1 = 6.0, 34.0
FRONT, AISLE = -16.6, -27.0  # The line of the wall on the pitch, and of the pillars inside
THICK = 0.4  # Of the roof, straight down


def roof_y(x):
    return RY - abs(x - RX) * RISE


def draw_hall():
    g = "Hall"
    span = HALL1 - HALL0
    bays = [HALL0 + 0.5 + 5.4 * i for i in range(6)]
    mids = [(a + b) / 2 for a, b in zip(bays, bays[1:])]
    holes = [opening(z - HALL0, w, top, sill) for z, w, top, sill in zip(mids, (2.6, 2.8, 3.0, 2.8, 2.6), (4.0, 5.2, 5.2, 5.2, 4.0), (0, 0.8, 0, 0.8, 0))]
    arch_wall(g, "Front", (FRONT - 0.3, HALL0), (FRONT - 0.3, HALL1), 0, 5.6, holes, 0.6, corner=-1)
    k.hull(g, "Plate", [(x, y, z) for z in (HALL0, HALL1) for x, y in ((FRONT, 5.6), (FRONT - 0.6, 5.6), (FRONT - 0.6, 6.4), (FRONT, 5.7))])
    aisle = [opening(z - HALL0, 4.5, 5.3, pointed=0.6) for z in mids]
    arch_wall(g, "Aisle", (AISLE - 0.15, HALL0 + 0.5), (AISLE - 0.15, HALL1 - 0.5), 0, WALK - 0.4, [{**o, "at": o["at"] - 0.5} for o in aisle], 0.5, foot=False, ends="")
    for n, z, door_w, door_top in (("South", HALL0 + 0.25, 4.4, 4.4), ("North", HALL1 - 0.25, 3.8, 3.1)):
        arch_wall(g, "End" + n, (-X, z), (FRONT - 0.6, z), 0, 5.6, [opening(1.55, 1.7, 2.9), opening(RX + X, door_w, door_top)], 0.5, ends="")
        gable(g, n, z, WALK)
    for n, x0, x1 in (("Front", FRONT + 0.25, RX), ("Back", AISLE, RX)):
        k.hull(g, "Roof" + n, [(x, roof_y(x) - d, z) for x in (x0, x1) for d in (0, THICK) for z in (HALL0, HALL1)])
    k.span(g, "Walk", -X, AISLE + 0.1, WALK - 0.4, WALK, HALL0, HALL1)
    k.both(hall_roof)
    k.span(g, "Loft", AISLE + 0.1, FRONT - 0.6, WALK - 0.4, WALK, HALL0 + 0.5, HALL0 + 5, draw=lambda q, s: deck(q, s, "z"))
    for i, x in enumerate((-24.9, -19.1)):
        oak_post(g, f"LoftPost{i}", (x, 0, HALL0 + 4.7), 0.36, WALK - 0.4, ((1.0, 0), (-1.0, 0)))
    for i, (x0, x1) in enumerate(((-26.8, -23.9), (-20.1, -17.3))):
        k.span(g, f"LoftRail{i}", x0, x1, WALK, WALK + 1, HALL0 + 4.7, HALL0 + 4.95, draw=lambda q, s: balusters(q, s))
    for i, z in enumerate(bays[1:-1]):
        truss(g, f"Truss{i}", z)
    hall_things(g)


def gable(g, n, z, sill):
    """The upper part of an end of the hall, with an opening into the roof."""
    under = lambda x: roof_y(x) - THICK
    a, b, top, y0 = RX - 1.15, RX + 1.15, sill + 2.7, 5.6
    west, east = AISLE - 0.1, FRONT - 0.0
    pieces = [[(-X, y0), (west, y0), (west, WALK - 0.4), (-X, WALK - 0.4)], [(west, y0), (a, y0), (a, under(a)), (west, WALK - 0.4)], [(b, y0), (east, y0), (b, under(b))],
              [(a, y0), (b, y0), (b, sill), (a, sill)], [(a, top), (b, top), (b, under(b)), (RX, under(RX)), (a, under(a))]]
    for i, piece in enumerate(pieces):
        k.hull(g, f"Gable{n}{i}", [(x, y, z + d) for x, y in piece for d in (-0.25, 0.25)])

    def look(q):
        for way in (0, 180):
            flip = lambda pts: [(-px, py) for px, py in pts[::-1]] if way else pts
            with q.at(0, 0, z, ry=way), q.at(0, 0, 0.25):
                for piece in pieces:
                    sheet(q, flip(piece), "stone", 0.97)
                molding(q, flip([(b, sill), (b, top), (a, top), (a, sill)]), flip([(b + 0.2, sill), (b + 0.2, top + 0.2), (a - 0.2, top + 0.2), (a - 0.2, sill)]), 0.09, "stone_trim", vary=0.14)
                c = -RX if way else RX
                bar(q, c - 1.4, c + 1.4, sill - 0.16, sill, 0, 0.1, "stone_trim", 0.95, 0.03, "-z")
                for s in (-1, 1):
                    with q.at(c + s * 2.5, 6.9, 0):
                        window(q, 1.0, 2.5, "window_warm")
                with q.at(c, 11.2, 0):
                    rose(q, 0.62, petals=6, depth=0.08)
        for p, r in (((b, sill), (b, top)), ((b, top), (a, top)), ((a, top), (a, sill)), ((a, sill), (b, sill))):
            q.quad((*p, z - 0.25), (*p, z + 0.25), (*r, z + 0.25), (*r, z - 0.25), "stone_trim", shade(0.84))
    k.both(look)


def hall_roof(q):
    long, eave = HALL1 - HALL0, FRONT + 0.25
    # Outside
    tiled(q, (RX, RY, HALL1), (RX, RY, HALL0), (eave, roof_y(eave), HALL0), (eave, roof_y(eave), HALL1))
    tiled(q, (RX, RY, HALL0), (RX, RY, HALL1), (AISLE, roof_y(AISLE), HALL1), (AISLE, roof_y(AISLE), HALL0))
    with q.only("Clutter"):
        loose(q, (RX, RY, HALL1), (RX, RY, HALL0), (eave, roof_y(eave), HALL0), (eave, roof_y(eave), HALL1), 220)
        loose(q, (RX, RY, HALL0), (RX, RY, HALL1), (AISLE, roof_y(AISLE), HALL1), (AISLE, roof_y(AISLE), HALL0), 200)
    ridge(q, (RX, RY, HALL0), (RX, RY, HALL1), "clay", 0.085)
    with q.at((-X + AISLE) / 2, WALK, (HALL0 + HALL1) / 2):
        w = AISLE + X
        n = round(long / 1.6)
        for i in range(n):  # The walk is laid with sheets of lead
            z0, z1 = -long / 2 + long * i / n, -long / 2 + long * (i + 1) / n
            q.quad((-w / 2, 0, z1), (w / 2, 0, z1), (w / 2, 0, z0), (-w / 2, 0, z0), "slate", shade(0.7, 0.85))
            bar(q, -w / 2, w / 2, 0, 0.02, z1 - 0.04, z1 + 0.04, "iron", 0.9, skip="-y")
        q.quad((-w / 2, -0.4, long / 2), (-w / 2, -0.4, -long / 2), (w / 2, -0.4, -long / 2), (w / 2, -0.4, long / 2), "planks", 0.7)
        for s in (-1, 1):
            q.quad((-w / 2, -0.4, s * long / 2), (w / 2, -0.4, s * long / 2), (w / 2, 0, s * long / 2), (-w / 2, 0, s * long / 2), "stone_trim", 0.95, flip=s < 0)
    # Inside: boards on rafters
    for x0 in (eave, AISLE):
        a, b = vec(x0, roof_y(x0) - THICK, 0), vec(RX, RY - THICK, 0)
        n = unit(np.cross(vec(0, 0, 1), b - a))
        n = n if n[1] < 0 else -n
        pts = [a + vec(0, 0, HALL0), a + vec(0, 0, HALL1), b + vec(0, 0, HALL1), b + vec(0, 0, HALL0)]
        q.face(pts, "planks", 0.62, grain=(0, 0, 1), flip=np.cross(pts[1] - pts[0], pts[2] - pts[0]) @ n < 0)
        for z in np.arange(HALL0 + 0.95, HALL1 - 0.3, 0.9):
            q.beam(a + n * 0.05 + vec(0, 0, z) + (b - a) * 0.09, b + n * 0.05 + vec(0, 0, z), 0.12, 0.1, "timber", shade(0.75), up=tuple(n), skip="+y-y")
        for z, s in ((HALL0, -1), (HALL1, 1)):  # The verges
            p = [a + UP * THICK, a, b, b + UP * THICK]
            q.face([v + vec(0, 0, z) for v in p], "timber", 0.9, flip=np.cross(p[1] - p[0], p[2] - p[0])[2] * s < 0)
    y = roof_y(eave)
    q.quad((eave, y - THICK, HALL1), (eave, y - THICK, HALL0), (eave, y, HALL0), (eave, y, HALL1), "timber", 0.9)
    q.tube([(eave + 0.03, y - 0.12, HALL0), (eave + 0.03, y - 0.12, HALL1)], 0.075, "copper", 0.85, 6)
    bar(q, FRONT - 0.6, FRONT - 0.0, 5.52, 5.66, HALL0, HALL1, "timber", 0.9)
    q.quad((FRONT - 0.6, 5.6, HALL0 + 0.5), (FRONT - 0.6, 5.6, HALL1 - 0.5), (FRONT - 0.6, 6.4, HALL1 - 0.5), (FRONT - 0.6, 6.4, HALL0 + 0.5), "timber", 0.8)
    for i in range(6):  # Outside, between the windows
        z = HALL0 + 0.5 + 5.4 * i
        with q.at(FRONT, 0, z, ry=90):
            if 0 < i < 5:
                pier(q, 0.4, 0, 5.1, 0.06)
                with q.at(0, 5.0, 0.05):
                    banner(q, 1.0, 3.0, RED if i % 2 else "cloth_cream", out=0.005)
    for z in (HALL0 + 5.9, HALL1 - 5.9):
        with q.at(FRONT, 2.6, z + 1.0, ry=90):
            wall_lantern(q)


def balusters(q, size):
    """A rail of turned oak, closed enough to be solid."""
    w, h, d = size
    n = round(max(w, d) / 0.19)
    along = w > d
    for y, tall in ((0, 0.1), (h - 0.12, 0.12)):
        with q.at(0, y, 0):
            q.box((w, tall, d), "timber", 0.95, 0.02, (1, 0, 0) if along else (0, 0, 1))
    for i in range(n):
        t = ((i + 0.5) / n - 0.5) * max(w, d)
        with q.at(t if along else 0, 0.1, 0 if along else t):
            q.lathe([(0.05, 0), (0.035, 0.12), (0.075, 0.3), (0.035, 0.52), (0.05, h - 0.22)], "timber", shade(0.85), 6, caps=False)


def truss(g, n, z):
    """What carries the roof of the hall: beams out of the walls, posts on their ends and an arch
    between. You can stand on it, and jump from one to the next."""
    wall = (FRONT - 0.6, AISLE + 0.1)
    for s, x in zip((1, -1), wall):
        tip = RX + s * 2.2
        k.beam(g, f"{n}Beam{s + 1}", (x, WALK - 0.2, z), (tip, WALK - 0.2, z), 0.4, 0.4)
        k.beam(g, f"{n}ArmA{s + 1}", (x, 4.2, z), (x - s * 0.9, 5.5, z), 0.26, 0.28)
        k.beam(g, f"{n}ArmB{s + 1}", (x - s * 0.85, 5.42, z), (tip + s * 0.3, WALK - 0.45, z), 0.26, 0.28)
        k.beam(g, f"{n}Post{s + 1}", (tip + s * 0.2, WALK, z), (tip + s * 0.2, roof_y(tip + s * 0.2) - THICK, z), 0.3, 0.3)
        k.beam(g, f"{n}Curve{s + 1}", (tip, 8.6, z), (RX + s * 1.0, 10.3, z), 0.22, 0.26)
    k.beam(g, f"{n}Collar", (RX - 2.2, 10.45, z), (RX + 2.2, 10.45, z), 0.3, 0.34)
    k.beam(g, f"{n}King", (RX, 10.6, z), (RX, RY - THICK, z), 0.26, 0.26)

    def look(q):
        for s in (-1, 1):
            with q.at(RX + s * 2.2, WALK - 0.4, z):  # Carved ends
                q.lathe([(0, -0.32), (0.09, -0.24), (0.06, -0.16), (0.15, -0.06), (0.12, 0.0)], "gold", 0.9, 8)
            for x in (RX + s * 2.05, RX + s * 2.95, FRONT - 0.66 if s > 0 else AISLE + 0.16):  # Iron bands
                with q.at(x, WALK - 0.42, z):
                    q.box((0.06, 0.44, 0.44), "iron", 0.9, 0.006)
        with q.at(RX, 10.28, z):
            chandelier(q, 0.95, 1.7, 10)
    k.both(look)


def hall_things(g):
    for i, (x, z, long) in enumerate(((-24.7, 16.4, 6.4), (-19.2, 15.4, 5.0), (-24.7, 26.0, 6.4), (-19.2, 25.4, 5.0))):
        k.two(g, f"Table{i}", (x, 0, z), (1.2, 0.86, long), draw=lambda q, s: feast(q, s, RED))
        for s in (-1, 1):
            k.two(g, f"TableBench{i}{s + 1}", (x + s * 0.95, 0, z), (long * 0.9, 0.45, 0.36), 90, draw=bench)
    hearth(g, -X, 0, 20.0)
    for i, z in enumerate((14.6, 25.4)):
        k.span(g, f"Shelf{i}", -X, -X + 0.4, 0, 3.3, z - 2.0, z + 2.0)
        put((-X + 0.2, 0, z), 90, lambda q: bookcase(q, 4.0, 3.3, 0.4))
    globe(g, (-29.2, 0, 31.6))
    k.two(g, "Desk", (-29.35, 0, 9.0), (1.3, 1.1, 2.0), draw=reading_table)
    put((RX, 0, 20), 0, lambda q: rug(q, 2.4, 9.0))

    def trophies(q):
        with q.only("Clutter"):
            for i in range(1, 5):
                with q.at(FRONT - 0.6, 3.0, HALL0 + 0.5 + 5.4 * i, ry=-90):
                    shield(q, 0.85, i % 2 == 0)
            for z, ry in ((HALL0 + 0.5, 0), (HALL1 - 0.5, 180)):
                for x in (-25.6, -18.5):
                    with q.at(x, 3.0, z, ry=ry):
                        shield(q, 0.9)
    k.both(trophies)

    def lights(q):
        r = np.random.default_rng(3)
        for i in range(26):  # Candles that float over the tables
            with q.at(float(r.choice([-24.7, -19.2]) + r.uniform(-1.2, 1.2)), float(r.uniform(3.4, 5.4)), float(r.uniform(12.5, 29))):
                candle(q, float(r.uniform(0.22, 0.4)), 0.035)
        for z in (8.8, 14.6, 25.4, 30.8):
            with q.at(-28.5, WALK - 0.4, z):
                hanging_lantern(q)
    k.both(lights)


# --- The bank along the pitch, with a tunnel in it and tents on it ---

FOOT, BROW, BACK = 9.6, 15.2, 21.6
BANK0, BANK1 = 11.5, 37.0
TENTS = 19.4


def draw_bank():
    g = "Bank"
    k.hull(g, "Slope", [(x, y, z) for z in (BANK0, BANK1) for x, y in ((FOOT, 0), (BROW, DECK), (17, DECK), (17, 0))])
    x0, x1, z0 = 17.6, 21.0, 18.5
    curve = [(x, 2.0 + 1.4 * math.sin(math.acos(max(-1.0, min(1.0, (x - 19.3) / 1.7))))) for x in 19.3 + 1.7 * np.cos(np.linspace(math.pi, 0, 11))]
    k.span(g, "VaultSide", 17, x0, 0, DECK, z0, BANK1)
    over_arch(g, "Vault", curve, DECK, vec, z0, BANK1)
    long = BANK1 - z0
    arch_wall(g, "Garden", (x1 + 0.3, z0), (x1 + 0.3, BANK1), 0, DECK, [opening(d, 1.9, 3.3 if sill else 2.8, sill, 0.6) for d, sill in ((3.1, 0), (7.6, 0.9), (10.9, 0.9), (15.4, 0))], 0.6, ends="b")

    def look(q):
        slope = math.hypot(BROW - FOOT, DECK)
        n = 7
        for z in np.arange(15, BANK1, 2.0):  # Turf
            z1 = min(BANK1, z + 2)
            for i in range(n):
                u0, u1 = i / n, (i + 1) / n
                p = lambda u, w: vec(FOOT + (BROW - FOOT) * u, DECK * u, w)
                q.quad(p(u0, z1), p(u1, z1), p(u1, z), p(u0, z), "grass", (0.98 if z // 4 % 2 else 0.8) * shade(0.95))
        for x_, wide in ((BROW, 0.3), (FOOT, 0.2)):
            y = DECK if x_ == BROW else 0
            bar(q, x_ - (0 if y else 0.1), x_ + wide, y - 0.02, y + 0.02, 15, BANK1, "stone_trim", 0.9, 0.008)
        for z, s in ((BANK0, -1), (BANK1, 1)):
            q.face([(FOOT, 0, z), (17, 0, z), (17, DECK, z), (BROW, DECK, z)], "stone", 0.95, flip=s < 0)
            q.beam((FOOT + 0.2, -0.1, z + s * 0.04), (BROW + 0.07, DECK - 0.11, z + s * 0.04), 0.08, 0.24, "stone_trim", 0.95, 0.02, up=(-1, 1, 0))
        for z0_, z1_ in ((BANK0, 18.5), (18.5, BANK1)):
            right = 17 if z1_ == 18.5 else BACK
            for z in np.arange(z0_, z1_ - 0.01, 2.0):
                q.quad((BROW, DECK, min(z1_, z + 2)), (right, DECK, min(z1_, z + 2)), (right, DECK, z), (BROW, DECK, z), "flagstone", shade(0.92))
        # Inside the tunnel
        path = [(x0, 0)] + curve + [(x1, 2.0)]
        for a, b in zip(path, path[1:]):
            if math.dist(a, b) > 1e-6:
                q.quad((*a, z0), (*a, BANK1), (*b, BANK1), (*b, z0), "stone", 0.9, flip=True)
        for z in (z0 + 0.35, z0 + 5.3, z0 + 9.25, z0 + 13.2, z0 + 17.9):  # Ribs, between the openings
            with q.at(0, 0, z):
                for a, b in zip(path, path[1:]):
                    c = vec(19.3, 1.6)
                    if math.dist(a, b) < 1e-6:
                        continue
                    i0, i1 = (vec(*v) + unit(c - vec(*v)) * 0.09 for v in (a, b))
                    tone, e = np.ones(3) * shade(0.85), 0.02 / math.dist(i0, i1)
                    for t0, t1, c0, c1 in ((0, e, 0.45, 1), (e, 1 - e, 1, 1), (1 - e, 1, 1, 0.45)):  # Dark at the joints
                        p0, p1 = i0 + (i1 - i0) * t0, i0 + (i1 - i0) * t1
                        q.face([(*p0, 0.17), (*p1, 0.17), (*p1, -0.17), (*p0, -0.17)], "stone_trim", [tone * c0, tone * c1, tone * c1, tone * c0])
                    for d in (-0.17, 0.17):
                        q.quad((*a, d), (*b, d), (*i1, d), (*i0, d), "stone_trim", 0.85, flip=d < 0)
        for z in np.arange(z0 + 1.8, BANK1, 5.9):
            with q.at(19.3, 3.38, z):
                hanging_lantern(q)
        with q.at(0, 0, BANK1):  # Around the way out
            for a, b in zip(path, path[1:]):
                if math.dist(a, b) > 1e-6:
                    q.quad((*b, 0), (*a, 0), (a[0], DECK, 0), (b[0], DECK, 0), "stone", 0.97) if a[0] != b[0] else None
            q.quad((17, 0, 0), (x0, 0, 0), (x0, DECK, 0), (17, DECK, 0), "stone", 0.97)
        def spot(r):
            return 0.0, 0.0
        r = np.random.default_rng(8)
        with q.only("Clutter"):
            for _ in range(420):  # Tufts
                u, z = float(r.uniform(0.02, 0.97)), float(r.uniform(15.2, 36.8))
                with q.at(FOOT + (BROW - FOOT) * u, DECK * u, z):
                    grass(q, 1, r, spot, 1.15)
    k.both(look)
    put(((FOOT + BROW) / 2, 0, 13.25), -90, lambda q: steps(q, (3.5, DECK, BROW - FOOT), sides=False, back=False, runner=(RED, 1.7)))
    for i, z in enumerate((24.0, 33.2)):
        tent(g, f"Tent{i}", (TENTS, DECK, z), RED if i else "cloth_cream", "cloth_cream" if i else RED)
    for n, a, b in (("A", (TENTS, SECOND, 18.5), (TENTS, 7.4, 21.6)), ("B", (TENTS, 7.4, 26.4), (TENTS, 7.4, 30.8))):
        rope_bridge(g, "Rope" + n, a, b)
    k.span(g, "Plank", BACK, 26, DECK - 0.35, DECK, 27.6, 31.0, draw=lambda q, s: deck(q, s, "z"))
    launch("Bank", (BROW, DECK, 29.3), 90, 3.2, 2.6)
    k.two(g, "Trunks", (16.0, DECK, 21.4), (1.4, 1.1, 1.0), draw=chest_row)


def tent(g, n, p, cloth, other):
    """A tower of poles for those who watch, under a round tent of 55 degrees. Surf around it."""
    low, eave, r = 7.4 - p[1], 10.0 - p[1], 3.2
    sides, high = 16, 3.2 * RISE
    at = lambda x, y, z: (p[0] + x, p[1] + y, p[2] + z)
    k.drum(g, n + "Floor", at(0, low - 0.35, 0), 2.45, 0.35, sides)
    k.drum(g, n + "Roof", at(0, eave, 0), r, high, sides, 0)
    for i, (sx, sz) in enumerate(((1, 1), (1, -1), (-1, -1), (-1, 1))):
        k.two(g, f"{n}Pole{i}", at(sx * 1.6, 0, sz * 1.6), (0.26, eave, 0.26), draw=lambda q, s: (q.box(s, "timber", 0.95, 0.025, (0, 1, 0), skip="-y+y"), band(q, 0.26, 0.26, 0, 0.2, 0.05, "stone_trim", bevel=0.02, skip="-y")))
        k.beam(g, f"{n}Arm{i}", at(sx * 1.6, low - 1.3, sz * 1.6), at(sx * 0.75, low - 0.36, sz * 1.6), 0.15, 0.16)
    for i, s in enumerate((-1, 1)):
        k.two(g, f"{n}Rail{i}", at(s * 1.6, low, 0), (0.12, 0.95, 2.94), draw=lambda q, size: cloth_rail(q, size, cloth))

    def look(q):
        point = lambda i, rad, y: vec(math.sin(2 * math.pi * i / sides) * rad, y, math.cos(2 * math.pi * i / sides) * rad)
        q.lathe([(2.45, low - 0.35), (2.5, low - 0.3), (2.5, low - 0.06), (2.45, low)], "timber", 0.95, sides, False, caps=False)
        for i in range(sides):
            a, b = point(i, 1, 0), point(i + 1, 1, 0)
            q.face([a * 2.45 + UP * low, b * 2.45 + UP * low, UP * low], "planks", shade(0.8), grain=(1, 0, 0))
            q.face([b * 2.45 + UP * (low - 0.35), a * 2.45 + UP * (low - 0.35), UP * (low - 0.35)], "planks", shade(0.65), grain=(1, 0, 0))
            what = cloth if i // 2 % 2 else other
            steps_ = 5
            for j in range(steps_):
                u0, u1 = j / steps_, (j + 1) / steps_
                pts = [point(i, r * (1 - u0), eave + high * u0), point(i + 1, r * (1 - u0), eave + high * u0), point(i + 1, r * (1 - u1), eave + high * u1), point(i, r * (1 - u1), eave + high * u1)]
                q.face(pts if j < steps_ - 1 else pts[:3], what, 0.9 + 0.1 * (j % 2))
            q.face([point(i + 1, r, eave), point(i, r, eave), UP * eave], other, 0.6)
            # What hangs down from the edge
            hem = [point(i, r, eave), point(i + 1, r, eave), point(i + 0.75, r * 1.0, eave - 0.34), point(i + 0.5, r * 1.01, eave - 0.46), point(i + 0.25, r, eave - 0.34)]
            q.face(hem, what, 0.95, flip=True)
            q.face(hem, what, 0.7)
            if i % 2 == 0:
                q.tube([point(i, r + 0.01, eave), point(i, 0.02, eave + high)], 0.03, "gold", 0.9, 4, caps=False)
        q.tube([point(i, r + 0.02, eave) for i in range(sides + 1)], 0.045, "gold", 0.9, 5, caps=False)
        with q.at(0, eave + high - 0.12, 0):
            finial(q, 0.15, True)
        with q.at(0, eave, 0):
            hanging_lantern(q)
    put(p, 0, look)


def cloth_rail(q, size, cloth):
    w, h, d = size
    q.box((w - 0.05, h - 0.05, d), "cloth_cream", 0.9, skip="-y")
    with q.at(0, h - 0.09, 0):
        q.box((w, 0.09, d), "timber", 0.95, 0.015, (0, 0, 1))
    for s in (-1, 1):
        with q.at(s * (w / 2 - 0.025), h - 0.09, 0, ry=90 * s):
            drape(q, d, h * 0.7, cloth, 3, out=0.01)


def rope_bridge(g, n, a, b, w=1.5):
    """Planks on ropes. It sags a little, and its floor is as solid as it looks."""
    a, b = vec(*a), vec(*b)
    long = float(np.linalg.norm(b - a))
    line = lambda t: a + (b - a) * t - UP * long * 0.05 * 4 * t * (1 - t)
    parts = 6
    for i in range(parts):
        sloped(g, f"{n}{i}", line(i / parts), line((i + 1) / parts), w, 0.08)

    def look(q):
        count = round(long / 0.3)
        for i in range(count):
            c0, c1 = line(i / count), line((i + 1) / count)
            gap = (c1 - c0) * 0.025
            q.beam(c0 + gap - UP * 0.03, c1 - gap - UP * 0.03, w + float(R.uniform(-0.1, 0.06)), 0.06, "planks", shade(0.7))
        side = unit(np.cross(b - a, UP))
        for s in (-1, 1):
            for up, r in ((-0.05, 0.035), (0.95, 0.03)):
                q.tube([line(t) + side * s * w * 0.47 + UP * (up + (0 if up < 0 else 0.1 * (2 * t - 1) ** 2)) for t in np.linspace(0, 1, 9)], r, "cloth_cream", 0.6, 5)
            for t in np.linspace(0.06, 0.94, round(long / 0.7)):
                p = line(t) + side * s * w * 0.47
                q.tube([p, p + UP * 0.95], 0.014, "cloth_cream", 0.6, 4, caps=False)
    k.both(look)


# --- The clock tower: a stair of three flights, each another way ---

TX0, TX1, TZ0, TZ1 = 17.0, 26.0, 9.5, 18.5


def floor_with_hole(g, n, y, hole, thick=0.4):
    """A stone floor of the tower around the head of a flight. hole: x0, x1, z0, z1."""
    a, b, c, d = hole
    parts = [(TX0, TX1, TZ0, c), (TX0, TX1, d, TZ1), (TX0, a, c, d), (b, TX1, c, d)]
    for i, (x0, x1, z0, z1) in enumerate(parts):
        if x1 - x0 > 0.01 and z1 - z0 > 0.01:
            k.span(g, f"{n}{i}", x0, x1, y - thick, y, z0, z1)

    def look(q):
        for x0, x1, z0, z1 in parts:
            if x1 - x0 < 0.01 or z1 - z0 < 0.01:
                continue
            q.quad((x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), "flagstone", 0.95)
            q.quad((x0, y - thick, z0), (x1, y - thick, z0), (x1, y - thick, z1), (x0, y - thick, z1), "planks", 0.9)
            for i in range(round((x1 - x0) / 0.95)):
                x = x0 + (x1 - x0) * (i + 0.5) / round((x1 - x0) / 0.95)
                if z1 - z0 > 0.5:
                    q.beam((x, y - thick - 0.05, z0), (x, y - thick - 0.05, z1), 0.16, 0.1, "timber", shade(0.85), 0.015, skip="+z")
        for (p, r) in (((a, d), (a, c)), ((b, c), (b, d)), ((a, c), (b, c)), ((b, d), (a, d))):  # The edge of the hole
            q.quad((p[0], y - thick, p[1]), (r[0], y - thick, r[1]), (r[0], y, r[1]), (p[0], y, p[1]), "stone_trim", 0.9, flip=True)
        with q.at((TX0 + TX1) / 2, y - thick - 0.06, (TZ0 + TZ1) / 2):
            around(q, TX1 - TX0, TZ1 - TZ0, lambda wide, i: bar(q, -wide / 2 - 0.1, wide / 2 + 0.1, 0, thick + 0.04, 0, 0.1, "stone_trim", 0.95, 0.03, "-z"))
    k.both(look)


def draw_clock_tower():
    g = "Tower"
    x0, x1, z0, z1, t = TX0 + 0.3, TX1 - 0.3, TZ0 + 0.3, TZ1 - 0.3, 0.6
    north = lambda n, y0, y1, holes, **more: arch_wall(g, "North" + n, (TX0, z0), (TX1, z0), y0, y1, [opening(x - TX0, *rest) for x, *rest in holes], t, corner=-1, **more)
    south = lambda n, y0, y1, holes, **more: arch_wall(g, "South" + n, (TX0, z1), (TX1, z1), y0, y1, [opening(x - TX0, *rest) for x, *rest in holes], t, corner=1, **more)
    west = lambda n, y0, y1, holes, **more: arch_wall(g, "West" + n, (x0, TZ0 + 0.6), (x0, TZ1 - 0.6), y0, y1, [opening(z - TZ0 - 0.6, *rest) for z, *rest in holes], t, ends="", **more)
    east = lambda n, y0, y1, holes, **more: arch_wall(g, "East" + n, (x1, TZ0 + 0.6), (x1, TZ1 - 0.6), y0, y1, [opening(z - TZ0 - 0.6, *rest) for z, *rest in holes], t, ends="", **more)
    low = DECK - 0.4
    north("0", 0, low, [(21.5, 5.0, 3.15, 0, 0.6)])
    south("0", 0, low, [(19.3, 3.4, 3.4, 0, 0.0), (23.6, 2.8, 3.1, 0, 0.6)])
    west("0", 0, low, [])
    east("0", 0, low, [(14.0, 4.0, 3.1, 0, 0.6)])
    floor_with_hole(g, "First", DECK, (20, 20, 12, 12))
    high = SECOND - 0.4 - DECK
    north("1", DECK, SECOND - 0.4, [(19.4, 1.8, 2.8, 1.0), (23.6, 1.8, 2.8, 1.0)], foot=False)
    south("1", DECK, SECOND - 0.4, [(19.1, 2.1, 2.8, 0)], foot=False)
    west("1", DECK, SECOND - 0.4, [(13.2, 3.0, 2.8, 0)], foot=False)
    east("1", DECK, SECOND - 0.4, [(12.4, 3.0, 2.8, 0)], foot=False)
    floor_with_hole(g, "Second", SECOND, (20.9, 24.7, 15.6, 17.9))
    north("2", SECOND, TOP - 0.4, [(22.0, 2.4, 2.9, 0), (18.9, 1.5, 3.4, 1.1), (25.0 - 0.1, 1.2, 3.4, 1.1)], foot=False)
    south("2", SECOND, TOP - 0.4, [(TENTS, 1.7, 2.9, 0), (22.8, 2.4, 3.8, 1.1)], foot=False)
    west("2", SECOND, TOP - 0.4, [(12.2, 2.2, 3.8, 1.1), (15.7, 2.2, 3.8, 1.1)], foot=False)
    east("2", SECOND, TOP - 0.4, [(12.2, 2.2, 3.8, 1.1), (15.7, 2.2, 3.8, 1.1)], foot=False)
    floor_with_hole(g, "Top", TOP, (17.6, 20.0, 10.1, 14.0))
    ramp(g, "FlightA", (22.4, DECK, 16.8), (2.2, SECOND - DECK, 4.6), -90, arches=False)
    k.span(g, "FlightWall", 24.7, TX1 - 0.6, DECK, SECOND - 0.4, 15.7, 17.9, draw=lambda q, s: q.box(s, "stone", 0.95, skip="-y+y"))  # No gap to get stuck in
    ramp(g, "FlightB", (18.75, SECOND, 13.75), (2.3, TOP - SECOND, 6.5), 0, arches=False, runner=(RED, 1.2))
    k.two(g, "Desk", (24.72, SECOND, 12.2), (1.3, 1.1, 2.0), draw=reading_table)
    k.two(g, "Cargo", (18.35, 0, 10.95), (1.4, 1.4, 1.6), draw=lambda q, s: cargo(q, s, 4))
    belfry(g)

    def lights(q):
        for x, y, z in ((21.5, low, 13), (20, SECOND - 0.4, 12), (22.6, TOP - 0.4, 13)):
            with q.at(x, y, z):
                chandelier(q, 0.55, 0.7) if y < 12 else chandelier(q, 0.9, 1.3, 10)
        for z in (11.0, 17.2):
            with q.at(TX0, 6.0, z, ry=-90):
                wall_lantern(q)
        for x in (18.0, 25.2):
            with q.at(x, 2.4, TZ0, ry=180):
                wall_lantern(q)
        with q.at(TX0, 11.9, 14.0, ry=-90):
            banner(q, 1.2, 3.6, RED)
    k.both(lights)


def belfry(g):
    """The open top, with a clock on all four sides over it."""
    roof, head = TOP + 4.3, 5.6
    for n, a, b, ends in (("N", (TX0, TZ0 + 0.35), (TX1, TZ0 + 0.35), "ab"), ("S", (TX0, TZ1 - 0.35), (TX1, TZ1 - 0.35), "ab"), ("W", (TX0 + 0.35, TZ0 + 0.7), (TX0 + 0.35, TZ1 - 0.7), ""), ("E", (TX1 - 0.35, TZ0 + 0.7), (TX1 - 0.35, TZ1 - 0.7), "")):
        long = math.dist(a, b)
        arch_wall(g, "Belfry" + n, a, b, TOP, roof, [opening(long / 2, 7.0 if ends else 7.0, 3.9, pointed=0.3)], 0.7, foot=False, ends=ends, corner={"N": -1, "S": 1}.get(n, 0))
    k.span(g, "Clock", TX0, TX1, roof, roof + head, TZ0, TZ1)
    c, y = ((TX0 + TX1) / 2, (TZ0 + TZ1) / 2), roof + head
    k.span(g, "ClockRim", TX0 - 0.3, TX1 + 0.3, y, y + 0.9, TZ0 - 0.3, TZ1 + 0.3)
    spire_solid(g, "ClockRoof", (c[0], y + 0.9, c[1]), 4.7 / 1.16, 11.5, 8, 22.5)
    k.span(g, "RailW", TX0, TX0 + 0.35, TOP, TOP + 1, 14.4, 17.6, draw=parapet)
    k.span(g, "RailE", TX1 - 0.35, TX1, TOP, TOP + 1, 10.6, 17.4, draw=parapet)
    k.two(g, "BellChest", (24.6, TOP, 16.8), (1.2, 1.1, 1.0), draw=chest_row)

    def look(q):
        w = TX1 - TX0
        with q.at(c[0], roof, c[1]):
            q.box((w, head, w), "stone", 1.0, skip="+y")
            band(q, w, w, -0.12, 0.3, 0.1)
            quoins(q, w, w, 0.2, head, out=0.06)
            around(q, w, w, lambda wide, i: clock(q))
            for i in range(-3, 4):  # Beams under it
                q.beam((i * 1.25, -0.03, -w / 2 + 0.7), (i * 1.25, -0.03, w / 2 - 0.7), 0.22, 0.12, "timber", shade(0.8))
            for x, z, r in ((0, 0, 0.75), (-2.3, 1.4, 0.45), (2.2, -1.5, 0.4)):
                with q.at(x, -0.12, z):
                    bell(q, r, r * 1.5)
            with q.at(0, head, 0):
                q.box((w + 0.6, 0.9, w + 0.6), "stone_trim", 0.95, 0.04, skip="-y")
                q.quad((-w / 2 - 0.3, 0, -w / 2 - 0.3), (w / 2 + 0.3, 0, -w / 2 - 0.3), (w / 2 + 0.3, 0, w / 2 + 0.3), (-w / 2 - 0.3, 0, w / 2 + 0.3), "stone_trim", 0.7)

                def frieze(wide, i):
                    for j in range(11):
                        with q.at((j - 5) * 0.86, 0.12, 0):
                            blind_arch(q, 0.42, 0.66, "stone_dark", 0.05, 0.07, False)
                around(q, w + 0.6, w + 0.6, frieze)
                with q.at(0, 0.9, 0):
                    spire(q, 4.7 / 1.16, 11.5, 8, vane=True)
                    for ry in (0, 90, 180, 270):
                        with q.at(ry=ry), q.at(0, 2.2, 3.05):
                            dormer(q, 0.9, 0.9)
        for sx in (-1, 1):
            for sz in (-1, 1):
                with q.at(c[0] + sx * 4.4, y + 0.9, c[1] + sz * 4.4):
                    pinnacle(q, 0.6, 4.2)
    k.both(look)
    for i, (sx, sz) in enumerate(((1, 1), (1, -1), (-1, -1), (-1, 1))):
        x, z = c[0] + sx * 4.4, c[1] + sz * 4.4
        k.hull(g, f"ClockPin{i}", [(x + u, y + 0.9 + h, z + v) for h, w in ((0, 0.3), (1.7, 0.36), (4.15, 0.03)) for u in (-w, w) for v in (-w, w)])


def clock(q):
    """A great dial in a stone ring, on a wall 9 m wide."""
    with q.at(0, 2.85, 0):
        q.face([(x, y, FLUSH) for x, y in circle(2.0, n=32)], "window_warm", 0.95)
        molding(q, circle(2.0, n=32), circle(2.4, n=32), 0.12, "stone_trim", closed=True, vary=0.1)
        molding(q, circle(1.9, n=32), circle(2.0, n=32), 0.07, "gold", closed=True, base=FLUSH)
        molding(q, circle(1.3, n=32), circle(1.35, n=32), 0.03, "iron", closed=True, base=FLUSH)
        for i in range(12):
            with q.at(basis=turn((0, 0, 1), -30 * i)):
                thick = 0.07 if i % 3 else 0.12
                bar(q, -thick, thick, 1.42, 1.84, FLUSH, 0.04, "iron", bevel=0.01, skip="-z")
        for turned, long, wide in ((-52, 1.05, 0.10), (-186, 1.65, 0.07)):
            with q.at(basis=turn((0, 0, 1), turned)):
                q.prism([(-wide, -0.3), (wide, -0.3), (wide * 1.6, long * 0.6), (0, long), (-wide * 1.6, long * 0.6)], 0.05, 0.085, "iron")
        q.prism(circle(0.16, n=12), FLUSH, 0.11, "gold")
    for s in (-1, 1):
        for y in (0.5, 3.2):
            with q.at(s * 3.35, y, 0):
                window(q, 0.9, 2.0, "window_dark" if y < 1 else "window_warm", 1, 0.08, border=0.14)


# --- The gallery along the outer wall, over a cloister ---

def draw_gallery():
    g = "Gallery"
    k.span(g, "Deck", 26, X, DECK - 0.4, DECK, 9.5, 37)

    def look(q):
        for z in np.arange(9.5, 36.9, 2.75):
            q.quad((26, DECK, z + 2.75), (X, DECK, z + 2.75), (X, DECK, z), (26, DECK, z), "flagstone", shade(0.92))
        q.quad((26, DECK - 0.4, 9.5), (X, DECK - 0.4, 9.5), (X, DECK - 0.4, 37), (26, DECK - 0.4, 37), "planks", 0.75)
        q.quad((26, DECK - 0.4, 37), (26, DECK, 37), (26, DECK, 9.5), (26, DECK - 0.4, 9.5), "stone_trim", 0.95)
        q.quad((26, DECK - 0.4, 9.5), (26, DECK, 9.5), (X, DECK, 9.5), (X, DECK - 0.4, 9.5), "stone_trim", 0.95)
        bar(q, 25.92, 26.0, DECK - 0.14, DECK, 18.5, 37, "stone_trim", 0.93, 0.02)
        for z in np.arange(10.6, 37, 1.4):
            q.beam((26, DECK - 0.45, z), (X, DECK - 0.45, z), 0.2, 0.1, "timber", shade(0.8))
        for z in np.arange(12.5, 37, 6):
            with q.at(28, DECK - 0.4, z):
                hanging_lantern(q)
    k.both(look)
    holes = [opening(2.25 + 4.45 * i, 3.3, 3.1, pointed=0.6) for i in range(4)]
    arch_wall(g, "Cloister", (26.3, 18.5), (26.3, 36.6), 0, DECK - 0.4, holes, 0.5, foot=False)
    arch_wall(g, "CloisterEnd", (26, 9.8), (X, 9.8), 0, DECK - 0.4, [opening(2.0, 2.9, 3.1, pointed=0.6)], 0.5, foot=False, ends="a")
    for i, (z0, z1) in enumerate(((19.4, 22.6), (24.0, 27.2), (32.4, 35.8))):
        k.span(g, f"Rail{i}", 26, 26.35, DECK, DECK + 1, z0, z1, draw=parapet)
    k.span(g, "RailEnd", 27.6, X, DECK, DECK + 1, 9.5, 9.85, draw=parapet)
    k.two(g, "Cover", (29.35, DECK, 24.6), (1.3, 1.2, 2.6), draw=lambda q, s: cargo(q, s, 8))
    launch("Lane", (X, 0, 49.3), -90, 4.2, 4, 0.05)


# --- The covered bridge from the clock tower to the other side's hall ---

def draw_bridge():
    g = "Bridge"
    z0, z1, c, half = 9.5, -3.6, 22.0, 1.3
    floor = lambda z: WALK + (SECOND - WALK) * (z - z1) / (z0 - z1)
    ridge_y = lambda z: 14.35 + 0.55 * (z + 5.9) / 15.3
    k.surf("Surf", "Bridge", [(c, ridge_y(z), z) for z in (9.4, 4.4, -0.8, -5.95)], 3.0, 3.0 * RISE, draw=slate_ridge(3.0, 3.0 * RISE, "shingle"))
    sloped(g, "Floor", (c, SECOND, z0), (c, WALK, z1), 2 * half, 0.35)
    k.span(g, "Landing", 20.4, X, WALK - 0.4, WALK, -6, z1, draw=lambda q, s: deck(q, s, "x"))
    ends = [z0 - 0.25 - i * 3.2 for i in range(5)]
    for i, z in enumerate(ends):
        for s in (-1, 1):
            foot = floor(z) - 0.3
            k.two(g, f"Post{i}{s + 1}", (c + s * (half - 0.1), foot, z), (0.24, ridge_y(z) - 3.0 * RISE - foot, 0.24), draw=lambda q, size: q.box(size, "timber", 0.95, 0.02, (0, 1, 0), skip="+y"))
        k.beam(g, f"Sill{i}", (c - half - 0.3, floor(z) - 0.47, z), (c + half + 0.3, floor(z) - 0.47, z), 0.26, 0.26)
    for i, (a, b) in enumerate(zip(ends, ends[1:])):
        for s in (-1, 1):
            if (i + (s > 0)) % 2:  # Every other bay is open to jump out of
                x = c + s * (half - 0.1)
                k.beam(g, f"Rail{i}{s + 1}", (x, floor(a) + 0.98, a - 0.12), (x, floor(b) + 0.98, b + 0.12), 0.12, 0.14)
                k.beam(g, f"BraceA{i}{s + 1}", (x, floor(a) + 0.05, a - 0.12), (x, floor(b) + 0.92, b + 0.12), 0.09, 0.12)
                k.beam(g, f"BraceB{i}{s + 1}", (x + 0.0, floor(a) + 0.92, a - 0.12), (x, floor(b) + 0.05, b + 0.12), 0.09, 0.12)
    for s in (-1, 1):
        k.beam(g, f"Girder{s + 1}", (c + s * 0.95, SECOND - 0.62, z0), (c + s * 0.95, WALK - 0.62, z1), 0.3, 0.5)
    k.two(g, "Pier", (c, 0, 2.2), (1.7, 5.2, 1.7), draw=lambda q, s: stonebox(q, s, cap=0.3, plinth=0.45))
    k.two(g, "PierPost", (c, 5.2, 2.2), (0.8, floor(2.2) - 0.6 - 5.2, 0.8), draw=lambda q, s: q.box(s, "timber", 0.95, 0.03, (0, 1, 0), skip="-y+y"))
    for i, (dx, dz) in enumerate(((0, 2.4), (0, -2.4), (0.95, 0), (-0.95, 0))):
        k.beam(g, f"PierArm{i}", (c + dx * 0.3, 5.0, 2.2 + dz * 0.3), (c + dx, floor(2.2 + dz) - 0.84, 2.2 + dz), 0.28, 0.3)
    k.beam(g, "LandingArmA", (28.0, 4.6, -5.9), (28.0, 6.15, -4.4), 0.3, 0.32)
    k.beam(g, "LandingArmB", (24.4, 4.6, -5.9), (24.4, 6.15, -4.4), 0.3, 0.32)

    def look(q):
        a, b = vec(c, SECOND, z0), vec(c, WALK, z1)
        n = 44
        for i in range(n):
            p, r = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
            tone = shade(0.72)
            q.quad(p - vec(half, 0, 0), p + vec(half, 0, 0), r + vec(half, 0, 0.0) + (p - r) * 0.04, r - vec(half, 0, 0) + (p - r) * 0.04, "planks", tone, grain=(1, 0, 0))
        q.quad(a - vec(half, 0.35, 0), b - vec(half, 0.35, 0), b + vec(half, -0.35, 0), a + vec(half, -0.35, 0), "planks", 0.6)
        q.quad(a - vec(half, 0.012, 0), a + vec(half, -0.012, 0), b + vec(half, -0.012, 0), b - vec(half, 0.012, 0), "void")
        for s in (-1, 1):
            q.quad(a + vec(s * half, -0.35, 0), b + vec(s * half, -0.35, 0), b + vec(s * half, 0, 0), a + vec(s * half, 0, 0), "timber", 0.9, flip=s < 0, grain=(0, 0, 1))
        for z in (6.4, 0.0):
            with q.at(c, ridge_y(z) - 3 * RISE, z):
                hanging_lantern(q)
    k.both(look)


# --- The grass, the gardens and the corners ---

def scoreboard(q, size):
    """Where the goals are hung up, on both sides. Good to hide behind, and to run along."""
    w, h, d = size
    q.box((w, h, d), "planks", 0.8, skip="-y+y", grain=(1, 0, 0))
    with q.at(0, h - 0.02, 0):
        q.box((w + 0.16, 0.1, d + 0.16), "timber", 0.9, 0.02, (1, 0, 0))

    def side(wide, i):
        if wide < 1:
            bar(q, -wide / 2, wide / 2, 0, h, 0, 0.05, "timber", 0.9, 0.01, "-z", (0, 1, 0))
            return
        for x in (-wide / 2 + 0.16, 0, wide / 2 - 0.16):
            bar(q, x - 0.16, x + 0.16, 0, h, 0, 0.09, "timber", shade(0.85), 0.02, "-z", (0, 1, 0))
        for y in (0, 1.35, h - 0.35):
            bar(q, -wide / 2, wide / 2, y, y + 0.24, 0, 0.075, "timber", shade(0.85), 0.02, "-z", (1, 0, 0))
        for s, cloth in ((-1, "cloth_red"), (1, "cloth_blue")):
            with q.at(s * wide * 0.25, h - 0.42, 0.02):
                banner(q, 2.1, 1.35, cloth, rod=False, tails=1)
            for j in range(3):
                x = s * wide * 0.25 + (j - 1) * 0.86
                bar(q, x - 0.36, x + 0.36, 1.68, 2.72, 0, 0.03, "void", skip="-z")
                bar(q, x - 0.31, x + 0.31, 1.73, 2.67, 0.03, 0.05, "cloth_cream", 0.95, skip="-z")
                segments((q, x, 2.2), ((0, 7, 3), (0, 1, 2))[s > 0][j])
        for j in range(8):
            x = -wide / 2 + wide * (j + 0.5) / 8
            q.beam((x - 0.35, 0.24, 0.02), (x + 0.35, 1.35, 0.02), 0.04, 0.12, "timber", shade(0.8), skip="+y-y")
    around(q, w, d, side)


def segments(where, digit):
    """A painted number."""
    q, x, y = where
    on_ = {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd", 7: "abc"}[digit]
    w, h = 0.16, 0.28
    places = {"a": (-w, w, h, h), "g": (-w, w, 0, 0), "d": (-w, w, -h, -h), "b": (w, w, 0, h), "c": (w, w, -h, 0), "e": (-w, -w, -h, 0), "f": (-w, -w, 0, h)}
    for one in on_:
        x0, x1, y0, y1 = places[one]
        bar(q, x + x0 - 0.04, x + x1 + 0.04, y + y0 - 0.04, y + y1 + 0.04, 0.05, 0.056, "void", skip="-z")


def draw_yard():
    g = "Yard"
    k.two(g, "Scoreboard", (-3.6, 0, 21.4), (7.2, 5.0, 0.6), draw=scoreboard)
    for i, (x, z, w, ry) in enumerate(((5.6, 13.6, 4.2, 14), (-8.8, 9.4, 3.6, -52), (3.6, 25.4, 3.0, -24))):
        k.two(g, f"Hedge{i}", (x, 0, z), (w, 1.25, 0.7), ry, draw=lambda q, s, n=i: hedge(q, s, 5 + n))
        for s in (0, 180):
            put((x, 0, z), ry + s, lambda q: litter(q, (-w / 2, 0.36), (w / 2, 0.36), 60 + i, 0.8, 1.6, 0.2))
    for i, (x, z) in enumerate(((-15.0, 19.2), (-14.6, 24.8), (-14.9, 30.4), (23.8, 22.0), (23.8, 26.0), (23.8, 34.0))):
        size = (2.4, 0.5, 2.4) if x > 0 else (2.6, 0.5, 2.6)
        k.two(g, f"Hop{i}", (x, 0, z), size, draw=(lambda q, s, n=i: stage(q, s) if n % 2 else dais(q, s, n)))
    slanted("Roof", -14.6, 0, 11.6, (-1, 0), 4, 4, cloth=RED)
    well(g, (17.6, 0, -1.4))
    cart(g, (27.0, 0, 5.4))
    k.two(g, "CargoA", (17.6, 0, 5.6), (2.4, 1.4, 1.6), draw=lambda q, s: cargo(q, s, 12))
    k.two(g, "CargoB", (27.8, 0, -0.6), (2.0, 2.0, 2.4), draw=lambda q, s: cargo(q, s, 21))
    k.two(g, "CornerWest", (-21.6, 0, 50.6), (2.4, 1.4, 2.0), draw=lambda q, s: cargo(q, s, 19))
    k.two(g, "HedgeWest", (-22.4, 0, 43.6), (3.6, 2.2, 0.8), draw=lambda q, s: hedge(q, s, 11))
    for i, (x, z, r, h) in enumerate(((25.6, 6.9, 0.42, 1.05), (19.2, 6.9, 0.38, 0.95), (29.5, 1.6, 0.42, 1.05), (29.5, 42.6, 0.42, 1.05), (29.5, 41.7, 0.36, 0.9), (-23.4, 51.4, 0.4, 1.0), (-29.5, 53.4, 0.42, 1.05), (25.3, 19.3, 0.4, 1.0), (22.3, 35.9, 0.38, 0.95))):
        k.drum(g, f"Barrel{i}", (x, 0, z), r * 0.96, h, 12)
        put((x, 0, z), 0, lambda q: barrel(q, r, h))
    for i, (x, z, r) in enumerate(((18.6, 7.4, 0.36), (28.6, 42.4, 0.4), (-24.1, 50.7, 0.38), (-28.5, 53.5, 0.34), (25.4, 20.2, 0.38), (28.7, 7.5, 0.36))):
        k.hull(g, f"Sack{i}", [(x + math.sin(t) * r * wide, y * r * 2.3, z + math.cos(t) * r * wide) for t in np.arange(8) * math.pi / 4 for y, wide in ((0, 0.8), (0.16, 1), (0.42, 0.97), (0.8, 0.3), (0.98, 0.3))])
        put((x, 0, z), float(i * 40), lambda q: sack(q, r, r * 2.3))
    for i, (x, z, ry) in enumerate(((13.2, 52.4, 0), (-13.2, 52.4, 0))):
        k.two(g, f"Bench{i}", (x, 0, z), (1.9, 0.45, 0.45), ry, draw=bench)
    for n, p in (("Mid", (-7, 15.5, 7)), ("Front", (6.5, 16, 19)), ("Hall", (-8.5, 15.5, 28)), ("Behind", (3.5, 17, 44)), ("CornerE", (25, 13, 46)), ("CornerW", (-25, 13, 45))):
        k.two("Grapple", "Float" + n, p, (1.5, 1, 1.5), draw=floating_light)

    def candles(q):
        r = np.random.default_rng(12)
        for i in range(26):  # Small ones between the great lanterns
            t, d = float(r.uniform(0, math.pi)), float(r.uniform(4, 12))
            with q.at(math.cos(t) * d, float(r.uniform(11.5, 17)), 3 + math.sin(t) * d * 2.6):
                candle(q, float(r.uniform(0.25, 0.45)), 0.04)
    k.both(candles)


def draw_litter():
    """What grows and gathers along the walls: a, b, how much, and how green. The wall is
    on the left of every line from a to b."""
    lines = [((29.9, 0), (29.9, 9.4), 1, 1), ((29.9, 10), (29.9, 37), 0.5, 0.4), ((29.9, 40), (29.9, 47), 1, 1), ((-29.9, 53.9), (-29.9, 48.7), 1, 1), ((-29.9, 5.8), (-29.9, 0), 1, 1),
             ((29, 53.9), (17.5, 53.9), 0.6, 0.7), ((17.5, 53.9), (2.4, 53.9), 0.9, 0.9), ((-2.4, 53.9), (-17.5, 53.9), 0.9, 0.9), ((-17.5, 53.9), (-29, 53.9), 0.6, 0.7),
             ((-16.5, 34), (-16.5, 32.4), 1, 1), ((-16.5, 29.2), (-16.5, 21.7), 1, 1), ((-16.5, 18.3), (-16.5, 10.7), 1, 1), ((-16.5, 7.7), (-16.5, 6), 1, 1),
             ((-27.4, 34.1), (-24, 34.1), 1, 1), ((-20, 34.1), (-17, 34.1), 1, 1), ((-17, 5.9), (-19.7, 5.9), 1, 1), ((-24.3, 5.9), (-27.4, 5.9), 1, 1),
             ((9.45, 15), (9.45, 37), 1, 1.3), ((9.8, 37.1), (17, 37.1), 1, 1), ((16.8, 11.4), (9.8, 11.4), 1, 1), ((21.65, 37), (21.65, 35), 1, 1), ((21.65, 32.8), (21.65, 22.7), 1, 1.2), ((21.65, 20.5), (21.65, 18.6), 1, 1),
             ((25.95, 18.6), (25.95, 36.5), 0.6, 1.2), ((16.95, 9.5), (16.95, 11.5), 1, 1), ((19, 9.4), (17, 9.4), 1, 1), ((26, 9.4), (24.1, 9.4), 1, 1), ((-7.2, 21.75), (0, 21.75), 1, 1.5), ((0, 21.05), (-7.2, 21.05), 1, 1.5),
             ((17.7, 37), (17.7, 18.6), 0.5, 0.2), ((20.9, 18.6), (20.9, 37), 0.4, 0.2), ((-25.9, 48.4), (-25.9, 40.2), 0.8, 1), ((22.4, 40.2), (22.4, 48.4), 0.8, 1)]
    for i, (a, b, thick, green) in enumerate(lines):
        put((0, 0, 0), 0, lambda q: litter(q, a, b, i, thick, green))


def draw_shafts():
    """Sunlight in the air of the blue hall, over everyone's heads. Made of faces and not
    of fog, because low quality has no fog: everybody has to see the same."""
    side, high = math.radians(-104), math.radians(33)  # As in the mood
    way = -vec(math.sin(side) * math.cos(high), math.sin(high), -math.cos(side) * math.cos(high))
    low = 2.5
    for z, w, top, sill in zip((9.2, 14.6, 20.0, 25.4, 30.8), (2.6, 2.8, 3.0, 2.8, 2.6), (4.0, 5.2, 5.2, 5.2, 4.0), (0, 0.8, 0, 0.8, 0)):
        for t in (-0.6, -0.2, 0.2, 0.6):
            y1 = top - 0.9 * abs(t) * w / 2
            at = lambda y, far: vec(-FRONT + 0.6, y, -z + t * w / 2) + way * far
            # Rows from the lower to the upper edge of the light, soft at both.
            ys = np.linspace(low - 0.9, y1, 4)
            for (ya, a), (yb, b) in zip(zip(ys, (0, 1, 1)), zip(ys[1:], (1, 1, 0))):
                for f0, f1, c0, c1 in ((0, 0.35, 0.8, 1.0), (0.35, 1, 1.0, 0.0)):
                    ends = [(y, max(0.0, (y - low) / -way[1]), c) for y, c in ((ya, a), (yb, b))]
                    if ends[1][1] <= 0:
                        continue
                    (p, l0, k0), (q, l1, k1) = ends
                    p = max(p, low)
                    m.face([at(p, l0 * f0), at(p, l0 * f1), at(q, l1 * f1), at(q, l1 * f0)], "shaft", [np.ones(3) * v for v in (k0 * c0, k0 * c1, k1 * c1, k1 * c0)])


def places():
    """Where players start, and what the modes need."""
    home = [(-9.5, 0, 48.0), (10.4, 0, 50.6), (-3.4, 0, 51.8), (-24.4, 0, 41.8), (20.6, 0, 44.0), (-24.6, DECK, 38.4)]  # None sees one of the other side
    spawns = [(3.2, 0, 51.8), (-19.4, 0, 47.6), (20.0, 0, 48.6), (-22, 0, 31.2), (23.8, 0, 24.0), (28.4, DECK, 33.6), (21.6, 0, 12.4), (-22, 0, 13.4)]
    hills = [(0, 0, 0), (-22, 0, 20.4), (22, 0, -20.4), (22.0, DECK, 13.0), (-22.0, DECK, -13.0)]
    return {"start": (0, 0, 24), "spawns": spawns, "home": home, "hills": hills, "flag": (0, 0, HOOP[2])}


def main():
    draw_ground()
    draw_walls()
    for n, wall, at in (("SideLane", "East", 25), ("SideWorks", "West", 25), ("SideBell", "West", 1)):
        stand("Shell", n, wall, at, 11 if n == "SideBell" else 10)
    draw_goal()
    draw_bend()
    draw_links()
    draw_hall()
    draw_bank()
    draw_clock_tower()
    draw_gallery()
    draw_bridge()
    draw_yard()
    draw_litter()
    draw_shafts()
    m.save("thornwick")
    k.save(["thornwick", "thornwick_skyline"], hoop=HOOP, half_size=(X + 1, Z + 1), targets=(("Stationary", (-4, 0.01, 8), 1, ""), ("Strafing", (12, 0.01, -8), 1, "strafes = true\n"),
                                                                       ("Shooting", (0, 0.01, -26), 2, "rotation_degrees = Vector3(0, 180, 0)\n")), **places())


if __name__ == "__main__":
    main()
