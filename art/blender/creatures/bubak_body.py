"""The bubák's mesh: straw bundles, ropes, the rag face and rag strips, skinned to its rig."""

import math
import random

from mathutils import Vector

from . import geometry as g
from .bubak_model import (ARM_RAG, CAPE, CLOTH, EYE_HOLES, EYE_SIZE, EYES, FINGERS, HEAD_FRONT, HEAD_ORIGIN,
                          HEAD_RINGS, HEAD_UP, HAND_END, INDIGO, MASK, NECK, PALE, RAGS, RED, ROPE, SOCKET,
                          rag_flare, SKIRT, STRAW, WAIST, WEATHERED, Straw, radial, rag_points, skirt_points,
                          tangential)

Z = Vector((0.0, 0.0, 1.0))
# The rag covers the face from MASK_AZIMUTH degrees left to right and from MASK_LOW to
# MASK_HIGH metres along the head (rag_mask.py draws its picture over that span).
MASK_AZIMUTH = 110.0
MASK_LOW = -0.27
MASK_HIGH = 0.125


def build(skeleton, armature, seed=7):
    """The body and, as its own object, the rag face (its holes are cut by alpha, so the game
    gives it an overlay that keeps the holes open)."""
    rng = random.Random(seed)
    mesh = g.MeshData()
    face = g.MeshData()
    straw = Straw(mesh, rng)

    def ragged(amount):
        return lambda i, j: 1.0 + rng.uniform(-amount, amount)

    torso(mesh, skeleton, straw, ragged)
    cape(mesh, skeleton, straw, rng, ragged)
    skirt(mesh, skeleton, straw, rng, ragged)
    for side in (1.0, -1.0):
        arm(mesh, skeleton, straw, rng, ragged, side)
        leg(mesh, skeleton, straw, rng, ragged, side)
    head(mesh, face, skeleton, straw, rng, ragged)
    rags(mesh, skeleton, rng)
    return [mesh.build("bubak_body", armature), face.build("bubak_face", armature)]


def suffix(side):
    return "_r" if side > 0 else "_l"


def flip(vector, side):
    return Vector((vector.x * side, vector.y, vector.z))


def torso(mesh, skeleton, straw, ragged):
    start = len(mesh.co)
    centers = [Vector(c) for c in ((0, 0, 0.92), (0, 0.01, 1.05), (0, 0.04, 1.2), (0, 0.1, 1.35),
                                   (0, 0.18, 1.47), (0, 0.26, 1.55), (0, 0.33, 1.62))]
    sections = [(0.2, 0.17, 0.17), (0.21, 0.18, 0.17), (0.2, 0.19, 0.16), (0.21, 0.2, 0.15),
                (0.2, 0.19, 0.14), (0.16, 0.15, 0.12), (0.12, 0.11, 0.1)]
    segments = skeleton.segments(["hips", "spine", "chest", "neck"])
    surface = g.loft(mesh, centers, sections, 14, STRAW, PALE, 2.0, jitter=ragged(0.05))
    mesh.bind(start, segments)
    straw.cover(surface, 90, segments, rings=(0.1, 0.7))
    g.rope_ring(mesh, NECK + Vector((0, 0.01, 0.02)), Vector((0, 0.45, 1.0)), 0.135, 0.022, STRAW, ROPE,
                {"neck": 0.5, "chest": 0.5}, segments=12)
    g.rope_ring(mesh, WAIST, Z, 0.255, 0.04, CLOTH, RED, {"hips": 1.0}, segments=14, sides=5)
    knot = WAIST + radial(60.0) * 0.28
    g.loft(mesh, [knot + Vector((0, 0, 0.04)), knot + radial(60.0) * 0.03, knot + Vector((0, 0, -0.04))],
           [(0.04, 0.03, 0.03), (0.06, 0.04, 0.04), (0.04, 0.03, 0.03)], 6, CLOTH, RED, 1.0, caps=(True, True))
    mesh.bind(start, segments)


