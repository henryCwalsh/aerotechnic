"""Textures and materials of the map Neon Ward: models/maps/textures/*.png and
models/maps/materials/*.tres. Works like map_textures.py, whose tools it uses. The
signs, screens, holograms and posters are drawn by neon_signs.py. Needs numpy: the
python inside Blender has it.

    python neon_textures.py                 all of them
    python neon_textures.py asphalt tarp    only these
    python neon_textures.py materials       all materials, without the pictures
"""
from concurrent.futures import ProcessPoolExecutor
import os
import sys

import numpy as np

import mapkit
import map_textures as t
from map_textures import SIZE, U, V, courses, mix, noise, rng, step


# --- Small things that make a surface look used ---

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


def grime(color, amount, tone=(0.07, 0.065, 0.055)):
    return mix(color, tone, np.clip(amount, 0, 1))


# --- Each returns (colour, height from 0 to 1, roughness, metal) ---

def asphalt(seed=301):
    stones, d = noise(seed, 250, 2, 0.6), noise(seed + 1, 110, 2, 0.5)
    big, worn = noise(seed + 2, 3, 5), noise(seed + 3, 2, 4)
    color = mix((0.150, 0.152, 0.165), (0.285, 0.285, 0.295), np.clip(0.55 * stones + 0.35 * d + 0.35 * (big - 0.5), 0, 1))
    color = mix(color, (0.42, 0.41, 0.40), step(0.80, 0.90, stones) * 0.55 * step(0.25, 0.7, worn))
    height = 0.55 + 0.28 * stones + 0.14 * d + 0.25 * (big - 0.5)
    rough = 0.94 - 0.12 * worn
    # Where the road was opened and closed again.
    wobble = 0.006 * (noise(seed + 4, 12, 3) - 0.5)
    for x0, y0, x1, y1, tone in ((0.08, 0.14, 0.43, 0.41, 0.72), (0.43, 0.14, 0.52, 1.14, 0.84)):
        du = np.minimum((U - x0 + wobble) % 1.0, 1.0) / (x1 - x0)
        dv = ((V - y0 + wobble) % 1.0) / (y1 - y0)
        edge = np.minimum(np.minimum(du, 1 - du) * (x1 - x0), np.minimum(dv, 1 - dv) * (y1 - y0) if y1 - y0 < 1 else 1.0)
        inside = step(-0.001, 0.001, edge)
        tar = step(0.010, 0.006, np.abs(edge))
        color = color * (1 - inside * (1 - tone))[..., None]
        color = mix(color, (0.085, 0.085, 0.092), tar)
        rough = rough * (1 - tar) + 0.55 * tar
        height = height * (1 - 0.6 * tar) + 0.45 * tar - 0.04 * inside
    lines = crack(seed + 5, 4, 0.006, 0.42)
    sealed = step(0.5, 0.58, noise(seed + 6, 2, 2)) * (1 - step(0.0, 0.018, np.abs(noise(seed + 5, 4, 6, 0.55) - 0.5)))
    color = mix(color, (0.07, 0.07, 0.075), np.maximum(lines * 0.85, sealed * 0.75))
    height = height - 0.5 * lines
    oil = step(0.60, 0.80, noise(seed + 7, 5, 5)) * 0.45 + 0.5 * spots(seed + 8, 14, 0.004, 0.05)
    color = color * (1 - 0.55 * oil)[..., None]
    gum = spots(seed + 9, 40, 0.003, 0.007)
    return mix(color, (0.34, 0.33, 0.33), gum * 0.5), height, rough - 0.28 * oil - 0.2 * sealed, 0


