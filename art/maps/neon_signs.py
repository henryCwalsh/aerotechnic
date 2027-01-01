"""The signs, screens, holograms and posters of Neon Ward, drawn from lines and curves.
neon_textures.py calls this. Words are made up, and the other writing is made of random
pipes, rings and bars: it is no writing that exists. No real names or logos.

Cells are counted from the top left, row by row. Colours: P pink, C cyan, A amber,
V violet, G green, W white.

sign_wide, 2 x 8, each 4:1
   0 MUNAKO, tube letters, double frame (P, C)     1 noodle bowl and glyphs on a light box (A)
   2 arrow to the right, running chevrons (C)      3 glyph row with underline (V, P)
   4 ZENDIL, white light box, dark letters (W)     5 fish and TARUVE (C, A)
   6 eye between two glyph pairs (V)               7 ORBASK, green tubes, ticks (G)
   8 key and glyphs, light box (G)                 9 arrow to the left and glyphs (P)
  10 PLINQA, amber light box, stripes (A)         11 crane bird and waves (W, C)
  12 gear and KELDRO (A, W)                       13 umbrella and glyphs (V, C)
  14 three pills and glyphs (P, W)                15 YUNDELO, two lines (C, V)
sign_tall, 8 x 2, each 1:4
   0 five glyphs, tubes, frame (P)                 1 light box, four dark glyphs (W)
   2 bowl over glyphs (A)                          3 HUZAMI downwards (C)
   4 arrow down, chevrons (A, P)                   5 fish over fish, waves (C)
   6 crane over glyphs (V, W)                      7 green light box with pill (G)
   8 eye over glyphs (P, V)                        9 three lit boxes, a glyph in each (A, C, P)
  10 umbrella, drops and glyphs (C, V)            11 VOSTIMA downwards (V)
  12 key, line, glyphs (G, W)                     13 amber light box, glyphs, stripes (A)
  14 moon over glyphs (W, P)                      15 gear, bolt, cup (A, G, C)
sign_square, 4 x 4
   0 noodle bowl (A, P)   1 fish in a ring (C)      2 eye (V, P)           3 crane bird (W, C)
   4 key (G)              5 pill, light box (W, P)  6 gear (A)             7 umbrella (V)
   8 cup with steam (A)   9 moon over waves (W, V)   10 bolt, light box (A) 11 flower (P, G)
  12 glyph in a ring (C) 13 arrow, curved (G)      14 mushroom (P, W)     15 scissors, light box (C)
screen, 2 x 2, each 16:9. The lowest 14 % is a line that runs by, without a seam.
   0 noodle bowl, IMBARO   1 crane before a great sun, NIRUNE   2 pills and rings, DREMIA   3 eye and grid, SARVEK
hologram, 2 x 2, each 16:9, on black
   0 crane (C)            1 two fish (P, V)        2 ringed planet, QUOLTA (V, C)    3 umbrella in the rain, glyphs (A, C)
posters, 4 x 4, each 1:1.4, worn paper
   0 bowl  1 crane  2 eye  3 gear  4 fish  5 moon  6 pill  7 umbrella
   8 key   9 flower 10 cup 11 bolt 12 mushroom 13 scissors 14 glyphs only 15 torn to the wall
"""
import numpy as np

P, C, A, W = (1.0, 0.10, 0.45), (0.05, 0.78, 1.0), (1.0, 0.44, 0.05), (0.80, 0.90, 1.0)
VI, G = (0.46, 0.14, 1.0), (0.10, 1.0, 0.30)

# --- Lines. Everything is a list of point lists, in a square from -0.5 to 0.5 ---


def arc(x, y, rx, ry, start, end, n=22):
    a = np.radians(np.linspace(start, end, n))
    return list(zip(x + rx * np.cos(a), y + ry * np.sin(a)))


