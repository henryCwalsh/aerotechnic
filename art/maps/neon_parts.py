"""What the map Neon Ward is made of: shop fronts, signs, stalls, pipes, trains' parts and
everything else that stands around in a street at night.

Small things are drawn in detail, but solid as plain boxes, see hard(). Unless it says
otherwise a part has its foot at the origin, and its back at z = 0 if it hangs on a wall;
it faces +Z.
"""
import mapkit
import map_textures
from neon_goods import *

import neon_textures
mapkit.SOUNDS.update(dict.fromkeys(("metal_panels", "corrugated", "shutter", "painted_steel", "mesh_steel", "galvanised", "enamel"), "Color(0.45, 0.6, 0.7, 1)"))

PAINT, TILES, PLATES, PLASTER, DARK, PANEL, RAW = "painted_steel", "wall_tiles", "metal_panels", "dark_plaster", "dark_concrete", "panel_concrete", "raw_concrete"
NEON = {"neon_pink": (1.0, 0.16, 0.55), "neon_cyan": (0.10, 0.85, 1.0), "neon_amber": (1.0, 0.55, 0.12), "neon_violet": (0.55, 0.25, 1.0), "neon_green": (0.25, 1.0, 0.45),
        "neon_white": (0.95, 0.95, 1.0), "lamp_cold": (0.75, 0.88, 1.0), "lamp_warm": (1.0, 0.75, 0.45)}
CELLS = {"sign_wide": (2, 8), "sign_tall": (8, 2), "sign_square": (4, 4), "screen": (2, 2), "hologram": (2, 2), "posters": (4, 4)}
# What each cell of neon_signs.py shines like, in its order.
LETTERS = dict(zip("PCAVGW", list(NEON.values())))
CELL_COLORS = {"sign_wide": "PACVWCVGGPAWAVPC", "sign_tall": "PWACACVGPACVGAWA", "sign_square": "ACVWGWAVAWAPCGPC", "screen": "AACV", "hologram": "CPVA"}


def cell_color(kind, cell):
    return LETTERS[CELL_COLORS[kind][cell]]


class Street(Concrete):
    """A Concrete model that remembers where its signs shine."""
    glows = None

    def glow(self, at, color, strength):
        """A spot in front of a sign. at is in the sign's own space."""
        if self.glows is None:
            self.glows = []
        if self.drawn:
            self.glows.append((self.origin + self.matrix @ np.asarray(at, float), color, strength))


@contextmanager
def wall(m, side, plane, along, y=0.0):
    """On a wall that faces the side "+x" and so on. along is the place on the other axis."""
    ry = {"+z": 0, "+x": 90, "-z": 180, "-x": -90}[side]
    x, z = (plane, along) if side[1] == "x" else (along, plane)
    with m.at(x, y, z, ry=ry):
        yield m


@contextmanager
def hard(m, *boxes):
    """What is drawn inside only looks. Solid are these boxes: (x0, x1, y0, y1, z0, z1)."""
    with m.unseen():
        for x0, x1, y0, y1, z0, z1 in boxes:
            with m.at((x0 + x1) / 2, y0, (z0 + z1) / 2):
                m.box((x1 - x0, y1 - y0, z1 - z0), "steel")
            if min(x1 - x0, y1 - y0, z1 - z0) > 0.1:
                e = min(0.04, 0.1 * min(x1 - x0, y1 - y0, z1 - z0))
                m.core([(x, y, z) for x in (x0 + e, x1 - e) for y in (y0 + e, y1 - e) for z in (z0 + e, z1 - e)])
    with m.thin():
        yield m


# --- Signs ---

def picture(m, kind, cell, w, h, z=0.0, color=1.0, flip=False):
    """One cell of an atlas, around the origin."""
    columns, rows = CELLS[kind]
    c, r = cell % columns, cell // columns % rows
    e = 0.003
    u0, u1, v0, v1 = (c + e) / columns, (c + 1 - e) / columns, (r + e) / rows, (r + 1 - e) / rows
    m.face([(-w / 2, -h / 2, z), (w / 2, -h / 2, z), (w / 2, h / 2, z), (-w / 2, h / 2, z)], kind, color, uvs=[(u0, v1), (u1, v1), (u1, v0), (u0, v0)], flip=flip)


def sign(m, kind, cell, h, glow=1.0, deep=0.16, frame=PAINT, tint=(0.3, 0.3, 0.34), both=False, tube=None):
    """A lit box around the middle of its back. Its width follows from the picture. both: it
    shines to the back as well. tube: a neon line around it."""
    w = h * {"sign_wide": 4.0, "sign_tall": 0.25, "sign_square": 1.0, "screen": 16 / 9}[kind]
    b = min(0.07, 0.06 * min(w, h) + 0.02)
    with m.at(0, -h / 2 - b, deep / 2):
        m.box((w + 2 * b, h + 2 * b, deep), frame, tint, min(0.02, b * .4), skip="+z-z" if both else "+z")
        m.core([(x, y, z) for x in (-w / 2, w / 2) for y in (b, b + h) for z in (-deep * .45, deep * .45)])
    with m.thin():
        for way in (0, 180) if both else (0,):
            with m.at(0, 0, deep / 2, ry=way):
                z = deep / 2
                picture(m, kind, cell, w, h, z - 0.015)
                for x0, x1, y0, y1 in ((-w / 2 - b, w / 2 + b, h / 2, h / 2 + b), (-w / 2 - b, w / 2 + b, -h / 2 - b, -h / 2), (-w / 2 - b, -w / 2, -h / 2, h / 2), (w / 2, w / 2 + b, -h / 2, h / 2)):
                    m.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), frame, tint)
                if tube:
                    p = [(-w / 2 - b / 2, -h / 2 - b / 2, z + .02), (w / 2 + b / 2, -h / 2 - b / 2, z + .02), (w / 2 + b / 2, h / 2 + b / 2, z + .02), (-w / 2 - b / 2, h / 2 + b / 2, z + .02)]
                    for a, c in zip(p, p[1:] + p[:1]):
                        m.tube([a, c], 0.018, tube, sides=5)
        with m.small():
            # Brackets, and the cable that feeds it.
            if h > .3 and not both:
                for x in (-w * .36, w * .36):
                    put(m, x, h / 2 + b - .01, .03, (.05, .09, .06), "steel", .9, .006, skip="-z")
                m.tube(bent([(w * .2, h / 2 + b - .01, deep * .5), (w * .2, h / 2 + b + .07, deep * .5), (w * .2, h / 2 + b + .07, .02)], .05), .012, "steel", .35, 6)
    if glow > 0:
        m.glow((0, 0, deep + 0.35), cell_color(kind, cell), glow)
        if both:
            m.glow((0, 0, -0.35), cell_color(kind, cell), glow)


def blade(m, cell, h, glow=0.6, away=0.25, tube=None):
    """A tall sign that sticks out of a wall, to read along the street. Around its middle."""
    w = h * 0.25
    for y in (-h * .36, h * .36):
        with m.at(0, y - .03, away / 2):
            m.box((0.05, 0.06, away), "steel", 0.7, skip="-z+z")
    with m.at(-0.1, 0, away + w / 2 + .06, ry=90):
        sign(m, "sign_tall", cell, h, glow, 0.2, both=True, tube=tube)


def neon_tube(m, path, mat, r=0.03, glow=0.0):
    """A bent tube that shines."""
    with m.thin():
        m.tube(path, r, mat, sides=6)
    if glow:
        p = np.mean(np.asarray(path, float), axis=0)
        m.glow(p + vec(0, 0, .35), NEON[mat], glow)


def light_bar(m, a, b, mat="lamp_cold", size=0.06, glow=0.0):
    """A straight lamp in a dark holder, hanging under something."""
    a, b = vec(*a), vec(*b)
    with m.thin():
        m.beam(a + UP * size * .9, b + UP * size * .9, size * 2.2, size * .8, "steel", 0.6)
        m.beam(a, b, size, size, mat)
        with m.small():
            way = unit(b - a)
            for p, s in ((a, 1), (b, -1)):
                m.beam(p - way * s * .012, p + way * s * .03, size * 1.3, size * 1.3, "steel", .5, .006)
                q = p + way * s * .12 + UP * size * 1.2
                m.beam(q, q + UP * size * .9, .03, .012, "steel", .9)
    if glow:
        m.glow((a + b) / 2 - UP * .35, NEON[mat], glow)


def poster(m, cell, w=0.6, tilt=0.0, z=0.006):
    with m.thin(), m.at(0, 0, 0, basis=turn((0, 0, 1), tilt)):
        picture(m, "posters", cell, w, w * 1.4, z)


def posters(m, w, count, y=1.5):
    """A patch of a wall with paper on it, from x = 0 to w."""
    for i in range(count):
        with m.at(w * (i + .5) / count + m.r.uniform(-.06, .06), y + m.r.uniform(-.15, .15), 0):
            poster(m, m.r.randrange(16), min(.62, w / count * .85), m.r.uniform(-3, 3), .005 + .002 * (i % 3))


def hologram(m, cell, w):
    """Light in the air above a projector, seen from both sides. Nothing to bump into."""
    h = w * 9 / 16
    m.lathe([(.42, 0), (.42, .12), (.3, .2), (.3, .24)], PAINT, (.3, .3, .34), 12, smooth=False)
    with m.thin():
        hoop_at = m.at(0, .245, 0, basis=turn((1, 0, 0), -90))
        with hoop_at:
            hoop(m, .18, .26, "neon_cyan", 1, 16)
        with m.at(0, .7 + h / 2, 0):
            picture(m, "hologram", cell, w, h)
    m.glow((0, .7 + h / 2, .3), (0.3, 0.8, 1.0), 0.5)


# --- Fills for holes in walls, see concrete.hole() ---

GLASS = "glass"


def goods(m, w, h, d, r):
    """Shelves full of things, against the back of a shop."""
    rows = max(2, int((h - 0.5) / 0.48))
    for i in range(rows):
        y = 0.25 + i * (h - .55) / rows
        put(m, w / 2, y, -d + .16, (w - .1, .03, .28), PAINT, .5, .006, skip="-z-x+x")
        put(m, w / 2, y - .012, -d + .305, (w - .1, .045, .008), SOFT, (.8, .8, .76), skip="-z-x+x")  # Where the prices are.
        with m.at(.06, y + .03, -d + .17):
            shelf(m, r, w - .12, (h - .55) / rows - .08)
    for x in np.linspace(.05, w - .05, max(2, round(w / 1.1) + 1)):
        put(m, x, .0, -d + .03, (.04, h - .3, .04), "steel", .9, skip="-z-y")
    return rows


def surround(m, w, h, wide=.07, out=.03, mat=PAINT, tone=.6, foot=True):
    """A frame on the wall around a hole of this size. It stands out by a few centimetres."""
    for x in (-wide / 2, w + wide / 2):
        put(m, x, -wide if foot else 0, out / 2, (wide, h + wide * (1 if foot else 0), out), mat, tone, .01, skip="-z+y" + ("" if foot else "-y"))
    put(m, w / 2, h, out / 2, (w + 2 * wide, wide, out), mat, tone, .01, skip="-z")
    if foot:
        put(m, w / 2, -wide, out / 2, (w, wide, out), mat, tone, .01, skip="-z-x+x")


