"""The map Neon Ward: models/maps/neon.glb, world/neon.tscn and world/neon_targets.tscn.

A block of a city at night. Two railway tracks cross it high up, with a gap between them
through which the core comes down, and a parked train on each: hollow, and a bridge. From
the core, stairs lead up to a platform on either side. Seen from red's home (+Z):
- in the middle the noodle house, with a terrace and the curved ramp to the ring,
- on the left the covered market with a low fast lane, and a glass ridge to surf above it,
- on the right a house with a room and a flat roof, and behind it the back alley with
  balconies, fire stairs and a wall to run along.
So whoever goes along the roofs on the right comes to the other side's glass ridge, and
over that to their ring. Everything is described for the red end.
"""
from neon_parts import *

m = Street((32.0, 28.0))
k = Works("Neon", m, {"paint_red": "paint_blue", "glow_red": "glow_blue"})
span, block, thing, look = k.span, k.block, k.thing, k.look

X, Z = 30, 54
HOOP = (0, 10.8, 38)
# The floors: terraces and balconies, the tracks, the platform and trains, the roofs.
FIRST, TRACK, PLATFORM, ROOF = 4.0, 6.4, 7.0, 10.0
NEAR, FAR = 2.6, 6.9  # The inner and outer edge of a track.


def plain(m, x0, x1, y0, y1, z0, z1, mat, tint=1.0, skip="", top=None, bevel=0.03, color=None):
    """A box from corner to corner."""
    with m.at((x0 + x1) / 2, y0, (z0 + z1) / 2):
        m.box((x1 - x0, y1 - y0, z1 - z0), mat, tint if color is None else color, bevel, top=top, skip=skip)


def box(group, name, x0, x1, y0, y1, z0, z1, mat, tint=1.0, skip="-y", **more):
    """The same as a solid."""
    span(group, name, x0, x1, y0, y1, z0, z1)
    look(lambda m: plain(m, x0, x1, y0, y1, z0, z1, mat, tint, skip, **more), name)


def prop(group, name, x, y, z, ry, draw):
    """A part from neon_parts at a place, for both ends."""
    def placed(m):
        with m.at(x, y, z, ry=ry):
            draw(m)
    thing(group, name, placed)


def windows(a, b, floors, seed, wide=1.25, gap=1.05, tall=1.45, first=.55):
    """Rows of windows on some floors, from a to b."""
    found = []
    n = max(1, int((b - a - first) / (wide + gap)))
    start = a + ((b - a) - n * wide - (n - 1) * gap) / 2
    for y in floors:
        for i in range(n):
            at = start + i * (wide + gap)
            found.append(pane(at, at + wide, y, y + tall, seed))
    return found


# --- Floor ---

def floor():
    k.add("Shell", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))

    def draw(m):
        # Streets, then pavements, the hall, the alley.
        for x0, x1, z0, z1, mat, low, high in (
                (-10, 10, 0, 19, "asphalt", .8, 1.0), (-12, -7, 19, 34, "asphalt", .8, 1.0), (7, 12, 19, 34, "asphalt", .8, 1.0), (-12, 12, 34, 54, "asphalt", .8, 1.0),
                (-30, -10, 0, 10, "street_tiles", .8, 1.0), (10, 30, 0, 9.5, "street_tiles", .8, 1.0), (-12, -10, 10, 19, "street_tiles", .85, 1.0), (10, 12, 9.5, 19, "street_tiles", .85, 1.0),
                (-7, 7, 19, 34, TILES, .75, .9), (-30, -12, 10, 34, TILES, .75, .95), (12, 20, 9.5, 34, "street_tiles", .7, .85), (20, 30, 9.5, 34, "cast_floor", .8, 1.0),
                (-30, -12, 34, 54, "street_tiles", .8, 1.0), (12, 30, 34, 54, "street_tiles", .8, 1.0)):
            ground(m, x0, x1, z0, z1, mat, low=low, high=high)
        # Flush kerbs.
        for x0, x1, z0, z1 in ((-10.15, -9.85, 0, 19), (9.85, 10.15, 0, 19), (-12.15, -11.85, 19, 54), (11.85, 12.15, 19, 54), (-11.85, -10.15, 18.85, 19.15), (10.15, 11.85, 18.85, 19.15)):
            long = max(x1 - x0, z1 - z0)
            n = round(long / 1.2)
            for i in range(n):
                t = [(a + (b - a) * i / n + .012, a + (b - a) * (i + 1) / n - .012) if b - a == long else (a, b) for a, b in ((x0, x1), (z0, z1))]
                # A finger high, with round edges.
                plain(m, *t[0], 0, .012, *t[1], RAW, .8 + .2 * m.r.random(), "-y", bevel=.008)
        # Crossings, lanes and the rest of the paint.
        for x in np.arange(-9.2, 9.3, 1.15):
            stripe(m, x - .28, x + .28, 8.2, 11.2, "road_paint", .9)
        for a in np.arange(20, 33, 2.6):
            for x in (-9.5, 9.5):
                stripe(m, x - .06, x + .06, a, a + 1.4, "road_paint", (.95, .66, .16))
        for a in np.arange(-10.5, 10, 2.6):
            stripe(m, a, a + 1.4, 41.0, 41.14, "road_paint", (.95, .66, .16))
        stripe(m, -29.9, -12.3, 34.5, 34.62, "paint_red", .9)
        stripe(m, 12.3, 19.9, 34.5, 34.62, "paint_red", .9)
        # Drains along the kerbs and in the alley.
        for x, z0, z1 in ((-9.6, 2, 7), (9.6, 12, 17), (-11.5, 21, 27), (11.5, 24, 30), (23.6, 12, 33), (-27.4, 11, 33.5), (-18.6, 12, 33)):
            stripe(m, x - .14, x + .14, z0, z1, "grating", .7, .006)
            for s in (-.16, .16):
                stripe(m, x + s - .02, x + s + .02, z0, z1, "steel", .7, .007)
        for x, z in ((-4.5, 7.2), (5.5, 15.5), (9.4, 30.4), (-8.8, 36.6), (17, 36.5), (-20, 37), (24.8, 20), (3.5, 41.2), (-24, 51)):
            with m.at(x, 0, z):
                manhole(m)
    look(draw)
    # Where the core comes down.
    for r0, r1, mat, y in ((2.35, 2.5, "neon_amber", .006), (2.55, 2.62, "steel", .006), (3.3, 3.36, "neon_amber", .006)):
        for i in range(48):
            a, b = (vec(math.sin(t), 0, math.cos(t)) for t in (2 * math.pi * i / 48, 2 * math.pi * (i + 1) / 48))
            if mat == "neon_amber" and i % 8 == 7:
                continue
            m.face([a * r0 + UP * y, a * r1 + UP * y, b * r1 + UP * y, b * r0 + UP * y], mat, 0.6)


# --- The houses around ---

def house(name, side, z0, z1, top, out, mat, tint, ground_holes, seed, floors=(4.9, 7.9, 10.9), low=0.0, extra=None, **more):
    """One front of the outer wall. side is "w", "e" or "s" (the end, where z0 and z1 are x).
    out: how far it stands in the street."""
    r = random.Random(seed)
    rows = [y for y in floors if y + 1.7 < top]
    holes = ground_holes + windows(z0, z1, rows, seed, *r.choice(((1.25, 1.05, 1.45), (.9, .8, 1.5), (1.9, .9, 1.25), (.7, .55, 1.1))))
    if extra:
        holes = [h for h in holes if not any(h["x0"] < e["x1"] + .1 and h["x1"] > e["x0"] - .1 and h["y0"] < e["y1"] + .1 and h["y1"] > e["y0"] - .1 for e in extra)] + extra

    def draw(m):
        face, args = {"w": ("+x", (-X - 1, -X + out, 0, top, z0, z1)), "e": ("-x", (X - out, X + 1, 0, top, z0, z1)), "s": ("-z", (z0, z1, 0, top, Z - out, Z + 1))}[side]
        back = {"w": "-x", "e": "+x", "s": "+z"}[side]
        mass(m, *args, mat, holes={face: holes}, skip="-y" + back, drips=12, dirt=(0.22, 0.25), grid=more.get("grid", (3.0, 3.0)), tint=tint, top="roof_felt")
        plane = {"w": -X + out, "e": X - out, "s": Z - out}[side]
        long = z1 - z0
        with wall(m, face, plane, (z0 + z1) / 2):
            # A coping, and a ledge above the shops. What one sees of them has steps.
            with m.unseen():
                put(m, 0, top - .28, .06, (long, .3, .12), RAW, .8, .02, skip="-z")
                if more.get("ledge", True):
                    put(m, 0, 3.72, .1, (long - .04, .2, .2), RAW, .75, .02, skip="-z")
            with m.thin():
                with m.at(ry=-90):
                    m.prism([(0, top - .36), (.03, top - .36), (.045, top - .28), (.085, top - .24), (.085, top - .12), (.125, top - .09), (.13, top), (.11, top + .02), (0, top + .02)], -long / 2, long / 2, RAW, .8)
                    if more.get("ledge", True):
                        m.prism([(0, 3.66), (.05, 3.66), (.07, 3.73), (.15, 3.77), (.195, 3.79), (.2, 3.88), (.185, 3.9), (0, 3.925)], -long / 2 + .02, long / 2 - .02, RAW, .75)
                for x in np.arange(-long / 2 + .4, long / 2 - .2, .8):
                    put(m, x, top - .47, .035, (.12, .2, .07), RAW, .72, .01, skip="-z+y")
        for h in holes:
            if h["y0"] > 4.3 and h["fill"]:
                with wall(m, face, plane, (h["x0"] + h["x1"]) / 2, 0):
                    if r.random() < .26 and h["x1"] - h["x0"] < 1.5:
                        with m.at(0, h["y0"] - .95, 0):
                            aircon(m, r.uniform(.8, 1.05), min(.86, h["x1"] - h["x0"] + .1))
        with m.thin():
            # Rain pipes where there is room, and what stands on the roof behind the front.
            free = lambda a: all(h["x1"] < a - .22 or h["x0"] > a + .22 for h in holes)
            for a in [a for a in (z0 + .3, z1 - .3, z0 + 3.4) if free(a) and (side != "s" or abs(a) > 8)][:2]:
                with wall(m, face, plane, a):
                    rain_pipe(m, top)
            with wall(m, face, plane, (z0 + z1) / 2):
                with m.small("Beyond"):
                    roof_scape(m, name, long, top, -1.0 - out, low=name == "S3")
    thing("Houses", name, draw)
    return {"w": "+x", "e": "-x", "s": "-z"}[side], {"w": -X + out, "e": X - out, "s": Z - out}[side]


def rain_pipe(m, top):
    """From the coping down to the street."""
    put(m, 0, top - .78, .11, (.24, .24, .18), "steel", .8, .02, skip="-z")
    with m.at(0, top - .9, .11):
        m.lathe([(.055, 0), (.1, .12)], "steel", .8, 10, caps=False)
    pipe(m, [(0, top - .8, .11), (0, .3, .11), (.0, .12, .2)], .05, "steel", .75, 2.1)


def roof_scape(m, name, long, top, z, low=False):
    """Behind the front of a house, where nobody gets to: its roof, and what sticks up
    there breaks the straight edge."""
    r = random.Random("roof " + name)
    deep = 3.2
    m.quad((-long / 2, top - .5, z), (long / 2, top - .5, z), (long / 2, top - .5, z - deep), (-long / 2, top - .5, z - deep), "roof_felt", .8)
    plain(m, -long / 2, long / 2, top - .5, top + .1, z - deep - .2, z - deep, PLASTER, .7, "-y-z-x+x")
    x = -long / 2 + r.uniform(.6, 1.4)
    while x < long / 2 - 1.2:
        kind = r.choice(("unit", "pipes") if low else ("unit", "pipes", "pipes", "head", "tank", "mast", "rail", "dish"))
        with m.at(x + .6, top - .5, z - 1.3):
            if kind == "unit":
                roof_unit(m, r.uniform(1.3, 2.0), r.uniform(.9, 1.4), 1.2, 1)
            elif kind == "pipes":
                for i in range(r.randrange(2, 5)):
                    h, q = r.uniform(.8, 1.3 if low else 2.2), r.uniform(.07, .14)
                    with m.at(i * .42 - .5, 0, r.uniform(-.3, .6)):
                        m.cylinder(q, h, r.choice(("steel", "rust")), .8, 10)
                        with m.at(0, h, 0):  # A hat against the rain.
                            m.lathe([(q * .5, .0), (q * .5, .07), (q * 1.9, .07), (.01, .07 + q * 1.2)], "steel", .75, 10, caps=False)
            elif kind == "head":
                # Where the stairs come up.
                put(m, .4, 0, -.2, (2.2, 2.5, 1.8), PLASTER, .75, .03, skip="-y")
                put(m, .4, 2.5, -.2, (2.5, .12, 2.1), RAW, .7, .02)
                put(m, .4, 1.9, .71, (.3, .12, .1), "lamp_warm", .7, .01, skip="-z")
            elif kind == "tank":
                tank(m, r.uniform(.7, .95), r.uniform(1.1, 1.6), r.uniform(.8, 1.3))
            elif kind == "mast":
                antenna(m, r.uniform(2.6, 4.4))
            elif kind == "rail":
                rail(m, [(-1.2, .5, 1.0), (1.4, .5, 1.0)], 1, "steel", .7)
            else:
                dish(m, r.uniform(.45, .7))
        x += r.uniform(2.4, 4.0)


def trim(m, side, plane, a, b, lo, hi, tone=.6, foot=True):
    """A frame around an opening in a wall, which faces that side. a to b as in the map."""
    with wall(m, side, plane, b if side in ("+x", "-z") else a, lo):
        surround(m, b - a, hi - lo, .07, .025, PAINT, tone, foot)