def street_tiles(seed=321):
    d, tone, u, v = courses(seed, 6, 4, 0.02, 0.0)
    grain, fine, wear = noise(seed + 1, 30, 5, 0.6), noise(seed + 2, 200, 2), noise(seed + 3, 3, 5)
    broken = crack(seed + 4, 5, 0.008, 0.60)
    edge = d + 0.020 * (noise(seed + 5, 50, 3) - 0.5)
    slab = step(0.016, 0.034, edge)
    color = mix((0.225, 0.230, 0.250), (0.36, 0.36, 0.375), np.clip(tone * 0.6 + 0.5 * wear - 0.05, 0, 1)) * (0.80 + 0.22 * grain + 0.14 * fine)[..., None]
    color = color * (0.78 + 0.22 * step(0.02, 0.13, d))[..., None]  # Dirt creeps in from the joints.
    color = mix((0.085, 0.085, 0.09), color, slab)
    color = mix(color, (0.10, 0.10, 0.105), broken * 0.85 * slab)
    stain = step(0.58, 0.82, noise(seed + 6, 4, 6, 0.55))
    color = grime(color, 0.5 * stain)
    gum = spots(seed + 7, 46, 0.004, 0.009)
    color = mix(color, (0.15, 0.15, 0.155), gum * 0.6)
    moss = step(0.55, 0.75, noise(seed + 8, 6, 5)) * (1 - slab)
    color = mix(color, (0.11, 0.14, 0.075), 0.7 * moss)
    height = slab * (0.74 + 0.16 * tone) + 0.07 * grain + 0.03 * fine - 0.25 * broken
    return color, height, 0.86 - 0.16 * wear - 0.18 * stain + 0.1 * (1 - slab), 0


def wall_tiles(seed=341):
    count = 20
    r = rng(seed)
    iu, iv = (U * count).astype(int) % count, (V * count).astype(int) % count
    fu, fv = (U * count) % 1, (V * count) % 1
    tone, lean_u, lean_v = (r.random((count, count))[iv, iu] for _ in range(3))
    gone = (r.random((count, count)) > 0.985)[iv, iu]
    other = (r.random((count, count)) > 0.90)[iv, iu]
    edge = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv))
    chip = step(0.80, 0.86, noise(seed + 1, 30, 4, 0.65)) * step(0.26, 0.10, edge)
    face = step(0.018, 0.042, edge)
    solid = face * (1 - chip) * (1 - gone)
    grain, dirt = noise(seed + 2, 34, 4), noise(seed + 3, 4, 6, 0.6)
    color = mix((0.43, 0.48, 0.48), (0.60, 0.64, 0.62), tone) * (0.93 + 0.1 * grain)[..., None]
    color = np.where(other[..., None], color * (0.70, 0.80, 0.80), color)
    crazed = crack(seed + 4, 9, 0.007, 0.62)
    color = mix(color, (0.20, 0.20, 0.19), crazed * 0.7)
    ground = mix((0.16, 0.155, 0.145), (0.30, 0.29, 0.27), grain)
    color = mix(ground, color, solid)
    color = mix(color, (0.15, 0.145, 0.135), step(0.045, 0.018, edge) * (1 - gone) * 0.8)
    run = noise(seed + 5, 1, 6, 0.62, (22, 1)) * noise(seed + 6, 3, 4)
    dirty = np.clip(0.55 * step(0.25, 0.6, run) + 0.50 * step(0.45, 0.85, dirt) + 0.35 * step(0.16, 0.05, edge) * dirt, 0, 0.85)
    color = grime(color, dirty, (0.12, 0.105, 0.08))
    rusty = drips(seed + 7, [(0.31, 0.10), (0.335, 0.11), (0.82, 0.55), (0.10, 0.70)], 0.45, 0.007)
    color = mix(color, (0.30, 0.15, 0.07), rusty * 0.7)
    height = solid * 0.42 + 0.30 + 0.05 * grain + solid * 0.10 * ((fu - 0.5) * (lean_u - 0.5) + (fv - 0.5) * (lean_v - 0.5))
    return color, height, np.where(solid > 0.5, 0.20 + 0.10 * grain + 0.55 * dirty, 0.92), 0


