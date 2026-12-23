"""The vodník's mesh: the barrel body in its waistcoat, the open coat with its two tails, the
froggy head with an opening mouth, arms with webbed hands and legs on webbed feet. The hat,
the belt with the soul pots, the hook and the weed are vodnik_parts."""

import math
import random

from mathutils import Vector

from . import geometry as g
from . import vodnik_face as face
from . import vodnik_parts as parts
from .vodnik_model import (CLAY, COAT, COAT_TAILS, MOUTH_AREA, POT, SKIN, SKIN_AREA, coat_radius, radial)

Z = Vector((0.0, 0.0, 1.0))
# Torso rings bottom to top: height, centre y, half width, back, front.
TORSO = ((0.52, 0.02, 0.3, 0.28, 0.3), (0.62, 0.03, 0.42, 0.36, 0.4), (0.76, 0.05, 0.52, 0.43, 0.46),
         (0.92, 0.05, 0.56, 0.45, 0.47), (1.06, 0.05, 0.55, 0.44, 0.45), (1.2, 0.04, 0.51, 0.4, 0.38),
         (1.32, 0.03, 0.46, 0.34, 0.3), (1.42, 0.03, 0.38, 0.26, 0.24), (1.5, 0.05, 0.2, 0.16, 0.16))
COAT_ROWS = (1.44, 1.34, 1.2, 1.06, 0.95, 0.78, 0.6, 0.42, 0.24)
# Head rings: height, half width, back, front. The upper head ends at the lip line; the jaw
# starts just under it, so the mouth opens between them.
UPPER_HEAD = ((1.632, 0.28, 0.19, 0.29), (1.67, 0.29, 0.2, 0.285), (1.72, 0.27, 0.2, 0.25),
              (1.77, 0.235, 0.18, 0.21), (1.81, 0.18, 0.15, 0.15), (1.84, 0.11, 0.09, 0.09))
JAW = ((1.47, 0.16, 0.13, 0.14), (1.52, 0.24, 0.16, 0.23), (1.575, 0.275, 0.18, 0.27), (1.646, 0.272, 0.182, 0.276))
HEAD_Y = 0.1
HEAD_SIDES = 18


def build(skeleton, armature, seed=17):
    rng = random.Random(seed)
    mesh = g.MeshData()
    torso(mesh, skeleton)
    coat(mesh, skeleton, rng)
    head(mesh, skeleton)
    for side in (1.0, -1.0):
        arm(mesh, skeleton, side)
        leg(mesh, skeleton, side)
    parts.hat(mesh, rng)
    parts.belt_and_pots(mesh)
    parts.hook(mesh)
    parts.weed(mesh, skeleton, rng)
    return mesh.build("vodnik_body", armature)


def suffix(side):
    return "_r" if side > 0 else "_l"


def flip(vector, side):
    return Vector((vector.x * side, vector.y, vector.z))


def skin_uv(scale=2.0):
    def uv(co, normal, material):
        return (SKIN_AREA[0] + (SKIN_AREA[1] - SKIN_AREA[0]) * ((co.x + co.y) * scale % 1.0), co.z * scale)

    return uv


def torso(mesh, skeleton):
    """The belly in a soaked waistcoat; the coat hangs open over it."""
    start = len(mesh.co)
    centers = [Vector((0.0, y, z)) for z, y, *_ in TORSO]
    sections = [(half, back, front) for _, _, half, back, front in TORSO]
    g.loft(mesh, centers, sections, 22, COAT, (0.0, 2.0), 1.5, caps=(True, True))
    mesh.bind(start, skeleton.segments(["hips", "spine", "chest", "neck"]), sharp=3.0)
    for row in range(len(TORSO) - 2):
        z, y, *_ = TORSO[row + 1]
        if 0.7 < z < 1.3:
            button = Vector((0.0, y + TORSO[row + 1][4] + 0.004, z + 0.05))
            g.loft(mesh, [button - Vector((0, 0.012, 0)), button + Vector((0, 0.01, 0))],
                   [(0.018, 0.018, 0.018), (0.012, 0.012, 0.012)], 6, POT, CLAY, caps=(False, True))
            mesh.bind(len(mesh.co) - 13, skeleton.segments(["hips", "spine", "chest"]))


