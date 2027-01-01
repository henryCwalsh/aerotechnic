"""What the two pistols, the machine pistol and the railgun share: shaped grips with
cut panels, edges of several widths with calm flat sides, small parts that cost few
triangles, lettering, and shading that also finds shallow cuts."""
import gun_parts
from gun_parts import *


def fillet(points, _steps=6):
    """Like the one in gun_parts, with only as many steps as the corner needs: less than
    the 28 degrees from which an edge gets a bevel."""
    out = []
    for i, p in enumerate(points):
        if len(p) < 3 or p[2] <= 0:
            out.append(tuple(p[:2]))
            continue
        a, b = Vector(points[i - 1][:2]) - Vector(p[:2]), Vector(points[(i + 1) % len(points)][:2]) - Vector(p[:2])
        turn = 180 - math.degrees(a.angle(b))
        steps = max(1, math.ceil(turn / (24 if p[2] < 0.012 else 12)))
        corner = [points[i - 1][:2], p, points[(i + 1) % len(points)][:2]]
        out += _every_corner(corner, steps)[1:-1]
    return out


_every_corner = gun_parts.fillet
gun_parts.fillet = fillet  # prism() and section() use it too.


class Handle:
    """A pistol grip. front, back, half and height are functions of t, 0 at the top
    to 1 at the bottom. The bottom hangs lower in front by slope."""

    def __init__(self, front, back, half, height, slope=0.012, side=0.70, ends=0.86):
        self.front, self.back, self.half, self.height = front, back, half, height
        self.slope, self.side, self.ends = slope, side, ends

    def at(self, t, s, side):
        """A point on one side. s runs from -1 at the back to 1 in front."""
        yf, yb = self.front(t), self.back(t)
        across = max(0.0, 1.0 - abs(s) ** (2 / self.ends)) ** (self.side / 2)
        return Vector((side * self.half(t) * across, (yf + yb) / 2 + (yf - yb) / 2 * s,
                       self.height(t) - self.slope * t * s * 0.5))

    def normal(self, t, s, side):
        e = 0.004
        down = self.at(min(1, t + e), s, side) - self.at(max(0, t - e), s, side)
        along = self.at(t, min(0.999, s + e), side) - self.at(t, max(-0.999, s - e), side)
        return (down.cross(along) * side).normalized()

    def core(self, mat, rows=30, sides=64, bevel=0.0016):
        verts = []
        for i in range(rows):
            t = i / (rows - 1)
            for k in range(sides):
                a = k / sides * math.tau
                c, s = math.cos(a), math.sin(a)
                y = math.copysign(abs(s) ** self.ends, s)
                p = self.at(t, y, 1)
                verts.append((self.half(t) * math.copysign(abs(c) ** self.side, c), p.y, p.z))
        faces = [tuple(reversed(f)) for f in grid_faces(rows, sides, closed=True)]
        faces += [tuple(range(sides)), tuple(reversed(range((rows - 1) * sides, rows * sides)))]
        return mesh_object("Grip", verts, faces, mat)

    def panel(self, mat, side, t0, t1, s0, s1, border, inner, step=(0.0013, 0.0018)):
        """A plate on the grip. border is rows of (distance from the edge, height),
        inner(i, j) is the height in the middle and how worn it is. s0 and s1 are
        functions of t."""
        long = abs(self.height(t1) - self.height(t0))
        wide = abs(self.front(0.5) - self.back(0.5)) / 2 * (s1(0.5) - s0(0.5))
        rim = [d for d, _ in border]

        def places(length, size):
            count = max(2, int(round((length - 2 * rim[-1]) / size / 2)) * 2)
            middle = [rim[-1] + (length - 2 * rim[-1]) * k / count for k in range(1, count)]
            return [p / length for p in rim + middle + [length - d for d in reversed(rim)]]

        us, vs = places(wide, step[0]), places(long, step[1])
        nu, nv, n = len(us), len(vs), len(border)
        verts, worn = [], []
        for j, v in enumerate(vs):
            t = t0 + (t1 - t0) * v
            for i, u in enumerate(us):
                s = s0(t) + (s1(t) - s0(t)) * u
                edge = min(i, nu - 1 - i, j, nv - 1 - j)
                height, wear = (border[edge][1], 1.0 if edge in (1, 2) else 0.0) if edge < n else inner(i - n, j - n)
                verts.append(self.at(t, s, side) + self.normal(t, s, side) * height)
                worn.append(wear)
        faces = []
        for j in range(nv - 1):
            for i in range(nu - 1):
                a, b, c, d = j * nu + i, j * nu + i + 1, (j + 1) * nu + i + 1, (j + 1) * nu + i
                # Along the grooves of the diamonds.
                halves = [(a, b, d), (b, c, d)] if (i + j - 2 * n) % 2 == 0 else [(a, b, c), (a, c, d)]
                if min(i, nu - 2 - i, j, nv - 2 - j) < n - 1:
                    halves = [(a, b, c, d)]
                faces += [f if side < 0 else f[::-1] for f in halves]
        obj = mesh_object("Panel", verts, faces, mat)
        mesh = obj.data
        layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
        for loop in mesh.loops:
            layer.data[loop.index].color = (worn[loop.vertex_index], 1.0, 0.0, 1.0)
        smooth(obj, 24)
        return obj

    def fixed(self, part, t, s, side):
        """Moves a part made around the X axis onto the surface, X pointing out."""
        turn = Vector((1, 0, 0)).rotation_difference(self.normal(t, s, side)).to_matrix().to_4x4()
        part.data.transform(Matrix.Translation(self.at(t, s, side)) @ turn)
        return part


