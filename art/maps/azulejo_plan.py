"""The plan of Azulejo: where you can walk, what you can hide behind, and how
long each way takes. azulejo.py builds the map from it.

  python3 art/maps/azulejo_plan.py [picture.png]   measures the ways

Attackers start in the south (+Z), defenders in the north. The numbers that the
plan is measured against come from how Counter-Strike maps are laid out: three
lanes, a middle that joins both sites, three ways into each site, attackers at
a site in 15 to 20 seconds, defenders there first, and 10 to 15 seconds to
change sites.
"""
import heapq
import math
import sys

RUN = 4.7  # m/s, with a rifle in hand
SOUTH, NORTH, EAST, WEST = "south", "north", "east", "west"

# name: x0, x1, z0, z1, floor, and if it slopes, the height at the other end and
# towards which side it changes.
FLOORS = {
    # Attackers
    "attackers": (-6, 14, 35, 45, 0.0),
    "east street": (14, 26, 36, 42, 0.0),
    "east corner": (26, 35, 27, 42, 0.0),
    "long doors": (31, 35, 25, 27, 0.0),
    "west street": (-22, -6, 36, 42, 0.0),
    "courtyard": (-35, -22, 24, 42, 0.0),
    # A long
    "long": (28, 35, 4, 25, 0.0),
    "long corner": (22, 36, -4, 4, 0.0),
    "long ramp": (25, 30, -9, -4, 0.0, 1.5, NORTH),
    # The middle
    "upper street": (5, 11, 27, 35, 0.0),
    "bend": (-5, 11, 21.5, 27, 0.0),
    "mid street": (-5, 2.5, 14, 21.5, 0.0),
    "gate": (-4, 1, 12, 14, 0.0),
    "square": (-10, 8, -6, 12, 0.0),
    "north steps": (-7, -1, -12, -6, 0.0, 1.5, NORTH),
    "north landing": (-7, -1, -20, -12, 1.5),
    "short steps": (8, 12, -2, 2, 0.0, 1.5, EAST),
    "short": (12, 18, -6, 3, 1.5),
    "short door": (14, 17, -9, -6, 1.5),
    # Site A
    "site A": (13, 36, -25, -9, 1.5),
    # B alley, from the middle
    "alley door": (-12, -10, -2, 1, 0.0),
    "alley": (-16, -12, -17, 1, 0.0),
    "alley east door": (-18, -16, -15, -12, 0.0),
    # Cellar, the far west lane
    "cellar ramp": (-32, -28, 17, 24, 0.0, -1.5, NORTH),
    "cellar": (-34, -23, 4, 17, -1.5),
    "cellar link": (-16, -10, 5, 8, 0.0),
    "cellar link steps": (-23, -16, 5, 8, -1.5, 0.0, EAST),
    "cellar stairs": (-33, -29, -2, 4, -1.5, 0.0, NORTH),
    "cellar landing": (-34, -25, -7, -2, 0.0),
    "south opening": (-32, -27, -9, -7, 0.0),
    # Site B
    "site B": (-36, -18, -27, -9, 0.0),
    "north door": (-25, -20, -29, -27, 0.0),
    # Defenders
    "defenders": (-10, 12, -43, -33, 1.5),
    "spawn arch": (2, 8, -33, -30, 1.5),
    "arcade": (-8, 8, -30, -20, 1.5),
    "A lane": (12, 21, -39, -33, 1.5),
    "A gate": (14.5, 19, -33, -25, 1.5),
    "arcade east door": (8, 13, -24, -21, 1.5),
    "B steps": (-16, -10, -41, -36, 0.0, 1.5, EAST),
    "B lane": (-26, -16, -41, -36, 0.0),
    "B yard": (-26, -19, -36, -29, 0.0),
    "arcade west steps": (-12, -8, -24, -20, 0.0, 1.5, EAST),
    "alley top": (-16, -12, -24, -17, 0.0),
}

SITES = {"A": (20, 30, -21, -13), "B": (-32, -23, -22, -14)}
ATTACKERS = [(-3, 42.5), (0, 39.5), (3, 42.5), (6, 39.5), (9, 42.5), (12, 39.5), (-3, 37), (9, 37)]
DEFENDERS = [(-7, -41), (-4, -38), (-1, -41), (2, -38), (5, -41), (8, -38), (-7, -35.5), (8, -35.5)]