def curve(*points, closed=False, n=7):
    """A smooth line through the points."""
    p = [np.array(q, float) for q in points]
    p = [p[-1], *p, p[0], p[1]] if closed else [2 * p[0] - p[1], *p, 2 * p[-1] - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for s in np.arange(n) / n:
            out.append(tuple(0.5 * (2 * b + (c - a) * s + (2 * a - 5 * b + 4 * c - d) * s * s + (3 * b - a - 3 * c + d) * s ** 3)))
    return out + [tuple(p[-2])]


def ring(x, y, r, n=26):
    return arc(x, y, r, r, 0, 360, n)


def moved(lines, x, y, size=1.0, turn=0.0, flip=False):
    c, s, f = np.cos(np.radians(turn)), np.sin(np.radians(turn)), -1 if flip else 1
    return [[(x + size * (f * u * c - v * s), y + size * (f * u * s + v * c)) for u, v in line] for line in lines]


BOWL = [arc(0, 0.02, 0.42, 0.36, 0, 180), [(-0.47, 0.02), (0.47, 0.02)], [(-0.16, 0.42), (0.16, 0.42)],
        curve((-0.28, 0.0), (-0.20, -0.10), (-0.08, -0.02), (0.02, -0.11), (0.14, -0.02), (0.24, -0.09), (0.30, 0.0)),
        [(0.05, -0.12), (0.40, -0.44)], [(0.15, -0.10), (0.47, -0.37)],
        curve((-0.25, -0.18), (-0.19, -0.27), (-0.27, -0.36), (-0.20, -0.46)), curve((-0.08, -0.18), (-0.02, -0.27), (-0.10, -0.36), (-0.03, -0.46))]
FISH = [curve((-0.46, 0.02), (-0.26, -0.17), (0.0, -0.19), (0.24, -0.02), (0.44, -0.20), (0.40, 0.02), (0.45, 0.21), (0.24, 0.04), (0.0, 0.20), (-0.26, 0.17), closed=True),
        arc(-0.22, 0.0, 0.10, 0.16, -65, 65, 10), ring(-0.33, -0.03, 0.022, 9), curve((-0.06, -0.18), (0.04, -0.31), (0.16, -0.28), (0.13, -0.11)),
        arc(-0.04, 0.0, 0.07, 0.09, -70, 70, 8), arc(0.07, 0.0, 0.06, 0.08, -70, 70, 8)]
EYE = [curve((-0.48, 0.0), (-0.25, -0.20), (0.0, -0.27), (0.25, -0.20), (0.48, 0.0)), curve((-0.48, 0.0), (-0.25, 0.20), (0.0, 0.27), (0.25, 0.20), (0.48, 0.0)),
       ring(0, 0, 0.17), ring(0, 0, 0.065, 14)] + [[(0.30 * np.sin(a) * 1.15, -0.34 * np.cos(a)), (0.37 * np.sin(a) * 1.15, -0.45 * np.cos(a))] for a in (-0.9, -0.45, 0, 0.45, 0.9)]
CRANE = [curve((-0.47, -0.28), (-0.34, -0.33), (-0.25, -0.28), (-0.21, -0.14), (-0.13, 0.02), (0.02, 0.10), (0.20, 0.13), (0.34, 0.24)),
         curve((-0.34, -0.33), (-0.30, -0.24), (-0.29, -0.10), (-0.20, 0.10), (-0.02, 0.21), (0.16, 0.20), (0.34, 0.24)),
         curve((-0.12, 0.0), (-0.08, -0.22), (0.08, -0.42), (0.32, -0.48)), [(0.32, -0.48), (0.25, -0.36), (0.37, -0.35), (0.25, -0.24), (0.34, -0.20), (0.20, -0.12), (0.26, -0.06), (0.10, 0.06)],
         curve((0.02, 0.22), (0.16, 0.36), (0.38, 0.45)), curve((-0.04, 0.21), (0.08, 0.38), (0.28, 0.48))]
KEY = [ring(-0.27, 0, 0.17), ring(-0.27, 0, 0.07, 14), [(-0.10, 0), (0.46, 0), (0.46, 0.15)], [(0.34, 0), (0.34, 0.12)], [(0.22, 0), (0.22, 0.15)]]
PILL = moved([arc(-0.22, 0, 0.17, 0.17, 90, 270) + arc(0.22, 0, 0.17, 0.17, -90, 90) + [(-0.22, 0.17)], [(0, -0.17), (0, 0.17)], [(0.10, -0.09), (0.24, -0.09)]], 0, 0, 1, -35)
GEAR = [[((0.45 if k % 4 in (1, 2) else 0.34) * np.cos(np.radians(k * 11.25)), (0.45 if k % 4 in (1, 2) else 0.34) * np.sin(np.radians(k * 11.25))) for k in range(33)], ring(0, 0, 0.16)]
UMBRELLA = [arc(0, 0.02, 0.46, 0.42, 180, 360), arc(-0.307, 0.02, 0.153, 0.07, 180, 360, 9), arc(0, 0.02, 0.153, 0.07, 180, 360, 9), arc(0.307, 0.02, 0.153, 0.07, 180, 360, 9),
            [(0, -0.46), (0, 0.34)] + arc(0.07, 0.36, 0.07, 0.08, 180, 0, 9), curve((0, -0.40), (-0.12, -0.22), (-0.153, 0.02)), curve((0, -0.40), (0.12, -0.22), (0.153, 0.02))]
CUP = [[(-0.34, -0.06), (-0.27, 0.34), (0.15, 0.34), (0.22, -0.06), (-0.34, -0.06)], arc(0.22, 0.10, 0.16, 0.12, -80, 100, 12), [(-0.40, 0.43), (0.30, 0.43)],
       curve((-0.17, -0.14), (-0.10, -0.24), (-0.20, -0.33), (-0.12, -0.45)), curve((0.02, -0.14), (0.09, -0.24), (-0.01, -0.33), (0.07, -0.45))]
MOON = [arc(-0.03, 0, 0.42, 0.42, 50, 310, 30) + arc(0.16, 0, 0.33, 0.33, 283, 77, 24)]
STAR = [[((0.5 if k % 2 == 0 else 0.17) * np.sin(k * np.pi / 4), -(0.5 if k % 2 == 0 else 0.17) * np.cos(k * np.pi / 4)) for k in range(9)]]
BOLT = [[(0.10, -0.47), (-0.24, 0.06), (-0.02, 0.06), (-0.12, 0.47), (0.25, -0.12), (0.02, -0.12), (0.10, -0.47)]]
FLOWER = [curve((0, -0.10), (0.30 * np.cos(a - 0.34), -0.10 + 0.30 * np.sin(a - 0.34)), (0.35 * np.cos(a), -0.10 + 0.35 * np.sin(a)),
                (0.30 * np.cos(a + 0.34), -0.10 + 0.30 * np.sin(a + 0.34)), (0, -0.10)) for a in np.radians(np.arange(-90, 270, 72))]
FLOWER += [curve((0, 0.20), (0.03, 0.34), (0.0, 0.48)), curve((0.02, 0.38), (0.14, 0.26), (0.26, 0.28), (0.14, 0.40), (0.02, 0.42))]
MUSHROOM = [arc(0, 0.0, 0.44, 0.40, 180, 360) + [(-0.44, 0.0)], curve((-0.13, 0.02), (-0.10, 0.24), (-0.17, 0.42)) + curve((-0.17, 0.42), (0.0, 0.46), (0.17, 0.42)) + curve((0.17, 0.42), (0.10, 0.24), (0.13, 0.02)),
            ring(-0.20, -0.13, 0.06, 12), ring(0.04, -0.25, 0.07, 12), ring(0.24, -0.10, 0.05, 12)]
SCISSORS = [[(-0.20, -0.47), (0.13, 0.17)], [(0.20, -0.47), (-0.13, 0.17)], ring(-0.20, 0.30, 0.13, 18), ring(0.20, 0.30, 0.13, 18), ring(0, -0.07, 0.02, 8)]
ARROW = [[(-0.46, 0), (0.42, 0)], [(0.16, -0.26), (0.44, 0), (0.16, 0.26)]]
CURVED_ARROW = [arc(0.0, 0.05, 0.34, 0.34, 160, 380, 26), [(0.13, 0.02), (0.32, 0.20), (0.46, -0.02)]]
WAVE = [curve(*[(x, 0.06 * (-1) ** i) for i, x in enumerate(np.linspace(-0.5, 0.5, 9))])]

LETTERS = {
    "A": "06 20 46;13.8 3.03.8", "B": "00 06 2.56 45 44 2.53 03;2.53 3.62 3.61 2.50 00", "D": "00 06 26 44.5 41.5 20 00", "E": "40 00 06 46;03 33", "F": "40 00 06;03 33",
    "H": "00 06;40 46;03 43", "I": "20 26", "K": "00 06;40 03.5;1.42.4 46", "L": "00 06 46", "M": "06 00 23.5 40 46", "N": "06 00 46 40", "O": "10 30 41 45 36 16 05 01 10",
    "P": "06 00 30 41 42.4 33.4 03.4", "Q": "10 30 41 45 36 16 05 01 10;2.84.4 4.36.3", "R": "06 00 30 41 42.2 33.2 03.2;1.83.2 46", "S": "41 30 10 01 02 13 33 44 45 36 16 05", "T": "00 40;20 26",
    "U": "00 05 16 36 45 40", "V": "00 26 40", "Y": "00 23 40;23 26", "Z": "00 40 06 46"}


def _number_pairs(text):
    """"1.42.4" is (1.4, 2.4) and "06" is (0, 6)."""
    found, i = [], 0
    while i < len(text):
        long = 3 if i + 1 < len(text) and text[i + 1] == "." else 1
        found.append(float(text[i:i + long]))
        i += long
    return tuple(found[:2])


def letter(one):
    return [[((x - 2) / 6, (y - 3) / 6) for x, y in map(_number_pairs, line.split())] for line in LETTERS[one].split(";")]


def word(text, x, y, high, gap=0.92, down=False):
    """Centred on (x, y)."""
    out = []
    for i, one in enumerate(text):
        at = (i - (len(text) - 1) / 2) * high * gap * (1.22 if down else 1)
        out += moved(letter(one), x if down else x + at, y + at if down else y, high)
    return out


def glyph(seed):
    """A sign of a writing that does not exist: a frame of straight pipes with cut corners
    that is always open somewhere, and one or two things inside. No dots or hooks, which
    would soon look like a writing that does."""
    r = np.random.default_rng(seed)
    frame = [
        [[(-0.36, 0.42), (-0.36, -0.24), (-0.18, -0.42), (0.36, -0.42)], [(0.36, -0.14), (0.36, 0.24), (0.18, 0.42), (-0.10, 0.42)]],
        [[(-0.10, -0.42), (-0.36, -0.42), (-0.36, 0.24), (-0.18, 0.42), (0.36, 0.42), (0.36, 0.14)]],
        [[(-0.36, -0.10), (-0.36, -0.42), (0.18, -0.42), (0.36, -0.24), (0.36, 0.42)]],
        [[(-0.38, 0.16), (-0.38, -0.42), (0.10, -0.42)], [(0.38, -0.16), (0.38, 0.42), (-0.10, 0.42)]],
        [[(-0.40, 0.42), (-0.24, -0.42), (0.24, -0.42), (0.40, 0.42)]],
        [[(-0.38, -0.42), (-0.38, 0.06), (0.0, 0.42), (0.38, 0.06), (0.38, -0.42)]]][r.integers(6)]
    inside = [
        [ring(0.0, 0.02, 0.13, 7)], [[(-0.14, 0.16), (0.14, 0.16)], [(-0.14, 0.02), (0.14, 0.02)]], [[(0.0, -0.16), (0.15, 0.02), (0.0, 0.20), (-0.15, 0.02), (0.0, -0.16)]],
        [[(-0.15, 0.14), (0.0, -0.04), (0.15, 0.14)]], [[(-0.12, 0.18), (0.12, 0.18), (0.0, -0.04), (-0.12, 0.18)]]][r.integers(5)]
    inside = moved(inside, 0, -0.02, 1.2)
    return moved(frame + inside, 0, 0, 1, 180 if r.random() > 0.5 else 0, r.random() > 0.5)


def glyphs(seed, count, x, y, high, gap=1.25, down=False):
    out = []
    for i in range(count):
        at = (i - (count - 1) / 2) * high * gap
        out += moved(glyph(seed * 31 + i), x if down else x + at, y + at if down else y, high * 0.9)
    return out


# --- A picture of one cell. The short side is 1 long ---

def smooth(low, high, x):
    s = np.clip((x - low) / (high - low), 0, 1)
    return s * s * (3 - 2 * s)


class Cell:
    def __init__(self, width, height, seed, back=(0.012, 0.012, 0.018)):
        self.unit = min(width, height)
        self.w, self.h = width / self.unit, height / self.unit
        v, u = np.mgrid[0:height, 0:width]
        self.x, self.y = (u + 0.5) / self.unit, (v + 0.5) / self.unit
        self.r = np.random.default_rng(seed)
        self.px = 1.0 / self.unit
        self.image = np.ones((height, width, 3)) * back

    def cloud(self, cells, octaves=4):
        """Smooth noise, 0 to 1."""
        total, weight, amount = 0, 1.0, 0.0
        for _ in range(octaves):
            grid = self.r.random((int(self.h * cells) + 2, int(self.w * cells) + 2))
            x, y = self.x * cells, self.y * cells
            xi, yi = x.astype(int), y.astype(int)
            fx, fy = x - xi, y - yi
            fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
            total = total + weight * ((grid[yi, xi] * (1 - fx) + grid[yi, xi + 1] * fx) * (1 - fy) + (grid[yi + 1, xi] * (1 - fx) + grid[yi + 1, xi + 1] * fx) * fy)
            amount, weight, cells = amount + weight, weight * 0.55, cells * 2
        return total / amount

    # Distances
    def lines(self, lines):
        best = np.full(self.x.shape, 9.0)
        for line in lines:
            for (ax, ay), (bx, by) in zip(line, line[1:]):
                dx, dy = bx - ax, by - ay
                s = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / max(dx * dx + dy * dy, 1e-12), 0, 1)
                best = np.minimum(best, (self.x - ax - s * dx) ** 2 + (self.y - ay - s * dy) ** 2)
        return np.sqrt(best)

    def area(self, line):
        """Like lines, but less than 0 inside."""
        inside = np.zeros(self.x.shape, bool)
        for (ax, ay), (bx, by) in zip(line, [*line[1:], line[0]]):
            if ay != by:
                inside ^= ((ay > self.y) != (by > self.y)) & (self.x < (bx - ax) * (self.y - ay) / (by - ay) + ax)
        return np.where(inside, -1, 1) * self.lines([[*line, line[0]]])

    def box(self, inset, corner=0.05, x0=0.0, y0=0.0, x1=None, y1=None):
        x1, y1 = self.w if x1 is None else x1, self.h if y1 is None else y1
        dx = np.abs(self.x - (x0 + x1) / 2) - (x1 - x0) / 2 + inset + corner
        dy = np.abs(self.y - (y0 + y1) / 2) - (y1 - y0) / 2 + inset + corner
        return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - corner

    # Paint
    def fill(self, d, color, much=1.0, soft=None):
        soft = soft or self.px * 0.8
        m = (smooth(soft, -soft, d) * much)[..., None]
        self.image = self.image * (1 - m) + np.asarray(color, float) * m

    def tube(self, d, color, r=0.022, glow=1.0):
        """Glass full of light. Its glow also falls on what is behind it."""
        color = np.asarray(color, float)
        self.image = self.image + (0.22 * glow * np.exp(-np.maximum(d - r, 0) / (2.4 * r)) + 0.05 * glow * np.exp(-np.maximum(d - r, 0) / (9 * r)))[..., None] * color
        m = smooth(r + self.px, r - self.px, d)[..., None]
        heart = smooth(r * 0.95, r * 0.15, d)[..., None]
        self.image = self.image * (1 - m) + m * (color * (0.62 + 0.38 * heart) + 0.55 * heart * (1 - color))

    def draw(self, lines, color, r=0.022, glow=1.0):
        self.tube(self.lines(lines), color, r, glow)

    def ink(self, lines, color, r=0.03, much=1.0):
        self.fill(self.lines(lines) - r, color, much)

    def light_box(self, d, color, seams=(), bright=0.42):
        """Plastic in front of lamps. They show through a little."""
        lamps = 0.80 + 0.20 * np.cos(self.y * 2 * np.pi * 3) * np.cos(self.x * 2 * np.pi * 1.5)
        edge = 0.55 + 0.45 * smooth(0.0, -0.16, d)
        face = (bright * lamps * edge * (0.93 + 0.1 * self.cloud(5)))[..., None] * np.asarray(color)
        self.image = self.image + 0.10 * np.exp(-np.maximum(d, 0) / 0.06)[..., None] * np.asarray(color)
        m = smooth(self.px, -self.px, d)[..., None]
        self.image = self.image * (1 - m) + face * m
        for at in seams:
            self.image *= (1 - 0.75 * smooth(0.006, 0.002, np.abs((self.x if self.w > self.h else self.y) - at)))[..., None]

    def casing(self, tone=(0.030, 0.032, 0.040)):
        """The dark tin that carries all of it, with its frame and bolts."""
        self.image = (np.array(tone) * (0.6 + 0.8 * self.cloud(4))[..., None])
        d = self.box(0.0, 0.01)
        self.image = self.image + (0.055 * smooth(-0.045, -0.040, d) * (0.7 + 0.6 * self.cloud(9)))[..., None]
        self.image *= (1 - 0.8 * smooth(0.010, 0.003, np.abs(d + 0.046)))[..., None]
        for x in (0.022, self.w - 0.022):
            for y in np.linspace(0.022, self.h - 0.022, 2 + int(self.h)):
                self.fill(np.hypot(self.x - x, self.y - y) - 0.010, (0.12, 0.12, 0.125))

    def wear(self, much=1.0):
        """Dirt that ran down, and dust in the corners."""
        run = self.cloud(7, 4) * 0.5 + 0.5 * np.interp(self.x, np.linspace(0, self.w, int(self.w * 34)), self.r.random(int(self.w * 34)))
        self.image *= (1 - much * 0.38 * smooth(0.50, 0.85, run) * (0.4 + 0.6 * self.y / self.h))[..., None]
        self.image *= (1 - much * 0.35 * smooth(-0.12, 0.0, self.box(0.03)) * self.cloud(6))[..., None]


