"""The open version of Neon Ward: models/maps/neon_open.glb, its mirror, world/neon_open.tscn and
world/neon_open_targets.tscn.

A wide crossing at night where everybody walks at once. Seen from red's home (+Z):
- in the middle the Beacon, a cube of screens on four legs that one can run through below,
- between the crossing and home a low shop with a large picture, which hides the homes from each other,
- along both sides a tram line four metres up. On the right it stands on posts, with a hollow
  tram on it and a wide walk below; on the left a row of shops fills the room below, with a stop on top.
Three stairs lead up on each side. Everything is described for the red end.
"""
import neon
from neon_parts import *

m = Street((28.0, 20.0))
k = Works("neon_open", m, {"paint_red": "paint_blue", "glow_red": "glow_blue"})
span, thing, look = k.span, k.thing, k.look
X, Z = 26, 38
DECK, EDGE, UNDER = 4.0, 18.0, 3.35  # The tram line: how high, where it begins, and its lower side.
RAILS = 23.1
CROSS = (12.0, 9.0)  # Half of the asphalt of the crossing.

# The parts of neon.py build into this map, and with its sizes.
neon.m, neon.k, neon.X, neon.Z, neon.FIRST = m, k, X, Z, DECK
neon.span, neon.block, neon.thing, neon.look = k.span, k.block, k.thing, k.look
plain, box, prop, house = neon.plain, neon.box, neon.prop, neon.house
DIM = (.3, .32, .38)
_details = neon.train_details


def _near_details(m, wins):
    """Cushions, frames and springs of the tram show only from near: that halves their size in the file."""
    with m.small():
        _details(m, wins)


neon.train_details = _near_details


# --- The ground ---

def floor():
    k.add("Shell", "Floor", (0, -1, 0), (2 * X, 1, 2 * Z))
    cx, cz = CROSS

    def draw(m):
        for x0, x1, z0, z1, mat, low, high in (
                (-cx, cx, 0, 20, "asphalt", .8, 1.0), (-9, 9, 20, Z, "asphalt", .8, 1.0), (-X, -cx, 0, cz, "asphalt", .8, 1.0), (cx, X, 0, cz, "asphalt", .8, 1.0),
                (-20.4, -cx, cz, 20, "street_tiles", .8, 1.0), (cx, EDGE, cz, 20, "street_tiles", .8, 1.0), (-20.4, -9, 20, Z, "street_tiles", .8, 1.0), (9, EDGE, 20, Z, "street_tiles", .8, 1.0),
                (EDGE, X, cz, Z, TILES, .75, .95), (-X, -20.4, cz, Z, DARK, .5, .5)):
            ground(m, x0, x1, z0, z1, mat, low=low, high=high)
        # Flush kerbs.
        for s in (-1, 1):
            for x0, x1, z0, z1 in ((cx - .15, cx + .15, cz, 20), (8.85, 9.15, 20, Z), (cx, X, cz - .15, cz + .15), (9, cx, 19.85, 20.15)):
                long = max(x1 - x0, z1 - z0)
                n = round(long / 1.2)
                for i in range(n):
                    t = [(a + (b - a) * i / n + .012, a + (b - a) * (i + 1) / n - .012) if b - a == long else (a, b) for a, b in ((x0, x1), (z0, z1))]
                    plain(m, *sorted((s * t[0][0], s * t[0][1])), 0, .012, *t[1], RAW, .8 + .2 * m.r.random(), "-y", bevel=0)
        # The crossing: straight over all four streets, and from corner to corner.
        for x in np.arange(-10.9, 11, 1.15):
            stripe(m, x - .29, x + .29, 12.4, 15.8, "road_paint", .9)
        for s in (-1, 1):
            for z in np.arange(.575, 8.4, 1.15):
                stripe(m, *sorted((s * 13.4, s * 16.8)), z - .29, z + .29, "road_paint", .9)
            with m.at(ry=s * -38 + (180 if s < 0 else 0)):
                for x in np.arange(5.0, 13.4, 1.15):
                    stripe(m, x - .29, x + .29, -1.7, 1.7, "road_paint", .9, .006)
        for z in np.arange(27.4, 37, 2.6):
            stripe(m, -.06, .06, z, z + 1.4, "road_paint", (.95, .66, .16))
        for s in (-1, 1):
            stripe(m, *sorted((s * .6, s * 8.6)), 16.4, 16.8, "road_paint", .85)
            for z0, z1 in ((10.5, 17), (30, 35)):
                stripe(m, *sorted((s * 17.5, s * 17.78)), z0, z1, "grating", .7, .006)
        stripe(m, -8.8, 8.8, 27.0, 27.14, "paint_red", .9)
        # Yellow knobbly tiles where people wait.
        for s in (-1, 1):
            stripe(m, *sorted((s * 12.3, s * 12.9)), 9.6, 19.6, "paint_yellow", .55)
        for x, z in ((-4.5, 18.2), (6.5, 10.4), (-10.2, 3.1), (7.2, 30.6), (-8.0, 34.2), (15.2, 6.1)):
            with m.at(x, 0, z):
                manhole(m)
    look(draw, "floor")


# --- The houses around ---

def high_door(a, b, number):
    return {**entry(a, b, number, h=DECK + 2.35), "y0": DECK}


def tunnel(a, b, y0, y1, bars):
    """Where a street or the tram goes on between the houses: dark, and closed."""
    def draw(m, w, h, d):
        for i in range(int(w / bars) + 1):
            put(m, min(w - .03, .03 + i * bars), 0, -.2, (.05, h, .05), "steel", .6, skip="+y-y")
        for y in (.55, 1.05):
            n = round(w / .6)
            for i in range(n):
                put(m, w * (i + .5) / n, y, -.17, (w / n, .22, .05), "paint_yellow" if i % 2 else "void", .9, skip="-x+x-z")
        for x in (.5, w / 2, w - .5):
            put(m, x, h - .42, -.14, (.3, .2, .08), "neon_pink", .9, .02, skip="-z")
    return hole(a, b, y0, y1, .9, draw, "void", solid=.14)


