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
from map_textures import SIZE, U, V, blur, cloud, courses, grains, mix, noise, rng, step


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


# --- Each returns (colour, height from 0 to 1, roughness, metal). Only what is small:
# stains, rust and dirt that should not repeat come from the layers of map_surface.gdshader ---

def asphalt(seed=301):
    (d, tone), (d2, tone2) = grains(seed, 250), grains(seed + 1, 420)
    worn, sand = cloud(seed + 3, 2, 30, 1.7), cloud(seed + 2, 60, 400, 0.4)
    stone = step(0.08, 0.40, d) * step(0.25, 0.60, tone + 0.45 * (worn - 0.5))  # Traffic wears the tar off the stones.
    color = mix((0.165, 0.165, 0.175), (0.215, 0.215, 0.222), np.clip(0.6 * sand + 0.4 * tone2, 0, 1))
    color = mix(color, mix((0.235, 0.232, 0.235), (0.44, 0.43, 0.42), (tone * 7.3) % 1), stone * (0.55 + 0.35 * worn))
    height = 0.50 + 0.30 * stone + 0.12 * step(0.0, 0.4, d2) * tone2 + 0.08 * sand
    hole = step(0.965, 0.985, cloud(seed + 4, 30, 110, 1.0))  # Stones that broke out.
    height, color = height - 0.35 * hole, color * (1 - 0.45 * hole)[..., None]
    lines = crack(seed + 5, 4, 0.005, 0.50)
    color = mix(color, (0.07, 0.07, 0.075), lines * 0.85)
    near = crack(seed + 5, 4, 0.022, 0.50) * (1 - lines)  # The edges of a crack crumble.
    color = color * (1 - 0.18 * near)[..., None]
    oil = 0.6 * spots(seed + 8, 12, 0.004, 0.035)
    color = color * (1 - 0.45 * oil)[..., None]
    color = mix(color, (0.34, 0.33, 0.33), spots(seed + 9, 26, 0.003, 0.006) * 0.45)
    return color, height - 0.45 * lines, 0.93 - 0.20 * stone - 0.06 * worn - 0.35 * oil + 0.05 * hole, 0


def street_tiles(seed=321):
    d, tone, u, v = courses(seed, 6, 4, 0.02, 0.0)
    grain, fine, soft = cloud(seed + 1, 40, 300, 0.8), grains(seed + 2, 330)[1], cloud(seed + 3, 3, 30, 1.5)
    edge = d + 0.010 * (cloud(seed + 5, 30, 200, 1.1) - 0.5)
    slab = step(0.012, 0.026, edge)
    nick = step(0.90, 0.93, cloud(seed + 9, 14, 120, 1.2)) * step(0.085, 0.03, d)
    worn = step(0.03, 0.30, d)  # Smooth where people walk, rough along the joints.
    color = mix((0.255, 0.258, 0.272), (0.335, 0.335, 0.348), 0.55 * tone + 0.45 * soft) * (0.84 + 0.14 * grain + 0.18 * fine)[..., None]
    color = color * (0.84 + 0.16 * step(0.02, 0.11, d))[..., None]
    color = mix(color, (0.37, 0.365, 0.36), nick * 0.5)
    color = mix(mix((0.085, 0.085, 0.09), (0.15, 0.145, 0.135), grain), color, slab)
    broken = crack(seed + 4, 5, 0.004, 0.72)
    color = mix(color, (0.10, 0.10, 0.105), broken * 0.8 * slab)
    color = mix(color, (0.15, 0.15, 0.155), spots(seed + 7, 20, 0.004, 0.008) * 0.55)
    height = slab * (0.76 + 0.10 * tone + 0.06 * step(0.02, 0.07, d)) + 0.05 * grain + 0.03 * fine - 0.22 * broken - 0.25 * nick * slab
    return color, height, 0.90 - 0.22 * worn * soft - 0.10 * worn + 0.06 * grain + 0.05 * nick, 0


