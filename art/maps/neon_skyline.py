"""The city around the map Neon Ward: models/maps/neon_skyline.glb.

Every side has its own landmark and its own kind of street, so that you know which way you look:
    north (-Z)  the Crown: a huge stepped tower with cyan light, behind offices of glass and an avenue
    east  (+X)  the Needle: a thin violet tower with a ring, behind a chasm with a monorail in it
    south (+Z)  the Gate: two towers with an amber ring between them, behind workshops, tanks and cranes
    west  (-X)  the Hive: a green block with a round hole, behind a street of homes with balconies and signs
Towers of many shapes stand between them, then three rows of hazy ones, and a closed row at the end.

Nobody ever walks here. Faces that cannot be seen from anywhere inside the walls are left
out, so from outside it looks like a film set. What shines behind the goals low above the
walls is dimmed (see calm()), so that enemies stay easy to see in front of it.

LANES, the monorail and the two roads are also in world/neon_traffic.gd. Keep them the same.
"""
from mapkit import *

try:
    import neon_textures  # Fills TILE, the size of every texture.
except ImportError:
    pass
for name, size in dict(asphalt=4.0, street_tiles=3.0, wall_tiles=2.0, metal_panels=3.0, corrugated=2.0, shutter=2.0, dark_plaster=3.0, painted_steel=2.0, mesh_steel=1.6,
                       roof_felt=4.0, tarp=1.5, facade_a=24.0, facade_b=24.0, facade_c=24.0, dark_concrete=4.0, panel_concrete=4.0, steel=2.0, rust=2.0).items():
    TILE.setdefault(name, size)

EYES = np.array([(x, y, z) for x in (-33, 33) for y in (0, 42) for z in (-57, 57)], float)
R = np.random.default_rng(2077)
STREET = -0.12
# The chasm in the east, and the monorail that runs through it.
DROP_X, DROP_Z, DEEP = (37.0, 62.0), (-140.0, 140.0), -48.0
RAIL_X, RAIL_Y = 50.0, 24.0
# The elevated roads: one along the west side, one across the north.
ROAD_X, ROAD_X_Y = -84.0, 42.0
ROAD_Z, ROAD_Z_Y = -118.0, 33.0
# Where traffic flies: x, z to x, z, and its height. No tower may reach into one.
LANES = [(-76, -420, -76, 420, 66), (100, 420, 100, -420, 78), (-420, -98, 420, -98, 88), (420, 112, -420, 112, 72), (-300, 330, 330, -250, 128)]
# Where the holograms float: x, z, how wide, and how low they reach.
HOLOGRAMS = [(150, 72, 40, 70), (-238, 8, 30, 60)]
NEONS = ("neon_pink", "neon_cyan", "neon_amber", "neon_violet", "neon_green", "neon_white")
FACADES = ("facade_a", "facade_b", "facade_c")
# What the near houses are made of: the map's own textures in the light of the street. The
# materials city_<name>.tres are written by this script, and use world/neon_city.gdshader.
NEAR = ("wall_tiles", "dark_plaster", "panel_concrete", "dark_concrete", "metal_panels", "corrugated", "painted_steel", "mesh_steel", "shutter", "tarp", "roof_felt", "steel", "rust", "asphalt")
CELLS = {"sign_wide": (2, 8), "sign_tall": (8, 2), "sign_square": (4, 4), "screen": (2, 2), "posters": (4, 4)}


def pick(low, high):
    return float(R.uniform(low, high))


def chance(p):
    return R.random() < p


def one_of(things):
    return things[int(R.integers(len(things)))]


def calm(mat, p):
    """How bright something may be at p: less behind the goals, low above the walls."""
    away = abs(p[2])
    if away < 58 or abs(p[0]) > 0.30 * away or p[1] > 20 + 0.2 * away:
        return 1.0
    return 0.72 if mat.startswith(("facade", "lamp")) else 0.45


class City(Model):
    """A Model without the faces nobody can see."""

    def seen(self, p, n):
        """p and n as they are around the current place."""
        n = self.matrix @ np.asarray(n, float)
        return float((EYES @ n).max()) > float(n @ (self.origin + self.matrix @ np.asarray(p, float)))

    def face(self, points, mat, color=1.0, grain=None, normals=None, uvs=None, flip=False):
        p = [np.asarray(q, float) for q in points]
        n = np.zeros(3)
        for i in range(1, len(p) - 1):
            n += np.cross(p[i] - p[0], p[i + 1] - p[0])
        if not self.seen(p[0], -n if flip else n):
            return
        if mat.startswith(("neon", "lamp", "sign", "screen", "facade")):
            color = np.multiply(color, calm(mat, self.origin + self.matrix @ (sum(p) / len(p))))
        super().face(p, mat, color, grain, normals, uvs, flip)


def near():
    """For Model.at(swap=...): everything inside stands close to the map."""
    return {name: "city_" + name for name in NEAR}


def materials():
    for name in NEAR:
        TILE["city_" + name] = TILE[name]
        pictures = [(kind, f"res://models/maps/textures/{name}{end}.png") for kind, end in (("albedo", ""), ("normal", "_normal"), ("orm", "_orm"))]
        lines = ['[gd_resource type="ShaderMaterial" format=3]', "", '[ext_resource type="Shader" path="res://world/neon_city.gdshader" id="shader"]']
        lines += [f'[ext_resource type="Texture2D" path="{path}" id="{kind}"]' for kind, path in pictures]
        lines += ["", "[resource]", f'resource_name = "city_{name}"', 'shader = ExtResource("shader")']
        lines += [f'shader_parameter/{kind}_texture = ExtResource("{kind}")' for kind, _ in pictures]
        with open(os.path.join(ROOT, "models", "maps", "materials", f"city_{name}.tres"), "w", encoding="utf-8", newline="\n") as file:
            file.write("\n".join(lines) + "\n")


# --- Light ---

def picture(m, x, y, w, h, mat, z=0.0, tint=1.0, cell=None):
    """One cell of an atlas on a plate that looks to +Z, with its middle at x, y."""
    cols, rows = CELLS[mat]
    i = int(R.integers(cols * rows)) if cell is None else cell
    u, v = (i % cols) / cols, (i // cols) / rows
    a, b = u + 1 / cols, v + 1 / rows
    m.face([(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)], mat, tint, uvs=[(u, b), (a, b), (a, v), (u, v)])


def glass(m, x0, x1, y0, y1, z, lit, tone=None):
    """A window pane, dark or with somebody at home. Never very bright: there are thousands."""
    if not chance(lit):
        return m.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), "window_dark")
    mat = tone or ("lamp_warm" if chance(0.62) else "lamp_cold" if chance(0.72) else one_of(NEONS[:5]))
    low, high = pick(0.34, 0.66), pick(0.22, 0.44)
    m.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), mat, np.array([[low] * 3, [low] * 3, [high] * 3, [high] * 3]))
    kind = R.random()
    if kind < 0.3:  # A blind, half down.
        y = y1 - (y1 - y0) * pick(0.25, 0.6)
        m.quad((x0, y, z + 0.03), (x1, y, z + 0.03), (x1, y1, z + 0.03), (x0, y1, z + 0.03), "shutter", 0.55)
    elif kind < 0.5:  # A curtain on one side.
        x = x0 + (x1 - x0) * pick(0.25, 0.5)
        m.quad((x0, y0, z + 0.03), (x, y0, z + 0.03), (x, y1, z + 0.03), (x0, y1, z + 0.03), "tarp", 0.6)


def blade(m, x, y, h, out=0.5, cell=None):
    """A tall sign that sticks out of a wall looking to +Z. x, y: its foot at the wall."""
    w, t = h / 4, 0.34
    with m.at(x, y, out + w / 2):
        m.box((t, h + 0.3, w + 0.3), "painted_steel", 0.7)
        for side in (90, -90):
            with m.at(ry=side), m.at(0, h / 2 + 0.15, t / 2 + 0.03):
                picture(m, 0, 0, w, h, "sign_tall", cell=cell)
        m.quad((-t / 2 - 0.02, 0, w / 2 + 0.17), (t / 2 + 0.02, 0, w / 2 + 0.17), (t / 2 + 0.02, h + 0.3, w / 2 + 0.17), (-t / 2 - 0.02, h + 0.3, w / 2 + 0.17), one_of(NEONS[:5]), 0.8)
    for k in (0.12, 0.5, 0.88):
        m.beam((x, y + h * k, -0.1), (x, y + h * k, out), 0.14, 0.14, "steel", 0.6)


def board(m, x, y, w, h, mat, legs=0.0, tint=1.0, cell=None):
    """A lit board in a frame, looking to +Z, with its foot at y. On a roof it gets legs."""
    with m.at(x, y, 0):
        with m.at(0, legs, -0.2):
            m.box((w + 0.4, h + 0.4, 0.3), "painted_steel", 0.65)
        picture(m, 0, legs + h / 2 + 0.2, w, h, mat, 0.0, tint, cell)
        if legs:
            n = max(2, round(w / 3.5))
            for i in range(n):
                q = -w / 2 + w * (i + 0.5) / n
                m.beam((q, 0, -0.2), (q, legs, -0.2), 0.18, 0.18, "steel", 0.7, skip="-y+y")
                m.beam((q, 0, -2.2), (q, legs + h * 0.7, -0.35), 0.14, 0.14, "steel", 0.6, skip="-y+y")


def strip(m, a, b, mat, size=0.16, tint=0.9):
    m.beam(a, b, size, size, mat, tint)


def band(m, w, d, y, high, mat, tint=0.9, out=0.15):
    """A line of light around a block, drawn on its outside only."""
    for side in range(4):
        wide, away = (w, d / 2) if side % 2 == 0 else (d, w / 2)
        with m.at(ry=90 * side), m.at(0, y, away + out):
            m.quad((-wide / 2 - out, 0, 0), (wide / 2 + out, 0, 0), (wide / 2 + out, high, 0), (-wide / 2 - out, high, 0), mat, tint)


def edges(m, w, d, y0, y1, mat, size=0.5, tint=0.9):
    """Lines of light up the four corners of a block."""
    for x in (-1, 1):
        for z in (-1, 1):
            with m.at(x * w / 2, y0, z * d / 2):
                m.box((size, y1 - y0, size), mat, tint, skip="-y")


# --- Things on walls ---

def rail(m, a, b, mat="steel", tint=0.7, post=2.4):
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = max(1, round(float(np.linalg.norm(b - a)) / post))
    for y in (0.55, 1.08):
        m.beam(a + UP * y, b + UP * y, 0.07, 0.07, mat, tint, skip="-y+y")
    for i in range(n + 1):
        p = a + (b - a) * i / n
        m.beam(p, p + UP * 1.08, 0.06, 0.06, mat, tint, up=(1, 0, 0), skip="-y+y")


def cooler(m, x, y, z=0.0, w=0.95):
    """An air conditioner on a wall that looks to +Z."""
    with m.at(x, y, z + 0.24):
        m.box((w, 0.62, 0.46), "painted_steel", np.array((1.0, 1.0, 1.0)) * pick(0.75, 1.0), skip="-z")
        m.quad((-w * 0.4, 0.08, 0.245), (w * 0.14, 0.08, 0.245), (w * 0.14, 0.54, 0.245), (-w * 0.4, 0.54, 0.245), "void", 1.0)