def metal_panels(seed=361):
    # x0, y0, x1, y1 in twelfths of the picture.
    plates = [(0, 0, 5, 4), (5, 0, 12, 4), (0, 4, 8, 8), (8, 4, 12, 6), (8, 6, 12, 8), (0, 8, 3, 12), (3, 8, 7, 12), (7, 8, 12, 12)]
    r = rng(seed)
    edge, tone, rivet, holes = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), []
    for x0, y0, x1, y1 in plates:
        x0, y0, x1, y1 = x0 / 12, y0 / 12, x1 / 12, y1 / 12
        inside = (U >= x0) & (U < x1) & (V >= y0) & (V < y1)
        edge[inside] = np.minimum(np.minimum(U - x0, x1 - U), np.minimum(V - y0, y1 - V))[inside]
        tone[inside] = r.random()
        inset = 0.014
        for a, b in ((x0 + inset, x1 - inset),):
            for x in np.linspace(a, b, max(2, round((b - a) / 0.066))):
                holes += [(x, y0 + inset), (x, y1 - inset)]
        for y in np.linspace(y0 + inset, y1 - inset, max(2, round((y1 - y0) / 0.066)))[1:-1]:
            holes += [(x0 + inset, y), (x1 - inset, y)]
    for x, y in holes:
        d = np.hypot(U - x, V - y)
        rivet = np.maximum(rivet, np.sqrt(np.clip(1 - (d / 0.0042) ** 2, 0, 1)))
    grain, big, brushed = noise(seed + 1, 40, 4), noise(seed + 2, 4, 5), noise(seed + 3, 3, 5, 0.7, (1, 60))
    seam = step(0.0012, 0.0036, edge)
    color = mix((0.205, 0.220, 0.245), (0.335, 0.350, 0.375), np.clip(0.55 * tone + 0.35 * big + 0.15 * brushed, 0, 1)) * (0.88 + 0.16 * grain)[..., None]
    lines = np.maximum(scratches(seed + 4, 60, 0.16), 0.6 * scratches(seed + 5, 50, 0.30, 0.0007, 0.1))
    bare = step(0.50, 0.62, noise(seed + 6, 26, 5, 0.6)) * step(0.011, 0.002, edge)
    color = mix(color, (0.50, 0.51, 0.52), np.clip(lines * 0.55 + bare * 0.45, 0, 1))
    under = [holes[i] for i in r.choice(len(holes), 46, replace=False)]
    run = drips(seed + 7, under, 0.16, 0.0035)
    rusty = np.clip(step(0.56, 0.86, noise(seed + 8, 7, 6, 0.6)) * (0.35 + 0.65 * step(0.05, 0.0, edge)) + 0.75 * run, 0, 1)
    color = mix(color, mix((0.20, 0.11, 0.065), (0.36, 0.185, 0.085), grain), rusty * 0.8)
    color = grime(color, 0.45 * step(0.5, 0.85, noise(seed + 9, 1, 6, 0.6, (18, 1))) + 0.35 * step(0.020, 0.004, edge))
    color = mix((0.035, 0.035, 0.04), color, seam)
    height = seam * (0.46 + 0.14 * tone) + 0.42 * rivet + 0.05 * big + 0.015 * grain - 0.03 * lines
    return color, height, 0.44 + 0.14 * grain + 0.34 * rusty - 0.1 * bare, 0.65 * (1 - 0.8 * rusty) * seam


def corrugated(seed=381):
    waves = 24
    wave = 0.5 + 0.5 * np.cos(U * 2 * np.pi * waves)
    grain, big = noise(seed, 36, 4), noise(seed + 1, 4, 5)
    lap = V % 1.0
    above = step(0.0, 0.012, lap)  # One sheet ends at the top and lies on the next.
    color = mix((0.250, 0.262, 0.275), (0.400, 0.410, 0.420), np.clip(0.6 * big + 0.4 * grain, 0, 1)) * (0.62 + 0.38 * wave)[..., None]
    color = color * (0.45 + 0.55 * above)[..., None]
    rust_at = step(0.60, 0.74, noise(seed + 2, 5, 8, 0.72) + 0.22 * step(0.20, 0.0, lap) + 0.14 * step(0.86, 1.0, lap) + 0.10 * (1 - wave))
    color = mix(color, mix((0.19, 0.10, 0.06), (0.40, 0.20, 0.09), grain) * (0.6 + 0.4 * wave)[..., None], rust_at * 0.9)
    heads, places = np.zeros((SIZE, SIZE)), []
    for i in range(0, waves, 3):
        for y in (0.035, 0.52):
            d = np.hypot((U - i / waves + 0.5) % 1 - 0.5, V - y)
            heads = np.maximum(heads, step(0.0065, 0.0045, d))
            places.append((i / waves, y))
    run = drips(seed + 3, places, 0.30, 0.006)
    color = mix(color, (0.27, 0.14, 0.075), run * 0.7)
    color = mix(color, (0.17, 0.17, 0.175), heads)
    lines = scratches(seed + 4, 36, 0.12)
    color = mix(color, (0.52, 0.52, 0.52), lines * 0.4 * wave)
    height = 0.10 + 0.72 * wave + 0.10 * heads + 0.05 * above + 0.015 * grain
    return color, height, 0.42 + 0.14 * grain + 0.36 * rust_at, 0.6 * (1 - 0.85 * np.maximum(rust_at, run * 0.7))