def wall_tiles(seed=341):
    count = 20
    r = rng(seed)
    iu, iv = (U * count).astype(int) % count, (V * count).astype(int) % count
    fu, fv = (U * count) % 1, (V * count) % 1
    tone, lean_u, lean_v, age = (r.random((count, count))[iv, iu] for _ in range(4))
    edge = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv))
    shell = cloud(seed + 1, 12, 90, 1.7)
    chip = step(0.986, 0.990, shell) * step(0.26, 0.12, edge)
    face = step(0.022, 0.040, edge)
    solid = face * (1 - chip)
    grain, soft = cloud(seed + 2, 50, 300, 0.7), cloud(seed + 3, 6, 50, 1.4)
    color = mix((0.50, 0.545, 0.54), (0.58, 0.615, 0.60), tone) * (0.95 + 0.07 * soft)[..., None]
    # Hair cracks in the glaze, on old tiles only. Dirt draws them.
    net = np.minimum(grains(seed + 4, 96)[0], 1.0)
    crazed = step(0.07, 0.01, net) * step(0.62, 0.80, age) * (0.4 + 0.6 * soft)
    color = mix(color, (0.27, 0.26, 0.23), crazed * 0.55)
    color = color * (0.86 + 0.14 * step(0.03, 0.14, edge))[..., None]  # The glaze is thin at the rim.
    clay, grout = mix((0.42, 0.34, 0.27), (0.56, 0.47, 0.38), grain), mix((0.19, 0.185, 0.17), (0.31, 0.30, 0.28), grain)
    color = mix(mix(grout, clay, chip * face), color, solid)
    height = solid * (0.42 + 0.10 * np.sqrt(np.clip(step(0.02, 0.13, edge), 0, 1))) + 0.26 + 0.06 * grain * (1 - solid)
    height = height + solid * 0.16 * ((fu - 0.5) * (lean_u - 0.5) + (fv - 0.5) * (lean_v - 0.5)) + 0.012 * soft * solid
    return color, height, np.where(solid > 0.5, 0.15 + 0.10 * soft + 0.25 * crazed + 0.16 * (1 - step(0.03, 0.14, edge)), 0.93 - 0.08 * chip), 0


def metal_panels(seed=361):
    # x0, y0, x1, y1 in twelfths of the picture.
    plates = [(0, 0, 5, 4), (5, 0, 12, 4), (0, 4, 8, 8), (8, 4, 12, 6), (8, 6, 12, 8), (0, 8, 3, 12), (3, 8, 7, 12), (7, 8, 12, 12)]
    r = rng(seed)
    edge, tone, rivet, ring, holes = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), []
    bulge = np.zeros((SIZE, SIZE))
    for x0, y0, x1, y1 in plates:
        x0, y0, x1, y1 = x0 / 12, y0 / 12, x1 / 12, y1 / 12
        inside = (U >= x0) & (U < x1) & (V >= y0) & (V < y1)
        edge[inside] = np.minimum(np.minimum(U - x0, x1 - U), np.minimum(V - y0, y1 - V))[inside]
        tone[inside] = r.random()
        bulge[inside] = (r.normal() * np.sin(np.pi * (U - x0) / (x1 - x0)) * np.sin(np.pi * (V - y0) / (y1 - y0)))[inside]  # Sheet is never flat.
        inset = 0.014
        for x in np.linspace(x0 + inset, x1 - inset, max(2, round((x1 - x0) / 0.066))):
            holes += [(x, y0 + inset), (x, y1 - inset)]
        for y in np.linspace(y0 + inset, y1 - inset, max(2, round((y1 - y0) / 0.066)))[1:-1]:
            holes += [(x0 + inset, y), (x1 - inset, y)]
    for x, y in holes:
        d = np.hypot(U - x, V - y)
        rivet = np.maximum(rivet, np.sqrt(np.clip(1 - (d / 0.0042) ** 2, 0, 1)))
        ring = np.maximum(ring, step(0.0085, 0.0045, d))
    grain, brushed, soft = cloud(seed + 1, 40, 300, 0.7), cloud(seed + 3, 30, 400, 0.6, (0.05, 1)), cloud(seed + 2, 3, 30, 1.6)
    seam = step(0.0010, 0.0028, edge)
    color = mix((0.255, 0.268, 0.290), (0.315, 0.328, 0.350), 0.6 * tone + 0.4 * soft) * (0.93 + 0.07 * grain + 0.06 * brushed)[..., None]
    lines = np.maximum(scratches(seed + 4, 60, 0.12), 0.6 * scratches(seed + 5, 40, 0.24, 0.0007, 0.1))
    color = mix(color, (0.46, 0.47, 0.48), np.clip(lines * 0.45 + 0.20 * rivet, 0, 1))
    under = [holes[i] for i in r.choice(len(holes), 30, replace=False)]
    run = drips(seed + 7, under, 0.10, 0.0028) * (0.5 + 0.5 * grain)
    color = mix(color, (0.30, 0.18, 0.11), 0.55 * run)
    dirty = np.clip(0.7 * ring * (1 - step(0.2, 0.8, rivet)) + 0.55 * step(0.012, 0.002, edge), 0, 1)
    color = grime(color, 0.6 * dirty, (0.10, 0.095, 0.09))
    color = mix((0.045, 0.045, 0.05), color, seam)
    height = seam * (0.44 + 0.12 * tone) + 0.42 * rivet + 0.16 * bulge * seam + 0.008 * grain - 0.03 * lines
    return color, height, 0.40 + 0.10 * soft + 0.08 * brushed + 0.25 * run + 0.25 * dirty - 0.10 * lines, 0.65 * (1 - 0.8 * np.maximum(run, 0.6 * dirty)) * seam