def portal():
    """Where the track goes into a house: dark, with a gate."""
    def draw(m, w, h, d):
        for i in range(int(w / .32) + 1):
            put(m, .1 + i * .32, 0, -.2, (.05, h, .05), "steel", .6, skip="+y-y")
        for y in (.9, 2.2):
            put(m, w / 2, y, -.18, (w, .1, .05), "paint_yellow", .9, skip="-x+x")
        for x in (.5, w - .5):
            put(m, x, h - .55, -.14, (.26, .26, .08), "neon_pink", .9, .02, skip="-z")
    return hole(NEAR, FAR, TRACK, TRACK + 3.6, .9, draw, "void", solid=.14)


def shell():
    floor()
    for s, n in ((-1, "West"), (1, "East")):
        span("Shell", n + "Back", *sorted((s * (X + .5), s * (X + 1))), 0, 13, 0, Z)
    span("Shell", "EndBack", -X - 1, X + 1, 0, 13, Z + .5, Z + 1)
    sh, sd = shop_hole, shutter_hole
    # West: beside the platform, behind the market, and red's shops.
    house("W1", "w", 0, 10, 12.4, .0, PLATES, .95, [entry(.8, 2.0, 21), sd(3.0, 5.8, 2.5, 1), sd(6.6, 9.2, 2.5, 2)], 11, floors=(10.6,), extra=[portal()], ledge=False)
    house("W2", "w", 10, 22, 13.2, .35, TILES, .8, [sd(10.8, 13.6, 2.4, 3), entry(14.6, 15.6, 22), vents(17, 19.4, 1.5, 2.6)], 12, floors=(5.4, 8.2, 10.9), ledge=False)
    house("W3", "w", 22, 34, 12.2, .0, PLASTER, 1.0, [vents(23, 25.2, 1.4, 2.5), sd(26.4, 29.4, 2.4, 4), entry(31, 32, 23)], 13, floors=(5.2, 8.0), ledge=False)
    house("W4", "w", 34, 43.5, 13.6, .5, PANEL, .8, [sh(34.8, 38.0, 2.7, 41, "lamp_cold", "machines"), entry(38.7, 39.7, 24), sh(40.4, 42.8, 2.7, 42, "lamp_warm", "food", y0=.5)], 14)
    house("W5", "w", 43.5, 54, 12.6, .1, TILES, .7, [sd(44.4, 47.4, 2.6, 5), sh(48.2, 51.4, 2.7, 43, "lamp_warm", "goods"), entry(52.0, 53.0, 25)], 15)
    # East: beside the platform, the alley's back wall, and red's shops.
    house("E1", "e", 0, 9.5, 13.0, .1, PLASTER, .95, [sd(1.0, 3.6, 2.5, 6), entry(4.4, 5.4, 31), vents(6.4, 8.6, .8, 2.2)], 21, floors=(10.8,), extra=[portal()], ledge=False)
    house("E3", "e", 36, 45, 12.4, .3, PLATES, .9, [sh(36.8, 40.0, 2.7, 51, "lamp_cold", "goods"), sd(40.8, 43.6, 2.6, 7)], 22)
    house("E4", "e", 45, 54, 13.4, .0, PANEL, .78, [entry(45.8, 46.8, 32), sh(47.6, 50.8, 2.7, 52, "lamp_warm", "food", y0=.5), sd(51.4, 53.4, 2.5, 8)], 23)
    # The end. Its middle is calm and dark, so that the ring stands out.
    house("S1", "s", -30, -19, 13.0, .0, PLASTER, .95, [sd(-29, -26.2, 2.6, 9), sh(-25.2, -21.6, 2.7, 61, "lamp_warm", "goods"), entry(-20.8, -19.8, 33)], 31)
    house("S2", "s", -19, -8, 12.2, .4, TILES, .75, [sh(-18.2, -15.6, 2.7, 62, "lamp_cold", "machines")], 32)
    house("S3", "s", -8, 8, 13.8, .0, PLATES, .6, [hole(-6.6, -4.4, FIRST, FIRST + 2.3, .25, door(1, "paint_red"), "void", .12), vents(4.0, 6.8, 5.0, 6.4)], 33, floors=(), ledge=False)
    house("S4", "s", 8, 18.5, 12.8, .3, PANEL, .8, [sh(9.0, 12.4, 2.7, 63, "lamp_warm", "bare"), entry(13.4, 14.4, 34), sd(15.2, 17.8, 2.6, 10)], 34)
    house("S5", "s", 18.5, 30, 13.4, .1, PLASTER, .85, [sh(19.4, 22.6, 2.7, 64, "lamp_cold", "goods"), sd(23.4, 26.2, 2.6, 11), entry(27.2, 28.2, 35)], 35)

    def eye(m):
        """Rings of light behind the ring."""
        with wall(m, "-z", Z, 0, HOOP[1]), m.thin():
            for r0, mat, c in ((3.0, "neon_violet", .55), (3.25, PAINT, .3), (3.5, "glow_red", .7)):
                hoop(m, r0 - .1, r0, mat, c, 40, .02)
            for s in (-1, 1):
                for i in range(4):
                    put(m, s * (4.3 + i * .8), -2.2, .015, (.05, 4.4, .03), "neon_violet", .5 - .1 * i, skip="-z")
    look(eye)


# --- The tracks, the platform and the train ---

def viaduct():
    g = "Viaduct"
    thing(g, "Deck", draw_deck)
    posts = [-26.5, -16.5, -8.0, 8.0, 16.5, 26.5]
    for i, x in enumerate(posts):
        box(g, f"Pier{i}", x - .6, x + .6, 0, TRACK - .8, 4.15, 5.35, PANEL, .85, "-y+y", bevel=.06)

        def dress(m, x=x, i=i):
            plain(m, x - .95, x + .95, TRACK - 1.35, TRACK - .79, NEAR + .15, FAR - .15, PANEL, .8, "+y", bevel=.08)
            with m.thin():
                for ry in (0, 90, 180, 270):
                    with m.at(x, 0, 4.75, ry=ry), m.at(0, 0, .6):
                        m.quad((-.54, .0, .004), (.54, .0, .004), (.54, .35, .004), (-.54, .35, .004), "paint_yellow", .7)
                        if m.r.random() < .7:
                            with m.at(m.r.uniform(-.15, .15), 1.7, 0):
                                poster(m, m.r.randrange(16), .6, m.r.uniform(-3, 3))
                with m.at(x, 2.75, 4.75 + .6):
                    digits(m, 10 + i, .4, "paint_yellow")
                with m.at(x, 2.75, 4.75 - .6, ry=180):
                    digits(m, 10 + i, .4, "paint_yellow")
                # Steel on the corners, a foot, and a rain pipe from the track.
                for sx in (-1, 1):
                    for sz in (-1, 1):
                        with m.at(x + sx * .6, .36, 4.75 + sz * .6):
                            put(m, -sx * .05, 0, sz * .004, (.1, 1.15, .012), "steel", .9, .004, skip="-y")
                            put(m, sx * .004, 0, -sz * .05, (.012, 1.15, .1), "steel", .9, .004, skip="-y")
                            with m.small():
                                for y in (.12, .58, 1.04):
                                    for q, ry in ((vec(-sx * .06, y, sz * .010), 0 if sz > 0 else 180), (vec(sx * .010, y, -sz * .06), 90 * sx)):
                                        with m.at(*q, ry=ry):
                                            disc(m, .012, "steel", 1.3, 6, .002)
                side = -1 if x > 0 else 1
                pipe(m, [(x + side * .68, TRACK - 1.3, 4.5), (x + side * .68, .25, 4.5), (x + side * .78, .08, 4.5)], .055, "rust", .9, 1.5)
            with m.at(x + .6, 2.4, 4.75, ry=90):
                junction(m, .4, .6)
        thing(g, f"PierHead{i}", dress)

    # The platform between the tracks.
    def platform(m):
        x0, x1 = 15.5, 27.0
        mass(m, x0, x1, TRACK - .6, PLATFORM, -NEAR, NEAR, PANEL, top="street_tiles", grid=(0, 0), drips=2, bottom=PLATES)
        with m.thin():
            for s in (-1, 1):
                stripe(m, x0 + .1, x1 - .1, *sorted((s * (NEAR - .32), s * (NEAR - .2))), "paint_yellow", .95, PLATFORM + .005)
                m.beam((x0 + .02, PLATFORM - .1, s * (NEAR + .015)), (x1, PLATFORM - .1, s * (NEAR + .015)), .03, .05, "neon_cyan", .8)
            for x in (17.5, 20.7, 23.9, 26.0):
                light_bar(m, (x, TRACK - .72, -1.6), (x, TRACK - .72, 1.6))
    k.two(g, "PlatformSolid", ((15.5 + 27) / 2, TRACK - .6, 0), (11.5, PLATFORM - TRACK + .6, 2 * NEAR))
    look(platform)
    m.glow((21, TRACK - 1.2, 0), NEON["lamp_cold"], .6)
    m.glow((-21, TRACK - 1.2, 0), NEON["lamp_cold"], .6)
    for i, x in enumerate((16.5, 26.5)):
        box(g, f"PlatformPost{i}", x - .35, x + .35, 0, TRACK - .6, -.35, .35, PANEL, .85, "-y+y", bevel=.05)

    # A ticket office below. It stands between the market's lane and the other side's alley.
    def office(m):
        x0, x1 = -27.4, -22.0
        mass(m, x0, x1, 0, TRACK - .6, -1.3, 1.3, TILES, skip="-y+y", grid=(0, 0), tint=.85, drips=3, holes={
            "+z": [shop_hole(-26.8, -24.2, 2.7, 131, "lamp_cold", "machines"), entry(-23.5, -22.5, 51)], "-z": [shutter_hole(-26.6, -24.0, 2.5, 132), entry(-23.4, -22.4, 52)], "+x": [vents(-.9, .9, .6, 1.9)]})
        for side, z, cell in (("+z", 1.3, 2), ("-z", -1.3, 9)):
            with wall(m, side, z, -24.8, 3.5):
                sign(m, "sign_wide", cell, .8, .5, tube="neon_cyan")
        for side, x in (("-x", x0), ("+x", x1)):
            with wall(m, side, x, 0, 3.6):
                sign(m, "sign_square", 13, 1.1, .4)
        with wall(m, "-x", x0, -1.0, 0):
            posters(m, 2.0, 3)
    thing(g, "Office", office)

    # The stairs up from the core.
    thing(g, "Stairs", placed_stairs)

    def below(m):
        """A wall under the stairs, as far as nobody could walk there anyway, and a bit more."""
        slope = lambda x: (x - 5.5) * PLATFORM / 10 - .5
        for z, way in ((1.35, 1), (-1.35, -1)):
            m.face([(6.25, 0, z), (13.2, 0, z), (13.2, slope(13.2), z), (6.25, slope(6.25), z)], TILES, .9, flip=way < 0)
            with wall(m, "+z" if way > 0 else "-z", z, 11.9, 0):
                with m.at(.1 if way > 0 else -.1, 1.4, 0):
                    junction(m, .9, 1.2)
                with m.thin(), m.at(-1.9 if way > 0 else .2, 0, 0):
                    posters(m, 1.7, 2, 1.1)
        m.quad((13.2, 0, 1.35), (13.2, 0, -1.35), (13.2, slope(13.2), -1.35), (13.2, slope(13.2), 1.35), TILES, .85)
        m.core([(x, y, z) for x, y in ((6.4, .02), (13.15, .02), (13.15, slope(13.15) - .05), (6.4, .08)) for z in (-1.3, 1.3)])
        with wall(m, "+x", 13.2, 0, 2.6):
            sign(m, "sign_wide", 2, .55, .4)
    thing(g, "StairsBelow", below)

    def canopy(m):
        y = ROOF
        x0, x1 = 17.0, 27.0
        plain(m, x0, x1, y - .25, y, -2.1, 2.1, PAINT, 1, "", "roof_felt", .04, (.32, .34, .4))
        for x in (18.6, 25.2):
            plain(m, x - .14, x + .14, PLATFORM, y - .24, -.14, .14, PAINT, 1, "-y+y", color=(.3, .32, .38))
            with m.thin():
                for s in (-1, 1):
                    m.beam((x, y - 1.2, s * .1), (x, y - .25, s * 1.5), .07, .09, PAINT, (.3, .32, .38))
        with m.thin():
            for s in (-1, 1):
                m.beam((x0, y - .13, s * 2.115), (x1, y - .13, s * 2.115), .03, .07, "neon_pink")
                light_bar(m, (x0 + 1, y - .33, s * 1.1), (x1 - 1, y - .33, s * 1.1))
            m.glow(((x0 + x1) / 2, y - .9, 0.01), NEON["lamp_cold"], 1.1)
        for s in (-1, 1):
            m.glow((22, y - .8, s * 1.2), NEON["lamp_cold"], .5)
            m.glow((22, y - .1, s * 2.5), NEON["neon_pink"], .5)
        # Name boards, a screen with trains and two benches.
        for x in (20.4, 23.6):
            with m.at(x, y - .62, 0, ry=90):
                with m.at(0, 0, -.08):
                    sign(m, "sign_wide", 8, .42, .25, .16, both=True)
        for s in (-1, 1):
            with m.at(21.9, PLATFORM, s * .28):
                bench(m, 2.0)
        with m.at(26.55, PLATFORM, -1.5, ry=-90):
            vending(m, "platform", 5)
        with m.at(26.55, PLATFORM, 1.5, ry=-90):
            vending(m, "platform2", 6)
    thing(g, "Canopy", canopy)


