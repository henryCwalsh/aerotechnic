"""The map Brutal: models/maps/brutal.glb, world/brutal.tscn and world/brutal_targets.tscn.

Two round towers stand beside the middle, with a closed bridge between them, high up. A
spiral ramp leads to all of their floors. From the tower on the left (seen from red's ring)
a concrete ridge to surf on leads to the ring, along a lane with a sloping outer wall. From
the one on the right a steel walkway leads to a curved ramp and a wall to run along, and a
high one to the stacked blocks. Everything is described for the red end (+Z).
"""
import map_textures
from concrete import *
from brutal_parts import *

m = Concrete((33.0, 29.0))
m.rich = True
k = Works("Brutal", m, {"paint_red": "paint_blue", "glow_red": "glow_blue"})
span, block, thing, look = k.span, k.block, k.thing, k.look

X, Z, TOP = 30, 54, 13
HOOP = (0, 11.6, 37)
DECK, HIGH, ROOF = 3.9, 8.1, 12.6
FRONT, BACK = 32.8, 41.2
BOARD, PANEL, RAW, DARK = "board_concrete", "panel_concrete", "raw_concrete", "dark_concrete"


def bracket(m, y0, y1, out, wide, thick=0.7, mat=RAW, tint=1.0):
    """A slanting strut out of a wall, along +X, under something at the height y1."""
    m.prism([(-0.1, y0), (0, y0), (out, y1), (out - thick, y1), (0, y0 + thick), (-0.1, y0 + thick)], -wide / 2, wide / 2, mat, tint)


def post(group, name, x, z, y0, y1, size=0.8, mat=RAW, **more):
    s = size / 2
    block(group, name, x - s, x + s, y0, y1, z - s, z + s, mat, grid=None, skip="+y-y", **more)

    def marks(m):
        for ry in (0, 90, 180, 270):
            with m.at(x, y0, z, ry=ry):
                m.quad((-s + EDGE, 0, s + .004), (s - EDGE, 0, s + .004), (s - EDGE, .22, s + .004), (-s + EDGE, .22, s + .004), DARK, 0.85)
                if size > 0.7 and y1 - y0 > 2:
                    m.quad((-s + EDGE, 1.5, s + .004), (s - EDGE, 1.5, s + .004), (s - EDGE, 1.62, s + .004), (-s + EDGE, 1.62, s + .004), "paint_red", 0.95)
                    with m.at(0, 1.74, s):
                        digits(m, 40 + int(abs(x) * 3 + z) % 50, 0.28, "paint_red")
        if size < .7:
            return
        r = dice(m, f"post{x}{z}")
        with m.at(x, y0, z, ry=r.choice((0, 90, 180, 270))), m.at(0, 0, s):
            conduit(m, [(s * .62, 1.25), (s * .62, y1 - y0)], boxes=(0,))
        with m.at(x, y0, z, ry=r.choice((0, 90, 180, 270))), m.at(0, 0, s):
            spall(m, r.uniform(-.3, .3) * s, r.uniform(.45, 1.1), r.uniform(.16, .3), r.uniform(.25, .5), r.choice((1, 2)))
        for ry in (0, 90, 180, 270):
            with m.at(x, y0, z, ry=ry):
                tuft(m, r.uniform(-.8, .8) * s, s + .03, r.uniform(.06, .13))
    look(marks)


def deck(group, name, x0, x1, z0, z1, y=DECK, thick=0.4, **more):
    """A cast floor on posts, with a painted edge and beams below."""
    block(group, name, x0, x1, y - thick, y, z0, z1, RAW, top="paving", top_grid=(4, 4), bottom=BOARD, grid=(2.5, 0), **more)


# --- Shell ---

def floor():
    k.add("Shell", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))
    # Two shafts under bars, to look down into: (x0, x1, z0, z1).
    shafts = [(-17.2, -14.4, 31.9, 34.0), (23.0, 25.4, 40.4, 47.6)]

    def draw(m):
        up = turn((1, 0, 0), -90)
        for x0, x1, z0, z1, mat, grid, tint in ((-30, -12, 0, 54, "paving", 4, 0.90), (-12, 12, 0, 22, "paving", 4, 1.06), (-12, 12, 22, 54, RAW, 2, 0.9), (12, 30, 0, 54, "paving", 4, 0.97)):
            holes = [dict(x0=a - x0, x1=b - x0, y0=z1 - d, y1=z1 - c, d=0.0, sd=0, back=None, fill=None) for a, b, c, d in shafts if a >= x0 and b <= x1]
            with m.at(x0, 0, z1, basis=up):
                panels(m, x1 - x0, z1 - z0, mat, holes, (grid, grid), (-x0 % grid, z1 % grid), "....", tint, (0, 0))
        for x0, x1, z0, z1 in shafts:
            _shaft(m, x0, x1, z0, z1)
        # Under the joints of the walls, or the sky shines through where they end.
        for x0, x1, z0, z1 in ((-30.1, -29.95, 0, 54.1), (29.95, 30.1, 0, 54.1), (-30, 30, 53.95, 54.1)):
            m.quad((x0, -.002, z1), (x1, -.002, z1), (x1, -.002, z0), (x0, -.002, z0), DARK, .5)
        # Drains along the lanes.
        for x in (-12.0, 12.0):
            for a, b in ((0.3, 11.6),) if x > 0 else ((6.2, 25.8), (32, 35)):
                m.quad((x - .15, .004, b), (x + .15, .004, b), (x + .15, .004, a), (x - .15, .004, a), "grating", 0.8, grain=(1, 0, 0))
        # A painted line around the red end, where the lane ends too.
        for x0, x1 in ((-26.6, -9.3), (9.3, 17.6)):
            m.quad((x0, .005, 34.35), (x1, .005, 34.35), (x1, .005, 34.15), (x0, .005, 34.15), "paint_red", 0.9)
    look(draw)
    # The place where the core comes down.
    for r0, r1, mat, y in ((2.55, 2.8, "paint_yellow", .005), (6.6, 7.0, DARK, .004), (7.0, 7.12, "steel", .004)):
        for i in range(48):
            a, b = (vec(math.sin(t), 0, math.cos(t)) for t in (2 * math.pi * i / 48, 2 * math.pi * (i + 1) / 48))
            if mat == "paint_yellow" and i % 6 == 5:
                continue
            m.face([a * r0 + UP * y, a * r1 + UP * y, b * r1 + UP * y, b * r0 + UP * y], mat, 0.95)


def _shaft(m, x0, x1, z0, z1):
    deep = 14.0
    for a, b in (((x0, z0), (x0, z1)), ((x0, z1), (x1, z1)), ((x1, z1), (x1, z0)), ((x1, z0), (x0, z0))):
        for i in range(4):
            y0, y1 = -deep * (i + 1) / 4, -deep * i / 4
            c = lambda y: np.full(3, max(0.12, 0.85 * (1 + y / deep) ** 1.5))
            m.face([(b[0], y0, b[1]), (a[0], y0, a[1]), (a[0], y1, a[1]), (b[0], y1, b[1])], BOARD, [c(y0), c(y0), c(y1), c(y1)])
    m.quad((x0, -deep, z1), (x1, -deep, z1), (x1, -deep, z0), (x0, -deep, z0), "void")
    for i, y in enumerate((-2.6, -5.8, -9.0)):
        with m.at(x0, y, z0 + (z1 - z0) * (0.25 + 0.25 * i), ry=90):
            wall_lamp(m)
        z = z0 + (z1 - z0) * (0.7 - 0.2 * i)
        m.beam((x0, y - 1, z), (x1, y - 1, z), 0.7, 0.08, "steel", 0.6)
    for i in range(3):
        m.tube([(x1 - 0.2, 0 - 0.1, z0 + 0.5 + i * 0.35), (x1 - 0.2, -deep, z0 + 0.5 + i * 0.35)], 0.09, "rust" if i == 1 else "steel", 0.5, 8, caps=False)
    n = round((z1 - z0) / 0.13)
    for i in range(1, n):
        z = z0 + (z1 - z0) * i / n
        m.beam((x0, -.035, z), (x1, -.035, z), 0.03, 0.07, "steel", 0.95)
    for x in np.linspace(x0, x1, 5):
        m.beam((x, -.03, z0), (x, -.03, z1), 0.035, 0.066, "steel", 0.8)
    # The frame lies on the paving.
    for a, b in (((x0 - .1, z0 - .05), (x1 + .1, z0 - .05)), ((x0 - .1, z1 + .05), (x1 + .1, z1 + .05)), ((x0 - .05, z0), (x0 - .05, z1)), ((x1 + .05, z0), (x1 + .05, z1))):
        m.beam((a[0], 0, a[1]), (b[0], 0, b[1]), 0.1, 0.016, "paint_yellow", 0.9)


def outer_wall(name, x, windows, carved=()):
    """A long outer wall on one side of the red end. x is -30 or 30."""
    s = 1 if x > 0 else -1
    side = "-x" if s > 0 else "+x"
    a, b = sorted((x, x + s))
    more = dict(grid=(2.5, 2.5), drips=26, dirt=(0.24, 0.18), carved={side: carved})
    thing("Shell", name, lambda m: mass(m, a, b, 0, TOP, 0, Z, PANEL, holes={side: windows}, skip="-y-z+y+z" + ("+x" if s > 0 else "-x"), **more))
    span("Shell", name + "Back", *sorted((x + s * 0.62, x + s)), 0, TOP, 0, Z)
    look(lambda m: mass(m, a, b, 0, TOP, 0, Z, PANEL, skip="-y-z+z" + side, grid=(5, 0), drips=0), name)

    def crown(m):
        """The upper storey sticks out, held by struts, in blocks of different length."""
        for z0, z1, y0, out in CROWNS[name]:
            c, d = sorted((x + s * 0.05, x - s * out))
            row = [hole(q, min(q + 1.5, z1 - 0.5), y0 + 1.1, y0 + 1.75, 0.3, glass(0.8)) for q in np.arange(z0 + 0.7, z1 - 1.2, 2.5)]
            mass(m, c, d, y0, TOP + 0.6, z0, z1, BOARD, holes={side: row}, skip="+x" if s > 0 else "-x", grid=(2.5, 3), drips=5, tint=0.97)
            for z in np.linspace(z0 + 0.8, z1 - 0.8, max(2, round((z1 - z0) / 3.4))):
                with m.at(x, 0, z, ry=180 if s > 0 else 0):
                    bracket(m, y0 - 1.5, y0 + 0.02, out - 0.1, 0.42, 0.55)
        # The coping.
        at = 0.0
        for z0, z1, _, _ in sorted(CROWNS[name]) + [(Z + 1.0, 0, 0, 0)]:
            if z0 - at > 0.2:
                mass(m, *sorted((x - s * 0.14, x + s * 1.06)), TOP - 0.02, TOP + 0.3, at, z0, RAW, grid=(2.5, 0), drips=0)
            at = z1
    thing("Shell", name + "Crown", crown)


CROWNS = {"East": [(8.5, 23.5, 10.2, 1.0), (31, 40, 9.4, 1.3), (44.5, 52.5, 10.4, 1.0)], "West": [(0.5, 7, 10.4, 0.9), (13, 27, 10.8, 0.8), (33, 47, 9.6, 1.2)]}


def slits(z0, z1, y0, y1, wide=0.5, gap=1.25, depth=0.35):
    return [hole(z, z + wide, y0, y1, depth, glass(2), "window_dark") for z in np.arange(z0, z1 - wide + 0.01, gap)]


