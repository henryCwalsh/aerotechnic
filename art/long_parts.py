"""What the rifle, the shotgun and the sniper rifle share: rounded parts with even
shading, and the small things that fill them: screws, pins, knurls, rails, lettering.

Every gun is written twice: in full for your own hands, and as <name>_light.glb for
everybody who sees it in the world, see WorldLook.
Vertex colour: red = worn edge, green = open to light, blue = rubbed by hands.
"""
import re

from pistol_parts import *

UP, AHEAD = Vector((0, 0, 1)), Vector((0, 1, 0))
# Parts smaller than this are left out of the light version, in metres.
TINY = 0.0062


def soft(points, steps=0):
    """Corners rounded with few steps, the more the wider they are."""
    wide = max((p[2] for p in points if len(p) > 2), default=0.0)
    return fillet(points, steps or (1 if wide < 0.0012 else 2 if wide < 0.0030 else 3))


def slab(mat, outline, x0, x1=None, name="Slab"):
    """Side profile with soft corners. One x: as far to both sides."""
    return prism(name, mat, soft(outline), *((-x0, x0) if x1 is None else (min(x0, x1), max(x0, x1))))


def bar(mat, outline, y0, y1, name="Bar"):
    """Cross-section (x, z) with soft corners, along the barrel."""
    return section(name, mat, soft(outline), y0, y1)


def mirror(outline):
    """The right half of a cross-section, from the bottom up, and its other side."""
    return outline + [(-p[0], *p[1:]) for p in reversed(outline)]


def pocket(outline, side, x0, x1=0.06):
    """A tool that cuts into one side, down to x0."""
    return slab("steel", outline, *between(side, x0, x1))


def pockets(outline, x0, x1=0.06):
    return [pocket(outline, side, x0, x1) for side in (1, -1)]


def box(x0, x1, y0, y1, z0, z1):
    return prism("t", "steel", rect(y0, y1, z0, z1), x0, x1)


def sink(at, way, r, deep, sides=20):
    """A tool: a round hole."""
    return put(turned("t", "steel", [(-deep, r), (0.02, r)], axis="Y", sides=sides), at, way)


def milled(outline, at, way, deep):
    """A tool for a slanted side: outline is (along the barrel, up the slant) from at."""
    part = from_above("t", "steel", soft([(-p[1], p[0], *p[2:]) for p in outline]), -deep, 0.01)
    way = Vector(way).normalized()
    side = AHEAD.cross(way).normalized()
    if side.z > 0:
        part.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
        part.data.flip_normals()
    part.data.transform(Matrix.Translation(Vector(at)) @ Matrix((side, AHEAD, way)).transposed().to_4x4())
    return part


def put(part, at, way, spin=0.0):
    """Moves a part made around the origin: its Y points along way."""
    turn = AHEAD.rotation_difference(Vector(way)).to_matrix().to_4x4()
    part.data.transform(Matrix.Translation(Vector(at)) @ turn @ Matrix.Rotation(spin, 4, "Y"))
    return part


def _round(obj, width, segments, angle, mat):
    obj.data.materials.append(material(mat))
    mod = obj.modifiers.new("bevel", "BEVEL")
    mod.width, mod.segments, mod.material = width, segments, len(obj.data.materials) - 1
    mod.limit_method, mod.angle_limit = "ANGLE", math.radians(angle)
    mod.use_clamp_overlap = True
    return apply(obj)