def shell():
    floor()
    for s, n in ((-1, "West"), (1, "East")):
        span("Shell", n + "Back", *sorted((s * (X + .5), s * (X + 1))), 0, 13, 0, Z)
    span("Shell", "EndBack", -X - 1, X + 1, 0, 13, Z + .5, Z + 1)
    sh, sd = shop_hole, shutter_hole
    # West, above the shops and the stop.
    house("W1", "w", 0, 11, 12.6, .0, PLATES, .9, [tunnel(0, 5.6, 0, 3.1, .5)], 211, floors=(8.2, 10.6), ledge=False)
    house("W2", "w", 11, 25, 13.4, .0, TILES, .8, [], 212, floors=(9.2,), extra=[high_door(13, 14.2, 61), high_door(21.6, 22.8, 62)], ledge=False)
    house("W3", "w", 25, 38, 12.2, .0, PLASTER, 1.0, [], 213, floors=(8.3,), extra=[high_door(33.5, 34.6, 63)], ledge=False)
    # East: smooth enough to run along, above the line and below it.
    house("E1", "e", 0, 9, 13.0, .0, PLASTER, .95, [tunnel(0, 5.6, 0, 3.1, .5)], 221, floors=(8.3, 10.8), ledge=False)
    house("E2", "e", 9, 24, 12.4, .0, TILES, .82, [sd(10.0, 12.8, 2.5, 21), entry(13.6, 14.6, 71), sd(16.0, 18.8, 2.5, 22), vents(19.6, 21.6, .8, 2.0), entry(22.2, 23.2, 72)], 222, floors=(9.9,), ledge=False)
    house("E3", "e", 24, 38, 13.2, .0, PANEL, .85, [sd(24.8, 27.4, 2.5, 23), entry(28.4, 29.4, 73), sh(30.6, 33.6, 2.7, 251, "lamp_cold", "bare"), sd(34.4, 37.0, 2.5, 24)], 223, floors=(9.9,), ledge=False)
    # The end, with a hoarding across the street in its middle.
    line = lambda s: {**tunnel(*sorted((s * (RAILS - 1.75), s * (RAILS + 1.75))), DECK, DECK + 3.3, .35)}
    house("EndA", "s", -26, -17, 12.8, .0, PLATES, .9, [line(-1)], 231, floors=(8.9,), ledge=False)
    house("EndB", "s", -17, -7.5, 13.6, .3, TILES, .75, [sh(-16.2, -13.0, 2.7, 261, "lamp_warm", "bare"), entry(-12.2, -11.2, 33), sd(-10.6, -8.0, 2.6, 29)], 232)
    house("EndC", "s", -7.5, 7.5, 14.6, .0, PLATES, .6, [], 233, floors=(), ledge=False)
    house("EndD", "s", 7.5, 16.5, 12.4, .3, PANEL, .8, [sh(8.3, 11.3, 2.7, 263, "lamp_warm", "bare"), sd(12.2, 15.2, 2.6, 25)], 234)
    house("EndE", "s", 16.5, 26, 13.0, .0, PLASTER, .9, [sd(18.0, 20.6, 2.5, 26), entry(22.0, 23.0, 34), line(1)], 235, floors=(8.9,), ledge=False)
    box("Shell", "Hoarding", -7.4, 7.4, 0, 2.9, Z - .35, Z, "corrugated", .9, "-y+z", bevel=.0)

    def hoarding(m):
        with m.thin(), wall(m, "-z", Z - .35, 0):
            for x in np.arange(-7.3, 7.4, 1.825):
                put(m, x, 0, .02, (.1, 2.95, .06), "steel", .7, .01, skip="-z-y")
            put(m, 0, 2.86, .0, (14.9, .1, .14), "steel", .75, .01)
            m.beam((-7.3, 2.55, .015), (7.3, 2.55, .015), .24, .02, "paint_red", up=(0, 0, 1))
            for i in range(9):
                x = -6.8 + i * 1.7
                with m.at(x, 2.99, .03):
                    m.lathe([(.06, 0), (.07, .1), (.03, .15), (0, .16)], "neon_amber", .9, 8, caps=False)
            with m.at(-6.6, 0, .03):
                posters(m, 4.6, 7, 1.35)
            with m.at(2.2, 0, .03):
                posters(m, 4.4, 6, 1.35)
        with wall(m, "-z", Z, 0, 9.0):
            sign(m, "screen", 2, 5.4, 1.1, .3, tube="neon_violet")
        with m.thin():
            m.beam((-7.4, 4.6, Z - .03), (7.4, 4.6, Z - .03), .05, .1, "glow_red", .8)
            for s in (-1, 1):
                m.beam((s * 7.2, 4.6, Z - .03), (s * 7.2, 14.2, Z - .03), .1, .05, "glow_red", .8, up=(0, 0, 1))
        m.glow((0, 4.2, Z - 1.5), NEON["lamp_warm"], .5)
    thing("Shell", "HoardingLook", hoarding)
    look(beyond, "beyond")


