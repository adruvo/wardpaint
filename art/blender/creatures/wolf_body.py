"""The wolf's mesh: body, head with an opening jaw, ears, eyes, legs and tail as lofts,
then the fur clumps (wolf_fur). The fur texture is a colour ramp in v, so every vertex
gets its v from how much it faces up: light belly, grey-brown flanks, near black back,
frost on the back and shoulders."""

import math
import random

from mathutils import Vector

from . import geometry as g
from .wolf_fur import Fur, zone
from .wolf_model import EYES, FUR, GUMS, LEATHER, MOUTH, TEETH

BODY = (  # y, centre height, half width, top, bottom
    (-0.75, 0.76, 0.07, 0.06, 0.07), (-0.69, 0.75, 0.13, 0.1, 0.13), (-0.6, 0.74, 0.16, 0.11, 0.17),
    (-0.47, 0.74, 0.165, 0.11, 0.17), (-0.33, 0.75, 0.14, 0.1, 0.12), (-0.18, 0.74, 0.145, 0.11, 0.14),
    (-0.04, 0.73, 0.165, 0.13, 0.21), (0.1, 0.72, 0.18, 0.17, 0.27), (0.22, 0.73, 0.19, 0.19, 0.27),
    (0.34, 0.75, 0.16, 0.16, 0.22), (0.44, 0.77, 0.13, 0.13, 0.16), (0.53, 0.79, 0.11, 0.11, 0.11),
)
HEAD = (
    (0.5, 0.79, 0.1, 0.09, 0.07), (0.58, 0.8, 0.12, 0.1, 0.075), (0.66, 0.795, 0.115, 0.085, 0.065),
    (0.72, 0.78, 0.095, 0.072, 0.05), (0.8, 0.765, 0.074, 0.058, 0.04), (0.89, 0.752, 0.06, 0.048, 0.034),
    (0.955, 0.745, 0.042, 0.036, 0.028),
)
JAW = ((0.57, 0.73, 0.075, 0.015, 0.05), (0.7, 0.722, 0.062, 0.014, 0.04), (0.8, 0.716, 0.05, 0.012, 0.03),
       (0.88, 0.712, 0.04, 0.01, 0.022), (0.925, 0.712, 0.026, 0.008, 0.015))
FRONT_LEG = ((0.13, 0.27, 0.8, 0.08, 0.09, 0.1), (0.13, 0.2, 0.62, 0.085, 0.1, 0.11), (0.125, 0.14, 0.5, 0.065, 0.07, 0.09),
             (0.12, 0.08, 0.38, 0.052, 0.05, 0.065), (0.115, 0.11, 0.25, 0.04, 0.038, 0.042),
             (0.11, 0.14, 0.13, 0.03, 0.03, 0.03), (0.11, 0.165, 0.06, 0.034, 0.03, 0.03))
HIND_LEG = ((0.11, -0.55, 0.78, 0.09, 0.11, 0.12), (0.115, -0.5, 0.64, 0.1, 0.13, 0.15), (0.13, -0.4, 0.47, 0.065, 0.07, 0.09),
            (0.125, -0.5, 0.35, 0.05, 0.05, 0.065), (0.12, -0.6, 0.24, 0.03, 0.03, 0.045),
            (0.12, -0.58, 0.14, 0.026, 0.026, 0.03), (0.12, -0.56, 0.06, 0.03, 0.028, 0.028))
TAIL = ((0.0, -0.7, 0.785, 0.05), (0.0, -0.78, 0.72, 0.07), (0.0, -0.86, 0.62, 0.08), (0.0, -0.9, 0.5, 0.075),
        (0.0, -0.93, 0.4, 0.06), (0.0, -0.95, 0.31, 0.03))


def build(skeleton, armature, seed=5):
    rng = random.Random(seed)
    mesh = g.MeshData()
    fur = Fur(mesh, rng)
    body(mesh, skeleton, fur)
    head(mesh, skeleton, fur, rng)
    for side in (1.0, -1.0):
        leg(mesh, skeleton, fur, side, "front")
        leg(mesh, skeleton, fur, side, "hind")
    tail(mesh, skeleton, fur)
    return mesh.build("wolf_body", armature)


