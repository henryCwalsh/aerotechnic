"""Small things for Neon Ward: what lies on the stalls and shelves, cloth with folds,
rubbish bags, lanterns. Nearly all of it is drawn as Clutter, see Model.only(), with
Far stand-ins of a few plain boxes.

The foot of each thing is at the origin. r is a random.Random of the caller's own.
"""
from concrete import *

# Materials for clean small things: fruit, paper and plastic, and dark and glossy ones.
SOFT, SHINY, CLOTH = "plastic", "window_dark", "cloth_cream"
# Colours for goods, tarps and painted things. Muted, so that players stand out.
GOODS = [(0.75, 0.35, 0.3), (0.3, 0.5, 0.65), (0.8, 0.65, 0.3), (0.35, 0.55, 0.4), (0.6, 0.45, 0.65), (0.75, 0.72, 0.66), (0.4, 0.42, 0.46)]
TARPS = [(0.75, 0.32, 0.45), (0.28, 0.52, 0.62), (0.78, 0.55, 0.25), (0.45, 0.36, 0.65), (0.3, 0.5, 0.42)]
KRAFT = [(.95, .74, .53), (.86, .66, .48), (1, .82, .61)]
FRUIT = [(.85, .42, .10), (.66, .13, .09), (.80, .66, .16), (.42, .52, .16), (.42, .18, .30)]
GREENS = [(.24, .38, .13), (.34, .46, .18), (.16, .30, .14)]


def put(m, x, y, z, size, mat, color=1.0, bevel=0.0, skip="", ry=0, **more):
    """A box with the middle of its foot here."""
    if m.tier and bevel < .007:
        bevel = 0  # Too small to see.
    with m.at(x, y, z, ry=ry):
        m.box(size, mat, color, bevel, skip=skip, **more)


def tinted(r, colors, low=0.85, high=1.1):
    c = np.array(r.choice(colors)) * r.uniform(low, high)
    return tuple(np.clip(c, 0, 1))


def disc(m, r, mat, color=1.0, sides=16, z=0.0):
    """A flat round face to +Z."""
    m.face([(r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), z) for i in range(sides)], mat, color)


def hoop(m, r0, r1, mat, color=1.0, sides=20, z=0.0):
    for i in range(sides):
        a, b = (2 * math.pi * k / sides for k in (i, i + 1))
        m.face([(r0 * math.cos(a), r0 * math.sin(a), z), (r1 * math.cos(a), r1 * math.sin(a), z), (r1 * math.cos(b), r1 * math.sin(b), z), (r0 * math.cos(b), r0 * math.sin(b), z)], mat, color)


def sheet(m, rows, mat, color=1.0, back=0.0, loop=False):
    """A soft surface through a grid of points, shaded smoothly. Rows go up, and the points
    of a row to the right, as seen from its front. color: one, one for each row, or a function of (row,
    column) for each quad. back: how bright the other side is. loop: rows close to rings;
    then the last point is the first again."""
    p = np.asarray(rows, float)
    if loop:
        ring = p[:, :-1]
        across = np.roll(ring, -1, 1) - np.roll(ring, 1, 1)
        across = np.concatenate([across, across[:, :1]], 1)
    else:
        across = np.gradient(p, axis=1)
    n = np.cross(across, np.gradient(p, axis=0))
    size = np.linalg.norm(n, axis=2, keepdims=True)
    n = np.where(size > 1e-9, n / np.maximum(size, 1e-9), (0, 1, 0))
    tile = TILE.get(m.swap.get(mat, mat), 2.0)
    steps = lambda axis: np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=axis), axis=2).mean(1 - axis))]) / tile
    u, v = steps(1), -steps(0)
    by_row = not callable(color) and np.ndim(color) == 2
    for i in range(len(p) - 1):
        for j in range(p.shape[1] - 1):
            at = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            if np.linalg.norm(p[at[2]] - p[at[3]]) < 1e-6:
                at = at[:3]
            elif np.linalg.norm(p[at[0]] - p[at[1]]) < 1e-6:
                at = at[1:]
            c = color(i, j) if callable(color) else [np.asarray(color[a], float) for a, _ in at] if by_row else color
            pts, nor, uvs = [p[q] for q in at], [n[q] for q in at], [(u[b], v[a]) for a, b in at]
            m.face(pts, mat, c, normals=nor, uvs=uvs)
            if back:
                dim = [q * back for q in c] if by_row else np.multiply(c, back)
                m.face(pts, mat, dim, normals=[-q for q in nor], uvs=uvs, flip=True)


