"""The mora's mesh: a gaunt woman's torso (pelvis, a sunken waist, a ribcage with the ribs,
spine and shoulder blades standing out), a thin neck, a skull hanging face down with dark
eye sockets, two small cold eye points and a thin mouth, human arms and legs a little too
long with knobbed elbows and knees, flat hands with long fingers and knuckles, flat feet;
and, as its own object (its strands are cut by alpha), the hair: clumps of thin tapered
strips along every hair chain."""

import math
import random

from mathutils import Vector

from . import geometry as g
from .mora_model import (EYES, FINGERS, HAIR, HOLLOW_U, JOINTS, SKIN, SKIN_U, F, U, X, flip, hair_strands,
                         head_point, limb_parts, LIMBS)

TORSO = (  # y, centre height, half width, top (back), bottom (belly)
    (-0.45, 0.400, 0.05, 0.035, 0.035), (-0.41, 0.398, 0.125, 0.06, 0.07), (-0.33, 0.393, 0.155, 0.07, 0.085),
    (-0.24, 0.388, 0.15, 0.065, 0.075), (-0.15, 0.383, 0.11, 0.05, 0.06), (-0.05, 0.377, 0.12, 0.055, 0.075),
    (0.05, 0.371, 0.14, 0.062, 0.1), (0.14, 0.366, 0.15, 0.065, 0.105), (0.22, 0.361, 0.165, 0.062, 0.09),
    (0.29, 0.357, 0.15, 0.05, 0.07), (0.33, 0.355, 0.075, 0.04, 0.05),
)
NECK = ((0.25, 0.375, 0.05), (0.32, 0.37, 0.037), (0.38, 0.35, 0.032), (0.42, 0.335, 0.036))
# Levels of the skull up its own U axis: (u, f of the centre, half width, back, front).
SKULL = (
    (-0.118, 0.115, 0.022, 0.02, 0.012), (-0.105, 0.108, 0.036, 0.04, 0.024), (-0.082, 0.1, 0.046, 0.062, 0.034),
    (-0.055, 0.1, 0.052, 0.078, 0.042), (-0.028, 0.095, 0.062, 0.09, 0.047), (0.0, 0.092, 0.068, 0.1, 0.044),
    (0.022, 0.09, 0.07, 0.105, 0.04), (0.045, 0.09, 0.071, 0.108, 0.05), (0.075, 0.088, 0.068, 0.105, 0.05),
    (0.105, 0.085, 0.058, 0.09, 0.044), (0.13, 0.08, 0.036, 0.058, 0.028), (0.142, 0.078, 0.01, 0.014, 0.008),
)
EYE_LEVEL = 6
MOUTH_LEVEL = 2
# Limb rings: (share along the upper bone 0..1 or the lower 1..2, radius) per kind.
LIMB_RINGS = {
    "front": ((-0.08, 0.046), (0.1, 0.042), (0.35, 0.031), (0.6, 0.033), (0.82, 0.026), (0.95, 0.033),
              (1.05, 0.03), (1.2, 0.031), (1.45, 0.026), (1.75, 0.019), (1.9, 0.016), (2.0, 0.019)),
    "hind": ((-0.08, 0.064), (0.15, 0.058), (0.45, 0.048), (0.78, 0.036), (0.93, 0.044), (1.06, 0.038),
             (1.22, 0.04), (1.45, 0.033), (1.75, 0.023), (1.9, 0.019), (2.0, 0.024)),
}


def build(skeleton, armature, seed=17):
    rng = random.Random(seed)
    mesh = g.MeshData()
    hair = g.MeshData()
    torso(mesh, skeleton)
    skull(mesh)
    for limb in LIMBS:
        arm(mesh, skeleton, limb)
    scalp(hair)
    locks(hair, rng)
    return [mesh.build("mora_body", armature), hair.build("mora_hair", armature)]


def hollow(mesh, centre, normal, radius, squash, bone, depth, reference=X):
    """A dark disc laid on the skin and dished in the middle: an eye socket or the mouth."""
    across, up = g.frame(normal, reference)
    middle = mesh.vert(centre - normal * depth, {bone: 1.0}, normal)
    ring = [mesh.vert(centre + (across * math.cos(a) * radius + up * math.sin(a) * radius * squash), {bone: 1.0},
                      normal) for a in (2 * math.pi * k / 12 for k in range(12))]
    u = (HOLLOW_U[0] + HOLLOW_U[1]) / 2
    for k in range(12):
        mesh.face((ring[(k + 1) % 12], ring[k], middle), ((u, 0.3), (u + 0.02, 0.3), (u, 0.5)), SKIN)