def spangle(seed, count):
    """Zinc freezes in crystals: each mirrors in its own way. 0 to 1."""
    _, large = grains(seed, count)
    warp = grains(seed + 1, count * 2)[1]
    ferns = cloud(seed + 2, 60, 300, 0.5)
    return np.clip(0.60 * large + 0.22 * warp + 0.18 * ferns, 0, 1)


def galvanised(seed=601):
    zinc, soft, fine = spangle(seed, 46), cloud(seed + 4, 3, 40, 1.5), cloud(seed + 5, 90, 420, 0.4)
    white = step(0.80, 0.97, cloud(seed + 6, 8, 120, 1.3)) * 0.5  # White rust.
    color = mix((0.44, 0.455, 0.47), (0.60, 0.615, 0.63), 0.7 * zinc + 0.3 * soft)
    color = mix(color, (0.68, 0.68, 0.67), white)
    lines = scratches(seed + 7, 30, 0.14)
    return mix(color, (0.72, 0.73, 0.74), 0.3 * lines), 0.5 + 0.10 * zinc + 0.05 * fine + 0.10 * soft - 0.12 * lines, 0.34 + 0.18 * zinc + 0.06 * fine + 0.35 * white, 0.85 * (1 - 0.8 * white)


def corrugated(seed=381):
    waves = 24
    wave = 0.5 + 0.5 * np.cos(U * 2 * np.pi * waves)
    zinc, grain, soft = spangle(seed, 50), cloud(seed + 5, 50, 300, 0.7), cloud(seed + 1, 3, 30, 1.6)
    above = step(0.0, 0.010, V % 1.0)  # One sheet ends at the top and lies on the next.
    color = mix((0.300, 0.312, 0.325), (0.385, 0.395, 0.405), 0.5 * zinc + 0.5 * soft) * (0.74 + 0.26 * wave)[..., None]
    color = color * (0.50 + 0.50 * above)[..., None]
    heads, washer, places = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), []
    for i in range(0, waves, 3):
        for y in (0.035, 0.52):
            d = np.hypot((U - i / waves + 0.5) % 1 - 0.5, V - y)
            heads, washer = np.maximum(heads, step(0.0052, 0.0036, d)), np.maximum(washer, step(0.0085, 0.0070, d))
            places.append((i / waves, y))
    run = drips(seed + 3, places[::2], 0.16, 0.0042) * (0.4 + 0.6 * grain)
    color = mix(color, (0.31, 0.18, 0.105), run * 0.6)
    dirt = step(0.45, 0.0, wave) * (0.35 + 0.4 * grain)  # Settles in the valleys.
    color = grime(color, 0.5 * dirt, (0.13, 0.12, 0.11))
    color = mix(color, (0.10, 0.10, 0.105), washer)
    color = mix(color, (0.42, 0.42, 0.43), heads)
    lines = scratches(seed + 4, 30, 0.10)
    color = mix(color, (0.56, 0.57, 0.58), lines * 0.35 * wave)
    height = 0.10 + 0.72 * wave + 0.05 * washer + 0.08 * heads + 0.05 * above + 0.006 * grain
    return color, height, 0.38 + 0.14 * zinc + 0.05 * grain + 0.30 * run + 0.20 * dirt, 0.7 * (1 - 0.8 * np.maximum(run, dirt))