def shutter(seed=401):
    slats = 20
    down = (V * slats) % 1.0
    row = (V * slats).astype(int) % slats
    tone = rng(seed).random(slats)[row]
    bow = np.sqrt(np.clip(1 - (2 * np.clip(down / 0.86, 0, 1) - 1) ** 2, 0, 1))  # A round slat and the hinge below it.
    gap = step(0.86, 0.90, down) * step(1.0, 0.96, down)
    grain, big = noise(seed + 1, 40, 4), noise(seed + 2, 3, 5)
    dents = noise(seed + 3, 5, 3)
    color = mix((0.300, 0.310, 0.325), (0.450, 0.455, 0.465), np.clip(0.5 * big + 0.3 * grain + 0.25 * tone, 0, 1))
    color = color * (0.52 + 0.48 * bow)[..., None] * (1 - 0.72 * gap)[..., None]
    wear = step(0.50, 0.66, noise(seed + 4, 16, 5, 0.6)) * step(0.55, 0.9, bow)
    color = mix(color, (0.56, 0.56, 0.56), 0.35 * wear)
    dirt = 0.55 * step(0.35, 0.95, noise(seed + 5, 1, 6, 0.62, (24, 1))) + 0.45 * step(0.55, 0.86, down) * step(0.3, 0.7, big)
    color = grime(color, dirt)
    rusty = step(0.64, 0.78, noise(seed + 6, 7, 8, 0.72) + 0.10 * step(0.6, 0.86, down))
    color = mix(color, mix((0.20, 0.11, 0.065), (0.37, 0.19, 0.09), grain), rusty * 0.85)
    lines = np.maximum(scratches(seed + 7, 40, 0.10), scratches(seed + 8, 22, 0.25, 0.0008, np.pi / 2))
    color = mix(color, (0.60, 0.60, 0.60), lines * 0.45)
    height = 0.12 + 0.70 * bow * (1 - gap) + 0.10 * gap + 0.10 * (dents - 0.5) + 0.015 * grain
    return color, height, 0.44 + 0.12 * grain + 0.25 * dirt + 0.25 * rusty, 0.5 * (1 - 0.9 * np.clip(rusty + dirt * 0.5, 0, 1))


def dark_plaster(seed=421):
    grain, big, lump = noise(seed, 60, 4, 0.65), noise(seed + 1, 3, 6, 0.55), noise(seed + 2, 12, 4)
    color = mix((0.205, 0.205, 0.235), (0.345, 0.340, 0.365), np.clip(0.75 * big + 0.3 * lump - 0.05, 0, 1)) * (0.88 + 0.18 * grain)[..., None]
    # Patches where somebody painted over something.
    wob = 0.012 * (noise(seed + 3, 14, 3) - 0.5)
    for x0, y0, x1, y1, tone in ((0.12, 0.20, 0.46, 0.47, 1.16), (0.62, 0.62, 0.93, 0.80, 0.85)):
        inside = step(0.0, 0.004, np.minimum(np.minimum(U - x0, x1 - U), np.minimum(V - y0, y1 - V)) + wob)
        color = color * (1 + (tone - 1) * inside)[..., None]
    off = step(0.655, 0.672, noise(seed + 4, 4, 6, 0.58))
    rim = step(0.630, 0.655, noise(seed + 4, 4, 6, 0.58)) * (1 - off)
    d, tone, _, _ = courses(seed + 5, 36, 12, 0.02, 0.05)
    brick = step(0.06, 0.16, d)
    below = mix((0.17, 0.16, 0.155), mix((0.22, 0.135, 0.115), (0.31, 0.185, 0.145), tone), brick) * (0.78 + 0.35 * grain)[..., None]
    color = mix(color, below, off)
    color = mix(color, (0.43, 0.42, 0.42), rim * 0.4)
    lines = crack(seed + 6, 5, 0.006, 0.45)
    color = mix(color, (0.075, 0.075, 0.08), lines * 0.8 * (1 - off))
    run = np.clip(step(0.20, 0.55, noise(seed + 7, 1, 6, 0.62, (26, 1)) * noise(seed + 8, 3, 4)), 0, 1)
    color = color * (1 - np.array([0.40, 0.42, 0.44]) * run[..., None])
    height = (0.72 + 0.10 * grain + 0.10 * lump) * (1 - off) + off * (0.18 + 0.28 * brick + 0.08 * grain) - 0.2 * lines * (1 - off)
    return color, height, 0.90 - 0.14 * run + 0.05 * off, 0