def shell():
    floor()
    vent = lambda a, b, y0, y1: hole(a, b, y0, y1, 0.3, louvre(), "void", 0.06)
    chase = lambda a, b, y0, y1, n: hole(a, b, y0, y1, 0.36, pipes(n), DARK, hard=True)
    entry = lambda a, b, n: hole(a, b, 0, 2.5, 0.3, door(n), "void", 0.12)
    outer_wall("East", X, [entry(32.6, 34.8, 14), vent(36.2, 39.4, 0.8, 2.3), chase(41.4, 43.2, 0.0, 9.2, 5), *slits(46, 53, 5.0, 8.4), entry(50.2, 51.3, 15), vent(45.6, 48.4, 0.9, 2.2),
                           *slits(1.0, 8.0, 5.4, 9.2), vent(10.5, 13.5, 5.2, 7.0), chase(29.4, 30.8, 4.0, 8.6, 4), hole(32.5, 39.5, 5.4, 7.0, 0.36, glass(1.2))], [ribbed(15.1, 17.4, .35, 3.1), ribbed(17.6, 19.3, .35, 3.1), ribbed(25.15, 29.9, .35, 3.1)])
    outer_wall("West", -X, [*slits(8.5, 12.5, 9.8 - 0.9, 12.2), chase(28.4, 30.6, 9.0, 12.6, 5), entry(35.0, 37.2, 16), vent(38.6, 42.2, 0.8, 2.4), *slits(33.2, 46.5, 5.0, 8.0), chase(48.0, 50.0, 0.0, 12.4, 6),
                            entry(51.2, 52.3, 17), hole(0.8, 3.9, 6.0, 7.2, 0.36, glass(1.0))])
    end_wall()
    lamps()


def end_wall():
    """Behind the ring: a wide red field with a big round eye, so the ring stands out."""
    vent = lambda a, b, y0, y1: hole(a, b, y0, y1, 0.3, louvre(), "void", 0.06)
    chase = lambda a, b, y0, y1, n: hole(a, b, y0, y1, 0.36, pipes(n), DARK, hard=True)
    row = [hole(a, a + 1.5, 6.4, 7.4, 0.4, glass(0.75)) for a in np.arange(-28, -13.5, 2.5)] + [hole(a, a + 1.5, 6.4, 7.4, 0.4, glass(0.75)) for a in np.arange(14, 27, 2.5)]
    holes = row + [vent(-28.5, -25, 0.8, 2.4), hole(-23, -20.8, 0, 2.5, 0.3, door(11), "void", 0.12), chase(-19.4, -17.2, 0, 12.6, 6), vent(19.2, 22.8, 0.8, 2.4), hole(25, 27.2, 0, 2.5, 0.3, door(12), "void", 0.12),
                   chase(9.6, 11.8, 5.4, 12.6, 6), hole(-5, 5, 5.0, 12.4, 0.3, _eye, "paint_red"),
                   *[hole(a, a + 0.45, 8.6, 11.9, 0.35, glass(2)) for a in np.arange(13.2, 29, 1.25)], *[hole(a, a + 0.45, 8.6, 11.9, 0.35, glass(2)) for a in np.arange(-16.2, -7, 1.25)]]
    thing("Shell", "End", lambda m: mass(m, -X, X, 0, TOP, Z, Z + 1, PANEL, holes={"-z": holes}, skip="-y-x+x+y+z", carved={"-z": [ribbed(13.0, 16.9, .35, 4.0), ribbed(-12.4, -9.0, .35, 3.2)]}, drips=34, dirt=(0.24, 0.18)))
    span("Shell", "EndBack", -X - 1, X + 1, 0, TOP, Z + 0.62, Z + 1)
    look(lambda m: mass(m, -X - 1, X + 1, 0, TOP, Z, Z + 1, PANEL, skip="-y-z", grid=(5, 0), drips=0))

    def crown(m):
        mass(m, -X - 1.06, X + 1.06, TOP - 0.02, TOP + 0.3, Z - 0.14, Z + 1.06, RAW, grid=(2.5, 0), drips=0)
        for x0, x1 in ((-29.0, -20.5), (13, 24)):
            mass(m, x0, x1, 9.8 if x0 < 0 else 7.9, TOP + 1.4, Z - 1.3, Z + 0.05, BOARD, skip="+z", grid=(2.5, 3), drips=5,
                 holes={"-z": [hole(a, a + 1.7, 11.2, 12.2, 0.35, glass(0.85)) for a in np.arange(x0 + 0.8, x1 - 1.6, 2.5)]})
            for x in np.linspace(x0 + 0.8, x1 - 0.8, 4):
                with m.at(x, 0, Z, ry=90):
                    bracket(m, 7.8 if x0 < 0 else 6.0 - 0.1, (9.8 if x0 < 0 else 7.9) + 0.02, 1.2, 0.42, 0.6)
    thing("Shell", "EndCrown", crown)


def _eye(m, w, h, d):
    """Steel sheets around a lit circle."""
    for i in range(1, 5):
        with m.at(w * i / 5, 0, -d + 0.02):
            m.box((0.08, h, 0.04), "steel", 0.8, skip="-z+y-y")
    with m.at(w / 2, HOOP[1] - 5.0 - 2.9, -d, basis=turn((1, 0, 0), 90)):
        m.lathe([(2.0, 0), (2.0, .06), (1.85, .06), (1.85, 0)], "steel", 0.8, 40, smooth=False, caps=False)
        m.lathe([(1.84, 0), (1.84, .05), (1.72, .05), (1.72, 0)], "glow_red", 1, 40, smooth=False, caps=False)


def wear():
    """What lies on the floor and hangs on the walls and under the decks."""
    def walls(m):
        r = dice(m, "walls")
        # East, west and behind the ring: joints, pipes, wires, boxes and plates.
        with onto(m, "-x", X) as way:
            for z, y1 in ((9.3, 10.2), (20.0, 10.2), (31.2, 9.4), (44.4, TOP)):
                joint_cover(m, way * z, 0, y1)
            for z, y1, mat in ((9.0, 10.2, "steel"), (23.2, 10.1, "rust"), (40.4, 9.4, "steel"), (53.55, 10.3, "rust")):
                downpipe(m, way * z, 0, y1, mat)
            conduit(m, [(35.6, 2.9), (35.6, 2.62), (39.7, 2.62), (39.7, 1.5)], boxes=(-1,))
            conduit(m, [(44.2, 3.1), (44.2, 4.36)], boxes=())
            conduit(m, [(49.4, 2.9), (49.4, 1.5)], boxes=(-1,))
            cabinet(m, 45.05, .7, .5, .85)
            cabinet(m, 31.95, 1.0, .42, .6, False)
            sign(m, 35.25, 1.55, "side")
            sign(m, 49.1, 1.62, "stairs", .34)
            for z, y, w, h, b in ((33.9, 3.2, .5, .3, 2), (40.0, 1.0, .25, .5, 1), (48.9, .55, .5, .35, 2), (52.4, 2.2, .35, .6, 2), (12.0, 1.2, .5, .7, 3), (27.5, 2.0, .6, .5, 2)):
                spall(m, z, y, w, h, b)
            for z, y, long, t in ((34.95, 2.5, 1.6, 60), (39.5, 2.3, 1.2, 35), (48.5, 2.3, 1.7, 70), (46.5, 0, 1.0, 95), (22.0, 0, 2.2, 80)):
                crack(m, z, y, long, t)
        with onto(m, "+x", -X) as way:
            for z, y1 in ((33.0, 9.6), (47.4, TOP)):
                joint_cover(m, way * z, 0, y1)
            for z, y1, mat in ((32.5, 9.6, "rust"), (47.8, 12.9, "steel"), (53.6, 12.9, "rust")):
                downpipe(m, way * z, 0, y1, mat)
            conduit(m, [(-38.0, 2.9), (-38.0, 1.5)], boxes=(-1,))
            conduit(m, [(-50.6, 2.9), (-50.6, 1.45)], boxes=(-1,))
            conduit(m, [(-34.2, 3.1), (-34.2, 4.36)], boxes=())
            cabinet(m, -37.7 + .05, .6, .5, .85)
            cabinet(m, -43.1, .8, .7, 1.0)
            sign(m, -34.6, 1.6, "side")
            for z, y, w, h, b in ((45.2, 1.3, .6, .45, 2), (52.9, 1.0, .3, .6, 1), (44.3, 3.4, .4, .3, 1), (40.5, 3.3, .5, .3, 2)):
                spall(m, -z, y, w, h, b)
            for z, y, long, t in ((37.2, 2.5, 1.5, 120), (51.1, 2.5, 1.3, 50), (46.0, 0, 1.8, 80)):
                crack(m, -z, y, long, t)
        with onto(m, "-z", Z) as way:
            for x, y1 in ((-23.7, 9.8), (-13.0, TOP), (8.9, TOP), (18.5, 7.9), (28.9, TOP)):
                joint_cover(m, way * x, 0, y1)
            for x, y1, mat in ((-29.5, 9.7, "steel"), (-16.35, 12.9, "rust"), (12.6, 7.8, "steel"), (23.75, 7.8, "rust")):
                downpipe(m, way * x, 0, y1, mat)
            for x in (-24.0, -16.0, 18.2, 24.0):
                conduit(m, [(-x, 3.1), (-x, 4.36)], boxes=())
            conduit(m, [(-18.2, 2.9), (-18.2, 1.5)], boxes=(-1,))
            cabinet(m, 15.2, .7, .6, .9)
            sign(m, 20.4, 1.6, "side")
            sign(m, -24.72, 1.6, "stairs", .36)
            for x, y, w, h, b in ((23.5, 1.0, .5, .4, 2), (-15.9, 2.4, .6, .4, 2), (-28.1, 1.5, .3, .6, 1), (12.0, 1.8, .5, .6, 3)):
                spall(m, x, y, w, h, b)
            for x, y, long, t in ((20.7, 2.5, 1.4, 120), (-25.1, 2.5, 1.5, 70), (-27.3, 2.5, 1.2, 50), (24.95, 2.4, 1.0, 140), (16.6, 0, 1.6, 85)):
                crack(m, x, y, long, t)
    look(walls, "wear")

    def ground(m):
        r = dice(m, "ground")
        with m.at(0, 0, 0, basis=FLOOR):
            for _ in range(70):
                crack(m, r.uniform(-29, 29), -r.uniform(1, 53), r.uniform(.6, 2.6), r.uniform(0, 360), wide=.009)
        for x, z in ((-27.5, 36.4), (-15.3, 38.5), (-24.0, 31.7), (16.4, 37.6), (27.0, 37.0), (13.6, 50.0), (-3.0, 12.4), (12.9, 31.0), (-14.2, 21.0), (23.8, 6.6)):
            manhole(m, x, z)
        for x, z in ((29.3, 33.5), (29.4, 49.2), (24.6, 53.4), (12.9, 53.4), (-29.4, 32.6), (-29.4, 47.3), (-16.0, 53.4), (-24.8, 53.3), (0.6, 21.5), (8.0, 9.2), (-4.0, 6.0), (17.2, 32.0), (26.4, 11.2), (19.9, 28.9)):
            gully(m, x, z)
        # Grass along the feet of the walls.
        feet = [((29.95, 31.2), (29.95, 53.9)), ((-29.95, 32), (-29.95, 53.9)), ((-28, 53.95), (-15, 53.95)), ((8, 53.95), (29, 53.95)), ((-7.45, 35), (-7.45, 39)), ((7.45, 35), (7.45, 39)), ((-27, 47.05), (-18, 47.05)), ((-17.95, 41.2), (-17.95, 46.8)),
                ((14.95, 18.8), (14.95, 24.2)), ((14.95, 9.6), (14.95, 14.4)), ((19.35, 47.1), (19.35, 49.5)), ((19.5, 46.95), (22.5, 46.95)), ((18.5, 39.55), (22.3, 39.55)), ((18.5, 40.85), (22.3, 40.85)), ((-1.45, 13), (-1.45, 21)) , ((-7.95, 1.3), (-7.95, 4.3)), ((-27.3, 7.5), (-25.9, 30))]
        for a, b in feet:
            long = math.dist(a, b)
            for _ in range(round(long * 1.5)):
                t = r.random()
                x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                lot = r.random()
                if lot < .45:
                    tuft(m, x, z, r.uniform(.05, .17), r.randrange(4, 9))
                elif lot > .8:
                    litter(m, x, z, .12, 5)
        for _ in range(60):
            tuft(m, r.uniform(-29, 29), r.uniform(1, 53), r.uniform(.03, .08), 4)
    look(ground, "ground")

    def ceilings(m):
        low = DECK - .4
        # Under the deck in front of the ring, the one behind it and the stacks.
        cable_tray(m, (-4.6, 22.3), (-4.6, 32.6), low)
        cable_tray(m, (5.2, 22.3), (5.2, 32.6), low, .2, 3)
        ceiling_pipe(m, (-3.4, 22.3), (-3.4, 32.6), low, heads=3)
        ceiling_pipe(m, (3.6, 22.3), (3.6, 32.6), low, .025, "steel")
        cable_tray(m, (3.0, 41.5), (3.0, 53.9), low)
        ceiling_pipe(m, (-3.2, 41.5), (-3.2, 53.9), low, heads=3)
        ceiling_pipe(m, (-14.8, 49.2), (-7.2, 49.2), low, .03, "steel")
        cable_tray(m, (19.6, 9.3), (19.6, 30.7), low)
        ceiling_pipe(m, (20.3, 9.3), (20.3, 30.7), low, heads=3)
        ceiling_pipe(m, (15.2, 12.9), (29.9, 12.9), low, .03, "steel")
        cable_tray(m, (21.2, 29.4), (29.9, 29.4), low, .2, 3)
        ceiling_pipe(m, (24.0, 13.4), (24.0, 14.4), 7.5, .03)
        for x0, x1, z0, z1, y, sides in ((-9, 9, 22, FRONT, low, "-x+x-z"), (-7, 7, BACK, Z, low, "+x-z"), (-15, -7, 48.4, Z, low, "-x-z"), (15, 30, 9, 31, low, "-x-z+z"), (18, 30, 13, 29, 7.5, "-x-z+z"), (-7.6, 7.6, 34.4, 47.2, 16.0, "-x+x-z+z")):
            drip_groove(m, x0, x1, y, z0, z1, sides=sides)
        for x, z, w, h in ((-6.3, 25.0, .6, .4), (1.8, 30.9, .5, .7), (4.6, 44.5, .5, .5), (-1.5, 52.0, .7, .4), (17.5, 20.0, .5, .6), (23.0, 27.5, .8, .5), (28.0, 11.4, .5, .5)):
            with m.at(x, low, z, basis=CEILING):
                spall(m, 0, 0, w, h, 3)
    look(ceilings, "ceilings")


