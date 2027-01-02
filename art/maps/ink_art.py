"""Draws the ink paintings of Inkwash: bamboo leaves, blossoms and a circle in one stroke, and
for the skyline mountains, a crag, pines and the sun. Writes models/maps/textures/ink_*.png. Needs Pillow."""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models", "maps", "textures")
RNG = np.random.default_rng(11)


def stroke(pen, a, b, wide, shade, bend=0.0, n=26):
    """Thick in the middle, and pointed at the end."""
    (x0, y0), (x1, y1) = a, b
    nx, ny = y1 - y0, x0 - x1
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t + nx * bend * math.sin(math.pi * t)
        y = y0 + (y1 - y0) * t + ny * bend * math.sin(math.pi * t)
        r = wide * (math.sin(math.pi * min(1, t * 0.86 + 0.14)) ** 0.8) * 0.5
        pen.ellipse([x - r, y - r, x + r, y + r], fill=shade)


def cut(name, size, draw):
    image = Image.new("RGBA", (size[0] * 2, size[1] * 2), (40, 42, 50, 0))
    draw(ImageDraw.Draw(image), size[0] * 2, size[1] * 2)
    image.resize(size, Image.LANCZOS).save(os.path.join(OUT, f"ink_{name}.png"), optimize=True)


def leaves(pen, w, h):
    for _ in range(26):
        x, y = w * RNG.uniform(0.3, 0.7), h * RNG.uniform(0.15, 0.6)
        side = RNG.choice([-1, 1])
        long = w * RNG.uniform(0.22, 0.42)
        grey = int(RNG.uniform(22, 95))
        stroke(pen, (x, y), (x + side * long * 0.75, y + long * RNG.uniform(0.35, 0.95)), w * 0.045, (grey, grey + 4, grey + 10, 255), side * 0.10)


def blossoms(pen, w, h):
    for _ in range(46):
        a, r = RNG.uniform(0, 2 * math.pi), math.sqrt(RNG.random()) * 0.42
        x, y = w * (0.5 + r * math.cos(a)), h * (0.5 + r * math.sin(a))
        q = w * RNG.uniform(0.016, 0.034)
        color = [(200, 44, 36, 255), (222, 82, 66, 255), (176, 30, 30, 255)][RNG.integers(3)]
        for i in range(5):
            b = 2 * math.pi * i / 5 + a
            pen.ellipse([x + q * math.cos(b) - q * .8, y + q * math.sin(b) - q * .8, x + q * math.cos(b) + q * .8, y + q * math.sin(b) + q * .8], fill=color)
        pen.ellipse([x - q * .4, y - q * .4, x + q * .4, y + q * .4], fill=(60, 20, 24, 255))


def circle(pen, w, h):
    for hair in range(60):
        off, start = RNG.normal(0, 0.016), RNG.uniform(0, 0.10)
        end = 1 - abs(RNG.normal(0, 0.08)) - 0.05
        grey = int(RNG.uniform(18, 60))
        last = None
        for i in range(140):
            t = start + (end - start) * i / 139
            a = 2 * math.pi * t - 2.2
            r = 0.40 + off * (1 + 0.8 * math.sin(t * 9)) + 0.01 * math.sin(a * 2)
            p = (w * (0.5 + r * math.cos(a)), h * (0.5 + r * math.sin(a)))
            if last:
                pen.line([last, p], fill=(grey, grey, grey + 6, 255), width=5)
            last = p


# --- The skyline. Grey is how much ink lies there and alpha where the layer is, see
# world/styles/ink_mist.gdshader: a place without ink is mist, not paper ---

FAR = np.random.default_rng(29)
WIDE, HIGH = 4096, 640


def smooth_noise(shape, cells):
    """0 to 1, with this many soft spots down and across, and fits to itself sideways."""
    small = FAR.random((max(2, cells[0]), max(2, cells[1])))
    small = np.concatenate([small[:, -2:], small, small[:, :2]], axis=1)
    edge = round(shape[1] * 2 / max(2, cells[1]))
    big = Image.fromarray((small * 255).astype(np.uint8)).resize((shape[1] + 2 * edge, shape[0]), Image.BICUBIC)
    return np.asarray(big, float)[:, edge:edge + shape[1]] / 255


