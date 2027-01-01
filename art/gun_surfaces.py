"""Makes the surface pictures that all guns share. Run it from the project folder
with any Python that has numpy: python art/gun_surfaces.py. They tile, and always
come out the same. Across a picture (u) is along the barrel.

Grain, one for each kind of finish. Red, green: slope along u and v. Blue: tone.
Alpha: roughness. 0.5 is the middle of all four.
gun_brushed.png    ground and polished metal
gun_blasted.png    bead-blasted and phosphate steel, anodised and moulded parts
gun_stipple.png    moulded grip
gun_ivory.png      growth lines, also for bone-like plastic

What use does to them:
gun_marks.png      red: clouds, green: nicks, both even from 0 to 1, so a limit is
                   the share that is covered. Blue: fingerprints, alpha: dust
gun_scratches.png  red, green: slope, blue: hairlines, alpha: deep ones
"""
import struct
import zlib

import numpy as np

OUT = "models/textures/"
random = np.random.default_rng(23)


def save(name, *channels):
    rows = (np.clip(np.dstack(channels), 0.0, 1.0) * 255).round().astype(np.uint8)
    size = rows.shape[0]
    raw = np.hstack([np.zeros((size, 1), np.uint8), rows.reshape(size, -1)]).tobytes()
    chunks = [(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)), (b"IDAT", zlib.compress(raw, 9)), (b"IEND", b"")]
    with open(OUT + name, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        for kind, data in chunks:
            f.write(struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data)))


def even(wave):
    """The same picture with every value from 0 to 1 equally often."""
    return wave.ravel().argsort().argsort().reshape(wave.shape) / (wave.size - 1)


def noise(size, low, high, slope, stretch=1.0):
    """Tiling noise with waves of low to high per tile, stretched along u."""
    x = np.fft.fftfreq(size) * size
    far = np.hypot(x[None, :] * stretch, x[:, None])
    strength = np.where((far >= low) & (far <= high), 1.0 / np.maximum(far, 1.0) ** slope, 0.0)
    wave = np.fft.ifft2(np.fft.fft2(random.normal(size=(size, size))) * strength).real
    return wave / wave.std()


def slopes(height, strength):
    along = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    across = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    return along * 0.5 + 0.5, across * 0.5 + 0.5


def grain(name, height, strength, tone, rough):
    save(name, *slopes(height, strength), 0.5 + 0.16 * tone, 0.5 + 0.16 * rough)


def brushed():
    lines = noise(512, 6, 200, 0.55, stretch=40.0)
    broad = noise(512, 2, 40, 0.8, stretch=14.0)
    lines = 0.75 * lines + 0.45 * broad
    grain("gun_brushed.png", lines, 0.22, lines, 0.8 * broad - 0.5 * lines)


def blasted():
    fine = noise(512, 30, 190, 0.2)
    pits = np.clip(even(noise(512, 24, 90, 0.2)) - 0.93, 0.0, 1.0) / 0.07
    height = fine - 2.2 * pits
    grain("gun_blasted.png", height, 0.16, 0.7 * fine - 2.0 * pits, 0.3 * noise(512, 20, 90, 0.4) + 1.2 * pits)


def stipple():
    """Small domes in uneven rows, as burnt or moulded into a grip."""
    size, rows = 512, 46
    step = size / rows
    v, u = np.mgrid[0:size, 0:size].astype(float)
    nearest = np.full((size, size), 9.0)
    jitter = random.uniform(-0.16, 0.16, (rows, rows, 2))
    wide = random.uniform(0.85, 1.2, (rows, rows))
    row, column = np.floor(v / step).astype(int), np.floor(u / step).astype(int)
    for dv in (-1, 0, 1):
        for du in (-1, 0, 1):
            r, c = row + dv, column + du
            shift = jitter[r % rows, c % rows]
            far = np.hypot(v / step - r - 0.5 - shift[..., 0], u / step - c - 0.5 - shift[..., 1] - 0.5 * (r % 2) + 0.25)
            nearest = np.minimum(nearest, far * wide[r % rows, c % rows])
    dome = np.sqrt(np.clip(1.0 - (nearest / 0.43) ** 2, 0.0, 1.0))
    fine = noise(size, 40, 200, 0.3)
    grain("gun_stipple.png", dome + 0.02 * fine, 1.9, 2.0 * (dome - 0.45) + 0.25 * fine, 1.2 - 2.0 * dome)


def ivory():
    size = 512
    v = np.mgrid[0:size, 0:size][0] / size
    bend = noise(size, 1, 5, 1.2, stretch=2.5)
    lines = np.sin(turns(v * 11 + 0.34 * bend)) * 0.5 + np.sin(turns(v * 29 + 0.9 * bend)) * 0.35
    lines = lines * (0.6 + 0.4 * np.tanh(noise(size, 1, 8, 1.0, stretch=3.0))) + 0.35 * noise(size, 8, 160, 0.6, stretch=22.0)
    cracks = np.clip(even(noise(size, 5, 70, 0.5, stretch=18.0)) - 0.965, 0.0, 1.0) / 0.035
    grain("gun_ivory.png", 0.3 * lines - 1.2 * cracks, 0.25, 0.9 * lines - 2.0 * cracks, cracks + 0.3 * noise(size, 2, 30, 0.7))