def to_picture(image):
    return np.clip(image, 0, 1) ** (1 / 2.2)


def chevrons(x0, x1, y, high, count, back=False):
    s = -1 if back else 1
    return [[(x - s * high * 0.35, y - high / 2), (x + s * high * 0.35, y), (x - s * high * 0.35, y + high / 2)] for x in np.linspace(x0, x1, count)]


def turned(lines):
    """A quarter turn: right becomes down."""
    return [[(-b, a) for a, b in line] for line in lines]


DARK = (0.016, 0.014, 0.020)


def sign_wide(i):
    c = Cell(1024, 256, 1000 + i)
    c.casing()
    frame = lambda color, inset=0.10, r=0.013: c.tube(np.abs(c.box(inset, 0.06)), color, r)
    at = lambda lines, x, size=0.66, y=0.5, **more: moved(lines, x, y, size, **more)
    if i == 0:
        frame(C); frame(P, 0.155, 0.009); c.draw(word("MUNAKO", 2, 0.5, 0.50, 1.02), P, 0.027)
    elif i == 1:
        c.light_box(c.box(0.07, 0.04), A, (1.02,)); c.ink(at(BOWL, 0.54, 0.74), DARK, 0.022); c.ink(glyphs(3, 4, 2.45, 0.5, 0.56), DARK, 0.026)
    elif i == 2:
        c.draw(at(ARROW, 3.15, 0.95), W, 0.034); frame(C)
        for k, x in enumerate(np.linspace(0.45, 2.35, 7)):
            c.draw(chevrons(x, x, 0.5, 0.46, 1), C, 0.022, 0.5 + 0.1 * k)
    elif i == 3:
        c.draw(glyphs(5, 6, 2, 0.44, 0.50, 1.18), VI, 0.025); c.draw([[(0.35, 0.83), (3.65, 0.83)]], P, 0.016)
    elif i == 4:
        c.light_box(c.box(0.07, 0.04), W, (1.33, 2.67), 0.34); c.ink(word("ZENDIL", 2, 0.5, 0.52, 1.0), DARK, 0.046)
        c.ink([[(0.25, 0.84), (3.75, 0.84)]], (0.30, 0.02, 0.12), 0.018)
    elif i == 5:
        c.draw(at(FISH, 0.62, 0.95), A, 0.021); c.draw(word("TARUVE", 2.48, 0.5, 0.42, 1.0), C, 0.025); frame(C, 0.09, 0.010)
    elif i == 6:
        c.draw(at(EYE, 2, 0.84), VI, 0.023); c.draw(glyphs(9, 2, 0.75, 0.5, 0.44), W, 0.021); c.draw(glyphs(10, 2, 3.25, 0.5, 0.44), W, 0.021)
    elif i == 7:
        c.draw(word("ORBASK", 2, 0.5, 0.50, 1.02), G, 0.027); c.draw([[(x, 0.10), (x, 0.17)] for x in np.linspace(0.3, 3.7, 18)] + [[(x, 0.83), (x, 0.90)] for x in np.linspace(0.3, 3.7, 18)], G, 0.010)
    elif i == 8:
        c.light_box(c.box(0.07, 0.04), G, (), 0.26); c.ink(at(KEY, 0.66, 0.85), DARK, 0.030); c.ink(glyphs(12, 4, 2.55, 0.5, 0.54), DARK, 0.025)
    elif i == 9:
        c.draw(at(ARROW, 0.66, 0.92, flip=True), P, 0.032); c.draw(glyphs(14, 4, 2.5, 0.5, 0.48), P, 0.023); frame(W, 0.09, 0.008)
    elif i == 10:
        c.light_box(c.box(0.07, 0.04), A, (2.0,), 0.38)
        slant = np.abs(((c.x + c.y) / 0.16) % 1 - 0.5) - 0.25
        c.fill(np.maximum(slant * 0.11, np.maximum(c.box(0.07, 0.04), 0.13 - np.abs(c.y - 0.5) + 0.19)), DARK)
        c.ink(word("PLINQA", 2, 0.5, 0.38, 1.1), DARK, 0.038)
    elif i == 11:
        c.draw(at(CRANE, 0.75, 0.84), W, 0.021)
        for y, color in ((0.36, C), (0.54, C), (0.72, VI)):
            c.draw([[(1.45 + (u + 0.5) * 2.2, y + v * 0.8) for u, v in WAVE[0]]], color, 0.020)
    elif i == 12:
        c.draw(at(GEAR, 0.55, 0.78), A, 0.022); c.draw(word("KELDRO", 2.45, 0.5, 0.44, 1.0), W, 0.023); frame(A, 0.07, 0.008)
    elif i == 13:
        c.draw(at(UMBRELLA, 0.62, 0.80), VI, 0.019); c.draw(glyphs(17, 4, 2.45, 0.46, 0.50), C, 0.024); c.draw([[(1.3, 0.84), (3.6, 0.84)]], VI, 0.014)
    elif i == 14:
        for k, x in enumerate((0.5, 1.05, 1.6)):
            c.draw(at(PILL, x, 0.72), P if k != 1 else W, 0.020)
        c.draw(glyphs(19, 3, 2.9, 0.5, 0.52), P, 0.024); frame(P, 0.07, 0.009)
    else:
        c.draw(word("YUNDELO", 2, 0.36, 0.38, 1.15), C, 0.022); c.draw(glyphs(21, 9, 2, 0.78, 0.20, 1.5), VI, 0.011)
    c.wear(0.8)
    return to_picture(c.image)


