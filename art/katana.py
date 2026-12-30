"""Historical katana: 71 cm blade, 16 mm curve, plain polished wood handle.

The guard sits at the origin, the blade points up and the edge faces forward.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

BLADE = 0.71
CURVE_RADIUS = BLADE ** 2 / (8 * 0.016)
TIP = 0.036
RIDGE = 0.33  # Ridge line, as a share of the width from the spine.
HANDLE = 0.262
BLADE_START = 0.006


def bend(z):
    """Sideways offset and slope of the gentle curve, towards the spine."""
    return 0.02 * z - z * z / (2 * CURVE_RADIUS), 0.02 - z / CURVE_RADIUS


def place(x, y, z):
    offset, slope = bend(z)
    length = math.hypot(1, slope)
    return (x, offset + y / length, z - y * slope / length)


def blade():
    # Half the section, spine to edge: share of width, share of half thickness.
    half = [(-0.045, 0.0), (0.0, 0.80), (0.11, 0.87), (0.22, 0.935), (RIDGE, 1.0)]
    for i in range(1, 13):
        g = i / 12
        half.append((RIDGE + (1 - RIDGE) * g, max((1 - g) ** 0.92, 0.012)))
    stations = [BLADE * i / 170 * (1 - TIP / BLADE) for i in range(171)]
    stations += [BLADE - TIP * (1 - (i / 40)) for i in range(1, 41)]
    verts, uvs = [], []
    ring = half + [(f, -t) for f, t in reversed(half[1:-1])]
    ring_closed = ring + [ring[0]]  # The seam runs along the spine.
    for s in stations:
        share = s / BLADE
        width = 0.0315 + (0.0225 - 0.0315) * share
        thick = 0.0072 + (0.0050 - 0.0072) * share
        into = max(0.0, (s - (BLADE - TIP)) / TIP)
        spine = -width * 0.5
        if into > 0:
            # The edge sweeps up to meet the spine, as on a real point.
            taper = max(1 - into ** 1.75, 0.004)
            width *= taper
            thick *= max(1 - into ** 1.4, 0.01)
        for f, t in ring_closed:
            verts.append(place(t * thick * 0.5, spine + f * width, s + BLADE_START))
            uvs.append((share, (f + 0.045) / 1.045))
    cols = len(ring_closed)
    faces = grid_faces(len(stations), cols)
    faces = [tuple(reversed(f)) for f in faces]
    obj = mesh_object("Blade", verts, faces, "steel", uvs)
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    # Crisp lines: spine edges, ridge, cutting edge, and the line where the tip starts.
    ridge_index = 4
    edge_index = len(half) - 1
    sharp = {0, 1, ridge_index, edge_index, 2 * edge_index - ridge_index, 2 * edge_index - 1, cols - 1}
    tip_row = 170
    layer = mesh.attributes.new("sharp_edge", "BOOLEAN", "EDGE")
    for edge in mesh.edges:
        a, b = edge.vertices
        along = a % cols == b % cols and a % cols in sharp
        across = a // cols == b // cols == tip_row and min(a % cols, b % cols) >= ridge_index \
            and max(a % cols, b % cols) <= 2 * edge_index - ridge_index
        layer.data[edge.index].value = along or across
    return obj


def oval(angle, half_x, half_y, power=2.3):
    c, s = math.cos(angle), math.sin(angle)
    return (half_x * math.copysign(abs(c) ** (2 / power), c), half_y * math.copysign(abs(s) ** (2 / power), s))


def lathe(name, mat, rows, sides=72, power=2.3, cap_low=False, cap_high=False, tile=1.0):
    """Stacks ovals: rows of (z, half_x, half_y)."""
    verts, uvs = [], []
    length = 0.0
    for i, (z, hx, hy) in enumerate(rows):
        if i:
            length += math.dist(rows[i], rows[i - 1])
        for k in range(sides + 1):
            x, y = oval(k / sides * math.tau, hx, hy, power)
            verts.append(place(x, y, z))
            uvs.append((length * tile, k / sides))
    faces = grid_faces(len(rows), sides + 1)
    if rows[-1][0] < rows[0][0]:
        faces = [tuple(reversed(f)) for f in faces]
    for wanted, row in ((cap_low, 0), (cap_high, len(rows) - 1)):
        if wanted:
            face = [row * (sides + 1) + k for k in range(sides)]
            faces.append(tuple(face if (row > 0) == (rows[-1][0] > rows[0][0]) else reversed(face)))
    obj = mesh_object(name, verts, faces, mat, uvs)
    smooth(obj, 32)
    return obj


def rounded(z0, z1, hx, hy, r, steps=5, mid=None):
    """Oval drum with rounded rims. mid adds a gentle change in size along it."""
    rows = []
    for i in range(steps + 1):
        a = math.pi / 2 * i / steps
        rows.append((z0 + r * (1 - math.sin(a)) if z1 > z0 else z0 - r * (1 - math.sin(a)),
                     hx - r * (1 - math.cos(a)), hy - r * (1 - math.cos(a))))
    rows = [(z0 + (r - r * math.cos(math.pi / 2 * i / steps)) * (1 if z1 > z0 else -1),
             hx - r + r * math.sin(math.pi / 2 * i / steps), hy - r + r * math.sin(math.pi / 2 * i / steps))
            for i in range(steps + 1)]
    if mid:
        rows += mid
    sign = 1 if z1 > z0 else -1
    rows += [(z1 - (r - r * math.sin(math.pi / 2 * i / steps)) * sign,
              hx - r + r * math.cos(math.pi / 2 * i / steps), hy - r + r * math.cos(math.pi / 2 * i / steps))
             for i in range(steps + 1)]
    return rows


def flat_plate(name, mat, outlines, thickness, bevel, z):
    """Cut-out plate: the first outline is the rim, the rest are holes."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "2D"
    curve.fill_mode = "BOTH"
    curve.extrude = thickness * 0.5 - bevel
    curve.bevel_depth = bevel
    curve.bevel_resolution = 4
    curve.offset = -bevel
    for points in outlines:
        spline = curve.splines.new("POLY")
        spline.points.add(len(points) - 1)
        for point, (x, y) in zip(spline.points, points):
            point.co = (x, y, 0, 1)
        spline.use_cyclic_u = True
    curve.materials.append(material(mat))
    obj = link(bpy.data.objects.new(name, curve))
    obj.location = (0, bend(z)[0], z)
    bpy.context.view_layer.update()
    obj = apply(obj)
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        co = mesh.vertices[loop.vertex_index].co
        layer.data[loop.index].uv = (co.x / 0.09 + 0.5, co.y / 0.09 + 0.5 + co.z * 4)
    smooth(obj, 40)
    return obj