def fur_uv(lift=0.0, mouth=LEATHER):
    """Fur: u along the body (the streaks), v from the zone ramp. Mouth parts: a strip of
    the mouth atlas."""

    def uv(co, normal, material):
        if material == MOUTH:
            return mouth[0] + (mouth[1] - mouth[0]) * ((co.x * 7.0 + co.y * 5.0) % 1.0), 0.5
        return co.y * 2.5 + co.z * 0.5, zone(normal, co) + lift

    return uv


def body(mesh, skeleton, fur):
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((0.0, y, z)) for y, z, *_ in BODY]
    surface = g.loft(mesh, centers, [row[2:] for row in BODY], 20, FUR, caps=(True, False))
    segments = skeleton.segments(["hips", "spine", "chest", "neck"])
    mesh.bind(start, segments, sharp=3.0)
    mesh.remap(first, fur_uv())
    fur.body(surface, segments)


def head(mesh, skeleton, fur, rng):
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((0.0, y, z)) for y, z, *_ in HEAD]
    surface = g.loft(mesh, centers, [row[2:] for row in HEAD], 16, FUR, caps=(False, True))
    mesh.bind(start, skeleton.segments(["neck", "head"]), sharp=5.0)

    def lips(centre, normal):
        if centre.y > 0.91 and normal.y > 0.3:
            return MOUTH
        return MOUTH if centre.y > 0.7 and normal.z < -0.55 else None

    mesh.remap(first, fur_uv(lift=0.04), lips)
    jaw(mesh, skeleton)
    teeth(mesh, rng)
    nose(mesh)
    for side in (1.0, -1.0):
        eye(mesh, surface, side)
        ear(mesh, side)
    fur.head(surface, skeleton.segments(["neck", "head"]))


def jaw(mesh, skeleton):
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((0.0, y, z)) for y, z, *_ in JAW]
    g.loft(mesh, centers, [row[2:] for row in JAW], 10, FUR, caps=(False, True))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {"jaw": 1.0} if mesh.co[index].y > 0.62 else {"jaw": 0.6, "head": 0.4}

    def inside(centre, normal):
        return MOUTH if normal.z > 0.5 else None

    mesh.remap(first, fur_uv(lift=-0.15, mouth=GUMS), inside)


def teeth(mesh, rng):
    for side in (1.0, -1.0):
        for y, z, length, down, bone in ((0.875, 0.722, 0.045, True, "head"), (0.85, 0.718, 0.038, False, "jaw"),
                                         (0.8, 0.726, 0.02, True, "head"), (0.76, 0.728, 0.018, True, "head"),
                                         (0.78, 0.72, 0.016, False, "jaw"), (0.72, 0.722, 0.015, False, "jaw")):
            base = Vector((0.036 * side if y > 0.84 else 0.048 * side, y, z))
            direction = Vector((0.0, 0.15, -1.0 if down else 1.0))
            g.spike(mesh, base, direction, length, 0.009, MOUTH, (TEETH[0], 0.2), (TEETH[1], 0.9), sides=3,
                    thickness=1.0, weights={bone: 1.0})
        for k in range(3):
            base = Vector(((0.008 + 0.012 * k) * side, 0.93 - 0.01 * k, 0.72))
            g.spike(mesh, base, Vector((0, 0.1, -1)), 0.014, 0.006, MOUTH, (TEETH[0], 0.3), (TEETH[1], 0.9),
                    sides=3, thickness=1.0, weights={"head": 1.0})


def nose(mesh):
    start = len(mesh.co)
    centers = [Vector((0.0, 0.935, 0.762)), Vector((0.0, 0.958, 0.765)), Vector((0.0, 0.972, 0.757))]
    g.loft(mesh, centers, [(0.03, 0.022, 0.018), (0.028, 0.02, 0.018), (0.015, 0.01, 0.01)], 8, MOUTH,
           LEATHER, 1.0, caps=(False, True))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {"head": 1.0}


def eye(mesh, surface, side):
    angle = 0.13 if side > 0 else 0.37
    point, normal, _ = surface.at(2.55, angle)
    look = (normal + Vector((0.0, 0.9, 0.0))).normalized()
    centre = point + normal * 0.002
    across, up = g.frame(look)
    middle = mesh.vert(centre + look * 0.008, {"head": 1.0}, look)
    ring = [mesh.vert(centre + across * math.cos(a) * 0.02 + up * math.sin(a) * 0.012, {"head": 1.0}, look)
            for a in (2 * math.pi * k / 8 for k in range(8))]
    for k in range(8):
        mesh.face((ring[(k + 1) % 8], ring[k], middle), ((0, 0), (1, 0), (0.5, 1)), EYES)
    brow = point + Vector((0.0, -0.01, 0.025))
    g.spike(mesh, brow, Vector((0.6 * side, -0.4, 0.35)), 0.06, 0.03, FUR, (0.3, 0.8), (0.4, 0.85),
            sides=4, thickness=0.4, weights={"head": 1.0}, normal=normal)


