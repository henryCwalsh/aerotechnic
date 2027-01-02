"""Building blocks for the maps: what you see (Model) and what you hit (Map).

Run a map script with any Python that has numpy, from the project folder:
    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" art/maps/thornwick.py
Everything is in Godot's axes and in metres: +Y is up, -Z is forward. Red lives at +Z.
A visible face lies exactly on the solid behind it. Otherwise bullet holes, which
sit 4 mm in front of the solid, float in the air or are hidden.
"""
import json
import math
import os
import struct
from contextlib import contextmanager

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UP = np.array([0.0, 1.0, 0.0])
# Metres that one repeat of each material's texture covers. Textures are in map_textures.py.
TILE = {}
RNG = np.random.default_rng(5)
# What does not sound like stone, as the colour that Surfaces.kind_of() knows it by.
SOUNDS = {**dict.fromkeys(("planks", "shingle", "timber", "wood"), "Color(0.72, 0.62, 0.48, 1)"),
          **dict.fromkeys(("steel", "iron", "grating", "rust", "copper", "gold"), "Color(0.45, 0.6, 0.7, 1)")}


def vec(*p):
    return np.array(p, dtype=float)


def unit(v):
    return v / max(1e-9, float(np.linalg.norm(v)))


def yaw(degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def turn(axis, degrees):
    """Rotation around any axis."""
    x, y, z = unit(np.array(axis, float))
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    k = 1 - c
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s], [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
                     [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


class Model:
    """Collects faces by material and part of the map, and writes them as a .glb.

    Colours are multiplied with the texture: 1 leaves it alone. Vary them a little
    from piece to piece, so that big walls do not look stamped."""

    # Whether the other end shows small things again. Not on a map that stands only once.
    mirrored = True

    def __init__(self, cell=(30.0, 28.0)):
        self.cell = cell
        self.faces = {}
        self.matrix = np.eye(3)
        self.origin = np.zeros(3)
        self.swap = {}
        self.tint = np.ones(3)
        self.tier = ""
        self.other_end = False
        # Materials whose shadow nobody would miss: flat on a wall or floor, or a light
        # themselves. They go into parts named Flat, which are not drawn for the shadows.
        self.flat = set()

    # --- Where things go ---

    @contextmanager
    def at(self, x=0.0, y=0.0, z=0.0, ry=0.0, basis=None, scale=1.0, swap=None, tint=None):
        """Everything inside is placed, turned and coloured like this. Can be nested."""
        old = self.matrix, self.origin, self.swap, self.tint
        self.origin = self.origin + self.matrix @ vec(x, y, z)
        self.matrix = self.matrix @ yaw(ry) @ (np.eye(3) if basis is None else basis) * scale
        if swap:
            self.swap = {**self.swap, **swap}
        if tint is not None:
            self.tint = self.tint * np.array(tint if np.ndim(tint) else [tint] * 3, float)
        try:
            yield self
        finally:
            self.matrix, self.origin, self.swap, self.tint = old

    def face(self, points, mat, color=1.0, grain=None, normals=None, uvs=None, flip=False):
        """A flat polygon, counter-clockwise from outside. Convex, or see prism().
        color may be one per point, for soft shades such as dirt under a ledge.
        grain is the way the texture's U axis runs, for planks and boards."""
        if self.tier and self.other_end:
            return
        p = np.array([tuple(q) for q in points], float) @ self.matrix.T + self.origin
        shaded = np.ndim(color) > 0 and len(color) == len(p) and np.ndim(color[0]) > 0
        if flip:
            p = p[::-1]
            color = color[::-1] if shaded else color
            normals = None if normals is None else normals[::-1]
            uvs = None if uvs is None else uvs[::-1]
        # By hand: there are hundreds of thousands of faces, and numpy is slow with small things.
        nx = ny = nz = 0.0
        (ox, oy, oz), *rest = p.tolist()
        for (ax, ay, az), (bx, by, bz) in zip(rest, rest[1:]):
            ax, ay, az, bx, by, bz = ax - ox, ay - oy, az - oz, bx - ox, by - oy, bz - oz
            nx, ny, nz = nx + ay * bz - az * by, ny + az * bx - ax * bz, nz + ax * by - ay * bx
        long = math.sqrt(nx * nx + ny * ny + nz * nz)
        if long < 1e-10:
            return
        n = np.array((nx / long, ny / long, nz / long))
        mat = self.swap.get(mat, mat)
        if uvs is None:
            if grain is not None:
                g = self.matrix @ np.asarray(grain, float)
                t = g - n * float(g @ n)
                t = unit(t) if np.linalg.norm(t) > 1e-3 * np.linalg.norm(g) else unit(np.cross(UP, n) if abs(n[1]) < 0.99 else vec(1, 0, 0))
            else:
                flat = math.hypot(n[2], n[0])
                t = np.array((n[2] / flat, 0.0, -n[0] / flat)) if abs(n[1]) < 0.99 else vec(1, 0, 0)
            b = np.array((n[1] * t[2] - n[2] * t[1], n[2] * t[0] - n[0] * t[2], n[0] * t[1] - n[1] * t[0]))
            uvs = p @ np.array((t, -b)).T / TILE.get(mat, 2.0)
        if normals is None:
            normals = [n] * len(p)
        else:
            normals = np.array([tuple(q) for q in normals], float) @ self.matrix.T
            normals = normals / np.maximum(1e-9, np.sqrt((normals * normals).sum(1)))[:, None]
        c = self.tint * (np.array(color, float) if np.ndim(color) else np.full(3, float(color)))
        middle = p.mean(0)
        # Small things go by smaller parts, so that they can vanish from near to far.
        size = 0.5 if self.tier in ("Clutter", "Far") else 1.0
        if self.tier == "Beyond":  # Seen from everywhere: one part for all.
            middle = (0, 0, 0)
        key = (int(math.floor(middle[0] / self.cell[0] / size)), int(math.floor(middle[2] / self.cell[1] / size)), mat, self.tier)
        self.faces.setdefault(key, []).append((p, normals, uvs, np.clip(c, 0, 1)))

    @contextmanager
    def only(self, tier):
        """What is drawn inside goes into parts of its own. "Clutter" shows only from near,
        "Far" is a plain stand-in for it that shows only from further away, and "Beyond"
        is out of reach and throws no shadow. See MapModel. All are written once, and the
        blue end shows the same again: so nothing in them has the colour of an end."""
        old, self.tier = self.tier, tier
        try:
            yield self
        finally:
            self.tier = old

    def quad(self, a, b, c, d, mat, color=1.0, **more):
        self.face([a, b, c, d], mat, color, **more)

    # --- Shapes. The origin of each is in the middle of its foot, unless it says otherwise ---

    def box(self, size, mat, color=1.0, bevel=0.0, grain=None, top=None, skip=""):
        """top: another material for the upper face. skip: any of "+x-x+y-y+z-z", for
        faces nobody can see. Leave them out: they cost and they flicker."""
        w, h, d = size[0] / 2, size[1], size[2] / 2
        b = min(bevel, w * 0.45, h * 0.45, d * 0.45)
        corner = lambda x, y, z: vec(x * w, h * (y + 1) / 2, z * d)
        sides = {"+x": ((1, 0, 0), (0, 0, -1), (0, 1, 0)), "-x": ((-1, 0, 0), (0, 0, 1), (0, 1, 0)), "+y": ((0, 1, 0), (1, 0, 0), (0, 0, -1)),
                 "-y": ((0, -1, 0), (1, 0, 0), (0, 0, 1)), "+z": ((0, 0, 1), (1, 0, 0), (0, 1, 0)), "-z": ((0, 0, -1), (-1, 0, 0), (0, 1, 0))}
        for name, (n, t, u) in sides.items():
            if name in skip:
                continue
            n, t, u = (np.array(k, float) for k in (n, t, u))
            pts = [corner(*(n + i * t + j * u)) - b * (i * t + j * u) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            self.face(pts, top if name == "+y" and top else mat, color, grain=grain)
        if b <= 0:
            return
        axes = np.eye(3)
        for i, j in ((0, 1), (1, 2), (2, 0)):
            k = 3 - i - j
            for si in (-1, 1):
                for sj in (-1, 1):
                    names = [("+" if si > 0 else "-") + "xyz"[i], ("+" if sj > 0 else "-") + "xyz"[j]]
                    if any(one in skip for one in names):
                        continue
                    ends = [corner(*(si * axes[i] + sj * axes[j] + e * axes[k])) - b * e * axes[k] for e in (-1, 1)]
                    a, c = si * b * axes[i], sj * b * axes[j]
                    pts = [ends[0] - c, ends[1] - c, ends[1] - a, ends[0] - a]
                    way = np.cross(pts[1] - pts[0], pts[2] - pts[0]) @ (si * axes[i] + sj * axes[j])
                    # Shaded from one side to the other, so the edge looks round.
                    soft = [si * axes[i]] * 2 + [sj * axes[j]] * 2
                    self.face(pts, mat, np.clip(np.multiply(color, 1.08), 0, 1), grain=grain, normals=soft, flip=way < 0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    if any(one in skip for one in (("+x" if sx > 0 else "-x"), ("+y" if sy > 0 else "-y"), ("+z" if sz > 0 else "-z"))):
                        continue
                    c = corner(sx, sy, sz)
                    s = vec(sx, sy, sz) * b
                    pts = [c - vec(0, s[1], s[2]), c - vec(s[0], 0, s[2]), c - vec(s[0], s[1], 0)]
                    self.face(pts, mat, color, normals=[sx * axes[0], sy * axes[1], sz * axes[2]], flip=sx * sy * sz < 0)

    def beam(self, a, b, w, h, mat, color=1.0, bevel=0.0, up=(0, 1, 0), skip=""):
        """A box from point a to point b, w wide and h high around that line. The
        grain runs along it."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        way = unit(b - a)
        side = np.cross(way, np.asarray(up, float))
        side = unit(side) if np.linalg.norm(side) > 1e-3 else vec(1, 0, 0)
        over = np.cross(side, way)
        with self.at(*a, basis=np.stack([side, way, over], axis=1)):
            self.box((w, float(np.linalg.norm(b - a)), h), mat, color, bevel, grain=(0, 1, 0), skip=skip)

    def lathe(self, profile, mat, color=1.0, sides=16, smooth=True, start=0.0, sweep=360.0, caps=True):
        """Turns a list of (radius, height) around the Y axis, from the bottom up on
        the outside. Two points at the same place make a sharp edge where smooth."""
        full = abs(sweep - 360.0) < 1e-6
        ring = [math.radians(start + sweep * i / sides) for i in range(sides + 1)]
        mat_real = self.swap.get(mat, mat)
        size = TILE.get(mat_real, 2.0)
        widest = max(r for r, _ in profile)
        around = max(1, round(2 * math.pi * widest * abs(sweep) / 360 / size))
        run = 0.0
        slopes = []
        for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
            slopes.append(unit(vec(y1 - y0, r0 - r1, 0)) if (r0, y0) != (r1, y1) else None)
        for k, ((r0, y0), (r1, y1)) in enumerate(zip(profile, profile[1:])):
            if slopes[k] is None:
                continue
            low = high = slopes[k]
            if smooth:
                if k > 0 and slopes[k - 1] is not None and slopes[k - 1] @ low > 0.5:
                    low = unit(low + slopes[k - 1])
                if k + 1 < len(slopes) and slopes[k + 1] is not None and slopes[k + 1] @ high > 0.5:
                    high = unit(high + slopes[k + 1])
            length = math.hypot(r1 - r0, y1 - y0)
            for i in range(sides):
                a, b = ring[i], ring[i + 1]
                d = lambda t: vec(math.sin(t), 0, math.cos(t))
                pts, nor, uv = [], [], []
                for t, r, y, n, u, v in ((a, r0, y0, low, i, 0), (b, r0, y0, low, i + 1, 0), (b, r1, y1, high, i + 1, length), (a, r1, y1, high, i, length)):
                    pts.append(d(t) * r + UP * y)
                    nor.append(d(t) * n[0] + UP * n[1])
                    uv.append((u * around / sides, -(run + v) / size))
                keep = [0, 1, 2, 3] if r0 > 1e-6 and r1 > 1e-6 else [0, 1, 2] if r1 <= 1e-6 else [0, 2, 3]
                self.face([pts[q] for q in keep], mat, color, normals=[nor[q] for q in keep] if smooth else None, uvs=[uv[q] for q in keep])
            run += length
        if caps and full:
            for (r, y), way in ((profile[0], -1), (profile[-1], 1)):
                if r > 1e-6:
                    self.face([vec(math.sin(t) * r, y, math.cos(t) * r) for t in ring[:-1]], mat, color, flip=way < 0)

    def cylinder(self, r, h, mat, color=1.0, sides=16, top=None, **more):
        self.lathe([(r, 0), (r if top is None else top, h)], mat, color, sides, **more)

    def sphere(self, r, mat, color=1.0, sides=12, rings=7):
        """Around its own middle."""
        self.lathe([(max(0.0, r * math.sin(math.pi * i / rings)), -r * math.cos(math.pi * i / rings)) for i in range(rings + 1)], mat, color, sides, caps=False)

    def prism(self, outline, z0, z1, mat, color=1.0, ends=True, sides=True, end_mat=None, grain=None):
        """Pushes an outline of (x, y) points, counter-clockwise seen from +Z, from z0
        back to z1 in front. It may have dents, but no holes."""
        outline = [tuple(map(float, q)) for q in outline]
        if ends:
            for tri in _ears(outline):
                self.face([vec(*q, z1) for q in tri], end_mat or mat, color, grain=grain)
                self.face([vec(*q, z0) for q in tri], end_mat or mat, color, flip=True, grain=grain)
        if sides:
            for a, b in zip(outline, outline[1:] + outline[:1]):
                self.face([vec(*a, z0), vec(*b, z0), vec(*b, z1), vec(*a, z1)], mat, color, grain=grain)

    def strip(self, inner, outer, z0, z1, mat, color=1.0, closed=False):
        """A frame between two outlines with equally many (x, y) points, like the stones
        around an arch. Both go counter-clockwise seen from +Z."""
        pairs = list(zip(inner, outer))
        if closed:
            pairs.append(pairs[0])
        for (a, b), (c, d) in zip(pairs, pairs[1:]):
            self.face([vec(*a, z1), vec(*b, z1), vec(*d, z1), vec(*c, z1)], mat, color)
            self.face([vec(*a, z0), vec(*b, z0), vec(*d, z0), vec(*c, z0)], mat, color, flip=True)
            self.face([vec(*b, z1), vec(*b, z0), vec(*d, z0), vec(*d, z1)], mat, color)
            self.face([vec(*a, z1), vec(*a, z0), vec(*c, z0), vec(*c, z1)], mat, color, flip=True)
        if not closed:
            for (a, b), way in ((pairs[0], False), (pairs[-1], True)):
                self.face([vec(*a, z0), vec(*b, z0), vec(*b, z1), vec(*a, z1)], mat, color, flip=way)

    def tube(self, path, r, mat, color=1.0, sides=8, caps=True):
        """A round pipe along points, with smooth sides. Put more points in a bend."""
        path = [np.asarray(p, float) for p in path]
        rings, side = [], None
        for i, p in enumerate(path):
            way = unit(unit(p - path[i - 1]) * (i > 0) + unit(path[min(i + 1, len(path) - 1)] - p) * (i + 1 < len(path)))
            if side is None:
                side = unit(np.cross(way, UP)) if abs(way[1]) < 0.95 else vec(1, 0, 0)
            side = unit(side - way * float(side @ way))
            over = np.cross(way, side)
            rings.append([(p, side * math.cos(t) + over * math.sin(t)) for t in (2 * math.pi * k / sides for k in range(sides))])
        size = TILE.get(self.swap.get(mat, mat), 2.0)
        around, run = max(1, round(2 * math.pi * r / size)), 0.0
        for i, (one, two) in enumerate(zip(rings, rings[1:])):
            length = float(np.linalg.norm(path[i + 1] - path[i]))
            for k in range(sides):
                j = (k + 1) % sides
                corners = ((one[k], k, run), (one[j], k + 1, run), (two[j], k + 1, run + length), (two[k], k, run + length))
                self.face([c[0] + c[1] * r for c, _, _ in corners], mat, color, normals=[c[1] for c, _, _ in corners],
                          uvs=[(v / size, u * around / sides) for _, u, v in corners])
            run += length
        if caps:
            for one, way in ((rings[0], True), (rings[-1], False)):
                self.face([p + n * r for p, n in one], mat, color, flip=way)

    def stairs(self, width, height, depth, mat, color=1.0, rise=0.15, side_mat=None):
        """Steps under a ramp of this size that rises towards -Z like GrayboxBlock's. The
        front edge of every step touches the ramp, so feet never sink in."""
        count = max(1, round(height / rise))
        h, d, w = height / count, depth / count, width / 2
        for i in range(count):
            y0, y1 = i * h, (i + 1) * h
            z0, z1 = depth / 2 - i * d, depth / 2 - (i + 1) * d
            # The tread of the step below ends here, so this riser starts at y0 - h.
            shade = np.multiply(color, 0.94 + 0.1 * RNG.random())
            self.quad((-w, y0, z0), (w, y0, z0), (w, y0, z1), (-w, y0, z1), mat, shade) if i else None
            self.quad((-w, y0, z1), (w, y0, z1), (w, y1, z1), (-w, y1, z1), mat, np.multiply(shade, 0.9))
            for s in (-1, 1):
                if y0 > 0:
                    self.face([(s * w, 0, z0), (s * w, 0, z1), (s * w, y0, z1), (s * w, y0, z0)], side_mat or mat, color, flip=s < 0)

    # --- Writing it down ---

    def count(self):
        return sum(len(f[0]) - 2 for one in self.faces.values() for f in one)

    def rough(self, least=0.03):
        """The same map for a mirror on wet ground: whole, with one surface per material,
        and without goods, bevels and whatever else is thinner than least. Lights stay."""
        plain = Model()
        for (_, _, mat, tier), faces in self.faces.items():
            if tier == "Clutter":
                continue
            for p, normals, uvs, color in faces:
                if mat not in self.flat:
                    ends = np.roll(p, -1, 0)
                    area = np.linalg.norm(np.cross(p - p[0], ends - p[0]).sum(0)) / 2
                    if area < least * max(np.linalg.norm(ends - p, axis=1).max(), .15):
                        continue
                one = plain.faces.setdefault((0, 0, mat, ""), [])
                one.append((p, normals, uvs, color))
                if tier:  # Those are there once for both ends.
                    one.append((p * (-1, 1, -1), np.asarray(normals) * (-1, 1, -1), uvs, color))
        return plain

    def save(self, name):
        """Writes models/maps/<name>.glb. One object per part of the map, with one
        surface per material. MapModel puts the materials on by name."""
        blob, views, access, meshes, nodes = bytearray(), [], [], [], []
        mats = sorted({key[2] for key in self.faces})

        def put(array, kind, target, bounds=False):
            while len(blob) % 4:
                blob.append(0)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes, "target": target})
            if array.dtype == np.int8:  # Three small numbers and an empty one: they have to start at every fourth byte.
                views[-1]["byteStride"] = 4
            blob.extend(array.tobytes())
            code = {"float32": 5126, "uint32": 5125, "uint16": 5123, "uint8": 5121, "int8": 5120}[array.dtype.name]
            one = {"bufferView": len(views) - 1, "componentType": code, "count": len(array), "type": kind}
            if code in (5120, 5121):
                one["normalized"] = True
            if bounds:
                one.update(min=[float(v) for v in array.min(0)], max=[float(v) for v in array.max(0)])
            access.append(one)
            return len(access) - 1

        cells = {}
        for (x, z, mat, tier), faces in sorted(self.faces.items()):
            tier = tier or ("Flat" if mat in self.flat else "Part")
            cells.setdefault((x, z, tier), []).append((mat, faces))
        for (x, z, tier), surfaces in cells.items():
            parts = []
            for mat, faces in surfaces:
                counts = np.array([len(f[0]) for f in faces])
                rows = np.concatenate([np.concatenate([np.round(np.concatenate([one[k] for one in faces]), digits) for k, digits in ((0, 4), (1, 3), (2, 4))], axis=1),
                                       np.round(np.concatenate([np.broadcast_to(one[3], (len(one[0]), 3)) for one in faces]) * 255)], axis=1) + 0.0
                # Equal corners become one, in the order they came.
                _, first, back = np.unique(rows, axis=0, return_index=True, return_inverse=True)
                order = np.argsort(first)
                place = np.empty(len(order), int)
                place[order] = np.arange(len(order))
                ids, data = place[back.reshape(-1)], rows[first[order]]
                index, starts = [], np.cumsum(counts) - counts
                for size in np.unique(counts):
                    at = starts[counts == size]
                    for i in range(1, size - 1):
                        index.append(np.stack([at, at + i, at + i + 1], axis=1))
                index = ids[np.concatenate(index)].reshape(-1)
                rgba = np.concatenate([_linear(data[:, 8:11] / 255.0) * 255, np.full((len(data), 1), 255.0)], axis=1)
                normals = data[:, 3:6] / np.linalg.norm(data[:, 3:6], axis=1, keepdims=True)
                parts.append({"attributes": {"POSITION": put(data[:, :3].astype(np.float32), "VEC3", 34962, True), "NORMAL": put(np.round(np.pad(normals, ((0, 0), (0, 1))) * 127).astype(np.int8), "VEC3", 34962),
                                             "TEXCOORD_0": put(data[:, 6:8].astype(np.float32), "VEC2", 34962), "COLOR_0": put(np.round(rgba).astype(np.uint8), "VEC4", 34962)},
                              "indices": put(index.astype(np.uint16 if len(data) < 65535 else np.uint32), "SCALAR", 34963), "material": mats.index(mat)})
            title = f"{tier}_{x}_{z}".replace("-", "m")
            meshes.append({"name": title, "primitives": parts})
            nodes.append({"name": title, "mesh": len(meshes) - 1})
            if tier not in ("Part", "Flat") and self.mirrored:
                assert not {"paint_red", "glow_red"} & {mat for mat, _ in surfaces}, title
                nodes.append({"name": title + "_N", "mesh": len(meshes) - 1, "rotation": [0, 1, 0, 0]})
        while len(blob) % 4:
            blob.append(0)
        head = {"asset": {"version": "2.0", "generator": "mapkit"}, "extensionsUsed": ["KHR_mesh_quantization"], "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
                "materials": [{"name": m} for m in mats], "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
        text = json.dumps(head, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        path = os.path.join(ROOT, "models", "maps", name + ".glb")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as file:
            file.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
            file.write(struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob)
        print(f"{name}.glb: {self.count()} triangles, {len(nodes)} parts, {sum(len(m['primitives']) for m in meshes)} surfaces, {len(mats)} materials: {', '.join(mats)}")


def _linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _ears(points):
    """Cuts an outline into triangles."""
    pts, out = list(points), []
    cross = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    while len(pts) > 3:
        for i in range(len(pts)):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
            if cross(a, b, c) <= 1e-12:
                continue
            if any(q not in (a, b, c) and cross(a, b, q) >= -1e-9 and cross(b, c, q) >= -1e-9 and cross(c, a, q) >= -1e-9 for q in pts):
                continue
            out.append((a, b, c))
            pts.pop(i)
            break
        else:
            pts.pop(min(range(len(pts)), key=lambda i: abs(cross(pts[i - 1], pts[i], pts[(i + 1) % len(pts)]))))
    return out + [tuple(pts)]


def arch(width, spring, pointed=1.0, steps=6):
    """The curve of an arch from its right foot over the top to its left, as (x, y)
    points that start at the height spring. pointed 0 is round, 1 is Gothic."""
    half = width / 2
    away = half * pointed
    r = half + away
    top = math.acos(away / r)
    right = [(r * math.cos(top * i / steps) - away, spring + r * math.sin(top * i / steps)) for i in range(steps + 1)]
    return right + [(-x, y) for x, y in right[-2::-1]]


def arch_height(width, pointed=1.0):
    return arch(width, 0.0, pointed)[6][1]


def smooth(points, n):
    """More points on a soft curve through these."""
    p = [tuple(q) for q in points]
    q = [tuple(2 * a - b for a, b in zip(p[0], p[1]))] + p + [tuple(2 * a - b for a, b in zip(p[-1], p[-2]))]
    out = []
    for i in range(1, len(q) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3) for a, b, c, d in zip(*q[i - 1:i + 3])))
    return out + [p[-1]]


class Map:
    """The solid side of a map, and its scene file. Nothing here is drawn: the look comes
    from a Model. Describe the red end (+Z); two() and friends turn it by 180 degrees
    for blue and draw the look twice as well."""

    def __init__(self, name, model, swap=None):
        self.name, self.model, self.swap = name, model, swap or {}
        self.out, self.groups, self.names = [], [], set()
        self.shapes, self.spots = [], []

    @contextmanager
    def _one(self, side):
        self.model.other_end = side == "N"
        with self.model.at(ry=0 if side == "S" else 180, swap=self.swap if side == "N" else None):
            yield
        self.model.other_end = False

    def both(self, draw):
        """Calls draw(model) for red and, turned around, for blue. Look only."""
        for side in "SN":
            with self._one(side):
                draw(self.model)

    def _node(self, group, name, p, ry, script, props):
        assert (group, name) not in self.names, (group, name)
        self.names.add((group, name))
        if group not in self.groups:
            self.groups.append(group)
            self.out.append(f'[node name="{group}" type="Node3D" parent="."]\n')
        ry = ((ry + 180) % 360) - 180
        self.out.append(f'[node name="{name}" type="StaticBody3D" parent="{group}"]\nposition = Vector3({_f(p)})\nrotation_degrees = Vector3(0, {ry:g}, 0)\n'
                        f'script = ExtResource("{script}")\nshown = false\n{self._sound(p, ry, dict(props))}' + "".join(f"{k} = {v}\n" for k, v in props))

    def _sound(self, p, ry, props):
        """Marks where to put the colour, and remembers a spot on top of the solid. The
        look is often drawn after the solid, so save() finds out what lies there."""
        if "line" in props:
            q = [float(v) for v in props["line"][len("PackedVector3Array("):-1].split(",")]
            i = len(q) // 6 * 3
            a, b = vec(*q[i - 3:i]), vec(*q[i:i + 3])
            away = unit(np.cross(unit(b - a), UP))
            spot = (a + b) / 2 + away * float(props["side_width"]) * .3 - UP * float(props["side_height"]) * .3
        elif "size" in props:
            x, y, z = [float(v) for v in props["size"][len("Vector3("):-1].split(",")]
            spot = vec(x * .23, y * (.5 if props["kind"] else 1), 0 if props["kind"] else z * .23)
        elif "points" in props:
            q = np.array([float(v) for v in props["points"][len("PackedVector3Array("):-1].split(",")]).reshape(-1, 3)
            spot = vec(q[:, 0].mean(), q[:, 1].max(), q[:, 2].mean())
        else:
            spot = vec(float(props["width"]) * .23, float(props["height"]) * .1, 0)
        self.spots.append(vec(*p) + yaw(ry) @ spot)
        return f"<sound {len(self.spots) - 1}>"

    def _sounds(self, text):
        """What is drawn nearest to each spot decides how the solid sounds."""
        parts = []
        for key, faces in self.model.faces.items():
            if key[3]:
                continue  # Too small to step on, or out of reach.
            kind = SOUNDS.get(key[2])
            for q, *_ in faces:
                n = np.cross(q[1] - q[0], q[2] - q[0])
                if n[1] > .3 * np.linalg.norm(n):
                    parts.append((np.min(q, axis=0), np.max(q, axis=0), kind))
        low, high = np.array([q[0] for q in parts]), np.array([q[1] for q in parts])
        for i, spot in enumerate(self.spots):
            away = np.linalg.norm(np.maximum(0, np.maximum(low - spot, spot - high)), axis=1)
            near = np.flatnonzero(away < away.min() + .02)
            # Of those that lie there, the largest: not a nail or a stripe.
            best = near[np.argmax(np.prod((high - low)[near][:, ::2], axis=1))]
            kind = parts[best][2] if away[best] < .6 else None
            text = text.replace(f"<sound {i}>", f"color = {kind}\n" if kind else "")
        return text

    def _pair(self, group, name, p, ry, script, props):
        x, y, z = p
        self._node(group, name + "S", p, ry, script, props)
        self._node(group, name + "N", (-x, y, -z), ry + 180, script, props)

    def add(self, group, name, p, size, ry=0.0, ramp=False):
        """One solid box, or a ramp that rises towards its own -Z. p is the middle of its foot."""
        self._node(group, name, p, ry, "block", [("kind", int(ramp)), ("size", f"Vector3({_f(size)})")])

    def two(self, group, name, p, size, ry=0.0, ramp=False, draw=None):
        """The same for both ends. draw(model, size) draws one of them around its own foot."""
        self._pair(group, name, p, ry, "block", [("kind", int(ramp)), ("size", f"Vector3({_f(size)})")])
        if draw:
            self._draw(p, ry, lambda m: draw(m, size))

    def span(self, group, name, x0, x1, y0, y1, z0, z1, draw=None):
        """two(), from corner to corner."""
        self.two(group, name, ((x0 + x1) / 2, y0, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), draw=draw)

    def launch(self, group, name, p, ry, width, height, top=0.4, draw=None):
        """A LaunchRamp. draw(model, outline, width) gets (distance from the back, height) points."""
        self._pair(group, name, p, ry, "launch", [("width", f"{width:g}"), ("height", f"{height:g}"), ("top", f"{top:g}")])
        if draw:
            self._draw(p, ry, lambda m: draw(m, launch_outline(height, top), width))

    def surf(self, group, name, line, width, height, draw=None):
        """A SurfRamp. draw(model, cuts) gets (top, right foot, left foot) at every point."""
        text = _f([v for q in line for v in q])
        self._pair(group, name, (0, 0, 0), 0, "surf", [("line", f"PackedVector3Array({text})"), ("side_width", f"{width:g}"), ("side_height", f"{height:g}")])
        if draw:
            self._draw((0, 0, 0), 0, lambda m: draw(m, surf_cuts(line, width, height)))

    def faces(self, group, name, triangles, both=True, cores=()):
        """A solid of any form: closed, with these triangles (corners in the red end's
        coordinates, counter-clockwise from outside). Such a shape is hollow for the
        physics, so give massive ones cores: lists of points that span a filling."""
        shape = f"faces_{len(self.shapes)}"
        # Godot counts the other way around.
        data = ", ".join(_f(q) for a, b, c in triangles for q in (a, c, b))
        self.shapes.append(f'[sub_resource type="ConcavePolygonShape3D" id="{shape}"]\ndata = PackedVector3Array({data})\n')
        for i, points in enumerate(cores):
            self.shapes.append(f'[sub_resource type="ConvexPolygonShape3D" id="{shape}_{i}"]\npoints = PackedVector3Array({", ".join(_f(q) for q in points)})\n')
        if group not in self.groups:
            self.groups.append(group)
            self.out.append(f'[node name="{group}" type="Node3D" parent="."]\n')
        for side, ry in (("S", 0), ("N", 180)) if both else (("", 0),):
            assert (group, name + side) not in self.names, (group, name + side)
            self.names.add((group, name + side))
            self.out.append(f'[node name="{name}{side}" type="StaticBody3D" parent="{group}"]\nrotation_degrees = Vector3(0, {ry}, 0)\n')
            self.out.append(f'[node name="Shape" type="CollisionShape3D" parent="{group}/{name}{side}"]\nshape = SubResource("{shape}")\n')
            for i in range(len(cores)):
                self.out.append(f'[node name="Core{i}" type="CollisionShape3D" parent="{group}/{name}{side}"]\nshape = SubResource("{shape}_{i}")\n')

    def _draw(self, p, ry, draw):
        for side in "SN":
            with self._one(side), self.model.at(*p, ry=ry):
                draw(self.model)

    def save(self, looks, start, spawns, home, hills, flag, hoop, half_size, hoop_radius=2.75, targets=(), zones=(), glows=None, scenes=()):
        """Everything is given for red. looks are the names of .glb files in models/maps;
        those that end in _skyline throw no shadows. targets are for playing alone. glows:
        (place, colour, strength) of each sign of the whole map, for MapGlows. scenes: (name, path) of others to put at the origin."""
        neg = lambda p: (-p[0], p[1], -p[2])
        lift = lambda pts: "Array[Vector3]([" + ", ".join(f"Vector3({_f((p[0], p[1] + 0.05, p[2]))})" for p in pts) + "])"
        ext = [("PackedScene", "world/test_rig.tscn", "rig"), ("Script", "world/graybox_block.gd", "block"), ("Script", "world/sky_walls.gd", "sky"), ("Script", "world/match_points.gd", "points"),
               ("Script", "world/launch_ramp.gd", "launch"), ("Script", "world/surf_ramp.gd", "surf"), ("Script", "world/core_hoop.gd", "hoop"), ("Script", "world/map_model.gd", "look")]
        ext += [("PackedScene", f"models/maps/{one}.glb", one) for one in looks]
        ext += [("PackedScene", path, one) for one, path in scenes]
        s = "[gd_scene format=3]\n\n" + "".join(f'[ext_resource type="{t}" path="res://{p}" id="{i}"]\n' for t, p, i in ext) + "".join("\n" + one for one in self.shapes)
        s += f'\n[node name="{self.name}" type="Node3D"]\n\n[node name="TestRig" parent="." instance=ExtResource("rig")]\nposition = Vector3({_f((start[0], start[1] + 0.05, start[2]))})\n'
        s += f'\n[node name="MatchPoints" type="Node3D" parent="."]\nscript = ExtResource("points")\nspawns = {lift(list(spawns) + [neg(p) for p in spawns])}\n'
        s += f"home_spawns_1 = {lift(home)}\nhome_spawns_2 = {lift([neg(p) for p in home])}\nhills = Array[Vector3]([{', '.join(f'Vector3({_f(p)})' for p in hills)}])\n"
        if zones:
            s += f"zones = Array[Vector3]([{', '.join(f'Vector3({_f(p)})' for p in zones)}])\n"
        s += f"flag_1 = Vector3({_f(flag)})\nflag_2 = Vector3({_f(neg(flag))})\ncore_start = Vector3(0, 0, 0)\n"
        for one in looks:
            far = one.endswith("_skyline")
            s += f'\n[node name="{"Skyline" if far else "Look"}" type="Node3D" parent="."]\nscript = ExtResource("look")\n' + ("shadows = false\n" if far else "")
            s += f'\n[node name="Model" parent="{"Skyline" if far else "Look"}" instance=ExtResource("{one}")]\n'
        s += "\n" + self._sounds("\n".join(self.out))
        for title, p, team in (("Red", hoop, 1), ("Blue", neg(hoop), 2)):
            s += f'\n[node name="Hoop{title}" type="StaticBody3D" parent="."]\nposition = Vector3({_f(p)})\nscript = ExtResource("hoop")\nteam = {team}\nradius = {hoop_radius:g}\n'
        s += f'\n[node name="SkyWalls" type="StaticBody3D" parent="."]\nscript = ExtResource("sky")\nhalf_size = Vector2({half_size[0]:g}, {half_size[1]:g})\n'
        for one, _ in scenes:
            s += f'\n[node name="{one}" parent="." instance=ExtResource("{one}")]\n'
        if glows:
            s = s.replace("\n\n", '\n\n[ext_resource type="Script" path="res://world/atmosphere/map_glows.gd" id="glows"]\n', 1)
            s += f'\n[node name="Glows" type="Node3D" parent="."]\nscript = ExtResource("glows")\nspots = PackedVector3Array({_f(v for p, _, _ in glows for v in p)})\n'
            s += f"colors = PackedColorArray({_f(v for _, c, strong in glows for v in (*c, strong))})\n"
        path = os.path.join(ROOT, "world", self.name.lower())
        open(path + ".tscn", "w", newline="\n").write(s)
        t = '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="res://world/target_dummy.tscn" id="1"]\n[ext_resource type="PackedScene" path="res://world/shooting_dummy.tscn" id="2"]\n\n[node name="Targets" type="Node3D"]\n'
        for title, p, kind, extra in targets:
            t += f'\n[node name="{title}" parent="." instance=ExtResource("{kind}")]\nposition = Vector3({_f(p)})\n{extra}'
        open(path + "_targets.tscn", "w", newline="\n").write(t)
        print(f"{self.name}: {len(self.names)} solids")


def _f(v):
    return ", ".join(f"{round(float(x), 4):g}" for x in v)


def launch_outline(height, top=0.4, lip_degrees=80.0):
    """The same points as LaunchRamp.outline()."""
    lip = math.radians(lip_degrees)
    radius = height / (1.0 - math.cos(lip))
    steps = max(4, round(lip_degrees / 5.0))
    return [(top + radius * (math.sin(lip) - math.sin(lip * i / steps)), radius * (1.0 - math.cos(lip * i / steps))) for i in range(steps + 1)] + [(0.0, height)]


def surf_cuts(line, side_width, side_height):
    """The same corners as SurfRamp._cut()."""
    line = [np.asarray(p, float) for p in line]
    flat = lambda v: unit(vec(v[0], 0, v[2])) if math.hypot(v[0], v[2]) > 1e-9 else np.zeros(3)
    cuts = []
    for i, p in enumerate(line):
        before, after = flat(p - line[max(i - 1, 0)]), flat(line[min(i + 1, len(line) - 1)] - p)
        way = unit(before + after)
        wider = 1.0 / max(0.5, float(way @ (after if np.any(after) else before)))
        right, down = np.cross(way, UP) * side_width * wider, -UP * side_height
        cuts.append((p, p + right + down, p - right + down))
    return cuts