def sign_tall(i):
    c = Cell(256, 1024, 2000 + i)
    c.casing()
    frame = lambda color, inset=0.10, r=0.013: c.tube(np.abs(c.box(inset, 0.06)), color, r)
    at = lambda lines, y, size=0.72, x=0.5, **more: moved(lines, x, y, size, **more)
    if i == 0:
        frame(P); c.draw(glyphs(41, 5, 0.5, 2, 0.56, 1.28, True), P, 0.027)
    elif i == 1:
        c.light_box(c.box(0.07, 0.04), W, (1.03, 2.0, 2.97), 0.34); c.ink(glyphs(43, 4, 0.5, 2, 0.68, 1.42, True), DARK, 0.032)
    elif i == 2:
        c.draw(at(BOWL, 0.60, 0.78), A, 0.021); c.draw([[(0.2, 1.10), (0.8, 1.10)]], P, 0.014); c.draw(glyphs(45, 4, 0.5, 2.48, 0.54, 1.25, True), A, 0.026)
    elif i == 3:
        frame(C, 0.08, 0.010); c.draw(word("HUZAMI", 0.5, 2, 0.48, 1.0, True), C, 0.028)
    elif i == 4:
        for k, y in enumerate(np.linspace(0.45, 2.55, 7)):
            c.draw(moved(turned(chevrons(0, 0, 0, 0.56, 1)), 0.5, y), A, 0.025, 0.5 + 0.1 * k)
        c.draw(moved(turned(ARROW), 0.5, 3.30, 0.95), P, 0.034)
    elif i == 5:
        for k, y in enumerate((0.60, 2.0, 3.40)):
            c.draw(at(FISH, y, 0.86, flip=k == 1), C if k != 1 else W, 0.021)
        for y in (1.22, 1.36, 2.64, 2.78):
            c.draw(at(WAVE, y, 0.72), VI, 0.014)
    elif i == 6:
        c.draw(at(CRANE, 0.62, 0.84), W, 0.021); c.draw(glyphs(49, 4, 0.5, 2.46, 0.56, 1.27, True), VI, 0.028)
    elif i == 7:
        c.light_box(c.box(0.07, 0.04), G, (1.1,), 0.24); c.ink(at(PILL, 0.58, 0.84), DARK, 0.030); c.ink(glyphs(51, 4, 0.5, 2.5, 0.58, 1.20, True), DARK, 0.028)
    elif i == 8:
        c.draw(at(EYE, 0.60, 0.80), P, 0.022); c.draw(glyphs(53, 4, 0.5, 2.42, 0.54, 1.28, True), VI, 0.026); frame(P, 0.07, 0.008)
    elif i == 9:
        for k, color in enumerate((A, C, P)):
            d = c.box(0.09, 0.08, 0, 0.08 + k * 1.28, 1, 1.36 + k * 1.28)
            c.light_box(d, color, (), 0.34); c.ink(glyphs(55 + k, 1, 0.5, 0.72 + k * 1.28, 0.70), DARK, 0.034)
    elif i == 10:
        c.draw(at(UMBRELLA, 0.66, 0.80), C, 0.020)
        c.draw([[(x, y), (x - 0.03, y + 0.13)] for x, y in ((0.25, 1.25), (0.50, 1.18), (0.76, 1.28), (0.37, 1.48), (0.65, 1.52))], VI, 0.014)
        c.draw(glyphs(59, 3, 0.5, 2.72, 0.60, 1.25, True), C, 0.028)
    elif i == 11:
        c.draw(word("VOSTIMA", 0.5, 2, 0.43, 1.0, True), VI, 0.026); c.draw([[(0.12, 0.2), (0.12, 3.8)], [(0.88, 0.2), (0.88, 3.8)]], P, 0.012)
    elif i == 12:
        c.draw(moved(turned(KEY), 0.5, 0.72, 0.95), G, 0.024); c.draw([[(0.2, 1.38), (0.8, 1.38)]], W, 0.014); c.draw(glyphs(61, 3, 0.5, 2.62, 0.62, 1.25, True), G, 0.028)
    elif i == 13:
        c.light_box(c.box(0.07, 0.04), A, (2.0,), 0.36)
        slant = np.abs(((c.x + c.y) / 0.20) % 1 - 0.5) - 0.25
        c.fill(np.maximum(slant * 0.14, np.maximum(c.box(0.07, 0.04), 1.62 - np.abs(c.y - 2.0))), DARK)
        c.ink(glyphs(63, 4, 0.5, 2.0, 0.60, 1.28, True), DARK, 0.029)
    elif i == 14:
        c.draw(at(MOON, 0.58, 0.66), W, 0.024); c.draw(at(WAVE, 1.08, 0.70), VI, 0.014); c.draw(glyphs(65, 4, 0.5, 2.46, 0.54, 1.28, True), P, 0.027)
    else:
        for lines, color, y in ((GEAR, A, 0.66), (BOLT, G, 2.0), (CUP, C, 3.32)):
            c.draw(at(lines, y, 0.68), color, 0.022); c.tube(np.abs(c.box(0.09, 0.10, 0, y - 0.60, 1, y + 0.60)), color, 0.010)
    c.wear(0.8)
    return to_picture(c.image)


