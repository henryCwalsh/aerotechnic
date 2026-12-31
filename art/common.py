"""Shared helpers for the weapon model scripts.

Run a model script with Blender in the background:
    blender -b --factory-startup -P art/katana.py
Blender axes: +Y is forward, +Z is up. In Godot that becomes -Z and +Y.
"""
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEXTURES = os.path.join(ROOT, "models", "textures")
RNG = np.random.default_rng(11)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def material(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def mesh_object(name, verts, faces, mat, uvs=None):
    """uvs is one (u, v) per vertex, or per face corner when it is longer."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    if uvs is not None:
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = uvs[loop.vertex_index if len(uvs) == len(verts) else loop.index]
    mesh.materials.append(material(mat))
    mesh.validate()
    return link(bpy.data.objects.new(name, mesh))


def grid_faces(rows, cols, closed=False):
    faces = []
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            d = (c + 1) % cols
            faces.append((r * cols + c, r * cols + d, (r + 1) * cols + d, (r + 1) * cols + c))
    return faces


def apply(obj):
    """Applies the transform and every modifier, and turns curves into meshes."""
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), depsgraph=graph)
    mesh.transform(obj.matrix_world)
    new = link(bpy.data.objects.new(obj.name, mesh))
    name = obj.name
    bpy.data.objects.remove(obj)
    new.name = name
    return new


def smooth(obj, degrees=35.0):
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(degrees))


def join(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def save(name, objects):
    """Keeps the .blend beside the scripts and exports the .glb for Godot."""
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art", name + ".blend"), compress=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(ROOT, "models", name + ".glb"), export_format="GLB",
        use_selection=True, export_apply=True, export_yup=True, export_tangents=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    for obj in objects:
        obj.data.calc_loop_triangles()
        print("PART", obj.name, len(obj.data.loop_triangles), "triangles",
              "size mm", [round(v * 1000) for v in obj.dimensions])


# --- Textures ---

def noise(height, width, cells_y, cells_x, octaves=5, gain=0.5):
    """Smooth fractal noise from 0 to 1."""
    total = np.zeros((height, width))
    weight, amount = 1.0, 0.0
    for _ in range(octaves):
        cells = RNG.random((cells_y + 2, cells_x + 2))
        y = np.linspace(0, cells_y, height, endpoint=False)
        x = np.linspace(0, cells_x, width, endpoint=False)
        yi, xi = y.astype(int), x.astype(int)
        fy, fx = y - yi, x - xi
        fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None, :]
        top = cells[yi][:, xi] * (1 - fx) + cells[yi][:, xi + 1] * fx
        low = cells[yi + 1][:, xi] * (1 - fx) + cells[yi + 1][:, xi + 1] * fx
        total += weight * (top * (1 - fy) + low * fy)
        amount += weight
        weight *= gain
        cells_y, cells_x = min(cells_y * 2, height), min(cells_x * 2, width)
    return total / amount


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def write_png(name, rgb):
    """rgb rows run from the bottom of the image upwards, like UV space. A fourth
    channel becomes the alpha."""
    height, width = rgb.shape[:2]
    pixels = np.ones((height, width, 4), dtype=np.float32)
    pixels[..., :rgb.shape[2]] = np.clip(rgb, 0, 1)
    image = bpy.data.images.new(name, width, height, alpha=rgb.shape[2] == 4)
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = os.path.join(TEXTURES, name + ".png")
    image.file_format = "PNG"
    image.save()


def normal_map(height_field, strength):
    dv, du = np.gradient(height_field)
    n = np.stack([-du * strength, -dv * strength, np.ones_like(du)], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def orm(occlusion, roughness, metallic):
    return np.stack(np.broadcast_arrays(occlusion, roughness, metallic), axis=-1).astype(float)