def _round_cuts(obj, width, angle, mat):
    """Rounds what a cut left sharp, each edge only as far as there is room around it.
    The usual limit takes the worst place for all of them, which leaves razor edges."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # In triangles first: welding breaks big faces with holes.
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00003)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.4), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    weights = bm.edges.layers.float.new("bevel_weight_edge")
    bend = math.radians(angle)
    hard = {e for e in bm.edges if e.is_manifold and e.calc_face_angle(0.0) > bend}
    room = {}
    for v in bm.verts:
        mine = [e for e in v.link_edges if e in hard]
        if not mine:
            continue
        least = 1.0
        for e in v.link_edges:
            way = (e.other_vert(v).co - v.co).normalized()
            # The next piece of a curve takes no room.
            if e in hard and len(mine) == 2 and any(way.dot((o.other_vert(v).co - v.co).normalized()) < -0.8 for o in mine if o is not e):
                continue
            busy = any(o in hard for o in e.other_vert(v).link_edges)
            least = min(least, e.calc_length() * (0.42 if busy else 0.8))
        room[v] = least
    for e in hard:
        limit = min(room[v] for v in e.verts) / width
        e[weights] = min(1.0, limit) if limit * width > 0.00004 else 0.0
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.append(material(mat))
    mod = obj.modifiers.new("bevel", "BEVEL")
    mod.width, mod.segments, mod.material = width, 1, len(obj.data.materials) - 1
    mod.limit_method, mod.use_clamp_overlap = "WEIGHT", False
    obj = apply(obj)
    obj.data.attributes.remove(obj.data.attributes["bevel_weight_edge"])
    return obj


def _split(bm, grid):
    for axis in range(3):
        places = [v.co[axis] for v in bm.verts]
        low, high = min(places), max(places)
        count = int((high - low) / grid)
        for i in range(1, count):
            at, way = Vector(), Vector()
            at[axis], way[axis] = low + (high - low) * i / count, 1
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.00002, plane_co=at, plane_no=way)


def shape(obj, bevel=0.0012, tools=(), small=0.0004, segments=2, grid=0.0, sharp=50):
    """Rounds the whole shape first and the edges of the cuts after, finer. grid cuts
    big sides into squares, so that shade and rubbed places can change across them."""
    if bevel > 0:
        obj = _round(obj, bevel, segments, 28, "worn")
    first = len(obj.data.materials)
    if tools:
        obj = cut(obj, *tools)
        if small > 0:
            obj = _round_cuts(obj, small, 50, "cut_worn")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if grid:
        _split(bm, grid)
        if any(e.is_boundary for e in bm.edges):  # A face with many bays was lost: split triangles instead.
            bm.clear()
            bm.from_mesh(obj.data)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
            _split(bm, grid)
    if any(e.is_boundary for e in bm.edges):
        print("HOLE in", obj.name, [tuple(round(c * 1000) for c in e.verts[0].co) for e in bm.edges if e.is_boundary][:6])
    bm.to_mesh(obj.data)
    bm.free()
    mesh = obj.data
    wear = [0.0] + [1.0] * (first - 1) + [0.55] * (len(mesh.materials) - first)
    layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for poly in mesh.polygons:
        for loop in poly.loop_indices:
            layer.data[loop].color = (wear[poly.material_index], 1.0, 0.0, 1.0)
        poly.material_index = 0
    while len(mesh.materials) > 1:
        mesh.materials.pop(index=1)
    smooth(obj, sharp)
    return obj


def even_normals(obj, sharp=None):
    """Big faces keep their own direction, and only the rounded edges between them bend."""
    if sharp:
        smooth(obj, sharp)
    mod = obj.modifiers.new("normals", "WEIGHTED_NORMAL")
    mod.weight, mod.keep_sharp = 70, True
    return apply(obj)


def outwards(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def rows_object(name, mat, verts, rows, sides, wear, ends=(False, False), sharp=50):
    """A closed tube of points, row after row. wear is one value per row of points."""
    faces = grid_faces(rows, sides, closed=True)
    if ends[0]:
        faces.append(tuple(reversed(range(sides))))
    if ends[1]:
        faces.append(tuple((rows - 1) * sides + k for k in range(sides)))
    obj = mesh_object(name, verts, faces, mat)
    outwards(obj)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        layer.data[loop.index].color = (wear[loop.vertex_index // sides], 1.0, 0.0, 1.0)
    smooth(obj, sharp)
    return obj


def lathe(mat, rows, centre=(0.0, 0.0), axis="Y", sides=32, tools=(), bevel=0.0004, small=0.0003, name="Lathe"):
    return shape(turned(name, mat, rows, centre, axis, sides), bevel, tools, small, 1)


def ring(mat, loop, centre=(0.0, 0.0), axis="Y", sides=40, tools=(), bevel=0.0004, small=0.0003, name="Ring"):
    """A lathe part with a hole: loop is a closed line of (position, radius)."""
    verts = []
    for pos, r in loop:
        for k in range(sides):
            a = k / sides * math.tau
            u, v = centre[0] + r * math.cos(a), centre[1] + r * math.sin(a)
            verts.append((u, pos, v) if axis == "Y" else (pos, u, v))
    n = len(loop)
    faces = [tuple((r % n) * sides + c for r, c in f) for i in range(n) for k in range(sides)
             for f in [((i, k), (i, (k + 1) % sides), (i + 1, (k + 1) % sides), (i + 1, k))]]
    obj = mesh_object(name, verts, faces, mat)
    outwards(obj)
    return shape(obj, bevel, tools, small, 1)


def stud(at, way=(1, 0, 0), r=0.0032, kind="hex", mat="steel", high=0.0012, spin=0.3):
    """The head of a screw (hex, slot, star), a solid pin or a rolled one, seen from way."""
    hole, deep = {"hex": (0.52, 0.0016), "slot": (0.86, 0.0009), "star": (0.55, 0.0014), "roll": (0.55, 0.0018), "pin": (0.0, 0.0)}[kind]
    count = 18 if r > 0.0022 or kind == "hex" else 12
    angles = [k * math.tau / count for k in range(count)]
    if kind == "slot":
        narrow = math.atan(0.20)
        angles = sorted([k * math.tau / 12 for k in range(12) if k % 6] + [a % math.tau for m in (0, math.pi) for a in (m - narrow, m + narrow)])
    elif kind == "star":
        angles = [k * math.tau / 24 for k in range(24)]

    def inner(a):
        if kind == "hex":
            return hole * math.cos(math.pi / 6) / math.cos(a % (math.pi / 3) - math.pi / 6)
        if kind == "slot":
            return min(hole / max(abs(math.cos(a)), 1e-6), hole * 0.20 / max(abs(math.sin(a)), 1e-6))
        return hole * (0.86 + 0.14 * math.cos(6 * a)) if kind == "star" else hole

    lines = [(-0.0015, lambda a: 1.0, 0.0), (high * 0.62, lambda a: 1.0, 0.7), (high, lambda a: 0.86, 0.7)]
    if kind == "pin":
        lines.append((high * 1.15, lambda a: 0.4, 0.2))
    else:
        lines += [(high, lambda a: inner(a) * 1.10, 0.5), (high - 0.0002, inner, 0.3), (high - deep, inner, 0.0)]
    verts = [(r * f(a) * math.cos(a), h, r * f(a) * math.sin(a)) for h, f, _ in lines for a in angles]
    part = rows_object("Stud", mat, verts, len(lines), len(angles), [w for *_, w in lines], ends=(False, True), sharp=60)
    return put(part, at, way, spin)


def studs(x, places, r=0.0032, kind="hex", **more):
    """The same on both sides of the gun."""
    return [stud((side * x, y, z), (side, 0, 0), r, kind, spin=0.3 + 1.7 * i + side, **more)
            for side in (1, -1) for i, (y, z) in enumerate(places)]


def knurled(mat, p0, p1, r, at=(0, 0, 0), way=(0, 1, 0), sides=36, rows=7, deep=0.0005, straight=False, bore=0.0):
    """A knob from p0 to p1 along way. Diamonds, or straight grooves. bore leaves
    the ends open, for a band around something."""
    rim = 2.2 * deep
    lines = [(p0, r - rim, 0.4)]
    count = 2 if straight else rows
    lines += [(p0 + rim + (p1 - p0 - 2 * rim) * i / (count - 1), None, 0.0) for i in range(count)]
    lines += [(p1, r - rim, 0.4)]
    verts, worn = [], []
    for i, (p, fixed, wear) in enumerate(lines):
        for k in range(sides):
            a = k / sides * math.tau
            low = fixed is None and (k + (0 if straight else i)) % 2
            radius = fixed or (r - deep if low else r)
            verts.append((radius * math.cos(a), p, radius * math.sin(a)))
            worn.append(wear if fixed else 0.0 if low else 0.85)
    faces = []
    for i in range(len(lines) - 1):
        for k in range(sides):
            a, b, c, d = i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k
            faces += [(a, b, c), (a, c, d)] if (i + k) % 2 else [(a, b, d), (b, c, d)]
    if not bore:
        faces += [tuple(reversed(range(sides))), tuple((len(lines) - 1) * sides + k for k in range(sides))]
    obj = mesh_object("Knurl", verts, faces, mat)
    outwards(obj)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        layer.data[loop.index].color = (worn[loop.vertex_index], 1.0, 0.0, 1.0)
    smooth(obj, 24 if not straight else 18)
    return put(obj, at, way)


def comb(mat, count, pitch, tooth, half, high, at, way, edge=0.0005, foot=0.0006):
    """Ribs across Y in one piece, half wide to both sides, standing on the plane that
    looks along way, first one at at."""
    line = []
    for i in range(count):
        y = i * pitch
        line += [(y - edge, 0.0, 0.0), (y + edge, high, 0.7), (y + tooth - edge, high, 0.7), (y + tooth + edge, 0.0, 0.0)]
    across = [(-half, -foot), (-half + edge, 0.0), (half - edge, 0.0), (half, -foot)]
    verts, worn = [], []
    for y, h, w in line:
        for k, (x, low) in enumerate(across):
            verts.append((x, y, h + low if k in (1, 2) else low))
            worn.append(w if k in (1, 2) else 0.0)
    faces = [f[::-1] for f in grid_faces(len(line), 4)]
    obj = mesh_object("Comb", verts, faces, mat)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in obj.data.loops:
        layer.data[loop.index].color = (worn[loop.vertex_index], 1.0, 0.0, 1.0)
    if sum(p.normal.z for p in obj.data.polygons) < 0:
        obj.data.flip_normals()
    smooth(obj, 60)
    out = Vector(way).normalized()
    side = AHEAD.cross(out).normalized()
    obj.data.transform(Matrix.Translation(Vector(at)) @ Matrix((side, AHEAD, out)).transposed().to_4x4())
    return obj


def sweep(mat, points, r, sides=8, closed=False, name="Wire"):
    """A round wire along points."""
    points = [Vector(p) for p in points]
    n = len(points)
    verts, across = [], None
    for i, p in enumerate(points):
        ahead = points[(i + 1) % n] if closed or i < n - 1 else p
        behind = points[i - 1] if closed or i > 0 else p
        way = (ahead - behind).normalized()
        if across is None:
            across = way.orthogonal()
        across = (across - way * across.dot(way)).normalized()
        other = way.cross(across)
        verts += [p + (across * math.cos(a) + other * math.sin(a)) * r for a in (k / sides * math.tau for k in range(sides))]
    faces = grid_faces(n, sides, closed=True)
    if closed:
        faces += [((n - 1) * sides + k, (n - 1) * sides + (k + 1) % sides, (k + 1) % sides, k) for k in range(sides)]
    else:
        faces += [tuple(reversed(range(sides))), tuple((n - 1) * sides + k for k in range(sides))]
    return shape(mesh_object(name, verts, faces, mat), 0)


def spring(mat, start, end, r, wire=0.0005, turns=6):
    start, way = Vector(start), Vector(end) - Vector(start)
    a = way.orthogonal().normalized()
    b = way.normalized().cross(a)
    count = turns * 9
    return sweep(mat, [start + way * i / count + (a * math.cos(i / 9 * math.tau) + b * math.sin(i / 9 * math.tau)) * r
                       for i in range(count + 1)], wire, 5)


# Letters as an engraving machine draws them: lines on a field 4 wide and 6 high.
STROKES = {
    "A": "00042640 1232", "B": "0006264535330030413203", "C": "4536160501103041", "D": "00062645413000", "E": "46060040 0333", "F": "460600 0333",
    "G": "453616050110304143 2343", "H": "0006 4046 0343", "I": "2026", "K": "0006 460340", "L": "060040", "M": "0006234640", "N": "00064046",
    "O": "100105163645413010", "P": "000636454433 3303", "R": "0006364544330333 2340", "S": "4536160504134241301001", "T": "0646 2620", "U": "060110304146",
    "V": "062046", "W": "0610233046", "X": "0046 0640", "Y": "062346 2320", "Z": "06460040", "0": "100105163645413010", "1": "152620 1030",
    "2": "0516364543014000 0040", "3": "05163645443342413010 1333", "4": "30360242", "5": "4606033342413010", "6": "4536160501103041423303", "7": "064610",
    "8": "133344453616050413020110304142 4233", "9": "0110304145361605041343", ".": "2021", "-": "1333", ">": "054301", "<": "450341", "+": "1333 2224", "/": "0046"}


def letters(text, size, at, way, up=UP, mat="satin", thick=0.0, wear=0.0):
    """Etched lettering that lies on a surface, or moulded with thick."""
    unit, line = size / 6, 0.42
    verts, faces = [], []
    rows = text.split("\n")
    for r, row in enumerate(rows):
        for c, sign in enumerate(row):
            for run in STROKES.get(sign, "").split():
                points = [Vector((int(run[i]), int(run[i + 1]))) for i in range(0, len(run) - 1, 2)]
                for a, b in zip(points, points[1:]):
                    if a == b:
                        continue
                    along = (b - a).normalized() * line
                    side = Vector((-along.y, along.x))
                    first = len(verts)
                    for p in (a - along - side, b + along - side, b + along + side, a - along + side):
                        x = p.x + 5.6 * c - (5.6 * len(row) - 1.6) / 2
                        y = p.y - 3 - 9 * (r - (len(rows) - 1) / 2)
                        verts.append((x * unit, y * unit, thick))
                    faces.append(tuple(first + k for k in range(4)))
                    if thick:
                        verts += [(x, y, 0.0) for x, y, _ in verts[first:first + 4]]
                        faces += [(first + (k + 1) % 4, first + k, first + 4 + k, first + 4 + (k + 1) % 4) for k in range(4)]
    obj = mesh_object("Letters", verts, faces, mat)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for item in layer.data:
        item.color = (wear, 1.0, 0.0, 1.0)
    smooth(obj, 30)
    way, up = Vector(way).normalized(), Vector(up)
    up = (up - way * up.dot(way)).normalized()
    place = Matrix((up.cross(way), up, way)).transposed().to_4x4()
    obj.data.transform(Matrix.Translation(Vector(at) + way * 0.00007) @ place)
    return obj


def rail(mat, y0, count, top, neck, y1=None, pitch=0.01, tooth=0.0050):
    """Sight rail. Its slots are 3 mm deep; below them it is one piece down to neck."""
    floor = top - 0.0030
    base = bar(mat, mirror([(0.0078, neck), (0.0078, floor - 0.0026), (0.0106, floor - 0.0002), (0.0106, floor)]),
               y0 - 0.002, y1 or y0 + count * pitch - 0.002, "Rail")
    parts = [shape(base, 0.0003, segments=1)]
    side = [(0.0106, floor - 0.0002), (0.0106, top - 0.0022), (0.0104, top - 0.0016), (0.0091, top - 0.0003), (0.0084, top)]
    outline = [(x, z) for x, z in side] + [(-x, z) for x, z in reversed(side)]
    n = len(outline)
    verts, faces, worn = [], [], []
    for i in range(count):
        y, first = y0 + i * pitch, len(verts)
        for dy, less, wear in ((0.0, 0.0005, 0.9), (0.0005, 0.0, 0.9), (tooth - 0.0005, 0.0, 0.9), (tooth, 0.0005, 0.9)):
            for x, z in outline:
                verts.append((x - math.copysign(less, x), y + dy, z - (less if z > floor else 0)))
        for row in range(3):
            for k in range(n):
                a, b = first + row * n + k, first + row * n + (k + 1) % n
                if k < n - 1:  # Nothing below.
                    faces.append((b, a, a + n, b + n))
                    worn.append(1.0 if row != 1 else 0.6 if k in (2, 6) else 0.0)
        faces += [tuple(first + k for k in range(n)), tuple(first + 3 * n + k for k in reversed(range(n)))]
        worn += [0.0, 0.0]
    obj = mesh_object("Teeth", verts, faces, mat)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for poly in obj.data.polygons:
        for i in poly.loop_indices:
            layer.data[i].color = (worn[poly.index], 1.0, 0.0, 1.0)
    smooth(obj, 50)
    parts.append(obj)
    return parts


def sling_cup(at, way, r=0.0052, mat="steel"):
    """A socket for a sling, and the tool that makes room for it."""
    part = ring(mat, [(-0.0060, r - 0.0012), (-0.0060, r), (0.0006, r), (0.0006, r - 0.0012)], sides=24, bevel=0.0003)
    return put(part, at, way), sink(at, way, r - 0.0002, 0.0062, 24)


def butt_pad(outline, half, back, low, count):
    """Soft pad with grooves across. back is how deep they go at each height."""
    tools = [box(-0.03, 0.03, -0.35, back(z), z, z + 0.0014) for z in (low + i * 0.0068 for i in range(count))]
    return shape(slab("rubber", outline, half), 0.0045, tools, 0.0004, 3)


def rounds(mat_case, mat_tip, rows, tip, x, y, z, sides=12):
    """A cartridge that lies along the barrel."""
    place = lambda part: [(y + p, r) for p, r in part]
    return [shape(turned("Round", mat_case, place(rows), (x, z), sides=sides), 0, sharp=35),
            shape(turned("Bullet", mat_tip, place(tip), (x, z), sides=sides), 0, sharp=35)]


def grip():
    """The grip every gun has, see grip_parts(), with a surface that holds. The hands are
    fitted to that one, so no point is more than 0.3 mm away from it."""
    guard = slab("receiver", [(0.004, 0.004), (0.010, -0.034, 0.012), (0.072, -0.034, 0.014), (0.0925, -0.012, 0.003), (0.0925, 0.004)], 0.0062)
    parts = [shape(guard, 0.0016, [slab("receiver", [
        (0.0085, 0.010), (0.0142, -0.0302, 0.010), (0.070, -0.0302, 0.012), (0.0885, -0.011, 0.003), (0.0885, 0.010)], 0.02)], 0.0010, 3)]
    rows, sides = 39, 40
    verts, worn = [], []
    for i in range(rows):
        t = i / (rows - 1)
        z, lean = 0.004 - 0.104 * t, -0.040 * t
        swell = 0.0016 * math.sin(t * math.pi * 5.0 - 0.6) * (1 - 0.4 * t)
        yf = 0.0145 + lean - 0.004 * math.sin(math.pi * t) + swell
        yb = -0.0335 + lean - 0.007 * math.sin(math.pi * min(1, t * 1.25)) - 0.004 * t
        half = 0.0140 + 0.0022 * math.sin(math.pi * t) + 0.0006 * t
        for k in range(sides):
            a = k / sides * math.tau
            c, s = math.cos(a), math.sin(a)
            on_side = 0.20 < t < 0.90 and abs(s) < 0.80 - 0.25 * max(0.0, 0.34 - t)
            on_back = 0.16 < t < 0.94 and s < -0.90
            peak = (i + k) % 2 == 0 if on_side else i % 2 == 0
            out = (0.0003 if peak else -0.0002) if on_side or on_back else 0.0
            verts.append(((half + out * abs(c)) * math.copysign(abs(c) ** 0.78, c),
                          (yf + yb) / 2 + ((yf - yb) / 2 + out * abs(s)) * math.copysign(abs(s) ** 0.86, s), z - 0.012 * t * s * 0.5))
            worn.append(0.7 if out > 0 else 0.0)
    faces = []
    for i in range(rows - 1):
        for k in range(sides):
            a, b, c, d = i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k
            faces += [(a, b, c), (a, c, d)] if (i + k) % 2 else [(a, b, d), (b, c, d)]
    faces += [tuple(reversed(range(sides))), tuple(range((rows - 1) * sides, rows * sides))]
    body = mesh_object("Grip", verts, faces, "grip")
    outwards(body)
    layer = body.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for loop in body.data.loops:
        layer.data[loop.index].color = (worn[loop.vertex_index], 1.0, 0.0, 1.0)
    smooth(body, 50)
    parts.append(body)
    parts.append(shape(slab("polymer", [
        (-0.0815, -0.0965, 0.003), (-0.0190, -0.1080, 0.003), (-0.0200, -0.1125, 0.002), (-0.0820, -0.1010, 0.002)], 0.0152), 0.0014))
    parts.append(shape(slab("receiver", [
        (-0.030, 0.012), (-0.030, -0.002, 0.004), (-0.050, -0.0045, 0.006), (-0.068, 0.004, 0.004), (-0.066, 0.016)], 0.0120), 0.0030, segments=3))
    parts += studs(0.0061, [(0.0085, -0.0010), (0.0880, -0.0050)], 0.0016, "pin", high=0.0004)
    return parts


# --- Shade, wear by hands, and writing the files ---

def _directions(count):
    golden = math.pi * (3 - math.sqrt(5))
    out = []
    for i in range(count):
        z = math.sqrt((i + 0.5) / count)
        r = math.sqrt(1 - z * z)
        out.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
    return out


def drop_hidden(obj):
    """Removes faces that lie inside other parts of the same object: from there you
    only ever see the backs of others."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    tree = BVHTree.FromBMesh(bm)
    ways = _directions(14)
    gone = []
    for face in bm.faces:
        normal = face.normal
        if normal.length < 0.5:
            continue
        turn = UP.rotation_difference(normal)
        middle = face.calc_center_median()
        seen = False
        for p in [middle] + [v.co.lerp(middle, 0.06) for v in face.verts]:
            for way in ways:
                way = turn @ way
                hit = tree.ray_cast(p + normal * 0.00002, way)
                if hit[0] is None or hit[1].dot(way) < 0:
                    seen = True
                    break
            if seen:
                break
        if not seen:
            gone.append(face)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def uncover(objects):
    """Points that lie inside another part are black, and would drag their shade out
    from under it. They take the shade of the points around them."""
    for obj in objects:
        mesh = obj.data
        layer = mesh.color_attributes["Wear"]
        tree = BVHTree.FromPolygons([v.co for v in mesh.vertices], [p.vertices for p in mesh.polygons])
        shade, around = {}, {v.index: [] for v in mesh.vertices}
        for loop in mesh.loops:
            shade[loop.vertex_index] = layer.data[loop.index].color[1]
        for a, b in (e.vertices for e in mesh.edges):
            around[a].append(b)
            around[b].append(a)
        buried = set()
        for v in mesh.vertices:
            if shade.get(v.index, 1.0) < 0.6:
                hit = tree.ray_cast(v.co + v.normal * 0.00005, v.normal, 0.03)
                if hit[0] is not None and hit[1].dot(v.normal) > 0.1:
                    buried.add(v.index)
        while buried:
            ready = {i: [shade[o] for o in around[i] if o not in buried] for i in buried}
            ready = {i: sum(near) / len(near) for i, near in ready.items() if near}
            if not ready:
                break
            shade.update(ready)
            buried -= ready.keys()
        for loop in mesh.loops:
            c = layer.data[loop.index].color
            layer.data[loop.index].color = (c[0], shade[loop.vertex_index], c[2], 1.0)