def sign_square(i):
    c = Cell(512, 512, 3000 + i)
    c.casing()
    at = lambda lines, size=0.66, x=0.5, y=0.5, **more: moved(lines, x, y, size, **more)
    ring_ = lambda color, r=0.40, thick=0.012: c.tube(np.abs(np.hypot(c.x - 0.5, c.y - 0.5) - r), color, thick)
    frame = lambda color, r=0.011: c.tube(np.abs(c.box(0.09, 0.07)), color, r)
    if i == 0: c.draw(at(BOWL, 0.70), A, 0.017); frame(P)
    elif i == 1: ring_(C); c.draw(at(FISH, 0.64), W, 0.014)
    elif i == 2: c.draw(at(EYE, 0.78), VI, 0.017); c.draw([[(0.15, 0.84), (0.85, 0.84)], [(0.25, 0.90), (0.75, 0.90)]], P, 0.010)
    elif i == 3: c.draw(at(CRANE, 0.62, 0.52), W, 0.015); ring_(C, 0.42, 0.010)
    elif i == 4: c.draw(at(KEY, 0.76, turn=-40), G, 0.019); frame(G)
    elif i == 5: c.light_box(c.box(0.07, 0.05), W, (), 0.32); c.ink(at(PILL, 0.78), (0.42, 0.012, 0.10), 0.026)
    elif i == 6: c.draw(at(GEAR, 0.78), A, 0.018)
    elif i == 7: c.draw(at(UMBRELLA, 0.74), VI, 0.016); frame(W, 0.008)
    elif i == 8: c.draw(at(CUP, 0.74, 0.53), A, 0.017); ring_(A, 0.43, 0.009)
    elif i == 9: c.draw(at(MOON, 0.60, 0.46, 0.42), W, 0.018); c.draw(at(WAVE, 0.66, 0.5, 0.775) + at(WAVE, 0.46, 0.5, 0.89), VI, 0.012)
    elif i == 10: c.light_box(np.hypot(c.x - 0.5, c.y - 0.5) - 0.41, A, (), 0.40); c.fill(c.area(at(BOLT, 0.68)[0]), DARK)
    elif i == 11: c.draw(at(FLOWER[:5], 0.80, 0.5, 0.52), P, 0.016); c.draw(at(FLOWER[5:], 0.80, 0.5, 0.52), G, 0.014)
    elif i == 12: ring_(C, 0.41, 0.015); ring_(C, 0.36, 0.007); c.draw(at(glyph(77), 0.46), C, 0.022)
    elif i == 13: c.draw(at(CURVED_ARROW, 0.84, 0.47, 0.47), G, 0.024); frame(W, 0.008)
    elif i == 14: c.draw(at(MUSHROOM[:1], 0.74), P, 0.018); c.draw(at(MUSHROOM[1:], 0.74), W, 0.014)
    else: c.light_box(c.box(0.07, 0.05), C, (), 0.30); c.ink(at(SCISSORS, 0.74), DARK, 0.024)
    c.wear(0.8)
    return to_picture(c.image)


