"""The striga's mesh: bodice with a hunched back, the peaked kerchief, the gaunt face, sleeves
and long bony hands, the pleated skirts, the apron and the distaff, skinned to her rig."""

import math
import random

from mathutils import Vector

from . import geometry as g
from .bubak_model import radial
from .striga_model import (CLOTH, KERCHIEF, DISTAFF, DISTAFF_ABOVE, DISTAFF_BELOW, EYES, FINGER_SPLIT, FINGERS, FLAX, GRIP,
                           HAND_END, HEAD_FRONT, HEAD_ORIGIN, HEAD_UP, INDIGO, OVER, RED, SKIN, SKIRT,
                           SKIRT_CHAINS, SOCKET, WAIST, WOOD)

X = Vector((1.0, 0.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))
# The face: (height along the head axis, half width, depth to the front, depth to the back).
FACE = ((-0.16, 0.022, 0.05, 0.03), (-0.13, 0.042, 0.075, 0.05), (-0.09, 0.06, 0.088, 0.075),
        (-0.04, 0.066, 0.094, 0.095), (0.01, 0.08, 0.1, 0.105), (0.06, 0.088, 0.104, 0.11),
        (0.1, 0.082, 0.096, 0.104), (0.135, 0.06, 0.07, 0.08), (0.155, 0.025, 0.03, 0.035))
EYE_HEIGHT = 0.03
EYE_SIDE = 0.034
# The kerchief: (height along the head axis, radius); the first row is its point.
SCARF = ((0.47, 0.0), (0.37, 0.05), (0.26, 0.1), (0.15, 0.13), (0.06, 0.14), (-0.03, 0.148),
         (-0.11, 0.165), (-0.18, 0.2), (-0.25, 0.26))


def build(skeleton, armature, seed=17):
    rng = random.Random(seed)
    mesh = g.MeshData()
    torso(mesh, skeleton)
    head(mesh, skeleton)
    scarf(mesh, skeleton, rng)
    for side in (1.0, -1.0):
        arm(mesh, skeleton, side)
        hand(mesh, skeleton, side, rng)
        leg(mesh, skeleton, side)
    skirts(mesh, rng)
    apron(mesh)
    distaff(mesh, rng)
    return mesh.build("striga_body", armature)


def suffix(side):
    return "_r" if side > 0 else "_l"


def flip(vector, side):
    return Vector((vector.x * side, vector.y, vector.z))


def sheet(mesh, grid, uvs, material, skip=None, flip=False):
    """Faces between rows of vertex indices; `uvs[i][j]` per vertex; `skip(i, j)` leaves a
    face out (openings). A closed ring repeats its first vertex position at the end, so the
    texture runs on across the seam."""
    for i in range(len(grid) - 1):
        for j in range(len(grid[0]) - 1):
            if skip is not None and skip(i, j):
                continue
            corners = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            if flip:
                corners.reverse()
            mesh.face(tuple(grid[a][b] for a, b in corners), tuple(uvs[a][b] for a, b in corners), material)


def torso(mesh, skeleton):
    """An indigo bodice. The back bulges (the loft's `top` lies behind for an upright tube),
    so the shoulders read as hunched."""
    start = len(mesh.co)
    centers = [Vector(c) for c in ((0, 0.0, 0.98), (0, 0.01, 1.12), (0, 0.03, 1.3), (0, 0.08, 1.48),
                                   (0, 0.15, 1.64), (0, 0.22, 1.76), (0, 0.3, 1.84), (0, 0.37, 1.89))]
    sections = [(0.14, 0.1, 0.1), (0.13, 0.1, 0.09), (0.13, 0.12, 0.09), (0.145, 0.16, 0.09),
                (0.165, 0.21, 0.09), (0.165, 0.2, 0.07), (0.09, 0.1, 0.05), (0.05, 0.05, 0.045)]
    g.loft(mesh, centers, sections, 14, CLOTH, INDIGO, 2.0, caps=(True, False))
    mesh.bind(start, skeleton.segments(["hips", "spine", "chest", "neck"]), sharp=3.0)
    sash = WAIST + Vector((0, 0.005, 0.0))
    g.rope_ring(mesh, sash, Z, 0.165, 0.028, CLOTH, RED, {"hips": 1.0}, segments=14, sides=5, squash=(1.0, 0.8))