def painted_steel(seed=441):
    grain, big, peel = noise(seed, 44, 4), noise(seed + 1, 3, 5), noise(seed + 2, 9, 6, 0.6)
    color = mix((0.400, 0.415, 0.430), (0.510, 0.520, 0.530), big) * (0.93 + 0.1 * grain)[..., None]
    gone = step(0.745, 0.765, peel)
    primer = step(0.710, 0.730, peel) * (1 - gone)
    color = mix(color, (0.52, 0.45, 0.38), primer * 0.7)
    metal = mix((0.18, 0.11, 0.075), (0.36, 0.19, 0.095), grain)
    color = mix(color, metal, gone)
    bleed = np.maximum.reduce([np.roll(gone, n, 0) * (1 - n / 90) for n in range(6, 90, 6)]) * (1 - gone)
    color = mix(color, (0.33, 0.20, 0.12), 0.35 * bleed)
    lines = np.maximum(scratches(seed + 3, 46, 0.14), scratches(seed + 4, 26, 0.22, 0.0007, 0.0))
    color = mix(color, (0.24, 0.235, 0.23), lines * 0.7)
    color = grime(color, 0.45 * step(0.5, 0.9, noise(seed + 5, 1, 6, 0.6, (20, 1))) + 0.35 * step(0.55, 0.9, noise(seed + 6, 4, 5)))
    return color, 0.72 + 0.04 * grain - 0.38 * gone - 0.16 * primer - 0.12 * lines + 0.03 * big, 0.40 + 0.12 * grain + 0.42 * gone + 0.15 * primer, 0.15 + 0.1 * gone


def mesh_steel(seed=461):
    """Stretched metal: looks open, with the dark below it."""
    across, along = 28, 56
    a, b = (U * across + V * along * 1.0) % 1.0, (U * across - V * along * 1.0) % 1.0
    bar = np.maximum(np.abs(a - 0.5), np.abs(b - 0.5)) * 2
    solid = step(0.66, 0.76, bar)
    grain, big = noise(seed, 30, 4), noise(seed + 1, 4, 5)
    edge = np.maximum(np.maximum(step(0.020, 0.016, np.minimum(U, 1 - U)), step(0.020, 0.016, np.minimum(V, 1 - V))), 0)
    solid = np.maximum(solid, edge)
    color = mix((0.360, 0.370, 0.385), (0.540, 0.550, 0.560), np.clip(0.5 * grain + 0.5 * big, 0, 1)) * (0.72 + 0.28 * np.maximum(step(0.70, 0.95, bar), edge))[..., None]
    rusty = step(0.55, 0.82, noise(seed + 2, 6, 6, 0.6))
    color = mix(color, mix((0.19, 0.10, 0.06), (0.37, 0.185, 0.085), grain), rusty * 0.75)
    below = mix((0.045, 0.047, 0.056), (0.095, 0.098, 0.112), noise(seed + 3, 10, 4))
    return mix(below, color, solid), solid * (0.80 + 0.1 * grain) + 0.15 * edge, 0.95 - solid * (0.48 - 0.25 * rusty), 0.35 * solid * (1 - 0.8 * rusty)


def roof_felt(seed=481):
    grain, fine, big = noise(seed, 240, 2), noise(seed + 1, 90, 3), noise(seed + 2, 3, 6, 0.55)
    wob = 0.005 * (noise(seed + 3, 8, 3) - 0.5)
    strip = (U * 4 + wob * 4) % 1.0
    which = np.floor(U * 4 + wob * 4).astype(int) % 4
    tone = rng(seed).random(4)[which]
    ends = np.array([0.18, 0.66, 0.41, 0.87])[which]
    lap = step(0.0, 0.010, strip)
    end = step(0.0, 0.003, np.abs(V - ends + wob))
    color = mix((0.165, 0.165, 0.180), (0.275, 0.270, 0.285), np.clip(0.4 * grain + 0.35 * big + 0.3 * tone, 0, 1)) * (0.86 + 0.2 * fine)[..., None]
    tar = np.maximum(step(0.060, 0.045, strip + 0.02 * (fine - 0.5)) * 0.75, step(0.012, 0.009, np.abs(V - ends + wob)) * 0.75)
    color = mix(color, (0.095, 0.095, 0.105), tar)
    color = color * (0.45 + 0.55 * np.minimum(lap, end))[..., None]
    pond = noise(seed + 4, 3, 5)
    ring = step(0.03, 0.0, np.abs(pond - 0.62))
    color = mix(color, (0.34, 0.33, 0.31), 0.30 * ring + 0.14 * step(0.62, 0.68, pond))
    moss = step(0.66, 0.78, noise(seed + 5, 12, 5, 0.6)) * step(0.4, 0.65, noise(seed + 6, 3, 3))
    color = mix(color, (0.15, 0.175, 0.095), moss * 0.6)
    bubble = spots(seed + 7, 16, 0.008, 0.03)
    height = 0.42 + 0.14 * grain + 0.16 * (1 - strip) * step(0.0, 0.012, strip) + 0.12 * bubble + 0.10 * big
    return color, height, 0.93 - 0.28 * tar, 0