def beyond(m):
    """Roofs and houses between this map and the city of Neon Ward, which begins further out."""
    with m.small("Beyond"):
        for s in (-1, 1):
            a, b = sorted((s * (X + .9), s * 32.5))
            plain(m, a, b, 10, 11.3, 0, 56, PLASTER, .6, "-y", "roof_felt", 0)
            for z, h, d in ((6, 1.8, 4.0), (19, 2.9, 5.0), (30, 1.4, 3.0)):
                q = s * 30.6
                plain(m, q - 1.2, q + 1.2, 11.3, 11.3 + h + 1.4, z - d / 2, z + d / 2, PANEL if h > 2 else TILES, .6, "-y", "roof_felt", 0)
                for i in range(int(d / 1.3)):
                    x = q - s * 1.205
                    c = z - d / 2 + .9 + i * 1.3
                    with wall(m, "-x" if s > 0 else "+x", x, c, 11.3 + h * .5):
                        m.quad((-.4, 0, .01), (.4, 0, .01), (.4, 1.0, .01), (-.4, 1.0, .01), "window_warm" if (i + int(z)) % 3 == 0 else "window_dark", .8)
        r = random.Random("far houses")
        for x0, x1, z0, high, mat, tone in ((-32, -21, 42.6, 19.5, PANEL, .6), (-20.6, -10.5, 44.0, 25.0, TILES, .55), (-10.2, 9.0, 43.2, 15.6, PLASTER, .55), (9.4, 17.6, 44.4, 28.0, PLATES, .6), (18, 32, 42.8, 21.0, PLASTER, .6)):
            plain(m, x0, x1, 8, high, z0, 57, mat, tone, "-y+z", "roof_felt", 0)
            plain(m, x0 - .15, x1 + .15, high, high + .35, z0 - .15, 57, RAW, .55, "+z", "roof_felt", 0)
            lit = ("window_warm", "lamp_cold")[int(high) % 2]
            n = int((x1 - x0 - .8) / 1.75)
            for i in range(n):
                for y in np.arange(14.4, high - 1.5, 2.5):
                    x = x0 + (x1 - x0) * (i + .5) / n
                    with wall(m, "-z", z0, x, y):
                        on = r.random() < .3
                        m.quad((-.55, 0, .012), (.55, 0, .012), (.55, 1.4, .012), (-.55, 1.4, .012), lit if on else "window_dark", r.uniform(.25, .5) if on else 1)
                        put(m, 0, -.1, .05, (1.25, .1, .1), RAW, .6, skip="-z")
            for x in (x0 + 2.2, x1 - 2.4):
                with m.at(x, high + .35, z0 + 2):
                    put(m, 0, 0, 0, (2.2, r.uniform(.9, 2.0), 1.8), PAINT, .5, skip="-y")
                    m.tube([(.9, 0, .6), (.9, r.uniform(3, 6), .6)], .05, "steel", .5, 5)
        # Pictures on them, which shine over the roofs of the end.
        for x, y, z, kind, cell, h in ((-15.5, 18.8, 44.0, "sign_tall", 3, 7.0), (11.4, 19.6, 44.4, "sign_tall", 11, 8.0), (24.6, 17.6, 42.8, "screen", 1, 3.9), (-26.6, 16.6, 42.6, "sign_wide", 6, 1.7), (15.3, 24.6, 44.4, "sign_square", 9, 2.6)):
            w = h * {"sign_wide": 4.0, "sign_tall": .25, "sign_square": 1.0, "screen": 16 / 9}[kind]
            with wall(m, "-z", z, x, y):
                put(m, 0, -h / 2 - .12, .12, (w + .24, h + .24, .24), PAINT, DIM, skip="-z")
                picture(m, kind, cell, w, h, .25, .8)


# --- The Beacon ---