def diamonds(low, high):
    """Checkering: every other point of the grid is a peak."""
    return lambda i, j: (high, 0.75) if (i + j) % 2 == 0 else (low, 0.0)


def between(side, a, b):
    return min(side * a, side * b), max(side * a, side * b)


def from_above(name, mat, outline, z0, z1):
    """Outline (x, y) as seen from above, pushed out between z0 and z1."""
    part = section(name, mat, outline, z0, z1)
    part.data.transform(Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    part.data.flip_normals()  # The swap mirrors it.
    return part


# The grip every long gun has, see grip_parts() in gun_parts.py. The hands are fitted
# to it, so nothing here may be more than half a millimetre away from that one.
SHARED_HANDLE = Handle(
    front=lambda t: 0.0145 - 0.040 * t - 0.004 * math.sin(math.pi * t) + 0.0016 * math.sin(t * math.pi * 5.0 - 0.6) * (1 - 0.4 * t),
    back=lambda t: -0.0335 - 0.040 * t - 0.007 * math.sin(math.pi * min(1, t * 1.25)) - 0.004 * t,
    half=lambda t: 0.0140 + 0.0022 * math.sin(math.pi * t) + 0.0006 * t,
    height=lambda t: 0.004 - 0.104 * t, side=0.78)


def shared_grip(inner, way=None, step=(0.0017, 0.0023), base=True):
    """The same as grip_parts(), with moulded panels, a seam, a screw in the base and
    round edges that cost less. inner is the pattern of the panels, way makes a cutter
    for the magazine."""
    parts = []
    guard = prism("TriggerGuard", "receiver", [
        (0.004, 0.004), (0.010, -0.034, 0.012), (0.072, -0.034, 0.014), (0.0925, -0.012), (0.0925, 0.004)], -0.0062, 0.0062)
    parts.append(dress(cut(guard, prism("t", "receiver", [
        (0.0085, 0.010), (0.0142, -0.0302, 0.010), (0.070, -0.0302, 0.012), (0.0885, -0.011), (0.0885, 0.010)], -0.02, 0.02)), 0.0013))
    core = SHARED_HANDLE.core("grip", 25, 40)
    if way:
        core = cut(core, way("grip"))
    parts.append(finish(core, 0.0014, 2, 50))
    rim = [(0.0, -0.0004), (0.0003, 0.0002), (0.0008, 0.0004), (0.0018, 0.0004), (0.0023, 0.0001)]
    for side in (1, -1):
        parts.append(SHARED_HANDLE.panel(
            "grip", side, 0.20, 0.93, lambda t: -0.80 + 0.14 * math.exp(-((t - 0.20) / 0.12) ** 2),
            lambda t: 0.72 - 0.20 * math.exp(-((t - 0.16) / 0.16) ** 2), rim, inner, step))
    if base:
        parts.append(dress(prism("GripBase", "polymer", [
            (-0.0815, -0.0965, 0.003), (-0.0190, -0.1080, 0.003), (-0.0200, -0.1125, 0.002), (-0.0820, -0.1010, 0.002)], -0.0152, 0.0152), 0.0011))
    # Beavertail over the web of the hand.
    parts.append(dress(prism("Tail", "receiver", [
        (-0.030, 0.012), (-0.030, -0.002, 0.004), (-0.050, -0.0045, 0.006), (-0.068, 0.004, 0.004), (-0.066, 0.016)], -0.0120, 0.0120), 0.0022))
    return parts


def rows_of_ribs(low, high, every=3):
    return lambda i, j: (low, 0.0) if j % every == 0 else (high, 0.5 if j % every == 1 else 0.2)


def _bevel(obj, width, segments, angle):
    mod = obj.modifiers.new("bevel", "BEVEL")
    mod.width, mod.segments, mod.material = width, segments, 1
    mod.limit_method, mod.angle_limit = "ANGLE", math.radians(angle)
    return apply(obj)


def calm(obj, sharp=38.0):
    """Normals that follow the big faces, so that only the narrow bevels look round."""
    smooth(obj, sharp)
    mod = obj.modifiers.new("calm", "WEIGHTED_NORMAL")
    mod.keep_sharp, mod.weight = True, 50
    return apply(obj)


def carve(obj, tools, mode="INDEX"):
    """Like cut, one tool after the other. Sometimes the exact solver returns nothing;
    then the tool moves by a hair and it tries again."""
    for tool in tools:
        for attempt in range(4):
            before = obj.data.copy()
            mod = obj.modifiers.new("cut", "BOOLEAN")
            mod.operation, mod.solver, mod.material_mode, mod.object = "DIFFERENCE", "EXACT", mode, tool
            obj = apply(obj)
            if len(obj.data.polygons) > 0:
                break
            obj.data = before
            tool.data.transform(Matrix.Translation((0.000007, 0.000011, 0.000013)))
        else:
            raise RuntimeError("could not cut " + obj.name)
        bpy.data.objects.remove(tool)
    return obj


def dress(obj, wide, tools=(), small=0.0003, marks=(), segments=3, fine=1, sharp=38.0, grooves=()):
    """Rounds the edges of the whole shape first and those of the cuts after, much
    finer. Together the cuts would hold back the wide bevel. marks are cut last, stay
    sharp and get dark. grooves are cut with the tools, but get dark toward their bottom.
    Without tools small does nothing."""
    obj.data.materials.append(material("worn"))
    if wide:
        obj = _bevel(obj, wide, segments, 28)
    if tools:
        obj = carve(obj, tools)
    if grooves:
        obj.data.materials.append(material("groove"))
        for groove in grooves:
            groove.data.materials.clear()
            groove.data.materials.append(material("groove"))
        obj = carve(obj, grooves, "TRANSFER")
    if tools or grooves:
        if small:
            obj = _bevel(obj, small, fine, 36)
    if marks:
        obj.data.materials.append(material("dark"))
        for mark in marks:
            mark.data.materials.clear()
            mark.data.materials.append(material("dark"))
        obj = carve(obj, marks, "TRANSFER")
    obj = calm(obj, sharp)
    names = [m.name for m in obj.data.materials]
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for poly in obj.data.polygons:
        kind = names[poly.material_index]
        for i in poly.loop_indices:
            # The alpha only tells bake() what is a mark and what a groove.
            layer.data[i].color = (1.0 if kind == "worn" else 0.0, 1.0, 0.0, {"dark": 0.0, "groove": 0.5}.get(kind, 1.0))
        poly.material_index = 0
    while len(obj.data.materials) > 1:
        obj.data.materials.pop(index=1)
    return obj


def lathe(name, mat, rows, centre=(0.0, 0.0), axis="Y", sides=24, shape=None, ends=(True, True), sharp=38.0, inside=False, wear=True):
    """A lathe part without booleans or modifiers, for everything small. rows run along
    the outside and may come back along the inside. Short slanted rows are worn edges.
    shape(row, angle) scales the radius, for sockets, flutes and rifling. inside makes it a hole."""
    verts = []
    for n, (pos, r) in enumerate(rows):
        for k in range(sides):
            a = k / sides * math.tau
            far = r * (shape(n, a) if shape else 1.0)
            u, v = centre[0] + far * math.cos(a), centre[1] + far * math.sin(a)
            verts.append((u, pos, v) if axis == "Y" else (pos, u, v))
    faces = grid_faces(len(rows), sides, closed=True)
    if ends[0]:
        faces.append(tuple(reversed(range(sides))))
    if ends[1]:
        faces.append(tuple((len(rows) - 1) * sides + k for k in range(sides)))
    obj = mesh_object(name, verts, faces, mat)
    if ((rows[-1][0] >= rows[0][0]) == (axis == "Y")) != inside:
        obj.data.flip_normals()
    smooth(obj, sharp)
    worn = [0.0] * len(faces)
    for n, (a, b) in enumerate(zip(rows, rows[1:])):
        along, across = abs(a[0] - b[0]), abs(a[1] - b[1])
        if wear and min(along, across) > 0.00005 and math.hypot(along, across) < 0.0012:
            worn[n * sides:(n + 1) * sides] = [1.0] * sides
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "CORNER")
    for poly in obj.data.polygons:
        for i in poly.loop_indices:
            layer.data[i].color = (worn[poly.index], 1.0, 0.0, 1.0)
    return calm(obj, sharp)


