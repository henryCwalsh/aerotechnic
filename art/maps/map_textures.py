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


def grains(seed, count):
    """Like cells(), but quick for thousands of them."""
    r = rng(seed)
    spots, tones = 0.1 + 0.8 * r.random((count, count, 2)), r.random((count, count))
    y, x = V * count, U * count
    yi, xi = y.astype(int), x.astype(int)
    first, second, tone = np.full((SIZE, SIZE), 9.0), np.full((SIZE, SIZE), 9.0), np.zeros((SIZE, SIZE))
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            cv, cu = (yi + j) % count, (xi + i) % count
            d = np.hypot(yi + j + spots[cv, cu, 0] - y, xi + i + spots[cv, cu, 1] - x)
            second = np.minimum(second, np.maximum(first, d))
            tone = np.where(d < first, tones[cv, cu], tone)
            first = np.minimum(first, d)
    return second - first, tone


def even(x):
    """The same picture with every value from 0 to 1 equally common, so that a limit on
    it is a share of the surface."""
    out = np.empty(x.size)
    out[np.argsort(x, axis=None)] = np.linspace(0, 1, x.size)
    return out.reshape(x.shape)


def cloud(seed, low, high, slope=1.6, stretch=(1, 1)):
    """Noise without the squares that noise() shows: only waves that fit from low to high
    times into the picture. A large slope makes it soft. Evenly from 0 to 1."""
    fv, fu = np.meshgrid(np.fft.fftfreq(SIZE, 1 / SIZE), np.fft.rfftfreq(SIZE, 1 / SIZE), indexing="ij")
    f = np.hypot(fu / stretch[0], fv / stretch[1])
    f[0, 0] = 1
    pass_ = f ** -slope * step(low * 0.5, low, f) * step(high * 1.5, high, f)
    return even(np.fft.irfft2(np.fft.rfft2(rng(seed).normal(size=(SIZE, SIZE))) * pass_, (SIZE, SIZE)))


def blur(x, pixels):
    f2 = np.fft.fftfreq(SIZE)[:, None] ** 2 + np.fft.rfftfreq(SIZE)[None, :] ** 2
    return np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * (np.pi * pixels) ** 2 * f2), (SIZE, SIZE))


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def scratches(seed, count, longest, thin=0.0009, lean=None):
    """Fine straight lines, 0 to 1. longest and thin are shares of the picture.
    lean: the angle most of them have."""
    r, out = rng(seed), np.zeros((SIZE, SIZE))
    for _ in range(count):
        angle = r.random() * np.pi if lean is None else lean + r.normal() * 0.25
        long, x, y = longest * (0.25 + 0.75 * r.random()), r.random(), r.random()
        du, dv = (U - x + 0.5) % 1 - 0.5, (V - y + 0.5) % 1 - 0.5
        along, across = du * np.cos(angle) + dv * np.sin(angle), dv * np.cos(angle) - du * np.sin(angle)
        across = across + 0.12 * along * along / longest * r.normal()
        fade = step(0.5, 0.2, np.abs(along) / long)
        out = np.maximum(out, fade * step(thin * 1.6, thin * 0.5, np.abs(across)) * (0.35 + 0.65 * r.random()))
    return out


def spots(seed, count, small, large):
    """Round marks, 0 to 1, each with its own strength."""
    r, out = rng(seed), np.zeros((SIZE, SIZE))
    rough = 0.25 * (noise(seed + 1, 40, 3) - 0.5)
    for _ in range(count):
        x, y, size = r.random(), r.random(), small + (large - small) * r.random() ** 2
        d = np.hypot((U - x + 0.5) % 1 - 0.5, (V - y + 0.5) % 1 - 0.5) / size + rough
        out = np.maximum(out, step(1.0, 0.75, d) * (0.4 + 0.6 * r.random()))
    return out


def drips(seed, places, length, width=0.006):
    """What ran down from (u, v) in places. V runs down."""
    r, out = rng(seed), np.zeros((SIZE, SIZE))
    wave = 0.006 * (noise(seed + 1, 5, 3) - 0.5)
    for x, y in places:
        long, wide = length * (0.3 + 0.7 * r.random()), width * (0.5 + r.random())
        down = (V - y) % 1.0
        across = np.abs((U - x + wave + 0.5) % 1 - 0.5) / (wide * (0.6 + 0.8 * down / long))
        out = np.maximum(out, step(1.0, 0.2, across) * np.clip(1 - down / long, 0, 1) * (0.35 + 0.65 * r.random()))
    return out


def crack(seed, count, width=0.006, much=0.5):
    """Thin wandering lines, only in some places."""
    n = noise(seed, count, 6, 0.55)
    return (1 - step(0.0, width, np.abs(n - 0.5))) * step(much, much + 0.12, noise(seed + 1, 3, 3))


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
        file.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", data.shape[1], data.shape[0], 8, 6 if data.shape[2] == 4 else 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))


