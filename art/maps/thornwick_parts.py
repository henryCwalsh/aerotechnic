"""What Thornwick is built from: windows, roofs, timber frames, furniture. Look only.

Everything stands on its own origin and shows its front to +Z. Ornaments on a wall
stand out of it by 12 cm at most, because the wall behind them is what is solid."""
from mapkit import *

R = np.random.default_rng(23)
D = np.random.default_rng(41)  # For loose stones, leaves and slates
COURSE = 0.4  # As high as a row of stones in the texture of the walls
FLUSH = 0.003  # Just in front of a face, and still behind the bullet holes.


def shade(low=0.86, high=1.0):
    return float(R.uniform(low, high))


# --- Basics ---

def bar(m, x0, x1, y0, y1, z0, z1, mat, color=1.0, bevel=0.0, skip="", grain=None, top=None):
    """A box from corner to corner."""
    with m.at((x0 + x1) / 2, y0, (z0 + z1) / 2):
        m.box((x1 - x0, y1 - y0, z1 - z0), mat, color, bevel, grain, top, skip)


def sheet(m, outline, mat, color=1.0, z=0.0, grain=None):
    """A flat convex shape of (x, y) points on the wall."""
    m.face([(x, y, z) for x, y in outline], mat, color, grain=grain)


def gothic(w, h, pointed=1.0, steps=5, x=0.0, y=0.0):
    """The outline of a pointed opening that is h high in the middle."""
    spring = h - arch(w, 0.0, pointed, steps)[steps][1]
    return [(px + x, py + y) for px, py in [(w / 2, 0)] + arch(w, spring, pointed, steps) + [(-w / 2, 0)]]


def circle(r, x=0.0, y=0.0, n=16, start=0.0):
    return [(x + r * math.cos(start + 2 * math.pi * i / n), y + r * math.sin(start + 2 * math.pi * i / n)) for i in range(n)]


def molding(m, inner, outer, depth, mat, color=1.0, closed=False, soft=0.35, base=0.0, vary=0.0):
    """A frame between two outlines, soft at its inner edge. Nothing at its back."""
    profile = [(0.0, base), (0.0, base + depth * 0.5), (soft, base + depth), (1.0, base + depth), (1.0, base)]
    dirt = [0.5, 0.85, 1.04, 1.0, 0.6]
    if m.origin[1] > 5:  # One slope instead of two, where nobody stands close
        del profile[1], dirt[1]
    rows = [[(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, z) for t, z in profile] for a, b in zip(inner, outer)]
    if closed:
        rows.append(rows[0])
    for one, two in zip(rows, rows[1:]):
        c = np.multiply(color, 1.0 - vary * R.random())
        for k in range(len(profile) - 1):
            m.face([one[k], one[k + 1], two[k + 1], two[k]], mat, [np.ones(3) * c * dirt[j] for j in (k, k + 1, k + 1, k)])


# --- Single stones ---

def inset(points, b):
    """The same outline, b smaller all around."""
    p = [vec(*q) for q in points]
    ways = [unit(r - q) for q, r in zip(p, p[1:] + p[:1])]
    out = []
    for i, q in enumerate(p):
        n0, n1 = (vec(-w[1], w[0]) for w in (ways[i - 1], ways[i]))
        out.append(q + (n0 + n1) * b / max(0.35, 1 + float(n0 @ n1)))
    return out


def stone(m, outline, out, mat="stone_trim", color=1.0, b=0.02, upright=False, tilt=0.006, z=0.0):
    """One dressed stone on a wall, with worn edges and dirt in the joints around it. The
    outline goes counter-clockwise. upright: the grain runs up, for boards."""
    small = inset(outline, b)
    middle = sum(small) / len(small)
    lean = D.uniform(-tilt, tilt, 2) / 0.3
    top = [vec(*p, z + out + float(lean @ (p - middle))) for p in small]
    size, (du, dv) = TILE.get(mat, 2.0), D.uniform(0, 1, 2)  # No two show the same piece of the texture
    uv = lambda p: (p[1] / size + du, p[0] / size + dv) if upright else (p[0] / size + du, -p[1] / size + dv)
    tone = np.ones(3) * color * float(D.uniform(0.86, 1.0))
    ahead = vec(0, 0, 1)
    m.face(top, mat, tone, normals=[ahead] * len(top), uvs=[uv(p) for p in top])
    for i in range(len(top)):
        j = (i + 1) % len(top)
        a, c = vec(*outline[i], z), vec(*outline[j], z)
        side = unit(vec(c[1] - a[1], a[0] - c[0], 0) + ahead * 0.02)
        m.face([a, c, top[j], top[i]], mat, [tone * 0.5, tone * 0.5, tone * 1.04, tone * 1.04], normals=[side, side, ahead, ahead], uvs=[uv(p) for p in (a, c, top[j], top[i])])


def slab(x0, x1, y0, y1, gap=0.005):
    return [(x0 + gap, y0 + gap), (x1 - gap, y0 + gap), (x1 - gap, y1 - gap), (x0 + gap, y1 - gap)]


def courses(m, y0, y1, rise=COURSE):
    """Cuts from y0 to y1 at the joints of the wall behind."""
    up = m.origin[1]
    cuts = [y0] + [k * rise - up for k in range(math.ceil((y0 + up) / rise), math.ceil((y1 + up) / rise)) if y0 + 0.14 < k * rise - up < y1 - 0.14] + [y1]
    return list(zip(cuts, cuts[1:]))


def pier(m, half, y0, y1, out, mat="stone_trim", color=0.95, x=0.0, cap=True):
    """A flat buttress of dressed stones, one and two beside each other in turn."""
    for i, (a, b) in enumerate(courses(m, y0, y1 - 0.16 if cap else y1)):
        cuts = (-half, half) if i % 2 else (-half + 0.03, float(D.uniform(-0.3, 0.3)) * half, half - 0.03)
        for c, d in zip(cuts, cuts[1:]):
            stone(m, slab(x + c, x + d, a, b), out - float(D.uniform(0, 0.012)), mat, color, 0.022)
    if cap:  # Its sloping head, where the rain runs off
        h, w = y1 - 0.16, half + 0.02
        q = [vec(x + u, y, z) for u, y, z in ((-w, h, out + 0.01), (w, h, out + 0.01), (half * 0.9, y1, 0), (-half * 0.9, y1, 0))]
        m.face(q, mat, color)
        m.face([q[1], vec(x + w, h, 0), q[2]], mat, 0.8 * color), m.face([vec(x - w, h, 0), q[0], q[3]], mat, 0.8 * color)
        m.quad((x - w, h, 0), (x + w, h, 0), (x + w, h, out + 0.01), (x - w, h, out + 0.01), mat, 0.5 * color)


def course(m, x0, x1, y0, y1, out, mat="stone_trim", color=0.95, long=1.1):
    """A string course: a sloping top, a nose and a hollow under it, stone by stone."""
    h = y1 - y0
    shape = [(y0, 0.0, 0.45), (y0 + h * 0.2, out * 0.35, 0.7), (y0 + h * 0.48, out * 0.92, 0.95), (y0 + h * 0.62, out, 1.05), (y0 + h * 0.8, out * 0.96, 1.05), (y1, out * 0.3, 1.0), (y1, 0.0, 0.9)]
    n = max(1, round((x1 - x0) / long))
    cuts = [x0] + [x0 + (x1 - x0) * (i + float(D.uniform(-0.2, 0.2))) / n for i in range(1, n)] + [x1]
    for a, b in zip(cuts, cuts[1:]):
        tone, more = color * float(D.uniform(0.86, 1.0)), float(D.uniform(0.93, 1.0))
        for (p, z, c), (q, w, d) in zip(shape, shape[1:]):
            m.face([(a + 0.003, p, z * more), (b - 0.003, p, z * more), (b - 0.003, q, w * more), (a + 0.003, q, w * more)], mat, [np.ones(3) * tone * k for k in (c, c, d, d)])
    for x, s in ((x0, -1), (x1, 1)):
        m.face([(x, p, z) for p, z, _ in shape], mat, 0.8 * color, flip=s < 0)


def plinth(m, x0, x1, h, out, color=0.9):
    """The foot of a wall: large dark stones with a slanted upper edge."""
    n = max(1, round((x1 - x0) / 1.05))
    cuts = [x0] + [x0 + (x1 - x0) * (i + float(D.uniform(-0.25, 0.25))) / n for i in range(1, n)] + [x1]
    for a, b in zip(cuts, cuts[1:]):
        stone(m, [(a + 0.004, -0.02), (b - 0.004, -0.02), (b - 0.004, h), (a + 0.004, h)], out - float(D.uniform(0, 0.015)), "stone_dark", color, 0.035)


def rough(m, x0, x1, y0, y1, chance=0.07, free=lambda x0, x1, y0, y1: True, color=0.84):
    """Here and there a stone stands out of the rows of a wall a little."""
    for a, b in courses(m, y0, y1):
        if b - a < COURSE * 0.9:
            continue
        x = x0 + float(D.uniform(0.0, 0.6))
        while x < x1 - 0.5:
            w = float(D.uniform(0.38, 0.72))
            if D.random() < chance and x + w < x1 and free(x, x + w, a, b):
                stone(m, slab(x, x + w, a, b, 0.012), float(D.uniform(0.012, 0.03)), "stone_trim", color * np.array((1, 0.97, 0.93)), 0.02)
            x += w


def arch_stones(m, curve, wide, out, key=0.03, mat="stone_trim", color=0.97):
    """Wedge stones around an arch. Every second point of the curve is a joint, and the
    one in the middle has the keystone. Both outlines go from the right foot to the left."""
    p = [vec(*q) for q in curve]
    ways = [unit(b - a) for a, b in zip(p, p[1:])]
    outer = []
    for i, q in enumerate(p):
        a, b = ways[max(0, i - 1)], ways[min(len(ways) - 1, i)]
        n = vec(a[1] + b[1], -a[0] - b[0])
        outer.append(q + n * wide / max(0.7, float(n @ n) / 2))
    top = len(p) // 2
    for i in range(0, len(p) - 2, 2):
        middle = i + 1 == top
        far = [outer[k] + (vec(0, 0.05) if middle else 0) for k in range(i, i + 3)]
        stone(m, [far[1], far[2], p[i + 2], p[i + 1], p[i]] + [far[0]], out + (key if middle else float(D.uniform(-0.01, 0.006))), mat, color, 0.018)
    return outer


def lining(m, path, t, mat="stone_trim", color=0.9):
    """The inside of an opening in a wall from z -t to t. path: lists of points, each one stone."""
    e = 0.016
    for points in path:
        p = [vec(*q) for q in points]
        tone = np.ones(3) * color * float(D.uniform(0.84, 1.0))
        first, last = p[0] + unit(p[1] - p[0]) * e, p[-1] - unit(p[-1] - p[-2]) * e
        rows = [(p[0], 0.45), (first, 1.0)] + [(q, 1.0) for q in p[1:-1]] + [(last, 1.0), (p[-1], 0.45)]
        for (a, c), (b, d) in zip(rows, rows[1:]):
            m.face([(*a, -t), (*a, t), (*b, t), (*b, -t)], mat, [tone * k for k in (c, c, d, d)])


def band(m, w, d, y, h, out, mat="stone_trim", color=1.0, bevel=0.03, skip=""):
    """A course of stone or wood all around a box of w x d."""
    with m.at(0, y, 0):
        m.box((w + 2 * out, h, d + 2 * out), mat, color, bevel, skip=skip)


