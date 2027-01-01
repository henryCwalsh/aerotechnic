"""An old spell book, held open in the left palm. Our own letters and drawings.

    blender -b --factory-startup -P art/grimoire.py [-- --no-textures]

The book lies open with its pages up (+Z) and its top edge forward (+Y), so the
reader sits behind it (-Y) and above. The origin is where the palm carries it:
the middle of the outside of the spine.

The covers and pages turn around hinges at (+-HALF, 0, DEEP). At 0 degrees a
cover lies flat, at 90 the book is shut. The clasp hangs on the right cover.

The pages are curves that models/grimoire_page.gdshaderinc bends by itself, so
leaf() here has to stay the same as in there. UV2 holds how far along the leaf a
point is and how high in the pile. Vertex colour of the pages: red = 0 face, 0.5
front edge, 1 top and bottom edge, green = 1 on the right, blue = random by leaf.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *

HALF = 0.0150  # Thickness of the pages on each side, and half the spine.
LEAF = 0.1160  # From the spine to the front edge.
TALL = 0.0820  # Half the height of a page.
COVER = 0.1210
COVER_TALL = 0.0865
BOARD = 0.0038
BULGE = 0.0020  # Of the spine, and how far its bands stand out of that.
BAND = 0.0016
DEEP = BOARD + BULGE + BAND  # From the palm to the inside of the spine.
BANDS = (-0.056, -0.019, 0.019, 0.056)
HUMP = 0.0042
RIB = 0.0032  # Half the width of the ribbon.
random = np.random.default_rng(23)


def leaf(u, high, lean=0.0):
    """Right side, seen along the spine: x and z from the spine line."""
    turn = math.pi / 2 - lean
    arc = high * turn
    if u < arc:
        a = u / max(high, 1e-6)
        x, z, nx, nz = -math.cos(a) * high, math.sin(a) * high, -math.cos(a), math.sin(a)
    else:
        nx, nz = -math.sin(lean), math.cos(lean)
        x, z = nx * high + nz * (u - arc), nz * high - nx * (u - arc)
    w = u / LEAF
    t = min(w / 0.42, 1.0)
    puff = HUMP * math.cos(lean) * high / HALF * t * t * (3 - 2 * t) * max(1 - w, 0.0) ** 1.2 * 1.7
    return HALF + x + nx * puff, z + nz * puff


# --- Pages ---

def patch(rows, kind, side, flip):
    """One face of a pile: rows of (along, y, height, random)."""
    cols = len(rows[0])
    points = [p for row in rows for p in row]
    faces = grid_faces(len(rows), cols)
    if flip:
        faces = [tuple(reversed(f)) for f in faces]
    return points, faces, kind, side


def leaves_object(name, mat, patches, origin):
    verts, faces, colors, uvs = [], [], [], []
    for points, own, kind, side in patches:
        base = len(verts)
        for u, y, high, rnd in points:
            x, z = leaf(u, high)
            verts.append((x if side else -x, y, z))
            uvs.append((u / LEAF, high / HALF))
            colors.append((kind, side, rnd, 1.0))
        faces += [tuple(base + i for i in f) for f in own]
    obj = mesh_object(name, verts, faces, mat, [(p[0], p[1]) for p in uvs])
    mesh = obj.data
    second = mesh.uv_layers.new(name="Leaf")
    layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in mesh.loops:
        u, high = uvs[loop.vertex_index]
        second.data[loop.index].uv = (u, 1.0 - high)  # The export turns V around.
        layer.data[loop.index].color = colors[loop.vertex_index]
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj.location = origin
    return obj


def along_steps(count):
    """Closer together where the leaf bends out of the spine."""
    return [(i / count) ** 1.35 for i in range(count + 1)]


def wavy(y, seed, size):
    return size * (math.sin(y * 71 + seed) * 0.5 + math.sin(y * 173 + seed * 2.3) * 0.3 + math.sin(y * 410 + seed * 4.1) * 0.2)


def pile(name, mat, side):
    """The pages of one side: gatherings of leaves, none quite as long as the next."""
    rows = []  # (height, length, half height, random)
    gatherings = 6
    for g in range(gatherings):
        long, tall = random.uniform(-0.0009, 0.0003), random.uniform(-0.0006, 0.0003)
        for k in range(5):
            t = k / 4
            fold = 0.0007 * (abs(t - 0.5) * 2) ** 3
            high = HALF * (g + 0.02 + 0.96 * t) / gatherings
            rows.append((high, LEAF - 0.0004 + long - fold + random.uniform(-0.00028, 0.00028),
                         TALL - 0.0003 + tall - fold * 0.8 + random.uniform(-0.0002, 0.0002), random.uniform(0, 1)))
    rows[0] = (0.0, *rows[0][1:])
    rows[-1] = (HALF, *rows[-1][1:])
    steps, sides = along_steps(34), 26
    top = rows[-1]

    def cockle(u, y):
        """Old paper is never flat. Only downwards, as the loose pages lie on it."""
        inside = min(1.0, max(0.0, u / LEAF * 2.5 - 0.5))
        return inside * 0.0003 * (math.sin(y * 62 + u * 40 + side * 2) + math.sin(u * 95 - y * 37) * 0.6 - 1.6)

    face = []
    for s in steps:
        face.append([])
        for k in range(sides + 1):
            q = k / sides * 2 - 1
            edge = 4 * max(s - 0.75, 0.0)
            face[-1].append((s * top[1] + wavy(q * TALL, 3 + side, 0.0004) * (1 - q ** 4) * edge, q * top[2],
                             top[0] + cockle(s * top[1], q * top[2]) * min(1, (1 - abs(q)) * 8) * min(1, (1 - s) * 8), top[3]))
    front = [[(long + wavy(q * TALL, i * 1.7 if i < len(rows) - 1 else 3 + side, 0.0004) * (1 - q ** 4), q * tall, high, rnd)
              for q in [k / sides * 2 - 1 for k in range(sides + 1)]] for i, (high, long, tall, rnd) in enumerate(rows)]
    ends = [[[(s * long, end * tall, high, rnd) for s in steps] for high, long, tall, rnd in rows] for end in (-1, 1)]
    right = side == 1
    return leaves_object(name, mat, [
        patch(face, 0.0, side, right), patch(front, 0.5, side, not right),
        patch(ends[0], 1.0, side, not right), patch(ends[1], 1.0, side, right)], (0, 0, DEEP))


def loose_page(name, mat, seed):
    """One sheet. It lies on the right and the shader turns it to the left."""
    steps, sides = along_steps(36), 32
    rows = []
    for s in steps:
        rows.append([])
        for k in range(sides + 1):
            q = k / sides * 2 - 1
            long = LEAF - 0.0021 - 0.0003 * seed + wavy(q * TALL, seed * 5.1, 0.0008)
            # Soft round corners.
            long -= 0.0035 * max(0.0, (abs(q) - 0.955) / 0.045) ** 2
            tall = TALL - 0.0013 + wavy(s * LEAF, seed * 3.3 + (q > 0), 0.0005)
            rows[-1].append((s * long, q * tall, HALF, 0.5))
    return leaves_object(name, mat, [patch(rows, 0.0, 1, True)], (0, 0, DEEP))


def ribbon():
    """Comes up from the top of the spine, lies in the left fold and hangs out
    below. UV: across, and how far it hangs free, which the shader lets sway."""
    path = [(TALL + 0.0016, -0.0115), (TALL + 0.0018, -0.0040), (TALL + 0.0012, -0.0008), (TALL - 0.0010, 0.0003)]
    path += [(TALL - 0.0010 - (2 * TALL - 0.002) * i / 30, 0.0003) for i in range(1, 31)]
    end = -TALL
    path += [(end - 0.0012, 0.0002), (end - 0.0030, -0.0010), (end - 0.0052, -0.0038), (end - 0.0068, -0.0080)]
    for i in range(1, 15):
        t = i / 14
        path.append((end - 0.0068 - 0.0050 * math.sin(t * 2.6), -0.0080 - 0.050 * t))
    verts, uvs, faces, cols = [], [], [], 7
    length = 0.0
    for i, (y, drop) in enumerate(path):
        if i:
            length += math.dist(path[i], path[i - 1])
        share = min(max((TALL - y) / (2 * TALL), 0.0), 1.0)
        middle = 0.0120 + 0.0080 * share + 0.0012 * math.sin(share * 9)
        for k in range(cols):
            q = k / (cols - 1) * 2 - 1
            u = middle + q * RIB
            x, z = leaf(u, HALF)
            hang = drop
            if i == len(path) - 1:
                hang += 0.0065 * (1 - abs(q))  # Cut like a swallow's tail.
            verts.append((-x, y, z + hang))
            uvs.append((u, hang, length, k / (cols - 1)))
    faces = grid_faces(len(path), cols)
    obj = mesh_object("Ribbon", verts, faces, "ribbon", [(p[3], 1.0 - p[2] * 10) for p in uvs])
    mesh = obj.data
    second = mesh.uv_layers.new(name="Leaf")
    for loop in mesh.loops:
        u, hang, _, _ = uvs[loop.vertex_index]
        second.data[loop.index].uv = (u / LEAF, 1.0 - hang * 10)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj.location = (0, 0, DEEP)
    return obj


# --- Covers ---

def mirrored(obj):
    obj.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
    obj.data.flip_normals()
    return obj


def moved(obj, matrix):
    obj.data.transform(matrix)
    return obj


def flat_prism(name, mat, outline, z0, z1):
    """An outline from above, (x, y) or (x, y, radius), between two heights."""
    obj = prism(name, mat, outline, z0, z1)
    # prism pushes along X: turn (depth, a, b) into (a, b, depth).
    return moved(obj, Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1))))


def rivet(x, y, z, r=0.0017, down=True):
    rows = [(0.0006, r), (-0.0002, r)] + [(-0.0002 - r * 0.62 * math.sin(a), r * math.cos(a)) for a in (0.35, 0.7, 1.05, 1.35)]
    head = turned("Rivet", "metal", [(h if down else -h, s) for h, s in rows], (0, 0), "Y", 20)
    # From along Y to along Z.
    head = moved(head, Matrix(((1, 0, 0, x), (0, 0, 1, y), (0, 1, 0, z), (0, 0, 0, 1))))
    outward(head)
    return finish(head, 0.0)


def outward(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def corner(end):
    """A metal cap around an outer corner: a big scalloped plate outside, a
    narrow lip inside where the pages need the room."""
    x, y, lip, reach = COVER + 0.0009, COVER_TALL + 0.0009, 0.0034, 0.0290
    outline = [(x, y, 0.0034), (x - reach, y, 0.0012)]
    for i in range(0, 25):
        t = i / 24
        a = math.radians(90 - 90 * t)
        # A bay with a small point in its middle.
        r = 0.0225 - 0.0062 * math.exp(-((t - 0.5) / 0.085) ** 2)
        outline.append((x - reach + 0.0012 + r * math.cos(a) * 1.0 - 0.0002, y - reach + 0.0012 + r * math.sin(a)))
    outline.append((x, y - reach, 0.0012))
    outline = [(px, py * end, *rest) for px, py, *rest in outline]
    cap = flat_prism("Corner", "metal", outline, -BOARD - 0.0011, 0.0008)
    room = flat_prism("t", "metal", [(-0.05, -0.2), (COVER - lip, -0.2), (COVER - lip, 0.2), (-0.05, 0.2)], -BOARD * 0.5, 0.01)
    room2 = flat_prism("t", "metal", [(-0.05, -COVER_TALL + lip), (0.2, -COVER_TALL + lip), (0.2, COVER_TALL - lip), (-0.05, COVER_TALL - lip)],
                       -BOARD * 0.5, 0.01)
    # Only where both cuts agree is the inside of the board.
    mod = room.modifiers.new("both", "BOOLEAN")
    mod.operation, mod.solver, mod.object = "INTERSECT", "EXACT", room2
    room = apply(room)
    bpy.data.objects.remove(room2)
    parts = [finish(cut(cap, room), 0.0005, 3)]
    # A bead that follows the bay, and three rivets.
    bead = outline[2:-1]
    verts, sides = [], 10
    for i, (px, py) in enumerate(bead):
        a, b = Vector(bead[max(i - 1, 0)]), Vector(bead[min(i + 1, len(bead) - 1)])
        along = (b - a).normalized()
        out = Vector((-along.y, along.x)) * end
        for k in range(sides):
            t = k / sides * math.tau
            off = out * (0.0011 + 0.0006 * math.cos(t))
            verts.append((px + off.x, py + off.y, -BOARD - 0.0010 - 0.0006 * math.sin(t)))
    faces = grid_faces(len(bead), sides, closed=True) + [tuple(range(sides)), tuple(range(len(verts) - sides, len(verts)))]
    line = mesh_object("Bead", verts, faces, "metal")
    outward(line)
    parts.append(finish(line, 0.0))
    for px, py in ((x - 0.0062, y - 0.0062), (x - 0.0215, y - 0.0040), (x - 0.0040, y - 0.0215)):
        parts.append(rivet(px, py * end, -BOARD - 0.0011))
    return parts


def cover(side):
    """The right cover with its hinge at the origin; the left one is a mirror image."""
    nose = [(-BOARD * math.cos(a), -BOARD * math.sin(a)) for a in [math.pi / 2 * i / 8 for i in range(9)]]
    nose[0] = (-BOARD + 0.0001, -0.0003)
    board = section("Board", "leather", [(-0.0002, 0.0)] + nose + [(COVER, -BOARD), (COVER, 0.0)], -COVER_TALL, COVER_TALL)
    outward(board)
    parts = [finish(board, 0.0011, 4)]
    parts += corner(1) + corner(-1)
    if side > 0:
        # The knuckles that the clasp turns in.
        for y in (-0.0082, 0.0082):
            parts.append(finish(turned("Knuckle", "metal", [(y - 0.0021, 0.0016), (y + 0.0021, 0.0016)], (COVER + 0.0016, -BOARD / 2), sides=20), 0.0003, 2))
        plate = flat_prism("Plate", "metal", [(COVER - 0.013, -0.0068, 0.004), (COVER + 0.0012, -0.0106, 0.0008), (COVER + 0.0012, 0.0106, 0.0008), (COVER - 0.013, 0.0068, 0.004)],
                           -BOARD - 0.0009, -BOARD + 0.0004)
        parts.append(finish(plate, 0.0003, 2))
        parts += [rivet(COVER - 0.0075, y, -BOARD - 0.0009, 0.0014) for y in (-0.0042, 0.0042)]
        parts.append(finish(turned("Pin", "metal", [(-0.0112, 0.0008), (0.0112, 0.0008)], (COVER + 0.0016, -BOARD / 2), sides=14), 0.0002, 2))
    else:
        # The button that the clasp goes over.
        plate = section("Catch", "metal", rect(COVER - 0.0004, COVER + 0.0006, -BOARD + 0.0004, -0.0004, 0.0008), -0.0060, 0.0060)
        parts.append(finish(plate, 0.0003, 2))
        parts.append(finish(turned("Button", "metal", [
            (COVER, 0.0011), (COVER + 0.0024, 0.0011), (COVER + 0.0026, 0.0017), (COVER + 0.0033, 0.0017), (COVER + 0.0038, 0.0011)],
            (0.0, -BOARD / 2), "X", 20), 0.0002, 2))
    if side < 0:
        parts = [mirrored(p) for p in parts]
    obj = join("CoverRight" if side > 0 else "CoverLeft", parts)
    obj.location = (side * HALF, 0, DEEP)
    return obj


def clasp():
    """Points out from the right cover; at 90 degrees it lies over the pages."""
    span = 2 * HALF + BOARD
    outline = [(0.0012, 0.0056, 0.0006), (0.0060, 0.0056, 0.002), (0.0110, 0.0038, 0.004), (0.0170, 0.0066, 0.004), (0.0230, 0.0038, 0.004),
               (span - 0.0045, 0.0056, 0.003), (span + 0.0052, 0.0050, 0.0046)]
    outline += [(x, -y, r) for x, y, r in reversed(outline)]
    plate = flat_prism("Hasp", "metal", outline, -0.0007, 0.0008)
    hole = flat_prism("t", "metal", [(span + 0.0021 * math.cos(a), 0.0021 * math.sin(a)) for a in [math.tau * i / 28 for i in range(28)]], -0.01, 0.01)
    middle = flat_prism("t", "metal", [(0.0170 + 0.0026 * math.cos(a), 0.0026 * math.sin(a)) for a in [math.tau * i / 28 for i in range(28)]], -0.01, -0.0002)
    parts = [finish(cut(plate, hole, middle), 0.0003, 2)]
    parts.append(finish(turned("Barrel", "metal", [(-0.0058, 0.0016), (0.0058, 0.0016)], (0, 0), sides=20), 0.0003, 2))
    dome = [(-0.0002 - 0.0013 * math.sin(a), 0.0021 * math.cos(a)) for a in (0.0, 0.3, 0.6, 0.9, 1.2, 1.45)]
    stud = moved(turned("Stud", "metal", [(0.0002, 0.0021)] + dome, (0, 0), "Y", 24), Matrix(((1, 0, 0, 0.0170), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    outward(stud)
    parts.append(finish(stud, 0.0))
    return join("Clasp", parts)


def spine():
    """A round back with four raised bands over the cords. Its thin edges run on
    under the covers as the joint."""
    inner = HALF - BOARD - 0.0002
    ys = sorted(set([-COVER_TALL + 0.0004 + (2 * COVER_TALL - 0.0008) * i / 90 for i in range(91)]
                    + [b + d * 0.0010 for b in BANDS for d in range(-5, 6)]))
    xs = [math.sin(math.pi / 2 * k / 12) for k in range(-12, 13)]
    verts, rows = [], []
    for y in ys:
        end = max(0.0, abs(y) - (COVER_TALL - 0.0045)) / 0.0045
        lift = sum(math.exp(-(abs(y - b) / 0.0028) ** 3.2) for b in BANDS)
        # A rolled cap at the top and the bottom.
        roll = 0.0011 * math.exp(-((abs(y) - COVER_TALL + 0.0036) / 0.0020) ** 2) - 0.0022 * end ** 3
        ring = [(inner, -0.0002), (inner, -0.0016)]
        for s in reversed(xs):
            arch = math.sqrt(max(0.0, 1 - s * s))
            z = -BOARD * min(1.0, 0.42 + 0.58 * arch * 1.6) - BULGE * arch - (BAND * lift + roll) * min(1.0, arch * 1.7)
            ring.append((s * inner, z))
        ring += [(-inner, -0.0016), (-inner, -0.0002)]
        rows.append(ring)
        verts += [(x, y, z) for x, z in ring]
    cols = len(rows[0])
    faces = grid_faces(len(rows), cols, closed=True)
    faces += [tuple(range(cols)), tuple(range(len(verts) - cols, len(verts)))]
    back = mesh_object("Back", verts, faces, "leather")
    outward(back)
    mesh = back.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(50))
    layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in mesh.loops:
        x, y, z = mesh.vertices[loop.vertex_index].co
        lift = max(math.exp(-(abs(y - b) / 0.0016) ** 2) for b in BANDS)
        ends = max(0.0, abs(y) - (COVER_TALL - 0.005)) / 0.005
        layer.data[loop.index].color = (min(1.0, lift * 0.75 + ends * 0.8) if z < -BOARD else 0.0, 1.0, 0.0, 1.0)
    joint = section("Joint", "leather", rect(-HALF + 0.0002, HALF - 0.0002, -0.0013, -0.0002), -COVER_TALL + 0.0008, COVER_TALL - 0.0008)
    parts = [back, finish(joint, 0.0003, 2)]
    obj = join("Spine", parts)
    return moved(obj, Matrix.Translation((0, 0, DEEP)))


# --- What is written in it ---

PAGE_W, PAGE_H = 768, 1088
MM_X, MM_Y = 116.0, 164.0


def arc(cx, cy, r, start, stop, ry=None, steps=None):
    count = steps or max(6, int(abs(stop - start) / 18))
    return [(cx + r * math.cos(math.radians(start + (stop - start) * i / count)),
             cy + (ry or r) * math.sin(math.radians(start + (stop - start) * i / count))) for i in range(count + 1)]


def spiral(cx, cy, r, turns, start=0.0, inner=0.1):
    count = int(turns * 26)
    return [(cx + r * (inner + (1 - inner) * i / count) * math.cos(math.radians(start) + math.tau * turns * i / count),
             cy + r * (inner + (1 - inner) * i / count) * math.sin(math.radians(start) + math.tau * turns * i / count)) for i in range(count + 1)]


def dot(x, y):
    return [(x, y), (x + 0.02, y + 0.02)]


# The letters, invented for this book. Strokes in a box one high.
LETTERS = [
    [[(0.36, 0.0), (0.36, 0.72)], arc(0.36, 1.0, 0.28, 205, 335)],
    [arc(0.36, 0.5, 0.36, 60, 300, 0.5), dot(0.42, 0.5)],
    [arc(0.34, 0.68, 0.28, -40, 190), [(0.06, 0.64), (0.16, 0.0), (0.42, 0.10)]],
    [arc(0.32, 0.74, 0.22, 20, 270, 0.26), arc(0.32, 0.24, 0.24, 90, -160, 0.24)],
    [[(0.08, 0.96), (0.58, 0.72), (0.14, 0.40), (0.62, 0.04)]],
    [spiral(0.36, 0.52, 0.36, 1.6, 200)],
    [arc(0.30, 0.72, 0.22, 0, 360, 0.24), [(0.46, 0.54), (0.62, 0.20), (0.50, -0.22)]],
    [arc(0.36, 0.34, 0.32, 180, 0, 0.56), [(0.36, 0.0), (0.36, 0.42)]],
    [[(0.02, 0.88), (0.70, 0.94)], arc(0.36, 0.42, 0.20, 0, 360, 0.20)],
    [arc(0.10, 0.5, 0.26, -70, 70, 0.52), arc(0.66, 0.5, 0.26, 110, 250, 0.52), dot(0.38, 0.5)],
    [[(0.14, 1.10), (0.14, 0.14)], arc(0.34, 0.20, 0.20, 180, 380, 0.22), dot(0.42, 0.72)],
    [arc(0.18, 0.60, 0.16, 180, 0, 0.30), arc(0.50, 0.60, 0.16, 180, 360, 0.36), dot(0.18, 0.12)],
    [[(0.60, 0.98), (0.10, 0.48), (0.60, 0.42), (0.30, 0.0)]],
    [[(0.36, 1.0), (0.36, 0.30)], arc(0.18, 0.28, 0.18, 0, -200, 0.26), [(0.12, 0.70), (0.62, 0.58)]],
    [arc(0.34, 0.24, 0.30, 20, 200, 0.22), arc(0.34, 0.60, 0.30, 20, 200, 0.22), dot(0.34, 1.02)],
    [arc(0.40, 0.50, 0.34, 100, 262, 0.48), [(0.20, 0.52), (0.72, 0.60)], dot(0.62, 0.20)],
    [[(0.04, 0.0), (0.30, 0.96), (0.50, 0.36), (0.72, 0.80)]],
    [spiral(0.30, 0.70, 0.26, 1.2, 90), [(0.30, 0.44), (0.52, 0.0), (0.68, 0.12)]],
]


class Sheet:
    """A page to draw on, in millimetres from its lower left corner."""

    def __init__(self):
        self.ink = np.zeros((PAGE_H, PAGE_W))
        self.fire = np.zeros((PAGE_H, PAGE_W))  # Drawn with this it can burn.
        # The nib scratches and the ink runs into the paper.
        self.ragged = (noise(PAGE_H, PAGE_W, 270, 190, 2) - 0.5) * 0.13
        self.scale = PAGE_W / MM_X

    def line(self, points, width=0.42, burning=False, pen=True, strength=1.0):
        layers = (self.ink, self.fire) if burning else (self.ink,)
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            way = math.atan2(y1 - y0, x1 - x0)
            wide = width * (0.55 + 0.75 * abs(math.sin(way - 0.65))) if pen else width
            reach = wide + 0.4
            left, right = int((min(x0, x1) - reach) * self.scale), int((max(x0, x1) + reach) * self.scale) + 1
            low, high = int((min(y0, y1) - reach) * self.scale), int((max(y0, y1) + reach) * self.scale) + 1
            left, low, right, high = max(left, 0), max(low, 0), min(right, PAGE_W), min(high, PAGE_H)
            if left >= right or low >= high:
                continue
            px = (np.arange(left, right) + 0.5)[None, :] / self.scale - x0
            py = (np.arange(low, high) + 0.5)[:, None] / self.scale - y0
            dx, dy = x1 - x0, y1 - y0
            t = np.clip((px * dx + py * dy) / max(dx * dx + dy * dy, 1e-9), 0, 1)
            far = np.hypot(px - dx * t, py - dy * t) + self.ragged[low:high, left:right]
            cover = np.clip((wide / 2 - far) * self.scale + 0.5, 0, 1) * strength
            for layer in layers:
                np.maximum(layer[low:high, left:right], cover, out=layer[low:high, left:right])

    def letter(self, which, x, y, size, turn=0.0, width=0.42, burning=False):
        c, s = math.cos(turn), math.sin(turn)
        for part in LETTERS[which % len(LETTERS)]:
            pts = [((px * 0.9 - 0.0) * size, py * size) for px, py in part]
            self.line([(x + a * c - b * s, y + a * s + b * c) for a, b in pts], width, burning)

    def text(self, x0, x1, top, lines, size=2.7, gap=5.6, burn=()):
        """Words of letters, set to both margins."""
        for row in range(lines):
            y = top - size - row * gap
            x = x0
            last = row == lines - 1
            while x < x1 - (24 if last else 3):
                count = int(random.integers(2, 7))
                for _ in range(count):
                    if x > x1 - size * 0.7:
                        break
                    tilt = random.normal(0, 0.03)
                    self.letter(int(random.integers(0, len(LETTERS))), x + random.normal(0, 0.05), y + random.normal(0, 0.10),
                                size * random.uniform(0.92, 1.06), tilt, 0.40, row in burn)
                    x += size * 0.80
                x += size * 0.62

    def circle(self, x, y, r, width=0.35, burning=False, start=0, stop=360, strength=1.0):
        self.line(arc(x, y, r, start, stop, steps=max(12, int(r * 5 * abs(stop - start) / 360))), width, burning, False, strength)

    def ring_of_letters(self, x, y, r, count, size, burning=False, first=0):
        for i in range(count):
            a = math.pi / 2 - math.tau * i / count
            turn = a - math.pi / 2
            px, py = x + r * math.cos(a), y + r * math.sin(a)
            px -= 0.34 * size * math.cos(turn)
            py -= 0.34 * size * math.sin(turn)
            self.letter(first + i * 5, px, py, size, turn, 0.42, burning)

    def flame(self, x, y, size, width=0.45, burning=True, lean=0.0):
        """A tongue of fire with a curl in it."""
        def side(sign, big):
            pts = []
            for i in range(31):
                t = i / 30
                wide = big * 0.52 * math.sin(math.pi * t ** 0.62) * (1 - 0.35 * t)
                pts.append((x + sign * wide + (0.16 * math.sin(t * 4.2) + lean * t) * big * t, y + big * 1.55 * t))
            return pts
        for sign in (1, -1):
            self.line(side(sign, size), width, burning)
            self.line([(px, py + size * 0.12) for px, py in side(sign, size * 0.58)], width * 0.7, burning)
        self.line(spiral(x, y + size * 0.42, size * 0.15, 1.5, 270), width * 0.7, burning)


def great_circle(p):
    """The wheel: nine fires around a turning heart."""
    x, y = 55.0, 92.0
    for r, w in ((44.0, 0.55), (42.6, 0.25), (34.6, 0.30), (33.6, 0.45)):
        p.circle(x, y, r, w, r in (44.0, 33.6))
    p.ring_of_letters(x, y, 36.4, 27, 4.4, True)
    # Curved spokes that miss the middle, so that the wheel seems to turn.
    for i in range(9):
        a = math.tau * i / 9 + math.pi / 2
        pts = []
        for k in range(17):
            t = k / 16
            r = 33.6 - 22.0 * t
            b = a + 1.15 * t * t
            pts.append((x + r * math.cos(b), y + r * math.sin(b)))
        p.line(pts, 0.55, True)
        b = a + math.tau / 18
        p.circle(x + 25.6 * math.cos(b), y + 25.6 * math.sin(b), 2.7, 0.35)
        p.line([(x + 25.6 * math.cos(b) - 0.3, y + 25.6 * math.sin(b)), (x + 25.6 * math.cos(b) + 0.3, y + 25.6 * math.sin(b))], 1.3, True)
        c = a + 0.02
        p.line([(x + 44.8 * math.cos(c), y + 44.8 * math.sin(c)), (x + 48.4 * math.cos(c), y + 48.4 * math.sin(c))], 0.5)
    p.circle(x, y, 11.6, 0.5, True)
    p.circle(x, y, 10.6, 0.22)
    p.flame(x, y - 6.6, 8.6, 0.6)
    p.text(14, 98, 154.0, 1, 3.4, 6.0, (0,))
    p.text(12, 98, 40.0, 5, 2.5, 5.3)


def first_words(p):
    """A page of writing with a great first letter."""
    p.text(20, 104, 153.0, 1, 3.8, 6.0, (0,))
    p.line([(20, 144.6), (104, 144.9)], 0.35)
    p.line([(20, 143.7), (104, 143.9)], 0.2)
    # The box of the first letter, with vines of flame.
    for inset, w in ((0.0, 0.5), (1.1, 0.22)):
        a, b, c, d = 20 + inset, 44 - inset, 114 + inset, 140 - inset
        p.line([(a, c), (b, c), (b, d), (a, d), (a, c)], w, False, False)
    p.flame(32, 117.2, 12.4, 0.95)
    for sx in (1, -1):
        for sy in (0, 1):
            p.line(spiral(32 + sx * 8.4, 118.4 + sy * 17.6, 2.3, 1.4, 90 + 90 * sx), 0.32)
    p.text(47, 104, 140.6, 5, 2.7, 5.5)
    p.text(20, 104, 111.5, 6, 2.7, 5.6, (2,))
    # A row of the four states of a fire.
    for i in range(4):
        cx = 29.5 + i * 21.6
        p.circle(cx, 63.5, 8.6, 0.4)
        p.circle(cx, 63.5, 7.7, 0.2)
        p.flame(cx, 58.6, 2.4 + i * 1.25, 0.42, True, 0.12)
        p.letter(3 + i * 4, cx - 1.0, 49.4, 3.0)
        if i < 3:
            p.line([(cx + 9.2, 63.5), (cx + 12.3, 63.5)], 0.3, False, False)
    p.text(20, 104, 44.0, 5, 2.7, 5.6)
    p.letter(5, 9.0, 88.0, 4.2)
    p.line([(8, 85), (15, 86)], 0.3)


def anatomy(p):
    """One great flame, taken apart, with notes."""
    x = 57.0
    p.text(16, 98, 154.0, 2, 2.8, 5.6)
    p.flame(x, 58.0, 38.0, 0.85)
    for i, (h, sx) in enumerate(((66, 1), (80, -1), (94, 1), (106, -1))):
        there = x + sx * (30 if i < 2 else 26)
        p.line([(x + sx * 6, h), (there, h + 3)], 0.24, False, False)
        p.circle(x + sx * 5.2, h, 0.8, 0.3)
        p.text(there if sx > 0 else there - 13, there + 13 if sx > 0 else there, h + 6, 2, 2.0, 3.6)
    p.circle(x, 84.0, 47.0, 0.28, False, 200, 340)
    p.circle(x, 84.0, 48.6, 0.45, False, 206, 334)
    p.text(16, 98, 32.0, 4, 2.6, 5.4, (1,))


def two_columns(p):
    p.text(16, 104, 154.0, 1, 3.6, 6.0, (0,))
    p.text(16, 57, 143.0, 20, 2.3, 4.7, (6, 13))
    p.line([(60, 143), (60.3, 48)], 0.3)
    p.text(63, 104, 143.0, 9, 2.3, 4.7)
    for i in range(6):
        p.circle(83.5, 82.0, 4.0 + 2.2 * i, 0.3 if i % 2 else 0.5, i in (1, 4), 20 * i, 20 * i + 285)
    p.flame(83.5, 79.2, 3.6, 0.5)
    p.text(63, 104, 62.0, 3, 2.3, 4.7)
    p.line([(16, 45.5), (104, 45.0)], 0.4)
    p.ring_of_letters(60, 27.0, 11.0, 12, 3.4, True, 3)
    p.circle(60, 27.0, 9.6, 0.45, True)
    p.circle(60, 27.0, 16.4, 0.3)
    p.line(spiral(60, 27.0, 7.6, 2.6, 0), 0.5, True)


def paths_of_sparks(p):
    """How sparks wander between five bowls of fire."""
    p.text(12, 98, 154.0, 3, 2.6, 5.4)
    spots = [(28, 118), (78, 112), (52, 86), (26, 58), (84, 60)]
    for i, (ax, ay) in enumerate(spots):
        for bx, by in spots[i + 1:]:
            far = math.hypot(bx - ax, by - ay)
            if far > 52:
                continue
            pts = [(ax + (bx - ax) * t + 4 * math.sin(math.pi * t) * (by - ay) / far, ay + (by - ay) * t - 4 * math.sin(math.pi * t) * (bx - ax) / far)
                   for t in [k / 24 for k in range(4, 21)]]
            for k in range(0, len(pts) - 1, 2):
                p.line(pts[k:k + 2], 0.42, False, False)
    for i, (ax, ay) in enumerate(spots):
        p.circle(ax, ay, 8.4 if i != 2 else 11.0, 0.5, True)
        p.circle(ax, ay, 7.3 if i != 2 else 9.8, 0.22)
        p.flame(ax, ay - (4.4 if i != 2 else 6.4), 5.2 if i != 2 else 7.6, 0.5)
    p.text(12, 98, 42.0, 5, 2.6, 5.5, (3,))


def last_words(p):
    p.text(20, 104, 153.0, 1, 3.4, 6.0, (0,))
    p.text(20, 104, 144.0, 9, 2.7, 5.6, (4,))
    x, y = 62.0, 68.0
    p.circle(x, y, 23.0, 0.5, True)
    p.circle(x, y, 21.8, 0.22)
    for i in range(7):
        a = math.tau * i / 7 + 0.3
        p.flame(x + 14.2 * math.cos(a), y + 14.2 * math.sin(a) - 2.4, 3.4, 0.42)
        p.line([(x + 6.6 * math.cos(a), y + 6.6 * math.sin(a)), (x + 9.8 * math.cos(a), y + 9.8 * math.sin(a))], 0.4)
    p.line(spiral(x, y, 5.4, 2.2, 40), 0.55, True)
    p.text(20, 104, 39.0, 4, 2.7, 5.6)


def blur(image, size):
    kernel = np.exp(-(np.arange(-int(size * 3), int(size * 3) + 1) / size) ** 2 / 2)
    kernel /= kernel.sum()
    image = np.apply_along_axis(lambda row: np.convolve(row, kernel, "same"), 1, image)
    return np.apply_along_axis(lambda col: np.convolve(col, kernel, "same"), 0, image)


def page_texture():
    """All pages in one picture, three beside each other and two rows. Red: ink,
    green: ink that can burn, blue: the shine around that, alpha: the paper."""
    # In the order of reading, from the lower left: a left page, a right page and
    # so on. After the last the first follows again, so the book never ends.
    makers = [great_circle, first_words, anatomy, two_columns, paths_of_sparks, last_words]
    sheets = []
    for make in makers:
        sheet = Sheet()
        make(sheet)
        sheets.append(sheet)
    cells = []
    for i, sheet in enumerate(sheets):
        inside_left = i % 2 == 1  # Where the fold of the book is.
        behind = sheets[(i + 1 if inside_left else i - 1) % 6]
        x = np.linspace(0, MM_X, PAGE_W)[None, :]
        y = np.linspace(0, MM_Y, PAGE_H)[:, None]
        broad, fine = noise(PAGE_H, PAGE_W, 7, 5, 5), noise(PAGE_H, PAGE_W, 120, 90, 3)
        out = MM_X - x if inside_left else x
        edge = np.minimum(out, np.minimum(y, MM_Y - y)) + (noise(PAGE_H, PAGE_W, 26, 18, 4) - 0.5) * 9
        tone = 0.80 + (broad - 0.5) * 0.42 + (fine - 0.5) * 0.12
        tone -= 0.34 * np.exp(-np.clip(edge, 0, None) / 4.5) + 0.20 * np.exp(-np.clip(edge, 0, None) / 1.1)
        # A thumb has turned this corner for a hundred years.
        tone -= 0.16 * np.exp(-(((out - 6) / 13) ** 2 + ((y - 12) / 17) ** 2))
        # Dried water, with a dark rim.
        cx, cy, r = random.uniform(20, 96), random.uniform(20, 140), random.uniform(13, 26)
        far = np.hypot(x - cx, (y - cy) * 0.8) + (noise(PAGE_H, PAGE_W, 9, 7, 3) - 0.5) * 17
        tone -= 0.05 * step(r, r - 2.5, far) + 0.09 * np.exp(-((far - r) / 0.8) ** 2)
        for _ in range(46):  # Brown spots of age.
            sx, sy, sr = random.uniform(0, MM_X), random.uniform(0, MM_Y), random.uniform(0.25, 1.0) ** 2
            tone -= random.uniform(0.04, 0.16) * np.exp(-((x - sx) ** 2 + (y - sy) ** 2) / (sr * sr))
        tone -= 0.075 * blur(behind.ink[:, ::-1], 1.6)  # The other side shows through.
        worn = 0.62 + 0.38 * step(0.30, 0.62, noise(PAGE_H, PAGE_W, 44, 32, 4))
        halo = np.clip(blur(sheet.fire, 6.0) * 1.5 + blur(sheet.fire, 17.0) * 1.2, 0, 1)
        cells.append(np.stack([sheet.ink * worn, sheet.fire, halo, np.clip(tone, 0, 1)], axis=-1))
    write_png("grimoire_pages", np.vstack([np.hstack(cells[:3]), np.hstack(cells[3:])]))


# --- Surfaces ---

def tiling(size, low, high, slope, stretch=1.0):
    """Noise that repeats without a seam, spread evenly from 0 to 1."""
    f = np.fft.fftfreq(size) * size
    far = np.hypot(f[None, :] * stretch, f[:, None])
    strength = np.where((far >= low) & (far <= high), 1 / np.maximum(far, 1) ** slope, 0)
    wave = np.fft.ifft2(np.fft.fft2(random.normal(size=(size, size))) * strength).real
    return np.clip(wave / wave.std() * 0.19 + 0.5, 0, 1)


def wrapped_normal(height, strength):
    du = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    dv = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    n = np.stack([-du * strength, -dv * strength, np.ones_like(du)], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def leather_textures():
    """Goat skin: pebbles of all sizes with creases between them."""
    n = 1024
    count = 2600
    spots = random.uniform(0, n, (count, 2))
    first, second = np.full((n, n), 1e9), np.full((n, n), 1e9)
    own = np.zeros((n, n))
    reach = 46
    for i, (sx, sy) in enumerate(spots):
        cols, rows = np.arange(int(sx) - reach, int(sx) + reach + 1), np.arange(int(sy) - reach, int(sy) + reach + 1)
        far = np.hypot(cols[None, :] + 0.5 - sx, (rows[:, None] + 0.5 - sy) * 1.25)
        area = np.ix_(rows % n, cols % n)
        a, b, o = first[area], second[area], own[area]
        near = far < a
        second[area] = np.where(near, a, np.minimum(b, far))
        first[area] = np.where(near, far, a)
        own[area] = np.where(near, (i * 0.618) % 1.0, o)
    gap = np.clip((second - first) / 9.0, 0, 1)
    pebble = gap * (2 - gap)
    folds = 1 - np.clip(np.abs(tiling(n, 2, 24, 1.3) - 0.5) / 0.035, 0, 1)
    pores = step(0.72, 0.86, tiling(n, 60, 260, 0.2))
    height = pebble * (0.8 + 0.35 * own) - folds * 0.55 - pores * 0.20 + tiling(n, 1, 30, 1.4) * 0.8
    write_png("grimoire_leather_normal", wrapped_normal(height, 5.0))
    clouds = tiling(n, 1, 40, 1.5)
    write_png("grimoire_leather", np.stack([np.clip(pebble * (0.85 + 0.15 * own) * (1 - 0.6 * folds), 0, 1), clouds,
                                            np.clip(tiling(n, 3, 200, 0.9, 6.0), 0, 1)], axis=-1))
    paper = tiling(512, 20, 256, 0.7) * 0.6 + tiling(512, 8, 160, 0.8, 5.0) * 0.5
    write_png("grimoire_paper_normal", wrapped_normal(paper, 1.7))


def cover_textures():
    """What is pressed into the covers: a double frame, corner flames and the
    wheel from the book. Red: grooves, green: grooves that can burn, blue: scuffs."""
    global PAGE_W, PAGE_H, MM_X, MM_Y
    PAGE_W, PAGE_H, MM_X, MM_Y = 1024, 1464, 121.0, 173.0
    p = Sheet()
    p.ragged *= 0.5
    for inset, w in ((8.0, 1.1), (10.6, 0.5), (24.0, 0.8)):
        a, b, c, d = inset + 2, MM_X - inset, inset, MM_Y - inset
        p.line([(a, c), (b, c), (b, d), (a, d), (a, c)], w, False, False)
    # Leaves of fire between the frames.
    for i in range(9):
        p.flame(18.0, 32.0 + i * 13.0, 5.0, 0.6, False)
        p.flame(104.5, 32.0 + i * 13.0, 5.0, 0.6, False)
    x, y = 61.0, MM_Y / 2
    for r, w in ((32.0, 1.2), (30.0, 0.5), (22.0, 0.9)):
        p.circle(x, y, r, w, r > 31)
    p.ring_of_letters(x, y, 23.8, 18, 5.0, True, 2)
    for i in range(9):
        a = math.tau * i / 9 + math.pi / 2
        p.line([(x + (21.4 - 12.5 * t) * math.cos(a + 1.1 * t * t), y + (21.4 - 12.5 * t) * math.sin(a + 1.1 * t * t))
                for t in [k / 14 for k in range(15)]], 0.8, True)
    p.circle(x, y, 8.6, 0.8, True)
    p.flame(x, y - 4.9, 6.4, 0.8)
    for sy in (-1, 1):
        for sx in (-1, 1):
            p.line(spiral(x + sx * 24.0, y + sy * 46.0, 6.0, 2.1, 90 - 90 * sx), 0.7)
            p.line(spiral(x + sx * 9.0, y + sy * 41.0, 3.6, 1.7, 90 + 90 * sx), 0.7)
        p.flame(x, y + sy * 47.0 - 5.5, 7.0, 0.8, False)
    groove = blur(p.ink, 1.3)
    scuffs = noise(PAGE_H, PAGE_W, 11, 8, 6)
    scratch = np.zeros((PAGE_H, PAGE_W))
    q = Sheet()
    for _ in range(70):
        sx, sy, a, long = random.uniform(5, 116), random.uniform(5, 168), random.uniform(0, math.tau), random.uniform(3, 17)
        q.line([(sx + long * t * math.cos(a + 0.2 * t), sy + long * t * math.sin(a + 0.2 * t)) for t in (0, 0.3, 0.6, 1)],
               random.uniform(0.10, 0.24), False, False, random.uniform(0.25, 0.9))
    scratch = q.ink
    height = -groove * 1.0 - scratch * 0.16 + (noise(PAGE_H, PAGE_W, 9, 6, 3) - 0.5) * 1.6
    write_png("grimoire_cover_normal", normal_map(height, 3.6))
    write_png("grimoire_cover", np.stack([groove, blur(p.fire, 0.8), np.clip(scuffs * 0.75 + scratch * 0.45, 0, 1)], axis=-1))


def fire_texture():
    """For the flames in weapons/effects: red wide licks, green fine ones, blue specks."""
    n = 256
    licks = tiling(n, 2, 14, 1.2)
    fine = tiling(n, 6, 60, 1.1)
    specks = np.zeros((n, n))
    gx, gy = np.meshgrid(np.arange(n), np.arange(n))
    for sx, sy in random.uniform(0, n, (34, 2)):
        dx, dy = (gx - sx + n / 2) % n - n / 2, (gy - sy + n / 2) % n - n / 2
        specks = np.maximum(specks, np.exp(-(dx * dx + dy * dy * 0.5) / random.uniform(1.6, 5.0)))
    write_png(os.path.join("..", "..", "weapons", "effects", "fire_noise"), np.stack([licks, fine, specks], axis=-1))


reset()
covers = [cover(-1), cover(1)]
hasp = clasp()
back = spine()
metal = covers + [hasp, back]
# How deep in shade a place is, once with the pages there and the clasp out of the way.
hasp.location = (0, 0, 1)
pages = [pile("PagesLeft", "pages", 0), pile("PagesRight", "pages", 1)]
for obj in metal:
    place = obj.matrix_world.copy() if obj.name in ("Spine",) else Matrix.Translation(obj.location)
    obj.data.transform(place)
solid = []
for obj in pages:
    copy = link(obj.copy())
    copy.data = obj.data.copy()
    copy.data.transform(Matrix.Translation(obj.location))
    solid.append(copy)
bake_openness(metal + solid, 0.012, 24)
for obj in solid:
    bpy.data.objects.remove(obj)
for obj in metal:
    if obj.name != "Spine":
        obj.data.transform(Matrix.Translation(-obj.location))
hasp.parent = covers[1]
hasp.location = (COVER + 0.0016, 0, -BOARD / 2)
objects = metal + pages + [loose_page("Page1", "page", 1), loose_page("Page2", "page", 2), ribbon()]
for obj in objects:
    layers = obj.data.color_attributes
    if "Wear" in layers:
        layers.active_color = layers["Wear"]
save("grimoire", objects)
if "--no-textures" not in sys.argv:
    page_texture()
    leather_textures()
    cover_textures()
    fire_texture()
