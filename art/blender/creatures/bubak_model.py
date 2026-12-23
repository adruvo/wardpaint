"""The bubák: a tall slumped straw man, 2.0 m, read at 30 m as a ragged triangle.

Built like a folk straw costume: a cape of straw sheaves over the shoulders, a skirt of
sheaves tied at the waist with a red sash, long straw arms ending in bundled straw
fingers, a head bundle under a linen rag with two torn eye holes and the sheaf ends
sticking up as a crown tuft. The face is a sackcloth rag (rag_mask.py) over two deep dark eye
sockets with a faint glint at the bottom of each. Indigo rag strips hang from cape, waist and forearm.
Faces +Y, origin on the ground between the feet, metres.
"""

import math

from mathutils import Vector

from . import geometry as g
from . import rag_mask
from . import textures as tex
from .motion import Chain
from .skeleton import Skeleton

STRAW = "bubak_straw"
CLOTH = "bubak_cloth"
EYES = "bubak_eyes"
MASK = "bubak_mask"
SOCKET = "bubak_socket"
PALE = (0.02, 0.33)
WEATHERED = (0.40, 0.72)
ROPE = (0.76, 0.98)
INDIGO = (0.02, 0.31)
RED = (0.35, 0.64)
SKIRT = (("a", 45.0), ("b", 84.0), ("c", 122.0), ("d", 160.0))
CAPE = (0.0, 50.0, -50.0, 100.0, -100.0, 150.0, -150.0)
WAIST = Vector((0.0, 0.005, 1.03))
NECK = Vector((0.0, 0.27, 1.57))
HEAD_ORIGIN = Vector((0.0, 0.43, 1.74))
HEAD_UP = Vector((0.0, 0.08, 0.24)).normalized()
HEAD_FRONT = Vector((0.0, HEAD_UP.z, -HEAD_UP.y))
HEAD_RINGS = ((-0.14, 0.10), (-0.1, 0.13), (-0.04, 0.155), (0.03, 0.16), (0.08, 0.15),
              (0.12, 0.125), (0.155, 0.085), (0.175, 0.035))
EYE_HOLES = ((27.0, 0.02), (-27.0, 0.02))
# Half size of an eye hole on the mask: degrees round the head, metres up the head.
EYE_SIZE = (17.0, 0.042)
# name, parent, azimuth, top height, top radius, length, width, cloth
RAGS = (
    ("rag1", "hips", 55.0, 1.0, 0.3, 0.62, 0.09, RED),
    ("rag2", "hips", 68.0, 0.99, 0.3, 0.48, 0.07, RED),
    ("rag3", "chest", -128.0, 1.2, 0.46, 0.8, 0.12, INDIGO),
    ("rag4", "chest", 142.0, 1.18, 0.46, 0.7, 0.1, INDIGO),
    ("rag5", "chest", -100.0, 1.24, 0.47, 0.6, 0.09, INDIGO),
    ("rag6", "hips", 185.0, 1.0, 0.32, 0.75, 0.11, INDIGO),
)
ARM_RAG = ("rag7", "forearm_r", Vector((0.53, 0.25, 1.0)), 0.42, 0.065)
FINGERS = (  # offset from the hand's end, direction, length (right hand)
    (Vector((-0.04, 0.035, 0.0)), Vector((-0.2, 0.4, -1.0)), 0.38),
    (Vector((0.0, 0.045, 0.0)), Vector((0.0, 0.45, -1.0)), 0.42),
    (Vector((0.04, 0.02, 0.0)), Vector((0.22, 0.3, -1.0)), 0.37),
    (Vector((-0.035, -0.025, 0.02)), Vector((-0.35, -0.15, -1.0)), 0.28),
)
HAND_END = Vector((0.52, 0.4, 0.56))


def radial(azimuth):
    """Horizontal direction at an azimuth in degrees, 0 = forward (+Y), 90 = right (+X)."""
    a = math.radians(azimuth)
    return Vector((math.sin(a), math.cos(a), 0.0))


def tangential(azimuth):
    a = math.radians(azimuth)
    return Vector((math.cos(a), -math.sin(a), 0.0))


def skirt_points(azimuth):
    top = WAIST + radial(azimuth) * 0.23 + Vector((0, 0, 0.01))
    middle = WAIST + radial(azimuth) * 0.39 + Vector((0, 0, -0.4))
    hem = WAIST + radial(azimuth) * 0.57 + Vector((0, 0, -0.84))
    return top, middle, hem


def rag_points(azimuth, height, radius, length, flare):
    top = Vector((0.0, 0.0, height)) + radial(azimuth) * radius
    return [top + radial(azimuth) * (flare * length * k / 3 + 0.02 * (k > 0)) + Vector((0, 0, -length * k / 3))
            for k in range(4)]


def rag_flare(parent):
    """How far a rag strip leans out per metre so it hangs over the flaring straw."""
    return 0.45 if parent == "hips" else 0.18


