"""What lies beyond the walls of Inkwash, as one long scroll in ink: inkwash.py runs this.

Nobody ever walks here, so there are no solids. Four rings of painted mountains stand one
behind the other and get paler with distance. Each side has a landmark of its own:
    north (-Z)  the castle on its hill, and the white mountain far behind it
    south (+Z)  a pagoda of five storeys, and a smaller one further away
    west  (-X)  a crag with the waterfall that feeds the stream, and the red sun
    east  (+X)  the great gate in the lake that the stream runs to
The pictures are drawn by ink_art.py. The looks: ink_mist for what is painted, ink_far for
what is built. Both fade into the colour of the sky, so that no layer has a lower edge.
"""
from stage import *

GRAIN = {"grain": "world/atmosphere/grain.png"}
SUN_SIDE = -80.0
# The camera of a player sees 500 m, also from the far corner of the garden.
EDGE = 425.0
ROOF, WALL, RED, STONE, LINE, GROUND = "ink_far_roof", "ink_far_wall", "ink_far_red", "ink_far_stone", "ink_far_line", "ink_far_ground"


def painted(name, picture, order, **values):
    """A painted layer. Those with a lower order are drawn first, since they lie behind."""
    material(name, "ink_mist", {**GRAIN, "art": f"models/maps/textures/ink_{picture}.png"}, **values)
    path = os.path.join(ROOT, "models", "maps", "materials", name + ".tres")
    text = open(path).read().replace("shader = ExtResource", f"render_priority = {order}\nshader = ExtResource", 1)
    open(path, "w", newline="\n").write(text)


def materials():
    painted("ink_sun", "sun", -20, ink="#d8452f", strength=0.95, fibres=(3.0, 3.0))
    painted("ink_fuji", "fuji", -19, ink="#4a5364", strength=0.75)
    painted("ink_range_far", "range_far", -18, ink="#5b6474", strength=0.85)
    painted("ink_range_wide", "range_wide", -17, ink="#465062", strength=0.95)
    painted("ink_range_middle", "range_middle", -16, ink="#343c4c", strength=1.0)
    painted("ink_range_near", "range_near", -15, ink="#262c39", strength=1.0)
    painted("ink_crag", "crag", -14, ink="#272d3a", strength=1.0, fibres=(6.0, 4.0))
    painted("ink_knoll", "knoll", -13, ink="#232936", strength=1.0, fibres=(6.0, 2.0))
    painted("ink_pines", "pines", -12, ink="#15181f", strength=1.0, fibres=(5.0, 2.0))
    material(ROOF, "ink_far", GRAIN, paper="#686b76", wash="#5a5d68", tiles=1.1)
    material(WALL, "ink_far", GRAIN, paper="#f6f0e0", wash="#8a8d96", stain=0.08)
    material(RED, "ink_far", GRAIN, paper="#cf3f2c", wash="#8a3038", stain=0.15)
    material(STONE, "ink_far", GRAIN, paper="#a5a29b", wash="#5c606c", stain=0.45)
    material(LINE, "ink_far", GRAIN, paper="#1c1e26", wash="#ffffff", stain=0.0)
    material(GROUND, "ink_far", GRAIN, paper="#d9d2c0", wash="#8f929a", stain=0.4, clear=75.0, mist_height=(1.0, 6.0))
    material("ink_birds", "ink_birds", middle=(-70.0, 52.0, -70.0))
    material("ink_far_fall", "ink_river", GRAIN, pale="#f4f1e8", deep="#b4bcc6", ink="#6c7686", speed=7.0, far=True, stroke=(0.022, 0.22), foamy=0.9)