def beacon():
    """Four screens around a block, on legs. It is its own other half."""
    leg, half = 3.5, 4.2
    y0, y1 = 6.0, 12.0

    def draw(m):
        for sx in (-1, 1):
            for sz in (-1, 1):
                a, b = sorted((sx * (leg - .5), sx * (leg + .5)))
                c, d = sorted((sz * (leg - .5), sz * (leg + .5)))
                mass(m, a, b, 0, y0, c, d, PLATES, skip="-y+y", grid=(0, 2.0), tint=.8, drips=1)
                plain(m, a - .08, b + .08, 0, .25, c - .08, d + .08, RAW, .7, "-y", bevel=.03)
                with m.thin():
                    for x in (a, b):
                        for z in (c, d):
                            m.beam((x, .3, z), (x, y0, z), .05, .05, "neon_cyan" if sx * sz > 0 else "neon_pink", .9, up=(0, 0, 1))
                with wall(m, "+z" if sz > 0 else "-z", sz * (leg + .5), sx * leg, 3.3):
                    sign(m, "sign_tall", 0 if sx * sz > 0 else 3, 3.0, .6, .1)
                with wall(m, "+x" if sx > 0 else "-x", sx * (leg + .5), sz * leg, 3.3):
                    sign(m, "sign_tall", 13 if sx * sz > 0 else 11, 3.0, .6, .1)
                with m.thin():
                    # Arms from the legs to the block.
                    m.beam((sx * 2.95, y0 - 1.3, sz * 2.95), (sx * 1.7, y0, sz * 1.7), .16, .2, "steel", .7)
        plain(m, -half - .5, half + .5, y0, y0 + .5, -half - .5, half + .5, PANEL, .8, bevel=.05)
        plain(m, -half, half, y0 + .5, y1, -half, half, PLATES, .6, "-y", "roof_felt", bevel=.0)
        plain(m, -half - .6, half + .6, y1, y1 + .55, -half - .6, half + .6, PANEL, .75, "", "roof_felt", bevel=.05)
        for side, way, cell in (("+z", 1, 0), ("-z", -1, 1), ("+x", 1, 3), ("-x", -1, 2)):
            with wall(m, side, way * half, 0, (y0 + .5 + y1) / 2):
                sign(m, "screen", cell, 4.75, 1.2, .22)
            with wall(m, side, way * (half + .5), 0), m.thin():
                m.beam((-half - .5, y0 + .25, .015), (half + .5, y0 + .25, .015), .03, .12, "neon_cyan" if side[1] == "z" else "neon_pink")
            with wall(m, side, way * (half + .6), 0), m.thin():
                m.beam((-half - .6, y1 + .28, .015), (half + .6, y1 + .28, .015), .03, .16, "neon_violet" if side[1] == "z" else "neon_amber")
                for x in np.arange(-4.2, 4.3, 1.2):  # Lamps that light the screens' upper edge.
                    put(m, x, y1 - .16, -.25, (.5, .07, .14), "steel", .6, .01)
        # Below it: light that falls on the middle of the crossing.
        with m.thin(), m.at(0, y0 - .01, 0, basis=turn((1, 0, 0), 90)):
            disc(m, 1.15, PAINT, .5, 32, .02)
            for r0, r1, mat in ((.55, .75, "lamp_cold"), (1.25, 1.36, "neon_cyan"), (2.0, 2.08, "neon_pink"), (2.75, 2.8, "neon_violet")):
                hoop(m, r0, r1, mat, 1, 40, .025)
        for x, z in ((1.5, 1.5), (-1.5, 1.5), (0, .5)):
            m.glow((x, 4.6, z), NEON["lamp_cold"], .8)
        # The mast, with four holograms that close to a cube of light.
        top = y1 + .55
        truss(m, (0, top, 0), (0, top + 11, 0), .8, .05, up=(0, 0, 1))
        plain(m, -1.3, 1.3, top, top + .7, -1.3, 1.3, PAINT, 1, "-y", bevel=.04, color=DIM)
        with m.thin():
            for i, y in enumerate((top + 8.2, top + 9.8)):
                with m.at(0, y, 0, basis=turn((1, 0, 0), -90)):
                    for z, way in ((.04, 1), (-.04, -1)):
                        hoop(m, 1.5 - .4 * i, 1.62 - .4 * i, ("neon_cyan", "neon_pink")[i], 1, 32, z)
                        with m.at(ry=180):
                            hoop(m, 1.5 - .4 * i, 1.62 - .4 * i, ("neon_cyan", "neon_pink")[i], 1, 32, z)
            with m.at(0, top + 11, 0):
                m.sphere(.16, "neon_pink", 1, 10, 7)
            for side, way, cell in (("+z", 1, 2), ("-z", -1, 2), ("+x", 1, 0), ("-x", -1, 0)):
                with wall(m, side, way * 3.3, 0, top + 2.0 + 1.85):
                    picture(m, "hologram", cell, 6.58, 3.7)
                with wall(m, side, way * 3.3, 0, top):
                    put(m, 0, 0, 0, (5.0, .16, .3), PAINT, DIM, .02, skip="-y")
                    put(m, 0, .16, 0, (4.8, .02, .12), "neon_cyan", .8, skip="-y")
        for s in (-1, 1):
            m.glow((0, top + 2.6, s * 3.8), (.3, .8, 1.0), .7)
            m.glow((s * 3.8, top + 2.6, .1), (.3, .8, 1.0), .7)
    thing("Beacon", "Beacon", draw, both=False)

    def mark(m):
        """Rings in the street under it."""
        for r0, r1, mat, gaps in ((2.35, 2.5, "neon_amber", 8), (2.56, 2.62, "steel", 99), (1.0, 1.06, "neon_amber", 4)):
            for i in range(48):
                if i % gaps == gaps - 1:
                    continue
                a, b = (vec(math.sin(t), 0, math.cos(t)) for t in (2 * math.pi * i / 48, 2 * math.pi * (i + 1) / 48))
                m.face([a * r0 + UP * .006, a * r1 + UP * .006, b * r1 + UP * .006, b * r0 + UP * .006], mat, .5)
    mark(m)


# --- The shop between the crossing and home ---

def corner_shop():
    g = "Shop"
    x0, x1, z0, z1, top = -6.4, 6.4, 22.4, 26.0, 3.0
    sh = shop_hole
    thing(g, "House", lambda m: mass(m, x0, x1, 0, top, z0, z1, TILES, skip="-y", grid=(0, 0), tint=.85, top="roof_felt", drips=3, holes={
        "-z": [sh(-5.8, -2.6, 2.55, 271, "lamp_warm", "food", y0=.6), entry(-1.9, -.9, 7), sh(-.2, 2.8, 2.55, 272, "lamp_cold", "goods"), shutter_hole(3.6, 5.8, 2.4, 27)],
        "+z": [shutter_hole(-5.8, -3.2, 2.4, 28), entry(-2.4, -1.4, 8)], "-x": [vents(23.2, 25.2, .7, 1.9)], "+x": [shutter_hole(23.0, 25.4, 2.4, 30)]}))
    k.launch("Launch", "Shop", (4.3, 0, z1 + .01), 0, 3.6, top, draw=neon.launch_look)

    def things(m):
        with m.at(-2.2, top, 23.6, ry=180):
            billboard(m, "screen", 0, 4.3, .35, 1.1, .6, "neon_pink")
        # Its back: a red line of light and a name, so that one knows the way home.
        with m.at(-2.2, top + 2.7, 23.72):
            sign(m, "sign_wide", 4, 1.1, .5, .14)
        with m.thin():
            for y in (.5, 4.55):
                m.beam((-5.9, top + y, 23.72), (1.5, top + y, 23.72), .04, .08, "glow_red", .8)
        with m.at(3.1, top, 24.9):
            roof_unit(m, .9, .8, .9, 1)
        for x, cell in ((-4.2, 1), (1.3, 7)):
            with wall(m, "-z", z0, x, 2.84):
                sign(m, "sign_wide", cell, .42, .5, tube="neon_cyan" if cell == 7 else "neon_amber")
        with wall(m, "-z", z0, -4.2, 2.6):
            awning(m, 3.5, 1.0, .3, TARPS[0])
        with wall(m, "+z", z1, .2, 0):
            vending(m, "open a", 5)
        with m.thin():
            m.beam((x0, top + .02, z1 + .02), (2.4, top + .02, z1 + .02), .05, .06, "glow_red", .8)
            m.beam((x0, top + .02, z0 - .02), (x1, top + .02, z0 - .02), .05, .06, "neon_violet", .8)
    thing(g, "Things", things)


