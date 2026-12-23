"""The vodník's clips. Key poses are dicts of bone rotations (Euler degrees) plus "@hips"
(hip offset), "@hand_r" / "@hand_l" (wrist offsets from where they hang) and "@swell" (how
much the belly fills with water: the spine widens, the chest gives it back so arms and head
keep their size). Feet are planted, stepped or cycled without sliding at the ground speed.

Up-pointing bones (hips, spine, chest, neck, head) lean back with +x, twist with y and tilt
with z; the jaw (pointing forward) opens with -x; the hook hangs from the hand and is aimed
by a direction when he swings or throws it.
"""

import math

from mathutils import Vector

from .motion import Clip, foot_cycle, hermite, key_poses, smooth
from .vodnik_rig import FEET, Pose, ankle_for, both, hands, planted, solve, toe_of

WALK_SPEED = 4.0

NEUTRAL = {
    "spine": (4.0, 0.0, 0.0), "chest": (-3.0, 0.0, 0.0), "neck": (-10.0, 0.0, 0.0), "head": (8.0, 0.0, 0.0),
    "jaw": (-2.0, 0.0, 0.0), **both("shoulder", (0.0, 0.0, -4.0)),
    "@hips": (0.0, 0.0, -0.02), **hands((0.02, 0.02, 0.0)), "@swell": (0.0, 0.0, 0.0),
}
FILLED = {
    "spine": (12.0, 0.0, 0.0), "chest": (10.0, 0.0, 0.0), "neck": (-6.0, 0.0, 0.0), "head": (-12.0, 0.0, 0.0),
    "jaw": (0.0, 0.0, 0.0), **both("shoulder", (-6.0, 0.0, 6.0)),
    "@hips": (0.0, -0.06, -0.06), "@hand_r": (-0.3, 0.38, 0.5), "@hand_l": (0.3, 0.38, 0.5),
    "@swell": (1.0, 0.0, 0.0),
}


def merge(*parts):
    result = {}
    for part in parts:
        result.update(part)
    return result


def make_pose(values, feet=None, hook=None):
    rotations = {k: v for k, v in values.items() if not k.startswith("@")}
    swell = values.get("@swell", (0.0, 0.0, 0.0))[0]
    width = 1.0 + 0.14 * swell
    scales = {"spine": (width, 1.0, width), "chest": (1.0 / width, 1.0, 1.0 / width),
              "jaw": (1.0 + 0.16 * swell, 1.0, 1.0 + 0.1 * swell)}
    hand = {s: values.get("@hand" + s, (0.0, 0.0, 0.0)) for s in ("_r", "_l")}
    return Pose(rotations, values.get("@hips", (0.0, 0.0, 0.0)), hand, feet or planted(), scales, hook)


def step(t, start, end, side, a, b, lift):
    """A foot moved from ankle `a` to ankle `b` between two times, lifted on the way."""
    sign = 1.0 if side == "_r" else -1.0
    s = smooth((t - start) / (end - start))
    toe = toe_of(a, sign).lerp(toe_of(b, sign), s)
    toe.z += lift * math.sin(math.pi * s)
    pitch = -20.0 * math.sin(math.pi * min(1.0, s * 1.4)) if 0.0 < s < 1.0 else 0.0
    return ankle_for(toe, pitch, sign), pitch


def idle(skeleton):
    length = 2.4

    def pose(t):
        w = 2.0 * math.pi * t / length
        breath = math.sin(w)
        gulp = max(0.0, math.sin(2 * w + 0.8)) ** 8
        values = merge(NEUTRAL, {
            "hips": (0.0, 2.0 * math.sin(w - 0.4), 1.5 * math.sin(w)),
            "spine": (4.0 + 1.5 * breath, 0.0, -1.5 * math.sin(w)),
            "chest": (-3.0 - 2.0 * breath, 2.0 * math.sin(w - 0.5), 0.0),
            "neck": (-10.0 + 2.0 * math.sin(w - 0.6), 4.0 * math.sin(w - 0.9), 0.0),
            "head": (8.0 - 2.0 * math.sin(w - 1.0), 10.0 * math.sin(w - 1.2), 3.0 * math.sin(w - 1.4)),
            "jaw": (-2.0 - 7.0 * gulp, 0.0, 0.0),
            "hook": (6.0 * math.sin(w + 1.0), 0.0, 5.0 * math.sin(w)),
            "@hips": (0.025 * math.sin(w), 0.0, -0.02 + 0.006 * math.sin(2 * w)),
            "@hand_r": (0.02, 0.02 + 0.03 * math.sin(w - 0.7), 0.01),
            "@hand_l": (-0.02, 0.02 + 0.03 * math.sin(w + 0.4), 0.01),
            "@swell": (0.25 + 0.25 * breath, 0.0, 0.0),
        })
        return solve(skeleton, make_pose(values))

    return Clip("idle", length, True, pose)