def lamps():
    def draw(m):
        for x, z, ry in [(X, q, -90) for q in (31.7, 35.6, 44.2, 49.4)] + [(-X, q, 90) for q in (34.2, 38.0, 43.4, 50.6)]:
            with m.at(x, 3.0, z, ry=ry):
                wall_lamp(m)
        for x in (-24, -16, 18.2, 24):
            with m.at(x, 3.0, Z, ry=180):
                wall_lamp(m)
        for x, z0, z1 in ((X - .02, 31.0, 53.9), (-X + .02, 31.6, 53.9)):
            strip_light(m, (x, 4.4, z0), (x, 4.4, z1))
        for a, b in ((-29.9, -8.1), (8.1, 29.9)):
            strip_light(m, (a, 4.4, Z - .02), (b, 4.4, Z - .02))
    look(draw)


# --- Goal ---

def draw_launch(mat="paint_red"):
    def draw(m, outline, width):
        w = width / 2
        for i, ((za, ya), (zb, yb)) in enumerate(zip(outline, outline[1:])):
            last = i == len(outline) - 2
            m.quad((-w, ya, za), (w, ya, za), (w, yb, zb), (-w, yb, zb), "steel" if last else RAW, 0.9 if i % 2 else 0.97)
            for s in (-1, 1):
                m.face([(s * w, 0, za), (s * w, 0, zb), (s * w, yb, zb), (s * w, ya, za)], BOARD, 0.9, flip=s < 0)
        m.quad((w, 0, 0), (-w, 0, 0), (-w, outline[-1][1], 0), (w, outline[-1][1], 0), BOARD, 0.9)
        # A painted lip, and arrows that show the way up.
        (za, ya), (zb, yb) = outline[-3], outline[-2]
        n = unit(vec(0, za - zb, yb - ya)) * 0.004
        m.face([vec(-w, ya, za) + n, vec(w, ya, za) + n, vec(w, yb, zb) + n, vec(-w, yb, zb) + n], mat, 1.0)
        for j in range(2, len(outline) - 5, 3):
            (za, ya), (zb, yb) = outline[j], outline[j + 1]
            n = unit(vec(0, za - zb, yb - ya)) * 0.004
            for x in np.arange(-w + 1.0, w - 0.9, 1.0) if width > 4 else (-0.5, 0.5):
                for s in (-1, 1):
                    p = [vec(x + s * .3, ya, za), vec(x + s * .3, ya * .65 + yb * .35, za * .65 + zb * .35), vec(x, yb, zb), vec(x, ya * .35 + yb * .65, za * .35 + zb * .65)]
                    m.face([q + n for q in p], mat, 1.0, flip=s < 0)
        for s in (-1, 1):
            for (za, ya), (zb, yb) in zip(outline[:-2], outline[1:-1]):
                m.beam((s * (w - .03), ya, za), (s * (w - .03), yb, zb), 0.06, 0.03, "steel", 0.9)
    return draw


def stair_look(m, size):
    m.stairs(size[0], size[1], size[2], RAW, 1.0, 0.12, BOARD)
    x, y, z = size
    m.quad((x / 2, 0, -z / 2), (-x / 2, 0, -z / 2), (-x / 2, y, -z / 2), (x / 2, y, -z / 2), BOARD, 0.9)
    # Dark strips with two grooves along the front of every step.
    n, w = max(1, round(y / 0.12)), x / 2 - .12
    for i in range(1, n):
        h, front = y * i / n + .003, z / 2 - z * i / n
        for a, b, tone in ((.006, .024, .62), (.028, .046, .62), (.05, .068, .62)):
            m.quad((-w, h, front - a), (w, h, front - a), (w, h, front - b), (-w, h, front - b), DARK, tone)
        m.quad((-w, h - .035, front + .003), (w, h - .035, front + .003), (w, h - .006, front + .003), (-w, h - .006, front + .003), DARK, .75)


def ramp_look(m, size):
    """A smooth ramp with grip strips and a low steel edge."""
    x, y, z = size[0] / 2, size[1], size[2] / 2
    m.quad((-x, 0, z), (x, 0, z), (x, y, -z), (-x, y, -z), RAW, 0.95)
    m.quad((x, 0, -z), (-x, 0, -z), (-x, y, -z), (x, y, -z), BOARD, 0.9)
    for s in (-1, 1):
        m.face([(s * x, 0, z), (s * x, 0, -z), (s * x, y, -z)], BOARD, 0.92, flip=s < 0)
        m.beam((s * (x - .05), .01, z), (s * (x - .05), y + .01, -z), 0.1, 0.03, "steel", 0.9)
    for t in np.arange(0.06, 0.97, 0.45 / size[2]):
        a, b = t, t + 0.06 / size[2]
        up = 0.006
        m.quad((-x + .3, y * a + up, z - 2 * z * a), (x - .3, y * a + up, z - 2 * z * a), (x - .3, y * b + up, z - 2 * z * b), (-x + .3, y * b + up, z - 2 * z * b), DARK, 0.8)


def goal():
    g = "Goal"
    deck(g, "FrontDeck", -9, 9, 22, FRONT, drips=4)
    k.two(g, "WayUp", (-1.5, 0, 17.3), (9, DECK, 9.4), 180, True, stair_look)
    k.two(g, "WayWest", (-13, 0, 29), (5, DECK, 8), -90, True, ramp_look)
    deck(g, "BackDeck", -7, 7, BACK, Z, drips=3)
    deck(g, "BackWing", -15, -7, 48.4, Z, skip="+x", drips=3)
    k.two(g, "BackWayWest", (-12.5, 0, 43.9), (5, DECK, 9), 180, True, stair_look)
    k.two(g, "BackWayEast", (12, 0, 51), (5.6, DECK, 10), 90, True, ramp_look)
    for i, (x, z) in enumerate(((-8, 23), (8, 23), (-8.49, FRONT - 1), (8, FRONT - 1), (-6.6, 27.6), (6.6, 27.6), (-6, 53.49), (6.49, 51.0), (-14, 53.49))):
        post(g, f"Leg{i}", x, z, 0, DECK - 0.4, 1.0, BOARD)
    beams = lambda m: [mass(m, x - .2, x + .2, DECK - 0.8, DECK - 0.38, z0, z1, RAW, skip="+y", grid=None, drips=0) for x, z0, z1 in ((-8, 22.1, FRONT - .1), (8, 22.1, FRONT - .1), (0, 22.1, FRONT - .1), (-6, BACK + .1, 53.9), (6, BACK + .1, 53.9))]
    thing(g, "Beams", beams)
    k.launch("Launch", "Front", (0, DECK, FRONT), 180, 6, 3, draw=draw_launch())
    k.launch("Launch", "Back", (0, DECK, BACK), 0, 6, 3, draw=draw_launch())
    wall = lambda name, x0, x1, z0, z1, h=1.0: block(g, name, x0, x1, DECK, DECK + h, z0, z1, BOARD, skip="-y", grid=None, drips=0, tint=1.04)
    wall("CurbWest", -9, -8.6, 22, 26.4)
    wall("CurbEast", 8.6, 9, 28, FRONT)
    wall("CoverWest", -7.4, -5.2, 24.0, 24.7, 1.15)
    wall("CoverEast", 3.8, 7.0, 24.6, 25.3, 1.15)
    wall("CoverWing", -9.8, -7.4, 52.3, 53.0, 1.15)
    for s, n in ((-1, "West"), (1, "East")):
        x0, x1 = sorted((s * 7.5, s * 11.5))
        block(g, "Bastion" + n, x0, x1, 0, 5.2, 35, 39, BOARD, grid=(2, 2.6), holes={"+z": [hole(x0 + 1.1, x0 + 2.9, 1.0, 3.6, 0.35, louvre(), "void", 0.06)], "-z": [hole(x0 + 0.9, x0 + 1.5, 1.2, 3.8, 0.4, glass(0.8)), hole(x0 + 2.5, x0 + 3.1, 1.2, 3.8, 0.4, glass(0.8))]},
              carved={"-x" if s > 0 else "+x": [ribbed(35.25, 36.9, .35, 4.85), ribbed(37.1, 38.75, .35, 4.85)]})
        k.launch("Launch", "Bastion" + n, (s * 11.5, 0, HOOP[2]), 90 * s, 4, 3.4, 0.05, draw=draw_launch())
        block(g, "Pier" + n, *sorted((s * 5.6, s * 8.0)), 0, 16.02, 42.6, 46.6, BOARD, grid=(0, 3.0), drips=6, skip="-y",
              holes={"-z": [hole(*sorted((s * 6.5, s * 7.1)), 6.2, 14.6, 0.36, pipes(3), DARK, hard=True)], "+x" if s > 0 else "-x": [hole(43.8, 45.4, 5.4 + 2.2 * i, 6.8 + 2.2 * i, 0.35, glass(0.8)) for i in range(4)]},
              carved={"-x" if s > 0 else "+x": [ribbed(42.9, 46.3, 4.3 + 3.9 * i, 7.9 + 3.9 * i) for i in range(3)]})
    crown()
    look(goal_lights)


def crown():
    """The great block that hangs over the ring."""
    x, y0, y1, z0, z1 = 7.6, 16.0, 20.4, 34.4, 47.2

    def draw(m):
        front = [hole(-6.4 + 2.6 * i, -4.0 + 2.6 * i, 17.3, 18.4, 0.45, glass(0.8), "window_dark" if i != 3 else "window_warm") for i in range(5)]
        side = [hole(z0 + 1.0 + 2.9 * i, z0 + 2.9 + 2.9 * i, 17.4, 19.0, 0.4, louvre() if i == 2 else glass(0.95), "void" if i == 2 else "window_dark", 0.06 if i == 2 else 0.4) for i in range(4)]
        mass(m, -x, x, y0, y1, z0, z1, BOARD, holes={"-z": front, "+x": side, "-x": side, "+z": [hole(-6.4, 6.4, 17.3, 18.2, 0.4, glass(1.1))]}, grid=(2.5, 2.2), bottom=RAW, skip="+y", drips=14, dirt=(0.24, 0.0))
        # Roof lights, too steep to stand on.
        n = 6
        run = (z1 - z0) / n
        for i in range(n):
            a, b = z0 + run * i, z0 + run * (i + 1)
            with m.at(ry=-90):
                m.prism([(a, y1), (b, y1), (b, y1 + 0.02), (a + 0.05, y1 + 2.7), (a, y1 + 2.7)], -x, x, RAW, 0.93)
                m.core([(p, q, r) for p, q in ((a + .04, y1), (b - .08, y1), (a + .04, y1 + 2.6)) for r in (-x + .04, x - .04)])
        # Beams under it.
        for bx in (-6.8, 6.8):
            mass(m, bx - .4, bx + .4, y0 - 0.5, y0 + 0.02, z0 + 0.5, 42.7, RAW, skip="+y", grid=None, drips=0)
            with m.at(bx, 0, 42.65, ry=90):
                bracket(m, 11.6, 15.55, 5.6, 0.7, 1.0)
        for bz in (z0 + 0.9, 41.6):
            mass(m, -6.4, 6.4, y0 - 0.5, y0 + 0.02, bz - .3, bz + .3, RAW, skip="+y-x+x", grid=None, drips=0)
    thing("Goal", "Crown", draw)


