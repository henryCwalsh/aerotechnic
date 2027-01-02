"""What lies beyond the walls of Monolith: the rock it stands on, cypresses and olive trees,
the sea, and hills with temples of their own. Written by monolith.py.
"""
from greek_parts import *

SEA = -24.0
own = np.random.default_rng(31)
far = Stone((400.0, 400.0))

# Hills and islands: middle x and z, height above the sea, how wide, and how long compared to that.
HILLS = ((-235, -70, 88, 105, 1.3), (-330, 120, 120, 150, 1.2), (-190, 190, 52, 80, 1.1), (-60, -300, 96, 130, .8), (120, -250, 60, 90, 1.0), (40, 290, 82, 120, .8), (-120, 330, 110, 130, .9),
         (210, 215, 66, 85, 1.1), (330, -60, 104, 120, 1.6), (255, 60, 44, 60, 1.2), (620, 260, 170, 260, 1.2), (560, -330, 150, 230, 1.0), (-640, -260, 190, 280, 1.3), (90, -640, 180, 300, .7), (150, 660, 170, 280, .7))
waves = [(own.uniform(0, 7), own.uniform(0, 7), 2 ** i / 90.0, .5 ** i) for i in range(5)]


def rough(x, z):
    return sum(q * math.sin(x * f + a + 1.7 * math.sin(z * f * .7 + b)) * math.cos(z * f * 1.1 + b) for a, b, f, q in waves)


LEVEL = []  # Ground made flat for a temple: middle, height and how far.


def ground(x, z):
    """Height of the land, below the sea where there is none."""
    y = wild_ground(x, z)
    for cx, cz, high, wide in LEVEL:
        y += (high - y) * (1 - smoothstep(wide, wide * 2.2, math.hypot(x - cx, z - cz)))
    return y


def wild_ground(x, z):
    best = -12.0
    for cx, cz, high, wide, long in HILLS:
        d = math.hypot((x - cx), (z - cz) / long) / wide
        d += .16 * rough(x + cx, z + cz)
        if d < 1.25:
            best = max(best, high * (1 - smoothstep(.0, 1.12, d)) * (1 + .20 * rough(x * 2.3, z * 2.3)) - 4)
    return SEA + best


def smoothstep(a, b, t):
    t = min(1.0, max(0.0, (t - a) / (b - a)))
    return t * t * (3 - 2 * t)


def hills():
    for cell, inner, outer in ((11.0, 0, 418), (26.0, 418, 1014)):
        n = int(outer / cell)
        heights = {(i, j): ground(i * cell, j * cell) for i in range(-n - 1, n + 2) for j in range(-n - 1, n + 2)}
        normal = lambda i, j: unit(vec(heights.get((i - 1, j), SEA) - heights.get((i + 1, j), SEA), 2 * cell, heights.get((i, j - 1), SEA) - heights.get((i, j + 1), SEA)))
        for i in range(-n, n):
            for j in range(-n, n):
                middle = max(abs((i + .5) * cell), abs((j + .5) * cell))
                if not inner <= middle < outer:
                    continue
                corners = [(i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j)]
                if max(heights[c] for c in corners) < SEA - .5:
                    continue
                for tri in ((0, 1, 2), (0, 2, 3)):
                    c = [corners[q] for q in tri]
                    p = [vec(a * cell, heights[(a, b)], b * cell) for a, b in c]
                    flat = unit(np.cross(p[1] - p[0], p[2] - p[0]))[1]
                    low = min(q[1] for q in p) - SEA
                    stone = flat < .74 or low < 2.5 or (rough(p[0][0] * 3, p[0][2] * 3) > .75)
                    far.face(p, "mono_rock" if stone else "mono_hill", .88 + .12 * own.random(), normals=[normal(*q) for q in c])


def temple(x, z, size, ry, columns=6, long=9, broken=()):
    y = min(ground(x + a, z + b) for a in (-size, 0, size) for b in (-size, 0, size)) - 1
    top = max(ground(x + a, z + b) for a in (-size, 0, size) for b in (-size, 0, size)) + .5
    w, d, h, r = size, size * long / columns * 1.0, size * .95, size * .1
    with far.at(x, top, z, ry=ry):
        with far.at(0, y - top, 0):
            far.box((w * 2.5, top - y, d * 2.35), "mono_rock", 1.0, skip="-y")
        far.box((w * 2.25, .5 * r * 2, d * 2.15), QUARTZ, .95, skip="-y")
        far.box((w * 1.3, h, d * 1.4), QUARTZ, .8, skip="-y")
        spots = [(-w + 2 * w * i / (columns - 1), s * d) for i in range(columns) for s in (-1, 1)] + [(s * w, -d + 2 * d * i / (long - 1)) for i in range(1, long - 1) for s in (-1, 1)]
        for i, (a, b) in enumerate(spots):
            with far.at(a, r, b):
                far.cylinder(r, h * (.45 if i in broken else 1) - r, QUARTZ, 1.0, 8, top=r * .8, caps=False)
        with far.at(0, h, 0):
            far.box((w * 2.25, h * .2, d * 2.12), QUARTZ, 1.0)
            far.box((w * 2.26, h * .07, d * 2.125), TILE_RED, .9, skip="+y-y")
        rise = w * .42
        far.prism([(-w * 1.15, h * 1.2), (w * 1.15, h * 1.2), (0, h * 1.2 + rise)], -d * 1.08, d * 1.08, TILE_RED, 1.0, end_mat=QUARTZ)