def bump(mesh, surface, ring, angle, length, width, bones, skeleton, lean=None, thickness=0.6, sides=5):
    """A bone standing out under the skin: a low blunt pyramid on the surface."""
    point, normal, _ = surface.at(ring, angle)
    direction = normal + (lean if lean is not None else Vector())
    weights = g.weights_at(point, skeleton.segments(bones))
    g.spike(mesh, point - normal * 0.006, direction, length, width, SKIN, (0.3, 0.2), (0.31, 0.25), sides=sides,
            thickness=thickness, weights=weights, normal=normal)


def torso(mesh, skeleton):
    start = len(mesh.co)
    centers = [Vector((0.0, y, z)) for y, z, *_ in TORSO]
    surface = g.loft(mesh, centers, [row[2:] for row in TORSO], 18, SKIN, SKIN_U, 2.0, caps=(True, True))
    mesh.bind(start, skeleton.segments(["hips", "chest", "neck"]), sharp=3.0)
    # The spine: a row of knuckles down the middle of the back.
    for k in range(14):
        bump(mesh, surface, 1.2 + k * 0.62, 0.25, 0.014, 0.016, ["hips", "chest"], skeleton, thickness=0.8)
    for side in (1.0, -1.0):
        def angle(a):
            return a if side > 0 else 0.5 - a
        # Shoulder blades: flat wedges standing up off the upper back.
        for ring, a, size in ((8.2, 0.16, 0.05), (8.6, 0.13, 0.045), (7.8, 0.18, 0.04)):
            bump(mesh, surface, ring, angle(a), 0.022, size, ["chest"], skeleton,
                 lean=Vector((0.25 * side, -0.5, 0.0)), thickness=0.3)
        # The crests of the pelvis and the hip bones.
        bump(mesh, surface, 2.6, angle(0.12), 0.02, 0.04, ["hips"], skeleton, lean=Vector((0.0, 0.3, 0.0)),
             thickness=0.35)
        bump(mesh, surface, 1.9, angle(0.04), 0.022, 0.035, ["hips"], skeleton)
    ribs(mesh, skeleton, surface)
    neck_start = len(mesh.co)
    g.loft(mesh, [Vector((0.0, y, z)) for y, z, _ in NECK], [(r, r * 1.05, r * 0.9) for *_, r in NECK], 10, SKIN,
           SKIN_U)
    mesh.bind(neck_start, skeleton.segments(["chest", "neck", "head"]), sharp=4.0)
    for side in (1.0, -1.0):
        # The tendons of the neck.
        tendon = [Vector((0.022 * side, 0.27, 0.34)), Vector((0.02 * side, 0.35, 0.335)),
                  Vector((0.026 * side, 0.42, 0.31))]
        tendon_start = len(mesh.co)
        g.loft(mesh, tendon, [(0.008, 0.008, 0.006)] * 3, 5, SKIN, SKIN_U)
        mesh.bind(tendon_start, skeleton.segments(["chest", "neck", "head"]), sharp=4.0)


def ribs(mesh, skeleton, surface):
    """Ribs standing out of the flanks: thin arcs round the ribcage from the spine down the
    side, sloping back as they go down."""
    for k in range(7):
        ring = 4.9 + k * 0.48
        for side in (1.0, -1.0):
            centers = []
            for j in range(8):
                a = 0.22 - 0.045 * j
                point, normal, _ = surface.at(ring - 0.09 * j, a if side > 0 else 0.5 - a)
                centers.append(point + normal * 0.003)
            start = len(mesh.co)
            g.loft(mesh, centers, [(0.008, 0.006, 0.003)] * len(centers), 5, SKIN, SKIN_U)
            mesh.bind(start, skeleton.segments(["chest"]), sharp=3.0)


