"""What stands around the yard of Thornwick: the castle school, its town, the pitch and the hills.

Run it like mapkit.py says. Nobody ever walks here, so there are no solids. Every side
has a landmark of its own, so that players always know which way they look:
    north (-Z)  the school on its crag: the great hall and the highest spire
    south (+Z)  the town on a slope: the gatehouse and the clock tower
    west  (-X)  the old fortress: the round keep with its bridges, and a far castle to the north of it
    east  (+X)  the three pitch towers with their hoops, the lake and the viaduct
"""
import map_textures  # Tells mapkit how big the textures are.
from mapkit import *

# The camera of a player sees 500 m, also from the far corner of the yard.
EDGE = 418.0
WARM, DARK = "window_warm", "window_dark"
WINE, MOSS, CREAM, OCHRE = (0.56, 0.14, 0.14), (0.34, 0.52, 0.34), (1.0, 1.0, 1.0), (1.0, 0.72, 0.30)
rng = np.random.default_rng(23)
taken = []


class Skyline(Model):
    """A Model without the faces that nobody in the yard can ever see."""
    EYES = np.array([(x, y, z) for x in (-36, 36) for y in (-1, 100) for z in (-60, 60)], float)

    def face(self, points, mat, color=1.0, grain=None, normals=None, uvs=None, flip=False):
        p = [self.origin + self.matrix @ np.asarray(q, float) for q in points]
        n = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1)) * (-1 if flip else 1)
        if ((self.EYES - p[0]) @ n).max() > 0:
            super().face(points, mat, color, grain, normals, uvs, flip)


def some(low, high):
    return float(rng.uniform(low, high))


def pick(*things):
    return things[int(rng.integers(len(things)))]


def shade(low=0.82, high=1.0):
    """A tint can only make a texture darker, so 1 is the brightest."""
    return some(low, high)


