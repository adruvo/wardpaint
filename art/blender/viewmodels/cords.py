"""Bendable cords: a braided cord laid along a curve and skinned to a chain of bones, so a
cord can bow, whip and go slack. The curve is a cubic Bezier from a start to an end with two
control points; the bones run between points sampled on it at fixed parameters, and a posed
bone is stretched along its length to land exactly on the posed curve (the cord's ends never
part from what holds them).
"""

from mathutils import Matrix, Vector

from viewmodels import shapes as sh

BONES = 4
RINGS = 28
# How much of a bone's length on each side of a joint is shared by the two bones there.
BLEND = 0.3


def bezier(points, t):
    a, b, c, d = points
    s = 1 - t
    return a * s * s * s + b * 3 * s * s * t + c * 3 * s * t * t + d * t * t * t


def curve(start, end, bow, lag=None):
    """The control points of a cord from start to end that bows out by `bow` in its middle
    and trails by `lag` (more towards the start, as a whipped cord does)."""
    start, end = Vector(start), Vector(end)
    lag = Vector(lag) if lag is not None else Vector()
    along = end - start
    return (start, start + along / 3 + bow + lag * 1.1, start + along * 2 / 3 + bow + lag * 0.7, end)


def joints(points):
    return [bezier(points, k / BONES) for k in range(BONES + 1)]


def names(cord):
    return [f"{cord}_{k + 1}" for k in range(BONES)]


def add_bones(rig, cord, points, up, parent="root"):
    for name, head, tail in zip(names(cord), joints(points), joints(points)[1:]):
        rig.bone(name, head, tail, parent, up)


def mesh(points, radius, sides=8):
    """The cord as one tube along the curve whose rings are weighted to the chain of bones,
    neighbours sharing the rings round each joint."""
    rings = [bezier(points, k / (RINGS - 1)) for k in range(RINGS)]
    piece = sh.tube(rings, [radius] * RINGS, sides)
    layer = piece.verts.layers.deform.verify()
    piece.verts.index_update()
    for vert in piece.verts:
        ring = min(vert.index // sides, RINGS - 1)
        for group, weight in _weights(ring / (RINGS - 1)).items():
            vert[layer][group] = weight
    return piece


def _weights(u):
    s = u * BONES
    k = min(int(s), BONES - 1)
    f = s - k
    if f < BLEND and k > 0:
        w = 0.5 + f / (2 * BLEND)
        return {k: w, k - 1: 1 - w}
    if f > 1 - BLEND and k < BONES - 1:
        w = 0.5 + (1 - f) / (2 * BLEND)
        return {k: w, k + 1: 1 - w}
    return {k: 1.0}


def pose(pose, rig, cord, points, up):
    """Lays a cord's bones along a posed curve (armature space), each stretched to fit."""
    for name, head, tail in zip(names(cord), joints(points), joints(points)[1:]):
        rest = rig.rest(name)
        length = (rig.specs[name][1] - rig.specs[name][0]).length
        target = sh.aim(head, tail, up) @ Matrix.Diagonal((1.0, (tail - head).length / length, 1.0, 1.0))
        pose.world(name, target @ rest.inverted())


def add(skin, cord, points, radius, materials):
    skin.add_weighted(mesh(points, radius), names(cord), None, materials)

