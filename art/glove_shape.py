"""What the glove, its folds and the bare fingertips add to the plain hand of
hand.py, in millimetres outwards. Grips are solved on the plain hand, so where
it touches things nothing here is more than half a millimetre."""
import numpy as np

import hand as H

RNG = np.random.default_rng(21)
LATTICE = RNG.random((64, 64, 64)).astype(np.float32)
step = H.ramp
NAMES = H.FINGERS + ("thumb",)
REST = H.bones(H.rest_pose())


def sizes(f):
    """Lengths and radii of a finger."""
    return (H.THUMB_LENGTHS, H.THUMB_RADII) if f == "thumb" else H.SHAPE[f][1:]


# Where the glove's fingers are cut off, from the knuckle, just before the last joint.
HEM = {f: sum(sizes(f)[0][:2]) - (9.0 if f == "thumb" else 6.5) for f in NAMES}
HEM_WIDE = 4.2


def line(x, width):
    return np.exp(-(x / width) ** 2)


def cloud(p, size, octaves=1):
    """Smooth noise from 0 to 1 with features of this size, which may differ per axis."""
    total, weight, amount = 0.0, 1.0, 0.0
    q = np.asarray(p, np.float32) / np.asarray(size, np.float32)
    for k in range(octaves):
        c = q * 2 ** k + 17.3 * k
        i = np.floor(c).astype(np.int64)
        f = (c - i).astype(np.float32)
        f = f * f * (3 - 2 * f)
        value = 0.0
        for corner in range(8):
            d = [(corner >> a) & 1 for a in range(3)]
            share = np.ones(len(c), np.float32)
            for a in range(3):
                share *= f[:, a] if d[a] else 1 - f[:, a]
            value = value + share * LATTICE[tuple((i[:, a] + d[a]) & 63 for a in range(3))]
        total = total + value * weight
        amount += weight
        weight *= 0.5
    return total / amount


def fold(phase):
    """A row of folds: sharp on top, with broad soft valleys between them. 0 to 1."""
    t = np.abs((phase % 1) * 2 - 1)
    return 1 - np.sqrt(t * t + 0.012) * 1.25 + 0.25 * t ** 3


def both(a, b, k=0.25):
    """Two rows of folds that run into each other, which makes the Y shapes."""
    return -H.smin(-a, -b, k)


# --- Fingers ---

def past_hem(f, c, a, l):
    """Millimetres past the edge of the cut finger. The cut is never quite straight."""
    around = np.arctan2(l, a)
    number = NAMES.index(f)
    return c - HEM[f] - 0.55 * np.sin(around + number * 1.9) - 0.25 * np.sin(around * 3 + number * 2.3)


def nail(f, c, a, l):
    """(distance to the outline of the nail, below 0 on it; way from the cuticle to the free edge, 0 to 1)."""
    lengths, r = sizes(f)
    e = sum(lengths) - c
    half, root = (7.0, 15.5) if f == "thumb" else (r[3] * 0.70, r[3] * 1.62)
    u = np.clip(np.abs(a) / half, 0, 1.6)
    low, high = 0.3 + 2.2 * u ** 2.4, root - 3.0 * u ** 2.2
    d = np.maximum(np.maximum(np.abs(a) - half, e - high), low - e)
    return np.where(l > 0, d, 20.0), np.clip((high - e) / (high - low), 0, 1)


def bare(f, c, a, l, up):
    """The skin, thinner than the glove was: joint, pad and nail."""
    lengths, r = sizes(f)
    joint = c - sum(lengths[:2])
    out = -0.35 - 0.45 * up
    sides = np.clip(1 - np.abs(l) / r[3], 0, 1)
    out = out + line(joint, 4.5) * (0.45 * up + 0.25 * sides) - line(joint - 7.5, 3.5) * 0.35 * sides
    out = out + 0.25 * step(6, 12, joint) * (1 - up)  # The pad.
    # Loose skin on the back of the joint, and the creases on the inside.
    bend = a * a * 0.022
    for at, deep in ((-2.3, 0.30), (-0.4, 0.42), (1.7, 0.30)):
        out = out - deep * line(joint - at - bend * np.sign(at + 0.5), 0.55) * step(0.15, 0.7, up)
    for at, deep in ((-1.0, 0.45), (1.0, 0.28)):
        out = out - deep * line(joint - at + bend * 0.6, 0.6) * step(0.55, 0.1, up)
    d, way = nail(f, c, a, l)
    free = step(0.88, 1.0, way) * step(1.5, -0.5, d)  # At the free edge there is no fold of skin.
    out = out + 0.42 * line(d - 1.1, 1.1) * (d > 0) * (1 - free) + 0.42 * line(d - 1.1, 1.1) * (d <= 0)
    out = out - 0.38 * line(d, 0.40) * (1 - free)
    plate = step(0.20, -0.20, d)
    out = out + plate * (0.10 + 0.75 * way ** 2) - 0.45 * step(0.0, 0.5, d) * line(d - 0.5, 1.0) * free
    return out