def shutter(seed=401):
    slats = 20
    down = (V * slats) % 1.0
    row = (V * slats).astype(int) % slats
    tone = rng(seed).random(slats)[row]
    bow = np.sqrt(np.clip(1 - (2 * np.clip(down / 0.86, 0, 1) - 1) ** 2, 0, 1))  # A round slat and the hinge below it.
    gap = step(0.86, 0.90, down) * step(1.0, 0.96, down)
    grain, soft = cloud(seed + 1, 40, 300, 0.7), cloud(seed + 2, 3, 30, 1.6)
    dents = blur(step(0.90, 1.0, cloud(seed + 3, 4, 14, 1.0)), 6)
    color = mix((0.345, 0.355, 0.370), (0.415, 0.422, 0.435), np.clip(0.4 * soft + 0.2 * grain + 0.4 * tone, 0, 1))
    color = color * (0.66 + 0.34 * bow)[..., None] * (1 - 0.70 * gap)[..., None]
    wear = step(0.66, 0.90, cloud(seed + 4, 14, 260, 1.0)) * step(0.80, 0.98, bow)  # Rubs on the slat above when it rolls up.
    color = mix(color, (0.56, 0.56, 0.56), 0.30 * wear)
    dirt = np.clip(step(0.62, 0.88, down) * (0.35 + 0.5 * grain), 0, 1)
    color = grime(color, 0.55 * dirt, (0.12, 0.11, 0.10))
    lines = np.maximum(scratches(seed + 7, 30, 0.08), scratches(seed + 8, 20, 0.22, 0.0008, np.pi / 2))
    color = mix(color, (0.58, 0.58, 0.58), lines * 0.35)
    height = 0.12 + 0.70 * bow * (1 - gap) + 0.10 * gap - 0.25 * dents + 0.006 * grain
    return color, height, 0.44 + 0.10 * soft + 0.06 * grain + 0.25 * dirt - 0.14 * wear, 0.5 * (1 - 0.8 * dirt) + 0.2 * wear


def dark_plaster(seed=421):
    grain, soft, sand = cloud(seed, 40, 320, 0.7), cloud(seed + 1, 2, 30, 1.7), grains(seed + 9, 300)[1]
    trowel = cloud(seed + 2, 6, 60, 1.3, (0.45, 1))
    color = mix((0.245, 0.243, 0.265), (0.320, 0.315, 0.335), 0.6 * soft + 0.4 * trowel) * (0.90 + 0.10 * grain + 0.08 * sand)[..., None]
    loose = cloud(seed + 4, 3, 60, 1.95)
    off, rim = step(0.945, 0.950, loose), step(0.930, 0.942, loose)
    d, tone, _, _ = courses(seed + 5, 36, 12, 0.02, 0.05)
    brick = step(0.05, 0.13, d + 0.05 * (grain - 0.5))
    below = mix(mix((0.20, 0.19, 0.18), (0.29, 0.28, 0.26), grain), mix((0.27, 0.165, 0.135), (0.37, 0.225, 0.17), tone), brick) * (0.80 + 0.28 * grain)[..., None]
    shadow = np.clip(np.roll(1 - off, 5, 0) - (1 - off), 0, 1)  # The coat is thick: it throws a shade down.
    color = mix(color, below * (1 - 0.45 * shadow)[..., None], off)
    color = mix(color, (0.42, 0.41, 0.40), rim * (1 - off) * 0.45)
    lines = crack(seed + 6, 5, 0.0035, 0.55) * (1 - off)
    color = mix(color, (0.10, 0.10, 0.105), lines * 0.8)
    height = (0.74 + 0.05 * grain + 0.07 * trowel + 0.03 * sand) * (1 - off) + off * (0.18 + 0.26 * brick + 0.08 * grain) - 0.2 * lines
    return color, height, 0.90 - 0.10 * trowel + 0.05 * off, 0


