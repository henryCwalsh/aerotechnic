"""The patterns that are laid into the stone of Monolith: a meander, a laurel and the star
in the floor. Run it with any Python that has numpy and Pillow. White is the metal.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

PLACE = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "models", "maps", "textures")
KEY = ("11111110", "10000010", "10111010", "10100010", "10111110", "10000000", "11111111")
SHARP = 4


def key_rows():
    """One unit of the meander between two lines: 8 cells long and 11 high."""
    return np.array([[1] * 8, [0] * 8] + [[int(c) for c in row] for row in KEY] + [[0] * 8, [1] * 8], float)


def save(name, picture):
    path = os.path.join(PLACE, name + ".png")
    picture.save(path)
    # Like every other texture of the maps, but Godot gives it an id of its own.
    like = open(os.path.join(PLACE, "azulejo.png.import")).read()
    if not os.path.exists(path + ".import"):
        lines = [line for line in like.split("\n") if not line.startswith(("uid=", "path.", "dest_files="))]
        open(path + ".import", "w", newline="\n").write("\n".join(lines).replace("azulejo.png", name + ".png"))


def meander():
    rows = np.kron(key_rows(), np.ones((46, 64)))
    picture = Image.fromarray((rows * 255).astype(np.uint8)).resize((512, 256), Image.LANCZOS)
    save("greek_meander", picture)


def leaf(draw, x, y, turn, long, wide, fill=255):
    """A leaf from its stalk, with a rib left out."""
    c, s = math.cos(turn), math.sin(turn)
    put = lambda a, b: (x + c * a - s * b, y + s * a + c * b)
    ts = np.linspace(0, 1, 14)
    side = [(t * long, wide * math.sin(math.pi * t ** .8) ** 1.1) for t in ts]
    draw.polygon([put(a, b) for a, b in side] + [put(a, -b) for a, b in side[::-1]], fill=fill)
    draw.line([put(long * .12, 0), put(long * .8, 0)], fill=0, width=max(1, int(wide * .18)))


def laurel():
    w, h = 512 * SHARP, 128 * SHARP
    big = Image.new("L", (w * 3, h), 0)
    draw = ImageDraw.Draw(big)
    draw.line([(0, h / 2), (w * 3, h / 2)], fill=255, width=int(h * .03))
    for i in range(18):
        x = i * w / 6
        for s in (-1, 1):
            leaf(draw, x + (w / 24 if s > 0 else 0), h / 2, s * .55, w / 6 * 1.12, h * .115)
        draw.ellipse([x + w / 9 - h * .05, h * .5 - h * .05, x + w / 9 + h * .05, h * .5 + h * .05], fill=255)
    save("greek_laurel", big.crop((w, 0, w * 2, h)).resize((512, 128), Image.LANCZOS))


def star():
    n = 1024 * 3
    picture = Image.new("L", (n, n), 0)
    draw = ImageDraw.Draw(picture)
    c = n / 2
    ring = lambda r, wide: draw.ellipse([c - r * c, c - r * c, c + r * c, c + r * c], outline=255, width=int(wide * c))
    for r, wide in ((.985, .018), (.745, .012), (.20, .014)):
        ring(r, wide)
    for i in range(16):  # Sixteen rays, every other one shorter.
        a, r, w = 2 * math.pi * i / 16, (.56, .44)[i % 2], .055
        tip, side = vec(a) * r, vec(a + math.pi / 2) * w
        foot = vec(a) * .235
        for s in (-1, 1):
            draw.polygon([tuple(c + c * p) for p in (foot, foot + vec(a) * .05 + side * s, tip)], fill=255 if s > 0 else 120)
    for i in range(8):
        a = 2 * math.pi * (i + .5) / 8
        x, y = c + c * .09 * vec(a)
        leaf(draw, x - c * .05 * math.cos(a), y - c * .05 * math.sin(a), a, c * .12, c * .028)
    for i in range(36):  # Leaves around the star.
        a = 2 * math.pi * i / 36
        for s in (-1, 1):
            x, y = c + c * .655 * vec(a)
            leaf(draw, x, y, a + math.pi / 2 + s * .6, c * .12, c * .02)
    # The meander runs around between two lines.
    cells = key_rows()[1:-1]
    yy, xx = np.mgrid[0:n, 0:n]
    far, turn = np.hypot(xx - c, yy - c) / c, np.arctan2(yy - c, xx - c) / (2 * math.pi) % 1
    row = np.floor((far - .765) / (.965 - .765) * len(cells)).astype(int)
    col = np.floor(turn * 32 * 8).astype(int) % 8
    inside = (row >= 0) & (row < len(cells))
    flat = np.array(picture)
    flat[inside] = np.maximum(flat[inside], cells[len(cells) - 1 - row[inside], col[inside]] * 255)
    save("greek_star", Image.fromarray(flat).resize((1024, 1024), Image.LANCZOS))


def vec(a):
    return np.array((math.cos(a), math.sin(a)))


if __name__ == "__main__":
    meander()
    laurel()
    star()
