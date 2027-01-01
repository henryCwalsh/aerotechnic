"""Draws the ink paintings of Inkwash: hills in the mist, bamboo leaves, blossoms and a circle
in one stroke. Writes models/maps/textures/ink_*.png. Needs Pillow."""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models", "maps", "textures")
RNG = np.random.default_rng(11)
PAPER = np.array([236, 229, 212], float)


def ridge(n, rough, octaves=7, start=2):
    """A line of hills that fits to itself at both ends."""
    x = np.linspace(0, 2 * np.pi, n, endpoint=False)
    out = np.zeros(n)
    for i in range(octaves):
        f = start * 2 ** i
        out += np.abs(np.sin(x * f / 2 + RNG.uniform(0, 6))) * rough ** i * RNG.uniform(0.6, 1.2) if f % 2 == 0 else 0
    return (out - out.min()) / (out.max() - out.min())


def hills():
    w, h = 2048, 384
    page = np.ones((h, w, 3)) * PAPER
    yy = np.arange(h)[:, None]
    for i, (foot, high, dark) in enumerate([(0.50, 0.42, 0.16), (0.64, 0.38, 0.30), (0.80, 0.34, 0.52)]):
        top = (foot - high * ridge(w, 0.52, 7, 4 + 2 * i) ** 1.35) * h
        below = yy - top[None, :]
        inside = 1 / (1 + np.exp(-below / 1.3))
        # Dark at the crest, and lost in the mist further down.
        fade = np.exp(-np.maximum(below, 0) / (h * (0.16 + 0.05 * i)))
        streak = 1 + 0.35 * (np.array(Image.fromarray((RNG.random((h // 3, w // 24)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255 - 0.5)
        ink = np.clip(inside * fade * dark * streak * 1.5, 0, 0.92)[..., None]
        page = page * (1 - ink) + np.array([44, 48, 60]) * ink
    Image.fromarray(page.clip(0, 255).astype(np.uint8)).save(os.path.join(OUT, "ink_hills.png"), optimize=True)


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


def draw_all():
    hills()
    cut("leaves", (256, 256), leaves)
    cut("blossoms", (256, 256), blossoms)
    cut("circle", (512, 512), circle)


if __name__ == "__main__":
    draw_all()