def skull(mesh):
    """The skull hanging face down, lofted up its own axis; its front is the face."""
    start = len(mesh.co)
    centers = [head_point(0.0, f, u) for u, f, *_ in SKULL]
    surface = g.loft(mesh, centers, [row[2:] for row in SKULL], 16, SKIN, SKIN_U, 3.0, caps=(True, True))
    for index in range(start, len(mesh.co)):
        co = mesh.co[index] - head_point(0.0, 0.0, 0.0)
        u, f = co.dot(U), co.dot(F)
        if u < -0.062 and f > 0.07:
            mesh.weights[index] = {"jaw": 1.0}
        elif u < -0.05 and f < 0.07:
            mesh.weights[index] = {"head": 0.6, "neck": 0.4}
        else:
            mesh.weights[index] = {"head": 1.0}
    # The front of a ring is its angle 0.75 (the ring's up is the back of the skull).
    for side in (1.0, -1.0):
        point, normal, _ = surface.at(EYE_LEVEL, 0.75 + 0.075 * side)
        look = (normal + F * 1.2).normalized()
        hollow(mesh, point + normal * 0.004, look, 0.019, 0.62, "head", 0.012, U)
        eye_point(mesh, point - normal * 0.002 + look * 0.002, look)
        cheek, cheek_normal, _ = surface.at(EYE_LEVEL - 2.2, 0.75 + 0.11 * side)
        g.spike(mesh, cheek - cheek_normal * 0.004, cheek_normal + U * 0.4, 0.008, 0.02, SKIN, (0.4, 0.6),
                (0.41, 0.62), sides=4, thickness=0.4, weights={"head": 1.0}, normal=cheek_normal)
    mouth, mouth_normal, _ = surface.at(MOUTH_LEVEL + 0.35, 0.75)
    hollow(mesh, mouth + mouth_normal * 0.004, (mouth_normal + F).normalized(), 0.022, 0.16, "jaw", 0.004, U)
    nose, nose_normal, _ = surface.at(EYE_LEVEL - 2.0, 0.75)
    g.spike(mesh, nose - nose_normal * 0.004, nose_normal + U * 0.8, 0.008, 0.009, SKIN, (0.4, 0.6), (0.41, 0.62),
            sides=4, thickness=0.8, weights={"head": 1.0}, normal=nose_normal)


def eye_point(mesh, centre, look):
    across, up = g.frame(look, X)
    middle = mesh.vert(centre + look * 0.001, {"head": 1.0}, look)
    ring = [mesh.vert(centre + across * math.cos(a) * 0.0042 + up * math.sin(a) * 0.0032, {"head": 1.0}, look)
            for a in (2 * math.pi * k / 8 for k in range(8))]
    for k in range(8):
        mesh.face((ring[(k + 1) % 8], ring[k], middle), ((0, 0), (1, 0), (0.5, 1)), EYES)


def limb_point(shoulder, elbow, wrist, share):
    if share <= 1.0:
        return shoulder.lerp(elbow, share)
    return elbow.lerp(wrist, share - 1.0)


