"""Closes the hand onto a weapon until every finger touches its real surface."""
import math

import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import hand as H

# Grips that hold only a part of a weapon: its file, and the parts that matter.
SOURCES = {"magazine": ("rifle", ("Magazine",)), "bolt": ("rifle", ("Bolt", "Body")), "shell": ("shotgun", ("Shell",)),
           "fist": None, "ledge": None}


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


class Floor:
    """Everything below z = 0 is solid."""

    def distance(self, p):
        return float(p[2])


class Both:
    """Two surfaces at once."""

    def __init__(self, *parts):
        self.parts = parts

    def distance(self, p):
        return min(part.distance(p) for part in self.parts)


class Nothing:
    """For a hand that only holds itself."""

    def distance(self, p):
        return 1000.0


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
        # The last joint follows the middle one: no tendon bends it alone.
        return total + max(0, x[2] - x[1] - 5) ** 2 * 0.3 + (x[2] - x[1] * 0.45) ** 2 * 0.004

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


def reach(weapon, m, pose, name, target, facing, start, spread, limits, press=0.7, rest_pull=0.004, rounds=1500, hug=0.0):
    """Bends one finger so its tip pad lands on a point, without passing through anything.
    hug keeps the rest of it close to the weapon too, so it does not bow out."""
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
                gap = weapon.distance(p) - q
                if gap < -press:
                    total += (gap + press) ** 2 * 6
                elif hug and i < 2:
                    total += hug * gap ** 2
            if i:
                for c in fixed:
                    deep = -0.6 - (H.cone(pts, *c) - rr)
                    total += (np.maximum(0, deep) ** 2).sum() * 4
        return total

    best, value = search(cost, start, spread, rounds)
    pose[name] = tuple(best)
    return value


def close_thumb(weapon, m, pose, spots, hug=0.12):
    """Tries several places for the thumb, as (point, where the pad looks), and
    several ways to get there. It stays at the best one."""
    best = None
    for point, facing in spots:
        for start in ((0, 0, 0, 20, 25), (20, 0, 0, 15, 20), (0, -25, 10, 25, 25), (0, 25, 20, 15, 20)):
            left = reach(weapon, m, pose, "thumb", point, facing, start, (14, 14, 14, 10, 10), THUMB_LIMITS, rounds=500, hug=hug)
            if best is None or left < best[0]:
                best = (left, pose["thumb"], point)
    left, pose["thumb"], point = best
    print("THUMB", round(float(left), 1), [round(float(v)) for v in point])


def over_fingers(m, pose):
    """Places on the outside of the first fingers, where a closed thumb ends up."""
    b, out = H.bones(pose), []
    for bone, share in (("index_3", 0.35), ("middle_3", 0.35), ("middle_3", 0.7), ("index_2", 0.8), ("middle_2", 0.85)):
        f, i = bone.split("_")
        lengths, r = H.SHAPE[f][1:]
        at = m @ b[bone]
        out.append(((at @ np.array([0, lengths[int(i) - 1] * share, r[int(i)], 1]))[:3], -at[:3, 2]))
    return out


# --- The grips. All are solved as a right hand. ---

def katana(weapon, low, high, forearm, slants=(10, 38)):
    """One hand on the handle. The handle bends, so its middle is looked up."""
    zs = [-260, -199, -139, -99, -60, -19]
    ys = [-14.0, -9.25, -5.3, -3.2, -1.55, -0.25]
    mid = (low + high) / 2
    middle = lambda z: float(np.interp(z, zs, ys))
    axis = np.array([0, middle(mid + 30) - middle(mid - 30), 60.0])
    best = None
    for along in (54, 60, 66, 72, 78):
        m = press_palm(weapon, aim(axis, forearm, (0, middle(mid), mid), 29, along, slants=slants), 1.6)
        pose = H.rest_pose()
        left = sum(fit(weapon, m, pose, f, splay) for f, splay in zip(H.FINGERS, (4, 1, -2, -6)))
        # Deep in the hand, with the web of the thumb close behind it.
        left += 0.12 * max(0.0, clearance(weapon, H.bones(pose), m, "thumb_1")) ** 2
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(best[0]), 1), best[3]])
    _, m, pose, _ = best
    # The thumb wraps the other way, onto the handle or over the first fingers.
    side, top = -m[:3, 2], mid + 24
    guess = np.array([0, middle(top), top]) + side * 15 - m[:3, 1] * 7
    close_thumb(weapon, m, pose, [(guess, -side)] + over_fingers(m, pose))
    return m, pose


