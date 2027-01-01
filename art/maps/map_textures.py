"""Tiling textures and materials for the maps. Run like the map scripts, after changing
something here: writes models/maps/textures/*.png and models/maps/materials/*.tres.

    python map_textures.py            all of them
    python map_textures.py slate rock  only these
    python map_textures.py materials   all materials, without the pictures
"""
from concurrent.futures import ProcessPoolExecutor
import math
import os
import struct
import sys
import zlib

import numpy as np

import mapkit

SIZE = 1024
FOLDER = os.path.join(mapkit.ROOT, "models", "maps")
V, U = np.mgrid[0:SIZE, 0:SIZE] / SIZE  # V runs down, like the rows of a picture.


def rng(seed):
    return np.random.default_rng(seed)


def noise(seed, cells, octaves=5, gain=0.5, stretch=(1, 1)):
    """Smooth noise from 0 to 1 that repeats without a seam. stretch: cells along (u, v)."""
    r, total, weight, amount = rng(seed), np.zeros((SIZE, SIZE)), 1.0, 0.0
    cu, cv = cells * stretch[0], cells * stretch[1]
    for _ in range(octaves):
        grid = r.random((cv, cu))
        y, x = V * cv, U * cu
        yi, xi = y.astype(int), x.astype(int)
        fy, fx = y - yi, x - xi
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        a, b = grid[yi % cv, xi % cu], grid[yi % cv, (xi + 1) % cu]
        c, d = grid[(yi + 1) % cv, xi % cu], grid[(yi + 1) % cv, (xi + 1) % cu]
        total += weight * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        amount += weight
        weight *= gain
        cu, cv = min(cu * 2, SIZE), min(cv * 2, SIZE)
    total /= amount
    return (total - total.min()) / (total.max() - total.min())


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def courses(seed, rows, per_row, gap, ragged=0.35, wobble=0.0, offset=0.5):
    """Bricks or stones in rows. Returns (distance to the nearest joint in shares of
    a row's height, from 0 to 0.5; a random number per stone; u and v inside the stone)."""
    r = rng(seed)
    v = V * rows + wobble * (noise(seed + 90, 6, 3) - 0.5)
    row = np.floor(v).astype(int) % rows
    inside_v = v - np.floor(v)
    distance, tone, inside_u = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    aspect = rows / per_row
    for i in range(rows):
        cuts = (np.arange(per_row) + ragged * (r.random(per_row) - 0.5)) / per_row + (i % 2) * offset / per_row
        cuts = np.sort(cuts % 1.0)
        mask = row == i
        u = (U[mask] + wobble * 0.02 * (noise(seed + 91, 8, 2)[mask] - 0.5)) % 1.0
        k = np.searchsorted(cuts, u, side="right") - 1
        left = cuts[k]
        right = np.where(k + 1 < per_row, cuts[(k + 1) % per_row], cuts[0] + 1.0)
        left = np.where(k < 0, cuts[-1] - 1.0, left)
        right = np.where(k < 0, cuts[0], right)
        width = right - left
        inside_u[mask] = (u - left) / width
        du = np.minimum(u - left, right - u) * rows
        dv = np.minimum(inside_v[mask], 1 - inside_v[mask])
        distance[mask] = np.minimum(du, dv)
        tone[mask] = r.random(per_row)[k % per_row]
    return distance, tone, inside_u, inside_v


def cells(seed, count):
    """Rounded stones: (distance to the edge between two stones, random number per stone)."""
    r = rng(seed)
    spots = (np.stack(np.mgrid[0:count, 0:count], -1).reshape(-1, 2) + 0.15 + 0.7 * r.random((count * count, 2))) / count
    tones = r.random(count * count)
    first, second, tone = np.full((SIZE, SIZE), 9.0), np.full((SIZE, SIZE), 9.0), np.zeros((SIZE, SIZE))
    for (y, x), t in zip(spots, tones):
        dy, dx = np.abs(V - y), np.abs(U - x)
        d = np.hypot(np.minimum(dy, 1 - dy), np.minimum(dx, 1 - dx)) * count
        closer = d < first
        second = np.where(closer, first, np.minimum(second, d))
        tone = np.where(closer, t, tone)
        first = np.where(closer, d, first)
    return second - first, tone


