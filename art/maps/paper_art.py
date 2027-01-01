"""Draws everything in Paper West by hand, so to say: wobbly ink lines, crayon and pencil
hatching on paper. Writes models/maps/textures/paper_*.png. Needs Pillow."""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

from strokes import strokes

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models", "maps", "textures")
INK = (30, 28, 34)
RNG = random.Random(7)


class Sheet:
    """A drawing, measured in metres from the bottom left."""

    def __init__(self, wide, high, scale, paper=None):
        self.w, self.h, self.s = wide, high, scale * 2
        self.image = Image.new("RGBA", (round(wide * self.s), round(high * self.s)), (*paper, 255) if paper else (0, 0, 0, 0))
        self.pen = ImageDraw.Draw(self.image)

    def _at(self, p):
        return p[0] * self.s, (self.h - p[1]) * self.s

    def _wobble(self, points, much, closed=False):
        points = list(points) + ([points[0]] if closed else [])
        out = []
        for a, b in zip(points, points[1:]):
            n = max(1, round(math.dist(a, b) / 0.22))
            for i in range(n):
                t = i / n
                out.append((a[0] + (b[0] - a[0]) * t + RNG.gauss(0, much), a[1] + (b[1] - a[1]) * t + RNG.gauss(0, much)))
        return out + [points[-1]]

    def line(self, points, wide=0.06, color=INK, closed=False, much=0.011):
        path = [self._at(p) for p in self._wobble(points, much, closed)]
        r = wide * self.s / 2
        self.pen.line(path, fill=(*color, 255), width=max(1, round(r * 2)), joint="curve")
        for p in (path[0], path[-1]):
            self.pen.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=(*color, 255))

    def fill(self, points, color, hatch=0.10, ink=0.06, edge=0.0):
        """Crayon: a flat colour with lighter strokes across, and an ink line around it."""
        mask = Image.new("L", self.image.size, 0)
        pen = ImageDraw.Draw(mask)
        path = [self._at(p) for p in points]
        pen.polygon(path, fill=255)
        if edge:  # Of the white paper that is left around a cut-out.
            grown = mask.filter(ImageFilter.MaxFilter(max(3, round(edge * self.s) // 2 * 2 + 1)))
            self.image.paste((244, 236, 216, 255), mask=grown)
            self.pen = ImageDraw.Draw(self.image)
        layer = Image.new("RGBA", self.image.size, (*color, 255))
        pen = ImageDraw.Draw(layer)
        light = tuple(min(255, c + 22) for c in color)
        dark = tuple(max(0, c - 14) for c in color)
        xs, ys = [p[0] for p in path], [p[1] for p in path]
        x, step = min(xs) - (max(ys) - min(ys)), hatch * self.s
        while hatch and x < max(xs):
            pen.line([(x, max(ys)), (x + (max(ys) - min(ys)) * 0.7, min(ys))], fill=(*(light if RNG.random() < 0.7 else dark), 255), width=max(1, round(step * RNG.uniform(0.1, 0.35))))
            x += step * RNG.uniform(0.6, 1.5)
        self.image.paste(layer, mask=mask)
        self.pen = ImageDraw.Draw(self.image)
        if ink:
            self.line(points, ink, closed=True)

    def rect(self, x0, x1, y0, y1, color, **more):
        self.fill([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], color, **more)

    def oval(self, x, y, rx, ry, color, **more):
        self.fill([(x + rx * math.cos(a), y + ry * math.sin(a)) for a in (2 * math.pi * i / 28 for i in range(28))], color, **more)

    def text(self, words, high, x, y, color, wide=0.13):
        for one in strokes(words, high, x, y):
            self.line(one, wide, color, much=0.014)

    def save(self, name):
        self.image.resize((self.image.width // 2, self.image.height // 2), Image.LANCZOS).save(os.path.join(OUT, f"paper_{name}.png"), optimize=True)


def window(s, x, y, w, h, glass=(122, 160, 190)):
    s.rect(x - w / 2, x + w / 2, y, y + h, glass)
    s.line([(x, y), (x, y + h)], 0.04)
    s.line([(x - w / 2, y + h / 2), (x + w / 2, y + h / 2)], 0.04)


def planks(s, y0, y1, step, color=(120, 84, 52)):
    y = y0
    while y < y1:
        s.line([(0, y), (s.w, y)], 0.03, color, much=0.014)
        y += step


def draw_all():
    saloon = Sheet(14, 9, 72, (176, 128, 84))
    planks(saloon, 0.5, 9, 0.55)
    saloon.rect(1.0, 13.0, 6.75, 8.7, (233, 190, 74), ink=0.11)
    saloon.text("SALOON", 1.25, 7, 7.1, (178, 38, 30), 0.24)
    for x in (2.6, 11.4):
        window(saloon, x, 0.95, 1.9, 1.9)
    saloon.rect(0, 14, 3.45, 4.0, (122, 74, 46), ink=0.09)
    for x in (4.75, 9.25):
        window(saloon, x, 0.95, 0.9, 1.9)
    saloon.line([(0.06, 0.06), (13.94, 0.06), (13.94, 8.94), (0.06, 8.94)], 0.13, closed=True)
    saloon.save("saloon")

    bank = Sheet(12, 7.5, 72, (240, 234, 216))
    for i in range(0, 25):
        bank.line([(i * 0.5, 0), (i * 0.5, 7.5)], 0.018, (150, 196, 178), much=0)
        bank.line([(0, i * 0.5), (12, i * 0.5)], 0.018, (150, 196, 178), much=0)
    bank.fill([(0.6, 5.0), (11.4, 5.0), (6, 7.3)], (196, 194, 192), ink=0.11)
    bank.text("BANK", 0.95, 6, 5.3, INK, 0.2)
    bank.rect(0.6, 11.4, 4.55, 5.0, (226, 222, 210), ink=0.09)
    for x in (1.4, 3.4, 8.6, 10.6):
        bank.rect(x - 0.38, x + 0.38, 0.35, 4.55, (232, 230, 222), ink=0.09)
        for dx in (-0.14, 0.12):
            bank.line([(x + dx, 0.6), (x + dx, 4.3)], 0.025, (120, 118, 116))
    bank.save("bank")

    jail = Sheet(12, 6, 72, (206, 196, 178))
    for row in range(11):
        y = row * 0.55
        jail.line([(0, y), (12, y)], 0.03, (120, 110, 98))
        for i in range(13):
            x = i * 1.0 + (0.5 if row % 2 else 0)
            jail.line([(x, y), (x, y + 0.55)], 0.03, (120, 110, 98))
    jail.rect(3.6, 8.4, 4.2, 5.6, (238, 226, 190), ink=0.1)
    jail.text("JAIL", 0.85, 6, 4.5, INK, 0.17)
    for x in (2.0, 10.0):
        jail.rect(x - 0.9, x + 0.9, 1.4, 3.0, (64, 58, 60), ink=0.1)
        for i in range(4):
            jail.line([(x - 0.6 + i * 0.4, 1.4), (x - 0.6 + i * 0.4, 3.0)], 0.1, (170, 168, 168))
    jail.rect(4.9, 7.1, 0, 3.1, (112, 76, 50), ink=0.1)
    jail.oval(6.8, 1.5, 0.1, 0.1, (232, 186, 66), ink=0.03)
    jail.save("jail")

    hotel = Sheet(10, 9, 64, (204, 120, 104))
    planks(hotel, 0.4, 9, 0.5, (150, 74, 64))
    hotel.rect(1.6, 8.4, 7.3, 8.7, (246, 238, 214), ink=0.1)
    hotel.text("HOTEL", 0.9, 5, 7.55, (62, 84, 130), 0.18)
    for y in (1.0, 4.4):
        for x in (1.9, 5.0, 8.1):
            window(hotel, x, y, 1.3, 1.9, (238, 206, 122))
    hotel.line([(0.06, 0.06), (9.94, 0.06), (9.94, 8.94), (0.06, 8.94)], 0.12, closed=True)
    hotel.save("hotel")

    # The horizon on the outer walls: torn layers of paper, one behind the other.
    far = Sheet(32, 12, 32, (246, 186, 112))
    for i, color in enumerate([(250, 200, 120), (252, 214, 144), (248, 224, 172)]):
        far.rect(0, 32, 0, 9.2 - i * 2.2, color, hatch=0.5, ink=0)
    for base, color in (((3.4), (222, 128, 84)), ((2.2), (196, 98, 72)), ((1.2), (160, 76, 64))):
        x, points, torn = 0.0, [(0, 0)], base * 1.2
        while x < 32:
            high = base + RNG.choice([0.2, 1.6, 2.6, 0.4, 0.9]) * (base / 2.2)
            wide = RNG.uniform(1.6, 4.2)
            points += [(x, base * 0.8), (x + 0.3, high), (min(32, x + wide), high + RNG.uniform(-0.2, 0.2)), (min(32, x + wide + 0.4), base * 0.8)]
            x += wide + 0.4 + RNG.uniform(0.2, 1.6)
        # Both ends are equally high, so that the picture can be repeated.
        points = [p for p in points if 0.5 < p[0] < 31.5]
        points = [(0, 0), (0, base * 0.8)] + points + [(32, base * 0.8), (32, 0)]
        far.fill([(a, b + 0.14) for a, b in points[1:-1]] + [(32, 0), (0, 0)], (246, 234, 210), hatch=0, ink=0)
        far.fill(points, color, hatch=0.3, ink=0)
    far.save("horizon")

    cactus = Sheet(2.4, 3.2, 110)
    shape = [(0.95, 0.12), (1.45, 0.12), (1.5, 1.2), (1.75, 1.2), (1.78, 1.9), (2.12, 1.9), (2.1, 1.0), (1.9, 0.82), (1.5, 0.8)]
    left = [(0.9, 1.0), (0.45, 1.05), (0.28, 1.3), (0.28, 2.2), (0.6, 2.2), (0.62, 1.45), (0.92, 1.42)]
    body = [(0.95, 0.12), (1.45, 0.12), (1.48, 2.6), (1.38, 2.82), (1.2, 2.9), (1.02, 2.82), (0.92, 2.6)]
    for part in (left, [(1.46, 0.85), (1.95, 0.9), (2.14, 1.1), (2.14, 2.0), (1.8, 2.0), (1.78, 1.28), (1.46, 1.24)], body):
        cactus.fill(part, (84, 148, 76), edge=0.13, ink=0)
    for part in (left, [(1.46, 0.85), (1.95, 0.9), (2.14, 1.1), (2.14, 2.0), (1.8, 2.0), (1.78, 1.28), (1.46, 1.24)], body):
        cactus.fill(part, (84, 148, 76), ink=0.05)
    for x in (1.1, 1.3):
        cactus.line([(x, 0.3), (x, 2.6)], 0.022)
    cactus.fill([(1.05, 2.86), (0.98, 3.06), (1.2, 2.96), (1.42, 3.06), (1.35, 2.86)], (232, 120, 140), hatch=0.05, ink=0.03)
    cactus.save("cactus")

    cloud = Sheet(5, 2.6, 80)
    lumps = [(1.0, 0.95, 0.75), (1.9, 1.45, 0.9), (3.0, 1.5, 0.85), (3.95, 1.0, 0.75), (2.5, 0.8, 0.7)]
    for x, y, r in lumps:
        cloud.oval(x, y, r, r * 0.9, (236, 236, 240), edge=0.14, ink=0)
    for x, y, r in lumps:
        cloud.oval(x, y, r + 0.03, r * 0.9 + 0.03, (70, 84, 130), hatch=0, ink=0)
    for x, y, r in lumps:
        cloud.oval(x, y, r - 0.03, r * 0.9 - 0.03, (226, 228, 236), hatch=0.14, ink=0)
    cloud.save("cloud")

    sun = Sheet(5, 5, 80)
    for i in range(12):
        a = math.pi * i / 6
        c, n = math.cos(a), math.sin(a)
        p = [(2.5 + c * 1.62 - n * 0.1, 2.5 + n * 1.62 + c * 0.1), (2.5 + c * 2.2, 2.5 + n * 2.2), (2.5 + c * 1.62 + n * 0.1, 2.5 + n * 1.62 - c * 0.1)]
        sun.fill(p, (232, 128, 44), edge=0.13, ink=0.04, hatch=0.04)
    sun.oval(2.5, 2.5, 1.4, 1.4, (246, 186, 58), edge=0.13, ink=0.07)
    for x in (2.05, 2.95):
        sun.oval(x, 2.8, 0.09, 0.12, INK, ink=0, hatch=0)
    sun.line([(1.9 + i * 0.12, 2.2 - 0.38 * math.sin(math.pi * i / 10)) for i in range(11)], 0.07)
    sun.save("sun")

    wanted = Sheet(1.6, 2.2, 160, (226, 190, 128))
    wanted.text("WANTED", 0.26, 0.8, 1.78, INK, 0.05)
    wanted.fill([(0.2, 1.22), (0.5, 1.16), (1.1, 1.16), (1.4, 1.22), (1.15, 1.28), (1.05, 1.62), (0.8, 1.55), (0.55, 1.62), (0.45, 1.28)], (58, 52, 60), hatch=0.03, ink=0.025)
    wanted.oval(0.8, 1.0, 0.24, 0.2, (236, 196, 150), hatch=0.04, ink=0.025)
    wanted.fill([(0.54, 0.98), (1.06, 0.98), (0.8, 0.62)], (70, 50, 110), hatch=0.03, ink=0.025)
    wanted.oval(0.71, 1.07, 0.025, 0.03, INK, hatch=0, ink=0)
    wanted.line([(0.84, 1.08), (0.94, 1.06)], 0.025)
    wanted.text("500", 0.3, 0.8, 0.18, (184, 40, 34), 0.06)
    wanted.save("wanted")


if __name__ == "__main__":
    draw_all()