def outward(x, side, steps):
    """Rows of a lathe part on the side of the gun: (how far out, radius)."""
    return [(x + side * out, r) for out, r in steps]


def hexagon(a):
    """Radius of a hexagon around a circle of 1, seen from its middle."""
    return math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6) / 0.93


def socket(x, y, z, r=0.0032, side=1, mat="steel", high=0.0009, sides=18):
    """Cap screw with a real hexagonal hole. side 0 stands upright, for the top."""
    steps = [(-0.0015, r), (high * 0.55, r), (high, r * 0.84), (high, r * 0.50), (high - 0.0012, r * 0.46)]
    shape = lambda n, a: hexagon(a) if n > 2 else 1.0
    if side == 0:
        return upright(lathe("Screw", mat, outward(z, 1, steps), sides=sides, shape=shape, ends=(False, True)), x, y)
    return lathe("Screw", mat, outward(x, side, steps), (y, z), "X", sides, shape, (False, True))


def pin(x, y, z, r, side, mat="steel", high=0.0005, sides=16):
    """End of a pin with a small centre mark."""
    steps = [(-0.0012, r), (high * 0.3, r), (high, r * 0.72), (high, r * 0.28), (high - 0.0003, r * 0.1)]
    return lathe("Pin", mat, outward(x, side, steps), (y, z), "X", sides, None, (False, True))


