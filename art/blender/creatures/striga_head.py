"""The striga's face: an old, gaunt, grey head under the kerchief. The skull (SKULL in
striga_model) carries the relief (RELIEF): a heavy brow over deep sockets, sharp cheekbones
over hollow cheeks, sunken temples, a sunken toothless mouth over a jutting chin; then a long
thin nose with a slight hook, and in each socket a black cup with one small glint at its
bottom. Only the front of the head is built: the kerchief hides the rest.

Moonlight comes from above, so the relief is what she shows of her face: the brow, the
bridge of the nose and the cheekbones catch the light, the sockets and hollows stay dark.
"""

import math

from mathutils import Vector

from . import geometry as g
from .striga_model import (EYE_AZIMUTH, EYE_HEIGHT, EYES, FACE_HIGH, FACE_LOW, HEAD_FRONT, HEAD_ORIGIN, HEAD_UP,
                           SKIN, SKULL, SOCKET, relief)
from .striga_sheet import grid_normals, sheet

X = Vector((1.0, 0.0, 0.0))
ROWS = 24
COLUMNS = 30
# The head's surface reaches this far round each side of the face, in degrees.
REACH = 128.0
SQUARE = 2.0


def head_frame(height, azimuth, out):
    """A point at a height along the head axis, an azimuth round it (0 = the face, positive
    to her right) and a distance out from the axis; and its outward direction."""
    a = math.radians(azimuth)
    direction = (HEAD_FRONT * math.cos(a) + X * math.sin(a)).normalized()
    return HEAD_ORIGIN + HEAD_UP * height + direction * out, direction


def skull(height):
    """(half width, front depth, back depth) at a height: a Catmull-Rom curve through SKULL."""
    rows = SKULL
    height = max(rows[0][0], min(rows[-1][0], height))
    k = max(i for i in range(len(rows) - 1) if rows[i][0] <= height)
    k = min(k, len(rows) - 2)
    t = (height - rows[k][0]) / (rows[k + 1][0] - rows[k][0])
    p0, p1, p2, p3 = (rows[max(0, min(len(rows) - 1, k + d))] for d in (-1, 0, 1, 2))
    return tuple(0.5 * (2.0 * p1[c] + (p2[c] - p0[c]) * t + (2.0 * p0[c] - 5.0 * p1[c] + 4.0 * p2[c] - p3[c]) * t * t
                        + (3.0 * p1[c] - p0[c] - 3.0 * p2[c] + p3[c]) * t ** 3) for c in (1, 2, 3))


def face_radius(height, azimuth):
    """Distance of the face from the head axis: an egg through the skull's widths plus the
    relief."""
    half, front, back = skull(height)
    a = math.radians(azimuth)
    depth = front if math.cos(a) > 0 else back
    egg = (abs(math.sin(a)) / half) ** SQUARE + (abs(math.cos(a)) / depth) ** SQUARE
    return egg ** (-1.0 / SQUARE) + float(relief(azimuth, height))


def head_uv(point):
    """The face's place in the skin texture (see striga_textures.skin) for a point near the head."""
    offset = point - HEAD_ORIGIN
    height = max(FACE_LOW, min(FACE_HIGH, offset.dot(HEAD_UP)))
    azimuth = math.degrees(math.atan2(offset.dot(X), offset.dot(HEAD_FRONT)))
    return 0.5 + (azimuth + 180.0) / 720.0, (height - FACE_LOW) / (FACE_HIGH - FACE_LOW)


def head(mesh):
    """The face's surface, denser at the front where the relief is, closed under the chin."""
    grid = []
    uvs = []
    for i in range(ROWS):
        height = FACE_LOW + (FACE_HIGH - FACE_LOW) * i / (ROWS - 1)
        weights = {"head": 1.0} if height > -0.11 else {"head": 0.8, "neck": 0.2}
        row = []
        uv_row = []
        for j in range(COLUMNS + 1):
            s = -1.0 + 2.0 * j / COLUMNS
            azimuth = REACH * (0.5 * s + 0.5 * s ** 3)
            point, out = head_frame(height, azimuth, face_radius(height, azimuth))
            row.append(mesh.vert(point, weights, out))
            uv_row.append(head_uv(point))
        grid.append(row)
        uvs.append(uv_row)
    sheet(mesh, grid, uvs, SKIN, flip=True)
    grid_normals(mesh, grid)
    under, _ = head_frame(FACE_LOW + 0.015, 0.0, 0.02)
    middle = mesh.vert(under, {"head": 0.8, "neck": 0.2}, -HEAD_UP)
    for j in range(COLUMNS):
        a, b = grid[0][j], grid[0][j + 1]
        mesh.face((a, b, middle), (uvs[0][j], uvs[0][j + 1], head_uv(under)), SKIN)
    first = len(mesh.faces)
    nose(mesh)
    mesh.remap(first, lambda co, normal, name: head_uv(co))
    for side in (1.0, -1.0):
        socket(mesh, side)