def arm(mesh, skeleton, limb):
    kind, s, sign = limb_parts(limb)
    shoulder, elbow, wrist, knuckles, parent = JOINTS[kind]
    shoulder, elbow, wrist, knuckles = (flip(p, sign) for p in (shoulder, elbow, wrist, knuckles))
    start = len(mesh.co)
    rings = LIMB_RINGS[kind]
    centers = [limb_point(shoulder, elbow, wrist, share) for share, _ in rings]
    g.loft(mesh, centers, [(r, r, r * 0.92) for _, r in rings], 10, SKIN, SKIN_U, 2.0, caps=(False, False))
    mesh.bind(start, [(parent, skeleton.head(parent), shoulder)]
              + skeleton.segments([f"{kind}_upper{s}", f"{kind}_lower{s}"]), sharp=5.0)
    # The point of the elbow or the kneecap.
    outward = (elbow - shoulder).normalized() - (wrist - elbow).normalized()
    g.spike(mesh, elbow + outward.normalized() * 0.016, outward, 0.022, 0.026, SKIN, (0.3, 0.2), (0.31, 0.25),
            sides=5, thickness=0.8, weights={f"{kind}_upper{s}": 0.5, f"{kind}_lower{s}": 0.5})
    # The knobs of the wrist (or ankle) on both sides, and tendons down the forearm or shin.
    lower_dir = (wrist - elbow).normalized()
    across_limb = lower_dir.cross(Vector((0.0, 0.0, 1.0)))
    across_limb = across_limb.normalized() if across_limb.length > 1e-4 else Vector((1.0, 0.0, 0.0))
    knob_at = wrist - lower_dir * 0.025
    for side_sign in (1.0, -1.0):
        g.spike(mesh, knob_at + across_limb * side_sign * 0.012, across_limb * side_sign, 0.012, 0.012, SKIN,
                (0.3, 0.2), (0.31, 0.25), sides=5, thickness=0.9, weights={f"{kind}_lower{s}": 1.0})
        up_side = lower_dir.cross(across_limb).normalized()
        line = [elbow.lerp(wrist, 0.3) + (up_side * 0.6 + across_limb * side_sign * 0.5) * 0.024,
                elbow.lerp(wrist, 0.65) + (up_side * 0.6 + across_limb * side_sign * 0.5) * 0.02,
                elbow.lerp(wrist, 0.93) + (up_side * 0.6 + across_limb * side_sign * 0.5) * 0.015]
        tendon_start = len(mesh.co)
        g.loft(mesh, line, [(0.004, 0.004, 0.003)] * 3, 4, SKIN, SKIN_U)
        mesh.bind(tendon_start, skeleton.segments([f"{kind}_lower{s}"]), sharp=6.0)
    hand_start = len(mesh.co)
    flat = knuckles - wrist
    across = Vector((-flat.y, flat.x, 0.0)).normalized()
    wide = 0.036 if kind == "front" else 0.032
    g.loft(mesh, [wrist - flat * 0.25, wrist + flat * 0.2, wrist + flat * 0.65, knuckles + flat * 0.06],
           [(0.022, 0.016, 0.012), (wide * 0.85, 0.014, 0.008), (wide, 0.012, 0.007), (wide * 0.9, 0.009, 0.006)],
           8, SKIN, SKIN_U, 2.0, caps=(False, True), side=across)
    mesh.bind(hand_start, skeleton.segments([f"{kind}_lower{s}", f"{kind}_hand{s}"]), sharp=6.0)
    for index in range(1, len(FINGERS[kind])):
        root = skeleton.head(f"{kind}_finger_{index + 1}{s}")
        tendon = [wrist + flat * 0.1 + Vector((0.0, 0.0, 0.012)), wrist.lerp(root, 0.6) + Vector((0.0, 0.0, 0.009)),
                  root + Vector((0.0, 0.0, 0.007))]
        tendon_start = len(mesh.co)
        g.loft(mesh, tendon, [(0.003, 0.003, 0.002)] * 3, 4, SKIN, SKIN_U)
        mesh.bind(tendon_start, skeleton.segments([f"{kind}_hand{s}"]), sharp=6.0)
        g.spike(mesh, root + Vector((0.0, 0.0, 0.004)), Vector((0.0, 0.0, 1.0)), 0.008, 0.008, SKIN, (0.3, 0.2),
                (0.31, 0.25), sides=5, thickness=0.9, weights={f"{kind}_hand{s}": 1.0})
    for index in range(len(FINGERS[kind])):
        finger(mesh, skeleton, f"{kind}_finger_{index + 1}{s}", f"{kind}_hand{s}", kind)


def finger(mesh, skeleton, bone, hand, kind):
    base = skeleton.head(bone)
    tip = skeleton.specs[bone][2]
    start = len(mesh.co)
    r = 0.0072 if kind == "front" else 0.0078
    points = [base, base.lerp(tip, 0.18), base.lerp(tip, 0.42), base.lerp(tip, 0.5), base.lerp(tip, 0.72),
              base.lerp(tip, 0.78), base.lerp(tip, 0.95), tip]
    sizes = [r * 1.25, r * 1.0, r * 0.82, r * 0.98, r * 0.72, r * 0.84, r * 0.5, r * 0.15]
    g.loft(mesh, points, [(q, q, q * 0.85) for q in sizes], 6, SKIN, SKIN_U, 2.0)
    for index in range(start, len(mesh.co)):
        along = (mesh.co[index] - base).length / max((tip - base).length, 1e-6)
        mesh.weights[index] = {hand: 0.6, bone: 0.4} if along < 0.1 else {bone: 1.0}


def scalp(mesh):
    """Hair laid over the skull: a shell a little outside it, from the crown down to the
    hairline (all round the back and sides, only the top of the forehead in front), twice
    over, its strands running from the crown down."""
    for layer, (grow, add) in enumerate(((1.05, 0.004), (1.12, 0.009))):
        grid = []
        levels = SKULL[3:]
        for u, f, half, back, front in levels:
            row = []
            for j in range(17):
                angle = 2.0 * math.pi * j / 16
                lift = math.sin(angle)
                depth = (back if lift >= 0 else front) * lift
                local = X * (half * grow + add) * math.cos(angle) - F * (abs(depth) * grow + add) * math.copysign(1.0, lift)
                row.append(mesh.vert(head_point(0.0, f, u) + local, {"head": 1.0}))
            grid.append(row)
        crown = mesh.vert(head_point(0.0, levels[-1][1], levels[-1][0] + 0.004 + add), {"head": 1.0})
        count = len(levels)
        for i in range(count - 1):
            for j in range(16):
                angle = 2.0 * math.pi * (j + 0.5) / 16
                facing_front = math.sin(angle) < -0.35
                if facing_front and levels[i][0] < 0.06:
                    continue
                v_low = 0.55 + 0.4 * i / (count - 1)
                v_high = 0.55 + 0.4 * (i + 1) / (count - 1)
                quad = (grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j])
                vs = (v_low, v_low, v_high, v_high)
                mesh.face(quad, tuple((across(mesh.co[k], layer), v) for k, v in zip(quad, vs)), HAIR)
        for j in range(16):
            tri = (grid[-1][j], grid[-1][j + 1], crown)
            mesh.face(tri, tuple((across(mesh.co[k], layer), v) for k, v in zip(tri, (0.95, 0.95, 1.0))), HAIR)