def placed_stairs(m):
    with m.at(10.5, 0, 0, ry=-90):
        steel_stairs(m, 3.2, PLATFORM, 10, PAINT)
        with m.thin():
            slope = math.atan2(PLATFORM, 10)
            for s in (-1, 1):
                a, b = vec(s * 1.62, -.18, 5.0), vec(s * 1.62, PLATFORM - .18, -5.0)
                m.beam(a, b, .05, .4, PAINT, (.3, .32, .38))
                m.beam(a + vec(s * .03, -.08, 0), b + vec(s * .03, -.08, 0), .03, .05, "neon_amber")
    m.glow((8, 2.0, 2.2), NEON["neon_amber"], .5)
    m.glow((8, 2.0, -2.2), NEON["neon_amber"], .5)


def draw_deck(m):
    """One track from wall to wall."""
    y0, y1 = TRACK - .8, TRACK
    plain(m, -X, X, y0, y1, NEAR, FAR, PLATES, .8, "-x+x+y", bevel=.0)
    ground(m, -X, X, NEAR, FAR, RAW, TRACK, 2.2, .7, .9)
    with m.thin():
        for z in (4.03, 5.47):
            stripe(m, -X, X, z - .2, z + .2, DARK, .8, TRACK + .005)
            stripe(m, -X, X, z - .05, z + .05, "steel", 1, TRACK + .009)
        for x in np.arange(-29.5, 30, 1.0):
            stripe(m, x - .13, x + .13, 3.5, 6.0, DARK, .7, TRACK + .003)
        for z, s in ((NEAR, -1), (FAR, 1)):
            for x in np.arange(-29, 29.5, 2.0):
                plain(m, x - .06, x + .06, y0 + .08, y1 - .1, *sorted((z, z + s * .1)), PAINT, 1, "-z" if s > 0 else "+z", color=(.3, .32, .38), bevel=0)
            for y in (y0 + .04, y1 - .05):
                m.beam((-X, y, z + s * .06), (X, y, z + s * .06), .12, .09, PAINT, (.34, .36, .42))
            stripe(m, -X, X, *sorted((z - s * .06, z - s * .18)), "paint_yellow", .8, TRACK + .006)
        # Below: beams, pipes, cables and lamps.
        for x in np.arange(-28, 29, 2.8):
            plain(m, x - .1, x + .1, y0 - .22, y0, NEAR + .1, FAR - .1, "steel", .7, "+y", bevel=0)
        for z, r, mat in ((3.1, .08, "rust"), (3.35, .06, "steel"), (6.3, .1, "steel")):
            m.tube([(-X, y0 - .3, z), (X, y0 - .3, z)], r, mat, .8, 8, caps=False)
        for z in (6.55, 6.62, 6.69):
            # It hangs from hook to hook.
            pts = [vec(-X + 2 * X * i / 88, y0 - .12 - (.09 if i % 4 == 2 else .065 if i % 2 else 0) * (1 + (z * 40 % 3) * .3), z) for i in range(89)]
            m.tube(pts, .022, "steel", .3, 5, caps=False)
        for x in (-22, -12, -3, 3, 12, 22):
            light_bar(m, (x - .7, y0 - .1, 4.75), (x + .7, y0 - .1, 4.75), "lamp_cold" if abs(x) > 5 else "lamp_warm", .07)
    for x in (-22, -12, 0, 12, 22):
        m.glow((x, y0 - .6, 4.75), NEON["lamp_cold" if abs(x) > 5 else "lamp_warm"], .4)
    # The outer parapet, open where stairs arrive and where people jump to the roofs.
    for x0, x1 in ((-30, -17.0), (-13.0, -6.5), (-2.5, 3.5), (8.0, 19.6), (22.4, 30)):
        plain(m, x0, x1, y1, y1 + .95, FAR - .14, FAR, PAINT, 1, "-y", color=(.3, .33, .4), bevel=.03)
        with m.thin():
            m.beam((x0, y1 + .97, FAR - .07), (x1, y1 + .97, FAR - .07), .2, .05, "steel", .8, .012)
            plain(m, x0, x1, y1 + .02, y1 + .12, FAR - .17, FAR - .14, PAINT, .5, "+z-y", bevel=.008)
            for x in np.arange(x0 + .9, x1 - .4, 1.8):
                plain(m, x - .04, x + .04, y1 + .05, y1 + .93, FAR - .165, FAR - .14, PAINT, .6, "+z-y", bevel=.006)
            for x in np.arange(x0 + .9, x1 - .4, 1.8):
                plain(m, x - .03, x + .03, y1 + .05, y1 + .9, FAR, FAR + .02, PAINT, .5, "-z", bevel=0)
            m.beam((x0 + .1, y1 + .5, FAR + .012), (x1 - .1, y1 + .5, FAR + .012), .02, .05, "neon_violet", .8)


TRAIN = (.4, 18.4, 3.3, 6.2)
DOORS = (3.4, 9.4, 15.9)


def train(m):
    """Red's train: through it, past it and over it."""
    x0, x1, z0, z1 = TRAIN
    f, top = PLATFORM, PLATFORM + 2.75
    body = (.62, .64, .7)
    plain(m, x0 + .5, x1 - .5, TRACK + .05, f - .15, z0 + .35, z1 - .35, "enamel", .3, "+y", bevel=0)
    plain(m, x0, x1, f - .16, f, z0, z1, "enamel", .4, "", "metal_panels", .0)
    # Wheels.
    with m.thin():
        for x in (2.2, 4.4, 14.4, 16.6):
            for z, s in ((z0 + .3, -1), (z1 - .3, 1)):
                with m.at(x, TRACK + .38, z, basis=turn((1, 0, 0), 90 * s)):
                    m.cylinder(.36, .08, "steel", .4, 16)
        for x in (7, 8.4, 10.2, 11.6):
            for s, z in ((-1, z0 + .33), (1, z1 - .33)):
                plain(m, x - .5, x + .5, TRACK + .1, f - .18, *sorted((z, z + s * .12)), "enamel", .45, "-y", bevel=.02)
    wins = []
    edges = [x0 + .9] + [v for d in DOORS for v in (d - .8, d + .8)] + [x1 - .9]
    for d in DOORS:
        wins.append(hole(d - .8, d + .8, f, f + 2.2, .12, None, None))
    for a, b in zip(edges[::2], edges[1::2]):
        n = max(1, round((b - a) / 1.9))
        if b - a > 1.0:
            for i in range(n):
                wins.append(hole(a + (b - a) * i / n + .15, a + (b - a) * (i + 1) / n - .15, f + .95, f + 1.85, .12, None, None))
    with m.at(tint=body):
        for a, b in ((z0, z0 + .12), (z1 - .12, z1)):
            thin_sides(m, x0, x1, f, top, a, b, "enamel", wins)
        # The ends, with a way through.
        for x, s in ((x0, -1), (x1, 1)):
            a, b = sorted((x, x - s * .12))
            for c, d, y0, y1 in ((z0 + .12, 4.1, f, top), (5.4, z1 - .12, f, top), (4.1, 5.4, f + 2.2, top)):
                plain(m, a, b, y0, y1, c, d, "enamel", 1, "+y-y-z+z" if y0 == f else "+y-z+z", bevel=0)
            for c in (4.1, 5.4):
                m.quad((a, f, c), (b, f, c), (b, f + 2.2, c), (a, f + 2.2, c), "enamel", .8, flip=c > 5)
    # A roof with round shoulders.
    mid, w = (z0 + z1) / 2, (z1 - z0) / 2
    arc = [(-w, 0), (w, 0), (w, .08), (w - .07, .24), (w - .25, .33), (-w + .25, .33), (-w + .07, .24), (-w, .08)]
    with m.at((x0 + x1) / 2, top, mid, ry=90):
        m.prism([(a, b) for a, b in arc], -(x1 - x0) / 2, (x1 - x0) / 2, "enamel", np.multiply(body, .75))
    for x in (5.2, 12.8):
        with m.at(x, top + .33, mid):
            roof_unit(m, 2.0, .55, 1.3, 2)
    with m.thin():
        # A line of light and a stripe in the colour of this end.
        for z, s in ((z0, -1), (z1, 1)):
            runs = zip([x0 + .05] + [d + .84 for d in DOORS], [d - .84 for d in DOORS] + [x1 - .05])
            for a, b in runs:
                m.beam((a, f + .55, z + s * .012), (b, f + .55, z + s * .012), .02, .07, "neon_cyan")
                m.beam((a, f + .34, z + s * .008), (b, f + .34, z + s * .008), .015, .2, "paint_red")
            m.beam((x0 + .05, f + 2.5, z + s * .008), (x1 - .05, f + 2.5, z + s * .008), .015, .1, "paint_red")
            for d in DOORS:
                for q in (d - .82, d + .82):
                    m.beam((q, f, z + s * .01), (q, f + 2.24, z + s * .01), .05, .04, "paint_yellow", up=(0, 0, 1))
                m.beam((d - .8, f + 2.3, z + s * .012), (d + .8, f + 2.3, z + s * .012), .025, .06, "neon_amber")
        for x, s in ((x0, -1), (x1, 1)):
            with wall(m, "-x" if s < 0 else "+x", x, mid, f):
                with m.at(0, 2.45, .012):
                    picture(m, "sign_wide", 9, 1.2, .3)
                for q in (-1, 1):
                    with m.at(q * 1.05, .62, 0):
                        put(m, 0, 0, .03, (.42, .2, .06), "lamp_cold" if s > 0 else "neon_pink", .9, .02, skip="-z")
                    put(m, q * .96, 1.2, .005, (.6, .95, .01), "window_dark", 1, skip="-z")
        train_details(m, wins)
        # Inside.
        for s in (-1, 1):
            light_bar(m, (x0 + .5, top - .08, mid + s * .55), (x1 - .5, top - .08, mid + s * .55), "lamp_cold", .07)
            m.tube([(x0 + .4, f + 2.05, mid + s * .8), (x1 - .4, f + 2.05, mid + s * .8)], .016, "steel", 1, 6)
            for x in np.arange(x0 + .8, x1 - .6, .55):
                if all(abs(x - d) > .9 for d in DOORS):
                    m.tube([(x, f + 2.05, mid + s * .8), (x, f + 1.85, mid + s * .8)], .01, "tarp", (.7, .7, .7), 4)
                    with m.at(x, f + 1.78, mid + s * .8, ry=90):
                        hoop(m, .045, .065, "enamel", (.8, .8, .8), 8)
            for i, x in enumerate((6.4, 12.65)):
                with m.at(x, f + 2.3, mid + s * (w - .125), ry=180 if s > 0 else 0):
                    picture(m, "sign_wide", 3 + i * 2 + (s > 0), 1.5, .375, .01)
        stripe(m, x0 + .2, x1 - .2, mid - .5, mid - .44, "paint_yellow", .8, f + .004)
        stripe(m, x0 + .2, x1 - .2, mid + .44, mid + .5, "paint_yellow", .8, f + .004)
    for a, b in ((4.45, 8.35), (10.45, 14.85)):
        for z, s in ((z0 + .12, 1), (z1 - .12, -1)):
            c, d = sorted((z, z + s * .5))
            plain(m, a, b, f, f + .44, c, d, "tarp", 1, "-y" + ("-z" if s > 0 else "+z"), color=(.3, .34, .5), bevel=.03)
    for x in (4, 9, 14):
        m.glow((x, f + 1.9, mid), NEON["lamp_cold"], 1.1)


def train_details(m, wins):
    """Frames, cushions, poles and plates. All of it lies flat on what is solid, or is thin."""
    x0, x1, z0, z1 = TRAIN
    f, top, mid = PLATFORM, PLATFORM + 2.75, (TRAIN[2] + TRAIN[3]) / 2
    for o in wins:
        door_ = o["y0"] == f
        for side, z in (("-z", z0), ("+z", z1), ("+z", z0 + .12), ("-z", z1 - .12)):
            with wall(m, side, z, o["x0"] if side == "+z" else o["x1"], o["y0"]):
                surround(m, o["x1"] - o["x0"], o["y1"] - o["y0"], .045, .014, SOFT, (.13, .13, .15), not door_)
        if door_:
            plain(m, o["x0"], o["x1"], f, f + .006, z0, z0 + .2, "steel", 1.3, "-y", bevel=.003)
            plain(m, o["x0"], o["x1"], f, f + .006, z1 - .2, z1, "steel", 1.3, "-y", bevel=.003)
    for a, b in ((4.45, 8.35), (10.45, 14.85)):
        n = round((b - a) / .49)
        for z, s in ((z0 + .12, 1), (z1 - .12, -1)):
            for i in range(n):
                # A cushion and a back for each.
                p, q = a + (b - a) * i / n + .008, a + (b - a) * (i + 1) / n - .008
                plain(m, p, q, f + .40, f + .465, *sorted((z + s * .04, z + s * .515)), "tarp", 1, "-y", color=(.34, .38, .58), bevel=.022)
                plain(m, p, q, f + .48, f + .88, *sorted((z, z + s * .05)), "tarp", 1, "+z" if s < 0 else "-z", color=(.3, .34, .52), bevel=.02)
            plain(m, a, b, f + .30, f + .36, *sorted((z + s * .5, z + s * .512)), "steel", 1, "-z" if s > 0 else "+z", bevel=.004)
            for x in (a - .03, b + .03):  # Poles at the ends.
                m.tube(bent([(x, f, z + s * .48), (x, top - .02, z + s * .48)], .05), .016, "steel", 1.3, 8)
                with m.at(x, f, z + s * .48):
                    m.lathe([(.04, 0), (.036, .012), (.018, .02)], "steel", 1.2, 10, caps=False)
    for x in np.arange(x0 + 1.0, x1 - .5, 1.5):
        # Joints in the ceiling, with the air coming out between them.
        plain(m, x - .012, x + .012, top - .012, top, z0 + .12, z1 - .12, SOFT, .3, "+y", bevel=0)
        with m.small():
            for i in range(5):
                plain(m, x + .3, x + 1.1, top - .008, top, mid - .1 + i * .045, mid - .08 + i * .045, "void", 1, "+y", bevel=0)
    # Round edges for the corners and the ways through, where the lacquer wears off first.
    for x, s in ((x0, -1), (x1, 1)):
        for z, t in ((z0, -1), (z1, 1)):
            plain(m, *sorted((x + s * .005, x - s * .055)), f - .16, top + .02, *sorted((z + t * .005, z - t * .055)), "enamel", 1, "-y", color=(.55, .57, .63), bevel=.014)
        for z, t in ((4.1, 1), (5.4, -1)):
            plain(m, *sorted((x + s * .005, x - s * .125)), f, f + 2.2, *sorted((z + t * .005, z - t * .045)), "enamel", 1, "-y+y", color=(.55, .57, .63), bevel=.012)
    # Ribs over the roof, and a gutter along its edge.
    for x in np.arange(x0 + .6, x1 - .3, .9):
        plain(m, x - .02, x + .02, top + .33, top + .345, mid - 1.15, mid + 1.15, "enamel", .5, "-y", bevel=.006)
    for z, s in ((z0, -1), (z1, 1)):
        m.beam((x0 + .03, top + .03, z + s * .012), (x1 - .03, top + .03, z + s * .012), .03, .05, "enamel", .45, .008)
        m.beam((x0 + .03, f - .05, z + s * .008), (x1 - .03, f - .05, z + s * .008), .025, .07, "enamel", .35, .008)
        # Frames and springs that carry the wheels.
        for x in (3.3, 15.5):
            plain(m, x - 1.5, x + 1.5, TRACK + .3, TRACK + .42, *sorted((z - s * .2, z - s * .1)), PAINT, .35, "", bevel=.02)
            for q in (-1.1, 1.1):
                with m.at(x + q, TRACK + .2, z - s * .12):
                    put(m, 0, 0, 0, (.26, .24, .12), PAINT, .3, .02)
                for d in (-.24, .24):
                    with m.at(x + q + d, TRACK + .1, z - s * .14):
                        m.lathe([(.05, .03 * i) if i % 2 else (.035, .03 * i) for i in range(8)], "steel", .5, 8, caps=False)