# --- The tram line on both sides ---

def deck_look(m, s):
    """The red half of one line, s is its side. The line ends in the house at the end."""
    lane = lambda a, b: sorted((s * a, s * b))
    plain(m, *lane(EDGE, X), UNDER, DECK, 0, Z, PLATES, .8, "+y-z+z" + ("+x" if s > 0 else "-x"), bevel=0)
    ground(m, *lane(EDGE, 21.3), 0, Z, "street_tiles", DECK, 2.2, .75, .95)
    ground(m, *lane(21.3, X), 0, Z, RAW, DECK, 2.2, .65, .85)
    with m.thin():
        stripe(m, *lane(21.1, 21.3), 0, Z, "paint_yellow", .85, DECK + .005)
        for z in np.arange(.5, Z, 1.0):
            stripe(m, *lane(RAILS - 1.25, RAILS + 1.25), z - .13, z + .13, DARK, .7, DECK + .003)
        for q in (-.72, .72):
            stripe(m, *lane(RAILS + q - .2, RAILS + q + .2), 0, Z, DARK, .8, DECK + .005)
            stripe(m, *lane(RAILS + q - .05, RAILS + q + .05), 0, Z, "steel", 1, DECK + .009)
        # The edge: a beam, ribs and a line of light.
        x = s * (EDGE - .03)
        for y in (UNDER + .05, DECK - .06):
            m.beam((x, y, 0), (x, y, Z), .1, .1, PAINT, (.34, .36, .42))
        for z in np.arange(1, Z, 2.0):
            plain(m, *lane(EDGE - .07, EDGE), UNDER + .1, DECK - .1, z - .06, z + .06, PAINT, 1, "+x" if s > 0 else "-x", color=DIM, bevel=0)
        m.beam((s * (EDGE - .1), UNDER + .32, 0), (s * (EDGE - .1), UNDER + .32, Z), .03, .07, "neon_cyan" if s > 0 else "neon_pink")
    for z in (4, 12, 20, 28, 35):
        light = "lamp_cold" if s > 0 else "lamp_warm"
        q = s * (21.4 if s > 0 or z < 8 else 19.2)
        light_bar(m, (q, UNDER - .1, z - .8), (q, UNDER - .1, z + .8), light, .07)
        m.glow((q, UNDER - .7, z), NEON[light], .55)


def parapet(m, s, a, b):
    """A low wall at the edge of the line."""
    lane = lambda p, q: sorted((s * p, s * q))
    plain(m, *lane(EDGE, EDGE + .14), DECK, DECK + .95, a, b, PAINT, 1, "-y", color=(.3, .33, .4), bevel=.03)
    with m.thin():
        m.beam((s * (EDGE + .07), DECK + .97, a), (s * (EDGE + .07), DECK + .97, b), .2, .05, "steel", .8, .012)
        for z in np.arange(a + .9, b - .4, 1.8):
            plain(m, *lane(EDGE - .02, EDGE), DECK + .05, DECK + .9, z - .03, z + .03, PAINT, .5, bevel=0)
        m.beam((s * (EDGE - .012), DECK + .5, a + .1), (s * (EDGE - .012), DECK + .5, b - .1), .02, .05, "neon_violet", .8)


