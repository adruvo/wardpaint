"""The alpha wolf's mesh: the wolf's body, head, legs, tail and fur (wolf_body, wolf_fur),
then the icicle crest along the neck and back, icicles hanging from the neck ruff, and the
white scars, all in one skinned mesh. The ice is rigid: it is bound to the spine, chest and
neck and rides the back as the wolf moves."""

import math
import random

import bpy
from mathutils import Vector

from . import geometry as g
from . import wolf_body
from .alpha_model import ICE, RENAMES, SCAR
from .wolf_fur import Fur

UP = Vector((0.0, 0.0, 1.0))
BACK = Vector((0.0, -1.0, 0.0))
# The crest: (y from, y to, count, length range). Longest over the shoulders, so the outline
# rises into a spiky hump at the front like a raised mane.
CREST = ((-0.5, -0.24, 7, (0.06, 0.12)), (-0.24, 0.06, 11, (0.12, 0.2)), (0.06, 0.36, 16, (0.2, 0.32)),
         (0.36, 0.58, 12, (0.14, 0.24)))
# Scars: (rows, list of (y, angle in degrees round the section, 0 = right side, 90 = top,
# 180 = left side), lift, width, bone). One across the muzzle, two over the left brow, three
# claw marks on the left shoulder, one on the right cheek.
SCARS = (
    (wolf_body.HEAD, ((0.74, 50.0), (0.81, 92.0), (0.88, 132.0)), 0.005, 0.016, "head"),
    (wolf_body.HEAD, ((0.62, 150.0), (0.68, 124.0), (0.74, 100.0)), 0.007, 0.014, "head"),
    (wolf_body.HEAD, ((0.6, 168.0), (0.66, 150.0), (0.72, 136.0)), 0.007, 0.012, "head"),
    (wolf_body.HEAD, ((0.62, 10.0), (0.7, -6.0), (0.78, -18.0)), 0.006, 0.013, "head"),
    (wolf_body.BODY, ((0.06, 118.0), (0.16, 146.0), (0.26, 172.0)), 0.07, 0.026, None),
    (wolf_body.BODY, ((0.12, 114.0), (0.22, 142.0), (0.31, 168.0)), 0.07, 0.026, None),
    (wolf_body.BODY, ((0.0, 122.0), (0.1, 150.0), (0.19, 176.0)), 0.07, 0.022, None),
)


def build(skeleton, armature, seed=5):
    rng = random.Random(seed)
    mesh = g.MeshData()
    fur = Fur(mesh, rng)
    wolf_body.body(mesh, skeleton, fur)
    wolf_body.head(mesh, skeleton, fur, rng)
    for side in (1.0, -1.0):
        wolf_body.leg(mesh, skeleton, fur, side, "front")
        wolf_body.leg(mesh, skeleton, fur, side, "hind")
    wolf_body.tail(mesh, skeleton, fur)
    ice_rng = random.Random(seed + 101)
    crest(mesh, skeleton, ice_rng)
    hanging(mesh, skeleton, ice_rng)
    scars(mesh, skeleton)
    made = mesh.build("alpha_body", armature)
    for old, new in RENAMES.items():
        bpy.data.materials[old].name = new
    return made


def section(rows, y):
    """Centre height, half width, top and bottom of a loft table at y (linear between rows)."""
    for first, second in zip(rows, rows[1:]):
        if first[0] <= y <= second[0]:
            s = (y - first[0]) / (second[0] - first[0])
            return [a + (b - a) * s for a, b in zip(first[1:], second[1:])]
    row = rows[0] if y < rows[0][0] else rows[-1]
    return list(row[1:])


def surface_point(rows, y, degrees):
    """A point on the egg section of a loft at y, and its outward direction."""
    centre, half, top, bottom = section(rows, y)
    a = math.radians(degrees)
    lift = top if math.sin(a) >= 0 else bottom
    point = Vector((half * math.cos(a), y, centre + lift * math.sin(a)))
    out = Vector((math.cos(a) / max(half, 1e-3), 0.0, math.sin(a) / max(lift, 1e-3))).normalized()
    return point, out


def icicle(mesh, base, direction, length, width, weights):
    g.spike(mesh, base, direction, length, width, ICE, (0.1, 0.1), (0.9, 0.9), sides=5, thickness=1.0,
            weights=weights)


def crest(mesh, skeleton, rng):
    segments = skeleton.segments(["hips", "spine", "chest", "neck", "head"])
    for low, high, count, lengths in CREST:
        for k in range(count):
            y = low + (high - low) * (k + rng.uniform(0.1, 0.9)) / count
            rows = wolf_body.BODY if y < 0.5 else wolf_body.HEAD
            base, out = surface_point(rows, y, 90.0 + rng.uniform(-28.0, 28.0))
            direction = (out * 1.0 + UP * 0.5 + BACK * rng.uniform(0.45, 0.9)
                         + Vector((rng.uniform(-0.25, 0.25), 0.0, 0.0))).normalized()
            weights = g.weights_at(base, segments, 3.0)
            icicle(mesh, base - out * 0.01, direction, rng.uniform(*lengths), rng.uniform(0.014, 0.026), weights)


def hanging(mesh, skeleton, rng):
    """Icicles frozen into the neck ruff and the chest, hanging straight down."""
    segments = skeleton.segments(["chest", "neck", "ruff"])
    for _ in range(26):
        y = rng.uniform(0.18, 0.52)
        degrees = rng.choice((rng.uniform(-40.0, -5.0), rng.uniform(185.0, 220.0), rng.uniform(250.0, 290.0)))
        base, out = surface_point(wolf_body.BODY, y, degrees)
        direction = (-UP + out * 0.15 + BACK * 0.1).normalized()
        icicle(mesh, base + out * 0.04, direction, rng.uniform(0.06, 0.14), rng.uniform(0.008, 0.016),
               g.weights_at(base, segments, 3.0))


def scars(mesh, skeleton):
    body_segments = skeleton.segments(["spine", "chest", "neck", "scapula_r"])
    for rows, path, lift, width, bone in SCARS:
        points = []
        outs = []
        for y, degrees in path:
            point, out = surface_point(rows, y, degrees)
            points.append(point + out * lift)
            outs.append(out)
        along = (points[-1] - points[0]).normalized()
        normal = sum(outs, Vector()).normalized()
        side = normal.cross(along).normalized()
        weights = ([{bone: 1.0}] * len(points) if bone
                   else [g.weights_at(point, body_segments, 3.0) for point in points])
        strip(mesh, points, side, (width * 0.4, width, width * 0.5), weights, normal)


def strip(mesh, points, side, widths, weights, normal):
    """A flat pale strip through the points, narrow at both ends: one healed gash."""
    rows = [(mesh.vert(p - side * w * 0.5, weights[i], normal), mesh.vert(p + side * w * 0.5, weights[i], normal))
            for i, (p, w) in enumerate(zip(points, widths))]
    for i in range(len(rows) - 1):
        (a, b), (c, d) = rows[i], rows[i + 1]
        v0, v1 = i / (len(rows) - 1), (i + 1) / (len(rows) - 1)
        mesh.face((a, c, d, b), ((0.0, v0), (0.0, v1), (1.0, v1), (1.0, v0)), SCAR)
