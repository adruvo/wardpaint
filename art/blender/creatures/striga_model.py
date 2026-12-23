"""The striga: a tall thin hunched witch, 2.3 m to the point of her headscarf, read at 30 m
by the pale triangle of the kerchief on top and the long bony fingers.

Built like an old village woman in winter dress gone wrong: a bleached linen kerchief folded
into a peak over the head, its front edge rolled round the face, tied under the chin and
falling over the shoulders, its back point hanging between the shoulder blades; a dark
indigo vest over a raised, hunched back and a greyed linen blouse with full sleeves; grey
bony hands with fingers twice a human's length; a pleated indigo skirt with a folk red band
at the hem under a shorter pleated overskirt with its own red band, a dark red apron, and in
her left hand a distaff (a staff with a cone of flax tied at the top) that stands taller
than her shoulder. A gaunt old face: heavy brow, deep dark sockets with one small glint
each, sharp cheekbones over hollow cheeks, a long thin nose and a sunken toothless mouth.
No owl (that is Polish lore). Faces +Y, origin on the ground between the feet, metres.
"""

import numpy as np
from mathutils import Vector

from . import striga_textures as looks
from . import textures as tex
from .bubak_model import radial
from .motion import Chain
from .skeleton import Skeleton

CLOTH = "striga_cloth"
SKIN = "striga_skin"
DISTAFF = "striga_distaff"
EYES = "striga_eyes"
SOCKET = "striga_socket"
KERCHIEF = "striga_kerchief"
INDIGO = (0.02, 0.31)
RED = (0.36, 0.63)
LINEN = (0.69, 0.98)
FLAX = (0.02, 0.33)
WOOD = (0.77, 0.97)

HEAD_ORIGIN = Vector((0.0, 0.44, 1.97))
HEAD_UP = Vector((0.0, 0.12, 1.0)).normalized()
HEAD_FRONT = Vector((0.0, HEAD_UP.z, -HEAD_UP.y))
WAIST = Vector((0.0, 0.0, 1.02))
# The body under the clothes, waist to neck: ring centres and (half width, back, front); the
# rings lean forward with the spine, so their "top" lies behind and the back rises in a hump.
TORSO = [Vector(c) for c in ((0, 0.0, 0.98), (0, 0.01, 1.12), (0, 0.03, 1.3), (0, 0.08, 1.48),
                             (0, 0.15, 1.64), (0, 0.22, 1.76), (0, 0.3, 1.84), (0, 0.37, 1.89))]
TORSO_SECTIONS = [(0.14, 0.1, 0.1), (0.13, 0.1, 0.09), (0.135, 0.12, 0.095), (0.155, 0.17, 0.1),
                  (0.18, 0.23, 0.1), (0.19, 0.22, 0.085), (0.1, 0.07, 0.05), (0.045, 0.04, 0.04)]
# The right sleeve (the left mirrors it): ring centres and (half width, top, bottom).
SLEEVE = [Vector(c) for c in ((0.12, 0.22, 1.79), (0.235, 0.21, 1.765), (0.28, 0.225, 1.64), (0.31, 0.24, 1.5),
                              (0.33, 0.255, 1.39), (0.35, 0.29, 1.24), (0.365, 0.315, 1.12), (0.375, 0.335, 1.065))]
SLEEVE_SECTIONS = [(0.055, 0.05, 0.05), (0.062, 0.06, 0.062), (0.088, 0.088, 0.085), (0.085, 0.082, 0.08),
                   (0.072, 0.07, 0.07), (0.07, 0.066, 0.066), (0.06, 0.056, 0.056), (0.045, 0.042, 0.042)]
# The skull: (height along the head axis, half width, depth to the front, depth to the back);
# the face's relief is added on top of it.
SKULL = ((-0.175, 0.012, 0.062, 0.02), (-0.155, 0.026, 0.084, 0.04), (-0.125, 0.038, 0.09, 0.06),
         (-0.09, 0.045, 0.084, 0.08), (-0.05, 0.055, 0.09, 0.095), (-0.01, 0.068, 0.098, 0.105),
         (0.03, 0.079, 0.1, 0.11), (0.065, 0.083, 0.103, 0.112), (0.1, 0.08, 0.097, 0.108),
         (0.135, 0.062, 0.076, 0.088), (0.16, 0.03, 0.036, 0.045))