def lines():
    g = "Line"
    for s, n in ((1, "East"), (-1, "West")):
        span(g, n, *sorted((s * EDGE, s * X)), UNDER, DECK, 0, Z)
        look(lambda m, s=s: deck_look(m, s), "deck " + n)
        for i, (a, b) in enumerate(((1.2, 5.6), (16.4, 20.4), (34.4, 37.6)) if s > 0 else ((1.2, 5.2), (19.6, 24.6), (27.4, 31.0))):
            thing(g, f"Parapet{n}{i}", lambda m, s=s, a=a, b=b: parapet(m, s, a, b))
    # Posts on the open side.
    for i, z in enumerate((9.6, 16.6, 23.6, 33.0)):
        box(g, f"Post{i}", 18.5, 19.5, 0, UNDER, z - .5, z + .5, PANEL, .85, "-y+y", bevel=.06)

        def dress(m, z=z, i=i):
            plain(m, 18.2, X, UNDER - .35, UNDER, z - .3, z + .3, PANEL, .75, "+y", bevel=.04)
            with m.thin():
                for ry in (0, 90, 180, 270):
                    with m.at(19, 0, z, ry=ry), m.at(0, 0, .5):
                        m.quad((-.44, 0, .004), (.44, 0, .004), (.44, .35, .004), (-.44, .35, .004), "paint_yellow", .7)
                        if m.r.random() < .7:
                            with m.at(0, 1.6, 0):
                                poster(m, m.r.randrange(16), .55, m.r.uniform(-3, 3))
                with m.at(18.5, 2.35, z, ry=-90):
                    digits(m, 21 + i, .36, "paint_yellow")
        thing(g, f"PostHead{i}", dress)
    # Stairs up. The last number is the way they rise to.
    for name, x, z, wide, ry in (("East", 14.5, 28.0, 4.0, -90), ("West", -14.5, 12.0, 4.0, 90), ("Home", -14.5, 35.4, 3.2, 90)):
        k.two(g, "Stairs" + name, (x, 0, z), (wide, DECK, 7), ry, True, neon.stairs_look)

        def below(m, x=x, z=z, wide=wide):
            for q, side in ((z - wide / 2, "-z"), (z + wide / 2, "+z")):
                with wall(m, side, q + (.01 if side == "+z" else -.01), x + (1.6 if x > 0 else -1.6), 1.25):
                    sign(m, "sign_wide", 2 if (side == "-z") == (x > 0) else 9, .42, .45, .08)
        look(below, "below " + name)

    def tram(m):
        with m.at(RAILS - 4.75, DECK - neon.TRACK, 27.8, ry=90):
            neon.train(m)
        # Small ramps to its doors.
        for z in (27.8 - d for d in neon.DOORS):
            with m.at(21.6, DECK, z):
                m.prism([(-1.3, 0), (0, 0), (0, .58), (-.05, .58)], -.75, .75, "mesh_steel", .8)
                with m.thin():
                    for q in (-.77, .77):
                        m.beam((-1.28, .03, q), (-.04, .6, q), .05, .04, "paint_yellow", .9)
    thing("Tram", "Tram", tram)

    def east(m):
        """Cover on the line beside and behind the tram."""
        with m.at(19.3, DECK, 7.4):
            planter(m, 2.2, .8, 1.05)
        with m.at(23.4, DECK, 32.6, ry=90):
            crates(m, "line east", 2)
        with m.at(18.9, DECK, 31.6, ry=90):
            planter(m, 2.0, .7, 1.05)
    thing(g, "EastThings", east)


def stop():
    """The stop on the left, on top of the shops."""
    g = "Stop"
    y = DECK + 2.95

    def roof(m):
        a, b = -21.0, -18.3
        plain(m, a, b, y, y + .25, 15.6, 26.4, PAINT, 1, "", "roof_felt", .04, (.32, .34, .4))
        for z in (17.0, 21.0, 25.0):
            plain(m, -20.95, -20.69, DECK, y, z - .13, z + .13, PAINT, 1, "-y+y", color=DIM)
            with m.thin():
                m.beam((-20.7, y - .9, z), (-19.2, y, z), .08, .08, PAINT, DIM)
        with m.thin():
            m.beam((b + .015, y + .12, 15.6), (b + .015, y + .12, 26.4), .03, .08, "neon_pink")
            light_bar(m, (-19.6, y - .09, 16.4), (-19.6, y - .09, 25.6), "lamp_cold")
        for z in (18, 23.6):
            m.glow((-19.5, y - .9, z), NEON["lamp_cold"], .8)
        for z, cell in ((18.6, 8), (23.4, 15)):
            with m.at(-19.5, y - .5, z):
                with m.at(0, 0, -.08):
                    sign(m, "sign_wide", cell, .42, .25, .16, both=True)
        with m.at(-20.3, DECK, 19.0, ry=90):
            bench(m, 2.0)
        with m.at(-20.68, DECK, 23.0, ry=90):
            vending(m, "stop", 10)
    thing(g, "Roof", roof)

    def things(m):
        with m.at(-22.0, DECK, 9.4, ry=90):
            roof_unit(m, 2.2, 1.25, 1.4)
        with m.at(-19.2, DECK, 30.0, ry=90):
            planter(m, 2.4, .8, 1.05)
        with m.at(-24.0, DECK, 28.6):
            crates(m, "line west", 2)
    thing(g, "Things", things)


def shops():
    """Below the line on the left."""
    g = "Shops"
    sh, sd = shop_hole, shutter_hole
    front = -20.5
    thing(g, "Row", lambda m: mass(m, -X, front, 0, UNDER, 8.0, Z, TILES, skip="-y-x+z+y", grid=(0, 0), tint=.85, drips=6, holes={
        "+x": [sh(8.8, 11.6, 2.6, 281, "lamp_cold", "bare"), sd(12.6, 15.0, 2.4, 31), sh(16.2, 19.6, 2.7, 282, "lamp_warm", "food", y0=.6), entry(20.4, 21.4, 81), sh(22.2, 25.4, 2.7, 283, "lamp_cold", "goods"), sd(26.4, 29.2, 2.5, 32),
               sd(30.0, 33.2, 2.6, 33), entry(34.0, 35.0, 82)],
        "-z": [sh(-25.2, -22.0, 2.6, 285, "lamp_warm", "food", y0=.6)]}))

    def things(m):
        for z, cell, tube in ((10.2, 7, None), (17.9, 1, "neon_amber"), (23.8, 12, "neon_cyan"), (31.6, 5, None)):
            with wall(m, "+x", front, z, 3.02):
                sign(m, "sign_wide", cell, .44, .45, tube=tube)
        with wall(m, "-z", 8.0, -23.4, 3.0):
            sign(m, "sign_wide", 0, .46, .5, tube="neon_pink")
        for z in (15.6, 29.7):
            with wall(m, "+x", front, z, 1.2):
                meter(m)
    thing(g, "Things", things)
    # Signs that stick out over the crossing, to read along the street.
    def blades(m):
        for z, cell, tube in ((8.6, 8, "neon_violet"), (26.0, 6, "neon_cyan")):
            with wall(m, "+x", -EDGE, z, DECK - .6 + 1.9):
                blade(m, cell, 3.0, .6, tube=tube)
    thing(g, "Blades", blades)


# --- What stands in the street ---