def tarp(seed=501):
    threads = 128
    weave = 0.5 + 0.25 * (np.sin(U * 2 * np.pi * threads) * np.sign(np.sin(V * np.pi * threads)) + np.sin(V * 2 * np.pi * threads))
    # Hangs in soft folds, and still shows how it was folded up in the shop.
    wob = 0.02 * (noise(seed + 1, 5, 3) - 0.5)
    folds = 0.5 + 0.28 * np.sin((U + 3 * wob) * 2 * np.pi * 4) + 0.22 * (noise(seed, 3, 4, 0.5, (3, 1)) * 2 - 1)
    square = np.minimum(np.abs((U * 2 + wob + 0.25) % 1 - 0.5), np.abs((V * 2 + wob + 0.25) % 1 - 0.5))
    creases = step(0.030, 0.0, square) * noise(seed + 4, 9, 3)
    stripe = step(0.46, 0.50, np.abs((U * 3) % 1.0 - 0.5) * 2) - 0.0
    color = mix((0.66, 0.66, 0.65), (0.43, 0.43, 0.44), stripe) * (0.78 + 0.10 * weave + 0.22 * folds)[..., None]
    dirt = step(0.45, 0.9, noise(seed + 2, 4, 6, 0.6)) * 0.5 + 0.35 * step(0.55, 0.9, noise(seed + 3, 1, 6, 0.6, (14, 1)))
    color = grime(color, dirt, (0.16, 0.14, 0.12))
    color = mix(color, (0.72, 0.72, 0.71), 0.30 * creases)
    return color, 0.62 * folds + 0.10 * creases + 0.03 * weave, 0.62 + 0.25 * dirt + 0.06 * weave, 0


# --- Fronts far away: 8 floors of 3 m, 24 m wide ---