FACE_LOW = SKULL[0][0]
FACE_HIGH = SKULL[-1][0]
EYE_HEIGHT = 0.027
EYE_AZIMUTH = 21.0
MOUTH_HEIGHT = -0.094
# The relief: name, metres out (negative sinks in), azimuth from the front (both sides) and
# its spread in degrees, height on the head axis and its spread.
RELIEF = (("brow", 0.013, 22.0, 17.0, 0.062, 0.013), ("glabella", 0.004, 0.0, 9.0, 0.05, 0.015),
          ("socket", -0.028, EYE_AZIMUTH, 10.0, EYE_HEIGHT, 0.017),
          ("cheekbone", 0.016, 42.0, 11.0, -0.006, 0.012), ("cheek", -0.022, 46.0, 16.0, -0.07, 0.027),
          ("temple", -0.008, 64.0, 12.0, 0.06, 0.03), ("mouth", -0.008, 0.0, 22.0, MOUTH_HEIGHT, 0.018),
          ("chin", 0.007, 0.0, 14.0, -0.15, 0.015))
SKIRT_CHAINS = 8
# Long skirt: (height, radius) of the top, the knee and the hem of each chain.
SKIRT = ((1.0, 0.16), (0.55, 0.27), (0.04, 0.41))
# Overskirt: top and hem.
OVER = ((1.03, 0.175), (0.56, 0.33))
HAND_END = Vector((0.4, 0.4, 0.93))
# Right hand fingers: offset of the knuckle from the hand's end, direction, length. The
# thumb is first. Palms face the body, so the fingers line up from front to back.
FINGERS = (
    (Vector((-0.025, 0.035, 0.03)), Vector((-0.35, 0.55, -1.0)), 0.13),
    (Vector((0.0, 0.026, 0.0)), Vector((0.05, 0.3, -1.0)), 0.21),
    (Vector((0.004, 0.008, -0.005)), Vector((0.08, 0.12, -1.0)), 0.24),
    (Vector((0.002, -0.01, 0.0)), Vector((0.08, -0.06, -1.0)), 0.22),
    (Vector((-0.004, -0.027, 0.01)), Vector((0.05, -0.25, -1.0)), 0.17),
)
FINGER_SPLIT = 0.55
GRIP = Vector((-0.4, 0.4, 0.97))
DISTAFF_BELOW = 0.62
DISTAFF_ABOVE = 1.12


def relief(azimuth, height, names=None):
    """The face's relief in metres out of the skull at an azimuth (degrees, 0 = the front) and
    a height; scalars or numpy arrays; only the named features when `names` is given."""
    side = np.abs(azimuth)
    total = 0.0
    for name, depth, middle, spread, level, reach in RELIEF:
        if names is None or name in names:
            total = total + depth * np.exp(-((side - middle) / spread) ** 2 - ((height - level) / reach) ** 2)
    return total


def skirt_point(azimuth, row, table=SKIRT):
    height, radius = table[row]
    return Vector((WAIST.x, WAIST.y, height)) + radial(azimuth) * radius