def thin_sides(m, x0, x1, y0, y1, z0, z1, mat, wins):
    """A thin wall along X with openings right through."""
    for z, ry in ((z1, 0), (z0, 180)):
        local = [{**o, "x0": (o["x0"] - x0 if ry == 0 else x1 - o["x1"]), "x1": (o["x1"] - x0 if ry == 0 else x1 - o["x0"]), "y0": o["y0"] - y0, "y1": o["y1"] - y0,
                  "d": z1 - z0 if ry == 0 else 0, "sd": z1 - z0 if ry == 0 else 0} for o in wins]
        with m.at(x0 if ry == 0 else x1, y0, z, ry=ry):
            panels(m, x1 - x0, y1 - y0, mat, local, (0, 0), (0, 0), "....", 1.0, (.05, .08), 0)


def thin_wall_z(m, x0, x1, y0, y1, z0, z1, mat, wins):
    """The same along Z, from x0 to x1 thick."""
    with m.at(x1, 0, z0, ry=-90):
        thin_sides(m, 0, z1 - z0, y0, y1, 0, x1 - x0, mat, [{**o, "x0": o["x0"] - z0, "x1": o["x1"] - z0} for o in wins])


# --- The noodle house in the middle ---

def noodle_house():
    g = "Noodles"
    sh = shop_hole
    south = [sh(-6.3, -3.6, 2.8, 71, "lamp_warm", "food", y0=.6), entry(-3.0, -2.0, 7), sh(-1.2, 2.2, 2.8, 72, "lamp_cold", "goods"), shutter_hole(3.0, 6.0, 2.7, 73)]
    thing(g, "Front", lambda m: mass(m, -7, 7, 0, FIRST, 19, 24, TILES, skip="-y", grid=(0, 0), top="street_tiles", drips=3, tint=.85, holes={
        "-z": [sh(-6.4, -5.1, 2.8, 74, "lamp_warm", "food", y0=.6), sh(-4.5, -.9, 2.8, 82, "lamp_cold", "goods", y0=.5)],
        "-x": [sh(19.7, 23.2, 2.8, 75, "lamp_warm", "food", y0=.8)], "+x": [sh(19.8, 23.2, 2.8, 76, "lamp_cold", "machines")],
        "+z": [vents(-5.5, -3.0, .6, 1.8), entry(3.5, 4.5, 8)]}))
    thing(g, "Rear", lambda m: mass(m, -7, 7, 0, FIRST, 27, 33.8, TILES, skip="-y", grid=(0, 0), top="street_tiles", drips=3, tint=.85, holes={
        "+z": south, "-x": [sh(27.8, 30.6, 2.8, 77, "lamp_cold", "goods"), entry(31.6, 32.6, 9)], "+x": [shutter_hole(28, 30.6, 2.6, 78), sh(31.2, 33.0, 2.8, 79, "lamp_warm", "bare")],
        "-z": [sh(-5.8, -2.6, 2.6, 80, "lamp_warm", "machines"), vents(1.8, 4.4, .5, 1.6)]}))
    thing(g, "Passage", lambda m: mass(m, -7, 7, 3.0, FIRST, 24, 27, TILES, skip="-z+z", grid=(0, 0), top="street_tiles", bottom="corrugated", drips=1, tint=.85))
    # The moving stairs to the terrace.
    k.two(g, "Escalator", (3.3, 0, 15.75), (2.6, FIRST, 6.5), 180, True, escalator)

    def front(m):
        # A large picture over the street. It hides one home from the other.
        with m.at(-2.55, FIRST, 19.5, ry=180):
            billboard(m, "screen", 0, 4.2, .25, 1.0, .6, "neon_violet")
        for x in (-6.0, .9):
            plain(m, x - .15, x + .15, FIRST, FIRST + 4.9, 19.55, 19.85, "steel", .7, "-y", bevel=.02)
        # The sign over the shops, and cloth above them.
        for x, cell, h in ((-4.5, 0, .8),):
            with wall(m, "-z", 19, x, 3.42):
                sign(m, "sign_wide", cell, h, .6, tube="neon_pink")
        with wall(m, "+z", 33.8, -4.9, 3.32):
            sign(m, "sign_wide", 1, .7, .5)
        with wall(m, "+z", 33.8, .5, 3.32):
            sign(m, "sign_wide", 4, .7, .5)
        with wall(m, "-x", -7, 21.4, 3.12):
            awning(m, 3.9, 1.0, .35, TARPS[0])
        with wall(m, "+x", 7, 21.4, 3.45):
            sign(m, "sign_wide", 10, .7, .45)
        with wall(m, "-x", -7, 29.2, 3.45):
            sign(m, "sign_wide", 15, .7, .45)
        with wall(m, "+x", 7, 31.2, 3.1):
            awning(m, 3.2, .9, .3, TARPS[1])
        for s, x in (("-x", -7), ("+x", 7)):
            with wall(m, s, x, 25.5, 3.3):
                sign(m, "sign_wide", 2, .5, .4, tube="neon_amber")
            with m.thin():
                for z in (24.0, 27.0):
                    m.beam((x + (.03 if x > 0 else -.03), 0, z), (x + (.03 if x > 0 else -.03), 3.0, z), .06, .06, "neon_amber", .8, up=(0, 0, 1))
    thing(g, "FrontSigns", front)

    def passage(m):
        with m.thin():
            for x in (-5, -1.7, 1.7, 5):
                light_bar(m, (x, 2.9, 24.5), (x, 2.9, 26.5), "neon_pink" if abs(x) < 2 else "lamp_warm")
            pipe(m, [(-7, 2.75, 24.2), (7, 2.75, 24.2)], .07, "rust")
            pipe(m, [(-7, 2.55, 24.15), (7, 2.55, 24.15)], .04)
            bundle(m, [(-7, 2.8, 26.9), (7, 2.8, 26.9)], 4)
        m.glow((-1.7, 2.3, 25.5), NEON["neon_pink"], .5)
        m.glow((4, 2.3, 25.5), NEON["lamp_warm"], .4)
        with wall(m, "-z", 27, 0.4, 0):
            vending(m, "passage", 7)
        with wall(m, "+z", 24, 1.5, 0), m.thin():
            posters(m, 1.7, 3, 1.6)
        with wall(m, "-z", 27, 6.2, 1.2):
            meter(m)
        with wall(m, "-z", 27, 5.5, 1.2):
            meter(m)
    thing(g, "PassageThings", passage)

    def terrace(m):
        # A small bar, its counter to the middle.
        x0, x1, z0, z1 = -6.9, -4.1, 24.2, 28.6
        mass(m, x0, x1, FIRST, FIRST + 2.9, z0, z1, PLATES, skip="-y", grid=(0, 0), tint=.85, top="roof_felt", drips=1, holes={"+x": [shop_hole(24.8, 27.9, FIRST + 2.3, 81, "lamp_warm", "food", y0=FIRST + .9)], "-z": [entry(-6.3, -5.3, 5, h=FIRST + 2.2) | {"y0": FIRST}]})
        with wall(m, "+x", x1, 26.35, FIRST + 2.55):
            awning(m, 3.7, 1.0, .3, TARPS[2])
        with wall(m, "+x", x1, 26.35, FIRST + .84):
            put(m, 0, 0, .2, (3.5, .06, .4), "planks", .8, .01, skip="-z")
        with m.at(-5.5, FIRST + 2.9, 26.2, ry=40):
            dish(m, .55)
        with m.at(-5.5, FIRST + 2.9, 27.6):
            roof_unit(m, 1.4, .8, 1.0, 1)
        with m.at(-6.95, FIRST + 1.8, 26.4, ry=-90):
            sign(m, "sign_square", 2, 1.5, .5, tube="neon_cyan")
        for z in (25.2, 26.3, 27.4):
            with m.at(-3.35, FIRST, z):
                stool(m, TARPS[int(z) % 5])
        # Cover on the other side, and rails.
        with m.at(5.4, FIRST, 31.9, ry=90):
            planter(m, 2.6, .7, 1.05)
        with m.at(5.9, FIRST, 22.3):
            crates(m, "terrace", 1)
        with m.at(6.45, FIRST, 24.6, ry=-90):
            vending(m, "terrace", 12)
        with m.at(-5.4, FIRST, 31.6, ry=90):
            planter(m, 2.2, .7, 1.05)
        rail(m, [(7, FIRST, 23.6), (7, FIRST, 19), (4.7, FIRST, 19)], 1, PAINT, .45)
        rail(m, [(7, FIRST, 33.8), (7, FIRST, 29.8)], 1, PAINT, .45)
        rail(m, [(-7, FIRST, 29.2), (-7, FIRST, 33.8)], 1, PAINT, .45)
        with m.thin():
            lantern_row(m, (-4.1, FIRST + 3.4, 24.4), (7, FIRST + 3.1, 24.4), 6, .5)
            for p in ((7, 24.4),):
                m.tube([(p[0], FIRST, p[1]), (p[0], FIRST + 3.1, p[1])], .03, PAINT, .4, 6)
            lantern_row(m, (-4.1, FIRST + 3.4, 28.4), (7, FIRST + 3.1, 29.6), 6, .5)
            m.tube([(7, FIRST, 29.6), (7, FIRST + 3.1, 29.6)], .03, PAINT, .4, 6)
        m.glow((1.5, FIRST + 2.6, 24.4), NEON["neon_amber"], .5)
        m.glow((1.5, FIRST + 2.6, 29), NEON["neon_pink"], .5)
        # Lights the back of the large picture, which was nearly black.
        m.glow((-2.5, FIRST + 2.4, 21.8), NEON["lamp_warm"], 1.1)
    thing(g, "Terrace", terrace)
    k.launch("Launch", "Front", (0, FIRST, 33.8), 180, 6, 3, draw=launch_look)


def escalator(m, size):
    w, h, d = size
    m.stairs(w - .3, h, d, "mesh_steel", .8, .2, PAINT)
    slope = vec(0, h, -d)
    for s in (-1, 1):
        x = s * (w / 2 - .075)
        m.face([(x - .075, 0, d / 2), (x + .075, 0, d / 2), (x + .075, h, -d / 2), (x - .075, h, -d / 2)], "steel", .8)
        m.face([(s * w / 2, 0, d / 2), (s * w / 2, 0, -d / 2), (s * w / 2, h, -d / 2)], PLATES, .8, flip=s < 0)
        m.beam((s * (w / 2 + .012), -.12, d / 2 - .2), (s * (w / 2 + .012), h - .12, -d / 2 - .2 + .2), .02, .05, "neon_cyan")
    m.quad((w / 2, 0, -d / 2), (-w / 2, 0, -d / 2), (-w / 2, h, -d / 2), (w / 2, h, -d / 2), PLATES, .7)
    m.glow((0, 1.6, d / 2 - 1), NEON["neon_cyan"], .35)


def launch_look(m, outline, width):
    """Steel plates with arrows of light, and a bright lip."""
    w = width / 2
    for i, ((za, ya), (zb, yb)) in enumerate(zip(outline, outline[1:])):
        last = i == len(outline) - 2
        m.quad((-w, ya, za), (w, ya, za), (w, yb, zb), (-w, yb, zb), "steel" if last else PLATES, .9 if i % 2 else 1.0)
        for s in (-1, 1):
            m.face([(s * w, 0, za), (s * w, 0, zb), (s * w, yb, zb), (s * w, ya, za)], PAINT, (.3, .32, .38), flip=s < 0)
    m.quad((w, 0, 0), (-w, 0, 0), (-w, outline[-1][1], 0), (w, outline[-1][1], 0), PAINT, (.3, .32, .38))
    (za, ya), (zb, yb) = outline[-3], outline[-2]
    n = unit(vec(0, za - zb, yb - ya)) * .004
    m.face([vec(-w, ya, za) + n, vec(w, ya, za) + n, vec(w, yb, zb) + n, vec(-w, yb, zb) + n], "paint_red")
    for j in range(2, len(outline) - 5, 3):
        (za, ya), (zb, yb) = outline[j], outline[j + 1]
        n = unit(vec(0, za - zb, yb - ya)) * .004
        for x in np.arange(-w + 1.0, w - .9, 1.0) if width > 4 else (-.5, .5):
            for s in (-1, 1):
                p = [vec(x + s * .3, ya, za), vec(x + s * .3, ya * .65 + yb * .35, za * .65 + zb * .35), vec(x, yb, zb), vec(x, ya * .35 + yb * .65, za * .35 + zb * .65)]
                m.face([q + n for q in p], "neon_amber", .9, flip=s < 0)
    for s in (-1, 1):
        for (za, ya), (zb, yb) in zip(outline[:-2], outline[1:-1]):
            m.beam((s * (w + .006), ya - .05, za), (s * (w + .006), yb - .05, zb), .02, .05, "glow_red")


