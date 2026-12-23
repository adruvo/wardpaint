"""The striga: a tall thin hunched witch, 2.3 m to the point of her headscarf, read at 30 m
by the pale triangle of the kerchief on top and the long bony fingers.

Built like an old village woman in winter dress gone wrong: a peaked linen kerchief tied
under the chin with its back point hanging between the shoulder blades, an indigo bodice
over a raised, hunched back, long sleeves, grey bony hands with fingers twice a human's
length, a pleated indigo skirt with a folk red band at the hem under a shorter pleated
overskirt with its own red band, a dark red apron, and in her left hand a distaff (a staff
with a cone of flax tied at the top) that stands taller than her shoulder. A gaunt pale
face with a long nose, a thin mouth and deep dark sockets with one small glint each.
No owl (that is Polish lore). Faces +Y, origin on the ground between the feet, metres.
"""

import numpy as np
from mathutils import Vector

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
    back = HEAD_ORIGIN - HEAD_FRONT * 0.14 - HEAD_UP * 0.12
    s.add("scarf_1", "head", tuple(back), tuple(back + Vector((0, -0.06, -0.17))))
    s.add("scarf_2", "scarf_1", tuple(back + Vector((0, -0.06, -0.17))), tuple(back + Vector((0, -0.1, -0.34))))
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
        Chain(["scarf_1", "scarf_2"], stiffness=90.0, damping=6.0, gravity=1.0, limit=55.0, air=0.5, hang=0.3),
    ]


def skin(seed):
    """512 x 512 grey old skin: mottled, with fine wrinkles and darker creases. (albedo, normal)"""
    rng = np.random.default_rng(seed)
    size = 512
    mottle = tex.fbm(rng, size, size, 6, 6)
    wrinkle = tex.noise(rng, size, size, 40, 40) * 0.6 + tex.noise(rng, size, size, 90, 90) * 0.4
    crease = np.clip((wrinkle - 0.62) * 4.0, 0.0, 1.0)
    rgb = tex.mix(tex.colour("#5E5B50"), tex.colour("#9C9784"), mottle * 0.8 + 0.1)
    rgb = tex.mix(rgb, tex.colour("#6E7A6A"), np.clip(tex.noise(rng, size, size, 5, 5) - 0.55, 0.0, 1.0) * 1.2)
    rgb = rgb * (1.0 - 0.35 * crease)[..., None]
    return tex.rgba(rgb), tex.normal_map(wrinkle * 0.8 + mottle * 0.3, 2.0)


def kerchief(seed):
    """512 x 512 bleached linen for the kerchief: a fine weave, a few darker folds and age
    stains, kept pale so the triangle reads against the night. (albedo, normal)"""
    rng = np.random.default_rng(seed)
    size = 512
    y, x = np.mgrid[0:size, 0:size]
    over = ((x // 3 + y // 3) % 2).astype(float)
    thread = np.where(over > 0, np.sin((x % 3 + 0.5) / 3 * np.pi), np.sin((y % 3 + 0.5) / 3 * np.pi))
    stain = tex.fbm(rng, size, size, 5, 5)
    rgb = tex.mix(tex.colour("#B9B2A0"), tex.colour("#E6E1D3"), stain * 1.4 - 0.1)
    rgb = rgb * (0.86 + 0.14 * thread)[..., None]
    return tex.rgba(rgb), tex.normal_map(thread * 0.5 + stain * 0.3, 1.2)


def materials(scene):
    cloth_rgb, cloth_normal = tex.cloth(31)
    scene.material(CLOTH, scene.image("striga_cloth", cloth_rgb), scene.image("striga_cloth_n", cloth_normal, False),
                   roughness=0.95, double_sided=True)
    linen_rgb, linen_normal = kerchief(34)
    scene.material(KERCHIEF, scene.image("striga_kerchief", linen_rgb),
                   scene.image("striga_kerchief_n", linen_normal, False), roughness=0.95, double_sided=True)
    skin_rgb, skin_normal = skin(32)
    scene.material(SKIN, scene.image("striga_skin", skin_rgb), scene.image("striga_skin_n", skin_normal, False),
                   roughness=0.7)
    flax_rgb, flax_normal = tex.straw(33)
    scene.material(DISTAFF, scene.image("striga_flax", flax_rgb), scene.image("striga_flax_n", flax_normal, False),
                   roughness=0.85)
    scene.material(SOCKET, roughness=1.0, base=(0.006, 0.005, 0.005), double_sided=True)
    scene.material(EYES, roughness=1.0, base=(0.01, 0.008, 0.008), emission=(0.0, 0.0, 0.0), strength=0.0)
