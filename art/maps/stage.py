"""What the themed maps are built with: Monolith, Paper West, Inkwash, Afterglow, Mirage and
Sunken. Everything here is solid and drawn at once, so that both always fit.

Each map is its own script next to this one. Run it with any Python that has numpy (Paper
West needs Pillow too), and then, from the project folder:
    godot --headless --path . --import
    godot --headless --path . -s art/bake_light.gd -- <map>
    godot --path . -s art/map_cards.gd -- <map>
Describe the red end (+Z): the same is added for blue, turned by 180 degrees. once=True is
for what stands in the middle and is its own opposite. The looks of the materials are in
models/maps/materials, and their shaders in world/styles.
"""
from mapkit import *
from mapkit import _f

SOLID = "Color(0.62, 0.63, 0.65, 1)"


class Stage(Map):
    def __init__(self, name, swap=None, cell=(24.0, 24.0), sounds=None):
        super().__init__(name, Model(cell), swap)
        self.m = self.model
        self.count = 0
        self.more_nodes = ""
        SOUNDS.update(sounds or {})

    def _next(self, what):
        self.count += 1
        return f"{what}{self.count}"

    # --- Solid shapes. once: only this one, otherwise a second one for blue ---

    def _place(self, once, p, ry, script, props, draw, what):
        name = self._next(what)
        if once:
            self._node("Map", name, p, ry, script, props)
            with self.m.at(*p, ry=ry):
                draw(self.m)
        else:
            self._pair("Map", name, p, ry, script, props)
            self._draw(p, ry, draw)

    def box(self, x0, x1, y0, y1, z0, z1, mat, color=1.0, bevel=0.03, top=None, skip="", once=False, ry=0.0, look=True):
        """From corner to corner. Turned by ry around its own middle."""
        size = (x1 - x0, y1 - y0, z1 - z0)
        self._place(once, ((x0 + x1) / 2, y0, (z0 + z1) / 2), ry, "block", [("kind", 0), ("size", f"Vector3({_f(size)})")],
                    lambda m: m.box(size, mat, color, bevel, top=top, skip=skip) if look else None, "Box")

    def ramp(self, x, y, z, wide, high, deep, mat, ry=0.0, color=1.0, once=False, steps=None, side=None):
        """Rises towards its own -Z. (x, y, z) is the middle of its foot. With steps it
        looks like stairs of that height, but is as smooth as any ramp."""
        def draw(m):
            w, d = wide / 2, deep / 2
            if steps:
                m.stairs(wide, high, deep, mat, color, steps, side or mat)
            else:
                m.face([(-w, 0, d), (w, 0, d), (w, high, -d), (-w, high, -d)], mat, color)
                for s in (-1, 1):
                    m.face([(s * w, 0, d), (s * w, 0, -d), (s * w, high, -d)], side or mat, color, flip=s < 0)
            m.face([(w, 0, -d), (-w, 0, -d), (-w, high, -d), (w, high, -d)], side or mat, color)
        self._place(once, (x, y, z), ry, "block", [("kind", 1), ("size", f"Vector3({_f((wide, high, deep))})")], draw, "Ramp")

    def launch_ramp(self, x, z, ry, mat, wide=3.0, high=3.0, color=1.0, y=0.0, trim=None):
        def draw(m):
            line = launch_outline(high)
            s = wide / 2
            for i, ((d0, h0), (d1, h1)) in enumerate(zip(line, line[1:])):
                last = trim and i >= len(line) - 3
                m.face([(-s, h0, d0), (s, h0, d0), (s, h1, d1), (-s, h1, d1)], trim if last else mat, color)
                for e in (-1, 1):
                    m.face([(e * s, 0, d0), (e * s, 0, d1), (e * s, h1, d1), (e * s, h0, d0)], mat, color, flip=e < 0)
            m.face([(s, 0, 0), (-s, 0, 0), (-s, high, 0), (s, high, 0)], mat, color)
        name = self._next("Launch")
        self.launch("Map", name, (x, y, z), ry, wide, high)
        self._draw((x, y, z), ry, draw)

    def hull(self, points, draw=None, p=(0, 0, 0), ry=0.0, once=False):
        """A solid around points, given from p and turned by ry."""
        name = self._next("Hull")
        for side, turned in ((("", 0),) if once else (("S", 0), ("N", 180))):
            spin = yaw(turned) @ yaw(ry)
            at = yaw(turned) @ vec(*p)
            flat = ", ".join(_f(at + spin @ vec(*q)) for q in points)
            if "Map" not in self.groups:
                self.groups.append("Map")
                self.out.append('[node name="Map" type="Node3D" parent="."]\n')
            self.names.add(("Map", name + side))
            sound = self._sound((0, 0, 0), 0, {"points": f"PackedVector3Array({flat})"})
            self.out.append(f'[node name="{name}{side}" type="StaticBody3D" parent="Map"]\nscript = ExtResource("hull")\npoints = PackedVector3Array({flat})\n{sound}')
        if draw:
            if once:
                with self.m.at(*p, ry=ry):
                    draw(self.m)
            else:
                self._draw(p, ry, draw)

    def prism(self, outline, z0, z1, mat, p=(0, 0, 0), ry=0.0, color=1.0, once=False, end_mat=None):
        """A convex outline of (x, y), counter-clockwise from +Z, from z0 to z1."""
        self.hull([(x, y, z) for x, y in outline for z in (z0, z1)], lambda m: m.prism(outline, z0, z1, mat, color, end_mat=end_mat), p, ry, once)

    def column(self, x, z, r, y0, y1, mat, sides=12, color=1.0, top=None, once=False, draw=None):
        """Round, or with few sides. draw replaces the plain look."""
        t = r if top is None else top
        ring = [2 * math.pi * i / sides for i in range(sides)]
        points = [(math.sin(a) * q, y, math.cos(a) * q) for q, y in ((r, 0), (t, y1 - y0)) for a in ring]
        self.hull(points, draw or (lambda m: m.cylinder(r, y1 - y0, mat, color, sides, top=t)), (x, y0, z), once=once)

    def wall(self, a, b, y1, thick, mat, doors=(), y0=0.0, color=1.0, once=False, end_mat=None, arch_steps=8):
        """A wall from (x, z) to (x, z). Each door is (middle along it, width, height, kind)
        with kind "flat", "round" for an arch on top, or "moon" for a full circle whose width
        is its diameter and whose height is the top of the circle."""
        a, b = vec(a[0], 0, a[1]), vec(b[0], 0, b[1])
        length = float(np.linalg.norm(b - a))
        way = (b - a) / length
        ry = math.degrees(math.atan2(-way[2], way[0]))
        mid = (a + b) / 2
        half = length / 2
        t = thick / 2

        def part(x0, x1, low, high):
            if x1 - x0 < 0.01 or high - low < 0.01:
                return
            self.prism([(x0, low), (x1, low), (x1, high), (x0, high)], -t, t, mat, tuple(mid), ry, color, once, end_mat)
        at = -half
        for middle, wide, high, kind in sorted(doors):
            c = middle - half
            x0, x1 = c - wide / 2, c + wide / 2
            part(at, x0, y0, y1)
            at = x1
            if kind == "flat":
                part(x0, x1, high, y1)
                continue
            r = wide / 2
            spring = high - r
            n = arch_steps
            for i in range(n):  # Above the curve.
                p, q = (math.pi * (1 - k / n) for k in (i, i + 1))
                u, v = (c + r * math.cos(k) for k in (p, q))
                self.prism([(u, spring + r * math.sin(p)), (v, spring + r * math.sin(q)), (v, y1), (u, y1)], -t, t, mat, tuple(mid), ry, color, once, end_mat)
            if kind == "moon":
                low = math.asin(max(-1.0, min(1.0, (y0 - spring) / r)))
                for s in (-1, 1):
                    for i in range(n // 2):
                        p, q = (low * (1 - k / (n // 2)) for k in (i, i + 1))
                        u, v = (r * math.cos(k) for k in (p, q))
                        shape = [(u, spring + r * math.sin(p)), (r, spring + r * math.sin(p)), (r, spring + r * math.sin(q)), (v, spring + r * math.sin(q))]
                        if r - u < 1e-4 and r - v < 1e-4:
                            continue
                        shape = [(c + s * x, y) for x, y in shape]
                        self.prism(shape if s > 0 else shape[::-1], -t, t, mat, tuple(mid), ry, color, once, end_mat)
        part(at, half, y0, y1)

    def shell(self, x, z, high, mat, thick=1.0, floor="", color=1.0, draw_back=False):
        """The floor and four outer walls around -x to x and -z to z."""
        self.box(-x - thick, x + thick, -1, 0, -z - thick, z + thick, floor, bevel=0, skip="+x-x-y+z-z", once=True)
        skip = "-y" if draw_back else "-y+z+x-z"
        self.box(-x - thick, x + thick, 0, high, z, z + thick, mat, color, bevel=0, skip="-y" if draw_back else "-y+z+x-x")
        self.box(x, x + thick, 0, high, -z, z, mat, color, bevel=0, skip="-y+z-z" + ("" if draw_back else "+x"))

    def look(self, draw, once=False):
        """Only to see."""
        draw(self.m) if once else self.both(draw)

    # --- Writing it down ---

    def write(self, start, spawns, home, hills, flag, half, zones=None, looks=(), targets=(), more_spawns=(), sky=100.0):
        """Everything is given for red, except for the hills and zones."""
        title = self.name.lower()
        self.m.save(title)
        neg = lambda p: (-p[0], p[1], -p[2])
        plain = lambda pts: "Array[Vector3]([" + ", ".join(f"Vector3({_f(p)})" for p in pts) + "])"
        lift = lambda pts: plain([(p[0], p[1] + 0.05, p[2]) for p in pts])
        ext = [("PackedScene", "world/test_rig.tscn", "rig"), ("Script", "world/graybox_block.gd", "block"), ("Script", "world/hull_block.gd", "hull"), ("Script", "world/sky_walls.gd", "sky"),
               ("Script", "world/match_points.gd", "points"), ("Script", "world/launch_ramp.gd", "launch"), ("Script", "world/map_model.gd", "look")]
        ext += [("PackedScene", f"models/maps/{one}.glb", one) for one in (title, *looks)]
        scene = self.name.replace(" ", "")
        s = "[gd_scene format=3]\n\n" + "".join(f'[ext_resource type="{t}" path="res://{p}" id="{i}"]\n' for t, p, i in ext)
        s += f'\n[node name="{scene}" type="Node3D"]\n\n[node name="TestRig" parent="." instance=ExtResource("rig")]\nposition = Vector3({_f((start[0], start[1] + 0.05, start[2]))})\n'
        s += f'\n[node name="MatchPoints" type="Node3D" parent="."]\nscript = ExtResource("points")\nspawns = {lift(list(spawns) + [neg(p) for p in spawns])}\n'
        s += f"home_spawns_1 = {lift(home)}\nhome_spawns_2 = {lift([neg(p) for p in home])}\nhills = {plain(hills)}\n"
        if zones:
            s += f"zones = {plain(zones)}\n"
        s += f"flag_1 = Vector3({_f(flag)})\nflag_2 = Vector3({_f(neg(flag))})\n"
        for one in (title, *looks):
            far = one.endswith("_skyline")
            s += f'\n[node name="{"Skyline" if far else "Look"}" type="Node3D" parent="."]\nscript = ExtResource("look")\n' + ("shadows = false\n" if far else "")
            s += f'\n[node name="Model" parent="{"Skyline" if far else "Look"}" instance=ExtResource("{one}")]\n'
        s += "\n" + self._sounds("\n".join(self.out)) + self.more_nodes
        s += f'\n[node name="SkyWalls" type="StaticBody3D" parent="."]\nscript = ExtResource("sky")\nhalf_size = Vector2({half[0]:g}, {half[1]:g})\n'
        path = os.path.join(ROOT, "world", title)
        open(path + ".tscn", "w", newline="\n").write(s)
        t = '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="res://world/target_dummy.tscn" id="1"]\n[ext_resource type="PackedScene" path="res://world/shooting_dummy.tscn" id="2"]\n\n[node name="Targets" type="Node3D"]\n'
        for i, (p, kind, extra) in enumerate(targets):
            t += f'\n[node name="Target{i}" parent="." instance=ExtResource("{kind}")]\nposition = Vector3({_f(p)})\n{extra}'
        open(path + "_targets.tscn", "w", newline="\n").write(t)
        print(f"{self.name}: {len(self.names)} solids")


def material(name, shader, textures=None, **values):
    """Writes models/maps/materials/<name>.tres. Colours are written as "#rrggbb" and made
    linear by the shader. textures are files in models/maps/textures."""
    textures = textures or {}
    s = f'[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://world/styles/{shader}.gdshader" id="shader"]\n'
    for key, file in textures.items():
        s += f'[ext_resource type="Texture2D" path="res://{file}" id="{key}"]\n'
    s += f'\n[resource]\nresource_name = "{name}"\nshader = ExtResource("shader")\n'
    for key, file in textures.items():
        s += f'shader_parameter/{key} = ExtResource("{key}")\n'
    for key, v in values.items():
        if isinstance(v, str):
            r, g, b = (int(v[i:i + 2], 16) / 255 for i in (1, 3, 5))
            v = f"Color({r:.4g}, {g:.4g}, {b:.4g}, 1)"
        elif isinstance(v, bool):
            v = str(v).lower()
        elif isinstance(v, (tuple, list)):
            v = f"Vector{len(v)}({_f(v)})"
        s += f"shader_parameter/{key} = {v}\n"
    open(os.path.join(ROOT, "models", "maps", "materials", name + ".tres"), "w", newline="\n").write(s)


def mood(name, **values):
    """Writes world/moods/<name>.tres, see MapMood."""
    s = '[gd_resource type="Resource" script_class="MapMood" format=3]\n\n[ext_resource type="Script" path="res://world/atmosphere/map_mood.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\n'
    for key, v in values.items():
        if isinstance(v, str) and v.startswith("#"):
            r, g, b = (int(v[i:i + 2], 16) / 255 for i in (1, 3, 5))
            v = f"Color({r:.4g}, {g:.4g}, {b:.4g}, 1)"
        elif isinstance(v, str):
            v = f'&"{v}"'
        elif isinstance(v, bool):
            v = str(v).lower()
        elif isinstance(v, (tuple, list)):
            v = "PackedVector3Array(" + ", ".join(_f(p) for p in v) + ")"
        s += f"{key} = {v}\n"
    open(os.path.join(ROOT, "world", "moods", name + ".tres"), "w", newline="\n").write(s)
