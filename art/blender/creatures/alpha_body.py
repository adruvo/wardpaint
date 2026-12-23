"""The alpha wolf's mesh, one skinned mesh: the wolf's body, legs and tail lofts (wolf_body)
in the alpha's own coat (alpha_fur), his own head (alpha_head), the icicle crest
(alpha_ice) and three white scars where the fur is short enough for them to show: across the
bridge of the muzzle, over the left brow and down the right cheek."""

import math
import random

import bpy
from . import alpha_head, alpha_ice
from . import geometry as g
from . import wolf_body
from .alpha_fur import AlphaFur
from .alpha_model import RENAMES, SCAR

# Scars on the head loft: list of (y, angle in degrees round the section, 0 = right side,
# 90 = top, 180 = left side), lift off the skin and widest width.
SCARS = (
    (((0.785, 36.0), (0.83, 90.0), (0.875, 146.0)), 0.004, 0.018),
    (((0.625, 100.0), (0.665, 118.0), (0.705, 142.0)), 0.005, 0.016),
    (((0.665, 10.0), (0.72, -10.0), (0.775, -28.0)), 0.004, 0.015),
)


def build(skeleton, armature, seed=5):
    rng = random.Random(seed)
    mesh = g.MeshData()
    fur = AlphaFur(mesh, rng)
    wolf_body.body(mesh, skeleton, fur)
    alpha_head.head(mesh, skeleton, fur, rng)
    for side in (1.0, -1.0):
        wolf_body.leg(mesh, skeleton, fur, side, "front")
        wolf_body.leg(mesh, skeleton, fur, side, "hind")
    wolf_body.tail(mesh, skeleton, fur)
    alpha_ice.build(mesh, skeleton, random.Random(seed + 101))
    for path, lift, width in SCARS:
        scar(mesh, path, lift, width)
    made = mesh.build("alpha_body", armature)
    for old, new in RENAMES.items():
        bpy.data.materials[old].name = new
    return made


def scar(mesh, path, lift, width, steps=8):
    """A pale strip on the head through the path (followed round the skull, not cut across
    it), narrow at both ends: one healed gash."""
    points = []
    outs = []
    for k in range(steps + 1):
        t = k / steps * (len(path) - 1)
        i = min(int(t), len(path) - 2)
        s = t - i
        (y0, d0), (y1, d1) = path[i], path[i + 1]
        point, out = g.loft_point(alpha_head.HEAD, y0 + (y1 - y0) * s, d0 + (d1 - d0) * s)
        points.append(point + out * lift)
        outs.append(out)
    weights = {"head": 1.0}
    rows = []
    for k, (point, out) in enumerate(zip(points, outs)):
        along = points[min(k + 1, steps)] - points[max(k - 1, 0)]
        side = out.cross(along).normalized()
        half = width * 0.5 * (0.25 + 0.75 * math.sin(math.pi * k / steps))
        rows.append((mesh.vert(point - side * half, weights, out), mesh.vert(point + side * half, weights, out)))
    for k in range(steps):
        (a, b), (c, d) = rows[k], rows[k + 1]
        mesh.face((a, c, d, b), ((0.0, k / steps), (0.0, (k + 1) / steps), (1.0, (k + 1) / steps), (1.0, k / steps)),
                  SCAR)