def head_frame(height, azimuth, out):
    """A point at a height along the head axis, an azimuth round it (0 = the face) and a
    distance out from the axis; and its outward direction."""
    a = math.radians(azimuth)
    direction = (HEAD_FRONT * math.cos(a) + X * math.sin(a)).normalized()
    return HEAD_ORIGIN + HEAD_UP * height + direction * out, direction


def face_radius(height, azimuth):
    rows = FACE
    height = max(rows[0][0], min(rows[-1][0], height))
    for low, high in zip(rows, rows[1:]):
        if low[0] <= height <= high[0]:
            t = (height - low[0]) / (high[0] - low[0])
            half, front, back = (low[k] + (high[k] - low[k]) * t for k in (1, 2, 3))
            break
    a = math.radians(azimuth)
    depth = front if math.cos(a) > 0 else back
    x = half * math.sin(a)
    y = depth * math.cos(a)
    radius = math.hypot(x, y)
    hollow = 0.012 * math.exp(-((abs(azimuth) - 62.0) / 18.0) ** 2) * math.exp(-((height + 0.05) / 0.04) ** 2)
    eyes = 0.014 * math.exp(-((abs(azimuth) - 21.0) / 11.0) ** 2) * math.exp(-((height - EYE_HEIGHT) / 0.022) ** 2)
    return radius - hollow - eyes


def head(mesh, skeleton):
    """The gaunt face: hollow cheeks, a pointed chin, a long hooked nose, a thin dark mouth,
    a heavy brow over two deep sockets with a glint at the bottom of each."""
    weights = {"head": 1.0}
    grid = []
    uvs = []
    columns = 18
    heights = [FACE[0][0] + (FACE[-1][0] - FACE[0][0]) * k / 13 for k in range(14)]
    for height in heights:
        row = []
        uv_row = []
        for j in range(columns + 1):
            azimuth = -180.0 + 360.0 * j / columns
            point, out = head_frame(height, azimuth, face_radius(height, azimuth))
            row.append(mesh.vert(point, weights if height > -0.1 else {"head": 0.8, "neck": 0.2}, out))
            uv_row.append((j / columns, height * 3.0))
        grid.append(row)
        uvs.append(uv_row)
    sheet(mesh, grid, uvs, SKIN, flip=True)
    top, _ = head_frame(FACE[-1][0] + 0.01, 0.0, 0.0)
    cap = mesh.vert(top, weights, HEAD_UP)
    for j in range(columns):
        mesh.face((grid[-1][j], grid[-1][(j + 1) % columns], cap), ((0, 0), (0.1, 0), (0.05, 0.1)), SKIN)
    nose(mesh)
    for side in (1.0, -1.0):
        socket(mesh, side)
    mouth(mesh)


def nose(mesh):
    weights = {"head": 1.0}
    root, _ = head_frame(0.012, 0.0, 0.088)
    tip = root + HEAD_FRONT * 0.065 - HEAD_UP * 0.05
    hook = tip - HEAD_UP * 0.012 - HEAD_FRONT * 0.008
    centers = [root - HEAD_FRONT * 0.01, root + HEAD_FRONT * 0.02 - HEAD_UP * 0.016,
               root + HEAD_FRONT * 0.045 - HEAD_UP * 0.034, tip, hook]
    start = len(mesh.co)
    g.loft(mesh, centers, [(0.014, 0.012, 0.012), (0.012, 0.012, 0.012), (0.012, 0.011, 0.013),
                           (0.01, 0.009, 0.009), (0.004, 0.004, 0.004)], 7, SKIN, (0.3, 0.5), 2.0,
           caps=(False, True), side=X)
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = weights