def rifled(name, mat, front, depth, r, z, grooves=6, deep=0.00025, crown=0.0009, sides=48):
    """Bore with grooves that twist, and a round crown around its mouth. Faces inward."""
    rows = [(front, r + crown), (front - crown, r + deep), (front - crown - 0.0006, r + deep)] + [(front - crown - 0.0006 - depth * i / 5, r) for i in range(6)]

    def shape(n, a):
        if n < 3:
            return 1.0
        turn = (a / math.tau * grooves + n * 0.16) % 1.0
        return 1.0 + (deep / r if turn < 0.5 else 0.0)

    obj = lathe(name, mat, rows, (0.0, z), "Y", sides, shape, (False, True), 20, True)
    layer = obj.data.color_attributes["Wear"]
    for i in range(sides * 4, len(obj.data.loops)):  # Soot behind the crown, see bake().
        layer.data[i].color = (0.0, 1.0, 0.0, 0.0)
    return obj


def upright(obj, x, y):
    """stand_up, with the normals made again after the flip."""
    return calm(stand_up(obj, x, y))


def teeth(mat, side, x, y0, z0, z1, count, pitch, lean=0.0, depth=0.0011, steep=0.25, width=0.82):
    """Cutters for serrations on a side: one steep face, one long one, like a file."""
    tools = []
    for i in range(count):
        y = y0 + i * pitch
        verts = []
        for z, shift in ((z0, 0.0), (z1, lean)):
            # A little beyond the surface, so that the cut is clean.
            verts += [(side * (x + 0.0004), y + shift - 0.0002, z), (side * (x - depth), y + shift + pitch * width * steep, z),
                      (side * (x + 0.0004), y + shift + pitch * width, z)]
        faces = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
        tools.append(outside(mesh_object("t", verts, faces, mat)))
    return tools