def build_skeleton():
    s = Skeleton()
    s.add("root", None, (0, 0, 0), (0, 0.25, 0))
    s.add("hips", "root", (0, 0, 0.98), (0, 0.02, 1.18))
    s.add("spine", "hips", (0, 0.02, 1.18), (0, 0.1, 1.38))
    s.add("chest", "spine", (0, 0.1, 1.38), (0, 0.26, 1.56))
    s.add("neck", "chest", (0, 0.26, 1.56), (0, 0.38, 1.64))
    s.add("head", "neck", (0, 0.38, 1.64), (0, 0.46, 1.88))
    s.add("tuft", "head", (0, 0.46, 1.9), (0, 0.4, 2.08))
    s.mirror("shoulder", "chest", (0.1, 0.22, 1.52), (0.3, 0.22, 1.49))
    s.mirror("upper_arm", "shoulder{s}", (0.32, 0.22, 1.48), (0.44, 0.24, 1.02))
    s.mirror("forearm", "upper_arm{s}", (0.44, 0.24, 1.02), (0.5, 0.36, 0.68))
    s.mirror("hand", "forearm{s}", (0.5, 0.36, 0.68), HAND_END)
    for number, (offset, direction, length) in enumerate(FINGERS, 1):
        head = HAND_END + offset
        s.mirror(f"finger_{number}", "hand{s}", head, head + direction.normalized() * length)
    s.mirror("thigh", "hips", (0.15, 0.0, 0.98), (0.17, 0.06, 0.53))
    s.mirror("shin", "thigh{s}", (0.17, 0.06, 0.53), (0.18, 0.0, 0.09))
    s.mirror("foot", "shin{s}", (0.18, 0.0, 0.09), (0.18, 0.2, 0.03))
    for letter, azimuth in SKIRT:
        top, middle, hem = skirt_points(azimuth)
        s.mirror(f"skirt_{letter}1", "hips", top, middle)
        s.mirror(f"skirt_{letter}2", f"skirt_{letter}1{{s}}", middle, hem)
    top, middle, hem = skirt_points(180.0)
    s.add("skirt_e1", "hips", top, middle)
    s.add("skirt_e2", "skirt_e1", middle, hem)
    for name, parent, azimuth, height, radius, length, _, _ in RAGS:
        points = rag_points(azimuth, height, radius, length, rag_flare(parent))
        for k in range(3):
            s.add(f"{name}_{k + 1}", parent if k == 0 else f"{name}_{k}", points[k], points[k + 1])
    name, parent, top, length, _ = ARM_RAG
    for k in range(3):
        s.add(f"{name}_{k + 1}", parent if k == 0 else f"{name}_{k}", top + Vector((0.02 * (k > 0), 0, -length * k / 3)),
              top + Vector((0.02, 0, -length * (k + 1) / 3)))
    return s


def chains():
    skirts = [f"skirt_{letter}{n}{side}" for letter, _ in SKIRT for side in ("_r", "_l") for n in (1, 2)]
    rags = [f"{name}_{k}" for name, *_ in RAGS for k in (1, 2, 3)]
    arm_rag = [f"{ARM_RAG[0]}_{k}" for k in (1, 2, 3)]
    fingers = [f"finger_{n}{side}" for n in (1, 2, 3, 4) for side in ("_r", "_l")]
    return [
        Chain(skirts + ["skirt_e1", "skirt_e2"], stiffness=170.0, damping=8.0, gravity=0.5, limit=28.0, air=0.3),
        Chain(rags, stiffness=70.0, damping=6.0, gravity=1.0, limit=75.0, air=0.35, hang=0.5),
        Chain(arm_rag, stiffness=160.0, damping=14.0, gravity=1.0, limit=40.0, air=0.2, hang=0.3),
        Chain(fingers, stiffness=260.0, damping=7.0, gravity=0.3, limit=25.0),
        Chain(["tuft"], stiffness=220.0, damping=5.0, gravity=0.2, limit=30.0),
    ]


def materials(scene):
    straw_rgb, straw_normal = tex.straw(11)
    cloth_rgb, cloth_normal = tex.cloth(12)
    scene.material(STRAW, scene.image("bubak_straw", straw_rgb), scene.image("bubak_straw_n", straw_normal, False),
                   roughness=0.82)
    scene.material(CLOTH, scene.image("bubak_cloth", cloth_rgb), scene.image("bubak_cloth_n", cloth_normal, False),
                   roughness=0.95, double_sided=True)
    mask_rgb, mask_normal = rag_mask.picture(13)
    scene.material(MASK, scene.image("bubak_mask", mask_rgb), scene.image("bubak_mask_n", mask_normal, False),
                   roughness=0.97, double_sided=True, alpha_clip=True)
    scene.material(SOCKET, roughness=1.0, base=(0.004, 0.0035, 0.003), double_sided=True)
    scene.material(EYES, roughness=1.0, base=(0.008, 0.006, 0.005), emission=(0.0, 0.0, 0.0), strength=0.0)


class Straw:
    """Scatters straw stalks over a surface, combed downwards and out."""

    def __init__(self, mesh, rng):
        self.mesh = mesh
        self.rng = rng

    def stalk(self, base, direction, length, width, weights, normal, tip_weights=None):
        rng = self.rng
        region = WEATHERED if rng.random() < 0.3 else PALE
        u = rng.uniform(*region)
        v = rng.uniform(0.0, 3.0)
        g.spike(self.mesh, base, direction, length, width, STRAW, (u, v), (u + 0.01, v + length * 2.5),
                sides=3, thickness=1.0, weights=weights, normal=normal, tip_weights=tip_weights)

    def cover(self, surface, count, segments, length=(0.06, 0.16), rings=(0.0, 1.0), droop=1.0, out=0.6):
        rng = self.rng
        last = len(surface.points) - 1
        for _ in range(count):
            ring = rng.uniform(rings[0] * last, rings[1] * last)
            point, normal, along = surface.at(ring, rng.random())
            down = along if along.z < 0 else -along
            jitter = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.35
            direction = (down * droop + normal * out + jitter).normalized()
            weights = g.weights_at(point, segments)
            self.stalk(point - normal * 0.01, direction, rng.uniform(*length), rng.uniform(0.004, 0.009), weights, normal)