def gait(t, cycle, duty, speed, lift):
    """A heavy bounding lope: short legs, a moment in the air between the steps."""
    contact = speed * duty * cycle
    feet = {}
    for s, sign, shift in (("_r", 1.0, 0.0), ("_l", -1.0, 0.5)):
        along, up, stance, swing = foot_cycle(t / cycle + shift, duty, contact, lift)
        if stance is not None:
            pitch = -26.0 * smooth((stance - 0.6) / 0.4)
        else:
            pitch = float(hermite(swing, [(0.0, -26.0), (0.45, -10.0), (0.85, 10.0), (1.0, 0.0)]))
        toe = toe_of(Vector((FEET[s].x, 0.04 + along, FEET[s].z)), sign) + Vector((0.0, 0.0, up))
        feet[s] = (ankle_for(toe, pitch, sign), pitch)
    return feet


def move(skeleton):
    length = 0.44
    duty = 0.36

    def pose(t):
        p = 2.0 * math.pi * t / length
        bounce = math.cos(2 * (p - 2 * math.pi * 0.27))
        values = merge(NEUTRAL, {
            "hips": (0.0, 9.0 * math.sin(p), 8.0 * math.cos(p - 1.2)),
            "spine": (-10.0 + 3.0 * bounce, -4.0 * math.sin(p), -4.0 * math.cos(p - 1.2)),
            "chest": (-6.0 - 3.0 * bounce, -6.0 * math.sin(p - 0.4), -3.0 * math.cos(p - 1.5)),
            "neck": (-2.0, 4.0 * math.sin(p - 0.8), 0.0),
            "head": (10.0 - 4.0 * bounce, 6.0 * math.sin(p - 1.4), 4.0 * math.cos(p - 1.0)),
            "jaw": (-6.0 - 4.0 * max(0.0, bounce), 0.0, 0.0),
            "hook": (-20.0 + 12.0 * math.sin(p), 0.0, 10.0 * math.cos(p)),
            "@hips": (0.04 * math.cos(p - 1.2), 0.0, -0.085 + 0.04 * bounce),
            "@hand_r": (0.06, 0.08 - 0.18 * math.sin(p), 0.12 + 0.06 * math.cos(2 * p)),
            "@hand_l": (-0.06, 0.08 + 0.18 * math.sin(p), 0.12 + 0.06 * math.cos(2 * p)),
            "@swell": (0.3, 0.0, 0.0),
        })
        return solve(skeleton, make_pose(values, gait(t, length, duty, WALK_SPEED, 0.16)))

    return Clip("move", length, True, pose, speed=WALK_SPEED)


def windup(skeleton):
    gather = merge(NEUTRAL, {"spine": (6.0, 0.0, 0.0), "chest": (4.0, 0.0, 0.0), "head": (-2.0, 0.0, 0.0),
                             "@hand_r": (-0.15, 0.2, 0.3), "@hand_l": (0.15, 0.2, 0.3), "@swell": (0.5, 0.0, 0.0),
                             "@hips": (0.0, -0.03, -0.04)})
    peak = merge(FILLED, {"spine": (14.0, 0.0, 0.0), "head": (-14.0, 0.0, 0.0), "@swell": (1.15, 0.0, 0.0)})
    keys = [(0.0, NEUTRAL), (0.18, gather), (0.48, FILLED), (0.6, peak)]
    back = FEET["_r"] + Vector((0.03, -0.22, 0.0))

    def pose(t):
        feet = planted()
        feet["_r"] = step(t, 0.05, 0.3, "_r", FEET["_r"], back, 0.08)
        return solve(skeleton, make_pose(key_poses(t, keys), feet))

    return Clip("windup", 0.6, False, pose)


def braced():
    back = FEET["_r"] + Vector((0.03, -0.22, 0.0))
    return {"_r": (back, 0.0), "_l": (FEET["_l"], 0.0)}