def outside(obj):
    """Turns all faces outward."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


SIDES = {"right": Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0))), "left": Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))),
         "top": Matrix.Identity(3), "back": Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))}


def lettering(text, at, size, facing="left", depth=0.00022, turn=None, wide=1.0):
    """A cutter in the shape of a text, its middle at this point of the surface."""
    data = bpy.data.curves.new("Text", "FONT")
    data.body, data.size, data.resolution_u = text, size, 2 if size > 0.004 else 1
    data.align_x, data.align_y = "CENTER", "CENTER"
    data.extrude, data.space_character = depth, 1.12
    obj = apply(link(bpy.data.objects.new("Text", data)))
    spin = (turn or SIDES[facing]).to_4x4()
    obj.data.transform(Matrix.Translation(Vector(at)) @ spin @ Matrix.Diagonal((wide, 1, 1, 1)))
    return obj


def sliced(obj, ys=(), zs=(), xs=()):
    """Cuts long walls into short pieces, so the shading has points to sit on."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    planes = [((0, y, 0), (0, 1, 0)) for y in ys] + [((0, 0, z), (0, 0, 1)) for z in zs] + [((x, 0, 0), (1, 0, 0)) for x in xs]
    for at, way in planes:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=way)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def bladed_trigger(mat="bright", blade="steel", pivot_at=(0.0392, 0.0125)):
    """Where the trigger of every gun is, with a safety blade in its middle and its pin."""
    def line(t):
        return 0.0400 + 0.0065 * math.sin(math.pi * t) - 0.004 * t

    ts = [i / 12 for i in range(13)]
    outer = [(line(t), 0.012 - 0.036 * t) for t in ts]
    inner = [(y - 0.0050 - 0.002 * (1 - t), z) for t, (y, z) in zip(ts, outer)]
    shoe = prism("Trigger", mat, outer + inner[::-1], -0.0040, 0.0040)
    slit = prism("t", mat, [(y - 0.0022, z) for y, z in outer[3:-1]] + [(0.06, outer[-2][1]), (0.06, outer[3][1])], -0.0014, 0.0014)
    parts = [dress(shoe, 0.0011, [slit], 0.0002, segments=3)]
    face = [(y + 0.0003, z) for y, z in outer[3:-1]]
    parts.append(dress(prism("Blade", blade, face + [(y - 0.0034, z) for y, z in face[::-1]], -0.0011, 0.0011), 0.0004, segments=2))
    parts.append(lathe("Pivot", blade, [(-0.0046, 0.0016), (-0.0044, 0.0020), (0.0044, 0.0020), (0.0046, 0.0016)], pivot_at, "X", 14))
    return join("Trigger", parts)