def round_sheet(m, profile, sides, mat, color=1.0, bend=None, back=0.0):
    """sheet() around the Y axis, from (radius, height) points from the bottom up. bend(angle,
    row) gives a factor for the radius."""
    rows = []
    for i, (r, y) in enumerate(profile):
        ring = [2 * math.pi * j / sides for j in range(sides)]
        ring = [(math.sin(t) * r * (bend(t, i) if bend else 1), y, math.cos(t) * r * (bend(t, i) if bend else 1)) for t in ring]
        rows.append(ring + ring[:1])
    sheet(m, rows, mat, color, back, loop=True)


def shades(color, tones):
    return [np.clip(np.multiply(color, t), 0, 1) for t in tones]


# --- Goods ---

def fruit(m, r, size, color):
    """Darker below, where the others keep the light away."""
    with m.at(ry=r.uniform(0, 360)):
        round_sheet(m, [(size * a, size * b) for a, b in ((.86, .4), (.98, 1.1), (.6, 1.75), (.02, 1.78))], 6, SOFT, shades(color, (.35, .85, 1.08, .5)))


def leafy(m, r, size, color):
    """A head of something green, with its leaves open."""
    round_sheet(m, [(size * .45, 0), (size * .7, size * .5), (size * .4, size * .95), (.004, size)], 6, SOFT, shades(color, (.4, .9, 1.25, 1.3)))
    for i in range(6):
        with m.at(ry=60 * i + r.uniform(-15, 15)):
            w, out = size * r.uniform(.42, .6), size * r.uniform(1.0, 1.3)
            sheet(m, [[(w * k * s, y, z + (0 if s else .12 * size)) for s in (-1, 0, 1)] for k, y, z in ((.4, 0, size * .4), (1, size * .5, out * .85), (.55, size * .72, out * 1.1))], SOFT,
                  shades(color, (.5, .9, 1.1)), back=.8)


def bottle(m, r, h, color, glossy=True, sides=6):
    w = h * .15
    m.lathe([(w, 0), (w, h * .58), (w * .36, h * .78), (w * .36, h * .94)], SHINY if glossy else SOFT, color, sides, caps=False)
    with m.at(0, h * .93, 0):
        m.lathe([(w * .45, 0), (w * .45, h * .07), (0, h * .07)], SOFT, tinted(r, GOODS), 5, smooth=False, caps=False)
    with m.at(0, h * .14, 0):
        m.lathe([(w * 1.03, 0), (w * 1.03, h * .34)], SOFT, np.multiply(tinted(r, [(.85, .8, .7), (.8, .5, .3), (.5, .6, .5)]), .9), sides, caps=False)


def jar(m, r, h, color, sides=7):
    w = h * .34
    m.lathe([(w, 0), (w, h * .72), (w * .8, h * .84)], SOFT, color, sides, caps=False)
    with m.at(0, h * .82, 0):
        m.lathe([(w * .86, 0), (w * .86, h * .18), (0, h * .19)], "steel", 1, sides, smooth=False, caps=False)


def tin(m, r, h, color, sides=8):
    w = h * .36
    m.lathe([(w, 0), (w, h)], SOFT, color, sides, caps=False)
    with m.at(0, h * .97, 0, basis=turn((1, 0, 0), -90)):
        disc(m, w, "steel", .9, sides)


def carton(m, r, size, color=None):
    """A cardboard box with tape and a label."""
    w, h, d = size
    color = color or tinted(r, KRAFT)
    m.box(size, "cardboard", color, .008 if w > .3 else 0, skip="-y")
    light, t = np.multiply(color, 1.25), min(.05, w * .2)
    m.quad((-t / 2, h + .001, d / 2), (t / 2, h + .001, d / 2), (t / 2, h + .001, -d / 2), (-t / 2, h + .001, -d / 2), SOFT, light)
    for way in (0, 180):
        with m.at(ry=way):
            z = d / 2 + .0015
            m.quad((-t / 2, h * .72, z), (t / 2, h * .72, z), (t / 2, h, z), (-t / 2, h, z), SOFT, light)
            m.quad((w * .12, h * .15, z), (w * .4, h * .15, z), (w * .4, h * .5, z), (w * .12, h * .5, z), SOFT, (.82, .82, .8))
            for y in (.22, .3, .4):
                m.quad((w * .16, h * y, z + .001), (w * .34, h * y, z + .001), (w * .34, h * (y + .035), z + .001), (w * .16, h * (y + .035), z + .001), "void")


