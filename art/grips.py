"""Closes the hand onto a weapon until every finger touches its real surface."""
import math

import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import hand as H


class Weapon:
    """Surface of a weapon in millimetres. mirror flips it for the left hand."""

    def __init__(self, objects, mirror, wrap=None):
        """wrap = (min, max) corners in mm: use a tight skin around what is in there,
        so fingertips lie across openings instead of sinking into them."""
        s = -1.0 if mirror else 1.0
        verts, faces = [], []
        for obj in objects:
            base = len(verts)
            verts += [Vector((v.co.x * 1000 * s, v.co.y * 1000, v.co.z * 1000)) for v in obj.data.vertices]
            for f in obj.data.polygons:
                ids = [base + i for i in f.vertices]
                faces.append(ids[::-1] if mirror else ids)
        if wrap:
            shape = bmesh.new()
            for v in verts:
                if all(low <= c <= high for low, c, high in zip(wrap[0], v, wrap[1])):
                    shape.verts.new(v)
            bmesh.ops.convex_hull(shape, input=shape.verts)
            shape.normal_update()
            self.tree = BVHTree.FromBMesh(shape)
            shape.free()
            return
        self.tree = BVHTree.FromPolygons(verts, faces)

    def inside(self, p):
        """Counts surfaces on the way out, so overlapping parts work too."""
        way = Vector((0.983, 0.137, 0.119)).normalized()
        start, total = Vector(p), 0
        for _ in range(40):
            hit, normal, _, _ = self.tree.ray_cast(start, way)
            if hit is None:
                return total > 0
            total += 1 if normal.dot(way) > 0 else -1
            start = hit + way * 0.002
        return total > 0

    def distance(self, p):
        found = self.tree.find_nearest(Vector(p))
        return -found[3] if self.inside(p) else found[3]


def place(axis, toward, center, slant, depth, along=68.0, across=2.0):
    """Hand matrix in weapon space. axis runs to the thumb side of the grip,
    toward points from the palm into the grip."""
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    n = np.asarray(toward, float)
    n = n - a * n.dot(a)
    n /= np.linalg.norm(n)
    s = math.radians(slant)
    ha = np.array([-math.cos(s), math.sin(s), 0])
    hn = np.array([0, 0, -1.0])
    here = np.stack([ha, hn, np.cross(ha, hn)], 1)
    there = np.stack([a, n, np.cross(a, n)], 1)
    m = np.eye(4)
    m[:3, :3] = there @ here.T
    m[:3, 3] = np.asarray(center, float) - m[:3, :3] @ np.array([across, along, -depth])
    return m


PALM_POINTS = None


def palm_points():
    """Points on the palm side of the resting hand."""
    global PALM_POINTS
    if PALM_POINTS is None:
        pts = []
        for x in np.arange(-22, 30, 6.0):
            for y in np.arange(22, 88, 7.0):
                z = np.linspace(-40, 0, 81)
                d = H.palm(np.column_stack([np.full(81, x), np.full(81, y), z]))
                k = np.argmax(d < 0)
                if d[k] < 0:
                    pts.append((x, y, z[k]))
        PALM_POINTS = np.array(pts)
    return PALM_POINTS


def press_palm(weapon, m, press):
    """Moves the hand along the palm direction until it presses in this deep."""
    way = -m[:3, 2]
    pts = palm_points() @ m[:3, :3].T + m[:3, 3]
    clear = lambda s: min(weapon.distance(p + way * s) for p in pts)
    low, high = -30.0, 45.0
    for _ in range(18):
        mid = (low + high) / 2
        low, high = (mid, high) if clear(mid) > -press else (low, mid)
    out = m.copy()
    out[:3, 3] += way * low
    return out