def pivot(obj, point):
    """Puts the origin of a part on its pivot. The part stays where it is."""
    point = Vector(point)
    obj.data.transform(Matrix.Translation(-point))
    obj.location = point


def even(obj, area=2.5e-5, skip=()):
    """Gives each large flat side one shade, or its long triangles would show. Pieces
    of one side that touch each other count as one. skip are faces that keep their shades."""
    mesh = obj.data
    layer = mesh.color_attributes["Wear"]
    at_edge, group = {}, {}
    big = [p for p in mesh.polygons if p.area > area and p.index not in skip]
    for poly in big:
        for key in poly.edge_keys:
            at_edge.setdefault(key, []).append(poly)
    for first in big:
        if first.index in group:
            continue
        side, todo = [], [first]
        group[first.index] = side
        while todo:
            poly = todo.pop()
            side.append(poly)
            for key in poly.edge_keys:
                for other in at_edge[key]:
                    if other.index not in group and other.normal.dot(poly.normal) > 0.9995:
                        group[other.index] = side
                        todo.append(other)
        corners = [(p.area / p.loop_total, i) for p in side for i in p.loop_indices]
        shade = sum(w * layer.data[i].color[1] for w, i in corners) / sum(w for w, _ in corners)
        for _, i in corners:
            c = layer.data[i].color
            layer.data[i].color = (c[0], shade, c[2], c[3])


def rubbed(spots, p):
    """How much hands, holster and moving parts polish this point. spots are
    (middle, reach along x, y and z, strength)."""
    most = 0.0
    for middle, reach, strength in spots:
        far = math.sqrt(sum(((a - b) / r) ** 2 for a, b, r in zip(p, middle, reach)))
        most = max(most, strength * float(step(1.0, 0.35, far)))
    return most


def _rays(count):
    golden = math.pi * (3 - math.sqrt(5))
    zs = [math.sqrt((i + 0.5) / count) for i in range(count)]
    return [Vector((math.sqrt(1 - z * z) * math.cos(golden * i), math.sqrt(1 - z * z) * math.sin(golden * i), z)) for i, z in enumerate(zs)]


def _tree(objects):
    verts, faces = [], []
    for obj in objects:
        base = len(verts)
        verts += [v.co.copy() for v in obj.data.vertices]
        faces += [tuple(base + i for i in p.vertices) for p in obj.data.polygons]
    return BVHTree.FromPolygons(verts, faces)


def bake(objects, spots=(), level=True, reach=0.035, near=0.004, rays=32):
    """Like bake_openness, but it also sees shallow cuts, and it writes what is
    rubbed in blue. Parts must be in their place. level gives each flat side one shade."""
    tree, dirs, up = _tree(objects), _rays(rays), Vector((0, 0, 1))
    for obj in objects:
        mesh = obj.data
        layer = mesh.color_attributes["Wear"]
        shades, rubs = [], []
        for v in mesh.vertices:
            turn = up.rotation_difference(v.normal)
            start = v.co + v.normal * 0.00015
            far = close = 0.0
            for d in dirs:
                hit = tree.ray_cast(start, turn @ d, reach)[3]
                if hit is not None:
                    far += 1 - hit / reach
                    close += max(0.0, 1 - hit / near)
            shades.append(min(1 - far / rays, 0.30 + 0.70 * (1 - close / rays) ** 1.5))
            rubs.append(rubbed(spots, v.co))
        grooves = {p.index for p in mesh.polygons if 0.3 < layer.data[p.loop_start].color[3] < 0.7}
        for loop in mesh.loops:
            c, i = layer.data[loop.index].color, loop.vertex_index
            open_ = shades[i] if c[3] > 0.7 else shades[i] ** 2 * 0.62 if c[3] > 0.3 else min(shades[i], 0.25)
            layer.data[loop.index].color = (c[0], open_, rubs[i], 1.0)
        if level:
            even(obj, skip=grooves)