def turns(x):
    return x * 2.0 * np.pi


def marks():
    size = 1024
    clouds = even(noise(size, 1, 60, 1.35, stretch=1.3))
    nicks = even(noise(size, 14, 70, 0.35, stretch=1.5) + 0.8 * noise(size, 70, 260, 0.25, stretch=1.3))
    v, u = np.mgrid[0:size, 0:size].astype(float)
    smudge = np.zeros((size, size))
    bend = noise(size, 4, 30, 1.0)
    # Fingers of about 15 mm, in groups, some of them wiped along.
    for group in range(9):
        at, turn = random.uniform(0, size, 2), random.uniform(0, np.pi)
        for finger in range(random.integers(2, 5)):
            angle = turn + random.normal(0, 0.15)
            place = at + finger * 46 * np.array([np.cos(turn + 1.5), np.sin(turn + 1.5)]) + random.normal(0, 8, 2)
            long, wide = random.uniform(26, 60), random.uniform(17, 23)
            du = (u - place[0] + size / 2) % size - size / 2
            dv = (v - place[1] + size / 2) % size - size / 2
            a = (du * np.cos(angle) + dv * np.sin(angle)) / long
            b = (-du * np.sin(angle) + dv * np.cos(angle)) / wide
            inside = np.clip(1.5 - 1.3 * np.hypot(a, b) + 0.12 * bend, 0.0, 1.0)
            ridges = 0.85 + 0.15 * np.sin(turns((np.hypot(a * long + 30, b * wide * 1.4) + 3.0 * bend) / 4.2))
            smudge = np.maximum(smudge, inside * ridges * random.uniform(0.45, 1.0))
    wipes = np.clip(noise(size, 2, 70, 1.1, stretch=2.2) * 0.25 + 0.15, 0.0, 0.6)
    smudge = np.clip(np.maximum(smudge * (0.75 + 0.25 * nicks), wipes), 0.0, 1.0)
    dust = np.zeros((size, size))
    for speck in range(420):
        draw(dust, random.uniform(0, size, 2), random.uniform(0, 6.3), random.choice([0.5, 1, 1, 2, 9, 16], p=[0.3, 0.25, 0.2, 0.17, 0.05, 0.03]),
             random.uniform(0.7, 1.3), random.uniform(0.35, 1.0), bend=0.12)
    save("gun_marks.png", clouds, nicks, smudge, dust)


def draw(picture, start, angle, length, width, strength, bend=0.0, height=None):
    """Adds a thin line that tapers out at its ends and goes on over the border."""
    size = picture.shape[0]
    steps = max(int(length * 2), 1)
    t = (np.arange(steps) + 0.5) / steps
    way = angle + bend * (t - 0.5) * 2.0
    u = start[0] + np.cumsum(np.cos(way)) * length / steps
    v = start[1] + np.cumsum(np.sin(way)) * length / steps
    fade = np.minimum(1.0, np.minimum(t, 1.0 - t) * 6.0 + (0.5 if length < 20 else 0.05))
    reach = int(np.ceil(width * 2)) + 1
    for dv in range(-reach, reach + 1):
        for du in range(-reach, reach + 1):
            x, y = np.floor(u) + du, np.floor(v) + dv
            far = np.hypot(x + 0.5 - u, y + 0.5 - v) / width
            at = (y.astype(int) % size, x.astype(int) % size)
            value = strength * fade * np.exp(-far * far * 1.4)
            np.maximum.at(picture, at, value)
            if height is not None:
                np.maximum.at(height, at, value * width)


def scratches():
    """Most come in clusters, where the same thing rubbed many times."""
    size = 1024
    hair, deep, height = (np.zeros((size, size)) for i in range(3))
    for cluster in range(26):
        at = random.uniform(0, size, 2)
        angle = random.normal(0.0, 0.14) if cluster % 5 else random.uniform(-1.0, 1.0)
        spread = random.uniform(14, 60)
        for line in range(random.integers(8, 34) if cluster % 5 else 7):
            start = at + random.normal(0, 1, 2) * np.array([spread * 1.6, spread])
            draw(hair, start, angle + random.normal(0, 0.09), random.uniform(30, 260), random.uniform(0.6, 1.0),
                 random.uniform(0.25, 1.0), random.normal(0, 0.06), height)
        for line in range(random.integers(0, 4)):
            start = at + random.normal(0, 1, 2) * spread
            draw(deep, start, angle + random.normal(0, 0.1), random.uniform(20, 150), random.uniform(0.9, 1.7),
                 random.uniform(0.6, 1.0), random.normal(0, 0.05), height)
    for line in range(130):
        draw(hair, random.uniform(0, size, 2), random.normal(0, 0.7), random.uniform(15, 120), random.uniform(0.6, 0.9),
             random.uniform(0.2, 0.7), random.normal(0, 0.1), height)
    save("gun_scratches.png", *slopes(-height, 0.8), hair, deep)


brushed()
blasted()
stipple()
ivory()
marks()
scratches()