def cape(mesh, skeleton, straw, rng, ragged):
    for azimuth in CAPE:
        start = len(mesh.co)
        out = radial(azimuth)
        hump = max(0.0, -out.y)
        top = NECK + out * 0.08 + Vector((0, -0.05 * hump, 0.07 + 0.1 * hump))
        length = rng.uniform(0.5, 0.68) + 0.08 * hump
        reach = rng.uniform(0.26, 0.34)
        centers = [top, top + out * reach * 0.35 + Vector((0, 0, -0.1)), top + out * reach * 0.7 + Vector((0, 0, -0.26)),
                   top + out * reach * 0.9 + Vector((0, 0, -0.42)), top + out * reach + Vector((0, 0, -length))]
        wide = rng.uniform(0.85, 1.15)
        sections = [(0.06, 0.04, 0.03), (0.12 * wide, 0.07, 0.04), (0.17 * wide, 0.08, 0.05),
                    (0.21 * wide, 0.07, 0.04), (0.24 * wide, 0.05, 0.03)]
        sided = "_r" if out.x > 0.2 else "_l" if out.x < -0.2 else ""
        bones = ["chest", "neck"] + ([f"shoulder{sided}", f"upper_arm{sided}"] if sided else [])
        segments = skeleton.segments(bones)
        region = PALE if rng.random() < 0.6 else WEATHERED
        turned = tangential(azimuth + rng.uniform(-12.0, 12.0))
        surface = g.loft(mesh, centers, sections, 8, STRAW, region, 2.2, jitter=ragged(0.18), side=turned)
        mesh.bind(start, segments, sharp=3.0)
        bind_sheaf(mesh, centers, sections, 1, turned, g.weights_at(centers[1], segments, 3.0))
        straw.cover(surface, 42, segments, length=(0.08, 0.2))
        straw.cover(surface, 36, segments, length=(0.15, 0.3), rings=(0.1, 0.95), droop=1.0, out=0.2)
        for _ in range(22):
            point, normal, along = surface.at(len(centers) - 1.1, rng.random())
            straw.stalk(point, (along + out * rng.uniform(0.0, 0.4)).normalized(), rng.uniform(0.1, 0.3),
                        rng.uniform(0.009, 0.014), g.weights_at(point, segments, 3.0), normal)


def bind_sheaf(mesh, centers, sections, ring, side, weights):
    """A rope tied round a sheaf near its top, so cape and skirt read as bundles of straw."""
    half, top, bottom = sections[ring]
    axis = centers[ring + 1] - centers[ring - 1]
    g.rope_ring(mesh, centers[ring], axis, half * 1.04, 0.011, STRAW, ROPE, weights, segments=12, sides=4,
                squash=(1.0, (top + bottom) * 0.5 / half * 1.15), side=side)


def skirt(mesh, skeleton, straw, rng, ragged):
    sheaves = [(f"skirt_{letter}", az * side, suffix(side)) for letter, az in SKIRT for side in (1.0, -1.0)]
    sheaves.append(("skirt_e", 180.0, ""))
    for name, azimuth, sided in sheaves:
        start = len(mesh.co)
        top, middle, hem = skirt_points(azimuth)
        drop = Vector((0, 0, -rng.uniform(-0.06, 0.12)))
        centers = [top, top.lerp(middle, 0.5), middle, middle.lerp(hem, 0.5), hem + drop * 0.5, hem + drop]
        sections = [(0.1, 0.04, 0.04), (0.13, 0.05, 0.05), (0.16, 0.06, 0.05), (0.19, 0.06, 0.05),
                    (0.22, 0.06, 0.05), (0.25, 0.05, 0.04)]
        bones = [f"{name}1{sided}", f"{name}2{sided}"]
        segments = skeleton.segments(bones)
        region = PALE if rng.random() < 0.65 else WEATHERED
        turned = tangential(azimuth + rng.uniform(-10.0, 10.0))
        surface = g.loft(mesh, centers, sections, 8, STRAW, region, 2.0, jitter=ragged(0.16), side=turned)
        mesh.bind(start, segments, sharp=3.0)
        bind_sheaf(mesh, centers, sections, 1, turned, g.weights_at(centers[1], segments, 3.0))
        straw.cover(surface, 30, segments, length=(0.07, 0.15), rings=(0.15, 0.9))
        straw.cover(surface, 40, segments, length=(0.15, 0.32), rings=(0.05, 0.95), droop=1.0, out=0.2)
        for _ in range(36):
            point, normal, along = surface.at(len(centers) - 1.05, rng.random())
            splay = radial(azimuth) * rng.uniform(0.0, 0.5) + tangential(azimuth) * rng.uniform(-0.5, 0.5)
            straw.stalk(point, (along + splay).normalized(), rng.uniform(0.08, 0.2), rng.uniform(0.007, 0.012),
                        g.weights_at(point, segments, 3.0), normal)