def facade(seed, columns, wall, kind):
    """(colour, shine). columns: windows beside each other in one picture; facade.gdshader
    puts out some of them by itself, so the frames must lie between the cells."""
    floors = 8
    r = rng(seed)
    iu, iv = (U * columns).astype(int) % columns, (V * floors).astype(int) % floors
    fu, fv = (U * columns) % 1, (V * floors) % 1
    wide, high = 24 / columns, 3.0  # Metres.
    grain, big = noise(seed, 50, 4), noise(seed + 1, 3, 5)
    run = step(0.25, 0.65, noise(seed + 2, 1, 6, 0.62, (34, 1)) * noise(seed + 3, 4, 4))
    color = mix(np.array(wall) * 0.72, np.array(wall) * 1.25, big) * (0.84 + 0.28 * grain)[..., None]
    color = color * (1 - 0.45 * run)[..., None]
    x, y = fu * wide, fv * high
    left, right, top, foot = {"flats": (0.55, wide - 0.55, 0.75, 2.25), "office": (0.10, wide - 0.10, 0.55, 2.80), "slots": (0.45, wide - 0.45, 0.40, 2.55)}[kind]
    inner = np.minimum(np.minimum(x - left, right - x), np.minimum(y - top, foot - y))
    glass = step(-0.01, 0.02, inner - 0.05)
    frame = step(-0.05, -0.03, inner) * (1 - glass)
    bar = {"flats": np.abs(x - wide / 2), "office": np.minimum(np.abs(x - wide / 3), np.abs(x - 2 * wide / 3)), "slots": np.abs(y - 1.45)}[kind]
    frame = np.maximum(frame, glass * step(0.045, 0.03, bar))
    glass = glass * (1 - frame)
    if kind == "flats":  # Balconies, air conditioners and their stains.
        rail = step(2.10, 2.13, y) * step(2.95, 2.90, y) * step(0.22, 0.25, np.minimum(x, wide - x)) * (rng(seed + 4).random((floors, columns)) > 0.45)[iv, iu]
        bars = 0.55 + 0.45 * step(0.35, 0.5, np.abs((x / 0.16) % 1 - 0.5) * 2)
        color = mix(color, np.array((0.19, 0.195, 0.21)) * bars[..., None], rail)
        glass, frame = glass * (1 - rail), frame * (1 - rail)
        box = step(0.0, 0.02, np.minimum(np.minimum(x - 0.02, 0.50 - x), np.minimum(y - 1.3, 1.85 - y))) * (rng(seed + 5).random((floors, columns)) > 0.5)[iv, iu]
        fan = step(0.17, 0.15, np.hypot(x - 0.25, y - 1.57))
        color = mix(color, mix((0.40, 0.40, 0.39), (0.13, 0.13, 0.14), fan), box)
    elif kind == "office":
        color = color * (0.55 + 0.45 * step(0.0, 0.04, np.minimum(y, high - y)))[..., None]
    else:
        fin = step(0.16, 0.13, np.minimum(x, wide - x))
        color = mix(color, np.array(wall) * 1.5, fin * 0.7)
    color = mix(color, (0.085, 0.09, 0.10), frame)
    color = mix(color, mix((0.018, 0.024, 0.036), (0.045, 0.060, 0.080), (1 - fv) * 0.8 + 0.2 * big), glass)
    # What shines behind each window: its own colour, a lamp near the ceiling, curtains, people's things.
    tones = np.array([(1.0, 0.72, 0.38), (1.0, 0.80, 0.52), (0.78, 0.90, 1.0), (1.0, 0.60, 0.28), (0.55, 0.85, 0.95), (0.95, 0.50, 0.80)])
    pick = r.choice(6, (floors, columns), p=(0.34, 0.24, 0.22, 0.10, 0.06, 0.04))
    light = (0.35 + 0.65 * r.random((floors, columns)))[iv, iu] * step(1.0, 0.0, fv * 0.85)
    light = light * (0.65 + 0.5 * step(0.5, 0.0, np.hypot((fu - 0.5) * 1.2, fv - 0.25)))
    drawn = r.random((floors, columns))[iv, iu]
    cover = np.where(fu < drawn * 0.6, 0.55 + 0.12 * np.sin(fu * columns * 40), 1.0)
    low = 1 - 0.75 * step(0.62, 0.66, fv + 0.16 * (noise(seed + 6, columns * 3, 2, 0.5, (1, 1)) - 0.5))
    blind = np.where(((r.random((floors, columns)) > 0.72)[iv, iu]) & (fv < 0.55), 0.55 + 0.35 * ((fv * 26) % 1 > 0.4), 1.0)
    shine = tones[pick][iv, iu] * (light * cover * low * blind * glass)[..., None]
    return color, shine ** 1.2


# --- All of them ---

# name: (metres per repeat, height of the relief in metres, half the size is enough, texture)
SURFACES = {
    "asphalt": (4.0, 0.010, False, asphalt), "street_tiles": (3.0, 0.012, False, street_tiles), "wall_tiles": (2.0, 0.005, False, wall_tiles),
    "metal_panels": (3.0, 0.012, False, metal_panels), "corrugated": (2.0, 0.020, False, corrugated), "shutter": (2.0, 0.014, False, shutter),
    "dark_plaster": (3.0, 0.010, False, dark_plaster), "painted_steel": (2.0, 0.003, False, painted_steel), "mesh_steel": (1.6, 0.010, False, mesh_steel),
    "roof_felt": (4.0, 0.010, False, roof_felt), "tarp": (1.5, 0.012, True, tarp),
}
FACADES = {
    "facade_a": (10, lambda: facade(521, 10, (0.235, 0.225, 0.245), "flats")), "facade_b": (8, lambda: facade(541, 8, (0.155, 0.175, 0.205), "office")),
    "facade_c": (12, lambda: facade(561, 12, (0.255, 0.225, 0.215), "slots")),
}
# Without a texture: (colour, roughness, metallic, how bright it shines by itself)
PLAIN = {
    "neon_pink": ((1.0, 0.16, 0.56), 0.4, 0.0, 2.0), "neon_cyan": ((0.10, 0.86, 1.0), 0.4, 0.0, 1.6), "neon_amber": ((1.0, 0.56, 0.10), 0.4, 0.0, 1.8),
    "neon_violet": ((0.60, 0.26, 1.0), 0.4, 0.0, 2.2), "neon_green": ((0.22, 1.0, 0.42), 0.4, 0.0, 1.4), "neon_white": ((0.90, 0.95, 1.0), 0.4, 0.0, 1.6),
    "lamp_cold": ((0.80, 0.91, 1.0), 0.5, 0.0, 1.5), "lamp_warm": ((1.0, 0.80, 0.55), 0.5, 0.0, 1.5),
}
mapkit.TILE.update({name: one[0] for name, one in SURFACES.items()})
mapkit.TILE.update(dict.fromkeys(FACADES, 24.0))
# Metal underfoot sounds like metal.
mapkit.SOUNDS.update(dict.fromkeys(("metal_panels", "corrugated", "shutter", "painted_steel", "mesh_steel"), mapkit.SOUNDS["steel"]))


