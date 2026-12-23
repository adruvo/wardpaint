"""The bludička's clips. A pose is the light's offset (armature space), its pitch, roll and
yaw in degrees, its size, the face's pitch and yaw, and how far the ribbons flare out from
the trail (degrees) with a wave running down them. The ribbons are spring chains on top, so
every move of the light drags them.

The chest bone points up: +x tips the light back, so a lean forward is negative. The head
points forward: +x turns the face up. A ribbon bone points back and down: its flare is
turned into the rotation that swings its tip outward from the trail axis.
"""

import math

from . import skeleton as sk
from .bludicka_model import RIBBONS, ribbon_bones, ribbon_out
from .motion import Clip, hermite, smooth

MOVE_SPEED = 4.0
# offset (x, y, z), lean, roll, yaw, size, face pitch, face yaw, flare
NEUTRAL = {"at": (0.0, 0.0, 0.0), "lean": 0.0, "roll": 0.0, "yaw": 0.0, "size": 1.0, "look": 0.0, "turn": 0.0,
           "flare": 0.0}


def pose_with(**changes):
    pose = dict(NEUTRAL)
    pose.update(changes)
    return pose


def keyed(t, keys):
    """Interpolates key poses (time, pose dict) smoothly."""
    names = NEUTRAL.keys()
    return {name: hermite(t, [(time, pose[name]) for time, pose in keys]) for name in names}


def solve(skeleton, pose, wave=0.0, phase=0.0):
    """Bone bases for a pose. `wave` (degrees) runs a ripple down each ribbon at `phase`."""
    size = float(pose["size"])
    bases = {
        "chest": sk.basis((float(pose["lean"]), float(pose["yaw"]), float(pose["roll"])),
                          location=sk.offset(skeleton, "chest", tuple(float(c) for c in pose["at"])),
                          scale=(size, size, size)),
        "head": sk.basis((float(pose["look"]), 0.0, float(pose["turn"]))),
    }
    flare = float(pose["flare"])
    for index, (azimuth, _) in enumerate(RIBBONS):
        x, z = ribbon_out(azimuth)
        for k, name in enumerate(ribbon_bones(index)):
            out = flare if k == 0 else flare * 0.25
            ripple = wave * (0.5 + 0.2 * k) * math.sin(phase - 1.3 * k + index * 1.7)
            sideways = wave * 0.6 * math.cos(phase - 1.1 * k + index)
            bases[name] = sk.basis((-z * out + ripple, 0.0, -x * out + sideways))
    return bases


def idle(skeleton):
    length = 2.0

    def pose(t):
        w = 2.0 * math.pi * t / length
        values = pose_with(at=(0.02 * math.sin(w), 0.01 * math.sin(2 * w + 0.5), 0.035 * math.sin(w + 0.3)),
                           lean=4.0 * math.sin(w - 0.6), roll=5.0 * math.sin(w + 1.1), yaw=8.0 * math.sin(w),
                           size=1.0 + 0.05 * math.sin(2 * w), look=4.0 * math.sin(w + 0.8),
                           turn=12.0 * math.sin(w - 0.4), flare=6.0 + 4.0 * math.sin(2 * w))
        return solve(skeleton, values, wave=8.0, phase=w)

    return Clip("idle", length, True, pose)


def move(skeleton):
    length = 0.8

    def pose(t):
        w = 2.0 * math.pi * t / length
        values = pose_with(at=(0.015 * math.sin(w), 0.0, 0.025 * math.sin(2 * w)), lean=-16.0 + 3.0 * math.sin(2 * w),
                           roll=6.0 * math.sin(w), size=1.0 + 0.04 * math.sin(2 * w + 1.0), look=8.0,
                           turn=4.0 * math.sin(w), flare=-4.0)
        return solve(skeleton, values, wave=12.0, phase=2 * w)

    return Clip("move", length, True, pose, speed=MOVE_SPEED)


