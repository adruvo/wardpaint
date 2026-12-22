"""The wolf: a low long wedge, 0.9 m at the shoulder and 1.7 m from nose to tail base,
heavy in the head and shoulders, lean in the loins, on long legs. Winter fur, darker and
frosted along the back, with a shaggy neck ruff and cheek ruff that make the outline ragged.
Two small cold eye points. Faces +Y, origin on the ground under the middle of the body.
"""

from . import textures as tex
from .motion import Chain
from .skeleton import Skeleton

FUR = "wolf_fur"
MOUTH = "wolf_mouth"
EYES = "wolf_eyes"
LEATHER = (0.02, 0.22)
GUMS = (0.27, 0.47)
TEETH = (0.53, 0.97)
EYE_COLOUR = (0.78, 0.9, 1.0)
LEGS = ("front_r", "front_l", "hind_r", "hind_l")
# leg -> (upper, lower, foot, toe, pole direction)
CHAINS = {
    "front": ("upper_arm", "forearm", "front_foot", "front_toe", (0.0, -1.0, 0.0)),
    "hind": ("thigh", "shin", "hind_foot", "hind_toe", (0.0, 1.0, 0.0)),
}


def build_skeleton():
    s = Skeleton()
    s.add("root", None, (0, 0, 0), (0, 0.3, 0))
    s.add("hips", "root", (0, -0.66, 0.78), (0, -0.38, 0.8))
    s.add("spine", "hips", (0, -0.38, 0.8), (0, -0.02, 0.82))
    s.add("chest", "spine", (0, -0.02, 0.82), (0, 0.3, 0.83))
    s.add("hackles_1", "spine", (0, -0.2, 0.84), (0, -0.2, 0.96))
    s.add("hackles_2", "chest", (0, 0.14, 0.86), (0, 0.14, 0.98))
    s.add("neck", "chest", (0, 0.3, 0.83), (0, 0.5, 0.8))
    s.add("ruff", "neck", (0, 0.36, 0.7), (0, 0.38, 0.5))
    s.add("head", "neck", (0, 0.5, 0.8), (0, 0.7, 0.77))
    s.add("jaw", "head", (0, 0.57, 0.725), (0, 0.93, 0.69))
    s.add("eyes", "head", (0, 0.71, 0.835), (0, 0.75, 0.835), deform=False)
    s.mirror("ear", "head", (0.065, 0.585, 0.87), (0.1, 0.545, 1.0))
    s.add("tail_1", "hips", (0, -0.72, 0.78), (0, -0.82, 0.69))
    s.add("tail_2", "tail_1", (0, -0.82, 0.69), (0, -0.89, 0.57))
    s.add("tail_3", "tail_2", (0, -0.89, 0.57), (0, -0.93, 0.44))
    s.add("tail_4", "tail_3", (0, -0.93, 0.44), (0, -0.95, 0.32))
    s.mirror("scapula", "chest", (0.09, 0.3, 0.88), (0.13, 0.2, 0.62))
    s.mirror("upper_arm", "scapula{s}", (0.13, 0.2, 0.62), (0.12, 0.08, 0.38))
    s.mirror("forearm", "upper_arm{s}", (0.12, 0.08, 0.38), (0.11, 0.14, 0.13))
    s.mirror("front_foot", "forearm{s}", (0.11, 0.14, 0.13), (0.11, 0.17, 0.045))
    s.mirror("front_toe", "front_foot{s}", (0.11, 0.17, 0.045), (0.11, 0.255, 0.02))
    s.mirror("thigh", "hips", (0.11, -0.52, 0.72), (0.13, -0.38, 0.46))
    s.mirror("shin", "thigh{s}", (0.13, -0.38, 0.46), (0.12, -0.6, 0.24))
    s.mirror("hind_foot", "shin{s}", (0.12, -0.6, 0.24), (0.12, -0.56, 0.045))
    s.mirror("hind_toe", "hind_foot{s}", (0.12, -0.56, 0.045), (0.12, -0.475, 0.02))
    return s


def chains():
    return [
        Chain(["tail_1", "tail_2", "tail_3", "tail_4"], stiffness=130.0, damping=9.0, gravity=0.35, limit=30.0,
              air=0.15),
        Chain(["ear_r", "ear_l"], stiffness=500.0, damping=9.0, gravity=0.1, limit=22.0, air=0.05),
        Chain(["ruff"], stiffness=160.0, damping=6.0, gravity=0.5, limit=22.0, air=0.1),
    ]


def materials(scene):
    fur_rgb, fur_normal = tex.fur(21)
    scene.material(FUR, scene.image("wolf_fur", fur_rgb), scene.image("wolf_fur_n", fur_normal, False),
                   roughness=0.9)
    scene.material(MOUTH, scene.image("wolf_mouth", tex.mouth(22)), roughness=0.55)
    scene.material(EYES, roughness=0.3, base=(0.6, 0.7, 0.8), emission=EYE_COLOUR, strength=7.0)