def picture(name, pixels, normal=False):
    """With its .import file, unless Godot has filled that in already."""
    t.write_png(name, pixels)
    path = os.path.join(t.FOLDER, "textures", name + ".png.import")
    if not os.path.exists(path):
        open(path, "w", newline="\n").write(t.IMPORT.format(file=name + ".png", normal=1 if normal else 2, rough=0))


def _make(name):
    if name in FACADES:
        color, shine = FACADES[name][1]()
        picture(name, color)
        picture(name + "_shine", shine)
        return name, np.round(color.mean((0, 1)), 2)
    tile, depth, small, make = SURFACES[name]
    color, height, rough, metal = make()
    rough, metal = np.broadcast_to(rough, (SIZE, SIZE)), np.broadcast_to(metal, (SIZE, SIZE))
    pictures = [color, t.normals(height, depth, tile), t._half(np.stack([0.55 + 0.45 * step(0.1, 0.7, height), rough, metal], -1))]
    if small:
        pictures = [t._half(one) for one in pictures]
    for end, one in zip(("", "_normal", "_orm"), pictures):
        picture(name + end, one, end == "_normal")
    return name, np.round(color.mean((0, 1)), 2)


def special(name, shader, values=(), textures=()):
    """A material with a shader of its own. textures: (parameter, picture)."""
    text = f'[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://world/{shader}.gdshader" id="shader"]\n'
    text += "".join(f'[ext_resource type="Texture2D" path="res://models/maps/textures/{p}.png" id="{slot}"]\n' for slot, p in textures)
    text += f'\n[resource]\nresource_name = "{name}"\nshader = ExtResource("shader")\n'
    text += "".join(f"shader_parameter/{key} = {value}\n" for key, value in values)
    text += "".join(f'shader_parameter/{slot} = ExtResource("{slot}")\n' for slot, p in textures)
    open(os.path.join(t.FOLDER, "materials", name + ".tres"), "w", newline="\n").write(text)


def main(only):
    import neon_signs
    paint = "materials" not in only
    only = [name for name in only if name != "materials"]
    wanted = [name for name in [*SURFACES, *FACADES] if not only or name in only]
    drawn = [name for name in neon_signs.SHEETS if not only or name in only]
    if paint:
        with ProcessPoolExecutor(5) as pool:
            for name, mean in pool.map(_make, wanted):
                print(name, "mean", mean)
            for name, mean in pool.map(neon_signs.make, drawn):
                print(name, "mean", mean)
    for name in SURFACES:
        t._resource(name, [("metallic", 1.0)], (("albedo", name), ("normal", name + "_normal"), ("orm", name + "_orm")))
    for name, (columns, _) in FACADES.items():
        special(name, "facade", [("windows", f"Vector2({columns}, 8)")], [("albedo_texture", name), ("shine_texture", name + "_shine")])
    for name, cells in (("sign_wide", (2, 8)), ("sign_tall", (8, 2)), ("sign_square", (4, 4))):
        special(name, "neon_sign", [("cells", f"Vector2({cells[0]}, {cells[1]})")], [("picture", name)])
    special("screen", "neon_screen", (), [("picture", "screen")])
    special("hologram", "hologram", (), [("picture", "hologram")])
    t._resource("posters", [("metallic", 0.0), ("roughness", 0.9)], (("albedo", "posters"),))
    for name, (color, rough, metallic, shine) in PLAIN.items():
        c = "Color(" + ", ".join(f"{v:g}" for v in color) + ", 1)"
        t._resource(name, [("tint", c), ("roughness", rough), ("metallic", metallic), ("shine", c), ("shine_strength", shine)])


if __name__ == "__main__":
    main(sys.argv[1:])