def quoins(m, w, d, y0, y1, mat="stone_trim", out=0.035, rise=0.36):
    """Bigger stones up the four corners of a box, long and short in turn."""
    n = max(1, round((y1 - y0) / rise))
    h = (y1 - y0) / n
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(n):
                a, b = (0.52, 0.30) if i % 2 else (0.30, 0.52)
                a, b = min(a, w * 0.42), min(b, d * 0.42)
                hide = ("-x" if sx > 0 else "+x") + ("-z" if sz > 0 else "+z")
                with m.at(sx * (w / 2 + out - a / 2 - D.uniform(0, 0.01)), y0 + i * h + 0.008, sz * (d / 2 + out - b / 2)):
                    m.box((a, h - 0.016, b), mat, shade(), 0.022 if m.origin[1] + y0 + i * h < 9 else 0.0, skip=hide)  # Nobody sees the bevels higher up


def around(m, w, d, draw):
    """Calls draw(width, side) on the four faces of a box, each time facing outwards."""
    for i, (ry, wide, deep) in enumerate(((0, w, d), (90, d, w), (180, w, d), (270, d, w))):
        turned = yaw(ry) @ vec(0, 0, deep / 2)
        with m.at(*turned, ry=ry):
            draw(wide, i)


def stonebox(m, size, mat="stone", cap=0.16, plinth=0.22, quoin=True, color=1.0, out=0.05, trim="stone_trim", plinth_mat="stone_dark"):
    """A block of masonry whose top is exactly the top of the solid."""
    w, h, d = size
    m.box((w, h - cap * 0.5, d), mat, color, skip="+y-y")
    band(m, w, d, h - cap, cap, out, trim, shade(0.93), 0.025)
    if plinth:
        band(m, w, d, 0, plinth, out, plinth_mat, shade(0.9), 0.04, skip="-y")
    if quoin:
        quoins(m, w, d, plinth, h - cap)


# --- Openings ---

STAINED = ["cloth_red", "copper", "gold", "cloth_blue", "cloth_red"]



def window(m, w, h, glass="window_warm", lights=2, depth=0.09, sill=True, mat="stone_trim", color=1.0, border=0.17):
    """A pointed window with stone tracery and leaded panes, on a wall."""
    steps = 5
    inner, outer = gothic(w, h, steps=steps), gothic(w + 2 * border, h + border * 1.35, steps=steps)
    sheet(m, inner, glass, vec(0.84, 1, 1) * shade(0.6, 0.85), FLUSH)
    molding(m, inner, outer, depth, mat, color, vary=0.12)
    spring = h - 0.866 * w
    each = w / lights
    if mat == "stone_trim" and w >= 1.1 and m.origin[1] < 9:  # A hood that keeps the rain off
        hood = gothic(w + 2 * border + 0.13, h + border * 1.35 + 0.085, steps=steps)
        molding(m, outer[1:-1], hood[1:-1], depth + 0.03, mat, color, vary=0.12)
        for s in (-1, 1):
            with m.at(s * (w / 2 + border + 0.03), spring - 0.13, 0):
                m.lathe([(0.0, -0.06), (0.05, -0.02), (0.085, 0.08), (0.085, 0.14)], mat, 0.85, 8, start=-90, sweep=180, caps=False)
    if lights > 1:
        for i in range(lights):
            x = -w / 2 + each * (i + 0.5)
            top = spring + each * 0.866 + (0.12 * w if lights == 3 and i == 1 else 0)
            molding(m, gothic(each - 0.11, top - 0.06, steps=4, x=x), gothic(each, top, steps=4, x=x), 0.055, mat, color, base=FLUSH)
        r, y = (0.175 * w, spring + 0.565 * w) if lights == 2 else (0.13 * w, spring + 0.60 * w)
        molding(m, circle(r - 0.05, 0, y, 12), circle(r, 0, y, 12), 0.055, mat, color, True, base=FLUSH)
        for i in range(4):  # The leaves of the round
            t = math.pi / 4 + i * math.pi / 2
            with m.at(math.cos(t) * r * 0.66, y + math.sin(t) * r * 0.66, FLUSH):
                m.prism(circle(r * 0.17, n=6), 0, 0.04, mat, color)
    columns = lights * (3 if each > 0.75 else 2)
    wide = w / columns
    for i in range(columns):  # No two panes are alike, and some are stained
        for j in range(int(spring / 0.34)):
            chance, x, y = R.random(), -w / 2 + i * wide, j * 0.34
            what = glass if chance < 0.93 else "window_dark" if glass == "window_warm" else STAINED[int(R.integers(5))]
            tone = shade(0.5, 1.0) if what == glass else shade(0.5, 0.9)
            m.face([(x, y, FLUSH + 0.0015), (x + wide, y, FLUSH + 0.0015), (x + wide, y + 0.34, FLUSH + 0.0015), (x, y + 0.34, FLUSH + 0.0015)], what,
                   [vec(0.84, 1, 1) * tone * k for k in (0.72, 0.78, 1.0, 0.94)], normals=[(*R.normal(0, 0.05, 2), 1)] * 4)
    with m.only("Clutter"):  # From further away the lead is thinner than a pixel
        y = 0.34
        while y < h - 0.5 * w:
            half = w / 2 if y < spring else w / 2 * (1 - ((y - spring) / (0.95 * w)) ** 1.5)
            bar(m, -half, half, y - 0.011, y + 0.011, FLUSH, 0.022, "iron", skip="-z-x+x")
            y += 0.34
        for i in range(lights):
            x = -w / 2 + each * (i + 0.5)
            n = 2 if each > 0.75 else 1
            for k in range(n):
                q = x + (k - (n - 1) / 2) * each / (n + 1)
                bar(m, q - 0.009, q + 0.009, 0, spring + 0.25 * each, FLUSH, 0.019, "iron", skip="-z+y-y")
    if sill:
        bar(m, -w / 2 - border - 0.08, w / 2 + border + 0.08, -0.15, 0.0, 0, 0.12, mat, color, 0.03, "-z")
        if mat == "stone_trim" and w >= 1.1 and m.origin[1] < 9:
            for s in (-1, 1):
                x = s * (w / 2 + border * 0.5)
                bar(m, x - 0.07, x + 0.07, -0.3, -0.14, 0, 0.085, mat, 0.85, 0.03, "-z+y")


def blind_arch(m, w, h, fill="stone_dark", depth=0.09, border=0.16, columns=True, mat="stone_trim"):
    """An arch of a cloister that has been walled up, with a slim column on each side."""
    steps = 5
    spring = h - 0.866 * w
    inner, outer = gothic(w, h, steps=steps), gothic(w + 2 * border, h + border * 1.35, steps=steps)
    if fill:
        sheet(m, inner, fill, shade(), FLUSH)
    molding(m, inner[1:-1], outer[1:-1], depth, mat, vary=0.14)
    if columns:
        for s in (-1, 1):
            with m.at(s * (w / 2 + border / 2), 0, 0.03):
                column(m, 0.075, spring, sides=7, base=0.12)
    else:
        for i in (0, -2):
            molding(m, inner[i:i + 2 or None], outer[i:i + 2 or None], depth, mat)


def column(m, r, h, sides=10, base=0.2, mat="stone_trim", color=1.0, start=0.0):
    """Foot, shaft and a capital that opens upwards."""
    c = np.multiply(color, shade(0.92))
    m.lathe([(r * 1.6, 0), (r * 1.6, base * 0.4), (r * 1.25, base * 0.7), (r * 1.3, base * 0.85), (r, base), (r, h - base * 1.5), (r * 1.2, h - base * 1.4),
             (r * 1.05, h - base * 1.25), (r * 1.55, h - base * 0.4), (r * 1.6, h - base * 0.4), (r * 1.6, h)], mat, c, sides, start=start)


def door(m, w, h):
    """A heavy pointed door with iron straps in a stone frame."""
    border, steps = 0.22, 6
    inner, outer = gothic(w, h, steps=steps), gothic(w + 2 * border, h + border * 1.35, steps=steps)
    spring = h - 0.866 * w
    sheet(m, inner, "void", 1.0, FLUSH)
    head = lambda x: spring + math.sqrt(max(0.0, w * w - (abs(x) + w / 2) ** 2))
    n = 2 * max(2, round(w / 0.42))
    for i in range(n):  # Every board by itself
        a, b = -w / 2 + w * i / n, -w / 2 + w * (i + 1) / n
        stone(m, [(a + 0.004, 0.01), (b - 0.004, 0.01), (b - 0.004, head(b) + 0.02), (a + 0.004, head(a) + 0.02)], 0.022, "timber", (1.0, 0.9, 0.78), 0.007, True, 0.0)
    molding(m, inner, outer, 0.11, "stone_trim", vary=0.14)
    with m.only("Clutter"):  # Studs
        for i in range(n):
            x = -w / 2 + w * (i + 0.5) / n
            for k in range(1, int(head(x) / 0.3)):
                with m.at(x, k * 0.3, 0.02, basis=turn((1, 0, 0), 90)):
                    m.lathe([(0.02, 0), (0.016, 0.01), (0.0, 0.016)], "iron", 1.0, 5, caps=False)
    for y in (0.35, spring * 0.62, spring * 0.98):
        for s in (-1, 1):
            bar(m, min(0.04 * s, s * w * 0.47), max(0.04 * s, s * w * 0.47), y, y + 0.07, FLUSH, 0.036, "iron", 1.0, 0.006, "-z")
            with m.at(s * w * 0.06, y + 0.035, 0.03):  # It ends in a leaf
                m.prism([(-0.06, 0.0), (0, -0.07), (0.06, 0.0), (0, 0.07)], 0, 0.006, "iron")
            for k in range(4):
                with m.at(s * w * (0.1 + 0.1 * k), y + 0.035, 0.036, basis=turn((1, 0, 0), 90)):
                    m.lathe([(0.016, 0), (0.0, 0.012)], "iron", 1.0, 5, caps=False)
    bar(m, -0.012, 0.012, 0, h * 0.97, FLUSH, 0.012, "void", skip="-z")
    for s in (-1, 1):
        with m.at(s * 0.16, spring * 0.52, 0.06):
            ring = [(math.cos(t) * 0.075, math.sin(t) * 0.075, 0) for t in np.linspace(0, 2 * math.pi, 11)]
            m.tube(ring, 0.011, "gold", sides=5, caps=False)


def rose(m, r, glass="window_warm", mat="stone_trim", petals=12, depth=0.1):
    """A round window like a wheel."""
    n = petals * 2
    m.face([(x, y, FLUSH) for x, y in circle(r, n=n)], glass)
    molding(m, circle(r, n=n), circle(r + 0.3, n=n), depth, mat, closed=True, vary=0.14)
    molding(m, circle(r * 0.26, n=petals), circle(r * 0.26 + 0.1, n=petals), 0.08, mat, closed=True, base=FLUSH)
    for i in range(petals):
        t = 2 * math.pi * i / petals
        with m.at(basis=turn((0, 0, 1), math.degrees(t))):
            bar(m, r * 0.26 + 0.09, r * 0.72, -0.04, 0.04, FLUSH, 0.07, mat, 1.0, 0.012, "-z")
        with m.at(basis=turn((0, 0, 1), math.degrees(t + math.pi / petals))):
            q = r * 0.80
            molding(m, circle(r * 0.135, q, 0, 9), circle(r * 0.135 + 0.055, q, 0, 9), 0.06, mat, closed=True, base=FLUSH)
            bar(m, r * 0.26 + 0.09, q - r * 0.135 - 0.05, -0.012, 0.012, FLUSH, 0.02, "iron", skip="-z")
    with m.at(0, 0, FLUSH):
        m.prism(circle(r * 0.1, n=8), 0, 0.06, "gold")


# --- Roofs ---

