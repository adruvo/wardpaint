"""The vodník: the water spirit who keeps drowned souls in lidded pots. Round and heavy,
2.2 m to the top of his battered stovepipe hat, read at 30 m by the hat and the long
dripping coat tail.

A barrel body in a soaked green-black coat that hangs open at the front and splits into
two tails at the back that drag in the snow; short thick legs on webbed feet; thick arms
with webbed hands, the right one holding a fisherman's iron hook on a rope. A wide froggy
head with a heavy brow, two small glinting eyes and a lipless mouth that opens wide. Pond
weed hangs from the hat brim, the shoulders and the coat hem. A belt round the belly carries
three lidded clay soul pots, a cold light leaking from under each lid: the weak points.
Faces +Y, origin on the ground between the feet, metres.
"""

import math

from mathutils import Vector

from . import vodnik_textures as tex
from .motion import Chain
from .skeleton import Skeleton

SKIN = "vodnik_skin"
COAT = "vodnik_coat"
HAT = "vodnik_hat"
POT = "vodnik_pot"
SOULS = "vodnik_souls"
EYES = "vodnik_eyes"
WEED = "vodnik_weed"
SKIN_AREA = (0.0, 0.78)
MOUTH_AREA = (0.82, 0.98)
CLAY = (0.0, 0.76)
CORD = (0.8, 0.98)
FELT = (0.0, 0.78)
BAND = (0.82, 0.98)
# Pot centres (x right, y forward, z up): the game's weak points use the same numbers.
POTS = (Vector((-0.40, 0.48, 0.92)), Vector((0.0, 0.62, 0.92)), Vector((0.40, 0.48, 0.92)))
POT_RADIUS = 0.1
POT_HEIGHT = 0.24
BELT_HEIGHT = 1.05
HEAD_CENTRE = Vector((0.0, 0.12, 1.66))
HAT_BASE = Vector((0.0, 0.06, 1.85))
HAND_END = Vector((0.6, 0.3, 0.56))
HOOK_TOP = Vector((0.6, 0.3, 0.56))
HOOK_END = Vector((0.6, 0.34, 0.2))
# Coat tails round the back: azimuth in degrees (0 forward, 90 right) of each hanging chain.
COAT_TAILS = (("a", 62.0), ("b", 100.0), ("c", 138.0), ("d", 168.0))
# Weed hanging from the hat brim: azimuth, length.
BRIM_WEED = ((38.0, 0.34), (-58.0, 0.28), (128.0, 0.4), (-150.0, 0.36), (175.0, 0.3), (82.0, 0.42), (-86.0, 0.38))


def radial(azimuth):
    """Horizontal direction at an azimuth in degrees, 0 = forward (+Y), 90 = right (+X)."""
    a = math.radians(azimuth)
    return Vector((math.sin(a), math.cos(a), 0.0))


def coat_radius(height):
    """How far the coat stands out from the body axis at a height: over the shoulders, round
    the belly, then flaring wide to the hem."""
    keys = ((0.02, 0.74), (0.3, 0.68), (0.62, 0.64), (0.92, 0.62), (1.15, 0.58), (1.32, 0.52), (1.44, 0.44))
    if height <= keys[0][0]:
        return keys[0][1]
    for (h0, r0), (h1, r1) in zip(keys, keys[1:]):
        if h0 <= height <= h1:
            return r0 + (r1 - r0) * (height - h0) / (h1 - h0)
    return keys[-1][1]


def tail_points(azimuth, side):
    """Top, middle and hem of a coat tail chain at an azimuth (side 1 right, -1 left)."""
    out = radial(azimuth * side)
    top = Vector((0.0, 0.03, 0.95)) + out * coat_radius(0.95)
    middle = Vector((0.0, 0.03, 0.5)) + out * coat_radius(0.5)
    hem = Vector((0.0, 0.03, 0.06)) + out * coat_radius(0.06)
    return top, middle, hem