def barrier(m, n=2, tint=(.62, .63, .62)):
    """A row of road barriers of plastic, 1.05 m high and 1.5 m long each, along X."""
    for i in range(n):
        with m.at((i - (n - 1) / 2) * 1.54, 0, 0):
            outline = [(-.3, 0), (.3, 0), (.3, .18), (.14, .5), (.1, 1.05), (-.1, 1.05), (-.14, .5), (-.3, .18)]
            with m.at(ry=-90):
                m.prism([(z, y) for z, y in outline], -.75, .75, SOFT, tint if i % 2 else (.75, .22, .12))
            m.core([(x, y, z) for x in (-.73, .73) for y, z in ((.02, -.28), (.02, .28), (.16, .28), (.16, -.28), (1.03, .08), (1.03, -.08))])
            with m.thin():
                for s in (-1, 1):
                    n_ = unit(vec(0, .04, .55)) * .006
                    a = [vec(-.7, .62, .129), vec(.7, .62, .129), vec(.7, .86, .117), vec(-.7, .86, .117)]
                    with m.at(ry=0 if s > 0 else 180):
                        m.face([q + n_ for q in a], "road_paint", .9)
                        for x in (-.45, 0, .45):
                            m.face([vec(x - .16, .62, .131) + n_, vec(x + .04, .62, .131) + n_, vec(x + .16, .86, .119) + n_, vec(x - .04, .86, .119) + n_], "paint_red", .8)
            if i in (0, n - 1):
                with m.thin(), m.at(0, 1.05, 0):
                    m.lathe([(.07, 0), (.08, .12), (.03, .18), (0, .19)], "neon_amber", 1, 10, caps=False)


def signal(m, arm=3.4):
    """A post with lights for cars and for people, which reaches over the street along +Z."""
    with m.unseen():
        put(m, 0, 0, 0, (.2, 5.2, .2), "steel")
    with m.thin():
        m.lathe([(.17, 0), (.17, .5), (.09, .6), (.08, 5.3)], PAINT, DIM, 14)
        m.beam((0, 5.05, 0), (0, 5.05, arm), .1, .1, PAINT, DIM)
        for z, mats in ((arm - .2, ("neon_green", "void", "void")), (arm - 1.7, ("neon_green", "void", "void"))):
            with m.at(0, 4.55, z, ry=90):
                for way in (0, 180):
                    with m.at(ry=way):
                        put(m, 0, 0, .09, (.95, .36, .18), PAINT, .3, .03, skip="-z")
                        for i, mat in enumerate(mats):
                            with m.at(-.3 + i * .3, .18, .182):
                                disc(m, .11, mat, 1, 14)
                                hoop(m, .11, .135, "steel", .5, 14, .03)
        for ry in (90, -90):
            with m.at(0, 2.3, 0, ry=ry):
                put(m, 0, 0, .17, (.34, .7, .16), PAINT, .3, .03)
                put(m, 0, .08, .255, (.22, .22, .01), "neon_green", .9, skip="-z")
    m.glow((0, 4.3, arm - .8), NEON["neon_green"], .4)