def tiled(m, tl, tr, br, bl, mat="slate", color=1.0, row=0.27, lift=0.022, piece=2.4, u0=0.0):
    """Rows of tiles that really lie on each other. Corners from the ridge down, seen from
    outside. The upper edge of every row is the solid face."""
    tl, tr, br, bl = (np.asarray(p, float) for p in (tl, tr, br, bl))
    along = unit(br - bl)
    n = unit(np.cross(br - bl, (tl + tr) / 2 - bl))
    down = float(np.linalg.norm((bl + br) / 2 - (tl + tr) / 2))
    rows = max(1, round(down / row))
    size = TILE[mat]
    pieces = max(1, round(float(np.linalg.norm(br - bl)) / piece))
    at = lambda s, t: (tl * (1 - s) + tr * s) * (1 - t) + (bl * (1 - s) + br * s) * t
    for i in range(rows):
        t0, t1 = i / rows, (i + 1) / rows
        for k in range(pieces):
            s0, s1 = k / pieces, (k + 1) / pieces
            a, b, c, d = at(s0, t0), at(s1, t0), at(s1, t1), at(s0, t1)
            u = lambda p: (float((p - bl) @ along) + u0) / size
            v0, v1 = i * row / size, (i + 0.995) * row / size
            tone = np.multiply(color, shade(0.84))
            m.face([d + n * lift, c + n * lift, b, a], mat, tone, uvs=[(u(d), v1), (u(c), v1), (u(b), v0), (u(a), v0)])
            m.face([d, c, c + n * lift, d + n * lift], mat, np.multiply(tone, 0.6), uvs=[(u(d), v1), (u(c), v1), (u(c), v1 - 0.01), (u(d), v1 - 0.01)])


def loose(m, tl, tr, br, bl, count, mat="slate", row=0.27, lift=0.03):
    """Single slates on a roof that lie a little askew, at the ends of its rows."""
    tl, tr, br, bl = (np.asarray(p, float) for p in (tl, tr, br, bl))
    along, down = unit(br - bl), (bl + br - tl - tr) / 2
    rows = max(1, round(float(np.linalg.norm(down)) / row))
    n = unit(np.cross(along, -down))
    down = unit(down)
    for _ in range(count):
        t, s = (int(D.integers(1, rows + 1)) - 0.02) / rows, float(D.uniform(0.02, 0.98))
        end = (tl * (1 - s) + tr * s) * (1 - t) + (bl * (1 - s) + br * s) * t + down * float(D.uniform(0.0, 0.035))
        single(m, end, along, down, n, mat, lift)


def single(m, end, along, down, n, mat="slate", lift=0.03, spin=7.0):
    """One slate. end is the middle of its lower edge on the roof."""
    a = turn(n, float(D.uniform(-spin, spin)))
    x, y = a @ along * float(D.uniform(0.10, 0.16)), a @ down * 0.26
    up = n * lift * float(D.uniform(0.85, 1.25))
    p = [end - x + up, end + x + up, end + x - y + n * 0.012, end - x - y + n * 0.012]
    tone, size, off = float(D.uniform(0.62, 1.0)), TILE[mat], float(D.uniform(0, 1))
    m.face(p, mat, tone, uvs=[(off, 0.97 * 0.26 / size), (off + 0.28 / size, 0.97 * 0.26 / size), (off + 0.28 / size, 0), (off, 0)])
    under = [p[0] - n * 0.014, p[1] - n * 0.014]
    m.face([under[0], under[1], p[1], p[0]], mat, tone * 0.55)
    m.face([p[1], under[1], p[2]], mat, tone * 0.5), m.face([p[0], p[3], under[0]], mat, tone * 0.5)


def eaves(m, a, b, n, down, mat="slate"):
    """The lowest row of a roof, slate by slate: no two are equally long, and some are gone."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    count = round(float(np.linalg.norm(b - a)) / 0.25)
    for i in range(count):
        if D.random() > 0.05:
            single(m, a + (b - a) * (i + 0.5) / count + down * float(D.uniform(0.01, 0.075)), unit(b - a), down, n, mat, 0.03, 4.0)


def ridge(m, a, b, mat="clay", r=0.09, step=0.6):
    """Half-round tiles along the top of a roof."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = max(1, round(float(np.linalg.norm(b - a)) / step))
    for i in range(n):
        p, q = a + (b - a) * i / n, a + (b - a) * (i + 1.06) / n
        m.tube([p, q], r * (1.0 if i % 2 else 1.12), mat, shade(0.8), 6)


def spire(m, r, h, sides=8, mat="slate", start=None, flare=1.16, ribs="copper", top=True, row=0.24, vane=False):
    """A steep roof on a round or square tower. r reaches to the corners."""
    start = 180.0 / sides if start is None else start
    p = lambda i, q, y: vec(q * math.sin(math.radians(start + 360 * i / sides)), y, q * math.cos(math.radians(start + 360 * i / sides)))
    low = h * 0.13
    mid = r * 0.86
    for i in range(sides):
        a, b, c, d = p(i, r * flare, 0), p(i + 1, r * flare, 0), p(i + 1, mid, low), p(i, mid, low)
        tiled(m, d, c, b, a, mat, row=row, piece=99)
        tiled(m, vec(0, h, 0), vec(0, h, 0), c, d, mat, row=row, piece=99)
        m.face([vec(0, 0, 0), b, a], "timber", 0.7)
        if ribs:
            m.tube([a, d, p(i, 0.03, h * 0.98)], 0.045, ribs, shade(), 4, caps=False)
    if top:
        with m.at(0, h - 0.25, 0):
            finial(m, min(0.2, r * 0.13), vane)


def finial(m, r=0.16, vane=False):
    """A gold ball with a spike, or with a weather vane."""
    m.lathe([(r * 0.9, 0), (r * 0.5, r * 1.5), (r * 0.45, r * 2.2), (r * 0.9, r * 2.6), (r * 1.0, r * 3.2), (r * 0.7, r * 4.0), (r * 0.25, r * 4.5), (0, r * 9)], "gold", 1.0, 8, caps=False)
    if vane:
        with m.at(0, r * 8, 0, ry=float(R.uniform(0, 360))):
            m.tube([(0, 0, 0), (0, 1.1, 0)], 0.02, "iron", sides=5)
            m.beam((-0.55, 0.45, 0), (0.55, 0.45, 0), 0.03, 0.03, "iron")
            m.prism([(0.45, 0.33), (0.75, 0.45), (0.45, 0.57)], -0.012, 0.012, "gold")
            m.prism([(-0.62, 0.28), (-0.35, 0.45), (-0.62, 0.62), (-0.75, 0.62), (-0.55, 0.45), (-0.75, 0.28)], -0.012, 0.012, "gold")
            swift = [(-0.42, 0.95), (-0.12, 0.92), (0.05, 0.68), (0.14, 0.90), (0.40, 0.92), (0.16, 1.02), (0.02, 1.32), (-0.08, 1.04)]
            m.prism(swift, -0.012, 0.012, "gold")


def pinnacle(m, w, h, solid_top=True):
    """The little stone spires on piers and buttresses."""
    body = h * 0.38
    m.box((w, body, w), "stone_trim", shade(0.9), 0.02, skip="-y")
    around(m, w, w, lambda wide, i: blind_arch(m, wide * 0.5, body * 0.8, "stone_dark", 0.025, wide * 0.12, columns=False))
    band(m, w, w, body, w * 0.18, w * 0.12, bevel=0.02)
    for ry in (0, 90, 180, 270):
        with m.at(0, body + w * 0.18, 0, ry=ry):
            m.face([(-w * 0.56, 0, w * 0.56), (w * 0.56, 0, w * 0.56), (0, w * 0.95, w * 0.40)], "stone_trim", 0.95)
    with m.at(0, body + w * 0.18, 0):
        top = h - body - w * 0.18
        m.lathe([(w * 0.62, 0), (0.02, top)], "stone_trim", 0.92, 4, False, 45, caps=False)
        for k in range(1, 5):  # Crockets
            y = top * k / 5.5
            q = w * 0.62 * (1 - y / top)
            for i in range(4):
                t = math.radians(45 + 90 * i)
                with m.at(math.sin(t) * q, y, math.cos(t) * q, ry=45 + 90 * i):
                    m.box((w * 0.12, w * 0.16, w * 0.24), "stone_trim", 0.9)
        with m.at(0, top - 0.05, 0):
            m.sphere(w * 0.13, "gold", sides=7, rings=5)


# --- Timber ---

def fachwerk(m, w, left, right=None, bays=3, glass=0.6, beam=0.17, color=1.0, ends=True, plaster="plaster"):
    """A half-timbered wall: plaster between beams, with small windows. left and right are
    its heights, for a wall under a slope."""
    right = left if right is None else right
    top = lambda x: left + (right - left) * (x / w + 0.5)
    tone = np.multiply(color, shade(0.92))
    sheet(m, [(-w / 2, 0), (w / 2, 0), (w / 2, right), (-w / 2, left)], plaster, tone)
    out = 0.055
    wood = lambda: shade(0.8)
    low = min(left, right)
    bar(m, -w / 2, w / 2, 0, beam, 0, out, "timber", wood(), 0, "-z", (1, 0, 0))
    m.beam((-w / 2, left - beam / 2, out / 2), (w / 2, right - beam / 2, out / 2), out, beam, "timber", wood())
    storeys = max(1, round(low / 2.5))
    xs = [-w / 2 + w * i / bays for i in range(bays + 1)]
    for i, x in enumerate(xs):
        x = min(max(x, -w / 2 + beam / 2), w / 2 - beam / 2)
        if ends or 0 < i < bays:
            bar(m, x - beam / 2, x + beam / 2, beam, top(x) - beam, 0, out - 0.004, "timber", wood(), 0, "-z", (0, 1, 0))
    for s in range(storeys):
        y0, y1 = beam + (low - beam) * s / storeys, (low - beam) * (s + 1) / storeys
        if s:
            bar(m, -w / 2, w / 2, y0 - beam * 0.6, y0 + beam * 0.4, 0, out + 0.012, "timber", wood(), 0, "-z", (1, 0, 0))
        rail = y0 + (y1 - y0) * 0.36
        for a, b in zip(xs, xs[1:]):
            a, b = a + beam / 2, b - beam / 2
            bar(m, a, b, rail, rail + beam * 0.7, 0, out - 0.01, "timber", wood(), 0, "-z", (1, 0, 0))
            kind = R.random()
            for p, q in ([((a, y0), (b, rail)), ((b, y0), (a, rail))] if kind < 0.45 else [((a, rail), ((a + b) / 2, y0)), (((a + b) / 2, y0), (b, rail))] if kind < 0.8 else [((a, y0), (b, rail))]):
                m.beam((*p, 0.02), (*q, 0.02), 0.045, beam * 0.62, "timber", wood(), skip="-y+y")
            wide, high = min(0.95, (b - a) * 0.62), min(1.25, y1 - rail - 0.42)
            if high > 0.5 and wide > 0.35 and R.random() < glass:
                with m.at((a + b) / 2, rail + beam * 0.7, 0):
                    casement(m, wide, high, shutters=(b - a) > wide * 1.9)
            elif high > 0.4:
                s = 1 if R.random() < 0.5 else -1
                m.beam(((a + b) / 2 - s * (b - a) / 2, rail + beam, 0.02), ((a + b) / 2 + s * (b - a) / 2, y1 - beam * 0.6, 0.02), 0.045, beam * 0.62, "timber", wood(), skip="-y+y")