def drain(m, x, h, z=0.0, r=0.09, y=0.0, mat=None):
    m.tube([(x, y, z + r + 0.06), (x, h, z + r + 0.06)], r, mat or ("rust" if chance(0.3) else "steel"), pick(0.7, 1.0), 6, caps=False)


def cable(m, a, b, drop=1.2, r=0.05, n=7, lamps=0):
    """Hangs between two points, with lamps on it if wanted."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    at = lambda t: a + (b - a) * t - UP * drop * 4 * t * (1 - t)
    m.tube([at(i / n) for i in range(n + 1)], r, "void", 1.0, 3, caps=False)
    for i in range(lamps):
        with m.at(*(at((i + 0.5) / lamps) - UP * 0.42)):
            m.lathe([(0.10, 0), (0.24, 0.13), (0.10, 0.34)], "lamp_warm" if i % 3 else "neon_pink", 0.75, 6, smooth=False)


def wall(m, w, h, mat, tint, y=0.0):
    """A plain wall that looks to +Z: soot runs down from its top, and the street's light colours its foot."""
    if not m.seen((0, 0, 0), (0, 0, 1)):
        return
    nx, ny = max(1, round(w / 5)), max(1, round(h / 11))
    tint = np.ones(3) * tint
    soot = R.uniform(0.62, 1.0, nx + 1)
    street = np.array((1.0, 0.86, 0.97))

    def color(i, k):
        t = k / ny
        c = tint * (1 - (1 - soot[i]) * t) * (1 - 0.15 * t)
        return c * (street if k == 0 else 1.0)
    for i in range(nx):
        for k in range(ny):
            x0, x1, y0, y1 = -w / 2 + w * i / nx, -w / 2 + w * (i + 1) / nx, y + h * k / ny, y + h * (k + 1) / ny
            m.quad((x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), mat, np.array([color(i, k), color(i + 1, k), color(i + 1, k + 1), color(i, k + 1)]))


def window(m, x, y, w, h, lit, frame="painted_steel"):
    """Stands a little in front of its wall: pane, sill, hood and a bar."""
    glass(m, x - w / 2, x + w / 2, y, y + h, 0.05, lit)
    for q, out in ((y - 0.12, 0.26), (y + h, 0.2)):
        with m.at(x, q, out / 2):
            m.box((w + 0.28, 0.12, out), frame, 0.8, skip="-z")
    for q in (x - w / 2 - 0.07, x + w / 2 + 0.07) + ((x,) if w > 1.2 else ()):
        m.quad((q - 0.05, y, 0.12), (q + 0.05, y, 0.12), (q + 0.05, y + h, 0.12), (q - 0.05, y + h, 0.12), frame, 0.6)


def balcony(m, x, y, w, lit, front, tint):
    """A balcony with what people leave on it."""
    out = 1.35
    glass(m, x - w / 2 + 0.25, x + w * 0.16, y + 0.1, y + 2.25, 0.05, lit)
    glass(m, x + w * 0.22, x + w / 2 - 0.25, y + 0.95, y + 2.25, 0.05, lit)
    with m.at(x, y - 0.16, out / 2):
        m.box((w, 0.16, out), "dark_concrete", 0.9, skip="-z")
    with m.at(x, y, out - 0.05):
        m.box((w, 1.0, 0.08), front, tint, skip="-y")
    for s in (-1, 1):
        with m.at(x + s * (w / 2 - 0.04), y, out / 2):
            m.box((0.08, 1.0, out - 0.1), front, np.multiply(tint, 0.85), skip="-y-z+z")
    what = R.random()
    if what < 0.3:  # Washing on a line.
        q = x - w / 2 + 0.25
        while q < x + w / 2 - 0.7:
            wide = pick(0.4, 0.75)
            tone = one_of([(0.9, 0.5, 0.6), (0.5, 0.75, 0.9), (0.95, 0.9, 0.85), (0.9, 0.75, 0.4), (0.5, 0.5, 0.62)])
            m.quad((q, y + 2.1 - pick(0.6, 0.95), out - 0.2), (q + wide, y + 2.1 - pick(0.6, 0.95), out - 0.2), (q + wide, y + 2.1, out - 0.2), (q, y + 2.1, out - 0.2), "tarp", tone)
            q += wide + pick(0.06, 0.3)
    elif what < 0.5:
        cooler(m, x + w * 0.3, y + 1.9)
    elif what < 0.62:  # Closed in with sheets.
        m.quad((x - w / 2, y + 1.0, out - 0.05), (x + w / 2, y + 1.0, out - 0.05), (x + w / 2, y + 2.75, out - 0.05), (x - w / 2, y + 2.75, out - 0.05), one_of(("corrugated", "tarp")), pick(0.55, 0.9))
    elif what < 0.76:
        with m.at(x, y + 2.55, 0.55):
            m.box((0.5, 0.08, 0.16), one_of(("lamp_warm", "lamp_cold", "neon_pink", "neon_green")), 0.8)


def stair_escape(m, x, y0, y1, w=3.4):
    """An iron stair in zigzags down a wall."""
    n = int((y1 - y0) / 3)
    for k in range(n):
        y, s = y0 + 3 * k, 1 if k % 2 else -1
        with m.at(x, y - 0.1, 0.75):
            m.box((w, 0.1, 1.3), "mesh_steel", 0.9, skip="-z")
        rail(m, (x - w / 2, y, 1.38), (x + w / 2, y, 1.38), "rust", 0.8, 1.7)
        if k + 1 < n:
            a, b = vec(x - s * w * 0.4, y, 1.0), vec(x + s * w * 0.4, y + 3, 1.0)
            for z in (-0.3, 0.3):
                m.beam(a + (0, 0, z), b + (0, 0, z), 0.07, 0.26, "rust", 0.8, skip="-y+y")
            m.beam(a, b, 0.55, 0.06, "mesh_steel", 0.8, skip="-y+y")


# --- Roofs ---

def rim(m, w, h, d, mat, tint, high=1.0, thick=0.3):
    """A flat roof at h behind a low wall."""
    x, z, a, b = w / 2, d / 2, w / 2 - thick, d / 2 - thick
    for side in range(4):
        wide, away, inner = (x, z, a) if side % 2 == 0 else (z, x, b)
        with m.at(ry=90 * side), m.at(0, h, away):
            m.quad((-wide, 0, 0), (wide, 0, 0), (wide, high, 0), (-wide, high, 0), mat, tint)
            m.quad((-wide, high, 0), (wide, high, 0), (inner, high, -thick), (-inner, high, -thick), mat, np.multiply(tint, 1.05))
            m.quad((inner, 0, -thick), (-inner, 0, -thick), (-inner, high, -thick), (inner, high, -thick), mat, np.multiply(tint, 0.75))
    m.quad((-a, h, b), (a, h, b), (a, h, -b), (-a, h, -b), "roof_felt", 0.9)


def tank(m, r=1.5, h=2.8, legs=2.4):
    for a in range(4):
        with m.at(ry=45 + 90 * a):
            m.beam((0, 0, r * 0.95), (0, legs, r * 0.75), 0.16, 0.16, "steel", 0.7, skip="-y+y")
    m.lathe([(r, legs), (r, legs + h), (0.15, legs + h + 0.7)], one_of(("rust", "corrugated", "painted_steel")), pick(0.75, 1), 12, caps=False)
    m.lathe([(r + 0.05, legs + h * 0.45), (r + 0.05, legs + h * 0.52)], "steel", 0.6, 12, caps=False)


def mast(m, h, beacon=True):
    m.beam((0, 0, 0), (0, h, 0), 0.2, 0.2, "steel", 0.7, skip="-y")
    for k in (0.55, 0.7, 0.85):
        m.beam((-h * 0.10, h * k, 0), (h * 0.10, h * k, 0), 0.08, 0.08, "steel", 0.7)
    if beacon:
        with m.at(0, h, 0):
            m.box((0.45, 0.45, 0.45), "glow_red", 1.0, skip="-y")


def dish(m, r=1.1):
    m.beam((0, 0, 0), (0, 1.3, 0), 0.15, 0.15, "steel", 0.7, skip="-y")
    with m.at(0, 1.5, 0, ry=pick(-60, 60)), m.at(basis=turn((1, 0, 0), 50)):
        m.lathe([(0.1, 0), (r * 0.7, 0.14), (r, 0.4)], "painted_steel", 1.0, 10, caps=False)
        m.lathe([(r, 0.4), (r * 0.7, 0.18), (0.01, 0.05)], "painted_steel", 0.8, 10, caps=False)


def hut(m, w, d, h=2.9):
    """The top of a staircase, with a door and a lamp over it."""
    for side in range(4):
        wide, away = (w, d / 2) if side % 2 == 0 else (d, w / 2)
        with m.at(ry=90 * side), m.at(0, 0, away):
            m.quad((-wide / 2, 0, 0), (wide / 2, 0, 0), (wide / 2, h, 0), (-wide / 2, h, 0), "dark_plaster", 0.9)
    with m.at(0, h, 0):
        m.box((w + 0.3, 0.18, d + 0.3), "dark_concrete", 0.8)
    m.quad((-0.5, 0, d / 2 + 0.03), (0.5, 0, d / 2 + 0.03), (0.5, 2.1, d / 2 + 0.03), (-0.5, 2.1, d / 2 + 0.03), "shutter", 0.7)
    with m.at(0, 2.3, d / 2 + 0.1):
        m.box((0.5, 0.14, 0.2), one_of(("lamp_warm", "lamp_cold", "neon_green")), 0.9, skip="-z")


def shack(m, w, d):
    """Somebody lives up here: sheets for walls, a tilted roof and a lit window."""
    h = pick(2.3, 2.8)
    with m.at():
        m.box((w, h, d), "corrugated", pick(0.6, 0.9), skip="-y+y")
    m.quad((-w / 2 - 0.3, h, d / 2 + 0.5), (w / 2 + 0.3, h, d / 2 + 0.5), (w / 2 + 0.3, h + 0.7, -d / 2 - 0.3), (-w / 2 - 0.3, h + 0.7, -d / 2 - 0.3), one_of(("tarp", "corrugated")), one_of([(0.9, 0.5, 0.45), (0.5, 0.7, 0.9), (0.8, 0.8, 0.8)]))
    m.quad((-w / 2 - 0.3, h - 0.25, d / 2 + 0.5), (w / 2 + 0.3, h - 0.25, d / 2 + 0.5), (w / 2 + 0.3, h, d / 2 + 0.5), (-w / 2 - 0.3, h, d / 2 + 0.5), "steel", 0.6)
    with m.at(0, 0, d / 2):
        window(m, -w * 0.2, 0.9, w * 0.3, 1.0, 0.9)