def street():
    g = "Street"
    prop(g, "VanEast", 9.8, 0, 11.2, 34, lambda m: box_van(m, (.5, .56, .62), 3))
    prop(g, "VanWest", -5.8, 0, 18.0, 74, lambda m: box_van(m, (.66, .5, .3), 10))
    prop(g, "VanHome", 13.2, 0, 34.2, 82, lambda m: box_van(m, (.42, .5, .46), 12))
    for i, (x, z, ry, n) in enumerate(((9.4, 2.6, 62, 2), (-9.0, 7.0, -38, 2), (2.6, 11.8, 6, 3), (-9.4, 28.2, 24, 2), (7.8, 19.2, -12, 2))):
        prop(g, f"Barrier{i}", x, 0, z, ry, lambda m, n=n: barrier(m, n))
    for i, (x, z, ry) in enumerate(((-16.4, 23.0, 90), (15.6, 18.0, -90))):
        prop(g, f"Stall{i}", x, 0, z, ry, lambda m, i=i: stall(m, 533 - i * 3, 2.9, 1.9, 2.35, "lamp_warm"))
    k.launch("Launch", "Street", (-11.9, 0, 15.9), 0, 3.4, 3, draw=neon.launch_look)

    def things(m):
        with m.at(15.4, 0, 22.6, ry=90):
            crates(m, "open corner", 2)
        with m.at(16.2, 0, 11.4, ry=90):
            planter(m, 2.6, .8, 1.05)
        for x, z, ry in ((-12.7, 9.8, 135), (12.7, 9.6, -135)):
            with m.at(x, 0, z, ry=ry):
                signal(m)
        for x, z, ry in ((-10.0, 21.6, 90), (9.9, 23.4, -90), (-9.8, 33.0, 90), (9.9, 31.8, -90)):
            with m.at(x, 0, z, ry=ry):
                street_lamp(m, mat="lamp_cold" if z < 25 else "lamp_warm")
        for x in (10.4, 11.6):
            with m.at(x, 0, 20.5):
                bollard(m)
        with m.at(24.9, 0, 21.0, ry=90):
            bench(m, 2.0)
        with m.at(-16.2, 0, 29.0, ry=90):
            planter(m, 2.6, .8, 1.05)
        with m.at(22.6, 0, 16.6, ry=90):
            crates(m, "walk a", 2)
        with m.at(23.4, 0, 27.0):
            skip(m, 1.8, (.45, .35, .28))
        with m.at(25.98, 0, 15.3, ry=-90):
            vending(m, "walk", 9)
        with m.at(-5.2, 0, 36.9, ry=180):
            skip(m)
        with m.at(5.6, 0, 36.9):
            barrel(m, (.55, .4, .3))
    thing(g, "Things", things)

    def above(m):
        """Signs on cables across the crossing. They are there for the grapple too."""
        for z, xs, y in ((11.4, ((-14.5, 3), (13.0, 10)), 12.0), (30.0, ((-13.0, 6), (12.0, 14)), 12.0)):
            p = cable(m, (-X, y, z), (X, y, z), .9, .03, parts=24)
            with m.thin():
                m.tube([q + UP * .22 for q in p], .02, "steel", .3, 4, caps=False)
            for x, cell in xs:
                t = (x + X) / (2 * X)
                with m.at(x, y - .9 * 4 * t * (1 - t) - 1.0, z):
                    with m.thin():
                        for s in (-.5, .5):
                            m.tube([(s, .68, 0), (s, 1.0, 0)], .02, "steel", .5, 5)
                    with m.at(0, 0, -.35):
                        sign(m, "sign_square", cell, 1.5, .5, .7, both=True, tube="neon_cyan" if x > 0 else "neon_pink")
        # From the houses to the Beacon.
        for a, b, sag in (((-X, 11.5, 4), (-4.8, 12.4, 2), 1.0), ((X, 12, 6), (4.8, 12.4, 3), 1.0), ((-7, 13.5, Z), (-3, 12.4, 4.8), 2.2), ((7, 13.5, Z), (3, 12.4, 4.8), 2.2)):
            cable(m, a, b, sag)
        lantern_row(m, (-EDGE, 6.9, 22.0), (-5.8, 7.2, 23.7), 5, .6)
        lantern_row(m, (1.4, 7.2, 23.7), (EDGE, 6.9, 22.0), 6, .6)
    thing(g, "Above", above)

    def house_signs(m):
        for side, plane, at, y, cell, h in (("+x", -X, 11.6, 9.0, 12, 3.4), ("+x", -X, 27.0, 8.6, 14, 3.4), ("-x", X, 8.0, 9.6, 15, 3.4), ("-x", X, 29.0, 9.9, 4, 3.0),
                                            ("-z", Z - .3, -12.2, 7.4, 1, 4.4), ("-z", Z - .3, 9.0, 7.2, 8, 4.0), ("-z", Z, 17.2, 7.8, 9, 3.6), ("-z", Z, -18.0, 8.0, 5, 3.6)):
            with wall(m, side, plane, at, y):
                blade(m, cell, h, .7, tube=("neon_pink", "neon_cyan", "neon_amber", "neon_violet")[cell % 4])
        for side, plane, at, y, cell, h in (("-z", Z - .3, -14.6, 3.25, 10, .66), ("-z", Z - .3, -9.3, 3.25, 11, .6), ("-z", Z - .3, 9.8, 3.25, 15, .66), ("-z", Z - .3, 13.7, 3.3, 3, .6)):
            with wall(m, side, plane, at, y):
                sign(m, "sign_wide", cell, h, .5)
        for side, plane, at, y, cell, h in (("-x", X, 16.5, 8.2, 3, 2.9), ("+x", -X, 5.4, 9.3, 1, 2.9)):
            with wall(m, side, plane, at, y):
                sign(m, "screen", cell, h, .8, .12, tube="neon_violet")
        with m.thin():
            # Lines of light mark the wall to run along, above the tram's line.
            for y, mat in ((DECK + 1.6, "neon_cyan"), (DECK + 5.3, "glow_red")):
                m.beam((X - .012, y, 9.2), (X - .012, y, 37.6), .03, .07, mat)
    thing(g, "HouseSigns", house_signs)


if __name__ == "__main__":
    shell()
    beacon()
    corner_shop()
    lines()
    stop()
    shops()
    street()
    m.flat = {"asphalt", "cast_floor", "road_paint", "street_tiles", "posters", "screen", "sign_square", "sign_tall", "sign_wide", "hologram", "glass", "window_warm", "glow_red", "glow_blue",
              "lamp", "lamp_cold", "lamp_warm", "neon_amber", "neon_cyan", "neon_green", "neon_pink", "neon_violet"}
    m.save("neon_open")
    m.rough().save("neon_open_mirror")
    from versions import opposite, write_scene
    with_blue = lambda spots: [q for p in spots for q in (p, opposite(p))]
    write_scene(k, ["neon_open", "neon_skyline"], (0, 0, 31), (X + 1, Z + 1),
                home_1=[(15.0, 0, 31.4), (16.2, 0, 36.4), (-7.6, 0, 35.4), (-2.4, 0, 34.6), (3.0, 0, 34.8), (23.0, 0, 35.0)],
                spawns=with_blue([(0, 0, 33), (15.6, 0, 31.8), (-12.6, 0, 31.4), (22.4, 0, 18.4), (19.6, DECK, 33.4), (-23.4, DECK, 20)]),
                hills=[(0, 0, 0)] + with_blue([(-12.4, 0, 25.4), (22.0, DECK, 3.6)]), flags=((0, 0, 34.6), (0, 0, -34.6)),
                zones=[(0, 0, 0), (-12.4, 0, 25.4), (12.4, 0, -25.4)], sites=([(-12.4, 0, 25.4), (22.6, 0, 11.4)], [(12.4, 0, -25.4), (-22.6, 0, -11.4)]),
                targets=[("Stationary", (-3, .01, 14), 1, ""), ("Strafing", (4, .01, -14), 1, "strafes = true\n"), ("Shooting", (0, .01, -31), 2, "rotation_degrees = Vector3(0, 180, 0)\n")],
                glows=neon.strongest(m.glows), scenes=[("Traffic", "world/neon_traffic.tscn")])