def washer(m, r, w, h=1.5):
    """A washing machine, or something like it, its back at z = 0."""
    put(m, 0, 0, .3, (w, h, .6), SOFT, (.72, .74, .76), .018, skip="-z-y")
    with m.at(0, h * .5, .6):
        with m.at(basis=turn((1, 0, 0), 90)):
            m.lathe([(.25, 0), (.25, .02), (.22, .045), (.175, .035), (.16, .01)], "steel", 1.2, 20, caps=False)
        lit = r.choice(("neon_cyan", "neon_violet", ""))
        disc(m, .165, "window_dark", 1, 18, .012)
        with m.small():
            if lit:
                hoop(m, .10, .135, lit, .7, 18, .016)
            put(m, .215, -.05, .045, (.03, .1, .02), "steel", .8, .006, skip="-z")
    z = .602
    put(m, 0, h * .8, z, (w * .92, h * .15, .012), SOFT, (.28, .30, .34), .004, skip="-z")
    put(m, -w * .2, h * .845, z + .006, (w * .34, .075, .006), r.choice(("neon_amber", "neon_green")), .8, skip="-z")
    with m.small():
        for i in range(3):
            with m.at(w * (.1 + .13 * i), h * .873, z + .006, basis=turn((1, 0, 0), 90)):
                m.cylinder(.026, .022, "steel", 1.1, 10)
        for x in (-w * .3, w * .3):
            m.quad((x - .07, .06, z), (x + .07, .06, z), (x + .07, .16, z), (x - .07, .16, z), SOFT, (.5, .52, .54))


def noren(m, x0, x1, top, z, color, long=.5):
    """Short cloths side by side, over the way into a kitchen."""
    n = max(2, round((x1 - x0) / .42))
    wide = (x1 - x0) / n
    m.tube([(x0 - .05, top, z), (x1 + .05, top, z)], .014, "planks", .9, 6)
    for i in range(n):
        with m.at(x0 + wide * (i + .5), top, z - .02):
            hanging(m, wide * .94, long, color, "tarp", 1.6, .018, random.Random(i * 7 + n), parts=8, ragged=.01)


def shop(seed, light="lamp_warm", look="goods", glow=0.35, mullion=1.3):
    """A lit room behind glass. Give the hole depth 1.1 or so and solid=0.03."""
    def draw(m, w, h, d):
        r = random.Random(seed)
        # The room's own walls. They shine a little: no light from outside reaches in here.
        e = 0.008
        glows, c = ("window_warm", 1.0) if light == "lamp_warm" else ("lamp_cold", .34)
        high, low = np.full(3, c), np.full(3, c * .45)
        m.face([(e, 0, -d + .01), (w - e, 0, -d + .01), (w - e, h, -d + .01), (e, h, -d + .01)], glows, [low, low, high, high])
        for x, flip in ((e, False), (w - e, True)):
            m.face([(x, 0, -.06), (x, 0, -d), (x, h, -d), (x, h, -.06)], glows, [low * .6, low, high * .8, high * .5], flip=flip)
        m.quad((0, h - e, -d), (w, h - e, -d), (w, h - e, -.06), (0, h - e, -.06), PLASTER, .9)
        m.quad((0, .012, -.06), (w, .012, -.06), (w, .012, -d), (0, .012, -d), glows, c * .3)
        lamps = max(1, round(w / 1.8))
        for i in range(lamps):
            x = w * (i + .5) / lamps
            put(m, x, h - .07, -d * .5, (min(1.2, w * .6), .05, .1), light, skip="+y")
            put(m, x, h - .04, -d * .5, (min(1.2, w * .6) + .06, .04, .14), "steel", .8, .008, skip="+y")
        if look == "goods":
            goods(m, w, h, d, r)
            # The counter, with a till.
            x, wide = w * r.uniform(.3, .7), min(1.3, w * .5)
            put(m, x, 0, -d * .45, (wide, .8, .35), "planks", r.uniform(.6, .9), .012, skip="-y")
            put(m, x, .8, -d * .45, (wide + .05, .045, .41), "steel", 1, .012)
            with m.small(), m.at(x - wide * .25, .845, -d * .45, ry=180):
                put(m, 0, 0, 0, (.3, .09, .26), SOFT, (.22, .23, .26), .01)
                put(m, 0, .09, -.06, (.26, .17, .03), SOFT, (.16, .17, .19), .008)
                put(m, 0, .11, -.043, (.22, .13, .003), "neon_cyan", .35)
            with m.at(x + wide * .1, .845, -d * .45):
                shelf(m, r, wide * .36, .3, .1)
        elif look == "food":
            # A counter with steaming pots and stools in front of a kitchen wall.
            y = -d * .55
            put(m, w / 2, 0, y, (w - .1, .95, .4), "planks", .7, .01)
            put(m, w / 2, .95, y, (w - .06, .05, .5), "steel", .9, .012)
            for i in range(int(w / .6)):
                x = .35 + i * .6
                dice = r.random()
                with m.at(x, 1.0, -d * .58):
                    if dice < .5:
                        m.lathe([(.12, 0), (.15, .02), (.155, .15), (.168, .16), (.168, .175)], "steel", 1.15, 14, caps=False)
                        with m.at(0, .165, 0):
                            m.lathe([(.16, 0), (.12, .035), (.03, .05), (.02, .05), (.03, .08), (0, .085)], "steel", .95, 14, caps=False)
                    elif dice < .8:
                        with m.small():
                            steamer(m, r, .15, r.randrange(2, 4))
                with m.small(), m.at(x + .28, 1.0, -d * .5):
                    bowls(m, r, .07, r.randrange(2, 6)) if r.random() < .5 else bottle(m, r, .24, (1, .8, .6))
                with m.at(x, 0, -d * .2):
                    stool_look(m, tinted(r, TARPS), .6)
            goods(m, w, h, d, r)
            with m.small():
                # Ladles and pans on a bar, and the cloth over the counter.
                m.tube([(.15, h - .42, -d * .7), (w - .15, h - .42, -d * .7)], .01, "steel", 1.2, 5)
                for i in range(int(w / .22)):
                    with m.at(.2 + i * .22, h - .42, -d * .7):
                        long = r.uniform(.16, .26)
                        put(m, 0, -long, 0, (.014, long, .006), "steel", 1.2)
                        with m.at(0, -long - .03, 0, basis=turn((1, 0, 0), 90)):
                            m.lathe([(.02, 0), (.05, .02), (.055, .035)], "steel", 1.1, 9, caps=False)
            noren(m, .1, w - .1, h - .16, -.16, tinted(r, TARPS), min(.42, h * .2))
        elif look == "machines":
            n = max(1, int(w / .75))
            for i in range(n):
                with m.at(w * (i + .5) / n, 0, -d + .06):
                    washer(m, r, w / n * .94)
                    with m.at(-w / n * .4, 1.5, .2):
                        shelf(m, r, w / n * .8, .26)
        elif look == "bare":
            for i in range(int(w / 1.1)):
                tall = r.uniform(.5, 1.4)
                with m.at(.6 + i * 1.1, 0, -d + .4):
                    y = 0
                    while y < tall:  # Cardboard boxes, one on the other.
                        size = r.uniform(.3, .5)
                        with m.at(r.uniform(-.04, .04), y, 0, ry=r.uniform(-8, 8)):
                            carton(m, r, (r.uniform(.42, .55), size, .45))
                        y += size
        # Glass, and the bars that hold it.
        n = max(1, round(w / mullion))
        m.quad((0, 0, -.045), (w, 0, -.045), (w, h, -.045), (0, h, -.045), GLASS, uvs=[(0, 1), (n, 1), (n, 0), (0, 0)])
        for i in range(n + 1):
            put(m, min(max(w * i / n, .035), w - .035), 0, -.045, (.07, h, .07), PAINT, .35, .01, skip="+y-y")
        for y in (0.0, h - .07, min(2.25, h * .78)):
            put(m, w / 2, y, -.045, (w, .07, .066), PAINT, .35, .01, skip="-x+x")
        surround(m, w, h, .07, .022, PAINT, .5)
        with m.small():
            # Papers on the inside of the glass.
            for i in range(r.randrange(1, 4)):
                x, y = r.uniform(.25, w - .25), h * r.uniform(.3, .62)
                if min(abs(x - w * k / n) for k in range(n + 1)) > .2:
                    with m.at(x, y, -.04):
                        poster(m, r.randrange(16), r.uniform(.16, .26), r.uniform(-4, 4), .0)
        if glow:
            m.glow((w / 2, h * .55, .4), NEON[light], glow)
    return draw


def shop_hole(a, b, h, seed, light="lamp_warm", look="goods", glow=0.35, y0=0.35, deep=1.15):
    return hole(a, b, y0, h, deep, shop(seed, light, look, glow), PLASTER, solid=0.03)


def shutter_fill(seed):
    """A roller door with round slats. Use with back="shutter"."""
    def draw(m, w, h, d):
        r = random.Random(seed)
        # As wide as the slats of the texture, whose dark line lies in the dent between two.
        base = float(m.origin[1])
        pitch, u = .1, r.uniform(0, 1)
        bow = [(.0, .004), (.02, .019), (.043, .026), (.066, .019), (.086, .004), (.1, .002)]
        y = h + (pitch - (base + h) % pitch) % pitch
        for i in range(int(h / pitch) + 2):
            row = [(min(h, max(.1, y - i * pitch - a)), b) for a, b in bow]
            dent = r.uniform(-.004, .002)
            for (ya, za), (yb, zb), tone in zip(row, row[1:], (1.1, 1.05, .95, .8, .55)):
                if ya - yb < .002:
                    continue
                slope = unit(vec(0, za - zb, ya - yb)) if tone > .6 else vec(0, 0, 1)
                soft = lambda z: unit(vec(0, (.5 if tone > 1 else -.5) * (1 - z / .026), 1))
                m.face([(.04, yb, -d + zb + dent), (w - .04, yb, -d + zb + dent), (w - .04, ya, -d + za + dent), (.04, ya, -d + za + dent)], "shutter", tone,
                       normals=[soft(zb)] * 2 + [soft(za)] * 2, uvs=[(u + q / 2, -(base + v) / 2) for q, v in ((0, yb), (w, yb), (w, ya), (0, ya))])
        put(m, w / 2, 0.0, -d + .03, (w - .1, .11, .06), "steel", .9, .012, skip="-z-y")
        for x in (.04, w - .04):
            put(m, x, 0, -d + .04, (.08, h, .08), "steel", .8, .01, skip="-z+y-y")
        put(m, w / 2, h - .17, -d + .055, (w, .17, .11), PAINT, .5, .02, skip="-z+y-x+x")
        surround(m, w, h, .06, .018, "steel", .7, foot=False)
        with m.small():
            for x in (w * .5 - .22, w * .5 + .22):
                m.tube([(x - .06, .15, -d + .02), (x - .06, .15, -d + .06), (x + .06, .15, -d + .06), (x + .06, .15, -d + .02)], .009, "steel", 1, 6)
            put(m, w / 2, .025, -d + .062, (.09, .06, .012), "steel", 1.1, .004, skip="-z")
            # The box with the key switch beside the door.
            put(m, w + .17, 1.25, .02, (.1, .16, .04), PAINT, (.55, .57, .55), .008, skip="-z")
            with m.at(w + .17, 1.35, .04):
                disc(m, .016, "void", 1, 8, .001)
        if r.random() < .6 and w > 1.4:
            with m.at(w * r.uniform(.3, .7), h * .52, -d):
                poster(m, r.randrange(16), .55, r.uniform(-4, 4), .03)
    return draw