def vents(m, w, d):
    """Machines in a row, with a duct that goes along them."""
    n = max(1, int(w / 1.9))
    for i in range(n):
        with m.at(-w / 2 + (i + 0.5) * w / n, 0.25, 0):
            m.box((1.5, 1.3, 1.4), "painted_steel", pick(0.75, 1.0), skip="-y")
            m.lathe([(0.55, 1.3), (0.55, 1.5)], "void", 1.0, 10)
            m.quad((-0.6, 0.2, 0.72), (0.6, 0.2, 0.72), (0.6, 1.1, 0.72), (-0.6, 1.1, 0.72), "shutter", 0.5)
    with m.at(0, 0.6, -1.3):
        m.box((w, 0.7, 0.8), "steel", 0.8, skip="-y")


def clutter(m, w, d, h, busy=0.75):
    """Fills a roof at h: a grid of places, each with something or nothing."""
    nx, nz = max(1, int((w - 1.5) / 4.6)), max(1, int((d - 1.5) / 4.6))
    a, b = (w - 1.5) / nx, (d - 1.5) / nz
    hut_at = (int(R.integers(nx)), int(R.integers(nz)))
    for i in range(nx):
        for k in range(nz):
            with m.at(-w / 2 + 0.75 + a * (i + 0.5), h, -d / 2 + 0.75 + b * (k + 0.5)):
                if (i, k) == hut_at:
                    hut(m, min(a - 0.8, 3.4), min(b - 0.8, 3.4))
                elif chance(busy):
                    what = R.random()
                    if what < 0.24:
                        tank(m, pick(1.0, 1.6), pick(1.8, 3.0), pick(1.2, 3.0))
                    elif what < 0.52:
                        vents(m, a - 0.7, b)
                    elif what < 0.64:
                        dish(m, pick(0.8, 1.5))
                    elif what < 0.80:
                        shack(m, a - 0.9, b - 1.3)
                    elif what < 0.9:
                        mast(m, pick(5, 10), chance(0.5))
                    else:
                        for q in range(3):
                            m.tube([(-a * 0.4 + q * 0.6, 0, 0), (-a * 0.4 + q * 0.6, pick(1.0, 1.8), 0), (-a * 0.4 + q * 0.6, 1.9, 0.5)], 0.17, "steel", 0.8, 6)
    for z in (-d * 0.5 + 0.5, d * 0.5 - 0.6):
        m.tube([(-w / 2 + 0.4, h + 0.3, z), (w / 2 - 0.4, h + 0.3, z)], 0.11, "rust" if chance(0.4) else "painted_steel", 0.9, 5, caps=False)


# --- Near houses. Each wall looks to +Z and stands on the middle of its foot ---

def homes(m, w, h, mat, tint, lit, foot=4.2, sparse=False):
    """Flats: every bay repeats the same thing on every floor, as houses do."""
    wall(m, w, h, mat, tint)
    if not m.seen((0, 0, 0), (0, 0, 1)):
        return
    n = max(1, int((w - 0.6) / 3.3))
    bay = (w - 0.6) / n
    floors = int((h - foot - 0.4) / 3)
    fronts = [one_of(("mesh_steel", "corrugated", mat, "dark_concrete", "painted_steel")) for _ in range(2)]
    last = ""
    for i in range(n):
        x = -w / 2 + 0.3 + bay * (i + 0.5)
        kind = one_of(("blank", "blank", "window", "pipes")) if sparse else one_of([k for k in ("balcony", "balcony", "balcony", "window", "window", "stair", "pipes") if k != last or k == "balcony"])
        last = kind
        front, tone = one_of(fronts), pick(0.7, 1.0)
        if kind == "stair":  # One lit staircase through all floors.
            tone = "lamp_warm" if chance(0.5) else "lamp_cold"
            for k in range(floors):
                glass(m, x - 0.8, x + 0.8, foot + 3 * k, foot + 3 * k + 2.9, 0.05, 0.85, tone)
            for k in range(floors * 2):
                with m.at(x, foot + 1.5 * k, 0.1):
                    m.box((1.8, 0.35, 0.16), "dark_concrete", 0.8, skip="-z")
            for s in (-0.85, 0.85):
                with m.at(x + s, foot, 0.1):
                    m.box((0.14, floors * 3 - 0.5, 0.24), "painted_steel", 0.6, skip="-z-y")
            continue
        if kind == "pipes":
            q = x - bay * 0.35
            while q < x + bay * 0.3:
                r = pick(0.06, 0.2)
                drain(m, q, h - pick(0, 5), 0.0, r, foot)
                q += 2 * r + pick(0.08, 0.5)
        for k in range(floors):
            y = foot + 3 * k
            if kind == "balcony":
                balcony(m, x, y, bay - 0.35, lit, front, tone)
            elif kind == "window":
                window(m, x, y + 0.85, min(1.7, bay - 1.2), 1.45, lit)
                if chance(0.5):
                    cooler(m, x + one_of((-0.5, 0.4)), y + 0.02)
            elif chance(0.14):
                window(m, x + bay * 0.2, y + 1.0, 0.7, 1.1, lit)
            elif chance(0.1):
                cooler(m, x + bay * 0.2, y + 1.4)
        if kind != "pipes" and chance(0.5):
            drain(m, x + bay * 0.5, h, 0.0, pick(0.05, 0.1), foot)


def offices(m, w, h, mat, tint, lit, foot=4.2, fins=True):
    """Long windows that lie back between bands of plate."""
    if not m.seen((0, 0, 0), (0, 0, 1)):
        return
    pier, floor, deep = 0.7, 3.6, 0.5
    tint = np.ones(3) * tint
    a = w / 2 - pier
    n = max(1, round(2 * a / 2.9))
    floors = int((h - foot - 0.8) / floor)
    m.quad((-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, foot, 0), (-w / 2, foot, 0), mat, tint * 0.9)
    top = foot + floors * floor
    for s in (-1, 1):
        x0, x1 = (-w / 2, -a) if s < 0 else (a, w / 2)
        m.quad((x0, foot, 0), (x1, foot, 0), (x1, top, 0), (x0, top, 0), mat, tint * 0.9)
        m.quad((s * a, foot, -deep), (s * a, foot, 0), (s * a, top, 0), (s * a, top, -deep), mat, tint * 0.6, flip=s < 0)
    for k in range(floors):
        y = foot + k * floor
        busy = lit if chance(0.6) else 0.9 if chance(0.3) else 0.05
        tone = "lamp_cold" if chance(0.75) else "lamp_warm"
        shade = tint * pick(0.85, 1.0)
        m.quad((-a, y, 0), (a, y, 0), (a, y + 1.2, 0), (-a, y + 1.2, 0), mat, shade)
        m.quad((-a, y + 1.2, 0), (a, y + 1.2, 0), (a, y + 1.2, -deep), (-a, y + 1.2, -deep), mat, shade)
        for i in range(n):
            glass(m, -a + 2 * a * i / n + 0.06, -a + 2 * a * (i + 1) / n - 0.06, y + 1.2, y + floor, -deep, busy, tone)
    m.quad((-w / 2, top, 0), (w / 2, top, 0), (w / 2, h, 0), (-w / 2, h, 0), mat, tint * 0.8)
    if fins:
        for i in range(0, n + 1, 2):
            with m.at(min(max(-a + 2 * a * i / n, -a), a), foot, 0.02):
                m.box((0.22, top - foot, 0.9), "steel", 0.75, skip="-y-z")
    else:
        for i in range(1, n):
            m.quad((-a + 2 * a * i / n - 0.06, foot, -deep + 0.04), (-a + 2 * a * i / n + 0.06, foot, -deep + 0.04), (-a + 2 * a * i / n + 0.06, top, -deep + 0.04), (-a + 2 * a * i / n - 0.06, top, -deep + 0.04), "painted_steel", 0.6)


def works(m, w, h, mat, tint, lit, foot=4.2):
    """A workshop: sheets, louvres, ducts, big pipes and an iron stair."""
    wall(m, w, h, mat, tint)
    if not m.seen((0, 0, 0), (0, 0, 1)):
        return
    x = -w / 2 + 0.5
    while x < w / 2 - 2.5:
        wide = min(pick(3.2, 6.5), w / 2 - 0.5 - x)
        q, kind = x + wide / 2, one_of(("louvre", "panes", "stair", "ducts", "pipes", "shutters"))
        if kind == "louvre":
            for y in np.arange(foot, h - 3.4, 5.5):
                with m.at(q, y, 0.1):
                    m.box((wide - 0.7, 3.2, 0.2), "painted_steel", 0.6, skip="-z")
                    m.quad((-wide / 2 + 0.55, 0.2, 0.12), (wide / 2 - 0.55, 0.2, 0.12), (wide / 2 - 0.55, 3.0, 0.12), (-wide / 2 + 0.55, 3.0, 0.12), "shutter", 0.55)
        elif kind == "panes":  # Tall windows of many small panes.
            for y in np.arange(foot, h - 4.5, 6.0):
                n = max(2, round(wide / 1.3))
                on = 0.85 if chance(lit * 1.3) else 0.05
                for i in range(n):
                    for k in range(3):
                        a = x + 0.4 + (wide - 0.8) * i / n
                        glass(m, a + 0.05, a + (wide - 0.8) / n - 0.05, y + 1.4 * k + 0.05, y + 1.4 * k + 1.35, 0.05, on, "lamp_warm")
                with m.at(q, y - 0.2, 0.12):
                    m.box((wide - 0.5, 0.2, 0.3), "dark_concrete", 0.8, skip="-z")
        elif kind == "stair" and h - foot > 9:
            stair_escape(m, q, foot, h - 1, min(wide, 3.8))
            for y in np.arange(foot + 0.1, h - 3, 3):
                glass(m, q - 0.5, q + 0.5, y, y + 2.1, 0.04, 0.3)
        elif kind == "ducts":
            s = min(1.3, wide * 0.35)
            with m.at(q, foot, s / 2 + 0.15):
                m.box((s, h - foot + 1.5, s), "steel", 0.8, skip="-z")
            for y in np.arange(foot + 1.5, h, 3.2):
                with m.at(q, y, s / 2 + 0.1):
                    m.box((s + 0.2, 0.18, s + 0.2), "painted_steel", 0.7, skip="-z")
        elif kind == "pipes":
            a = x + 0.5
            while a < x + wide - 0.6:
                r = pick(0.12, 0.34)
                drain(m, a + r, h - pick(0, h * 0.3), 0.1, r, foot)
                a += 2 * r + pick(0.1, 0.4)
        else:
            for y in np.arange(foot, h - 3.2, 4.2):
                m.quad((x + 0.5, y, 0.05), (x + wide - 0.5, y, 0.05), (x + wide - 0.5, y + 2.6, 0.05), (x + 0.5, y + 2.6, 0.05), "shutter", pick(0.6, 0.95))
                with m.at(q, y + 2.6, 0.3):
                    m.box((wide - 0.6, 0.12, 0.6), "painted_steel", 0.7, skip="-z")
        x += wide
    y = foot + pick(3, 6)
    if y < h - 2:
        m.tube([(-w / 2, y, 0.55), (w / 2, y, 0.55)], 0.26, "rust", 0.9, 7, caps=False)


