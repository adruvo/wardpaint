"""The striga's mesh, skinned to her rig: a greyed linen blouse over the hunched back with a
dark indigo vest laid over it, full gathered sleeves, long bony hands, thin legs, the pleated
skirts, the apron and the distaff; the face (striga_head) and the kerchief
(striga_kerchief) on top."""

import math
import random

from mathutils import Vector

from . import geometry as g
from . import striga_head, striga_kerchief
from .bubak_model import radial
from .striga_model import (CLOTH, DISTAFF, DISTAFF_ABOVE, DISTAFF_BELOW, FINGER_SPLIT, FINGERS, FLAX, GRIP, HAND_END,
                           INDIGO, LINEN, OVER, RED, SKIN, SKIRT, SKIRT_CHAINS, SLEEVE, SLEEVE_SECTIONS, SOCKET, TORSO,
                           TORSO_SECTIONS, WAIST, WOOD)
from .striga_sheet import grid_normals, ring_point, sheet

X = Vector((1.0, 0.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))
# The vest over it: which torso rings, how far out from the body and the half width of the
# open front in degrees.
VEST = ((1, 0.02, 14.0), (2, 0.024, 15.0), (3, 0.03, 19.0), (4, 0.034, 26.0), (5, 0.03, 40.0))
VEST_COLUMNS = 20


def build(skeleton, armature, seed=17):
    rng = random.Random(seed)
    mesh = g.MeshData()
    torso(mesh, skeleton)
    vest(mesh, skeleton)
    striga_head.head(mesh)
    striga_kerchief.build(mesh, skeleton)
    for side in (1.0, -1.0):
        arm(mesh, skeleton, side)
        hand(mesh, skeleton, side)
        leg(mesh, skeleton, side)
    skirts(mesh)
    apron(mesh)
    distaff(mesh, rng)
    return mesh.build("striga_body", armature)


def suffix(side):
    return "_r" if side > 0 else "_l"


def flip(vector, side):
    return Vector((vector.x * side, vector.y, vector.z))


def torso(mesh, skeleton):
    """The blouse body; only its front shows between the edges of the vest."""
    start = len(mesh.co)
    g.loft(mesh, TORSO, TORSO_SECTIONS, 14, CLOTH, LINEN, 2.0, caps=(True, False))
    mesh.bind(start, skeleton.segments(["hips", "spine", "chest", "neck"]), sharp=3.0)
    sash = WAIST + Vector((0, 0.005, 0.0))
    g.rope_ring(mesh, sash, Z, 0.165, 0.028, CLOTH, RED, {"hips": 1.0}, segments=14, sides=5, squash=(1.0, 0.8))


def vest(mesh, skeleton):
    """A sleeveless indigo vest standing off the blouse, open down the front in a V, flared
    over the hips, its edges piped in folk red."""
    start = len(mesh.co)
    rows = []
    for ring, grow, gap in VEST:
        row = []
        for j in range(VEST_COLUMNS + 1):
            degrees = 270.0 + gap + (360.0 - 2.0 * gap) * j / VEST_COLUMNS
            row.append(ring_point(TORSO, TORSO_SECTIONS, ring, degrees, grow))
        rows.append(row)
    flare = [(point - Z * 0.07 + Vector((out.x, out.y, 0.0)) * 0.035, out) for point, out in rows[0]]
    rows.insert(0, flare)
    grid = []
    uvs = []
    for i, row in enumerate(rows):
        grid.append([mesh.vert(point, None, out) for point, out in row])
        uvs.append([(INDIGO[0] + (INDIGO[1] - INDIGO[0]) * j / VEST_COLUMNS, point.z * 1.5)
                    for j, (point, _) in enumerate(row)])
    sheet(mesh, grid, uvs, CLOTH, flip=True)
    grid_normals(mesh, grid)
    mesh.bind(start, skeleton.segments(["hips", "spine", "chest", "neck", "shoulder_r", "shoulder_l"]), sharp=3.0)
    edge = [grid[i][0] for i in reversed(range(len(grid)))] + grid[0][1:-1] + [grid[i][-1] for i in range(len(grid))]
    begin = len(mesh.co)
    g.loft(mesh, [mesh.co[v] + mesh.normals[v] * 0.004 for v in edge], [(0.008, 0.008, 0.008)] * len(edge), 4,
           CLOTH, RED, 2.0)
    mesh.bind(begin, skeleton.segments(["hips", "spine", "chest", "neck"]), sharp=3.0)