def arm(mesh, skeleton, straw, rng, ragged, side):
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(Vector(c), side) for c in ((0.2, 0.22, 1.51), (0.33, 0.22, 1.48), (0.39, 0.23, 1.25),
                                               (0.44, 0.24, 1.02), (0.47, 0.3, 0.85), (0.5, 0.36, 0.68),
                                               (0.51, 0.38, 0.62), (0.52, 0.4, 0.56))]
    radii = (0.11, 0.11, 0.1, 0.085, 0.08, 0.05, 0.07, 0.055)
    bones = ["chest", f"shoulder{s}", f"upper_arm{s}", f"forearm{s}", f"hand{s}"]
    segments = skeleton.segments(bones)
    surface = g.loft(mesh, centers, [(r, r, r) for r in radii], 10, STRAW, PALE, 2.0, jitter=ragged(0.08))
    mesh.bind(start, segments)
    straw.cover(surface, 55, segments, length=(0.05, 0.14), rings=(0.05, 0.85), droop=1.2, out=0.5)
    for ring, radius in ((3, 0.074), (5, 0.047)):
        g.rope_ring(mesh, centers[ring], centers[ring + 1] - centers[ring - 1], radius, 0.016, STRAW, ROPE,
                    g.weights_at(centers[ring], segments), segments=9, sides=4)
    hand_end = flip(HAND_END, side)
    for number, (offset, direction, length) in enumerate(FINGERS, 1):
        begin = len(mesh.co)
        base = hand_end + flip(offset, side)
        d = flip(direction, side).normalized()
        inward = Vector((-side, 0.0, 0.0))
        points = [base - d * 0.04, base + d * length * 0.33, base + d * length * 0.66 + inward * 0.02,
                  base + d * length + inward * 0.05]
        widths = (0.036, 0.028, 0.017, 0.004)
        g.loft(mesh, points, [(w, w, w) for w in widths], 5, STRAW, WEATHERED, 2.5, jitter=ragged(0.15))
        mesh.bind(begin, skeleton.segments([f"hand{s}", f"finger_{number}{s}"]), sharp=5.0)


def leg(mesh, skeleton, straw, rng, ragged, side):
    s = suffix(side)
    start = len(mesh.co)
    centers = [flip(Vector(c), side) for c in ((0.15, 0, 1.0), (0.16, 0.03, 0.76), (0.17, 0.06, 0.53),
                                               (0.175, 0.03, 0.31), (0.18, 0.0, 0.12), (0.18, 0.0, 0.07))]
    radii = (0.11, 0.1, 0.075, 0.07, 0.05, 0.055)
    segments = skeleton.segments(["hips", f"thigh{s}", f"shin{s}", f"foot{s}"])
    surface = g.loft(mesh, centers, [(r, r, r) for r in radii], 9, STRAW, WEATHERED, 2.0, jitter=ragged(0.08))
    mesh.bind(start, segments)
    straw.cover(surface, 34, segments, length=(0.05, 0.12), rings=(0.3, 0.9), droop=1.2)
    for ring, radius in ((2, 0.08), (4, 0.055)):
        g.rope_ring(mesh, centers[ring], centers[ring + 1] - centers[ring - 1], radius, 0.016, STRAW, ROPE,
                    g.weights_at(centers[ring], segments), segments=9, sides=4)
    begin = len(mesh.co)
    foot = [flip(Vector(c), side) for c in ((0.18, -0.04, 0.08), (0.18, 0.07, 0.055), (0.18, 0.18, 0.04),
                                            (0.18, 0.25, 0.035))]
    feet = skeleton.segments([f"shin{s}", f"foot{s}"])
    surface = g.loft(mesh, foot, [(0.055, 0.05, 0.035), (0.065, 0.045, 0.04), (0.07, 0.035, 0.03),
                                  (0.08, 0.02, 0.02)], 8, STRAW, WEATHERED, 2.0, caps=(True, False))
    mesh.bind(begin, feet)
    for _ in range(10):
        point, normal, along = surface.at(2.9, rng.random())
        splay = Vector((rng.uniform(-0.5, 0.5), 0.0, -0.15))
        straw.stalk(point, (along + splay).normalized(), rng.uniform(0.07, 0.14), 0.009, {f"foot{s}": 1.0}, normal)


def head_point(height, azimuth, extra=0.0):
    """A point on the head bundle at a height along the head axis and an azimuth around it."""
    radius = head_radius(height)
    a = math.radians(azimuth)
    depth = 0.92 if math.cos(a) > 0 else 1.0
    out = HEAD_FRONT * math.cos(a) * depth + Vector((1.0, 0.0, 0.0)) * math.sin(a) * 0.95
    return HEAD_ORIGIN + HEAD_UP * height + out * (radius + extra), out.normalized()