def nose(mesh):
    """A long thin nose: a bony bridge from between the brows, a narrow tip that hooks down,
    and the underside running back into the face above the mouth."""
    weights = {"head": 1.0}

    def along(s):
        height = 0.046 - 0.098 * s
        forward = 0.003 + 0.06 * s ** 0.85 + 0.01 * math.exp(-((s - 0.4) / 0.13) ** 2)
        point, _ = head_frame(height, 0.0, face_radius(height, 0.0) + forward)
        return point

    centers = [along(s) for s in (0.0, 0.25, 0.5, 0.75, 0.93)]
    tip = centers[-1] - HEAD_UP * 0.016 - HEAD_FRONT * 0.004
    centers += [tip]
    sections = [(0.007, 0.006, 0.007), (0.0055, 0.007, 0.007), (0.0065, 0.008, 0.008), (0.009, 0.008, 0.009),
                (0.013, 0.01, 0.011), (0.006, 0.005, 0.005)]
    start = len(mesh.co)
    g.loft(mesh, centers, sections, 7, SKIN, (0.0, 1.0), 1.0, caps=(False, True), side=X)
    root, _ = head_frame(-0.058, 0.0, face_radius(-0.058, 0.0) - 0.004)
    under = [centers[-2] - HEAD_UP * 0.006, centers[-2].lerp(root, 0.5) - HEAD_UP * 0.004, root]
    g.loft(mesh, under, [(0.016, 0.006, 0.007), (0.019, 0.007, 0.007), (0.015, 0.005, 0.005)], 6, SKIN,
           (0.0, 1.0), 1.0, side=X)
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = weights


def socket(mesh, side):
    """A black cup in the bottom of the socket's hollow, a little almond tilted down at the
    outer corner, with a cold glint deep inside (the game lights it, warm in a wind-up)."""
    weights = {"head": 1.0}
    azimuth = EYE_AZIMUTH * side
    centre, out = head_frame(EYE_HEIGHT, azimuth, face_radius(EYE_HEIGHT, azimuth) - 0.0015)
    across, up = g.frame(out, X)
    tilt = math.radians(-12.0) * side
    across, up = across * math.cos(tilt) + up * math.sin(tilt), up * math.cos(tilt) - across * math.sin(tilt)
    rings = []
    for depth, width, height in ((0.0, 0.017, 0.011), (-0.008, 0.013, 0.008), (-0.016, 0.007, 0.004)):
        rings.append([mesh.vert(centre + out * depth + across * math.cos(a) * width + up * math.sin(a) * height,
                                weights, out) for a in (2.0 * math.pi * k / 10 for k in range(10))])
    for upper, lower in zip(rings, rings[1:]):
        for k in range(10):
            n = (k + 1) % 10
            mesh.face((upper[k], upper[n], lower[n], lower[k]), ((0, 0),) * 4, SOCKET)
    bottom = mesh.vert(centre + out * -0.02, weights, out)
    for k in range(10):
        mesh.face((rings[-1][k], rings[-1][(k + 1) % 10], bottom), ((0, 0),) * 3, SOCKET)
    glint = centre - out * 0.008 - up * 0.002
    tips = [mesh.vert(glint + axis * 0.004, weights, out) for axis in (across, up, -across, -up)]
    front = mesh.vert(glint + out * 0.003, weights, out)
    for k in range(4):
        a, b = tips[k], tips[(k + 1) % 4]
        if (mesh.co[b] - mesh.co[a]).cross(mesh.co[front] - mesh.co[a]).dot(out) < 0:
            a, b = b, a
        mesh.face((a, b, front), ((0, 0),) * 3, EYES)
