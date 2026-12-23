"""The striga's kerchief: bleached linen folded into a soft peak over the head (the pale
triangle that reads at 30 m), its front edge rolled round the face, tied under the chin in a
knot with two short ends, then falling over the shoulders and the hump in a short drape. Its
back point hangs between the shoulder blades and swings (the scarf bones).

The hood is a grid of rows down the head axis; each row runs round the head from one edge of
the face opening to the other, so the opening is a smooth oval and the rolled edge follows
the grid's first and last columns. Folds sweep from the knot up and back round the head and
deepen towards the shoulders; none reach the point.
"""

import math
import random

from mathutils import Vector

from . import geometry as g
from .striga_head import face_radius, head_frame
from .striga_model import FACE_LOW, HEAD_FRONT, HEAD_UP, KERCHIEF, SLEEVE, SLEEVE_SECTIONS, TORSO, TORSO_SECTIONS
from .striga_sheet import grid_normals, push_out, ring_point, sheet

X = Vector((1.0, 0.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))
PEAK = 0.44
BRIM = 0.075
CHIN = FACE_LOW - 0.005
HOOD_ROWS = 18
DRAPE_ROWS = 8
COLUMNS = 32
# The face opening: its half width in degrees at the widest, its middle and half height.
OPEN = 70.0
OPEN_MID = -0.045
OPEN_HALF = 0.128
# How far the linen stands off the face along the opening.
HUG = 0.011
# Clearance of the drape over the blouse (outside the vest) and over the sleeves.
OVER_BODY = 0.06
OVER_SLEEVE = 0.06


def opening(height):
    """Half width in degrees of the face opening at a height (0 where the linen is closed)."""
    q = (height - OPEN_MID) / OPEN_HALF
    return OPEN * math.sqrt(max(0.0, 1.0 - q * q))


def hood_radius(height, azimuth):
    """The hood away from the face: a dome that draws in a little below the point, as linen
    pulled up into a fold, and bunches out over the ears and the jaw."""
    if height >= BRIM:
        t = (height - BRIM) / (PEAK - BRIM)
        radius = 0.148 * (1.0 - t) ** 0.7 * (1.0 - 0.1 * math.sin(math.pi * t))
    else:
        radius = 0.148 + 0.03 * ((BRIM - height) / (BRIM - CHIN)) ** 1.5
    bunch = max(0.0, min(1.0, (BRIM + 0.05 - height) / 0.15))
    return max(0.004, radius * (1.0 + 0.07 * math.sin(math.radians(azimuth)) ** 2 * bunch))


def hug(height, azimuth):
    """How closely the linen follows the face (1 at the rolled edge)."""
    edge = opening(height)
    side = abs(azimuth)
    if edge > 0.0:
        return 1.0 if side <= edge else math.exp(-((side - edge) / 32.0) ** 2)
    above = max(0.0, height - (OPEN_MID + OPEN_HALF))
    below = max(0.0, OPEN_MID - OPEN_HALF - height)
    return math.exp(-(side / 32.0) ** 2 - (above / 0.05) ** 2 - (below / 0.04) ** 2)


def hood_weights(height, azimuth):
    """The hood moves with the head; its lowest rows share in the neck, and at the back in
    the chest, so the hump never pushes through when she lunges."""
    low = max(0.0, min(1.0, (-0.05 - height) / 0.13))
    neck = 0.25 * low
    chest = 0.45 * low * max(0.0, -math.cos(math.radians(azimuth)))
    return {"head": 1.0 - neck - chest, "neck": neck, "chest": chest} if low > 0.0 else {"head": 1.0}


def make_folds(rng):
    """Fold ridges: (azimuth at the chin, degrees turned per metre up, width, depth)."""
    folds = []
    for side in (1.0, -1.0):
        for base, turn in ((85.0, 260.0), (110.0, 300.0), (135.0, 190.0), (160.0, 80.0)):
            folds.append(((base + rng.uniform(-8.0, 8.0)) * side, (turn + rng.uniform(-40.0, 40.0)) * side,
                          rng.uniform(9.0, 14.0), rng.uniform(0.007, 0.013)))
    folds.append((180.0, rng.uniform(-30.0, 30.0), 12.0, 0.012))
    return folds


def fold(folds, height, azimuth):
    grow = max(0.0, min(1.0, (0.34 - height) / 0.3))
    total = 0.0
    for base, turn, width, depth in folds:
        line = base + turn * (height - CHIN)
        off = (azimuth - line + 180.0) % 360.0 - 180.0
        total += depth * math.exp(-(off / width) ** 2)
    return total * grow


def hood_point(folds, height, azimuth):
    w = hug(height, azimuth)
    loose = hood_radius(height, azimuth) + fold(folds, height, azimuth)
    radius = loose * (1.0 - w) + (face_radius(height, azimuth) + HUG) * w
    point, out = head_frame(height, azimuth, radius)
    rise = max(0.0, (height - BRIM) / (PEAK - BRIM)) ** 2
    point = point - HEAD_FRONT * (0.035 * rise) + X * (0.012 * rise)
    if height < -0.08:
        point = push_out(point, TORSO, TORSO_SECTIONS, OVER_BODY)
    return point, out