def build_skeleton():
    s = Skeleton()
    s.add("root", None, (0, 0, 0), (0, 0.25, 0))
    s.add("hips", "root", (0, 0, 0.62), (0, 0.02, 0.95))
    s.add("spine", "hips", (0, 0.02, 0.95), (0, 0.02, 1.22))
    s.add("chest", "spine", (0, 0.02, 1.22), (0, 0.04, 1.46))
    s.add("neck", "chest", (0, 0.04, 1.46), (0, 0.08, 1.56))
    s.add("head", "neck", (0, 0.08, 1.56), (0, 0.1, 1.82))
    s.add("jaw", "head", (0, 0.06, 1.62), (0, 0.32, 1.56))
    s.add("hat", "head", HAT_BASE, HAT_BASE + Vector((0, -0.02, 0.36)))
    s.mirror("shoulder", "chest", (0.12, 0.02, 1.42), (0.4, 0.02, 1.4))
    s.mirror("upper_arm", "shoulder{s}", (0.42, 0.02, 1.4), (0.56, 0.06, 1.02))
    s.mirror("forearm", "upper_arm{s}", (0.56, 0.06, 1.02), (0.58, 0.22, 0.74))
    s.mirror("hand", "forearm{s}", (0.58, 0.22, 0.74), HAND_END)
    s.add("hook", "hand_r", HOOK_TOP, HOOK_END)
    s.mirror("thigh", "hips", (0.2, 0.0, 0.62), (0.22, 0.06, 0.33))
    s.mirror("shin", "thigh{s}", (0.22, 0.06, 0.33), (0.22, 0.0, 0.08))
    s.mirror("foot", "shin{s}", (0.22, 0.0, 0.08), (0.24, 0.24, 0.03))
    for index, centre in enumerate(POTS):
        top = centre + Vector((0.0, 0.0, POT_HEIGHT * 0.5 - 0.01))
        s.add(f"pot_lid_{index}", "hips", top, top + Vector((0.0, 0.0, 0.08)))
    for letter, azimuth in COAT_TAILS:
        for suffix, side in (("_r", 1.0), ("_l", -1.0)):
            top, middle, hem = tail_points(azimuth, side)
            s.add(f"coat_{letter}1{suffix}", "hips", top, middle)
            s.add(f"coat_{letter}2{suffix}", f"coat_{letter}1{suffix}", middle, hem)
    for index, (azimuth, length) in enumerate(BRIM_WEED):
        top = brim_point(azimuth)
        middle = top + Vector((0.0, 0.0, -length * 0.5))
        s.add(f"weed_{index}a", "hat", top, middle)
        s.add(f"weed_{index}b", f"weed_{index}a", middle, middle + Vector((0.0, 0.0, -length * 0.5)))
    return s


def brim_point(azimuth):
    """Where a strand of weed hangs from the hat's drooping brim."""
    out = radial(azimuth)
    droop = 0.09 + 0.06 * max(0.0, -out.y)
    return HAT_BASE + out * 0.4 + Vector((0.0, 0.0, -droop))


def chains():
    coat = [f"coat_{letter}{n}{suffix}" for letter, _ in COAT_TAILS for suffix in ("_r", "_l") for n in (1, 2)]
    weed = [f"weed_{index}{part}" for index in range(len(BRIM_WEED)) for part in ("a", "b")]
    return [
        Chain(coat, stiffness=150.0, damping=7.0, gravity=0.6, limit=26.0, air=0.35),
        Chain(weed, stiffness=60.0, damping=4.0, gravity=1.0, limit=70.0, air=0.4, hang=0.7),
        Chain(["hook"], stiffness=90.0, damping=3.0, gravity=1.0, limit=50.0, air=0.2, hang=0.4),
        Chain(["hat"], stiffness=500.0, damping=9.0, gravity=0.2, limit=6.0, air=0.05),
    ]


def materials(scene):
    skin_rgb, skin_normal = tex.skin(31)
    coat_rgb, coat_normal, coat_rough = tex.coat(32)
    pot_rgb, pot_normal = tex.pot(34)
    scene.material(SKIN, scene.image("vodnik_skin", skin_rgb), scene.image("vodnik_skin_n", skin_normal, False),
                   roughness=0.26)
    coat = scene.material(COAT, scene.image("vodnik_coat", coat_rgb),
                          scene.image("vodnik_coat_n", coat_normal, False), roughness=0.7, double_sided=True)
    roughness_map(coat, scene.image("vodnik_coat_r", coat_rough, False))
    scene.material(HAT, scene.image("vodnik_hat", tex.hat(33)), roughness=0.82, double_sided=True)
    scene.material(POT, scene.image("vodnik_pot", pot_rgb), scene.image("vodnik_pot_n", pot_normal, False),
                   roughness=0.5)
    scene.material(SOULS, scene.image("vodnik_souls", tex.flat("#DDEBFF")), roughness=0.6,
                   emission=(0.62, 0.8, 1.0), strength=6.0, double_sided=True)
    scene.material(EYES, scene.image("vodnik_eyes", tex.eye(36)), roughness=0.08,
                   emission=(0.62, 0.7, 0.22), strength=0.8)
    scene.material(WEED, scene.image("vodnik_weed", tex.weed(35)), roughness=0.4, double_sided=True,
                   alpha_clip=True)


def roughness_map(material, image):
    """Drives a material's roughness from the green channel of an image (glTF packs roughness
    there), so wet patches shine while dry wool stays dull."""
    nodes = material.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    split = nodes.new("ShaderNodeSeparateColor")
    material.node_tree.links.new(texture.outputs["Color"], split.inputs["Color"])
    material.node_tree.links.new(split.outputs["Green"], nodes["Principled BSDF"].inputs["Roughness"])