def goal_lights(m):
    # What the ring hangs from.
    for x, y in ((0, 14.82), (-2.3, 13.84), (2.3, 13.84)):
        m.tube([(x, y, 37), (x, 16.0, 37)], 0.045, "steel", 0.8, 8)
        with m.at(x, 15.9, 37):
            m.box((0.4, 0.1, 0.4), "steel", 0.8, skip="+y")
    strip_light(m, (-7.3, 16.12, 34.39), (7.3, 16.12, 34.39), size=0.09)
    for s in (-1, 1):
        strip_light(m, (s * 5.59, 4.6, 42.75), (s * 5.59, 15.2, 42.75), size=0.07)
        strip_light(m, (s * 8.9, DECK - .2, 21.99), (s * 3.2 + (0 if s > 0 else -2.9), DECK - .2, 21.99))
        with m.at(s * 9.5, 5.2, 35.0 - 0.0, ry=180):
            with m.at(0, -0.62, 0):
                digits(m, 1, 0.5, "paint_red")
    # Red bands on the deck beside the curved ramp.
    for x0, x1 in ((-8.5, -3.1), (3.1, 8.5)):
        m.quad((x0, DECK + .005, 29.0), (x1, DECK + .005, 29.0), (x1, DECK + .005, 28.8), (x0, DECK + .005, 28.8), "paint_red", 0.95)
    for x, z in ((-7.2, 26.0), (7.2, 30), (0, 24), (-3, 30.6), (0, 46), (-4, 50), (4, 50), (-11, 51)):
        with m.at(x, DECK - 0.4, z, basis=turn((1, 0, 0), 90)):
            wall_lamp(m, 0.7, 0.25)


# --- The towers beside the middle ---

TX = 17.0
STEPS1, STEPS2, STEPS3 = -8, -29, -51


def climb(i):
    """How high the spiral is at each sector. It has a landing on every floor."""
    if i >= -26:
        return DECK * (-8 - i) / 18
    if i >= -29:
        return DECK
    if i >= -48:
        return DECK + (HIGH - DECK) * (-29 - i) / 19
    if i >= -51:
        return HIGH
    return HIGH + (ROOF - HIGH) * min(1.0, (-51 - i) / 20)


# What each sector of the round room is, from the +Z side over +X.
WALLS = {2: "door", 3: "door", 7: "door", 8: "door", 11: "door", 17: "open", 18: "open", 22: "door", 5: "wall", 9: "wall", 14: "wall", 20: "wall"}
NO_PARAPET = (10, 11, 17, 18, 22, 23)


def tower():
    g = "Tower"
    at = lambda draw: (lambda m: _placed(m, draw))

    def column(m):
        # The top is cut off at a slant, too steep to stand on.
        top = lambda i: 18.6 + 1.14 * 3.5 * (1 + math.cos(math.radians(SECTOR * (i - 6))))
        cap = lambda i: [(2.4, 0), (2.4, 14.7), (2.75, 14.7), (3.05, 15.1), (3.05, 15.7), (2.9, 15.7), (2.9, 16.2), (3.3, 16.2), (3.5, 16.6), (3.5, top(i)), (0, 18.6 + 1.14 * 3.5), (0, 0)]
        revolve(m, cap, 0, TURN, BOARD, (False, False), skip=(10, 11), mats={2: RAW, 3: RAW, 4: DARK, 5: DARK, 6: DARK, 7: RAW, 9: DARK}, tint=0.98)
        m.core([toward(i) * 2.36 + UP * y for i in range(TURN) for y in (.02, 16.5)])
        m.core([toward(i) * 3.4 + UP * y for i in range(TURN) for y in (16.7, top(i) - .1)])
        with m.thin():
            for i in range(TURN):
                for y0, y1 in ((0.0, 3.4), (3.95, 7.6), (8.15, 11.9), (12.65, 14.6)):
                    with m.at(ry=SECTOR * i):
                        with m.at(0, y0, 2.39):
                            m.box((0.16, y1 - y0, 0.07), RAW, 0.9 + 0.12 * m.r.random(), skip="-z-y")
                if i % 2 == 0:
                    with m.at(ry=SECTOR * (i + 0.5)):
                        with m.at(0, 17.3, 3.5 * math.cos(math.radians(SECTOR / 2)) - 0.01):
                            m.box((0.4, 0.9, 0.03), "window_dark", 1.0, skip="-z")
                        with m.at(0, 17.2, 3.45):
                            m.box((0.52, 0.08, 0.14), RAW, 0.95, skip="-z")
            for y in (3.0, 7.0, 13.2):
                revolve(m, [(2.38, y), (2.5, y), (2.5, y + .12), (2.38, y + .12)], 0, TURN, "steel", (False, False), skip=(3,), tint=0.8)
            revolve(m, [(3.5, 16.75), (3.54, 16.75), (3.54, 16.83), (3.5, 16.83)], 0, TURN, "glow_red", (False, False), (3,))
    thing(g, "Column", at(column))

    # The spiral. Up to 2.2 m it is massive, above that a slab with a curved parapet.
    wall_r, edge = 5.4, 5.6
    shape = lambda low, top: (lambda i: [(2.3, low(i)), (edge, low(i)), (edge, top(i)), (wall_r, top(i)), (wall_r, climb(i)), (2.3, climb(i))])
    flat = lambda i: [(2.3, max(0, climb(i) - 0.35)), (edge, max(0, climb(i) - 0.35)), (edge, climb(i)), (2.3, climb(i))]
    under = lambda i: climb(i) - 0.35

    def spiral(m):
        mats, flat_mats = {4: RAW, 0: RAW}, {2: RAW, 0: RAW}
        revolve(m, lambda i: [(2.3, 0), (edge, 0), (edge, climb(i)), (2.3, climb(i))], -10, -8, BOARD, (False, False), (0, 3), flat_mats, filled=True)
        for i in range(-18, -10):
            m.core([toward(q) * r + UP * y for q in (i, i + 1) for r in (2.35, 5.55) for y in (.02, climb(q) - .04)])
        revolve(m, shape(lambda i: 0, lambda i: climb(i) + 0.9), -18, -10, BOARD, (False, False), (0, 5), mats)
        a, d = climb(-18), toward(-18)
        m.face([d * 2.3, d * edge, d * edge + UP * (a - .35), d * 2.3 + UP * (a - .35)], BOARD, 0.8)
        d = toward(-10)
        m.face([d * r + UP * (climb(-10) + y) for r, y in ((wall_r, 0), (edge, 0), (edge, 0.9), (wall_r, 0.9))], RAW, flip=True)
        revolve(m, shape(under, lambda i: climb(i) + 0.9), -26, -18, BOARD, (False, False), (5,), mats)
        d = toward(-26)
        m.face([d * r + UP * (DECK + y) for r, y in ((wall_r, 0), (edge, 0), (edge, 0.9), (wall_r, 0.9))], RAW)
        revolve(m, flat, -29, -26, BOARD, (False, False), (3,), flat_mats)
        d = toward(-29)
        m.face([d * r + UP * (DECK + y) for r, y in ((wall_r, 0), (edge, 0), (edge, 0.9), (wall_r, 0.9))], RAW, flip=True)
        revolve(m, shape(under, lambda i: min(climb(i) + 0.9, 7.6)), -46, -29, BOARD, (False, False), (5,), mats)
        revolve(m, lambda i: [(2.3, under(i)), (edge, under(i)), (edge, max(7.6, climb(i))), (wall_r, max(7.6, climb(i))), (wall_r, climb(i)), (2.3, climb(i))] if i == -46 else flat_six(i), -48, -46, BOARD, (False, False), (5,), mats)
        revolve(m, flat, -51, -48, BOARD, (False, False), (3,), flat_mats)
        # Inside the round room the outer side goes down to the floor.
        tall = lambda i: [(2.3, under(i)), (wall_r, under(i)), (wall_r, 7.6), (edge, 7.6), (edge, up(i)), (wall_r, up(i)), (wall_r, climb(i)), (2.3, climb(i))]
        up = lambda i: climb(i) + 0.9
        in_mats = {0: RAW, 6: RAW, 4: RAW}
        revolve(m, tall, -59, -51, BOARD, (False, True), (7,), in_mats)
        up = lambda i: ROOF + 0.9
        tall2 = lambda i: [(2.3, under(i)), (wall_r, under(i)), (wall_r, 7.6), (edge, 7.6), (edge, ROOF + 0.9), (wall_r, ROOF + 0.9), (wall_r, climb(i)), (2.3, climb(i))]
        revolve(m, tall2, -71, -59, BOARD, (False, False), (7,), in_mats)
        d = toward(-59)
        m.face([d * r + UP * y for r, y in ((wall_r, climb(-59) + .9), (edge, climb(-59) + .9), (edge, ROOF + .9), (wall_r, ROOF + .9))], BOARD, 0.95, flip=True)
        d = toward(-71)
        m.face([d * r + UP * y for r, y in ((wall_r, 7.6), (edge, 7.6), (edge, ROOF + .9), (wall_r, ROOF + .9))], BOARD, 0.95)
        m.face([d * r + UP * y for r, y in ((2.3, ROOF - .5), (wall_r, ROOF - .5), (wall_r, ROOF), (2.3, ROOF))], BOARD, 0.95)
        with m.thin():
            grip(m)

    def flat_six(i):
        c = climb(i)
        return [(2.3, c - .35), (edge, c - .35), (edge, c), (wall_r, c), (wall_r, c), (2.3, c)]

    def grip(m):
        """Dark strips across the ramp, so that you see it turn and rise."""
        for i in range(-71, -8):
            if climb(i) == climb(i + 1):
                continue
            for t in (0.2, 0.7):
                a, b = toward(i + t), toward(i + t + 0.05)
                # On the two triangles that the sector really has.
                y0, y1 = climb(i), climb(i + 1)
                p, q, r, s = toward(i) * wall_r + UP * y0, toward(i + 1) * wall_r + UP * y1, toward(i + 1) * 2.3 + UP * y1, toward(i) * 2.3 + UP * y0
                on = lambda d, rad: _height(d * rad, p, q, r, s)
                for r0, r1 in ((2.75, 3.6), (3.6, 4.3), (4.3, 5.1)):
                    m.face([d * rad + UP * (on(d, rad) + 0.008) for d, rad in ((a, r0), (a, r1), (b, r1), (b, r0))], DARK, 0.85)

    thing(g, "Spiral", at(spiral))

    def ring(m):
        base = [(5.6, 6.9), (6.4, 6.9), (6.4, 7.15), (7.5, 7.15), (7.5, 7.45), (8.6, 7.45), (8.6, 8.1), (5.6, 8.1)]
        revolve(m, base, 0, TURN, RAW, (False, False), mats={1: BOARD, 3: BOARD, 5: BOARD, 6: "paving"})
        for j in range(TURN):
            what = WALLS.get(j, "port")
            if what == "port":
                port_wall(m, j, 8.3, 8.6, 8.1, 12.1, 9.9, 0.72, BOARD, tint=0.95 + 0.08 * m.r.random())
            elif what == "wall":
                revolve(m, [(8.3, 8.1), (8.6, 8.1), (8.6, 12.1), (8.3, 12.1)], j, j + 1, BOARD, (WALLS.get(j - 1) == "door", WALLS.get(j + 1) == "door"), (0, 2))
            elif what == "door":
                revolve(m, [(8.3, 10.7), (8.6, 10.7), (8.6, 12.1), (8.3, 12.1)], j, j + 1, BOARD, (False, False), (2,))
            # The sides of openings.
            for q, i, flip in ((j - 1, j, False), (j + 1, j + 1, True)):
                other = WALLS.get(q % TURN, "port")
                mine = {"port": 8.1, "wall": 8.1, "door": 10.7, "open": 12.1}
                if mine[what] < mine[other]:
                    d = toward(i)
                    m.face([d * r + UP * y for r, y in ((8.3, mine[what]), (8.6, mine[what]), (8.6, mine[other]), (8.3, mine[other]))], RAW, 0.9, flip=flip)
        # The roof, with the stairwell left open where the spiral needs room.
        for j in range(TURN):
            rim = [(5.6, 12.1), (8.95, 12.1), (8.95, 12.6), (5.6, 12.6)] if j in NO_PARAPET else [(5.6, 12.1), (8.95, 12.1), (8.95, 13.5), (8.7, 13.5), (8.7, 12.6), (5.6, 12.6)]
            left, right = (j - 1) % TURN in NO_PARAPET, (j + 1) % TURN in NO_PARAPET
            revolve(m, rim, j, j + 1, BOARD, (False, False), mats={0: RAW, len(rim) - 2: "paving", 2: RAW if j not in NO_PARAPET else "paving"}, skip=())
            if j not in NO_PARAPET:
                for wanted, i, flip in ((left, j, True), (right, j + 1, False)):
                    if wanted:
                        d = toward(i)
                        m.face([d * r + UP * y for r, y in ((8.7, 12.6), (8.95, 12.6), (8.95, 13.5), (8.7, 13.5))], RAW, 0.95, flip=not flip)
        lid = [(2.3, 12.1), (5.6, 12.1), (5.6, 12.6), (2.3, 12.6)]
        revolve(m, lid, -59, -47, RAW, (False, False), (1, 3), {2: "paving", 0: RAW})
        d = toward(-59)
        m.face([d * r + UP * y for r, y in ((2.3, 12.1), (5.6, 12.1), (5.6, 12.6), (2.3, 12.6))], RAW, 0.9, flip=False)
        a, b = toward(-59) * 2.45 + UP * ROOF, toward(-59) * 5.35 + UP * ROOF
        rail(m, [a, b], 1, "paint_yellow")
    thing(g, "Drum", at(ring))

    def trim(m):
        # Joints and fins on the outside, lamps below and inside.
        for j in range(TURN):
            with m.at(ry=SECTOR * j):
                with m.at(0, 12.12, 8.93):
                    m.box((0.14, 0.44 if (j in NO_PARAPET or (j - 1) % TURN in NO_PARAPET) else 1.36, 0.05), RAW, 0.85, skip="-z")
            with m.at(ry=SECTOR * (j + 0.5)):
                if j % 2 == 0:
                    with m.at(0, 7.45, 8.05, basis=turn((1, 0, 0), 90)):
                        wall_lamp(m, 0.6, 0.22)
                with m.at(0, 7.16, 7.43):
                    m.box((0.5, 0.18, 0.02), "void", 1, skip="-z")
                if WALLS.get(j, "port") in ("port", "wall") and j % 2:
                    with m.at(0, 11.5, 8.3 * math.cos(math.radians(SECTOR / 2)), ry=180):
                        wall_lamp(m)
                if WALLS.get(j, "port") == "door":
                    with m.at(0, 11.2, 8.6 * math.cos(math.radians(SECTOR / 2))):
                        strip_light(m, (-0.8, -.3, .01), (0.8, -.3, .01), "glow_red" if j in (2, 3, 22) else "lamp")
        for r, y, mat in ((7.0, 11.95, "steel"), (7.25, 11.93, "rust"), (7.45, 11.96, "steel")):
            pts = [toward(i) * r + UP * y for i in range(TURN + 1)]
            m.tube(pts, 0.07, mat, 0.85, 8, caps=False)
        revolve(m, [(8.61, 7.55), (8.64, 7.55), (8.64, 7.62), (8.61, 7.62)], 0, TURN, "glow_red", (False, False), (3,))
        for number, y, i in ((1, 1.5, -5), (1, 1.5, -11), (2, DECK + 1.5, -27.5), (3, HIGH + 1.4, -49.5), (4, ROOF + .85, 1)):
            with m.at(ry=SECTOR * i):
                with m.at(0, y, 2.475):
                    m.box((1.0, 1.3, .03), "paint_red", .95, .01, skip="-z")
                    with m.at(0, .2, .03):
                        digits(m, number, .9, "lamp", .8)
        # A handrail inside the parapet, on brackets.
        for first, last in ((-18, -10), (-26, -18), (-46, -29)):
            way = [toward(i) * 5.33 + UP * (climb(i) + .78) for i in range(first, last + 1)]
            m.tube(way, .02, "steel", 1.0, 8)
            with m.small():
                for i in range(first, last + 1):
                    m.tube([toward(i) * 5.4 + UP * (climb(i) + .7), toward(i) * 5.33 + UP * (climb(i) + .71), toward(i) * 5.33 + UP * (climb(i) + .77)], .008, "steel", .9, 6)
        # Bolts around the round windows.
        with m.small():
            for j in range(TURN):
                if WALLS.get(j, "port") == "port":
                    with m.at(ry=SECTOR * (j + .5)):
                        for q in range(10):
                            t = 2 * math.pi * (q + .5) / 10
                            bolt(m, math.cos(t) * .8, 9.9 + math.sin(t) * .8, 8.6 * math.cos(math.radians(SECTOR / 2)) + .135, .016)
        # The way in, painted on the floor.
        d, e = toward(-8) * 2.6 + UP * .006, toward(-8) * 5.5 + UP * .006
        out = toward(-2) * .12
        m.face([d, d + out, e + out, e][::-1], "paint_yellow", 0.95)
        m.face([d, d + out, e + out, e], "paint_yellow", 0.95)
    look(at(trim))