def painted_steel(seed=441):
    """Only the coat. Chips and rust are laid over it, in another place on every part."""
    soft, peel, rolled = cloud(seed + 1, 2, 24, 1.8), cloud(seed, 60, 260, 0.5), cloud(seed + 5, 5, 90, 1.2)
    color = mix((0.440, 0.452, 0.465), (0.490, 0.500, 0.510), 0.6 * soft + 0.4 * rolled) * (0.975 + 0.05 * peel)[..., None]
    lines = np.maximum(scratches(seed + 3, 46, 0.08, 0.0007), scratches(seed + 4, 30, 0.14, 0.0006, 0.0))
    color = mix(color, (0.60, 0.60, 0.59), lines * 0.30)
    nicks = spots(seed + 6, 46, 0.0012, 0.0035)
    color = mix(color, (0.27, 0.20, 0.16), nicks * 0.8)
    dents = blur(step(0.93, 1.0, cloud(seed + 7, 4, 16, 1.0)), 7)
    return color, 0.72 + 0.03 * peel + 0.05 * rolled - 0.14 * lines - 0.25 * nicks - 0.5 * dents, 0.36 + 0.10 * soft + 0.10 * rolled + 0.14 * lines + 0.35 * nicks, 0.0


def mesh_steel(seed=461):
    """Stretched metal: looks open, with the dark below it."""
    across, along = 28, 56
    a, b = (U * across + V * along * 1.0) % 1.0, (U * across - V * along * 1.0) % 1.0
    bar = np.maximum(np.abs(a - 0.5), np.abs(b - 0.5)) * 2
    solid = step(0.66, 0.74, bar)
    grain, zinc = cloud(seed, 40, 300, 0.7), spangle(seed + 1, 40)
    edge = np.maximum(step(0.020, 0.016, np.minimum(U, 1 - U)), step(0.020, 0.016, np.minimum(V, 1 - V)))
    solid = np.maximum(solid, edge)
    worn = np.maximum(step(0.80, 0.95, bar), edge)  # Shoes polish the top.
    color = mix((0.395, 0.402, 0.415), (0.500, 0.510, 0.520), 0.4 * grain + 0.6 * zinc) * (0.68 + 0.32 * worn)[..., None]
    old = step(0.55, 0.9, grain) * (1 - worn)
    color = mix(color, (0.30, 0.18, 0.11), old * 0.55)
    below = mix((0.045, 0.047, 0.056), (0.085, 0.088, 0.100), cloud(seed + 3, 8, 80, 1.3))
    return mix(below, color, solid), solid * (0.78 + 0.04 * grain + 0.10 * worn) + 0.10 * edge, 0.95 - solid * (0.42 + 0.16 * worn - 0.25 * old), 0.6 * solid * (1 - 0.8 * old)


def roof_felt(seed=481):
    (d, grit), fine, soft = grains(seed, 380), cloud(seed + 1, 60, 400, 0.5), cloud(seed + 2, 2, 30, 1.7)
    wob = 0.005 * (noise(seed + 3, 8, 3) - 0.5)
    strip = (U * 4 + wob * 4) % 1.0
    which = np.floor(U * 4 + wob * 4).astype(int) % 4
    tone = rng(seed).random(4)[which]
    ends = np.array([0.18, 0.66, 0.41, 0.87])[which]
    lap = step(0.0, 0.010, strip)
    end = step(0.0, 0.003, np.abs(V - ends + wob))
    color = mix((0.170, 0.170, 0.182), (0.270, 0.266, 0.278), np.clip(0.55 * grit + 0.25 * soft + 0.2 * tone, 0, 1)) * (0.90 + 0.14 * fine)[..., None]
    tar = np.maximum(step(0.060, 0.045, strip + 0.03 * (fine - 0.5)) * 0.8, step(0.012, 0.009, np.abs(V - ends + wob) + 0.004 * (fine - 0.5)) * 0.8)
    color = mix(color, (0.095, 0.095, 0.105), tar)
    color = color * (0.50 + 0.50 * np.minimum(lap, end))[..., None]
    bare = step(0.90, 0.96, cloud(seed + 5, 10, 160, 1.1)) * (1 - tar)  # The grit came off.
    color = mix(color, (0.115, 0.115, 0.125), bare * 0.7)
    bubble = blur(step(0.95, 1.0, cloud(seed + 7, 5, 14, 1.0)), 9)
    height = 0.42 + 0.12 * grit * step(0.0, 0.3, d) * (1 - bare) + 0.16 * (1 - strip) * step(0.0, 0.012, strip) + 0.5 * bubble + 0.05 * soft
    return color, height, 0.95 - 0.45 * tar - 0.18 * bare, 0