def _samples(b, m, name, count=5):
    f, i = name.split("_")
    lengths, r = (H.THUMB_LENGTHS, H.THUMB_RADII) if f == "thumb" else H.SHAPE[f][1:]
    i = int(i) - 1
    length = lengths[i] - (r[3] * 0.55 if i == 2 else 0)
    world = m @ b[name]
    t = np.linspace(0.12 if i else 0.3, 1, count)
    pts = (world[:3, :3] @ np.column_stack([0 * t, t * length, 0 * t]).T).T + world[:3, 3]
    return pts, r[i] + (r[i + 1] - r[i]) * t


def clearance(weapon, b, m, name):
    pts, r = _samples(b, m, name)
    return min(weapon.distance(p) - q for p, q in zip(pts, r))


def aim(axis, forearm, center, depth, along, across=2.0, slants=(10, 38)):
    """Like place, but turned so the forearm runs towards the elbow."""
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    f = np.asarray(forearm, float) / np.linalg.norm(forearm)
    slant = np.clip(math.degrees(math.asin(-f.dot(a))), *slants)
    return place(a, np.cross(f, a), center, slant, depth, along, across)


def fit(weapon, m, pose, name, splay, press=0.8, seeds=((70, 70, 45), (50, 80, 50), (80, 45, 35))):
    """Lays all three bones of a finger onto the surface. Returns what is left open."""
    inv = np.linalg.inv(m)

    def cost(x):
        pose[name] = (splay, *x)
        b = H.bones(pose)
        total = 0.0
        for i, top in enumerate((95, 108, 75)):
            pts, r = _samples(b, m, f"{name}_{i + 1}", 6)
            gap = min(weapon.distance(p) - q for p, q in zip(pts, r)) + press
            total += (gap ** 2 * 14 if gap < 0 else gap ** 2 * (0.5, 1.0, 1.4)[i])
            total += (max(0, x[i] - top) ** 2 + max(0, -x[i]) ** 2) * 2
            if i == 2:
                local = pts @ inv[:3, :3].T + inv[:3, 3]
                total += max(0, -1.0 - (H.palm(local) - r).min()) ** 2 * 8
        return total + max(0, x[2] - x[1] - 5) ** 2 * 0.3

    best = min((search(cost, seed, (12, 12, 10), 220) for seed in seeds), key=lambda r: r[1])
    pose[name] = (splay, *best[0])
    return best[1]


def search(cost, start, spread, rounds=1500, seed=4):
    """Small random search. Good enough for five joint angles."""
    rng = np.random.default_rng(seed)
    best = np.array(start, float)
    value = cost(best)
    size = np.array(spread, float)
    since = 0
    for _ in range(rounds):
        trial = best + rng.normal(size=len(best)) * size
        v = cost(trial)
        if v < value:
            best, value, since = trial, v, 0
            size *= 1.08
        else:
            since += 1
            if since > 25:
                size *= 0.8
                since = 0
    return best, value


def others(b, m, skip):
    """Bones of the other fingers in weapon space, as cones to stay out of."""
    out = []
    for name, start, end, ra, rb in H.segments(b):
        if not name.startswith(skip):
            out.append((m[:3, :3] @ start + m[:3, 3], m[:3, :3] @ end + m[:3, 3], ra, rb))
    return out