def _height(at, p, q, r, s):
    """The height of the two triangles pqr and prs under a point."""
    for a, b, c in ((p, q, r), (p, r, s)):
        n = np.cross(b - a, c - a)
        y = a[1] - (n[0] * (at[0] - a[0]) + n[2] * (at[2] - a[2])) / n[1]
        flat = lambda u, v: (v[0] - u[0]) * (at[2] - u[2]) - (v[2] - u[2]) * (at[0] - u[0])
        sides = [flat(a, b), flat(b, c), flat(c, a)]
        if min(sides) >= -1e-6 or max(sides) <= 1e-6:
            return y
    return p[1]


def _placed(m, draw):
    with m.at(TX, 0, 0):
        draw(m)


def _rim(r, i):
    d = toward(i)
    return (TX + d[0] * r, d[2] * r)


# --- The bridge between the towers ---

def bridge():
    """Closed, with a round well in the middle: the core comes down through it."""
    well, half = 2.0, 8.6 * math.sin(math.radians(15))
    out = half / math.sin(math.radians(30))
    ix = out * math.cos(math.radians(30))
    arms = [i for i in range(TURN) if i not in (4, 5, 6, 7, 16, 17, 18, 19)]

    def draw(m):
        ring = lambda y0, y1, top, low: revolve(m, [(well, y0), (out, y0), (out, y1), (well, y1)], 0, TURN, BOARD, (False, False), mats={2: top, 0: low, 3: RAW})
        ring(7.6, HIGH, "paving", RAW)
        ring(12.1, ROOF, "paving", RAW)
        for s in (0, 180):
            with m.at(ry=s):
                inner = [(out * math.sin(math.radians(a)), out * math.cos(math.radians(a))) for a in (60, 75, 90, 105, 120)]
                for y0, y1, r in ((7.6, HIGH, 8.6), (12.1, ROOF, 8.95)):
                    # From the lantern's far corner back to its near one, then along the tower.
                    pts = [*inner, *[_rim(r, i) for i in (17, 18, 19)]]
                    slab(m, pts, y0, y1, "paving", BOARD, RAW, open_edges=(0, 1, 2, 3, 5, 6))
                for z in (-half, half):
                    x1 = _rim(8.6, 17)[0]
                    wins = [hole(4.35, 6.05, 9.1, 11.2, 0.3, None, None), hole(6.65, 8.3, 9.1, 11.2, 0.3, None, None)]
                    zz = (z - 0.3, z) if z > 0 else (z, z + 0.3)
                    thin_wall(m, ix, x1, HIGH, 12.1, *zz, BOARD, wins)
                for x in (4.05, 6.35, 8.45):
                    for z in (-1, 1):
                        a, b = sorted((z * half, z * (half + 0.32)))
                        mass(m, x - .2, x + .2, 6.9, ROOF + 0.35, a, b, RAW, grid=None, drips=1, skip="+z" if z < 0 else "-z")
                    mass(m, x - .2, x + .2, 6.9, 7.62, -half, half, RAW, grid=None, drips=0, skip="+y+z-z")
        for j in arms:
            for y0, y1 in ((HIGH, 9.0), (11.3, 12.1)):
                revolve(m, [(out - .3, y0), (out, y0), (out, y1), (out - .3, y1)], j, j + 1, BOARD, (False, False), (0,) if y0 == HIGH else (2,))
            if j % 2 == 0:
                with m.at(ry=SECTOR * j):
                    mass(m, -.14, .14, 9.0, 11.3, out - .3, out, RAW, grid=None, drips=0, skip="+y-y")
        # The posts at both ends of the round wall.
        for i in (4, 8, 16, 20):
            with m.at(ry=SECTOR * i):
                mass(m, -.14, .14, HIGH, 12.1, out - .3, out - .02, RAW, grid=None, drips=0, skip="+y-y")
    k.thing("Bridge", "Bridge", draw, both=False)

    def under(m):
        for s in (0, 180):
            with m.at(ry=s):
                for z, r, mat in ((-1.5, .11, "steel"), (-1.2, .08, "rust"), (-0.95, .08, "steel"), (1.35, .13, "steel")):
                    m.tube([(4.25, 7.38, z), (8.55, 7.38, z)], r, mat, 0.85, 10)
                    for x in np.arange(4.9, 8.4, 1.1):
                        m.tube([(x, 7.38, z), (x + .06, 7.38, z)], r * 1.3, mat, 0.75, 10)
    k.thing("Bridge", "Pipes", under, both=False)

    def trim(m):
        for y in (7.6, 12.1):
            m.tube([toward(i) * (well + .03) + UP * (y + .06) for i in range(TURN + 1)], 0.05, "paint_yellow", 0.95, 8, caps=False)
        for y in (HIGH, ROOF):
            for i in range(TURN):
                a, b = toward(i), toward(i + 1)
                m.face([a * well + UP * (y + .006), a * (well + .22) + UP * (y + .006), b * (well + .22) + UP * (y + .006), b * well + UP * (y + .006)], "paint_yellow", 0.95)
        for i in range(0, TURN, 2):
            with m.at(ry=SECTOR * (i + .5)):
                with m.at(0, 7.6, 3.2, basis=turn((1, 0, 0), 90)):
                    wall_lamp(m, 0.6, 0.22)
                with m.at(0, 12.1, 3.2, basis=turn((1, 0, 0), 90)):
                    wall_lamp(m, 0.5, 0.2)
        for s in (0, 180):
            with m.at(ry=s):
                for x in (5.2, 7.4):
                    with m.at(x, 12.1, 0, basis=turn((1, 0, 0), 90)):
                        wall_lamp(m, 1.2, 0.2)
        # The two ends of the map show on the bridge as well.
        for i in arms:
            red = i < 4 or i >= 20
            a, b = (toward(q) * (out + .012) + UP * 7.85 for q in (i, i + 1))
            strip_light(m, a, b, "glow_red" if red else "glow_blue", 0.07)
    trim(m)


def thin_wall(m, x0, x1, y0, y1, z0, z1, mat, wins, grid=(0, 0), tint=1.0):
    """A wall between two rooms with openings right through: sides, reveals, no ends."""
    for z, ry in ((z1, 0), (z0, 180)):
        local = [{**o, "x0": (o["x0"] - x0 if ry == 0 else x1 - o["x1"]), "x1": (o["x1"] - x0 if ry == 0 else x1 - o["x0"]), "y0": o["y0"] - y0, "y1": o["y1"] - y0,
                  "d": z1 - z0 if ry == 0 else 0, "sd": z1 - z0 if ry == 0 else 0} for o in wins]
        with m.at(x0 if ry == 0 else x1, y0, z, ry=ry):
            panels(m, x1 - x0, y1 - y0, mat, local, grid, (0, 0), "....", tint, drips=2)