def front_edge(z):
    """Azimuth of the coat's front edge at a height: lapels close to the collar, open wide
    over the belly so the pots show, then hanging open below."""
    if z >= 1.34:
        return 34.0
    if z >= 1.06:
        return 34.0 + (1.34 - z) / 0.28 * 30.0
    return 64.0 + min(1.0, (1.06 - z) / 0.6) * 10.0


def hem_height(azimuth, rng):
    """The ragged hem: the two tails at the back reach the snow, the sides hang shorter."""
    back = abs(azimuth) / 180.0
    return max(0.005, 0.14 - 0.13 * back ** 2 + rng.uniform(-0.035, 0.035))


def coat_weights(skeleton, point, azimuth, z):
    """Above the hips the coat moves with the body; below it hangs from the tail chains,
    blended between the two nearest chains round the coat."""
    if z > 0.96:
        return g.weights_at(point, skeleton.segments(["hips", "spine", "chest", "shoulder_r", "shoulder_l"]), 3.0)
    side = "_r" if azimuth >= 0 else "_l"
    angle = abs(azimuth)
    chains = [(a, letter) for letter, a in COAT_TAILS]
    low = max([c for c in chains if c[0] <= angle], default=chains[0])
    high = min([c for c in chains if c[0] >= angle], default=chains[-1])
    blend = 0.0 if high[0] == low[0] else (angle - low[0]) / (high[0] - low[0])
    lower = max(0.0, min(1.0, (0.5 - z) / 0.16 + 0.5))
    weights = {}
    for (chain_angle, letter), share in ((low, 1.0 - blend), (high, blend)):
        if share <= 0.0:
            continue
        for bone, amount in ((f"coat_{letter}1{side}", 1.0 - lower), (f"coat_{letter}2{side}", lower)):
            if amount > 0.0:
                weights[bone] = weights.get(bone, 0.0) + share * amount
    top = max(0.0, min(1.0, (z - 0.8) / 0.16))
    if top > 0.0:
        weights = {bone: w * (1.0 - top) for bone, w in weights.items()}
        weights["hips"] = top
    return weights


def coat(mesh, skeleton, rng):
    """Two panels from the front edges round to a slit at the back, so the coat splits into
    two tails; double sided, it is seen from inside where it hangs open."""
    columns = 12
    for sign in (1.0, -1.0):
        hems = [hem_height(sign * (60.0 + 118.0 * j / columns), rng) + 0.05 * (j % 2) for j in range(columns + 1)]
        grid = []
        for i, z0 in enumerate(COAT_ROWS + (None,)):
            row = []
            for j in range(columns + 1):
                z = z0 if z0 is not None else hems[j]
                edge = front_edge(z)
                azimuth = sign * (edge + (178.0 - edge) * j / columns)
                flare = 1.0 + (0.06 * math.sin(j * 1.7 + i) if z < 0.6 else 0.0)
                point = Vector((0.0, 0.03, z)) + radial(azimuth) * coat_radius(z) * flare
                index = mesh.vert(point, coat_weights(skeleton, point, azimuth, z))
                row.append((index, (j / columns * 1.5, (1.44 - z) * 1.6)))
            grid.append(row)
        for i in range(len(grid) - 1):
            for j in range(columns):
                corners = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
                a, b, c = (mesh.co[corners[k][0]] for k in range(3))
                outward = (b - a).cross(c - a).dot(Vector((a.x, a.y - 0.03, 0.0)))
                if outward < 0.0:
                    corners.reverse()
                mesh.face([k for k, _ in corners], [uv for _, uv in corners], COAT)
        torn_strips(mesh, skeleton, grid[-1], sign, rng)
    collar = [Vector((0.0, 0.03, 1.38)), Vector((0.0, 0.05, 1.47)), Vector((0.0, 0.07, 1.55))]
    start = len(mesh.co)
    g.loft(mesh, collar, [(0.42, 0.33, 0.3), (0.3, 0.26, 0.24), (0.27, 0.24, 0.24)], 18, COAT, (0.0, 2.0), 1.5)
    mesh.bind(start, skeleton.segments(["chest", "neck"]), sharp=3.0)