# --- The ring, and the houses behind it ---

def gate():
    g = "Gate"

    def draw(m):
        x0, x1 = 4.55, 6.15
        cy, z = HOOP[1], HOOP[2]
        for s in (-1, 1):
            a, b = sorted((s * x0, s * x1))
            mass(m, a, b, 0, 16.2, z - .8, z + .8, PLATES, skip="-y", grid=(0, 2.7), tint=.8, drips=2, top="roof_felt")
            with m.thin():
                for zz, way in ((z - .8, -1), (z + .8, 1)):
                    for x in (a + .12, b - .12):
                        m.beam((x, .2, zz + way * .012), (x, 16.0, zz + way * .012), .05, .03, "glow_red", up=(0, 0, 1))
            for zz, side in ((z - .8, "-z"), (z + .8, "+z")):
                with wall(m, side, zz, s * (x0 + x1) / 2, 6.3):
                    sign(m, "sign_tall", 2 if s > 0 else 3, 4.2, .7, .12)
            with wall(m, "+x" if s > 0 else "-x", s * x1, z, 3.2):
                sign(m, "sign_tall", 4 if s > 0 else 5, 3.6, .5, .12)
            with wall(m, "-x" if s > 0 else "+x", s * x0, z, 1.0):
                junction(m, .6, .9)
        # The round frame around the ring.
        n, r0, r1, d = 40, 3.45, 4.35, .55
        with m.at(0, cy, z):
            with m.unseen():
                _round(m, 20, r0, r1, d, PAINT)
            with m.thin():
                _round(m, n, r0, r1, d, PAINT, (.3, .31, .38))
                for way in (0, 180):
                    with m.at(ry=way):
                        hoop(m, r0 + .1, r0 + .2, "neon_amber", 1, n, d + .01)
                        hoop(m, r1 - .2, r1 - .12, "neon_violet", 1, n, d + .01)
                        for i in range(20):
                            t = 2 * math.pi * (i + .5) / 20
                            with m.at(math.cos(t) * (r0 + .47), math.sin(t) * (r0 + .47), d + .012):
                                disc(m, .075, "lamp_warm", .9, 8)
                # The clamps that hold the ring.
                for i in range(8):
                    t = 2 * math.pi * (i + .5) / 8
                    m.beam((math.cos(t) * 3.15, math.sin(t) * 3.15, 0), (math.cos(t) * 3.5, math.sin(t) * 3.5, 0), .18, .22, "steel", .7, up=(0, 0, 1))
        for s in (-1, 1):
            m.glow((0, cy + 3.6, z + s * 1.0), NEON["neon_amber"], .7)
            m.glow((s * 3.4, cy - 2, z), NEON["neon_violet"], .5)
        # What stands on top: a beam with the name of the street.
        mass(m, -6.6, 6.6, 15.3, 16.6, z - .5, z + .5, PLATES, grid=(2.2, 0), tint=.75, drips=3)
        for side, way in (("-z", -1), ("+z", 1)):
            with wall(m, side, z + way * .5, 0, 15.95):
                sign(m, "sign_wide", 6, 1.0, .8, .12, tube="neon_cyan")
    thing(g, "Gate", draw)


def _round(m, n, r0, r1, d, mat, tint=1.0):
    """A flat ring of sheet metal, 2 d thick, in the XY plane."""
    for i in range(n):
        a, b = (2 * math.pi * q / n for q in (i, i + 1))
        p = lambda r, t, z: vec(math.cos(t) * r, math.sin(t) * r, z)
        m.quad(p(r0, a, d), p(r1, a, d), p(r1, b, d), p(r0, b, d), mat, tint)
        m.quad(p(r0, a, -d), p(r1, a, -d), p(r1, b, -d), p(r0, b, -d), mat, tint, flip=True)
        m.quad(p(r1, a, -d), p(r1, b, -d), p(r1, b, d), p(r1, a, d), mat, tint)
        m.quad(p(r0, a, -d), p(r0, b, -d), p(r0, b, d), p(r0, a, d), mat, np.multiply(tint, .8), flip=True)


def home():
    g = "Home"
    sh = shop_hole
    # The row of shops behind the ring. Its roof is the way back to it.
    thing(g, "Row", lambda m: mass(m, -8, 8, 0, FIRST, 42.2, Z + .1, PANEL, skip="-y+z", grid=(0, 0), top="street_tiles", tint=.8, drips=4, holes={
        "-z": [sh(-7.3, -4.4, 2.8, 91, "lamp_warm", "goods"), entry(-3.8, -2.8, 2), sh(-2.0, 2.0, 2.8, 92, "lamp_cold", "machines"), shutter_hole(2.8, 5.2, 2.7, 93), sh(5.8, 7.4, 2.8, 94, "lamp_warm", "food", y0=.6)],
        "-x": [vents(43.5, 46, .8, 2.2), entry(47, 48, 3)], "+x": [sh(48.6, 51.4, 2.8, 95, "lamp_warm", "bare"), entry(52.2, 53.2, 4)]}))
    k.two(g, "StairsWest", (-11.5, 0, 51.5), (3.2, FIRST, 7), -90, True, stairs_look)
    k.two(g, "StairsEast", (11.5, 0, 45.2), (3.2, FIRST, 7), 90, True, stairs_look)
    k.launch("Launch", "Back", (0, FIRST, 42.2), 0, 6, 3, draw=launch_look)

    def row(m):
        for x, cell in ((-5.8, 12), (0, 7), (4.9, 5)):
            with wall(m, "-z", 42.2, x, 3.35):
                sign(m, "sign_wide", cell, .68, .5, tube="neon_cyan" if cell == 7 else None)
        # On the roof: cover, and things that hum.
        with m.at(-5.2, FIRST, 47.2, ry=90):
            planter(m, 2.4, .8, 1.1)
        with m.at(4.6, FIRST, 48.4):
            roof_unit(m, 2.4, 1.3, 1.5)
        with m.at(-3.6, FIRST, 51.6):
            skylight(m, 3.2, 1.8, .35)
        with m.at(6.9, FIRST, 51.8):
            tank(m, .7, 1.3, .6)
        rail(m, [(-8, FIRST, 42.2), (-8, FIRST, 49.8)], 1, PAINT, .45)
        rail(m, [(-3.1, FIRST, 42.2), (-8, FIRST, 42.2)][::-1], -1, PAINT, .45)
        rail(m, [(8, FIRST, 53.9), (8, FIRST, 46.9)], 1, PAINT, .45)
        with m.at(0, FIRST, 53.4, ry=180):
            hologram(m, 1, 3.0)
    thing(g, "RowThings", row)

    # Small houses and parked vans: cover for those who start here.
    def kiosk(m):
        mass(m, 14.4, 18.4, 0, 3.0, 39.2, 42.6, PLATES, skip="-y", grid=(0, 0), tint=.85, top="roof_felt", drips=1, holes={"-z": [sh(15, 17.8, 2.5, 96, "lamp_cold", "goods", y0=.9)], "-x": [sh(39.9, 41.9, 2.5, 97, "lamp_cold", "goods", y0=.9)], "+x": [entry(40.4, 41.4, 6)], "+z": [vents(15.2, 17.4, .6, 1.8)]})
        with wall(m, "-z", 39.2, 16.4, 2.72):
            awning(m, 4.0, .9, .25, TARPS[4])
        with wall(m, "-x", 14.4, 40.9, 2.74):
            sign(m, "sign_wide", 14, .42, .35)
        with m.at(16.9, 3.0, 41.2):
            roof_unit(m, 1.6, .85, 1.1, 1)
        with m.at(15.3, 3.0, 41.9):
            sign_post(m, 5, 1.4)
        with wall(m, "+z", 42.6, 17.9, .9):
            meter(m)
    thing(g, "Kiosk", kiosk)

    def machines(m):
        """A little house of drink machines on the market's side."""
        mass(m, -26.2, -21.6, 0, 3.0, 41.0, 43.2, TILES, skip="-y", grid=(0, 0), tint=.8, top="roof_felt", drips=2, holes={"+z": [shutter_hole(-25.6, -23.4, 2.3, 98), entry(-22.9, -21.9, 10)]})
        for i in range(4):
            with wall(m, "-z", 41.0, -25.5 + i * 1.1, 0):
                vending(m, f"row{i}", i)
        with wall(m, "-z", 41.0, -23.9, 2.5):
            sign(m, "sign_wide", 15, .6, .5, tube="neon_green")
        with wall(m, "+x", -21.6, 42.1, 1.7):
            sign(m, "sign_square", 8, 1.3, .5)
    thing(g, "Machines", machines)
    prop(g, "VanEast", 23.4, 0, 47.8, 24, lambda m: box_van(m, (.5, .56, .62), 3))
    prop(g, "VanWest", -17.6, 0, 47.4, -62, lambda m: box_van(m, (.62, .5, .42), 11))
    prop(g, "CratesEast", 10.2, 0, 39.0, 90, lambda m: crates(m, "ce", 2))
    prop(g, "CratesWest", -10.6, 0, 37.2, 80, lambda m: crates(m, "cw", 3))
    prop(g, "SkipWest", -28.3, 0, 46.2, 90, skip)
    prop(g, "Barrels", 27.9, 0, 44.4, 0, lambda m: [_at(m, x, z, barrel, (c,)) for x, z, c in ((0, 0, (.35, .5, .6)), (.65, .1, (.6, .4, .3)), (.3, .6, (.35, .5, .6)))])


def _at(m, x, z, draw, args=(), ry=0):
    with m.at(x, 0, z, ry=ry):
        draw(m, *args)


def sign_post(m, cell, h):
    """A square sign on a short post, lit on both sides."""
    m.cylinder(.05, .5, "steel", .7, 8)
    with m.at(0, .5 + h / 2 + .06, -.08):
        sign(m, "sign_square", cell, h, .45, .16, both=True, tube="neon_pink")


def stairs_look(m, size):
    w, h, d = size
    m.stairs(w, h, d, "street_tiles", .95, .16, PANEL)
    with m.thin():
        n = max(1, round(h / .16))
        for i in range(n):
            # A round strip of steel on the edge of every step.
            y, z = h * (i + 1) / n, d / 2 - d * (i + 1) / n
            with m.at(0, y, z):
                q = [(-.035, .0), (.0015, .0), (.004, -.004), (.004, -.03)]
                for (za, ya), (zb, yb), na, nb in zip(q, q[1:], ((0, 1, 0), (0, 1, 0), (0, 0, 1)), ((0, 1, 0), (0, 0, 1), (0, 0, 1))):
                    m.face([(-w / 2, yb + .002, zb), (w / 2, yb + .002, zb), (w / 2, ya + .002, za), (-w / 2, ya + .002, za)], "steel", 1.1, normals=[nb, nb, na, na])
    m.quad((w / 2, 0, -d / 2), (-w / 2, 0, -d / 2), (-w / 2, h, -d / 2), (w / 2, h, -d / 2), PANEL, .8)
    for s in (-1, 1):
        m.beam((s * (w / 2 + .01), -.1, d / 2), (s * (w / 2 + .01), h - .1, -d / 2), .03, .05, "neon_amber", .8)


# --- The market, on red's left ---

