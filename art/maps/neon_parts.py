"""What the map Neon Ward is made of: shop fronts, signs, stalls, pipes, trains' parts and
everything else that stands around in a street at night.

Small things are drawn in detail, but solid as plain boxes, see hard(). Unless it says
otherwise a part has its foot at the origin, and its back at z = 0 if it hangs on a wall;
it faces +Z.
"""
import mapkit
import map_textures
from concrete import *

try:
    import neon_textures
except ImportError:  # The same numbers, until that file is there.
    mapkit.TILE.update(asphalt=4.0, street_tiles=3.0, wall_tiles=2.0, metal_panels=3.0, corrugated=2.0, shutter=2.0, dark_plaster=3.0,
                       painted_steel=2.0, mesh_steel=1.6, roof_felt=4.0, tarp=1.5)
mapkit.SOUNDS.update(dict.fromkeys(("metal_panels", "corrugated", "shutter", "painted_steel", "mesh_steel"), "Color(0.45, 0.6, 0.7, 1)"))

PAINT, TILES, PLATES, PLASTER, DARK, PANEL, RAW = "painted_steel", "wall_tiles", "metal_panels", "dark_plaster", "dark_concrete", "panel_concrete", "raw_concrete"
NEON = {"neon_pink": (1.0, 0.16, 0.55), "neon_cyan": (0.10, 0.85, 1.0), "neon_amber": (1.0, 0.55, 0.12), "neon_violet": (0.55, 0.25, 1.0), "neon_green": (0.25, 1.0, 0.45),
        "neon_white": (0.95, 0.95, 1.0), "lamp_cold": (0.75, 0.88, 1.0), "lamp_warm": (1.0, 0.75, 0.45)}
# Colours for goods, tarps and painted things. Muted, so that players stand out.
GOODS = [(0.75, 0.35, 0.3), (0.3, 0.5, 0.65), (0.8, 0.65, 0.3), (0.35, 0.55, 0.4), (0.6, 0.45, 0.65), (0.75, 0.72, 0.66), (0.4, 0.42, 0.46)]
TARPS = [(0.75, 0.32, 0.45), (0.28, 0.52, 0.62), (0.78, 0.55, 0.25), (0.45, 0.36, 0.65), (0.3, 0.5, 0.42)]
CELLS = {"sign_wide": (2, 8), "sign_tall": (8, 2), "sign_square": (4, 4), "screen": (2, 2), "hologram": (2, 2), "posters": (4, 4)}
# What each cell of a picture shines like. Filled in from the pictures themselves.
CELL_COLORS = {}