def hem_point(azimuth, folds):
    """The drape's hem at an azimuth round the body: on the chest just under the knot with a
    small point at the front, over the tops of the arms at the sides and down the hump at
    the back, waving with the folds."""
    a = math.radians(azimuth)
    ring = 4.4 + 0.6 * max(0.0, math.cos(a)) - 0.5 * max(0.0, -math.cos(a))
    grow = 0.05 + 0.06 * math.sin(a) ** 2 + fold(folds, CHIN, azimuth) * 1.5
    degrees = 270.0 + azimuth
    low = int(ring)
    first, out = ring_point(TORSO, TORSO_SECTIONS, low, degrees, grow)
    second, _ = ring_point(TORSO, TORSO_SECTIONS, low + 1, degrees, grow)
    point = first.lerp(second, ring - low)
    drop = 0.025 * max(0.0, math.cos(a)) ** 8 + 0.012 * math.sin(a * 7.0 + 1.3)
    return point - Z * drop, out


def clear_of_body(point):
    point = push_out(point, TORSO, TORSO_SECTIONS, OVER_BODY)
    for side in (1.0, -1.0):
        point = push_out(point, [Vector((c.x * side, c.y, c.z)) for c in SLEEVE], SLEEVE_SECTIONS, OVER_SLEEVE)
    return point


def build(mesh, skeleton, seed=23):
    rng = random.Random(seed)
    folds = make_folds(rng)
    heights = [PEAK - (PEAK - CHIN) * (k / (HOOD_ROWS - 1)) ** 0.8 for k in range(HOOD_ROWS)]
    grid = []
    uvs = []
    for height in heights:
        edge = opening(height)
        row = []
        uv_row = []
        for j in range(COLUMNS + 1):
            azimuth = edge + (360.0 - 2.0 * edge) * j / COLUMNS
            azimuth = azimuth - 360.0 if azimuth > 180.0 else azimuth
            point, out = hood_point(folds, height, azimuth)
            row.append(mesh.vert(point, hood_weights(height, azimuth), out))
            uv_row.append((2.0 * j / COLUMNS, (PEAK - height) * 1.6))
        grid.append(row)
        uvs.append(uv_row)
    drape(mesh, skeleton, grid, uvs, folds)
    sheet(mesh, grid, uvs, KERCHIEF)
    grid_normals(mesh, grid)
    rolled_edge(mesh, grid, heights)
    knot(mesh, rng)
    tail(mesh, skeleton)


def drape(mesh, skeleton, grid, uvs, folds):
    """Rows from the chin ring down to the hem, pushed clear of the body and the sleeves and
    relaxed a few times, so the linen falls smoothly over the shoulders and the hump. Under
    the chin the linen moves with the head, over the hump with the trunk like the vest, and
    towards its hem over the shoulders with the arms like the sleeves."""
    chin = [mesh.co[v] for v in grid[-1][:-1]]
    places = []
    outs = []
    for d in range(1, DRAPE_ROWS + 1):
        s = d / DRAPE_ROWS
        row = []
        for j, top in enumerate(chin):
            hem, out = hem_point((360.0 * j / COLUMNS + 180.0) % 360.0 - 180.0, folds)
            bow = top.lerp(hem, 0.5) + out * 0.02
            row.append(clear_of_body(top * (1.0 - s) ** 2 + bow * (2.0 * s * (1.0 - s)) + hem * s * s))
            if d == 1:
                outs.append(out)
        places.append(row)
    for _ in range(8):
        places = relax(chin, places)
    v_top = uvs[-1][0][1]
    trunk = skeleton.segments(["spine", "chest", "neck", "shoulder_r", "shoulder_l"])
    arms = skeleton.segments(["chest", "shoulder_r", "shoulder_l", "upper_arm_r", "upper_arm_l"])
    for d, row in enumerate(places, 1):
        s = d / DRAPE_ROWS
        verts = []
        for j, (point, out) in enumerate(zip(row, outs)):
            a = math.radians(360.0 * j / COLUMNS)
            hood = (1.0 - s) ** 2 * math.sqrt(max(0.0, math.cos(a)))
            arm = math.sin(a) ** 2 * s
            body = {}
            for bones, share in ((trunk, 1.0 - arm), (arms, arm)):
                for bone, weight in g.weights_at(point, bones, 3.0 if bones is trunk else 4.0).items():
                    body[bone] = body.get(bone, 0.0) + weight * share
            weights = {bone: share * hood for bone, share in hood_weights(CHIN, 0.0).items()}
            for bone, share in body.items():
                weights[bone] = weights.get(bone, 0.0) + share * (1.0 - hood)
            verts.append(mesh.vert(point, weights, (out + Z * 0.3).normalized()))
        grid.append(verts + verts[:1])
        uvs.append([(2.0 * j / COLUMNS, v_top + s * 0.45) for j in range(COLUMNS + 1)])