def packet(m, r, size, color):
    """A printed box: a band and a spot of another colour in front."""
    w, h, d = size
    m.box(size, SOFT, color, 0, skip="-y")
    z, a = d / 2 + .001, tinted(r, GOODS, 1.0, 1.3)
    m.quad((-w / 2, h * .58, z), (w / 2, h * .58, z), (w / 2, h * .84, z), (-w / 2, h * .84, z), SOFT, a)
    with m.at(0, h * .32, z):
        disc(m, min(w, h) * .2, SOFT, np.multiply(a, .7), 7)


def roll(m, r, radius, h, color, sides=9):
    """A standing roll of cloth, its end wound around a tube."""
    m.lathe([(radius, 0), (radius, h)], CLOTH, color, sides, caps=False)
    with m.at(0, h, 0, basis=turn((1, 0, 0), -90)):
        for a, b, c in ((.99, .62, .8), (.62, .28, 1.1)):
            hoop(m, radius * b, radius * a, CLOTH, np.multiply(color, c), sides)
        disc(m, radius * .28, "void", 1, sides)


def bowls(m, r, radius=.085, count=5):
    c = tinted(r, [(.85, .85, .82), (.45, .6, .7), (.75, .45, .35)])
    for i in range(count):
        with m.at(r.uniform(-.003, .003), i * radius * .28, 0):
            m.lathe([(radius * .8, radius * .4), (radius, radius * .8)] if i else [(radius * .45, 0), (radius * .85, radius * .45), (radius, radius * .8)], SOFT, np.multiply(c, .8 + .2 * (i % 2)), 9, caps=False)
    with m.at(0, (count - 1) * radius * .28, 0):
        m.lathe([(radius, radius * .8), (0, radius * .2)], SOFT, np.multiply(c, .6), 9, caps=False)


def steamer(m, r, radius=.17, count=3):
    """Flat baskets on top of each other, with buns in the upper one."""
    for i in range(count):
        with m.at(0, i * .075, 0, ry=i * 9):
            m.lathe([(radius, 0), (radius, .05), (radius * 1.05, .052), (radius * 1.05, .072), (radius * .93, .072), (radius * .93, .05)], SOFT, np.multiply((.70, .52, .32), 1 - .1 * (i % 2)), 14, smooth=False, caps=False)
    with m.at(0, count * .075 - .025, 0):
        with m.at(basis=turn((1, 0, 0), -90)):
            disc(m, radius * .95, SOFT, (.4, .3, .19), 14)
        for i in range(6):
            a = 2 * math.pi * i / 5
            far = radius * .6 if i < 5 else 0
            with m.at(math.sin(a) * far, 0, math.cos(a) * far):
                round_sheet(m, [(.05, .0), (.052, .022), (.03, .042), (.002, .046)], 7, SOFT, shades((.95, .91, .85), (.5, .9, 1, .9)))


def fish(m, r, long):
    """On its side, its head to +X."""
    ring = [(0, .0), (.14, .6), (.4, 1), (.7, .8), (.88, .32), (1, 1.0)]
    c = tinted(r, [(.62, .68, .74), (.70, .48, .42), (.5, .58, .62)])
    rows = []
    for t, wide in ring:
        x, w = long * (.5 - t), long * .15 * wide
        rows.append([(x, h * long * .09 * (1 if t < .88 else .25), z * w) for z, h in ((-1, 0), (-.6, .8), (0, 1), (.6, .8), (1, 0))][::-1])
    sheet(m, rows, SOFT, shades(c, (.8, 1, 1.1, 1, .8, .7)))
    with m.at(long * .40, long * .066, 0, basis=turn((1, 0, 0), -90)):
        disc(m, long * .018, "void", 1, 5)


