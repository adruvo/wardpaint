"""Turns a vodník pose (rotations, hip offset, hand and foot targets, scales) into bone bases.

Hands are placed relative to the shoulder joint, so the arms hang heavily wherever the body
leans; feet are planted in armature space and reached by two bone inverse kinematics; the
hook swings from the hand by its own rotation (and the rope's spring on top).
"""

import math

from mathutils import Matrix, Vector

from . import skeleton as sk

SIDES = (("_r", 1.0), ("_l", -1.0))
FOOT_DIRECTION = Vector((0.02, 0.24, -0.05)).normalized()
FOOT_LENGTH = Vector((0.02, 0.24, -0.05)).length
FEET = {"_r": Vector((0.22, 0.0, 0.08)), "_l": Vector((-0.22, 0.0, 0.08))}


def ankle_for(toe, pitch, sign=1.0):
    """The ankle that puts the toes at `toe` with the foot pitched by `pitch` degrees
    (negative lifts the heel)."""
    direction = Vector((FOOT_DIRECTION.x * sign, FOOT_DIRECTION.y, FOOT_DIRECTION.z))
    return toe - Matrix.Rotation(math.radians(pitch), 3, "X") @ direction * FOOT_LENGTH


def toe_of(ankle, sign=1.0):
    return ankle + Vector((FOOT_DIRECTION.x * sign, FOOT_DIRECTION.y, FOOT_DIRECTION.z)) * FOOT_LENGTH


def both(name, value):
    """Pose entries for a bone pair: `value` for the right, mirrored for the left."""
    x, y, z = value
    return {name + "_r": (x, y, z), name + "_l": (x, -y, -z)}


def hands(value):
    x, y, z = value
    return {"@hand_r": (x, y, z), "@hand_l": (-x, y, z)}


class Pose:
    """rotations: bone -> Euler degrees; hips: armature offset of the hips; hands: side ->
    wrist offset from where it hangs at rest (relative to the shoulder); feet: side ->
    (ankle position, foot pitch); scales: bone -> scale; hook: the direction the hook hangs
    or flies from the hand in armature space (None: as it hangs at rest)."""

    def __init__(self, rotations, hips=(0.0, 0.0, 0.0), hands=None, feet=None, scales=None, hook=None):
        self.rotations = rotations
        self.hips = Vector(hips)
        self.hands = hands or {}
        self.feet = feet or {}
        self.scales = scales or {}
        self.hook = hook


def planted():
    return {s: (FEET[s].copy(), 0.0) for s, _ in SIDES}


def solve(skeleton, pose):
    bases = {name: sk.basis(rotation, scale=pose.scales.get(name)) for name, rotation in pose.rotations.items()}
    for name, scale in pose.scales.items():
        if name not in bases:
            bases[name] = sk.basis(scale=scale)
    bases["hips"] = sk.basis(pose.rotations.get("hips", (0.0, 0.0, 0.0)),
                             location=sk.offset(skeleton, "hips", pose.hips))
    poses = sk.solve(skeleton, bases)
    for s, sign in SIDES:
        shoulder = poses["upper_arm" + s].translation
        hang = skeleton.head("hand" + s) - skeleton.head("upper_arm" + s)
        wrist = shoulder + hang + Vector(pose.hands.get(s, (0.0, 0.0, 0.0)))
        sk.two_bone(skeleton, bases, poses, "upper_arm" + s, "forearm" + s, wrist,
                    Vector((0.6 * sign, -1.0, -0.1)))
        ankle, pitch = pose.feet.get(s, (FEET[s], 0.0))
        sk.two_bone(skeleton, bases, poses, "thigh" + s, "shin" + s, Vector(ankle), Vector((0.2 * sign, 1.0, 0.0)))
        foot = Vector((FOOT_DIRECTION.x * sign, FOOT_DIRECTION.y, FOOT_DIRECTION.z))
        sk.aim(skeleton, bases, poses, "foot" + s, Matrix.Rotation(math.radians(pitch), 3, "X") @ foot)
    if pose.hook is not None:
        sk.solve(skeleton, bases, poses, "hand_r")
        sk.aim(skeleton, bases, poses, "hook", Vector(pose.hook))
    return bases