def jagged(n, first, rough, octaves=6):
    """A line that goes up and down around 0, with finer and finer steps."""
    at, out = np.linspace(0, 1, n), np.zeros(n)
    for i in range(octaves):
        cells = first * 2 ** i
        out += np.interp(at, np.linspace(0, 1, cells + 1), FAR.uniform(-1, 1, cells + 1)) * rough ** i
    return out


class Painting:
    def __init__(self, wide=WIDE, high=HIGH):
        self.wide, self.high = wide, high
        self.ink, self.there = np.zeros((high, wide)), np.zeros((high, wide))

    def lay(self, xs, ink, there):
        """A wet layer over what is there. xs may go over the side and comes back on the other."""
        xs = xs % self.wide
        self.ink[:, xs] = self.ink[:, xs] * (1 - there) + ink * there
        self.there[:, xs] = self.there[:, xs] * (1 - there) + there

    def mountain(self, middle, half, top, dark, steep=1.25, rough=0.10, soft=0.34):
        """middle and half in shares of the width, top in shares of the height. Its foot is
        lost in the mist. Strokes run down from the summit, darker away from the sun."""
        c, w = int(middle * self.wide), int(half * self.wide)
        xs = np.arange(c - w, c + w)
        u = np.linspace(-1, 1, len(xs))
        # Rounded at the summit, with a shoulder on one side.
        bend = (np.sqrt(u * u + 0.004) - 0.0632) / 0.939
        line = np.maximum(0, 1 - bend ** (1 / steep)) ** steep
        line += FAR.uniform(0.05, 0.16) * np.exp(-((u - FAR.choice([-1, 1]) * FAR.uniform(0.2, 0.42)) / 0.09) ** 2)
        line = top * self.high * (line + rough * jagged(len(xs), max(3, int(w / 60)), 0.55) * np.minimum(1, (1 - np.abs(u)) * 3) * (0.35 + line))
        up = (self.high - np.arange(self.high))[:, None].astype(float)
        below = line[None, :] - up
        there = 1 / (1 + np.exp(-np.clip(below / 0.8, -40, 40)))
        peak = line.max()
        # The strokes spread out like a fan.
        spread = (xs - c)[None, :] / (np.maximum(0, peak - up) * 0.9 + 0.10 * peak)
        rays = jagged(4096, 40, 0.72, 5)
        bent = spread * 0.30 + 0.5 + 0.02 * (smooth_noise(below.shape, (9, max(3, w // 40))) - 0.5)
        cut = np.interp(np.clip(bent, 0, 1), np.linspace(0, 1, 4096), rays)
        wet = smooth_noise(below.shape, (7, max(3, w // 70)))
        shade = 0.55 + 0.45 * np.tanh(spread * 1.6 + cut * 1.5)
        deep = np.maximum(below, 0) / self.high
        crest = np.exp(-deep * self.high / (2.0 + 4.5 * smooth_noise((1, len(xs)), (2, max(3, w // 25)))))
        body = np.exp(-deep / (soft * (0.35 + 0.65 * top)))
        ink = dark * (0.42 * crest + body * (0.20 + 0.62 * shade * (0.6 + 0.8 * wet) + 0.20 * np.clip(cut, -1, 1)))
        # Nothing is left of it just above the ground.
        ink *= np.clip((up / self.high - 0.03) / 0.16, 0, 1) ** 0.8
        self.lay(xs, np.clip(ink, 0, 1), there)
        return xs, line

    def trees(self, xs, line, count, size, dark):
        """Small firs along a crest, a few dabs each."""
        page = Image.new("L", (len(xs), self.high), 0)
        pen = ImageDraw.Draw(page)
        for _ in range(count):
            i = int(FAR.integers(8, len(xs) - 8))
            if line[i] < self.high * 0.12:
                continue
            tall = size * FAR.uniform(0.6, 1.25)
            foot = self.high - line[i] + tall * 0.25
            pen.line([(i, foot), (i, foot - tall)], fill=255, width=2)
            for k in range(6):
                y, r = foot - tall * (0.22 + 0.13 * k), tall * (0.26 - 0.036 * k) * FAR.uniform(0.7, 1.2)
                lean = FAR.uniform(-0.2, 0.2) * r
                pen.polygon([(i - r + lean, y + r * 0.30), (i + lean, y - r * 0.55), (i + r + lean, y + r * 0.30), (i + lean, y + r * 0.05)], fill=255)
        mask = np.asarray(page.filter(ImageFilter.GaussianBlur(0.7)), float) / 255
        self.lay(xs, np.full(mask.shape, dark), mask)

    def mist(self, low, high, much=1.0):
        """Banks of mist over the foot of everything so far."""
        up = ((self.high - np.arange(self.high)) / self.high)[:, None]
        wave = (smooth_noise(self.ink.shape, (3, 14)) - 0.5) * 0.14
        bank = np.clip((high + wave - up) / (high - low), 0, 1)
        self.lay(np.arange(self.wide), np.zeros_like(self.ink), bank * bank * (3 - 2 * bank) * much)

    def save(self, name):
        pair = [Image.fromarray((np.clip(one, 0, 1) * 255).round().astype(np.uint8)) for one in (self.ink, self.there)]
        Image.merge("LA", pair).save(os.path.join(OUT, f"ink_{name}.png"), optimize=True)


def ranges():
    """Four rings of mountains, the furthest first. Each picture goes around twice, so the
    left edge is north and south, and the middle east and west. The sun stands at 0.556."""
    far = Painting()
    for middle, half, top, dark in ((0.02, 0.15, 0.62, 0.50), (0.90, 0.13, 0.76, 0.55), (0.43, 0.12, 0.70, 0.55), (0.70, 0.13, 0.84, 0.58), (0.34, 0.11, 0.56, 0.5),
                                    (0.80, 0.10, 0.64, 0.55), (0.62, 0.08, 0.52, 0.5), (0.97, 0.10, 0.50, 0.5), (0.51, 0.10, 0.44, 0.45), (0.24, 0.13, 0.40, 0.45)):
        far.mountain(middle, half, top, dark, 1.35, 0.11)
    far.mist(0.02, 0.34)
    far.save("range_far")
    wide = Painting()
    for middle, half, top, dark in ((0.84, 0.10, 0.74, 0.66), (0.37, 0.10, 0.66, 0.64), (0.12, 0.11, 0.50, 0.60), (0.66, 0.09, 0.60, 0.64), (0.93, 0.08, 0.46, 0.62),
                                    (0.29, 0.09, 0.52, 0.64), (0.75, 0.09, 0.50, 0.64), (0.46, 0.07, 0.44, 0.60), (0.20, 0.08, 0.38, 0.60), (0.03, 0.09, 0.36, 0.55), (0.57, 0.08, 0.32, 0.55)):
        xs, line = wide.mountain(middle, half, top, dark, 1.2, 0.13, 0.30)
        wide.trees(xs, line, 40, 13, dark * 0.9)
    wide.mist(0.04, 0.34)
    wide.save("range_wide")
    middle_range = Painting()
    for middle, half, top, dark in ((0.78, 0.08, 0.60, 0.76), (0.24, 0.08, 0.54, 0.76), (0.34, 0.07, 0.48, 0.74), (0.88, 0.07, 0.44, 0.74), (0.68, 0.07, 0.42, 0.74),
                                    (0.15, 0.07, 0.38, 0.72), (0.43, 0.07, 0.34, 0.70), (0.96, 0.08, 0.30, 0.68), (0.05, 0.07, 0.29, 0.68), (0.60, 0.07, 0.30, 0.68), (0.51, 0.06, 0.26, 0.66)):
        xs, line = middle_range.mountain(middle, half, top, dark, 1.1, 0.15, 0.25)
        middle_range.trees(xs, line, 70, 21, dark)
    middle_range.mist(0.04, 0.30)
    middle_range.save("range_middle")
    near = Painting()
    for middle, half, top, dark in ((0.26, 0.07, 0.44, 0.90), (0.74, 0.07, 0.48, 0.90), (0.19, 0.06, 0.34, 0.88), (0.82, 0.06, 0.36, 0.88), (0.33, 0.06, 0.30, 0.86),
                                    (0.67, 0.06, 0.32, 0.86), (0.90, 0.06, 0.25, 0.84), (0.11, 0.06, 0.24, 0.84), (0.42, 0.06, 0.22, 0.80), (0.58, 0.06, 0.20, 0.80)):
        xs, line = near.mountain(middle, half, top, dark, 0.95, 0.16, 0.20)
        near.trees(xs, line, 90, 34, dark)
    near.mist(0.05, 0.27)
    near.save("range_near")


def crag():
    """Two cliffs with a gap between them for a waterfall, at 0.47 of the width."""
    rock = Painting(1536, 1024)
    for middle, half, top, dark in ((0.60, 0.30, 0.80, 0.72), (0.34, 0.24, 0.70, 0.74), (0.75, 0.20, 0.66, 0.80), (0.20, 0.17, 0.52, 0.82), (0.575, 0.105, 0.62, 0.86), (0.385, 0.085, 0.56, 0.86)):
        xs, line = rock.mountain(middle, half, top, dark, 0.62, 0.13, 0.30)
        rock.trees(xs, line, 26, 52, dark)
    rock.mist(0.02, 0.26)
    # The mist ends before the picture does.
    x = np.linspace(0, 1, rock.wide)[None, :]
    rock.there *= np.clip(np.minimum(x, 1 - x) / 0.10, 0, 1)
    rock.save("crag")


def knoll():
    """A wooded hill that stands before the foot of a tower."""
    hill = Painting(1536, 512)
    for middle, half, top, dark in ((0.5, 0.42, 0.70, 0.78), (0.30, 0.24, 0.62, 0.84), (0.70, 0.25, 0.58, 0.84), (0.50, 0.22, 0.44, 0.88)):
        xs, line = hill.mountain(middle, half, top, dark, 0.7, 0.16, 0.30)
        hill.trees(xs, line, 46, 74, dark)
    hill.mist(0.02, 0.34)
    x = np.linspace(0, 1, hill.wide)[None, :]
    hill.there *= np.clip(np.minimum(x, 1 - x) / 0.14, 0, 1)
    hill.save("knoll")


def fuji():
    """One wide mountain with snow on top."""
    w, h = 2048, 640
    x = np.linspace(-1, 1, w)
    line = 0.90 * np.minimum(1.0, np.exp(-(np.maximum(0, np.abs(x) - 0.055)) * 3.1) * 1.0) + 0.006 * jagged(w, 24, 0.6)
    line *= np.clip((1 - np.abs(x)) * 5, 0, 1)
    up = (1 - np.arange(h) / h)[:, None]
    below = line[None, :] - up
    fan = x[None, :] / (np.maximum(0, 0.95 - up) + 0.10)
    cut = np.interp(np.clip(fan * 0.28 + 0.5, 0, 1), np.linspace(0, 1, 4096), jagged(4096, 46, 0.75, 5))
    snow = np.clip((up - 0.60 - 0.10 * cut) / 0.03, 0, 1)
    flank = (0.40 + 0.16 * np.tanh(fan * 2) + 0.12 * cut) * np.clip((up - 0.10) / 0.45, 0, 1)
    rim = np.exp(-np.maximum(below, 0) * h / 3.0)
    ink = np.maximum(flank * (1 - snow) + snow * 0.05 * (1 + cut), rim * 0.5 * np.clip((up - 0.2) / 0.4, 0, 1))
    page = Painting(w, h)
    page.ink = np.clip(ink, 0, 1)
    page.there = 1 / (1 + np.exp(-np.clip(below * h / 0.8, -40, 40))) * np.clip((up - 0.06) / 0.34, 0, 1)
    page.save("fuji")


def sun():
    """A disc in one wash, with an edge that bled into the paper."""
    n = 768
    y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]
    a, r = np.arctan2(y, x), np.hypot(x, y)
    edge = 0.90 + 0.008 * np.sin(a * 5 + 1) + 0.005 * np.sin(a * 13) + 0.004 * np.sin(a * 31 + 2)
    wet = smooth_noise((n, n), (6, 6)) * 0.6 + smooth_noise((n, n), (40, 9)) * 0.4
    page = Painting(n, n)
    page.ink = np.clip(0.80 + 0.22 * wet + 0.16 * np.clip((r - 0.80) / 0.1, 0, 1), 0, 1)
    page.there = np.clip((edge - r) / 0.012, 0, 1) * np.clip(0.80 + 0.28 * wet, 0, 1)
    page.save("sun")


def pines():
    """Three old pines side by side: a bent stem, and flat clouds of needles."""
    one, big = 768, 2
    sheet = Image.new("LA", (one * 3, one))
    for which, lean in enumerate((0.16, -0.13, 0.05)):
        w = one * big
        ink, mask = Image.new("L", (w, w), 190), Image.new("L", (w, w), 0)
        pens = ImageDraw.Draw(ink), ImageDraw.Draw(mask)

        def dab(points, grey, wide):
            for pen, fill in zip(pens, (grey, 255)):
                pen.line(points, fill=fill, width=wide, joint="curve")
        stem = [(w * (0.5 + lean * (math.sin(t * 4.2 + which) * 0.55 + t * 0.5) * (0.3 + t)), w * (1.0 - 0.84 * t)) for t in np.linspace(0, 1, 40)]
        for i, (a, b) in enumerate(zip(stem, stem[1:])):
            dab([a, b], 215, int(w * 0.040 * (1 - i / 48)) + 2)
        pads = []
        for i, t in enumerate(np.linspace(0.40, 1.0, 8 if which != 1 else 7) + np.append(FAR.uniform(-0.03, 0.03, 7 if which != 1 else 6), 0)):
            at = stem[min(39, int(t * 39))]
            far = w * 0.30 * (1.12 - t) * FAR.uniform(0.8, 1.25) * (1 if (i + which) % 2 else -1) if t < 0.97 else 0
            tip = (at[0] + far, at[1] - w * 0.03)
            if far:
                dab([at, ((at[0] + tip[0]) / 2, at[1] + w * 0.012), tip], 215, int(w * 0.011))
            pads.append((tip, w * (0.235 - 0.10 * t) * FAR.uniform(0.85, 1.2)))
        for (x, y), r in pads:
            for k in range(int(900 * (r / (w * 0.15)) ** 1.5)):
                # Denser below, where less light comes.
                a, q = FAR.uniform(0, 2 * math.pi), math.sqrt(FAR.random())
                px, py = x + r * q * math.cos(a), y + r * 0.40 * q * math.sin(a) - r * 0.10
                way, long = FAR.uniform(-2.75, -0.40), r * FAR.uniform(0.10, 0.22)
                shade = int(np.clip(196 + 60 * (py - y) / (r * 0.34) + FAR.uniform(-40, 30), 120, 250))
                dab([(px, py), (px + math.cos(way) * long, py + math.sin(way) * long)], shade, int(max(3, w * 0.0028)))
        pair = Image.merge("LA", (ink, mask)).resize((one, one), Image.LANCZOS)
        sheet.paste(pair, (one * which, 0))
    sheet.save(os.path.join(OUT, "ink_pines.png"), optimize=True)


def draw_all():
    cut("leaves", (256, 256), leaves)
    cut("blossoms", (256, 256), blossoms)
    cut("circle", (512, 512), circle)
    for draw in (ranges, crag, knoll, fuji, sun, pines):
        draw()


if __name__ == "__main__":
    draw_all()