def shops(m, w, foot=4.2):
    """The ground floor: shutters, open fronts, awnings and a row of signs over them."""
    n = max(1, round(w / 4.6))
    for i in range(n):
        a, b = -w / 2 + w * i / n + 0.25, -w / 2 + w * (i + 1) / n - 0.25
        x = (a + b) / 2
        if chance(0.55):
            m.quad((a, 0.1, 0.05), (b, 0.1, 0.05), (b, 2.7, 0.05), (a, 2.7, 0.05), one_of(("lamp_warm", "lamp_cold", "neon_pink", "neon_cyan")), 0.55)
        else:
            m.quad((a, 0, 0.05), (b, 0, 0.05), (b, 2.7, 0.05), (a, 2.7, 0.05), "shutter", pick(0.6, 0.95))
        picture(m, x, 3.35, min(b - a, 4.2), 1.0, "sign_wide", 0.16)
        m.quad((a, 2.35, 1.5), (b, 2.35, 1.5), (b, 2.78, 0.06), (a, 2.78, 0.06), "tarp", one_of([(0.95, 0.4, 0.5), (0.4, 0.75, 0.85), (0.95, 0.75, 0.35), (0.8, 0.8, 0.8)]))


def pool(m, w, far, tone):
    """Light from the shops that lies on the street in front of them."""
    m.face([(-w / 2, 0.06, 0.1), (-w / 2, 0.06, far), (w / 2, 0.06, far), (w / 2, 0.06, 0.1)], "street_glow", tone, uvs=[(0.02, 0.86), (0.02, 0), (0.98, 0), (0.98, 0.86)])


def van(m, x, z, ry, tone):
    with m.at(x, STREET, z, ry=ry):
        with m.at(0, 0.45, 0):
            m.box((1.95, 1.75, 3.3), "metal_panels", tone, skip="-y")
        with m.at(0, 0.45, 2.3):
            m.box((1.9, 0.75, 1.4), "metal_panels", tone, skip="-y-z")
        m.quad((-0.9, 1.2, 2.95), (0.9, 1.2, 2.95), (0.85, 2.1, 1.75), (-0.85, 2.1, 1.75), "window_dark")
        for s in (-1, 1):
            m.face([(s * 0.95, 1.2, 1.65), (s * 0.95, 1.2, 2.95), (s * 0.85, 2.1, 1.75)], "metal_panels", tone, flip=s > 0)
            with m.at(s * 0.68, 0.72, 3.02):
                m.box((0.4, 0.2, 0.05), "lamp_cold", 0.5)
            with m.at(s * 0.75, 0.8, -1.67):
                m.box((0.3, 0.3, 0.05), "neon_pink", 0.6)
            for q in (-1.1, 2.1):
                with m.at(s * 0.85, 0.36, q):
                    m.beam((-0.14, 0, 0), (0.14, 0, 0), 0.68, 0.68, "void", bevel=0.18)


def stall(m, x, z, ry):
    """A kitchen or a shop on the street: a counter, a roof of cloth and a lamp."""
    w, tone = pick(2.4, 3.6), one_of([(0.95, 0.4, 0.5), (0.4, 0.75, 0.85), (0.95, 0.75, 0.35), (0.6, 0.85, 0.6)])
    with m.at(x, STREET, z, ry=ry):
        m.box((w, 1.0, 1.1), one_of(("corrugated", "painted_steel")), 0.9, skip="-y")
        for s in (-1, 1):
            for q in (-0.9, 0.7):
                m.beam((s * w / 2, 0, q), (s * w / 2, 2.4, q), 0.07, 0.07, "steel", 0.7, skip="-y+y")
        m.quad((-w / 2 - 0.2, 2.2, 1.2), (w / 2 + 0.2, 2.2, 1.2), (w / 2 + 0.2, 2.7, 0), (-w / 2 - 0.2, 2.7, 0), "tarp", tone)
        m.quad((-w / 2 - 0.2, 2.7, 0), (w / 2 + 0.2, 2.7, 0), (w / 2 + 0.2, 2.25, -1.2), (-w / 2 - 0.2, 2.25, -1.2), "tarp", np.multiply(tone, 0.8))
        m.quad((-w / 2, 1.02, 0.5), (w / 2, 1.02, 0.5), (w / 2, 1.02, -0.5), (-w / 2, 1.02, -0.5), one_of(("lamp_warm", "lamp_warm", "neon_green")), 0.4)
        picture(m, 0, 0.55, min(w - 0.3, 2.6), 0.65, "sign_wide", 0.57, 0.8)
        with m.at(0, 0.06, 0):
            m.face([(-2.6, 0, -2.6), (-2.6, 0, 2.6), (2.6, 0, 2.6), (2.6, 0, -2.6)], "street_glow", (0.7, 0.4, 0.2), uvs=[(0, 0.6), (0, 0.6), (1, 0.6), (1, 0.6)])


def along(m, ry, front, start, end, stalls):
    """What stands on a street: vans and stalls by the houses, lamps, and stripes on the road."""
    with m.at(ry=ry), m.at(0, 0, -front):
        x = start + 3
        while x < end - 4:
            if chance(stalls):
                stall(m, x, pick(2.6, 3.4), pick(-8, 8))
                x += pick(4.5, 8)
            elif chance(0.6):
                van(m, x, pick(3.4, 4.0), 90 + one_of((0, 180)) + pick(-3, 3), one_of([(0.85, 0.85, 0.9), (0.9, 0.5, 0.45), (0.45, 0.65, 0.75), (0.85, 0.7, 0.35), (0.35, 0.36, 0.42)]))
                x += pick(6, 11)
            else:
                for _ in range(3):
                    with m.at(x + pick(-1, 1), STREET, pick(1.8, 3), ry=pick(0, 90)):
                        m.box((pick(0.6, 1.1), pick(0.5, 1.2), pick(0.6, 1)), one_of(("corrugated", "painted_steel", "tarp")), pick(0.6, 0.95), skip="-y")
                x += pick(4, 7)
        for x in np.arange(start + 2, end - 2, 5.0):
            m.quad((x, STREET + 0.02, 6.9), (x + 2.4, STREET + 0.02, 6.9), (x + 2.4, STREET + 0.02, 6.7), (x, STREET + 0.02, 6.7), "panel_concrete", 1.0)


STYLES = {"homes": (homes, ("wall_tiles", "dark_plaster", "panel_concrete", "dark_concrete")), "offices": (offices, ("metal_panels", "panel_concrete", "metal_panels")),
          "works": (works, ("corrugated", "dark_plaster", "metal_panels", "dark_concrete"))}
TONES = [(1.0, 0.92, 0.95), (0.85, 0.95, 1.0), (1.0, 0.95, 0.82), (0.82, 0.88, 0.92), (0.95, 0.85, 0.9), (0.85, 0.95, 0.88)]


def house(m, w, h, d, style, lit=0.3, foot=0.0, top=True):
    """A near house. Its front looks to +Z. foot: how far down it goes below the street."""
    make, mats = STYLES[style]
    mat, tint = one_of(mats), np.array(one_of(TONES)) * pick(0.75, 1.0)
    for side in range(4):
        wide, away = (w, d / 2) if side % 2 == 0 else (d, w / 2)
        with m.at(ry=90 * side), m.at(0, 0, away):
            if not m.seen((0, 0, 0), (0, 0, 1)):
                continue
            if side == 0:
                make(m, wide, h, mat, tint, lit)
                if foot == 0:
                    shops(m, wide)
                    pool(m, wide + 1, 8.0, one_of([(0.9, 0.3, 0.55), (0.9, 0.5, 0.25), (0.25, 0.6, 0.8), (0.85, 0.55, 0.35)]))
            elif style == "offices":
                offices(m, wide, h, mat, tint, lit, fins=False)
            else:
                homes(m, wide, h, mat, tint * 0.9, lit, sparse=True)
            if foot:
                with m.at(0, foot, 0):
                    m.quad((-wide / 2, 0, 0), (wide / 2, 0, 0), (wide / 2, -foot, 0), (-wide / 2, -foot, 0), one_of(FACADES), 0.95)
    rim(m, w, h, d, mat, tint * 0.9)
    if top:
        clutter(m, w, d, h)
    return mat


def row(m, ry, start, end, front, make):
    """Houses beside each other along one side. make(m, x, w) builds the one at x with its
    front at z 0, where x runs along the side, and says how wide the alley after it is."""
    with m.at(ry=ry), m.at(0, 0, -front):
        x = start
        while x < end - 6:
            w = pick(8, 15)
            if end - (x + w) < 8:
                w = end - x
            x += w + make(m, x + w / 2, w)


# --- West: homes, and the Hive ---

def west(m):
    count = [0]
    heights = [26, 17, 33, 20, 15, 29, 22, 38, 16, 24, 31, 18, 27, 20, 35, 23, 17, 30]

    def make(m, x, w):
        i = count[0]
        count[0] += 1
        h, d, back = heights[i % len(heights)] + pick(-1.5, 1.5), pick(12, 16), pick(0, 1.6)
        with m.at(x, 0, -d / 2 - back):
            house(m, w, h, d, "homes" if i % 5 else "works", 0.36)
            with m.at(0, 0, d / 2):
                if h > 21:
                    blade(m, -w / 2 + 0.6, h - pick(11, 15), pick(9, 12), 1.5)
                if i % 3 == 0:
                    blade(m, w / 2 - 0.7, 6, 7, 1.5)
                if i % 4 == 1:
                    board(m, 0, h + 1, min(w - 1, 10), min(w - 1, 10) / 4, "sign_wide", 1.6)
                elif i % 4 == 3:
                    board(m, pick(-1, 1), h + 1, 4.6, 4.6, "sign_square", 2.0)
        # Cables and lamps over the street, to posts along the wall.
        if i % 2:
            cable(m, (x, pick(9, 12), 0), (x + pick(-5, 5), 10.6, 7.2), 1.4, 0.05, 7, 5)
        cable(m, (x - w / 2, pick(11, 15), 0.5), (x + w / 2 + 2, pick(11, 15), 0.5), pick(0.5, 1.2))
        return pick(1.4, 2.6) if i % 3 == 2 else 0.0
    row(m, 90, -104, 104, 43.5, make)
    for z in range(-96, 97, 24):  # Posts that the cables hang on.
        m.beam((-35.6, STREET, z), (-35.6, 11.5, z), 0.24, 0.24, "steel", 0.7, skip="-y")
        m.beam((-35.6, 10.6, z), (-35.6, 10.6, z + 24), 0.10, 0.10, "void", skip="-y+y")
    along(m, 90, 43.5, -100, 100, 0.55)
    hive(m, -240, 8)