def across(co, layer):
    """Texture u of the scalp shell: straight across the head, so its strands run from the
    crown down every side instead of fanning round it."""
    return 0.5 + (co - head_point(0.0, 0.0, 0.0)).dot(X) * 4.5 + 0.13 * layer


def chain_weights(bones, rows):
    """Weights down a strip from the head over the chain's bones."""
    chain = ["head"] + bones
    count = len(bones)
    result = []
    for i in range(rows):
        s = count * i / (rows - 1)
        raw = {name: max(0.0, 1.0 - abs(s - (j - 0.5))) for j, name in enumerate(chain)}
        total = sum(raw.values())
        result.append({name: w / total for name, w in raw.items() if w > 0})
    return result


def sample(joints, s):
    k = min(len(joints) - 2, int(s))
    return joints[k].lerp(joints[k + 1], s - k)


def locks(mesh, rng):
    """Every hair chain carries a clump of thin tapered strips that fan apart a little
    towards the ends, so the hair reads as wet locks of loose strands rather than sheets."""
    for name, joints in hair_strands():
        bones = [f"{name}_{k}" for k in range(1, len(joints))]
        rows = 3 * len(bones) + 1
        weights = chain_weights(bones, rows)
        veil = name.startswith("veil")
        for strip in range(7 if veil else 9):
            spread = Vector((rng.uniform(-1.0, 1.0), rng.uniform(-1.0, 1.0), rng.uniform(-0.3, 0.6)))
            start_shift = Vector((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012), 0.0))
            points = []
            reach = rng.uniform(0.8, 1.0) if veil else 1.0
            for i in range(rows):
                s = len(bones) * reach * i / (rows - 1)
                fan = (i / (rows - 1)) ** 1.3
                points.append(sample(joints, s) + start_shift + spread * (0.035 if veil else 0.05) * fan)
            width = rng.uniform(0.03, 0.045) if veil else rng.uniform(0.045, 0.07)
            widths = [width * (0.55 + 0.6 * math.sin(math.pi * min(1.0, 0.2 + 0.9 * i / rows))) *
                      (1.0 - 0.75 * (i / (rows - 1)) ** 2) for i in range(rows)]
            u0 = rng.uniform(0.0, 0.6)
            twist = rng.uniform(-0.6, 0.6)
            strip_mesh(mesh, points, widths, (u0, u0 + 0.4), weights, twist, veil, joints)


def strip_mesh(mesh, points, widths, span, weights, twist, veil, joints):
    """One tapered strip along `points`. It lies flat against what it falls over (the back
    or the ground) or, hanging, faces out from the head; `twist` turns it round its length.
    Normals are left to the faces, so a double-sided strip shades right from both sides."""
    count = len(points)
    rows = []
    centre = joints[0]
    for i, point in enumerate(points):
        tangent = (points[min(count - 1, i + 1)] - points[max(0, i - 1)]).normalized()
        if veil:
            out = Vector((point.x - centre.x, point.y - centre.y + 0.05, 0.0))
            face = out.normalized() if out.length > 1e-4 else Vector((0.0, 1.0, 0.0))
        else:
            face = Vector((0.0, 0.0, 1.0))
        side = tangent.cross(face)
        if side.length < 1e-4:
            side = X.copy()
        side.normalize()
        normal = side.cross(tangent).normalized()
        side = (side * math.cos(twist) + normal * math.sin(twist)).normalized()
        half = side * widths[i] * 0.5
        rows.append((mesh.vert(point - half, weights[i]), mesh.vert(point + half, weights[i])))
    u0, u1 = span
    for i in range(count - 1):
        va = 1.0 - i / (count - 1)
        vb = 1.0 - (i + 1) / (count - 1)
        (a, b), (c, d) = rows[i], rows[i + 1]
        mesh.face((a, c, d, b), ((u0, va), (u0, vb), (u1, vb), (u1, va)), HAIR)