def socket(mesh, side):
    """A dark cup sunk into the face under a jutting brow, a cold glint at its bottom."""
    weights = {"head": 1.0}
    azimuth = math.degrees(math.atan2(EYE_SIDE, 0.09)) * side
    centre, out = head_frame(EYE_HEIGHT, azimuth, face_radius(EYE_HEIGHT, azimuth) + 0.001)
    across, up = g.frame(out, X)
    rings = []
    for depth, width, height in ((0.0, 0.026, 0.019), (-0.01, 0.02, 0.015), (-0.022, 0.011, 0.008)):
        rings.append([mesh.vert(centre + out * depth + across * math.cos(a) * width + up * math.sin(a) * height,
                                weights, out) for a in (2.0 * math.pi * k / 10 for k in range(10))])
    for upper, lower in zip(rings, rings[1:]):
        for k in range(10):
            n = (k + 1) % 10
            mesh.face((upper[k], upper[n], lower[n], lower[k]), ((0, 0), (0, 0), (0, 0), (0, 0)), SOCKET)
    bottom = mesh.vert(centre + out * -0.03, weights, out)
    for k in range(10):
        mesh.face((rings[-1][k], rings[-1][(k + 1) % 10], bottom), ((0, 0), (0, 0), (0, 0)), SOCKET)
    glint = centre + out * -0.02 - up * 0.004
    tips = [mesh.vert(glint + axis * 0.0045, weights, out) for axis in (across, up, -across, -up)]
    front = mesh.vert(glint + out * 0.004, weights, out)
    for k in range(4):
        a, b = tips[k], tips[(k + 1) % 4]
        if (mesh.co[b] - mesh.co[a]).cross(mesh.co[front] - mesh.co[a]).dot(out) < 0:
            a, b = b, a
        mesh.face((a, b, front), ((0, 0), (0, 0), (0, 0)), EYES)
    brow = centre + up * 0.024 + out * 0.006
    g.spike(mesh, brow - across * 0.026 * side, across * side + out * 0.2 - up * 0.15, 0.055, 0.014, SKIN,
            (0.2, 0.4), (0.25, 0.45), flat=up, sides=4, thickness=0.9, weights=weights, normal=out)


def mouth(mesh):
    weights = {"head": 1.0}
    centre, out = head_frame(-0.085, 0.0, face_radius(-0.085, 0.0) + 0.002)
    across, up = g.frame(out, X)
    points = [centre + across * x + up * (0.002 - 0.008 * (x / 0.03) ** 2) for x in (-0.03, -0.015, 0.0, 0.015, 0.03)]
    rows = [[mesh.vert(p + up * 0.003, weights, out) for p in points],
            [mesh.vert(p - up * 0.003 - out * 0.002, weights, out) for p in points]]
    for k in range(4):
        mesh.face((rows[0][k], rows[1][k], rows[1][k + 1], rows[0][k + 1]), ((0, 0),) * 4, SOCKET)


def scarf(mesh, skeleton, rng):
    """The kerchief: a peaked linen cone over the head (the triangle that reads at 30 m), open
    round the face, wrapped under the chin into a bib; its back point hangs between the
    shoulder blades and swings. A knot under the chin."""
    columns = 20
    grid = []
    uvs = []
    for i, (height, radius) in enumerate(SCARF):
        row = []
        uv_row = []
        for j in range(columns + 1):
            azimuth = -180.0 + 360.0 * j / columns
            fold = 1.0 + 0.05 * math.sin(math.radians(azimuth) * 5.0 + i) * min(1.0, i / 3.0)
            sag = 0.03 * max(0.0, math.cos(math.radians(azimuth))) * max(0.0, -height)
            lift = -0.05 * max(0.0, -math.cos(math.radians(azimuth))) * max(0.0, -height - 0.1) * 6.0
            reach = radius * fold * (1.12 if abs(math.sin(math.radians(azimuth))) > 0.6 else 1.0)
            if -0.2 < height < 0.1 and abs(azimuth) < 90.0:
                hug = math.cos(math.radians(azimuth)) ** 2 * 0.85
                reach = reach * (1.0 - hug) + (face_radius(height, azimuth) + 0.014) * hug
            point, out = head_frame(height - sag + lift, azimuth, reach)
            if i == 0:
                point = HEAD_ORIGIN + HEAD_UP * height - HEAD_FRONT * 0.02
                out = HEAD_UP
            if height > -0.1:
                weights = {"head": 1.0}
            elif height > -0.2:
                weights = {"head": 0.7, "neck": 0.3}
            else:
                weights = {"head": 0.4, "neck": 0.4, "chest": 0.2}
            row.append(mesh.vert(point, weights, out))
            uv_row.append((j / columns * 2.0, i * 0.15))
        grid.append(row)
        uvs.append(uv_row)

    def opening(i, j):
        height = (SCARF[i][0] + SCARF[i + 1][0]) * 0.5
        azimuth = abs(-180.0 + 360.0 * (j + 0.5) / columns)
        if height > 0.1:
            return False
        width = 70.0 if height > -0.13 else 36.0 if height > -0.2 else 0.0
        return azimuth < width

    sheet(mesh, grid, uvs, KERCHIEF, opening)
    knot, out = head_frame(-0.19, 0.0, 0.11)
    g.loft(mesh, [knot + Z * 0.02, knot + out * 0.025, knot - Z * 0.03],
           [(0.025, 0.02, 0.02), (0.035, 0.025, 0.025), (0.02, 0.015, 0.015)], 6, KERCHIEF, (0.0, 1.0), 1.0,
           caps=(True, True))
    for index in range(len(mesh.co) - 20, len(mesh.co)):
        mesh.weights[index] = {"head": 0.5, "neck": 0.5}
    tail(mesh, skeleton)