def hive(m, x, z):
    """A block like a wall, with a round hole that glows."""
    w, h, d, r, mid = 156.0, 204.0, 44.0, 40.0, 122.0
    with m.at(x, 0, z, ry=90):
        corner = [math.atan2(y - mid, q) % (2 * math.pi) for q in (-w / 2, w / 2) for y in (0, h)]
        ring = sorted(set([2 * math.pi * i / 40 for i in range(40)] + corner))

        def edge(t):
            c, s = math.cos(t), math.sin(t)
            k = min(w / 2 / abs(c) if abs(c) > 1e-9 else 1e9, ((h - mid) if s > 0 else mid) / abs(s) if abs(s) > 1e-9 else 1e9)
            return vec(c * k, mid + s * k, d / 2)
        for a, b in zip(ring, ring[1:] + ring[:1]):
            p, q = vec(r * math.cos(a), mid + r * math.sin(a), d / 2), vec(r * math.cos(b), mid + r * math.sin(b), d / 2)
            m.face([p, edge(a), edge(b), q], "facade_c", (0.86, 1.0, 0.92))
            back = vec(0, 0, -d)
            m.face([p, q, q + back, p + back], "metal_panels", (0.5, 0.85, 0.65))
            for k in range(3):  # Rings of light inside the hole.
                out, z0 = 0.985, d / 2 - 3 - 14 * k
                c = lambda v: vec(v[0] * out, mid + (v[1] - mid) * out, z0)
                m.face([c(p), c(q), c(q) - (0, 0, 1.6), c(p) - (0, 0, 1.6)], "neon_green", 0.85 - 0.2 * k)
        m.tube([(1.02 * r * math.cos(t), mid + 1.02 * r * math.sin(t), d / 2 + 0.6) for t in np.linspace(0, 2 * math.pi, 41)], 1.1, "neon_green", 0.95, 6, caps=False)
        for s in (-1, 1):
            with m.at(ry=90 * s), m.at(0, 0, w / 2):
                m.quad((-d / 2, 0, 0), (d / 2, 0, 0), (d / 2, h, 0), (-d / 2, h, 0), "facade_c", 0.85)
        # Steps beside it, and houses piled on its roof.
        for s in (-1, 1):
            for k, high in enumerate((150.0, 60.0)):  # Low enough for the lanes over them.
                wide = 16.0
                with m.at(s * (w / 2 + wide * (k + 0.5)), 0, 2.0 * (k % 2)):
                    skin(m, wide, high, d * 0.9, one_of(FACADES), (0.88, 1.0, 0.92))
                    band(m, wide, d * 0.9, high - 1.4, 0.8, "neon_green", 0.6)
        for i in range(9):
            a, high = w / 9, pick(6, 26)
            with m.at(-w / 2 + a * (i + 0.5), h, 0):
                skin(m, a - 1, high, d * pick(0.5, 0.9), one_of(FACADES), 0.9)
                if i % 3 == 1:
                    with m.at(0, high, 0):
                        mast(m, 30)
        for x0 in (-62, 62):
            picture(m, x0, 168, 13, 52, "sign_tall", d / 2 + 0.5)
        picture(m, 0, 48, 58, 32.6, "screen", d / 2 + 0.5, 0.8)
        edges(m, w, d, 120, h, "neon_green", 0.9, 0.6)


# --- East: the chasm with the monorail, and the Needle ---

def east(m):
    x0, x1 = DROP_X
    z0, z1 = DROP_Z
    # The bottom, the two ends and the far side of the chasm, a little behind the fronts of
    # the houses, for the alleys between them. Its near side can never be seen.
    x1 += 4
    for z in np.arange(z0, z1, 40):
        m.quad((x0, DEEP, z + 40), (x1, DEEP, z + 40), (x1, DEEP, z), (x0, DEEP, z), "asphalt", 0.8)
        m.quad((x1, DEEP, z), (x1, DEEP, z + 40), (x1, STREET, z + 40), (x1, STREET, z), "facade_c", 0.8)
    for z, way in ((z0, 0), (z1, 180)):
        with m.at((x0 + x1) / 2, DEEP, z, ry=way):
            a = (x1 - x0) / 2
            m.quad((-a, 0, 0), (a, 0, 0), (a, -DEEP + STREET, 0), (-a, -DEEP + STREET, 0), "facade_a", 0.9)
            picture(m, 0, 34, 20, 5, "sign_wide", 0.3)
    x1 = DROP_X[1]
    # Lanes of light on its floor, and air that glows.
    for x in (43.0, 46.5, 53.0, 56.5):
        strip(m, (x, DEEP + 0.5, z0 + 2), (x, DEEP + 0.5, z1 - 2), "neon_amber" if x < 50 else "neon_white", 0.5, 0.75)
    for y, tone in ((-36, (0.55, 0.16, 0.42)), (-22, (0.30, 0.12, 0.40))):
        flat = [(0.5, 0.45)] * 4
        m.face([(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)], "street_glow", tone, uvs=flat)
    rail(m, (x0 - 0.3, STREET, z0), (x0 - 0.3, STREET, z1), post=5)
    for z in range(-132, 133, 24):
        lamp_post(m, x0 - 1.0, z)
    monorail(m)
    count = [0]
    heights = [34, 22, 29, 18, 40, 25, 20, 36, 27, 19, 31, 24, 38, 21, 28]

    def make(m, x, w):
        i = count[0]
        count[0] += 1
        h, d, back = heights[i % len(heights)] + pick(-1.5, 1.5), pick(14, 18), pick(0, 1.2)
        with m.at(x, 0, -d / 2 - back):
            house(m, w, h, d, ("offices", "homes", "works")[i % 3], 0.34, foot=DEEP)
            with m.at(0, 0, d / 2):
                if i % 3 == 1:
                    blade(m, w / 2 - 0.8, h - 14, 11, 1.5)
                if i % 4 == 2:
                    board(m, 0, h + 1, w - 2, (w - 2) * 9 / 16, "screen", 1.4, 0.85)
                elif i % 4 == 0:
                    board(m, 0, h + 1, w - 2, (w - 2) / 4, "sign_wide", 1.5)
                # Down in the chasm: ledges with shops, and signs over the street below.
                for y in (-11, -24, -37):
                    with m.at(0, y, 1.1):
                        m.box((w, 0.4, 2.2), "dark_concrete", 0.8, skip="-z")
                    rail(m, (-w / 2, y + 0.4, 2.1), (w / 2, y + 0.4, 2.1), post=4)
                    with m.at(0, y + 0.4, 0.05):
                        shops(m, w)
                if i % 2:
                    blade(m, -w / 2 + 1, -20, 12, 2.3)
        return pick(1.5, 3) if i % 4 == 3 else 0.0
    row(m, -90, -132, 132, 62.5, make)
    for z, y in ((-92, 1.0), (-38, -7.0), (14, 1.0), (47, -15.0), (98, -4.0)):
        skywalk(m, (x0, y, z), (x1 + 0.6, y, z))
    needle(m, 226, -22)


def monorail(m):
    """A beam for trains along the chasm, on posts that come up from below."""
    for s in (-1, 1):
        m.beam((RAIL_X + s * 1.9, RAIL_Y - 1.0, -430), (RAIL_X + s * 1.9, RAIL_Y - 1.0, 430), 1.1, 1.7, "panel_concrete", 0.85)
        strip(m, (RAIL_X + s * 2.5, RAIL_Y - 0.9, -430), (RAIL_X + s * 2.5, RAIL_Y - 0.9, 430), "neon_cyan", 0.14, 0.6)
    for z in range(-416, 417, 32):
        foot = DEEP if DROP_Z[0] < z < DROP_Z[1] else STREET
        m.beam((RAIL_X, foot, z), (RAIL_X, RAIL_Y - 2.6, z), 2.0, 1.5, "dark_concrete", 0.9, skip="-y")
        with m.at(RAIL_X, RAIL_Y - 2.8, z):
            m.box((6.4, 1.0, 1.8), "dark_concrete", 0.95)
        with m.at(RAIL_X, RAIL_Y - 3.0, z):
            m.box((1.0, 0.18, 1.0), "lamp_cold", 0.7)


