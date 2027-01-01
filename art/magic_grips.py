"""How the hands hold the grimoire, the shuriken and the bola, and what the free
hand of whoever casts does. Writes only models/arm_poses/*.tres, not the arms.

    blender -b --factory-startup -P art/magic_grips.py

Run it again after changing the shape of one of the three.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector

import arms
import grips as G
import hand as H
from common import ROOT, reset

# The covers of the open book lean up this far, see models/grimoire.gd.
LEAN = math.radians(9.0)
# The star is pinched this far from its middle, on the blade that points back.
STAR_AT = 29.0
STAR_THICK = 2.2
KNOT_RADIUS = 14.5


def objects_of(name):
    with bpy.data.libraries.load(os.path.join(ROOT, "art", name + ".blend")) as (source, wanted):
        wanted.objects = source.objects
    return [o for o in wanted.objects if o.type == "MESH"]


def frame(a, b):
    """Right-handed axes: a, b made square to it, and the third."""
    a = np.asarray(a, float) / np.linalg.norm(a)
    b = np.asarray(b, float)
    b = b - a * b.dot(a)
    b /= np.linalg.norm(b)
    return np.stack([a, b, np.cross(a, b)], 1)


def pinching(pose, fingers):
    """Between the pads of these fingers: the middle, the way they look, and the
    way the tips point."""
    b = H.bones(pose)
    pads, out, along = [], [], []
    for f in fingers:
        tip = b[f + "_3"]
        pads.append((tip @ np.array([0, H.SHAPE[f][1][2] * 0.5, -H.SHAPE[f][2][3], 1]))[:3])
        out.append(-tip[:3, 2])
        along.append(tip[:3, 1])
    return sum(pads) / len(pads), sum(out), sum(along)


def pinch(solid, pose, center, toward, tips, half, share=0.6):
    """Puts the pads of the first two fingers on one side of something this thick
    and the thumb on the other. How far they all bend for that is found together.
    toward is the way the pads look, and share how far it then goes to the thumb
    if that lands beside it."""
    start = dict(pose)
    low, high = G.THUMB_LIMITS

    def place(x):
        for f in ("index", "middle"):
            splay, one, two, three = start[f]
            pose[f] = (splay, one + x[0], two + x[1], three + x[1] * 0.5)
        pose["thumb"] = tuple(x[2:])
        middle, out, along = pinching(pose, ("index", "middle"))
        m = np.eye(4)
        there = frame(toward, tips)
        m[:3, :3] = there @ frame(out, along).T
        m[:3, 3] = np.asarray(center, float) - there[:, 0] * (half - 0.6) - m[:3, :3] @ middle
        return m, there[:, 0]

    def cost(x):
        m, way = place(x)
        b = H.bones(pose)
        tip = m @ b["thumb_3"]
        pad = (tip @ np.array([0, H.THUMB_LENGTHS[2] * 0.55, -H.THUMB_RADII[3], 1]))[:3]
        off = pad - (np.asarray(center) + way * half)
        deep = off.dot(way)
        aside = np.linalg.norm(off - way * deep)
        total = deep ** 2 * 1.5 + max(0, aside - 4) ** 2 * 0.5 + (1 + -tip[:3, 2].dot(way)) * 30
        over = np.maximum(0, x[2:] - high) + np.maximum(0, low - x[2:])
        bends = np.array([start["index"][1] + x[0] - 75, start["index"][2] + x[1] - 80, 5 - start["index"][1] - x[0], 5 - start["index"][2] - x[1]])
        total += (over ** 2).sum() * 5 + (np.maximum(0, bends) ** 2).sum() * 2 + (x[2:] ** 2).sum() * 0.002
        own = G.others(b, m, "thumb")
        for name in ("thumb_2", "thumb_3", "index_2", "index_3", "middle_2", "middle_3"):
            points, radii = G._samples(b, m, name, 4)
            for p, r in zip(points, radii):
                total += max(0, r - solid.distance(p) - 0.9) ** 2 * 6
            if name.startswith("thumb"):
                for c in own:
                    total += (np.maximum(0, -0.6 - (H.cone(points, *c) - radii)) ** 2).sum() * 4
        return total

    best = None
    for thumb in ((0, 0, 0, 20, 20), (20, 0, 0, 15, 20), (0, 25, 20, 15, 20), (-20, -20, -10, 10, 10)):
        found = G.search(cost, (0, 0, *thumb), (12, 12, 14, 14, 14, 10, 10), 1500)
        if best is None or found[1] < best[1]:
            best = found
    m, way = place(best[0])
    tip = m @ H.bones(pose)["thumb_3"]
    off = (tip @ np.array([0, H.THUMB_LENGTHS[2] * 0.55, -H.THUMB_RADII[3], 1]))[:3] - (np.asarray(center) + way * half)
    print("OFF", [round(float(v), 1) for v in off], "along", round(float(off.dot(way)), 1))
    m[:3, 3] -= (off - way * off.dot(way)) * share + way * max(0.0, off.dot(way)) * 0.5
    print("PINCH", round(float(best[1]), 1), [round(float(a)) for a in best[0]])
    return m, pose


def star():
    """Like a card: flat between the thumb and the first two fingers, with most of
    it ahead of the fingertips. The others are curled up out of its way."""
    solid = G.Weapon(objects_of("shuriken"), False)
    pose = {**H.rest_pose(), "index": (4, 38, 38, 16), "middle": (-1, 42, 42, 18), "ring": (-4, 62, 74, 40), "little": (-9, 68, 76, 42)}
    m, pose = pinch(solid, pose, (0, -STAR_AT, 0), (0, 0, -1), (0, 1, 0), STAR_THICK, 1.35)
    return m, pose, solid


def bola():
    """The knot between the thumb and two fingertips, from the side, so the cords
    hang free in front of the other fingers."""
    knot = [o for o in objects_of("bola") if o.name.startswith("Knot")]
    solid = G.Weapon(knot, False)
    pose = {**H.rest_pose(), "index": (6, 40, 40, 20), "middle": (0, 42, 42, 22), "ring": (-4, 74, 78, 42), "little": (-8, 78, 80, 44)}
    m, pose = pinch(solid, pose, (0, 0, 1.5), (-1, 0, 0), (0, 1, 0.1), KNOT_RADIUS)
    return m, pose, solid


def lay(solid, m, pose, name, splay):
    """A nearly straight finger, resting on its tip."""
    def cost(x):
        pose[name] = (splay, x[0], x[1], x[1] * 0.6)
        b = H.bones(pose)
        gaps = [G.clearance(solid, b, m, f"{name}_{i}") + 0.8 for i in (1, 2, 3)]
        return sum(g ** 2 * (14 if g < 0 else w) for g, w in zip(gaps, (0.05, 0.2, 1.0))) + max(0, -x[1]) ** 2 * 2 + (x[1] - 10) ** 2 * 0.05
    (one, two), left = G.search(cost, (8, 10), (4, 4), 400)
    pose[name] = (splay, one, two, two * 0.6)
    return left


def book():
    """Carried by the left hand like a tray: the spine in the palm, the fingers
    spread under the right cover and the thumb under the left one. Solved as a
    right hand under the mirrored book."""
    parts = []
    for o in objects_of("grimoire"):
        name = o.name.split(".")[0]
        if name == "Spine":
            parts.append(o)
        elif name in ("CoverLeft", "CoverRight"):
            side = 1 if name == "CoverRight" else -1
            o.data.transform(Matrix.Translation(o.location) @ Matrix.Rotation(-side * LEAN, 4, "Y"))
            parts.append(o)
    solid = G.Weapon(parts, True)
    a = math.radians(38)
    m = np.eye(4)
    m[:3, :3] = np.stack([(-math.cos(a), -math.sin(a), 0), (-math.sin(a), math.cos(a), 0), (0, 0, -1)], 1)
    m[:3, 3] = m[:3, :3] @ np.array([-2.0, -78.0, 0]) + (0, 0, -60)
    m = G.press_palm(solid, m, 1.4)
    pose = H.rest_pose()
    for f, splay in zip(H.FINGERS, (13, 4, -7, -19)):
        print("FIT", f, round(float(lay(solid, m, pose, f, splay)), 1))
    b = H.bones(pose)
    way = m[:3, :3] @ b["thumb_2"][:3, 1]
    from_ = (m @ b["thumb_2"])[:3, 3]
    spot = from_ + way * 45
    hit = solid.tree.ray_cast(Vector((spot[0], spot[1], -80)), Vector((0, 0, 1)))[0]
    if hit is not None:
        spot[2] = hit.z
    print("THUMB", round(float(G.reach(solid, m, pose, "thumb", spot, (0, 0, 1), (0, 0, 0, 10, 10), (14, 14, 14, 8, 8), G.THUMB_LIMITS)), 1))
    return m, pose, solid


# Bends of a hand that holds nothing but fire: a cup of fingers below the flame,
# and the same hand thrown open at the end of a cast.
CUPPED = {"index": (10, 30, 30, 18), "middle": (2, 36, 34, 20), "ring": (-6, 44, 38, 22), "little": (-15, 50, 40, 24), "thumb": (8, -6, 4, 16, 18)}
THROWN = {"index": (13, -6, 12, 8), "middle": (3, -2, 12, 8), "ring": (-8, 4, 16, 10), "little": (-20, 8, 20, 12), "thumb": (-6, 6, -6, 4, 8)}


def main():
    reset()
    rest = H.bones(H.rest_pose())
    for name, side, made in (("star", "right", star), ("bola", "right", bola), ("book", "left", book)):
        m, pose, solid = made()
        arms.write_pose(name, side, m, rest, H.bones(pose), {"loose": G.looser(solid, m, pose)})
        print("WROTE", name, {f: [round(float(a)) for a in pose[f]] for f in pose})
    for name, pose in (("fire", CUPPED), ("cast", THROWN)):
        pose = {**H.rest_pose(), **pose}
        arms.write_pose(name, "right", np.eye(4), rest, H.bones(pose), {"loose": G.looser(G.Nothing(), np.eye(4), pose)})


if __name__ == "__main__":
    main()