# What stands in the way: name, x, z, width, depth, height, turned. Up to 1.2 m
# you see over it when standing, above 1.9 m it hides you.
COVERS = [
    # Site A
    ("kiosk", 25, -18, 3.2, 3.2, 3.0, 45),
    ("planter", 20.5, -14.5, 3.4, 1.2, 1.1, 0),
    ("crates", 31.5, -12, 2.0, 2.0, 2.0, 0),
    ("crate", 33.2, -11.7, 1.1, 1.1, 1.1, 8),
    ("cart", 17.5, -17.5, 1.5, 2.8, 2.0, 0),
    ("planter", 32.5, -19, 1.2, 4.0, 1.1, 0),
    ("crate", 28, -22.5, 1.2, 1.2, 1.1, 12),
    # Site B
    ("oven", -27.5, -18, 3.0, 3.0, 2.8, 0),
    ("rack", -34, -17, 1.2, 4.0, 2.1, 0),
    ("crates", -23.5, -12.5, 2.2, 1.4, 1.1, 0),
    ("bench", -21.5, -21, 1.2, 3.2, 1.1, 0),
    ("pallet", -30.5, -24, 2.4, 1.6, 1.1, 0),
    ("post", -31.6, -22.3, 0.6, 0.6, 6.0, 0),
    ("post", -23.4, -14.0, 0.6, 0.6, 6.0, 0),
    ("post", -31.6, -14.0, 0.6, 0.6, 6.0, 0),
    ("post", -23.4, -22.3, 0.6, 0.6, 6.0, 0),
    ("rack", -31, -11.8, 3.0, 1.0, 2.1, 0),
    # The square
    ("fountain", -0.5, 3, 4.4, 4.4, 1.1, 0),
    ("stall", 5.5, 9, 2.0, 3.0, 2.2, 0),
    ("planter", -7.5, -1, 1.2, 3.4, 1.1, 0),
    ("crate", 4, -4.8, 1.3, 1.3, 1.1, 10),
    ("crate", 1.5, 23, 1.3, 1.3, 1.1, -8),
    # Long
    ("crates", 29.2, 17, 2.0, 2.0, 2.0, 0),
    ("planter", 34, 9, 1.2, 3.4, 1.1, 0),
    ("stall", 32, 0.5, 3.6, 2.0, 2.2, 0),
    ("barrels", 23.2, 2.8, 1.6, 1.6, 1.1, 0),
    # Short
    ("crate", 17.2, 1.8, 1.3, 1.3, 1.1, 0),
    # Cellar
    ("casks", -31.5, 12, 1.6, 5.0, 2.2, 0),
    ("casks", -26, 9, 1.6, 4.0, 2.2, 0),
    ("barrels", -33, 5, 1.2, 1.2, 1.1, 0),
    ("crate", -26, -3, 1.3, 1.3, 1.1, 6),
    # Alley
    ("crate", -15.2, -6, 1.2, 1.2, 1.1, 0),
    ("crates", -12.8, -11, 1.2, 2.0, 2.0, 0),
    # Streets of the defenders
    ("pillar", -5, -25, 0.7, 0.7, 4.5, 0),
    ("pillar", 0, -25, 0.7, 0.7, 4.5, 0),
    ("pillar", 5, -25, 0.7, 0.7, 4.5, 0),
    ("planter", -2.5, -21.5, 1.2, 1.2, 1.1, 0),
    ("crates", 19.6, -37.8, 1.6, 1.6, 2.0, 0),
    ("cart", -24.5, -33, 1.5, 2.8, 2.0, 0),
    # Streets of the attackers
    ("cart", -14, 37, 2.8, 1.5, 2.0, 0),
    ("crates", 28, 32, 2.0, 2.0, 2.0, 0),
    ("well", -28.5, 32, 2.4, 2.4, 1.1, 0),
]

# What is roofed: x0, x1, z0, z1, how high the ceiling is at most, and its form:
# a vault along x or z, or flat beams.
LIDS = [
    (-4, 1, 12, 14, 4.2, "z"), (31, 35, 25, 27, 3.8, "z"), (-32, -27, -9, -7, 3.6, "z"), (-25, -20, -29, -27, 3.6, "z"),
    (2, 8, -33, -30, 5.6, "z"), (14, 17, -9, -6, 4.9, "z"), (-12, -10, -2, 1, 3.3, "x"), (-18, -16, -15, -12, 3.3, "x"),
    (8, 13, -24, -21, 4.9, "x"), (-16, -10, 5, 8, 3.0, "x"), (-23, -16, 5, 8, 3.0, "x"),
    (-34, -23, 4, 17, 2.1, "flat"), (-8, 8, -30, -25, 6.0, "flat"),
    # The workshop is open to the sky over the oven.
    (-36, -18, -27, -22, 6.0, "flat"), (-36, -18, -14, -9, 6.0, "flat"), (-36, -31.3, -22, -14, 6.0, "flat"), (-23.7, -18, -22, -14, 6.0, "flat"),
]


