"""Speed shot: a lit cigarette that is smoked down in one puff.

It points forward from the mouth end at the origin. The paper shrinks towards
the filter, the ember follows its front, and six lumps of ash take its place.
Vertex colour of the ash and ember: red = deep in a crack, green = broken end,
blue = a different number for every lump.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *
from mathutils import noise

FILTER = 0.030  # Where the paper starts.
TIP = 0.115
CHUNKS = 6
PAPER_R = 0.0051


def round_point(angle, r, y):
    return Vector((r * math.cos(angle), y, r * math.sin(angle)))


def skin(name, mat, rings, colors=None):
    """Closed skin through rings of points. The first and last ring shut on
    their middle. colors holds one colour per point."""
    sides = len(rings[0])
    verts = [p for ring in rings for p in ring]
    first, last = len(verts), len(verts) + 1
    verts += [sum(rings[0], Vector()) / sides, sum(rings[-1], Vector()) / sides]
    faces = grid_faces(len(rings), sides, closed=True)
    end = (len(rings) - 1) * sides
    for k in range(sides):
        d = (k + 1) % sides
        faces += [(first, d, k), (last, end + k, end + d)]
    obj = mesh_object(name, verts, faces, mat)
    paint(obj, [c for ring in colors for c in ring] + [colors[0][0], colors[-1][0]] if colors else None)
    outward(obj)
    return obj


def outward(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def paint(obj, colors=None):
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        layer.data[loop.index].color = (*(colors[loop.vertex_index] if colors else (0.0, 0.0, 0.0)), 1.0)


def tube(name, mat, rows, sides=44):
    return skin(name, mat, [[round_point(math.tau * k / sides, r, y) for k in range(sides)] for y, r in rows])


def placed(obj, y, degrees=40):
    """Moves the origin of a part to y without moving the part."""
    obj.data.transform(Matrix.Translation((0, -y, 0)))
    obj.location = (0, y, 0)
    smooth(obj, degrees)
    obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    return obj


def filter_part():
    paper = tube("Filter", "tipping", [
        (0.0012, 0.0044), (0.0002, 0.00475), (0.0, 0.0049), (0.0001, 0.0051), (0.0005, 0.00523),
        (0.010, 0.00526), (0.020, 0.00526), (0.0298, 0.00526), (0.0300, 0.00520), (0.0300, 0.0049)])
    # The white face sits a little way in and bulges.
    rows = [(0.0014, 0.00465), (0.0011, 0.0043), (0.0009, 0.0030), (0.0008, 0.0014)]
    face = skin("Face", "filter", [[round_point(math.tau * k / 28, r, y + 0.00012 * noise.noise(Vector((k * 1.7, r * 2000, 0))))
                                    for k in range(28)] for y, r in rows])
    return placed(join("Filter", [paper, face]), 0.0, 50)


def shred(centre, turn, tilt, length, width):
    """A bent strip of tobacco."""
    along = Vector((math.cos(turn) * math.cos(tilt), math.sin(tilt), math.sin(turn) * math.cos(tilt)))
    side = along.cross(Vector((0, 1, 0))).normalized() * width / 2
    lift = Vector((0, width * 0.7, 0))
    points = []
    for t, up in ((-0.5, -0.3), (0.0, 0.4), (0.5, -0.3)):
        mid = centre + along * length * t + lift * up
        points.append([mid - side, mid + lift, mid + side])
    verts = [p for row in points for p in row]
    obj = mesh_object("Shred", verts, grid_faces(3, 3), "tobacco")
    paint(obj, [(0.0, 0.0, float(RNG.random()))] * len(verts))
    return obj


def paper_part():
    paper = tube("Paper", "paper", [(FILTER - 0.0002, 0.0046), (FILTER, PAPER_R), (0.050, PAPER_R), (0.075, PAPER_R), (0.095, PAPER_R),
                                    (TIP - 0.0002, PAPER_R), (TIP, 0.00504), (TIP - 0.0002, 0.00494), (TIP - 0.0014, 0.0049)])
    parts = [paper, tube("Bed", "tobacco", [(TIP - 0.0016, 0.00495), (TIP - 0.0012, 0.0040), (TIP - 0.0010, 0.0020)], 20)]
    for i in range(84):
        r = 0.0043 * math.sqrt((i + 0.5) / 84)
        a = i * 2.39996
        length = min(0.0018 + 0.0022 * RNG.random(), 2 * math.sqrt(0.0049 ** 2 - r * r) * 0.75)
        # Strips near the rim lie along it, so that none pokes through the paper.
        turn = a + math.pi / 2 + (RNG.random() - 0.5) * 2.6 * (1 - r / 0.0046)
        parts.append(shred(round_point(a, r, TIP - 0.0009 + 0.0006 * RNG.random()), turn,
                           (RNG.random() - 0.5) * 0.5, length, 0.00034 + 0.00026 * RNG.random()))
    return placed(join("Paper", parts), FILTER, 50)


def ember_part():
    sides = 44
    rows = [(-2.7, 5.12), (-2.3, 5.38), (-1.6, 5.62), (-0.9, 5.80), (-0.2, 5.86), (0.5, 5.70), (1.1, 5.25),
            (1.6, 4.55), (2.0, 3.6), (2.3, 2.5), (2.5, 1.2)]
    rings, colors = [], []
    for i, (y, r) in enumerate(rows):
        ring, tint = [], []
        for k in range(sides):
            a = math.tau * k / sides
            p = round_point(a, 1.0, y * 0.5)
            lump = noise.noise(p * 2.1) * 0.30 + noise.noise(p * 5.0) * 0.22
            edge = noise.noise(round_point(a, 2.3, 7.0)) * 0.9 * max(0.0, -y / 2.7)
            share = min(1.0, i / 2) * min(1.0, r / 3)
            ring.append(round_point(a, (r + lump * share) / 1000, (y + edge + lump * 0.8 * (y > 0.8)) / 1000))
            tint.append((max(0.0, min(1.0, 0.5 - lump * 1.6)), 0.0, 0.0))
        rings.append(ring)
        colors.append(tint)
    ember = skin("Ember", "ember", rings, colors)
    ember.location = (0, TIP, 0)
    smooth(ember, 60)
    ember.data.color_attributes.active_color = ember.data.color_attributes["Wear"]
    return ember


def torn_edge(i):
    """The jagged surface between two lumps, used by both so that they fit."""
    teeth = 9
    rng = np.random.default_rng(40 + i)
    # The outer two only have small teeth: one touches the filter, one is the tip.
    size = 0.0005 if i in (0, CHUNKS) else 0.0014
    at = (np.arange(teeth) + rng.uniform(-0.3, 0.3, teeth)) / teeth * math.tau
    high = np.where(np.arange(teeth) % 2 == 0, 1, -1) * rng.uniform(0.35, 1.0, teeth) * size
    middle = FILTER + (TIP - FILTER) * i / CHUNKS + (0.0004 if i == 0 else -0.0004 if i == CHUNKS else 0.0)

    def height(angle, share):
        jag = np.interp(angle, at, high, period=math.tau)
        rough = noise.noise(round_point(angle, share * 2.2, i * 9.0)) * 0.0007
        return middle + jag * share ** 1.5 + rough * (1 - 0.6 * share)
    return height


def ash_radius(angle, y):
    """Lumpy outside of the ash in metres, and how deep a crack is there."""
    p = round_point(angle, 1.0, y * 1000 / 5.6)
    lumps = noise.noise(p * 1.1 + Vector((3, 1, 7))) * 0.00075 + noise.noise(p * 2.7) * 0.00045
    near = noise.voronoi(p * Vector((1.25, 1.0, 1.25)) + Vector((0.3, 5.1, 0.7)))[0]
    crack = 1.0 - min(1.0, (near[1] - near[0]) / 0.17)
    return 0.00575 + lumps - crack * 0.00062, crack


def tip_taper(y):
    return 1 - 0.32 * (1 - step(0.0, 0.0045, TIP - y))


def ash_part(i):
    sides, rows = 36, 13
    low, high = torn_edge(i), torn_edge(i + 1)
    tone = ((i * 5) % CHUNKS) / (CHUNKS - 1)
    rings, colors = [], []

    def add(share, y_of, end):
        ring, tint = [], []
        for k in range(sides):
            a = math.tau * (k + 0.5 * (len(rings) % 2) * (share == 1.0)) / sides
            y = y_of(a)
            r, crack = ash_radius(a, y)
            # Narrower at the breaks, which shows them as cracks while whole.
            gap = min(y - low(a, 1.0), high(a, 1.0) - y)
            r -= 0.00055 * (1 - step(0.0, 0.0016, gap))
            r *= tip_taper(y)
            ring.append(round_point(a, r * share, y))
            tint.append((crack, end, tone))
        rings.append(ring)
        colors.append(tint)

    for share in (0.35, 0.7):
        add(share, lambda a: low(a, share) + 0.00004, 1.0)
    for n in range(rows):
        t = n / (rows - 1)
        add(1.0, lambda a: low(a, 1.0) * (1 - t) + high(a, 1.0) * t + 0.00004 * (1 - 2 * t), 1.0 if n in (0, rows - 1) else 0.0)
    for share in (0.7, 0.35):
        add(share, lambda a: high(a, share) - 0.00004, 1.0)
    parts = [skin(f"Ash{i + 1}", "ash", rings, colors)]
    rng = np.random.default_rng(80 + i)
    for n in range(8):
        # Thin flakes that peel off.
        a = math.tau * (n + rng.random()) / 8
        y = FILTER + (TIP - FILTER) * (i + rng.uniform(0.18, 0.64 if i == CHUNKS - 1 else 0.82)) / CHUNKS
        r = ash_radius(a, y)[0] * tip_taper(y)
        wide, long, thin = rng.uniform(0.0007, 0.0013), rng.uniform(0.0009, 0.0017), 0.00016
        shape = [Vector(p) for p in ((wide, 0, 0), (0, long, 0), (-wide * 0.8, long * 0.2, 0), (0, -long, 0), (0, 0, thin), (0, 0, -thin))]
        turn = Matrix.Rotation(rng.uniform(-0.6, 0.6), 3, "X") @ Matrix.Rotation(rng.uniform(-0.6, 0.6), 3, "Y")
        aim = Matrix.Rotation(math.pi / 2 - a, 3, "Y")
        points = [aim @ (turn @ (Matrix.Rotation(rng.uniform(0, 0.2), 3, "Z") @ p)) + round_point(a, r + 0.0001, y) for p in shape]
        faces = [(k, (k + 1) % 4, tip) for k in range(4) for tip in (4, 5)]
        flake = mesh_object("Flake", points, faces, "ash")
        paint(flake, [(0.0, 0.0, (tone + 0.37) % 1.0)] * 6)
        outward(flake)
        parts.append(flake)
    return placed(join(f"Ash{i + 1}", parts), FILTER + (TIP - FILTER) * (i + 0.5) / CHUNKS, 42)


reset()
parts = [filter_part(), paper_part(), ember_part()] + [ash_part(i) for i in range(CHUNKS)]
save("cigarette", parts)
write_scene("cigarette", parts, prefix="cigarette_")