def torn_strips(mesh, skeleton, hem, sign, rng):
    """Ragged strips of wool torn loose from the hem, hanging where the hem is high enough."""
    for j in range(1, len(hem) - 1):
        top = mesh.co[hem[j][0]].copy()
        length = min(rng.uniform(0.07, 0.17), top.z - 0.01)
        if length < 0.04:
            continue
        out = Vector((top.x, top.y - 0.03, 0.0)).normalized()
        points = [top + Vector((0.0, 0.0, 0.01)), top - Vector((0.0, 0.0, length * 0.5)) + out * 0.01,
                  top - Vector((0.0, 0.0, length)) + out * 0.015]
        weights = [mesh.weights[hem[j][0]]] * 3
        side = Vector((out.y, -out.x, 0.0))
        g.ribbon(mesh, points, side, [rng.uniform(0.05, 0.08), 0.045, 0.015], COAT, (0.0, 0.3),
                 (0.0, 0.4), weights, out)


def head_ring(mesh, start, ring, sides):
    return [start + ring * sides + j for j in range(sides)]


def disc(mesh, ring, centre, uv, weights, up):
    """Closes a ring of a loft with a fan whose faces look along `up`."""
    middle = mesh.vert(centre, weights)
    for j in range(len(ring)):
        a, b = ring[j], ring[(j + 1) % len(ring)]
        face = (a, b, middle)
        normal = (mesh.co[b] - mesh.co[a]).cross(centre - mesh.co[a])
        if normal.dot(up) < 0.0:
            face = (b, a, middle)
        mesh.face(face, (uv, uv, uv), SKIN)


def head(mesh, skeleton):
    """Upper head and jaw meet at the lip line; inside them a dark wet mouth. The jaw is
    hinged at the back, so only the front opens."""
    mouth = ((MOUTH_AREA[0] + MOUTH_AREA[1]) * 0.5, 0.5)
    start = len(mesh.co)
    first = len(mesh.faces)
    centers = [Vector((0.0, HEAD_Y, z)) for z, *_ in UPPER_HEAD]
    g.loft(mesh, centers, [row[1:] for row in UPPER_HEAD], HEAD_SIDES, SKIN, caps=(False, True))
    mesh.remap(first, skin_uv(3.0))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {"head": 1.0}
    disc(mesh, head_ring(mesh, start, 0, HEAD_SIDES), centers[0] + Vector((0, 0, 0.01)), mouth, {"head": 1.0},
         Vector((0, 0, -1)))
    jaw_start = len(mesh.co)
    first = len(mesh.faces)
    centers = [Vector((0.0, HEAD_Y, z)) for z, *_ in JAW]
    g.loft(mesh, centers, [row[1:] for row in JAW], HEAD_SIDES, SKIN)
    mesh.remap(first, skin_uv(3.0))
    for index in range(jaw_start, len(mesh.co)):
        front = max(0.0, min(1.0, (mesh.co[index].y - HEAD_Y + 0.05) / 0.15))
        low = max(0.0, min(1.0, (1.56 - mesh.co[index].z) / 0.07))
        jaw = front * (1.0 - low * 0.6)
        mesh.weights[index] = {"jaw": jaw, "head": 1.0 - jaw} if jaw < 0.99 else {"jaw": 1.0}
        if mesh.co[index].z < 1.5:
            mesh.weights[index] = {"neck": 0.6, "head": 0.4}
    ring = head_ring(mesh, jaw_start, len(JAW) - 1, HEAD_SIDES)
    disc(mesh, ring, centers[-1] - Vector((0, 0, 0.012)), mouth, {"jaw": 1.0}, Z)
    face.brow(mesh, UPPER_HEAD, HEAD_Y)
    face.mouth(mesh, UPPER_HEAD, HEAD_Y, JAW)
    face.gills(mesh, JAW, HEAD_Y)
    for side in (1.0, -1.0):
        face.eye(mesh, UPPER_HEAD, HEAD_Y, side)