def village(x, z, count, spread):
    for _ in range(count):
        a, b = own.normal(0, spread, 2)
        y = ground(x + a, z + b)
        if y < SEA + 3:
            continue
        w, d, h = own.uniform(4, 7), own.uniform(5, 9), own.uniform(3.5, 6)
        with far.at(x + a, y - 2, z + b, ry=own.choice((0, 90)) + own.uniform(-12, 12)):
            far.box((w, h + 2, d), QUARTZ, own.uniform(.82, 1.0), skip="-y+y")
            far.prism([(-w * .56, h + 2), (w * .56, h + 2), (0, h + 2 + w * .22)], -d * .54, d * .54, TILE_RED, own.uniform(.8, 1.0), end_mat=QUARTZ)


def far_trees(count):
    """Dark spots and spindles on the hills."""
    made = 0
    while made < count:
        cx, cz, _, wide, long = HILLS[own.integers(0, 10)]
        a, d = own.uniform(0, 2 * math.pi), wide * own.uniform(.15, .95)
        x, z = cx + math.sin(a) * d, cz + math.cos(a) * d * long
        y = ground(x, z)
        if y < SEA + 5:
            continue
        made += 1
        with far.at(x, y - .5, z):
            if own.random() < .4:
                h = own.uniform(7, 13)
                far.lathe([(.5, 0), (h * .12, h * .25), (h * .08, h * .65), (0, h)], LEAF, own.uniform(.55, .8), 6, caps=False)
            else:
                r = own.uniform(2, 4)
                far.lathe([(r * .5, 0), (r, r * .5), (r * .8, r * 1.1), (0, r * 1.5)], OLIVE if own.random() < .5 else LEAF, own.uniform(.5, .8), 6, caps=False)


def plateau():
    """The rock below the walls: a garden around them, and then a cliff down to the sea."""
    X, Z = 24.0, 32.0
    count = 72
    rings = []
    for step, (out, y) in enumerate(((0, -.15), (4.5, -.3), (9, -.9), (11.5, -5), (13.5, -12), (17, -18), (24, SEA - 2))):
        line = []
        for i in range(count):
            a = 2 * math.pi * i / count
            c, s = math.cos(a), math.sin(a)
            reach = 1 / max(abs(c) / X, abs(s) / Z)
            wobble = 0 if step == 0 else (1 + .32 * math.sin(a * 5 + step * .8) + .2 * math.sin(a * 11 + step * 2.1))
            d = reach * (.985 if step == 0 else 1) + out * wobble
            line.append(vec(c * d, y + (0 if step < 2 else 1.1 * math.sin(a * 17 + step * 3)), s * d))
        rings.append(line)
    for step, (one, two) in enumerate(zip(rings, rings[1:])):
        for i in range(count):
            j = (i + 1) % count
            shade = own.uniform(.8, 1.0)
            for tri in ((one[i], one[j], two[j]), (one[i], two[j], two[i])):
                far.face(tri, "mono_hill" if step < 2 else "mono_rock", shade)


def garden():
    """Close behind the walls, so it shows between the columns on them."""
    spots = []
    for side in range(4):
        along = 30 if side % 2 else 22
        for t in np.arange(-along, along + 1, 3.1):
            t, out = t + own.uniform(-1, 1), own.uniform(2.6, 6.5)
            spots.append({0: (t, 32 + out), 1: (24 + out, t), 2: (t, -32 - out), 3: (-24 - out, t)}[side])
    for x, z in spots:
        kind = own.random()
        if kind < .42:
            cypress(far, x, -.4, z, own.uniform(9.5, 14), own.uniform(.9, 1.25), own, 620, 1.15)
        elif kind < .64:
            olive(far, x, -.4, z, own.uniform(6.5, 9), own, 900, 1.5)


far.quad((-1500, SEA, 1500), (1500, SEA, 1500), (1500, SEA, -1500), (-1500, SEA, -1500), "mono_sea")
TEMPLES = ((-212, -62, 15, 78), (-300, 110, 17, 100, 6, 9, (3, 9, 14)), (-56, -268, 15, 12), (300, -50, 18, 84), (42, 262, 15, -8, 6, 9, (2, 5)), (203, 205, 11, 40, 4, 6), (-178, 180, 10, 130, 4, 6))
LEVEL.extend([(x, z, wild_ground(x, z), size * 1.9) for x, z, size, *_ in TEMPLES])
hills()
for one in TEMPLES:
    temple(*one)
village(-196, 20, 26, 20)
village(252, 50, 30, 20)
village(108, -214, 26, 18)
village(-40, 262, 24, 16)
far_trees(520)
plateau()
garden()
far.save("monolith_skyline")