def tarp(seed=501):
    # Hangs in soft folds, and still shows how it was folded up in the shop.
    wob = 0.02 * (noise(seed + 1, 5, 3) - 0.5)
    folds = 0.5 + 0.28 * np.sin((U + 3 * wob) * 2 * np.pi * 4) + 0.22 * (cloud(seed, 3, 20, 1.8, (3, 1)) * 2 - 1)
    square = np.minimum(np.abs((U * 2 + wob + 0.25) % 1 - 0.5), np.abs((V * 2 + wob + 0.25) % 1 - 0.5))
    creases = step(0.018, 0.0, square) * cloud(seed + 4, 9, 60, 1.2)
    wrinkles = 1 - np.abs(2 * cloud(seed + 5, 8, 70, 1.3) - 1)
    stripe = step(0.485, 0.495, np.abs((U * 3) % 1.0 - 0.5) * 2)
    faded = cloud(seed + 2, 2, 60, 1.6)
    color = mix((0.64, 0.64, 0.63), (0.43, 0.43, 0.44), stripe) * (0.82 + 0.10 * folds + 0.10 * faded + 0.05 * wrinkles)[..., None]
    color = mix(color, (0.70, 0.70, 0.69), 0.30 * creases)
    return color, 0.62 * folds + 0.10 * creases + 0.10 * wrinkles, 0.66 + 0.14 * faded + 0.05 * wrinkles, 0


def plastic(seed=621):
    """Moulded, with the fine grain of the form. Rubbed pale where it was dragged."""
    grain, soft = cloud(seed, 110, 400, 0.3), cloud(seed + 1, 2, 30, 1.7)
    lines = np.maximum(scratches(seed + 2, 70, 0.10, 0.0009), 0.7 * scratches(seed + 3, 50, 0.20, 0.0008, 0.05))
    scuff = step(0.86, 0.99, cloud(seed + 4, 5, 200, 1.1)) * 0.7
    color = mix((0.455, 0.455, 0.455), (0.515, 0.515, 0.515), 0.7 * soft + 0.3 * grain)
    color = mix(color, (0.64, 0.64, 0.64), np.clip(0.35 * lines + 0.30 * scuff, 0, 1))
    return color, 0.6 + 0.08 * grain - 0.12 * lines + 0.10 * soft, 0.42 + 0.08 * soft + 0.20 * scuff + 0.15 * lines, 0


def cardboard(seed=641):
    """Waves show through the paper, and it goes soft at the folds."""
    wave, soft = 0.5 + 0.5 * np.sin(U * 2 * np.pi * 120), cloud(seed, 2, 40, 1.6)
    fibre, crease = cloud(seed + 1, 60, 400, 0.5, (0.35, 1)), crack(seed + 2, 4, 0.006, 0.45)
    color = mix((0.47, 0.455, 0.43), (0.54, 0.525, 0.50), 0.6 * soft + 0.4 * fibre) * (0.965 + 0.035 * wave)[..., None]
    color = mix(color, (0.62, 0.605, 0.58), 0.35 * crease)
    color = color * (1 - 0.22 * step(0.80, 0.84, cloud(seed + 3, 3, 30, 1.6)) * 0.6)[..., None]
    return color, 0.5 + 0.10 * wave + 0.08 * fibre - 0.25 * crease + 0.25 * soft, 0.88 + 0.06 * fibre, 0


def enamel(seed=701):
    """Two coats, baked on, and wiped every night."""
    flow, soft, lines = cloud(seed, 20, 70, 1.2), cloud(seed + 1, 2, 10, 2.0), scratches(seed + 2, 30, 0.07, 0.0006)
    color = mix((0.462, 0.474, 0.487), (0.470, 0.482, 0.495), soft)
    return mix(color, (0.56, 0.57, 0.575), 0.2 * lines), 0.6 + 0.02 * flow - 0.05 * lines, 0.30 + 0.05 * soft + 0.12 * lines, 0