def build_skeleton():
    s = Skeleton()
    s.add("root", None, (0, 0, 0), (0, 0.25, 0))
    s.add("hips", "root", (0, 0, 1.03), (0, 0.02, 1.3))
    s.add("spine", "hips", (0, 0.02, 1.3), (0, 0.1, 1.57))
    s.add("chest", "spine", (0, 0.1, 1.57), (0, 0.25, 1.8))
    s.add("neck", "chest", (0, 0.25, 1.8), (0, 0.39, 1.89))
    s.add("head", "neck", tuple(HEAD_ORIGIN - HEAD_UP * 0.08), tuple(HEAD_ORIGIN + HEAD_UP * 0.16))
    s.add("scarf_1", "chest", (0, -0.07, 1.82), (0, -0.125, 1.62))
    s.add("scarf_2", "scarf_1", (0, -0.125, 1.62), (0, -0.16, 1.43))
    s.mirror("shoulder", "chest", (0.07, 0.22, 1.79), (0.23, 0.21, 1.77))
    s.mirror("upper_arm", "shoulder{s}", (0.24, 0.21, 1.76), (0.33, 0.25, 1.39))
    s.mirror("forearm", "upper_arm{s}", (0.33, 0.25, 1.39), (0.38, 0.34, 1.04))
    s.mirror("hand", "forearm{s}", (0.38, 0.34, 1.04), tuple(HAND_END))
    for number, (offset, direction, length) in enumerate(FINGERS, 1):
        knuckle = HAND_END + offset
        d = direction.normalized()
        joint = knuckle + d * length * FINGER_SPLIT
        s.mirror(f"finger_{number}a", "hand{s}", tuple(knuckle), tuple(joint))
        s.mirror(f"finger_{number}b", f"finger_{number}a{{s}}", tuple(joint), tuple(knuckle + d * length))
    s.add("distaff", "hand_l", tuple(GRIP), tuple(GRIP + Vector((0, 0, 0.4))))
    s.mirror("thigh", "hips", (0.1, 0.0, 1.0), (0.11, 0.05, 0.54))
    s.mirror("shin", "thigh{s}", (0.11, 0.05, 0.54), (0.11, 0.0, 0.09))
    s.mirror("foot", "shin{s}", (0.11, 0.0, 0.09), (0.11, 0.17, 0.02))
    for n in range(SKIRT_CHAINS):
        azimuth = 360.0 * n / SKIRT_CHAINS
        top, knee, hem = (skirt_point(azimuth, row) for row in range(3))
        s.add(f"skirt_{n}_1", "hips", tuple(top), tuple(knee))
        s.add(f"skirt_{n}_2", f"skirt_{n}_1", tuple(knee), tuple(hem))
        s.add(f"over_{n}", "hips", tuple(skirt_point(azimuth, 0, OVER)), tuple(skirt_point(azimuth, 1, OVER)))
    apron = Vector((0.0, 0.24, 0.98))
    s.add("apron", "hips", tuple(apron), tuple(apron + Vector((0, 0.12, -0.55))))
    return s


def chains():
    skirt = [f"skirt_{n}_{k}" for n in range(SKIRT_CHAINS) for k in (1, 2)]
    over = [f"over_{n}" for n in range(SKIRT_CHAINS)]
    return [
        Chain(skirt, stiffness=150.0, damping=8.0, gravity=0.5, limit=30.0, air=0.35),
        Chain(over, stiffness=170.0, damping=8.0, gravity=0.4, limit=28.0, air=0.3),
        Chain(["apron"], stiffness=120.0, damping=7.0, gravity=0.6, limit=35.0, air=0.4),
        Chain(["scarf_1", "scarf_2"], stiffness=90.0, damping=6.0, gravity=1.0, limit=55.0, air=0.5, hang=0.6),
    ]


def materials(scene):
    cloth_rgb, cloth_normal = looks.cloth(31)
    scene.material(CLOTH, scene.image("striga_cloth", cloth_rgb), scene.image("striga_cloth_n", cloth_normal, False),
                   roughness=0.95, double_sided=True)
    linen_rgb, linen_normal = looks.kerchief(34)
    scene.material(KERCHIEF, scene.image("striga_kerchief", linen_rgb),
                   scene.image("striga_kerchief_n", linen_normal, False), roughness=0.95, double_sided=True)
    skin_rgb, skin_normal = looks.skin(32, relief, (FACE_LOW, FACE_HIGH), (EYE_AZIMUTH, EYE_HEIGHT, MOUTH_HEIGHT))
    scene.material(SKIN, scene.image("striga_skin", skin_rgb), scene.image("striga_skin_n", skin_normal, False),
                   roughness=0.7)
    flax_rgb, flax_normal = tex.straw(33)
    scene.material(DISTAFF, scene.image("striga_flax", flax_rgb), scene.image("striga_flax_n", flax_normal, False),
                   roughness=0.85)
    scene.material(SOCKET, roughness=1.0, base=(0.006, 0.005, 0.005), double_sided=True)
    scene.material(EYES, roughness=1.0, base=(0.01, 0.008, 0.008), emission=(0.0, 0.0, 0.0), strength=0.0)