def casement(m, w, h, glass=None, shutters=False):
    """A small wooden window with diamond panes."""
    glass = glass or ("window_warm" if R.random() < 0.45 else "window_dark")
    sheet(m, [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)], glass, z=FLUSH)
    f = 0.075
    for x0, x1, y0, y1 in ((-w / 2 - f, w / 2 + f, h, h + f), (-w / 2 - f, -w / 2, 0, h), (w / 2, w / 2 + f, 0, h), (-0.025, 0.025, 0, h)):
        bar(m, x0, x1, y0, y1, 0, 0.075, "timber", shade(0.9), 0.01, "-z")
    bar(m, -w / 2 - f - 0.05, w / 2 + f + 0.05, -0.07, 0, 0, 0.115, "timber", 1.0, 0.012, "-z")
    step = 0.2
    for half in (-1, 1):
        x0, x1 = (-w / 2, -0.025) if half < 0 else (0.025, w / 2)
        for k in range(1, int(h / step) + 1):
            if k * step < h - 0.04:
                bar(m, x0, x1, k * step - 0.006, k * step + 0.006, FLUSH, 0.014, "iron", skip="-z+x-x+y-y")
        bar(m, (x0 + x1) / 2 - 0.006, (x0 + x1) / 2 + 0.006, 0, h, FLUSH, 0.012, "iron", skip="-z+y-y+x-x")
    if shutters:
        for s in (-1, 1):
            x = s * (w / 2 + f + w * 0.24)
            bar(m, x - w * 0.22, x + w * 0.22, 0, h, 0, 0.035, "planks", (0.55, 0.62, 0.6), 0.008, "-z", (0, 1, 0))
            for y in (h * 0.2, h * 0.75):
                bar(m, x - w * 0.2, x + w * 0.2, y, y + 0.05, 0.03, 0.05, "iron", skip="-z")


def boards(m, w, d, mat="planks", along="x", wide=0.3, color=1.0):
    """A floor of single boards at y 0."""
    long, across = (w, d) if along == "x" else (d, w)
    n = max(1, round(across / wide))
    for i in range(n):
        a0, a1 = -across / 2 + across * i / n, -across / 2 + across * (i + 1) / n
        x = -long / 2 - float(R.uniform(0, 1.8))
        while x < long / 2:
            y = x + float(R.uniform(2.0, 3.8))
            p0, p1 = max(x, -long / 2), min(y, long / 2)
            x = y
            if p1 - p0 < 0.02:
                continue
            tone = np.multiply(color, shade(0.72))
            gap = 0.007
            q = [(p0 + gap, 0, a1 - gap), (p1 - gap, 0, a1 - gap), (p1 - gap, 0, a0 + gap), (p0 + gap, 0, a0 + gap)]
            if along != "x":
                q = [(z, y_, -x_) for x_, y_, z in q]
            m.face(q, mat, tone, grain=(1, 0, 0) if along == "x" else (0, 0, 1))
    m.quad((-w / 2, -0.012, d / 2), (w / 2, -0.012, d / 2), (w / 2, -0.012, -d / 2), (-w / 2, -0.012, -d / 2), "void")


def deck(m, size, along="x", studs=True, color=1.0):
    """An oak floor with a heavy rim and joists under it."""
    w, h, d = size
    with m.at(0, h, 0):
        boards(m, w, d, along=along, color=color)
    m.box((w, h, d), "planks", 0.7, skip="+y", grain=(1, 0, 0) if along != "x" else (0, 0, 1))
    around(m, w, d, lambda wide, i: rim(m, wide, h, studs))
    count = max(2, round((w if along == "x" else d) / 1.3))
    for i in range(count):
        q = ((i + 0.5) / count - 0.5) * (w if along == "x" else d)
        a, b = ((q, -0.05, -d / 2 + 0.05), (q, -0.05, d / 2 - 0.05)) if along == "x" else ((-w / 2 + 0.05, -0.05, q), (w / 2 - 0.05, -0.05, q))
        m.beam(a, b, 0.17, 0.1, "timber", shade(0.8))


def rim(m, w, h, studs=True):
    bar(m, -w / 2 - 0.045, w / 2 + 0.045, 0.0, h - 0.02, 0, 0.05, "timber", shade(0.85), 0.018, "-z", (1, 0, 0))
    for i in range(round(w / 1.6) if studs else 0):
        x = -w / 2 + w * (i + 0.5) / max(1, round(w / 1.6))
        bar(m, x - 0.05, x + 0.05, 0.03, h - 0.05, 0.045, 0.062, "iron", skip="-z")
        for y in (0.09, h - 0.12):
            with m.at(x, y, 0.062, basis=turn((1, 0, 0), 90)):
                m.lathe([(0.022, 0), (0.0, 0.014)], "iron", 1.0, 5, caps=False)


# --- Stairs and ramps ---

def steps(m, size, side="stone", rise=0.126, runner=None, back=True, color=1.0, string=True, stone="stone_trim", sides=True, arches=True):
    """Worn stone steps whose edges lie exactly in the ramp that is solid. runner is a carpet."""
    w, h, d = size
    n = max(1, round(h / rise))
    up, deep = h / n, d / n
    over, lip = 0.035, 0.05
    for i in range(n):
        y0, y1, z0, z1 = i * up, (i + 1) * up, d / 2 - i * deep, d / 2 - (i + 1) * deep
        cuts = [-w / 2]
        while cuts[-1] < w / 2 - 1e-6:
            q = cuts[-1] + float(R.uniform(0.9, 1.7))
            cuts.append(w / 2 if q > w / 2 - 0.6 else q)
        for a, b in zip(cuts, cuts[1:]):
            tone = np.multiply(color, shade(0.80, 0.98))
            tone, e = np.ones(3) * tone, 0.014 + 0.012 * float(D.random()) ** 2
            # Feet have hollowed them out in the middle.
            worn = lambda x: 0.0 if runner else 0.02 * math.exp(-(x / (w * 0.24)) ** 2)
            xs = [a + 0.003, a + (b - a) * 0.33, a + (b - a) * 0.67, b - 0.003]
            for p, q in zip(xs, xs[1:]):
                if i:
                    m.face([(p, y0 - worn(p), z0 - e), (q, y0 - worn(q), z0 - e), (q, y0, z1 - over), (p, y0, z1 - over)], stone, [tone, tone, tone * 0.66, tone * 0.66])
                u, v = worn(p), worn(q)
                m.face([(p, y1 - u - e, z1), (q, y1 - v - e, z1), (q, y1 - v, z1 - e), (p, y1 - u, z1 - e)], stone, tone * 1.06, normals=[(0, 0, 1)] * 2 + [UP] * 2)
                m.quad((p, y1 - lip, z1), (q, y1 - lip, z1), (q, y1 - v - e, z1), (p, y1 - u - e, z1), stone, tone)
            m.quad((a, y1 - lip, z1 - over), (b, y1 - lip, z1 - over), (b, y1 - lip, z1), (a, y1 - lip, z1), stone, tone * 0.5)
            m.face([(a, y0, z1 - over), (b, y0, z1 - over), (b, y1 - lip, z1 - over), (a, y1 - lip, z1 - over)], stone, [tone * 0.6, tone * 0.6, tone * 0.7, tone * 0.7])
        if runner:
            r = runner[1] / 2
            f = 0.006
            if i:
                m.quad((-r, y0 + f, z0 + f), (r, y0 + f, z0 + f), (r, y0 + f, z1 - over), (-r, y0 + f, z1 - over), runner[0])
            m.quad((-r, y0 + f, z1 - over + f), (r, y0 + f, z1 - over + f), (r, y1 - lip, z1 - over + f), (-r, y1 - lip, z1 - over + f), runner[0], 0.85)
            m.quad((-r, y1 - lip - f, z1 + f), (r, y1 - lip - f, z1 + f), (r, y1 + f, z1 + f), (-r, y1 + f, z1 + f), runner[0])
            for s in (-1, 1):
                a, b = (r - 0.12, r - 0.07) if s > 0 else (-r + 0.07, -r + 0.12)
                m.quad((a, y0 + 2 * f, z0 + 2 * f), (b, y0 + 2 * f, z0 + 2 * f), (b, y0 + 2 * f, z1 - over), (a, y0 + 2 * f, z1 - over), "gold")
                m.quad((a, y1 - lip, z1 + 2 * f), (b, y1 - lip, z1 + 2 * f), (b, y1 + 2 * f, z1 + 2 * f), (a, y1 + 2 * f, z1 + 2 * f), "gold")
            m.tube([(-r - 0.06, y0 + 0.02, z1 - over + 0.02), (r + 0.06, y0 + 0.02, z1 - over + 0.02)], 0.012, "gold", sides=4)
        if sides:
            for s in (-1, 1):
                if y0 > 0:
                    m.face([(s * w / 2, 0, z0), (s * w / 2, 0, z1), (s * w / 2, y0, z1), (s * w / 2, y0, z0)], side, color, flip=s < 0)
    if string and sides:
        for s in (-1, 1):  # A border as high as the ramp closes the steps at the side
            x, tall = s * (w / 2 + 0.035), 0.26
            pts = [(d / 2, 0), (d / 2 - deep * tall / up, 0), (-d / 2, h - tall), (-d / 2, h)]
            for q0, q1 in ((s * w / 2, x),):
                m.face([(q1, y, z) for z, y in pts], "stone_trim", 0.92, flip=s < 0)
                m.quad((q0, 0, d / 2), (q1, 0, d / 2), (q1, h, -d / 2), (q0, h, -d / 2), "stone_trim", 1.0, flip=s < 0)
                m.quad((q0, 0, pts[1][0]), (q1, 0, pts[1][0]), (q1, h - tall, -d / 2), (q0, h - tall, -d / 2), "stone_trim", 0.6, flip=s > 0)
                m.quad((q0, h - tall, -d / 2), (q1, h - tall, -d / 2), (q1, h, -d / 2), (q0, h, -d / 2), "stone_trim", 0.9, flip=s > 0)
            m.face([(x - s * 0.036, y, z) for z, y in pts], "stone_trim", 0.8, flip=s > 0)
    for z in np.arange(-d / 2 + 0.85, d / 2, 1.5) if arches else ():
        tall = min(2.5, h * (d / 2 - z - 0.6) / d - 0.75)
        if tall > 1.0:
            for s in (-1, 1):
                with m.at(s * w / 2, 0, z, ry=90 * s):
                    blind_arch(m, 0.9, tall, border=0.12, columns=False)
    if back:
        m.quad((w / 2, 0, -d / 2), (-w / 2, 0, -d / 2), (-w / 2, h, -d / 2), (w / 2, h, -d / 2), side, color)