def height_at(floor, x, z):
    x0, x1, z0, z1, y = floor[:5]
    if len(floor) == 5:
        return y
    end, way = floor[5:]
    share = {SOUTH: (z - z0) / (z1 - z0), NORTH: (z1 - z) / (z1 - z0), EAST: (x - x0) / (x1 - x0), WEST: (x1 - x) / (x1 - x0)}[way]
    return y + (end - y) * min(1.0, max(0.0, share))


def floor_at(x, z):
    for floor in FLOORS.values():
        if floor[0] <= x <= floor[1] and floor[2] <= z <= floor[3]:
            return height_at(floor, x, z)
    return None


def cover_at(x, z, margin=0.0):
    """The height of what stands here, above its floor."""
    top = 0.0
    for _, cx, cz, w, d, h, turned in COVERS:
        a = math.radians(turned)
        dx, dz = x - cx, z - cz
        u = dx * math.cos(a) - dz * math.sin(a)
        v = dx * math.sin(a) + dz * math.cos(a)
        if abs(u) <= w / 2 + margin and abs(v) <= d / 2 + margin:
            top = max(top, h)
    return top


CELL = 0.5
SIZE = (-40, 40, -46, 46)


class Grid:
    def __init__(self):
        self.y, self.top = {}, {}
        for i in range(int((SIZE[1] - SIZE[0]) / CELL)):
            for j in range(int((SIZE[3] - SIZE[2]) / CELL)):
                x, z = SIZE[0] + (i + 0.5) * CELL, SIZE[2] + (j + 0.5) * CELL
                y = floor_at(x, z)
                if y is not None:
                    self.y[i, j] = y
                    self.top[i, j] = y + cover_at(x, z)
        self.walk = {c for c, y in self.y.items() if self._free(c)}

    def _free(self, c):
        x, z = self.place(c)
        if cover_at(x, z, 0.35) > 0.5:
            return False
        return all((c[0] + a, c[1] + b) in self.y for a in (-1, 0, 1) for b in (-1, 0, 1))

    def place(self, c):
        return SIZE[0] + (c[0] + 0.5) * CELL, SIZE[2] + (c[1] + 0.5) * CELL

    def cell(self, x, z):
        return int((x - SIZE[0]) / CELL), int((z - SIZE[2]) / CELL)

    def times(self, starts, without=()):
        """Seconds to everywhere from the nearest start, and the ways back."""
        shut = {c for c in self.walk for name in without if inside(FLOORS[name], *self.place(c))}
        best, came, heap = {}, {}, []
        for x, z in starts:
            heapq.heappush(heap, (0.0, self.cell(x, z), None))
        steps = [(a, b) for a in range(-2, 3) for b in range(-2, 3) if math.gcd(a, b) == 1]
        while heap:
            t, c, last = heapq.heappop(heap)
            if c in best:
                continue
            best[c], came[c] = t, last
            for a, b in steps:
                n = (c[0] + a, c[1] + b)
                if n in best or n not in self.walk or n in shut:
                    continue
                m = [(c[0] + int(math.copysign(1, a)) * (abs(a) > 1), c[1] + int(math.copysign(1, b)) * (abs(b) > 1))] if max(abs(a), abs(b)) > 1 else []
                if any(k not in self.walk or k in shut for k in m) or self.y[n] - self.y[c] > 0.55:
                    continue
                heapq.heappush(heap, (t + math.hypot(a, b) * CELL / RUN, n, c))
        return best, came

    def sees(self, a, b, eye=1.65, to=1.3):
        """From one pair of eyes to another's chest."""
        ca, cb = self.cell(*a), self.cell(*b)
        if ca not in self.y or cb not in self.y:
            return False
        ya, yb = self.y[ca] + eye, self.y[cb] + to
        n = int(math.dist(a, b) / 0.25) + 1
        for k in range(n + 1):
            s = k / n
            c = self.cell(a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * s)
            if c not in self.y or self.top[c] > ya + (yb - ya) * s:
                return False
        return True


def inside(box, x, z):
    return box[0] <= x <= box[1] and box[2] <= z <= box[3]


def reach(grid, times, box):
    """When the first one gets there."""
    return min((t for c, t in times.items() if inside(box, *grid.place(c))), default=math.inf)


WAYS = {  # Site: the last stretch of each way in, and what to close to measure it.
    "A": {"long": "long ramp", "short": "short door", "arcade": "arcade east door", "gate": "A gate"},
    "B": {"cellar": "south opening", "alley": "alley east door", "north": "north door"},
}