# --- The right side: a walkway, a wall to run along, and the stacked blocks ---

def upright(name, a, b, y, h):
    """A free wall from a to b, seen from above, with a steep top nobody can stand on."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    long, ry = math.hypot(dx, dz), math.degrees(math.atan2(dx, dz))

    def draw(m):
        with m.at((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2, ry=ry):
            mass(m, -.25, .25, y, y + h, -long / 2, long / 2, BOARD, skip="+y", grid=(3, 0), drips=9, tint=1.03)
            m.prism([(-.25, y + h), (.25, y + h), (0, y + h + .45)], -long / 2, long / 2, RAW)
            with m.thin():
                for s in (-1, 1):
                    for yy, mat in ((y + 0.35, "paint_red"), (y + h - 0.3, "glow_red")):
                        m.beam((s * .255, yy, -long / 2 + .1), (s * .255, yy, long / 2 - .1), 0.03, 0.16 if mat == "paint_red" else 0.05, mat, up=(0, 1, 0))
    thing("HighRun", name, draw)


def walkway():
    g = "HighRun"
    x0, x1 = 10.6, 14.2
    rim = [_rim(5.6, i) for i in (-2, -3, -4, -5)]

    def draw(m):
        slab(m, [(x1, 11.0), rim[0], rim[1], rim[2], rim[3], (x0, rim[3][1]), (x0, 11.0)], DECK - .25, DECK, "grating", "steel", "rust", open_edges=(1, 2, 3), tint=0.95)
        for x in (x0 + .5, x1 - .5):
            for z in (6.4, 10.4):
                mass(m, x - .25, x + .25, 0, DECK - .24, z - .25, z + .25, RAW, skip="-y+y", grid=None, drips=0)
        for x in (x0 + .5, x1 - .5):
            m.beam((x, DECK - .36, 5.6), (x, DECK - .36, 10.9), 0.16, 0.22, "steel", 0.8)
        rail(m, [(x0, DECK, 1.5), (x0, DECK, 6)], 1)
        rail(m, [(x0, DECK, 9), (x0, DECK, 11.4)], 1)
        rail(m, [(x1, DECK, 5.0), (x1, DECK, 6.5)], -1)
    thing(g, "Walkway", draw)
    block(g, "RampBase", x0, x1, DECK - .5, DECK, 11.0, 14.8, RAW, grid=None, top=RAW, drips=1)
    post(g, "RampLeg", 12.4, 13.6, 0, DECK - .5, 1.1, BOARD)
    k.launch("Launch", "Run", (12.4, DECK, 14.8), 180, 3.6, 2.4, draw=draw_launch())
    upright("Wall", (13.9, 16.8), (5.9, 33), 6.8, 5.8)
    for n, x, z, y in (("A", 13.35, 17.9, 0), ("B", 6.4, 32, DECK)):
        block(g, "WallLeg" + n, x - .24, x + .24, y, 6.82, z - .24, z + .24, RAW, grid=None, skip="+y-y")
    # The spur to the deck in front of the ring.
    for n, a, b, c, d in (("SpurA", 5.4, 10.6, 6, 9), ("SpurB", 5.4, 8.6, 9, 22)):
        span(g, n, a, b, DECK - .25, DECK, c, d)
        look(lambda m, q=(a, b, c, d): grated_deck(m, q[0], q[1], DECK, q[2], q[3]))

    def rails(m):
        rail(m, [(5.4, DECK, 11.4), (5.4, DECK, 6), (10.5, DECK, 6)], 1)
        rail(m, [(8.6, DECK, 9.1), (8.6, DECK, 15)], -1)
        rail(m, [(5.4, DECK, 21.6), (5.4, DECK, 16)], 1)
    thing(g, "SpurRails", rails)
    for i, (x, z) in enumerate(((5.9, 6.6), (8.1, 13.2), (5.9, 18.4))):
        post(g, f"SpurLeg{i}", x, z, 0, DECK - .24, 0.55, "steel", drips=0)


def stacks():
    """Two floors and a roof, blocks upon blocks, with a steel way to the tower's round room."""
    g = "Stacks"
    vent = lambda a, b, y0, y1: hole(a, b, y0, y1, 0.3, louvre(), "void", 0.06)
    deck(g, "Floor", 15, 30, 9, 31, skip="+x", drips=6)
    deck(g, "Porch", 14.2, 19, 6.4, 9, skip="+z", drips=2)
    deck(g, "Link", 9, 15, 23.6, 27.6, skip="+x-x", drips=2)
    k.two(g, "StairsEast", (28.2, 0, 4.5), (3.6, DECK, 9), 180, True, stair_look)
    thing(g, "StairsBack", lambda m: _at(m, (20, 0, 35), 0, lambda q: steel_stairs(q, 4, DECK, 8)))
    thing(g, "StairsRoof", lambda m: _at(m, (16.8, DECK, 25), 0, lambda q: steel_stairs(q, 2.4, HIGH - DECK, 8)))
    span(g, "Landing", 15.6, 18, HIGH - .25, HIGH, 17.4, 21)
    look(lambda m: grated_deck(m, 15.6, 18, HIGH, 17.4, 21))

    # Below: rooms between walls, open at both ends.
    low = lambda name, x0, x1, z0, z1, holes=None, mat=BOARD, carved=None: block(g, name, x0, x1, 0, DECK - .4, z0, z1, mat, skip="-y+y", grid=(2.5, 0), holes=holes, carved=carved, drips=2)
    low("LowWestA", 15, 15.5, 9.4, 14.6, {"-x": [vent(11, 13.4, 1.0, 2.4)], "+x": [hole(10.2, 12.8, 0.9, 2.3, 0.15, pipes(4, 0.06, across=True), DARK, hard=True)]}, carved={"-x": [ribbed(9.7, 10.8, .35, 3.2), ribbed(13.6, 14.35, .35, 3.2)], "+x": [ribbed(13.1, 14.35, .35, 3.2)]})
    low("LowWestB", 15, 15.5, 18.6, 24.4, {"-x": [hole(19.4 + 1.2 * i, 19.9 + 1.2 * i, 0.9, 2.8, 0.2, glass(2)) for i in range(4)]}, carved={"+x": [ribbed(18.9, 21.4, .35, 3.2), ribbed(21.6, 24.1, .35, 3.2)]})
    low("LowMid", 20.6, 23.6, 17.4, 18.0, {"-z": [vent(21.2, 23.0, 0.8, 2.6)]}, carved={"+z": [ribbed(20.85, 23.35, .35, 3.2)]})
    low("LowBack", 24.2, 29.99, 24.6, 25.0, {"-z": [hole(25.0, 26.2, 0, 2.4, 0.2, door(21), "void", 0.12), vent(27, 29.2, 1.1, 2.5)], "+z": [hole(25.6, 28.8, 1.0, 2.2, 0.15, glass(0.8))]})
    for i, (x, z) in enumerate(((15.6, 30.4), (22.8, 30.4), (29.4, 30.4), (22.5, 10.0), (15.6, 7.4), (26.0, 14.0), (18.6, 21.6))):
        post(g, f"Post{i}", x, z, 0, DECK - .4, 0.8, BOARD)
    block(g, "Tank", 27.2, 29.99, 0, 2.4, 19.4, 22.6, "paint_red", grid=None, tint=0.95, holes={"-x": [hole(19.9, 20.8, 0.4, 2.0, 0.12, louvre(), "void", 0.06), hole(21.2, 22.1, 0.4, 2.0, 0.12, louvre(), "void", 0.06)]}, drips=0, skip="-y")
    block(g, "CrateA", 17.4, 19.6, 0, 1.2, 25.6, 27.6, RAW, grid=None, drips=0, skip="-y")

    # The room above.
    x0, x1, z0, z1, y = 20.5, 30, 14.5, 27.5, 7.5
    win = lambda a, b, c, d: hole(a, b, c, d, 0.4, None, None)

    def room(m):
        turned = lambda x, zz0, zz1, wins: _turned_wall(m, x, zz0, zz1, wins)
        turned(x0, z0, z1, [win(19.0, 21.6, DECK, 6.7), win(23.0, 26.4, 5.0, 6.4), win(15.6, 17.8, 5.0, 6.4)])
        thin_wall(m, x0 + .4, x1, DECK, y, z0, z0 + .4, BOARD, [win(25.6, 28.4, DECK, 6.7), win(21.8, 24.2, 5.0, 6.4)])
        thin_wall(m, x0 + .4, x1, DECK, y, z1 - .4, z1, BOARD, [win(21.6, 24.2, DECK, 6.7), win(25.6, 29, 5.0, 6.4)])
        for z, ry in ((z0, 180), (z1, 0)):
            with m.at(x0 + (0.4 if ry else 0), DECK, z, ry=ry):
                m.quad((0, 0, 0), (.4, 0, 0), (.4, y - DECK, 0), (0, y - DECK, 0), BOARD)
    thing(g, "Room", room)
    block(g, "Roof", 18, 30, 7.5, HIGH, 13, 29, BOARD, skip="+x", top="paving", top_grid=(4, 4), bottom=RAW, grid=(2.5, 0), drips=10)

    def struts(m):
        for z in (15.2, 18.2, 22.4, 27.0):
            with m.at(x0, 0, z, ry=180):
                bracket(m, 5.9, 7.52, 2.2, 0.4, 0.6)
        for x in (21.2, 25.0, 29.0):
            with m.at(x, 0, z1, ry=-90):
                bracket(m, 6.75, 7.52, 1.2, 0.35, 0.45)
    thing(g, "Struts", struts)
    block(g, "Upper", 24.6, 30, HIGH, 11.6, 16.5, 25.0, BOARD, skip="+x-y", grid=(2.5, 3), drips=6,
          holes={"-x": [hole(17.3, 19.7, 9.5, 10.5, 0.4, glass(0.8), "window_warm"), hole(20.6, 21.8, HIGH, 10.4, 0.3, door(22), "void", 0.12), hole(22.6, 24.4, 9.3, 10.7, 0.3, louvre(), "void", 0.06)], "-z": [hole(25.6, 28.8, 9.6, 10.4, 0.4, glass(0.8))], "+z": [hole(25.6 + i * 1.1, 26.0 + i * 1.1, 8.9, 10.9, 0.35, glass(2)) for i in range(4)]})
    thing(g, "Units", units)

    def desk(m):
        """A row of cabinets with small lights, and a bench."""
        mass(m, 29.2, 29.98, DECK, DECK + 2.1, 15.6, 19.2, "steel", skip="-y+x", grid=(1.2, 0), drips=0, tint=1.15, dirt=(0, .1),
             holes={"-x": [hole(15.9 + 1.2 * i, 16.5 + 1.2 * i, DECK + .35, DECK + 1.1, .1, louvre(step=.1), "void", .05) for i in range(3)]})
        with m.thin():
            for i in range(3):
                with m.at(29.2, DECK + 1.55, 16.2 + 1.2 * i, ry=-90):
                    m.box((.5, .3, .02), "window_dark", 1, skip="-z")
                    for j, mat in enumerate(("glow_red", "lamp", "paint_yellow", "lamp")):
                        with m.at(-.18 + .12 * j, -.1, .0):
                            m.box((.05, .05, .02), mat, 1, skip="-z")
        mass(m, 25.2, 27.4, DECK, DECK + .9, 22.8, 23.6, RAW, skip="-y", grid=None, drips=0)
        for i in range(4):
            m.beam((x0 + .42, y - .16, 17.6 + 2.4 * i), (x1 - .02, y - .16, 17.6 + 2.4 * i), .35, .34, RAW, .95)
    thing(g, "Desk", desk)

    look(lambda m: slats(m, 25.28, 27.32, DECK + .9, 22.85, 23.55))

    def ducts(m):
        mass(m, 16.2, 17.0, 2.95, DECK - .39, 10.2, 29.6, "steel", skip="+y", grid=(0, 1.6), drips=0, tint=1.15, dirt=(0, 0))
        with m.thin():
            for z in np.arange(11, 29.5, 1.6):
                with m.at(16.6, 2.93, z):
                    m.box((.88, .58, .06), "steel", .8, skip="+y")
            for z in (13.4, 19.8, 26.2):
                with m.at(17.0, 3.08, z, ry=90):
                    m.box((.7, .3, .02), "void", 1, skip="-z")
                    for q in range(4):
                        m.quad((-.35, .03 + q * .07, .03), (.35, .03 + q * .07, .03), (.35, .08 + q * .07, .021), (-.35, .08 + q * .07, .021), "steel", 1)
    thing(g, "Ducts", ducts)

    # The high way to the tower.
    a, b, c = _rim(8.6, 2), _rim(8.6, 3), _rim(8.6, 4)

    def high(m):
        slab(m, [(c[0], 13.0), c, b, a, (a[0], 13.0)], HIGH - .25, HIGH, "grating", "steel", "steel", open_edges=(1, 2, 4), tint=0.95)
        for x in (a[0] + .3, c[0] - .3):
            m.beam((x, HIGH - .38, 7.2 if x < 22 else 5.2), (x, HIGH - .38, 12.95), 0.16, 0.26, "steel", 0.8)
        for z in (8.6, 10.2, 11.8):
            m.beam((a[0] + .1, HIGH - .3, z), (c[0] - .1, HIGH - .3, z), 0.1, 0.12, "steel", 0.7)
        rail(m, [(a[0], HIGH, 12.9), (a[0], HIGH, a[1] + .45)], -1, "steel")
        rail(m, [(c[0], HIGH, 12.9), (c[0], HIGH, c[1] + .45)], 1, "steel")
    thing(g, "HighWay", high)

    def rails(m):
        rail(m, [(18.0, HIGH, 28.9), (29.9, HIGH, 28.9)], -1)
        rail(m, [(18.05, HIGH, 28.8), (18.05, HIGH, 21.1)], 1)
        rail(m, [(18.05, HIGH, 17.3), (18.05, HIGH, 13.05), (21.2, HIGH, 13.05)], 1)
        rail(m, [(24.6, HIGH, 13.05), (29.9, HIGH, 13.05)], 1)
        rail(m, [(15.65, HIGH, 21), (15.65, HIGH, 17.45), (18, HIGH, 17.45)], 1)
        rail(m, [(15.05, DECK, 12.6), (15.05, DECK, 17.4)], -1)
        rail(m, [(15.05, DECK, 27.8), (15.05, DECK, 30.95), (17.9, DECK, 30.95)], -1)
        rail(m, [(22.1, DECK, 30.95), (29.9, DECK, 30.95)], -1)
        rail(m, [(19.05, DECK, 9.05), (26.2, DECK, 9.05)], 1)
        rail(m, [(14.3, DECK, 6.45), (18.95, DECK, 6.45), (18.95, DECK, 8.9)], 1)
        rail(m, [(9.1, DECK, 23.65), (14.9, DECK, 23.65)], 1)
        rail(m, [(9.1, DECK, 27.55), (14.9, DECK, 27.55)], -1)
    thing(g, "Rails", rails)

    def lights(m):
        for x, z in ((18, 12), (18, 16), (18, 23), (18, 29), (25, 12), (26, 18), (26, 28)):
            with m.at(x, DECK - .4, z, basis=turn((1, 0, 0), 90)):
                wall_lamp(m, 1.3, 0.2)
        for x, z in ((23, 16.4), (27, 16.4), (23, 21.2), (27, 21.2), (23, 26), (27, 26)):
            with m.at(x, 7.5, z, basis=turn((1, 0, 0), 90)):
                wall_lamp(m, 1.3, 0.2)
        with m.at(x0, 6.95, 20.3, ry=-90):
            digits(m, 2, 0.42, "paint_red")
        strip_light(m, (17.99, 7.7, 13.1), (17.99, 7.7, 28.9))
        for z in (12.5, 27.0):
            with m.at(15, 2.6, z, ry=-90):
                wall_lamp(m)
        for i in range(3):
            m.tube([(x0 + .5, 7.36 - i * .02, 14.98 + i * .22), (29.9, 7.36 - i * .02, 14.98 + i * .22)], .06, "rust" if i == 1 else "steel", 0.85, 8)
            m.tube([(15.7, 3.38, 28.6 + i * .3), (29.8, 3.38, 28.6 + i * .3)], .07, "rust" if i == 2 else "steel", 0.85, 8)
    look(lights)