def kicker(m, outline, width, mat="planks", side="timber", trim="iron", cloth=None):
    """A curved launch ramp of bent boards on ribs."""
    w = width / 2
    pts = outline
    top = pts[-2:]
    curve = [vec(0, y, z) for z, y in pts[:-1]]
    ways = [unit(b - a) for a, b in zip(curve, curve[1:])]
    ways = [unit(a + b) for a, b in zip(ways[:1] + ways, ways + ways[-1:])]
    rib = [p - np.array([0, -w_[2], w_[1]]) * 0.085 for p, w_ in zip(curve, ways)]  # The middle of the bent rib, under the boards
    for i, ((z0, y0), (z1, y1)) in enumerate(zip(pts, pts[1:])):
        cuts = [-w, float(R.uniform(-0.5, 0.5)) * w, w]
        for a, b in zip(cuts, cuts[1:]):
            m.quad((a, y0, z0), (b, y0, z0), (b, y1, z1), (a, y1, z1), mat, shade(0.72), grain=(1, 0, 0))
        for x in (-w + 0.12, w - 0.12):
            n = unit(np.cross(vec(1, 0, 0), vec(0, y1 - y0, z1 - z0))) * 0.006
            m.quad(vec(x - 0.06, y0, z0) + n, vec(x + 0.06, y0, z0) + n, vec(x + 0.06, y1, z1) + n, vec(x - 0.06, y1, z1) + n, trim, shade(0.9))
        for s in (-1, 1):
            m.face([(s * w, 0, z0), (s * w, 0, z1), (s * w, y1, z1), (s * w, y0, z0)], "planks", 0.75, flip=s < 0, grain=(0, 1, 0))
            if i < len(pts) - 2:  # The bent rib along the edge
                over = vec(s * (w + 0.015), 0.03 * (i == 0), 0)
                m.beam(rib[i] + over, rib[i + 1] + over, 0.07, 0.17, side, 0.9)
    h = pts[-1][1]
    foot = pts[0][0]
    for s in (-1, 1):
        for z in np.arange(0.12, foot * 0.75, 0.85):
            y = np.interp(z, [p[0] for p in pts[::-1]], [p[1] for p in pts[::-1]])
            bar(m, s * w - (0.045 if s < 0 else 0), s * w + (0.045 if s > 0 else 0), 0, max(0.1, y - 0.12), z - 0.07, z + 0.07, side, shade(0.85), 0.01, "-y", (0, 1, 0))
        bar(m, s * w - (0.05 if s < 0 else 0), s * w + (0.05 if s > 0 else 0), 0, 0.14, 0, foot * 0.8, side, shade(0.85), 0.01, "-y", (0, 0, 1))
    m.quad((w, 0, 0), (-w, 0, 0), (-w, h, 0), (w, h, 0), "planks", 0.72, grain=(1, 0, 0))
    with m.at(ry=180):
        for x in np.linspace(-w + 0.1, w - 0.1, max(2, round(width / 1.4) + 1)):
            bar(m, x - 0.09, x + 0.09, 0, h - 0.02, 0, 0.06, side, shade(0.85), 0.014, "-z", (0, 1, 0))
        bar(m, -w, w, h * 0.45, h * 0.45 + 0.16, 0, 0.05, side, shade(0.85), 0.014, "-z", (1, 0, 0))
        if cloth:
            with m.at(0, h - 0.12, 0.06):
                banner(m, min(1.5, width * 0.4), h * 0.72, cloth, rod=False)


# --- Cloth, chains, light ---

def emblem(m, r, mat="gold"):
    """Thornwick's own sign: a ring with wings and a thorn."""
    molding(m, circle(r * 0.40, n=12), circle(r * 0.55, n=12), 0.014, mat, closed=True)
    m.face([(-r * 0.10, -r * 0.5, 0.012), (0, -r * 1.05, 0.012), (r * 0.10, -r * 0.5, 0.012), (0, r * 0.36, 0.012)], mat)
    for s in (-1, 1):
        for k, (reach, lift) in enumerate(((1.25, 0.62), (1.10, 0.28), (0.88, -0.02))):
            pts = [(s * r * 0.55, r * (0.20 - 0.17 * k)), (s * r * reach, r * lift), (s * r * reach * 0.92, r * (lift + 0.20)), (s * r * 0.50, r * (0.36 - 0.17 * k))]
            m.face([(x, y, 0.012) for x, y in pts], mat, flip=s < 0)


def banner(m, w, h, mat="cloth_red", rod=True, sign=True, both=False, tails=2, out=0.03):
    """Hangs down from its origin with soft folds."""
    nx, ny = 14, 8
    phase, wave = float(R.uniform(0, 6)), 0.024
    z = lambda x, y: out + wave * (1 + 0.7 * math.sin(x / w * 13 + phase + y * 0.7) + 0.3 * math.sin(x / w * 27 - phase + y * 1.9)) * min(1.0, 0.25 - y / h)
    end = lambda x: -h + (0.13 * h * (1 - abs(2 * abs(x) / (w / 2) - 1)) * -1 + 0.13 * h * 0.5 if tails == 2 else 0.22 * h * abs(x) / (w / 2) - 0.06 * h)
    xs = [-w / 2 + w * i / nx for i in range(nx + 1)]
    p = lambda i, j: vec(xs[i], end(xs[i]) * j / ny, z(xs[i], end(xs[i]) * j / ny))

    def bend(i, j):
        e = 0.01
        x, y = xs[i], end(xs[i]) * j / ny
        return unit(vec(-(z(x + e, y) - z(x - e, y)) / (2 * e), -(z(x, y + e) - z(x, y - e)) / (2 * e), 1))

    for i in range(nx):
        edge = i in (0, nx - 1)
        for j in range(ny):
            ids = [(i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j)]
            what = "cloth_cream" if edge or j == ny - 1 else mat
            m.face([p(*q) for q in ids], what, normals=[bend(*q) for q in ids])
            if both:
                m.face([p(*q) for q in ids[::-1]], what, normals=[-bend(*q) for q in ids[::-1]])
    if sign:
        with m.at(0, -h * 0.40, out + 2 * wave + 0.004):
            emblem(m, w * 0.27)
            for y in (h * 0.24, -h * 0.26):
                m.face([(-w * 0.32, y - 0.02, 0), (w * 0.32, y - 0.02, 0), (w * 0.32, y + 0.02, 0), (-w * 0.32, y + 0.02, 0)], "gold")
        if both:
            with m.at(0, -h * 0.40, out - 0.006, ry=180):
                emblem(m, w * 0.27)
    if rod:
        m.tube([(-w / 2 - 0.12, 0, out + 0.02), (w / 2 + 0.12, 0, out + 0.02)], 0.022, "timber", sides=6)
        for s in (-1, 1):
            with m.at(s * (w / 2 + 0.13), 0, out + 0.02):
                m.sphere(0.042, "gold", sides=6, rings=4)


def drape(m, w, h, mat="cloth_red", swags=4, out=0.02):
    """Cloth hung in bows along an edge, with a gold hem."""
    each = w / swags
    for k in range(swags):
        x0 = -w / 2 + each * k
        n = 8
        for i in range(n):
            a, b = i / n, (i + 1) / n
            dip = lambda t: h * (0.55 + 0.45 * math.sin(math.pi * t))
            z = lambda t: out + 0.045 * math.sin(math.pi * t) + 0.012 * math.cos(t * 6 * math.pi)
            pa, pb = x0 + each * a, x0 + each * b
            m.quad((pa, -dip(a), z(a)), (pb, -dip(b), z(b)), (pb, 0, out), (pa, 0, out), mat, 0.86 + 0.14 * math.sin(math.pi * (a + 0.1)))
            m.quad((pa, -dip(a) - 0.05, z(a)), (pb, -dip(b) - 0.05, z(b)), (pb, -dip(b), z(b)), (pa, -dip(a), z(a)), "gold")
    for k in range(swags + 1):
        with m.at(-w / 2 + each * k, -h * 0.02, out + 0.03):
            m.sphere(0.07, "gold", sides=7, rings=5)
            m.lathe([(0.05, -h * 0.62), (0.03, -h * 0.4), (0.045, 0)], mat, 0.8, 6)