def head_radius(height):
    rings = HEAD_RINGS
    if height <= rings[0][0]:
        return rings[0][1]
    for (h0, r0), (h1, r1) in zip(rings, rings[1:]):
        if h0 <= height <= h1:
            return r0 + (r1 - r0) * (height - h0) / (h1 - h0)
    return rings[-1][1]


def head(mesh, face, skeleton, straw, rng, ragged):
    start = len(mesh.co)
    centers = [HEAD_ORIGIN + HEAD_UP * h for h, _ in HEAD_RINGS]
    sections = [(r * 0.95, r, r * 0.92) for _, r in HEAD_RINGS]
    segments = skeleton.segments(["neck", "head"])
    surface = g.loft(mesh, centers, sections, 14, STRAW, PALE, 2.0, caps=(False, True), jitter=ragged(0.05))
    mesh.bind(start, segments)
    hollow_face(mesh, start)
    for _ in range(46):
        point, normal, along = surface.at(rng.uniform(1.0, 6.0), rng.uniform(0.3, 0.7) if rng.random() < 0.6 else rng.random())
        if normal.dot(HEAD_FRONT) > 0.2:
            continue
        straw.stalk(point, (normal * 0.7 - HEAD_UP * 0.6).normalized(), rng.uniform(0.08, 0.2), 0.007, {"head": 1.0}, normal)
    crown = HEAD_ORIGIN + HEAD_UP * 0.2
    for _ in range(140):
        angle = rng.uniform(0.0, 2.0 * math.pi)
        out = HEAD_FRONT * math.cos(angle) + Vector((1.0, 0.0, 0.0)) * math.sin(angle)
        rise = rng.uniform(0.6, 2.2)
        direction = (HEAD_UP * rise + out * rng.uniform(0.3, 0.8) - HEAD_FRONT * 0.45).normalized()
        base = crown + out * rng.uniform(0.0, 0.03) - HEAD_UP * rng.uniform(0.0, 0.04)
        straw.stalk(base, direction, rng.uniform(0.14, 0.34), rng.uniform(0.005, 0.009), {"head": 1.0}, out,
                    {"tuft": 0.85, "head": 0.15})
    g.rope_ring(mesh, HEAD_ORIGIN + HEAD_UP * 0.165, HEAD_UP, 0.055, 0.018, STRAW, ROPE, {"head": 1.0}, segments=10)
    mask(face, rng)
    for azimuth, height in EYE_HOLES:
        socket(face, azimuth, height)


def hollow_face(mesh, start):
    """Pushes the front of the head bundle back behind the rag, so the eye sockets have room
    to be deep."""
    for index in range(start, len(mesh.co)):
        offset = mesh.co[index] - HEAD_ORIGIN
        along = offset.dot(HEAD_UP)
        across = offset - HEAD_UP * along
        facing = across.normalized().dot(HEAD_FRONT) if across.length > 1e-6 else 0.0
        if facing > 0.2 and -0.12 < along < 0.12:
            mesh.co[index] = HEAD_ORIGIN + HEAD_UP * along + across * (1.0 - 0.5 * min(1.0, (facing - 0.2) / 0.4))


def mask_uv(azimuth, height):
    """Where a point of the face lies on the rag's picture."""
    return ((azimuth + MASK_AZIMUTH) / (2.0 * MASK_AZIMUTH), (height - MASK_LOW) / (MASK_HIGH - MASK_LOW))


def socket(mesh, azimuth, height):
    """A deep dark cup behind an eye hole of the rag, a little wider than the hole, with a
    faint glint at its bottom (the eyes material: cold, warm during a wind-up). It lies in the
    face mesh and maps to the hole of the picture, so the hit glint (cut by the same alpha)
    never fills the socket."""
    weights = {"head": 1.0}
    hole = mask_uv(azimuth, height)
    _, out = head_point(height, azimuth)
    sides = 12
    rings = []
    for depth, scale in ((-0.004, 1.3), (-0.02, 0.95), (-0.045, 0.55), (-0.06, 0.2)):
        ring = []
        for k in range(sides):
            a = 2.0 * math.pi * k / sides
            point, _ = head_point(height + math.sin(a) * EYE_SIZE[1] * scale, azimuth + math.cos(a) * EYE_SIZE[0] * scale,
                                  0.02 + depth)
            ring.append(mesh.vert(point, weights, out))
        rings.append(ring)
    for upper, lower in zip(rings, rings[1:]):
        for k in range(sides):
            n = (k + 1) % sides
            mesh.face((upper[k], upper[n], lower[n], lower[k]), (hole,) * 4, SOCKET)
    bottom, _ = head_point(height, azimuth, -0.042)
    middle = mesh.vert(bottom, weights, out)
    for k in range(sides):
        mesh.face((rings[-1][k], rings[-1][(k + 1) % sides], middle), (hole,) * 3, SOCKET)
    glint, _ = head_point(height - 0.006, azimuth, -0.03)
    side, up = g.frame(out)
    tips = [mesh.vert(glint + axis * 0.008, weights, out) for axis in (side, up, -side, -up)]
    front = mesh.vert(glint + out * 0.005, weights, out)
    for k in range(4):
        a, b = tips[k], tips[(k + 1) % 4]
        if (mesh.co[b] - mesh.co[a]).cross(mesh.co[front] - mesh.co[a]).dot(out) < 0:
            a, b = b, a
        mesh.face((a, b, front), (hole,) * 3, EYES)