def attack(skeleton):
    start = merge(FILLED, {"spine": (14.0, 0.0, 0.0), "head": (-14.0, 0.0, 0.0), "@swell": (1.15, 0.0, 0.0)})
    spit = merge(NEUTRAL, {"spine": (-12.0, 0.0, 0.0), "chest": (-14.0, 0.0, 0.0), "neck": (-18.0, 0.0, 0.0),
                           "head": (14.0, 0.0, 0.0), "jaw": (-38.0, 0.0, 0.0), **both("shoulder", (4.0, 0.0, -8.0)),
                           "@hips": (0.0, 0.1, -0.08), "@hand_r": (-0.12, 0.55, 0.45), "@hand_l": (0.12, 0.55, 0.45),
                           "@swell": (-0.3, 0.0, 0.0)})
    hold = merge(spit, {"jaw": (-34.0, 0.0, 0.0), "head": (12.0, 0.0, 0.0), "@swell": (-0.4, 0.0, 0.0)})
    settle = merge(NEUTRAL, {"spine": (-2.0, 0.0, 0.0), "jaw": (-10.0, 0.0, 0.0), "@hips": (0.0, 0.05, -0.05),
                             "@swell": (0.0, 0.0, 0.0)})
    keys = [(0.0, start), (0.08, spit), (0.28, hold), (0.5, settle)]
    return Clip("attack", 0.5, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys), braced())))


def hook_windup(skeleton):
    """The right arm goes up and the hook whirls round over his head on its rope, twice."""
    raise_arm = merge(NEUTRAL, {"spine": (6.0, -8.0, 4.0), "chest": (4.0, -10.0, 4.0), "head": (2.0, 6.0, 0.0),
                                "shoulder_r": (-10.0, 0.0, 24.0), "@hand_r": (-0.08, 0.0, 1.02),
                                "@hand_l": (0.1, 0.25, 0.25), "@hips": (0.0, -0.03, -0.05)})
    keys = [(0.0, NEUTRAL), (0.2, raise_arm), (0.7, raise_arm)]

    def pose(t):
        values = key_poses(t, keys)
        circle = smooth(t / 0.2)
        angle = 2.0 * math.pi * 2.0 * t / 0.7
        x, y, z = values["@hand_r"]
        values["@hand_r"] = (x + 0.06 * math.cos(angle) * circle, y + 0.06 * math.sin(angle) * circle, z)
        whirl = Vector((math.cos(angle), math.sin(angle), -0.25)).normalized()
        hook = Vector((0.0, 0.1, -1.0)).lerp(whirl, circle)
        return solve(skeleton, make_pose(values, hook=hook))

    return Clip("hook_windup", 0.7, False, pose)


def hook(skeleton):
    """The throw at full stretch, then both hands haul the rope back to the chest."""
    overhead = merge(NEUTRAL, {"spine": (6.0, -8.0, 4.0), "chest": (4.0, -10.0, 4.0), "head": (2.0, 6.0, 0.0),
                               "shoulder_r": (-10.0, 0.0, 24.0), "@hand_r": (-0.08, 0.0, 1.02),
                               "@hand_l": (0.1, 0.25, 0.25), "@hips": (0.0, -0.03, -0.05)})
    throw = merge(NEUTRAL, {"spine": (-14.0, 8.0, 0.0), "chest": (-10.0, 10.0, 0.0), "head": (10.0, -4.0, 0.0),
                            "jaw": (-14.0, 0.0, 0.0), "@hand_r": (-0.12, 0.7, 0.62), "@hand_l": (0.2, 0.3, 0.3),
                            "@hips": (0.0, 0.12, -0.08)})
    haul = merge(NEUTRAL, {"spine": (14.0, 0.0, 0.0), "chest": (8.0, 0.0, 0.0), "head": (0.0, 0.0, 0.0),
                           "jaw": (-6.0, 0.0, 0.0), "@hand_r": (-0.22, 0.2, 0.5), "@hand_l": (0.22, 0.32, 0.5),
                           "@hips": (0.0, -0.08, -0.07)})
    keys = [(0.0, overhead), (0.12, throw), (0.25, throw), (0.45, haul), (0.6, haul)]
    forward = Vector((0.0, 1.0, 0.15))

    def pose(t):
        aim = Vector((0.0, 0.3, 1.0)).lerp(forward, smooth(t / 0.12))
        aim = aim.lerp(Vector((0.0, 1.0, -0.5)), smooth((t - 0.25) / 0.3))
        return solve(skeleton, make_pose(key_poses(t, keys), braced(), hook=aim.normalized()))

    return Clip("hook", 0.6, False, pose)