def reach(weapon, m, pose, name, target, facing, start, spread, limits, press=0.7, rest_pull=0.004, rounds=1500):
    """Bends one finger so its tip pad lands on a point, without passing through anything."""
    fixed = others(H.bones(pose), m, name)
    target, facing = np.asarray(target, float), np.asarray(facing, float)
    first = np.array(start, float)

    def cost(x):
        x = np.asarray(x)
        over = np.maximum(0, x - limits[1]) + np.maximum(0, limits[0] - x)
        pose[name] = tuple(x)
        b = H.bones(pose)
        tip = m @ b[f"{name}_3"]
        r = H.THUMB_RADII if name == "thumb" else H.SHAPE[name][2]
        length = (H.THUMB_LENGTHS if name == "thumb" else H.SHAPE[name][1])[2]
        pad = (tip @ np.array([0, length * 0.55, -r[3], 1]))[:3]
        total = ((pad - target) ** 2).sum() * 0.6 + (over ** 2).sum() * 5 + ((x - first) ** 2).sum() * rest_pull
        total += (1 + tip[:3, 2].dot(facing)) * 25  # The pad should face the surface.
        for i in range(3):
            pts, rr = _samples(b, m, f"{name}_{i + 1}", 4)
            for p, q in zip(pts, rr):
                deep = -press - (weapon.distance(p) - q)
                if deep > 0:
                    total += deep ** 2 * 6
            if i:
                for c in fixed:
                    deep = -0.6 - (H.cone(pts, *c) - rr)
                    total += (np.maximum(0, deep) ** 2).sum() * 4
        return total

    best, value = search(cost, start, spread, rounds)
    pose[name] = tuple(best)
    return value


# --- The grips. All are solved as a right hand. ---

