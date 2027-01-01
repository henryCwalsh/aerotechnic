"""Measures the plan of a map for Bomb defusal: where you can walk, what you can hide
behind, and how long each way takes. Each map has a plan of its own, see azulejo_plan.py.

What a plan is measured against comes from how Counter-Strike maps are laid out: three
lanes, a middle that joins both sites, about three ways into each site, attackers at a site
in 15 to 20 seconds, defenders there in 3 to 8, and 10 to 15 seconds to change sites.
"""
import heapq
import math

RUN = 4.4
SOUTH, NORTH, EAST, WEST = "south", "north", "east", "west"
CELL = 0.5


def height_at(floor, x, z):
    x0, x1, z0, z1, y = floor[:5]
    if len(floor) == 5:
        return y
    end, way = floor[5:]
    share = {SOUTH: (z - z0) / (z1 - z0), NORTH: (z1 - z) / (z1 - z0), EAST: (x - x0) / (x1 - x0), WEST: (x1 - x) / (x1 - x0)}[way]
    return y + (end - y) * min(1.0, max(0.0, share))


def inside(box, x, z):
    return box[0] <= x <= box[1] and box[2] <= z <= box[3]


class BombPlan:
    """floors: name -> (x0, x1, z0, z1, height), and if it slopes, the height at the other end and
    towards which side it changes. The first one that holds a spot counts.
    sites: "A" and "B" -> (x0, x1, z0, z1). covers: (name, x, z, width, depth, height, turned).
    ways: site -> {name of the way: the floor that is its last stretch}.
    size: what is measured. middle_shut: floors that are closed to measure the way from site to
    site without the streets of the defenders."""

    def __init__(self, floors, sites, attackers, defenders, covers, ways, size, middle_shut=()):
        self.floors, self.sites, self.attackers, self.defenders = floors, sites, attackers, defenders
        self.covers, self.ways, self.size, self.middle_shut = covers, ways, size, middle_shut

    def floor_at(self, x, z):
        for floor in self.floors.values():
            if inside(floor, x, z):
                return height_at(floor, x, z)
        return None

    def cover_at(self, x, z, margin=0.0):
        """The height of what stands here, above its floor."""
        top = 0.0
        for _, cx, cz, w, d, h, turned in self.covers:
            a = math.radians(turned)
            dx, dz = x - cx, z - cz
            u = dx * math.cos(a) - dz * math.sin(a)
            v = dx * math.sin(a) + dz * math.cos(a)
            if abs(u) <= w / 2 + margin and abs(v) <= d / 2 + margin:
                top = max(top, h)
        return top

    def main(self, words):
        """words: the command line. A file name after the script draws the plan as well."""
        grid = Grid(self)
        fine = grid.report()
        if len(words) > 1:
            grid.picture(words[1])
        return 0 if fine else 1