def drop_hidden(obj, rays=90):
    """Takes away faces nobody can see because other faces of the same part are in
    front of them on every side. What another part covers stays: that one may move."""
    tree, dirs, up = _tree([obj]), _rays(rays), Vector((0, 0, 1))
    mesh = obj.data
    gone = []
    for poly in mesh.polygons:
        turn = up.rotation_difference(poly.normal)
        corners = [mesh.vertices[i].co for i in poly.vertices]
        spots = [poly.center] + [poly.center.lerp(c, 0.9) for c in corners[::max(1, len(corners) // 12)]]
        ways = [turn @ d for d in dirs] + [Vector((0, 1, 0)), Vector((0, -1, 0))]
        ways = [w for w in ways if w.dot(poly.normal) > 0.001]
        if not any(tree.ray_cast(s + poly.normal * 0.00003, w)[0] is None for s in spots for w in ways):
            gone.append(poly.index)
    # Deleting faces in bmesh would bend the normals, so they are kept and put back.
    normals = [n.vector.copy() for n in mesh.corner_normals]
    keep = [normals[i] for p in mesh.polygons if p.index not in set(gone) for i in p.loop_indices] if gone else None
    if gone:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in gone], context="FACES")
        bm.to_mesh(mesh)
        bm.free()
        mesh.normals_split_custom_set(keep)
    return obj


def save_light(name, objects):
    """The .blend keeps the whole parts, because the hands are fitted to closed
    bodies. What the game gets leaves out what nobody can see."""
    save(name, objects)
    meshes = [o.data for o in objects]
    for obj in objects:
        obj.data = obj.data.copy()
        drop_hidden(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(ROOT, "models", name + ".glb"), export_format="GLB",
        use_selection=True, export_apply=True, export_yup=True, export_tangents=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    total = 0
    for obj, old in zip(objects, meshes):
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
        print("PART light", obj.name, len(obj.data.loop_triangles))
    print("PART light total", total)


def save_pistol(name, together, alone, pivots, pale="", spots=(), polished=()):
    """together shade each other. The ones that are also seen out of the gun are
    shaded alone. pivots is part name to origin. Gaps do not darken the pale material
    much, they would look like stains. polished materials only get dark in cuts and deep gaps."""
    bake(together, spots)
    for obj in alone:
        bake([obj], spots)
    objects = together + alone
    for obj in objects:
        layer = obj.data.color_attributes["Wear"]
        for poly in obj.data.polygons:
            kind = obj.data.materials[poly.material_index].name
            if kind in polished:
                for i in poly.loop_indices:
                    c = layer.data[i].color
                    layer.data[i].color = (c[0], c[1] if c[1] < 0.35 else max(0.76, c[1]), c[2], 1.0)
            if kind == pale:
                for i in poly.loop_indices:
                    c = layer.data[i].color
                    layer.data[i].color = (c[0], max(0.8, c[1]), c[2], 1.0)
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
        if obj.name in pivots:
            pivot(obj, pivots[obj.name])
    save_light(name, objects)
    write_scene(name, objects)


def write_fine_surface(size=512):
    """A calm, finely brushed finish for polished parts. Unlike metal_worn it tiles,
    so no seam shows on a smooth slide."""
    random = np.random.default_rng(5)
    far = np.hypot(*np.meshgrid(np.fft.fftfreq(size) * size * 2.5, np.fft.fftfreq(size) * size))

    def waves(low, high, slope):
        strength = np.where((far >= low) & (far <= high), 1.0 / np.maximum(far, 1.0) ** slope, 0.0)
        wave = np.fft.ifft2(np.fft.fft2(random.normal(size=(size, size))) * strength).real
        return wave / wave.std()

    clouds, fine = waves(2, 60, 1.5), waves(20, 250, 0.7)
    height = 0.6 * clouds + 0.4 * fine
    across = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    up = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    normal = np.stack([-across, -up, np.ones_like(height)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    write_png("metal_fine_normal", normal * 0.5 + 0.5)
    write_png("metal_fine_orm", orm(1.0, np.clip(0.42 + 0.05 * clouds + 0.04 * fine, 0, 1), 1.0))