def katana(weapon, low, high, forearm, slants=(10, 38)):
    """One hand on the handle. The handle bends, so its middle is looked up."""
    zs = [-260, -199, -139, -99, -60, -19]
    ys = [-14.0, -9.25, -5.3, -3.2, -1.55, -0.25]
    mid = (low + high) / 2
    middle = lambda z: float(np.interp(z, zs, ys))
    axis = np.array([0, middle(mid + 30) - middle(mid - 30), 60.0])
    best = None
    for along in (66, 74, 82):
        m = press_palm(weapon, aim(axis, forearm, (0, middle(mid), mid), 29, along, slants=slants), 1.6)
        pose = H.rest_pose()
        left = sum(fit(weapon, m, pose, f, splay) for f, splay in zip(H.FINGERS, (2, 0.5, -1.5, -4)))
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(best[0]), 1), best[3]])
    _, m, pose, _ = best
    # The thumb wraps the other way and rests on top of the middle finger's tip.
    side = -m[:3, 2]
    back = m[:3, 1] * -1
    top = mid + 24
    guess = np.array([0, middle(top), top]) + side * 15 + back * 7
    reach(weapon, m, pose, "thumb", guess, -side, (0, 0, 0, 20, 25), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose


THUMB_LIMITS = (np.array([-45, -45, -50, -5, -5]), np.array([45, 45, 50, 60, 75]))


def rifle_grip(weapon, forearm):
    axis = np.array([0, 40.0, 104.0])
    best = None
    for along in (52, 60, 68, 76):
        m = press_palm(weapon, aim(axis, forearm, (0, -36, -58), 34, along, 7, (4, 30)), 1.6)
        pose = H.rest_pose()
        left = sum(fit(weapon, m, pose, f, splay) for f, splay in zip(H.FINGERS[1:], (0.5, -1.5, -4)))
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(best[0]), 1), best[3]])
    _, m, pose, _ = best
    reach(weapon, m, pose, "index", (1.0, 44.0, -9.0), (0, -1, 0), (6, 30, 45, 20), (6, 12, 14, 10),
          (np.array([-8, -10, 0, 0]), np.array([18, 80, 100, 60])), press=0.4)
    reach(weapon, m, pose, "thumb", (-16, -6, -10), (1, 0, 0), (0, 0, 0, 15, 15), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose


def rifle_support(weapon):
    """Palm under the handguard, fingers up one side and the thumb along the other."""
    best = None
    straight = (THUMB_LIMITS[0], np.array([45, 45, 50, 32, 35]))
    for tilt in (0.2, 0.35, 0.5):
        for along in (58, 68):
            m = press_palm(weapon, place((0, 1.0, 0), (-tilt, 0, 1.0), (0, 322, 66), 38, 40, along, 0), 1.6)
            pose = H.rest_pose()
            left = sum(fit(weapon, m, pose, f, splay, seeds=((50, 40, 25), (30, 60, 30)))
                       for f, splay in zip(H.FINGERS, (3, 1, -1.5, -4)))
            thumb = reach(weapon, m, pose, "thumb", (27, 365, 62), (-1, 0, 0), (0, 0, 0, 10, 12),
                          (14, 14, 14, 10, 10), straight, rounds=600)
            if best is None or left + thumb * 0.2 < best[0]:
                best = (left + thumb * 0.2, m, pose, tilt, along, left, thumb)
    print("FIT", [round(float(v), 2) for v in best[3:]])
    return best[1], best[2]


def fore_end(weapon):
    """Like rifle_support, for the sniper rifle's broad flat fore-end."""
    best = None
    straight = (THUMB_LIMITS[0], np.array([45, 45, 50, 32, 35]))
    for tilt in (0.2, 0.35, 0.5):
        for along in (58, 68):
            m = press_palm(weapon, place((0, 1.0, 0), (-tilt, 0, 1.0), (0, 326, 54), 38, 40, along, 0), 1.6)
            pose = H.rest_pose()
            left = sum(fit(weapon, m, pose, f, splay, seeds=((50, 40, 25), (30, 60, 30)))
                       for f, splay in zip(H.FINGERS, (3, 1, -1.5, -4)))
            thumb = reach(weapon, m, pose, "thumb", (29, 368, 56), (-1, 0, 0), (0, 0, 0, 10, 12),
                          (14, 14, 14, 10, 10), straight, rounds=600)
            if best is None or left + thumb * 0.2 < best[0]:
                best = (left + thumb * 0.2, m, pose, tilt, along, left, thumb)
    print("FIT", [round(float(v), 2) for v in best[3:]])
    return best[1], best[2]


# KNOB in art/sniper.py, in millimetres, and how thick the closed fingers are around it.
KNOB = np.array([56.0, -6.0, 50.0])
KNOB_RADIUS = 10.5


def bolt_knob(forearm):
    """Right hand around the bolt knob: index and middle finger hook in front of
    it, the thumb closes over them. The knob is short, so the fingers close on a
    round stick with the knob at its upper end."""
    axis = np.array([0.0, 40.0, 104.0])
    axis /= np.linalg.norm(axis)
    center = KNOB - axis * 20
    shape = bmesh.new()
    turn = Vector((0, 0, 1)).rotation_difference(Vector(axis)).to_matrix().to_4x4()
    bmesh.ops.create_cone(shape, cap_ends=True, segments=40, radius1=KNOB_RADIUS, radius2=KNOB_RADIUS,
                          depth=170, matrix=Matrix.Translation(Vector(center)) @ turn)
    shape.normal_update()
    stick = Weapon([], False)
    stick.tree = BVHTree.FromBMesh(shape)
    shape.free()
    best = None
    for along in (66, 74, 82):
        m = press_palm(stick, aim(axis, forearm, center, 24, along, slants=(4, 30)), 1.2)
        pose = H.rest_pose()
        left = sum(fit(stick, m, pose, f, splay) for f, splay in zip(H.FINGERS, (2, 0.5, -1.5, -4)))
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(best[0]), 1), best[3]])
    _, m, pose, _ = best
    side = -m[:3, 2]
    guess = center + axis * 24 + side * 15 - m[:3, 1] * 7
    reach(stick, m, pose, "thumb", guess, -side, (0, 0, 0, 20, 25), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose, [stick]


# How far the pen and the knife lean out of the fist: the forearm meets a held
# handle at a slant. player/view/pen_view.gd has the same number.
PEN_SLANT = 32.0


def pen_grip(weapon, middle, width, thumb_up=0.0):
    """A relaxed fist around something thin and straight that stands up out of it.
    The knuckles point to +Y. The thumb lies on top of the fingers, or its pad
    presses on the near side this far above the middle of the fist."""
    s = math.radians(PEN_SLANT)
    forearm = (0, -math.cos(s), -math.sin(s))
    best = None
    for along in (58, 64, 70, 76):
        m = press_palm(weapon, aim((0, 0, 1), forearm, (0, 0, middle), width / 2 + 16, along, slants=(0, 60)), 1.4)
        pose = H.rest_pose()
        left = sum(fit(weapon, m, pose, f, splay) for f, splay in zip(H.FINGERS, (2, 0.5, -1.5, -4)))
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(best[0]), 1), best[3]])
    _, m, pose, _ = best
    side = -m[:3, 2]
    guess = np.array([0, 0, middle + 26]) + side * (width / 2 + 2) + m[:3, 1] * -5
    facing = -side
    if thumb_up:
        out = side * 0.75 - m[:3, 1] * (1, 1, 0) * 0.66
        out /= np.linalg.norm(out)
        guess, facing = np.array([0, 0, middle + thumb_up]) + out * width / 2, -out
    best = None
    for start in ((0, 0, 0, 20, 25), (0, 0, 0, 10, 10), (20, 0, 0, 10, 15), (-20, 0, 0, 10, 15), (0, 20, 20, 15, 15), (0, -20, -20, 15, 15)):
        left = reach(weapon, m, pose, "thumb", guess, facing, start, (14, 14, 14, 10, 10), THUMB_LIMITS, rounds=700)
        if best is None or left < best[0]:
            best = (left, pose["thumb"])
    left, pose["thumb"] = best
    print("THUMB", round(float(left), 1), {k: [round(float(a)) for a in v] for k, v in pose.items()})
    return m, pose


