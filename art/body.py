"""The body other players see: helmet, vest and trousers, in stiff parts that
overlap at the joints. remote_body.gd moves them.

    blender -b --factory-startup -P art/body.py

Millimetres, forward is +Y, up is +Z, standing 1.8 m tall. Arms and legs hang
straight down and are made once, as the right one.
Vertex colour: red = worn edge, green = how open the surface is to light.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gun_parts import *
import hand as H

smin, ellipsoid, cone = H.smin, H.ellipsoid, H.cone


def smax(a, b, k):
    return -smin(-a, -b, k)


def box(p, centre, half, r):
    q = np.abs(p - np.asarray(centre, float)) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


def mirrored(p):
    """Both sides at once."""
    return np.column_stack([np.abs(p[:, 0]), p[:, 1:]])


def folds(p, z, size, seed):
    """Cloth that bunches up around a height."""
    a = np.arctan2(p[:, 1], p[:, 0])
    near = np.exp(-((p[:, 2] - z) / 75) ** 2)
    return size * near * (np.sin(p[:, 2] * 0.10 + 1.7 * np.sin(a + seed)) + 0.6 * np.sin(p[:, 2] * 0.19 + 2 * a + seed * 2))


# --- Torso ---

def trunk(p):
    q = mirrored(p)
    d = smin(ellipsoid(p, (0, 0, 1290), (172, 112, 190)), ellipsoid(p, (0, 6, 1090), (146, 102, 150)), 60)
    d = smin(d, cone(q, np.array([0, -8.0, 1405]), np.array([165.0, -8, 1395]), 66, 62), 45)
    return smin(d, cone(p, np.array([0, -6.0, 1420]), np.array([0, 6.0, 1530]), 66, 56), 30)


def broad(field, wide=1.10, deep=1.17):
    """The same shape, broader and deeper."""
    return lambda p: field(p / (wide, deep, 1.0))


def collar(p):
    """A stiff ring around the neck, open at the throat."""
    q = (p - (0, 0, 1490)) / (1, 0.92, 1)
    r = np.linalg.norm(q[:, :2], axis=1)
    high = 1548 - 0.22 * np.maximum(p[:, 1], 0)
    d = smax(np.abs(r - 92 - 0.12 * (1548 - p[:, 2])) - 7, np.maximum(1440 - p[:, 2], p[:, 2] - high), 5)
    return smax(d, np.minimum(26 - np.abs(p[:, 0]), p[:, 1] - 20), 5)


def jacket(p):
    return trunk(p) - folds(p, 1050, 3.5, 0.4)


def vest(p):
    q = mirrored(p)
    d = trunk(p) - 15
    d = smax(d, np.maximum(1062 - p[:, 2], p[:, 2] - 1440), 8)
    d = smax(d, q[:, 0] - (150 - 46 * H.ramp(1290, 1400, p[:, 2])), 10)
    return smax(d, -(np.linalg.norm(p[:, :2] * (1, 0.9), axis=1) - 84 + 200 * (p[:, 2] < 1400)), 8)


def plates(p):
    q = mirrored(p)
    bent = p + np.column_stack([0 * p[:, 0], p[:, 0] ** 2 / 520, 0 * p[:, 0]])
    slope = np.maximum(0, p[:, 2] - 1330) * 0.45
    front = box(bent + np.column_stack([slope, slope * 0, slope * 0]) * np.sign(-p[:, :1]) * -1, (0, 128, 1290), (112, 15, 118), 12)
    turned = p * (1, -1, 1)
    back = box(turned + np.column_stack([0 * p[:, 0], p[:, 0] ** 2 / 560, 0 * p[:, 0]]), (0, 128, 1275), (116, 14, 135), 12)
    pads = smax(ellipsoid(q, (128, -6, 1452), (52, 66, 26)), -(trunk(p) - 6), 5)
    return np.minimum(np.minimum(front, back), pads)


def pouches(p):
    q = mirrored(p)
    d = np.minimum(box(q, (74, 126, 1118), (31, 24, 56), 9), box(p, (0, 136, 1118), (31, 24, 56), 9))
    flap = np.minimum(box(q, (74, 128, 1158), (33, 27, 18), 8), box(p, (0, 138, 1158), (33, 27, 18), 8))
    side = box(q, (164, 10, 1120), (20, 44, 52), 10)
    radio = box(p, (-88, -150, 1330), (28, 20, 66), 8)
    pack = smin(box(p, (0, -168, 1240), (104, 42, 112), 26), box(p, (0, -205, 1200), (76, 22, 62), 14), 6)
    aerial = cone(p, np.array([-104.0, -152, 1380]), np.array([-104.0, -156, 1500]), 5, 4)
    return np.minimum.reduce([d, flap, side, radio, pack, aerial])


def hips(p):
    q = mirrored(p)
    d = smin(ellipsoid(p, (0, -4, 950), (152, 112, 92)), cone(q, np.array([88.0, 0, 925]), np.array([96.0, 0, 850]), 92, 86), 40)
    return d - folds(p, 880, 2.5, 1.0)


def belt(p):
    d = smax(hips(p) - 9, np.abs(p[:, 2] - 1002) - 24, 4)
    q = mirrored(p)
    buckle = box(p, (0, 118, 1002), (30, 10, 20), 5)
    return np.minimum.reduce([d, buckle, box(q, (148, 24, 990), (19, 38, 40), 9), box(q, (92, -108, 990), (40, 20, 36), 9)])


# --- Head ---

def helmet(p):
    q = mirrored(p)
    d = smin(ellipsoid(p, (0, -6, 1650), (114, 136, 130)), ellipsoid(p, (0, -30, 1610), (108, 108, 100)), 30)
    d = np.maximum(d, -(d + 13))  # A shell.
    # Open face, higher at the front than at the neck.
    opening = np.maximum(p[:, 2] - (1652 + 0.10 * (p[:, 1] - 60)), 26 - p[:, 1])
    d = smax(d, -opening, 6)
    d = smax(d, 1562 - p[:, 2], 6)
    brim = smax(ellipsoid(p, (0, 0, 1652), (122, 152, 60)), np.maximum(np.abs(p[:, 2] - 1660 - 0.10 * (p[:, 1] - 60)) - 7, 30 - p[:, 1]), 5)
    ridge = smax(ellipsoid(p, (0, -6, 1650), (119, 142, 136)), np.maximum(np.abs(p[:, 0]) - 20, 1690 - p[:, 2]), 5)
    return np.minimum(smin(d, brim, 6), smin(ridge, ellipsoid(q, (112, -8, 1604), (22, 40, 44)), 1))


def visor(p):
    d = ellipsoid(p, (0, 6, 1625), (101, 130, 100))
    return smax(d, np.maximum(np.abs(p[:, 2] - 1626) - 34, 30 - p[:, 1]), 6)


def mask(p):
    q = mirrored(p)
    d = smin(ellipsoid(p, (0, 34, 1580), (76, 92, 66)), ellipsoid(p, (0, 104, 1566), (36, 34, 34)), 16)
    d = smax(d, p[:, 2] - 1604, 5)
    filters = cone(q, np.array([46.0, 96, 1560]), np.array([72.0, 118, 1552]), 25, 27)
    ribs = np.maximum(np.abs(p[:, 2] - 1566) % 11 - 3.0, ellipsoid(p, (0, 106, 1566), (30, 37, 28)))
    return np.minimum.reduce([d, filters, ribs])


def neck(p):
    return cone(p, np.array([0, -4.0, 1480]), np.array([0, 2.0, 1610]), 58, 62) - 1.6 * np.sin(p[:, 2] * 0.42)


# --- Right arm and leg, at their own joints ---

def upper_arm(p):
    d = smin(cone(p, np.array([0, 0, 0.0]), np.array([0, 0, -300.0]), 62, 50), ellipsoid(p, (4, 0, -110), (62, 64, 110)), 20)
    return d - folds(p, -250, 3.5, 2.0) - folds(p, -60, 2.0, 0.7)


def shoulder_pad(p):
    d = ellipsoid(p, (8, 0, -34), (78, 82, 100))
    d = np.maximum(d, -(d + 12))
    low = smax(d, np.maximum(-92 - p[:, 2], -10 - p[:, 0]), 6)
    top = smax(ellipsoid(p, (10, 0, -24), (82, 78, 74)), np.maximum(-46 - p[:, 2], 2 - p[:, 0]), 6)
    # The outside of the elbow, which bends towards +Y.
    q = p - (0, 0, -300)
    cap = smax(ellipsoid(q, (0, -1, 2), (55, 58, 60)), np.maximum(q[:, 1] + 20, np.abs(q[:, 2] - 2) - 40), 7)
    knob = smax(ellipsoid(q, (0, -6, 2), (38, 59, 34)), q[:, 1] + 34, 5)
    return np.minimum.reduce([low, top, cap, knob])


def thigh(p):
    d = smin(cone(p, np.array([0, 0, 0.0]), np.array([0, 4.0, -430]), 92, 62), ellipsoid(p, (6, 8, -130), (88, 94, 170)), 30)
    return d - folds(p, -380, 5, 0.5) - folds(p, -60, 3, 2.2)


def thigh_strap(p):
    d = thigh(p) - 5
    bands = np.minimum(np.abs(p[:, 2] + 150), np.abs(p[:, 2] + 215)) - 11
    pocket = smin(box(p, (88, 0, -185), (22, 50, 66), 12), box(p, (92, 0, -140), (22, 53, 20), 9), 2)
    return np.minimum(smax(d, bands, 3), pocket)


def shin(p):
    d = smin(cone(p, np.array([0, 4.0, 0]), np.array([0, 0, -400.0]), 62, 50), ellipsoid(p, (0, -20, -120), (58, 64, 120)), 25)
    bloused = ellipsoid(p, (0, 0, -285), (66, 70, 46))
    d = smin(d, bloused, 22)
    return smax(d - folds(p, -270, 5, 1.4) - folds(p, -40, 3, 0.2), -322 - p[:, 2], 8)


def knee_pad(p):
    d = ellipsoid(p, (0, 22, -8), (66, 66, 92))
    d = smax(d, np.maximum(20 - p[:, 1], -(ellipsoid(p, (0, 14, -8), (58, 58, 86)))), 6)
    cap = smax(ellipsoid(p, (0, 42, -4), (44, 56, 52)), 40 - p[:, 1], 6)
    guard = smax(cone(p, np.array([0, 16.0, -90]), np.array([0, 12.0, -250]), 58, 50), np.maximum(34 - p[:, 1], np.abs(p[:, 2] + 170) - 74), 6)
    return np.minimum.reduce([d, cap, guard])


def boot(p):
    leg = cone(p, np.array([0, -4.0, 95]), np.array([0, -6.0, 0]), 52, 50)
    toe = smin(ellipsoid(p, (0, 112, -42), (48, 72, 40)), ellipsoid(p, (0, 30, -30), (44, 96, 52)), 24)
    heel = ellipsoid(p, (0, -34, -36), (43, 46, 52))
    d = smax(smin(smin(leg, toe, 34), heel, 24), -78 - p[:, 2], 4)
    laces = np.maximum(np.abs((p[:, 2] + 0.55 * p[:, 1]) % 20 - 10) - 3.5, np.maximum(np.abs(p[:, 0]) - 22, 22 - p[:, 1]))
    collar = 4 * np.exp(-((p[:, 2] - 88) / 9) ** 2)
    return smax(d - collar - 3.0 * (np.maximum(laces, -p[:, 2] - 24) < 0), p[:, 2] - 98, 4)


def sole(p):
    y = p[:, 1]
    half = np.interp(y, (-85, -60, 0, 60, 120, 165, 188), (22, 40, 37, 44, 48, 40, 14))
    d = np.maximum(np.abs(p[:, 0]) - half, np.maximum(np.abs(y - 51) - 136, np.abs(p[:, 2] + 78) - 12))
    tread = np.maximum(np.abs(y % 26 - 13) - 4, p[:, 2] + 82)
    return smax(d, np.maximum(-tread, (y - 5) * 0 - 50), 1)


PARTS = {
    "Torso": ((0, 0, 1000), [
        ("cloth", broad(jacket), (-275, -165, 990), (275, 165, 1560), 7), ("armor", lambda p: np.minimum(broad(vest)(p), collar(p)), (-210, -190, 1040), (210, 190, 1560), 6),
        ("plate", broad(plates), (-220, -200, 1120), (220, 200, 1500), 5), ("strap", broad(pouches), (-220, -290, 1040), (220, 210, 1520), 5)]),
    "Pelvis": ((0, 0, 930), [
        ("cloth", broad(hips), (-230, -165, 740), (230, 165, 1060), 7), ("strap", broad(belt), (-220, -175, 930), (220, 175, 1050), 5)]),
    "Head": ((0, 0, 1500), [
        ("strap", neck, (-80, -80, 1450), (80, 80, 1600), 6), ("plate", helmet, (-150, -170, 1540), (150, 170, 1800), 4.5),
        ("visor", visor, (-120, 10, 1570), (120, 150, 1680), 4), ("armor", mask, (-120, -80, 1500), (120, 160, 1620), 4)]),
    "UpperArm": ((0, 0, 0), [
        ("cloth", broad(upper_arm, 1.10, 1.12), (-100, -102, -370), (100, 102, 80), 6), ("plate", broad(shoulder_pad, 1.10, 1.12), (-80, -112, -375), (121, 112, 80), 4.5)]),
    "Thigh": ((0, 0, 0), [
        ("cloth", broad(thigh, 1.08, 1.14), (-130, -138, -510), (130, 138, 110), 7), ("strap", broad(thigh_strap, 1.08, 1.14), (-130, -138, -270), (142, 138, -90), 5)]),
    "Shin": ((0, 0, 0), [
        ("cloth", broad(shin, 1.10, 1.12), (-100, -112, -350), (100, 102, 90), 6), ("plate", broad(knee_pad, 1.10, 1.12), (-90, 0, -270), (90, 124, 100), 4.5)]),
    "Foot": ((0, 0, 0), [("strap", boot, (-70, -100, -90), (70, 200, 110), 4.5), ("sole", sole, (-60, -95, -95), (60, 198, -55), 4)]),
}


def build(name, joint, surfaces):
    whole = lambda p: np.minimum.reduce([field(p) for _, field, *_ in surfaces])
    objects = []
    for mat, field, low, high, cell in surfaces:
        verts, faces = H.surface(field, low, high, cell)
        obj = mesh_object(name, (verts - joint) / 1000, [tuple(f) for f in faces.tolist()], mat)
        mod = obj.modifiers.new("fewer", "DECIMATE")
        mod.ratio = 0.35
        obj = apply(obj)
        mesh = obj.data
        points = np.array([v.co for v in mesh.vertices]) * 1000 + joint
        n = H.gradient(field, points)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
        side = np.cross(n, np.where(np.abs(n[:, 2:]) < 0.8, (0, 0, 1.0), (1.0, 0, 0)))
        side /= np.linalg.norm(side, axis=1, keepdims=True)
        up = np.cross(n, side)
        # The surface falls away on both sides of an edge.
        edge = np.maximum(*[field(points + a * 7) + field(points - a * 7) for a in (side, up)]) / 2
        worn = np.clip((edge - 1.6) / 2.5, 0, 1)
        light = np.minimum(np.clip(whole(points + n * 12) / 12, 0, 1), np.clip(whole(points + n * 40) / 40, 0, 1) * 0.6 + 0.4)
        layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", np.column_stack([worn, 0.25 + 0.75 * light, 0 * worn, 0 * worn + 1]).ravel())
        smooth(obj, 180)
        mesh.normals_split_custom_set_from_vertices(n.tolist())
        objects.append(obj)
    return join(name, objects)


reset()
made = [build(name, np.array(joint, float), surfaces) for name, (joint, surfaces) in PARTS.items()]
for obj in made:
    obj.data.color_attributes.active_color = obj.data.color_attributes["Wear"]
save("body", made)
write_scene("body", made, "body_", 1)