def skywalk(m, a, b, w=3.2):
    """A covered bridge over the chasm, lit from inside."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    long, mid = float(np.linalg.norm(b - a)), (a + b) / 2
    with m.at(*mid, ry=math.degrees(math.atan2(-(b - a)[2], (b - a)[0]))):
        m.box((long, 0.4, w), "dark_concrete", 0.9)
        with m.at(0, 2.9, 0):
            m.box((long, 0.25, w + 0.5), "corrugated", 0.8)
        n = round(long / 3)
        for s in (-1, 1):
            with m.at(0, 0.4, s * w / 2):
                for i in range(n):
                    x = -long / 2 + long * (i + 0.5) / n
                    m.quad((x - 1.4, 0.9, 0), (x + 1.4, 0.9, 0), (x + 1.4, 2.4, 0), (x - 1.4, 2.4, 0), "lamp_warm" if i % 3 else "neon_pink", 0.4, flip=s < 0)
                    m.beam((x - 1.5, 0, 0), (x - 1.5, 2.5, 0), 0.16, 0.16, "steel", 0.7, skip="-y+y")
                m.quad((-long / 2, 0, 0), (long / 2, 0, 0), (long / 2, 0.9, 0), (-long / 2, 0.9, 0), "corrugated", 0.8, flip=s < 0)


def lamp_post(m, x, z, y=STREET, h=6.5, mat="lamp_cold"):
    with m.at(x, y, z):
        m.beam((0, 0, 0), (0, h, 0), 0.16, 0.16, "painted_steel", 0.6, skip="-y")
        with m.at(0, h, 0):
            m.box((1.5, 0.14, 0.3), "painted_steel", 0.6)
            m.quad((-0.7, -0.02, -0.12), (0.7, -0.02, -0.12), (0.7, -0.02, 0.12), (-0.7, -0.02, 0.12), mat, 0.9)


def needle(m, x, z):
    """A thin tower with a ring of rooms high up."""
    with m.at(x, 0, z):
        m.lathe([(30, 0), (30, 26), (22, 34), (15, 90), (10.5, 150), (9.5, 196)], "facade_b", (0.92, 0.88, 1.0), 20, caps=False)
        m.lathe([(9.5, 196), (27, 208), (31, 214), (31, 221), (24, 228), (9, 236)], "metal_panels", (0.75, 0.7, 0.95), 28, caps=False)
        m.lathe([(31.3, 215), (31.3, 219.5)], "neon_violet", 0.95, 28, caps=False)
        m.lathe([(22, 204.2), (23.5, 205.3)], "neon_white", 0.8, 28, caps=False)
        m.lathe([(9, 236), (7, 262), (2.2, 270), (1.4, 330), (0.1, 345)], "metal_panels", (0.8, 0.75, 1.0), 12, caps=False)
        for y, r in ((60, 19.6), (96, 15.2), (132, 12.4), (168, 10.6), (246, 8.9), (258, 7.9)):
            m.lathe([(r, y), (r, y + 1.5)], "neon_violet", 0.85, 20, caps=False)
        for a in range(0, 360, 60):  # Lines that climb it.
            with m.at(ry=a):
                for (r0, y0), (r1, y1) in (((30.5, 2), (30.5, 26)), ((22.4, 34), (15.4, 90)), ((15.4, 90), (10.9, 150)), ((10.9, 150), (9.9, 196))):
                    m.beam((0, y0, r0), (0, y1, r1), 0.9, 0.9, "neon_violet" if a % 120 else "neon_white", 0.7, up=(0, 0, 1))
        with m.at(0, 345, 0):
            m.box((1.6, 1.6, 1.6), "glow_red")


# --- North: offices beside an avenue, and the Crown ---

def north(m):
    def make(m, x, w):
        i = count[0]
        count[0] += 1
        h, d = heights[i % len(heights)], pick(15, 19)
        with m.at(x, 0, -d / 2 - pick(0, 1)):
            house(m, w, h, d, "offices" if i % 4 != 2 else "works", 0.4)
            band(m, w, d, h + 0.2, 0.3, one_of(("neon_cyan", "neon_violet", "neon_white")), 0.7, 0.05)
            if h > 24:  # A second, smaller block on top.
                with m.at(-w * 0.1, h, -d * 0.1):
                    skin(m, w * 0.55, 9, d * 0.5, "facade_b", 0.95)
                    with m.at(0, 9, 0):
                        mast(m, pick(9, 15))
            with m.at(0, 0, d / 2):
                if abs(x) > 20:
                    if i % 2:
                        with m.at(0, 0, 1.3):  # In front of the fins.
                            board(m, 0, h - 9.5, w * 0.62, w * 0.62 * 9 / 16, "screen", 0, 0.85)
                    else:
                        blade(m, w / 2 - 0.5, h - 13, 11, 0.6)
        return pick(2, 4) if i % 2 else 0.0
    for start, end, heights in ((-46, -11, [24, 33, 21]), (11, 36, [30, 22])):
        count = [0]
        row(m, 0, start, end, 72.0, make)
    along(m, 0, 72.0, -42, -12, 0.25)
    along(m, 0, 72.0, 12, 34, 0.25)
    avenue(m, -72, -172, "neon_cyan")
    stripes(m, -72, -1)
    skywalk(m, (-11.5, 17.5, -79), (11.5, 17.5, -79))
    crown(m, 0, -236)


def avenue(m, z0, z1, mat):
    """A straight street away from the map, with low blocks and lamps along it."""
    way = 1 if z1 > z0 else -1
    for z in range(abs(int(z0)) + 6, abs(int(z1)), 16):
        for s in (-1, 1):
            lamp_post(m, s * 8.5, way * z)
    for s in (-1, 1):
        m.quad(*[(s * 8.9 + q[0], STREET + 0.03, q[1]) for q in ((-0.15, max(z0, z1)), (0.15, max(z0, z1)), (0.15, min(z0, z1)), (-0.15, min(z0, z1)))], mat, 0.8)


def stripes(m, z, way):
    """Where people cross the avenue, and the line in its middle. way: -1 to the north, 1 to the south."""
    def mark(x, z0, w, d):
        m.quad((x - w / 2, STREET + 0.02, z0 + d / 2), (x + w / 2, STREET + 0.02, z0 + d / 2), (x + w / 2, STREET + 0.02, z0 - d / 2), (x - w / 2, STREET + 0.02, z0 - d / 2), "panel_concrete", 1.0)
    for i in range(13):
        mark(-7.8 + 1.3 * i, z - way * 3.0, 0.6, 3.4)
    for i in range(18):
        mark(0, z + way * (2 + 5.5 * i), 0.2, 2.6)


def crown(m, x, z):
    """The highest tower: steps, lines of light and a crown."""
    with m.at(x, 0, z):
        y, w = 0.0, 90.0
        for k, (high, next_w) in enumerate(((34, 78), (40, 64), (48, 50), (52, 37), (48, 26), (34, 18))):
            with m.at(0, y, 0):
                skin(m, w, high, w, "facade_b" if k % 2 else "facade_a", (0.86, 0.95, 1.0))
                band(m, w, w, high - 1.6, 1.3, "neon_cyan", 0.9 if k > 1 else 0.4, 0.3)
                if k > 1:
                    edges(m, w, w, 0, high, "neon_cyan", 1.0, 0.75)
                for side in range(4):  # Ribs on every side.
                    with m.at(ry=90 * side), m.at(0, 0, w / 2):
                        n = 3 + (5 - k)
                        for i in range(n):
                            with m.at(-w / 2 + w * (i + 0.5) / n, 0, 0.6):
                                m.box((1.6, high + 3, 1.6), "metal_panels", (0.7, 0.78, 0.9), skip="-y-z")
            y, w = y + high, next_w
        for side in range(4):  # The crown: blades around a light.
            with m.at(0, y, 0, ry=45 + 90 * side):
                m.beam((0, -4, 11), (0, 34, 16), 2.2, 1.2, "metal_panels", (0.7, 0.8, 0.95), up=(0, 0, 1))
                m.beam((0, -4, 11.9), (0, 34, 16.9), 0.9, 0.5, "neon_cyan", 0.95, up=(0, 0, 1))
        m.lathe([(7, y), (4, y + 22), (1, y + 30), (0.7, y + 72)], "metal_panels", (0.8, 0.9, 1.0), 12, caps=False)
        for k in (6, 13, 20):
            m.lathe([(8.5 - k * 0.14, y + k), (8.5 - k * 0.14, y + k + 2.2)], "neon_white", 0.9, 16, caps=False)
        with m.at(0, y + 72, 0):
            m.box((1.6, 1.6, 1.6), "glow_red")


# --- South: workshops, tanks and cranes, and the Gate ---

def south(m):
    def make(m, x, w):
        i = count[0]
        count[0] += 1
        h, d = heights[i % len(heights)], pick(13, 18)
        with m.at(x, 0, -d / 2 - pick(0, 1.5)):
            house(m, w, h, d, ("works", "works", "homes")[i % 3], 0.34)
            with m.at(0, 0, d / 2):
                if abs(x) > 22 and i % 2 == 0:
                    blade(m, w / 2 - 0.6, h - 12, 9, 1.5)
                if i % 2:
                    board(m, 0, h + 1, w - 2, (w - 2) / 4, "sign_wide", 1.4)
        return pick(1.5, 3.5) if i % 2 else 0.0
    # Here x runs the other way round: from the chasm's side to the west.
    for start, end, heights in ((-36, -10, [21, 27]), (10, 47, [19, 31, 23])):
        count = [0]
        row(m, 180, start, end, 74.0, make)
    along(m, 180, 74.0, -34, -12, 0.3)
    along(m, 180, 74.0, 12, 44, 0.3)
    avenue(m, 74, 176, "neon_amber")
    stripes(m, 74, 1)
    # Pipes over the street, on a frame.
    for i, (r, mat) in enumerate(((0.5, "rust"), (0.34, "steel"), (0.42, "steel"), (0.26, "rust"))):
        m.tube([(-10.6, 15.6, 78 + i * 1.1), (10.6, 15.6, 78 + i * 1.1)], r, mat, 0.9, 8, caps=False)
    for z in (77.2, 82.2):
        for y in (14.6, 17.4):
            m.beam((-10.6, y, z), (10.6, y, z), 0.2, 0.26, "steel", 0.7)
        for i in range(8):
            x, up = -10.6 + 2.65 * i, i % 2
            m.beam((x, 14.6 + 2.8 * up, z), (x + 2.65, 17.4 - 2.8 * up, z), 0.14, 0.14, "steel", 0.7, up=(0, 0, 1))
    # Gas tanks and chimneys behind, and cranes that look over the roofs.
    for x, z, r, h in ((-26, 104, 9, 30), (-46, 102, 8, 24), (28, 106, 8.5, 34)):
        with m.at(x, STREET, z):
            m.lathe([(r, 0), (r, h), (r * 0.6, h + 2.6), (0.1, h + 3.4)], "metal_panels", (0.8, 0.78, 0.75), 22, caps=False)
            for y in np.arange(h * 0.3, h, 5):
                m.lathe([(r + 0.12, y), (r + 0.12, y + 0.35)], "painted_steel", 0.7, 22, caps=False)
            m.lathe([(r + 0.15, h - 1.0), (r + 0.15, h - 0.6)], "neon_amber", 0.7, 22, caps=False)
            for a in range(0, 360, 30):
                with m.at(ry=a):
                    m.beam((0, h, r - 0.1), (0, h + 1.1, r - 0.1), 0.08, 0.08, "steel", 0.7, skip="-y+y")
    for x, z, h in ((17, 128, 66), (23.5, 130, 58), (-62, 124, 72)):
        with m.at(x, STREET, z):
            m.lathe([(3.0, 0), (2.1, h), (2.5, h + 0.5), (2.5, h + 2.5)], "panel_concrete", 0.8, 14, caps=False)
            for k in (0.72, 0.84, 0.96):
                m.lathe([(2.55, h * k), (2.45, h * k + 1.6)], "paint_yellow", 0.7, 14, caps=False)
            for a in (0, 120, 240):
                with m.at(ry=a), m.at(0, h + 2.5, 2.4):
                    m.box((0.7, 0.7, 0.7), "glow_red")
    crane(m, -20, 92, 52, 34, 62)
    crane(m, 40, 96, 60, 40, -70)
    gate(m, 0, 236)


def crane(m, x, z, h, long, ry):
    """A tower crane of thin bars."""
    with m.at(x, STREET, z, ry=ry):
        def truss(a, b, s, n):
            a, b = np.asarray(a, float), np.asarray(b, float)
            way = unit(b - a)
            one = unit(np.cross(way, UP)) if abs(way[1]) < 0.9 else vec(1, 0, 0)
            two = np.cross(one, way)
            for i in (-1, 1):
                for k in (-1, 1):
                    m.beam(a + s * (one * i + two * k), b + s * (one * i + two * k), 0.2, 0.2, "paint_yellow", 0.8, skip="-y+y")
            for q in range(n):
                p0, p1, f = a + (b - a) * q / n, a + (b - a) * (q + 1) / n, 1 if q % 2 else -1
                for i in (-1, 1):
                    m.beam(p0 + s * (one * i + two * f), p1 + s * (one * i - two * f), 0.12, 0.12, "paint_yellow", 0.7, skip="-y+y")
                    m.beam(p0 + s * (two * i + one * f), p1 + s * (two * i - one * f), 0.12, 0.12, "paint_yellow", 0.7, skip="-y+y")
        truss((0, 0, 0), (0, h, 0), 0.9, round(h / 3))
        truss((0, h, -long * 0.3), (0, h, long), 0.7, round(long / 2.6))
        with m.at(0, h - 3.2, 1.9):
            m.box((1.8, 2.4, 1.8), "painted_steel", 0.8)
            m.quad((-0.8, 0.9, 0.93), (0.8, 0.9, 0.93), (0.8, 2.1, 0.93), (-0.8, 2.1, 0.93), "lamp_warm", 0.6)
        with m.at(0, h - 2.5, -long * 0.27):
            m.box((2.4, 2.6, 4), "dark_concrete", 0.8)
        m.beam((0, h, 0), (0, h + 8, 0), 0.3, 0.3, "paint_yellow", 0.8)
        for end in (-long * 0.28, long * 0.75):
            m.beam((0, h + 8, 0), (0, h + 0.6, end), 0.09, 0.09, "steel", 0.7, skip="-y+y")
        m.beam((0, h - 0.6, long * 0.6), (0, h * 0.62, long * 0.6), 0.09, 0.09, "steel", 0.7, up=(1, 0, 0), skip="-y+y")
        for p in ((0, h + 8, 0), (0, h + 0.8, long)):
            with m.at(*p):
                m.box((0.6, 0.6, 0.6), "glow_red")


def gate(m, x, z):
    """Two towers that carry a ring of light between them."""
    with m.at(x, 0, z, ry=180):
        for s in (-1, 1):
            with m.at(s * 46, 0, 0):
                for k, (wide, high, y) in enumerate(((46, 62, 0), (39, 88, 62), (32, 66, 150), (20, 26, 216))):
                    with m.at(s * (46 - wide) * 0.2, y, 0):
                        skin(m, wide, high, wide * 0.9, ("facade_c", "facade_a")[k % 2], (1.0, 0.93, 0.85))
                        band(m, wide, wide * 0.9, high - 1.6, 1.2, "neon_amber", 0.85 if k else 0.4, 0.3)
                        if k:
                            for q in (-0.25, 0.25):
                                with m.at(q * wide, 0, wide * 0.45 + 0.2):
                                    m.box((0.8, high - 6, 0.5), "neon_amber", 0.6, skip="-z-y")
                with m.at(0, 242, 0):
                    mast(m, 34)
                picture(m, -s * 1, 112, 14, 56, "sign_tall", 18.2)
        with m.at(-RAIL_X, RAIL_Y - 2.2, 20.9):  # The train goes in here.
            m.quad((-4.5, 0, 0), (4.5, 0, 0), (4.5, 7.6, 0), (-4.5, 7.6, 0), "void")
            for a, b in (((-4.7, 0), (-4.7, 7.8)), ((4.7, 0), (4.7, 7.8)), ((-4.9, 7.8), (4.9, 7.8))):
                strip(m, (*a, 0.2), (*b, 0.2), "neon_amber", 0.5, 1.0)
        for y, high in ((66, 9), (128, 7)):  # Bridges between them.
            with m.at(0, y, 0):
                skin(m, 58, high, 13, "facade_b", (1.0, 0.95, 0.88), under=True)
                band(m, 58, 13, 0.1, 0.7, "neon_amber", 0.6)
        ring = lambda r, z_: [(r * math.cos(t), 184 + r * math.sin(t), z_) for t in np.linspace(0, 2 * math.pi, 49)]
        m.tube(ring(27, 0), 2.3, "metal_panels", (0.9, 0.85, 0.8), 8, caps=False)
        m.tube(ring(24.9, 1.2), 0.9, "neon_amber", 1.0, 6, caps=False)
        m.tube(ring(29.0, 1.9), 0.5, "neon_pink", 0.9, 6, caps=False)


# --- Further away ---

def skin(m, w, h, d, mat, tint=1.0, under=False, roof=True):
    """A plain block with a picture of a front on all sides."""
    for side in range(4):
        wide, away = (w, d / 2) if side % 2 == 0 else (d, w / 2)
        with m.at(ry=90 * side), m.at(0, 0, away):
            m.quad((-wide / 2, 0, 0), (wide / 2, 0, 0), (wide / 2, h, 0), (-wide / 2, h, 0), mat, np.multiply(tint, 1.0 if side % 2 == 0 else 0.88))
    if roof:
        m.quad((-w / 2, h, d / 2), (w / 2, h, d / 2), (w / 2, h, -d / 2), (-w / 2, h, -d / 2), "roof_felt", 0.7)
    if under:
        m.quad((-w / 2, 0, -d / 2), (w / 2, 0, -d / 2), (w / 2, 0, d / 2), (-w / 2, 0, d / 2), "dark_concrete", 0.5)


def topping(m, w, d, h, mat):
    """Machines, a mast and now and then a sign on a tower."""
    with m.at(pick(-0.15, 0.15) * w, h, pick(-0.15, 0.15) * d):
        m.box((w * 0.45, pick(3, 6), d * 0.5), "metal_panels", 0.7, skip="-y")
    with m.at(w * 0.3, h, -d * 0.2):
        m.box((w * 0.2, pick(2, 4), d * 0.3), "dark_concrete", 0.7, skip="-y")
    if chance(0.6):
        with m.at(-w * 0.28, h, 0):
            high = pick(10, 24)
            m.beam((0, 0, 0), (0, high, 0), 0.5, 0.5, "steel", 0.7, skip="-y")
            with m.at(0, high, 0):
                m.box((0.9, 0.9, 0.9), "glow_red")
    if chance(0.35):
        with m.at(0, 0, d / 2 - 0.5):
            board(m, 0, h, w * 0.8, w * 0.2, "sign_wide", 2.0)


def signs_on(m, w, h, d):
    """Big signs on the front of a tower."""
    what = R.random()
    if what < 0.34 and h > 45:
        high = min(h * 0.45, 34)
        picture(m, one_of((-1, 1)) * (w / 2 - high / 8 - 1), h - high / 2 - 4, high / 4, high, "sign_tall", d / 2 + 0.3)
    elif what < 0.5:
        picture(m, 0, h - w * 0.32 - 3, w * 0.8, w * 0.45, "screen", d / 2 + 0.3, 0.8)
    elif what < 0.62:
        picture(m, 0, h - w * 0.2 - 2, w * 0.36, w * 0.36, "sign_square", d / 2 + 0.3)


def ledges(m, w, d, y0, y1, step=12.0):
    """Floors that stand out a little, so that a tower is not a flat picture."""
    for y in np.arange(y0 + step, y1 - 1, step):
        band(m, w, d, y, 0.7, "metal_panels", 0.6, 0.35)


def stepped(m, w, h, d, mat, neon):
    y = 0.0
    for k in range(4):
        high = h * (0.42, 0.27, 0.19, 0.12)[k]
        with m.at(0, y, 0):
            skin(m, w, high, d, mat)
            band(m, w, d, high - 0.8, 0.6, neon, 0.8)
        if k == 0:
            signs_on(m, w, high, d)
            ledges(m, w, d, 0, high)
        y, w, d = y + high, w * 0.76, d * 0.76
    topping(m, w, d, y, neon)


def twin(m, w, h, d, mat, neon):
    for s in (-1, 1):
        high = h * (1.0 if s > 0 else 0.86)
        with m.at(s * w * 0.3, 0, 0):
            skin(m, w * 0.38, high, d, mat)
            edges(m, w * 0.38, d, high * 0.5, high, neon, 0.4, 0.6)
            topping(m, w * 0.38, d, high, neon)
    for k in (0.4, 0.66):
        with m.at(0, h * k, 0):
            skin(m, w * 0.24, 7, d * 0.5, "facade_b", under=True)
            band(m, w * 0.24, d * 0.5, 0, 0.5, neon, 0.8)


def round_tower(m, w, h, d, mat, neon):
    r = d * 0.62
    m.lathe([(r, 0), (r, h)], mat, 1.0, 18, caps=False)
    m.lathe([(r, h), (0.1, h + 0.1)], "roof_felt", 0.7, 18, caps=False)
    for y in np.arange(h * 0.25, h, h * 0.25 - 0.3):
        m.lathe([(r + 0.25, y), (r + 0.25, y + 0.8)], neon, 0.75, 18, caps=False)
    m.lathe([(r * 0.55, h), (r * 0.55, h + 7), (r * 0.7, h + 8), (r * 0.7, h + 10)], "metal_panels", 0.75, 14)
    m.beam((0, h + 9, 0), (0, h + 28, 0), 0.5, 0.5, "steel", 0.7)


def six_sided(m, w, h, d, mat, neon):
    r = d * 0.68
    m.lathe([(r, 0), (r, h * 0.8), (r * 0.72, h)], mat, 1.0, 6, smooth=False, caps=False)
    m.lathe([(r * 0.72, h), (0.1, h + 0.1)], "roof_felt", 0.7, 6, smooth=False, caps=False)
    m.lathe([(r * 0.75, h - 1.5), (r * 0.74, h)], neon, 0.9, 6, smooth=False, caps=False)
    m.lathe([(r + 0.2, h * 0.8 - 1), (r + 0.2, h * 0.8)], neon, 0.7, 6, smooth=False, caps=False)
    with m.at(0, h, 0):
        mast(m, pick(14, 26))


def finned(m, w, h, d, mat, neon):
    skin(m, w, h, d, mat)
    n = max(3, round(w / 5))
    for i in range(n + 1):
        with m.at(-w / 2 + w * i / n, 0, d / 2 + 0.5):
            m.box((0.5, h + (4 if i % 2 else 1), 1.0), "metal_panels", 0.75, skip="-y-z")
    band(m, w, d, h * 0.97, 0.9, neon, 0.85)
    signs_on(m, w, h * 0.95, d + 2)
    topping(m, w, d, h, neon)


def wedge(m, w, h, d, mat, neon):
    low = h * 0.78
    skin(m, w, low, d, mat, roof=False)
    a, b = w / 2, d / 2
    m.quad((-a, low, b), (a, low, b), (a, h, -b), (-a, h, -b), "metal_panels", 0.7)
    for s in (-1, 1):
        m.face([(s * a, low, b), (s * a, low, -b), (s * a, h, -b)], mat, 0.88, flip=s < 0)
        m.beam((s * a, low, b), (s * a, h, -b), 0.6, 0.6, neon, 0.85)
    band(m, w, d, low - 0.8, 0.6, neon, 0.7)
    ledges(m, w, d, 0, low, 15)
    signs_on(m, w, low, d)


def turned(m, w, h, d, mat, neon):
    y = 0.0
    for k in range(5):
        high = h * 0.2
        with m.at(0, y, 0, ry=(k % 3 - 1) * 14):
            skin(m, w * 0.8, high - 1.2, d, mat, under=k > 0)
            band(m, w * 0.8, d, 0.1, 0.6, neon, 0.65)
        with m.at(0, y + high - 1.2, 0):
            m.box((w * 0.5, 1.2, d * 0.6), "dark_concrete", 0.5, skip="-y+y")
        y += high
    topping(m, w * 0.7, d * 0.8, h - 1.2, neon)


def portal(m, w, h, d, mat, neon):
    """Two legs under one roof, with sky between them."""
    for s in (-1, 1):
        with m.at(s * w * 0.36, 0, 0):
            skin(m, w * 0.28, h * 0.8, d, mat, roof=False)
    with m.at(0, h * 0.8, 0):
        skin(m, w, h * 0.2, d, mat, under=True)
        band(m, w, d, 0.1, 0.8, neon, 0.85)
    with m.at(0, 0, 0):
        skin(m, w * 0.44, h * 0.3, d * 0.8, "facade_b")
    topping(m, w, d, h, neon)


KINDS = (stepped, twin, finned, round_tower, wedge, turned, portal, six_sided)


def distance_to(x, z, lane):
    a, b = vec(lane[0], lane[1]), vec(lane[2], lane[3])
    t = np.clip((vec(x, z) - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return float(np.linalg.norm(vec(x, z) - a - (b - a) * t))


def highest(x, z, r):
    """How high a tower of radius r may be here: under the traffic, and not in front of a landmark."""
    most = 400.0
    for lane in LANES:
        if distance_to(x, z, lane) < r + 9:
            most = min(most, lane[4] - 9)
    for hx, hz, wide, low in HOLOGRAMS:  # Keep what is between them and the map low.
        if distance_to(x, z, (0, 0, hx * 1.25, hz * 1.25)) < r + wide * 0.8:
            most = min(most, math.hypot(x, z) / math.hypot(hx, hz) * low * 0.75)
    for lx, lz, wide in ((0, -236, 34), (0, 236, 60), (226, -22, 26), (-240, 8, 84)):
        far = math.hypot(x, z) / math.hypot(lx, lz)
        if far < 1.1 and distance_to(x, z, (0, 0, lx, lz)) < r + wide * far:
            most = min(most, 20 + 34 * far)
    return most


def middle(m):
    """Towers from 90 to 270 m away, clear of the roads, the chasm and each other."""
    taken = [(0, -236, 76), (0, 236, 74), (226, -22, 36)] + [(-240, 8 + 30 * k, 40) for k in range(-4, 5)]
    taken += [(-26, 104, 11), (-46, 102, 10), (28, 106, 10), (20, 129, 9), (-62, 124, 5), (-20, 92, 4), (40, 96, 4)]
    clear = [(-64, 86, -104, 102), (DROP_X[0] - 2, DROP_X[1] + 24, DROP_Z[0] - 2, DROP_Z[1] + 2), (ROAD_X - 11, ROAD_X + 11, -440, 440), (RAIL_X - 7, RAIL_X + 7, -440, 440),
             (-440, 440, ROAD_Z - 11, ROAD_Z + 11), (-15, 15, -180, 180)]
    done = 0
    for tries in range(5200):
        far = 88 + 184 * (tries / 5200) ** 0.7 + pick(-6, 6)
        a = pick(0, 2 * math.pi)
        x, z = far * math.sin(a), far * math.cos(a)
        w, d = pick(18, 34) if far > 130 else pick(13, 22), pick(14, 22) if far > 130 else pick(11, 16)
        r = math.hypot(w, d) / 2
        if any(math.hypot(x - q[0], z - q[1]) < r + q[2] + 1.5 for q in taken) or any(c[0] - r < x < c[1] + r and c[2] - r < z < c[3] + r for c in clear):
            continue
        most = highest(x, z, r)
        h = min(most, pick(34, 62) + 0.24 * (far - 88) + (pick(20, 70) if chance(0.34) else 0))
        h = max(18.0, round(h / 3) * 3.0)
        taken.append((x, z, r))
        kind, neon = KINDS[done % len(KINDS)], one_of(NEONS)
        if h < 32:
            kind = one_of((stepped, finned, wedge))
        done += 1
        # The front looks at the map, along the streets or nearly.
        ry = round(math.degrees(math.atan2(-x, -z)) / 90) * 90 + (0 if chance(0.6) else pick(-22, 22))
        with m.at(x, STREET, z, ry=ry, tint=one_of([(1, 0.94, 0.97), (0.92, 0.97, 1.0), (1, 0.97, 0.9), (0.95, 0.92, 1.0)])):
            kind(m, w, h, d, one_of(FACADES), neon)
    print("middle:", done, "towers")


def roads(m):
    """Two elevated roads that run out of sight. The traffic on them is in world/neon_traffic.gd."""
    def road(way, side, y, ends, posts, mat):
        """way: along the road, side: across it, both from its middle."""
        p = lambda t, s, up: vec(*(way * t + side * s)) + UP * (y + up)
        for a, b in zip(ends, ends[1:]):
            m.beam(p(a, 0, -0.6), p(b, 0, -0.6), 13.0, 1.2, "dark_concrete", 0.85)
            for s in (-1, 1):
                m.beam(p(a, s * 6.4, 0.5), p(b, s * 6.4, 0.5), 0.35, 1.1, "panel_concrete", 0.85)
                strip(m, p(a, s * 6.65, 0.2), p(b, s * 6.65, 0.2), mat, 0.22, 0.6)
        for t in posts:
            foot = p(t, 0, -y + STREET)
            if min(abs(foot[0]), abs(foot[2])) > 12:
                m.beam(foot, p(t, 0, -1.2), 2.6, 1.8, "dark_concrete", 0.9, skip="-y")
                m.beam(p(t, -5.4, -1.7), p(t, 5.4, -1.7), 2.0, 1.2, "dark_concrete", 0.9)
            for s in (-1, 1):
                m.beam(p(t + 9, s * 6.3, 0), p(t + 9, s * 6.3, 7), 0.18, 0.18, "painted_steel", 0.6, up=(1, 0, 0.1), skip="-y")
                m.beam(p(t + 9, s * 6.3, 7), p(t + 9, s * 3.9, 7.3), 0.2, 0.14, "painted_steel", 0.6)
                m.beam(p(t + 9, s * 5.0, 6.98), p(t + 9, s * 3.8, 7.12), 0.34, 0.14, "lamp_warm", 0.9)
    with m.at(ROAD_X, 0, 0):
        road(vec(0, 0, 1), vec(1, 0, 0), ROAD_X_Y, np.arange(-440, 441, 110), np.arange(-420, 421, 36), "neon_pink")
    with m.at(0, 0, ROAD_Z):
        road(vec(1, 0, 0), vec(0, 0, 1), ROAD_Z_Y, np.arange(-440, 441, 110), np.arange(-430, 431, 36), "neon_violet")


def far_away(m):
    """Three rows of plain towers, and a closed row behind them, so that the end of the
    ground is never seen. All within 440 m: a player at one end sees 500 m far."""
    for row_, (far, tint, n) in enumerate(((300, 0.9, 46), (350, 0.78, 52), (396, 0.66, 58))):
        for i in range(n):
            a = 2 * math.pi * (i + pick(-0.25, 0.25)) / n
            x, z = far * math.sin(a), far * math.cos(a)
            w, d = pick(18, 36), pick(14, 24)
            if abs(x - ROAD_X) < 26 or abs(x - RAIL_X) < 24 or abs(z - ROAD_Z) < 26:
                continue
            hill = 0.5 + 0.5 * math.sin(a * 3 + row_ * 1.7) * math.sin(a * 5 + 1)
            h = min(highest(x, z, 20) if row_ == 0 else 400, pick(50, 90) + 50 * hill + (pick(40, 110) if chance(0.27) else 0) + row_ * 10)
            h = round(h / 3) * 3.0
            mat, neon = one_of(FACADES), one_of(NEONS)
            with m.at(x, -1, z, ry=math.degrees(math.atan2(-x, -z)) + pick(-25, 25), tint=np.array((0.94, 0.92, 1.0)) * tint):
                skin(m, w, h, d, mat)
                kind = i % 5
                if kind == 0:
                    with m.at(pick(-3, 3), h, 0):
                        skin(m, w * 0.55, h * 0.18, d * 0.6, mat)
                elif kind == 1:
                    with m.at(w * 0.5 + 5, 0, 1.3):
                        skin(m, 10, h * 0.78, d * 0.8, mat)
                elif kind == 2:
                    with m.at(0, h, 0):
                        m.lathe([(w * 0.3, 0), (0.3, h * 0.3)], "metal_panels", 0.6, 8, caps=False)
                elif kind == 3:
                    band(m, w, d, h - 3, 1.6, neon, 0.75)
                else:
                    picture(m, 0, h - 26, 10, 40, "sign_tall", d / 2 + 0.4, 0.9)
                if i % 3 == 0:
                    with m.at(w * 0.3, h, 0):
                        m.box((1.0, h * 0.2, 1.0), "steel", 0.6, skip="-y+y")
                        with m.at(0, h * 0.2, 0):
                            m.box((1.8, 1.8, 1.8), "glow_red")
    n = 72
    for i in range(n):  # The closed row at the end.
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        r, h = 418 + 5 * (i % 2), 3.0 * round(max(66, 62 + 20 * math.sin(i * 1.7) * math.sin(i * 0.6) + pick(-8, 14)) / 3)
        p, q = vec(math.sin(a - 0.004) * r, -2, math.cos(a - 0.004) * r), vec(math.sin(b + 0.004) * r, -2, math.cos(b + 0.004) * r)
        m.quad(q, p, p + UP * h, q + UP * h, FACADES[i % 3], np.array((0.9, 0.86, 1.0)) * pick(0.5, 0.62))


def glow(m):
    """Light from the streets that rises into the haze: sheets that fade out upwards and at
    their ends. Each one also makes what is behind it look further away."""
    def sheet(a, b, high, tone, u0=0.0, u1=1.0, foot=-2.0):
        a, b = vec(a[0], foot, a[1]), vec(b[0], foot, b[1])
        m.face([a, b, b + UP * high, a + UP * high], "street_glow", tone, uvs=[(u0, 1), (u1, 1), (u1, 0), (u0, 0)])
    # Behind the near houses, from left to right as you look at them.
    sheet((-72, 150), (-72, -150), 62, (0.52, 0.15, 0.36))
    sheet((90, -150), (90, 150), 60, (0.34, 0.17, 0.52))
    sheet((-140, -104), (36, -104), 52, (0.14, 0.30, 0.50))
    sheet((36, 116), (-140, 116), 52, (0.50, 0.26, 0.15))
    sheet((20, -146), (130, -146), 56, (0.26, 0.22, 0.52))
    sheet((130, 146), (20, 146), 56, (0.44, 0.20, 0.30))
    for r, high, tone in ((283, 140, (0.50, 0.24, 0.62)), (374, 190, (0.52, 0.25, 0.66))):
        n = 32
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            north_ = 0.5 + 0.5 * math.cos((a + b) / 2)  # 1 in the south, 0 in the north.
            shade = np.array(tone) * (0.7 + 0.3 * north_, 1.0, 1.1 - 0.35 * north_)
            sheet((math.sin(b) * r, math.cos(b) * r), (math.sin(a) * r, math.cos(a) * r), high, shade, 0.5, 0.5)


def ground(m):
    """Goes a little under the walls of the map, so that there is never a gap."""
    def cuts(ends, most):
        ends, out = sorted(set(ends)), []
        for a, b in zip(ends, ends[1:]):
            n = max(1, math.ceil((b - a) / most))
            out += [a + (b - a) * i / n for i in range(n)]
        return out + [ends[-1]]
    xs = cuts([-440.0, -43.0, -30.5, 30.5, *DROP_X, 440.0, -150.0, 150.0], 60)
    zs = cuts([-440.0, 440.0, -54.5, 54.5, *DROP_Z], 60)
    for x0, x1 in zip(xs, xs[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            x, z = (x0 + x1) / 2, (z0 + z1) / 2
            if (abs(x) < 30.5 and abs(z) < 54.5) or (DROP_X[0] < x < DROP_X[1] and DROP_Z[0] < z < DROP_Z[1]) or math.hypot(x, z) > 480:
                continue
            m.quad((x0, STREET, z1), (x1, STREET, z1), (x1, STREET, z0), (x0, STREET, z0), "asphalt", pick(0.8, 0.95))


if __name__ == "__main__":
    model = City((900, 900))  # Four big parts: it is cheap to draw, but every part costs a call per material.
    materials()
    for part in (ground, north, east, south, west, roads, middle, far_away, glow):
        before = model.count()
        with model.at(swap=near() if part in (ground, north, east, south, west, roads) else None):
            part(model)
        print(f"{part.__name__}: {model.count() - before}")
    model.save("neon_skyline")