def market():
    g = "Market"
    x0, x1, z0, z1, under = -30, -12, 10, 34, FIRST - .35

    def roof(m):
        plain(m, x0, x1, under, FIRST, z0, z1, PAINT, 1, "-x+y-y", bevel=0, color=(.3, .32, .38))
        ground(m, x0, x1, z0, z1, "roof_felt", FIRST, 3.0, .8, 1.0)
        m.quad((x0, under, z0), (x1, under, z0), (x1, under, z1), (x0, under, z1), "corrugated", .8)
        with m.thin():
            for z in np.arange(z0 + .5, z1, 2.6):
                plain(m, x0, x1, under - .16, under, z - .06, z + .06, "steel", .65, "-x+y", bevel=0)
            for x in (-28.5, -21.9, -13.0):
                m.beam((x, under - .24, z0 + .1), (x, under - .24, z1 - .1), .14, .18, "steel", .6)
            # Pipes, cables and lamps under the roof.
            pipe(m, [(-19.2, under - .3, z0 + .3), (-19.2, under - .3, z1 - .3)], .08, "rust")
            pipe(m, [(-24.2, under - .3, z0 + .3), (-24.2, under - .3, z1 - .3)], .06)
            bundle(m, [(-16.8, under - .2, z0 + .3), (-16.8, under - .2, z1 - .3)], 5)
            for z in np.arange(z0 + 1.6, z1, 4.0):
                for x in (-18.7, -26.6):
                    light_bar(m, (x, under - .32, z - .7), (x, under - .32, z + .7), "lamp_warm" if x > -20 else "neon_cyan", .07)
            for i, z in enumerate(np.arange(z0 + 2.4, z1 - 1, 4.2)):
                lantern_row(m, (-20.4, under - .15, z), (-16.6, under - .15, z), 3, .25, (("neon_pink", "neon_amber"), ("lamp_warm", "neon_violet"))[i % 2])
        for z in (13, 19, 25, 31):
            m.glow((-18.7, under - .8, z), NEON["lamp_warm"], .5)
            m.glow((-27, under - .8, z), NEON["neon_cyan"], .5)
    thing(g, "Roof", roof)
    for i, (x, z) in enumerate([(x, z) for z in (10.3, 18.2, 26.0, 33.7) for x in (-12.3, -19.4, -24.9)]):
        box(g, f"Post{i}", x - .2, x + .2, 0, under, z - .2, z + .2, PAINT, 1, "-y+y", color=(.36, .3, .36), bevel=.03)

    def feet(m):
        """Plates and bolts under the posts, and steel arms under the roof."""
        with m.small():
            for x in (-12.3, -19.4, -24.9):
                for z in (10.3, 18.2, 26.0, 33.7):
                    with m.at(x, 0, z):
                        put(m, 0, 0, 0, (.5, .014, .5), "steel", .8, .004, skip="-y")
                        for ry in (0, 90, 180, 270):
                            with m.at(ry=ry):
                                with m.at(.205, .014, .205):
                                    m.cylinder(.016, .02, "steel", 1.2, 6)
                                put(m, 0, .3, .2, (.3, .9, .008), "paint_yellow" if x > -20 else PAINT, .55, .003, skip="-z")
                                # An arm in the corner between post and roof.
                                m.beam((0, under - .5, .19), (0, under - .1, .55), .06, .05, "steel", .7)
                                put(m, 0, under - .6, .2, (.14, .2, .02), "steel", .8, .005, skip="-z")
    look(feet, "feet")
    # Two rows of stalls back to back with the lanes.
    for i, (x, z, ry) in enumerate(((-13.6, 14.3, 90), (-13.6, 22.2, 90), (-13.6, 29.8, 90), (-16.1, 12.8, -90), (-16.1, 16.8, -90), (-16.1, 23.8, -90), (-16.1, 28.2, -90),
                                    (-22.2, 13.9, 90), (-22.2, 20.6, 90), (-22.2, 24.4, 90), (-22.2, 31.0, 90))):
        prop(g, f"Stall{i}", x, 0, z, ry, lambda m, i=i: stall(m, 300 + i, 2.9 if i not in (3, 4) else 2.7, 1.9, 2.3, "lamp_warm" if i % 3 else "lamp_cold"))

    def partition(m):
        """Between the stalls and the fast lane. Two half closed doors hang over the lane."""
        for a, b in ((12.3, 17.6), (26.6, 32.4)):
            mass(m, -25.0, -24.8, 0, under, a, b, "corrugated", skip="-y+y", grid=(0, 0), tint=.85, drips=0)
            with m.thin():
                for s, x in (("+x", -24.8), ("-x", -25.0)):
                    with wall(m, s, x, (a + b) / 2, 0), m.at(-1.8, 0, 0):
                        posters(m, 3.6, 5, 1.6)
        for z in (19.6, 25.4):
            plain(m, -30, -24.9, 1.45, under, z - .09, z + .09, "shutter", .9, "-x+y", bevel=0)
            plain(m, -30, -24.9, 1.33, 1.46, z - .12, z + .12, "paint_yellow", .9, "-x", bevel=.02)
            with m.thin():
                for s, way in (("+z", 1), ("-z", -1)):
                    with wall(m, s, z + way * .09, -27.4, 2.5):
                        picture(m, "sign_wide", 9, 2.6, .65, .012)
            for way in (-1, 1):
                m.glow((-27.4, 2.3, z + way * .5), cell_color("sign_wide", 9), .35)
    thing(g, "Partition", partition)

    def things(m):
        for x, z, seed, n in ((-29.2, 15.9, "m1", 2), (-29.2, 30.3, "m2", 1)):
            with m.at(x, 0, z, ry=90):
                crates(m, seed, n)
        with m.at(-20.3, 0, 27.5, ry=90):
            crates(m, "m3", 2)
        with m.at(-12.9, 0, 18.3, ry=90):
            crates(m, "m4", 1)
        with m.at(-22.4, 0, 17.4):
            barrel(m)
        with m.at(-22.6, 0, 27.7):
            barrel(m, (.6, .42, .3))
        # Above the ways in.
        for side, z in (("-z", z0), ("+z", z1)):
            with wall(m, side, z, -18.5, FIRST + .85):
                sign(m, "sign_wide", 5, 1.3, .9, .3, tube="neon_amber")
            with m.thin():
                for x in (-20.6, -18.5, -16.4):
                    m.beam((x, FIRST, z + (.9 if side == "-z" else -.9)), (x, FIRST + 1.2, z), .06, .06, "steel", .6)
        for z, cell in ((14.4, 0), (22.4, 1), (29.8, 2)):
            with wall(m, "+x", x1, z, under + .2):
                awning(m, 4.6, 1.2, .5, TARPS[(cell + 1) % 5])
        for z, cell in ((18.3, 6), (26.2, 7)):
            with wall(m, "+x", x1, z, FIRST + .1):
                blade(m, cell, 3.0, .6, tube="neon_pink" if cell % 2 else "neon_cyan")
    thing(g, "Things", things)

    # The ways onto its roof.
    k.two(g, "RoofStairs", (-15.5, 0, 38), (3.0, FIRST, 8), 0, True, stairs_look)

    def up(m):
        with m.at(-15, FIRST, (FAR + 12.1) / 2):
            steel_stairs(m, 2.0, TRACK - FIRST, 12.1 - FAR, PAINT)
        with m.thin():
            for s in (-1, 1):
                m.beam((-15 + s * 1.0, FIRST + 1.0, 12.1), (-15 + s * 1.0, TRACK + 1.0, FAR), .05, .05, PAINT, .5)
                for t in (.05, .5, .95):
                    p = vec(-15 + s * 1.0, FIRST + (TRACK - FIRST) * t, 12.1 + (FAR - 12.1) * t)
                    m.beam(p, p + UP, .04, .04, PAINT, .5)
    thing(g, "StairsUp", up)

    def catwalk(m):
        grated_deck(m, -12, -7, FIRST, 20.9, 23.3, mat=PAINT)
        rail(m, [(-12, FIRST, 20.9), (-7, FIRST, 20.9)], 1, PAINT, .5)
        rail(m, [(-12, FIRST, 23.3), (-7, FIRST, 23.3)], -1, PAINT, .5)
        with m.thin():
            light_bar(m, (-10.5, FIRST - .42, 22.1), (-8.5, FIRST - .42, 22.1), "neon_cyan")
        m.glow((-9.5, FIRST - .9, 22.1), NEON["neon_cyan"], .5)
    span(g, "CatwalkFloor", -12, -7, FIRST - .25, FIRST, 20.9, 23.3)
    thing(g, "Catwalk", catwalk)

    def on_top(m):
        with m.at(-27.2, FIRST, 13.2):
            roof_unit(m, 2.6, 1.35, 1.6)
        with m.at(-13.6, FIRST, 30.6, ry=90):
            roof_unit(m, 2.2, 1.25, 1.4)
        with m.at(-27.4, FIRST, 30.0):
            tank(m, .95, 1.7, .8)
        with m.at(-14.5, FIRST, 17.0, ry=90):
            skylight(m, 3.4, 1.6, .35)
        with m.at(-27.4, FIRST, 21.4, ry=90):
            skylight(m, 3.4, 1.6, .35)
        duct(m, [(-29.5, FIRST + .22, 15), (-29.5, FIRST + .22, 27.8)], .9, .42)
        with m.at(-25.2, FIRST, 32.9):
            crates(m, "roof", 2)
        for x, z, h in ((-29.3, 28.3, 3.2), (-12.6, 33.2, 2.6)):
            with m.at(x, FIRST, z):
                antenna(m, h)
    thing(g, "OnTop", on_top)


RIDGE = [(-20.5, 14.0, 8.6), (-22.6, 12.5, 13.0), (-22.2, 10.8, 18.2), (-18.2, 10.1, 23.4), (-12.6, 11.0, 28.0), (-8.2, 13.0, 33.0)]


def ridge():
    """A glass roof over the market's roof, steep enough to surf on."""
    line = smooth(RIDGE, 5)
    k.surf("Surf", "Ridge", line, 3.2, 4.6, draw_ridge)
    cuts = surf_cuts(line, 3.2, 4.6)

    def frames(m):
        """It stands on slanting legs."""
        for i in (2, 9, 16):
            top, right, left = cuts[i]
            way = unit((cuts[i + 1][0] - cuts[i - 1][0]) * vec(1, 0, 1))
            side = np.cross(way, UP)
            foot = top * vec(1, 0, 1) + UP * FIRST
            high = top - UP * 4.6
            for s in (-1, 1):
                m.beam(foot + side * s * .9, high + side * s * 2.2 + UP * .06, .26, .26, PAINT, (.34, .36, .44), .03, up=way)
            with m.thin():
                h = high[1] - FIRST
                m.beam(foot + side * 1.2 + UP * h * .5, foot - side * 1.2 + UP * h * .5, .1, .1, "steel", .7)
                for s in (-1, 1):
                    with m.at(*(foot + side * s * .9)):
                        m.cylinder(.3, .04, "steel", .6, 10)
        # A leg in the street for the far end.
        top = cuts[22][0]
        m.beam((top[0], 0, top[2]), (top[0], top[1] - 4.55, top[2]), .5, .5, PANEL, .8, .05, up=(0, 0, 1))
        with m.thin(), m.at(top[0], 0, top[2]):
            for ry in (0, 90, 180, 270):
                with m.at(ry=ry), m.at(0, 0, .25):
                    m.quad((-.2, .02, .004), (.2, .02, .004), (.2, .35, .004), (-.2, .35, .004), "paint_yellow", .7)
            with m.at(0, 1.7, .25):
                poster(m, 3, .4)
    thing("Surf", "Legs", frames)
    for i in (4, 11, 18, 23):
        for a in (1, -1):
            m.glow(vec(a, 1, a) * (line[i] + UP * .6), NEON["neon_violet"], .45)


def draw_ridge(m, cuts):
    """Dark panes between steel bars, some with light behind them. The lower edges and the
    crest shine. Everything that sticks out does so by a few millimetres."""
    for n, (a, b) in enumerate(zip(cuts, cuts[1:])):
        long = float(np.linalg.norm(b[0] - a[0]))
        for i, j in ((0, 1), (2, 0)):
            out = unit(np.cross(a[j] - a[i], b[i] - a[i]))
            at = lambda t, u: (a[i] * (1 - t) + b[i] * t) * (1 - u) + (a[j] * (1 - t) + b[j] * t) * u
            # The two triangles of the solid.
            dark = (.5, .52, .6)
            m.face([a[i], b[j], b[i]], "window_dark", 1)
            m.face([a[i], a[j], b[j]], "window_dark", 1)
            twist = [at(0, 0), at(0, 1), at(1, 1), at(1, 0)]
            up = out * .008
            bar = lambda p, q, wide, mat, c: m.beam(p + out * .0, q + out * .0, wide, .022, mat, c, up=out)
            bar(twist[0], twist[1], .1, PAINT, dark)
            for u in (.33, .66) if i == 0 else (.34, .67):
                bar(twist[0] * (1 - u) + twist[1] * u, twist[3] * (1 - u) + twist[2] * u, .05, PAINT, dark)
            if (n * 3 + i) % 4 == 1:
                lo, hi = (.36, .64)
                p = [twist[0] * (1 - q) + twist[1] * q for q in (lo, hi)] + [twist[3] * (1 - q) + twist[2] * q for q in (hi, lo)]
                c = sum(p) / 4
                m.face([c + (q - c) * .9 + up for q in p], ("neon_violet", "neon_cyan")[n % 2], .4)
        m.face([a[1], a[2], b[2]], PLATES, .7)
        m.face([a[1], b[2], b[1]], PLATES, .7)
        for i, mat in ((1, "neon_cyan"), (2, "neon_cyan")):
            m.beam(a[i] + UP * .03, b[i] + UP * .03, .05, .07, mat, .8)
        m.beam(a[0], b[0], .08, .05, "glow_red")
    m.face([cuts[0][0], cuts[0][2], cuts[0][1]], PLATES, .8)
    m.face([cuts[-1][0], cuts[-1][1], cuts[-1][2]], PLATES, .8)


# --- The house on red's right, with its room and its roof ---