def rub(objects, spots):
    """Blue: how much hands have polished each place. spots are (middle, reach in x, y
    and z, how much)."""
    for obj in objects:
        mesh = obj.data
        points = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get("co", points)
        points = points.reshape(-1, 3) + np.array(obj.location)
        much = np.zeros(len(points))
        for middle, reach, amount in spots:
            far = np.linalg.norm((points - np.array(middle)) / np.array(reach), axis=1)
            much = np.maximum(much, amount * step(0.0, 1.0, 1.25 - far))
        corner = np.empty(len(mesh.loops), dtype=int)
        mesh.loops.foreach_get("vertex_index", corner)
        colors = np.empty(len(mesh.loops) * 4, dtype=np.float32)
        layer = mesh.color_attributes["Wear"]
        layer.data.foreach_get("color", colors)
        colors[2::4] = much[corner]
        layer.data.foreach_set("color", colors)


def lighter(obj, share):
    """A cheap copy: without the tiny parts, and with fewer faces."""
    copy = link(bpy.data.objects.new(obj.name + "Light", obj.data.copy()))
    copy.location = obj.location
    bm = bmesh.new()
    bm.from_mesh(copy.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00002)
    left, tiny = set(bm.verts), []
    while left:
        island, edge = [], [left.pop()]
        while edge:
            v = edge.pop()
            island.append(v)
            for e in v.link_edges:
                o = e.other_vert(v)
                if o in left:
                    left.discard(o)
                    edge.append(o)
        size = [max(v.co[i] for v in island) - min(v.co[i] for v in island) for i in range(3)]
        if max(size) < TINY or min(size) < 0.00005:
            tiny += island
    if len(tiny) < len(bm.verts):
        bmesh.ops.delete(bm, geom=tiny, context="VERTS")
    bm.to_mesh(copy.data)
    bm.free()
    mod = copy.modifiers.new("fewer", "DECIMATE")
    mod.ratio = min(1.0, share * len(obj.data.polygons) / max(1, len(copy.data.polygons)))
    return even_normals(apply(copy), 42)


