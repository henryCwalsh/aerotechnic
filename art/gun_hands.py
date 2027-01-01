"""How the hands hold the two pistols, the left one of the pair of machine pistols
and what goes into a pistol. Everything else is held like the rifle or the sniper
rifle, see art/grips.py.

    blender -b --factory-startup -P art/gun_hands.py

Only writes models/arm_poses. The arms themselves stay as art/arms.py made them.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import numpy as np
from mathutils import Matrix
from mathutils.bvhtree import BVHTree

import grips as G
import hand as H
from arms import weapon_parts, write_pose
from common import reset

# Bottom of the trigger guard, in millimetres. The first finger lies right below it.
GUARD = -37.0
# The golden bullet, see bullet() in art/golden_gun.py.
BULLET_RADIUS = 5.3
BULLET_LENGTH = 33.0


class OtherHand:
    """The right hand as the mirrored left one meets it."""

    def __init__(self, m, pose):
        self.back = np.linalg.inv(m)
        self.cones = [c[1:] for c in H.segments(H.bones(pose))]

    def distance(self, p):
        q = (self.back @ np.array([-p[0], p[1], p[2], 1.0]))[:3][None]
        return float(min(H.palm(q)[0], *(H.cone(q, *c)[0] for c in self.cones)))


def support(gun, other):
    """The other hand of a two-handed pistol grip: its fingers lie over those of the
    right hand, its palm fills the free side, and the thumb points forward."""
    both = G.Both(gun, other)
    axis = np.array([0, 40.0, 104.0])
    up = axis / np.linalg.norm(axis)
    straight = (G.THUMB_LIMITS[0], np.array([45, 45, 50, 30, 32]))
    best = None
    for around in (30, 42, 54):
        a = math.radians(around)
        for along in (62, 72):
            low, high = -30.0, 40.0
            for _ in range(7):
                mid = (low + high) / 2
                at = np.array([0, -20, -52]) + up * mid
                m = G.press_palm(both, G.place(axis, (-math.cos(a), -math.sin(a), 0), at, 14, 44, along), 1.4)
                knuckle = m[:3, :3] @ np.array(H.SHAPE["index"][0]) + m[:3, 3]
                low, high = (mid, high) if knuckle[2] < GUARD - 13 else (low, mid)
            pose = H.rest_pose()
            left = sum(G.fit(both, m, pose, f, splay, seeds=((45, 55, 30), (65, 40, 20)))
                       for f, splay in zip(H.FINGERS, (1, 0, -1.5, -4)))
            thumb = G.reach(both, m, pose, "thumb", (17, 48, 10), (-1, 0, 0), (0, 0, 0, 8, 10),
                            (14, 14, 14, 8, 8), straight, rounds=600)
            print("TRY", around, along, round(float(left), 1), round(float(thumb), 1))
            if best is None or left + thumb * 0.25 < best[0]:
                best = (left + thumb * 0.25, m, pose, around, along)
    print("FIT", [round(float(v), 1) for v in (best[0], *best[3:])])
    return best[1], best[2], both


def magazine(solid, forearm):
    """Around the lower end of a pistol's magazine."""
    best = None
    lean = np.array([0, 0.36, 0.93])
    foot = np.array([0, -47.0, -112.0])
    for along in (60, 68, 76, 84):
        m = G.press_palm(solid, G.aim(lean, forearm, foot + lean * 30, 24, along, slants=(0, 30)), 1.4)
        pose = H.rest_pose()
        left = sum(G.fit(solid, m, pose, f, splay, seeds=((40, 65, 40), (60, 70, 30)))
                   for f, splay in zip(H.FINGERS, (2, 0.5, -1.5, -4)))
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(v), 1) for v in (best[0], best[3])])
    _, m, pose, _ = best
    side = -m[:3, 2]
    guess = foot + lean * 58 + side * 12 - m[:3, 1] * 9
    G.close_thumb(solid, m, pose, [(guess, -side), (foot + lean * 60 + np.array([4, -17, 0]), (0, 1, 0))] + G.over_fingers(m, pose))
    return m, pose


def cylinder(radius, length):
    shape = bmesh.new()
    bmesh.ops.create_cone(shape, cap_ends=True, segments=40, radius1=radius, radius2=radius, depth=length,
                          matrix=Matrix.Rotation(math.pi / 2, 4, "X"))
    shape.normal_update()
    solid = G.Weapon([], False)
    solid.tree = BVHTree.FromBMesh(shape)
    shape.free()
    return solid


def main():
    reset()
    rest = H.bones(H.rest_pose())
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ()

    def write(name, side, m, pose, solid, more=None):
        write_pose(name, side, m, rest, H.bones(pose), {"loose": G.looser(solid, m, pose), **(more or {})})

    if not only or "hold" in only:
        rifle = weapon_parts("rifle")
        m, pose, solids = G.solve("rifle", "right", rifle)
        squeeze = G.variations("rifle", "right", m, pose, solids, rifle)
        write("uzi", "left", m, pose, solids[0], {"squeeze": squeeze["squeeze"]})
        parts = [o for o in weapon_parts("deagle") if o.name.split(".")[0] != "Magazine"]
        gun = G.Weapon(parts, True)
        sm, spose, both = support(gun, OtherHand(m, pose))
        write("pistol", "left", sm, spose, both)
    if not only or "load" in only:
        solid = G.Weapon([o for o in weapon_parts("deagle") if o.name.split(".")[0] == "Magazine"], True)
        write("pistol_magazine", "left", *magazine(solid, G.forearm_direction("rifle", "left", (0, -40, -90))), solid)
        round_ = cylinder(BULLET_RADIUS, BULLET_LENGTH)
        write("bullet", "left", *G.pinch(round_, G.forearm_direction("rifle", "left", (0, -20, 20)), BULLET_RADIUS), round_)


main()