def write_png(name, pixels):
    data = (np.clip(pixels, 0, 1) * 255 + 0.5).astype(np.uint8)
    raw = b"".join(b"\0" + row.tobytes() for row in data)
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    with open(os.path.join(FOLDER, "textures", name + ".png"), "wb") as file:
        file.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", data.shape[1], data.shape[0], 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))


def normals(height, metres, tile):
    """height is in metres. Y points up, as Godot wants it."""
    pixel = tile / SIZE
    du = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * pixel) * metres
    dv = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * pixel) * metres
    n = np.stack([-du, dv, np.ones_like(du)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


# --- Each returns (colour, height from 0 to 1, roughness) ---

def ashlar(a, b, joint, seed=1, rows=6, per_row=4, ragged=0.5):
    d, tone, _, _ = courses(seed, rows, per_row, 0.04, ragged, 0.10)
    grain, stain = noise(seed + 1, 24, 5, 0.65), noise(seed + 2, 4, 5)
    stone = step(0.015, 0.075, d + 0.03 * (grain - 0.5))
    color = mix(a, b, np.clip(tone * 0.75 + 0.45 * (stain - 0.5) + 0.12, 0, 1)) * (0.80 + 0.36 * grain)[..., None]
    color = mix(joint, color, stone)
    chips = step(0.74, 0.80, noise(seed + 3, 14, 4)) * 0.35
    return color, stone * (0.72 + 0.2 * tone) + 0.16 * grain - chips * 0.2, 0.86 + 0.1 * (1 - grain)


def cobble(a, b, joint, seed=11, count=11):
    d, tone = cells(seed, count)
    grain = noise(seed + 1, 32, 5, 0.6)
    stone = step(0.03, 0.30, d)
    color = mix(joint, mix(a, b, tone) * (0.76 + 0.42 * grain)[..., None], step(0.03, 0.12, d))
    return color, stone * 0.85 + 0.12 * grain, 0.92 - 0.12 * stone


def flags(a, b, joint, seed=21, rows=3, per_row=3, ragged=0.6, wobble=0.04):
    d, tone, _, _ = courses(seed, rows, per_row, 0.02, ragged, wobble)
    grain, wear = noise(seed + 1, 20, 6, 0.6), noise(seed + 2, 3, 4)
    stone = step(0.008, 0.028, d)
    color = mix(joint, mix(a, b, np.clip(tone * 0.7 + wear * 0.4, 0, 1)) * (0.82 + 0.32 * grain)[..., None], stone)
    return color, stone * (0.8 + 0.1 * tone) + 0.1 * grain, 0.88 - 0.14 * wear


def planks(a, b, seed=31, count=6, joints=2, dark=(0.07, 0.05, 0.035)):
    """The boards run along U."""
    d, tone, _, _ = courses(seed, count, joints, 0.03, 0.8, 0.0, 0.37)
    fibre = noise(seed + 1, 3, 6, 0.62, (1, 22))
    knots = noise(seed + 2, 5, 3, 0.5, (1, 3))
    board = step(0.012, 0.05, d)
    color = mix(a, b, np.clip(tone * 0.6 + fibre * 0.6 - 0.1, 0, 1)) * (0.75 + 0.38 * fibre - 0.25 * step(0.72, 0.85, knots))[..., None]
    return mix(dark, color, board), board * (0.85 + 0.1 * tone) + 0.10 * fibre, 0.78 + 0.12 * fibre


def shingles(a, b, seed=41, rows=10, per_row=9, round_=0.0):
    """Roof tiles. The lower edge of each lies on the row below: V runs down the roof."""
    d, tone, u, v = courses(seed, rows, per_row, 0.03, 0.25)
    grain = noise(seed + 1, 30, 4, 0.6)
    side = step(0.0, 0.05, np.minimum(u, 1 - u) - round_ * np.clip(v - 0.6, 0, 1) * 0.5)
    shade = (0.45 + 0.55 * step(0.0, 0.24, v)) * (0.55 + 0.45 * side)
    color = mix(a, b, tone) * (0.76 + 0.4 * grain)[..., None] * shade[..., None]
    moss = step(0.64, 0.80, noise(seed + 2, 5, 5)) * 0.55
    color = mix(color, np.array([0.21, 0.24, 0.12]) * (0.7 + 0.6 * grain)[..., None], moss)
    return color, v * 0.8 * side + 0.12 * grain, 0.80 - 0.15 * tone + 0.15 * moss


def plaster(a, b, seed=51):
    grain, stain = noise(seed, 40, 5, 0.65), noise(seed + 1, 3, 5)
    cracks = 1 - step(0.0, 0.012, np.abs(noise(seed + 2, 5, 5) - 0.5))
    color = mix(a, b, stain) * (0.90 + 0.16 * grain - 0.18 * cracks * step(0.5, 0.7, stain))[..., None]
    return color, 0.6 + 0.3 * grain + 0.3 * noise(seed + 3, 8, 3) - 0.2 * cracks, 0.93 + 0 * grain


def plain(a, b, seed, cells_=16, rough=(0.5, 0.7), stretch=(1, 1)):
    n, big = noise(seed, cells_, 5, 0.6, stretch), noise(seed + 1, 4, 4)
    return mix(a, b, 0.6 * n + 0.4 * big), n, rough[0] + (rough[1] - rough[0]) * n


def cloth(a, seed=61):
    weave = 0.5 + 0.25 * (np.sin(U * 2 * np.pi * 128) + np.sin(V * 2 * np.pi * 128))
    folds = noise(seed, 4, 4)
    return np.asarray(a) * (0.72 + 0.22 * weave + 0.22 * folds)[..., None], weave, 0.95 + 0 * weave


def rock(a, b, seed=71):
    ridges = 1 - np.abs(noise(seed, 5, 7, 0.55) * 2 - 1)
    grain, layers = noise(seed + 1, 40, 4, 0.6), noise(seed + 2, 3, 5, 0.5, (1, 4))
    return mix(a, b, np.clip(ridges * 0.7 + layers * 0.4 - 0.1, 0, 1)) * (0.72 + 0.4 * grain)[..., None], ridges * 0.8 + 0.2 * grain, 0.94 + 0 * grain


def grass(a, b, seed=81):
    blades, patches = noise(seed, 90, 3, 0.7, (1, 1)), noise(seed + 1, 5, 5)
    return mix(a, b, np.clip(patches * 0.8 + 0.5 * (blades - 0.4), 0, 1)) * (0.62 + 0.66 * blades)[..., None], blades, 0.97 + 0 * blades


def concrete(a, b, seed=101, boards=0, panel=0, pits=0.5, streaks=0.5, lines=1):
    """boards: how many upright planks the form had. panel: rows and columns of cast
    panels, each with its tie holes. streaks: dirt that ran down."""
    grain, blotch = noise(seed, 44, 5, 0.65), noise(seed + 1, 4, 6, 0.55)
    run = noise(seed + 2, 1, 6, 0.62, (26, 1)) * noise(seed + 3, 4, 4)
    tone = np.clip(0.62 * blotch + 0.5 * grain - 0.1, 0, 1)
    height, shade = 0.72 + 0.10 * grain, 0.86 + 0.22 * grain
    if boards:
        d, t, _, _ = courses(seed + 4, boards, lines, 0.02, 0.4)
        d, t = d.T, t.T  # Upright.
        wood = noise(seed + 5, 2, 6, 0.6, (boards * 5, 1))
        seam = step(0.0, 0.05, d)
        height = height - 0.28 * (1 - seam) + 0.17 * t + 0.13 * wood
        shade = shade * (0.80 + 0.20 * seam) * (0.90 + 0.15 * t) * (0.93 + 0.14 * wood)
    if panel:
        pu, pv = (U * panel) % 1.0, (V * panel) % 1.0
        edge = np.minimum(np.minimum(pu, 1 - pu), np.minimum(pv, 1 - pv)) / panel
        joint = step(0.0012, 0.0042, edge)
        ties = np.ones_like(U)
        for x in (0.22, 0.78):
            for y in (0.25, 0.75):
                ties = np.minimum(ties, step(0.006, 0.0095, np.hypot(pu - x, pv - y) / panel))
        tone_of = rng(seed + 6).random((panel, panel))[(V * panel).astype(int) % panel, (U * panel).astype(int) % panel]
        height = height * (0.35 + 0.65 * joint) * (0.4 + 0.6 * ties)
        shade = shade * (0.55 + 0.45 * joint) * (0.5 + 0.5 * ties) * (0.92 + 0.14 * tone_of)
    holes = step(0.79, 0.84, noise(seed + 7, 70, 2, 0.5)) * pits
    color = mix(a, b, tone) * (shade * (1 - 0.35 * holes))[..., None]
    dirt = np.clip(step(0.22, 0.55, run) * streaks, 0, 1)
    color = color * (1 - np.asarray([0.42, 0.46, 0.52]) * dirt[..., None])
    return color, height - 0.35 * holes, 0.84 + 0.12 * grain - 0.1 * dirt


def rust(a, b, seed=121):
    spots, grain = noise(seed, 6, 6, 0.6), noise(seed + 1, 40, 4)
    t = step(0.46, 0.95, spots * 0.75 + 0.35 * grain) * (0.55 + 0.45 * noise(seed + 2, 90, 3))
    return mix(a, b, t) * (0.74 + 0.4 * grain)[..., None], 0.5 + 0.3 * t * grain, 0.5 + 0.4 * t


def grating(a, seed=131, bars=16):
    """Steel you can see is open: dark holes between bars."""
    across, along = np.abs(((U * bars) % 1) - 0.5) * 2, np.abs(((V * bars / 4) % 1) - 0.5) * 2
    bar = np.maximum(step(0.52, 0.64, across), step(0.86, 0.91, along))
    n = noise(seed, 20, 4)
    return mix((0.018, 0.02, 0.022), np.asarray(a) * (0.75 + 0.4 * n)[..., None], bar), bar, 0.9 - 0.35 * bar


def azulejo(ink, second, seed=301, tiles=8):
    """Painted and glazed tiles. Four of them make one flower with a star around it."""
    d = np.minimum.reduce([(U * tiles) % 1, 1 - (U * tiles) % 1, (V * tiles) % 1, 1 - (V * tiles) % 1])
    x, y = np.abs(((U * tiles / 2) % 1) - 0.5) * 2, np.abs(((V * tiles / 2) % 1) - 0.5) * 2
    r, turned = np.hypot(x, y), np.arctan2(y, x)
    corner = np.hypot(1 - x, 1 - y)
    petals = np.abs(np.cos(4 * turned))
    line = lambda what, width: 1 - step(width, width + 0.035, np.abs(what))
    strong = np.maximum.reduce([1 - step(0.10, 0.13, r), line(r - 0.20 - 0.24 * petals, 0.030), line(corner - 0.62, 0.030), 1 - step(0.13, 0.17, corner), line(corner - 0.30, 0.022)])
    soft = np.maximum(1 - step(0.02, 0.06, r - 0.16 - 0.20 * petals), (1 - step(0.50, 0.54, corner)) * step(0.34, 0.38, corner))
    brush, tone = noise(seed, 26, 4, 0.6), rng(seed + 1).random((tiles, tiles))[(V * tiles).astype(int), (U * tiles).astype(int)]
    color = mix((0.80, 0.79, 0.75), second, soft * (0.50 + 0.35 * brush))
    color = mix(color, ink, strong * (0.72 + 0.28 * brush)) * (0.90 + 0.10 * tone)[..., None]
    glaze = step(0.018, 0.045, d)
    return mix((0.50, 0.47, 0.42), color, glaze), glaze * (0.9 + 0.1 * tone), 0.62 - 0.40 * glaze + 0.1 * brush


def calcada(seed=311, count=26, waves=False):
    """Little blocks of limestone, as in the streets of Lisbon. The dark ones make waves."""
    d, tone = cells(seed, count)
    grain = noise(seed + 1, 40, 4, 0.6)
    dark = 1 - step(0.235, 0.255, np.abs((V * 2 + 0.16 * np.sin(2 * np.pi * U * 2)) % 1 - 0.5)) if waves else np.zeros_like(U)
    color = mix(mix((0.60, 0.57, 0.51), (0.78, 0.75, 0.68), tone), mix((0.13, 0.135, 0.15), (0.22, 0.22, 0.235), tone), dark)
    stone = step(0.02, 0.16, d)
    return mix((0.36, 0.33, 0.28), color * (0.84 + 0.24 * grain)[..., None], stone), stone * 0.8 + 0.15 * grain, 0.82 - 0.22 * stone * tone


def sign(letter, ink, seed=321):
    """A wall picture of painted tiles with one large letter. One repeat is the whole picture."""
    from PIL import Image, ImageDraw, ImageFont
    page = Image.new("L", (SIZE, SIZE), 0)
    draw, mid = ImageDraw.Draw(page), SIZE // 2
    font = ImageFont.load_default(SIZE * 0.66)
    draw.text((mid, mid), letter, 255, font, anchor="mm", stroke_width=SIZE // 60, stroke_fill=255)
    for inset, width in ((0.045, 0.022), (0.085, 0.006)):
        draw.rounded_rectangle([SIZE * inset] * 2 + [SIZE * (1 - inset)] * 2, SIZE * 0.07, outline=255, width=int(SIZE * width))
    for a in (0.155, 0.845):
        for b in (0.155, 0.845):
            for k in range(4):
                x, y = SIZE * a + math.cos(k * math.pi / 2) * SIZE * 0.022, SIZE * b + math.sin(k * math.pi / 2) * SIZE * 0.022
                draw.ellipse((x - SIZE * 0.018, y - SIZE * 0.018, x + SIZE * 0.018, y + SIZE * 0.018), fill=255)
    tiles, brush = 8, noise(seed, 20, 4, 0.6)
    d = np.minimum.reduce([(U * tiles) % 1, 1 - (U * tiles) % 1, (V * tiles) % 1, 1 - (V * tiles) % 1])
    tone = rng(seed + 1).random((tiles, tiles))[(V * tiles).astype(int), (U * tiles).astype(int)]
    color = mix((0.82, 0.81, 0.77), ink, np.asarray(page) / 255.0 * (0.78 + 0.22 * brush)) * (0.91 + 0.09 * tone)[..., None]
    glaze = step(0.012, 0.03, d)
    return mix((0.50, 0.47, 0.42), color, glaze), glaze * (0.9 + 0.1 * tone), 0.62 - 0.40 * glaze


# name: (metres per repeat, height of the relief in metres, metallic, texture)
RED, BLUE = (0.42, 0.045, 0.04), (0.045, 0.10, 0.36)
SURFACES = {
    # Medieval
    "stone": (2.4, 0.022, 0, lambda: ashlar((0.44, 0.385, 0.315), (0.66, 0.60, 0.50), (0.27, 0.235, 0.195))),
    "stone_dark": (2.4, 0.024, 0, lambda: ashlar((0.26, 0.245, 0.235), (0.42, 0.395, 0.365), (0.15, 0.14, 0.13), 201, 5, 3)),
    "stone_trim": (2.0, 0.006, 0, lambda: plain((0.58, 0.53, 0.44), (0.76, 0.71, 0.61), 211, 24, (0.8, 0.95))),
    "cobble": (2.2, 0.022, 0, lambda: cobble((0.30, 0.285, 0.265), (0.50, 0.465, 0.415), (0.135, 0.125, 0.10))),
    "flagstone": (3.0, 0.014, 0, lambda: flags((0.38, 0.355, 0.32), (0.58, 0.54, 0.475), (0.18, 0.165, 0.14))),
    "planks": (1.8, 0.010, 0, lambda: planks((0.24, 0.155, 0.085), (0.44, 0.305, 0.18))),
    "timber": (1.6, 0.006, 0, lambda: planks((0.13, 0.085, 0.05), (0.235, 0.16, 0.10), 231, 2, 1)),
    "slate": (2.4, 0.022, 0, lambda: shingles((0.14, 0.165, 0.20), (0.27, 0.295, 0.335))),
    "clay": (2.4, 0.026, 0, lambda: shingles((0.36, 0.155, 0.075), (0.58, 0.31, 0.15), 241, 10, 9, 0.5)),
    "shingle": (2.4, 0.024, 0, lambda: shingles((0.25, 0.155, 0.09), (0.43, 0.29, 0.17), 251, 11, 12)),
    "plaster": (2.6, 0.006, 0, lambda: plaster((0.66, 0.58, 0.44), (0.83, 0.765, 0.63))),
    "iron": (1.0, 0.002, 0.85, lambda: plain((0.10, 0.10, 0.105), (0.20, 0.195, 0.19), 261, 24, (0.42, 0.75))),
    "gold": (1.0, 0.001, 1.0, lambda: plain((0.80, 0.53, 0.16), (1.0, 0.76, 0.33), 271, 12, (0.22, 0.42))),
    "copper": (2.0, 0.003, 0.3, lambda: rust((0.17, 0.36, 0.30), (0.33, 0.215, 0.12), 281)),
    "cloth_red": (1.0, 0.0015, 0, lambda: cloth(RED)), "cloth_blue": (1.0, 0.0015, 0, lambda: cloth(BLUE)),
    "cloth_cream": (1.0, 0.0015, 0, lambda: cloth((0.74, 0.66, 0.48))),
    "rock": (6.0, 0.20, 0, lambda: rock((0.20, 0.185, 0.165), (0.46, 0.43, 0.38))),
    "grass": (3.0, 0.03, 0, lambda: grass((0.085, 0.13, 0.04), (0.21, 0.27, 0.085))),
    "leaves": (2.0, 0.08, 0, lambda: grass((0.075, 0.125, 0.045), (0.20, 0.28, 0.09), 291)),
    # Brutal
    "board_concrete": (3.0, 0.012, 0, lambda: concrete((0.39, 0.375, 0.345), (0.60, 0.58, 0.535), 101, 20)),
    "panel_concrete": (5.0, 0.012, 0, lambda: concrete((0.43, 0.415, 0.385), (0.63, 0.61, 0.565), 111, 0, 2)),
    "raw_concrete": (4.0, 0.008, 0, lambda: concrete((0.40, 0.39, 0.36), (0.58, 0.565, 0.525), 121, streaks=0.35)),
    "dark_concrete": (4.0, 0.010, 0, lambda: concrete((0.19, 0.185, 0.175), (0.33, 0.32, 0.30), 131, 14, streaks=0.7)),
    "paving": (4.0, 0.010, 0, lambda: flags((0.36, 0.35, 0.33), (0.53, 0.515, 0.48), (0.14, 0.135, 0.125), 141, 3, 2, 0.0, 0.0)),
    "steel": (1.5, 0.002, 0.7, lambda: plain((0.17, 0.175, 0.18), (0.30, 0.305, 0.31), 151, 20, (0.38, 0.62))),
    "rust": (2.0, 0.004, 0.45, lambda: rust((0.27, 0.255, 0.235), (0.37, 0.175, 0.075))),
    "grating": (1.6, 0.012, 0.6, lambda: grating((0.31, 0.31, 0.30))),
    "paint_red": (2.0, 0.003, 0.1, lambda: rust((0.50, 0.075, 0.05), (0.27, 0.13, 0.08), 161)),
    "paint_blue": (2.0, 0.003, 0.1, lambda: rust((0.055, 0.15, 0.42), (0.25, 0.15, 0.10), 161)),
    "paint_yellow": (2.0, 0.003, 0.1, lambda: rust((0.72, 0.47, 0.07), (0.33, 0.19, 0.09), 171)),
    # A town by the sea
    "azulejo": (1.28, 0.002, 0, lambda: azulejo((0.05, 0.13, 0.40), (0.30, 0.46, 0.70))),
    "azulejo_gold": (1.28, 0.002, 0, lambda: azulejo((0.07, 0.16, 0.38), (0.80, 0.53, 0.13), 331)),
    "calcada": (2.0, 0.010, 0, calcada), "calcada_wave": (3.2, 0.012, 0, lambda: calcada(341, 30, True)),
    "limewash": (2.6, 0.005, 0, lambda: plaster((0.76, 0.74, 0.70), (0.88, 0.86, 0.82), 351)),
    "sign_a": (1.0, 0.002, 0, lambda: sign("A", (0.05, 0.13, 0.40))), "sign_b": (1.0, 0.002, 0, lambda: sign("B", (0.05, 0.13, 0.40))),
}
# Without a texture: (colour, roughness, metallic, how bright it shines by itself)
PLAIN = {
    "window_warm": ((0.86, 0.46, 0.16), 0.35, 0.0, 0.30), "window_dark": ((0.035, 0.045, 0.06), 0.12, 0.2, 0.0), "flame": ((1.0, 0.45, 0.10), 1.0, 0.0, 2.2),
    "lamp": ((1.0, 0.93, 0.80), 0.6, 0.0, 1.3), "void": ((0.012, 0.012, 0.014), 1.0, 0.0, 0.0), "water": ((0.03, 0.05, 0.055), 0.06, 0.0, 0.0),
    "glow_red": ((1.0, 0.12, 0.07), 0.6, 0.0, 1.2), "glow_blue": ((0.08, 0.32, 1.0), 0.6, 0.0, 1.2),
    # Far away: a flat colour is enough.
    "far_stone": ((0.47, 0.44, 0.41), 1.0, 0.0, 0.0), "far_roof": ((0.23, 0.235, 0.26), 1.0, 0.0, 0.0), "far_concrete": ((0.50, 0.50, 0.49), 1.0, 0.0, 0.0),
    "far_hill": ((0.33, 0.37, 0.34), 1.0, 0.0, 0.0),
    # These two shine a little, like things do behind a lot of air.
    "far_mist_cool": ((0.45, 0.48, 0.52), 1.0, 0.0, 0.22), "far_haze_cool": ((0.55, 0.60, 0.66), 1.0, 0.0, 0.42),
    # Pale, so that a tint can still make it any mountain in the haze.
    "far_haze_warm": ((0.66, 0.71, 0.77), 1.0, 0.0, 0.0),
}
mapkit.TILE.update({name: one[0] for name, one in SURFACES.items()})


# Little to see in these, so half the size is enough.
SMALL = {"stone_trim", "timber", "plaster", "iron", "gold", "copper", "cloth_red", "cloth_blue", "cloth_cream", "leaves", "grass", "rock", "steel", "rust", "grating",
         "paint_red", "paint_blue", "paint_yellow", "sign_a", "sign_b"}


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://models/maps/textures/{file}"

[params]

compress/mode=2
compress/high_quality=true
compress/normal_map={normal}
mipmaps/generate=true
roughness/mode={rough}
detect_3d/compress_to=0
"""


def _half(picture):
    return (picture[::2, ::2] + picture[1::2, ::2] + picture[::2, 1::2] + picture[1::2, 1::2]) / 4


def _make(name):
    tile, depth, metallic, make = SURFACES[name]
    color, height, rough = make()
    rough = np.broadcast_to(rough, (SIZE, SIZE))
    pictures = [color, normals(height, depth, tile), _half(np.stack([0.55 + 0.45 * step(0.1, 0.7, height), rough, np.full_like(rough, metallic)], -1))]
    if name in SMALL:
        pictures = [_half(one) for one in pictures]
    for end, picture in zip(("", "_normal", "_orm"), pictures):
        write_png(name + end, picture)
        path = os.path.join(FOLDER, "textures", name + end + ".png.import")
        if not os.path.exists(path):  # Godot fills in the rest.
            open(path, "w", newline="\n").write(IMPORT.format(file=name + end + ".png", normal=1 if end == "_normal" else 2, rough=0))
    return name, np.round(color.mean((0, 1)), 2)


def _resource(name, values, textures=()):
    text = '[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://world/map_surface.gdshader" id="shader"]\n'
    text += "".join(f'[ext_resource type="Texture2D" path="res://models/maps/textures/{t}.png" id="{slot}"]\n' for slot, t in textures)
    text += f'\n[resource]\nresource_name = "{name}"\nshader = ExtResource("shader")\n'
    text += "".join(f"shader_parameter/{key} = {value}\n" for key, value in values)
    text += "".join(f'shader_parameter/{slot}_texture = ExtResource("{slot}")\n' for slot, t in textures)
    open(os.path.join(FOLDER, "materials", name + ".tres"), "w", newline="\n").write(text)


def main(only):
    for folder in ("textures", "materials"):
        os.makedirs(os.path.join(FOLDER, folder), exist_ok=True)
    # "materials" writes only those: the pictures take half a minute.
    paint = "materials" not in only
    only = [name for name in only if name != "materials"]
    wanted = [name for name in SURFACES if not only or name in only]
    if paint:
        with ProcessPoolExecutor(6) as pool:
            for name, mean in pool.map(_make, wanted):
                print(name, "mean", mean)
    for name in wanted:
        _resource(name, [("metallic", 1.0 if SURFACES[name][2] else 0.0)], (("albedo", name), ("normal", name + "_normal"), ("orm", name + "_orm")))
    for name, (color, rough, metallic, shine) in PLAIN.items():
        c = "Color(" + ", ".join(f"{v:g}" for v in color) + ", 1)"
        _resource(name, [("tint", c), ("roughness", rough), ("metallic", metallic)] + ([("shine", c), ("shine_strength", shine)] if shine else []))


if __name__ == "__main__":
    main(sys.argv[1:])
