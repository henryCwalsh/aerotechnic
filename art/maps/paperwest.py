"""The map Paper West: a western town that somebody folded from paper and cardboard. Notebook
pages, sticky notes for crates, pencils for posts, and a ruler for a bridge. The drawings come
from paper_art.py, after the pictures in the project's folder.
"""
from stage import *
import paper_art

GRAIN = {"grain": "world/atmosphere/grain.png"}


def art(name, **more):
    material("paper_" + name, "paper", {**GRAIN, "art": f"models/maps/textures/paper_{name}.png"}, drawn=True, **more)


paper_art.draw_all()
material("paper_kraft", "paper", GRAIN, base="#c79a68", creases=1.0)
material("paper_card", "paper", GRAIN, base="#a97a4c", creases=0.7)
material("paper_ground", "paper", GRAIN, base="#dcc08c", line_color="#a97f48", ruled=(1.0, 1.0), creases=1.1)
material("paper_lined", "paper", GRAIN, base="#f1ead8", line_color="#86a9d6", ruled=(0.0, 0.4), creases=1.0)
material("paper_graph", "paper", GRAIN, base="#efe9d8", line_color="#96c4b2", ruled=(0.5, 0.5), creases=1.0)
for one, color in (("pink", "#e86f9b"), ("yellow", "#f0c33c"), ("blue", "#5fa6c9"), ("green", "#8fc75a"), ("orange", "#ee8d3f")):
    material("note_" + one, "paper", GRAIN, base=color, sheets=0.35, creases=0.4)
material("pencil", "plain", GRAIN, base="#eeb02e", high="#eeb02e", cloudy=0.04, rough=0.45)
material("pencil_wood", "plain", GRAIN, base="#e0b583", high="#e0b583", cloudy=0.1, rough=0.8)
material("pencil_lead", "plain", GRAIN, base="#33323a", high="#33323a", rough=0.4)
material("pencil_rubber", "plain", GRAIN, base="#e58a92", high="#e58a92", rough=0.7)
material("ruler", "paper", GRAIN, base="#e9cf8e", line_color="#5d4423", ruled=(0.0, 0.5), creases=0.0)
for one in ("saloon", "bank", "jail", "hotel", "horizon", "wanted"):
    art(one, creases=0.8)
for one in ("cactus", "cloud", "sun"):
    art(one, creases=0.6, cut_out=True, thin=0.35)
mood("paperwest", exposure=1.0, zenith="#4f9cc0", horizon="#f8cd86", below="#c79a5e", haze=0.42, clouds=0.0, cloud_color="#fff2dd", sun_glow="#ffc46e", sun_glow_strength=0.55,
     sun_side=-74.0, sun_height=33.0, sun_color="#ffdca6", sun_energy=1.9, sky_light=0.85, fog=0.08, fog_color="#f4cf94", lamp_color="#ffd89a", lamp_energy=5.0, lamp_bars=False,
     shadow_tint="#85798a", bright_tint="#8a8070", saturation=1.08, motes=70, mote_color="#fff0cc", ambience="dry_evening", ambience_volume=-20.0)

NOTES = ["note_pink", "note_yellow", "note_blue", "note_green", "note_orange"]
k = Stage("PaperWest", swap={"note_pink": "note_blue", "note_blue": "note_pink"}, sounds=dict.fromkeys(("paper_card", "paper_kraft", "ruler"), "Color(0.72, 0.62, 0.48, 1)"))
K, C, G, L, Q = "paper_kraft", "paper_card", "paper_ground", "paper_lined", "paper_graph"
X, Z, TOP = 24.0, 30.0, 12.0
k.shell(X, Z, TOP, K, floor=G)


def facade(p, ry, wide, high, mat, holes=(), y0=0.0, out=0.005):
    """A drawing on a wall, with holes (x0, x1, y0, y1) for doors. p is the middle of its foot."""
    xs = sorted({0.0, wide, *(v for h in holes for v in h[:2])})
    ys = sorted({0.0, high, *(v for h in holes for v in h[2:])})

    def draw(m):
        with m.at(*p, ry=ry):
            for a, b in zip(xs, xs[1:]):
                for c, d in zip(ys, ys[1:]):
                    if any(h[0] <= a and b <= h[1] and h[2] <= c and d <= h[3] for h in holes):
                        continue
                    m.quad((a - wide / 2, c, out), (b - wide / 2, c, out), (b - wide / 2, d, out), (a - wide / 2, d, out), mat,
                           uvs=[(a / wide, 1 - c / high), (b / wide, 1 - c / high), (b / wide, 1 - d / high), (a / wide, 1 - d / high)])
    k.look(draw)


# The horizon is painted on the walls of the box that the town stands in.
def horizon(m):
    def strip(a, b, u0, u1):
        m.quad((a[0], 0, a[1]), (b[0], 0, b[1]), (b[0], TOP, b[1]), (a[0], TOP, a[1]), "paper_horizon", uvs=[(u0, 1), (u1, 1), (u1, 0), (u0, 0)])
    e = .006
    strip((X - e, Z), (X - e, -Z), 0, 2 * Z / 32)
    strip((X, Z - e), (-X, Z - e), 0, 1.5)
