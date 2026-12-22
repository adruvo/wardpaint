"""Clips: key poses with smooth interpolation, foot cycles that never slide, spring chains
for secondary motion, and the bake into actions (one NLA track per clip, so each action
exports as its own glTF animation).

A clip's pose function gives the basis of every bone at a time (the creature's rig does
the inverse kinematics). Chains (rag strips, straw, tails, ears, fur) are then simulated
on top: each bone's tip is a particle pulled towards where the bone would be if it were
stiff, with damping, gravity and the air that streams past a moving body. Loops are
simulated for a few cycles first and the small rest of the difference between the first
and the last frame is spread over the clip, so the loop has no seam.
"""

import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

from . import skeleton as rig
from .scene import FPS

SUBSTEPS = 4
GRAVITY = Vector((0.0, 0.0, -9.81))
DOWN = Vector((0.0, 0.0, -1.0))


class Chain:
    """Bones simulated as springs. `stiffness` in 1/s^2, `damping` in 1/s; `air` is how much
    the wind of the creature's own ground speed blows them back (1 = fully); `limit` caps the
    bend of each bone against the stiff pose in degrees; `hang` (0..1) turns the rest
    direction towards straight down, for cloth that must hang whatever the body does."""

    def __init__(self, bones, stiffness, damping, gravity=1.0, limit=80.0, air=1.0, hang=0.0):
        self.bones = bones
        self.stiffness = stiffness
        self.damping = damping
        self.gravity = gravity
        self.limit = math.radians(limit)
        self.air = air
        self.hang = hang


class Clip:
    def __init__(self, name, length, loop, pose, speed=0.0):
        self.name = name
        self.length = length
        self.loop = loop
        self.pose = pose
        self.speed = speed


def hermite(t, keys, period=None):
    """Smooth curve through (time, value) keys. Values are numbers or tuples. With a period
    the keys wrap around (the first key must be at 0 and is repeated at the period)."""
    times = [k[0] for k in keys]
    values = [np.asarray(k[1], dtype=float) for k in keys]
    if period is not None:
        t = t % period
        times = [times[-1] - period] + times + [period, period + times[1]]
        values = [values[-1]] + values + [values[0], values[1]]
    elif t <= times[0]:
        return values[0]
    elif t >= times[-1]:
        return values[-1]
    i = max(j for j in range(len(times) - 1) if times[j] <= t)
    t0, t1 = times[i], times[i + 1]
    span = t1 - t0
    s = (t - t0) / span

    def tangent(j):
        if j <= 0 or j >= len(times) - 1:
            return values[j] * 0.0
        return (values[j + 1] - values[j - 1]) / (times[j + 1] - times[j - 1]) * span

    m0, m1 = tangent(i), tangent(i + 1)
    s2, s3 = s * s, s * s * s
    return (2 * s3 - 3 * s2 + 1) * values[i] + (s3 - 2 * s2 + s) * m0 + (-2 * s3 + 3 * s2) * values[i + 1] + (s3 - s2) * m1


def key_poses(t, keys, period=None):
    """Interpolates key poses {bone: (x, y, z) degrees}; a bone missing in a key is at 0."""
    names = sorted({name for _, pose in keys for name in pose})
    result = {}
    for name in names:
        track = [(time, pose.get(name, (0.0, 0.0, 0.0))) for time, pose in keys]
        result[name] = tuple(hermite(t, track, period))
    return result


def smooth(s):
    s = max(0.0, min(1.0, s))
    return s * s * (3.0 - 2.0 * s)


def foot_cycle(phase, duty, contact, lift):
    """Where a foot is in its cycle, relative to its middle point under the body.
    Planted for `phase` in [0, duty): moves back from +contact/2 to -contact/2 at constant
    speed (the ground speed). Then swings forward, lifted up to `lift`, landing with the
    backward speed it will plant with. Returns (forward, up, stance 0..1 or None, swing 0..1)."""
    phase %= 1.0
    half = contact * 0.5
    if phase < duty:
        s = phase / duty
        return half - contact * s, 0.0, s, None
    s = (phase - duty) / (1.0 - duty)
    slope = -contact / duty * (1.0 - duty) * 0.6
    forward = hermite(s, [(0.0, -half), (1.0, half)])
    forward += (s * (1 - s) ** 2 + (s - 1) * s * s) * slope
    up = lift * math.sin(math.pi * s) ** 0.8 * (1.0 + 0.35 * math.sin(math.pi * s) * (1 - s))
    return float(forward), up, None, s