def chain(m, a, b, sag=0.0, thick=0.05, link=None):
    """Links that stand crosswise in turn. For looks: you go through a chain."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    link = link or thick * 3.2
    n = max(2, round(float(np.linalg.norm(b - a)) * (1 + sag * 0.02) / link))
    p = lambda t: a + (b - a) * t - UP * sag * 4 * t * (1 - t)
    for i in range(n):
        q0, q1 = p(i / n), p(min(1.0, (i + 1.0) / n))
        way = unit(q1 - q0)
        side = np.cross(way, UP)
        side = unit(side) if np.linalg.norm(side) > 0.05 else vec(1, 0, 0)
        over = np.cross(side, way)
        out = (side if i % 2 else over) * thick * 0.42
        long = way * float(np.linalg.norm(q1 - q0)) * 0.12
        up = over if i % 2 else side
        for s in (-1, 1):
            m.beam(q0 - long + out * s, q1 + long + out * s, thick * 0.3, thick * 0.3, "iron", up=up, skip="+y-y")


def flame(m, h=0.11):
    m.lathe([(0, 0), (h * 0.22, h * 0.28), (h * 0.14, h * 0.6), (0, h)], "flame", 1.0, 5, caps=False)


def candle(m, h=0.22, r=0.03):
    m.lathe([(r * 1.5, 0), (r * 1.15, h * 0.06), (r, h * 0.12), (r, h * 0.96), (r * 0.6, h)], "cloth_cream", 1.0, 6)
    with m.at(0, h, 0):
        flame(m)


def lantern(m, s=0.32, h=0.46):
    """Hangs from its origin."""
    with m.at(0, -h - 0.16, 0):
        m.box((s, 0.03, s), "iron", bevel=0.006)
        with m.at(0, 0.03, 0):
            m.box((s * 0.72, h * 0.72, s * 0.72), "window_warm", skip="-y+y")
            for x in (-1, 1):
                for z in (-1, 1):
                    with m.at(x * s * 0.42, 0, z * s * 0.42):
                        m.box((0.025, h * 0.74, 0.025), "iron", skip="-y+y")
            for ry in (0, 90, 180, 270):
                with m.at(0, h * 0.36, 0, ry=ry):
                    bar(m, -s * 0.42, s * 0.42, -0.01, 0.01, s * 0.38, s * 0.42, "iron", skip="-z+x-x")
        with m.at(0, h * 0.76, 0):
            m.lathe([(s * 0.78, 0), (s * 0.78, 0.02), (s * 0.3, h * 0.24), (s * 0.12, h * 0.27), (0.02, h * 0.36)], "iron", 1.0, 4, False, 45)
        ring = [(0, h * 1.12 + math.cos(t) * 0.05 + 0.05, math.sin(t) * 0.05) for t in np.linspace(0, 2 * math.pi, 9)]
        m.tube(ring, 0.009, "iron", sides=4, caps=False)


def wall_lantern(m, reach=0.42, s=0.26):
    """An iron arm with a lantern on it."""
    bar(m, -0.05, 0.05, -0.28, 0.16, 0, 0.025, "iron", bevel=0.006, skip="-z")
    m.tube([(0, 0.06, 0), (0, 0.10, reach * 0.55), (0, 0.06, reach)], 0.016, "iron", sides=5)
    m.tube(smooth([(0, -0.22, 0), (0, -0.16, reach * 0.35), (0, 0.06, reach * 0.62)], 3), 0.012, "iron", sides=5)
    with m.at(0, 0.02, reach):
        lantern(m, s, s * 1.4)


def chandelier(m, r=0.62, drop=0.9, arms=8):
    """An iron ring with candles, on three chains from a ceiling."""
    with m.at(0, -drop, 0):
        for y in (0.0, 0.055):
            ring = [(math.sin(t) * r, y, math.cos(t) * r) for t in np.linspace(0, 2 * math.pi, 25)]
            m.tube(ring, 0.018, "iron", sides=5, caps=False)
        for i in range(4):
            t = math.pi * i / 4
            m.beam((math.sin(t) * -r, 0.02, math.cos(t) * -r), (math.sin(t) * r, 0.02, math.cos(t) * r), 0.03, 0.02, "iron") if i % 2 == 0 else None
        for i in range(arms):
            t = 2 * math.pi * i / arms
            with m.at(math.sin(t) * r, 0.06, math.cos(t) * r):
                m.lathe([(0.02, 0), (0.06, 0.03)], "iron", 1.0, 6)
                with m.at(0, 0.03, 0):
                    candle(m, float(R.uniform(0.10, 0.2)), 0.026)
    for i in range(3):
        t = 2 * math.pi * i / 3 + 0.3
        chain(m, (math.sin(t) * r, -drop + 0.05, math.cos(t) * r), (0, 0, 0), thick=0.03)


# --- Things ---

def crate(m, size, color=1.0, iron=True):
    """A box of boards in a frame, exactly as big as its solid."""
    w, h, d = size
    t = min(0.11, min(size) * 0.14)
    tone = np.multiply(color, shade(0.85))
    m.box((w - 0.05, h - 0.03, d - 0.05), "planks", tone, skip="-y", grain=(0, 1, 0) if R.random() < 0.4 else (1, 0, 0))
    for sx in (-1, 1):
        for sz in (-1, 1):
            with m.at(sx * (w / 2 - t / 2), 0, sz * (d / 2 - t / 2)):
                m.box((t, h, t), "timber", shade(0.9), 0.01, (0, 1, 0), skip="-y")
    for y in (0, h - t):
        for s in (-1, 1):
            bar(m, -w / 2 + t, w / 2 - t, y, y + t, s * d / 2 - (t if s > 0 else 0), s * d / 2 + (t if s < 0 else 0), "timber", shade(0.9), 0.01, "+x-x", (1, 0, 0))
            bar(m, s * w / 2 - (t if s > 0 else 0), s * w / 2 + (t if s < 0 else 0), y, y + t, -d / 2 + t, d / 2 - t, "timber", shade(0.9), 0.01, "+z-z", (0, 0, 1))
    flip = R.random() < 0.5

    def cross(wide, i):
        a, b = wide / 2 - t, h - t
        if a > 0.2 and h > 0.5:
            s = 1 if (i % 2 == 0) == flip else -1
            m.beam((-s * a, t, -0.016), (s * a, b, -0.016), 0.03, t * 0.85, "timber", shade(0.9), skip="+y-y")
    around(m, w, d, cross)
    if iron:
        for sx in (-1, 1):
            for sz in (-1, 1):
                for y in (0.0, h - 0.13):
                    with m.at(sx * (w / 2 - 0.06), y + 0.003, sz * (d / 2 - 0.06)):
                        m.box((0.13, 0.13, 0.13), "iron", skip="-y")


def chest(m, size, color=1.0):
    """An iron-bound chest with a lock."""
    w, h, d = size
    lid = h * 0.68
    m.box((w, h, d), "planks", np.multiply(color, shade(0.8)), 0.05, (1, 0, 0), skip="-y")
    band(m, w, d, lid - 0.035, 0.07, 0.012, "timber", bevel=0.008)
    n = max(2, round(w / 0.6))
    for i in range(n + 1):
        x = -w / 2 + 0.1 + (w - 0.2) * i / n
        for s in (-1, 1):
            bar(m, x - 0.04, x + 0.04, 0, h - 0.04, s * d / 2 - 0.012, s * d / 2 + 0.012, "iron", skip="-y")
        bar(m, x - 0.04, x + 0.04, h - 0.01, h + 0.008, -d / 2 + 0.05, d / 2 - 0.05, "iron", skip="-y")
    for s in (-1, 1):
        bar(m, -0.11, 0.11, lid - 0.16, lid + 0.12, s * d / 2 - 0.02 * (s < 0) - 0.008, s * d / 2 + 0.02 * (s > 0) + 0.008, "gold", bevel=0.01)
        with m.at(0, lid - 0.02, s * (d / 2 + 0.03)):
            m.box((0.03, 0.06, 0.012), "void")
    for s in (-1, 1):
        with m.at(s * w / 2, lid * 0.55, 0):
            m.tube(smooth([(0, 0.05, -0.16), (s * 0.05, -0.02, -0.1), (s * 0.05, -0.02, 0.1), (0, 0.05, 0.16)], 3), 0.015, "iron", sides=5)


def cargo(m, size, seed=0):
    """Fills a block with crates and chests of different sizes. All reach its top."""
    w, h, d = size
    r = np.random.default_rng(seed)

    def fill(x0, x1, y0, y1, z0, z1):
        a, b, c = x1 - x0, y1 - y0, z1 - z0
        if max(a, c) > 1.55 or (max(a, c) > 1.2 * min(a, c) + 0.3 and r.random() < 0.6):
            cut = float(r.uniform(0.4, 0.6))
            if a >= c:
                fill(x0, x0 + a * cut - 0.01, y0, y1, z0, z1), fill(x0 + a * cut + 0.01, x1, y0, y1, z0, z1)
            else:
                fill(x0, x1, y0, y1, z0, z0 + c * cut - 0.01), fill(x0, x1, y0, y1, z0 + c * cut + 0.01, z1)
        elif b > 1.05 and r.random() < 0.65:
            cut = float(r.uniform(0.42, 0.6))
            fill(x0, x1, y0, y0 + b * cut, z0, z1), fill(x0, x1, y0 + b * cut, y1, z0, z1)
        else:
            tint = (1, float(r.uniform(0.86, 1)), float(r.uniform(0.75, 1)))
            with m.at((x0 + x1) / 2, y0, (z0 + z1) / 2):
                (chest if b < 0.8 and r.random() < 0.55 else crate)(m, (a, b, c), tint)
    fill(-w / 2, w / 2, 0, h, -d / 2, d / 2)


def barrel(m, r, h, sides=12, color=1.0):
    """r is its widest. The solid is a drum with the same number of sides."""
    tone = np.multiply(color, shade(0.85))
    m.lathe([(r * 0.86, 0), (r * 0.95, h * 0.2), (r, h * 0.42), (r, h * 0.58), (r * 0.95, h * 0.8), (r * 0.86, h), (r * 0.78, h), (r * 0.78, h - 0.05), (0, h - 0.05)], "planks", tone, sides, caps=False)
    for y, q in ((0.03, 0.88), (h * 0.22, 0.965), (h * 0.72, 0.985), (h - 0.09, 0.885)):
        m.lathe([(r * q + 0.012, y), (r * q + 0.016, y + 0.06)], "iron", 1.0, sides, caps=False)


def sack(m, r, h, color=1.0):
    """Full of something, tied at the top."""
    tone = np.multiply((0.86, 0.80, 0.68), color)
    m.lathe([(r * 0.8, 0), (r, h * 0.16), (r * 0.97, h * 0.42), (r * 0.72, h * 0.68), (r * 0.24, h * 0.83), (r * 0.2, h * 0.87), (r * 0.42, h), (r * 0.1, h * 0.95)], "cloth_cream", tone, 10, caps=False)
    with m.at(0, h * 0.835, 0):
        m.lathe([(r * 0.27, 0), (r * 0.27, h * 0.045)], "timber", 1.0, 8, caps=False)


BOOKS = ["cloth_red", "cloth_blue", "timber", "planks", "cloth_cream", "copper", "cloth_red", "timber"]


def books(m, w, high, deep=0.2):
    """A row of books on a shelf, their backs to +Z at z 0."""
    x = -w / 2 + 0.01
    while x < w / 2 - 0.05:
        kind = R.random()
        if kind < 0.05:  # A gap, or something that lies there
            x += float(R.uniform(0.08, 0.2))
            continue
        if kind < 0.09 and x < w / 2 - 0.36:
            y = 0.0
            for _ in range(3):
                t = float(R.uniform(0.035, 0.06))
                bar(m, x, x + float(R.uniform(0.24, 0.32)), y, y + t, -deep, -0.02, BOOKS[int(R.integers(8))], shade(0.6), skip="-z-y")
                y += t
            x += 0.34
            continue
        t, h, back = float(R.uniform(0.035, 0.085)), high * float(R.uniform(0.62, 0.95)), float(R.uniform(0.0, 0.04))
        mat, tone = BOOKS[int(R.integers(8))], np.multiply(shade(0.55), (1, shade(0.9), shade(0.85)))
        bar(m, x, x + t, 0, h, -deep, -back, mat, tone, skip="-z-y")
        if t > 0.05:
            for y in (h * 0.16, h * 0.8):
                m.quad((x, y, 0.002 - back), (x + t, y, 0.002 - back), (x + t, y + 0.014, 0.002 - back), (x, y + 0.014, 0.002 - back), "gold")
        x += t + 0.003


def bookcase(m, w, h, d, sides=(1,), color=1.0):
    """A shelf that fills its block. sides says which faces have books: 1 is +Z, -1 the back."""
    t = 0.06
    bar(m, -w / 2, -w / 2 + t, 0, h, -d / 2, d / 2, "timber", shade(0.9), 0.008, "-y", (0, 1, 0))
    bar(m, w / 2 - t, w / 2, 0, h, -d / 2, d / 2, "timber", shade(0.9), 0.008, "-y", (0, 1, 0))
    bar(m, -w / 2 + t, w / 2 - t, 0, 0.12, -d / 2 + 0.02, d / 2 - 0.02, "timber", shade(0.9), skip="-y+x-x")
    bar(m, -w / 2 + t, w / 2 - t, h - 0.1, h, -d / 2, d / 2, "timber", shade(0.9), 0.008, "+x-x")
    if len(sides) == 1:
        middle = -sides[0] * (d / 2 - 0.02)
        for back in (False, True):
            m.quad((-w / 2 + t, 0.1, middle), (w / 2 - t, 0.1, middle), (w / 2 - t, h - 0.1, middle), (-w / 2 + t, h - 0.1, middle), "planks", 0.55, flip=back)
    rows = max(1, round((h - 0.2) / 0.40))
    step = (h - 0.22) / rows
    posts = max(1, round(w / 1.3))
    for s in sides:
        with m.at(ry=0 if s > 0 else 180):
            face = d / 2 - 0.02
            deep = min(0.24, d / 2 - 0.02 if len(sides) > 1 else d - 0.06)
            for k in range(posts):
                x0 = -w / 2 + t + (w - 2 * t) * k / posts
                x1 = -w / 2 + t + (w - 2 * t) * (k + 1) / posts
                if k:
                    bar(m, x0 - 0.02, x0 + 0.02, 0.12, h - 0.1, face - deep, face + 0.005, "timber", shade(0.9), skip="-z-y+y", grain=(0, 1, 0))
                for i in range(rows):
                    y = 0.12 + i * step
                    if i:
                        bar(m, x0, x1, y - 0.025, y, face - deep, face, "timber", shade(0.9), skip="-z+x-x", grain=(1, 0, 0))
                    with m.at((x0 + x1) / 2, y, face - 0.012):
                        books(m, x1 - x0 - 0.05, step - 0.05, deep - 0.03)
    if len(sides) > 1:
        m.quad((-w / 2 + t, 0.1, 0.004), (w / 2 - t, 0.1, 0.004), (w / 2 - t, h - 0.1, 0.004), (-w / 2 + t, h - 0.1, 0.004), "planks", 0.5)
        m.quad((w / 2 - t, 0.1, -0.004), (-w / 2 + t, 0.1, -0.004), (-w / 2 + t, h - 0.1, -0.004), (w / 2 - t, h - 0.1, -0.004), "planks", 0.5)


def feast(m, size, cloth="cloth_red"):
    """A table with a cloth down to the floor, and what is on it."""
    w, h, d = size
    m.box((w - 0.02, h - 0.01, d - 0.02), "cloth_cream", 0.95, skip="-y")
    long = w > d

    def folds(wide, i):
        n = max(4, round(wide / 0.16))
        for k in range(n):
            x = -wide / 2 + wide * (k + 0.5) / n
            m.face([(x - wide / n / 2, 0, -0.008), (x, 0, 0.02), (x, h - 0.05, 0.0), (x - wide / n / 2, h - 0.05, -0.008)], "cloth_cream", 0.95)
            m.face([(x, 0, 0.02), (x + wide / n / 2, 0, -0.008), (x + wide / n / 2, h - 0.05, -0.008), (x, h - 0.05, 0.0)], "cloth_cream", 0.82)
    around(m, w, d, folds)
    r = 0.24 * min(w, d)
    with m.at(0, h, 0):
        f = 0.004
        if long:
            m.quad((-w / 2, f, r), (w / 2, f, r), (w / 2, f, -r), (-w / 2, f, -r), cloth)
        else:
            m.quad((-r, f, d / 2), (r, f, d / 2), (r, f, -d / 2), (-r, f, -d / 2), cloth)
        L = (w if long else d) / 2
        for q in np.arange(-L + 0.35, L - 0.2, 0.62):
            for s in (-1, 1):
                x, z = (q, s * min(w, d) * 0.34) if long else (s * min(w, d) * 0.34, q)
                with m.at(x, 0.004, z):
                    m.lathe([(0.06, 0), (0.13, 0.018), (0.12, 0.018), (0.05, 0.008), (0, 0.008)], "gold", 1.0, 10, caps=False)
                    with m.at(0.02, 0.0, 0.24):
                        m.lathe([(0.03, 0), (0.008, 0.02), (0.01, 0.06), (0.04, 0.09), (0.038, 0.13), (0.03, 0.09), (0, 0.075)], "gold", 0.9, 7, caps=False)
        with m.only("Clutter"):
            for q in np.arange(-L + 0.5, L - 0.3, 0.55):
                with m.at(q if long else float(D.uniform(-0.1, 0.1)), 0.004, float(D.uniform(-0.1, 0.1)) if long else q, ry=float(D.uniform(0, 360))):
                    dish(m, int(D.integers(5)))
        for q in (-0.5, 0.5):
            with m.at(q * L if long else 0, 0.004, 0 if long else q * L):
                m.lathe([(0.09, 0), (0.02, 0.05), (0.02, 0.16), (0.05, 0.19)], "gold", 1.0, 8)
                with m.at(0, 0.18, 0):
                    candle(m, 0.17, 0.024)


def dish(m, kind):
    """What is served: a loaf, apples, a pie, a jug or a cheese."""
    if kind == 0:
        with m.at(0, 0.0, 0):
            m.box((0.34, 0.016, 0.2), "timber", 0.9, 0.005, skip="-y")
        with m.at(0, 0.055, 0, basis=np.diag((1.0, 0.62, 0.55))):
            m.sphere(0.125, "planks", (1, 0.86, 0.6), 9, 6)
    elif kind == 1:
        m.lathe([(0.05, 0), (0.04, 0.02), (0.13, 0.07), (0.12, 0.07), (0.0, 0.035)], "timber", 1.0, 10, caps=False)
        for i in range(6):
            t = i * 1.05
            with m.at(0.065 * math.sin(t) * (i < 5), 0.08 + 0.035 * (i == 5), 0.065 * math.cos(t) * (i < 5)):
                m.sphere(0.037, "leaves" if i % 2 else "copper", (1, 0.75, 0.45), 7, 5)
    elif kind == 2:
        m.lathe([(0.1, 0), (0.14, 0.05), (0.145, 0.055), (0.11, 0.075), (0, 0.085)], "planks", (1, 0.84, 0.56), 12, caps=False)
    elif kind == 3:
        m.lathe([(0.05, 0), (0.075, 0.03), (0.08, 0.1), (0.045, 0.17), (0.055, 0.22), (0.045, 0.215), (0.0, 0.12)], "copper", 0.9, 10, caps=False)
        m.tube(smooth([(0.05, 0.19, 0), (0.12, 0.17, 0), (0.12, 0.09, 0), (0.075, 0.06, 0)], 3), 0.009, "copper", 0.9, 5, caps=False)
    else:
        m.lathe([(0.11, 0), (0.115, 0.03), (0.11, 0.075), (0, 0.078)], "cloth_cream", (1, 0.85, 0.5), 12, start=40, sweep=290, caps=False)


def shield(m, h=0.8, swords=True):
    """A shield on a wall, and two swords behind it."""
    if swords:
        for s in (-1, 1):
            way = unit(vec(s * 0.75, 1, 0))
            p = lambda t: way * t + vec(0, -0.05, 0.02)
            m.beam(p(-0.62), p(0.42), 0.045, 0.01, "steel", up=(0, 0, 1))
            m.beam(p(0.42) - vec(way[1], -way[0], 0) * 0.1, p(0.42) + vec(way[1], -way[0], 0) * 0.1, 0.03, 0.03, "gold", 1.0, 0.006, (0, 0, 1))
            m.tube([p(0.42), p(0.58)], 0.016, "timber", sides=6)
            with m.at(*p(0.6)):
                m.sphere(0.028, "gold", sides=7, rings=4)
    half = lambda y: 0.36 * h * (1.0 if y > 0.1 * h else math.sqrt(max(0.0, 1 - ((0.1 * h - y) / (0.6 * h)) ** 2)))
    ys = np.linspace(-0.49 * h, 0.5 * h, 9)
    bulge = lambda x: 0.03 + 0.055 * (1 - (x / (0.36 * h)) ** 2)
    for y0, y1 in zip(ys, ys[1:]):
        for i in range(8):
            a, b = i / 4 - 1, (i + 1) / 4 - 1
            q = [(t * half(y), y) for t, y in ((a, y0), (b, y0), (b, y1), (a, y1))]
            edge = i in (0, 7) or y1 == ys[-1]
            m.face([(x, y, bulge(x) + 0.008 * edge) for x, y in q], "iron" if edge else "steel", 0.95, normals=[(x * 2.6, 0, 1) for x, _ in q])
    with m.at(0, 0.06, bulge(0)):
        emblem(m, h * 0.2)


def armour(m, plume="cloth_red"):
    """An empty suit of armour with its sword, 2.1 m with the stone it stands on."""
    m.box((0.78, 0.2, 0.6), "stone_trim", 0.95, 0.03, skip="-y")
    with m.at(0, 0.2, 0):
        for s in (-1, 1):
            with m.at(s * 0.12, 0, 0):
                m.lathe([(0.07, 0), (0.075, 0.08), (0.06, 0.12), (0.085, 0.3), (0.065, 0.42), (0.085, 0.46), (0.075, 0.52), (0.105, 0.72), (0.10, 0.86)], "steel", shade(0.9), 9)
                with m.at(0, 0, 0.09):
                    m.box((0.12, 0.07, 0.22), "steel", 0.95, 0.03, skip="-y")
            with m.at(s * 0.27, 1.30, 0):
                m.sphere(0.12, "steel", shade(0.92), 9, 6)
            m.tube(smooth([(s * 0.29, 1.28, 0), (s * 0.34, 1.05, 0.04), (s * 0.22, 0.92, 0.2), (s * 0.04, 0.93, 0.27)], 3), 0.055, "steel", shade(0.9), 8)
            with m.at(s * 0.34, 1.05, 0.03):
                m.sphere(0.075, "steel", 1.0, 8, 5)
        m.lathe([(0.23, 0.72), (0.2, 0.84), (0.165, 0.94), (0.2, 1.06), (0.235, 1.2), (0.2, 1.34), (0.09, 1.4)], "steel", 0.98, 12)
        m.lathe([(0.17, 0.93), (0.175, 0.97)], "gold", 1.0, 12)
        with m.at(0, 1.38, 0.0):
            m.lathe([(0.09, 0), (0.115, 0.06), (0.125, 0.16), (0.11, 0.25), (0.06, 0.32), (0, 0.345)], "steel", 1.0, 12, caps=False)
            m.lathe([(0.129, 0.155), (0.129, 0.175)], "void", 1.0, 7, start=-70, sweep=140, caps=False)
            m.face([(-0.006, 0.02, 0.124), (0.006, 0.02, 0.124), (0.006, 0.15, 0.135), (-0.006, 0.15, 0.135)], "gold")
            for k in range(5):
                a, b = 0.6 - k * 0.42, 0.6 - (k + 1) * 0.42
                q = [(0, 0.19 + 0.15 * math.cos(t), 0.15 * math.sin(t)) for t in (a, b)] + [(0, 0.19 + (0.27 - 0.02 * k) * math.cos(t), (0.27 - 0.02 * k) * math.sin(t)) for t in (b, a)]
                for flip in (False, True):
                    m.face([(0.012 * (1 if not flip else -1), y, z) for _, y, z in q], plume, shade(0.85), flip=flip)
        m.beam((0, 0.02, 0.29), (0, 0.86, 0.29), 0.05, 0.014, "steel", up=(0, 0, 1))
        m.beam((-0.15, 0.88, 0.29), (0.15, 0.88, 0.29), 0.035, 0.035, "gold", bevel=0.008)
        m.tube([(0, 0.88, 0.29), (0, 1.06, 0.29)], 0.018, "timber", sides=6)
        with m.at(0, 1.08, 0.29):
            m.sphere(0.032, "gold", sides=7, rings=5)


def gargoyle(m, s=1.0):
    """Leans out of a wall and looks down."""
    mat = "stone_dark"
    with m.at(scale=s):
        m.box((0.42, 0.18, 0.3), mat, 1.0, 0.03)
        m.tube(smooth([(0, 0.16, -0.05), (0, 0.42, 0.12), (0, 0.5, 0.42), (0, 0.44, 0.72)], 4), 0.15, mat, 1.0, 8)
        with m.at(0, 0.42, 0.82):
            m.sphere(0.17, mat, 1.0, 8, 6)
            with m.at(0, -0.06, 0.13, basis=turn((1, 0, 0), 100)):
                m.lathe([(0.11, 0), (0.07, 0.17), (0, 0.19)], mat, 0.9, 7, caps=False)
            for x in (-1, 1):
                m.tube(smooth([(x * 0.09, 0.12, -0.02), (x * 0.16, 0.26, -0.08), (x * 0.14, 0.36, -0.2)], 3), 0.032, mat, 0.9, 5)
                with m.at(x * 0.07, 0.05, 0.145):
                    m.sphere(0.022, "flame", sides=5, rings=4)
        for x in (-1, 1):
            m.tube(smooth([(x * 0.13, 0.3, 0.2), (x * 0.24, 0.24, 0.42), (x * 0.17, 0.02, 0.4)], 3), 0.05, mat, 0.95, 6)
            wing = [(x * 0.1, 0.5, 0.15), (x * 0.55, 0.95, -0.1), (x * 0.72, 0.62, -0.12), (x * 0.56, 0.52, -0.05), (x * 0.5, 0.3, -0.02), (x * 0.3, 0.36, 0.08)]
            for flip in (False, True):
                m.face([wing[0], wing[1], wing[2], wing[3]], mat, 0.9, flip=flip)
                m.face([wing[0], wing[3], wing[4], wing[5]], mat, 0.85, flip=flip)


def bell(m, r=0.9, h=1.3):
    """Hangs from its origin."""
    m.lathe([(r * 0.94, -h), (r, -h * 0.97), (r * 0.86, -h * 0.80), (r * 0.66, -h * 0.45), (r * 0.56, -h * 0.2), (r * 0.40, -h * 0.06), (0, 0)], "gold", (0.82, 0.76, 0.66), 24, caps=False)
    m.lathe([(0, -0.05), (r * 0.36, -h * 0.1), (r * 0.52, -h * 0.25), (r * 0.62, -h * 0.5), (r * 0.82, -h * 0.82), (r * 0.94, -h)][::-1], "gold", 0.35, 24, caps=False)
    for y in (-h * 0.86, -h * 0.40, -h * 0.34):
        q = float(np.interp(-y / h, [0.2, 0.45, 0.8, 0.97], [0.56, 0.66, 0.86, 1.0])) * r
        m.lathe([(q, y), (q + 0.02, y + 0.02), (q, y + 0.045)], "gold", 0.95, 24, caps=False)
    m.tube([(0, -0.1, 0), (0, -h * 1.02, 0)], 0.03, "iron", sides=6)
    with m.at(0, -h * 1.05, 0):
        m.sphere(0.11, "iron")


def wheel(m, r, t=0.08):
    """A cart wheel standing in the X-Y plane."""
    molding(m, circle(r * 0.84, n=18), circle(r, n=18), t / 2, "timber", closed=True)
    with m.at(ry=180):
        molding(m, circle(r * 0.84, n=18), circle(r, n=18), t / 2, "timber", closed=True)
    m.strip(circle(r, n=18), circle(r + 0.015, n=18), -t * 0.45, t * 0.45, "iron", closed=True)
    for i in range(10):
        t0 = 2 * math.pi * i / 10
        m.beam((0, 0, 0), (math.cos(t0) * r * 0.86, math.sin(t0) * r * 0.86, 0), 0.045, 0.05, "timber", shade(0.85), up=(0, 0, 1))
    with m.at(0, 0, -t, basis=turn((1, 0, 0), 90)):
        m.lathe([(r * 0.17, 0), (r * 0.2, t), (r * 0.17, 2 * t)], "timber", 0.9, 9)


def rug(m, w, d, mat="cloth_red"):
    """A carpet with borders and fringes, centred on its origin."""
    f = 0.006
    flat = lambda a, b, y, what, tone=1.0: m.quad((-a, y, b), (a, y, b), (a, y, -b), (-a, y, -b), what, tone)
    a, b = w / 2, d / 2
    flat(a, b, f, mat, 0.8), flat(a - 0.12, b - 0.12, f + 0.003, "gold", 0.9), flat(a - 0.18, b - 0.18, f + 0.006, mat, 1.0)
    flat(a - 0.42, b - 0.42, f + 0.009, "cloth_cream", 0.85), flat(a - 0.47, b - 0.47, f + 0.012, mat, 0.7)
    m.quad((-a, 0, b), (a, 0, b), (a, f, b), (-a, f, b), mat, 0.7), m.quad((a, 0, -b), (-a, 0, -b), (-a, f, -b), (a, f, -b), mat, 0.7)
    with m.at(0, f + 0.012, 0, basis=turn((1, 0, 0), -90)):
        emblem(m, min(w, d) * 0.24)
        for sx in (-1, 1):
            for sy in (-1, 1):
                molding(m, circle(0.09, sx * (a - 0.3), sy * (b - 0.3), 4), circle(0.13, sx * (a - 0.3), sy * (b - 0.3), 4), 0.004, "gold", closed=True)
    for s in (-1, 1):
        for i in range(int(w / 0.07)):
            x = -a + 0.035 + i * 0.07
            z0, z1 = sorted((s * b, s * (b + 0.09)))
            m.quad((x - 0.02, 0.004, z1), (x + 0.02, 0.004, z1), (x + 0.02, 0.004, z0), (x - 0.02, 0.004, z0), "cloth_cream", shade(0.8))


# --- Green ---

def ivy(m, w, h, count=320, seed=0, spread=0.0):
    """Climbs up a wall from the ground, dense below and in fingers above. From far away
    fewer and larger leaves do."""
    r = np.random.default_rng(seed)
    stems = [[(float(r.uniform(-w / 2, w / 2)) * 0.5, 0.0)] for _ in range(7)]
    for stem in stems:
        lean = float(r.uniform(-0.5, 0.5))
        reach = h * float(r.uniform(0.45, 1.0))
        while stem[-1][1] < reach:
            lean = 0.8 * lean + float(r.uniform(-0.25, 0.25))
            x, y = stem[-1]
            stem.append((min(w / 2, max(-w / 2, x + lean * 0.3)), y + 0.28))
        m.tube([(x, y, 0.015) for x, y in stem], 0.014, "timber", 0.9, 4)
    for tier, many, big in (("Clutter", count * 5, 1.0), ("Far", count, 1.9)):
        with m.only(tier):
            for _ in range(many):
                stem = stems[int(r.integers(7))]
                x, y = stem[int(len(stem) * float(r.random()) ** 1.25)]
                loose_ = max(0.06, 0.30 * (1.15 - y / (h * 1.1)) + spread)
                out = abs(float(r.normal(0, 1)))  # Thick along the stem, thin beside it
                x, y = x + loose_ * out * (1 if r.random() < 0.5 else -1), max(0.04, y + float(r.normal(0, 0.18)))
                deep = float(r.uniform(0.02, 0.02 + 0.09 * math.exp(-0.5 * out)))
                leaf(m, vec(x, y, deep), float(r.uniform(0.07, 0.12)) * big, r, 0.6 + 4.5 * deep)


def leaf(m, at, s, r, light=1.0):
    """Two bent halves. Light ones between dark ones, or it is one green spot."""
    mat = "grass" if r.random() < 0.55 else "leaves"
    spin = turn((0, 0, 1), float(r.uniform(-70, 70)) + 180) @ turn((1, 0, 0), float(r.uniform(10, 40)))
    p = lambda x, y, z: at + spin @ vec(x * s, y * s, z * s)
    tone = float(r.uniform(0.6, 1.0)) * min(1.0, light)
    m.face([p(0, -0.6, 0), p(0.75, 0.0, 0.22), p(0.35, 0.65, 0.12), p(0, 1.0, 0)], mat, tone)
    m.face([p(0, -0.6, 0), p(0, 1.0, 0), p(-0.35, 0.65, 0.12), p(-0.75, 0.0, 0.22)], mat, tone * 0.85)


def hedge(m, size, seed=0):
    """Clipped, but it grows: uneven, round at its edges, with leaves standing out of it."""
    w, h, d = size
    r = np.random.default_rng(seed)
    a, b, c, e = r.uniform(0, 6, 4)
    bump = lambda p: (math.sin(p[0] * 3.1 + a + p[1] * 2.3) + math.sin(p[1] * 4.7 + b - p[2] * 3.9) + math.sin(p[2] * 5.3 + c + p[0] * 5.9) + 0.8 * math.sin(p[0] * 11 + e + p[1] * 9)) / 3.8
    soft, half = 0.13, vec(w / 2, h, d / 2)

    def skin(p):
        """Where that point of the block lies, which way it looks, and how deep it is."""
        inner = np.minimum(np.maximum(p, (-half[0] + soft, 0, -half[2] + soft)), (half[0] - soft, h - soft, half[2] - soft))
        way, k = unit(p - inner), bump(p)
        return inner + way * (soft - 0.02 + 0.035 * k), way, 0.8 + 0.25 * k

    def side(at, wide, high):
        nx, ny = round(wide / 0.17), round(high / 0.17)
        grid = [[skin(at(wide * (i / nx - 0.5), high * j / ny)) for i in range(nx + 1)] for j in range(ny + 1)]
        for j in range(ny):
            for i in range(nx):
                q = [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
                m.face([p for p, _, _ in q], "leaves", [np.ones(3) * max(0.25, t) for _, _, t in q], normals=[n for _, n, _ in q])
        with m.only("Clutter"):
            for _ in range(int(wide * high * 85)):
                p, n, t = skin(at(float(r.uniform(-wide / 2, wide / 2)), float(r.uniform(0.03, high))))
                with m.at(*p, basis=facing(n)):
                    leaf(m, vec(0, 0, float(r.uniform(-0.01, 0.03))), float(r.uniform(0.04, 0.085)), r, t + 0.25)
        for _ in range(int(wide * high * 2)):  # Roses
            p, n, _ = skin(at(float(r.uniform(-wide / 2, wide / 2)), float(r.uniform(0.3, high))))
            with m.at(*(p + n * 0.02), basis=facing(n) @ turn((1, 0, 0), 80)):
                m.lathe([(0.02, 0), (0.055, 0.03), (0.03, 0.05), (0.035, 0.06), (0, 0.05)], "cloth_red", float(r.uniform(0.8, 1)), 6, caps=False)
    for ry in (0, 90, 180, 270):
        wide, deep = (w, d) if ry % 180 == 0 else (d, w)
        side(lambda x, y, spin=yaw(ry), deep=deep: spin @ vec(x, y, deep / 2), wide, h)
    side(lambda x, y: vec(x, h, d / 2 - y), w, d)


def facing(n):
    """Turns what looks to +Z that way."""
    side = unit(np.cross(UP, n)) if abs(n[1]) < 0.95 else vec(1, 0, 0)
    return np.stack([side, np.cross(n, side), n], axis=1)


def litter(m, a, b, seed=0, thick=1.0, green=1.0, pebbles=1.0):
    """What gathers at the foot of a wall from a to b, given on the plan: tufts, moss,
    gravel and dry leaves. The wall is on the left, seen from a."""
    r = np.random.default_rng(900 + seed)
    a, b = vec(a[0], 0, a[1]), vec(b[0], 0, b[1])
    way = unit(b - a)
    off = np.cross(way, UP)
    long = float(np.linalg.norm(b - a))
    centres = r.uniform(0, long, max(2, round(long / 1.7)))  # In patches, not evenly
    near = lambda: float(np.clip(centres[int(r.integers(len(centres)))] + r.normal(0, 0.45), 0, long))
    spot = lambda reach: a + way * near() + off * (0.02 + abs(float(r.normal(0, reach))))
    with m.only("Clutter"):
        for _ in range(int(long * 3.2 * thick * green)):
            p = spot(0.10)
            with m.at(*p):
                grass(m, 1, r, lambda r: (0.0, 0.0), 1.35, 8)
        for _ in range(int(long * 2.6 * thick * green)):
            p, s = spot(0.08), float(r.uniform(0.04, 0.13))
            with m.at(*p, ry=float(r.uniform(0, 360)), basis=np.diag((1.0, 1.0, float(r.uniform(0.6, 1.0))))):
                m.lathe([(s, 0), (s * 0.8, s * 0.22), (s * 0.4, s * 0.36), (0, s * 0.4)], "leaves", np.array((0.75, 0.72, 0.42)) * float(r.uniform(0.6, 1)), 7, caps=False)
        for _ in range(int(long * 7 * thick * pebbles)):
            p, s = spot(0.2), float(r.uniform(0.008, 0.03))
            with m.at(*p, ry=float(r.uniform(0, 360))):
                m.lathe([(s, 0), (s * 0.75, s * 0.7), (0, s * 0.85)], "stone_trim", float(r.uniform(0.45, 0.85)), 5, False, caps=False)
        for _ in range(int(long * 2.5 * thick)):
            p, s = spot(0.25), float(r.uniform(0.03, 0.055))
            with m.at(p[0], 0.008, p[2], ry=float(r.uniform(0, 360)), basis=turn((1, 0, 0), float(r.uniform(-14, 14)))):
                m.face([(0, 0, s), (s * 0.55, 0.012, 0), (0, 0, -s), (-s * 0.55, 0.012, 0)], "timber", (1.0, float(r.uniform(0.6, 0.9)), 0.4))


def grass(m, count, r, spot, tall=1.0, blades=6):
    """Loose tufts. spot(r) gives where one stands."""
    for _ in range(count):
        x, z = spot(r)
        size = tall * float(r.uniform(0.6, 1.1))
        for _ in range(blades):
            t, h, lean = float(r.uniform(0, 6.28)), float(r.uniform(0.07, 0.17)) * size, float(r.uniform(0.02, 0.08)) * size
            a, side = vec(x + r.normal(0, 0.03), 0, z + r.normal(0, 0.03)), vec(math.cos(t), 0, math.sin(t)) * 0.009
            tip = a + vec(-math.sin(t) * lean, h, math.cos(t) * lean)
            tone = np.ones(3) * float(r.uniform(0.75, 1))
            m.face([a - side, a + side, tip], "grass", [tone * 0.65, tone * 0.65, tone], normals=[UP] * 3)
            m.face([a + side, a - side, tip], "grass", [tone * 0.65, tone * 0.65, tone], normals=[UP] * 3)