def hollows(height):
    """Dark where the surface lies lower than what is around it."""
    near = np.clip(1 + 1.6 * np.minimum(height - blur(height, 6), 0) + 0.8 * np.minimum(height - blur(height, 2), 0), 0.25, 1)
    return np.minimum(0.55 + 0.45 * step(0.1, 0.7, height), near)


def normals(height, metres, tile):
    """height is in metres. Y points up, as Godot wants it."""
    pixel = tile / SIZE
    du = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * pixel) * metres
    dv = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * pixel) * metres
    n = np.stack([-du, dv, np.ones_like(du)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


# --- Each returns (colour, height from 0 to 1, roughness) ---

def ashlar(a, b, joint, seed=1, rows=6, per_row=4, ragged=0.5):
    """Hewn blocks in lime mortar. Each has its own colour, tool marks and worn rim."""
    d, tone, u, v = courses(seed, rows, per_row, 0.04, ragged, 0.05)
    grain, soft, sand = cloud(seed + 1, 40, 350, 0.8), cloud(seed + 2, 5, 60, 1.6), grains(seed + 3, 300)[1]
    hue = (tone * 7.31) % 1  # Warm and cool blocks beside each other.
    edge = d + 0.045 * (cloud(seed + 4, 14, 160, 1.3) - 0.5)
    stone = step(0.030, 0.058, edge)
    rim = step(0.05, 0.17, edge)
    # Strokes of the chisel, leaning another way on every block.
    lean = np.where(hue > 0.5, 1, -1)
    strokes = cloud(seed + 5, 40, 300, 0.7, (0.12, 1)) * (lean > 0) + cloud(seed + 6, 40, 300, 0.7, (1, 0.12)) * (lean < 0)
    pits = step(0.955, 0.985, cloud(seed + 7, 30, 180, 1.0))
    spall = step(0.935, 0.950, cloud(seed + 8, 6, 120, 1.5))  # A flake split off.
    color = mix(a, b, np.clip(0.62 * tone + 0.22 * soft + 0.16 * grain, 0, 1)) * (0.92 + 0.10 * grain + 0.07 * strokes)[..., None]
    color = color * (1 + (hue - 0.5)[..., None] * np.array([0.10, 0.02, -0.10]))
    color = color * (0.84 + 0.16 * rim)[..., None] * (1 - 0.35 * pits)[..., None]
    color = mix(color, np.asarray(b) * 1.04, 0.45 * spall)
    lime = np.asarray(joint) * (0.86 + 0.18 * sand + 0.14 * grain)[..., None]
    gap = step(0.90, 0.95, cloud(seed + 9, 8, 90, 1.3))  # Mortar that fell out.
    lime = lime * (1 - 0.55 * gap)[..., None] * (0.80 + 0.20 * step(0.028, 0.0, edge))[..., None]
    height = stone * (0.58 + 0.12 * tone + 0.20 * np.sqrt(rim)) + 0.05 * grain + 0.06 * strokes * stone - 0.10 * pits - 0.10 * spall * stone + (1 - stone) * (0.34 + 0.05 * sand - 0.25 * gap)
    return mix(lime, color, stone), height, 0.88 + 0.08 * grain - 0.10 * rim * tone + 0.04 * (1 - stone)


def cobble(a, b, joint, seed=11, count=11):
    d, tone = cells(seed, count)
    grain, soft = cloud(seed + 1, 40, 350, 0.7), cloud(seed + 2, 10, 90, 1.4)
    edge = d + 0.05 * (soft - 0.5)
    stone, dome = step(0.06, 0.13, edge), np.sqrt(np.clip(step(0.04, 0.55, edge), 0, 1))
    hue = (tone * 5.7) % 1
    color = mix(a, b, np.clip(0.7 * tone + 0.3 * soft, 0, 1)) * (0.80 + 0.14 * grain + 0.14 * dome)[..., None]
    color = color * (1 + (hue - 0.5)[..., None] * np.array([0.10, 0.0, -0.08]))
    earth = np.asarray(joint) * (0.75 + 0.5 * grain)[..., None]
    pits = step(0.95, 0.985, cloud(seed + 3, 30, 160, 1.0)) * stone
    return mix(earth, color * (1 - 0.3 * pits)[..., None], stone), stone * (0.35 + 0.45 * dome + 0.08 * tone) + 0.08 * grain - 0.06 * pits, 0.96 - 0.30 * dome * (0.5 + 0.5 * tone) + 0.05 * grain


def flags(a, b, joint, seed=21, rows=3, per_row=3, ragged=0.6, wobble=0.04):
    """Large slabs, trodden smooth in the middle and broken a little at the rim."""
    d, tone, _, _ = courses(seed, rows, per_row, 0.02, ragged, wobble)
    grain, soft, sand = cloud(seed + 1, 40, 350, 0.8), cloud(seed + 2, 3, 50, 1.7), grains(seed + 3, 300)[1]
    edge = d + 0.007 * (cloud(seed + 4, 8, 90, 1.6) - 0.5)
    stone, rim = step(0.010, 0.019, edge), step(0.012, 0.055, edge)
    hue = (tone * 7.31) % 1
    chip = step(0.93, 0.95, cloud(seed + 5, 10, 120, 1.3)) * step(0.06, 0.02, d)
    pits = step(0.965, 0.99, cloud(seed + 6, 30, 200, 0.9))
    lines = crack(seed + 7, 3, 0.0028, 0.66) * stone
    color = mix(a, b, np.clip(0.60 * tone + 0.25 * soft + 0.15 * grain, 0, 1)) * (0.90 + 0.10 * grain + 0.08 * sand)[..., None]
    color = color * (1 + (hue - 0.5)[..., None] * np.array([0.04, 0.01, -0.04]))
    color = color * ((0.86 + 0.14 * rim) * (1 - 0.3 * pits) * (1 - 0.55 * lines))[..., None]
    color = mix(color, np.asarray(b) * 1.03, 0.4 * chip)
    color = mix(np.asarray(joint) * (0.8 + 0.4 * sand)[..., None], color, stone)
    height = stone * (0.72 + 0.08 * tone + 0.10 * rim) + 0.05 * grain + 0.03 * sand - 0.08 * pits - 0.2 * lines - 0.16 * chip * stone
    return color, height, 0.90 - 0.20 * rim * soft + 0.05 * grain


def planks(a, b, seed=31, count=6, joints=2, dark=(0.07, 0.05, 0.035)):
    """Oak. The boards run along U: each was cut from another place of the tree."""
    d, tone, u, v = courses(seed, count, joints, 0.03, 0.8, 0.0, 0.37)
    which = (tone * 977).astype(int)
    shift = (which * 0.377) % 1
    across = (v - 0.5) + 0.9 * (shift - 0.5) + 0.22 * (cloud(seed + 1, 2, 9, 2.0, (0.5, 2)) - 0.5)
    # Year rings, cut lengthwise: lines that bend round into arches.
    rings = across * (6 + 7 * shift) + 1.6 * np.sin(2 * np.pi * (U + shift)) * (across ** 2)
    knot = np.zeros((SIZE, SIZE))
    r = rng(seed + 2)
    for _ in range(count + 1):
        x, y = r.random(), (r.integers(count) + 0.3 + 0.4 * r.random()) / count
        far = np.hypot(((U - x + 0.5) % 1 - 0.5) * count * 0.55, (V - y) * count)
        rings = rings + 1.5 * np.exp(-(far / 0.16) ** 2)
        knot = np.maximum(knot, step(0.10, 0.045, far))
    late = (rings % 1.0) ** 3  # Every ring ends dark and hard.
    fibre, soft = cloud(seed + 3, 40, 450, 0.8, (0.03, 1)), cloud(seed + 4, 2, 30, 1.7, (0.4, 1))
    check = step(0.975, 0.995, cloud(seed + 5, 20, 260, 0.9, (0.02, 1)))  # Dry wood splits.
    board, rim = step(0.014, 0.030, d), step(0.02, 0.10, d)
    nails = np.zeros((SIZE, SIZE))
    for side in (0.03, 0.97):
        for place in (0.24, 0.76):
            nails = np.maximum(nails, step(0.035, 0.022, np.hypot((u - side) * count / joints, v - place)))
    color = mix(a, b, np.clip(0.50 * tone + 0.30 * soft + 0.28 * fibre - 0.05, 0, 1)) * (1.06 - 0.26 * late + 0.10 * fibre - 0.05)[..., None]
    color = color * ((0.80 + 0.20 * rim) * (1 - 0.45 * knot) * (1 - 0.55 * check))[..., None]
    color = mix(color, (0.11, 0.10, 0.10), nails * 0.85)
    height = board * (0.72 + 0.10 * tone + 0.10 * rim) + 0.07 * late + 0.08 * fibre - 0.22 * check - 0.05 * knot - 0.10 * nails
    return mix(dark, color, board), height, 0.70 + 0.14 * fibre + 0.10 * (1 - late) - 0.10 * soft - 0.15 * nails


def shingles(a, b, seed=41, rows=10, per_row=9, round_=0.0):
    """Roof tiles. The lower edge of each lies on the row below: V runs down the roof."""
    d, tone, u, v = courses(seed, rows, per_row, 0.03, 0.25)
    grain, soft = cloud(seed + 1, 40, 350, 0.8), cloud(seed + 2, 4, 60, 1.5)
    layers_ = cloud(seed + 3, 12, 200, 1.2, (0.35, 1))  # Slate splits in sheets, clay keeps the strokes of the hand.
    nick = 0.05 * (cloud(seed + 4, 20, 160, 1.2) - 0.5)
    side = step(0.005, 0.045, np.minimum(u, 1 - u) + nick * 0.4 - round_ * np.clip(v - 0.6, 0, 1) * 0.5)
    lower = step(0.995, 0.955, v + nick)  # The broken edge at the foot of each.
    hue = (tone * 6.13) % 1
    shade = (0.42 + 0.58 * step(0.0, 0.16, v)) * (0.50 + 0.50 * side) * (0.72 + 0.28 * lower)
    color = mix(a, b, np.clip(0.68 * tone + 0.32 * soft, 0, 1)) * (0.88 + 0.12 * grain + 0.10 * layers_)[..., None] * shade[..., None]
    color = color * (1 + (hue - 0.5)[..., None] * np.array([0.14, 0.0, -0.12]))
    spot = step(0.945, 0.965, cloud(seed + 5, 12, 160, 1.3)) * side  # Lichen.
    color = mix(color, (0.46, 0.47, 0.40), 0.40 * spot)
    return color, v * 0.72 * side * lower + 0.05 * grain + 0.10 * layers_ + 0.08 * tone, 0.72 - 0.16 * tone + 0.10 * grain + 0.18 * spot


def plaster(a, b, seed=51):
    """Lime, put on by hand over laths, and painted over many times."""
    grain, soft, trowel = cloud(seed, 50, 350, 0.7), cloud(seed + 1, 2, 30, 1.8), cloud(seed + 2, 5, 50, 1.5, (0.5, 1))
    lines = crack(seed + 3, 5, 0.0035, 0.55)
    thin = step(0.90, 0.96, cloud(seed + 4, 4, 90, 1.5))  # The last coat came off.
    color = mix(a, b, np.clip(0.55 * soft + 0.30 * trowel + 0.15 * grain, 0, 1)) * (0.97 + 0.05 * grain)[..., None]
    color = mix(color, np.asarray(a) * 0.86, 0.55 * thin)
    return color * (1 - 0.35 * lines)[..., None], 0.55 + 0.08 * grain + 0.35 * trowel - 0.25 * lines - 0.10 * thin, 0.90 + 0.06 * grain


def rolled(a, b, seed, rough=(0.38, 0.62)):
    """Smooth metal from the mill: almost flat, with fine lines one way."""
    soft, line, skin = cloud(seed, 2, 30, 1.8), cloud(seed + 1, 40, 400, 0.6, (0.05, 1)), cloud(seed + 2, 10, 200, 1.2)
    color = mix(a, b, 0.50 * soft + 0.20 * line + 0.30 * skin)
    return color, 0.5 + 0.04 * line + 0.05 * skin + 0.25 * soft, rough[0] + (rough[1] - rough[0]) * (0.55 * skin + 0.25 * soft + 0.20 * line)


def dressed(a, b, seed):
    """Fine stone that was rubbed smooth, with the small holes it had in it."""
    grain, soft, bed = cloud(seed, 60, 400, 0.6), cloud(seed + 1, 2, 40, 1.8), cloud(seed + 2, 8, 120, 1.3, (0.3, 1))
    pits = step(0.985, 0.997, cloud(seed + 3, 30, 200, 1.0))
    color = mix(a, b, 0.40 * soft + 0.35 * bed + 0.25 * grain) * (1 - 0.20 * pits)[..., None]
    return color, 0.6 + 0.16 * grain + 0.25 * bed - 0.3 * pits, 0.82 + 0.10 * grain - 0.06 * soft


def forged(a, b, seed):
    """Iron from the anvil: flat spots of the hammer and black scale."""
    far, tone = grains(seed, 22)
    dent, scale = blur(step(0.0, 0.6, far), 3), cloud(seed + 1, 20, 300, 1.0)
    bare = step(0.72, 0.95, scale) * step(0.3, 0.8, dent)
    return mix(a, b, np.clip(0.35 * tone + 0.35 * scale + 0.30 * bare, 0, 1)), 0.5 + 0.35 * dent + 0.10 * scale, 0.62 - 0.22 * bare + 0.10 * scale


def cloth(a, seed=61):
    """Heavy wool. Threads of uneven thickness and colour, and soft folds."""
    threads = 128
    x, y = np.sin(U * np.pi * threads), np.sin(V * np.pi * threads)
    over = ((U * threads).astype(int) + (V * threads).astype(int)) % 2
    yarn = np.where(over, np.abs(x) * (0.5 + 0.5 * np.abs(y)), np.abs(y) * (0.5 + 0.5 * np.abs(x)))
    uneven = cloud(seed + 1, 20, 200, 0.7, (1, 0.05)) * over + cloud(seed + 2, 20, 200, 0.7, (0.05, 1)) * (1 - over)
    folds, fuzz = cloud(seed, 2, 12, 2.0), cloud(seed + 3, 80, 450, 0.3)
    color = np.asarray(a) * (0.66 + 0.24 * yarn + 0.16 * uneven + 0.12 * folds + 0.08 * fuzz)[..., None]
    return color, 0.55 * yarn + 0.15 * uneven + 0.5 * folds, 0.93 + 0.05 * fuzz


def rock(a, b, seed=71):
    ridges = 1 - np.abs(noise(seed, 5, 7, 0.55) * 2 - 1)
    grain, layers = noise(seed + 1, 40, 4, 0.6), noise(seed + 2, 3, 5, 0.5, (1, 4))
    return mix(a, b, np.clip(ridges * 0.7 + layers * 0.4 - 0.1, 0, 1)) * (0.72 + 0.4 * grain)[..., None], ridges * 0.8 + 0.2 * grain, 0.94 + 0 * grain


def grass(a, b, seed=81):
    blades = np.maximum(cloud(seed, 50, 420, 0.5, (0.35, 1.3)), cloud(seed + 2, 50, 420, 0.5, (1.3, 0.35)))
    patches, clover = cloud(seed + 1, 2, 30, 1.7), step(0.93, 0.98, cloud(seed + 3, 14, 120, 1.1))
    blades = even(blades)
    color = mix(a, b, np.clip(patches * 0.45 + 0.55 * blades, 0, 1)) * (0.60 + 0.62 * blades)[..., None]
    return mix(color, np.asarray(b) * (0.75, 1.0, 0.9), 0.4 * clover), blades, 0.90 + 0.08 * (1 - blades)


def concrete(a, b, seed=101, boards=0, panel=0, pits=0.5, streaks=0.5, lines=1):
    """boards: how many upright planks the form had. panel: rows and columns of cast
    panels, each with its tie holes. streaks: dirt that ran down."""
    grain, blotch = cloud(seed, 40, 350, 0.7), cloud(seed + 1, 3, 40, 1.8)
    run = noise(seed + 2, 1, 6, 0.62, (26, 1)) * noise(seed + 3, 4, 4)
    tone = 0.32 * blotch + 0.26 * grain + 0.17
    height, shade = 0.72 + 0.10 * grain, 0.90 + 0.14 * grain
    rusty = np.zeros((SIZE, SIZE))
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
        for x, y in ((0.11, 0.125), (0.61, 0.375), (0.39, 0.875)):  # The ends of ties rust.
            rusty = np.maximum(rusty, 0.8 * drips(seed + 9, [(x, y)], 0.12, 0.004) + step(0.012, 0.005, np.hypot(U - x, V - y)))
        height = height * (0.35 + 0.65 * joint) * (0.4 + 0.6 * ties)
        shade = shade * (0.55 + 0.45 * joint) * (0.5 + 0.5 * ties) * (0.92 + 0.14 * tone_of)
    # Air bubbles that stood against the form: many small ones, a few large.
    holes = np.maximum(step(0.978, 0.992, cloud(seed + 7, 40, 120, 1.0)), step(0.985, 0.995, cloud(seed + 8, 110, 260, 0.8))) * 2 * pits
    color = mix(a, b, tone) * (shade * (1 - 0.35 * holes))[..., None]
    dirt = np.clip(step(0.22, 0.60, run) * streaks * 0.6, 0, 1)
    color = color * (1 - np.asarray([0.42, 0.46, 0.52]) * dirt[..., None])
    color = mix(color, (0.34, 0.20, 0.12), np.clip(rusty, 0, 1) * 0.55)
    return color, height - 0.35 * holes, 0.84 + 0.12 * grain - 0.1 * dirt


def rust(a, b, seed=121):
    """Rust over plain steel or paint, in scales."""
    spread, scale = cloud(seed, 4, 120, 1.5), cloud(seed + 1, 30, 400, 0.8)
    t = step(0.60, 0.95, spread * 0.8 + 0.28 * scale)
    lines = scratches(seed + 2, 30, 0.12)
    color = mix(a, b, t) * (0.88 + 0.16 * scale)[..., None]
    return mix(color, np.asarray(a) * 1.25, 0.35 * lines * (1 - t)), 0.5 + 0.30 * t * scale - 0.10 * lines, 0.48 + 0.40 * t + 0.06 * scale


def painted(a, seed):
    """Only the coat, rolled on. Chips and rust are laid over it by the shader."""
    soft, peel, lines = cloud(seed, 2, 24, 1.8), cloud(seed + 1, 60, 260, 0.5), scratches(seed + 2, 40, 0.09, 0.0008)
    color = np.asarray(a) * (0.94 + 0.08 * soft + 0.04 * peel)[..., None]
    return mix(color, np.asarray(a) * 0.5 + 0.28, 0.25 * lines), 0.6 + 0.05 * peel + 0.10 * soft - 0.15 * lines, 0.38 + 0.12 * soft + 0.15 * lines


def grating(a, seed=131, bars=16):
    """Steel you can see is open: dark holes between bars."""
    across, along = np.abs(((U * bars) % 1) - 0.5) * 2, np.abs(((V * bars / 4) % 1) - 0.5) * 2
    bar, rod = step(0.52, 0.60, across), step(0.86, 0.90, along)
    top = np.maximum(step(0.62, 0.72, across), rod * 0.6)
    n, old = cloud(seed, 30, 350, 0.8), step(0.70, 0.95, cloud(seed + 1, 5, 120, 1.4))
    solid = np.maximum(bar, rod)
    color = np.asarray(a) * ((0.62 + 0.45 * top) * (0.88 + 0.22 * n))[..., None]
    color = mix(color, (0.30, 0.19, 0.12), 0.55 * old * (1 - 0.5 * top))
    return mix((0.018, 0.02, 0.022), color, solid), solid * (0.7 + 0.3 * top) + 0.02 * n, 0.92 - solid * (0.48 - 0.30 * old)


# --- For the layers of map_surface.gdshader, shared by all materials ---

def wear():
    """Red: where paint comes off first. Green and blue: the slope of that. Alpha: soft
    clouds, for stains."""
    warp = [14 * (cloud(903 + i, 5, 30, 1.8) - 0.5) for i in range(2)]
    y, x = ((np.mgrid[0:SIZE, 0:SIZE] + np.array(warp)).round().astype(int)) % SIZE
    # Flakes: every small cell breaks off as one piece, with straight sides.
    flakes = grains(905, 44)[1][y, x]
    rag = even(cloud(901, 4, 220, 1.45)[y, x] + 0.16 * (flakes - 0.5) + 0.10 * (grains(906, 90)[1] - 0.5))
    rag = even(blur(rag, 0.8))
    slope = [(np.roll(rag, -1, a) - np.roll(rag, 1, a)) * 6 for a in (1, 0)]
    return np.stack([rag, 0.5 + slope[0], 0.5 + slope[1], cloud(907, 2, 60, 1.9)], -1)


def detail(height, color, rough, depth, tile):
    """What a surface looks like from very near. Red and green: slope, blue: colour,
    alpha: roughness, both around the middle."""
    n = normals(height, depth, tile)
    middle = lambda x: 0.5 + np.clip(x - x.mean(), -0.5, 0.5)
    return np.stack([n[..., 0], n[..., 1], middle(color), middle(rough)], -1)


def detail_mineral():
    edge, tone = grains(911, 110)
    small, sand, soft = grains(912, 190), cloud(913, 90, 400, 0.5), cloud(914, 8, 60, 1.2)
    stones = step(0.05, 0.45, edge) * (0.4 + 0.6 * tone)
    pores = step(0.955, 0.985, cloud(915, 30, 130, 0.9))
    height = 0.45 * stones + 0.2 * step(0.0, 0.5, small[0]) * small[1] + 0.2 * sand + 0.15 * soft - 0.9 * pores
    return detail(height, 0.22 * tone + 0.16 * small[1] + 0.20 * sand + 0.14 * soft - 0.35 * pores, 0.25 * sand - 0.2 * tone + 0.2 * pores, 0.0022, 1.0)


def detail_metal():
    """Sprayed paint is never flat. Hair lines, and where hands wiped over it."""
    peel, r, lines = cloud(921, 70, 190, 0.6), rng(922), np.zeros((SIZE, SIZE))
    for i in range(260):
        angle, long = r.normal(0.3, 0.5) if i % 3 else r.random() * np.pi, 0.02 + 0.16 * r.random() ** 3
        du, dv = (U - r.random() + 0.5) % 1 - 0.5, (V - r.random() + 0.5) % 1 - 0.5
        along, across = du * np.cos(angle) + dv * np.sin(angle), dv * np.cos(angle) - du * np.sin(angle)
        lines = np.maximum(lines, step(0.5, 0.2, np.abs(along) / long) * step(0.0013, 0.0004, np.abs(across + 0.3 * along * along)) * (0.2 + 0.8 * r.random() ** 2))
    smear, dust = cloud(923, 5, 90, 1.1, (1, 2.2)), cloud(924, 120, 420, 0.3)
    return detail(0.5 * peel - 0.45 * lines + 0.04 * dust, 0.30 * lines + 0.07 * dust + 0.05 * smear, 0.34 * smear + 0.10 * dust + 0.2 * lines, 0.0009, 1.0)


def detail_weave():
    threads = 160
    a, b = np.sin(U * np.pi * threads), np.sin(V * np.pi * threads)
    over = ((U * threads).astype(int) + (V * threads).astype(int)) % 2
    uneven = cloud(931, 20, 200, 0.6, (1, 6)) * over + cloud(932, 20, 200, 0.6, (6, 1)) * (1 - over)
    yarn = np.where(over, np.abs(a) * (0.55 + 0.45 * np.abs(b)), np.abs(b) * (0.55 + 0.45 * np.abs(a)))
    return detail(0.8 * yarn + 0.2 * uneven, 0.28 * yarn + 0.24 * uneven, 0.2 * uneven, 0.0008, 1.0)


def detail_wood():
    """The fibre runs along U, like in planks()."""
    fibre, fine = cloud(941, 30, 400, 0.7, (0.03, 1)), cloud(942, 80, 500, 0.3, (0.08, 1))
    pores = step(0.93, 0.98, cloud(943, 60, 400, 0.4, (0.05, 1)))
    return detail(0.5 * fibre + 0.25 * fine - 0.5 * pores, 0.28 * fibre + 0.14 * fine - 0.22 * pores, 0.2 * fine + 0.15 * pores, 0.0011, 1.0)


LAYERS = {"wear": wear, "detail_mineral": detail_mineral, "detail_metal": detail_metal, "detail_weave": detail_weave, "detail_wood": detail_wood}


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
    "stone": (2.4, 0.022, 0, lambda: ashlar((0.44, 0.385, 0.315), (0.66, 0.60, 0.50), (0.47, 0.425, 0.355))),
    "stone_dark": (2.4, 0.024, 0, lambda: ashlar((0.26, 0.245, 0.235), (0.42, 0.395, 0.365), (0.27, 0.255, 0.235), 201, 5, 3)),
    "stone_trim": (2.0, 0.006, 0, lambda: dressed((0.58, 0.53, 0.44), (0.76, 0.71, 0.61), 211)),
    "cobble": (2.2, 0.022, 0, lambda: cobble((0.30, 0.285, 0.265), (0.50, 0.465, 0.415), (0.135, 0.125, 0.10))),
    "flagstone": (3.0, 0.014, 0, lambda: flags((0.38, 0.355, 0.32), (0.58, 0.54, 0.475), (0.25, 0.228, 0.19))),
    "planks": (1.8, 0.010, 0, lambda: planks((0.24, 0.155, 0.085), (0.44, 0.305, 0.18))),
    "timber": (1.6, 0.006, 0, lambda: planks((0.13, 0.085, 0.05), (0.235, 0.16, 0.10), 231, 2, 1)),
    "slate": (2.4, 0.022, 0, lambda: shingles((0.14, 0.165, 0.20), (0.27, 0.295, 0.335))),
    "clay": (2.4, 0.026, 0, lambda: shingles((0.36, 0.155, 0.075), (0.58, 0.31, 0.15), 241, 10, 9, 0.5)),
    "shingle": (2.4, 0.024, 0, lambda: shingles((0.25, 0.155, 0.09), (0.43, 0.29, 0.17), 251, 11, 12)),
    "plaster": (2.6, 0.006, 0, lambda: plaster((0.66, 0.58, 0.44), (0.83, 0.765, 0.63))),
    "iron": (1.0, 0.002, 0.85, lambda: forged((0.10, 0.10, 0.105), (0.20, 0.195, 0.19), 261)),
    "gold": (1.0, 0.001, 1.0, lambda: rolled((0.84, 0.57, 0.19), (0.96, 0.72, 0.30), 271, (0.22, 0.42))),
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
    "paving": (4.0, 0.010, 0, lambda: flags((0.36, 0.35, 0.33), (0.53, 0.515, 0.48), (0.22, 0.212, 0.195), 141, 3, 2, 0.0, 0.0)),
    "steel": (1.5, 0.002, 0.7, lambda: rolled((0.18, 0.185, 0.19), (0.29, 0.295, 0.30), 151)),
    "rust": (2.0, 0.004, 0.45, lambda: rust((0.27, 0.255, 0.235), (0.37, 0.175, 0.075))),
    "grating": (1.6, 0.012, 0.6, lambda: grating((0.31, 0.31, 0.30))),
    "paint_red": (2.0, 0.003, 0.1, lambda: painted((0.47, 0.075, 0.052), 161)),
    "paint_blue": (2.0, 0.003, 0.1, lambda: painted((0.06, 0.15, 0.40), 164)),
    "paint_yellow": (2.0, 0.003, 0.1, lambda: painted((0.69, 0.45, 0.075), 171)),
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
SMALL = {"iron", "gold", "copper", "leaves", "rock", "steel", "rust", "grating",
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


def _save(name, picture, normal=False):
    write_png(name, picture)
    path = os.path.join(FOLDER, "textures", name + ".png.import")
    if not os.path.exists(path):  # Godot fills in the rest.
        open(path, "w", newline="\n").write(IMPORT.format(file=name + ".png", normal=1 if normal else 2, rough=0))


def _make(name):
    if name in LAYERS:
        picture = LAYERS[name]()
        _save(name, picture)
        return name, np.round(picture.mean((0, 1)), 2)
    tile, depth, metallic, make = SURFACES[name]
    color, height, rough = make()
    rough = np.broadcast_to(rough, (SIZE, SIZE))
    pictures = [color, normals(height, depth, tile), _half(np.stack([hollows(height), rough, np.full_like(rough, metallic)], -1))]
    if name in SMALL:
        pictures = [_half(one) for one in pictures]
    for end, picture in zip(("", "_normal", "_orm"), pictures):
        _save(name + end, picture, end == "_normal")
    return name, np.round(color.mean((0, 1)), 2)


def layers(name, kind=None, strength=1.0, repeat=1.0, **values):
    """Turns layers of map_surface.gdshader on, for _resource(). kind is the detail from
    very near and repeat how many metres one picture of that covers."""
    textures = [("wear", "wear")]
    if kind:
        textures.append(("detail", "detail_" + kind))
        values = {"detail": strength, "detail_repeats": round(mapkit.TILE[name] / repeat, 3), **values}
    text = lambda key, v: f"{'Color' if key in ('below', 'tint') else f'Vector{len(v)}'}({', '.join(f'{x:g}' for x in (*v, 1)[:4 if key in ('below', 'tint') else len(v)])})"
    return [(key, text(key, v) if isinstance(v, tuple) else v) for key, v in values.items()], textures


# What the shader adds to some of them. The rest stays as the textures are.
STONE = dict(kind="mineral", strength=0.65, stains=0.8, streaks=0.5, damp=0.5, moss=0.8, soot=0.35, soot_tops=(4.0, 8.0))
FORMED = dict(kind="mineral", stains=0.8, streaks=0.6, damp=0.5, lime=0.5, chips=0.012, edges=0.45, rust=0.0, below=(0.46, 0.43, 0.39))
LAYERED = {
    "stone": dict(rows=(6, 4), **STONE), "stone_dark": dict(rows=(5, 3), **STONE), "stone_trim": dict(edges=0.3, rust=0.0, below=(0.62, 0.57, 0.48), shuffle=(SIZE, SIZE), **STONE),
    "cobble": dict(kind="mineral", stains=0.9, moss=0.9), "flagstone": dict(kind="mineral", stains=0.9, moss=0.55, rows=(3, 3)),
    "planks": dict(kind="wood", stains=0.6, rows=(6, 2), dust=0.4), "timber": dict(kind="wood", stains=0.5, rows=(2, 1), dust=0.5),
    "slate": dict(kind="mineral", strength=0.6, stains=0.8, moss=0.5, rows=(10, 9)), "clay": dict(kind="mineral", strength=0.6, stains=0.8, moss=0.6, rows=(10, 9)),
    "shingle": dict(kind="wood", stains=0.8, moss=0.6, rows=(11, 12)), "plaster": dict(kind="mineral", strength=0.6, stains=0.45, streaks=0.5, damp=0.6, soot=0.3, shuffle=(SIZE, SIZE)),
    "leaves": dict(tint=(1.5, 1.46, 1.25)),  # Or hedges in the shade are black, and hide players
    "iron": dict(kind="metal", stains=0.5, chips=0.06, dust=0.5), "copper": dict(kind="metal", stains=0.6, streaks=0.5), "grass": dict(stains=1.4, shuffle=(SIZE, SIZE)),
    "cloth_red": dict(stains=0.3, dust=0.3), "cloth_blue": dict(stains=0.3, dust=0.3), "cloth_cream": dict(stains=0.3, dust=0.3),
    "board_concrete": dict(shuffle=(20, SIZE), **FORMED), "panel_concrete": dict(shuffle=(2, 2), **FORMED), "raw_concrete": dict(shuffle=(SIZE, SIZE), **FORMED), "dark_concrete": dict(shuffle=(14, SIZE), **FORMED),
    "paving": dict(kind="mineral", stains=0.9, moss=0.35, rows=(3, 2)), "grating": dict(stains=0.5),
    "steel": dict(kind="metal", stains=0.5, chips=0.05, edges=0.07), "rust": dict(kind="mineral", strength=0.6, repeat=0.7, stains=0.7),
    **dict.fromkeys(("paint_red", "paint_blue", "paint_yellow"), dict(kind="metal", stains=0.35, damp=0.4, chips=0.05, edges=0.35)),
}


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
    wanted = [name for name in [*SURFACES, *LAYERS] if not only or name in only]
    if paint:
        with ProcessPoolExecutor(6) as pool:
            for name, mean in pool.map(_make, wanted):
                print(name, "mean", mean)
    for name in wanted:
        if name in LAYERS:
            continue
        values, textures = layers(name, **LAYERED[name]) if name in LAYERED else ([], [])
        _resource(name, [("metallic", 1.0 if SURFACES[name][2] else 0.0), *values], [("albedo", name), ("normal", name + "_normal"), ("orm", name + "_orm"), *textures])
    for name, (color, rough, metallic, shine) in PLAIN.items():
        c = "Color(" + ", ".join(f"{v:g}" for v in color) + ", 1)"
        _resource(name, [("tint", c), ("roughness", rough), ("metallic", metallic)] + ([("shine", c), ("shine_strength", shine)] if shine else []))


if __name__ == "__main__":
    main(sys.argv[1:])