def ear(mesh, side, base=(0.065, 0.585, 0.86), tip=(0.105, 0.54, 1.03), width=0.06, inner_width=0.032,
        flat=(0.0, 1.0, 0.0)):
    """An ear from `base` to `tip` (the right one; x is mirrored by `side`) with its dark inside;
    `flat` is the wide axis of its base."""
    flat = Vector(flat)
    base = Vector((base[0] * side, base[1], base[2]))
    tip = Vector((tip[0] * side, tip[1], tip[2]))
    s = "_r" if side > 0 else "_l"
    g.spike(mesh, base, tip - base, (tip - base).length, width, FUR, (0.2, 0.75), (0.3, 0.92),
            flat=flat, sides=4, thickness=0.5, weights={"head": 1.0},
            tip_weights={"ear" + s: 1.0})
    inner = base + Vector((0.0, 0.012, 0.01))
    g.spike(mesh, inner, tip - inner, (tip - inner).length * 0.8, inner_width, MOUTH, (GUMS[0], 0.3), (GUMS[0], 0.6),
            flat=flat, sides=4, thickness=0.3, weights={"head": 0.5, "ear" + s: 0.5},
            tip_weights={"ear" + s: 1.0})


def leg(mesh, skeleton, fur, side, kind):
    rows = FRONT_LEG if kind == "front" else HIND_LEG
    s = "_r" if side > 0 else "_l"
    bones = (["chest", "scapula" + s, "upper_arm" + s, "forearm" + s, "front_foot" + s] if kind == "front"
             else ["hips", "thigh" + s, "shin" + s, "hind_foot" + s])
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((x * side, y, z)) for x, y, z, *_ in rows]
    surface = g.loft(mesh, centers, [row[3:] for row in rows], 10, FUR)
    segments = skeleton.segments(bones)
    mesh.bind(start, segments, sharp=4.0)
    mesh.remap(first, fur_uv(lift=-0.06))
    paw(mesh, skeleton, side, kind)
    fur.leg(surface, segments, kind)


def paw(mesh, skeleton, side, kind):
    s = "_r" if side > 0 else "_l"
    foot, toe = ("front_foot", "front_toe") if kind == "front" else ("hind_foot", "hind_toe")
    heel = skeleton.head(toe + "_r")
    tip = skeleton.specs[toe + "_r"][2]
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((heel.x * side, heel.y - 0.03, 0.05)), Vector((heel.x * side, heel.y + 0.02, 0.035)),
               Vector((tip.x * side, tip.y - 0.02, 0.028)), Vector((tip.x * side, tip.y + 0.005, 0.02))]
    g.loft(mesh, centers, [(0.032, 0.03, 0.035), (0.04, 0.03, 0.03), (0.04, 0.022, 0.025), (0.022, 0.01, 0.015)],
           8, FUR, caps=(False, True))
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {toe + s: 1.0} if mesh.co[index].y > heel.y + 0.01 else {foot + s: 0.5, toe + s: 0.5}
    mesh.remap(first, fur_uv(lift=-0.2))
    for k in range(4):
        x = (heel.x + (k - 1.5) * 0.017) * side
        base = Vector((x, tip.y + 0.0, 0.022))
        g.spike(mesh, base, Vector((0.0, 1.0, -0.6)), 0.03, 0.006, MOUTH, (LEATHER[0], 0.3), (LEATHER[1], 0.6),
                sides=3, thickness=1.0, weights={toe + s: 1.0})


def tail(mesh, skeleton, fur):
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((x, y, z)) for x, y, z, _ in TAIL]
    surface = g.loft(mesh, centers, [(r, r, r) for *_, r in TAIL], 10, FUR, caps=(False, True))
    segments = skeleton.segments(["hips", "tail_1", "tail_2", "tail_3", "tail_4"])
    mesh.bind(start, segments, sharp=4.0)
    mesh.remap(first, fur_uv(lift=0.05))
    fur.tail(surface, segments)
