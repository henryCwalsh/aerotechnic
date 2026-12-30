"""The flag for capture the flag: a weighted foot, a pole and a banner.
The banner is flat here; flag_cloth.gdshader makes it wave.

    blender -b --factory-startup -P art/flag.py

Metres, up is +Z. The pole stands at the origin and the banner hangs to +X.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
from gun_parts import write_scene


def turned(name, profile, mat, sides=48):
    """Spins (radius, height) pairs around the pole."""
    verts = [(r * math.cos(math.tau * i / sides), r * math.sin(math.tau * i / sides), z)
             for r, z in profile for i in range(sides)]
    faces = grid_faces(len(profile), sides, closed=True)
    faces += [tuple(range(sides))[::-1], tuple(range((len(profile) - 1) * sides, len(profile) * sides))]
    obj = mesh_object(name, verts, faces, mat)
    layer = obj.data.color_attributes.new("Wear", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", [c for _ in verts for c in (0.15, 1.0, 0.0, 1.0)])
    smooth(obj, 30)
    return obj


def foot():
    parts = [turned("Foot", [(0.30, 0), (0.33, 0.012), (0.33, 0.05), (0.315, 0.065), (0.20, 0.085), (0.19, 0.10),
                             (0.085, 0.115), (0.075, 0.13), (0.06, 0.24), (0.052, 0.25), (0.03, 0.25)], "metal")]
    parts.append(turned("Ring", [(0.225, 0.075), (0.245, 0.0785), (0.27, 0.0785), (0.27, 0.07)], "trim"))
    for i in range(6):
        a = math.tau * i / 6
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.016, depth=0.02, location=(0.29 * math.cos(a), 0.29 * math.sin(a), 0.072))
        bolt = bpy.context.object
        bolt.data.materials.append(material("metal"))
        layer = bolt.data.color_attributes.new("Wear", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", (0.6, 1.0, 0.0, 1.0) * len(bolt.data.vertices))
        parts.append(apply(bolt))
    return join("Foot", parts)


def pole():
    profile = [(0.02, 0.1), (0.02, 2.55)]
    parts = [turned("Pole", profile, "metal", 24)]
    for z in (0.62, 1.40, 1.46, 2.46):
        parts.append(turned("Clamp", [(0.02, z - 0.03), (0.031, z - 0.026), (0.031, z + 0.026), (0.02, z + 0.03)], "trim", 24))
    parts.append(turned("Tip", [(0.02, 2.54), (0.034, 2.555), (0.034, 2.58), (0.026, 2.60), (0.012, 2.72), (0.002, 2.75)], "metal", 24))
    return join("Pole", parts)


def cloth(rows=14, cols=26):
    """Swallow-tailed. The u of the map runs from the pole to the free end."""
    verts, uvs = [], []
    for r in range(rows):
        v = r / (rows - 1)
        for c in range(cols):
            u = c / (cols - 1)
            length = 1.05 - 0.26 * (1 - abs(2 * v - 1))
            verts.append((0.024 + u * length, 0, 1.50 + 0.92 * v * (1 - 0.10 * u) + 0.046 * u))
            uvs.append((u, v))
    obj = mesh_object("Cloth", verts, grid_faces(rows, cols), "cloth", uvs)
    smooth(obj, 180)
    return obj


reset()
made = [foot(), pole(), cloth()]
save("flag", made)
write_scene("flag", made, "flag_", 1)