def hit(skeleton):
    flinch = merge(NEUTRAL, {"spine": (8.0, 6.0, 0.0), "chest": (10.0, 8.0, -4.0), "neck": (-2.0, 0.0, 0.0),
                             "head": (14.0, -10.0, -6.0), "jaw": (-14.0, 0.0, 0.0),
                             "@hips": (0.0, -0.06, -0.04), **hands((0.06, -0.1, 0.16))})
    keys = [(0.0, NEUTRAL), (0.07, flinch), (0.25, NEUTRAL)]
    return Clip("hit", 0.25, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys))))


def stagger(skeleton):
    """A pot broke: he reels back, clutches the belt where it hung, then plants himself."""
    reel = merge(NEUTRAL, {"hips": (0.0, 6.0, -6.0), "spine": (16.0, 0.0, -6.0), "chest": (18.0, 12.0, -6.0),
                           "neck": (0.0, 0.0, 0.0), "head": (20.0, -12.0, -10.0), "jaw": (-26.0, 0.0, 0.0),
                           "@hips": (0.03, -0.16, -0.06), "@hand_r": (0.25, -0.2, 0.5),
                           "@hand_l": (0.45, 0.36, 0.22), "@swell": (-0.2, 0.0, 0.0)})
    clutch = merge(NEUTRAL, {"hips": (0.0, 3.0, -3.0), "spine": (-14.0, 0.0, 0.0), "chest": (-16.0, 6.0, 0.0),
                             "neck": (-16.0, 0.0, 0.0), "head": (6.0, -8.0, 0.0), "jaw": (-16.0, 0.0, 0.0),
                             "@hips": (0.02, -0.24, -0.13), "@hand_r": (-0.35, 0.4, 0.25),
                             "@hand_l": (0.48, 0.38, 0.2)})
    recover = merge(NEUTRAL, {"spine": (-4.0, 0.0, 0.0), "head": (2.0, 4.0, 0.0), "@hips": (0.0, -0.08, -0.05)})
    keys = [(0.0, NEUTRAL), (0.14, reel), (0.42, clutch), (0.7, recover), (0.9, NEUTRAL)]
    back = FEET["_r"] + Vector((0.04, -0.3, 0.0))

    def pose(t):
        feet = planted()
        feet["_r"] = (step(t, 0.06, 0.28, "_r", FEET["_r"], back, 0.1) if t < 0.5
                      else step(t, 0.55, 0.8, "_r", back, FEET["_r"], 0.08))
        return solve(skeleton, make_pose(key_poses(t, keys), feet))

    return Clip("stagger", 0.9, False, pose)


def death(skeleton):
    """The knees go, the belly sags, the head drops: the game bursts him into water at once."""
    jolt = merge(NEUTRAL, {"spine": (10.0, 0.0, 0.0), "chest": (12.0, 0.0, 0.0), "head": (18.0, 0.0, 0.0),
                           "jaw": (-30.0, 0.0, 0.0), "@hips": (0.0, -0.04, -0.03), **hands((0.1, -0.1, 0.3)),
                           "@swell": (0.6, 0.0, 0.0)})
    sag = merge(NEUTRAL, {"hips": (0.0, 0.0, -6.0), "spine": (-16.0, 0.0, -6.0), "chest": (-20.0, 4.0, 0.0),
                          "neck": (-24.0, 0.0, 0.0), "head": (-14.0, 8.0, 10.0), "jaw": (-20.0, 0.0, 0.0),
                          "hat": (-10.0, 0.0, 12.0), "@hips": (0.04, 0.06, -0.24), **hands((0.04, 0.12, -0.02)),
                          "@swell": (-0.5, 0.0, 0.0)})
    slump = merge(sag, {"spine": (-26.0, 0.0, -8.0), "chest": (-26.0, 6.0, 0.0), "head": (-20.0, 10.0, 14.0),
                        "@hips": (0.06, 0.1, -0.34)})
    keys = [(0.0, NEUTRAL), (0.1, jolt), (0.4, sag), (0.7, slump)]
    return Clip("death", 0.7, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys))))


def clips(skeleton):
    return [idle(skeleton), move(skeleton), windup(skeleton), attack(skeleton), hook_windup(skeleton),
            hook(skeleton), hit(skeleton), stagger(skeleton), death(skeleton)]
