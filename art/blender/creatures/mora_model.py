"""The mora: the nightmare that comes in by the keyhole and sits on the sleeper's chest.

A gaunt pale woman crawling on all fours, contorted: human proportions (a torso about
0.75 m long with the spine, ribs, shoulder blades and pelvis showing through the skin), arms
and legs of human length splayed out sideways, elbows and knees out and up beside the back, hands
and feet flat on the ground with long fingers. The head hangs low under the shoulders with
the face turned down to the ground; a curtain of very long pale hair falls from it to the
ground and hides the face, and more hair runs back over the shoulders and trails behind
her. In the shadow under the hair there are only two small cold eye points and a thin
mouth. Footprint about 1.6 x 1.1 m, back about 0.46 m at the hips, lower at the shoulders.
Faces +Y, origin on the ground under the middle of the torso, metres.
"""

import math

from mathutils import Vector

from . import mora_textures
from .motion import Chain
from .skeleton import Skeleton

SKIN = "mora_skin"
HAIR = "mora_hair"
EYES = "mora_eyes"
# The dark hollows (eye sockets, mouth) use the right end of the skin atlas.
HOLLOW_U = (0.88, 0.98)
SKIN_U = (0.0, 0.8)
LIMBS = ("front_r", "front_l", "hind_r", "hind_l")
X = Vector((1.0, 0.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def bend(start, end, upper, lower, pole):
    """Middle joint of a two bone limb from `start` to `end`, bent towards `pole`."""
    axis = end - start
    distance = min(axis.length, upper + lower - 1e-4)
    direction = axis.normalized()
    along = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
    height = math.sqrt(max(upper * upper - along * along, 0.0))
    out = pole - direction * pole.dot(direction)
    return start + direction * along + out.normalized() * height


# kind -> (shoulder or hip, wrist or ankle, knuckles or toe roots, upper length, lower
# length, pole of the elbow or knee, parent of the upper bone). The right side; the left
# mirrors it.
LIMB_SPECS = {
    "front": (Vector((0.15, 0.3, 0.38)), Vector((0.38, 0.42, 0.03)), Vector((0.43, 0.51, 0.013)),
              0.3, 0.27, Vector((1.0, -0.2, 0.6)), "chest"),
    "hind": (Vector((0.12, -0.3, 0.4)), Vector((0.4, -0.56, 0.04)), Vector((0.46, -0.68, 0.013)),
             0.42, 0.4, Vector((1.0, 0.3, 1.2)), "hips"),
}
POLES = {kind: spec[5] for kind, spec in LIMB_SPECS.items()}
# kind -> (shoulder or hip, elbow or knee, wrist or ankle, knuckles, parent of the upper bone)
JOINTS = {kind: (s, bend(s, w, a, b, pole), w, k, parent)
          for kind, (s, w, k, a, b, pole, parent) in LIMB_SPECS.items()}
# Fingers (and toes): spread round the hand's direction in degrees (positive towards the
# thumb, which for the right hand is the body's side), length.
FINGERS = {"front": ((62.0, 0.075), (22.0, 0.12), (6.0, 0.135), (-10.0, 0.125), (-26.0, 0.1)),
           "hind": ((24.0, 0.055), (10.0, 0.048), (-2.0, 0.045), (-14.0, 0.042), (-26.0, 0.036))}
FINGER_GAP = {"front": 0.012, "hind": 0.011}

# The head hangs face down: its own frame is X (across), F (where the face looks, pitched
# down) and U (the crown's way). HEAD_ROOT is the base of the skull on top of the neck.
HEAD_PITCH = 62.0
F = Vector((0.0, math.cos(math.radians(HEAD_PITCH)), -math.sin(math.radians(HEAD_PITCH))))
U = Vector((0.0, math.sin(math.radians(HEAD_PITCH)), math.cos(math.radians(HEAD_PITCH))))
HEAD_ROOT = Vector((0.0, 0.42, 0.33))


def head_point(a, f, u):
    return HEAD_ROOT + X * a + F * f + U * u


# Hair over the face: (across at the hairline, how far down the forehead, spread on the
# ground). It hangs from the front of the crown straight down past the face to the ground
# and lies there a little ahead.
CURTAIN = tuple((0.085 * math.sin(math.radians(a)), 0.5 + 0.5 * math.cos(math.radians(a)), a / 70.0)
                for a in (-80.0, -62.0, -45.0, -30.0, -15.0, 0.0, 15.0, 30.0, 45.0, 62.0, 80.0))
# Hair running back over the neck and shoulders: spread across (-1 .. 1).
BACK_HAIR = (-1.0, -0.72, -0.45, -0.2, 0.05, 0.3, 0.55, 0.8, 1.0)


def curtain_points(a, front, spread):
    """From the crown over the top of the skull (which faces forward, the head hanging),
    then straight down past the face to the ground, lying a little ahead there."""
    root = head_point(a * 0.85, 0.05 + 0.03 * front, 0.135 - 0.02 * abs(a) / 0.085)
    over = head_point(a * 1.15, 0.1 + 0.07 * front, 0.09 - 0.03 * (1.0 - front))
    hang = Vector((a * 2.0 + 0.03 * spread, over.y + 0.05, 0.0))
    return [root,
            over,
            Vector((hang.x * 0.85, hang.y, 0.24)),
            Vector((hang.x, hang.y + 0.03, 0.06)),
            Vector((hang.x + 0.1 * spread, hang.y + 0.17, 0.008))]


def back_points(s):
    """Joints of a strand from the back of the skull over the neck and down the back (the
    middle ones) or off the shoulders (the outer ones) to the ground behind or beside her."""
    side = abs(s)
    root = head_point(0.055 * s, 0.0 - 0.03 * side, 0.09 - 0.02 * side)
    if side < 0.6:
        return [root,
                Vector((0.07 * s, 0.32, 0.48)),
                Vector((0.1 * s, 0.08, 0.475)),
                Vector((0.12 * s, -0.2, 0.48)),
                Vector((0.14 * s, -0.45, 0.49)),
                Vector((0.17 * s, -0.64, 0.16)),
                Vector((0.2 * s, -0.86, 0.01))]
    return [root,
            Vector((0.11 * s, 0.3, 0.47)),
            Vector((0.21 * s, 0.17, 0.44)),
            Vector((0.29 * s, 0.02, 0.32)),
            Vector((0.35 * s, -0.12, 0.16)),
            Vector((0.4 * s, -0.3, 0.03)),
            Vector((0.43 * s, -0.55, 0.008))]


def hair_strands():
    """(chain name, joints) of every hair chain."""
    strands = [(f"veil_{n}", curtain_points(*spec)) for n, spec in enumerate(CURTAIN, 1)]
    strands += [(f"hair_{n}", back_points(s)) for n, s in enumerate(BACK_HAIR, 1)]
    return strands


def limb_parts(limb):
    kind, side = limb.split("_")
    return kind, "_" + side, 1.0 if side == "r" else -1.0


def flip(vector, sign):
    return Vector((vector.x * sign, vector.y, vector.z))


def finger_rest(kind, sign, index):
    """Base and tip of a finger at rest: from the knuckles along the spread, tip on the ground."""
    _, _, wrist, knuckles, _ = JOINTS[kind]
    wrist, knuckles = flip(wrist, sign), flip(knuckles, sign)
    spread, length = FINGERS[kind][index]
    flat = Vector((knuckles.x - wrist.x, knuckles.y - wrist.y, 0.0)).normalized()
    across = Vector((-flat.y, flat.x, 0.0))
    angle = math.radians(spread * sign)
    turned = Vector((flat.x * math.cos(angle) - flat.y * math.sin(angle),
                     flat.x * math.sin(angle) + flat.y * math.cos(angle), 0.0))
    count = len(FINGERS[kind])
    base = knuckles + across * FINGER_GAP[kind] * ((count - 1) / 2.0 - index) * sign
    if index == 0 and kind == "front":
        base = wrist.lerp(knuckles, 0.35) + across * 0.022 * sign
    drop = 0.004 - base.z
    reach = math.sqrt(max(length * length - drop * drop, 1e-6))
    return base, base + turned * reach + Vector((0.0, 0.0, drop))


def build_skeleton():
    s = Skeleton()
    s.add("root", None, (0, 0, 0), (0, 0.3, 0))
    s.add("hips", "root", (0, -0.36, 0.4), (0, -0.04, 0.39))
    s.add("chest", "hips", (0, -0.04, 0.39), (0, 0.27, 0.375))
    s.add("neck", "chest", (0, 0.27, 0.375), tuple(HEAD_ROOT))
    s.add("head", "neck", tuple(HEAD_ROOT), tuple(head_point(0.0, 0.2, 0.0)))
    s.add("jaw", "head", tuple(head_point(0.0, 0.05, -0.05)), tuple(head_point(0.0, 0.15, -0.105)))
    for kind, (shoulder, elbow, wrist, knuckles, parent) in JOINTS.items():
        s.mirror(f"{kind}_upper", parent, shoulder, elbow)
        s.mirror(f"{kind}_lower", f"{kind}_upper{{s}}", elbow, wrist)
        s.mirror(f"{kind}_hand", f"{kind}_lower{{s}}", wrist, knuckles)
        for side, sign in (("_r", 1.0), ("_l", -1.0)):
            for index in range(len(FINGERS[kind])):
                base, tip = finger_rest(kind, sign, index)
                s.add(f"{kind}_finger_{index + 1}{side}", f"{kind}_hand{side}", base, tip)
    for name, joints in hair_strands():
        for k in range(len(joints) - 1):
            s.add(f"{name}_{k + 1}", "head" if k == 0 else f"{name}_{k}", joints[k], joints[k + 1])
    return s


def chain_bones(name):
    joints = dict(hair_strands())[name]
    return [f"{name}_{k}" for k in range(1, len(joints))]


def chains():
    back = [bone for n in range(1, len(BACK_HAIR) + 1) for bone in chain_bones(f"hair_{n}")]
    veil = [bone for n in range(1, len(CURTAIN) + 1) for bone in chain_bones(f"veil_{n}")]
    return [
        Chain(back, stiffness=150.0, damping=13.0, gravity=0.5, limit=26.0, air=0.3, hang=0.15),
        Chain(veil, stiffness=110.0, damping=11.0, gravity=1.0, limit=40.0, air=0.25, hang=0.7),
    ]


def materials(scene):
    skin_rgb, skin_normal = mora_textures.skin(31)
    scene.material(SKIN, scene.image("mora_skin", skin_rgb), scene.image("mora_skin_n", skin_normal, False),
                   roughness=0.78)
    scene.material(HAIR, scene.image("mora_hair", mora_textures.hair(32)), roughness=0.38, double_sided=True,
                   alpha_clip=True)
    scene.material(EYES, scene.image("mora_eyes", mora_textures.eye_point()), roughness=0.3,
                   emission=(0.75, 0.88, 1.0), strength=4.0)
