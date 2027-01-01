"""What the two pistols share: a shaped grip with cut panels, and parts with their
origin on their own pivot."""
from gun_parts import *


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


def finish_cut(obj, tools, bevel, small, segments=3):
    """Rounds the edges of the whole shape first and those of the cuts after, much
    finer or, with small = 0, not at all. Together the cuts would hold back the wide bevel."""
    obj.data.materials.append(material("worn"))
    mod = obj.modifiers.new("bevel", "BEVEL")
    mod.width, mod.segments, mod.material = bevel, segments, 1
    mod.limit_method, mod.angle_limit = "ANGLE", math.radians(28)
    obj = finish(cut(apply(obj), *tools), small, 2)
    while len(obj.data.materials) > 1:
        obj.data.materials.pop(index=1)
    if small == 0:
        smooth(obj, 30)
    return obj


def pivot(obj, point):
    """Puts the origin of a part on its pivot. The part stays where it is."""
    point = Vector(point)
    obj.data.transform(Matrix.Translation(-point))
    obj.location = point


def even(obj, area=2.5e-5):
    """Gives each large flat face one shade, or its long triangles would show."""
    layer = obj.data.color_attributes["Wear"]
    for poly in obj.data.polygons:
        if poly.area > area:
            shade = sum(layer.data[i].color[1] for i in poly.loop_indices) / len(poly.loop_indices)
            for i in poly.loop_indices:
                layer.data[i].color = (layer.data[i].color[0], shade, 0.0, 1.0)


def save_pistol(name, together, alone, pivots, pale=""):
    """together shade each other. The ones that are also seen out of the gun are
    shaded alone. pivots is part name to origin. Gaps do not darken the pale material
    much, they would look like stains."""
    bake_openness(together)
    for obj in alone:
        bake_openness([obj])
    objects = together + alone
    for obj in objects:
        even(obj)
        layer = obj.data.color_attributes["Wear"]
        for poly in obj.data.polygons:
            if obj.data.materials[poly.material_index].name == pale:
                for i in poly.loop_indices:
                    layer.data[i].color = (layer.data[i].color[0], max(0.9, layer.data[i].color[1]), 0.0, 1.0)
        obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
        if obj.name in pivots:
            pivot(obj, pivots[obj.name])
    save(name, objects)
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