def tail(mesh, skeleton):
    """The kerchief's back point: a triangle hanging from the back of the head over the hump."""
    top = skeleton.head("scarf_1")
    mid = skeleton.head("scarf_2")
    end = skeleton.specs["scarf_2"][2]
    rows = 7
    points = []
    for i in range(rows):
        s = 2.0 * i / (rows - 1)
        points.append(top.lerp(mid, s) if s <= 1.0 else mid.lerp(end, s - 1.0))
    widths = [0.3 * (1.0 - i / (rows - 1)) + 0.012 for i in range(rows)]
    weights = []
    for i in range(rows):
        s = 2.0 * i / (rows - 1)
        raw = {"head": max(0.0, 1.0 - s * 2.0), "scarf_1": max(0.0, 1.0 - abs(s - 0.75)),
               "scarf_2": max(0.0, min(1.0, s - 0.75))}
        total = sum(raw.values())
        weights.append({k: w / total for k, w in raw.items() if w > 0})
    g.ribbon(mesh, points, X, widths, KERCHIEF, (0.0, 1.0), (0.0, 0.6), weights, Vector((0.0, -1.0, 0.2)).normalized())


def arm(mesh, skeleton, side):
    """A long indigo sleeve from the shoulder, gathered at the wrist with a red cuff."""
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(Vector(c), side) for c in ((0.12, 0.22, 1.8), (0.24, 0.21, 1.77), (0.29, 0.23, 1.58),
                                               (0.33, 0.25, 1.39), (0.355, 0.295, 1.22), (0.375, 0.335, 1.06))]
    radii = ((0.075, 0.07, 0.06), (0.07, 0.065, 0.06), (0.055, 0.05, 0.05), (0.048, 0.045, 0.045),
             (0.045, 0.04, 0.042), (0.05, 0.045, 0.045))
    segments = skeleton.segments(["chest", f"shoulder{s}", f"upper_arm{s}", f"forearm{s}"])
    g.loft(mesh, centers, radii, 9, CLOTH, INDIGO, 2.0)
    mesh.bind(start, segments, sharp=4.0)
    cuff = flip(Vector((0.377, 0.338, 1.055)), side)
    g.rope_ring(mesh, cuff, centers[-1] - centers[-2], 0.046, 0.012, CLOTH, RED, {f"forearm{s}": 1.0},
                segments=9, sides=4)


def hand(mesh, skeleton, side, rng):
    """A bony grey hand: a narrow palm and five long fingers with knuckle knobs and dark nails."""
    s = suffix(side)
    weights = {f"hand{s}": 1.0}
    wrist = skeleton.head(f"hand{s}")
    end = flip(HAND_END, side)
    start = len(mesh.co)
    centers = [wrist + (end - wrist) * t for t in (-0.15, 0.3, 0.75, 1.02)]
    g.loft(mesh, centers, [(0.022, 0.026, 0.026), (0.02, 0.034, 0.034), (0.018, 0.038, 0.036),
                           (0.016, 0.034, 0.03)], 8, SKIN, (0.0, 0.5), 2.0, caps=(False, True),
           side=Vector((0.0, 1.0, 0.0)))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {f"forearm{s}": 0.4, f"hand{s}": 0.6} if index < start + 8 else weights
    for number, (offset, direction, length) in enumerate(FINGERS, 1):
        knuckle = end + flip(offset, side)
        d = flip(direction, side).normalized()
        joint = knuckle + d * length * FINGER_SPLIT
        tip = knuckle + d * length
        a, b = f"finger_{number}a{s}", f"finger_{number}b{s}"
        thick = 0.0105 if number > 1 else 0.012
        rings = [(knuckle - d * 0.012, thick * 1.1, {f"hand{s}": 0.6, a: 0.4}),
                 (knuckle + d * 0.006, thick * 1.35, {a: 1.0}),
                 (knuckle.lerp(joint, 0.5), thick * 0.8, {a: 1.0}),
                 (joint - d * 0.004, thick * 1.2, {a: 0.5, b: 0.5}),
                 (joint.lerp(tip, 0.45), thick * 0.75, {b: 1.0}),
                 (tip - d * 0.012, thick * 0.6, {b: 1.0}),
                 (tip, thick * 0.25, {b: 1.0})]
        begin = len(mesh.co)
        g.loft(mesh, [r[0] for r in rings], [(r[1], r[1], r[1]) for r in rings], 6, SKIN, (0.6, 0.9), 3.0,
               caps=(False, True))
        for ring, (_, _, ring_weights) in enumerate(rings):
            for index in range(begin + ring * 6, begin + ring * 6 + 6):
                mesh.weights[index] = ring_weights
        mesh.weights[len(mesh.co) - 1] = {b: 1.0}
        g.spike(mesh, tip - d * 0.022, d, 0.04, 0.008, SOCKET, (0.0, 0.0), (0.0, 0.0), sides=3, thickness=0.5,
                weights={b: 1.0})