def cast_floor(seed=721):
    """Slabs cast in place, smoothed by hand, with cut joints."""
    count = 2
    fu, fv = (U * count) % 1, (V * count) % 1
    edge = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)) / count
    joint = step(0.0026, 0.0014, edge)
    grain, soft, sand = cloud(seed, 40, 350, 0.7), cloud(seed + 1, 2, 24, 1.8), grains(seed + 2, 260)
    worn = step(0.55, 0.95, cloud(seed + 3, 3, 90, 1.5))  # The top is gone here and the sand shows.
    broom = cloud(seed + 4, 60, 300, 0.6, (0.06, 1))
    color = mix((0.205, 0.203, 0.200), (0.290, 0.286, 0.278), 0.55 * soft + 0.45 * grain)
    color = mix(color, mix((0.20, 0.195, 0.19), (0.37, 0.355, 0.33), sand[1]), 0.55 * worn * step(0.05, 0.4, sand[0]))
    chip = step(0.90, 0.93, cloud(seed + 5, 15, 140, 1.2)) * step(0.016, 0.005, edge)
    lines = crack(seed + 6, 3, 0.0035, 0.60)
    color = mix(color, (0.085, 0.083, 0.08), np.clip(joint + 0.8 * lines, 0, 1))
    color = mix(color, (0.34, 0.33, 0.31), 0.5 * chip * (1 - joint))
    height = 0.7 + 0.04 * grain + 0.05 * broom * (1 - worn) + 0.10 * worn * (sand[1] - 0.6) - 0.5 * joint - 0.3 * lines - 0.25 * chip
    return color, height, 0.80 - 0.14 * soft * (1 - worn) + 0.10 * worn, 0


def rubber(seed=661):
    grain, soft = cloud(seed, 80, 400, 0.4), cloud(seed + 1, 3, 60, 1.4)
    dust = step(0.45, 1.0, soft)
    color = mix((0.19, 0.19, 0.195), (0.30, 0.295, 0.285), 0.25 * grain + 0.6 * dust)
    lines = crack(seed + 2, 12, 0.006, 0.5)
    return color * (1 - 0.4 * lines)[..., None], 0.5 + 0.10 * grain - 0.2 * lines, 0.78 + 0.16 * dust, 0