def build():
    materials()
    m = Model((4000.0, 4000.0))
    rng = np.random.default_rng(17)

    def ring(mat, r, rows=72):
        """The picture goes around twice, from north over east."""
        high = math.pi * r * 640 / 4096
        for i in range(rows):
            a, b = (2 * math.pi * j / rows for j in (i, i + 1))
            p, q = ((r * math.sin(t), -r * math.cos(t)) for t in (a, b))
            u, v = i / rows * 2, (i + 1) / rows * 2
            m.face([(p[0], -.5, p[1]), (q[0], -.5, q[1]), (q[0], high, q[1]), (p[0], high, p[1])], mat, uvs=[(u, 1), (v, 1), (v, 0), (u, 0)])

    def card(mat, x, z, wide, low, high, u0=0.0, u1=1.0, shade=1.0):
        """Upright, facing the garden. u0 is on its left."""
        side = unit(vec(-z, 0, x)) * wide / 2
        a, b = vec(x, low, z) - side, vec(x, low, z) + side
        m.face([a, b, b + UP * (high - low), a + UP * (high - low)], mat, shade, uvs=[(u0, 1), (u1, 1), (u1, 0), (u0, 0)])

    def line(a, b, wide=.3, mat=LINE, shade=1.0):
        """A stroke that shows its broad side to the garden."""
        a, b = (m.origin + m.matrix @ np.asarray(p, float) for p in (a, b))
        eye = unit(vec(0, 6, 0) - (a + b) / 2)
        across = unit(np.cross(b - a, eye)) * wide / 2
        old = m.matrix, m.origin
        m.matrix, m.origin = np.eye(3), np.zeros(3)
        m.face([a - across + eye * .2, b - across + eye * .2, b + across + eye * .2, a + across + eye * .2], mat, shade)
        m.matrix, m.origin = old

    def roof(w, d, y, rise, out, ridge=None, top=0.0, lift=.9, stroke=.3):
        """Four sides that hang through, with corners that turn up. ridge: half the length of
        the flat line on top, or with top the half size of what stands on it."""
        ridge = max(0.0, w - d) if ridge is None else ridge
        rows, cols = 5, 8

        def at(s, side, t):
            """s from -1 to 1 along the eaves, t from 0 at the eaves to 1."""
            a, b = (w + out, d + out) if side % 2 == 0 else (d + out, w + out)
            a1, b1 = (ridge + top, top) if side % 2 == 0 else (top, ridge + top)
            along, away = a + (a1 - a) * t, b + (b1 - b) * t
            h = y + rise * t ** 1.45 + lift * abs(s) ** 3.5 * (1 - t) ** 2
            return yaw(90 * side) @ vec(s * along, h, away)
        for side in range(4):
            for i in range(cols):
                for j in range(rows):
                    s0, s1, t0, t1 = -1 + 2 * i / cols, -1 + 2 * (i + 1) / cols, j / rows, (j + 1) / rows
                    span = (w if side % 2 == 0 else d) + out
                    m.face([at(s0, side, t0), at(s1, side, t0), at(s1, side, t1), at(s0, side, t1)], ROOF, uvs=[(s0 * span, t0), (s1 * span, t0), (s1 * span, t1), (s0 * span, t1)])
                s0, s1 = -1 + 2 * i / cols, -1 + 2 * (i + 1) / cols
                line(at(s0, side, 0) - UP * .2, at(s1, side, 0) - UP * .2, stroke * 1.5)
                # The dark underside.
                in0, in1 = (at(s, side, .0) * (.72, 1, .72) for s in (s0, s1))
                in0[1] = in1[1] = y - .1
                m.face([at(s0, side, 0) - UP * .3, in0, in1, at(s1, side, 0) - UP * .3], LINE, 1.0)
            for j in range(rows):
                line(at(1, side, j / rows), at(1, side, (j + 1) / rows), stroke * 1.3)
        if ridge:
            line((-ridge - top - .5, y + rise + .15, 0), (ridge + top + .5, y + rise + .15, 0), stroke * 2.4)

    def block(w, d, y, high, mat, posts=0, windows=0, stroke=.22):
        """Half sizes. Lines along its edges, and posts or a row of windows on each side."""
        with m.at(0, y, 0):
            m.box((2 * w, high, 2 * d), mat, skip="-y+y")
        for side in range(4):
            a, b = (w, d) if side % 2 == 0 else (d, w)
            with m.at(0, y, 0, ry=90 * side):
                line((a, 0, b), (a, high, b), stroke * 1.4)
                line((-a, high * .12, b), (a, high * .12, b), stroke)
                line((-a, high * .9, b), (a, high * .9, b), stroke)
                for i in range(posts):
                    x = -a + 2 * a * (i + .5) / posts
                    line((x, 0, b), (x, high, b), stroke * 2.2, RED)
                for i in range(windows):
                    x = -a + 2 * a * (i + 1) / (windows + 1)
                    m.face([(x - .5, high * .34, b + .06), (x + .5, high * .34, b + .06), (x + .5, high * .74, b + .06), (x - .5, high * .74, b + .06)], LINE, 1.0)

    def gable(a, y, b, wide, high):
        """A small pointed front on a roof, at the side +Z."""
        p = [(-wide, y, b), (wide, y, b), (0, y + high, b)]
        m.face(p, WALL)
        for s in (-1, 1):
            m.face([(s * (wide + .7), y - .5, b + .6), (0, y + high + .3, b + .6), (0, y + high + .3, a), (s * (wide + .7), y - .5, a)], ROOF, uvs=[(0, 0), (0, 1), (b - a, 1), (b - a, 0)])
            line((s * (wide + .8), y - .5, b + .7), (0, y + high + .4, b + .7), .55)
        line((0, y + high * .2, b + .1), (0, y + high * .7, b + .1), .7)

    # --- The ground, up to the last mountains ---
    rings = [0, 6, 16, 32, 55, 90, 140, 210, 300, EDGE - 30]
    spots = []
    for far in rings:
        row = []
        for i in range(64):
            t = 2 * math.pi * i / 64
            s, c = math.sin(t), -math.cos(t)
            near = min(21.6 / max(1e-9, abs(s)), 28.6 / max(1e-9, abs(c)))
            row.append(vec(s * (near + far), -.3, c * (near + far)))
        spots.append(row)
    for a, b in zip(spots, spots[1:]):
        for i in range(64):
            j = (i + 1) % 64
            m.face([a[i], b[i], b[j], a[j]], GROUND)

    # --- Painted, from far to near ---
    side = math.radians(SUN_SIDE)
    at = vec(math.sin(side), 0, -math.cos(side)) * (EDGE + 4)
    card("ink_sun", at[0], at[2], 92, 96, 188)
    t = math.radians(33)
    card("ink_fuji", 416 * math.sin(t), -416 * math.cos(t), 430, 0, 168)
    for mat, r in (("ink_range_far", 400.0), ("ink_range_wide", 300.0), ("ink_range_middle", 215.0), ("ink_range_near", 145.0)):
        ring(mat, r)

    # --- West: the crag, and the water that falls through its gap ---
    away = unit(vec(-100, 0, 34))
    foot = away * 112
    card("ink_crag", foot[0], foot[2], 108, -2, 70)
    right = unit(vec(-foot[2], 0, foot[0]))
    path = [(-2.7, 38.6, .5), (-2.9, 36.5, 1.1), (-2.6, 28, 1.5), (-3.4, 26.5, 2.2), (-3.2, 14, 2.6), (-3.6, 4, 3.6), (-3.6, -1, 4)]
    run = 0.0
    spot = lambda x, y, near: foot * (1 - near / 112) + right * x + UP * y
    for (x0, y0, w0), (x1, y1, w1) in zip(path, path[1:]):
        for k in range(4):
            e0, e1 = -1 + k / 2, -1 + (k + 1) / 2
            pts = [spot(x1 + e0 * w1, y1, 1.5), spot(x1 + e1 * w1, y1, 1.5), spot(x0 + e1 * w0, y0, 1.5), spot(x0 + e0 * w0, y0, 1.5)]
            m.face(pts, "ink_far_fall", [(.62,) * 3] * 2 + [(.3,) * 3] * 2, uvs=[(run + y0 - y1, e0 * w1), (run + y0 - y1, e1 * w1), (run, e1 * w0), (run, e0 * w0)])
        run += y0 - y1

    # --- North: the castle ---
    with m.at(15, 13, -112, ry=-9):
        for i, (r0, r1, y0, y1) in enumerate(((19.5, 17.4, -14, 0), (17.4, 16.2, 0, 7))):
            for s in range(4):
                with m.at(ry=90 * s):
                    m.face([(-r0, y0, r0 * .9 if s % 2 == 0 else r0), (r0, y0, r0 * .9 if s % 2 == 0 else r0), (r1, y1, r1 * .9 if s % 2 == 0 else r1), (-r1, y1, r1 * .9 if s % 2 == 0 else r1)], STONE)
        y = 7.0
        for w, d, high, rise, count in ((14.2, 12.6, 6.0, 3.4, 9), (11.6, 10.2, 4.8, 3.0, 7), (9.2, 8.0, 4.6, 2.8, 6), (7.0, 6.0, 4.4, 2.6, 4), (5.0, 4.2, 4.2, 4.2, 3)):
            block(w, d, y, high, WALL, windows=count)
            last = w == 5.0
            roof(w, d, y + high, rise, 2.6, ridge=3.4 if last else max(0, w - d), top=0 if last else d - 2.3, stroke=.32, lift=1.3)
            if w in (11.6, 7.0):
                gable(d - 3, y + high + .7, d + 1.5, w * .42, w * .42)
            if w == 9.2:
                for s in (-1, 1):
                    with m.at(s * 4.6, 0, 0):
                        gable(d - 3, y + high + .6, d + 1.3, 2.6, 2.6)
            y += high + rise * .62
        for s in (-1, 1):  # The two fish on its ridge.
            m.tube([(s * 3.7, y + 1.6, 0), (s * 4.1, y + 2.6, 0), (s * 3.7, y + 3.5, 0)], .28, LINE, 1, 5)
        for x, z, h in ((-25, 6, 5), (24, 8, 4.5)):  # Towers on the corners of the yard.
            with m.at(x, -6, z):
                block(4.6, 4, 0, h + 4, WALL, windows=3)
                roof(4.6, 4, h + 4, 3.2, 1.8)
        for x0, x1 in ((-20, -15), (15, 19)):
            with m.at((x0 + x1) / 2, -6, 7):
                block((x1 - x0) / 2, .8, 0, 6, WALL)
                roof((x1 - x0) / 2, .8, 6, 1.2, .9, lift=0)
    card("ink_knoll", 13, -93, 112, -3, 33)

    def pagoda(x, z, y, size, storeys, ry):
        with m.at(x, y, z, ry=ry, scale=size):
            m.box((15, 2, 15), STONE)
            y, w = 2.0, 5.4
            for i in range(storeys):
                block(w, w, y, 4.2, WALL, posts=4)
                last = i == storeys - 1
                roof(w, w, y + 4.2, 3.4 if last else 2.2, 3.2, ridge=0, top=.5 if last else w - .9, lift=1.1)
                with m.at(0, y + 3.9, 0):
                    m.box((2 * w + 1.6, .5, 2 * w + 1.6), RED)
                y += 4.2 + (3.4 if last else 1.45)
                w -= .45
            m.tube([(0, y - .3, 0), (0, y + 9, 0)], .2, LINE, 1, 6)
            for i in range(6):
                with m.at(0, y + 1.4 + i * .9, 0):
                    m.cylinder(1.0 - i * .09, .28, LINE, 1, 10)
    # --- South: two pagodas ---
    pagoda(-20, 88, 11, 1.12, 5, 24)
    card("ink_knoll", -18, 74, 76, -3, 21)
    pagoda(46, 122, 16, .9, 3, -14)

    # --- East: the great gate in the lake ---
    with m.at(88, 0, 4, ry=-90):
        for s in (-1, 1):
            m.tube([(s * 13.6, -1, 0), (s * 12.4, 31, 0)], 1.5, RED, 1, 10)
            with m.at(s * 13.6, -1, 0):
                m.cylinder(2.1, 4, LINE, 1, 10)
            for z in (-5, 5):  # Smaller legs before and behind.
                m.tube([(s * 13.5, -1, z), (s * 13.2, 15, z)], .8, RED, .9, 8)
            m.beam((s * 13.3, 12, -6), (s * 13.3, 12, 6), .7, 1.2, RED, .9)
            line((s * 14.9, 3, 0), (s * 13.8, 30, 0), .3)
        with m.at(0, 23, 0):
            m.box((33, 2.0, 1.4), RED)
        with m.at(0, 25, 0):
            m.box((2.4, 5.5, 1.0), RED)
        for low, high, half, mat in ((30.2, 32.6, 17.6, RED), (32.6, 34.2, 19.2, LINE)):
            for i in range(12):
                x0, x1 = -half + half * i / 6, -half + half * (i + 1) / 6
                up = lambda x: 2.6 * abs(x / half) ** 2.6
                wide = 1.3 if mat == RED else 2.0
                for z in (-wide, wide):
                    m.face([(x0, low + up(x0), z), (x1, low + up(x1), z), (x1, high + up(x1), z), (x0, high + up(x0), z)], mat)
                m.face([(x0, low + up(x0), -wide), (x1, low + up(x1), -wide), (x1, low + up(x1), wide), (x0, low + up(x0), wide)], mat, .7)

    # --- Near: roofs of the town around, and old pines over the walls ---
    for x, z, w, d, high, ry in ((-13, -42, 8, 5, 6.6, 0), (7, -46, 6, 4.4, 8.2, 8), (35, -19, 7, 5, 6.8, 90), (38, 21, 7.4, 5, 7.4, 86), (-35, -16, 7.4, 5, 7.0, 90),
                                 (-38, 6, 6, 4.4, 6.4, 94), (14, 43, 8, 5, 6.8, 0), (-9, 47, 6.4, 4.4, 7.6, -6), (29, -40, 5.4, 4.4, 8.6, 45), (-31, 38, 5.6, 4.4, 8.0, 45)):
        with m.at(x, -.3, z, ry=ry):
            block(w, d, 0, high, WALL, posts=5, stroke=.14)
            roof(w, d, high, 3.6, 1.9, ridge=w * .62, lift=.8, stroke=.17)
    trees = []
    for x, z, high in ((-27, -12, 13), (-30, -24, 17), (-19, -38, 15), (-4, -37, 12), (16, -37, 16), (24, -35, 13), (32, -7, 15), (29, 8, 12), (31, 30, 17), (25, 37, 14), (3, 37, 13),
                       (-19, 38, 17), (-26, 33, 13), (-29, 22, 15), (-32, 15, 12), (-45, -30, 18), (45, -32, 19), (46, 38, 20), (-46, 40, 18), (48, 11, 14), (-50, -6, 14), (22, 60, 17), (-4, 62, 16), (-24, -62, 18), (34, -60, 17),
                       (-60, -44, 19), (62, -24, 17), (60, 52, 20), (-56, 56, 19)):
        trees.append((math.hypot(x, z), x, z, high * rng.uniform(.92, 1.08), int(rng.integers(3)), bool(rng.integers(2))))
    for d, x, z, high, which, turned in sorted(trees, reverse=True):
        u0, u1 = which / 3 + .002, (which + 1) / 3 - .002
        card("ink_pines", x, z, high, -.6, high - .6, *((u1, u0) if turned else (u0, u1)), shade=1.0 if d < 45 else .8 if d < 65 else .62)

    for i in range(13):  # Birds: two wings each.
        x, y, z = vec(-70, 52, -70) + rng.normal(size=3) * (15, 6, 15)
        a, size, n = rng.uniform(0, 2 * math.pi), rng.uniform(1.3, 2.2), i / 13
        out, go = vec(math.cos(a), 0, math.sin(a)) * size, vec(-math.sin(a), 0, math.cos(a)) * size
        for s in (-1, 1):
            m.face([(x, y, z) + go * .3, (x, y, z) - go * .2, (x, y, z) + s * out - go * .25], "ink_birds", uvs=[(0, n), (0, n), (size, n)])
    m.save("inkwash_skyline")
