"""Clips from key poses: tracks of numbers with easing, forward kinematics that turns "move this
bone like this in armature space" into bone poses, and baking every frame into an action.

A clip is a function of time that sets bones on a Pose. It runs at 100 frames per second, so
times like 0.06 s and 0.10 s fall on whole frames.
"""

import math

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

FPS = 100
HIDDEN = 1e-4


def ease(kind, f):
    """How a key is reached. out: fast in, slow out. back: out with an overshoot."""
    f = min(max(f, 0.0), 1.0)
    if kind == "linear":
        return f
    if kind == "in":
        return f * f * f
    if kind == "out":
        return 1 - (1 - f) ** 3
    if kind == "snap":
        return 1 - (1 - f) ** 5
    if kind == "back":
        s = 2.2
        g = f - 1
        return 1 + g * g * ((s + 1) * g + s)
    if kind == "hold":
        return 0.0 if f < 1 else 1.0
    return f * f * (3 - 2 * f)


class Track:
    """Keys of (time, values, easing). The easing of a key is how the motion arrives there."""

    def __init__(self, *keys):
        self.keys = [(k[0], tuple(k[1]), k[2] if len(k) > 2 else "smooth") for k in keys]

    def __call__(self, t):
        keys = self.keys
        if t <= keys[0][0]:
            return keys[0][1]
        for (t0, v0, _), (t1, v1, kind) in zip(keys, keys[1:]):
            if t <= t1:
                e = ease(kind, (t - t0) / (t1 - t0))
                return tuple(a + (b - a) * e for a, b in zip(v0, v1))
        return keys[-1][1]


class Path:
    """Keys of (time, placement, easing, world): a placement is given in some moving frame
    (the base passed at evaluation) unless world is true. Positions blend straight, turns by
    slerp."""

    def __init__(self, *keys):
        self.keys = [(k[0], k[1], k[2] if len(k) > 2 else "smooth", len(k) > 3 and k[3]) for k in keys]

    def at(self, t, base):
        placed = [(k[0], k[1] if k[3] else base @ k[1], k[2]) for k in self.keys]
        if t <= placed[0][0]:
            return placed[0][1]
        for (t0, a, _), (t1, b, kind) in zip(placed, placed[1:]):
            if t <= t1:
                return mix(a, b, ease(kind, (t - t0) / (t1 - t0)))
        return placed[-1][1]


def mix(a, b, f):
    """A placement between two placements."""
    spot = a.translation.lerp(b.translation, f)
    start = a.to_quaternion()
    step = start.rotation_difference(b.to_quaternion())
    spin = start @ Quaternion(step.axis, step.angle * f)
    return Matrix.Translation(spot) @ spin.to_matrix().to_4x4()


def turn(degrees, at=(0, 0, 0)):
    """A rotation in degrees (x, y, z order) about a point."""
    spin = Euler([math.radians(a) for a in degrees], "XYZ").to_matrix().to_4x4()
    return Matrix.Translation(at) @ spin @ Matrix.Translation(-Vector(at))


def move(offset, degrees=(0, 0, 0), pivot=(0, 0, 0)):
    return Matrix.Translation(offset) @ turn(degrees, pivot)


def within(frame, motion):
    """A motion given in a local frame, as a motion in armature space."""
    return frame @ motion @ frame.inverted()


class Pose:
    """One frame of a clip. Set parents before children; unset bones keep their rest."""

    def __init__(self, rig):
        self.rig = rig
        self.done = {}

    def _matrix(self, name):
        if name not in self.done:
            self.local(name, Matrix.Identity(4))
        return self.done[name][0]

    def _base(self, name):
        parent = self.rig.parent(name)
        rest = self.rig.rest(name)
        if parent is None:
            return rest
        return self._matrix(parent) @ self.rig.rest(parent).inverted() @ rest

    def local(self, name, basis):
        """A pose in the bone's own frame (rotation about its own axes, at its head)."""
        assert name not in self.done, name
        self.done[name] = (self._base(name) @ basis, basis)

    def world(self, name, motion):
        """A rigid motion in armature space applied to the bone's rest."""
        assert name not in self.done, name
        target = motion @ self.rig.rest(name)
        basis = self._base(name).inverted() @ target
        self.done[name] = (target, basis)

    def motion(self, name):
        """How a bone has moved from its rest, in armature space."""
        return self._matrix(name) @ self.rig.rest(name).inverted()

    def hide(self, name):
        self.local(name, Matrix.Diagonal((HIDDEN, HIDDEN, HIDDEN, 1.0)))

    def bases(self):
        for name in self.rig.order():
            self._matrix(name)
        return {name: basis for name, (_, basis) in self.done.items()}


def bake(rig, name, length, poser):
    """Keys every frame of a clip into an action of that name and stashes it on the rig."""
    target = rig.object
    target.animation_data_create()
    action = bpy.data.actions.new(name)
    target.animation_data.action = action
    last = {}
    frames = round(length * FPS)
    for frame in range(frames + 1):
        pose = Pose(rig)
        poser(pose, frame / FPS)
        for bone, basis in pose.bases().items():
            location, rotation, scale = basis.decompose()
            if bone in last and last[bone].dot(rotation) < 0:
                rotation = Quaternion(-rotation)
            last[bone] = rotation
            item = target.pose.bones[bone]
            item.location, item.rotation_quaternion, item.scale = location, rotation, scale
            for path in ("location", "rotation_quaternion", "scale"):
                item.keyframe_insert(path, frame=frame)
    track = target.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    target.animation_data.action = None
    for item in target.pose.bones:
        item.location, item.rotation_quaternion, item.scale = (0, 0, 0), (1, 0, 0, 0), (1, 1, 1)