def arm(mesh, skeleton, side):
    """A full linen sleeve, gathered into pleats from the shoulder and at the wrist, where a
    red band ties it and a small frill falls over the back of the hand."""
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(c, side) for c in SLEEVE]
    segments = skeleton.segments(["chest", f"shoulder{s}", f"upper_arm{s}", f"forearm{s}"])
    g.loft(mesh, centers, SLEEVE_SECTIONS, 10, CLOTH, LINEN, 2.0,
           jitter=lambda i, j: 1.0 + (0.09 if j % 2 else -0.04) * (1.0 if 2 <= i < 7 else 0.2))
    mesh.bind(start, segments, sharp=4.0)
    wrist = centers[-1]
    along = (centers[-1] - centers[-2]).normalized()
    begin = len(mesh.co)
    g.loft(mesh, [wrist - along * 0.005, wrist + along * 0.02, wrist + along * 0.035],
           [(0.047, 0.044, 0.044), (0.058, 0.055, 0.055), (0.064, 0.06, 0.06)], 10, CLOTH, LINEN, 2.0,
           jitter=lambda i, j: 1.0 + (0.12 if j % 2 else -0.06) * i)
    for index in range(begin, len(mesh.co)):
        mesh.weights[index] = {f"forearm{s}": 1.0}
    g.rope_ring(mesh, wrist, along, 0.046, 0.011, CLOTH, RED, {f"forearm{s}": 1.0}, segments=10, sides=4)


def hand(mesh, skeleton, side):
    """A bony grey hand: a narrow palm and five long fingers with knuckle knobs and dark nails."""
    s = suffix(side)
    weights = {f"hand{s}": 1.0}
    wrist = skeleton.head(f"hand{s}")
    end = flip(HAND_END, side)
    start = len(mesh.co)
    centers = [wrist + (end - wrist) * t for t in (-0.15, 0.3, 0.75, 1.02)]
    g.loft(mesh, centers, [(0.023, 0.027, 0.027), (0.021, 0.036, 0.036), (0.019, 0.04, 0.038),
                           (0.017, 0.036, 0.032)], 8, SKIN, (0.05, 0.45), 2.0, caps=(False, True),
           side=Vector((0.0, 1.0, 0.0)))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {f"forearm{s}": 0.4, f"hand{s}": 0.6} if index < start + 8 else weights
    for number, (offset, direction, length) in enumerate(FINGERS, 1):
        knuckle = end + flip(offset, side)
        d = flip(direction, side).normalized()
        joint = knuckle + d * length * FINGER_SPLIT
        tip = knuckle + d * length
        a, b = f"finger_{number}a{s}", f"finger_{number}b{s}"
        thick = 0.012 if number > 1 else 0.0135
        rings = [(knuckle - d * 0.012, thick * 1.1, {f"hand{s}": 0.6, a: 0.4}),
                 (knuckle + d * 0.006, thick * 1.45, {a: 1.0}),
                 (knuckle.lerp(joint, 0.5), thick * 0.8, {a: 1.0}),
                 (joint - d * 0.004, thick * 1.25, {a: 0.5, b: 0.5}),
                 (joint.lerp(tip, 0.45), thick * 0.75, {b: 1.0}),
                 (tip - d * 0.012, thick * 0.6, {b: 1.0}),
                 (tip, thick * 0.25, {b: 1.0})]
        begin = len(mesh.co)
        g.loft(mesh, [r[0] for r in rings], [(r[1], r[1], r[1]) for r in rings], 6, SKIN, (0.1, 0.4), 3.0,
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


def pleated(mesh, rows, columns, place, bones, band):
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


def skirts(mesh):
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

    pleated(mesh, 9, 32, long_skirt, ["skirt_{n}_1", "skirt_{n}_2"], RED)
    (o_top_h, o_top_r), (o_hem_h, o_hem_r) = OVER

    def over_skirt(t, azimuth):
        out = radial(azimuth)
        dip = 0.06 * math.cos(math.radians(azimuth * 2.0))
        height = o_top_h + (o_hem_h + dip - o_top_h) * t
        radius = o_top_r + (o_hem_r - o_top_r) * math.sin(t * math.pi / 2) ** 0.8
        return Vector((WAIST.x, WAIST.y, height)) + out * radius, (out * 0.9 + Z * 0.3).normalized()

    pleated(mesh, 6, 28, over_skirt, ["over_{n}"], RED)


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
