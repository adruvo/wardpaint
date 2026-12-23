"""Turns a striga pose (rotations, hip offset, wrist and ankle targets, the distaff's tilt)
into bone bases.

Wrists are placed relative to the shoulder joint, wherever the body leans, by two bone
inverse kinematics with the elbows bending out and back; ankles are placed in armature
space and the knees bend forward; the distaff is aimed by its own tilt from vertical, so
it stands upright in her fist whatever the hand does; the front of the skirt is pushed
out by a thigh that swings forward, so a stride never cuts through the cloth.
"""

import math

from mathutils import Matrix, Vector

from . import skeleton as sk
from .striga_model import SKIRT_CHAINS

SIDES = (("_r", 1.0), ("_l", -1.0))
FOOT_DIRECTION = Vector((0.0, 0.17, -0.07)).normalized()
FOOT_LENGTH = Vector((0.0, 0.17, -0.07)).length


class Pose:
    """rotations: bone -> Euler degrees; hips: armature offset of the hips;
    hands: side -> offset of the wrist from where it hangs at rest, relative to the shoulder;
    feet: side -> (ankle position, foot pitch in degrees, negative lifts the heel);
    poles: side -> elbow direction; distaff: (forward, sideways) tilt in degrees."""

    def __init__(self, rotations, hips=(0.0, 0.0, 0.0), hands=None, feet=None, poles=None, distaff=(0.0, 0.0)):
        self.rotations = rotations
        self.hips = Vector(hips)
        self.hands = hands or {}
        self.feet = feet or {}
        self.poles = poles or {}
        self.distaff = distaff


def rest_feet(skeleton):
    return {s: skeleton.head("foot" + s) for s, _ in SIDES}


def ankle_for(toe, pitch):
    """The ankle that puts the toes at `toe` with the foot pitched by `pitch` degrees."""
    return toe - Matrix.Rotation(math.radians(pitch), 3, "X") @ FOOT_DIRECTION * FOOT_LENGTH


def toe_of(ankle):
    return ankle + FOOT_DIRECTION * FOOT_LENGTH


def upright(forward, sideways):
    """The distaff's direction: up, tipped forward and to her right by the given degrees."""
    f = math.radians(forward)
    r = math.radians(sideways)
    return Vector((math.sin(r), math.sin(f), math.cos(f) * math.cos(r))).normalized()


def solve(skeleton, pose):
    bases = {name: sk.basis(rotation) for name, rotation in pose.rotations.items()}
    bases["hips"] = sk.basis(pose.rotations.get("hips", (0.0, 0.0, 0.0)),
                             location=sk.offset(skeleton, "hips", pose.hips))
    poses = sk.solve(skeleton, bases)
    for s, sign in SIDES:
        shoulder = poses["upper_arm" + s].translation
        hang = skeleton.head("hand" + s) - skeleton.head("upper_arm" + s)
        wrist = shoulder + hang + Vector(pose.hands.get(s, (0.0, 0.0, 0.0)))
        pole = Vector(pose.poles.get(s, (0.6 * sign, -1.0, 0.0)))
        sk.two_bone(skeleton, bases, poses, "upper_arm" + s, "forearm" + s, wrist, pole)
        sk.pose_one(skeleton, bases, poses, "hand" + s)
        ankle, pitch = pose.feet.get(s, (skeleton.head("foot" + s), 0.0))
        sk.two_bone(skeleton, bases, poses, "thigh" + s, "shin" + s, Vector(ankle), Vector((0.1 * sign, 1.0, 0.0)))
        sk.aim(skeleton, bases, poses, "foot" + s, Matrix.Rotation(math.radians(pitch), 3, "X") @ FOOT_DIRECTION)
    sk.aim(skeleton, bases, poses, "distaff", upright(*pose.distaff))
    push_skirt(skeleton, bases, poses, pose)
    return bases


def push_skirt(skeleton, bases, poses, pose):
    """The skirt chains in front of a thigh swing forward with it (the chains then hang from
    that pose as springs)."""
    swings = {}
    for s, _ in SIDES:
        thigh = poses["thigh" + s].to_3x3() @ Vector((0.0, 1.0, 0.0))
        swings[s] = math.degrees(math.atan2(thigh.y, -thigh.z))
    for n in range(SKIRT_CHAINS):
        azimuth = math.radians(360.0 * n / SKIRT_CHAINS)
        front = max(0.0, math.cos(azimuth))
        right = math.sin(azimuth)
        swing = swings["_r"] * max(0.0, 0.5 + right) + swings["_l"] * max(0.0, 0.5 - right)
        push = max(0.0, swing - 8.0) * 0.7 * front
        for name in (f"skirt_{n}_1", f"over_{n}"):
            x, y, z = pose.rotations.get(name, (0.0, 0.0, 0.0))
            bases[name] = sk.basis((x + push, y, z))