def road_paint(seed=681):
    """Thick, and full of sand. It lies on the stones of the street."""
    (d, tone), sand, soft = grains(seed, 125), cloud(seed + 1, 60, 400, 0.4), cloud(seed + 2, 2, 40, 1.6)
    through = step(0.35, 0.75, d) * step(0.72, 0.85, tone)  # Stones that come through first.
    color = mix((0.66, 0.65, 0.62), (0.78, 0.77, 0.74), 0.6 * soft + 0.4 * sand)
    color = mix(color, (0.34, 0.335, 0.33), 0.75 * through)
    lines = crack(seed + 3, 9, 0.006, 0.45)
    color = mix(color, (0.28, 0.275, 0.27), 0.7 * lines)
    return color, 0.6 + 0.2 * step(0.0, 0.5, d) * tone + 0.08 * sand - 0.3 * lines, 0.80 - 0.12 * soft + 0.10 * through, 0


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
    "galvanised": (1.5, 0.001, True, galvanised), "plastic": (1.5, 0.001, True, plastic), "cardboard": (1.0, 0.002, True, cardboard), "rubber": (1.0, 0.002, True, rubber),
    "road_paint": (2.0, 0.004, False, road_paint), "enamel": (2.0, 0.002, True, enamel), "cast_floor": (5.0, 0.008, False, cast_floor),
}
# What the shader lays over them, see layers() in map_textures.py.
ANY = (SIZE, SIZE)
ROAD = (0.20, 0.20, 0.21)
LAYERED = {
    "asphalt": dict(kind="mineral", strength=1.2, repeat=1.3, stains=0.9, shuffle=ANY, patches=0.4),
    "street_tiles": dict(kind="mineral", stains=0.9, shuffle=(4, 3), tiles=(4, 6, 0.5), tile_shades=0.35),
    "wall_tiles": dict(kind="metal", strength=0.5, stains=0.5, streaks=0.9, damp=0.8, shuffle=(20, 20), tiles=(20, 20, 0), tile_shades=0.3),
    "metal_panels": dict(kind="metal", stains=0.6, streaks=0.5, damp=0.4, chips=0.03, edges=0.3),
    "corrugated": dict(kind="metal", strength=0.8, stains=0.7, streaks=0.5, damp=0.5, chips=0.10, shuffle=(8, 1)),
    "shutter": dict(kind="metal", stains=0.5, streaks=0.5, damp=0.7, chips=0.05, shuffle=(SIZE, 20)),
    "dark_plaster": dict(kind="mineral", stains=0.9, streaks=0.9, damp=0.8, shuffle=(12, 18)),
    "painted_steel": dict(kind="metal", stains=0.3, streaks=0.35, damp=0.5, chips=0.035, edges=0.35, shuffle=ANY),
    "enamel": dict(kind="metal", strength=0.25, chips=0.0, edges=0.3, dust=0.3, scuffs=1.0, scuff_floor=7.0),
    "cast_floor": dict(kind="mineral", stains=0.9, shuffle=(2, 2), tiles=(2, 2, 0), tile_shades=0.2),
    "mesh_steel": dict(stains=0.7, chips=0.05), "roof_felt": dict(kind="mineral", strength=0.8, stains=0.9, shuffle=(4, SIZE)),
    "tarp": dict(kind="weave", repeat=0.25, stains=0.6, streaks=0.5), "galvanised": dict(kind="metal", stains=0.5, streaks=0.4, chips=0.03, edges=0.12),
    "plastic": dict(kind="metal", stains=0.35), "cardboard": dict(kind="weave", strength=0.3, repeat=0.5, stains=0.4),
    "rubber": dict(kind="mineral", strength=0.5, stains=0.4), "road_paint": dict(kind="mineral", stains=0.6, chips=0.20, below=ROAD, rust=0.0, shuffle=ANY),
}
DUSTY = {"painted_steel", "metal_panels", "plastic", "cardboard", "galvanised", "rubber", "corrugated", "tarp"}
FINE = {"wall_tiles", "street_tiles", "metal_panels", "shutter"}  # Their roughness has sharp edges.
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
mapkit.SOUNDS.update(dict.fromkeys(("metal_panels", "corrugated", "shutter", "painted_steel", "mesh_steel", "galvanised", "enamel"), mapkit.SOUNDS["steel"]))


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
    # Dark where the surface lies lower than what is around it.
    hollow = np.clip(1 + 1.6 * np.minimum(height - blur(height, 6), 0) + 0.8 * np.minimum(height - blur(height, 2), 0), 0.25, 1)
    orm = np.stack([np.minimum(0.55 + 0.45 * step(0.1, 0.7, height), hollow), rough, metal], -1)
    pictures = [color, t.normals(height, depth, tile), orm if name in FINE else t._half(orm)]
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
        values = dict(LAYERED[name])
        if "streaks" in values:
            values["soot"] = 0.7
        if name in DUSTY:
            values["dust"] = 0.8
        values, textures = t.layers(name, **values)
        t._resource(name, [("metallic", 1.0), *values], [("albedo", name), ("normal", name + "_normal"), ("orm", name + "_orm"), *textures])
    for name, (columns, _) in FACADES.items():
        special(name, "facade", [("windows", f"Vector2({columns}, 8)")], [("albedo_texture", name), ("shine_texture", name + "_shine")])
    for name, cells in (("sign_wide", (2, 8)), ("sign_tall", (8, 2)), ("sign_square", (4, 4))):
        special(name, "neon_sign", [("cells", f"Vector2({cells[0]}, {cells[1]})")], [("picture", name)])
    special("glass", "neon_glass", (), [("wear_texture", "wear")])
    special("screen", "neon_screen", (), [("picture", "screen")])
    special("hologram", "hologram", (), [("picture", "hologram")])
    t._resource("posters", [("metallic", 0.0), ("roughness", 0.9)], (("albedo", "posters"),))
    for name, (color, rough, metallic, shine) in PLAIN.items():
        c = "Color(" + ", ".join(f"{v:g}" for v in color) + ", 1)"
        t._resource(name, [("tint", c), ("roughness", rough), ("metallic", metallic), ("shine", c), ("shine_strength", shine)])


if __name__ == "__main__":
    main(sys.argv[1:])