def triangles(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def save_long(name, objects, alone=(), spots=(), light=15000, unused=()):
    """alone are parts that are also seen out of the gun: nothing else shades them.
    unused are parts the game keeps hidden."""
    for obj in objects:
        drop_hidden(obj)
    objects = [even_normals(obj) for obj in objects]
    bake_openness([o for o in objects if o.name not in (*alone, *unused)], rays=40)
    for obj in objects:
        if obj.name in alone or obj.name in unused:
            bake_openness([obj], rays=40)
    uncover(objects)
    rub(objects, spots)
    for obj in objects:
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
    save(name, objects)
    write_scene(name, objects)
    path = os.path.join(ROOT, "models", name + ".tscn")
    with open(path) as file:
        text = file.read()
    for title in unused:
        text = re.sub(f'(name="{title}" parent="." index=.*)', r"\1\nvisible = false", text)
    with open(path, "w", newline="\n") as file:
        file.write(text)
    objects = [o for o in objects if o.name not in unused]
    share = light / sum(triangles(o) for o in objects)
    names = [o.name for o in objects]
    copies = [lighter(o, share) for o in objects]
    for obj in objects:
        bpy.data.objects.remove(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj, title in zip(copies, names):
        obj.name = title
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(ROOT, "models", name + "_light.glb"), export_format="GLB",
        use_selection=True, export_apply=True, export_yup=True, export_tangents=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    print("LIGHT", sum(triangles(o) for o in copies), "triangles")
