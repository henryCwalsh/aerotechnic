"""Bola: three leather weights with bronze bands on braided cords from one knot.
Three models: held in the hand, stretched out in flight, and wound round legs.

    blender -b --factory-startup -P art/bola.py

bola: the origin is in the middle of the knot and the weights hang down. The
knot and each cord with its weight are separate and turn around the origin.
bola_flight: the origin is in the knot. The cords lie in Blender's XY plane, the
first one forward, and spin around +Z (Godot +Y), anticlockwise from above.
bola_wrapped: the origin is on the ground between the feet of a player who stands
and faces forward, like the origin of BodyModel. It fits shins that stand like
SHINS, from 0.16 to 0.33 m high. The loops are about 0.39 m wide, 0.27 m deep.

Vertex colour: red = worn edge, green = how open the surface is to light.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

BALL = 0.0250
NECK = 0.0335  # From the middle of a weight to where its cord goes in.
STRAND = 0.00155
WIDE, DEEP = 0.0023, 0.0017  # How far the strands of a cord swing.
CORD = DEEP + STRAND  # Half the thickness of a cord.
PITCH = 0.0155
KNOT = 0.0122
KNOT_STRAND = 0.0018
KNOT_REACH = KNOT + 0.0021 + KNOT_STRAND
HELD = (0.168, 0.222, 0.276)  # From the knot to the middle of each weight.
FLIGHT = 0.40

# Where BodyModel puts the shins of somebody who stands still, in Godot's axes:
# basis x, y, z and the knee. With a gun the other foot is ahead and the feet are
# a little further apart. The second pair is that pose, mirrored. The model fits
# it too with scale (-1, 1, GUN_DEEP) and position.z GUN_BACK.
GUN_DEEP, GUN_BACK = 1.06, -0.0045
SHINS = [
    ((0.987315, 0.015933, 0.15797), (-0.009017, 0.998973, -0.044401), (-0.158516, 0.042414, 0.986445), (0.126303, 0.499579, -0.077205)),
    ((-0.986544, 0.042615, 0.157847), (0.006296, 0.97462, -0.223775), (0.163377, 0.21977, 0.961774), (-0.127419, 0.489594, -0.010748)),
    ((0.987118, 0.025561, 0.157939), (-0.010737, 0.995513, -0.09401), (-0.159633, 0.091103, 0.982964), (0.125598, 0.49816, -0.097544)),
    ((-0.986579, 0.041776, 0.157853), (0.009078, 0.979256, -0.202424), (0.163035, 0.198274, 0.966492), (-0.126278, 0.491495, -0.001994))]
FEET = [
    ((0.990216, 0.0, 0.139543), (0.0, 1.0, 0.0), (-0.139543, 0.0, 0.990216), (0.13, 0.09, -0.059)),
    ((-0.990216, 0.0, 0.139543), (0.0, 1.0, 0.0), (0.139543, 0.0, 0.990216), (-0.13, 0.09, 0.081))]


# --- Cords ---

def frames(path, normals=None):
    """Direction, side and normal along a path. Without normals it never twists."""
    path = np.asarray(path, float)
    way = np.gradient(path, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    if normals is None:
        normals = np.zeros_like(path)
        n = np.cross(way[0], (0.31, 0.95, 0.11))
        for i, d in enumerate(way):
            n = n - d * (n @ d)
            n /= np.linalg.norm(n)
            normals[i] = n
    normals = normals - way * np.sum(normals * way, axis=1, keepdims=True)
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    return way, np.cross(way, normals), normals


def resample(path, count, extra=None):
    path = np.asarray(path, float)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    at = np.linspace(0, far[-1], count)
    pick = lambda values: np.column_stack([np.interp(at, far, values[:, k]) for k in range(3)])
    return pick(path) if extra is None else (pick(path), pick(np.asarray(extra, float)))


def length(path):
    return float(np.linalg.norm(np.diff(np.asarray(path, float), axis=0), axis=1).sum())


def painted(obj, red):
    """Vertex colours like finish() makes. red is one value, or one per vertex."""
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        value = red if np.isscalar(red) else red[loop.vertex_index]
        layer.data[loop.index].color = (float(value), 1.0, 0.0, 1.0)
    return obj


def tube(name, mat, path, radius, sides, normals=None, closed=False, red=0.3, flat=1.0):
    """A round strand. flat squeezes it along its normal."""
    path = np.asarray(path, float)
    if closed:
        way, side, normal = frames(np.vstack([path[-1], path, path[0]]), normals if normals is None else np.vstack([normals[-1], normals, normals[0]]))
        side, normal = side[1:-1], normal[1:-1]
    else:
        way, side, normal = frames(path, normals)
    a = np.arange(sides) / sides * math.tau
    ring = np.cos(a)[None, :, None] * side[:, None] + flat * np.sin(a)[None, :, None] * normal[:, None]
    verts = (path[:, None] + radius * ring).reshape(-1, 3)
    faces = [tuple(reversed(f)) for f in grid_faces(len(path), sides, closed=True)]
    if closed:
        last = (len(path) - 1) * sides
        faces += [(last + (k + 1) % sides, last + k, k, (k + 1) % sides)[::-1] for k in range(sides)]
    else:
        faces += [tuple(range(sides)), tuple((len(path) - 1) * sides + k for k in reversed(range(sides)))]
    obj = mesh_object(name, verts, faces, mat)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    smooth(obj, 70)
    return painted(obj, red)


def braid(path, normals=None, steps=12, sides=8):
    """Three strands plaited along a path."""
    total = length(path)
    turns = total / PITCH
    count = int(turns * steps) + 1
    if normals is None:
        normals = frames(resample(path, 200))[2]
        path = resample(path, 200)
    path, normals = resample(path, count, normals)
    way, side, normal = frames(path, normals)
    phase = np.linspace(0, turns, count) * math.tau
    parts = []
    for j in range(3):
        a = phase + j * math.tau / 3
        x, y = WIDE * np.sin(a), DEEP * np.sin(2 * a)
        strand = path + x[:, None] * side + y[:, None] * normal
        part = tube("Strand", "cord", strand, STRAND, sides, normal)
        # Rubbed on the outside, where the strands come to the top.
        out = np.array([v.co[:] for v in part.data.vertices]).reshape(count, sides, 3) - path[:, None]
        high = np.clip((np.linalg.norm(out, axis=2) - 0.0022) / 0.0013, 0, 1).reshape(-1)
        for loop in part.data.loops:
            part.data.color_attributes["Wear"].data[loop.index].color = (0.75 * high[loop.vertex_index], 1, 0, 1)
        parts.append(part)
    return parts


def whipping(at, way, radius, turns, sides=28):
    """Thread wound tightly round a cord from this point on."""
    thread = 0.0008
    rows = [(0.0, radius - thread)]
    for i in range(turns):
        rows += [(thread * (2 * i + 1 - math.cos(a)), radius + thread * math.sin(a)) for a in np.linspace(0.35, math.pi - 0.35, 5)]
    rows.append((thread * 2 * turns, radius - thread))
    part = turned("Whipping", "thread", rows, sides=sides)
    smooth(part, 80)
    painted(part, 0.25)
    turn = Vector((0, 1, 0)).rotation_difference(Vector(way)).to_matrix().to_4x4()
    part.data.transform(Matrix.Translation(Vector(at)) @ turn)
    return part


# --- The knot ---

def knot(below=True, sides=8, steps=84):
    """A round woven knot, three strands side by side, with a stud at the pole."""
    parts = []
    for j in range(3):
        for ply in (-1, 0, 1):
            t = np.arange(steps) / steps * math.tau
            a = 2 * t + j * math.tau / 3
            high = math.radians(43) * np.sin(a)
            # Step sideways along the ball, square to the strand.
            slope = np.stack([np.cos(high), 2 * math.radians(43) * np.cos(a)])
            slope /= np.linalg.norm(slope, axis=0)
            aside = ply * KNOT_STRAND * 1.93 / KNOT
            turn = t - slope[1] * aside / np.cos(high)
            high = high + slope[0] * aside
            r = KNOT + 0.0021 * np.sin(2 * a)
            out = np.column_stack([np.cos(high) * np.cos(turn), np.cos(high) * np.sin(turn), np.sin(high)])
            part = tube("Weave", "cord", out * r[:, None], KNOT_STRAND, sides, out, closed=True, red=0.45, flat=0.92)
            parts.append(part)
    # What the strands are wound on, seen in the gaps.
    core = turned("Core", "leather", [(KNOT * 0.86 * math.sin(a), KNOT * 0.86 * math.cos(a)) for a in np.linspace(-1.45, 1.45, 11)], axis="Y", sides=20)
    core.data.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
    smooth(core, 80)
    parts.append(painted(core, 0.0))
    for way in ((1,) if below else (1, -1)):
        stud = turned("Stud", "band", [(0.0080, 0.0052), (0.0128, 0.0052), (0.0134, 0.0049), (0.0144, 0.0036), (0.0150, 0.0016), (0.0151, 0.0004)], sides=28)
        stud.data.transform(Matrix.Rotation(math.pi / 2 * way, 4, "X"))
        parts.append(finish(stud, 0.0003, 2, 40))
    return parts


# --- The weights ---

def leather(fine):
    """Four sewn panels, drawn in at the seams."""
    seam = [0.0, 0.0006, 0.0013, 0.0022, 0.0042, 0.0090] if fine else [0.0, 0.0010, 0.0024, 0.0080]
    turns = []
    for q in range(4):
        middle = q * math.pi / 2
        turns += [middle - s / BALL for s in reversed(seam[1:])] + [middle + s / BALL for s in seam] + [middle + math.pi / 4]
    rows = 26 if fine else 16
    verts, red = [], []
    for i in range(rows + 1):
        high = math.radians(-74 + 148 * i / rows)
        for t in turns:
            off = abs((t + math.pi / 4) % (math.pi / 2) - math.pi / 4) * BALL * math.cos(high)
            r = BALL - 0.00125 * math.exp(-(off / 0.00095) ** 2) + 0.0005 * step(0, 0.008, off) - 0.0004
            verts.append((r * math.cos(high) * math.cos(t), r * math.cos(high) * math.sin(t), r * math.sin(high)))
            red.append(0.75 * math.exp(-((off - 0.0019) / 0.0012) ** 2) + 0.12)
    faces = grid_faces(rows + 1, len(turns), closed=True)
    obj = mesh_object("Leather", verts, faces, "leather")
    smooth(obj, 80)
    return painted(obj, red)


def stitches():
    """Thread across the seams."""
    parts = []
    for q in range(4):
        for side in (1, -1):
            for i in range(6):
                high = side * math.radians(16.5 + i * 7.6)
                points = []
                for x in np.linspace(-1, 1, 6):
                    t = q * math.pi / 2 + x * 0.0019 / (BALL * math.cos(high))
                    r = BALL - 0.00055 + 0.0003 * (1 - x * x) - 0.0007 * abs(x) ** 8
                    lift = high + x * 0.02
                    points.append((r * math.cos(lift) * math.cos(t), r * math.cos(lift) * math.sin(t), r * math.sin(lift)))
                parts.append(tube("Stitch", "thread", points, 0.00042, 5))
    return parts


def fittings(fine):
    """The band round the middle, the cap with the neck for the cord, the foot."""
    sides = 64 if fine else 36
    around = lambda angle, r: (r * math.sin(angle), r * math.cos(angle))
    half = math.radians(9.5)
    rows = [around(-half, BALL - 0.0018), around(-half, BALL + 0.0008)]
    rows += [around(half * k, BALL + 0.0012) for k in (-0.72, -0.62, 0.62, 0.72)]
    rows[2:4] = [around(-half * 0.70, BALL + 0.0008), around(-half * 0.62, BALL + 0.00125)]
    rows[4:6] = [around(half * 0.62, BALL + 0.00125), around(half * 0.70, BALL + 0.0008)]
    rows += [around(half, BALL + 0.0008), around(half, BALL - 0.0018)]
    band = turned("Band", "band", rows, sides=sides)
    parts = [finish(band, 0.00022, 2 if fine else 1, 25)]
    low = math.radians(66)
    cap = turned("Cap", "band", [
        around(low, BALL - 0.0016), around(low, BALL + 0.0006), around(math.radians(74), BALL + 0.0011),
        (BALL + 0.0021, 0.0058), (NECK - 0.0016, 0.0052), (NECK - 0.0014, 0.0061), (NECK, 0.0061),
        (NECK, 0.0045), (NECK - 0.0050, 0.0043), (NECK - 0.0052, 0.0004)], sides=40 if fine else 24)
    parts.append(finish(cap, 0.00035, 2 if fine else 1, 22))
    foot = turned("Foot", "band", [
        around(-math.radians(70), BALL - 0.0016), around(-math.radians(70), BALL + 0.0006), around(-math.radians(80), BALL + 0.0010),
        (-BALL - 0.0020, 0.0028), (-BALL - 0.0028, 0.0018), (-BALL - 0.0030, 0.0004)], sides=32 if fine else 20)
    parts.append(finish(foot, 0.00035, 2 if fine else 1, 22))
    for part in parts:
        part.data.transform(Matrix.Rotation(math.pi / 2, 4, "X"))  # Y becomes up.
    for q in range(8):
        a = (q + 0.5) / 8 * math.tau
        rivet = turned("Rivet", "band", [(BALL, 0.0017), (BALL + 0.0014, 0.0017), (BALL + 0.0020, 0.0013), (BALL + 0.0024, 0.0004)], sides=14 if fine else 8)
        smooth(rivet, 60)
        painted(rivet, 0.7)
        rivet.data.transform(Matrix.Rotation(a, 4, "Z"))
        parts.append(rivet)
    return parts


def weight(at, up, fine=True, roll=0.0):
    """One weight. Its cord comes in from the side of up."""
    parts = [leather(fine)] + (stitches() if fine else []) + fittings(fine)
    turn = Vector((0, 0, 1)).rotation_difference(Vector(up)).to_matrix().to_4x4()
    for part in parts:
        part.data.transform(Matrix.Translation(Vector(at)) @ turn @ Matrix.Rotation(roll, 4, "Z"))
    return parts


# --- The three models ---

def tidy(objects):
    """The same colours and materials in the same order on every part."""
    for obj in objects:
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    return objects


def curve(a, b, c, d, count=60):
    t = np.linspace(0, 1, count)[:, None]
    a, b, c, d = (np.array(p, float) for p in (a, b, c, d))
    return (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * d


def held():
    made = [join("Knot", knot() + [whipping((0, 0, -0.0132), (0, 0, -1), 0.0084, 5, 36)])]
    for i, far in enumerate(HELD):
        a = math.radians(90 + 120 * i)
        out = np.array((math.cos(a), math.sin(a), 0.0))
        aside = np.array((-out[1], out[0], 0.0))
        ball = out * 0.0195 + (0, 0, -far)
        start = out * 0.0043 + (0, 0, -0.010)
        up = np.array(start + (0, 0, -0.03)) - ball
        up /= np.linalg.norm(up)
        end = ball + up * (NECK - 0.003)
        path = curve(start, start + (0, 0, -0.05), end + up * 0.05 + aside * 0.0035, end)
        made.append(join("Cord%d" % (i + 1), braid(path) + weight(ball, up, roll=0.5 + i * 0.7)))
    return made


def flight():
    parts = knot(below=False, sides=6, steps=60)
    for i in range(3):
        a = math.radians(90 + 120 * i)
        out = np.array((math.cos(a), math.sin(a), 0.0))
        aside = np.array((out[1], -out[0], 0.0))  # What trails behind.
        ball = out * FLIGHT + aside * 0.012
        up = -(out * 0.99 - aside * 0.02)
        up /= np.linalg.norm(up)
        end = ball + up * (NECK - 0.003)
        path = curve(out * 0.009, out * 0.13, end + up * 0.12, end)
        parts += braid(path, np.tile((0.0, 0.0, 1.0), (60, 1)), steps=10, sides=6) + weight(ball, up, False, 0.3)
        parts.append(whipping(out * (KNOT_REACH - 0.0016), out, 0.0050, 4, 20))
    return [join("Bola", parts)]


def leg_shapes():
    """The shins and feet that stand like SHINS and FEET, in Blender's axes."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "models", "body.glb"))
    new = set(bpy.data.objects) - before
    shapes = []
    for title, places in (("Shin", SHINS), ("Foot", FEET)):
        obj = next(o for o in new if o.name == title)
        local = np.array([v.co[:] for v in obj.data.vertices])[:, [0, 2, 1]] * (1, 1, -1)  # Godot's axes.
        faces = [tuple(p.vertices) for p in obj.data.polygons]
        for i, (x, y, z, joint) in enumerate(places):
            there = local @ np.array((x, y, z)) + joint
            if title == "Shin" and i >= 2:
                there[:, 2] = (there[:, 2] - GUN_BACK) / GUN_DEEP
            shapes.append((there[:, [0, 2, 1]] * (1, -1, 1), faces))
    for obj in new:
        bpy.data.objects.remove(obj)
    return shapes