def screen(i):
    c = Cell(1024, 576, 4000 + i)
    w, line = c.w, 0.86
    up = np.clip(1 - c.y / line, 0, 1)[..., None]
    sky = {0: ((0.16, 0.030, 0.012), (0.035, 0.006, 0.030)), 1: ((0.16, 0.020, 0.10), (0.012, 0.014, 0.075)), 2: ((0.010, 0.085, 0.10), (0.006, 0.018, 0.045)), 3: ((0.055, 0.010, 0.13), (0.008, 0.006, 0.035))}[i]
    c.image = np.array(sky[0]) * (1 - up) + np.array(sky[1]) * up
    at = lambda lines, x, y, size, **more: moved(lines, x, y, size, **more)
    if i == 0:
        far = np.hypot(c.x - 0.55, c.y - 0.5)
        rays = smooth(0.0, 0.25, np.sin(np.arctan2(c.y - 0.5, c.x - 0.55) * 14))
        c.image = c.image + (0.07 * rays * smooth(0.9, 0.2, far))[..., None] * np.array(A)
        bowl = at(BOWL, 0.55, 0.45, 0.72)
        c.fill(c.area(bowl[0]), np.array(P) * 0.35); c.draw(bowl, A, 0.012)
        c.draw(word("IMBARO", 1.335, 0.36, 0.135, 0.98), W, 0.014); c.draw(glyphs(81, 5, 1.335, 0.58, 0.11), P, 0.007)
    elif i == 1:
        sun = np.hypot(c.x - 1.15, c.y - 0.46) - 0.34
        bands = smooth(-0.1, 0.1, np.sin(c.y * 75) + 1.9 - 3.2 * np.clip(c.y - 0.30, 0, 1))
        c.fill(sun, (0.62, 0.16, 0.10), 0.95); c.image *= (1 - (1 - bands) * smooth(0.0, -0.01, sun) * 0.8)[..., None]
        c.image = c.image + (0.16 * np.exp(-np.maximum(sun, 0) / 0.12))[..., None] * np.array(P)
        hills = 0.70 - 0.07 * np.sin(c.x * 4.0) - 0.04 * np.sin(c.x * 9 + 1)
        c.fill(hills - c.y, (0.016, 0.010, 0.040)); c.draw(at(CRANE, 0.62, 0.40, 0.58), W, 0.011); c.draw(word("NIRUNE", 0.62, 0.77, 0.10, 1.2), C, 0.009)
    elif i == 2:
        for k in range(5):
            c.tube(np.abs(np.hypot(c.x - 1.2, c.y - 0.43) - 0.12 - 0.085 * k), C, 0.004, 0.9 - 0.15 * k)
        for k, (x, y) in enumerate(((1.2, 0.43), (0.98, 0.62), (1.44, 0.25))):
            lines = at(PILL, x, y, 0.34 if k == 0 else 0.20, turn=k * 40)
            c.fill(c.area(lines[0]), (0.34, 0.03, 0.16) if k == 0 else (0.03, 0.20, 0.26)); c.draw(lines, W, 0.008)
        c.draw(word("DREMIA", 0.40, 0.34, 0.11, 0.98), W, 0.011); c.draw(glyphs(85, 4, 0.40, 0.53, 0.10), G, 0.007)
        for k in range(3):
            c.fill(c.box(0, 0.01, 0.16, 0.64 + k * 0.05, 0.74 - 0.14 * k, 0.66 + k * 0.05), np.array(C) * 0.3)
    else:
        deep = np.maximum(c.y - 0.58, 0.002)
        grid = np.minimum(np.abs(((c.x - w / 2) / deep * 0.35) % 1 - 0.5), np.abs((0.35 / deep) % 1 - 0.5))
        c.image = c.image + (smooth(0.5, 0.42, 1 - grid) * 0 + smooth(0.06, 0.0, grid) * smooth(0.58, 0.72, c.y) * 0.35)[..., None] * np.array(P)
        c.draw(at(EYE, w / 2, 0.34, 0.66), VI, 0.012); c.fill(np.hypot(c.x - w / 2, c.y - 0.34) - 0.05, np.array(C) * 0.8)
        c.draw(word("SARVEK", w / 2, 0.70, 0.13, 1.15), C, 0.011); c.draw(glyphs(87, 3, 0.20, 0.36, 0.12, 1.4, True), P, 0.007); c.draw(glyphs(88, 3, w - 0.20, 0.36, 0.12, 1.4, True), P, 0.007)
    # The line that runs by, evenly spaced so that its ends meet.
    color = (A, P, G, C)[i]
    c.fill(line - c.y, (0.010, 0.010, 0.016)); c.fill(np.abs(c.y - line) - 0.004, np.array(color) * 0.5)
    count = 16
    for k in range(count):
        middle = ((k + 0.5) * w / count, 0.93)
        lines = [[(0, 0), (0.001, 0)]] if k % 6 == 5 else glyph(900 + i * 50 + k)
        c.draw(at(lines, *middle, 0.075), color, 0.0055, 0.6)
    return to_picture(c.image)