def shutter_hole(a, b, h, seed):
    return hole(a, b, 0, h, 0.08, shutter_fill(seed), "shutter")


def pane(a, b, y0, y1, seed, lit=None):
    """An upstairs window in its frame. Some are lit, a few cold, most are dark."""
    r = random.Random(f"{seed} {a:.2f} {y0:.2f}")
    dice = r.random() if lit is None else (0.1 if lit else 0.9)
    back = "window_warm" if dice < .26 else "window_dark"

    def draw(m, w, h, d):
        z = -d + .006
        if dice < .36:
            # A room: light from above, and something dark that stands in it.
            mat, c = ("window_warm", 1.0) if dice < .26 else ("lamp_cold", .45)
            low, high = np.full(3, c * .4), np.full(3, c)
            m.face([(0, 0, z), (w, 0, z), (w, h, z), (0, h, z)], mat, [low, low, high, high])
            kind = r.random()
            if kind < .4:
                top = h - .1
                n = int(h / .06 * r.uniform(.35, .95))
                for i in range(n):
                    y = top - i * .06
                    m.quad((.05, y - .034, z + .012), (w - .05, y - .034, z + .012), (w - .05, y, z + .004), (.05, y, z + .004), SOFT, (.62, .58, .5) if i % 7 else (.45, .42, .37))
                put(m, w / 2, top, z + .012, (w - .08, .05, .024), SOFT, (.6, .57, .5), skip="-z-x+x")
                put(m, w / 2, top - n * .06 - .02, z + .01, (w - .1, .025, .016), SOFT, (.6, .57, .5), skip="-z-x+x")
            elif kind < .75:
                color, part = tinted(r, TARPS, .6, .9), w * r.uniform(.2, .36)
                for x in (part / 2 + .04, w - part / 2 - .04)[:r.randrange(1, 3)]:
                    with m.at(x, h - .05, z + .002):
                        hanging(m, part, h - .1, color, "tarp", part * 9, .008, r, parts=9, ragged=0, back=0)
            else:
                # A plant on the sill.
                put(m, w * .7, .05, z + .03, (.16, .14, .05), SOFT, (.3, .14, .08), .01, skip="-z")
                for i in range(7):
                    x, t = w * .7 + r.uniform(-.05, .05), r.uniform(-.22, .22)
                    m.face([(x - .012, .18, z + .03), (x + .012, .18, z + .03), (x + t + .02, .18 + h * .22, z + .034), (x + t * 1.3, .18 + h * r.uniform(.26, .4), z + .034), (x + t - .02, .18 + h * .22, z + .034)], SOFT, (.05, .09, .04))
        # Two sashes, one behind the other, in a frame that stands on a sloping sill.
        glass(max(.5, w / 2), .05, PAINT)(m, w, h, d)
        surround(m, w, h, .075, .035, RAW, .74, foot=False)
        sill(m, 0, w, 0)
    return hole(a, b, y0, y1, 0.09, draw, back)


def vents(a, b, y0, y1):
    def draw(m, w, h, d):
        louvre(PAINT)(m, w, h, d)
        surround(m, w, h, .06, .022, PAINT, .55)
        with m.small():
            for x in (-.03, w + .03):
                for y in (-.03, h / 2, h + .03):
                    with m.at(x, y, .022):
                        disc(m, .011, "steel", 1.2, 6, .002)
    return hole(a, b, y0, y1, 0.25, draw, "void", 0.06)


def door(number=None, mat=PAINT):
    """A steel door in its frame, for a hole with back="void" and solid=0.12."""
    def draw(m, w, h, d):
        r = random.Random(f"{number} {w:.2f}")
        color = .9 if mat != PAINT else tinted(r, [(.75, .78, .82), (.42, .55, .56), (.62, .42, .38), (.5, .52, .62)])
        z = -.115
        for x in (.045, w - .045):
            put(m, x, 0, -.065, (.09, h, .13), "steel", .85, .012, skip="-y+y-z")
        put(m, w / 2, h - .09, -.065, (w - .18, .09, .13), "steel", .85, .012, skip="-x+x+y-z")
        put(m, w / 2, 0, -.06, (w - .18, .018, .12), "steel", 1.1, .006, skip="-x+x-y-z")
        surround(m, w, h, .06, .02, "steel", .75, foot=False)
        leaves = 2 if w > 1.6 else 1
        size, tall = (w - .18) / leaves, h - .115
        for i in range(leaves):
            way = 1 if i == 0 else -1
            with m.at(.09 + size * (i + .5), .02, z - .025):
                m.box((size - .012, tall, .05), mat, color, .008, skip="-z-y")
                with m.at(0, 0, .025):
                    # Two pressed fields, a plate to kick, and the number.
                    for y0, y1 in ((.42, 1.0), (1.16, tall - .12)):
                        put(m, 0, y0, .002, (size * .74, y1 - y0, .012), mat, np.multiply(color, 1.06), .006, skip="-z")
                    put(m, 0, .05, .002, (size * .86, .26, .004), "steel", 1.15, skip="-z")
                    if i == 0 and number is not None:
                        put(m, 0, tall - .46, .01, (.27, .19, .006), SOFT, (.07, .08, .10), skip="-z")
                        with m.at(0, tall - .435, .008):
                            digits(m, number, .14, "lamp", .55)
                    with m.small():
                        x = way * (size / 2 - .09)
                        put(m, x, .98, .002, (.05, .2, .008), "steel", 1.25, .003, skip="-z")
                        m.tube([(x, 1.1, 0), (x, 1.1, .045), (x - way * .03, 1.1, .05), (x - way * .13, 1.095, .05)], .010, "steel", 1.3, 6)
                        with m.at(x, 1.02, .007):
                            disc(m, .012, "void", 1, 7)
                        # Hinges, and the arm that closes it.
                        for y in (.25, tall * .52, tall - .25):
                            with m.at(-way * (size / 2 + .002), y, .008):
                                m.cylinder(.013, .11, "steel", 1.1, 8)
                        put(m, -way * size * .2, tall - .1, .025, (.24, .055, .05), "steel", 1, .008, skip="-z")
                        m.beam((-way * size * .2, tall - .04, .03), (way * size * .15, tall - .01, .04), .018, .008, "steel", 1.1)
    return draw


def entry(a, b, number, mat=PAINT, h=2.35):
    return hole(a, b, 0, h, 0.25, door(number, mat), "void", 0.12)


def sill(m, a, b, y):
    """Its upper side slopes, so that the rain runs off."""
    with m.at((a + b) / 2, y, 0, ry=-90):
        w = (b - a) / 2 + .1
        m.prism([(0, -.075), (.075, -.075), (.085, -.06), (.085, -.03), (0, -.004)], -w, w, RAW, .8)


def bent(path, r, parts=4):
    """The same path with round corners of this size."""
    path = [vec(*p) for p in path]
    out = [path[0]]
    for a, p, b in zip(path, path[1:], path[2:]):
        cut = min(r, .45 * float(np.linalg.norm(a - p)), .45 * float(np.linalg.norm(b - p)))
        q0, q1 = p + unit(a - p) * cut, p + unit(b - p) * cut
        out += [q0 * (1 - t) ** 2 + p * 2 * t * (1 - t) + q1 * t * t for t in np.linspace(0, 1, parts + 1)]
    return out + [path[-1]]


def fan(m, r, blades=3, z=0.0, mat="steel", tone=.55):
    """Blades that look to +Z, each a little twisted."""
    for i in range(blades):
        with m.at(0, 0, z, basis=turn((0, 0, 1), 360 * i / blades)):
            rows = [[(q * math.cos(a), q * math.sin(a), .012 * (a / .75) + .002) for a in (.75, .4, 0)] for q in (r * .22, r * .6, r)]
            sheet(m, [row[::-1] for row in rows][::-1], mat, tone)


# --- On walls ---

def aircon(m, tint=1.0, w=0.86, drip=True):
    """The outside part of an air conditioner on its brackets. The origin is below its middle."""
    h, d = .6, .34
    with hard(m, (-w / 2, w / 2, 0, h, .06, .06 + d)):
        c = (.72 * tint, .73 * tint, .72 * tint)
        put(m, 0, 0, .06 + d / 2, (w, h, d), PAINT, c, .02)
        with m.at(-w * .14, h / 2, .06 + d + .002):
            disc(m, .235, "void", 1, 20)
            hoop(m, .225, .26, PAINT, np.multiply(c, .9), 20, .012)
            with m.small():
                fan(m, .2, 3, .004)
                # A cage of rings on spokes.
                for q in (.07, .11, .15, .19):
                    hoop(m, q, q + .007, "steel", 1, 18, .018)
                for a in range(0, 180, 45):
                    with m.at(0, 0, .018, basis=turn((0, 0, 1), a + 20)):
                        put(m, 0, -.004, 0, (.46, .008, .005), "steel", 1, skip="-z")
                disc(m, .04, "steel", .8, 10, .021)
        with m.small():
            for i in range(9):
                put(m, w * .36, .1 + i * .045, .06 + d + .003, (w * .18, .02, .012), PAINT, np.multiply(c, .6), skip="-z")
            for s in (-1, 1):  # The side with the fins.
                for i in range(8):
                    put(m, s * (w / 2 + .003), .08 + i * .055, .06 + d / 2, (.01, .018, d * .8), PAINT, np.multiply(c, .6))
        for x in (-w * .36, w * .36):
            put(m, x, -.05, .19, (.04, .05, .38), "steel", .6, .005)
            put(m, x, -.34, .012, (.05, .36, .024), "steel", .6, .005, skip="-z")
            m.beam((x, -.3, .01), (x, -.04, .33), .03, .03, "steel", .6)
        m.tube(bent([(w * .44, .12, .1), (w * .54, .11, .1), (w * .55, -.7, .04)], .05), .02, SOFT, (.55, .54, .5), 7)
        m.tube(bent([(w * .44, .2, .1), (w * .6, .19, .1), (w * .61, -.45, .03)], .05), .012, "steel", .5, 6)