def windup(skeleton):
    drawn = pose_with(at=(0.0, -0.03, -0.02), lean=8.0, size=0.72, look=10.0, flare=-12.0)
    swell = pose_with(at=(0.0, -0.05, 0.03), lean=12.0, size=1.38, look=26.0, flare=32.0)
    keys = [(0.0, NEUTRAL), (0.18, drawn), (0.45, swell), (0.5, swell)]

    def pose(t):
        shiver = smooth((t - 0.2) / 0.25)
        return solve(skeleton, keyed(t, keys), wave=6.0 + 16.0 * shiver, phase=2.0 * math.pi * 9.0 * t)

    return Clip("windup", 0.5, False, pose)


def attack(skeleton):
    swell = pose_with(at=(0.0, -0.05, 0.03), lean=12.0, size=1.38, look=26.0, flare=32.0)
    spit = pose_with(at=(0.0, 0.14, 0.0), lean=-24.0, size=0.82, look=-6.0, flare=20.0)
    keys = [(0.0, swell), (0.06, spit), (0.18, pose_with(at=(0.0, 0.05, 0.0), lean=-8.0, size=0.95, flare=8.0)),
            (0.3, NEUTRAL)]
    return Clip("attack", 0.3, False, lambda t: solve(skeleton, keyed(t, keys), wave=10.0, phase=30.0 * t))


def hit(skeleton):
    jolt = pose_with(at=(0.03, -0.09, 0.04), lean=22.0, roll=-14.0, size=0.85, look=18.0, turn=-16.0, flare=20.0)
    keys = [(0.0, NEUTRAL), (0.05, jolt), (0.25, NEUTRAL)]
    return Clip("hit", 0.25, False, lambda t: solve(skeleton, keyed(t, keys), wave=14.0, phase=40.0 * t))


def stagger(skeleton):
    def pose(t):
        fade = math.exp(-t / 0.28)
        w = 2.0 * math.pi * 3.0 * t
        values = pose_with(at=(0.06 * fade * math.sin(w), -0.08 * fade, 0.04 * fade * math.sin(w * 0.5)),
                           lean=26.0 * fade * math.sin(w + 0.4), roll=30.0 * fade * math.sin(w),
                           yaw=24.0 * fade * math.cos(w), size=1.0 - 0.15 * fade, look=20.0 * fade,
                           turn=-20.0 * fade * math.sin(w), flare=22.0 * fade)
        return solve(skeleton, values, wave=20.0 * fade + 4.0, phase=w)

    return Clip("stagger", 0.7, False, pose)


def death(skeleton):
    flash = pose_with(at=(0.0, -0.04, 0.03), lean=18.0, size=1.32, look=30.0, flare=36.0)
    shudder = pose_with(at=(0.02, -0.05, 0.0), lean=-10.0, roll=20.0, size=0.9, look=-10.0, turn=18.0, flare=42.0)
    gone = pose_with(at=(0.0, -0.03, -0.06), lean=-30.0, roll=-25.0, size=0.15, look=-20.0, flare=48.0)
    keys = [(0.0, NEUTRAL), (0.04, flash), (0.1, shudder), (0.6, gone)]

    def pose(t):
        return solve(skeleton, keyed(t, keys), wave=20.0, phase=2.0 * math.pi * 11.0 * t)

    return Clip("death", 0.6, False, pose)


def pinned(skeleton):
    length = 1.0

    def pose(t):
        w = 2.0 * math.pi * t / length
        jerk = math.sin(3 * w) * math.sin(5 * w + 0.7)
        values = pose_with(at=(0.012 * math.sin(7 * w), 0.0, 0.01 * math.sin(9 * w)), lean=10.0 * jerk,
                           roll=18.0 * math.sin(4 * w), yaw=14.0 * math.sin(3 * w + 1.0),
                           size=0.92 + 0.08 * math.sin(6 * w), look=14.0 + 10.0 * math.sin(5 * w),
                           turn=26.0 * math.sin(2 * w), flare=22.0 + 10.0 * math.sin(3 * w))
        return solve(skeleton, values, wave=22.0, phase=6 * w)

    return Clip("pinned", length, True, pose)


def clips(skeleton):
    return [idle(skeleton), move(skeleton), windup(skeleton), attack(skeleton), hit(skeleton), stagger(skeleton),
            death(skeleton), pinned(skeleton)]