def arm(mesh, skeleton, side):
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(Vector(c), side) for c in ((0.28, 0.02, 1.43), (0.42, 0.03, 1.38), (0.5, 0.05, 1.2),
                                               (0.56, 0.06, 1.02), (0.57, 0.13, 0.88), (0.58, 0.19, 0.78))]
    radii = (0.17, 0.17, 0.15, 0.14, 0.13, 0.155)
    g.loft(mesh, centers, [(r, r, r) for r in radii], 12, COAT, (0.0, 1.0), 1.5)
    mesh.bind(start, skeleton.segments(["chest", f"shoulder{s}", f"upper_arm{s}", f"forearm{s}"]))
    begin = len(mesh.co)
    first = len(mesh.faces)
    palm = [flip(Vector(c), side) for c in ((0.58, 0.19, 0.8), (0.585, 0.23, 0.72), (0.595, 0.27, 0.63),
                                            (0.6, 0.3, 0.57))]
    g.loft(mesh, palm, [(0.06, 0.055, 0.055), (0.075, 0.045, 0.045), (0.08, 0.035, 0.035), (0.075, 0.03, 0.03)],
           10, SKIN, caps=(False, False))
    tips = []
    for k in range(4):
        spread = (k - 1.5) * 0.5
        base = palm[-1] + flip(Vector((0.055 * (k - 1.5) / 1.5, 0.0, 0.0)), side)
        direction = flip(Vector((math.sin(spread) * 0.9, 0.4, -1.0)), side).normalized()
        points = [base, base + direction * 0.09, base + direction * 0.17]
        g.loft(mesh, points, [(0.02, 0.018, 0.018), (0.016, 0.014, 0.014), (0.007, 0.007, 0.007)], 6, SKIN,
               caps=(False, True))
        tips.append((base, base + direction * 0.14))
    for k in range(3):
        web = [tips[k][0], tips[k][1], tips[k + 1][1], tips[k + 1][0]]
        notch = tips[k][1].lerp(tips[k + 1][1], 0.5).lerp(tips[k][0].lerp(tips[k + 1][0], 0.5), 0.3)
        for quad in ((0, 1, 4, 3), (4, 2, 3)):
            ring = [web[i] if i < 4 else notch for i in quad]
            verts = [mesh.vert(p) for p in ring]
            uvs = [(0.1 + 0.05 * i, 0.1) for i in range(len(verts))]
            mesh.face(tuple(verts), tuple(uvs), SKIN)
            mesh.face(tuple(reversed(verts)), tuple(uvs), SKIN)
    for index in range(begin, len(mesh.co)):
        mesh.weights[index] = {f"hand{s}": 1.0}
    mesh.remap(first, skin_uv(4.0))


def leg(mesh, skeleton, side):
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(Vector(c), side) for c in ((0.19, 0.0, 0.7), (0.21, 0.04, 0.48), (0.22, 0.06, 0.33),
                                               (0.22, 0.03, 0.2), (0.22, 0.0, 0.11))]
    radii = (0.17, 0.155, 0.13, 0.115, 0.105)
    g.loft(mesh, centers, [(r, r, r) for r in radii], 12, COAT, (0.0, 1.0), 1.5)
    mesh.bind(start, skeleton.segments(["hips", f"thigh{s}", f"shin{s}"]))
    begin = len(mesh.co)
    first = len(mesh.faces)
    foot = [flip(Vector(c), side) for c in ((0.22, -0.05, 0.11), (0.22, 0.07, 0.065), (0.23, 0.19, 0.035),
                                            (0.24, 0.27, 0.022))]
    g.loft(mesh, foot, [(0.085, 0.05, 0.045), (0.105, 0.045, 0.04), (0.125, 0.028, 0.025), (0.14, 0.014, 0.014)],
           10, SKIN, caps=(True, False))
    for k in range(3):
        base = foot[-1] + flip(Vector((0.08 * (k - 1), -0.01, 0.0)), side)
        tip = base + flip(Vector((0.05 * (k - 1), 0.07, -0.012)), side)
        g.spike(mesh, base, tip - base, (tip - base).length, 0.025, SKIN, (0.3, 0.3), (0.4, 0.5), sides=4,
                thickness=0.5)
    for index in range(begin, len(mesh.co)):
        mesh.weights[index] = {f"foot{s}": 1.0} if mesh.co[index].y > 0.02 else {f"foot{s}": 0.5, f"shin{s}": 0.5}
    mesh.remap(first, skin_uv(4.0))