# --- Where the forearms come from ---

def _view(weapon):
    """Weapon in millimetres to the game camera, matching player.tscn."""
    turn = lambda degrees, axis: Matrix.Rotation(math.radians(degrees), 4, axis)
    view = Matrix.Translation((0.24, -0.22, -0.45))
    if weapon == "katana":
        view = view @ turn(-35, "X") @ turn(12, "Z") @ Matrix.Translation((0, 0.08, 0)) @ turn(-48, "Y")
    return view @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1))) @ Matrix.Scale(0.001, 4)


# Same as in arm_view.gd.
ELBOWS = {"right": (0.30, -0.52, 0.02), "left": (-0.20, -0.55, -0.02)}


def forearm_direction(weapon, side, near):
    way = _view(weapon).inverted() @ Vector(ELBOWS[side]) - Vector(near)
    way = np.array(way.normalized())
    return way * (-1, 1, 1) if side == "left" else way


def solve(name, side, objects):
    """Hand matrix and finger angles, and the surfaces the glove must stay out of."""
    left = side == "left"
    if name == "sniper" and not left:  # Its pistol grip is the rifle's.
        return bolt_knob(forearm_direction(name, side, KNOB))
    if name == "pen":
        solid = Weapon(objects, False)
        return *pen_grip(solid, 0.0, 22.8, 40.0), [solid]
    if name == "butterfly":  # Fingers lie across the holes and the gap in the middle.
        solid = Weapon(objects, False, ((-20, -20, -78), (20, 20, 46)))
        return *pen_grip(solid, -27.0, 30.0), [solid]
    solid = Weapon(objects, left)
    if name == "katana":
        if left:
            m, pose = katana(solid, -268, -182, forearm_direction(name, side, (0, 0, -225)))
        else:
            m, pose = katana(solid, -128, -42, forearm_direction(name, side, (0, 0, -80)), (10, 24))
        return m, pose, [solid]
    if name == "sniper":
        skin = Weapon(objects, True, ((-40, 205, 20), (40, 480, 84)))
        return *fore_end(skin), [skin, solid]
    if left:
        skin = Weapon(objects, True, ((-40, 228, 20), (40, 432, 97)))
        return *rifle_support(skin), [skin, solid]
    return *rifle_grip(solid, forearm_direction(name, side, (0, -40, -50))), [solid]