def cell_color(kind, cell):
    """The mean colour of the bright parts of one sign, from its picture if it is there."""
    if kind not in CELL_COLORS:
        CELL_COLORS[kind] = None
        path = os.path.join(ROOT, "models", "maps", "textures", kind + ".png")
        if os.path.exists(path):
            CELL_COLORS[kind] = _read_png(path)
    picture = CELL_COLORS[kind]
    if picture is None:
        return list(NEON.values())[(cell * 7 + len(kind)) % 5]
    columns, rows = CELLS[kind]
    h, w = picture.shape[:2]
    c, r = cell % columns, cell // columns
    part = picture[r * h // rows:(r + 1) * h // rows, c * w // columns:(c + 1) * w // columns, :3].reshape(-1, 3) / 255.0
    light = part.max(1)
    best = part[light > 0.45]
    if len(best) < 20:
        best = part[np.argsort(light)[-200:]]
    mean = best.mean(0)
    return tuple(mean / max(1e-3, mean.max()))


def _read_png(path):
    """Plain 8 bit pictures, as our own scripts write them."""
    import zlib
    raw = open(path, "rb").read()
    at, data, head = 8, b"", None
    while at < len(raw):
        size, kind = struct.unpack(">I4s", raw[at:at + 8])
        if kind == b"IHDR":
            head = struct.unpack(">IIBBBBB", raw[at + 8:at + 21])
        elif kind == b"IDAT":
            data += raw[at + 8:at + 8 + size]
        at += size + 12
    w, h, bits, color = head[:4]
    channels = {0: 1, 2: 3, 4: 2, 6: 4}[color]
    if bits != 8:
        return None
    rows = np.frombuffer(zlib.decompress(data), np.uint8).reshape(h, w * channels + 1)
    out, last = np.zeros((h, w * channels), np.uint8), np.zeros(w * channels, np.int32)
    for y in range(h):
        kind, line = rows[y, 0], rows[y, 1:].astype(np.int32)
        if kind == 2:
            line = (line + last) & 255
        elif kind in (1, 3, 4):
            line = line.copy()
            for x in range(w * channels):
                a = line[x - channels] if x >= channels else 0
                b = last[x]
                c = last[x - channels] if x >= channels else 0
                if kind == 1:
                    add = a
                elif kind == 3:
                    add = (a + b) // 2
                else:
                    p = a + b - c
                    add = min((abs(p - a), 0, a), (abs(p - b), 1, b), (abs(p - c), 2, c))[2]
                line[x] = (line[x] + add) & 255
        out[y], last = line, line
    out = out.reshape(h, w, channels)
    return out if channels > 2 else np.repeat(out[..., :1], 3, 2)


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


def put(m, x, y, z, size, mat, color=1.0, bevel=0.0, skip="", ry=0, **more):
    """A box with the middle of its foot here."""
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
        put(m, w / 2, y, -d + .16, (w - .1, .03, .28), PAINT, .5, skip="-z")
        x = 0.1
        while x < w - .2:
            s = r.uniform(.1, .24)
            tall = r.uniform(.12, .34)
            if r.random() < .88:
                put(m, min(x + s / 2, w - .15), y + .03, -d + .17, (s * .92, tall, .2), r.choice((PAINT, "tarp", PAINT)), tinted(r, GOODS), skip="-z-y")
            x += s + .02
    return rows


def shop(seed, light="lamp_warm", look="goods", glow=0.35, mullion=1.3):
    """A lit room behind glass. Give the hole depth 1.1 or so and solid=0.03."""
    def draw(m, w, h, d):
        r = random.Random(seed)
        # The room's own walls, lighter than the front.
        e = 0.008
        for x, flip in ((e, False), (w - e, True)):
            m.quad((x, 0, -.06), (x, 0, -d), (x, h, -d), (x, h, -.06), PLASTER, .95, flip=flip)
        m.quad((0, h - e, -d), (w, h - e, -d), (w, h - e, -.06), (0, h - e, -.06), PLASTER, .9)
        m.quad((0, .012, -.06), (w, .012, -.06), (w, .012, -d), (0, .012, -d), TILES, .8)
        for i in range(max(1, round(w / 1.8))):
            x = w * (i + .5) / max(1, round(w / 1.8))
            put(m, x, h - .07, -d * .5, (min(1.2, w * .6), .05, .1), light, skip="+y")
        if look == "goods":
            goods(m, w, h, d, r)
            put(m, w * r.uniform(.3, .7), 0, -d * .45, (min(1.3, w * .5), .85, .35), PAINT, tinted(r, GOODS, .5, .8), .02)
        elif look == "food":
            # A counter with steaming pots and stools in front of a kitchen wall.
            put(m, w / 2, 0, -d * .55, (w - .1, .95, .4), "planks", .7, .01)
            put(m, w / 2, .95, -d * .55, (w - .06, .05, .5), "steel", .9)
            for i in range(int(w / .6)):
                x = .35 + i * .6
                if r.random() < .8:
                    with m.at(x, 1.0, -d * .58):
                        m.lathe([(.1, 0), (.16, .16), (.17, .17), (.12, .17)], r.choice(("steel", PAINT)), tinted(r, GOODS), 10)
                with m.at(x, 0, -d * .2):
                    m.cylinder(.025, .6, "steel", .8, 6)
                    with m.at(0, .6, 0):
                        m.cylinder(.15, .06, "tarp", tinted(r, TARPS), 10)
            goods(m, w, h, d, r)
        elif look == "machines":
            # Play machines or washing machines: a row of lit round windows.
            n = max(1, int(w / .75))
            for i in range(n):
                x = w * (i + .5) / n
                put(m, x, 0, -d + .36, (w / n * .9, 1.5, .6), PAINT, (.75, .76, .8), .02)
                with m.at(x, .95, -d + .665):
                    hoop(m, .16, .25, "steel", .9, 14)
                    disc(m, .16, r.choice(("neon_cyan", "neon_violet", "window_dark")), .6, 14, -.002)
                put(m, x, 1.3, -d + .665, (w / n * .6, .1, .01), r.choice(("neon_amber", "neon_green")), .8)
        elif look == "bare":
            for i in range(int(w / 1.1)):
                put(m, .6 + i * 1.1, 0, -d + .4, (.5, r.uniform(.5, 1.4), .5), r.choice((PAINT, "planks")), tinted(r, GOODS, .6, .9), .01)
        # Glass, and the bars that hold it.
        m.quad((0, 0, -.045), (w, 0, -.045), (w, h, -.045), (0, h, -.045), GLASS)
        n = max(1, round(w / mullion))
        for i in range(n + 1):
            put(m, min(max(w * i / n, .035), w - .035), 0, -.045, (.07, h, .07), PAINT, .35, skip="+y-y")
        for y in (0.0, h - .07, min(2.25, h * .78)):
            put(m, w / 2, y, -.045, (w, .07, .066), PAINT, .35, skip="-x+x")
        if glow:
            m.glow((w / 2, h * .55, .4), NEON[light], glow)
    return draw


def shop_hole(a, b, h, seed, light="lamp_warm", look="goods", glow=0.35, y0=0.35, deep=1.15):
    return hole(a, b, y0, h, deep, shop(seed, light, look, glow), PLASTER, solid=0.03)


def shutter_fill(seed):
    """A roller door. Use with back="shutter" and depth 0.14."""
    def draw(m, w, h, d):
        r = random.Random(seed)
        put(m, w / 2, 0.0, -d + .02, (w - .1, .12, .05), "steel", .75, skip="-z-y")
        for x in (.04, w - .04):
            put(m, x, 0, -d + .035, (.08, h, .07), "steel", .7, skip="-z+y-y")
        put(m, w / 2, h - .16, -d + .05, (w, .16, .1), PAINT, .45, skip="-z+y-x+x")
        for x in (w * .5 - .18, w * .5 + .18):
            put(m, x, .16, -d + .012, (.05, .08, .02), "steel", .6, skip="-z")
        if r.random() < .6 and w > 1.4:
            with m.at(w * r.uniform(.3, .7), h * .52, -d):
                poster(m, r.randrange(16), .55, r.uniform(-4, 4), .03)
    return draw


def shutter_hole(a, b, h, seed):
    return hole(a, b, 0, h, 0.14, shutter_fill(seed), "shutter")


def pane(a, b, y0, y1, seed, lit=None):
    """An upstairs window. Some are lit, a few cold, most are dark."""
    r = random.Random(f"{seed} {a:.2f} {y0:.2f}")
    dice = r.random() if lit is None else (0.1 if lit else 0.9)
    back = "window_warm" if dice < .26 else "window_dark"

    def draw(m, w, h, d):
        glass(max(.5, w / 2), .05, PAINT)(m, w, h, d)
        if .26 <= dice < .36:
            m.quad((0, 0, -d + .006), (w, 0, -d + .006), (w, h, -d + .006), (0, h, -d + .006), "lamp_cold", .45)
        if dice < .36:
            # Someone's curtain, blind or plant.
            kind = r.random()
            if kind < .4:
                for i in range(int(h / .09 * r.uniform(.3, .9))):
                    put(m, w / 2, h - .07 - i * .09, -d + .02, (w - .1, .05, .012), PAINT, (.6, .58, .55), skip="-z-x+x")
            elif kind < .75:
                part = w * r.uniform(.25, .45)
                m.quad((.05, .05, -d + .012), (part, .05, -d + .012), (part, h - .05, -d + .012), (.05, h - .05, -d + .012), "tarp", tinted(r, TARPS, .5, .8))
            else:
                put(m, w * .7, .05, -d + .05, (.3, h * r.uniform(.3, .6), .08), PAINT, .2, skip="-z")
    return hole(a, b, y0, y1, 0.16, draw, back)


def vents(a, b, y0, y1):
    return hole(a, b, y0, y1, 0.25, louvre(PAINT), "void", 0.06)


def entry(a, b, number, mat=PAINT, h=2.35):
    return hole(a, b, 0, h, 0.25, door(number, mat), "void", 0.12)


def sill(m, a, b, y):
    put(m, (a + b) / 2, y - .07, .05, (b - a + .16, .07, .1), RAW, .8, skip="-z")


# --- On walls ---

def aircon(m, tint=1.0, w=0.86, drip=True):
    """The outside part of an air conditioner on its brackets. The origin is below its middle."""
    h, d = .6, .34
    with hard(m, (-w / 2, w / 2, 0, h, .06, .06 + d)):
        c = (.72 * tint, .73 * tint, .72 * tint)
        put(m, 0, 0, .06 + d / 2, (w, h, d), PAINT, c, .02)
        with m.at(-w * .14, h / 2, .06 + d + .002):
            disc(m, .235, "void", 1, 16)
            for a in range(0, 180, 36):
                with m.at(0, 0, .012, basis=turn((0, 0, 1), a)):
                    put(m, 0, -.012, 0, (.46, .014, .006), "steel", .8, skip="-z")
            hoop(m, .22, .25, "steel", .85, 16, .014)
            hoop(m, .1, .115, "steel", .85, 12, .016)
            disc(m, .05, "steel", .7, 8, .016)
        for i in range(5):
            put(m, w * .34, .12 + i * .08, .06 + d + .004, (w * .2, .035, .008), "steel", .5, skip="-z")
        for x in (-w * .36, w * .36):
            put(m, x, -.05, .19, (.04, .05, .38), "steel", .6)
            m.beam((x, -.3, .01), (x, -.04, .33), .03, .03, "steel", .6)
        m.tube([(w * .45, .12, .1), (w * .52, .1, .1), (w * .55, -.05, .06), (w * .55, -.7, .04)], .02, "steel", .5, 6)


def meter(m):
    """An electricity meter with its pipe."""
    with m.thin():
        put(m, 0, 0, .07, (.34, .46, .14), PAINT, (.55, .57, .55), .015, skip="-z")
        with m.at(0, .29, .142):
            disc(m, .1, "window_dark", 1, 12)
            hoop(m, .1, .125, "steel", .9, 12, .002)
        put(m, 0, .06, .145, (.2, .07, .008), "neon_green", .35, skip="-z")
        m.tube([(-.08, .45, .05), (-.08, 1.6, .05)], .022, "steel", .7, 6)
        m.tube([(.08, .45, .05), (.08, 1.3, .05), (.3, 1.45, .05), (.3, 1.9, .05)], .022, "steel", .6, 6)


def junction(m, w=.5, h=.7):
    with m.thin():
        put(m, 0, 0, .09, (w, h, .18), PAINT, (.42, .46, .46), .015, skip="-z")
        put(m, 0, h * .1, .185, (w * .86, h * .8, .012), PAINT, (.5, .54, .54), skip="-z")
        put(m, w * .33, h * .45, .195, (.03, .12, .02), "steel", .8, skip="-z")
        put(m, -w * .1, h * .62, .192, (.16, .14, .004), "paint_yellow", 1, skip="-z")


def pipe(m, path, r=0.06, mat="steel", tone=0.85, clamps=1.6, sides=8):
    """Pipes along a wall with their clamps. Thin ones are only for the eye."""
    def draw():
        m.tube(path, r, mat, tone, sides)
        for a, b in zip(path, path[1:]):
            a, b = vec(*a), vec(*b)
            long = float(np.linalg.norm(b - a))
            for t in np.arange(.5, long - .2, clamps):
                p, way = a + (b - a) * t / long, unit(b - a)
                m.tube([p, p + way * .05], r * 1.35, mat, tone * .8, sides)
    if r > .09:
        draw()
    else:
        with m.thin():
            draw()


def bundle(m, path, n=4, r=.022, tone=.35):
    """Black cables side by side along a wall."""
    with m.thin():
        for i in range(n):
            off = (i - (n - 1) / 2) * r * 2.3
            pts = []
            for k, p in enumerate(path):
                a, b = vec(*path[max(k - 1, 0)]), vec(*path[min(k + 1, len(path) - 1)])
                side = unit(np.cross(b - a, vec(0, 0, 1))) if np.linalg.norm(np.cross(b - a, vec(0, 0, 1))) > 1e-6 else vec(1, 0, 0)
                pts.append(vec(*p) + side * off + vec(0, 0, r * (.8 + (i % 2) * .5)))
            m.tube(pts, r, "steel", tone + .1 * (i % 3), 5, caps=False)


def cable(m, a, b, sag=.5, r=.018, tone=.3, parts=10):
    """A cable that hangs between two places. Returns its points."""
    a, b = vec(*a), vec(*b)
    pts = [a + (b - a) * t - UP * sag * 4 * t * (1 - t) for t in np.linspace(0, 1, parts + 1)]
    with m.thin():
        m.tube(pts, r, "steel", tone, 4, caps=False)
    return pts


def lantern(m, mat="neon_amber", size=.2):
    """A paper lantern that hangs from the origin."""
    with m.thin():
        m.tube([(0, 0, 0), (0, -.12, 0)], .008, "steel", .4, 4)
        with m.at(0, -.12 - size * 2, 0):
            m.lathe([(size * .5, 0), (size * .88, size * .35), (size, size), (size * .88, size * 1.65), (size * .5, size * 2)], mat, .8, 10, caps=False)
            for y in (0, size * 2 - .02):
                with m.at(0, y, 0):
                    m.cylinder(size * .52, .035, PAINT, .25, 8)
            m.tube([(0, -.16, 0), (0, 0, 0)], .012, "tarp", (.8, .3, .3), 4)


def lantern_row(m, a, b, n=5, sag=.45, mats=("neon_amber", "neon_pink")):
    pts = cable(m, a, b, sag, parts=n * 2 + 2)
    for i in range(n):
        p = pts[2 * i + 2]
        with m.at(*p):
            lantern(m, mats[i % len(mats)], .17 + .03 * (i % 2))


def awning(m, w, out=1.0, drop=.35, tint=(0.75, 0.32, 0.45), stripes=True):
    """A cloth roof over a shop front, around the middle of its upper edge. Solid: one can
    stand on it, and shoot into it."""
    n = max(2, round(w / .45))
    with m.unseen():
        m.face([(-w / 2, 0, .0), (-w / 2, -drop, out), (w / 2, -drop, out), (w / 2, 0, .0)], "tarp")
        m.face([(-w / 2, -.04, .0), (-w / 2, -drop - .04, out), (w / 2, -drop - .04, out), (w / 2, -.04, .0)], "tarp", flip=True)
        for s in (-1, 1):
            m.face([(s * w / 2, -.04, 0), (s * w / 2, -drop - .04, out), (s * w / 2, -drop, out), (s * w / 2, 0, 0)], "tarp", flip=s > 0)
        m.quad((-w / 2, -drop - .04, out), (w / 2, -drop - .04, out), (w / 2, -drop, out), (-w / 2, -drop, out), "tarp")
    with m.thin():
        for i in range(n):
            x0, x1 = -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n
            c = np.array(tint) if i % 2 or not stripes else np.array((.72, .70, .66))
            m.face([(x0, 0, 0), (x0, -drop, out), (x1, -drop, out), (x1, 0, 0)], "tarp", c)
            m.face([(x0, -.035, 0), (x0, -drop - .035, out), (x1, -drop - .035, out), (x1, -.035, 0)], "tarp", c * .75, flip=True)
            # A cut edge in front.
            mid = (x0 + x1) / 2
            p = [(x0, -drop, out), (x0, -drop - .14, out), (mid, -drop - .2, out), (x1, -drop - .14, out), (x1, -drop, out)]
            m.face(p, "tarp", c)
            m.face([(q[0], q[1], q[2] - .006) for q in p], "tarp", c * .7, flip=True)
        for s in (-1, 1):
            x = s * (w / 2 - .03)
            m.beam((x, -.06, .0), (x, -drop - .05, out - .02), .03, .03, "steel", .7)
            m.beam((x, -drop - .6, .0), (x, -drop - .06, out * .85), .025, .025, "steel", .7)


def ledge(m, w, y, out=.5, thick=.25, mat=RAW, tint=.85):
    put(m, 0, y, out / 2, (w, thick, out), mat, tint, .02, skip="-z")


# --- On the ground ---

def crate(m, size=(.8, .6, .6), tint=(.62, .66, .68)):
    """A plastic or metal case with ribs."""
    w, h, d = size
    with hard(m, (-w / 2, w / 2, 0, h, -d / 2, d / 2)):
        m.box(size, PAINT, tint, .02, skip="-y")
        for ry, a, b in ((0, w, d), (90, d, w), (180, w, d), (270, d, w)):
            with m.at(ry=ry):
                for y in (h * .12, h * .78):
                    put(m, 0, y, b / 2, (a * .92, .05, .03), PAINT, np.multiply(tint, .8), skip="-z")
                for x in (-a * .3, a * .3):
                    put(m, x, h * .2, b / 2, (.05, h * .55, .024), PAINT, np.multiply(tint, .85), skip="-z")
        for x in (-w * .3, w * .3):
            put(m, x, h, 0, (.06, .012, d * .9), PAINT, np.multiply(tint, .8), skip="-y")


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
        m.lathe([(.29, 0), (.29, .28), (.305, .29), (.305, .31), (.29, .32), (.29, .58), (.305, .59), (.305, .61), (.29, .62), (.29, .87), (.27, .88), (.27, .86)], PAINT, tint, 14, caps=False, smooth=False)
        with m.at(0, .86, 0, basis=turn((1, 0, 0), -90)):
            disc(m, .27, PAINT, np.multiply(tint, .8), 14)


def skip(m, w=1.9, tint=(.28, .42, .36)):
    """A rubbish container with a sloping lid."""
    h, d = 1.15, 1.0
    with hard(m, (-w / 2, w / 2, .0, h, -d / 2, d / 2)):
        put(m, 0, .12, 0, (w, h - .22, d), PAINT, tint, .02)
        put(m, 0, h - .1, 0, (w + .06, .1, d + .06), PAINT, np.multiply(tint, .75), .02)
        for x in np.linspace(-w / 2 + .2, w / 2 - .2, 4):
            put(m, x, .2, d / 2, (.07, h - .36, .04), PAINT, np.multiply(tint, .85), skip="-z")
        for s in (-1, 1):
            put(m, s * (w / 2 + .03), .7, 0, (.06, .1, .7), "steel", .7)
            for z in (-.35, .35):
                with m.at(s * (w / 2 - .18), 0, z, basis=turn((0, 0, 1), 90)):
                    with m.at(.07, -.03, 0):
                        m.cylinder(.07, .06, "steel", .3, 10)
        with m.at(-w * .2, .6, d / 2 + .003):
            poster(m, 5, .4, 4)


def bags(m, seed, n=4):
    """Rubbish bags against a wall."""
    r = random.Random(seed)
    with m.thin():
        for i in range(n):
            s = r.uniform(.2, .32)
            with m.at(i * .42 + r.uniform(-.08, .08), 0, .3 + r.uniform(-.05, .08), ry=r.uniform(0, 360)):
                m.lathe([(s * .7, 0), (s, s * .45), (s * .85, s * 1.1), (s * .25, s * 1.6), (s * .12, s * 1.75), (s * .22, s * 2.0)], "tarp", tinted(r, [(.16, .17, .2), (.2, .26, .3), (.3, .3, .32)]), 9, caps=False)


def vending(m, seed, cell=0):
    """A machine that sells cans. 1.05 m wide, its back at z = 0."""
    r = random.Random(seed)
    w, h, d = 1.05, 1.95, .78
    body = tinted(r, [(.7, .25, .35), (.2, .42, .55), (.85, .83, .8), (.28, .28, .36), (.3, .5, .42)])
    with hard(m, (-w / 2, w / 2, 0, h, 0, d)):
        put(m, 0, 0, d / 2, (w, h, d), PAINT, body, .025, skip="-y")
        z = d + .004
        m.quad((-w * .44, .82, z), (w * .44, .82, z), (w * .44, h - .32, z), (-w * .44, h - .32, z), "lamp_cold", .5)
        for row in range(3):
            y = .87 + row * .255
            put(m, 0, y - .025, z + .03, (w * .88, .02, .06), PAINT, .4, skip="-z")
            for i in range(7):
                with m.at(-w * .38 + i * w * .127, y, z + .035):
                    m.cylinder(.036, .155, PAINT, tinted(r, GOODS, 1, 1.25), 7)
                put(m, -w * .38 + i * w * .127, y - .024, z + .061, (.06, .016, .004), r.choice(("neon_amber", "neon_cyan", "neon_green")), .8, skip="-z")
        with m.at(0, h - .17, z):
            picture(m, "sign_wide", cell, .92, .23, .002)
        put(m, -w * .12, .2, z, (w * .55, .24, .02), "void", skip="-z")
        put(m, w * .32, .45, z, (.2, .3, .02), "steel", .7, skip="-z")
        put(m, w * .32, .62, z + .012, (.12, .05, .01), "neon_green", .7, skip="-z")
    m.glow((0, 1.3, d + .4), (.75, .88, 1.0), .22)


def bollard(m):
    with hard(m, (-.08, .08, 0, .95, -.08, .08)):
        m.lathe([(.1, 0), (.1, .06), (.075, .08), (.075, .9), (.05, .95), (0, .96)], PAINT, (.32, .33, .36), 10, smooth=False, caps=False)
        for y in (.7, .8):
            with m.at(0, y, 0):
                m.lathe([(.078, 0), (.078, .05)], "paint_yellow", 1, 10, caps=False)


def bench(m, w=1.8):
    with hard(m, (-w / 2, w / 2, 0, .46, -.22, .22)):
        for z in (-.15, 0, .15):
            put(m, 0, .41, z, (w, .05, .12), "planks", .75, .01)
        for x in (-w * .38, w * .38):
            put(m, x, 0, 0, (.07, .41, .4), PAINT, .35)
        put(m, 0, .3, 0, (w * .9, .03, .05), "neon_violet", .6)


def street_lamp(m, h=4.6, out=1.1, mat="lamp_cold"):
    """A bent lamp post that leans over the street, along +Z."""
    with m.unseen():
        put(m, 0, 0, 0, (.18, h - .1, .18), "steel")
    with m.thin():
        m.lathe([(.16, 0), (.16, .5), (.09, .6), (.07, h - .5)], PAINT, (.28, .29, .33), 10, smooth=False, caps=False)
        m.tube(smooth([(0, h - .5, 0), (0, h - .15, .12), (0, h, .5), (0, h, out)], 4), .055, PAINT, (.28, .29, .33), 8)
        put(m, 0, h - .1, out, (.24, .1, .9), PAINT, (.28, .29, .33), .02)
        put(m, 0, h - .125, out, (.16, .03, .78), mat, skip="+y")
        put(m, 0, .7, .08, (.12, .3, .05), PAINT, .5)
    m.glow((0, h - .5, out), NEON[mat], .5)


def planter(m, w=1.6, d=.6, h=.7):
    """A long box with leaves and a line of light under its rim."""
    with hard(m, (-w / 2, w / 2, 0, h, -d / 2, d / 2)):
        m.box((w, h, d), TILES, .9, .02, skip="-y+y")
        m.quad((-w / 2, h - .06, d / 2), (w / 2, h - .06, d / 2), (w / 2, h - .06, -d / 2), (-w / 2, h - .06, -d / 2), "leaves", .4)
    grasses(m, -w / 2 + .05, w / 2 - .05, -d / 2 + .05, d / 2 - .05, h - .07, 60)


def stool(m, tint):
    with m.thin():
        m.cylinder(.03, .44, "steel", .7, 6)
        m.cylinder(.15, .02, "steel", .6, 10)
        with m.at(0, .44, 0):
            m.cylinder(.17, .06, "tarp", tint, 10)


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
                    m.lathe([(.34, 0), (.34, .2), (.3, .215), (.2, .215), (.19, .19), (0, .19)], "steel", .22, 16, smooth=False, caps=False)
                with m.at(s * (w / 2 + .008), .34, z, ry=90 * s):
                    hoop(m, .05, .19, "steel", .8, 10, .008)
            put(m, s * (w / 2 + .1), 1.2, f - .55, (.14, .22, .08), PAINT, .3, .01)
            put(m, s * .68, .72, f + .005, (.34, .15, .02), "lamp_cold", .35, skip="-z")
            put(m, s * .78, .8, -f - .005, (.16, .34, .02), "neon_pink", .3, skip="+z")
        slope = [(-w / 2 + .1, 1.27, f - .28), (w / 2 - .1, 1.27, f - .28), (w / 2 - .1, 1.92, f - .9), (-w / 2 + .1, 1.92, f - .9)]
        n = unit(np.cross(np.subtract(slope[1], slope[0]), np.subtract(slope[3], slope[0]))) * .012
        m.face([vec(*q) + n for q in slope], "window_dark")
        put(m, 0, .32, f + .03, (w, .24, .1), PAINT, .3, .02)
        put(m, 0, .32, -f - .03, (w, .24, .1), PAINT, .3, .02)
        m.quad((.012, .6, -f - .004), (-.012, .6, -f - .004), (-.012, 2.05, -f - .004), (.012, 2.05, -f - .004), "void")


def stall(m, seed, w=2.9, d=2.1, h=2.45, lamp="lamp_warm"):
    """A market stall: a counter full of things under a cloth roof on four poles. It sells
    to +Z. The counter and the roof are solid."""
    r = random.Random(seed)
    tint = tinted(r, TARPS, .9, 1.1)
    with hard(m, (-w / 2, w / 2, 0, .92, .15, d / 2), (-w / 2, w / 2, 0, 1.3, -d / 2, -d / 2 + .35)):
        put(m, 0, 0, d / 2 - .45, (w, .88, .8), PAINT, tinted(r, GOODS, .45, .65), .015, skip="-y")
        put(m, 0, .88, d / 2 - .45, (w + .06, .04, .88), "planks", .75)
        # A cloth hangs over the front.
        for i in range(8):
            x0, x1 = -w / 2 + w * i / 8, -w / 2 + w * (i + 1) / 8
            long = r.uniform(.45, .6)
            m.quad((x0, .9 - long, d / 2 + .025), (x1, .9 - long, d / 2 + .025), (x1, .925, d / 2 + .025), (x0, .925, d / 2 + .025), "tarp", np.multiply(tint, .9 if i % 2 else .7))
        # Boxes of things, tilted to the buyer.
        n = max(3, round(w / .62))
        for i in range(n):
            x = -w / 2 + w * (i + .5) / n
            with m.at(x, .93, d / 2 - .42, basis=turn((1, 0, 0), 12)):
                put(m, 0, 0, 0, (w / n * .9, .1, .62), "planks", .6, skip="-y")
                c, kind = tinted(r, GOODS, .9, 1.2), r.random()
                for a in range(4):
                    for b in range(4):
                        px, pz = (a - 1.5) * w / n * .2, (b - 1.5) * .14
                        if kind < .5:
                            with m.at(px, .1, pz):
                                m.lathe([(.035, 0), (.058, .035), (.04, .085), (0, .1)], "tarp", np.clip(np.multiply(c, r.uniform(.85, 1.1)), 0, 1), 6, caps=False)
                        elif (a + b) % 2 or kind < .8:
                            put(m, px, .1, pz, (w / n * .17, r.uniform(.05, .16), .12), PAINT, np.clip(np.multiply(c, r.uniform(.8, 1.1)), 0, 1), skip="-y")
        put(m, 0, 0, -d / 2 + .175, (w, 1.3, .35), PAINT, tinted(r, GOODS, .5, .7), .01, skip="-y")
        for i in range(int(w / .4)):
            put(m, -w / 2 + .25 + i * .4, 1.3, -d / 2 + .18, (r.uniform(.2, .34), r.uniform(.15, .4), .26), r.choice((PAINT, "tarp")), tinted(r, GOODS), skip="-y")
        for x in (-w / 2 + .05, w / 2 - .05):
            for z in (-d / 2 + .05, d / 2 - .03):
                m.tube([(x, 0, z), (x, h + (.28 if z < 0 else 0), z)], .025, "steel", .7, 6)
    with m.at(0, h + .3, -d / 2 - .12):
        awning(m, w + .3, d + .5, .42, tint, r.random() < .7)
    light_bar(m, (-w * .3, h - .1, .1), (w * .3, h - .1, .1), lamp)
    with m.at(0, h - .24, d / 2 + .25):
        with m.thin():
            picture(m, "sign_wide", r.randrange(16), 1.0, .25, 0)
            m.quad((.5, -.125, -.01), (-.5, -.125, -.01), (-.5, .125, -.01), (.5, .125, -.01), PAINT, .3)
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
                    put(m, 0, .3 + i * .1, b / 2, (a * .86, .045, .025), "steel", .6, skip="-z")
        for s in (-1, 1):
            put(m, s * w / 2, .35, 0, (.03, h - .6, d * .7), PAINT, (.5, .52, .52))
        for i in range(fans):
            x = w * ((i + .5) / fans - .5)
            r = min(w / fans, d) * .4
            with m.at(x, h, 0):
                m.lathe([(r + .05, 0), (r + .05, .09), (r, .09), (r, .005)], PAINT, (.5, .52, .52), 18, smooth=False, caps=False)
                with m.at(0, .006, 0, basis=turn((1, 0, 0), -90)):
                    disc(m, r, "void", 1, 16)
                for a in range(0, 180, 30):
                    put(m, 0, .08, 0, (2 * r, .012, .016), "steel", .8, ry=a)


def duct(m, path, w=.5, h=.42, mat=PAINT, tone=(.55, .57, .58)):
    """A square air duct with joints."""
    for a, b in zip(path, path[1:]):
        m.beam(a, b, w, h, mat, tone)
        a, b = vec(*a), vec(*b)
        long = float(np.linalg.norm(b - a))
        with m.thin():
            for t in np.arange(.4, long, 1.2):
                p, way = a + (b - a) * t / long, unit(b - a)
                m.beam(p, p + way * .04, w + .05, h + .05, mat, np.multiply(tone, .8))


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
    with m.thin():
        m.cylinder(.03, .6, "steel", .7, 6)
        with m.at(0, .65, 0, basis=turn((1, 0, 0), 50)):
            m.lathe([(0, 0), (r * .5, r * .08), (r, r * .3)], PAINT, (.62, .63, .65), 14, caps=False)
            m.lathe([(r, r * .3), (r * .5, r * .08 + .012), (0, .012)], PAINT, (.5, .51, .53), 14, caps=False)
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
        m.quad((w / 2, -h / 2, .0), (-w / 2, -h / 2, .0), (-w / 2, h / 2, .0), (w / 2, h / 2, .0), PLATES, .7)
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
        hoop(m, r, r + .05, "steel", .6, 20)
        disc(m, r, "mesh_steel", .8, 20)
        for i in range(-2, 3):
            m.quad((-r * .6, i * .12 - .02, .003), (r * .6, i * .12 - .02, .003), (r * .6, i * .12 + .02, .003), (-r * .6, i * .12 + .02, .003), "steel", .5)