def soft(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def free(x, z, r):
    """Keeps things out of each other. Remembers the place if it was free."""
    if any(math.hypot(x - a, z - b) < r + c for a, b, c in taken):
        return False
    taken.append((x, z, r))
    return True


# --- The land ---

def bumps(x, z):
    return 0.5 * (math.sin(x * 0.047 + 1.3) * math.cos(z * 0.039 - 0.4) + 0.6 * math.sin(x * 0.11 - z * 0.083) + 0.4 * math.cos(x * 0.19 + z * 0.23))


def lake(x, z):
    """1 on the shore, less on the water."""
    return ((x - 200) / 68) ** 2 + ((z - 5) / 118) ** 2


def land(x, z):
    """Height of the ground. Flat at the foot of the yard walls."""
    d = math.hypot(max(abs(x) - 33, 0), max(abs(z) - 57, 0))
    a, b = max(abs(x) - 22, 0), max(abs(z) - 46, 0)
    side = a * a / max(1e-9, a * a + b * b)
    north = 14 * soft(7, 19, d + 2.5 * bumps(x * 3, z * 3)) - 6 * soft(75, 120, d)
    south = 0.3 * max(0.0, min(d, 95) - 6) - 8 * soft(120, 200, d)
    west = 9 * soft(5, 20, d + 2 * bumps(x * 3, z * 3))
    east = 2.5 * soft(5, 30, d)
    y = side * (east if x > 0 else west) + (1 - side) * (south if z > 0 else north)
    y += bumps(x, z) * 7 * soft(60, 180, d)
    y -= 14 * soft(1.35, 0.6, lake(x, z))
    for cx, cz, inner, outer, top in ((-147, -157, 24, 66, 64), (116, -146, 10, 46, 33), (158, 150, 10, 46, 33), (95, 112, 9, 50, 24)):
        k = soft(outer, inner, math.hypot(x - cx, z - cz) + 7 * bumps(x * 2.4, z * 2.4))
        y = y * (1 - k) + top * k
    return y


def streets(x, y, z):
    """Above 0 where the ground is paved: in the town and in the court of the school."""
    town = min(z - 55, 82 - x, x + 80, 146 - z)
    court = min(-74 - z, 78 - abs(x), z + 142)
    return max(town, court) + 3 * bumps(x * 2.5, z * 2.5)


def cut(points, normals, values):
    """Cuts a face where the value goes through 0. Gives the part above and the part below."""
    parts = ([], []), ([], [])
    for i in range(len(points)):
        j = (i + 1) % len(points)
        a, b = values[i], values[j]
        for part in parts[:1] if a >= 0 else parts[1:]:
            part[0].append(points[i])
            part[1].append(normals[i])
        if (a >= 0) != (b >= 0):
            t = a / (a - b)
            for part in parts:
                part[0].append(points[i] * (1 - t) + points[j] * t)
                part[1].append(normals[i] * (1 - t) + normals[j] * t)
    return parts


def ground(m):
    """From under the yard walls to behind the last mountains."""
    count, rings = 200, [0, .008, .018, .028, .038, .048, .058, .07, .084, .1, .12, .143, .168, .195, .225, .258, .294, .332, .37, .41, .45, .49, .53, .57, .615, .66, .71, .77, .83, .91, 1]

    def spot(i, k):
        t = 2 * math.pi * i / count
        sx, sz = math.sin(t), math.cos(t)
        near = min(30.5 / max(1e-9, abs(sx)), 54.5 / max(1e-9, abs(sz)))
        r = near + (EDGE + 6 - near) * rings[k]
        x, z = sx * r, sz * r
        # A bit lower under the wall, so that it never lies in the floor of the yard.
        return vec(x, land(x, z) if k else -0.15, z)
    table = [[spot(i, k) for k in range(len(rings))] for i in range(count)]

    def slope(i, k):
        a = table[(i + 1) % count][k] - table[i - 1][k]
        b = table[i][min(k + 1, len(rings) - 1)] - table[i][max(k - 1, 0)]
        n = np.cross(b, a)
        return unit(n if n[1] > 0 else -n)
    normals = [[slope(i, k) for k in range(len(rings))] for i in range(count)]
    for i in range(count):
        for k in range(len(rings) - 1):
            j = (i + 1) % count
            pts = [table[i][k], table[i][k + 1], table[j][k + 1], table[j][k]]
            nor = [normals[i][k], normals[i][k + 1], normals[j][k + 1], normals[j][k]]
            tone = shade(0.8, 1)
            flat, steep = cut(pts, nor, [n[1] - 0.84 for n in nor])
            paved, wild = cut(*flat, [streets(*p) for p in flat[0]])
            m.face(steep[0], "rock", tone) if len(steep[0]) > 2 else None
            m.face(paved[0], "cobble", 0.9, normals=paved[1]) if len(paved[0]) > 2 else None
            if len(wild[0]) > 2:
                x, _, z = sum(wild[0]) / len(wild[0])
                m.face(wild[0], "grass", 0.86 + 0.1 * bumps(x * 2, z * 2), normals=wild[1])
    ring = [2 * math.pi * i / 48 for i in range(48)]
    m.face([(200 + 74 * math.sin(t), -5.5, 5 + 128 * math.cos(t)) for t in ring], "water")


def ridge(m, r, deep, low, high, seed, tint, knots, trees=0, mist=0.15):
    """One row of hills around everything. Rows further out are higher and paler."""
    own = np.random.default_rng(seed)
    count, steps = 260, 6
    phase = own.uniform(0, 6.28, 8)
    wave = lambda t: sum(abs(math.sin(t * f / 2 + phase[i])) * w for i, (f, w) in enumerate(knots)) / sum(w for _, w in knots)
    rows = [[] for _ in range(steps + 1)]
    for i in range(count):
        t = 2 * math.pi * i / count
        top = low + (high - low) * (1 - wave(t)) ** 1.3 + own.uniform(-1, 1) * (high - low) * 0.02
        # Spurs run down from the ridge, so that the slope is not a flat curtain.
        spur = 0.5 + 0.5 * math.sin(t * 37 + phase[6] + 2 * math.sin(t * 9))
        for k in range(steps + 1):
            f = k / steps
            loose = 4 * f * (1 - f)
            away = r - deep * (1 - f) - loose * deep * 0.22 * spur + own.uniform(-0.05, 0.05) * deep * loose
            up = f ** 0.85 + loose * own.uniform(-0.05, 0.05)
            rows[k].append(vec(math.sin(t) * away, -8 + (top + 8) * up, math.cos(t) * away))

    def lean(k, i):
        across = rows[k][(i + 1) % count] - rows[k][i - 1]
        along = rows[min(k + 1, steps)][i] - rows[max(k - 1, 0)][i]
        return unit(np.cross(along, across))
    for k in range(steps):
        for i in range(count):
            j = (i + 1) % count
            spots = ((k, i), (k + 1, i), (k + 1, j), (k, j))
            # Paler towards the foot, like mist in the valleys.
            tone = np.multiply(tint, own.uniform(0.97, 1.03)) * (1 - mist * k / steps) + np.full(3, mist * k / steps * 0.5)
            for ids in ((0, 1, 2), (0, 2, 3)):
                m.face([rows[spots[q][0]][spots[q][1]] for q in ids], "far_haze_warm", tone, normals=[lean(*spots[q]) for q in ids])
    for _ in range(trees):
        i = int(own.integers(count))
        a, k = own.uniform(0, 1), own.uniform(0.4, 1)
        row = int(own.integers(2, steps))
        foot = rows[row][i] * (1 - k) + rows[row + 1][i] * k
        foot = foot * (1 - a * 0.5) + (rows[row][(i + 1) % count] * (1 - k) + rows[row + 1][(i + 1) % count] * k) * a * 0.5
        with m.at(*(foot - vec(0, 4.5, 0))):
            m.lathe([(own.uniform(2, 3.2), 0), (0, own.uniform(12, 19))], "far_haze_warm", np.multiply(tint, own.uniform(0.72, 0.9)), 5, caps=False)


# --- Small parts. A part on a wall has its origin on the wall and looks to +Z ---

def outline(w, h, pointed, steps):
    if pointed is None:
        return [(w / 2, 0), (w / 2, h), (-w / 2, h), (-w / 2, 0)]
    half = w / 2
    rise = math.sqrt((half + half * pointed) ** 2 - (half * pointed) ** 2)
    return [(half, 0)] + arch(w, h - rise, pointed, steps) + [(-half, 0)]


def frame(m, inner, outer, z0, z1, mat, color=1.0):
    """Like Model.strip, without the back that nobody sees."""
    for (a, b), (c, d) in zip(zip(inner, outer), zip(inner[1:], outer[1:])):
        m.face([(*a, z1), (*b, z1), (*d, z1), (*c, z1)], mat, color)
        m.face([(*b, z1), (*b, z0), (*d, z0), (*d, z1)], mat, color)
        m.face([(*a, z1), (*a, z0), (*c, z0), (*c, z1)], mat, np.multiply(color, 0.8), flip=True)


def window(m, w, h, lit=None, pointed=1.0, bars=(1, 1), trim="stone_trim", wide=0.28, steps=2, sill=True, color=0.95):
    """A window with depth: the glass lies behind its frame."""
    lit = rng.random() < 0.5 if lit is None else lit
    inner, outer = outline(w, h, pointed, steps), outline(w + 2 * wide, h + wide, pointed, steps)
    m.face([(*q, 0.15) for q in inner], WARM if lit else DARK, shade(0.8, 1))
    frame(m, inner, outer, -0.1, 0.28 if trim == "timber" else 0.38, trim, color)
    top = h if pointed is None else h - 0.62 * w
    for i in range(bars[0]):
        x = w * ((i + 1) / (bars[0] + 1) - 0.5)
        m.quad((x - .07, 0, .26), (x + .07, 0, .26), (x + .07, h - abs(x) - .1 if pointed is not None else h, .26), (x - .07, h - abs(x) - .1 if pointed is not None else h, .26), trim, color * 0.85)
    for i in range(bars[1]):
        y = top * (i + 1) / (bars[1] + 1)
        m.quad((-w / 2, y - .06, .24), (w / 2, y - .06, .24), (w / 2, y + .06, .24), (-w / 2, y + .06, .24), trim, color * 0.85)
    if sill:
        with m.at(0, -0.28, 0.2):
            m.box((w + 2 * wide + 0.3, 0.3, 0.7), trim, color, skip="-z")


def banner(m, w, h, color, second):
    """A long cloth on a pole, hanging down a wall. Its origin is the pole."""
    with m.at(0, 0, 0.55):
        with m.at(0, -0.12, 0):
            m.box((w + 0.8, 0.24, 0.24), "timber", 0.9)
        # Three folds.
        cuts = [(-w / 2, 0), (-w / 6, 0.22), (w / 6, 0), (w / 2, 0.22)]
        for i, ((x0, z0), (x1, z1)) in enumerate(zip(cuts, cuts[1:])):
            low = lambda x: -h + abs(x) * 0.9
            m.quad((x0, low(x0), z0), (x1, low(x1), z1), (x1, 0, z1), (x0, 0, z0), "cloth_cream", np.multiply(second if i == 1 else color, 1 if z1 > z0 else 0.86))


def rose(m, r):
    """A round window with spokes."""
    ring = [2 * math.pi * i / 16 for i in range(17)]
    circle = lambda k: [(k * math.cos(t), k * math.sin(t)) for t in ring]
    m.face([(*q, 0.15) for q in circle(r)[:-1]], WARM)
    frame(m, circle(r), circle(r + 0.5), -0.1, 0.45, "stone_trim")
    frame(m, circle(r * 0.28), circle(r * 0.28 + 0.2), 0.15, 0.34, "stone_trim", 0.9)
    for t in ring[:-1:2]:
        c, s = math.cos(t), math.sin(t)
        a, b = vec(c * r * 0.3, s * r * 0.3, 0.3), vec(c * r, s * r, 0.3)
        o = vec(-s, c, 0) * 0.1
        m.quad(a - o, b - o, b + o, a + o, "stone_trim", 0.9)


def finial(m, h=2.6, flag=None):
    m.lathe([(0.16, -0.5), (0.1, h * 0.5), (0.34, h * 0.62), (0.1, h * 0.75), (0, h)], "gold", 0.9, 5, caps=False)
    if flag is not None:
        m.lathe([(0.07, h * 0.7), (0.05, h + 2.6)], "timber", 1, 4, caps=False)
        a, b, c = (0, h + 2.5, 0), (0, h + 1.1, 0), (3.2, h + 1.6, 0.4)
        with m.at(ry=some(-60, 60)):
            m.face([a, b, c], "cloth_cream", flag)
            m.face([a, b, c], "cloth_cream", flag, flip=True)


def spire(m, r, h, mat="slate", sides=16, color=1.0, flag=None, start=0.0, flare=0.16):
    """A pointed roof that is flatter at its eaves."""
    m.lathe([(r, 0), (r, 0.22), (r * 0.76, h * flare), (r * 0.38, h * 0.55), (0, h)], mat, color, sides, start=start, smooth=sides > 8, caps=False)
    m.lathe([(r * 0.5, 0.05), (r, 0)], "timber", 0.8, sides, start=start, caps=False)
    with m.at(0, h - 0.5, 0):
        finial(m, 2.0 + h * 0.06, flag)


def pinnacle(m, s, h, mat="stone_trim", color=0.92):
    """The small stone needles on buttresses and corners."""
    m.box((s, h * 0.4, s), mat, color, skip="-y")
    with m.at(0, h * 0.4, 0):
        m.box((s * 1.35, h * 0.05, s * 1.35), mat, color)
        m.lathe([(s * 0.78, h * 0.05), (0, h * 0.6)], mat, color, 4, smooth=False, start=45, caps=False)


def battlement(m, length, color=0.95, thick=0.5, high=1.1):
    """A parapet with teeth along X, its foot at y 0."""
    m.box((length, high, thick), "stone", color, skip="-y")
    count = max(2, round(length / 2.0))
    for i in range(count):
        with m.at((i + 0.5) * length / count - length / 2, high, 0):
            m.box((length / count * 0.56, 0.95, thick), "stone", color * shade(0.93, 1), skip="-y")


def buttress(m, w, deep, h, needle=0.0, color=0.95):
    """Stands against a wall that looks to +Z, in two steps with sloping tops."""
    for y0, y1, z in ((-5, h * 0.55, deep), (h * 0.55 - 0.02, h, deep * 0.58)):
        slope = deep * 0.5
        with m.at(basis=yaw(-90)):
            m.prism([(0, y0), (z, y0), (z, y1 - slope), (0, y1)], -w / 2, w / 2, "stone", color)
    if needle:
        with m.at(0, h - deep * 0.9, deep * 0.32):
            pinnacle(m, w * 0.8, needle)


def gable_roof(m, w, l, eave, rise, mat, color=1.0, over=0.6, ends=0.5, thick=0.35, crest=True):
    """A roof with real thickness. The ridge runs along Z."""
    s = rise / (w / 2)
    x = w / 2 + over
    y = eave - over * s
    m.prism([(x, y), (x, y + thick), (0, eave + rise + thick), (-x, y + thick), (-x, y), (0, eave + rise)], -l / 2 - ends, l / 2 + ends, mat, color)
    if crest:
        with m.at(0, eave + rise + thick - 0.22, 0):
            m.box((0.42, 0.4, l + 2 * ends + 0.1), mat, np.multiply(color, 0.72), skip="-y")


def gabled(m, w, l, eave, rise, wall, roof, color=1.0, roof_color=1.0, foot=-5.0, **more):
    """Four walls with gables at both ends of Z, and the roof."""
    a = w / 2
    five = [(a, foot), (a, eave), (0, eave + rise), (-a, eave), (-a, foot)]
    m.face([(*q, l / 2) for q in five], wall, color)
    m.face([(*q, -l / 2) for q in five], wall, color, flip=True)
    m.quad((a, foot, l / 2), (a, foot, -l / 2), (a, eave, -l / 2), (a, eave, l / 2), wall, color)
    m.quad((-a, foot, -l / 2), (-a, foot, l / 2), (-a, eave, l / 2), (-a, eave, -l / 2), wall, color)
    gable_roof(m, w, l, eave, rise, roof, roof_color, **more)


def hip_roof(m, w, l, h, mat, color=1.0, over=0.7, crest=0.3, needles=True):
    """A steep roof with four slopes, flatter at the eaves. Its foot is at y 0."""
    def ring(kx, kz, y):
        return [vec(kx, y, kz), vec(kx, y, -kz), vec(-kx, y, -kz), vec(-kx, y, kz)]
    a, b = w / 2 + over, l / 2 + over
    keep = min(l * crest / 2, b)
    rings = [ring(a, b, -0.05), ring(a, b, 0.22), ring(a * 0.78, b - a * 0.22, h * 0.15), ring(0.12, keep + 0.12, h)]
    for low, high in zip(rings, rings[1:]):
        for i in range(4):
            j = (i + 1) % 4
            m.face([low[i], low[j], high[j], high[i]], mat, color)
    m.face(rings[0], "timber", 0.7)
    if needles:
        for z in ((keep, -keep) if keep > 0.6 else (0,)):
            with m.at(0, h - 0.4, z):
                finial(m, 2.2)


def dormer(m, w, h, slope, roof, color=1.0, wall="plaster", lit=None):
    """A window in a roof. Its origin is where its front comes out of the slope."""
    rise = w * 0.62
    deep = (h + rise + 0.4) / slope
    with m.at(0, 0, -deep / 2):
        gabled(m, w, deep, h, rise, wall, roof, 0.9, color, foot=-0.6, over=0.25, ends=0.25, thick=0.22, crest=False)
    with m.at(0, 0.35, 0):
        window(m, w * 0.5, h * 0.72, lit, None, (1, 0), "timber", 0.14, sill=False)


def chimney(m, h, s=1.0):
    color = shade(0.7, 0.95)
    m.box((s, h, s * 1.3), "stone", color, skip="-y")
    with m.at(0, h, 0):
        m.box((s * 1.3, 0.3, s * 1.6), "stone_trim", 0.75)
        for z in (-0.32, 0.32):
            with m.at(0, 0.3, z * s):
                m.lathe([(0.2 * s, 0), (0.15 * s, 0.8)], "clay", 0.85, 6)


# --- Towers ---

def around(m, r, sides, i, y):
    """The middle of the flat side i of a round thing."""
    return m.at(r * math.cos(math.pi / sides) * math.sin(2 * math.pi * (i + 0.5) / sides), y, r * math.cos(math.pi / sides) * math.cos(2 * math.pi * (i + 0.5) / sides), 360 * (i + 0.5) / sides)


def clear_of(level, high, bands):
    """Lifts a window that would lie behind one of the stone bands."""
    for y in bands:
        if level - 0.7 < y < level + high + 0.7:
            return y + 1.0
    return level


def band(m, r, y, sides, color=0.92, out=0.3):
    m.lathe([(r - 0.05, y - 0.3), (r + out, y), (r + out, y + 0.28), (r - 0.05, y + 0.36)], "stone_trim", color, sides, caps=False)


def turret(m, r, h, top, roof="slate", color=0.95, sides=10, windows=True):
    """Hangs on a wall or a corner, on a stone foot that grows out of it."""
    m.lathe([(0.15, -r * 2.1), (r * 0.55, -r * 1.15), (r * 0.62, -r * 0.95), (r, -r * 0.25), (r, h)], "stone", color, sides, caps=False)
    band(m, r, 0.1, sides, out=0.18)
    band(m, r, h - 0.2, sides, out=0.25)
    if windows:
        for i in range(sides):
            if i % 2 == 0:
                with around(m, r, sides, i, h * 0.42):
                    window(m, 0.55, min(1.8, h * 0.42), pointed=1, bars=(0, 0), wide=0.14, sill=False)
    with m.at(0, h, 0):
        spire(m, r + 0.45, top, roof, sides, shade(0.8, 1))


def round_tower(m, r, h, top, roof="slate", color=1.0, sides=16, crown=True, floors=5.5, flag=None, dormers=0, foot=-6.0, w=1.1):
    """A round tower: a wide foot, windows that climb around it, a gallery on brackets
    with teeth, and a pointed roof (or none, with top 0)."""
    m.lathe([(r * 1.2, foot), (r * 1.17, 1.2), (r * 1.02, 3.2), (r, h * 0.5), (r, h)], "stone", color, sides, caps=False)
    level = 5.0
    turn_by = int(rng.integers(sides))
    bands = (h * 0.36, h * 0.7) if h > 24 else (h * 0.55,)
    while level < h - 5.5 - w:
        level = clear_of(level, w * 2.5, bands)
        for i in range(sides):
            if (i + turn_by) % (3 if r > 10 else 4) == 0:
                with around(m, r + 0.02, sides, i, level):
                    window(m, w, w * 2.5, wide=0.24, bars=(1, 1))
        turn_by += 1
        level += floors
    for y in bands:
        band(m, r, y, sides)
    if not crown:
        band(m, r, h - 0.5, sides, out=0.55)
        with m.at(0, h, 0):
            spire(m, r + 0.8, top, roof, sides, shade(0.82, 1), flag)
        return
    count = sides if r < 6 else sides * 2
    for i in range(count):
        with m.at(ry=360 * (i + 0.5) / count), m.at(0, h - 2.0, r * 0.98 + 0.45):
            m.prism([(-0.3, 1.45), (-0.3, 0.9), (0.3, 0.9), (0.3, 1.45)], -0.5, 0.55, "stone_trim", 0.8)
    m.lathe([(r - 0.1, h - 1.5), (r + 1.0, h - 0.7), (r + 1.0, h + 1.2), (r + 0.5, h + 1.2), (r + 0.5, h + 0.1), (r * 0.7, h + 0.1)], "stone", color * 0.97, sides, smooth=False, caps=False)
    band(m, r + 1.0, h - 0.3, sides, out=0.18)
    for i in range(sides):
        with around(m, r + 0.98, sides, i, h + 1.2), m.at(0, 0, -0.26):
            m.box((2 * math.pi * r / sides * 0.62, 1.0, 0.5), "stone", color * shade(0.92, 1), skip="-y")
    if not top:
        return
    inner = r * 0.84
    drum = 4.6
    with m.at(0, h, 0):
        m.lathe([(inner, 0), (inner, drum)], "stone", color * 0.95, sides, caps=False)
        for i in range(0, sides, 2):
            with around(m, inner, sides, i, 2.3):
                window(m, 0.75, 1.75, True, bars=(0, 0), wide=0.16, sill=False)
        with m.at(0, drum, 0):
            spire(m, inner + 0.8, top, roof, sides, shade(0.82, 1), flag)
            for i in range(dormers):
                # On the slope between the eaves and the middle of the spire.
                a = (inner + 0.8) * 0.66
                with around(m, a, sides, i * sides // max(1, dormers), top * 0.265):
                    dormer(m, 1.7, 1.7, 2.6, roof, 0.85, "stone", True)


def square_tower(m, w, h, top, roof="slate", color=1.0, belfry=True, flag=None, style="needles", floors=6.0, foot=-6.0, clear=0.0):
    """A square tower with strengthened corners, tall bell openings, and needles or
    turrets around its roof. clear: metres without windows at the top."""
    with m.at(0, foot, 0):
        m.box((w, h - foot, w), "stone", color, skip="-y+y")
    with m.at(0, foot, 0):
        m.box((w + 1.6, 1.6 - foot, w + 1.6), "stone", color * 0.9, skip="-y", top="stone_trim")
    corner = w * 0.17
    for x in (-1, 1):
        for z in (-1, 1):
            with m.at(x * (w / 2 - corner * 0.32), 0, z * (w / 2 - corner * 0.32)):
                m.box((corner * 1.3, h * 0.62, corner * 1.3), "stone", color * 0.94, skip="-y", top="stone_trim")
                with m.at(x * -0.12, h * 0.62, z * -0.12):
                    m.box((corner * 1.05, h * 0.38 - 0.4, corner * 1.05), "stone", color * 0.96, skip="-y")
    bell = h * 0.24 if belfry else clear
    bands = (h * 0.33, h * 0.62, h - bell - 1.4)
    for y in bands:
        with m.at(0, y, 0):
            m.box((w + 0.62, 0.42, w + 0.62), "stone_trim", 0.88)
    for k in range(4):
        with m.at(ry=90 * k), m.at(0, 0, w / 2):
            level, n = 5.0, 0
            while level < h - bell - 6:
                level = clear_of(level, 3.2, bands)
                if n % 3 == 0 and w > 8:
                    for x in (-w * 0.15, w * 0.15):
                        with m.at(x, level, 0):
                            window(m, 1.15, 3.2, wide=0.25)
                else:
                    with m.at(0, level, 0):
                        window(m, 1.3, 3.0, wide=0.25)
                level += floors
                n += 1
            if belfry:
                for x in (-w * 0.155, w * 0.155):
                    with m.at(x, h - bell + 0.3, 0):
                        window(m, w * 0.2, bell * 0.8, pick(True, False), bars=(1, 3), steps=3, wide=0.32)
    with m.at(0, h - 0.4, 0):
        m.box((w + 1.3, 0.6, w + 1.3), "stone_trim", 0.88)
        for k in range(4):
            with m.at(ry=90 * k), m.at(0, 0.6, w / 2 + 0.2):
                battlement(m, w + 0.9, color)
    for x in (-1, 1):
        for z in (-1, 1):
            with m.at(x * (w / 2 + 0.1), h, z * (w / 2 + 0.1)):
                if style == "turrets":
                    turret(m, w * 0.15, w * 0.42, w * 0.75)
                else:
                    pinnacle(m, w * 0.13, w * 0.85)
    if top:
        with m.at(0, h + 0.2, 0):
            if style == "hip":
                hip_roof(m, w - 2.6, w - 2.6, top, roof, shade(0.82, 1), over=0.5, crest=0.0)
            else:
                spire(m, w * 0.47, top, roof, 8, shade(0.82, 1), flag, start=22.5, flare=0.1)


def clock(m, r):
    """A clock on a wall: twenty to ten."""
    ring = [2 * math.pi * i / 24 for i in range(25)]
    circle = lambda k: [(k * math.cos(t), k * math.sin(t)) for t in ring]
    m.face([(*q, 0.2) for q in circle(r)[:-1]], "cloth_cream")
    frame(m, circle(r), circle(r + 0.45), -0.1, 0.55, "gold", 0.8)
    for i in range(12):
        with m.at(basis=turn((0, 0, 1), 30 * i)), m.at(0, r * 0.76, 0.36):
            m.quad((-0.11, 0, 0), (0.11, 0, 0), (0.11, r * 0.17, 0), (-0.11, r * 0.17, 0), "timber", 0.4)
    for a, long, wide, z in ((70, 0.5, 0.17, 0.42), (-240, 0.74, 0.12, 0.5)):
        with m.at(basis=turn((0, 0, 1), a)):
            m.face([(-wide, -r * 0.12, z), (wide, -r * 0.12, z), (0.04, r * long, z), (-0.04, r * long, z)], "timber", 0.3)


# --- Buildings of the school ---

def hall(m, w, l, eave, rise, bays, tall, gable=True, roof="slate", needles=3.4, color=1.0, wide=2.6):
    """A long hall: buttresses with needles, high windows between them, a big window in
    the gable at +Z. The ridge runs along Z."""
    tone = shade(0.82, 0.96)
    gabled(m, w, l, eave, rise, "stone", roof, color, tone, over=-0.15, ends=-0.7, thick=0.4)
    for side in (-1, 1):
        with m.at(side * w / 2, 0, 0, 90 * side):
            step = l / bays
            for i in range(bays + 1):
                with m.at(-l / 2 + i * step, 0, 0):
                    buttress(m, 1.25, 2.4, eave - 0.6, needles)
            for i in range(bays):
                with m.at(-l / 2 + (i + 0.5) * step, eave - tall - 1.6, 0):
                    window(m, wide, tall, rng.random() < 0.85, bars=(2, 4), steps=4, wide=0.38)
                    # Small windows of the rooms below the hall.
                    if eave - tall > 9:
                        for x in (-1.1, 1.1):
                            with m.at(x, -(eave - tall) * 0.42, 0):
                                window(m, 0.9, 2.0, wide=0.2)
            with m.at(0, eave - 0.5, 0.15):
                m.box((l + 0.5, 0.45, 0.9), "stone_trim", 0.9, skip="-z")
            with m.at(0, eave - 0.05, 0.25):
                battlement(m, l, color, 0.45, 0.8)
            with m.at(0, eave - tall - 2.6, 0.05):
                m.box((l, 0.4, 0.7), "stone_trim", 0.86, skip="-z")
            slope = rise / (w / 2)
            for i in range(bays // 2):
                with m.at(-l / 2 + (2 * i + 1) * step, eave + rise * 0.3 + 0.4, -rise * 0.3 / slope):
                    dormer(m, 2.2, 2.0, slope, roof, tone, "stone", True)
    for end in (0, 180):
        with m.at(ry=end), m.at(0, 0, l / 2):
            # The gable stands higher than the roof, with a capped edge.
            top = eave + rise + 1.3
            slope = rise / (w / 2)
            m.prism([(w / 2 + 0.2, eave - 0.2), (w / 2 + 0.2, eave + 1.3), (0, top), (-w / 2 - 0.2, eave + 1.3), (-w / 2 - 0.2, eave - 0.2)], -0.9, 0.16, "stone", color * 0.97)
            for x in (-1, 1):
                a, b = vec(x * (w / 2 + 0.2), eave + 1.2, -0.4), vec(0, top + 0.1, -0.4)
                m.beam(a, b, 1.35, 0.35, "stone_trim", 0.9)
                with m.at(x * w / 2, 0, 0.0):
                    buttress(m, 1.5, 2.0, eave)
                    with m.at(0, eave + 0.6, -0.5):
                        pinnacle(m, 1.3, 6.5)
            with m.at(0, top - 0.2, -0.4):
                pinnacle(m, 0.7, 3.6)
            if gable:
                with m.at(0, eave * 0.38, 0.12):
                    window(m, w * 0.42, eave * 0.62 + rise * 0.22, True, bars=(4, 5), steps=5, wide=0.6)
                with m.at(0, eave + rise * 0.55, 0.12):
                    rose(m, w * 0.075)
                with m.at(0, 0.6, 0):
                    # The door under the window, with a deep frame and steps.
                    inside, outside = outline(2.0, 3.4, 0.8, 3), outline(3.2, 4.1, 0.8, 3)
                    m.face([(*q, 0.15) for q in inside], "timber", 0.9, grain=(0, 1, 0))
                    frame(m, inside, outside, -0.1, 0.8, "stone_trim")
                    for k in range(3):
                        with m.at(0, -2.6, 0.5 + 0.4 * k):
                            m.box((4.4 + 0.8 * k, 2.6 - 0.2 * k, 1.0 + 0.8 * k), "stone_trim", 0.86, skip="-y-z")


def wing(m, w, l, eave, rise, roof="slate", color=1.0, dormers=True, levels=None):
    """A plainer building with rows of windows and a steep roof. The ridge runs along Z."""
    tone = shade(0.8, 1)
    gabled(m, w, l, eave, rise, "stone", roof, color, tone, over=0.7, ends=0.4)
    count = max(1, round(l / 4.2))
    floors = levels or max(1, int((eave - 1.5) // 5))
    for side in (-1, 1):
        with m.at(side * w / 2, 0, 0, 90 * side):
            for k in range(floors):
                y = eave - 4.6 - k * 5.0
                for i in range(count):
                    with m.at(l * ((i + 0.5) / count - 0.5), y, 0):
                        window(m, 1.35, 2.9, wide=0.26)
                with m.at(0, y - 1.0, 0.02):
                    m.box((l + 0.3, 0.32, 0.5), "stone_trim", 0.86, skip="-z")
            slope = rise / (w / 2)
            if dormers:
                for i in range(max(1, count // 2)):
                    with m.at(l * ((i + 0.5) / max(1, count // 2) - 0.5), eave + rise * 0.2 + 0.35, -rise * 0.2 / slope):
                        dormer(m, 1.8, 1.8, slope, roof, tone, "stone")
    for end in (0, 180):
        with m.at(ry=end), m.at(0, 0, l / 2):
            for k in range(floors):
                for x in ((-w * 0.22, w * 0.22) if w > 7 else (0,)):
                    with m.at(x, eave - 4.6 - k * 5.0, 0):
                        window(m, 1.35, 2.9, wide=0.26)
            with m.at(0, eave + rise * 0.22, 0):
                window(m, 1.2, 2.4, True, wide=0.26)
    for z in (-l * 0.3, l * 0.25):
        with m.at(w * 0.2, eave + rise * 0.4, z):
            chimney(m, rise * 0.6 + 2.4, 1.2)


def curtain(m, a, b, high, thick=2.4, color=0.95):
    """A wall with teeth from a to b. Both are (x, z); the top is level."""
    (x0, z0), (x1, z1) = a, b
    l = math.hypot(x1 - x0, z1 - z0)
    with m.at((x0 + x1) / 2, 0, (z0 + z1) / 2, math.degrees(math.atan2(-(z1 - z0), x1 - x0))):
        foot = min(land(x0, z0), land(x1, z1), land((x0 + x1) / 2, (z0 + z1) / 2)) - 6
        with m.at(0, foot, 0):
            m.box((l, high - foot, thick), "stone", color, skip="-y", top="stone_trim")
        for side in (0, 180):
            with m.at(ry=side), m.at(0, high, thick / 2 + 0.1):
                battlement(m, l, color)
                with m.at(0, -0.7, -0.1):
                    m.box((l, 0.35, 0.7), "stone_trim", 0.85, skip="-z")
                count = max(1, round(l / 6.5))
                for i in range(count):
                    with m.at(l * ((i + 0.5) / count - 0.5), -4.8, -0.1):
                        window(m, 0.45, 2.2, False, wide=0.22, bars=(0, 0), sill=False)
                for i in range(count + 1):
                    with m.at(l * (i / count - 0.5) * 0.98, 0, -0.1):
                        with m.at(0, foot - high, 0):
                            m.box((1.3, high - foot - 1.3, 1.9), "stone", color * 0.93, skip="-y-z", top="stone_trim")


def arcade(m, l, count, deep, foot, high, pier=2.2, pointed=0.0, steps=5, mat="stone", color=0.95, feet=None):
    """Arches in a row along X, foot to high, for bridges. feet gives each its own depth."""
    step = l / count
    for i in range(count):
        x = l * ((i + 0.5) / count - 0.5)
        half = (step - pier) / 2
        rise = math.sqrt((half + half * pointed) ** 2 - (half * pointed) ** 2)
        curve = arch(2 * half, high - rise - 1.4, pointed, steps)
        low = foot if feet is None else feet[i]
        with m.at(x, 0, 0):
            shape = [(-step / 2, high), (-step / 2, low), (-half, low)] + curve[::-1] + [(half, low), (step / 2, low), (step / 2, high)]
            tone = color * shade(0.94, 1)
            for z, way in ((deep / 2, False), (-deep / 2, True)):
                top = curve[len(curve) // 2][1]
                for s in (-1, 1):
                    m.face([(s * half, low, z), (s * step / 2, low, z), (s * step / 2, high, z), (s * half, high, z)], mat, tone, flip=way != (s < 0))
                for p, q in zip(curve, curve[1:]):
                    m.face([(*p, z), (p[0], high, z), (q[0], high, z), (*q, z)], mat, tone, flip=way)
            inside = [(half, low)] + curve + [(-half, low)]
            for p, q in zip(inside, inside[1:]):
                m.face([(*p, deep / 2), (*q, deep / 2), (*q, -deep / 2), (*p, -deep / 2)], mat, tone * 0.85)
            outer = arch(2 * half + 1.0, high - rise - 1.4, pointed, steps)
            for ry in (0, 180):
                with m.at(ry=ry):
                    frame(m, curve, outer, deep / 2, deep / 2 + 0.22, "stone_trim", 0.88)
    with m.at(0, high, 0):
        m.box((l, 0.5, deep + 0.9), "stone_trim", 0.88)


def bridge(m, a, b, y, deep=3.4, roofed=False, count=1, drop=6.0):
    """Between two towers, a and b are (x, z). Arches carry it from wall to wall."""
    (x0, z0), (x1, z1) = a, b
    l = math.hypot(x1 - x0, z1 - z0)
    with m.at((x0 + x1) / 2, y, (z0 + z1) / 2, math.degrees(math.atan2(-(z1 - z0), x1 - x0))):
        arcade(m, l, count, deep, -drop, 0, pier=1.6, pointed=0.2)
        for side in (0, 180):
            with m.at(ry=side), m.at(0, 0.5, deep / 2 + 0.05):
                if not roofed:
                    battlement(m, l, 0.95, 0.4)
                    continue
                n = max(2, round(l / 3.2))
                m.box((l, 3.6, 0.4), "stone", 0.94, skip="-y")
                for i in range(n):
                    with m.at(l * ((i + 0.5) / n - 0.5), 1.0, 0.2):
                        window(m, 1.3, 2.0, True, wide=0.22)
        if roofed:
            with m.at(ry=90):
                gable_roof(m, deep + 0.5, l, 4.1, 3.2, "slate", 0.9, ends=0.0)


# --- The town ---

def plank(m, x0, y0, x1, y1, w, z, color=1.0):
    """A flat beam on a wall that looks to +Z, from one point to another."""
    a, b = vec(x0, y0, 0), vec(x1, y1, 0)
    way = unit(b - a)
    o = vec(-way[1], way[0], 0) * w / 2
    pts = [a - o, b - o, b + o, a + o]
    up = vec(0, 0, z)
    m.face([p + up for p in pts], "timber", color, grain=way)
    for p, q in zip(pts, pts[1:] + pts[:1]):
        m.face([q + up, p + up, p, q], "timber", color * 0.85, grain=way)


def timbering(m, w, h, bays, color, front=True):
    """The wooden frame of one floor, with windows between the posts."""
    plank(m, -w / 2, 0.14, w / 2, 0.14, 0.3, 0.2, color)
    plank(m, -w / 2, h - 0.12, w / 2, h - 0.12, 0.26, 0.2, color)
    step = w / bays
    for i in range(bays + 1):
        x = min(max(-w / 2 + i * step, -w / 2 + 0.13), w / 2 - 0.13)
        plank(m, x, 0.28, x, h - 0.24, 0.26, 0.16, color)
    pattern = int(rng.integers(3))
    for i in range(bays):
        x0, x1 = -w / 2 + i * step + 0.15, -w / 2 + (i + 1) * step - 0.15
        edge = i in (0, bays - 1)
        if (front and (not edge or bays < 3)) or (not front and i % 2):
            with m.at((x0 + x1) / 2, h * 0.32, 0):
                window(m, min(1.25, step * 0.6), h * 0.46, None, None, (1, 1), "timber", 0.14, sill=False)
            plank(m, x0, h * 0.25, x1, h * 0.25, 0.18, 0.13, color)
        elif pattern == 0:
            plank(m, x0, 0.3, x1, h - 0.26, 0.2, 0.11, color)
        elif pattern == 1:
            plank(m, x0, 0.3, x1, h - 0.26, 0.2, 0.09, color)
            plank(m, x1, 0.3, x0, h - 0.26, 0.2, 0.13, color)
        else:
            plank(m, x0, h * 0.5, x1, h * 0.5, 0.2, 0.13, color)
            plank(m, x0, h * 0.52, (x0 + x1) / 2, h - 0.26, 0.18, 0.09, color)


def house(m, w, l, floors, rise, roof, side_on=False, stone=False):
    """A town house. Each floor of wood and plaster hangs out over the one below. The
    gable looks to +Z, or the long side does with side_on."""
    wood, tone, roof_tone = shade(0.7, 1), np.array([1, shade(0.94, 1), shade(0.84, 1)]) * shade(0.8, 1), shade(0.78, 1)
    if side_on:
        w, l = l, w
    base = 3.6
    with m.at(ry=-90 if side_on else 0):
        with m.at(0, -5, 0):
            m.box((w, base + 5, l), "stone", shade(0.82, 1), skip="-y")
        fronts = ((0, l / 2, w), (180, l / 2, w), (90, w / 2, l), (-90, w / 2, l))
        main = 90 if side_on else 0
        for ry, z, wide in fronts:
            with m.at(ry=ry), m.at(0, 0, z):
                if ry == main:
                    with m.at(-wide * 0.24, -0.1, 0):
                        frame(m, outline(1.3, 2.6, 0.3, 2), outline(1.9, 2.9, 0.3, 2), -0.1, 0.3, "stone_trim")
                        m.face([(*q, 0.12) for q in outline(1.3, 2.6, 0.3, 2)], "timber", 0.8)
                    with m.at(wide * 0.2, 1.0, 0):
                        window(m, min(2.2, wide * 0.3), 1.7, None, 0.2, (2, 1), "stone_trim", 0.2)
        y, out = base, 0.0
        for k in range(floors - 1):
            out = 0.28 * (k + 1) if not stone else 0.0
            h = 3.0
            a, b = w + 2 * out, l + 2 * out
            with m.at(0, y, 0):
                m.box((a, h, b), "stone" if stone else "plaster", tone, skip="+y")
                for ry, z, wide in fronts:
                    with m.at(ry=ry), m.at(0, 0, z + out):
                        if stone:
                            for x in (-wide * 0.25, wide * 0.25):
                                with m.at(x, 0.8, 0):
                                    window(m, 1.0, 1.7, None, 0.3, (1, 1), "stone_trim", 0.18)
                        else:
                            timbering(m, wide + 2 * out, h, max(2, round((wide + 2 * out) / 2.1)), wood)
            y += h
        a, b = w + 2 * out, l + 2 * out
        mat = "stone" if stone else "plaster"
        for ry in (0, 180):
            with m.at(ry=ry), m.at(0, y, b / 2):
                m.face([(-a / 2, 0, 0), (a / 2, 0, 0), (0, rise, 0)], mat, tone)
                s = rise / (a / 2)
                for x in (-1, 1):
                    plank_edge(m, x * (a / 2 + 0.55), -0.55 * s, 0, rise, wood)
                with m.at(0, rise * 0.16, 0):
                    window(m, 1.1, min(1.7, rise * 0.3), None, None, (1, 1), "timber", 0.14, sill=False)
                if not stone:
                    plank(m, -a / 2, 0.12, a / 2, 0.12, 0.28, 0.2, wood)
                    plank(m, -a * 0.21, rise * 0.55, a * 0.21, rise * 0.55, 0.2, 0.17, wood)
                    plank(m, 0, rise * 0.56, 0, rise * 0.96, 0.2, 0.13, wood)
                    for x in (-1, 1):
                        plank(m, x * a * 0.19, 0.2, x * a * 0.19, rise * 0.55, 0.2, 0.13, wood)
        gable_roof(m, a, b, y, rise, roof, roof_tone, over=0.55, ends=0.6)
        slope = rise / (a / 2)
        for side in (-1, 1):
            n = max(1, round(b / 5.5))
            for i in range(n):
                if rng.random() < 0.75:
                    with m.at(side * a / 2 * 0.78, y + rise * 0.22 + 0.32, b * ((i + 0.5) / n - 0.5), 90 * side):
                        dormer(m, 1.6, 1.4, slope, roof, roof_tone)
        with m.at(pick(-1, 1) * a * 0.2, y + rise * 0.42, some(-0.32, 0.32) * b):
            chimney(m, rise * 0.58 + some(1.2, 2.4), some(0.9, 1.2))


def plank_edge(m, x0, y0, x1, y1, color):
    """The board along the edge of a roof, in front of the wall."""
    with m.at(0, -0.2, 0.5):
        plank(m, x0, y0, x1, y1, 0.36, 0.2, color)


def tower_house(m, w, h, top, roof):
    """A narrow stone house with a wooden top floor and a very steep roof."""
    tone = shade(0.84, 1)
    with m.at(0, -5, 0):
        m.box((w, h + 5, w), "stone", tone, skip="-y")
    over = w + 1.3
    for k in range(4):
        with m.at(ry=90 * k):
            for y in np.arange(2.0, h - 3, 4.2):
                with m.at(pick(-1, 0, 1) * w * 0.2, y, w / 2):
                    window(m, 1.0, 2.1, wide=0.22)
            with m.at(0, h, over / 2):
                timbering(m, over, 3.2, 3, 0.85)
            for x in (-0.38, 0, 0.38):
                m.beam((x * w, h - 1.2, w / 2 - 0.1), (x * w, h + 0.05, over / 2), 0.28, 0.28, "timber", 0.8)
    with m.at(0, h, 0):
        m.box((over, 3.2, over), "plaster", tone, skip="+y")
        with m.at(0, 3.2, 0):
            hip_roof(m, over, over, top, roof, shade(0.8, 1), crest=pick(0.0, 0.25))
            # Just above the bend in the roof.
            edge = (over / 2 + 0.7) * 0.78
            with m.at(0, top * 0.19, edge * 0.96):
                dormer(m, 1.6, 1.5, top * 0.85 / edge, roof, 0.9)


def small_house(m, w, l, h, rise, roof, wall):
    """For further away: the shape, a few windows and a chimney."""
    gabled(m, w, l, h, rise, wall, roof, shade(0.78, 1), shade(0.74, 1), over=0.5, ends=0.4, crest=False)
    for ry, z, wide in ((0, l / 2, w), (90, w / 2, l), (-90, w / 2, l)):
        with m.at(ry=ry), m.at(0, 0, z):
            n = max(2, round(wide / 3.2))
            for i in range(n):
                for y in np.arange(1.2, h - 1.8, 3.0):
                    x = wide * ((i + 0.5) / n - 0.5)
                    m.quad((x - .55, y, .18), (x + .55, y, .18), (x + .55, y + 1.5, .18), (x - .55, y + 1.5, .18), pick(WARM, DARK, DARK))
            if wall == "plaster":
                for y in np.arange(3.0, h, 3.0):
                    m.quad((-wide / 2, y - .2, .16), (wide / 2, y - .2, .16), (wide / 2, y + .1, .16), (-wide / 2, y + .1, .16), "timber")
    with m.at(w * 0.22, h + rise * 0.3, l * some(-0.3, 0.3)):
        m.box((1, rise * 0.7 + 1.5, 1.2), "stone", 0.8, skip="-y")


# --- Trees and rocks ---

def fir(m, h, sides=7, layers=4):
    color = np.array([shade(0.8, 1), 1, shade(0.8, 1)]) * shade(0.85, 1)
    r = h * some(0.17, 0.23)
    if layers > 2:
        m.lathe([(h * 0.03, -1), (h * 0.02, h * 0.3)], "timber", 0.8, 5, caps=False)
    for k in range(layers):
        y0, y1 = h * (0.12 + 0.76 * k / layers), h * (0.12 + 0.76 * (k + 1) / layers + 0.12)
        size = r * (1 - 0.82 * k / layers)
        m.lathe([(size, y0), (size * 0.18 if k < layers - 1 else 0, y1)], "leaves", color * (0.8 + 0.2 * k / layers), sides, start=some(0, 50), caps=False)


def oak(m, h, blobs=6):
    color = np.array([shade(0.8, 1), 1, 0.8]) * shade(0.75, 1)
    m.lathe([(h * 0.05, -1), (h * 0.03, h * 0.5)], "timber", 0.8, 6, caps=False)
    for k in range(blobs):
        t = 2.4 * k
        out = h * (0.2 if k else 0)
        with m.at(math.sin(t) * out, h * (0.72 if k == 0 else some(0.48, 0.66)), math.cos(t) * out, ry=some(0, 90), basis=np.diag([1, some(0.75, 0.95), 1])):
            m.sphere(h * (0.27 if k == 0 else some(0.17, 0.23)), "grass", color * shade(0.85, 1), 8, 5)


def crag(m, r, h):
    """A rough rock, pushed out of a round shape."""
    sides, table = 9, []
    for k, (a, y) in enumerate(((1.15, -4), (1.0, h * 0.35), (0.72, h * 0.75), (0.3, h))):
        table.append([vec(math.sin(6.283 * i / sides) * r * a * some(0.75, 1.2), y + (some(-0.12, 0.12) * h if k else 0), math.cos(6.283 * i / sides) * r * a * some(0.75, 1.2)) for i in range(sides)])
    for low, high in zip(table, table[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            tone = shade(0.78, 1)
            m.face([low[i], low[j], high[j]], "rock", tone)
            m.face([low[i], high[j], high[i]], "rock", tone)
    middle = sum(table[-1]) / sides + vec(0, h * 0.06, 0)
    for i in range(sides):
        m.face([table[-1][i], table[-1][(i + 1) % sides], middle], "rock", shade(0.8, 1))


# --- The four sides ---

def north(m):
    """The school on its crag. The hall lies along the yard, the great tower beside it."""
    y = 14.0
    with m.at(-8, y, -100, 90):
        hall(m, 17, 46, 23, 17, 8, 13)
    with m.at(-8, y + 38.5, -100):
        m.box((2.6, 4, 2.6), "slate", 0.8, skip="-y")
        with m.at(0, 4, 0):
            spire(m, 2.4, 13, "slate", 8, start=22.5)
    with m.at(27, y, -104):
        round_tower(m, 8.5, 43, 27, dormers=4, sides=20, flag=WINE, w=1.4)
        with m.at(7.2, 27, 5.6):
            turret(m, 2.6, 13, 11)
        for i in (0, 18):
            with around(m, 8.5, 20, i, 39):
                banner(m, 2.0, 12, WINE, OCHRE)
        with m.at(-7.4, 34, 5.2):
            turret(m, 1.9, 8, 9)
    with m.at(-39, y, -101):
        square_tower(m, 12, 41, 17, style="turrets", flag=OCHRE)
    with m.at(-17, y, -122):
        round_tower(m, 4.4, 50, 19, sides=14)
    with m.at(9, y, -124):
        square_tower(m, 8.5, 54, 15)
    with m.at(51, y, -92):
        round_tower(m, 5.2, 29, 17, sides=16, dormers=0)
    with m.at(39, y, -94, 100):
        wing(m, 9, 17, 14, 9)
    bridge(m, (34, -101), (47, -93), y + 25, count=1, roofed=True, drop=3)
    with m.at(68, land(68, -104), -104):
        square_tower(m, 9, 35, 15, style="hip", belfry=False)
    with m.at(60, y - 1, -97, 60):
        wing(m, 8, 12, 12, 9)
    with m.at(-58, y, -93, 20):
        wing(m, 11, 24, 15, 12)
    with m.at(-71, y - 1, -99):
        round_tower(m, 5.6, 37, 20, dormers=4)
        with m.at(4.6, 24, 3.6):
            turret(m, 1.8, 8, 8)
    with m.at(-52, y, -113):
        round_tower(m, 3.6, 38, 15, sides=12, crown=False)
    # Low buildings in front of the hall, so that it stands behind something.
    with m.at(-24, y, -85.5, 90):
        wing(m, 7.5, 15, 7.5, 7, dormers=False, levels=1)
    with m.at(9, y, -86, 0):
        wing(m, 8, 9, 10, 9, dormers=False)
    points = [(-66, -80), (-44, -78), (-12, -79.5), (20, -78), (44, -81), (64, -86)]
    for i, (a, b) in enumerate(zip(points, points[1:])):
        curtain(m, a, b, y + 5.5 + (i % 2) * 0.8)
    for i, (x, z) in enumerate(points):
        with m.at(x, y, z):
            round_tower(m, 3.3 + 0.5 * (i % 2), 11 + (i * 5) % 7, (9, 12, 10, 0, 11, 9)[i], sides=12, foot=-14, floors=5, flag=WINE if i == 3 else None)
    for x, z, r, h in ((-58, -72, 5, 10), (-34, -71, 6, 12), (-24, -72, 4, 8), (2, -72, 6.5, 12), (13, -71, 4, 9), (32, -71.5, 6, 11), (54, -74, 6, 13), (-76, -84, 7, 13), (74, -88, 7, 12)):
        with m.at(x, land(x, z) - 1, z, some(0, 90)):
            crag(m, r, h)
        taken.append((x, z, r))
    # Behind: more roofs of the school, only seen between the towers.
    for x, z, w, l, e, r, ry in ((-36, -128, 10, 26, 26, 12, 90), (28, -128, 10, 24, 24, 12, 90), (50, -116, 9, 20, 18, 11, 0)):
        with m.at(x, land(x, z), z, ry):
            wing(m, w, l, e, r, dormers=False)


def west(m):
    """The old fortress: heavy, round and without roofs, but for the bridge towers."""
    y = 9.0
    with m.at(-76, y, -8):
        round_tower(m, 13, 33, 0, sides=24, color=0.88, w=1.5, floors=7)
        with m.at(-3, 33, -3):
            round_tower(m, 5, 17, 13, color=0.9, foot=-1, flag=MOSS)
        for i in (3, 8):
            with around(m, 13, 24, i, 27.5):
                banner(m, 2.4, 13, MOSS, OCHRE)
        for t in (35, 90, 145):
            with m.at(ry=t), m.at(0, 0, 12.8):
                buttress(m, 2.6, 3.4, 24, color=0.85)
    with m.at(-63, y, -46):
        round_tower(m, 5.6, 45, 21, dormers=4, color=0.93)
        with m.at(4.4, 30, 3.8):
            turret(m, 1.9, 8, 9)
    with m.at(-67, y, 27):
        square_tower(m, 11, 40, 15, style="turrets", color=0.93)
    bridge(m, (-64.5, -41), (-71, -20), y + 27, roofed=True, count=2, drop=5)
    bridge(m, (-72.5, 4.5), (-68.5, 21.6), y + 20, count=2, drop=5)
    points = [(-52, -62), (-49, -34), (-51, -4), (-49, 20), (-52, 42)]
    for i, (a, b) in enumerate(zip(points, points[1:])):
        curtain(m, a, b, y + 8 + (i % 2), color=0.88)
    for i, (x, z) in enumerate(points):
        with m.at(x, y - 1, z):
            if i % 2:
                square_tower(m, 7, 15 + i, 9, style="hip", belfry=False, color=0.9, foot=-9)
            else:
                round_tower(m, 4.2, 14 + 2 * i, 11 if i != 2 else 0, color=0.88, sides=14, foot=-9, flag=MOSS if i == 2 else None)
    with m.at(-92, land(-92, 12), 12, 10):
        wing(m, 11, 26, 20, 12, color=0.9)
    with m.at(-88, land(-88, -34), -34, -8):
        wing(m, 10, 22, 17, 12, color=0.9, roof="shingle")
    with m.at(-98, land(-98, -14), -14):
        square_tower(m, 9, 46, 14, color=0.9)
    # The chapel on the corner to the town, its big window to the yard.
    y = land(-62, 72)
    with m.at(-62, y, 72, 128):
        hall(m, 12, 27, 14, 13, 5, 8.5, wide=1.9)
        with m.at(-10, 0, -4):
            square_tower(m, 8, 31, 24)
    for x, z, r, h in ((-44, -44, 5, 9), (-43, -14, 6, 9), (-43, 9, 5, 8), (-44, 31, 5, 8), (-46, -70, 7, 14)):
        with m.at(x, land(x, z) - 1, z, some(0, 90)):
            crag(m, r, h)
        taken.append((x, z, r))


def far_castle(m):
    """On the high rock in the north-west, drawn simply."""
    y = 63.0
    spots = ((0, 0, 7, 34, 18), (-13, 6, 4, 26, 13), (12, -9, 4.5, 28, 14), (8, 13, 3.6, 20, 11), (-9, -14, 3.6, 22, 12), (19, 6, 3.2, 14, 9), (17, 20, 3, 11, 8))
    with m.at(-147, y, -157, 45):
        for x, z, r, h, top in spots:
            with m.at(x, 0, z):
                m.lathe([(r * 1.15, -14), (r, 3), (r, h - 1.5), (r + 0.8, h - 0.4), (r + 0.8, h + 1.4)], "stone", 0.9, 10, caps=False)
                with m.at(0, h + 1.2, 0):
                    m.lathe([(r + 1.1, 0), (r * 0.7, top * 0.2), (0, top)], "slate", 0.95, 10, caps=False)
                for k in range(4):
                    with around(m, r, 10, (3 * k + int(r * 2)) % 4 + 8, 3 + (h - 9) * k / 3):
                        m.face([(-.5, 0, .3), (.5, 0, .3), (.5, 1.8, .3), (0, 2.5, .3), (-.5, 1.8, .3)], pick(WARM, DARK))
        for x, z, w, l, h, r, ry in ((6, 3, 9, 22, 17, 11, 25), (-6, -7, 8, 20, 15, 10, 80), (14, 13, 7, 16, 9, 7, 0)):
            with m.at(x, 0, z, ry):
                gabled(m, w, l, h, r, "stone", "slate", 0.9, 0.9, foot=-14, crest=False)
        for a, b in (((19, 6), (17, 20)), ((17, 20), (8, 13)), ((12, -9), (19, 6))):
            l = math.hypot(b[0] - a[0], b[1] - a[1])
            with m.at((a[0] + b[0]) / 2, -14, (a[1] + b[1]) / 2, math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))):
                m.box((l, 21, 1.6), "stone", 0.86)


def gatehouse(m):
    """Two fat towers with a gate between them, at the foot of the town."""
    for x in (-9.5, 9.5):
        with m.at(x, 0, 0):
            round_tower(m, 5.2, 25, 15, "clay", sides=16, flag=OCHRE, foot=-4)
    arcade(m, 10.5, 1, 9, -4, 15.5, pier=4.2, pointed=0.6, steps=6)
    with m.at(0, 16, 0):
        m.box((12, 9, 8.4), "stone", 0.95, skip="-y")
        with m.at(ry=90):
            gable_roof(m, 8.4, 12, 9, 8, "clay", 0.9, ends=0.0)
        for ry in (0, 180):
            with m.at(ry=ry), m.at(0, 0, 4.2):
                for x in (-2.9, 0, 2.9):
                    with m.at(x, 2.0, 0):
                        window(m, 1.4, 4.6, True, bars=(1, 2), steps=3)
                with m.at(0, 8.0, 0.1):
                    m.box((9.5, 0.4, 0.9), "stone_trim", 0.88, skip="-z")
    # The iron gate, half open.
    for x in np.arange(-2.7, 2.8, 0.6):
        with m.at(x, 5.2, -1):
            m.box((0.16, 5.5, 0.16), "timber", 0.5, skip="-y+y")
    for y in (5.8, 7.2, 8.6):
        with m.at(0, y, -0.95):
            m.box((6, 0.16, 0.2), "timber", 0.5)


def south(m):
    """The town, climbing up from the gatehouse to the clock tower."""
    with m.at(4, land(4, 74), 74, 180):
        gatehouse(m)
    taken.extend([(4, 72, 9), (-6, 74, 8.5), (14, 74, 8.5)])
    x, z = -20, 113
    with m.at(x, land(x, z), z, 180):
        square_tower(m, 11.5, 48, 0, "clay", floors=7, belfry=False, clear=8.6)
        with m.at(0, 48.2, 0):
            m.lathe([(4.9, 0), (4.9, 5)], "stone", 0.95, 8, smooth=False, start=22.5, caps=False)
            for i in range(8):
                with m.at(ry=45 * i), m.at(0, 0.9, 4.9 * math.cos(math.pi / 8)):
                    window(m, 1.8, 3.4, True, bars=(1, 1))
            with m.at(0, 5, 0):
                spire(m, 6.0, 8, "slate", 8, start=22.5, flare=0.3)
            with m.at(0, 11.2, 0):
                m.lathe([(1.7, 0), (1.7, 3.2)], "stone_trim", 0.95, 8, start=22.5, smooth=False, caps=False)
                with m.at(0, 3.2, 0):
                    spire(m, 2.3, 9, "slate", 8, start=22.5)
        for ry in (0, 90, -90):
            with m.at(ry=ry), m.at(0, 43.2, 5.75):
                clock(m, 3.1)
    taken.append((x, z, 9))
    with m.at(-3, land(-3, 113), 113, -90):
        wing(m, 12, 22, 15, 12, "clay")
    taken.extend([(-9, 113, 8), (3, 113, 9)])
    # A second, slimmer church tower and a watch tower break the line of the roofs.
    for x, z, r in ((44, 108, 6), (-34, 97, 5), (66, 80, 6)):
        taken.append((x, z, r + 3.5))
    with m.at(44, land(44, 108), 108):
        square_tower(m, 7.5, 33, 21, "slate", floors=6.5)
    with m.at(-34, land(-34, 97), 97):
        round_tower(m, 4.2, 30, 16, "clay", sides=14)
    with m.at(66, land(66, 80), 80):
        round_tower(m, 4.8, 27, 15, "slate", sides=14, dormers=0)
    taken.append((-64, 74, 17))
    for row, d in enumerate((12, 27, 42, 58, 75)):
        x = -44.0 - row * 5
        while x < 74 + row * 5:
            tall = rng.random() < 0.17
            side_on = rng.random() < 0.3
            w = some(6.0, 6.8) if tall else some(9, 12) if side_on else some(6.4, 8.6)
            l = w if tall else some(7.5, 9) if side_on else some(9, 11)
            z = 57 + d + some(-0.5, 0.5)
            here = x + w / 2 + 0.6
            street = abs(here - 4 + row * 2) < w / 2 + 2.2
            if not street and free(here, z, max(w * 0.5, 4.0) * 0.98):
                roof = pick("clay", "clay", "shingle", "slate")
                with m.at(here, land(here, z), z, 180 + some(-3, 3), basis=turn((0, 0, 1), some(-1.3, 1.3))):
                    if tall:
                        tower_house(m, w, some(11, 17), some(9, 13), roof)
                    else:
                        house(m, w, l, pick(3, 3, 4), some(5.5, 8), roof, side_on, rng.random() < 0.18)
            x += w + 3.0


def pitch_tower(m, r, h, color, other):
    """A wooden tower in cloth, with galleries around it and a golden hoop on top."""
    sides = 12
    corner = lambda i, k, y: vec(math.sin(2 * math.pi * i / sides) * k, y, math.cos(2 * math.pi * i / sides) * k)
    drum = h * 0.52
    for i in range(0, sides, 2):
        m.beam(corner(i, r * 1.45, -2), corner(i, r * 0.92, drum + 1), 0.5, 0.5, "timber", 0.9, skip="-y+y")
    for k in range(4):
        y0, y1 = drum * k / 4, drum * (k + 1) / 4
        at = lambda y: r * (1.45 - 0.53 * y / drum)
        for i in range(0, sides, 2):
            m.beam(corner(i, at(y1), y1), corner(i + 2, at(y1), y1), 0.3, 0.4, "timber", 0.95)
            m.beam(corner(i, at(y0), y0), corner(i + 2, at(y1), y1), 0.2, 0.24, "timber", 0.85)
            m.beam(corner(i + 2, at(y0), y0), corner(i, at(y1), y1), 0.2, 0.24, "timber", 0.8)
    # The stair inside.
    m.lathe([(r * 0.3, -2), (r * 0.3, drum)], "timber", 0.7, 8, caps=False)

    def gallery(y, out):
        m.lathe([(r * 0.85, y - 1.1), (out, y - 0.3), (out, y), (r * 0.8, y)], "timber", 0.9, sides, smooth=False, caps=False)
        for i in range(sides):
            a, b = corner(i, out - 0.1, y + 1.15), corner(i + 1, out - 0.1, y + 1.15)
            m.beam(a, b, 0.16, 0.16, "timber", 1)
            m.beam(corner(i, out - 0.1, y), a, 0.16, 0.16, "timber", 0.9, skip="-y+y")
            # Cloth hangs from the edge in points.
            a, b = corner(i, out + 0.12, y - 0.1), corner(i + 1, out + 0.12, y - 0.1)
            tip = (a + b) / 2 - vec(0, 2.3, 0)
            m.face([a, a - vec(0, 1, 0), tip, b - vec(0, 1, 0), b], "cloth_cream", color if i % 2 else other)

    def skin(y0, y1, k0, k1):
        for i in range(sides):
            for a, b, tone in ((0, 0.5, 1.0), (0.5, 1, 0.86)):
                # Each strip of cloth has a fold in the middle.
                p = lambda t, k, y: corner(i + t, k * (0.955 if t == 0.5 else 1), y)
                m.quad(p(a, k0, y0), p(b, k0, y0), p(b, k1, y1), p(a, k1, y1), "cloth_cream", np.multiply(color if i % 2 else other, tone))
    skin(drum, h * 0.72, r, r * 0.94)
    skin(h * 0.72 + 3.0, h * 0.9, r * 0.94, r * 0.98)
    # The open floor for those who watch, with posts and warm light behind them.
    m.lathe([(r * 0.7, h * 0.72), (r * 0.7, h * 0.72 + 3.1)], WARM, 1, sides, caps=False)
    for i in range(sides):
        m.beam(corner(i, r * 0.94, h * 0.72), corner(i, r * 0.94, h * 0.72 + 3.0), 0.3, 0.3, "timber", 0.9, skip="-y+y")
    m.lathe([(r * 0.68, h * 0.72 + 3.0), (r * 0.95, h * 0.72 + 3.0)], "timber", 0.7, sides, caps=False)
    gallery(drum, r + 1.6)
    gallery(h * 0.72, r + 1.9)
    m.lathe([(r * 0.9, h * 0.9 - 0.1), (r + 1.0, h * 0.9), (r + 1.0, h * 0.9 + 0.25)], "timber", 0.8, sides, smooth=False, caps=False)
    top = h * 0.9 + 0.25
    for i in range(sides):
        tone = color if i % 2 else other
        a, b = corner(i, r + 1.0, top), corner(i + 1, r + 1.0, top)
        c, d = corner(i, r * 0.42, top + r * 0.62), corner(i + 1, r * 0.42, top + r * 0.62)
        m.quad(a, b, d, c, "cloth_cream", tone)
        m.face([c, d, (0, top + r * 1.7, 0)], "cloth_cream", tone)
    y = top + r * 1.6
    m.lathe([(0.3, y - 1), (0.22, y + 3.2)], "gold", 0.85, 8, caps=False)
    ring = [vec(3.6 * math.sin(t), y + 6.6 - 3.6 * math.cos(t), 0) for t in (2 * math.pi * i / 28 for i in range(29))]
    m.tube(ring, 0.3, "gold", 1, 7, caps=False)


def east(m):
    """The pitch behind the wall, then the lake with the viaduct."""
    for x, z, r, h, a, b in ((63, -30, 4.6, 42, WINE, CREAM), (74, 4, 5.4, 52, MOSS, OCHRE), (62, 36, 4.6, 39, (0.22, 0.27, 0.48), CREAM)):
        with m.at(x, land(x, z), z, -90):
            pitch_tower(m, r, h, a, b)
        taken.append((x, z, r * 1.6 + 1))
    # Low stands between the towers.
    for x, z, ry, a in ((72, -14, -72, WINE), (73, 21, -108, (0.22, 0.27, 0.48))):
        with m.at(x, land(x, z), z, ry):
            for k in range(4):
                with m.at(0, -1, -k * 1.6):
                    m.box((13, 7.5 + k * 1.1, 1.6), "timber", 0.8 + 0.06 * k, skip="-y")
            for i in range(9):
                with m.at(-5.8 + i * 1.45, 2.2, 0.98):
                    m.face([(-0.72, 1.2, 0), (0, 0, 0), (0.72, 1.2, 0), (0.72, 4.2, 0), (-0.72, 4.2, 0)], "cloth_cream", a if i % 2 else CREAM)
        taken.append((x, z, 8))
    a, b = vec(116, 0, -128), vec(152, 0, 136)
    count = 18
    l = float(np.linalg.norm(b - a))
    way = (b - a) / l
    feet = []
    for i in range(count):
        spots = [a + way * l * (i + k) / count for k in (0, 0.5, 1)]
        feet.append(min(land(p[0], p[2]) for p in spots) - 3)
    middle = (a + b) / 2
    with m.at(middle[0], 0, middle[2], math.degrees(math.atan2(-way[2], way[0]))):
        arcade(m, l, count, 5, 0, 33, pier=3.4, steps=5, feet=feet)
        for side in (0, 180):
            with m.at(ry=side), m.at(0, 33.5, 2.6):
                battlement(m, l, 0.95, 0.4, 0.9)
    for i in range(count + 1):
        p = a + way * l * i / count
        if i % 6 == 0:
            with m.at(p[0], 33, p[2]):
                m.lathe([(2.9, -36), (2.7, 0), (2.7, 9), (3.3, 9.6), (3.3, 10.4)], "stone", 0.92, 10, caps=False)
                with m.at(0, 10.4, 0):
                    spire(m, 3.7, 9, "slate", 10)


def windmill(m):
    """On the hill between the town and the lake."""
    with m.at(95, land(95, 112), 112, 218):
        m.lathe([(6, -5), (5.6, 0), (4.1, 17), (4.6, 17.4), (4.6, 18)], "plaster", 0.95, 12, caps=False)
        for i, y in ((0, 5), (1, 10), (11, 10), (0, 13.5)):
            with around(m, 5.5 - 0.08 * y, 12, i, y):
                window(m, 1.1, 1.8, True, None, (1, 1), "timber", 0.16)
        with m.at(0, 18, 0):
            spire(m, 5.0, 8, "shingle", 12)
        with m.at(0, 18.4, 5.6):
            m.beam((0, 0, -3), (0, 0, 0.6), 0.6, 0.6, "timber")
            for k in range(4):
                with m.at(basis=turn((0, 0, 1), 28 + 90 * k)):
                    m.beam((0, 0, 0.3), (0, 13, 0.3), 0.3, 0.3, "timber", 0.9)
                    for y in range(3, 14, 2):
                        m.beam((0, y - 0.4, 0.34), (2.4, y - 0.4, 0.34), 0.16, 0.16, "timber", 0.9)
                    m.quad((0.2, 2.2, 0.2), (2.3, 2.2, 0.2), (2.3, 12.8, 0.2), (0.2, 12.8, 0.2), "cloth_cream", 0.95)


def country(m):
    """Between 110 and 250 m: the rest of the town, farms and woods."""
    for _ in range(420):
        t = some(-0.62, 0.72)
        r = some(150, 235)
        x, z = math.sin(t) * r, math.cos(t) * r
        if lake(x, z) < 1.7 or not free(x, z, 5.6):
            continue
        with m.at(x, land(x, z), z, math.degrees(t) + 180 + pick(0, 90) + some(-14, 14)):
            small_house(m, some(6, 8), some(8, 13), some(5.5, 9.5), some(4.5, 7.5), pick("clay", "clay", "slate"), pick("plaster", "plaster", "stone"))
    # The wall of the town, with its towers.
    ring = [(math.sin(t) * 246, math.cos(t) * 246) for t in np.linspace(-0.7, 0.5, 12)]
    for a, b in zip(ring, ring[1:]):
        l = math.hypot(b[0] - a[0], b[1] - a[1])
        y = max(land(*a), land(*b))
        with m.at((a[0] + b[0]) / 2, y - 14, (a[1] + b[1]) / 2, math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0]))):
            m.box((l, 23, 2), "stone", shade(0.8, 0.95), skip="-y")
        with m.at(a[0], y, a[1]):
            m.lathe([(4, -14), (4, 14), (4.7, 14.6), (4.7, 16)], "stone", 0.9, 9, caps=False)
            with m.at(0, 16, 0):
                m.lathe([(5.2, 0), (0, 10)], "clay", 0.85, 9, caps=False)


def woods(m):
    """Trees where nothing else stands. Close ones have more branches."""
    def try_tree(x, z, near):
        d = math.hypot(max(abs(x) - 33, 0), max(abs(z) - 57, 0))
        y = land(x, z)
        pitch = ((x - 66) / 34) ** 2 + ((z - 3) / 56) ** 2 < 1
        if d < 7 or pitch or lake(x, z) < 1.25 or not free(x, z, 2.4 if near else 3.0):
            return
        with m.at(x, y - 0.3, z, some(0, 360)):
            if near:
                fir(m, some(11, 21), 8, 5) if rng.random() < 0.6 else oak(m, some(9, 14))
            elif rng.random() < 0.8 or math.hypot(x + 147, z + 157) < 75:
                fir(m, some(10, 20), 5, 2)
            else:
                size = some(4, 6)
                with m.at(0, size * 0.55, 0):
                    m.sphere(size, "grass", shade(0.7, 0.95), 6, 4)
    for _ in range(150):  # around the pitch
        try_tree(some(42, 112), some(-70, 62), True)
    for _ in range(70):  # below the crags in the north and the west
        try_tree(some(-90, 105), some(-78, -64), True)
    for _ in range(60):
        try_tree(some(-118, -40), some(-72, 66), True)
    for _ in range(1500):
        t, r = some(0, 2 * math.pi), some(125, 262)
        x, z = math.sin(t) * r, math.cos(t) * r
        town = z > 0 and abs(math.atan2(x, z)) < 0.7
        if math.sin(x * 0.03) + math.cos(z * 0.035) + bumps(x, z) > (0.9 if town else -0.5) and math.hypot(x + 147, z + 157) > 32:
            try_tree(x, z, False)


def keep_out():
    """Where the big buildings stand, for the houses and trees that are strewn around."""
    taken.extend([(x, -100, 16) for x in range(-78, 90, 14)] + [(x, -122, 14) for x in range(-60, 70, 14)] + [(x, -82, 5) for x in range(-68, 70, 6)])
    taken.extend([(-76, -8, 18), (-63, -46, 9), (-67, 27, 10), (-92, 12, 15), (-88, -34, 13), (-98, -14, 8), (-62, 72, 18), (-74, 82, 8)] + [(-50, z, 5.5) for z in range(-64, 46, 5)])
    taken.extend([(-70, z, 6) for z in range(-40, 26, 6)])
    taken.extend([(95, 112, 9)] + [(116 + 36 * k / 30, -128 + 264 * k / 30, 6) for k in range(31)] + [(-147, -157, 28)])


def main():
    near, far = Skyline((90, 90)), Skyline((250, 250))
    ground(far)
    for r, deep, low, high, seed, tint, knots, trees in (
            (288, 55, 12, 34, 3, (0.40, 0.45, 0.34), ((3, 1), (7, .6), (17, .25)), 420),
            (335, 60, 26, 62, 5, (0.56, 0.60, 0.54), ((5, 1), (9, .7), (23, .3)), 260),
            (378, 70, 42, 96, 8, (0.76, 0.78, 0.76), ((4, 1), (11, .8), (27, .35)), 0),
            (EDGE, 60, 64, 128, 13, (1.0, 0.99, 0.96), ((6, 1), (13, .8), (31, .4)), 0)):
        ridge(far, r, deep, low, high, seed, tint, knots, trees)
    keep_out()
    north(near)
    west(near)
    south(near)
    east(near)
    windmill(near)
    far_castle(far)
    country(far)
    woods(near)
    print("near", near.count(), "far", far.count())
    # What is far away comes in bigger parts, with names that the near ones never have.
    for (x, z, mat, tier), faces in far.faces.items():
        near.faces.setdefault((x + 100, z, mat, tier), []).extend(faces)
    near.save("thornwick_skyline")


if __name__ == "__main__":
    main()
