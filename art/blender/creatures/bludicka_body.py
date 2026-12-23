"""The bludička's mesh: a glowing core, a pale face cap in front of it whose eyes and mouth
sink into the light, and the torn ribbons, each a strip that twists along its chain so it
shows its face from every side."""

import math

import numpy as np
from mathutils import Matrix, Vector

from . import geometry as g
from .bludicka_model import CENTRE, CORE_RADIUS, FACE, GLOW, RIBBON, RIBBONS, face_mask, ribbon_bones, ribbon_points

FACE_RADIUS = CORE_RADIUS + 0.006
FACE_SPAN = (46.0, -40.0, 34.0)  # half azimuth, lowest and highest elevation in degrees
HOLLOW_DEPTH = 0.022


def build(skeleton, armature):
    mesh = g.MeshData()
    core(mesh)
    face(mesh)
    for index in range(len(RIBBONS)):
        ribbon(mesh, index)
    return mesh.build("bludicka_body", armature)


def core(mesh):
    """A sphere lofted bottom to top, all on the chest bone."""
    start = len(mesh.co)
    centre = Vector(CENTRE)
    rings = 11
    centers = []
    sections = []
    for i in range(rings):
        angle = math.pi * (i + 0.5) / rings
        centers.append(centre + Vector((0.0, 0.0, -math.cos(angle) * CORE_RADIUS)))
        r = math.sin(angle) * CORE_RADIUS
        sections.append((r, r, r))
    g.loft(mesh, centers, sections, 16, GLOW, caps=(True, True))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {"chest": 1.0}


def face(mesh):
    """A cap over the front of the light on the head bone; the hollows of the face mask push
    the surface into the core, so the face is a relief, not a painted picture."""
    half, low, high = FACE_SPAN
    columns, rows = 16, 14
    centre = Vector(CENTRE)
    grid = []
    for row in range(rows + 1):
        v = row / rows
        elevation = math.radians(low + (high - low) * v)
        line = []
        for column in range(columns + 1):
            u = column / columns
            azimuth = math.radians(-half + 2.0 * half * u)
            out = Vector((math.sin(azimuth) * math.cos(elevation), math.cos(azimuth) * math.cos(elevation),
                          math.sin(elevation)))
            depth = float(face_mask(np.array(u * 2.0 - 1.0), np.array(v * 2.0 - 1.0)))
            point = centre + out * (FACE_RADIUS - HOLLOW_DEPTH * depth)
            line.append(mesh.vert(point, {"head": 1.0}, out))
        grid.append(line)
    for row in range(rows):
        for column in range(columns):
            a, b = grid[row][column], grid[row][column + 1]
            c, d = grid[row + 1][column + 1], grid[row + 1][column]
            u0, u1 = column / columns, (column + 1) / columns
            v0, v1 = row / rows, (row + 1) / rows
            mesh.face((a, b, c, d), ((u0, v0), (u1, v0), (u1, v1), (u0, v1)), FACE)


def ribbon(mesh, index):
    """A strip through the chain's joints (two points per bone), narrowing to the tip and
    turning a quarter round its length."""
    joints = [Vector(p) for p in ribbon_points(index)]
    bones = ribbon_bones(index)
    azimuth = RIBBONS[index][0]
    points = []
    weights = []
    for k, bone in enumerate(bones):
        head, tail = joints[k], joints[k + 1]
        points.append(head)
        weights.append({"chest": 0.5, bone: 0.5} if k == 0 else {bones[k - 1]: 0.3, bone: 0.7})
        points.append(head.lerp(tail, 0.5))
        weights.append({bone: 1.0})
    points.append(joints[-1])
    weights.append({bones[-1]: 1.0})
    count = len(points)
    rows = []
    for i in range(count):
        share = i / (count - 1)
        side = _side(points, i, azimuth, share)
        half = side * 0.045 * (1.0 - 0.75 * share)
        rows.append((mesh.vert(points[i] - half, weights[i]), mesh.vert(points[i] + half, weights[i]), 1.0 - share))
    for (a, b, va), (d, c, vb) in zip(rows, rows[1:]):
        mesh.face((a, b, c, d), ((0.0, va), (1.0, va), (1.0, vb), (0.0, vb)), RIBBON)


def _side(points, i, azimuth, share):
    """Across the strip at point i: starts tangential to the light and turns a quarter."""
    before = points[max(0, i - 1)]
    after = points[min(len(points) - 1, i + 1)]
    along = (after - before).normalized()
    a = math.radians(azimuth)
    tangential = Vector((-math.sin(a), 0.0, math.cos(a)))
    turned = Matrix.Rotation(math.radians(90.0 * share), 3, along) @ tangential
    side = turned - along * turned.dot(along)
    return side.normalized()