def meter(m):
    """An electricity meter with its pipe."""
    with m.thin():
        put(m, 0, 0, .07, (.34, .46, .14), PAINT, (.55, .57, .55), .015, skip="-z")
        with m.at(0, .29, .14, basis=turn((1, 0, 0), 90)):
            m.lathe([(.125, 0), (.125, .022), (.1, .03), (.096, .012)], "steel", 1, 16, caps=False)
        with m.at(0, .29, .15):
            disc(m, .1, "window_dark", 1, 14)
        put(m, 0, .06, .145, (.2, .07, .008), "neon_green", .35, skip="-z")
        with m.small():
            m.quad((-.06, .3, .152), (.06, .3, .152), (.06, .33, .152), (-.06, .33, .152), SOFT, .9)
            for x in (-.14, .14):
                for y in (.03, .43):
                    with m.at(x, y, .141):
                        disc(m, .01, "steel", 1.2, 6)
            for x, y in ((-.08, 1.55), (.3, 1.8), (.08, .8), (-.08, .8)):
                put(m, x, y, .035, (.08, .03, .07), "steel", .9, .005, skip="-z")
            for x in (-.08, .08):
                with m.at(x, .45, .05):
                    m.cylinder(.034, .035, "steel", .9, 8)
        m.tube([(-.08, .45, .05), (-.08, 1.6, .05)], .022, "steel", .7, 8)
        m.tube(bent([(.08, .45, .05), (.08, 1.3, .05), (.3, 1.45, .05), (.3, 1.9, .05)], .08), .022, "steel", .6, 8)


def junction(m, w=.5, h=.7):
    with m.thin():
        put(m, 0, 0, .09, (w, h, .18), PAINT, (.42, .46, .46), .015, skip="-z")
        put(m, 0, h * .1, .185, (w * .86, h * .8, .014), PAINT, (.5, .54, .54), .005, skip="-z")
        put(m, w * .33, h * .45, .2, (.03, .12, .026), "steel", 1, .006, skip="-z")
        put(m, -w * .1, h * .62, .193, (.16, .14, .004), "paint_yellow", 1, skip="-z")
        with m.small():
            m.face([(-w * .1 - .045, h * .62 + .03, .197), (-w * .1 + .045, h * .62 + .03, .197), (-w * .1, h * .62 + .115, .197)], "void")
            for y in (h * .2, h * .75):  # Hinges.
                with m.at(-w * .43, y, .196):
                    m.cylinder(.011, .07, "steel", 1, 7)
            for i in range(4):
                put(m, 0, h * .18 + i * .024, .192, (w * .4, .01, .006), "void", skip="-z")
            for x in np.linspace(-w * .3, w * .3, max(2, round(w / .2))):
                with m.at(x, h, .08):
                    m.cylinder(.03, .03, "steel", .8, 8)
                    m.tube([(0, .02, 0), (0, .16 + .1 * abs(math.sin(x * 40)), 0), (0, .3, -.065)], .014, "steel", .35, 6, caps=False)


def pipe(m, path, r=0.06, mat="steel", tone=0.85, clamps=1.6, sides=8):
    """Pipes along a wall with round elbows, flanges and clamps. Only for the eye."""
    with m.thin():
        m.tube(bent(path, r * 3), r, mat, tone, sides)
        for k, (a, b) in enumerate(zip(path, path[1:])):
            a, b = vec(*a), vec(*b)
            long, way = float(np.linalg.norm(b - a)), unit(b - a)
            at = lambda t, wide, size, c: m.tube([a + way * (t - wide / 2), a + way * (t + wide / 2)], r * size, mat, tone * c, sides)
            with m.small():
                # Two rings where two lengths of it meet, and beside every elbow.
                for t in np.arange(2.3, long - .5, 3.2):
                    at(t - .016, .022, 1.42, 1.0)
                    at(t + .016, .022, 1.42, .8)
                for t in ([r * 3.2] if k else []) + ([long - r * 3.2] if k < len(path) - 2 else []):
                    at(t, .03, 1.3, .9)
            for t in np.arange(.5, long - .2, clamps):
                at(t, .035, 1.14, .7)


def bundle(m, path, n=4, r=.022, tone=.35):
    """Black cables side by side along a wall. They sag between the clips."""
    for i in range(n):
        off = (i - (n - 1) / 2) * r * 2.3
        pts = []
        for k, p in enumerate(path):
            a, b = vec(*path[max(k - 1, 0)]), vec(*path[min(k + 1, len(path) - 1)])
            side = unit(np.cross(b - a, vec(0, 0, 1))) if np.linalg.norm(np.cross(b - a, vec(0, 0, 1))) > 1e-6 else vec(1, 0, 0)
            pts.append(vec(*p) + side * off + vec(0, 0, r * (.8 + (i % 2) * .5)))
        with m.small("Far"):
            m.tube(pts, r, "steel", tone + .1 * (i % 3), 4, caps=False)
        with m.small():
            line = []
            for a, b in zip(pts, pts[1:]):
                spans = max(1, round(float(np.linalg.norm(b - a)) / 1.3))
                level = 1 - abs(unit(b - a)[1])
                for s in range(spans):
                    sag = random.Random(s * 31 + i * 7 + n).uniform(.01, .075) * level
                    line += [a + (b - a) * (s + t) / spans - UP * sag * 4 * t * (1 - t) for t in (0, .25, .5, .75)]
                line.append(b)
            m.tube(line, r, "steel", tone + .1 * (i % 3), 4, caps=False)
    with m.small():
        for a, b in zip(path, path[1:]):
            a, b = vec(*a), vec(*b)
            spans = max(1, round(float(np.linalg.norm(b - a)) / 1.3))
            for s in range(spans + 1):
                p, way = a + (b - a) * s / spans + vec(0, 0, r), unit(b - a)
                m.beam(p - way * .015, p + way * .015, n * r * 2.3 + .03, r * 3.4, "steel", 1.0, .004, up=(0, 0, 1) if abs(way[2]) < .9 else (0, 1, 0))


def cable(m, a, b, sag=.5, r=.018, tone=.3, parts=12):
    """A cable that hangs between two places. Returns its points."""
    a, b = vec(*a), vec(*b)
    pts = [a + (b - a) * t - UP * sag * 4 * t * (1 - t) for t in np.linspace(0, 1, parts + 1)]
    with m.thin():
        m.tube(pts, r, "steel", tone, 5, caps=False)
    return pts


def lantern(m, mat="neon_amber", size=.2):
    """A paper lantern that hangs from the origin."""
    with m.small("Far"), m.at(0, -.12 - size * 2, 0):
        paper_lantern(m, mat, size, 9, 3)
    with m.small():
        m.tube([(0, 0, 0), (0, -.13, 0)], .006, "steel", .4, 4)
        with m.at(0, -.12 - size * 2, 0):
            paper_lantern(m, mat, size)
            # Wooden rings above and below, a hook, and a tassel.
            for y in (-.012, size * 2 - .018):
                with m.at(0, y, 0):
                    m.lathe([(size * .5, 0), (size * .6, .003), (size * .6, .027), (size * .5, .03)], SOFT, (.16, .09, .07), 14)
                    with m.at(0, .002, 0, basis=turn((1, 0, 0), 90)):
                        disc(m, size * .5, mat, .35, 12)
            m.beam((-size * .5, size * 2, 0), (size * .5, size * 2, 0), .012, .008, "steel", .6)
            with m.at(0, -.05, 0):
                m.sphere(.016, SOFT, (.7, .5, .2), 7, 4)
            with m.at(0, -.2, 0):
                m.lathe([(.022, 0), (.016, .1), (.006, .145)], CLOTH, (.75, .16, .12), 7)


def lantern_row(m, a, b, n=5, sag=.45, mats=("neon_amber", "neon_pink")):
    pts = cable(m, a, b, sag, parts=n * 2 + 2)
    for i in range(n):
        p = pts[2 * i + 2]
        with m.at(*p):
            lantern(m, mats[i % len(mats)], .17 + .03 * (i % 2))