def hull(points):
    """The outline of points like a rubber band, anticlockwise."""
    points = sorted(set(map(tuple, np.round(points, 5))))
    turn = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    sides = []
    for order in (points, points[::-1]):
        side = []
        for p in order:
            while len(side) > 1 and turn(side[-2], side[-1], p) <= 0:
                side.pop()
            side.append(p)
        sides += side[:-1]
    return np.array(sides)


class Legs:
    """The surface a band round both shins lies on: u goes once round, from the
    middle of the front to the left leg, back and right; h is the height."""
    LOW, HIGH, ROWS, COLS = 0.15, 0.35, 41, 720

    def __init__(self, legs):
        points = np.vstack([verts for verts, _ in legs])
        self.rows = []
        for h in np.linspace(self.LOW, self.HIGH, self.ROWS):
            loop = hull(points[np.abs(points[:, 2] - h) < 0.009][:, :2])
            loop = np.vstack([loop, loop[:1]])
            far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(loop, axis=0), axis=1))])
            fine = np.linspace(0, far[-1], 4000, endpoint=False)
            loop = np.column_stack([np.interp(fine, far, loop[:, k]) for k in (0, 1)])
            front = np.argmin(np.where(loop[:, 1] > 0, np.abs(loop[:, 0]), 9))
            loop = np.roll(loop, -front, axis=0)
            self.rows.append(loop[np.linspace(0, 4000, self.COLS, endpoint=False).astype(int)])
        self.rows = np.array(self.rows)
        for _ in range(3):  # Cord does not follow every fold.
            self.rows[1:-1] = (self.rows[:-2] + 2 * self.rows[1:-1] + self.rows[2:]) / 4
        around = np.linalg.norm(np.diff(self.rows[self.ROWS // 2], axis=0), axis=1).sum()
        self.around = float(around)
        way = np.roll(self.rows, -6, axis=1) - np.roll(self.rows, 6, axis=1)
        self.out = np.stack([way[..., 1], -way[..., 0]], axis=-1)
        self.out /= np.linalg.norm(self.out, axis=-1, keepdims=True)

    def at(self, u, h, off):
        """Points this far off the surface, and the way out."""
        row = np.clip((h - self.LOW) / (self.HIGH - self.LOW) * (self.ROWS - 1), 0, self.ROWS - 1.001)
        col = (u % 1.0) * self.COLS
        r, c = row.astype(int), col.astype(int) % self.COLS
        fr, fc = (row - r)[:, None], (col - np.floor(col))[:, None]
        d = (c + 1) % self.COLS
        mix = lambda grid: (grid[r, c] * (1 - fc) + grid[r, d] * fc) * (1 - fr) + (grid[r + 1, c] * (1 - fc) + grid[r + 1, d] * fc) * fr
        out = mix(self.out)
        out /= np.linalg.norm(out, axis=1, keepdims=True)
        spot = mix(self.rows) + out * off[:, None]
        return np.column_stack([spot, h]), np.column_stack([out, np.zeros(len(h))])


def rolling(values, reach, worst):
    """The highest value nearby, or the average."""
    padded = np.pad(values, reach, mode="edge")
    windows = np.lib.stride_tricks.sliding_window_view(padded, 2 * reach + 1)
    return windows.max(axis=1) if worst else windows.mean(axis=1)


def wrapped():
    legs = leg_shapes()
    surface = Legs(legs)
    around = surface.around
    middle = 0.284
    print("once round", round(around, 3), "m; loops",
          [round(float(np.ptp(surface.rows[27, :, k])) + 4 * CORD, 3) for k in (0, 1)])
    gap = CORD + 0.0029
    apart = 2 * CORD + 0.0012
    laid = []  # (u, h, off) of every cord so far.
    parts, lines = [], []
    centre, _ = surface.at(np.array([0.0]), np.array([middle]), np.array([0.0045]))
    centre = centre[0]
    # Way round, turns, height after each quarter turn, and where the weight ends up.
    plans = [
        (1, [-0.005, -0.008, -0.012, -0.018, -0.025, -0.030, -0.034], 1.29, 0.186),
        (-1, [0.0, 0.004, 0.010, 0.018, 0.026, 0.020, 0.012], 1.27, 0.192),
        (1, [0.005, 0.018, 0.036, 0.040, 0.044, 0.030, 0.010, -0.014], 1.40, 0.190)]
    for number, (way, heights, turns, low) in enumerate(plans):
        n = int(turns * around / 0.0025)
        t = np.linspace(0, turns, n)
        h = np.interp(t, np.arange(len(heights)) / 4, heights)
        h = middle + rolling(rolling(h, 30, False), 30, False)
        u = way * t
        off = np.full(n, gap)
        for _ in range(2):  # The second time it also climbs over itself.
            need = np.full(n, gap)
            for other_u, other_h, other_off in laid + [(u, h, off)]:
                for i in range(15, n):  # Close to the knot they all come out of it.
                    last = max(i - 60, 0) if other_u is u else len(other_u)
                    across = (other_u[:last] - u[i] + 0.5) % 1.0 - 0.5
                    near = np.hypot(across * around, other_h[:last] - h[i])
                    hit = near < apart
                    if hit.any():
                        need[i] = max(need[i], (other_off[:last][hit] + np.sqrt(apart ** 2 - near[hit] ** 2)).max())
            off = rolling(rolling(rolling(need, 7, True), 4, False), 3, False)
        laid.append((u, h, off))
        path, normal = surface.at(u, h, off)
        # Out of the knot, and at the end down to the weight.
        first = 14
        path[:first] = curve(centre + (0, 0, h[0] - middle), centre + (path[first] - centre) * 0.4 + (0, 0, h[0] - middle), path[first] - (path[first + 3] - path[first]) * 1.5, path[first], first)
        wide = np.linspace(-0.026, 0.026, 21)
        reach = 0.034 * way / around
        spots, out = surface.at(np.full(21, u[-1] + reach), low + wide, np.zeros(21))
        ball = np.array((*spots[10][:2], low)) + out[10] * (max((spots - spots[10]) @ out[10]) + BALL + 0.0036)
        top, top_out = surface.at(np.array([u[-1] + reach]), np.array([low + 0.075]), np.array([off[-1] + 0.004]))
        up = top[0] - ball
        up /= np.linalg.norm(up)
        end = ball + up * (NECK - 0.003)
        forward = path[-1] - path[-4]
        forward /= np.linalg.norm(forward)
        tail = curve(path[-1], path[-1] + forward * 0.030 + out[10] * 0.004, end + up * 0.026, end, 24)
        path = np.vstack([path, tail[1:]])
        normal = np.vstack([normal, np.linspace(normal[-1], out[10], 23)])
        lines.append(path)
        parts += braid(path, normal, steps=6, sides=4) + weight(ball, up, False, number * 0.9)
        lines[-1] = (path, ball)
    woven = knot(below=False, sides=6, steps=60)
    for part in woven:
        part.data.transform(Matrix.Translation(Vector(centre)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    check(lines, legs, centre)
    return [join("Bola", parts + woven)]


def check(lines, legs, centre):
    """How far everything keeps from the legs and from each other, in mm."""
    for number, (leg, faces) in enumerate(legs):
        tree = BVHTree.FromPolygons([Vector(v) for v in leg], faces)
        cords, balls = 9.0, 9.0
        for path, ball in lines:
            far = [tree.find_nearest(Vector(p))[3] - CORD for p in path]
            if min(far) < 0:
                print("  touches at", np.round(path[int(np.argmin(far))], 3), "point", int(np.argmin(far)), "of", len(path))
            cords = min(cords, min(far))
            balls = min(balls, tree.find_nearest(Vector(ball))[3] - BALL - 0.0024)
        print("leg", number, "free of cords", round(cords * 1000, 1), "of weights", round(balls * 1000, 1))
    for i, (path, ball) in enumerate(lines):
        far = path[np.linalg.norm(path - centre, axis=1) > KNOT_REACH]
        for k, (other, other_ball) in enumerate(lines):
            others = other[np.linalg.norm(other - centre, axis=1) > KNOT_REACH]
            if k > i:
                gaps = np.linalg.norm(far[:, None] - others[None], axis=2)
                a, b = np.unravel_index(gaps.argmin(), gaps.shape)
                print("cords", i, k, round((gaps.min() - 2 * CORD) * 1000, 1), "at", np.round(far[a], 3))
            if k != i:
                print("weight", i, "cord", k, round((np.linalg.norm(others - ball, axis=1).min() - CORD - BALL) * 1000, 1))
        own = np.linalg.norm(far[:-60] - ball, axis=1).min() - CORD - BALL
        print("weight", i, "own cord", round(own * 1000, 1), "knot", round((np.linalg.norm(ball - centre) - BALL - KNOT_REACH) * 1000, 1),
              "cord off knot", round((min(np.linalg.norm(path[60:] - centre, axis=1)) - CORD - KNOT_REACH) * 1000, 1))
        gaps = [np.linalg.norm(path[j] - path[:max(j - 30, 1)], axis=1).min() for j in range(60, len(path))]
        print("cord", i, "itself", round((min(gaps) - 2 * CORD) * 1000, 1), "at", np.round(path[60 + int(np.argmin(gaps))], 3), "length", round(length(path), 2))


for name, build in (("bola", held), ("bola_flight", flight), ("bola_wrapped", wrapped)):
    if "--only" in sys.argv and name not in sys.argv:
        continue
    reset()
    objects = build()
    bake_openness(objects, 0.012, 20)
    save(name, tidy(objects))
    write_scene(name, objects, "bola_")