class Grid:
    def __init__(self, plan):
        self.plan = plan
        self.y, self.top = {}, {}
        size = plan.size
        for i in range(int((size[1] - size[0]) / CELL)):
            for j in range(int((size[3] - size[2]) / CELL)):
                x, z = size[0] + (i + 0.5) * CELL, size[2] + (j + 0.5) * CELL
                y = plan.floor_at(x, z)
                if y is not None:
                    self.y[i, j] = y
                    self.top[i, j] = y + plan.cover_at(x, z)
        self.walk = {c for c in self.y if self._free(c)}

    def _free(self, c):
        x, z = self.place(c)
        if self.plan.cover_at(x, z, 0.35) > 0.5:
            return False
        return all((c[0] + a, c[1] + b) in self.y for a in (-1, 0, 1) for b in (-1, 0, 1))

    def place(self, c):
        return self.plan.size[0] + (c[0] + 0.5) * CELL, self.plan.size[2] + (c[1] + 0.5) * CELL

    def cell(self, x, z):
        return int((x - self.plan.size[0]) / CELL), int((z - self.plan.size[2]) / CELL)

    def times(self, starts, without=()):
        """Seconds to everywhere from the nearest start, and the ways back."""
        shut = {c for c in self.walk for name in without if inside(self.plan.floors[name], *self.place(c))}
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

    def reach(self, times, box):
        """When the first one gets there."""
        return min((t for c, t in times.items() if inside(box, *self.place(c))), default=math.inf)

    def report(self):
        plan, ok = self.plan, True
        t, _ = self.times(plan.attackers)
        d, _ = self.times(plan.defenders)
        for site, ways in plan.ways.items():
            print("Site %s: attackers %.1f s, defenders %.1f s" % (site, self.reach(t, plan.sites[site]), self.reach(d, plan.sites[site])))
            for way, last in ways.items():
                shut = [w for w in ways.values() if w != last]
                a, b = self.times(plan.attackers, shut)[0], self.times(plan.defenders, shut)[0]
                print("   by %-7s attackers %5.1f  defenders %5.1f   at its end %4.1f / %4.1f" % (
                    way, self.reach(a, plan.sites[site]), self.reach(b, plan.sites[site]), self.reach(t, plan.floors[last]), self.reach(d, plan.floors[last])))
        middle = [((s[0] + s[1]) / 2, (s[2] + s[3]) / 2) for s in plan.sites.values()]
        free = [min(self.walk, key=lambda c: math.dist(self.place(c), m)) for m in middle]
        print("From site to site: %.1f s" % self.times([self.place(free[0])])[0].get(free[1], math.inf))
        print("   through the middle: %.1f s" % self.times([self.place(free[0])], plan.middle_shut)[0].get(free[1], math.inf))
        seen = []
        for name, f in plan.floors.items():
            a, b = self.reach(t, f), self.reach(d, f)
            if abs(a - b) < 2.6:
                seen.append("%s (%.1f / %.1f)" % (name, a, b))
        print("Both sides meet near: " + ", ".join(seen))
        spots = [self.place(c) for c in sorted(self.walk) if c[0] % 4 == 0 and c[1] % 4 == 0]
        far = sorted(((math.dist(a, b), a, b) for i, a in enumerate(spots) for b in spots[:i] if math.dist(a, b) > 26 and self.sees(a, b)), reverse=True)
        print("Longest views: " + ("; ".join("%.0f m %s-%s" % (l, tuple(map(round, a)), tuple(map(round, b))) for l, a, b in far[:60:12]) or "under 26 m"))
        for a in plan.attackers:
            for b in plan.defenders:
                if self.sees(a, b):
                    print("!! Spawns see each other", a, b)
                    ok = False
        return ok

    def picture(self, path):
        from PIL import Image, ImageDraw
        s, size, plan = 12, self.plan.size, self.plan
        image = Image.new("RGB", (int(size[1] - size[0]) * s, int(size[3] - size[2]) * s), (40, 40, 46))
        draw = ImageDraw.Draw(image)
        at = lambda x, z: ((x - size[0]) * s, (z - size[2]) * s)
        for c, y in self.y.items():
            x, z = self.place(c)
            shade = int(150 + y * 28)
            draw.rectangle((*at(x - CELL / 2, z - CELL / 2), *at(x + CELL / 2, z + CELL / 2)), fill=(shade, shade, int(shade * 0.9)))
        for b in plan.sites.values():
            draw.rectangle((*at(b[0], b[2]), *at(b[1], b[3])), outline=(220, 60, 40), width=3)
        for name, x, z, w, d, h, turned in plan.covers:
            a = math.radians(turned)
            corners = [(x + u * w / 2 * math.cos(a) + v * d / 2 * math.sin(a), z - u * w / 2 * math.sin(a) + v * d / 2 * math.cos(a)) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            draw.polygon([at(*c) for c in corners], fill=(60, 90, 160) if h > 1.5 else (120, 160, 220))
        t, d = self.times(plan.attackers)[0], self.times(plan.defenders)[0]
        for c in self.walk:
            if c in t and c in d and abs(t[c] - d[c]) < 0.12:
                x, z = self.place(c)
                draw.ellipse((*at(x - .2, z - .2), *at(x + .2, z + .2)), fill=(230, 120, 0))
        for spots, color in ((plan.attackers, (200, 120, 30)), (plan.defenders, (40, 110, 200))):
            for x, z in spots:
                draw.ellipse((*at(x - .5, z - .5), *at(x + .5, z + .5)), fill=color)
        for name, f in plan.floors.items():
            draw.text(at(f[0] + .2, f[2] + .2), name, fill=(20, 20, 20))
        image.save(path)