def awning(m, w, out=1.0, drop=.35, tint=(0.75, 0.32, 0.45), stripes=True):
    """A cloth roof over a shop front, around the middle of its upper edge. Solid: one can
    stand on it, and shoot into it."""
    with m.unseen():
        m.face([(-w / 2, 0, .0), (-w / 2, -drop, out), (w / 2, -drop, out), (w / 2, 0, .0)], "tarp")
        m.face([(-w / 2, -.04, .0), (-w / 2, -drop - .04, out), (w / 2, -drop - .04, out), (w / 2, -.04, .0)], "tarp", flip=True)
        for s in (-1, 1):
            m.face([(s * w / 2, -.04, 0), (s * w / 2, -drop - .04, out), (s * w / 2, -drop, out), (s * w / 2, 0, 0)], "tarp", flip=s > 0)
        m.quad((-w / 2, -drop - .04, out), (w / 2, -drop - .04, out), (w / 2, -drop, out), (-w / 2, -drop, out), "tarp")
    m.core([(x, y - drop * t, out * t) for x in (-w / 2 + .01, w / 2 - .01) for t in (.01, .99) for y in (-.036, -.004)])
    # The cloth sinks a little between the ribs, and its edge hangs down in waves.
    ribs = max(2, round(w / .9))
    each = 6
    parts = ribs * each
    white = np.array((.72, .70, .66))

    def tone(i, j):
        return np.array(tint) if (j // 3) % 2 or not stripes else white
    with m.thin():
        rows = []
        for t in (1, .66, .33, 0):
            rows.append([((j / parts - .5) * w, -drop * t - .03 * math.sin(math.pi * (j % each) / each) * (.35 + .65 * math.sin(math.pi * min(1, t * .8 + .1))), out * t) for j in range(parts + 1)])
        sheet(m, rows, "tarp", tone, .7)
        for s in (-1, 1):  # A hem as thick as what is solid, so that shots do not stop beside it.
            m.face([(s * w / 2, -.04, 0), (s * w / 2, -drop - .04, out), (s * w / 2, -drop, out), (s * w / 2, 0, 0)], "tarp", np.multiply(tint, .8), flip=s > 0)
        phase = m.r.uniform(0, 6)
        edge = lambda j: .15 + .05 * abs(math.sin(math.pi * j / 3))
        rows = [[((j / parts - .5) * w, y * edge(j) - drop - (.03 * math.sin(math.pi * (j % each) / each) * .8 if y == 0 else 0), out + .002 - y * .016 * math.sin(j * 1.05 + phase)) for j in range(parts + 1)] for y in (-1, -.5, 0)]
        sheet(m, rows, "tarp", tone, .65)
        # The frame that it is tied to.
        for i in range(ribs + 1):
            x = -w / 2 + .03 + (w - .06) * i / ribs
            m.beam((x, -.045, .0), (x, -drop - .045, out - .02), .022, .022, "steel", .8)
        for s in (-1, 1):
            x = s * (w / 2 - .03)
            m.tube([(x, -drop - .6, .0), (x, -drop - .06, out * .85)], .014, "steel", .7, 6, caps=False)
            put(m, x, -drop - .66, .012, (.07, .12, .024), "steel", .7, .006, skip="-z")
        m.tube([(-w / 2 + .01, -drop - .05, out - .02), (w / 2 - .01, -drop - .05, out - .02)], .016, "steel", .8, 6)


def ledge(m, w, y, out=.5, thick=.25, mat=RAW, tint=.85):
    put(m, 0, y, out / 2, (w, thick, out), mat, tint, .02, skip="-z")


# --- On the ground ---

def crate(m, size=(.8, .6, .6), tint=(.62, .66, .68)):
    """A case: of plastic with ribs and a rim, or of wooden boards, or of cardboard."""
    w, h, d = size
    r = random.Random(f"{w:.3f} {h:.3f} {d:.3f}")
    kind = r.choice(("case", "case", "wood", "wood", "carton"))
    with hard(m, (-w / 2, w / 2, 0, h, -d / 2, d / 2)):
        if kind == "carton":
            return carton(m, r, size)
        four = ((0, w, d), (90, d, w), (180, w, d), (270, d, w))
        if kind == "wood":
            # Dark inside, and boards around it with gaps.
            put(m, 0, .01, 0, (w - .05, h - .03, d - .05), "void", skip="-y")
            rows = max(3, round(h / .14))
            for ry, a, b in four:
                with m.at(ry=ry):
                    for i in range(rows):
                        put(m, 0, h * i / rows + .008, b / 2 - .011, (a - .004, h / rows - .016, .022), "planks", r.uniform(.75, 1.25), .004, skip="-z")
                    for x in (-a / 2 + .04, a / 2 - .04):
                        put(m, x, .004, b / 2 + .006, (.07, h - .008, .018), "planks", r.uniform(.7, 1), .004, skip="-z")
                        with m.small():
                            for i in range(rows):
                                with m.at(x, h * (i + .5) / rows, b / 2 + .0152):
                                    disc(m, .007, "steel", 1.2, 6)
            n = max(3, round(d / .15))
            for i in range(n):
                put(m, 0, h - .018, -d / 2 + d * (i + .5) / n, (w, .02, d / n - .014), "planks", r.uniform(.8, 1.3), .004, skip="-y")
            return
        put(m, 0, .02, 0, (w - .036, h - .04, d - .036), SOFT, tint, skip="-y+y")
        for y, tall in ((0, .06), (h - .075, .075)):
            put(m, 0, y, 0, (w, tall, d), SOFT, np.multiply(tint, .92), .01, skip="-y")
        for ry, a, b in four:
            with m.at(ry=ry):
                for x in (-a / 2 + .03, a / 2 - .03):
                    put(m, x, .05, b / 2 - .012, (.06, h - .11, .024), SOFT, np.multiply(tint, .92), .006, skip="-z-y+y")
                with m.small():
                    n = max(2, round(a / .16))
                    for i in range(1, n):
                        if abs(i / n - .5) * a > .11:
                            put(m, a * (i / n - .5), .06, b / 2 - .011, (.018, h - .135, .016), SOFT, np.multiply(tint, .95), skip="-z-y+y")
                    put(m, 0, h * .34, b / 2 - .012, (a - .1, .018, .016), SOFT, np.multiply(tint, .95), skip="-z-x+x")
                    # The hole to hold it by, in its own frame.
                    put(m, 0, h * .58, b / 2 - .012, (.17, .07, .018), SOFT, np.multiply(tint, .9), .006, skip="-z")
                    put(m, 0, h * .58 + .018, b / 2 - .0025, (.13, .034, .002), "void", skip="-z")
        put(m, 0, h - .002, 0, (w - .07, .004, d - .07), SOFT, np.multiply(tint, 1.05), skip="-y")
        for x in (-w * .28, 0, w * .28):
            put(m, x, h, 0, (.05, .010, d - .1), SOFT, np.multiply(tint, .9), .003, skip="-y")


def crates(m, seed, n=3):
    """A heap of cases, one or two high."""
    r = random.Random(seed)
    x = 0.0
    for i in range(n):
        w, h, d = r.uniform(.7, 1.0), r.uniform(.5, .7), r.uniform(.6, .8)
        with m.at(x + w / 2, 0, r.uniform(-.06, .06), ry=r.uniform(-4, 4)):
            crate(m, (w, h, d), tinted(r, GOODS, .7, .95))
            if r.random() < .55:
                with m.at(0, h + .012, 0, ry=r.uniform(-7, 7)):
                    crate(m, (w * .85, h * .9, d * .85), tinted(r, GOODS, .7, .95))
        x += w + .06


def barrel(m, tint=(.35, .5, .6)):
    with hard(m, (-.27, .27, 0, .88, -.27, .27)):
        ring = lambda y: [(.288, y - .03), (.298, y - .018), (.306, y), (.298, y + .018), (.288, y + .03)]
        m.lathe([(.296, 0), (.296, .018), (.288, .024)] + ring(.3) + ring(.59) + [(.288, .855), (.298, .862), (.298, .88), (.284, .884), (.278, .86)], PAINT, tint, 22, caps=False)
        with m.at(0, .862, 0, basis=turn((1, 0, 0), -90)):
            disc(m, .28, PAINT, np.multiply(tint, .8), 22)
        with m.small():
            for x, z, q in ((.17, .05, .032), (-.16, -.08, .02)):
                with m.at(x, .862, z):
                    m.cylinder(q, .016, "steel", 1, 10)
            with m.at(ry=35), m.at(0, .34, .2885):
                m.quad((-.09, 0, .004), (.09, 0, .004), (.09, .17, .004), (-.09, .17, .004), "paint_yellow", .9)


def skip(m, w=1.9, tint=(.28, .42, .36)):
    """A rubbish container with a sloping lid."""
    h, d = 1.15, 1.0
    with hard(m, (-w / 2, w / 2, .0, h, -d / 2, d / 2)):
        put(m, 0, .12, 0, (w, h - .22, d), PAINT, tint, .02)
        put(m, 0, h - .16, 0, (w + .05, .07, d + .05), PAINT, np.multiply(tint, .9), .015)
        # Two lids of plastic, with ribs and a lip to lift them by.
        for s in (-1, 1):
            x, wide = s * w * .25, w / 2 - .01
            put(m, x, h - .085, 0, (wide, .075, d + .05), SOFT, np.multiply(tint, .62), .022)
            for i in range(3):
                put(m, x + (i - 1) * wide * .3, h - .012, 0, (.05, .018, d * .86), SOFT, np.multiply(tint, .7), .007, skip="-y")
            put(m, x, h - .06, d / 2 + .035, (.3, .022, .05), SOFT, np.multiply(tint, .7), .008)
        for x in np.linspace(-w / 2 + .12, w / 2 - .12, 5):
            put(m, x, .16, d / 2, (.06, h - .34, .05), PAINT, np.multiply(tint, .9), .012, skip="-z")
            put(m, x, .16, -d / 2, (.06, h - .34, .05), PAINT, np.multiply(tint, .9), .012, skip="+z")
        put(m, 0, .14, 0, (w + .03, .07, d + .03), PAINT, np.multiply(tint, .85), .012)
        for s in (-1, 1):
            m.tube(bent([(s * (w / 2), .78, -.3), (s * (w / 2 + .055), .78, -.3), (s * (w / 2 + .055), .78, .3), (s * (w / 2), .78, .3)], .04), .018, "steel", 1, 8)
            put(m, s * (w / 2 + .01), .5, 0, (.02, .2, .5), "steel", .75, .006)
            for z in (-.35, .35):
                put(m, s * (w / 2 - .18), .1, z, (.09, .05, .1), "steel", .7, .006)
                with m.at(s * (w / 2 - .18) + .025, .07, z, basis=turn((0, 0, 1), 90)):
                    m.lathe([(.045, 0), (.068, .006), (.068, .044), (.045, .05)], "rubber", .6, 14)
        with m.at(-w * .2, .6, d / 2 + .003):
            poster(m, 5, .4, 4)


def bags(m, seed, n=4):
    """Rubbish bags against a wall."""
    r = random.Random(seed)
    with hard(m, (-.22, (n - 1) * .42 + .22, 0, .48, .08, .55)):
        for i in range(n):
            with m.at(i * .42 + r.uniform(-.06, .06), 0, .32 + r.uniform(-.05, .05), ry=r.uniform(0, 360)):
                bag(m, r, r.uniform(.235, .3), tinted(r, [(.8, .8, .85), (.5, .62, .7), (1, 1, 1)]))


def vending(m, seed, cell=0):
    """A machine that sells cans. 1.05 m wide, its back at z = 0."""
    r = random.Random(seed)
    w, h, d = 1.05, 1.95, .78
    body = tinted(r, [(.7, .25, .35), (.2, .42, .55), (.85, .83, .8), (.28, .28, .36), (.3, .5, .42)])
    with hard(m, (-w / 2, w / 2, 0, h, 0, d)):
        put(m, 0, .04, d / 2 - .03, (w, h - .04, d - .06), SOFT, body, .02, skip="-y")
        put(m, 0, 0, d / 2 - .04, (w - .08, .05, d - .12), "void", skip="-y+y")
        # The door in front: a thick frame around the window.
        z = d - .005
        for x in (-w / 2 + .03, w / 2 - .03):
            put(m, x, .05, d - .025, (.06, h - .05, .07), SOFT, body, .014)
        for y, tall in ((.05, .13), (.44, .05), (.77, .05), (h - .33, .035), (h - .05, .05)):
            put(m, 0, y, d - .025, (w - .1, tall, .066), SOFT, body, .012, skip="-x+x")
        put(m, 0, .17, d - .045, (w - .1, h - .2, .05), SOFT, np.multiply(body, .8), skip="-x+x-y+y-z")
        m.quad((-w * .44, .82, z - .012), (w * .44, .82, z - .012), (w * .44, h - .32, z - .012), (-w * .44, h - .32, z - .012), "lamp_cold", .5)
        for row in range(3):
            y = .87 + row * .255
            put(m, 0, y - .025, z + .012, (w * .88, .02, .05), SOFT, (.3, .31, .34), .004, skip="-z-x+x")
            with m.small("Far"):
                put(m, 0, y, z + .01, (w * .8, .13, .03), SOFT, (.5, .42, .4), skip="-z-y")
            with m.small():
                for i in range(7):
                    x, c = -w * .38 + i * w * .127, tinted(r, GOODS, 1, 1.25)
                    with m.at(x, y, z + .008):
                        m.lathe([(.027, 0), (.036, .012), (.036, .125), (.027, .145)], SOFT, c, 9)
                        m.lathe([(.0368, .045), (.0368, .085)], SOFT, np.clip(np.multiply(c, 1.7), 0, 1), 9, caps=False)
                    put(m, x, y - .022, z + .037, (.05, .014, .006), r.choice(("neon_amber", "neon_cyan", "neon_green")), .8, skip="-z")
        with m.at(0, h - .17, z + .002):
            picture(m, "sign_wide", cell, .92, .23, .002)
        # Where the cans fall out, behind a flap, and where the money goes in.
        put(m, -w * .12, .2, z, (w * .55, .24, .012), "void", skip="-z")
        with m.at(-w * .12, .44, z + .008, basis=turn((1, 0, 0), 8)):
            put(m, 0, -.15, 0, (w * .53, .15, .008), SHINY, 1, .003)
        put(m, w * .32, .48, z, (.2, .29, .024), "steel", 1, .008, skip="-z")
        put(m, w * .32, .69, z + .013, (.12, .05, .006), "neon_green", .7, skip="-z")
        with m.small():
            put(m, w * .32 - .04, .62, z + .013, (.008, .035, .004), "void", skip="-z")
            for i in range(6):
                put(m, w * .32 - .02 + (i % 3) * .026, .56 + (i // 3) * .026, z + .013, (.018, .018, .008), SOFT, .85, .003, skip="-z")
            put(m, w * .32, .5, z + .013, (.09, .035, .006), "void", skip="-z")
            for s in (-1, 1):
                for i in range(7):
                    put(m, s * (w / 2 + .001), .25 + i * .04, .3, (.006, .016, .3), "void")
            with m.at(w / 2 - .03, 1.05, d + .008):
                disc(m, .018, "steel", 1.2, 10, .003)
    m.glow((0, 1.3, d + .4), (.75, .88, 1.0), .22)


def bollard(m):
    with hard(m, (-.08, .08, 0, .95, -.08, .08)):
        m.lathe([(.12, 0), (.12, .02), (.1, .03), (.1, .06), (.08, .085), (.076, .1), (.076, .86), (.084, .87), (.084, .89), (.07, .925), (.04, .95), (0, .958)], PAINT, (.32, .33, .36), 18, caps=False)
        for y in (.66, .77):
            with m.at(0, y, 0):
                m.lathe([(.0785, 0), (.0785, .06)], "paint_yellow", 1, 18, caps=False)


def bench(m, w=1.8):
    with hard(m, (-w / 2, w / 2, 0, .46, -.22, .22)):
        for i in range(5):
            put(m, 0, .425, -.176 + i * .088, (w, .035, .074), "planks", .7 + .07 * ((i * 3) % 4), .008)
        for x in (-w * .38, w * .38):
            put(m, x, .385, 0, (.06, .04, .42), PAINT, .4, .006)
            for z in (-.15, .15):
                put(m, x, .0, z, (.055, .39, .055), PAINT, .4, .008, skip="+y")
            put(m, x, .0, 0, (.09, .025, .42), PAINT, .35, .006)
        put(m, 0, .3, 0, (w * .9, .03, .05), "neon_violet", .6)


def street_lamp(m, h=4.6, out=1.1, mat="lamp_cold"):
    """A bent lamp post that leans over the street, along +Z."""
    with m.unseen():
        put(m, 0, 0, 0, (.18, h - .1, .18), "steel")
    with m.thin():
        m.lathe([(.16, 0), (.16, .5), (.09, .6), (.07, h - .5)], PAINT, (.28, .29, .33), 16, caps=False)
        m.tube(smooth([(0, h - .5, 0), (0, h - .15, .12), (0, h, .5), (0, h, out)], 4), .055, PAINT, (.28, .29, .33), 8)
        put(m, 0, h - .1, out, (.24, .1, .9), PAINT, (.28, .29, .33), .02)
        put(m, 0, h - .125, out, (.16, .03, .78), mat, skip="+y")
        put(m, 0, .7, .08, (.12, .3, .05), PAINT, .5)
    m.glow((0, h - .5, out), NEON[mat], .5)


def planter(m, w=1.6, d=.6, h=.7):
    """A long box with leaves and a line of light under its rim."""
    with hard(m, (-w / 2, w / 2, 0, h, -d / 2, d / 2)):
        m.box((w, h - .05, d), TILES, .9, .02, skip="-y+y")
        # A rim of stone, and earth a little below it.
        for z in (-d / 2 + .045, d / 2 - .045):
            put(m, 0, h - .07, z, (w + .03, .075, .11), RAW, .85, .014)
        for x in (-w / 2 + .045, w / 2 - .045):
            put(m, x, h - .07, 0, (.11, .075, d - .12), RAW, .85, .014, skip="-z+z")
        m.quad((-w / 2 + .05, h - .06, d / 2 - .05), (w / 2 - .05, h - .06, d / 2 - .05), (w / 2 - .05, h - .06, -d / 2 + .05), (-w / 2 + .05, h - .06, -d / 2 + .05), "leaves", .4)
        put(m, 0, 0, 0, (w + .02, .07, d + .02), RAW, .6, .01, skip="-y")
    grasses(m, -w / 2 + .09, w / 2 - .09, -d / 2 + .09, d / 2 - .09, h - .07, 75)


def stool(m, tint):
    with m.thin():
        stool_look(m, tint, .44)


def stool_look(m, tint, h):
    m.lathe([(.16, 0), (.16, .012), (.05, .035), (.028, .06), (.028, h)], "steel", 1, 14, caps=False)
    with m.at(0, h * .38, 0, basis=turn((1, 0, 0), 90)):
        hoop(m, .1, .115, "steel", 1, 14)
        with m.at(0, 0, 0, ry=180):
            hoop(m, .1, .115, "steel", 1, 14)
    with m.at(0, h - .01, 0):
        m.lathe([(.15, 0), (.172, .012), (.172, .03)], "steel", 1.1, 14)
        m.lathe([(.172, .03), (.178, .045), (.165, .066), (.1, .076), (0, .078)], "tarp", tint, 16, caps=False)


def box_van(m, tint=(.62, .62, .6), cell=3, long=4.6):
    """A small delivery van, parked. It points along +Z."""
    w, h = 1.9, 2.15
    f = long / 2
    side = [(-f, .32), (f, .32), (f, 1.0), (f - .25, 1.22), (f - .95, 1.95), (f - 1.15, h), (-f, h)]
    with m.unseen():  # (x, y) of the outline runs along +Z.
        with m.at(ry=-90):
            m.prism([(-f, 0), (f, 0), *side[2:]], -w / 2, w / 2, PAINT)
        m.core([(x, y, z) for x in (-.9, .9) for z, y in ((-f + .05, .05), (f - .05, .05), (f - .05, .95), (f - 1.2, 2.1), (-f + .05, 2.1))])
    with m.thin():
        with m.at(ry=-90):
            m.prism(side, -w / 2, w / 2, PAINT, tint)
        for s in (-1, 1):
            x = s * (w / 2 + .004)
            flip = s < 0
            m.face([(x, 1.22, f - .38), (x, 1.22, f - 1.5), (x, 1.9, f - 1.5), (x, 1.9, f - 1.04)], "window_dark", 1, flip=flip)
            m.face([(x, .5, f - 1.56), (x, .5, f - 1.6), (x, 1.95, f - 1.6), (x, 1.95, f - 1.56)], "void", 1, flip=flip)
            m.face([(x, .62, f - .1), (x, .62, -f + .1), (x, .72, -f + .1), (x, .72, f - .1)], PAINT, .35, flip=flip)
            with m.at(s * (w / 2), 1.4, -f + 1.35, ry=90 * s):
                picture(m, "sign_wide", cell, 1.9, .475, .006, .35)
            for z in (-f + .85, f - .85):
                with m.at(s * (w / 2 - .2), .34, z, basis=turn((0, 0, 1), -90 * s)):
                    m.lathe([(.34, 0), (.34, .2), (.3, .215), (.2, .215), (.19, .19), (0, .19)], "rubber", .6, 20, smooth=False, caps=False)
                with m.at(s * (w / 2 + .008), .34, z, ry=90 * s):
                    hoop(m, .05, .19, "steel", .8, 10, .008)
            put(m, s * (w / 2 + .1), 1.2, f - .55, (.14, .22, .08), SOFT, (.1, .1, .11), .02)
            with m.small():
                # Handles, the rail of the sliding door, hinges, and lips over the wheels.
                put(m, s * (w / 2 + .012), 1.12, f - 1.45, (.024, .035, .15), SOFT, (.1, .1, .11), .008)
                put(m, s * (w / 2 + .012), 1.12, f - 1.75, (.024, .15, .035), SOFT, (.1, .1, .11), .008)
                put(m, s * (w / 2 + .006), 1.0, -f + 1.3, (.014, .03, 1.9), "steel", .8, .004)
                for z in (-f + .85, f - .85):
                    arch_ = [(z + .40 * math.cos(t), .36 + .40 * math.sin(t)) for t in np.linspace(-.1, math.pi + .1, 13)]
                    m.tube([(x, y, q) for q, y in arch_], .022, SOFT, (.1, .1, .11), 6)
                for y in (.75, 1.3, 1.85):
                    put(m, s * (w / 2 - .01), y, -f - .006, (.05, .09, .03), "steel", .8, .006)
                put(m, s * .09, 1.05, -f - .012, (.035, .2, .024), SOFT, (.1, .1, .11), .008)
                m.tube([(s * .82, h + .03, -f + .3), (s * .82, h + .03, f - 1.5)], .016, "steel", .9, 6)
                for z in (-f + .35, 0, f - 1.55):
                    put(m, s * .82, h - .005, z, (.05, .04, .06), "steel", .8, .006)
            put(m, s * .68, .72, f + .005, (.34, .15, .02), "lamp_cold", .35, skip="-z")
            put(m, s * .78, .8, -f - .005, (.16, .34, .02), "neon_pink", .3, skip="+z")
        slope = [(-w / 2 + .1, 1.27, f - .28), (w / 2 - .1, 1.27, f - .28), (w / 2 - .1, 1.92, f - .9), (-w / 2 + .1, 1.92, f - .9)]
        n = unit(np.cross(np.subtract(slope[1], slope[0]), np.subtract(slope[3], slope[0]))) * .012
        m.face([vec(*q) + n for q in slope], "window_dark")
        with m.small():
            for x in (-.35, .3):  # Wipers.
                a, b = vec(x, 1.27, f - .28) + 2 * n, vec(x + .42, 1.62, f - .62) + 2 * n
                m.beam(a, b, .014, .014, "void")
            put(m, 0, .78, f + .006, (.9, .12, .02), "void", skip="-z")
            for i in range(4):
                put(m, 0, .79 + i * .028, f + .018, (.88, .01, .014), "steel", .9, skip="-z")
            for z, y in ((f + .085, .4), (-f - .085, .4)):
                put(m, 0, y, z, (.42, .1, .008), SOFT, (.85, .84, .78), .003)
        put(m, 0, .32, f + .03, (w, .24, .1), PAINT, .3, .02)
        put(m, 0, .32, -f - .03, (w, .24, .1), PAINT, .3, .02)
        m.quad((.012, .6, -f - .004), (-.012, .6, -f - .004), (-.012, 2.05, -f - .004), (.012, 2.05, -f - .004), "void")


def stall(m, seed, w=2.9, d=2.1, h=2.45, lamp="lamp_warm"):
    """A market stall: a counter full of things under a cloth roof on four poles. It sells
    to +Z. The counter and the roof are solid."""
    r = random.Random(seed)
    tint = tinted(r, TARPS, .9, 1.1)
    kind = ("greens", "sea", "dry", "hot", "greens", "cloth", "parts")[seed % 7]
    front = d / 2
    with hard(m, (-w / 2, w / 2, 0, .92, -d / 2 + .3, d / 2), (-w / 2, w / 2, 0, 1.3, -d / 2, -d / 2 + .35)):
        # Cases fill the room behind the counter: nobody gets caught in there.
        put(m, 0, 0, -.25, (w - .04, .86, d - 1.0), "planks", .5, .01, skip="-y")
        for s in (-1, 1):
            # What one sees of them from the side: three cases, one on the other.
            for i in range(3):
                with m.at(s * (w / 2 - .02), .01 + i * .29, -.25, ry=90 * s):
                    c = tinted(r, GOODS, .55, .8)
                    put(m, 0, 0, 0, (d - 1.06, .275, .035), SOFT, c, .012, skip="-z")
                    with m.small():
                        put(m, 0, .17, .018, (.2, .05, .003), "void", skip="-z")
                        for k in range(7):
                            put(m, (k - 3) * (d - 1.1) / 7, .03, .018, (.02, .11, .012), SOFT, np.multiply(c, .85), skip="-z")
        # The counter: boards in a frame, on a dark foot.
        wood = r.uniform(.75, 1.05)
        put(m, 0, 0, front - .45, (w - .06, .09, .74), "void", skip="-y")
        put(m, 0, .08, front - .45, (w - .03, .8, .77), "planks", wood * .8, skip="-y", grain=(0, 1, 0))
        for x in (-w / 2 + .035, 0, w / 2 - .035):
            put(m, x, .05, front - .025, (.07, .83, .045), "planks", wood, .008, skip="-z-y")
        for y in (.06, .8):
            put(m, 0, y, front - .03, (w, .08, .035), "planks", wood * .95, .008, skip="-z")
        for s in (-1, 1):
            for z in (front - .8, front - .1):
                put(m, s * (w / 2 - .02), .05, z, (.045, .83, .07), "planks", wood, .008, skip="-y")
        put(m, 0, .88, front - .45, (w + .06, .04, .88), "planks", .9, .012)
        # A cloth hangs over the front.
        white, long = np.array((.70, .68, .62)), r.uniform(.44, .56)
        striped = r.random() < .6
        with m.at(0, .925, front + .012):
            hanging(m, w + .02, long, tint, "tarp", w * 1.9, .016, r, (lambda t: tint if int(t * w / .24) % 2 or not striped else white), parts=round(w / .08), ragged=.035)
        m.quad((-w / 2 - .01, .923, front + .03), (w / 2 + .01, .923, front + .03), (w / 2 + .01, .923, front - .1), (-w / 2 - .01, .923, front - .1), "tarp", tint)
        # Boxes of things, tilted to the buyer.
        n = max(3, round(w / .62))
        each = w / n
        for i in range(n):
            what = r.choice(TRAYS[kind])
            with m.at(-w / 2 + each * (i + .5), .93, front - .42, basis=turn((1, 0, 0), 12)):
                with m.small("Far"):
                    put(m, 0, 0, 0, (each * .9, .1, .62), "planks", .6, skip="-y")
                    c = {"fruit": (.6, .35, .12), "leafy": (.25, .35, .14), "melon": (.2, .32, .13), "fish": (.6, .65, .7), "spice": (.55, .35, .12)}.get(what, (.5, .45, .4))
                    put(m, 0, .1, 0, (each * .8, .05, .54), SOFT, c, skip="-y")
                with m.small():
                    tray(m, r, each * .92, .62, what)
                    tag(m, r, r.uniform(-.1, .1), .3)
        # Shelves behind: boards on the far side, goods on top.
        back = -d / 2
        c = tinted(r, GOODS, .5, .75)
        put(m, 0, .0, back + .19, (w - .04, 1.26, .28), "planks", .45, skip="-y+y")
        put(m, 0, 1.26, back + .175, (w, .04, .35), "planks", .85, .01)
        for x in np.linspace(-w / 2 + .035, w / 2 - .035, 4):
            put(m, x, 0, back + .175, (.07, 1.26, .35), "planks", .7, .008, skip="-y+y")
        for x0, x1 in zip(np.linspace(-w / 2 + .035, w / 2 - .035, 4), np.linspace(-w / 2 + .035, w / 2 - .035, 4)[1:]):
            # Painted boards to the back, with a batten across.
            for k in range(6):
                wide = (x1 - x0 - .07) / 6
                put(m, x0 + .035 + wide * (k + .5), .03, back + .035, (wide - .006, 1.22, .03), SOFT, np.multiply(c, r.uniform(.82, 1.1)), .004, skip="+z-y+y")
        for y in (.05, 1.1):
            put(m, 0, y, back + .015, (w - .02, .09, .03), "planks", .8, .006, skip="+z")
        with m.at(-w / 2 + .1, 1.3, back + .15):
            shelf(m, r, w - .2, .32, .22)
        # The poles, in feet, and the bars that hold the roof.
        for x in (-w / 2 + .05, w / 2 - .05):
            for z in (back + .05, front - .03):
                top = h + (.28 if z < 0 else 0)
                m.tube([(x, 0, z), (x, top, z)], .025, "steel", .8, 10)
                with m.small(), m.at(x, 0, z):
                    for y, q in ((0, .05), (1.5, .034), (top - .12, .034)):
                        with m.at(0, y, 0):
                            m.cylinder(q, .045 if y else .02, "steel", 1.1, 10)
            m.tube([(x, h + .2, back + .05), (x, h - .04, front - .03)], .018, "steel", .8, 8)
        m.tube([(-w / 2, h - .06, front - .03), (w / 2, h - .06, front - .03)], .016, "steel", .8, 8)
        with m.small():
            # What hangs from the bar at the back: strings of garlic, peppers and bags.
            m.tube([(-w / 2 + .05, h - .05, back + .3), (w / 2 - .05, h - .05, back + .3)], .012, "steel", .9, 6)
            for i in range(int(w / .3)):
                with m.at(-w / 2 + .25 + i * .3, h - .05, back + .3, ry=r.uniform(0, 90)):
                    down, c = r.uniform(.2, .4), r.choice([(.85, .82, .74), (.6, .12, .07), (.3, .38, .16)])
                    m.tube([(0, 0, 0), (0, -down, 0)], .003, "void", 1, 3, caps=False)
                    for q in range(5):
                        a = q * 2.4
                        with m.at(math.sin(a) * .022, -down + q * .045 - .03, math.cos(a) * .022):
                            m.lathe([(.004, 0), (.026, .02), (0, .06)], SOFT, np.multiply(c, r.uniform(.8, 1.1)), 5, caps=False)
    with m.at(0, h + .3, -d / 2 - .12):
        awning(m, w + .3, d + .5, .42, tint, r.random() < .7)
    light_bar(m, (-w * .3, h - .1, .1), (w * .3, h - .1, .1), lamp)
    with m.at(0, h - .24, d / 2 + .25):
        with m.thin():
            picture(m, "sign_wide", r.randrange(16), 1.0, .25, 0)
            put(m, 0, -.14, -.012, (1.03, .28, .02), PAINT, .3, .005)
    for x in np.linspace(-w / 2 + .2, w / 2 - .2, 3):
        with m.at(x, h - .02, d / 2 + .1):
            lantern(m, r.choice(("neon_amber", "neon_pink", "lamp_warm")), .12)
    m.glow((0, h - .5, .4), NEON[lamp], .3)


def cabinet(m, seed):
    """A game machine, 0.75 m wide, its back at z = 0."""
    r = random.Random(seed)
    w = .74
    body = tinted(r, [(.25, .22, .4), (.45, .18, .32), (.15, .32, .42), (.2, .2, .24)])
    side = [(0, 0), (.72, 0), (.72, .85), (.86, .95), (.84, 1.02), (.55, 1.1), (.42, 1.62), (.62, 1.72), (.6, 1.95), (0, 1.95)]
    with m.unseen():
        with m.at(ry=-90):
            m.prism([(0, 0), (.8, 0), (.8, 1.05), (.55, 1.1), (.55, 1.95), (0, 1.95)], -w / 2, w / 2, PAINT)
    with m.thin():
        with m.at(ry=-90):
            m.prism(side, -w / 2, w / 2, PAINT, body)
        a, b = vec(0, 1.1, .55), vec(0, 1.62, .42)
        n = unit(vec(0, .13, .52)) * .006
        wide = vec(w / 2 - .06, 0, 0)
        lo, hi = a + (b - a) * .08, a + (b - a) * .94
        c, q = r.randrange(4), .003
        u0, u1, v0, v1 = (c % 2 + q) / 2, (c % 2 + 1 - q) / 2, (c // 2 + q) / 2, (c // 2 + 1 - q) / 2
        m.face([lo - wide + n, lo + wide + n, hi + wide + n, hi - wide + n], "screen", 1, uvs=[(u0, v1), (u1, v1), (u1, v0), (u0, v0)])
        with m.at(0, 1.835, .611):
            picture(m, "sign_wide", r.randrange(16), w - .06, .18, .008)
        for i, x in enumerate((-.2, .05, .13, .21)):
            with m.at(x, .985, .74):
                if i:
                    m.cylinder(.022, .03, r.choice(("neon_pink", "neon_cyan", "neon_amber")), .9, 7)
                else:
                    m.cylinder(.009, .09, "steel", .8, 5)
                    with m.at(0, .1, 0):
                        m.sphere(.025, "neon_pink", .7, 7, 5)
        for s in (-1, 1):
            m.beam((s * (w / 2 + .004), .1, .725), (s * (w / 2 + .004), .85, .725), .02, .02, r.choice(("neon_pink", "neon_cyan")))
        with m.small():
            light = tinted(r, [(.8, .78, .7), (.75, .35, .3), (.35, .55, .65)])
            for s in (-1, 1):
                # A soft edge runs around both sides.
                for (za, ya), (zb, yb) in list(zip(side, side[1:]))[2:]:
                    m.beam((s * (w / 2 - .008), ya, za), (s * (w / 2 - .008), yb, zb), .024, .012, SOFT, light, up=(0, 0, 1) if za == zb else (0, 1, 0))
            # A dark frame around the picture, the box for coins, and where the sound comes out.
            for x in (-w / 2 + .035, w / 2 - .035):
                m.beam(a + vec(x, 0, 0) + n, b + vec(x, 0, 0) + n, .05, .016, "void", up=(0, 0, 1))
            m.beam(a + n - wide, a + n + wide, .035, .016, "void", up=(0, 0, 1))
            put(m, 0, .22, .722, (.34, .44, .014), SOFT, (.13, .13, .15), .005, skip="-z")
            for x in (-.08, .08):
                put(m, x, .46, .73, (.07, .1, .014), "steel", 1, .005, skip="-z")
                put(m, x, .5, .738, (.02, .035, .004), "neon_amber", .8, skip="-z")
                put(m, x, .3, .73, (.06, .05, .008), "void", skip="-z")
            for i in range(9):
                put(m, -.2 + i * .05, 1.665, .525, (.03, .012, .006), "void", skip="-z")
            for i in range(3):
                with m.at(-.2, .985, .74):
                    m.lathe([(.035, 0), (.03, .008)], "void", 1, 10)


# --- On roofs ---

def roof_unit(m, w=2.2, h=1.25, d=1.5, fans=2):
    """A big air conditioner on feet, with fans on top."""
    with hard(m, (-w / 2, w / 2, 0, h, -d / 2, d / 2)):
        put(m, 0, .12, 0, (w, h - .12, d), PAINT, (.58, .6, .6), .03)
        for x in (-w * .42, w * .42):
            put(m, x, 0, 0, (.12, .12, d * .96), "steel", .6, skip="+y")
        for ry, a, b in ((0, w, d), (180, w, d)):
            with m.at(ry=ry):
                for i in range(int((h - .5) / .1)):
                    # Blades that lean outwards, so that no rain gets in.
                    y, q = .3 + i * .1, a * .43
                    m.quad((-q, y, b / 2 + .035), (q, y, b / 2 + .035), (q, y + .07, b / 2 + .002), (-q, y + .07, b / 2 + .002), "steel", .75)
                    m.quad((q, y, b / 2 + .035), (-q, y, b / 2 + .035), (-q, y + .008, b / 2 + .002), (q, y + .008, b / 2 + .002), "steel", .35)
                for x in (-a * .435, 0, a * .435):
                    put(m, x, .26, b / 2, (.04, h - .44, .045), PAINT, (.5, .52, .52), .006, skip="-z")
        for s in (-1, 1):
            put(m, s * w / 2, .35, 0, (.03, h - .6, d * .7), PAINT, (.5, .52, .52), .008)
            with m.small():
                put(m, s * (w / 2 + .015), h * .5, d * .22, (.02, .1, .03), "steel", 1.1, .005)
                for z in (-d * .32, d * .32):
                    for y in (.38, h - .28):
                        put(m, s * (w / 2 + .014), y, z, (.01, .02, .02), "steel", 1.2)
        for i in range(fans):
            x = w * ((i + .5) / fans - .5)
            r = min(w / fans, d) * .4
            with m.at(x, h, 0):
                m.lathe([(r + .06, 0), (r + .05, .03), (r + .045, .1), (r + .02, .11), (r, .09), (r, .005)], PAINT, (.5, .52, .52), 22, caps=False)
                with m.at(0, .006, 0, basis=turn((1, 0, 0), -90)):
                    disc(m, r, "void", 1, 22)
                    with m.small():
                        fan(m, r * .92, 4, .03)
                        for q in np.arange(.25, 1, .15):
                            hoop(m, r * q, r * q + .01, "steel", 1, 20, .088)
                for a in range(0, 180, 45):
                    put(m, 0, .08, 0, (2 * r, .012, .016), "steel", .8, ry=a)


def duct(m, path, w=.5, h=.42, mat="galvanised", tone=(.55, .57, .58)):
    """A square air duct with joints."""
    for a, b in zip(path, path[1:]):
        with m.unseen():
            m.beam(a, b, w, h, mat, tone)
        with m.thin():
            m.beam(a, b, w, h, mat, tone, .02)
        a, b = vec(*a), vec(*b)
        long = float(np.linalg.norm(b - a))
        with m.thin():
            for t in np.arange(.4, long, 1.2):
                p, way = a + (b - a) * t / long, unit(b - a)
                m.beam(p, p + way * .04, w + .05, h + .05, mat, np.multiply(tone, .8), .008)


def tank(m, r=1.1, h=2.0, legs=.9, tint=(.5, .47, .44)):
    """A water tank on legs, with hoops and a pointed lid."""
    sides = 16
    with m.at(0, legs, 0):
        m.core([(r * .95 * math.sin(a), y, r * .95 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 12, endpoint=False) for y in (.03, h)])
        m.lathe([(0, 0), (r, 0), (r, h), (r + .06, h), (.05, h + 1.2 * r), (0, h + 1.2 * r)], "planks", tint, sides, smooth=False, caps=False)
        with m.thin():
            for y in np.linspace(.15, h - .2, 4):
                with m.at(0, y, 0):
                    m.lathe([(r + .015, 0), (r + .015, .06)], "rust", .8, sides, caps=False)
    for a in range(4):
        with m.at(ry=45 + 90 * a):
            put(m, 0, 0, r * .78, (.14, legs, .14), "steel", .7, skip="-y+y")
    with m.thin():
        m.tube([(0, legs, 0), (0, 0, 0)], .07, "rust", .8, 8)


def dish(m, r=.5):
    with hard(m, (-r * .8, r * .8, .35, .65 + r * .8, -.1, .3)):
        m.cylinder(.03, .6, "steel", .7, 6)
        with m.at(0, .65, 0, basis=turn((1, 0, 0), 50)):
            bowl = [(0, 0), (r * .3, r * .03), (r * .55, r * .1), (r * .8, r * .2), (r, r * .32)]
            m.lathe(bowl + [(r * 1.015, r * .32)], PAINT, (.62, .63, .65), 24, caps=False)
            m.lathe([(r * 1.015, r * .335)] + [(a, b + .012) for a, b in bowl[::-1]], PAINT, (.5, .51, .53), 24, caps=False)
            with m.small():
                for a in (0, 120, 240):  # The arms that hold the eye.
                    with m.at(ry=a):
                        m.beam((0, r * .3, r * .95), (0, r * .74, .03), .012, .012, "steel", .9)
                with m.at(0, r * .7, 0):
                    m.cylinder(.035, .09, SOFT, (.75, .74, .7), 10)
            m.tube([(0, 0, 0), (0, r * .75, 0)], .012, "steel", .7, 5)


def antenna(m, h=3.0, lamp="neon_pink"):
    with m.thin():
        m.tube([(0, 0, 0), (0, h, 0)], .025, "steel", .6, 6)
        for i in range(4):
            y, w = h * (.55 + .1 * i), .5 - .08 * i
            m.beam((-w, y, 0), (w, y, 0), .016, .016, "steel", .6)
        with m.at(0, h, 0):
            m.sphere(.05, lamp, 1, 7, 5)


def skylight(m, w, d, h=.3):
    """A low glass roof with light from below. Solid as a box."""
    with hard(m, (-w / 2, w / 2, 0, h, -d / 2, d / 2)):
        m.box((w, h, d), PAINT, .4, skip="-y+y")
        n = max(1, round(w / .8))
        for i in range(n):
            x0, x1 = -w / 2 + w * i / n + .03, -w / 2 + w * (i + 1) / n - .03
            m.quad((x0, h - .02, d / 2 - .05), (x1, h - .02, d / 2 - .05), (x1, h - .02, -d / 2 + .05), (x0, h - .02, -d / 2 + .05), "window_warm", .9 if i % 3 else .5)
        for i in range(n + 1):
            put(m, -w / 2 + w * i / n, 0, 0, (.06, h, d), PAINT, .4, skip="-y")
        for z in (-d / 2 + .03, 0, d / 2 - .03):
            put(m, 0, 0, z, (w, h, .06), PAINT, .4, skip="-y-x+x")


def truss(m, a, b, size=.5, r=.035, mat="steel", tone=.75, up=(0, 1, 0)):
    """A square lattice beam. Solid as one beam."""
    a, b = vec(*a), vec(*b)
    with m.unseen():
        m.beam(a, b, size, size, mat, up=up)
    way = unit(b - a)
    side = unit(np.cross(way, np.asarray(up, float)))
    over = np.cross(side, way)
    long = float(np.linalg.norm(b - a))
    n = max(1, round(long / (size * 1.1)))
    s = size / 2 - r
    with m.thin():
        corners = [side * x * s + over * y * s for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for c in corners:
            m.beam(a + c, b + c, 2 * r, 2 * r, mat, tone, up=up)
        for i in range(n):
            p, q = a + way * long * i / n, a + way * long * (i + 1) / n
            for j in range(4):
                c, e = corners[j], corners[(j + 1) % 4]
                m.beam(p + (c if i % 2 else e), q + (e if i % 2 else c), r * 1.1, r * 1.1, mat, tone * .9, up=up if abs(float(way @ np.asarray(up, float))) < .9 else (1, 0, 0))


def billboard(m, kind, cell, h, legs=1.0, glow=1.0, deep=.5, tube="neon_cyan"):
    """A big sign on a steel frame. Its foot is at the origin and it faces +Z."""
    w = h * {"sign_wide": 4.0, "sign_square": 1.0, "screen": 16 / 9, "sign_tall": .25}[kind]
    with m.at(0, legs + h / 2 + .1, 0):
        sign(m, kind, cell, h, glow, deep * .5, tube=tube)
        m.quad((w / 2, -h / 2, .0), (-w / 2, -h / 2, .0), (-w / 2, h / 2, .0), (w / 2, h / 2, .0), PLATES, 1.0)
        with m.thin():
            for x in np.linspace(-w / 2 + .2, w / 2 - .2, max(2, round(w / 1.6))):
                put(m, x, -h / 2, -.05, (.07, h, .1), "steel", .7, skip="+z")
            for y in (-h * .3, h * .3):
                put(m, 0, y, -.08, (w, .08, .06), "steel", .65)
    for x in np.linspace(-w / 2 + .3, w / 2 - .3, max(2, round(w / 3.2))):
        put(m, x, 0, deep * .2, (.16, legs + .1, .16), "steel", .7, skip="-y")
        with m.thin():
            m.beam((x, 0, -1.0), (x, legs + h * .6, -.06), .07, .07, "steel", .65)


# --- Floors ---

def ground(m, x0, x1, z0, z1, mat, y=0.0, step=2.5, low=.82, high=1.0, grain=None):
    """A flat floor that is a little lighter here and darker there, without edges."""
    xs, zs = (np.linspace(a, b, max(1, round((b - a) / step)) + 1) for a, b in ((x0, x1), (z0, z1)))

    def tone(x, z):
        n = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
        return np.full(3, low + (high - low) * (n - math.floor(n)))
    for a, b in zip(xs, xs[1:]):
        for c, d in zip(zs, zs[1:]):
            p = [(a, y, d), (b, y, d), (b, y, c), (a, y, c)]
            m.face(p, mat, [tone(round(q[0], 2), round(q[2], 2)) for q in p], grain=grain)


def stripe(m, x0, x1, z0, z1, mat, color=1.0, y=.005):
    m.quad((x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), mat, color)


def manhole(m, r=.38):
    """Around the origin, flat on the floor."""
    with m.thin(), m.at(0, .005, 0, basis=turn((1, 0, 0), -90)):
        hoop(m, r, r + .05, "steel", .6, 28)
        disc(m, r, "mesh_steel", .8, 28)
        for i in range(-2, 3):
            m.quad((-r * .6, i * .12 - .02, .003), (r * .6, i * .12 - .02, .003), (r * .6, i * .12 + .02, .003), (-r * .6, i * .12 + .02, .003), "steel", .5)