def guard():
    """Round iron guard with a cut-out pattern of six petals and side slots."""
    n = 160
    rim = []
    for i in range(n):
        a = i / n * math.tau
        r = 0.0385 + 0.0006 * math.cos(4 * a)
        rim.append((r * math.cos(a) * 0.975, r * math.sin(a)))
    slot = [oval(i / 40 * math.tau, 0.0044, 0.0150, 3.0) for i in range(40)]
    holes = []
    # Openwork between two arcs, leaving spokes. None sit where the spacers do.
    for centre in (32, 90, 148, 212, 270, 328):
        width = 17 if centre in (90, 270) else 19
        inner, outer = (0.0275, 0.0335) if centre in (90, 270) else (0.0225, 0.0335)
        pts = []
        for i in range(17):
            a = math.radians(centre - width + 2 * width * i / 16)
            pts.append((outer * math.cos(a), outer * math.sin(a)))
        for i in range(17):
            a = math.radians(centre + width * 0.72 - 2 * width * 0.72 * i / 16)
            scoop = inner + 0.0026 * math.cos((i / 16 - 0.5) * math.pi)
            pts.append((scoop * math.cos(a), scoop * math.sin(a)))
        holes.append(pts)
    plate = flat_plate("Guard", "iron", [rim, slot] + holes, 0.0052, 0.0011, 0.0)
    # Raised rolled rim.
    rows, sides = [], 20
    verts, uvs = [], []
    for i in range(n + 1):
        a = i / n * math.tau
        r = 0.0375 + 0.0006 * math.cos(4 * a)
        for k in range(sides + 1):
            b = k / sides * math.tau
            rr = r + 0.0023 * math.cos(b)
            verts.append((rr * math.cos(a) * 0.975, rr * math.sin(a), 0.0036 * math.sin(b)))
            uvs.append((i / n * 3, k / sides * 0.2))
    ring = mesh_object("Rim", verts, grid_faces(n + 1, sides + 1), "iron", uvs)
    smooth(ring, 60)
    return [plate, ring]


