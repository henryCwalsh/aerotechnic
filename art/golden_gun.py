"""Original slim pistol for one golden bullet. The barrel tips down around a hinge
to load it. The barrel, the hammer, the trigger and the bullet are separate.

The origin is at the top of the grip, forward is +Y. The grip is a little slimmer
than the one of the other guns, in the same place.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pistol_parts import *

# What the game needs, in metres: (x, y, z) here is (x, z, -y) in Godot.
BORE_Z = 0.0360
MUZZLE = (0.0, 0.2480, BORE_Z)
# The top of the front bead, and the back of the notch behind it.
SIGHT_Z = 0.0520
REAR_SIGHT_Y = 0.0030
# The barrel opens by turning its front down this many degrees, rotation.x = -38 in
# Godot. The bullet lies in it, so it has to follow while it is loaded.
HINGE = (0.0, 0.0700, 0.0150)
OPENS = 38.0
# Modelled cocked. It falls by turning this many degrees forward around the pivot,
# rotation.x = -46 in Godot.
HAMMER_PIVOT = (0.0, -0.0090, 0.0190)
HAMMER_FALL = 46.0
# The middle of the bullet in the closed barrel. It goes in and out along Y.
BULLET = (0.0, 0.0312, BORE_Z)
# The left palm lies here, around the fingers of the right hand.
LEFT_SUPPORT = (-0.0180, 0.0000, -0.0500)

BREECH = 0.0144  # Where the barrel meets the frame.
STEP = 0.1180  # Where the eight sides end.

HANDLE = Handle(
    front=lambda t: 0.0136 - 0.040 * t - 0.0050 * math.sin(math.pi * min(t, 1)) + 0.0110 * step(0.62, 1.02, t),
    back=lambda t: -0.0325 - 0.040 * t - 0.0060 * math.sin(math.pi * min(1, t * 1.25)) - 0.0030 * step(0.6, 1.0, t),
    half=lambda t: 0.0112 + 0.0030 * step(0.0, 0.30, t) + 0.0010 * step(0.6, 1.0, t),
    height=lambda t: 0.004 - 0.104 * t, slope=0.016, side=0.86, ends=0.90)

FRAME = [
    (0.0000, 0.0475, 0.002), (0.0138, 0.0475, 0.002), (0.0138, 0.0258), (0.0620, 0.0258, 0.002), (0.0702, 0.0245, 0.0094), (0.0796, 0.0150, 0.0094),
    (0.0702, 0.0055, 0.0094), (0.0560, 0.0048, 0.012), (0.0440, 0.0012, 0.020), (0.0120, -0.0025, 0.010), (-0.0330, -0.0025, 0.008), (-0.0490, -0.0062, 0.012),
    (-0.0570, 0.0006, 0.0022), (-0.0410, 0.0070, 0.030), (-0.0270, 0.0262, 0.030), (-0.0070, 0.0310, 0.010)]


# The fields with scrolls lie this deep in the metal.
SUNK = 0.00040
SCROLLS = [(0.0020, 0.0075, 0.003), (0.0400, 0.0075, 0.010), (0.0560, 0.0100, 0.006), (0.0590, 0.0155, 0.003), (0.0560, 0.0222, 0.003), (0.0020, 0.0222, 0.003), (-0.0010, 0.0150, 0.004)]
LEAF = [(-0.0165, 0.0020, 0.002), (-0.0370, 0.0008, 0.003), (-0.0470, 0.0002, 0.001), (-0.0375, 0.0062, 0.015), (-0.0265, 0.0205, 0.012), (-0.0165, 0.0225, 0.003)]
# Start and end on the barrel in millimetres, and how many scrolls.
BANDS = ((3.0, 52.0, 8), (72.0, 101.0, 5))


# --- Ornaments ---

DOTS = 10  # Per millimetre.
WIDE, HIGH = 2048, 1024
# Where things lie in the picture, in millimetres.
FRAME_AT = (58.0, 12.0)  # The origin of the gun.
BAND_Z, BAND_HALF = 74.0, 5.0
ROSETTE = (168.0, 26.0, 16.0)


class Engraver:
    """Draws what stays standing. Everything else in a field is cut away."""

    def __init__(self):
        self.field = np.zeros((HIGH, WIDE))
        self.up = np.zeros((HIGH, WIDE))

    def dot(self, x, y, r, into=None):
        image = self.up if into is None else into
        x, y, r = x * DOTS, y * DOTS, r * DOTS
        x0, x1, y0, y1 = int(x - r - 2), int(x + r + 3), int(y - r - 2), int(y + r + 3)
        if x0 < 0 or y0 < 0 or x1 > WIDE or y1 > HIGH:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1]
        part = np.clip(r + 0.5 - np.hypot(xx - x, yy - y), 0, 1)
        image[y0:y1, x0:x1] = np.maximum(image[y0:y1, x0:x1], part)

    def curl(self, x, y, heading, length, bend0, bend1, width, power=1.3, drop=False):
        """A stroke that curls in more and more. Returns its points."""
        count, points = max(4, int(length * 7)), []
        for i in range(count):
            t = i / (count - 1)
            w = width * (math.sin(math.pi * min(1, 0.12 + t * 0.88)) ** 0.8 if drop else 1 - 0.55 * t)
            self.dot(x, y, max(0.10, w / 2))
            points.append((x, y, heading))
            heading += (bend0 + (bend1 - bend0) * t ** power) * length / count
            x += math.cos(heading) * length / count
            y += math.sin(heading) * length / count
        return points

    def scroll(self, x, y, r, way, width, turns=1.55, start=None):
        """A spiral with a flower in its middle and leaves on its back. way 1 starts
        at the top and runs clockwise, -1 is the same upside down."""
        points, count = [], 260
        for i in range(count):
            t = i / (count - 1)
            a = way * (math.pi / 2 - t * turns * math.tau) if start is None else start - way * t * turns * math.tau
            far = r * (1 - 0.74 * t ** 0.85)
            points.append((x + far * math.cos(a), y + far * math.sin(a), a - way * math.pi / 2))
            self.dot(points[-1][0], points[-1][1], width * (0.5 - 0.16 * t))
        self.dot(x, y, width * 0.62)
        for k in range(5):
            a = k / 5 * math.tau
            self.dot(x + width * 0.95 * math.cos(a), y + width * 0.95 * math.sin(a), width * 0.34)
        for share, big in ((0.16, 0.95), (0.27, 1.0), (0.38, 0.95), (0.50, 0.75), (0.62, 0.55)):
            px, py, turn = points[int(share * count)]
            self.curl(px, py, turn + way * 0.35, r * 0.62 * big, way * 0.5 / r, way * 3.4 / r, width * 1.25 * big, drop=True)
        return points

    def vine(self, x0, x1, middle, r, count, width):
        """A stem that waves from scroll to scroll."""
        pitch = (x1 - x0) / count
        for i in range(int((x1 - x0) * 8)):
            x = x0 + i / 8
            self.dot(x, middle + r * math.sin(math.pi * (x - x0) / pitch), width * 0.5)
        for i in range(count):
            way = -1 if i % 2 else 1
            x = x0 + (i + 0.5) * pitch
            self.scroll(x, middle, r, way, width)
            # Two leaves that spread where the stem crosses over.
            for turn in (0.5, 1.1):
                self.curl(x + pitch * 0.42, middle + way * r * 0.28, way * turn, r * 0.95, 0, way * 1.5 / r, width * 1.5, drop=True)

    def fill(self, outline):
        """The inside of an outline is a field. Returns the distance to its edge."""
        yy, xx = np.mgrid[0:HIGH, 0:WIDE] / DOTS
        inside, far = np.zeros(xx.shape, bool), np.full(xx.shape, 1e9)
        for (ax, ay), (bx, by) in zip(outline, outline[1:] + outline[:1]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((xx - ax) * dx + (yy - ay) * dy) / max(1e-9, dx * dx + dy * dy), 0, 1)
            far = np.minimum(far, np.hypot(xx - ax - t * dx, yy - ay - t * dy))
            if dy:
                inside ^= ((ay > yy) != (by > yy)) & (xx < ax + (yy - ay) * dx / dy)
        return np.where(inside, far, -far)

    def line(self, far, at, width):
        """A cut line along an outline, this far inside."""
        self.field = np.maximum(self.field, np.clip((width / 2 - abs(far - at)) * DOTS + 0.5, 0, 1))

    def save(self, name):
        deep = self.field * (1 - self.up)
        ground = deep.copy()
        for _ in range(3):  # Softens the walls of the cuts.
            deep = (deep + np.roll(deep, 1, 0) + np.roll(deep, -1, 0) + np.roll(deep, 1, 1) + np.roll(deep, -1, 1)) / 5
        dv, du = np.gradient(-deep)
        write_png(name, np.stack([0.5 - du * 1.5, 0.5 - dv * 1.5, ground], axis=-1))


def draw_ornaments():
    pen = Engraver()
    at = lambda points: [(y * 1000 + FRAME_AT[0], z * 1000 + FRAME_AT[1]) for y, z in points]
    # Frame: a line around it, and a field of scrolls below the barrel.
    whole = pen.fill(at(fillet(FRAME)))
    pen.line(whole, 1.25, 0.45)
    field = pen.fill(at(fillet(SCROLLS)))
    pen.field = np.maximum(pen.field, np.clip(field * DOTS, 0, 1))
    pen.up = np.maximum(pen.up, np.clip(1 - abs(field - 0.55) * DOTS / 1.6, 0, 1) * (field > 0))
    x0, _ = at([(0.0035, 0)])[0]
    pen.vine(x0 - 1, x0 + 51.5, FRAME_AT[1] + 14.9, 4.9, 5, 0.85)
    # A leaf on the tail.
    tx, ty = at([(-0.0290, 0.0068)])[0]
    pen.field = np.maximum(pen.field, np.clip(pen.fill(at(fillet(LEAF))) * DOTS, 0, 1))
    pen.scroll(tx + 4.6, ty + 3.2, 4.7, 1, 0.85)
    for heading, long, bend in ((3.42, 14.0, -0.05), (3.05, 7.5, -0.14)):
        pen.curl(tx + 2.0, ty - 1.0, heading, long, 0.0, bend, 1.5, drop=True)
    pen.curl(tx + 7.0, ty + 7.0, 2.2, 5.0, 0.0, 0.3, 1.3, drop=True)

    # The band on every side of the barrel: a field at the breech and one in front.
    for start, end, count in BANDS:
        low, high = BAND_Z - BAND_HALF * 0.74, BAND_Z + BAND_HALF * 0.74
        band = pen.fill([(start, BAND_Z), (start + 3, low), (end - 3, low), (end, BAND_Z), (end - 3, high), (start + 3, high)])
        pen.field = np.maximum(pen.field, np.clip(band * DOTS, 0, 1))
        pen.vine(start + 2.0, end - 2.0, BAND_Z, 2.75, count, 0.62)
    # Lines along the edges of the eight sides.
    yy = np.mgrid[0:HIGH, 0:WIDE][0] / DOTS
    xx = np.mgrid[0:HIGH, 0:WIDE][1] / DOTS
    for side in (1, -1):
        pen.field = np.maximum(pen.field, np.clip((0.20 - abs(yy - BAND_Z - side * BAND_HALF * 0.86)) * DOTS + 0.5, 0, 1) * (xx > 1.2) * (xx < 102.4))

    # Rosette: petals around a middle.
    cx, cy, r = ROSETTE
    far, turn = np.hypot(xx - cx, yy - cy) / r, np.arctan2(yy - cy, xx - cx)
    petals = 0.70 * abs(np.cos(turn * 4)) ** 0.55 + 0.16
    small = 0.44 * abs(np.cos(turn * 4 + math.pi / 2)) ** 0.5 + 0.14
    pen.field = np.maximum(pen.field, np.clip((0.90 - far) * r * DOTS, 0, 1))
    stands = np.maximum(np.clip((petals - far) * r * DOTS, 0, 1) * np.clip(abs(far - small) * r * DOTS / 2.5 - 0.6, 0, 1), np.clip((0.15 - far) * r * DOTS, 0, 1))
    pen.up = np.where(far < 0.95, stands * np.clip(abs(far - 0.19) * r * DOTS / 2.5 - 0.5, 0, 1), pen.up)
    pen.save("golden_gun_engraving")


def unwrap(obj, place):
    """place(point, normal) gives the spot in the picture in millimetres, or None."""
    mesh = obj.data
    layer = mesh.uv_layers.get("UVMap") or mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for i in poly.loop_indices:
            spot = place(mesh.vertices[mesh.loops[i].vertex_index].co, poly.normal)
            x, y = spot or (1.0, 99.0)
            layer.data[i].uv = (x * DOTS / WIDE, y * DOTS / HIGH)
    return obj


def on_frame(p, n):
    return (p.y * 1000 + FRAME_AT[0], p.z * 1000 + FRAME_AT[1]) if abs(n.x) > 0.96 and abs(p.x) > 0.0045 else None


def apothem(y):
    return 0.0098 + (0.0076 - 0.0098) * (y - BREECH) / (STEP - BREECH)


def band_cutters():
    """What sinks the fields on every side of the barrel."""
    tools = []
    for start, end, _ in BANDS:
        for k in range(8):
            a = k * math.pi / 4
            out, up = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            verts = []
            for more in (-SUNK, 0.002):
                for along, side in ((start, 0), (start + 3, -1), (end - 3, -1), (end, 0), (end - 3, 1), (start + 3, 1)):
                    y = BREECH + along / 1000
                    far = apothem(y)
                    verts.append(Vector((0, y, BORE_Z)) + out * (far + more) + up * (side * 0.74 * 0.4142 * far))
            faces = [tuple(range(6)), tuple(range(6, 12))] + [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)]
            tools.append(outside(mesh_object("t", verts, faces, "engraved")))
    return tools


def on_barrel(p, n):
    """Along the barrel, and across whichever of the eight sides it is."""
    out = Vector((n.x, 0, n.z))
    if out.length < 0.99:
        return None
    eighth = math.atan2(out.z, out.x) / (math.pi / 4)
    if abs(eighth - round(eighth)) > 0.06:
        return None
    a = round(eighth) * math.pi / 4
    up = Vector((-math.sin(a), 0, math.cos(a))) * (-1 if math.cos(a) < -0.01 else 1)
    across = (p - Vector((0, p.y, BORE_Z))).dot(up) / (0.4142 * apothem(p.y))
    return ((p.y - BREECH) * 1000, BAND_Z + across * BAND_HALF)


# --- Parts ---

def sweep(name, mat, path, half_x, half_out, sides=16):
    """A band along (y, z) points. half_x and half_out are functions of 0 to 1."""
    verts, n = [], len(path)
    for i, (y, z) in enumerate(path):
        a, b = Vector(path[max(0, i - 1)]), Vector(path[min(n - 1, i + 1)])
        way = (b - a).normalized()
        out = Vector((-way.y, way.x))
        t = i / (n - 1)
        for k in range(sides):
            s = k / sides * math.tau
            x = half_x(t) * math.copysign(abs(math.cos(s)) ** 0.8, math.cos(s))
            o = half_out(t) * math.copysign(abs(math.sin(s)) ** 0.8, math.sin(s))
            verts.append((x, y + out.x * o, z + out.y * o))
    faces = grid_faces(n, sides, closed=True) + [tuple(reversed(range(sides))), tuple(range((n - 1) * sides, n * sides))]
    obj = mesh_object(name, verts, faces, mat)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def curve(points, steps=14):
    """A smooth line through all points."""
    out, p = [], [points[0]] + list(points) + [points[-1]]
    for i in range(1, len(p) - 2):
        a, b, c, d = (np.array(q, float) for q in p[i - 1:i + 3])
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [tuple(points[-1])]


def on_handle(name, mat, rows, sides=44):
    """A piece around the grip. rows are (t, how much bigger in metres)."""
    verts = []
    for t, more in rows:
        yf, yb, half = HANDLE.front(t) + more, HANDLE.back(t) - more, HANDLE.half(t) + more
        for k in range(sides):
            a = k / sides * math.tau
            c, s = math.cos(a), math.sin(a)
            y = math.copysign(abs(s) ** HANDLE.ends, s)
            verts.append((half * math.copysign(abs(c) ** HANDLE.side, c), (yf + yb) / 2 + (yf - yb) / 2 * y, HANDLE.height(t) - HANDLE.slope * min(t, 1) * y * 0.5))
    n = len(rows)
    faces = [tuple(reversed(f)) for f in grid_faces(n, sides, closed=True)]
    faces += [tuple(range(sides)), tuple(reversed(range((n - 1) * sides, n * sides)))]
    return mesh_object(name, verts, faces, mat)


def frame():
    parts = []
    main = prism("Frame", "engraved", FRAME, -0.0092, 0.0092)
    tools = [
        # Slots for the hammer, the trigger, and the hinge and the catch of the barrel.
        prism("t", "engraved", [(-0.0700, 0.0040), (-0.0200, 0.0110, 0.006), (-0.0006, 0.0140, 0.003), (-0.0006, 0.06), (-0.07, 0.06)], -0.0034, 0.0034),
        prism("t", "engraved", rect(0.0290, 0.0520, -0.02, 0.0140, 0.002), -0.0036, 0.0036),
        prism("t", "engraved", rect(0.0560, 0.09, 0.0040, 0.04, 0.003), -0.0046, 0.0046),
        prism("t", "engraved", rect(0.0170, 0.0300, 0.0180, 0.04, 0.002), -0.0036, 0.0036),
        # The hole the firing pin comes through.
        turned("t", "engraved", [(0.0120, 0.0013), (0.02, 0.0013)], (0, BORE_Z), sides=20)]
    # The shield behind the barrel is round.
    for side in (1, -1):
        tools.append(section("t", "engraved", [(side * 0.0200, 0.0395), (side * 0.0200, 0.06), (side * 0.0040, 0.06), (side * 0.0040, 0.0482), (side * 0.0070, 0.0462), (side * 0.0086, 0.0430), (side * 0.0094, 0.0395)], -0.01, 0.02))
        # The tail gets narrow.
        tools.append(from_above("t", "engraved", [(side * 0.0092, -0.0300), (side * 0.0052, -0.0600), (side * 0.02, -0.0600), (side * 0.02, -0.0300)], -0.03, 0.05))
        # The scrolls lie in sunk fields.
        for field in (SCROLLS, LEAF):
            tools.append(prism("t", "engraved", field, *between(side, 0.0092 - SUNK, 0.03)))
    main = sliced(main, [-0.030, -0.012, 0.0, 0.030, 0.060])
    parts.append(unwrap(dress(main, 0.0014, tools, 0.00018), on_frame))

    # Grip: a gold collar, ivory, a thin band and a cap that is round below.
    parts.append(finish(on_handle("Collar", "gold", [(0.050, 0.0002), (0.053, 0.0010), (0.066, 0.0014), (0.084, 0.0014), (0.090, 0.0004)]), 0.0005, 2))
    parts.append(finish(on_handle("Ivory", "ivory", [(t, 0.0) for t in np.linspace(0.080, 0.945, 26)]), 0, angle=60))
    cap = [(0.915, 0.0002), (0.918, 0.0010), (0.930, 0.0010), (0.933, 0.0003), (0.940, 0.0003), (0.944, 0.0012), (0.985, 0.0014)]
    cap += [(0.985 + 0.062 * math.sin(a), 0.0014 - 0.0118 * (1 - math.cos(a))) for a in np.linspace(0.15, math.pi / 2, 12)]
    parts.append(finish(on_handle("Cap", "gold", cap), 0.0004, 2, 40))
    for side in (1, -1):
        # Cut diamonds below the medallion, in a raised border.
        rim = [(0.0, -0.0004), (0.0003, 0.0003), (0.0008, 0.0004), (0.0015, 0.0004), (0.0019, 0.0001)]
        parts.append(HANDLE.panel("ivory", side, 0.42, 0.885, lambda t: -0.70, lambda t: 0.62, rim, diamonds(0.0, 0.00045), (0.0014, 0.0019)))
        # A medallion let into the ivory, with beads around it.
        disc = lathe("Medallion", "engraved", [(-0.0020, 0.0078), (0.0006, 0.0078), (0.0010, 0.0075), (0.0012, 0.0070), (0.0011, 0.0065), (0.0007, 0.0062), (0.0007, 0.0060)], (0, 0), "X", 48,
                     lambda n, a: 1.0 + (0.018 * math.cos(a * 24) if n in (2, 3, 4) else 0.0), (False, True))
        disc = unwrap(disc, lambda p, n: (ROSETTE[0] + p.y / 0.0060 * ROSETTE[2], ROSETTE[1] + p.z / 0.0060 * ROSETTE[2]) if n.x > 0.9 and math.hypot(p.y, p.z) < 0.0061 else None)
        parts.append(HANDLE.fixed(disc, 0.30, 0.0, side))

    # Trigger guard: one slim band that swells below and ends in a curl.
    path = curve([(0.0640, 0.0090), (0.0725, -0.0010), (0.0765, -0.0120), (0.0725, -0.0235), (0.0600, -0.0315), (0.0420, -0.0338), (0.0240, -0.0325), (0.0140, -0.0270), (0.0112, -0.0160), (0.0125, -0.0040), (0.0150, 0.0040)], 7)
    parts.append(finish(sweep("Guard", "gold", path, lambda t: 0.0034 + 0.0024 * math.sin(math.pi * t) ** 2, lambda t: 0.0015 + 0.0004 * abs(math.cos(math.pi * t))), 0))
    return parts


def small_parts():
    parts = []
    for side in (1, -1):
        x = side * 0.0092
        parts.append(lathe("HingePin", "blued", outward(0, side, [(0.0080, 0.0056), (0.0094, 0.0056), (0.0100, 0.0050), (0.0100, 0.0044), (0.0095, 0.0042), (0.0095, 0.0036)]), (HINGE[1], HINGE[2]), "X", 32, ends=(False, False)))
        slot_ = lambda y, z, wide, out: prism("t", "gold", rect(y - 0.006, y + 0.006, z - wide, z + wide), *between(side, out, 0.02))
        parts.append(dress(turned("HingeScrew", "gold", outward(0, side, [(0.0085, 0.0036), (0.0103, 0.0036), (0.0109, 0.0031), (0.0111, 0.0018)]), (HINGE[1], HINGE[2]), "X", 24), 0, [slot_(HINGE[1], HINGE[2], 0.0005, 0.0101)], 0.0001))
        for y, z, r in ((HAMMER_PIVOT[1], HAMMER_PIVOT[2], 0.0031), (0.0465, 0.0028, 0.0019)):
            head = turned("Screw", "blued", outward(x, side, [(-0.0020, r), (0.0004, r), (0.0008, r * 0.86), (0.0010, r * 0.5)]), (y, z), "X", 20)
            parts.append(dress(head, 0, [slot_(y, z, 0.0004, 0.0096)], 0.0001))
    # Lever that opens the barrel, on the left under the thumb.
    parts.append(lathe("LeverHub", "blued", [(-0.0088, 0.0040), (-0.0112, 0.0040), (-0.0118, 0.0034), (-0.0118, 0.0022), (-0.0114, 0.0020), (-0.0114, 0.0012), (-0.0118, 0.0010)], (0.0072, 0.0320), "X", 24, ends=(False, True)))
    lever = [(0.0072, 0.0352, 0.003), (0.0104, 0.0320, 0.003), (0.0072, 0.0290, 0.003), (-0.0050, 0.0268, 0.006), (-0.0140, 0.0278, 0.002), (-0.0150, 0.0318, 0.002), (-0.0050, 0.0316, 0.006)]
    parts.append(dress(prism("Lever", "blued", lever, -0.0114, -0.0094), 0.0006, teeth("blued", -1, 0.0114, -0.0140, 0.0272, 0.0314, 6, 0.0013, depth=0.0006, steep=0.5), 0, segments=2))
    # Rear sight: a low leaf with a fine notch.
    blade = section("RearSight", "blued", [(-0.0056, 0.0465), (0.0056, 0.0465), (0.0066, 0.0508, 0.0015), (0.0046, 0.0532, 0.001), (-0.0046, 0.0532, 0.001), (-0.0066, 0.0508, 0.0015)],
                    REAR_SIGHT_Y, REAR_SIGHT_Y + 0.0026)
    notch = section("t", "blued", [(-0.0022, 0.0500, 0.001), (0.0022, 0.0500, 0.001), (0.0026, 0.06), (-0.0026, 0.06)], -0.01, 0.02)
    parts.append(finish(cut(blade, notch), 0.0003, 2))
    return parts


def body():
    return join("Body", frame() + small_parts())


def barrel():
    at = (0, BORE_Z)
    parts = []
    # Eight sides that get slimmer to the front.
    verts = []
    for y in (BREECH, STEP):
        r = apothem(y) / math.cos(math.pi / 8)
        verts += [(r * math.cos((k + 0.5) * math.pi / 4), y, BORE_Z + r * math.sin((k + 0.5) * math.pi / 4)) for k in range(8)]
    faces = [(k, k + 8, (k + 1) % 8 + 8, (k + 1) % 8) for k in range(8)] + [tuple(range(8)), tuple(reversed(range(8, 16)))]
    eight = mesh_object("Eight", verts, faces, "engraved")
    eight = cut(eight, turned("t", "engraved", [(0.0, 0.0051), (0.0480, 0.0051)], at, sides=40), turned("t", "engraved", [(0.0, 0.0061), (0.0158, 0.0061)], at, sides=40))
    turn = Matrix.Rotation(-(0.0098 - 0.0076) / (STEP - BREECH), 3, "X")
    y = BREECH + 0.062
    marks = [lettering("No 1", (0, y, BORE_Z + apothem(y)), 0.0046, depth=0.00025, turn=turn)]
    eight = dress(eight, 0.0006, band_cutters(), 0.00012, marks, segments=2)
    parts.append(unwrap(eight, on_barrel))
    # Rings, the round front half, and a muzzle that opens like a flower.
    rows = [(0.1170, 0.0070), (0.1174, 0.0086), (0.1178, 0.0088), (0.1194, 0.0088), (0.1198, 0.0086), (0.1204, 0.0078), (0.1216, 0.0078)]
    rope = len(rows)
    rows += [(0.1220 + 0.0046 * i / 8, 0.0082 + 0.0016 * math.sin(math.pi * i / 8)) for i in range(9)]
    rows += [(0.1270, 0.0078), (0.1282, 0.0078), (0.1286, 0.0083), (0.1290, 0.0084), (0.1300, 0.0084), (0.1304, 0.0083), (0.1310, 0.0074)]
    flute = len(rows)
    rows += [(0.1310 + 0.0950 * i / 14, 0.0074 - 0.0014 * i / 14) for i in range(1, 15)]
    bell = len(rows)
    rows += [(0.2264, 0.0066), (0.2268, 0.0070), (0.2282, 0.0070), (0.2286, 0.0067), (0.2290, 0.0062)]
    rows += [(0.2290 + 0.0140 * i / 7, 0.0062 + 0.0024 * (i / 7) ** 2) for i in range(1, 8)]
    rows += [(0.2434, 0.0090), (0.2440, 0.0092), (0.2466, 0.0092), (0.2474, 0.0088), (0.2480, 0.0080), (0.2478, 0.0072), (0.2468, 0.0064)]

    def carved(n, a):
        """A twisted ring like a rope, and eight flutes along the round half."""
        if rope <= n < rope + 9:
            return 1.0 + 0.035 * math.cos(a * 12 + (n - rope) * 0.40)
        if flute <= n < bell:
            deep = math.sin(math.pi * min(1.0, max(0.0, (n - flute) / (bell - 1 - flute)))) ** 0.35
            return 1.0 - 0.13 * deep * max(0.0, math.cos(a * 8 - math.pi)) ** 0.8
        return 1.0

    parts.append(lathe("Round", "gold", rows, at, sides=72, shape=carved, ends=(True, False), sharp=50, wear=False))
    parts.append(rifled("Bore", "blued", 0.2468, 0.0420, 0.0042, BORE_Z, crown=0.0022, deep=0.00030))
    # Lug for the hinge, and the hook that the lever holds.
    hy, hz = HINGE[1], HINGE[2]
    ring = [(hy + 0.0088 * math.cos(a), hz + 0.0088 * math.sin(a)) for a in np.linspace(math.radians(150), math.radians(390), 24)]
    parts.append(finish(prism("Lug", "gold", ring + [(hy + 0.0110, 0.0290), (hy - 0.0100, 0.0290)], -0.0042, 0.0042), 0.0005, 2))
    parts.append(finish(prism("Hook", "blued", [(0.0190, 0.0280), (0.0185, 0.0205, 0.001), (0.0215, 0.0195, 0.001), (0.0240, 0.0225, 0.002), (0.0270, 0.0280)], -0.0031, 0.0031), 0.0004, 2))
    # Ivory below, with a golden tip. Its back stays clear of the hinge.
    parts += fore_end()
    # A thin rib carries the front sight.
    parts.append(finish(prism("Ramp", "gold", [(0.2240, 0.0410), (0.2450, 0.0440), (0.2450, 0.0462, 0.001), (0.2400, 0.0464, 0.002), (0.2280, 0.0424, 0.004)], -0.0021, 0.0021), 0.0004, 2))
    parts.append(finish(prism("FrontSight", "blued", [(0.2355, 0.0440), (0.2440, 0.0450), (0.2436, 0.0490, 0.002), (0.2415, 0.0510, 0.001), (0.2398, 0.0505, 0.001)], -0.0007, 0.0007), 0.0002, 1))
    parts.append(lathe("Bead", "gold", [(0.2383, 0.0006), (0.2388, 0.0012), (0.2400, 0.0015), (0.2412, 0.0012), (0.2417, 0.0006)], (0, SIGHT_Z - 0.0011), sides=16, sharp=70))
    return join("Barrel", parts)


def fore_end():
    def piece(name, mat, spots, more=0.0):
        verts, sides = [], 32
        for y, wide, low in spots:
            for k in range(sides):
                a = k / sides * math.tau
                c, s = math.cos(a), math.sin(a)
                top = BORE_Z - 0.0042
                z = top + (top - low + more) * s if s < 0 else top + 0.001 * s
                verts.append(((wide + more) * math.copysign(abs(c) ** 0.88, c), y, z))
        n = len(spots)
        faces = [f for f in grid_faces(n, sides, closed=True)] + [tuple(reversed(range(sides))), tuple(range((n - 1) * sides, n * sides))]
        obj = mesh_object(name, verts, faces, mat)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(obj.data)
        bm.free()
        return obj

    def shape(t):
        """From the back to the front: wide and deep, then slim like a boat."""
        return 0.0100 - 0.0022 * t ** 1.5, 0.0180 + 0.0088 * t ** 1.25

    spots = lambda t0, t1, n: [(0.0830 + 0.0330 * t, *shape(t)) for t in np.linspace(t0, t1, n)]
    return [finish(piece("ForeCap", "gold", spots(0.0, 0.07, 3), 0.0006), 0.0005, 2, 40),
            finish(piece("ForeIvory", "ivory", spots(0.05, 0.92, 10)), 0, angle=60),
            finish(piece("ForeTip", "gold", spots(0.90, 0.99, 3), 0.0006), 0.0005, 2, 40)]


def golden_trigger():
    """Where the one of the other guns is, but slimmer."""
    outer = [(0.0405 + 0.0070 * math.sin(math.pi * t) - 0.003 * t, 0.012 - 0.036 * t) for t in [i / 18 for i in range(19)]]
    inner = [(y - 0.0042 + 0.0014 * (i / 18), z) for i, (y, z) in enumerate(outer)]
    shoe = prism("Trigger", "blued", outer + inner[::-1], -0.0030, 0.0030)
    # Three fine grooves along its face.
    lines = [prism("t", "blued", [(y - 0.0004, z) for y, z in outer[4:-2]] + [(0.07, outer[-3][1]), (0.07, outer[4][1])], x - 0.00025, x + 0.00025) for x in (-0.0011, 0.0, 0.0011)]
    return join("Trigger", [dress(shoe, 0.0009, lines, 0)])


def hammer():
    """Drawn with the nose on the firing pin, then cocked."""
    ring = [(0.0050 * math.cos(a), 0.0050 * math.sin(a)) for a in np.linspace(math.radians(160), math.radians(380), 16)]
    spur = curve([(0.0052, 0.0065), (0.0062, 0.0115), (0.0078, 0.0130), (0.0078, 0.0195), (0.0045, 0.0220), (-0.0030, 0.0212), (-0.0100, 0.0220), (-0.0162, 0.0262), (-0.0186, 0.0256),
                  (-0.0160, 0.0204), (-0.0100, 0.0172), (-0.0048, 0.0160), (-0.0026, 0.0120), (-0.0046, 0.0060)], 5)
    shape = prism("Hammer", "blued", ring + spur, -0.0031, 0.0031)
    grooves = [prism("t", "blued", [(y - 0.0005, 0.0330), (y + 0.0005, 0.0330), (y, 0.0212 + max(0, -0.010 - y) * 0.68)], -0.01, 0.01) for y in [-0.0160 + i * 0.0012 for i in range(8)]]
    part = dress(shape, 0.0008, grooves, 0)
    part.data.transform(Matrix.Translation(HAMMER_PIVOT) @ Matrix.Rotation(math.radians(HAMMER_FALL), 4, "X"))
    return join("Hammer", [part])


def bullet():
    """One golden cartridge, drawn in the barrel."""
    y, at = 0.0146, (0, BORE_Z)
    rows = [(0.0, 0.0046), (0.0002, 0.0053), (0.0006, 0.0057), (0.0012, 0.0057), (0.0015, 0.0049), (0.0022, 0.0046), (0.0030, 0.0049), (0.0200, 0.0049), (0.0203, 0.0047), (0.0208, 0.0047), (0.0211, 0.0049), (0.0235, 0.0049), (0.0240, 0.0045)]
    parts = [lathe("Case", "gold", [(y + p, r) for p, r in rows], at, sides=36)]
    tip = [(0.0236, 0.0043), (0.0262, 0.0043), (0.0266, 0.0040), (0.0270, 0.0043)] + [(0.0270 + 0.0064 * math.sin(a), 0.0043 * math.cos(a) ** 0.8) for a in np.linspace(0.1, 1.45, 9)]
    parts.append(lathe("Tip", "gold", [(y + p, r) for p, r in tip], at, sides=32, sharp=50))
    parts.append(lathe("Primer", "blued", [(y + 0.001, 0.0017), (y - 0.0001, 0.0017), (y - 0.0003, 0.0014)], at, sides=18, ends=(False, True)))
    return join("Bullet", parts)


# What holster and hands polish: middle, reach, strength.
RUBBED = [
    ((0, 0.2460, BORE_Z), (0.020, 0.024, 0.020), 0.6), ((0, -0.0470, 0.002), (0.020, 0.024, 0.014), 0.6), ((-0.011, -0.0100, 0.029), (0.004, 0.012, 0.008), 0.8),
    ((0, 0.0430, -0.032), (0.014, 0.040, 0.012), 0.5), ((0, 0.0450, -0.014), (0.010, 0.014, 0.022), 0.7), ((0, -0.0440, -0.060), (0.030, 0.045, 0.060), 0.4),
    ((0, -0.0300, 0.040), (0.008, 0.016, 0.012), 0.7), ((0, 0.1000, 0.024), (0.016, 0.030, 0.010), 0.4)]


if __name__ == "__main__":
    reset()
    write_fine_surface()
    draw_ornaments()
    save_pistol("golden_gun", [body(), barrel(), golden_trigger(), hammer()], [bullet()],
                {"Barrel": HINGE, "Hammer": HAMMER_PIVOT, "Bullet": BULLET}, pale="ivory", spots=RUBBED, polished=("gold", "engraved"))