THUMB_LIMITS = (np.array([-45, -45, -50, -5, -5]), np.array([45, 45, 50, 60, 75]))


def rifle_grip(weapon, forearm, trigger):
    """High on the grip, so the index finger reaches the trigger straight ahead."""
    axis = np.array([0, 40.0, 104.0])
    up = axis / np.linalg.norm(axis)
    best = None
    for along in (52, 60, 68, 76):
        low, high = -12.0, 40.0
        for _ in range(8):
            mid = (low + high) / 2
            m = press_palm(weapon, aim(axis, forearm, np.array([0, -36, -58]) + up * mid, 34, along, 7, (4, 30)), 1.6)
            knuckle = m[:3, :3] @ np.array(H.SHAPE["index"][0]) + m[:3, 3]
            low, high = (mid, high) if knuckle[2] < FINGER_HEIGHT - KNUCKLE_BELOW else (low, mid)
        pose = H.rest_pose()
        left = sum(fit(weapon, m, pose, f, splay) for f, splay in zip(H.FINGERS[1:], (0.5, -1.5, -4)))
        if best is None or left < best[0]:
            best = (left, m, pose, along, low)
    print("FIT", [round(float(v), 1) for v in (best[0], *best[3:])])
    _, m, pose, _, _ = best
    pull_trigger(weapon, m, pose, trigger, 0.0, (6, 30, 45, 20))
    reach(weapon, m, pose, "thumb", (-16, 2, -20), (1, 0, 0), (0, 0, 0, 15, 15), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose


# Where the finger is on the trigger, and how far below that its knuckle is.
FINGER_HEIGHT = -9.0
KNUCKLE_BELOW = 10.0
# How far the trigger moves in the game, and how much the finger gives.
TRIGGER_TRAVEL = 4.0
FINGER_GIVES = 1.5


def pull_trigger(weapon, m, pose, trigger, back, start):
    """The pad of the index finger on the front of the trigger, pulled back this far."""
    front = max(v[1] for v in trigger if abs(v[2] - FINGER_HEIGHT) < 4)
    return reach(weapon, m, pose, "index", (1.0, front - 0.5 - back, FINGER_HEIGHT), (0, -1, 0), start, (6, 12, 14, 10),
                 (np.array([-8, -10, 0, 0]), np.array([18, 80, 100, 60])), press=0.4)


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


def bolt_knob(forearm, gun):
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
    close_thumb(Both(stick, gun), m, pose, [(guess, -side)] + over_fingers(m, pose), hug=0.0)
    return m, pose, [stick]


# How far the pen and the knife lean out of the fist: the forearm meets a held
# handle at a slant. The wrist bends for the rest of the way. With more than this
# the handle does not get close to the web of the thumb.
PEN_SLANT = 20.0


def pen_grip(weapon, middle, width, thumb_up=0.0):
    """A relaxed fist around something thin and straight that stands up out of it.
    The knuckles point to +Y. The thumb closes over the first fingers, or its
    pad presses on the near side, this far above the middle of the fist."""
    s = math.radians(PEN_SLANT)
    forearm = (0, -math.cos(s), -math.sin(s))
    best = None
    for along in (58, 64, 70, 76):
        m = press_palm(weapon, aim((0, 0, 1), forearm, (0, 0, middle), width / 2 + 16, along, slants=(0, 60)), 1.4)
        pose = H.rest_pose()
        left = sum(fit(weapon, m, pose, f, splay) for f, splay in zip(H.FINGERS, (2, 0.5, -1.5, -4)))
        # Deep in the hand, as with the katana.
        left += 0.12 * max(0.0, clearance(weapon, H.bones(pose), m, "thumb_1")) ** 2
        if best is None or left < best[0]:
            best = (left, m, pose, along)
    print("FIT", [round(float(best[0]), 1), best[3]])
    _, m, pose, _ = best
    side = -m[:3, 2]
    if not thumb_up:
        guess = np.array([0, 0, middle + 26]) + side * (width / 2 + 2) + m[:3, 1] * -5
        close_thumb(weapon, m, pose, [(guess, -side)] + over_fingers(m, pose))
        return m, pose
    out = side * 0.75 - m[:3, 1] * (1, 1, 0) * 0.66
    out /= np.linalg.norm(out)
    guess = np.array([0, 0, middle + thumb_up]) + out * width / 2
    best = None
    for start in ((0, 0, 0, 20, 25), (0, 0, 0, 10, 10), (20, 0, 0, 10, 15), (-20, 0, 0, 10, 15), (0, 20, 20, 15, 15), (0, -20, -20, 15, 15)):
        left = reach(weapon, m, pose, "thumb", guess, -out, start, (14, 14, 14, 10, 10), THUMB_LIMITS, rounds=700)
        if best is None or left < best[0]:
            best = (left, pose["thumb"])
    left, pose["thumb"] = best
    print("THUMB", round(float(left), 1), [round(float(a)) for a in pose["thumb"]])
    return m, pose


# --- The left hand during a reload, and hands that hold nothing ---

def magazine(weapon, forearm):
    """Palm on the near side, fingers around the front edge, thumb around the back."""
    best = None
    for along in (56, 64, 72, 80):
        for tilt in (0.0, 0.2):
            m = press_palm(weapon, aim((0, tilt, 1), forearm, (0, 137, -96), 30, along, slants=(0, 26)), 1.6)
            pose = H.rest_pose()
            left = sum(fit(weapon, m, pose, f, splay, seeds=((30, 60, 40), (50, 70, 30)))
                       for f, splay in zip(H.FINGERS, (3, 1, -1.5, -4)))
            if best is None or left < best[0]:
                best = (left, m, pose, along, tilt)
    print("FIT", [round(float(v), 1) for v in (best[0], *best[3:])])
    _, m, pose, _, _ = best
    back = weapon.tree.ray_cast(Vector((0, 0, -72)), Vector((0, 1, 0)))[0]
    reach(weapon, m, pose, "thumb", (2, back.y, -72), (0, 1, 0), (0, 0, 0, 20, 25), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose


# How far the fingers are bent around the bolt handle, and around a shell. The
# ones that do not hold anything curl up more, each a little further.
HOOKED = {"index": (3, 38, 66, 30), "middle": (0, 46, 74, 36), "ring": (-3, 58, 82, 44), "little": (-7, 64, 82, 48)}
PINCHED = {"index": (5, 46, 46, 26), "middle": (0, 50, 50, 28), "ring": (-3, 82, 96, 55), "little": (-7, 86, 94, 52)}


def bolt_handle(knob, wall, gun):
    """The index finger hooks in front of the handle, the thumb is behind it."""
    pose = {**H.rest_pose(), **HOOKED}
    b = H.bones(pose)["index_3"]
    r = H.SHAPE["index"][2]
    inner = np.array([0, H.SHAPE["index"][1][2] * 0.45, -(r[2] + r[3]) / 2 - knob.radius + 0.8, 1])
    # The end of the finger points down and to the gun, its pad looks back.
    there = np.eye(4)
    there[:3, :3] = np.array([[1.0, 0, 0], [0, 0, 1], [0, -1, 0]])
    # So far that the launcher on the arm is beside the gun and not over it. The
    # wrist stays clear of the gun.
    turned = H.turn("z", 26)[:3, :3] @ H.turn("y", 62)[:3, :3] @ there[:3, :3] @ b[:3, :3].T
    m = np.eye(4)
    m[:3, :3] = turned
    middle = np.array([wall + r[1], *knob.middle[1:]])
    m[:3, 3] = middle - turned @ (b @ inner)[:3]
    # Out along the handle until no finger is in the gun.
    bones = H.bones(pose)
    for _ in range(40):
        if min(clearance(gun, bones, m, "%s_%d" % (f, i)) for f in H.FINGERS for i in (2, 3)) > -1.0:
            break
        m[0, 3] += 0.5
        middle[0] += 0.5
    reach(Both(knob, gun), m, pose, "thumb", middle + (8, -knob.radius, 0), (0, 1, 0), (0, 0, 0, 30, 30), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose


def pinch(shell, forearm, radius, slant=28.0):
    """A shell along +Y between the thumb and the first two fingers. How the hand
    is turned around it follows from where the forearm comes from."""
    pose = {**H.rest_pose(), **PINCHED}
    b = H.bones(pose)
    pads, out = [], []
    for f in ("index", "middle"):
        tip = b[f + "_3"]
        pads.append((tip @ np.array([0, H.SHAPE[f][1][2] * 0.5, -H.SHAPE[f][2][3], 1]))[:3])
        out.append(-tip[:3, 2])
    n = sum(out) / np.linalg.norm(sum(out))
    center = sum(pads) / 2 + n * (radius - 0.8)
    x = np.array([1.0, 0, 0]) - n * n[0]
    x /= np.linalg.norm(x)
    s = math.radians(slant)
    best = None
    for way in (1, -1):
        along = (x * math.cos(s) + np.cross(n, x) * math.sin(s) * way) * way
        here = np.stack([along, n, np.cross(along, n)], 1)
        for roll in range(0, 360, 5):
            c, k = math.cos(math.radians(roll)), math.sin(math.radians(roll))
            a, t = np.array([0, 1.0, 0]), np.array([c, 0, k])
            turned = np.stack([a, t, np.cross(a, t)], 1) @ here.T
            # And the palm up: it comes from below.
            fits = (turned @ np.array([0, -1.0, 0])).dot(forearm) - 0.8 * turned[2, 2]
            if best is None or fits > best[0]:
                best = (fits, turned, t)
    fits, turned, t = best
    print("FIT", [round(float(fits), 2)])
    m = np.eye(4)
    m[:3, :3] = turned
    m[:3, 3] = -turned @ center
    reach(shell, m, pose, "thumb", t * radius, -t, (0, 0, 0, 20, 20), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return m, pose


def fist():
    """Every finger rolls up until its tip is on the palm. The thumb lies across them."""
    pose = H.rest_pose()
    for f, splay, first in zip(H.FINGERS, (3, 0.5, -2, -5), (66, 72, 76, 78)):
        low, high = 0.5, 1.2
        for _ in range(14):
            mid = (low + high) / 2
            pose[f] = (splay, first * mid, 98 * mid, 62 * mid)
            pts, r = _samples(H.bones(pose), np.eye(4), f + "_3")
            low, high = (mid, high) if (H.palm(pts) - r).min() > -1.0 else (low, mid)
    b = H.bones(pose)
    over = [b[f + "_2"] @ np.array([0, H.SHAPE[f][1][1] * 0.55, H.SHAPE[f][2][1], 1]) for f in ("index", "middle")]
    target = (over[0] * 0.45 + over[1] * 0.55)[:3]
    reach(Nothing(), np.eye(4), pose, "thumb", target, -b["index_2"][:3, 2], (0, 0, 0, 40, 40), (14, 14, 14, 10, 10), THUMB_LIMITS)
    return np.eye(4), pose


def ledge():
    """A hand planted on a flat edge: the palm carries, the fingers are spread and
    a little arched, each on its tip."""
    m = turn_down = H.turn("x", -5)
    low = (palm_points() @ turn_down[:3, :3].T)[:, 2].min()
    m = H.move((0, 0, -low - 1.5)) @ turn_down
    pose = H.rest_pose()
    for f, splay, arch in zip(H.FINGERS, (13, 4, -6, -18), (17, 21, 24, 19)):
        low, high = -25.0, 40.0
        for _ in range(16):
            mid = (low + high) / 2
            pose[f] = (splay, mid, arch, arch * 0.5)
            low, high = (mid, high) if clearance(Floor(), H.bones(pose), m, f + "_3") > -1.0 else (low, mid)
    reach(Floor(), m, pose, "thumb", (-66, 60, 0), (0.2, 0, -1), (0, 0, 0, 8, 10), (14, 14, 14, 6, 6),
          (THUMB_LIMITS[0], np.array([45, 45, 50, 20, 24])))
    return m, pose


# --- Small changes of a grip while it holds on ---

# How far each finger opens in a looser grip, joint by joint, in degrees.
LOOSER = {"index": (7, 10, 6), "middle": (3, 7, 4), "ring": (3, 5, 4), "little": (6, 9, 5)}


def looser(weapon, m, pose):
    """The same grip with the fingers lifted off, for a hand at ease."""
    out = dict(pose)
    for f, less in LOOSER.items():
        out[f] = (pose[f][0], *(a - l for a, l in zip(pose[f][1:], less)))
    a, b, c, bend2, bend3 = pose["thumb"]
    best = None
    for turned in ((6, 0, 0), (-6, 0, 0), (0, 0, 6), (0, 0, -6), (4, 0, 4), (-4, 0, 4), (4, 0, -4), (-4, 0, -4)):
        out["thumb"] = (a + turned[0], b + turned[1], c + turned[2], bend2 - 4, bend3 - 7)
        bones = H.bones(out)
        clear = min(clearance(weapon, bones, m, "thumb_%d" % i) for i in (2, 3))
        if best is None or clear > best[0]:
            best = (clear, out["thumb"])
    out["thumb"] = best[1]
    return out


def variations(name, side, m, pose, solids, objects):
    """Other finger poses to write next to a grip, see ArmPose."""
    out = {"loose": looser(solids[0] if solids else Nothing(), m, pose)}
    if name == "rifle" and side == "right":
        pulled = dict(pose)
        still = Weapon([o for o in objects if not o.name.startswith("Trigger")], False)
        pull_trigger(still, m, pulled, trigger_points(objects), TRIGGER_TRAVEL + FINGER_GIVES, pose["index"])
        out["squeeze"] = pulled
    return out


def trigger_points(objects):
    return [np.array(v.co) * 1000 for o in objects if o.name.startswith("Trigger") for v in o.data.vertices]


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


# Where shells go into the shotgun, in millimetres. LOADING_PORT in reload_motion.gd.
PORT = (0, 135, 28)


class Knob:
    """A round handle along X, longer than it is, so more than one finger fits."""

    def __init__(self, middle, radius):
        self.middle, self.radius = np.array(middle, float), radius

    def distance(self, p):
        return float(np.hypot(p[1] - self.middle[1], p[2] - self.middle[2])) - self.radius


def _knob(objects):
    """The rifle's bolt handle as the mirrored hand meets it, and how far out the gun is there."""
    bolt = np.array([v.co for o in objects if o.name.startswith("Bolt") for v in o.data.vertices]) * 1000 * (-1, 1, 1)
    end = bolt[bolt[:, 0] > bolt[:, 0].max() - 14]
    low, high = end.min(0), end.max(0)
    middle = (low + high) / 2
    body = np.array([v.co for o in objects if o.name.startswith("Body") for v in o.data.vertices]) * 1000 * (-1, 1, 1)
    near = body[(abs(body[:, 1] - middle[1]) < 60) & (abs(body[:, 2] - middle[2]) < 14)]
    return Knob(middle, (high[2] - low[2]) / 2), near[:, 0].max()


def solve(name, side, objects):
    """Hand matrix and finger angles, and the surfaces the glove must stay out of."""
    left = side == "left"
    if name == "sniper" and not left:  # Its pistol grip is the rifle's.
        body = Weapon([o for o in objects if o.name.startswith("Body")], False)
        return bolt_knob(forearm_direction(name, side, KNOB), body)
    if name == "fist":
        return *fist(), []
    if name == "ledge":
        return *ledge(), []
    if name == "magazine":
        solid = Weapon(objects, left, ((-30, 80, -150), (30, 200, -45)))
        return *magazine(solid, forearm_direction("rifle", side, (0, 137, -96))), [solid]
    if name == "shell":
        solid = Weapon(objects, left)
        radius = max(abs(v.co.x) * 1000 for v in objects[0].data.vertices)
        return *pinch(solid, forearm_direction("rifle", side, PORT), radius), [solid]
    if name == "bolt":
        solid = Weapon(objects, left)
        return *bolt_handle(*_knob(objects), solid), [solid]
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
    return *rifle_grip(solid, forearm_direction(name, side, (0, -40, -50)), trigger_points(objects)), [solid]