def units(m):
    """Machines on the roof, as cover."""
    for x, z, ry in ((20.6, 26.4, 0), (22.6, 14.9, 90)):
        with m.at(x, HIGH, z, ry=ry):
            mass(m, -.9, .9, 0, 1.25, -.6, .6, "steel", grid=None, drips=0, skip="-y", tint=1.1,
                 holes={"+z": [hole(-.75, .75, .2, 1.05, .12, louvre(step=.1), "void", 0.06)], "-z": [hole(-.75, .75, .2, 1.05, .12, louvre(step=.1), "void", 0.06)]})
            for x2 in (-.45, .45):
                with m.at(x2, 1.25, 0):
                    m.lathe([(.36, 0), (.36, .1), (.3, .1), (.3, .02)], "steel", 0.8, 16, smooth=False, caps=False)
                    m.quad((-.25, .03, .25), (.25, .03, .25), (.25, .03, -.25), (-.25, .03, -.25), "void")
    for z in (17.6, 19.0):
        with m.at(27.0, 11.6, z + 2):
            m.cylinder(.4, .8, "steel", .9, 12)
            with m.at(0, .8, 0):
                m.lathe([(.55, 0), (.55, .1), (0, .4)], "steel", .85, 12, smooth=False)


def _at(m, p, ry, draw):
    with m.at(*p, ry=ry):
        draw(m)


def _turned_wall(m, x, z0, z1, wins):
    """thin_wall() along Z, from x to x + 0.4."""
    with m.at(x, 0, z1, ry=90):
        flip = [{**o, "x0": z1 - o["x1"], "x1": z1 - o["x0"]} for o in wins]
        thin_wall(m, 0, z1 - z0, DECK, 7.5, 0, .4, BOARD, flip)


# --- The left side: a lane between two slopes ---

RIDGE = [(-20.6, 13.8, 9.9), (-22.0, 12.2, 13.8), (-20.8, 9.9, 18.6), (-16.4, 9.1, 22.8), (-11.2, 10.2, 27), (-7, 12.6, 32)]
SLOPE = [(-30, 9.8, 5.0), (-30, 8.2, 12), (-30, 6.3, 20), (-30, 5.2, 27), (-30, 5.0, 31)]


def draw_ridge(m, cuts):
    """A folded concrete roof. The seams follow the cast sections."""
    run = 0.0
    size = TILE[RAW]
    for n, (a, b) in enumerate(zip(cuts, cuts[1:])):
        long = float(np.linalg.norm(b[0] - a[0]))
        for i in range(3):
            j = (i + 1) % 3
            mat, tone = (RAW, 1.05 if n % 2 else 1.0) if i != 1 else (BOARD, 0.85)
            wide = [float(np.linalg.norm(q[i] - q[j])) for q in (a, b)]
            uv = {"ai": (run / size, 0), "bi": ((run + long) / size, 0), "bj": ((run + long) / size, wide[1] / size), "aj": (run / size, wide[0] / size)}
            m.face([a[i], b[j], b[i]], mat, tone, uvs=[uv["ai"], uv["bj"], uv["bi"]])
            m.face([a[i], a[j], b[j]], mat, tone, uvs=[uv["ai"], uv["aj"], uv["bj"]])
        run += long
        # A joint across the roof, every second section.
        if n % 2 == 1:
            for i, j in ((0, 1), (2, 0)):
                normal = unit(np.cross(a[j] - a[i], b[i] - a[i]))
                way = unit(b[i] - a[i]) * 0.035
                m.face([a[i] + normal * .006 - way, a[j] + normal * .006 - way, a[j] + normal * .006 + way, a[i] + normal * .006 + way], DARK, 0.85)
        # Steel along both lower edges, and a line of light on top.
        for i in (1, 2):
            m.beam(a[i] + UP * .02, b[i] + UP * .02, 0.05, 0.09, "steel", 0.9)
        m.beam(a[0], b[0], 0.07, 0.05, "glow_red" if n % 3 else "steel")
    m.face([cuts[0][0], cuts[0][2], cuts[0][1]], BOARD, 0.95)
    m.face([cuts[-1][0], cuts[-1][1], cuts[-1][2]], BOARD, 0.95)


def lane():
    ridge = smooth(RIDGE, 5)
    k.surf("Surf", "Ridge", ridge, 3.2, 4.6, draw_ridge)
    cuts = surf_cuts(ridge, 3.2, 4.6)

    def fins(m):
        """The legs: wide below, like a dam's."""
        for i in (4, 13):
            top, foot1, foot2 = cuts[i]
            way = unit(vec(*(cuts[i + 1][0] - cuts[i - 1][0])) * vec(1, 0, 1))
            with m.at(top[0], 0, top[2], ry=math.degrees(math.atan2(way[0], way[2]))):
                h = top[1] - 4.6 + 0.12
                m.prism([(-1.0, 0), (1.0, 0), (1.7, h), (-1.7, h)], -.45, .45, BOARD, 0.97)
                m.core([(x * s, y, z) for x, y in ((.96, .03), (1.64, h - .03)) for s in (-1, 1) for z in (-.42, .42)])
                with m.thin():
                    for s in (-1, 1):
                        with m.at(0, 0.0, s * .45, ry=0 if s > 0 else 180):
                            m.box((1.1, 0.5, 0.05), RAW, 0.9, 0.02, skip="-z-y")
                            with m.at(0, 2.2, 0):
                                digits(m, 31 + i % 3, 0.55, "paint_red")
    thing("Surf", "RidgeLegs", fins)

    # The outer wall slopes too: half a ridge, on a massive foot.
    slope = [tuple(q) for q in SLOPE]
    k.surf("Surf", "Slope", slope, 3.2, 4.6, draw_slope)

    def foot(m):
        c = surf_cuts(slope, 3.2, 4.6)
        side = [q[2] if q[2][0] > -30 else q[1] for q in c]
        for a, b in zip(side, side[1:]):
            m.quad((a[0], 0, b[2]), (a[0], 0, a[2]), a, b, BOARD, 0.95)
            m.core([(x, y, q[2]) for q in (a, b) for x in (-29.97, q[0] - .04) for y in (.02, q[1] - .02)] + [(-29.97, q[1] + 4.45, q[2]) for q in (a, b)])
        for q, back in ((side[0], True), (side[-1], False)):
            m.quad((-30, 0, q[2]), (q[0], 0, q[2]), q, (-30, q[1], q[2]), BOARD, 0.95, flip=back)
        for a, b in zip(side, side[1:]):
            m.quad((-30, a[1], a[2]), (-30, b[1], b[2]), b, a, BOARD, 0.9)
            m.quad((-30, 0, a[2]), (-30, 0, b[2]), (-30, b[1], b[2]), (-30, a[1], a[2]), BOARD)
        with m.thin():
            for a, b in zip(side, side[1:]):
                for t in np.arange(0.15, 1.0, 0.33):
                    p = a + (b - a) * t
                    if p[1] > 1.2:
                        m.beam((p[0] + .01, 0, p[2]), (p[0] + .01, p[1] - .08, p[2]), 0.05, 0.035, RAW, 0.8, up=(0, 0, 1))
                m.beam(a + vec(.02, -.03, 0), b + vec(.02, -.03, 0), 0.06, 0.09, "steel", 0.9)
            for z in (7.5, 11.5):
                with m.at(side[0][0], 0, z, ry=90):
                    with m.at(0, 2.5, 0.0):
                        wall_lamp(m)
    thing("Surf", "SlopeFoot", foot)

    g = "Lane"
    for i, (x, z) in enumerate(((-15.5, 9.4), (-18.6, 14.6), (-24.6, 18.6), (-22.8, 24.2), (-21.4, 30.4))):
        pad(g, f"Hop{i}", x, z)
    k.launch("Launch", "Lane", (-22.5, 0, 41), 180, 8, 4, 0.05, draw_launch())
    block(g, "Block", -27, -18, 0, 4, 41, 47, BOARD, skip="-y", top="paving", top_grid=(4, 4), grid=(3, 0), drips=5, carved={"+x": [ribbed(46.3, 46.8, .35, 3.6)], "-x": [ribbed(41.3, 46.7, 2.7, 3.7)]},
          holes={"+z": [hole(-25.8, -23.6, 0, 2.5, 0.3, door(18), "void", 0.12), hole(-22.4, -19.2, 1.0, 2.6, 0.3, louvre(), "void", 0.06)], "+x": [hole(42 + 1.2 * i, 42.5 + 1.2 * i, 1.0, 3.0, 0.3, glass(2)) for i in range(4)], "-x": [hole(42, 46, 1.4, 2.4, 0.35, glass(1))]})
    block(g, "BlockCover", -24.4, -20.6, 4, 5.1, 45.4, 46.2, RAW, skip="-y", grid=None, drips=0)