def finger_coat(f, c, a, l):
    lengths, r = sizes(f)
    at = np.interp(c, np.concatenate([[0], np.cumsum(lengths)]), r)
    up = step(-0.45, 0.30, l / at)  # 0 on the palm side, 1 on the back and the sides.
    t = past_hem(f, c, a, l)
    k = NAMES.index(f)
    wave = np.sin(a * 0.35 + k * 1.3) * 0.16
    cloth = 0.10 + 0.35 * up
    # The turned hem: two layers, with a soft edge towards the finger.
    cloth = cloth + (0.20 + 0.60 * up) * step(-HEM_WIDE - 0.5, -HEM_WIDE + 0.5, t) * (1 - 0.5 * line(t, 0.7))
    # Cloth piles up on the back of the middle joint and is pressed together inside it.
    joint = c - lengths[0]
    bow = a * a * 0.020 * np.tanh(joint / 2)
    piled = fold((joint - bow) / 4.6 + wave + 0.5) * line(joint, 7.5)
    side = fold((joint + (l - 2) * 0.55) / 5.6 + 0.3) * line(joint + 1, 6.0) * step(0.9, 0.3, np.abs(l) / at)
    cloth = cloth + 0.85 * piled * step(0.45, 0.9, up) + 0.55 * side * step(0.2, 0.7, up)
    cloth = cloth - 0.45 * line(joint - 0.3 + 0.014 * a * a, 1.0) * (1 - up) - 0.3 * line(joint - 4.0 + 0.014 * a * a, 0.9) * (1 - up)
    # A few slack folds along the first bone, where the finger grows out of the hand.
    slack = fold((c * 0.8 + l * 0.5 + np.abs(a) * 0.4) / 6.5 + k * 0.37)
    cloth = cloth + 0.40 * slack * line(c - 21, 7) * step(0.3, 0.8, up) * step(3, 7, np.abs(a))
    skin = bare(f, c, a, l, up) - 0.45 * line(t - 0.5, 0.55)
    return cloth + (skin - cloth) * step(-0.12, 0.30, t)


# --- Hand ---

def hand_coat(p):
    """Tendons, knuckles and the folds of the glove between wrist and fingers."""
    x, y, z = p.T
    up = step(-3, 6, z)
    out = 0.10 + 0.25 * up
    # The tendons fan out from the wrist to the knuckles.
    for f, start, high in zip(H.FINGERS, (-5, -1, 3.5, 8), (0.85, 1.05, 0.95, 0.7)):
        base = H.SHAPE[f][0]
        share = np.clip((y - 8) / (base[1] - 8), 0, 1)
        d = x - (start + (base[0] - start) * share)
        out = out + high * (line(d, 2.6 + 1.2 * share) - 0.35 * line(np.abs(d) - 6.5, 3.0)) * up * step(8, 32, y) * step(base[1] + 2, base[1] - 12, y)
    m = REST["thumb_1"]
    q = (p - m[:3, 3]) @ m[:3, :3]
    out = out + 0.8 * line(q[:, 0] + 1, 3.0) * step(0, 6, q[:, 2]) * step(-12, 4, q[:, 1]) * step(46, 34, q[:, 1])
    # Cloth on the back: pulled from the thumb's crotch and the strap across to
    # the knuckles. Two rows of folds run into each other, and fade in and out.
    bent = (cloud(p, (30, 30, 40)) - 0.5) * 2
    one = fold((y * 0.80 + x * 0.50) / 13.5 + bent * 0.75)
    two = fold((y * 0.95 - x * 0.42) / 17.0 - bent * 0.65 + 0.4)
    there = step(0.40, 0.66, cloud(p + (50, 0, 0), (26, 22, 40)))
    out = out + (2.0 * both(one, two) - 0.6) * there * up * step(70, 54, y) * step(4, 14, y)
    # Around the base of the thumb the glove is pressed together.
    far = np.hypot(q[:, 0] - 6, q[:, 1] - 46)
    rays = fold(np.arctan2(q[:, 0] - 6, q[:, 1] - 46) * 2.9 + bent * 0.3)
    out = out + 1.1 * rays * line(far - 15, 8) * step(-3, 4, q[:, 2]) * step(-30, -20, x - y * 0.1 - 6)
    # Gathered by the strap. Every second fold runs on further up the hand.
    turn = np.arctan2(z, x)
    wander = 0.5 * np.sin(turn * 3 + 1) + bent * 0.35
    long, short = fold(turn * 1.91 * 1.5 + wander + y * 0.006), fold(turn * 1.91 * 3 + wander * 2 + 0.25)
    out = out + (1.5 * long * step(30, -2, y) + 0.6 * short * line(y - 1, 8)) * step(-7, -2, y)
    # The plain hand has a step where the wrist ends, which cloth bridges.
    out = out + up * (3.4 * step(3, 14, y) * step(54, 16, y) - 0.9 * line(y - 4, 5)) + 1.4 * (1 - up) * line(y - 12, 4.5)
    # The palm: the pads swell a little and the lines lie between them.
    palm = step(-2, -7, z)
    life = np.hypot((x + 30) / 0.92, y - 30) - 37 + bent * 1.4
    heart = y - 66 + 0.10 * x + 0.004 * x * x + bent * 1.5
    head = y - 57 - 0.35 * x + bent * 1.5
    for path, deep in ((life, 0.55), (heart, 0.45), (head, 0.40)):
        out = out - deep * line(path, 1.3) * palm * step(-34, -26, x) * step(6, 16, y)
        out = out + 0.18 * line(np.abs(path) - 4, 2.5) * palm * step(6, 16, y)
    return out


def coat(p):
    """For points near the surface of the resting hand."""
    out = hand_coat(p)
    near = np.stack([H.finger(p, f, REST, False) for f in NAMES], 1)
    least = near.min(1)
    share = np.exp(-(near - least[:, None]) / 0.6)
    share /= share.sum(1, keepdims=True)
    for k, f in enumerate(NAMES):
        here = np.flatnonzero((share[:, k] > 0.01) & (near[:, k] < 12))
        if not len(here):
            continue
        c, a, l = H.finger_place(p[here], f, REST)
        on = step(30, 44, c) if f == "thumb" else step(5, 17, c)
        out[here] += (finger_coat(f, c, a, l) - out[here]) * on * share[here, k]
    return out
