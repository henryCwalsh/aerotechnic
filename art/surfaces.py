"""Makes the grain that every block of every map shares. Run it from the
project folder: python art/surfaces.py. It tiles, and always comes out the same.

grain.png          red: fine pores, green: soft clouds, blue: streaks
grain_normal.png   the same surface as a normal map
"""
import numpy as np
from PIL import Image

SIZE = 512
OUT = "world/atmosphere/"
random = np.random.default_rng(7)


def noise(low, high, slope, stretch=1.0):
    """Tiling noise with waves of low to high per tile. Even out of 0 to 1."""
    x = np.fft.fftfreq(SIZE) * SIZE
    far = np.hypot(x[None, :] * stretch, x[:, None])
    strength = np.where((far >= low) & (far <= high), 1.0 / np.maximum(far, 1.0) ** slope, 0.0)
    wave = np.fft.ifft2(np.fft.fft2(random.normal(size=(SIZE, SIZE))) * strength).real
    rank = wave.ravel().argsort().argsort().reshape(SIZE, SIZE) / (SIZE * SIZE - 1)
    bell = wave / wave.std() * 0.17 + 0.5
    return np.clip(0.6 * bell + 0.4 * rank, 0.0, 1.0)


clouds = noise(1, 90, 1.7)
fine = noise(20, 256, 0.6)
pits = np.clip((noise(24, 70, 0.3) - 0.86) * 8.0, 0.0, 1.0)
pores = np.clip(fine * 0.8 + 0.12 - 0.5 * pits, 0.0, 1.0)
streaks = noise(4, 256, 0.8, stretch=14.0)
Image.fromarray((np.dstack([pores, clouds, streaks]) * 255).astype(np.uint8)).save(OUT + "grain.png")

height = 0.5 * clouds + 0.35 * fine - 1.1 * pits
across = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2.2
down = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2.2
normal = np.dstack([-across, down, np.ones_like(height)])
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
Image.fromarray(((normal * 0.5 + 0.5) * 255).round().astype(np.uint8)).save(OUT + "grain_normal.png")