def tenement():
    g = "Tenement"
    x0, x1 = 12, 20
    sh = shop_hole
    upper = lambda a, b, seed: windows(a, b, (4.9, 7.6), seed)
    thing(g, "Front", lambda m: mass(m, x0, x1, 0, ROOF, 9.5, 17, PLASTER, skip="-y", grid=(3, 3), tint=.95, top="roof_felt", drips=5, holes={
        "-z": [sh(12.8, 15.6, 2.8, 101, "lamp_cold", "goods"), entry(16.6, 17.6, 12)] + [pane(13.0 + i * 2.3, 14.3 + i * 2.3, y, y + 1.4, 102) for i in range(3) for y in (4.6, 7.7)],
        "-x": [sh(10.2, 13.0, 2.8, 103, "lamp_warm", "food", y0=.6), shutter_hole(13.8, 16.2, 2.6, 104)] + upper(9.8, 16.8, 105),
        "+x": [vents(10.4, 12.4, .8, 2.0), entry(13.4, 14.4, 13), pane(10.2, 11.2, 4.9, 6.2, 106), entry(13.0, 14.0, 14, h=FIRST + 2.2) | {"y0": FIRST}, pane(15.0, 16.3, 5.0, 6.3, 107)],
        "+z": []}))
    thing(g, "Over", lambda m: mass(m, x0, x1, 3.1, ROOF, 17, 20.5, PLASTER, skip="-z+z", grid=(3, 3), tint=.88, top="roof_felt", bottom="corrugated", drips=2, holes={"-x": upper(17.2, 20.4, 108), "+x": [pane(18.1, 19.4, 5.0, 6.3, 109)]}))
    thing(g, "Rear", lambda m: mass(m, x0, x1, 0, FIRST, 20.5, 34, PANEL, skip="-y", grid=(0, 0), tint=.8, top=TILES, drips=3, holes={
        "-x": [sh(21.2, 24.2, 2.8, 110, "lamp_warm", "goods"), entry(25.0, 26.0, 15), sh(29.8, 33.2, 2.8, 111, "lamp_cold", "machines")],
        "+z": [shutter_hole(12.8, 15.6, 2.7, 112), sh(16.4, 19.2, 2.8, 113, "lamp_warm", "food", y0=.6)],
        "+x": [shutter_hole(21.4, 24.0, 2.6, 114), entry(25.2, 26.2, 16), vents(27.4, 30, .8, 2.0)], "-z": [vents(13, 15, .6, 1.6)]}))
    # The room on the first floor: a hall of play machines.
    lid = 7.3
    thing(g, "Top", lambda m: mass(m, x0, x1, lid, ROOF, 20.5, 34, PLASTER, skip="-z", grid=(3, 3), tint=.95, top="roof_felt", bottom="corrugated", drips=5, holes={
        "-x": windows(20.8, 33.8, (7.75,), 115, 1.25, 1.05, 1.3), "+z": windows(12.2, 19.8, (7.75,), 116, 1.25, 1.05, 1.3), "+x": windows(20.8, 33.8, (7.75,), 117, 1.25, 1.05, 1.3)}))

    def room(m):
        t = .25
        op = lambda a, b, lo, hi: hole(a, b, lo, hi, t, None, None)
        thin_wall_z(m, x0, x0 + t, FIRST, lid, 20.5, 34, PLASTER, [op(21.4, 23.6, FIRST + 1.0, FIRST + 2.5), op(24.2, 26.0, FIRST + 1.0, FIRST + 2.5), op(27.2, 29.2, FIRST, FIRST + 2.5), op(30.4, 33.0, FIRST + 1.0, FIRST + 2.5)])
        thin_wall_z(m, x1 - t, x1, FIRST, lid, 20.5, 34, PLASTER, [op(21.3, 22.9, FIRST, FIRST + 2.4), op(24.4, 28.0, FIRST + 1.1, FIRST + 2.4), op(30.8, 32.6, FIRST, FIRST + 2.4)])
        thin_sides(m, x0 + t, x1 - t, FIRST, lid, 34 - t, 34, PLASTER, [op(13.4, 15.6, FIRST + 1.0, FIRST + 2.5), op(16.4, 18.6, FIRST, FIRST + 2.5)])
        m.quad((x0 + t, FIRST, 20.5), (x1 - t, FIRST, 20.5), (x1 - t, lid, 20.5), (x0 + t, lid, 20.5), PLASTER, .9)
        with m.thin():
            # Frames around what is open, and a strip along the floor.
            for side, plane, list_ in (("+x", x0 + t, ((21.4, 23.6, 1.0, 2.5), (24.2, 26.0, 1.0, 2.5), (27.2, 29.2, 0, 2.5), (30.4, 33.0, 1.0, 2.5))),
                                       ("-x", x1 - t, ((21.3, 22.9, 0, 2.4), (24.4, 28.0, 1.1, 2.4), (30.8, 32.6, 0, 2.4))), ("-z", 34 - t, ((13.4, 15.6, 1.0, 2.5), (16.4, 18.6, 0, 2.5)))):
                other, far = {"+x": ("-x", x0), "-x": ("+x", x1), "-z": ("+z", 34)}[side]
                for a, b, lo, hi in list_:
                    for one, where in ((side, plane), (other, far)):
                        trim(m, one, where, a, b, FIRST + lo, FIRST + hi, .5, lo > 0)
                doors = [(a - .07, b + .07) for a, b, lo, _ in list_ if lo == 0]
                start, end = (20.5, 34 - t) if side[1] == "x" else (x0 + t, x1 - t)
                cuts = [start] + [v for one in doors for v in one] + [end]
                for a, b in zip(cuts[::2], cuts[1::2]):
                    with wall(m, side, plane, (a + b) / 2, FIRST):
                        put(m, 0, 0, .012, (b - a, .12, .024), SOFT, (.16, .15, .2), .006, skip="-z-y")
        # Machines back to back, and along the blind wall.
        for i in range(5):
            with m.at(13.6 + i * .8, FIRST, 20.52):
                cabinet(m, 400 + i)
        for i in range(4):
            for ry, x in ((90, 16.02), (-90, 15.98)):
                with m.at(x, FIRST, 24.7 + i * .8, ry=ry):
                    cabinet(m, 410 + i * 2 + (ry > 0))
        with m.at(19.72, FIRST, 29.5, ry=-90):
            vending(m, "room", 13)
        with m.thin():
            for x in (13.9, 18.1):
                for a in (21.6, 25.6, 29.6):
                    light_bar(m, (x, lid - .1, a), (x, lid - .1, a + 2.4), "neon_violet" if x < 15 else "neon_cyan", .07)
            pipe(m, [(16, lid - .2, 20.6), (16, lid - .2, 33.7)], .1, "steel")
            stripe(m, 13.1, 13.16, 21, 33.4, "neon_pink", .5, FIRST + .005)
            stripe(m, 18.84, 18.9, 23.4, 33.4, "neon_cyan", .5, FIRST + .005)
        with m.at(16, lid - .55, 24.0, ry=180):
            sign(m, "sign_wide", 3, .5, .4)
        m.glow((14, lid - .9, 26), NEON["neon_violet"], .7)
        m.glow((18, lid - .9, 30), NEON["neon_cyan"], .7)
    thing(g, "Room", room)

    def bridge(m):
        grated_deck(m, 7, 12, FIRST, 27.0, 29.4, mat=PAINT)
        rail(m, [(7, FIRST, 27.0), (12, FIRST, 27.0)], 1, PAINT, .5)
        rail(m, [(7, FIRST, 29.4), (12, FIRST, 29.4)], -1, PAINT, .5)
        with m.thin():
            light_bar(m, (8.5, FIRST - .42, 28.2), (10.5, FIRST - .42, 28.2), "neon_pink")
        m.glow((9.5, FIRST - .9, 28.2), NEON["neon_pink"], .5)
    span(g, "BridgeFloor", 7, 12, FIRST - .25, FIRST, 27.0, 29.4)
    thing(g, "Bridge", bridge)

    def signs(m):
        for z, cell, y, h in ((11.0, 0, 6.4, 4.4), (18.6, 1, 6.2, 3.6), (26.6, 8, 8.4, 2.6)):
            with wall(m, "-x", x0, z, y):
                blade(m, cell, h, .8, tube=("neon_pink", "neon_cyan", "neon_amber")[cell % 3])
        for z, cell, side in ((11.7, 5, "-x"), (22.7, 12, "-x"), (31.5, 7, "-x")):
            with wall(m, side, x0, z, 3.4):
                sign(m, "sign_wide", cell, .7, .45)
        with wall(m, "-z", 9.5, 15.3, 3.4):
            sign(m, "sign_wide", 3, .8, .6, tube="neon_green")
        with wall(m, "-z", 9.5, 18.6, 5.0):
            sign(m, "sign_tall", 9, 3.8, .7, .2, tube="neon_pink")
        with wall(m, "+z", 34, 14.2, 3.4):
            sign(m, "sign_wide", 13, .7, .45)
        with wall(m, "+z", 34, 17.8, 3.3):
            awning(m, 3.2, 1.0, .35, TARPS[3])
        with wall(m, "+z", 34, 19.4, 8.3):
            sign(m, "sign_square", 7, 0.9, .3)
        for s, x in (("-x", x0), ("+x", x1)):
            with wall(m, s, x, 18.75, 2.8):
                sign(m, "sign_wide", 9, .42, .35, tube="neon_cyan")
        # In the passage below.
        with m.thin():
            light_bar(m, (14, 3.0, 18.75), (15.6, 3.0, 18.75), "neon_cyan")
            light_bar(m, (17, 3.0, 18.75), (18.6, 3.0, 18.75), "lamp_cold")
            pipe(m, [(x0, 2.7, 17.14), (x1, 2.7, 17.14)], .08, "rust")
            bundle(m, [(x0, 2.5, 17.03), (x1, 2.5, 17.03)], 4)
            with wall(m, "+z", 17, 12.9, 0):
                posters(m, 2.8, 4, 1.45)
        m.glow((16, 2.4, 18.75), NEON["neon_cyan"], .5)
        with m.at(18.2, 0, 20.0):
            crates(m, "pass", 1)
    thing(g, "Signs", signs)

    def on_top(m):
        # The big sign frame over the street, tanks and machines.
        with m.at(12.9, ROOF, 14.2, ry=-90):
            billboard(m, "sign_wide", 1, 1.9, .9, 1.0, .5, "neon_pink")
        with m.at(12.8, ROOF, 29.2, ry=-90):
            billboard(m, "screen", 2, 2.6, .7, .9, .5, "neon_cyan")
        with m.at(18.3, ROOF, 11.6):
            tank(m, 1.05, 1.9, .9)
        with m.at(16.8, ROOF, 17.4):
            roof_unit(m, 2.6, 1.4, 1.6)
        with m.at(17.6, ROOF, 22.6, ry=90):
            roof_unit(m, 2.2, 1.25, 1.5)
        with m.at(15.8, ROOF, 32.0):
            roof_unit(m, 2.4, 1.3, 1.5)
        duct(m, [(16.8, ROOF + .5, 18.4), (16.8, ROOF + .5, 21.0)], .5, .42)
        with m.at(18.9, ROOF, 32.8):
            dish(m, .6)
        with m.at(19.4, ROOF, 15.6):
            antenna(m, 4.0)
        with m.at(14.6, ROOF, 22.0):
            dish(m, .45)
        with m.at(18.9, ROOF, 29.6, ry=-60):
            hologram(m, 3, 2.6)
    thing(g, "OnTop", on_top)


# --- The back alley ---

