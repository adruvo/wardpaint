"""Turns a mora pose (rotations, hip offset, limb targets, how firmly each hand grips, the
body's scale) into bone bases.

Each limb reaches its wrist or ankle target by two bone inverse kinematics with the elbow
or knee bent up and out, high over the back. The hand points along its rest
direction pitched down by the pose's hand angle; a gripping hand lays its fingers on the
surface (z = 0), a lifted one curls them under. The body's scale is applied last, round
the origin, so the emerge clip can squeeze the whole creature into a thin bundle.
"""

import math

from mathutils import Matrix, Quaternion, Vector

from . import skeleton as sk
from .mora_model import FINGERS, JOINTS, LIMBS, POLES, flip, limb_parts

SURFACE = 0.004


class Pose:
    """rotations: bone -> Euler degrees; hips: armature offset of the hips; tips: limb ->
    wrist or ankle position; grip: limb -> 0 (lifted, fingers curled) .. 1 (fingers on the
    surface); hand: limb -> extra pitch of the hand down in degrees; lift: limb -> finger
    index -> lift of that finger tip in metres; scale: the whole body's (x, y, z) scale;
    carry: 0..1 moves the targets along with the chest (front) and hips (hind)."""

    def __init__(self, rotations, hips=(0.0, 0.0, 0.0), tips=None, grip=None, hand=None, lift=None,
                 scale=None, carry=0.0):
        self.rotations = rotations
        self.hips = Vector(hips)
        self.tips = tips or {}
        self.grip = grip or {}
        self.hand = hand or {}
        self.lift = lift or {}
        self.scale = scale
        self.carry = carry


def rest_tips():
    return {limb: flip(JOINTS[limb_parts(limb)[0]][2], limb_parts(limb)[2]) for limb in LIMBS}


def hand_direction(limb, pitch):
    kind, _, sign = limb_parts(limb)
    _, _, wrist, knuckles, _ = JOINTS[kind]
    rest = flip(knuckles - wrist, sign).normalized()
    flat = Vector((rest.x, rest.y, 0.0)).normalized()
    angle = math.atan2(-rest.z, Vector((rest.x, rest.y)).length) + math.radians(pitch)
    return flat * math.cos(angle) + Vector((0.0, 0.0, -math.sin(angle)))


def solve(skeleton, pose):
    bases = {name: sk.basis(rotation) for name, rotation in pose.rotations.items()}
    bases["hips"] = sk.basis(pose.rotations.get("hips", (0.0, 0.0, 0.0)),
                             location=sk.offset(skeleton, "hips", pose.hips))
    poses = sk.solve(skeleton, bases)
    tips = rest_tips()
    for limb in LIMBS:
        kind, s, sign = limb_parts(limb)
        tip = Vector(pose.tips.get(limb, tips[limb]))
        direction = hand_direction(limb, pose.hand.get(limb, 0.0))
        if pose.carry:
            anchor = "chest" if kind == "front" else "hips"
            moved = poses[anchor] @ skeleton.rest[anchor].inverted()
            tip = tip.lerp(moved @ tip, pose.carry)
            direction = Quaternion().slerp(moved.to_quaternion(), pose.carry) @ direction
        pole = flip(POLES[kind], sign)
        sk.two_bone(skeleton, bases, poses, f"{kind}_upper{s}", f"{kind}_lower{s}", tip, pole)
        sk.aim(skeleton, bases, poses, f"{kind}_hand{s}", direction)
        fingers(skeleton, bases, poses, limb, pose.grip.get(limb, 1.0), pose.lift.get(limb, {}))
    if pose.scale is not None:
        bases["root"] = Matrix.Diagonal((*pose.scale, 1.0))
    return bases


def fingers(skeleton, bases, poses, limb, grip, lifts):
    """Lays each finger along its spread onto the surface (grip 1) or curls it under the
    hand (grip 0); a lifted finger taps up from the surface."""
    kind, s, sign = limb_parts(limb)
    hand = poses[f"{kind}_hand{s}"].to_3x3() @ Vector((0.0, 1.0, 0.0))
    flat = Vector((hand.x, hand.y, 0.0))
    flat = flat.normalized() if flat.length > 1e-4 else Vector((sign, 0.0, 0.0))
    for index, (spread, length) in enumerate(FINGERS[kind]):
        bone = f"{kind}_finger_{index + 1}{s}"
        sk.pose_one(skeleton, bases, poses, bone)
        base = poses[bone].translation
        turned = Quaternion(Vector((0.0, 0.0, 1.0)), math.radians(spread * sign)) @ flat
        drop = max(-0.9 * length, SURFACE + lifts.get(index, 0.0) - base.z)
        laid = turned * math.sqrt(max(length * length - drop * drop, 1e-6)) + Vector((0.0, 0.0, drop))
        curled = (turned * 0.25 + hand * 0.4 + Vector((0.0, 0.0, -1.0))).normalized() * length
        sk.aim(skeleton, bases, poses, bone, laid.lerp(curled, 1.0 - grip))