def leg(mesh, skeleton, side):
    """Thin dark legs under the skirt and pointed dark shoes."""
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(Vector(c), side) for c in ((0.1, 0.0, 0.98), (0.105, 0.03, 0.75), (0.11, 0.05, 0.54),
                                               (0.11, 0.025, 0.3), (0.11, 0.0, 0.1))]
    g.loft(mesh, centers, [(0.07, 0.07, 0.07), (0.06, 0.06, 0.06), (0.05, 0.05, 0.05), (0.045, 0.045, 0.045),
                           (0.035, 0.035, 0.035)], 8, CLOTH, (0.25, 0.3), 2.0)
    mesh.bind(start, skeleton.segments(["hips", f"thigh{s}", f"shin{s}", f"foot{s}"]))
    begin = len(mesh.co)
    shoe = [flip(Vector(c), side) for c in ((0.11, -0.05, 0.08), (0.11, 0.02, 0.06), (0.11, 0.12, 0.04),
                                            (0.11, 0.21, 0.035), (0.11, 0.27, 0.06))]
    g.loft(mesh, shoe, [(0.04, 0.045, 0.03), (0.05, 0.045, 0.035), (0.045, 0.03, 0.03), (0.025, 0.015, 0.015),
                        (0.006, 0.006, 0.006)], 8, SOCKET, (0.0, 0.0), 1.0, caps=(True, True))
    mesh.bind(begin, skeleton.segments([f"shin{s}", f"foot{s}"]), sharp=5.0)


def skirt_weights(azimuth, along, chain, bones, parent="hips"):
    """Weights of a skirt vertex: shared between the two nearest chains by azimuth, and along
    a chain between the parent and its bones (`along` 0 at the top, len(bones) at the hem)."""
    spot = (azimuth % 360.0) / (360.0 / SKIRT_CHAINS)
    first = int(spot) % SKIRT_CHAINS
    second = (first + 1) % SKIRT_CHAINS
    blend = spot - int(spot)
    weights = {}
    for n, share in ((first, 1.0 - blend), (second, blend)):
        names = [parent] + [bone.format(n=n) for bone in bones]
        raw = [max(0.0, 1.0 - abs(along - (k - 0.35))) for k in range(len(names))]
        raw[0] = max(raw[0], 0.0) if along > 0.3 else 1.0
        total = sum(raw)
        for name, value in zip(names, raw):
            if value > 0:
                weights[name] = weights.get(name, 0.0) + share * value / total
    return weights


def pleated(mesh, rows, columns, place, bones, band, rng):
    """A pleated skirt tier: `place(t, azimuth)` gives the point on the smooth tier for t from
    0 (waist) to 1 (hem); the pleats deepen towards the hem; the last rows are the red band."""
    grid = []
    uvs = []
    for i in range(rows):
        t = i / (rows - 1)
        row = []
        uv_row = []
        for j in range(columns + 1):
            azimuth = 360.0 * j / columns
            point, out = place(t, azimuth)
            pleat = math.sin(math.radians(azimuth) * columns / 2.0) * (0.012 + 0.04 * t)
            point = point + out * pleat
            row.append(mesh.vert(point, skirt_weights(azimuth, t * len(bones), 0, bones), out))
            region = band if i >= rows - 2 else INDIGO
            uv_row.append((region[0] + (region[1] - region[0]) * j / columns, t * 1.4))
        grid.append(row)
        uvs.append(uv_row)
    sheet(mesh, grid, uvs, CLOTH)