def handle():
    parts = []
    # Spacers on both sides of the guard, collar, then the wood with a waist.
    parts.append(lathe("SpacerUp", "brass", rounded(0.0026, 0.0044, 0.0125, 0.0205, 0.0006), cap_high=True))
    parts.append(lathe("SpacerDown", "brass", rounded(-0.0026, -0.0044, 0.0135, 0.0205, 0.0006), cap_high=True))
    top, low = -0.0044, -0.0044 - 0.0125
    parts.append(lathe("Ferrule", "iron", rounded(top, low, 0.0148, 0.0206, 0.0014, 6)))
    # A fine brass line sits in the ferrule.
    parts.append(lathe("FerruleLine", "brass", rounded(-0.0118, -0.0136, 0.0152, 0.0210, 0.0005, 4)))
    bottom = -HANDLE
    rows = []
    for i in range(81):
        t = i / 80
        z = low + (bottom - low) * t
        waist = 1 - 0.075 * math.sin(math.pi * min(1, t * 1.02)) ** 1.2
        swell = 1 + 0.02 * t
        rows.append((z, 0.0141 * waist * swell, 0.0198 * waist * swell))
    parts.append(lathe("Wood", "wood", rows, sides=96, tile=1 / 0.262))
    cap = [(bottom, 0.0141, 0.0200)]
    cap += [(bottom - 0.0004, 0.0149, 0.0208), (bottom - 0.0012, 0.0153, 0.0212), (bottom - 0.0075, 0.0153, 0.0212)]
    for i in range(1, 10):
        a = math.pi / 2 * i / 9
        cap.append((bottom - 0.0075 - 0.0058 * math.sin(a), 0.0153 * max(math.cos(a) ** 0.6, 0.02),
                    0.0212 * max(math.cos(a) ** 0.6, 0.02)))
    parts.append(lathe("Pommel", "iron", cap, cap_high=True))
    # Bamboo pegs through the handle hold the blade in.
    for z in (-0.062, -0.196):
        offset = bend(z)[0]
        waist = 0.0141 * (1 - 0.075 * math.sin(math.pi * (low - z) / (low - bottom)) ** 1.2)
        for side in (1, -1):
            verts, uvs = [], []
            profile = [(0.0004, 0.00055), (0.0012, 0.0005), (0.0022, 0.00015), (0.0026, -0.0008)]
            for r, h in profile:
                for k in range(25):
                    a = k / 24 * math.tau
                    verts.append((side * (waist + h - 0.0001), offset + r * math.cos(a), z + r * math.sin(a)))
                    uvs.append((0.5 + r * 20 * math.cos(a), 0.5 + r * 20 * math.sin(a)))
            faces = grid_faces(len(profile), 25)
            faces.append(tuple(reversed(range(24))))
            if side < 0:
                faces = [tuple(reversed(f)) for f in faces]
            peg = mesh_object("Peg", verts, faces, "bamboo", uvs)
            smooth(peg, 60)
            parts.append(peg)
    return parts


def collar():
    """Wedge collar that locks the blade in its scabbard."""
    rows = []
    for i in range(13):
        t = i / 12
        rows.append((0.0044 + 0.026 * t, 0.0058 - 0.0009 * t, 0.0178 - 0.0008 * t))
    top = rows[-1]
    rows += [(top[0] + 0.0004, top[1] - 0.0003, top[2] - 0.0003), (top[0] + 0.0006, top[1] - 0.0009, top[2] - 0.0009)]
    return lathe("Collar", "brass", rows, power=3.6, cap_high=True)


def blade_textures():
    h, w = 512, 4096
    v = np.linspace(0, 1, h)[:, None] * 1.045 - 0.045  # Share of width from the spine.
    u = np.linspace(0, 1, w)[None, :]
    # Temper line: slow swells with small teeth, turning back at the tip.
    line = 0.70 + 0.16 * (noise(1, w, 1, 34, 2) - 0.5) * 2 + 0.018 * (noise(1, w, 1, 150, 2) - 0.5) * 2
    line = line - 0.10 * step(0.955, 0.995, u) * (1 - 0.3 * step(0.99, 1.0, u))
    fuzzy = line + 0.018 * (noise(h, w, 40, 700, 3) - 0.5)
    hard = step(-0.008, 0.012, v - fuzzy)
    glow = np.exp(-((v - fuzzy) / 0.014) ** 2)
    flat = step(RIDGE - 0.004, RIDGE + 0.004, v)
    # Folded steel grain: long flowing layers.
    warp = (noise(h, w, 5, 30, 4) - 0.5) * 0.35
    rows = np.linspace(0, 1, h)[:, None] + warp
    grain = 0.5 + 0.5 * np.sin(rows * 2 * math.pi * 34 + noise(h, w, 14, 150, 3) * 6)
    grain = grain * 0.35 + noise(h, w, 120, 700, 3) * 0.65
    polish = noise(h, w, 256, 24, 2)  # Very fine polishing lines along the blade.
    tone = 0.80 + 0.0 * v
    tone = tone + flat * (1 - hard) * ((grain - 0.5) * 0.05 - 0.12)
    tone = tone + hard * 0.10 + glow * flat * 0.16
    tone = tone - (1 - flat) * 0.02 + (polish - 0.5) * 0.018
    albedo = np.stack([tone * 0.985, tone * 0.995, tone * 1.01], axis=-1)
    rough = 0.13 + flat * (1 - hard) * (0.03 + (grain - 0.5) * 0.04) + hard * 0.15 + glow * flat * 0.05
    rough = rough - (1 - flat) * 0.06 + (polish - 0.5) * 0.045 + (noise(h, w, 4, 30, 4) - 0.5) * 0.05
    height = flat * (1 - hard) * grain * 0.05 + polish * 0.06
    write_png("katana_steel_albedo", albedo)
    write_png("katana_steel_orm", orm(1.0, rough, 1.0))
    write_png("katana_steel_normal", normal_map(height, 0.55))