def tag(m, r, x, z, y=.1):
    """A price on a stick."""
    with m.at(x, y, z, ry=r.uniform(-15, 15)):
        m.beam((0, 0, 0), (0, .13, 0), .006, .006, "planks", .8)
        with m.at(0, .12, .004, basis=turn((1, 0, 0), -12)):
            m.quad((-.055, 0, 0), (.055, 0, 0), (.055, .075, 0), (-.055, .075, 0), SOFT, tinted(r, [(.92, .9, .84), (.9, .75, .3)]))
            m.quad((.055, 0, -.001), (-.055, 0, -.001), (-.055, .075, -.001), (.055, .075, -.001), SOFT, .5)
            for i in range(3):
                put(m, -.03 + i * .03, .02, 0, (.014, r.uniform(.02, .038), .002), "void", skip="-z")


TRAYS = {"greens": ("fruit", "leafy", "fruit", "roots", "fruit", "melon"), "sea": ("fish", "fish", "shells", "jars"), "dry": ("spice", "jars", "tins", "packets", "spice"),
         "hot": ("steamer", "bowls", "bottles", "steamer"), "cloth": ("folded", "folded", "packets"), "parts": ("packets", "tins", "parts", "parts")}


def tray(m, r, w, d, kind):
    """A flat wooden box full of something, its foot at the origin."""
    for z in (-d / 2 + .008, d / 2 - .008):
        for y in (.006, .062):
            put(m, 0, y, z, (w, .046, .016), "planks", r.uniform(.8, 1.15), .003, skip="-y")
    for x in (-w / 2 + .008, w / 2 - .008):
        put(m, x, .0, 0, (.016, .112, d - .03), "planks", .8, skip="-y-z+z")
    lined = {"fish": (.80, .88, .92), "shells": (.80, .88, .92), "leafy": (.14, .17, .10)}.get(kind)
    m.quad((-w / 2 + .01, .03, d / 2 - .01), (w / 2 - .01, .03, d / 2 - .01), (w / 2 - .01, .03, -d / 2 + .01), (-w / 2 + .01, .03, -d / 2 + .01), SOFT if lined else "planks", lined or .35)
    a, b = w / 2 - .03, d / 2 - .03

    def spread(step, draw, heap=True, wobble=.12):
        """In rows, every other one moved by half a step, and a few more on top."""
        for layer in range(2 if heap else 1):
            nx, nz = max(1, int((2 * a - layer * step) / step)), max(1, int((2 * b - layer * step) / (step * .9)))
            for i in range(nx):
                for j in range(nz):
                    if layer and r.random() < .3:
                        continue
                    x, z = (i - (nx - 1) / 2) * step, (j - (nz - 1) / 2) * step * .9
                    with m.at(x + r.uniform(-wobble, wobble) * step * .5, .03 + layer * step * .62, z + r.uniform(-wobble, wobble) * step * .5):
                        draw()
    if kind in ("fruit", "melon"):
        c, size = (r.choice(FRUIT), r.uniform(.036, .046)) if kind == "fruit" else ((.20, .32, .13), .085)
        spread(size * 2.1, lambda: fruit(m, r, size * r.uniform(.92, 1.05), np.multiply(c, r.uniform(.82, 1.15))), kind == "fruit")
    elif kind == "leafy":
        c = r.choice(GREENS)
        spread(.17, lambda: leafy(m, r, r.uniform(.075, .09), np.multiply(c, r.uniform(.85, 1.15))), False)
    elif kind == "roots":
        c = r.choice([(.88, .86, .78), (.85, .42, .14)])
        for i in range(int(2 * a / .052) * 2):
            with m.at(-a + .03 + (i // 2) * .052, .05 + .034 * (i % 2), r.uniform(-.02, .02), basis=turn((1, 0, 0), 90) @ turn((0, 1, 0), r.uniform(0, 360))):
                m.lathe([(.003, -b), (.018, -b * .4), (.026, b * .6), (.014, b * .8)], SOFT, np.multiply(c, r.uniform(.8, 1.05)), 6, caps=False)
                with m.at(0, b * .78, 0):
                    m.lathe([(.016, 0), (.03, .1)], SOFT, tinted(r, GREENS), 5, caps=False)
    elif kind == "fish":
        for i in range(int(2 * b / .085)):
            with m.at(r.uniform(-.02, .02), .035, -b + .05 + i * .085, ry=r.uniform(-5, 5)):
                fish(m, r, min(.42, 2 * a * .95))
    elif kind == "shells":
        spread(.062, lambda: round_sheet(m, [(.034, .0), (.024, .018), (.002, .026)], 5, SOFT, shades(tinted(r, [(.32, .30, .34), (.55, .45, .38)]), (.4, 1, 1.2))), False)
    elif kind == "spice":
        for x in (-a * .52, a * .52):
            for z in (-b * .52, b * .52):
                with m.at(x, .03, z):
                    s, c = min(a, b) * .47, tinted(r, [(.72, .36, .10), (.62, .15, .08), (.78, .62, .20), (.36, .24, .14), (.45, .48, .22)], .9, 1.1)
                    m.lathe([(s * .8, 0), (s, .07), (s * .93, .07)], "steel", 1.1, 11, smooth=False, caps=False)
                    round_sheet(m, [(s * .95, .055), (s * .5, .1), (.004, .135)], 11, SOFT, shades(c, (.7, 1, 1.1)))
    elif kind == "jars":
        spread(.095, lambda: jar(m, r, .12, tinted(r, [(.55, .2, .1), (.6, .5, .2), (.35, .4, .18), (.5, .33, .2)])), False, .05)
    elif kind == "tins":
        c = [tinted(r, GOODS) for _ in range(2)]
        spread(.085, lambda: tin(m, r, .1, r.choice(c)), False, .04)
    elif kind == "bottles":
        spread(.085, lambda: bottle(m, r, r.uniform(.22, .26), (1, .9, .7)), False, .04)
    elif kind == "steamer":
        for z in (-b * .5, b * .5):
            with m.at(0, .03, z):
                steamer(m, r, min(a * .8, .15), r.randrange(2, 4))
    elif kind == "bowls":
        for x in (-a * .5, a * .5):
            for z in (-b * .6, 0, b * .6):
                with m.at(x, .03, z):
                    bowls(m, r, .075, r.randrange(2, 6))
    elif kind == "folded":
        for x in (-a * .5, a * .5):
            for z in (-b * .5, b * .5):
                for i in range(r.randrange(2, 5)):
                    put(m, x, .03 + i * .032, z, (a * .9, .03, b * .88), CLOTH, tinted(r, TARPS + GOODS, .9, 1.3), .012, skip="-y", ry=r.uniform(-4, 4))
    elif kind == "parts":
        # Small machine parts, wheels and boxes of switches.
        def part():
            dice, c = r.random(), tinted(r, [(.5, .52, .55), (.3, .32, .36), (.7, .5, .2), (.25, .4, .35)])
            if dice < .4:
                m.cylinder(r.uniform(.02, .04), r.uniform(.02, .06), "steel", 1.2, 9)
            else:
                put(m, 0, 0, 0, (r.uniform(.04, .08), r.uniform(.02, .05), r.uniform(.04, .08)), SOFT, c, .004, skip="-y", ry=r.uniform(0, 90))
        spread(.085, part)
    else:
        c = [tinted(r, GOODS, 1, 1.3) for _ in range(3)]
        spread(.115, lambda: packet(m, r, (.095, r.uniform(.1, .16), .05), r.choice(c)), False, .05)


def shelf(m, r, w, high, deep=.2):
    """Goods in a row from x = 0 to w, each kind a few times, as shops have them. At most high
    tall. Far away each kind is a plain box."""
    x = .04
    while x < w - .12:
        kind = r.choice(("bottle", "flask", "jar", "tin", "packet", "packet", "carton", "roll", "bowls"))
        tall = min(high, {"bottle": r.uniform(.22, .3), "flask": r.uniform(.18, .26), "jar": .14, "tin": .12, "packet": r.uniform(.14, .28), "carton": r.uniform(.16, .26), "roll": .3, "bowls": .12}[kind])
        wide = {"bottle": tall * .32, "flask": tall * .32, "jar": tall * .72, "tin": tall * .76, "packet": r.uniform(.07, .14), "carton": r.uniform(.2, .34), "roll": .11, "bowls": .18}[kind]
        n = min(1 if kind == "carton" else r.randrange(2, 6), int((w - .04 - x) / wide))
        color = tinted(r, GOODS, .95, 1.25)
        twice = kind in ("jar", "tin") and tall * 2 < high
        if n < 1:
            break
        with m.only("Clutter"):
            for i in range(n):
                if r.random() < .08:
                    continue  # Sold.
                with m.at(x + (i + .5) * wide, 0, deep * r.uniform(.1, .2), ry=r.uniform(-5, 5)):
                    for k in range(2 if twice and r.random() < .7 else 1):
                        with m.at(0, k * tall, 0):
                            if kind in ("bottle", "flask"):
                                bottle(m, r, tall, (1, .85, .6) if kind == "bottle" else color, kind == "bottle")
                            elif kind in ("jar", "tin"):
                                (jar if kind == "jar" else tin)(m, r, tall, color)
                            elif kind == "packet":
                                packet(m, r, (wide * .94, tall, deep * .5), color)
                            elif kind == "carton":
                                carton(m, r, (wide * .95, tall, deep * .7))
                            elif kind == "roll":
                                roll(m, r, .05, tall * r.uniform(.8, 1), tinted(r, TARPS, 1, 1.4))
                            else:
                                bowls(m, r, .08, 3)
        with m.only("Far"):
            put(m, x + n * wide / 2, 0, deep * .15, (n * wide * .95, tall, deep * .5), SOFT, np.multiply(color, .8) if kind != "bottle" else (.12, .11, .10), skip="-y-z")
        x += n * wide + r.uniform(.02, .12)


# --- Soft and crumpled things ---

def bag(m, r, size, color):
    """A full rubbish bag, tied at the top: round below, with creases that run to the knot."""
    sides, phase = 18, [r.uniform(0, 6.28) for _ in range(3)]
    profile = [(.62, 0), (.96, .07), (1.06, .3), (1.02, .55), (.92, .8), (.72, 1.0), (.42, 1.16), (.16, 1.26), (.13, 1.32), (.34, 1.46), (.44, 1.6)]
    crumple = [[r.uniform(-1, 1) for _ in range(sides)] for _ in profile]

    def bend(t, i):
        up = i / (len(profile) - 1)
        lumps = .09 * math.sin(2 * t + phase[0] + i * .5) + .06 * math.sin(3 * t + phase[1] - i * .9)
        creases = math.sin(9 * t + phase[2])
        return 1 + lumps + .055 * crumple[i][round(t / 2 / math.pi * sides) % sides] + creases * .11 * up * up
    round_sheet(m, [(size * a, size * b) for a, b in profile], sides, "rubber", color, bend, back=.5)


def hanging(m, w, long, color, mat="tarp", folds=6.0, deep=.02, r=None, tone=None, parts=18, ragged=.03, back=.6):
    """Cloth that hangs down from y = 0 between -w / 2 and w / 2, with folds that get wider
    towards the hem. It stands at most 2 * deep in front of z = 0."""
    r = r or random.Random(w)
    a, b = r.uniform(0, 6), r.uniform(0, 6)
    rows = []
    for t in (1, .66, .33, 0):
        row = []
        for j in range(parts + 1):
            x = j / parts
            wave = math.sin(x * folds * 6.283 + a + .5 * math.sin(x * 9 + b)) * (.35 + .65 * t)
            row.append(((x - .5) * w, -t * (long + ragged * math.sin(x * 11 + b) + ragged * .5 * math.sin(x * 31 + a)), deep * (1 + wave)))
        rows.append(row)
    sheet(m, rows, mat, (lambda i, j: np.multiply(color, tone(j / parts))) if tone else shades(color, (.78, .9, 1, 1)), back)


def paper_lantern(m, mat, size, sides=14, ribs=6):
    """Paper over hoops: between two of them it bulges out. Bright in the middle, where the
    lamp is. From its foot."""
    profile, tones = [], []
    for i in range(2 * ribs + 1):
        t = i / (2 * ribs)
        wide = .5 + .5 * math.sin(math.pi * (.06 + .88 * t)) ** .62
        profile.append((size * wide * (1.0 if i % 2 else .945), size * 2 * t))
        tones.append((.60 + .36 * math.sin(math.pi * t)) * (1.0 if i % 2 else .62))
    round_sheet(m, profile, sides, mat, [np.full(3, t) for t in tones])