def skirts(mesh, rng):
    (top_h, top_r), (knee_h, knee_r), (hem_h, hem_r) = SKIRT

    def long_skirt(t, azimuth):
        if t < 0.5:
            s = t / 0.5
            height, radius = top_h + (knee_h - top_h) * s, top_r + (knee_r - top_r) * math.sin(s * math.pi / 2)
        else:
            s = (t - 0.5) / 0.5
            height, radius = knee_h + (hem_h - knee_h) * s, knee_r + (hem_r - knee_r) * s
        out = radial(azimuth)
        point = Vector((WAIST.x, WAIST.y, height)) + out * radius
        return point, (out * 0.9 + Z * 0.25).normalized()

    pleated(mesh, 9, 32, long_skirt, ["skirt_{n}_1", "skirt_{n}_2"], RED, rng)
    (o_top_h, o_top_r), (o_hem_h, o_hem_r) = OVER

    def over_skirt(t, azimuth):
        out = radial(azimuth)
        dip = 0.06 * math.cos(math.radians(azimuth * 2.0))
        height = o_top_h + (o_hem_h + dip - o_top_h) * t
        radius = o_top_r + (o_hem_r - o_top_r) * math.sin(t * math.pi / 2) ** 0.8
        return Vector((WAIST.x, WAIST.y, height)) + out * radius, (out * 0.9 + Z * 0.3).normalized()

    pleated(mesh, 6, 28, over_skirt, ["over_{n}"], RED, rng)


def apron(mesh):
    """A dark red apron over the front of the overskirt, its hem banded in indigo."""
    rows = 6
    top = Vector((0.0, 0.215, 0.99))
    points = [top + Vector((0.0, 0.25 * (i / (rows - 1)) ** 1.3, -0.6 * i / (rows - 1))) for i in range(rows)]
    widths = [0.28 + 0.1 * i / (rows - 1) for i in range(rows)]
    weights = [{"hips": 1.0 - i / (rows - 1), "apron": i / (rows - 1)} if i else {"hips": 1.0} for i in range(rows)]
    g.ribbon(mesh, points, X, widths, CLOTH, RED, (0.0, 0.8), weights, Vector((0.0, 1.0, 0.15)).normalized())


def distaff(mesh, rng):
    """The distaff: a dark staff through the left hand and a cone of flax bound with red at the top."""
    weights = {"distaff": 1.0}
    up = Z
    bottom = GRIP - up * DISTAFF_BELOW
    top = GRIP + up * DISTAFF_ABOVE
    start = len(mesh.co)
    g.loft(mesh, [bottom, bottom + up * 0.02, GRIP, top - up * 0.3, top], [(0.008, 0.008, 0.008),
           (0.017, 0.017, 0.017), (0.019, 0.019, 0.019), (0.016, 0.016, 0.016), (0.012, 0.012, 0.012)],
           6, DISTAFF, WOOD, 3.0, caps=(True, False))
    base = top - up * 0.38
    centers = [base, base + up * 0.08, base + up * 0.2, base + up * 0.31, base + up * 0.4, base + up * 0.47]
    radii = (0.022, 0.07, 0.095, 0.085, 0.05, 0.004)
    surface = g.loft(mesh, centers, [(r, r, r) for r in radii], 10, DISTAFF, FLAX, 2.0, caps=(True, True),
                     jitter=lambda i, j: 1.0 + rng.uniform(-0.12, 0.12))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = weights
    for height, radius in ((0.12, 0.084), (0.28, 0.09)):
        g.rope_ring(mesh, base + up * height, up, radius, 0.007, CLOTH, RED, weights, segments=12, sides=4)
    for _ in range(36):
        point, normal, along = surface.at(rng.uniform(0.6, 4.5), rng.random())
        direction = (normal * 0.6 - up * rng.uniform(0.4, 1.0) + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0.0)) * 0.1)
        u = rng.uniform(*FLAX)
        g.spike(mesh, point, direction.normalized(), rng.uniform(0.06, 0.16), 0.005, DISTAFF, (u, 0.0),
                (u + 0.01, 0.3), sides=3, thickness=1.0, weights=weights, normal=normal)