def wood_textures():
    h, w = 1024, 2048  # u runs along the handle, v around it.
    v = np.linspace(0, 1, h)[:, None]
    u = np.linspace(0, 1, w)[None, :]
    around = 2 * math.pi * v
    # Cut through growth rings of a log slightly off the handle's axis.
    wander = (noise(h, w, 3, 3, 3) - 0.5) * 0.30
    distance = np.hypot(np.cos(around) * 0.7 + 1.9 + 0.35 * u + wander, np.sin(around) * 1.0 + 0.25 * np.sin(u * 3))
    rings = (distance * 34 + (noise(h, w, 40, 12, 2) - 0.5) * 0.5) % 1.0
    late = step(0.15, 0.75, rings) * (1 - step(0.80, 1.0, rings))
    fibre = noise(h, w, 500, 14, 3)
    pores = step(0.70, 0.80, noise(h, w, 420, 46, 2)) * (0.35 + 0.65 * late)
    broad = noise(h, w, 4, 5, 3)
    light, dark = np.array([0.215, 0.082, 0.032]), np.array([0.058, 0.020, 0.010])
    mix = np.clip(late * 0.55 + (fibre - 0.5) * 0.55 + (broad - 0.5) * 0.45 + 0.12, 0, 1)[..., None]
    albedo = light * (1 - mix) + dark * mix
    albedo = albedo * (1 - 0.45 * pores[..., None])
    # Darker where dirt and oil gather by the metal ends.
    ends = np.clip(np.exp(-u / 0.018) + np.exp(-(1 - u) / 0.018), 0, 1)
    albedo = albedo * (1 - 0.45 * ends[..., None])
    rough = 0.27 + 0.08 * late + 0.22 * pores + (fibre - 0.5) * 0.10 + (broad - 0.5) * 0.08 + ends * 0.12
    height = -pores * 0.8 - late * 0.12 + fibre * 0.14
    # Colours above are linear light; the file holds sRGB.
    srgb = np.where(albedo <= 0.0031308, albedo * 12.92, 1.055 * np.clip(albedo, 1e-6, 1) ** (1 / 2.4) - 0.055)
    write_png("katana_wood_albedo", srgb)
    write_png("katana_wood_orm", orm(1 - 0.5 * ends, rough, 0.0))
    write_png("katana_wood_normal", normal_map(height, 1.1))


def fitting_textures():
    """One neutral hammered and worn surface, tinted per metal in Godot."""
    n = 1024
    pits = noise(n, n, 46, 46, 3)
    fine = noise(n, n, 240, 240, 2)
    stain = noise(n, n, 5, 5, 5)
    tone = 0.80 + (stain - 0.5) * 0.34 + (pits - 0.5) * 0.16
    rough = 0.42 + (stain - 0.5) * 0.30 + (fine - 0.5) * 0.12
    write_png("metal_worn_albedo", np.repeat(tone[..., None], 3, axis=-1))
    write_png("metal_worn_orm", orm(1.0, rough, 1.0))
    write_png("metal_worn_normal", normal_map(pits * 1.4 + fine * 0.12, 2.2))


reset()
main = join("Katana", [blade(), collar()] + guard() + handle())
save("katana", [main])
if "--no-textures" not in sys.argv:
    blade_textures()
    wood_textures()
    fitting_textures()