def draw_slope(m, cuts):
    run, size = 0.0, TILE[PANEL]
    for n, (a, b) in enumerate(zip(cuts, cuts[1:])):
        foot = 2 if a[2][0] > a[1][0] else 1
        parts = 4
        for t in range(parts):
            p = [a[0] + (b[0] - a[0]) * (t + q) / parts for q in (0, 1)]
            f = [a[foot] + (b[foot] - a[foot]) * (t + q) / parts for q in (0, 1)]
            long, tall = float(np.linalg.norm(p[1] - p[0])), 5.6
            tone = 0.95 + 0.09 * m.r.random()
            uv = [(run / size, 0), (run / size, tall / size), ((run + long) / size, tall / size), ((run + long) / size, 0)]
            dark, light = np.full(3, tone * 0.82), np.full(3, tone)
            m.face([p[0], f[0], f[1], p[1]], RAW, [dark, light, light, dark], uvs=uv, flip=foot == 2)
            run += long
            normal = unit(np.cross(f[0] - p[0], p[1] - p[0])) * (-1 if foot == 2 else 1)
            way = unit(p[1] - p[0]) * .03
            m.face([p[0] + normal * .006 - way, f[0] + normal * .006 - way, f[0] + normal * .006 + way, p[0] + normal * .006 + way], DARK, 0.85, flip=foot == 2)
    for q, back in ((cuts[0], True), (cuts[-1], False)):
        foot = 2 if q[2][0] > q[1][0] else 1
        m.face([(-30, q[foot][1], q[0][2]), q[foot], q[0]], BOARD, 0.95, flip=back)


def pad(g, name, x, z, size=3.4, h=0.5):
    """A low block to hop on. Its corners are cut and its edge is painted."""
    def draw(m):
        s = size / 2
        c = 0.5
        with m.at(x, 0, z):
            o = [(s, s - c), (s, -s + c), (s - c, -s), (-s + c, -s), (-s, -s + c), (-s, s - c), (-s + c, s), (s - c, s)]
            slab(m, o, 0, h, RAW, BOARD, tint=1.03)
            m.core([(a * .97, y, b * .97) for a, b in o for y in (.02, h - .03)])
            with m.thin():
                q = [(a * .93, b * .93) for a, b in o]
                r = [(a * .87, b * .87) for a, b in o]
                for i in range(8):
                    j = (i + 1) % 8
                    m.face([(q[i][0], h + .005, q[i][1]), (q[j][0], h + .005, q[j][1]), (r[j][0], h + .005, r[j][1]), (r[i][0], h + .005, r[i][1])], "paint_yellow", 0.95)
                    m.beam((o[i][0], .08, o[i][1]), (o[j][0], .08, o[j][1]), 0.03, 0.16, DARK, 0.9)
    thing(g, name, draw)


# --- The middle ---

def middle():
    g = "Middle"

    def seats(m):
        """Curved steps to sit on and to run up, high at the back: cover from behind."""
        first, last = -5, -1
        r0, r1, h = 8.2, 10.7, 1.2
        with m.unseen():
            revolve(m, [(r0, 0), (r1 + .5, 0), (r1 + .5, h), (r1, h)], first, last, RAW, skip=(0,), filled=True)
        with m.thin():
            n = 8
            outline = [(r0, 0), (r1 + .5, 0), (r1 + .5, h)]
            for i in range(n, 0, -1):
                outline += [(r0 + (r1 - r0) * i / n, h * i / n), (r0 + (r1 - r0) * i / n, h * (i - 1) / n)]
            revolve(m, outline, first, last, BOARD, skip=(0,), mats={q: RAW for q in range(2, 18, 2)})
    thing(g, "Seats", seats)

    def planter(m):
        """A drum of fins around a round trough, like a fountain."""
        with m.at(8.6, 0, 3.4):
            m.core([toward(i) * 1.1 + UP * y for i in range(TURN) for y in (.02, .72)])
            m.lathe([(1.15, 0), (1.15, .95), (.95, .95), (.95, .75)], DARK, 1, 24, smooth=False, caps=False)
            m.face([toward(-i) * .95 * 1.0 + UP * .75 for i in range(TURN)][::-1], "leaves", 0.6)
            for i in range(TURN):
                with m.at(ry=SECTOR * i):
                    with m.at(0, .12 + (.06 if i % 2 else 0), 1.2):
                        m.box((.17, .98, .2), RAW, .92 + .12 * m.r.random())
            shrub(m, 0, .74, 0, .5, .62, .5, 260)
            for i in range(9):
                d = toward(i * 24 / 9 + .4)
                fern(m, d[0] * .68, .74, d[2] * .68, .42, 11)
    thing(g, "Planter", planter)

    def posts(m):
        for x, z in ((-10.6, 12.6), (10.0, 20.0), (-19.6, 50.6), (19.2, 44.6)):
            with m.at(x, 0, z):
                lamp_post(m, 3.6)
    thing(g, "Lamps", posts)
    block(g, "Bench", -8.6, -8.0, 0, 1.1, 1.2, 4.4, RAW, skip="-y", grid=None, drips=0)
    look(lambda m: slats(m, -8.57, -8.03, 1.1, 1.3, 4.3))


# --- The corners behind the ring, and blocks in the air to swing from ---

def corners():
    g = "Corners"

    def trough(m, x0, x1, z0, z1, h):
        mass(m, x0, x1, 0, h, z0, z1, BOARD, skip="-y+y", grid=None, drips=0)
        for a, b, c, d in ((x0 + EDGE, x1 - EDGE, z0 + EDGE, z0 + .18), (x0 + EDGE, x1 - EDGE, z1 - .18, z1 - EDGE), (x0 + EDGE, x0 + .18, z0 + .18, z1 - .18), (x1 - .18, x1 - EDGE, z0 + .18, z1 - .18)):
            m.quad((a, h, d), (b, h, d), (b, h, c), (a, h, c), RAW)
        a, b, c, d = x0 + .18, x1 - .18, z0 + .18, z1 - .18
        m.quad((a, h - .1, d), (b, h - .1, d), (b, h - .1, c), (a, h - .1, c), "leaves", 0.5)
        for p, q in (((a, d), (a, c)), ((a, c), (b, c)), ((b, c), (b, d)), ((b, d), (a, d))):
            m.quad((q[0], h - .1, q[1]), (p[0], h - .1, p[1]), (p[0], h, p[1]), (q[0], h, q[1]), RAW, 0.8, flip=True)
        bed(m, a + .03, b - .03, c + .03, d - .03, h - .1)
        for side, at, lo, hi in (("+z", z1, x0, x1), ("-z", z0, x0, x1), ("+x", x1, z0, z1), ("-x", x0, z0, z1)):
            with onto(m, side, at) as way:
                r = dice(m, side + str(x0))
                for i in range(round((hi - lo) * 1.1)):
                    ivy(m, way * r.uniform(lo + .2, hi - .2), h + .01, r.uniform(.2, .75), i)
        litter(m, x0 - .2, z1 + .2, .35, 14)
        litter(m, x1 + .2, z0 - .2, .35, 10)
    thing(g, "Troughs", lambda m: [trough(m, *q) for q in ((18.4, 22.4, 39.6, 40.8, 1.0), (26.4, 28.6, 45.0, 47.4, 1.1), (-17.6, -16.4, 49.2, 52.4, 1.1), (-28.4, -26.0, 48.6, 49.8, 1.1))])

    def bunker(m):
        mass(m, 19.4, 22.6, 0, 2.3, 47.0, 49.6, BOARD, carved={"+z": [ribbed(19.7, 22.3, .35, 2.0)]}, skip="-y", grid=None, drips=3, top=RAW, holes={"-z": [hole(20.2, 21.8, 1.0, 1.7, .3, louvre(), "void", .06)], "+x": [hole(47.7, 48.8, 0, 2.0, .25, door(13), "void", .12)], "-x": [hole(47.6, 49.0, .8, 1.7, .3, louvre(), "void", .06)]})
        with m.at(20.4, 2.3, 48.3):
            m.lathe([(.3, 0), (.3, .5), (.45, .55), (.45, .75), (0, .95)], "steel", .9, 12, smooth=False)
    thing(g, "Bunker", bunker)


def cables():
    """Yellow hoists on cables between masts. They are there for the grapple."""
    lines = [((-30.3, 17.0, 15.0), (30.3, 17.0, 15.0), [(3.0, "Mid"), (-14.5, "Lane"), (20.0, "Stacks")]),
             ((8.0, 14.6, 45.0), (30.2, 15.6, 45.0), [(17.0, "East")]), ((-8.0, 14.6, 45.0), (-30.2, 15.6, 45.0), [(-17.0, "West")]), ((13.0 + 17.4, 16.4, 32.0), (6.8, 16.6, 34.8), [(20.0, "Room")])]

    def draw(m):
        for a, b, loads in lines:
            a, b = vec(*a), vec(*b)
            for x, name in loads:
                t = (x - a[0]) / (b[0] - a[0])
                p = a + (b - a) * t
                with m.at(p[0], p[1] - 1.3, p[2]):
                    m.box((1.5, 0.95, 1.3), "paint_yellow", 1, .06)
                    with m.thin():
                        for s in (-1, 1):
                            with m.at(s * .45, .95, 0):
                                m.box((.2, .42, .26), "steel", .8, .02, skip="-y")
                            for q in (0, 180):
                                with m.at(ry=q):
                                    with m.at(s * .5, .2, .65):
                                        m.box((.12, .55, .03), DARK, .8, skip="-z")
                        with m.at(0, 0, 0, basis=turn((1, 0, 0), 90)):
                            wall_lamp(m, .8, .5)
        for x, z in ((-30.45, 15.0), (30.45, 15.0), (30.45, 45), (-30.45, 45), (30.45, 32.0)):
            with m.at(x, TOP + .28 if (x, z) != (30.45, 15.0) else TOP + .28, z):
                m.box((.45, 4.6 if z < 40 else 3.2, .45), "steel", .85, .03, skip="-y")
        with m.thin():
            for a, b, _ in lines:
                for up in (0, 0.18):
                    m.tube([vec(*a) + UP * up, vec(*b) + UP * up], .025, "steel", .6, 6)
    thing("Grapple", "Hoists", draw)


shell()
wear()
goal()
tower()
bridge()
walkway()
stacks()
lane()
middle()
corners()
cables()

m.save("brutal")
home = [(-7.2, DECK, 31), (7.2, DECK, 31), (13.2, 0, 32.8), (-13.5, 0, 34.2), (24.5, 0, 35.5), (-24.5, 0, 33.5)]
spawns = [(-7.2, DECK, 29.6), (0, DECK, 50), (24, 0, 51), (-22, 0, 50.8), (18.6, 0, 20), (26, DECK, 20.5), (-25, 0, 29), (-24.6, 0, 12)]
hills = [(0, 0, 0), (0, DECK, 25.5), (0, DECK, -25.5), (25.5, DECK, 21), (-25.5, DECK, -21)]
k.save(["brutal", "brutal_skyline"], (0, DECK, 25.5), spawns, home, hills, (0, 0, HOOP[2]), HOOP, (X + 1, Z + 1),
       targets=[("Stationary", (-4, .01, 8), 1, ""), ("Strafing", (-18, .01, 34), 1, "strafes = true\n"), ("Shooting", (0, DECK + .01, -25), 2, "rotation_degrees = Vector3(0, 180, 0)\n")],
       zones=[(0, DECK, 25.5), (0, 0, 0), (0, DECK, -25.5)])