def alley():
    g = "Alley"
    # Its far side: tiles to run along, doors below and windows above.
    x = 27.0
    holes = [shutter_hole(10.6, 13.2, 2.5, 120), entry(14.2, 15.2, 41), vents(16.6, 19.0, .8, 2.2), entry(20.4, 21.4, 42), shutter_hole(23.0, 25.8, 2.5, 121), vents(27.2, 28.8, 1.4, 2.4), entry(30.2, 31.2, 43), shutter_hole(32.2, 34.8, 2.5, 122)]
    thing(g, "Back", lambda m: mass(m, x, X + 1, 0, 13, 9.5, 36, TILES, skip="-y+x", grid=(0, 0), tint=.82, top="roof_felt", drips=14, dirt=(.25, .3), holes={"-x": holes + windows(10, 35.6, (9.4,), 123, 1.3, 1.2, 1.5)}))

    def face(m):
        with m.thin():
            # Lines of light mark the stretch to run on.
            for y, mat in ((4.3, "neon_cyan"), (7.9, "glow_red")):
                m.beam((x - .012, y, 11), (x - .012, y, 34.5), .03, .07, mat)
            for z in np.arange(13, 33, 4.0):
                for s in (-1, 1):
                    m.face([(x - .006, 5.9, z - .4), (x - .006, 5.9 + s * .45, z + .1), (x - .006, 5.9 + s * .45, z + .35), (x - .006, 5.9, z - .15)], "neon_cyan", .5, flip=s < 0)
                    m.face([(x - .006, 5.9, z + .1), (x - .006, 5.9 + s * .45, z + .6), (x - .006, 5.9 + s * .45, z + .85), (x - .006, 5.9, z + .35)], "neon_cyan", .35, flip=s < 0)
            with wall(m, "-x", x, 0, 0):
                pipe(m, [(9.6, 3.55, .1), (35.9, 3.55, .1)], .08, "rust")
                pipe(m, [(9.6, 3.35, .07), (35.9, 3.35, .07)], .05)
                bundle(m, [(9.6, 3.8, .02), (35.9, 3.8, .02)], 5)
                for a in (13.7, 19.6, 26.5, 31.7):
                    pipe(m, [(a, 0, .07), (a, 3.3, .07)], .05, "rust" if a < 20 else "steel")
            for a in (16.0, 22.2, 29.4):
                with wall(m, "-x", x, a, 1.1):
                    meter(m)
            with wall(m, "-x", x, 26.4, 1.0):
                junction(m, .6, .9)
            with wall(m, "-x", x, 19.3, 0):
                posters(m, 1.0, 1, 1.5)
        m.glow((x - .6, 4.3, 16), NEON["neon_cyan"], .6)
        m.glow((x - .6, 4.3, 28), NEON["neon_cyan"], .6)
        for a, mat in ((14.7, "lamp_warm"), (20.9, "neon_pink"), (30.7, "lamp_warm")):
            with wall(m, "-x", x, a, 2.75):
                put(m, 0, 0, .09, (.5, .14, .18), PAINT, .4, .02, skip="-z")
                put(m, 0, -.03, .09, (.42, .03, .13), mat, skip="+y")
                m.glow((0, -.35, .5), NEON[mat], .35)
        for z in (11.9, 24.4):
            with wall(m, "-x", x, z, 9.0 - .95 + .05):
                aircon(m)
        for z, cell in ((18.0, 10), (33.4, 11)):
            with wall(m, "-x", x, z, 10.3):
                blade(m, cell, 2.6, .5, tube="neon_violet")
    thing(g, "Face", face)

    # The balcony along the house, and the stairs at both of its ends.
    def balcony(m):
        for a, b in ((12.0, 20.0), (20.0, 27.0), (27.0, 34.0)):
            grated_deck(m, 20, 22.2, FIRST, a, b, mat=PAINT)
            with m.thin():
                for z in (a + .4, b - .4):
                    m.beam((20.02, FIRST - 1.3, z), (22.0, FIRST - .3, z), .08, .1, "steel", .7, up=(0, 0, 1))
                light_bar(m, (21.2, FIRST - .42, (a + b) / 2 - .8), (21.2, FIRST - .42, (a + b) / 2 + .8), "lamp_warm")
            m.glow((21.4, FIRST - .9, (a + b) / 2), NEON["lamp_warm"], .45)
        rail(m, [(22.2, FIRST, 13.9), (22.2, FIRST, 12.0)], 1, PAINT, .5)
        rail(m, [(22.2, FIRST, 30.0), (22.2, FIRST, 19.3)], 1, PAINT, .5)
        rail(m, [(22.2, FIRST, 34.0), (22.2, FIRST, 32.2)], 1, PAINT, .5)
        with wall(m, "+x", 20, 16.9, FIRST + .15):
            aircon(m)
        with wall(m, "+x", 20, 23.7, FIRST + .02):
            put(m, 0, 0, .2, (.6, .5, .36), TILES, .9, .02)
        grasses(m, 20.05, 20.35, 23.45, 23.95, FIRST + .5, 70)
    span(g, "BalconyFloor", 20, 22.2, FIRST - .25, FIRST, 12.0, 34)
    thing(g, "Balcony", balcony)
    flights = (("Home", 21.1, 0, FIRST, 34, 41.6, 2.2, 0), ("Station", 21.1, FIRST, TRACK, FAR, 12.0, 2.2, 0), ("One", 23.05, FIRST, 7.0, 14.0, 19.4, 1.7, 180), ("Two", 21.0, 7.0, ROOF, 20.9, 26.3, 1.7, 180))
    for name, x0, y0, y1, a, b, w, ry in flights:
        def flight(m, q=(x0, y0, y1, a, b, w, ry)):
            x0, y0, y1, a, b, w, ry = q
            with m.at(x0, y0, (a + b) / 2, ry=ry):
                steel_stairs(m, w, y1 - y0, b - a, PAINT)
                h, d = y1 - y0, b - a
                for s in (-1, 1):
                    with m.thin():
                        for t in np.linspace(.04, .96, 5):
                            p = vec(s * (w / 2 - .03), h * t, d / 2 - d * t)
                            m.beam(p, p + UP * 1.0, .04, .04, PAINT, .45)
                        m.beam((s * (w / 2 - .03), 1.0, d / 2), (s * (w / 2 - .03), h + 1.0, -d / 2), .05, .05, PAINT, .5)
                        m.beam((s * (w / 2 - .03), .5, d / 2), (s * (w / 2 - .03), h + .5, -d / 2), .03, .03, PAINT, .45)
        thing(g, "Flight" + name, flight)

    def landings(m):
        grated_deck(m, 20, 23.9, 7.0, 19.4, 20.9, mat=PAINT)
        grated_deck(m, 20, 21.9, ROOF, 26.3, 28.0, mat=PAINT)
        rail(m, [(23.9, 7.0, 20.9), (23.9, 7.0, 19.4)], 1, PAINT, .5)
        rail(m, [(21.85, 7.0, 20.9), (23.9, 7.0, 20.9)], -1, PAINT, .5)
        rail(m, [(21.9, ROOF, 28.0), (21.9, ROOF, 26.3)], 1, PAINT, .5)
        rail(m, [(20.0, ROOF, 28.0), (21.9, ROOF, 28.0)], -1, PAINT, .5)
        # Posts down to the street.
        for x1, z1, y1 in ((23.7, 19.6, 6.75), (23.7, 20.7, 6.75)):
            plain(m, x1 - .06, x1 + .06, 0, y1, z1 - .06, z1 + .06, PAINT, .4, "-y+y", bevel=0)
    span(g, "LandingOne", 20, 23.9, 6.75, 7.0, 19.4, 20.9)
    span(g, "LandingTwo", 20, 21.9, ROOF - .25, ROOF, 26.3, 28.0)
    thing(g, "Landings", landings)

    def things(m):
        with m.at(26.3, 0, 17.8, ry=-90):
            skip(m)
        with m.at(20.55, 0, 27.4, ry=90):
            skip(m, 1.8, (.45, .35, .28))
        with m.at(25.9, 0, 27.2, ry=86):
            crates(m, "a1", 2)
        with m.at(20.6, 0, 11.0):
            barrel(m, (.55, .4, .3))
        with m.at(20.25, 0, 15.3, ry=90):
            bags(m, "b1", 4)
        with m.at(26.6, 0, 22.4, ry=-90):
            bags(m, "b2", 3)
        with m.at(26.2, 0, 32.2, ry=-90):
            bags(m, "b3", 2)
        # Washing, lanterns and cables across.
        with m.thin():
            for z, y in ((14.8, 8.9), (29.6, 8.6), (23.4, 9.2)):
                cable(m, (20.0, y, z), (27.0, y + .3, z + .6), .5)
            for z in (17.0, 25.2, 32.4):
                lantern_row(m, (20.0, 8.9, z), (27.0, 8.8, z - .4), 5, .5)
            p = cable(m, (22.0, 8.4, 30.6), (27.0, 8.6, 31.0), .25)
            for i, c in ((3, TARPS[1]), (5, (.7, .68, .64)), (7, TARPS[0])):
                with m.at(*p[i], ry=4):
                    for flip in (False, True):
                        m.face([(-.3, -.75, 0), (.3, -.75, 0), (.3, 0, 0), (-.3, 0, 0)], "tarp", c, flip=flip)
        m.glow((23.5, 8.0, 17), NEON["neon_amber"], .45)
        m.glow((23.5, 8.0, 32), NEON["neon_pink"], .45)
        for z in (12.6, 24.9, 32.0):
            with wall(m, "+x", 20, z, 1.0), m.thin():
                meter(m) if z > 13 else junction(m)
    thing(g, "Things", things)
    k.launch("Launch", "Alley", (25.1, 0, 36.6), 0, 3.4, 3, draw=launch_look)


# --- The street, and what hangs above it ---

def street():
    g = "Street"

    def draw(m):
        # A food cart, a van and the rest of the cover around the core.
        with m.at(-7.6, 0, 11.6, ry=60):
            stall(m, 500, 2.6, 1.8, 2.3)
        with m.at(-6.2, 0, 8.6, ry=8):
            crate(m, (1.6, 1.1, .9), (.5, .42, .6))
        for x in (-3.4, -1.9, 7.3, 8.6):
            with m.at(x, 0, 12.4):
                bollard(m)
        with m.at(7.6, 0, 13.2, ry=90):
            planter(m, 2.4, .8, 1.05)
        for x, z, ry in ((-10.9, 14.6, 90), (10.9, 17.4, -90), (-12.6, 36.2, 50), (12.8, 36.4, -40), (-9.0, 44.6, 180), (21.5, 52.6, 180)):
            with m.at(x, 0, z, ry=ry):
                street_lamp(m, mat="lamp_cold" if z > 20 else "lamp_warm")
        # By the walls under the tracks.
        for x in (-29.98, 29.88):
            with m.at(x, 0, 8.6, ry=90 if x < 0 else -90):
                vending(m, f"s{x}", 8 if x < 0 else 9)
        with m.at(-21.4, 0, 4.9):
            crates(m, "u1", 2)
        with m.at(21.4, 0, 5.4, ry=90):
            crates(m, "u2", 2)
        with m.at(-13.2, 0, 7.8, ry=180):
            bench(m, 2.0)
        with m.at(13.0, 0, 8.6, ry=180):
            bench(m, 2.0)
    thing(g, "Things", draw)

    def above(m):
        """Signs on cables across the street. They are there for the grapple too."""
        for z, xs, y in ((15.6, ((-5.2, 3), (4.6, 10)), 13.0), (46.0, ((-15.0, 6), (15.4, 13)), 13.2)):
            a, b = vec(-X, 13.6, z), vec(X, 13.6, z)
            p = cable(m, a, b, .9, .03, parts=24)
            with m.thin():
                m.tube([q + UP * .22 for q in p], .02, "steel", .3, 4, caps=False)
            for x, cell in xs:
                t = (x + X) / (2 * X)
                top = 13.6 - .9 * 4 * t * (1 - t)
                with m.at(x, top - 1.0, z):
                    with m.thin():
                        for s in (-.5, .5):
                            m.tube([(s, .68, 0), (s, 1.0, 0)], .02, "steel", .5, 5)
                    with m.at(0, 0, -.35):
                        sign(m, "sign_square", cell, 1.25, .5, .7, both=True, tube="neon_cyan" if x > 0 else "neon_pink")
        with m.thin():
            for a, b, sag in (((-12, 8.6, 20), (12, 9.4, 21.5), .8), ((-12, 5.0, 27.6), (12, 9.0, 26), .7), ((-30, 12, 39), (-6.1, 13.6, 38), .7), ((30, 12, 40), (6.1, 13.6, 38), .7), ((12, 9.6, 33), (6.1, 12, 37.5), .3), ((12, 9.3, 10.5), (17, 10, -2), .4)):
                cable(m, a, b, sag)
                cable(m, vec(*a) + vec(0, -.2, .15), vec(*b) + vec(0, -.15, .1), sag * 1.2)
    thing(g, "Above", above)

    def house_signs(m):
        """Blades and boxes on the houses around."""
        for side, plane, at, y, cell, h in (("+x", -29.5, 39.2, 6.6, 12, 4.0), ("+x", -29.9, 47.8, 6.4, 13, 3.6), ("+x", -29.65, 16.2, 7.6, 14, 3.4), ("-x", 29.7, 40.4, 6.6, 15, 4.0), ("-x", 30, 51.0, 6.4, 4, 3.4),
                                            ("-z", 54, -25.6, 6.6, 5, 4.0), ("-z", 53.6, -12.4, 6.6, 6, 3.8), ("-z", 53.7, 12.9, 6.6, 7, 3.8), ("-z", 53.9, 23.0, 6.6, 3, 4.0)):
            with wall(m, side, plane, at, y):
                blade(m, cell, h, .7, tube=("neon_pink", "neon_cyan", "neon_amber", "neon_violet")[cell % 4])
        for side, plane, at, y, cell, h in (("+x", -29.5, 36.4, 3.2, 8, .7), ("+x", -29.5, 41.6, 3.2, 1, .6), ("+x", -29.9, 49.8, 3.2, 13, .75), ("-x", 29.7, 38.4, 3.2, 3, .75), ("-x", 30, 49.2, 3.2, 5, .75), ("-z", 54, -23.4, 3.2, 10, .75),
                                            ("-z", 53.6, -16.9, 3.2, 6, .6), ("-z", 53.7, 10.7, 3.2, 8, .7), ("-z", 53.9, 21.0, 3.2, 11, .75), ("+x", -30, 4.7, 3.2, 0, .8), ("-x", 29.9, 2.3, 3.2, 15, .7)):
            with wall(m, side, plane, at, y):
                sign(m, "sign_wide", cell, h, .5)
        for side, plane, at, y, cell, w in (("-z", 54, -24.5, 10.9, 1, 2.4), ("-z", 53.9, 24.2, 11.0, 3, 2.4)):
            with wall(m, side, plane, at, y):
                sign(m, "screen", cell, w, .8, tube="neon_violet")
    thing(g, "HouseSigns", house_signs)


def strongest(glows, most=45):
    """Lights of one colour that stand close together become one. Keeps the strongest of
    one half, and the same for the other."""
    half = sorted((g for g in glows if (g[0][2], g[0][0]) > (0, 0)), key=lambda g: -g[2])
    kept = []
    for at, color, strong in half:
        near = [q for q in kept if q[1] == color and np.linalg.norm(q[0] - at) < 4.0]
        if near:
            near[0][2] = min(1.2, near[0][2] + strong * .35)
        else:
            kept.append([at, color, strong])
    kept = sorted(kept, key=lambda g: -g[2])[:most]
    print(f"{len(glows)} lights, {len(half)} in one half, {2 * len(kept)} kept")
    return [g for at, color, strong in kept for g in ((at, color, strong), (at * vec(-1, 1, -1), color, strong))]


if __name__ == "__main__":  # neon_open.py takes parts from here.
    shell()
    viaduct()
    thing("Train", "Train", train)
    noodle_house()
    gate()
    home()
    market()
    ridge()
    tenement()
    alley()
    street()

    m.flat = {"asphalt", "cast_floor", "road_paint", "street_tiles", "posters", "screen", "sign_square", "sign_tall", "sign_wide", "hologram", "glass", "window_warm", "glow_red", "glow_blue",
              "lamp", "lamp_cold", "lamp_warm", "neon_amber", "neon_cyan", "neon_green", "neon_pink", "neon_violet"}
    m.save("neon")
    m.rough().save("neon_mirror")
    home_spawns = [(-5.4, FIRST, 50), (4.6, FIRST, 50.6), (16.4, 0, 45.4), (-24.0, 0, 45.4), (20.6, 0, 50.6), (-20.6, 0, 50.6)]
    spawns = [(-2.2, FIRST, 21.6), (-4.4, FIRST, 50), (16.4, 0, 44.8), (-24.4, 0, 46.4), (24.4, 0, 23.4), (16.0, FIRST, 30.8), (-18.6, 0, 21), (-25.6, FIRST, 25.8)]
    hills = [(0, 0, 0), (0, FIRST, 26), (0, FIRST, -26), (22, PLATFORM, 1.6), (-22, PLATFORM, -1.6)]
    k.save(["neon", "neon_skyline"], (0, FIRST, 26), spawns, home_spawns, hills, (0, 0, HOOP[2]), HOOP, (X + 1, Z + 1), glows=strongest(m.glows), scenes=[("Traffic", "world/neon_traffic.tscn")],
           targets=[("Stationary", (-4, .01, 8), 1, ""), ("Strafing", (-9.5, .01, 30), 1, "strafes = true\n"), ("Shooting", (0, FIRST + .01, -26), 2, "rotation_degrees = Vector3(0, 180, 0)\n")])
