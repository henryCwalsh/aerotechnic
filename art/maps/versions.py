"""For a second version of a map: one with open ground, or one for the bomb. The pieces come
from the kit of the map itself (neon_parts, thornwick_parts, brutal_parts and so on). Here is what
they all need: a map without a mirrored half, and a scene file with the points of any mode.

    class Ward(Single, Works): pass        # Nothing is done twice: for the bomb
    k = Ward("neon_bomb", m)               # The name is that of the scene and of the .glb
    write_scene(k, ["neon_bomb", "neon_skyline"], ...)
"""
from mapkit import *
from mapkit import _f


class Single:
    """Put before Map or a class made from it: everything stands once, where you say, instead
    of a second time for blue."""

    def both(self, draw):
        draw(self.model)

    def look(self, draw, *_):
        draw(self.model)

    def _pair(self, group, name, p, ry, script, props):
        self._node(group, name, p, ry, script, props)

    def _draw(self, p, ry, draw):
        with self.model.at(*p, ry=ry):
            draw(self.model)

    def faces(self, group, name, triangles, both=False, cores=()):
        super().faces(group, name, triangles, False, cores)

    def thing(self, group, name, draw, both=False):
        super().thing(group, name, draw, False)

    def _place(self, once, *more):  # Of Stage
        super()._place(True, *more)

    def block(self, group, name, x0, x1, y0, y1, z0, z1, mat, both=False, **more):  # Of Works
        super().block(group, name, x0, x1, y0, y1, z0, z1, mat, False, **more)


SCRIPTS = {"block": "graybox_block", "hull": "hull_block", "sky": "sky_walls", "points": "match_points", "launch": "launch_ramp", "surf": "surf_ramp", "look": "map_model"}


def opposite(p):
    """The same spot for blue, on a map that is the same from both ends."""
    return (-p[0], p[1], -p[2])


def write_scene(k, looks, start, half, home_1, home_2=None, spawns=(), hills=(), flags=None, zones=(), sites=None, bomb_sites=(),
                targets=(), glows=(), scenes=()):
    """Writes world/<k.name>.tscn and its targets. Places are on the floor.
    home_1: where red starts, or the attackers. home_2: blue, or the defenders; without it, the
    opposite of home_1. spawns: all of them. flags: red's and blue's. sites: of Breach, for red
    and for blue, two each. bomb_sites: A and B as (x0, x1, z0, z1, floor).
    targets: (name, place, 1 to hit or 2 that shoots, more lines), for playing alone.
    glows and scenes as in Map.save(). looks that end in _skyline throw no shadows."""
    home_2 = [opposite(p) for p in home_1] if home_2 is None else home_2
    flags = flags or (home_1[0], home_2[0])
    plain = lambda pts: "Array[Vector3]([" + ", ".join(f"Vector3({_f(p)})" for p in pts) + "])"
    lift = lambda pts: plain([(p[0], p[1] + 0.05, p[2]) for p in pts])
    ext = [("PackedScene", "world/test_rig.tscn", "rig")] + [("Script", f"world/{file}.gd", i) for i, file in SCRIPTS.items()]
    ext += [("PackedScene", f"models/maps/{one}.glb", one) for one in looks] + [("PackedScene", path, one) for one, path in scenes]
    if glows:
        ext.append(("Script", "world/atmosphere/map_glows.gd", "glows"))
    s = "[gd_scene format=3]\n\n" + "".join(f'[ext_resource type="{t}" path="res://{p}" id="{i}"]\n' for t, p, i in ext) + "".join("\n" + one for one in k.shapes)
    title = "".join(w.title() for w in k.name.split("_"))
    s += f'\n[node name="{title}" type="Node3D"]\n\n[node name="TestRig" parent="." instance=ExtResource("rig")]\nposition = Vector3({_f((start[0], start[1] + 0.05, start[2]))})\n'
    s += f'\n[node name="MatchPoints" type="Node3D" parent="."]\nscript = ExtResource("points")\nspawns = {lift(spawns)}\nhome_spawns_1 = {lift(home_1)}\nhome_spawns_2 = {lift(home_2)}\nhills = {plain(hills)}\n'
    if zones:
        s += f"zones = {plain(zones)}\n"
    s += f"flag_1 = Vector3({_f(flags[0])})\nflag_2 = Vector3({_f(flags[1])})\n"
    if sites:
        s += f"sites_1 = {plain(sites[0])}\nsites_2 = {plain(sites[1])}\n"
    if bomb_sites:
        s += "bomb_sites = Array[AABB]([%s])\n" % ", ".join("AABB(%s)" % _f((x0, y, z0, x1 - x0, 3, z1 - z0)) for x0, x1, z0, z1, y in bomb_sites)
    for one in looks:
        far = one.endswith("_skyline")
        s += f'\n[node name="{"Skyline" if far else "Look"}" type="Node3D" parent="."]\nscript = ExtResource("look")\n' + ("shadows = false\n" if far else "")
        s += f'\n[node name="Model" parent="{"Skyline" if far else "Look"}" instance=ExtResource("{one}")]\n'
    s += "\n" + k._sounds("\n".join(k.out))
    s += f'\n[node name="SkyWalls" type="StaticBody3D" parent="."]\nscript = ExtResource("sky")\nhalf_size = Vector2({half[0]:g}, {half[1]:g})\n'
    for one, _ in scenes:
        s += f'\n[node name="{one}" parent="." instance=ExtResource("{one}")]\n'
    if glows:
        s += f'\n[node name="Glows" type="Node3D" parent="."]\nscript = ExtResource("glows")\nspots = PackedVector3Array({_f(v for p, _, _ in glows for v in p)})\n'
        s += f"colors = PackedColorArray({_f(v for _, c, strong in glows for v in (*c, strong))})\n"
    path = os.path.join(ROOT, "world", k.name)
    open(path + ".tscn", "w", newline="\n").write(s)
    t = '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="res://world/target_dummy.tscn" id="1"]\n[ext_resource type="PackedScene" path="res://world/shooting_dummy.tscn" id="2"]\n\n[node name="Targets" type="Node3D"]\n'
    for name, p, kind, extra in targets:
        t += f'\n[node name="{name}" parent="." instance=ExtResource("{kind}")]\nposition = Vector3({_f(p)})\n{extra}'
    open(path + "_targets.tscn", "w", newline="\n").write(t)
    print(f"{title}: {len(k.names)} solids")