def relax(chin, places):
    """One smoothing step of the drape rows (closed round the body, the chin row held), then
    clear of the body again."""
    count = len(chin)
    rows = [chin] + places
    relaxed = []
    for d in range(1, len(rows)):
        row = []
        for j in range(count):
            here = rows[d][j]
            sides = rows[d][j - 1] + rows[d][(j + 1) % count]
            if d < len(rows) - 1:
                point = here * 0.2 + sides * 0.2 + (rows[d - 1][j] + rows[d + 1][j]) * 0.2
            else:
                point = here * 0.4 + sides * 0.3
            row.append(clear_of_body(point))
        relaxed.append(row)
    return relaxed


def rolled_edge(mesh, grid, heights):
    """The front edge of the linen rolled into a soft tube round the face, from under the
    chin up one cheek, over the brow and down the other."""
    rows = [k for k, h in enumerate(heights) if opening(h) > 0.0]
    first, last = rows[0], rows[-1]
    path = [grid[last + 1][0]] + [grid[k][0] for k in reversed(rows)] + [grid[first - 1][0]]
    path += [grid[k][-1] for k in rows] + [grid[last + 1][-1]]
    points = [mesh.co[v] + mesh.normals[v] * 0.004 for v in path]
    smooth = [points[0]] + [(points[i - 1] + points[i] * 2.0 + points[i + 1]) / 4.0
                            for i in range(1, len(points) - 1)] + [points[-1]]
    start = len(mesh.co)
    g.loft(mesh, smooth, [(0.009, 0.009, 0.009)] * len(smooth), 6, KERCHIEF, (0.0, 0.5), 3.0)
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {"head": 1.0}


def knot(mesh, rng):
    """A lumpy knot under the chin and its two short ends lying on the chest."""
    centre, out = head_frame(CHIN - 0.012, 0.0, face_radius(CHIN, 0.0) + 0.028)
    weights = {"head": 0.4, "neck": 0.6}
    start = len(mesh.co)
    lump = [centre + X * x for x in (-0.034, -0.016, 0.0, 0.016, 0.034)]
    g.loft(mesh, lump, [(0.01, 0.01, 0.01), (0.019, 0.02, 0.018), (0.016, 0.017, 0.016), (0.02, 0.021, 0.018),
                        (0.01, 0.01, 0.01)], 7, KERCHIEF, (0.0, 0.4), 4.0, caps=(True, True), side=HEAD_UP,
           jitter=lambda i, j: 1.0 + rng.uniform(-0.12, 0.12))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = weights
    for side in (1.0, -1.0):
        top = centre + X * (0.012 * side) - Z * 0.012 + out * 0.008
        points = [top + Vector((0.012 * side * k, 0.012 * k - 0.004 * k * k, -0.045 * k)) for k in range(5)]
        rows = [{"neck": 0.6, "chest": 0.4}, {"neck": 0.4, "chest": 0.6}] + [{"chest": 1.0}] * 3
        g.ribbon(mesh, points, -(X + Vector((0.0, 0.0, 0.25 * side))).normalized(),
                 [0.042, 0.04, 0.036, 0.032, 0.026], KERCHIEF, (0.0, 0.3), (0.0, 0.5), rows,
                 (out + Vector((0.0, 0.0, 0.2))).normalized())


def tail(mesh, skeleton):
    """The kerchief's back point: a triangle folded down its middle, hanging from under the
    drape down the hump."""
    top = skeleton.head("scarf_1")
    mid = skeleton.head("scarf_2")
    end = skeleton.specs["scarf_2"][2]
    normal = Vector((0.0, -1.0, 0.2)).normalized()
    rows = 7
    grid = []
    uvs = []
    for i in range(rows):
        s = 2.0 * i / (rows - 1)
        centre = top.lerp(mid, s) if s <= 1.0 else mid.lerp(end, s - 1.0)
        width = 0.32 * (1.0 - i / (rows - 1)) + 0.012
        raw = {"chest": max(0.0, 1.0 - s * 2.0), "scarf_1": max(0.0, 1.0 - abs(s - 0.75)),
               "scarf_2": max(0.0, min(1.0, s - 0.75))}
        total = sum(raw.values())
        weights = {k: w / total for k, w in raw.items() if w > 0}
        row = [mesh.vert(centre + X * (width * 0.5 * k) + normal * (width * 0.16 * (1 - abs(k))), weights, normal)
               for k in (-1, 0, 1)]
        grid.append(row)
        uvs.append([(0.5 * (k + 1), 0.6 * i / (rows - 1)) for k in (-1, 0, 1)])
    sheet(mesh, grid, uvs, KERCHIEF, flip=True)
    grid_normals(mesh, grid)
