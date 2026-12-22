"""Turns a bubák pose (rotations, hip offset, hand and foot targets) into bone bases.

Hands are placed relative to the shoulder joint wherever the body leans (so arms dangle
instead of turning with the chest); feet are planted in armature space; the front straw
sheaves are pushed by the thighs so the legs never cut through the skirt.
"""

import math

from mathutils import Matrix, Vector

from . import skeleton as sk

SIDES = (("_r", 1.0), ("_l", -1.0))
FOOT_DIRECTION = Vector((0.0, 0.2, -0.06)).normalized()


FOOT_LENGTH = 0.209


def ankle_for(toe, pitch):
    """The ankle that puts the toes at `toe` with the foot pitched by `pitch` degrees
    (negative lifts the heel), so a rolling foot pivots on its toes, not into the ground."""
    return toe - Matrix.Rotation(math.radians(pitch), 3, "X") @ FOOT_DIRECTION * FOOT_LENGTH


def toe_of(ankle):
    return ankle + FOOT_DIRECTION * FOOT_LENGTH


def both(name, value):
    """Pose entries for a bone pair: `value` for the right, mirrored for the left."""
    x, y, z = value
    return {name + "_r": (x, y, z), name + "_l": (x, -y, -z)}


def hands(value):
    x, y, z = value
    return {"@hand_r": (x, y, z), "@hand_l": (-x, y, z)}


class Pose:
    """What a clip asks for at one moment.
    rotations: bone -> Euler degrees; hips: armature offset of the hips;
    hands: side -> offset of the wrist from where it hangs at rest (relative to the shoulder);
    poles: side -> elbow direction; feet: side -> (ankle position, foot pitch in degrees)."""

    def __init__(self, rotations, hips=(0.0, 0.0, 0.0), hands=None, feet=None, poles=None):
        self.rotations = rotations
        self.hips = Vector(hips)
        self.hands = hands or {}
        self.feet = feet or {}
        self.poles = poles or {}


def rest_feet(skeleton):
    return {s: skeleton.head("foot" + s) for s, _ in SIDES}


def solve(skeleton, pose):
    bases = {name: sk.basis(rotation) for name, rotation in pose.rotations.items()}
    bases["hips"] = sk.basis(pose.rotations.get("hips", (0.0, 0.0, 0.0)),
                             location=sk.offset(skeleton, "hips", pose.hips))
    poses = sk.solve(skeleton, bases)
    for s, sign in SIDES:
        shoulder = poses["upper_arm" + s].translation
        hang = skeleton.head("hand" + s) - skeleton.head("upper_arm" + s)
        wrist = shoulder + hang + Vector(pose.hands.get(s, (0.0, 0.0, 0.0)))
        pole = Vector(pose.poles.get(s, (0.45 * sign, -1.0, -0.2)))
        sk.two_bone(skeleton, bases, poses, "upper_arm" + s, "forearm" + s, wrist, pole)
        ankle, pitch = pose.feet.get(s, (skeleton.head("foot" + s), 0.0))
        sk.two_bone(skeleton, bases, poses, "thigh" + s, "shin" + s, Vector(ankle), Vector((0.15 * sign, 1.0, 0.0)))
        sk.aim(skeleton, bases, poses, "foot" + s, Matrix.Rotation(math.radians(pitch), 3, "X") @ FOOT_DIRECTION)
        thigh = poses["thigh" + s].to_3x3() @ Vector((0.0, 1.0, 0.0))
        swing = math.degrees(math.atan2(thigh.y, -thigh.z))
        for letter, forward, backward in (("a", 0.8, 0.1), ("b", 0.4, 0.2), ("c", 0.1, 0.4), ("d", 0.0, 0.5)):
            name = f"skirt_{letter}1{s}"
            push = max(0.0, swing - 6.0) * forward + min(0.0, swing + 6.0) * backward
            x, y, z = pose.rotations.get(name, (0.0, 0.0, 0.0))
            bases[name] = sk.basis((x + push, y, z))
    return bases