class Simulation:
    def __init__(self, skeleton, chains):
        self.skeleton = skeleton
        self.chain_of = {bone: chain for chain in chains for bone in chain.bones}
        self.state = {}

    def step(self, bases, dt, air, reset=False):
        """Bases of every bone with the chains moved on by `dt`."""
        skeleton = self.skeleton
        result = dict(bases)
        poses = {}
        for name in skeleton.order:
            chain = self.chain_of.get(name)
            parent = skeleton.specs[name][0]
            above = poses[parent] if parent else rig.IDENTITY
            unturned = above @ skeleton.relative[name] @ bases.get(name, rig.IDENTITY)
            if chain is None:
                poses[name] = unturned
                continue
            length = skeleton.length[name]
            head = unturned.translation
            target = unturned @ Vector((0.0, length, 0.0))
            if chain.hang:
                stiff = (target - head).normalized()
                target = head + stiff.slerp(DOWN, chain.hang, stiff) * length
            if reset or name not in self.state:
                self.state[name] = (target.copy(), target.copy())
            point, previous = self.state[name]
            drift = air * (dt * chain.air)
            moved = point + ((point - previous) - drift) * math.exp(-chain.damping * dt) + drift
            moved += (target - point) * chain.stiffness * dt * dt + GRAVITY * chain.gravity * dt * dt
            rigid = (unturned.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
            actual = moved - head
            actual = actual.normalized() if actual.length > 1e-6 else rigid
            turn = rigid.rotation_difference(actual)
            axis, angle = turn.to_axis_angle()
            if angle > chain.limit:
                turn = Quaternion(axis, chain.limit)
                actual = turn @ rigid
            self.state[name] = (head + actual * length, point)
            pose = Matrix.Translation(head) @ (turn.to_matrix() @ unturned.to_3x3()).to_4x4()
            poses[name] = pose
            result[name] = (above @ skeleton.relative[name]).inverted() @ pose
        return result


def clip_time(clip, t):
    return t % clip.length if clip.loop else min(t, clip.length)


def sample(skeleton, chains, clip):
    """Bases of every bone at every frame (frames 0..N inclusive)."""
    frames = round(clip.length * FPS)
    dt = 1.0 / (FPS * SUBSTEPS)
    air = Vector((0.0, -clip.speed, 0.0))
    simulation = Simulation(skeleton, chains)
    if clip.loop:
        cycles = max(2, math.ceil(4.0 / clip.length))
        for s in range(cycles * frames * SUBSTEPS):
            simulation.step(clip.pose(clip_time(clip, s * dt)), dt, air, reset=s == 0)
    else:
        for s in range(FPS * SUBSTEPS):
            simulation.step(clip.pose(0.0), dt, air, reset=s == 0)
    recorded = []
    for frame in range(frames + 1):
        t = frame / FPS
        recorded.append(simulation.step(clip.pose(clip_time(clip, t)), dt, air))
        for sub in range(1, SUBSTEPS):
            simulation.step(clip.pose(clip_time(clip, t + sub * dt)), dt, air)
    channels = {}
    for name in skeleton.order:
        track = []
        for bases in recorded:
            location, rotation, scale = bases.get(name, rig.IDENTITY).decompose()
            if track and track[-1][1].dot(rotation) < 0.0:
                rotation.negate()
            track.append((location, rotation, scale))
        channels[name] = track
    if clip.loop:
        for name in simulation.chain_of:
            close_loop(channels[name])
    return channels


def close_loop(track):
    """Spreads the difference between the last and the first rotation over the clip."""
    count = len(track) - 1
    last = track[-1][1]
    first = track[0][1]
    if last.dot(first) < 0.0:
        first = -first
    error = last.inverted() @ first
    for frame, (location, rotation, scale) in enumerate(track):
        share = Quaternion().slerp(error, frame / count)
        track[frame] = (location, rotation @ share, scale)


def bake(armature, skeleton, chains, clips):
    """One action per clip, each on its own NLA track named like the clip. Every clip keys
    location and rotation of every bone, and scale of every bone any clip scales, so
    blending between clips never leaves a bone behind."""
    data = armature.animation_data_create()
    sampled = [(clip, sample(skeleton, chains, clip)) for clip in clips]
    scaled = {name for _, channels in sampled for name, track in channels.items()
              if any(abs(c - 1.0) > 1e-4 for key in track for c in key[2])}
    for clip, channels in sampled:
        action = bpy.data.actions.new(clip.name)
        action.use_fake_user = True
        data.action = action
        for name, track in channels.items():
            write(action, armature, name, "location", [list(k[0]) for k in track])
            write(action, armature, name, "rotation_quaternion", [list(k[1]) for k in track])
            if name in scaled:
                write(action, armature, name, "scale", [list(k[2]) for k in track])
        data.action = None
        lane = data.nla_tracks.new()
        lane.name = clip.name
        strip = lane.strips.new(clip.name, 0, action)
        strip.name = clip.name
        print(f"CLIP {armature.name}/{clip.name}: {clip.length:.2f} s, {len(next(iter(channels.values()))) - 1} frames, loop={clip.loop}")


def write(action, armature, bone, prop, values):
    path = f'pose.bones["{bone}"].{prop}'
    for index in range(len(values[0])):
        curve = action.fcurve_ensure_for_datablock(armature, path, index=index, group_name=bone)
        curve.keyframe_points.add(len(values))
        flat = []
        for frame, value in enumerate(values):
            flat += [float(frame), float(value[index])]
        curve.keyframe_points.foreach_set("co", flat)
        curve.keyframe_points.foreach_set("interpolation", [1] * len(values))
        curve.update()