k.look(horizon)


def note(x, z, size=1.6, high=1.3, mat="note_pink", ry=0.0, y=0.0):
    """A pad of sticky notes, with the top one coming off."""
    k.box(x - size / 2, x + size / 2, y, y + high, z - size / 2, z + size / 2, mat, ry=ry, bevel=0.0)

    def curl(m):
        with m.at(x, y + high, z, ry=ry):
            s = size / 2
            points = [(-s, .004), (s * .2, .03), (s * .7, .10), (s * 1.02, .26)]
            for (a, h), (b, i) in zip(points, points[1:]):
                m.quad((a, h, s), (b, i, s), (b, i, -s), (a, h, -s), mat, 1.0)
    k.look(curl)


def pencil(x, z, y0, y1, r=0.32, once=False, point_up=False):
    def draw(m):
        h = y1 - y0
        m.cylinder(r, h, "pencil", 1.0, 6, smooth=False)
        m.lathe([(r * 1.01, h * .9), (r * 1.01, h * .97)], "pencil_lead", 1, 6, smooth=False, caps=False)
    k.column(x, z, r, y0, y1, "pencil", 6, once=once, draw=draw)


# --- The saloon: two floors. Its front stands at x = 9, and a balcony hangs over the street ---
k.wall((9.2, 17), (9.2, 3), 4.0, 0.4, C, [(7, 3.0, 2.95, "flat")])
k.wall((9.2, 17), (9.2, 3), 9.0, 0.4, C, [(7, 3.0, 6.5, "flat")], y0=4.0)
facade((9.0, 0, 10), -90, 14, 9, "paper_saloon", [(5.5, 8.5, 0, 2.95), (5.5, 8.5, 4.0, 6.5)])
k.wall((9.4, 3.2), (X, 3.2), 4.0, 0.4, C, [(9, 2.6, 2.9, "flat")])
k.wall((9.4, 16.8), (X, 16.8), 4.0, 0.4, C, [(4.2, 2.6, 2.9, "flat")])
k.box(9.4, 19.6, 3.6, 4.0, 3.4, 16.6, K, top=L)
k.box(19.6, X, 3.6, 4.0, 3.4, 5.6, K, top=L, skip="+x")
k.ramp(21.8, 0, 10.6, 4.4, 4.0, 10.0, C, steps=.25)
k.box(6.4, 9.0, 3.7, 4.0, 4.0, 16.0, K, top="ruler")
for z in (4.4, 15.6):
    pencil(6.8, z, 0, 3.7, 0.24)
for a, b in ((4.0, 8.0), (12.0, 16.0)):
    k.box(6.4, 6.55, 4.0, 4.95, a, b, C)
# The bar, and things on the upper floor.
k.box(12.6, 13.6, 0, 1.15, 6.0, 13.0, C, top="paper_lined")
k.box(13.5, 16.5, 4.0, 5.2, 7.2, 7.6, L)
note(16.4, 13.0, 1.5, 1.3, "note_green", 20, 4.0)
k.box(9.4, X, 4.0, 5.0, 3.0, 3.4, C)

# --- The bank: one large hall with a walkable roof ---
k.wall((-10.2, 4.0), (-10.2, 16.0), 5.0, 0.4, K, [(6, 3.2, 3.6, "flat")])
k.wall((-10.2, 4.0), (-10.2, 16.0), 7.5, 0.4, K, y0=5.0)
facade((-10.0, 0, 10.0), 90, 12, 7.5, "paper_bank", [(4.4, 7.6, 0, 3.6)])
k.wall((-X, 4.2), (-10.4, 4.2), 5.0, 0.4, Q, [(4.0, 2.6, 2.9, "flat")])
k.wall((-X, 15.8), (-10.4, 15.8), 5.0, 0.4, Q, [(9.6, 2.6, 2.9, "flat")])
k.box(-X, -10.4, 4.6, 5.0, 4.4, 15.6, K, top=Q, skip="-x")
pencil(-17.0, 7.6, 0, 4.6)
pencil(-17.0, 12.4, 0, 4.6)
k.box(-X, -21.2, 0, 1.4, 8.4, 11.6, "note_yellow", skip="-x")
# A ruler leans on the roof.
k.ramp(-21.0, 0, 21.0, 2.6, 5.0, 10.4, "ruler", side=C)
note(-13.2, 10.0, 1.6, 1.3, "note_orange", 12, 5.0)

# --- The middle: a page on four pencils, with a ruler up to it from both ends ---
for x in (-3.4, 3.4):
    for z in (-3.4, 3.4):
        pencil(x, z, 0, 5.6 if x * z > 0 else 4.4, 0.34, once=True)
k.box(-3.8, 3.8, 3.0, 3.3, -3.8, 3.8, K, top=L, once=True)
k.ramp(-1.9, 0, 8.3, 2.4, 3.3, 9.0, "ruler", side=C)
k.box(1.2, 1.5, 3.3, 4.3, -1.6, 1.6, "note_yellow")