def mask(mesh, rng):
    """The sackcloth rag over the face, one picture over the whole grid (rag_mask.py cuts the
    eye holes and draws the stitches), with a ragged veil hanging below the chin."""
    columns, rows = 30, 20
    grid = []
    for k in range(rows + 1):
        height = MASK_LOW + (MASK_HIGH - MASK_LOW) * k / rows
        row = []
        for i in range(columns + 1):
            azimuth = -MASK_AZIMUTH + 2.0 * MASK_AZIMUTH * i / columns
            shell = max(height, -0.12)
            point, out = head_point(shell, azimuth, 0.02 + 0.004 * rng.random())
            if height < -0.12:
                point += HEAD_UP * (height + 0.12) + out * (-0.12 - height) * 0.25
            weights = {"head": 1.0} if height > -0.16 else {"head": 0.6, "neck": 0.4}
            row.append(mesh.vert(point, weights, out))
        grid.append(row)
    cut = [rng.randint(0, 6) if rng.random() < 0.7 else rng.randint(0, 2) for _ in range(columns)]
    for k in range(rows):
        for i in range(columns):
            azimuth = -MASK_AZIMUTH + 2.0 * MASK_AZIMUTH * (i + 0.5) / columns
            if k < cut[i] and not (abs(azimuth) < 25 and k >= 3):
                continue
            u0, u1 = i / columns, (i + 1) / columns
            v0, v1 = k / rows, (k + 1) / rows
            mesh.face((grid[k][i], grid[k + 1][i], grid[k + 1][i + 1], grid[k][i + 1]),
                      ((u0, v0), (u0, v1), (u1, v1), (u1, v0)), MASK)


def strip_weights(parent, bones, rows):
    chain = [parent] + bones
    result = []
    for i in range(rows):
        s = 3.0 * i / (rows - 1)
        raw = {name: max(0.0, 1.0 - abs(s - (j - 0.5))) for j, name in enumerate(chain)}
        total = sum(raw.values())
        result.append({name: w / total for name, w in raw.items() if w > 0})
    return result


def rags(mesh, skeleton, rng):
    rows = 8
    for name, parent, azimuth, height, radius, length, width, cloth in RAGS:
        joints = rag_points(azimuth, height, radius, length, rag_flare(parent))
        points = [sample_chain(joints, 3.0 * i / (rows - 1)) for i in range(rows)]
        widths = [width * (1.0 - 0.25 * i / rows) * rng.uniform(0.85, 1.1) for i in range(rows)]
        bones = [f"{name}_{k}" for k in (1, 2, 3)]
        g.ribbon(mesh, points, tangential(azimuth), widths, CLOTH, cloth, (0.0, length * 2.0),
                 strip_weights(parent, bones, rows), radial(azimuth))
    name, parent, top, length, width = ARM_RAG
    joints = [top + Vector((0.02 * (k > 0), 0, -length * k / 3)) for k in range(4)]
    points = [sample_chain(joints, 3.0 * i / (rows - 1)) for i in range(rows)]
    bones = [f"{name}_{k}" for k in (1, 2, 3)]
    g.ribbon(mesh, points, Vector((0, 1, 0)), [width] * rows, CLOTH, INDIGO, (0.0, 1.0),
             strip_weights(parent, bones, rows), Vector((1, 0, 0)))
    knot = top + Vector((-0.02, 0, 0.0))
    g.rope_ring(mesh, knot, Vector((0.05, 0.3, -1.0)), 0.07, 0.02, CLOTH, INDIGO, {parent: 1.0}, segments=9, sides=4)


def sample_chain(joints, s):
    k = min(2, int(s))
    return joints[k].lerp(joints[k + 1], s - k)