def hologram(i):
    c = Cell(1024, 576, 5000 + i, (0, 0, 0))
    at = lambda lines, x, y, size, **more: moved(lines, x, y, size, **more)
    w = c.w
    if i == 0:
        lines = at(CRANE, w / 2, 0.47, 0.84)
        c.fill(c.area(lines[0] + lines[1][::-1]), np.array(C) * 0.14); c.draw(lines, C, 0.008)
        c.draw([[(x * 0.94 + 0.035, y * 0.94 + 0.03) for x, y in line] for line in lines[2:4]], VI, 0.004, 0.6)
    elif i == 1:
        for x, y, color, flip in ((0.58, 0.34, P, False), (1.18, 0.64, VI, True)):
            lines = at(FISH, x, y, 0.66, flip=flip)
            c.fill(c.area(lines[0]), np.array(color) * 0.15); c.draw(lines, color, 0.008)
        c.draw([ring(1.25, 0.22, 0.03, 14), ring(1.33, 0.14, 0.018, 12), ring(0.42, 0.70, 0.026, 14), ring(0.50, 0.80, 0.016, 12)], C, 0.004)
    elif i == 2:
        ball = np.hypot(c.x - w / 2, c.y - 0.40)
        c.image = c.image + (0.20 * smooth(0.24, 0.0, ball) * (ball < 0.24))[..., None] * np.array(VI)
        c.draw([ring(w / 2, 0.40, 0.24, 40)], VI, 0.007)
        c.draw([arc(w / 2, 0.40, 0.24, 0.24 * s, 0, 180) for s in (0.3, 0.65)] + [arc(w / 2, 0.40, 0.24, 0.24 * s, 180, 360) for s in (0.3, 0.65)], VI, 0.003, 0.6)
        c.draw([arc(w / 2, 0.40, 0.46, 0.13, -28, 208, 40)], C, 0.007); c.draw([arc(w / 2, 0.40, 0.56, 0.17, -24, 204, 40)], C, 0.004)
        c.draw(word("QUOLTA", w / 2, 0.84, 0.14, 1.2), W, 0.009)
    else:
        lines = at(UMBRELLA, 0.62, 0.50, 0.76)
        c.fill(c.area(lines[0]), np.array(A) * 0.12); c.draw(lines, A, 0.008)
        r = np.random.default_rng(5)
        c.draw([[(x, y), (x - 0.012, y + 0.06)] for x, y in zip(r.uniform(0.15, 1.10, 16), r.uniform(0.03, 0.86, 16)) if not (0.25 < x < 0.98 and y > 0.14)], C, 0.003)
        c.draw(glyphs(91, 3, 1.38, 0.50, 0.20, 1.3, True), C, 0.009)
    # Nothing at the rim, so that the picture floats.
    c.image *= smooth(0.0, 0.05, -c.box(0.01))[..., None]
    return to_picture(c.image)


