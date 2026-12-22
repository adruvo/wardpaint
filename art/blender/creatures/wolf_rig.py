"""Turns a wolf pose (rotations, hip offset, scales and paw targets) into bone bases.

A paw target is the tip of the toes (where the paw touches the ground), the pitch of the
toes (absolute: -16 lies flat on the ground) and the angle of the foot bone (metacarpus or
metatarsus) from vertical, positive with its lower end ahead. The legs reach the paws by
two bone inverse kinematics: elbows bend back, stifles forward.
"""

import math

from mathutils import Quaternion, Vector

from . import skeleton as sk
from .wolf_model import CHAINS, LEGS

TOE_FLAT = -16.0
FOOT_ANGLE = {"front": 19.0, "hind": 12.0}


def leg_parts(leg):
    kind, side = leg.split("_")
    return kind, "_" + side, 1.0 if side == "r" else -1.0


def toe_direction(pitch):
    return Vector((0.0, math.cos(math.radians(pitch)), math.sin(math.radians(pitch))))


def rest_tips(skeleton):
    tips = {}
    for leg in LEGS:
        kind, s, _ = leg_parts(leg)
        tips[leg] = skeleton.specs[CHAINS[kind][3] + s][2].copy()
    return tips


class Pose:
    """rotations: bone -> Euler degrees; hips: armature offset; scales: bone -> scale;
    paws: leg -> (toe tip position, toe pitch, foot angle); carry (0..1) moves the paw
    targets along with the chest (front legs) and hips (hind legs), for a body that
    falls over."""

    def __init__(self, rotations, hips=(0.0, 0.0, 0.0), paws=None, scales=None, carry=0.0):
        self.rotations = rotations
        self.hips = Vector(hips)
        self.paws = paws or {}
        self.scales = scales or {}
        self.carry = carry


def solve(skeleton, pose, tips):
    bases = {name: sk.basis(rotation, scale=pose.scales.get(name)) for name, rotation in pose.rotations.items()}
    for name, scale in pose.scales.items():
        if name not in bases:
            bases[name] = sk.basis(scale=scale)
    bases["hips"] = sk.basis(pose.rotations.get("hips", (0.0, 0.0, 0.0)),
                             location=sk.offset(skeleton, "hips", pose.hips))
    poses = sk.solve(skeleton, bases)
    for leg in LEGS:
        kind, s, sign = leg_parts(leg)
        upper, lower, foot, toe, pole = CHAINS[kind]
        tip, pitch, angle = pose.paws.get(leg, (tips[leg], TOE_FLAT, FOOT_ANGLE[kind]))
        tip = Vector(tip)
        toe_axis = toe_direction(pitch)
        foot_axis = Vector((0.0, math.sin(math.radians(angle)), -math.cos(math.radians(angle))))
        if pose.carry:
            anchor = "chest" if kind == "front" else "hips"
            moved = poses[anchor] @ skeleton.rest[anchor].inverted()
            tip = tip.lerp(moved @ tip, pose.carry)
            turn = Quaternion().slerp(moved.to_quaternion(), pose.carry)
            toe_axis = turn @ toe_axis
            foot_axis = turn @ foot_axis
        fetlock = tip - toe_axis * skeleton.length[toe + s]
        joint = fetlock - foot_axis * skeleton.length[foot + s]
        bend = Vector(pole) + Vector((0.15 * sign, 0.0, 0.0))
        sk.two_bone(skeleton, bases, poses, upper + s, lower + s, joint, bend)
        sk.aim(skeleton, bases, poses, foot + s, foot_axis)
        sk.aim(skeleton, bases, poses, toe + s, toe_axis)
    return bases