# --- Red's end: the jail, and the hotel's front next to it ---
k.box(-6, 6, 0, 6.0, 27.0, Z, K, skip="+z")
facade((0, 0, 27.0), 180, 12, 6, "paper_jail")
k.box(13, 23, 0, 9.0, 26.6, Z, C, skip="+z")
facade((18, 0, 26.6), 180, 10, 9, "paper_hotel")
k.box(-2.2, 2.2, 0, .4, 22.8, 26.0, C, top=L)
# Cover along the street: pads, and a book that stands open.
note(-5.6, 20.6, 1.9, 1.4, "note_pink", 14)
note(-5.2, 20.9, 1.3, 0.9, "note_yellow", 32, 1.4)
note(5.4, 21.4, 1.7, 1.3, "note_green", -9)
note(3.9, 12.6, 1.6, 1.3, "note_orange", 24)
note(-6.9, 6.2, 1.5, 2.2, "note_blue", -12)
note(9.4, 22.4, 1.8, 1.5, "note_yellow", 38)
note(-13.6, 21.0, 2.0, 1.4, "note_green", 8)
note(-13.2, 2.0, 1.4, 1.2, "note_pink", -20)
k.wall((-9.6, 19.2), (-7.6, 17.0), 3.4, 0.18, L)
k.wall((-7.6, 17.0), (-5.2, 17.6), 3.4, 0.18, L)
# Curled sheets to run up.
k.launch_ramp(20.0, 22.6, 90, "note_blue", 3.0, 3.0)

# Cut-outs. Each stands on a fold of paper, and only its stem is solid.
def cactus(x, z, ry, high=3.0):
    k.box(x - .28, x + .28, 0, high * .88, z - .05, z + .05, "paper_card", ry=ry, look=False)

    def draw(m):
        w = high * .75 / 2
        with m.at(x, 0, z, ry=ry):
            for side in (1, -1):
                m.quad((-w, 0, .05 * side), (w, 0, .05 * side), (w, high, .05 * side), (-w, high, .05 * side), "paper_cactus", uvs=[(0, 1), (1, 1), (1, 0), (0, 0)], flip=side < 0)
            m.face([(-.5, .006, -.4), (-.5, .006, .4), (.5, .006, .4), (.5, .006, -.4)], "paper_lined")
    k.look(draw)
cactus(8.0, 19.0, 15)
cactus(-11.6, 24.6, -30, 3.6)
cactus(6.6, 1.4, -70, 2.6)


def poster(p, ry):
    def draw(m):
        with m.at(*p, ry=ry):
            m.quad((-.6, 0, .012), (.6, .05, .03), (.62, 1.68, .02), (-.58, 1.65, .012), "paper_wanted", uvs=[(0, 1), (1, 1), (1, 0), (0, 0)])
    k.look(draw)
poster((-14.0, 1.3, 16.0), 0)
poster((-9.995, 1.2, 5.0), 90)
poster((14.6, 1.2, 17.0), 0)


# Above it all: clouds and a sun on strings. Much too high to touch.
def hung(x, y, z, wide, high, name, ry):
    def draw(m):
        with m.at(x, y, z, ry=ry):
            for side in (1, -1):
                m.quad((-wide / 2, 0, 0), (wide / 2, 0, 0), (wide / 2, high, 0), (-wide / 2, high, 0), name, uvs=[(0, 1), (1, 1), (1, 0), (0, 0)], flip=side < 0) if side > 0 else None
            for dx in (-.25, .25):
                m.beam((dx * wide, high * .8, 0), (dx * wide, 40, 0), .03, .03, "pencil_lead")
    return draw
for x, y, z, w, ry in ((-8, 21, 20, 11, 20), (14, 24, 8, 13, -35), (-26, 19, 30, 14, 60), (30, 17, 26, 15, -60), (2, 26, 34, 15, 8)):
    k.look(hung(x, y, z, w, w * .52, "paper_cloud", ry))
k.look(hung(-34, 19, 6, 13, 13, "paper_sun", 90), once=True)
# Two erasers hang there for the grapple.
for x, y, z in ((-9.0, 13.5, 4.0), (12.0, 15.0, 22.0)):
    k.box(x - 1.2, x + 1.2, y, y + 1.0, z - .7, z + .7, "pencil_rubber", bevel=.12)
    k.look(lambda m: m.beam((x, y + 1, z), (x, 40, z), .03, .03, "pencil_lead"))

k.write(start=(0, .4, 21.6), spawns=[(-20, 0, 28), (10, 0, 27.6), (-9, 0, 27), (21.6, 0, 18.6), (16, 0, 9), (-15, 0, 13.6), (12, 4.0, 14.6), (-20, 5.0, 8)],
        home=[(-9, 0, 25), (10, 0, 27.6), (-7.6, 0, 28.4), (7.6, 0, 25.4)], hills=[(0, 3.3, 0), (-16, 5.0, 10), (0, 0, 15), (16, 5.0, -10), (0, 0, -15)],
        flag=(0, .4, 24.0), half=(X + 1, Z + 1), targets=[((1, .01, 12), 1, ""), ((0, .01, 8), 1, "strafes = true\n"), ((-2, 3.31, 0), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
