"""Makes the raw pictures of loading_shots.gd look like stills of a film, for
ui/loading: hard contrast, cold shadows, warm light that blooms, dark edges and a
little grain.   python art/loading_grade.py C:/raw [arena spire]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).parent.parent / "ui" / "loading"
SIZE = (1600, 900)
# Color of the shadows and of the light, and how strongly the picture takes them.
USUAL = ((0.05, 0.16, 0.26), (1.0, 0.66, 0.34), 0.30)
OWN = {
    "afterglow": ((0.14, 0.02, 0.26), (1.0, 0.36, 0.55), 0.22),
    "sunken": ((0.0, 0.14, 0.20), (0.62, 1.0, 0.86), 0.25),
    "inkwash": ((0.05, 0.05, 0.07), (1.0, 0.88, 0.74), 0.22),
    "monolith": ((0.04, 0.07, 0.10), (1.0, 0.80, 0.62), 0.28),
    "neon": ((0.02, 0.06, 0.22), (1.0, 0.40, 0.72), 0.16),
}


def blur(picture: np.ndarray, radius: float) -> np.ndarray:
    small = Image.fromarray((np.clip(picture, 0, 1) * 255).astype(np.uint8))
    return np.asarray(small.filter(ImageFilter.GaussianBlur(radius)), np.float32) / 255


def grade(name: str, picture: np.ndarray) -> np.ndarray:
    dark, bright, share = OWN.get(name, USUAL)
    high, wide = picture.shape[:2]
    # Local contrast, so armor and edges look hard.
    picture = np.clip(picture + 0.35 * (picture - blur(picture, 28)) + 0.25 * (picture - blur(picture, 2)), 0, 1)
    grey = (picture @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    # The same middle for every map, then a steep curve.
    middle = float(np.median(grey))
    picture = np.clip(picture, 0, 1) ** np.clip(np.log(0.30) / np.log(max(middle, 0.05)), 0.8, 2.2)
    picture = picture + 0.55 * (picture * picture * (3 - 2 * picture) - picture)
    grey = (picture @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    toned = np.array(dark, np.float32) * (1 - grey) + np.array(bright, np.float32) * grey
    picture = grey + (picture - grey) * 1.12
    picture = picture * (1 - share) + toned * (0.35 + 0.9 * grey) * share
    # Light runs over the edges of what stands in front of it.
    shine = np.clip(picture - 0.58, 0, 1) * 2.1
    glow = blur(shine, 14) * 0.45 + blur(shine, 60) * 0.55
    picture = 1 - (1 - np.clip(picture, 0, 1)) * (1 - glow * np.array(bright, np.float32))
    y, x = np.mgrid[0:high, 0:wide].astype(np.float32)
    out = ((x / wide - 0.5) / 0.72) ** 2 + ((y / high - 0.48) / 0.66) ** 2
    picture = picture * np.clip(1.1 - 0.55 * out, 0.15, 1)[..., None]
    grain = np.random.default_rng(7).normal(0, 0.014, (high, wide, 1)).astype(np.float32)
    return np.clip(picture + grain, 0, 1)


def main() -> None:
    OUT.mkdir(exist_ok=True)
    for path in sorted(Path(sys.argv[1]).glob("*.png")):
        if len(sys.argv) > 2 and path.stem not in sys.argv[2:]:
            continue
        raw = Image.open(path).convert("RGB").resize(SIZE, Image.LANCZOS)
        done = grade(path.stem, np.asarray(raw, np.float32) / 255)
        Image.fromarray((done * 255).astype(np.uint8)).save(OUT / f"{path.stem}.webp", quality=86, method=6)
        print(path.stem)


if __name__ == "__main__":
    main()