PAPER = [(0.66, 0.62, 0.54), (0.52, 0.20, 0.33), (0.10, 0.24, 0.29), (0.63, 0.45, 0.16), (0.22, 0.17, 0.33), (0.13, 0.13, 0.20), (0.62, 0.62, 0.60), (0.17, 0.36, 0.33)]
INKS = [((0.50, 0.12, 0.26), (0.10, 0.09, 0.12)), ((0.88, 0.82, 0.74), (0.17, 0.05, 0.13)), ((0.84, 0.64, 0.24), (0.72, 0.80, 0.80)), ((0.14, 0.11, 0.10), (0.46, 0.13, 0.22)),
        ((0.86, 0.48, 0.62), (0.80, 0.78, 0.84)), ((0.86, 0.84, 0.74), (0.74, 0.46, 0.20)), ((0.13, 0.33, 0.38), (0.13, 0.13, 0.15)), ((0.88, 0.80, 0.56), (0.07, 0.13, 0.13))]


def poster(i):
    """Ordinary paint, so without the light of the others. 1 wide and 1.4 high."""
    c = Cell(360, 504, 6000 + i)
    r = c.r
    paper, (first, second) = np.array(PAPER[(i * 3 + i // 8) % 8]), INKS[(i * 3 + i // 8) % 8]
    c.image = paper * np.ones_like(c.image)
    icons = [BOWL, CRANE, EYE, GEAR, FISH, MOON, PILL, UMBRELLA, KEY, FLOWER, CUP, BOLT, MUSHROOM, SCISSORS]
    layout = i % 4
    if layout == 0:
        c.fill(np.hypot(c.x - 0.5, c.y - 0.58) - 0.36, np.array(second) * 0.5 + paper * 0.5)
    elif layout == 1:
        c.fill(0.95 - c.y, second)
    elif layout == 2:
        for k in range(7):
            c.fill(np.abs(c.x + c.y * 0.5 - 0.12 - k * 0.24) - 0.05, np.array(second) * 0.3 + paper * 0.7)
    else:
        c.fill(-c.box(0.05, 0.0), second)
    if i < 14:
        c.ink(moved(icons[i], 0.5, 0.57, 0.64), first, 0.020)
        words = ["MUNAKO", "NIRUNE", "SARVEK", "KELDRO", "TARUVE", "DREMIA", "PLINQA"]
        light = np.array(second) if layout != 1 else paper
        below = np.array(second) if layout == 1 else paper
        if abs(float((light - below).mean())) < 0.22:
            light = np.array(first)
        if i % 2 == 0:
            c.ink(word(words[i // 2], 0.5, 1.10, 0.12, 1.02), light, 0.013)
        else:
            c.ink(glyphs(100 + i, 5, 0.5, 1.10, 0.13), light, 0.011)
        for k in range(3):
            long = r.uniform(0.25, 0.38)
            dashes = np.maximum(np.abs(c.y - 1.23 - k * 0.035) - 0.007, np.abs(c.x - 0.5) - long)
            c.fill(np.maximum(dashes, 0.012 * np.sin(c.x * 90 + k * 2) - 0.004), light, 0.8)
        c.ink(glyphs(130 + i, 3, 0.5, 0.13, 0.09), first, 0.008)
    elif i == 14:
        for k in range(3):
            c.ink(glyphs(150 + k, 2, 0.5, 0.30 + k * 0.40, 0.34, 1.15), first if k % 2 == 0 else second, 0.026)
    else:
        c.ink(moved(STAR, 0.5, 0.6, 0.7), first, 0.03)
    # Folds, sun, rain and fingers.
    c.image = c.image * (0.86 + 0.22 * c.cloud(10)[..., None]) * (0.97 + 0.05 * r.random(c.x.shape)[..., None])
    for d in (np.abs(c.x - 0.5 + 0.004 * np.sin(c.y * 20)), np.abs(c.y - 0.7)):
        c.image = c.image + (0.10 * smooth(0.006, 0.0, d) * c.cloud(12))[..., None] - (0.05 * smooth(0.03, 0.0, d))[..., None]
    wet = smooth(0.48, 0.72, c.cloud(3) * 0.7 + 0.3 * c.y / 1.4)
    c.image *= 1 - np.array([0.25, 0.30, 0.38]) * wet[..., None]
    scuffed = smooth(0.66, 0.72, c.cloud(9, 5))
    c.image = c.image * (1 - 0.5 * scuffed[..., None]) + 0.30 * scuffed[..., None]
    # Torn off at the rim: the glue and the wall show.
    torn = c.box(0.006, 0.0) + 0.045 * (c.cloud(7, 5) - 0.5) + 0.30 * np.maximum(c.cloud(2, 3) - (0.45 if i == 15 else 0.66), 0)
    white = smooth(-0.018, -0.012, torn)[..., None]
    c.image = c.image * (1 - white) + white * (0.50, 0.49, 0.46)
    wall = smooth(-0.004, 0.002, torn)[..., None]
    return np.clip(c.image * (1 - wall) + wall * (np.array((0.20, 0.195, 0.20)) * (0.7 + 0.6 * c.cloud(20)[..., None])), 0, 1)


# name: (columns, rows, picture of one cell)
SHEETS = {"sign_wide": (2, 8, sign_wide), "sign_tall": (8, 2, sign_tall), "sign_square": (4, 4, sign_square), "screen": (2, 2, screen), "hologram": (2, 2, hologram), "posters": (4, 4, poster)}


def make(name):
    from neon_textures import picture
    columns, rows, draw = SHEETS[name]
    sheet = np.concatenate([np.concatenate([draw(y * columns + x) for x in range(columns)], 1) for y in range(rows)], 0)
    picture(name, sheet)
    return name, np.round(sheet.mean((0, 1)), 2)