def report(grid):
    ok = True
    t, _ = grid.times(ATTACKERS)
    d, _ = grid.times(DEFENDERS)
    for site, ways in WAYS.items():
        print("Site %s: attackers %.1f s, defenders %.1f s" % (site, reach(grid, t, SITES[site]), reach(grid, d, SITES[site])))
        for way, last in ways.items():
            shut = [w for w in ways.values() if w != last]
            a, b = grid.times(ATTACKERS, shut)[0], grid.times(DEFENDERS, shut)[0]
            print("   by %-7s attackers %5.1f  defenders %5.1f   at its end %4.1f / %4.1f" % (
                way, reach(grid, a, SITES[site]), reach(grid, b, SITES[site]), reach(grid, t, FLOORS[last]), reach(grid, d, FLOORS[last])))
    middle = [((s[0] + s[1]) / 2, (s[2] + s[3]) / 2) for s in SITES.values()]
    free = [min(grid.walk, key=lambda c: math.dist(grid.place(c), m)) for m in middle]
    there = grid.times([grid.place(free[0])])[0]
    print("From site to site: %.1f s" % there[free[1]])
    blocked = ["arcade", "north landing"]
    print("   through the square: %.1f s" % grid.times([grid.place(free[0])], blocked + ["defenders"])[0].get(free[1], math.inf))
    seen = []
    for name, f in FLOORS.items():
        a, b = reach(grid, t, f), reach(grid, d, f)
        if abs(a - b) < 2.6:
            seen.append("%s (%.1f / %.1f)" % (name, a, b))
    print("Both sides meet near: " + ", ".join(seen))
    spots = [grid.place(c) for c in sorted(grid.walk) if c[0] % 4 == 0 and c[1] % 4 == 0]
    far = sorted(((math.dist(a, b), a, b) for i, a in enumerate(spots) for b in spots[:i] if math.dist(a, b) > 26 and grid.sees(a, b)), reverse=True)
    print("Longest views: " + ("; ".join("%.0f m %s-%s" % (l, tuple(map(round, a)), tuple(map(round, b))) for l, a, b in far[:60:12]) or "under 26 m"))
    for (x, z) in ATTACKERS:
        for (u, v) in DEFENDERS:
            if grid.sees((x, z), (u, v)):
                print("!! Spawns see each other", (x, z), (u, v))
                ok = False
    return ok


def picture(grid, path):
    from PIL import Image, ImageDraw
    s = 12
    image = Image.new("RGB", ((SIZE[1] - SIZE[0]) * s, (SIZE[3] - SIZE[2]) * s), (40, 40, 46))
    draw = ImageDraw.Draw(image)
    at = lambda x, z: ((x - SIZE[0]) * s, (z - SIZE[2]) * s)
    for c, y in grid.y.items():
        x, z = grid.place(c)
        shade = int(150 + y * 28)
        draw.rectangle((*at(x - CELL / 2, z - CELL / 2), *at(x + CELL / 2, z + CELL / 2)), fill=(shade, shade, int(shade * 0.9)))
    for b in SITES.values():
        draw.rectangle((*at(b[0], b[2]), *at(b[1], b[3])), outline=(220, 60, 40), width=3)
    for name, x, z, w, d, h, turned in COVERS:
        a = math.radians(turned)
        corners = [(x + u * w / 2 * math.cos(a) + v * d / 2 * math.sin(a), z - u * w / 2 * math.sin(a) + v * d / 2 * math.cos(a)) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        draw.polygon([at(*c) for c in corners], fill=(60, 90, 160) if h > 1.5 else (120, 160, 220))
    t, d = grid.times(ATTACKERS)[0], grid.times(DEFENDERS)[0]
    for c in grid.walk:
        if c in t and c in d and abs(t[c] - d[c]) < 0.12:
            x, z = grid.place(c)
            draw.ellipse((*at(x - .2, z - .2), *at(x + .2, z + .2)), fill=(230, 120, 0))
    for spots, color in ((ATTACKERS, (200, 120, 30)), (DEFENDERS, (40, 110, 200))):
        for x, z in spots:
            draw.ellipse((*at(x - .5, z - .5), *at(x + .5, z + .5)), fill=color)
    for name, f in FLOORS.items():
        draw.text(at(f[0] + .2, f[2] + .2), name, fill=(20, 20, 20))
    image.save(path)


if __name__ == "__main__":
    plan = Grid()
    fine = report(plan)
    if len(sys.argv) > 1:
        picture(plan, sys.argv[1])
    sys.exit(0 if fine else 1)
