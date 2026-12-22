"""The bubák's clips. Key poses are dicts of bone rotations (Euler degrees, see
skeleton.py for the axes) plus "@hips" (hip offset) and "@hand_r" / "@hand_l" (wrist
offsets); feet are planted, or stepped, or cycled without sliding at the ground speed.

Up-pointing bones (hips, spine, chest, neck, head) lean back with +x, down-pointing bones
(arms, legs, sheaves, fingers) swing forward with +x; on those +z on the right side turns
the tip inwards (fingers curl into the palm).
"""

import math

from mathutils import Vector

from .bubak_rig import Pose, ankle_for, both, hands, solve, toe_of
from .motion import Clip, foot_cycle, hermite, key_poses, smooth

WALK_SPEED = 3.5
FEET = {"_r": Vector((0.18, 0.0, 0.09)), "_l": Vector((-0.18, 0.0, 0.09))}

NEUTRAL = {
    "spine": (-4.0, 0.0, 0.0), "chest": (-8.0, 0.0, 0.0), "neck": (10.0, 0.0, 0.0),
    "head": (-4.0, 0.0, 7.0),
    **both("finger_1", (6.0, 0.0, 10.0)), **both("finger_2", (2.0, 0.0, 8.0)),
    **both("finger_3", (-4.0, 0.0, 6.0)), **both("finger_4", (-10.0, 0.0, 4.0)),
    "@hips": (0.0, 0.0, -0.03), **hands((0.0, 0.05, 0.02)),
}
THREAT = {
    "hips": (0.0, 0.0, 0.0), "spine": (10.0, 0.0, 0.0), "chest": (18.0, 0.0, 0.0),
    "neck": (-6.0, 0.0, 0.0), "head": (-16.0, 0.0, 12.0), **both("shoulder", (-22.0, 0.0, 0.0)),
    **both("finger_1", (30.0, 0.0, -22.0)), **both("finger_2", (10.0, 0.0, -14.0)),
    **both("finger_3", (-14.0, 0.0, -10.0)), **both("finger_4", (-38.0, 0.0, -4.0)),
    "@hips": (0.0, -0.1, -0.06), **hands((0.3, -0.32, 1.3)),
}


def merge(*parts):
    result = {}
    for part in parts:
        result.update(part)
    return result


def make_pose(values, feet=None):
    rotations = {k: v for k, v in values.items() if not k.startswith("@")}
    hand = {s: values.get("@hand" + s, (0.0, 0.0, 0.0)) for s in ("_r", "_l")}
    return Pose(rotations, values.get("@hips", (0.0, 0.0, 0.0)), hand, feet)


def step(t, start, end, a, b, lift):
    """A foot moved from `a` to `b` between two times, lifted on the way."""
    s = smooth((t - start) / (end - start))
    toe = toe_of(a).lerp(toe_of(b), s)
    toe.z += lift * math.sin(math.pi * s)
    pitch = -25.0 * math.sin(math.pi * min(1.0, s * 1.4)) if 0.0 < s < 1.0 else 0.0
    return ankle_for(toe, pitch), pitch


def planted():
    return {s: (p, 0.0) for s, p in FEET.items()}


def idle(skeleton):
    length = 2.4

    def pose(t):
        w = 2.0 * math.pi * t / length
        twitch = max(0.0, math.sin(2 * w + 0.4)) ** 10
        values = merge(NEUTRAL, {
            "hips": (0.0, 2.0 * math.sin(w - 0.4), 2.0 * math.sin(w + 0.3)),
            "spine": (-4.0 + 1.0 * math.sin(w), 0.0, -1.5 * math.sin(w)),
            "chest": (-8.0 + 2.8 * math.sin(w), 0.0, -1.0 * math.sin(w - 0.5)),
            "neck": (10.0 - 2.0 * math.sin(w - 0.6), 3.0 * math.sin(w - 0.9), 0.0),
            "head": (-4.0 - 1.5 * math.sin(w - 1.0), 7.0 * math.sin(w - 1.2), 7.0 + 4.0 * math.sin(w - 1.4)),
            **both("shoulder", (-3.0 * math.sin(w - 0.2), 0.0, 0.0)),
            "finger_2_r": (2.0, 0.0, 8.0 + 26.0 * twitch), "finger_1_l": (6.0 + 12.0 * twitch, 0.0, -10.0),
            "@hips": (0.022 * math.sin(w), 0.0, -0.03 + 0.008 * math.sin(2 * w)),
            "@hand_r": (0.01 * math.sin(w), 0.05 + 0.03 * math.sin(w - 0.7), 0.02),
            "@hand_l": (0.01 * math.sin(w), 0.05 + 0.03 * math.sin(w + 0.4), 0.02),
        })
        return solve(skeleton, make_pose(values, planted()))

    return Clip("idle", length, True, pose)


def gait(t, cycle, duty, speed, lifts, x=0.17, forward=0.1):
    """Feet of a biped cycle; the right foot plants at phase 0, the left at 0.5."""
    contact = speed * duty * cycle
    feet = {}
    for s, sign, shift in (("_r", 1.0, 0.0), ("_l", -1.0, 0.5)):
        along, up, stance, swing = foot_cycle(t / cycle + shift, duty, contact, lifts[s])
        if stance is not None:
            pitch = -28.0 * smooth((stance - 0.65) / 0.35)
        else:
            pitch = float(hermite(swing, [(0.0, -28.0), (0.45, -12.0), (0.85, 12.0), (1.0, 0.0)]))
        toe = toe_of(Vector((x * sign, forward + along, 0.09))) + Vector((0.0, 0.0, up))
        feet[s] = (ankle_for(toe, pitch), pitch)
    return feet


def move(skeleton):
    length = 0.7

    def pose(t):
        p = 2.0 * math.pi * t / length
        bob = math.cos(2 * (p - 2 * math.pi * 0.21))
        limp = max(0.0, math.cos(p - 2 * math.pi * 0.71))
        values = merge(NEUTRAL, {
            "hips": (0.0, 6.0 * math.sin(p), 6.0 * math.cos(p - 1.3) + 4.0 * limp),
            "spine": (-4.0, -3.0 * math.sin(p), -2.0 * math.cos(p - 1.3)),
            "chest": (-12.0 + 3.0 * bob, -5.0 * math.sin(p - 0.4), -3.0 * math.cos(p - 1.6) - 5.0 * limp),
            "neck": (14.0, 4.0 * math.sin(p - 0.8), 0.0),
            "head": (2.0 - 5.0 * math.cos(2 * p - 2.2), 5.0 * math.sin(p - 1.4), 10.0 + 6.0 * math.sin(p - 1.0)),
            **both("shoulder", (-6.0 - 4.0 * bob, 0.0, 0.0)),
            "@hips": (0.045 * math.cos(p - 2 * math.pi * 0.21), 0.0, -0.12 - 0.03 * bob - 0.02 * limp),
            "@hand_r": (0.05, 0.2 - 0.2 * math.sin(p - 0.5), 0.26 + 0.07 * math.cos(2 * p - 1.0)),
            "@hand_l": (-0.05, 0.2 + 0.2 * math.sin(p - 0.5), 0.26 + 0.07 * math.cos(2 * p - 1.0)),
        })
        feet = gait(t, length, 0.33, WALK_SPEED, {"_r": 0.15, "_l": 0.09}, forward=0.02)
        return solve(skeleton, make_pose(values, feet))

    return Clip("move", length, True, pose, speed=WALK_SPEED)


def windup(skeleton):
    gather = merge(NEUTRAL, {"spine": (-8.0, 0.0, 0.0), "chest": (-18.0, 0.0, 0.0), "head": (-10.0, 0.0, 4.0),
                             **both("finger_1", (2.0, 0.0, 28.0)), **both("finger_2", (0.0, 0.0, 26.0)),
                             **both("finger_3", (0.0, 0.0, 24.0)),
                             "@hips": (0.0, 0.03, -0.09), **hands((-0.08, -0.02, -0.04))})
    peak = merge(THREAT, {"chest": (22.0, 0.0, 0.0), "@hips": (0.0, -0.11, -0.05), **hands((0.33, -0.36, 1.36))})
    keys = [(0.0, NEUTRAL), (0.12, gather), (0.38, THREAT), (0.5, peak)]
    back = FEET["_r"] + Vector((0.05, -0.28, 0.0))

    def pose(t):
        values = key_poses(t, keys)
        feet = planted()
        feet["_r"] = step(t, 0.06, 0.3, FEET["_r"], back, 0.1)
        return solve(skeleton, make_pose(values, feet))

    return Clip("windup", 0.5, False, pose)


def lunge_feet(t, start=0.0):
    back = FEET["_r"] + Vector((0.05, -0.28, 0.0))
    push = -30.0 * math.sin(math.pi * min(1.0, max(0.0, (t - start) / 0.25)))
    return {"_r": (ankle_for(toe_of(back), push), push), "_l": (FEET["_l"], 0.0)}


def attack(skeleton):
    start = merge(THREAT, {"chest": (22.0, 0.0, 0.0), "@hips": (0.0, -0.11, -0.05), **hands((0.33, -0.36, 1.36))})
    strike = merge(NEUTRAL, {"spine": (-22.0, 0.0, 0.0), "chest": (-34.0, 0.0, 0.0), "neck": (24.0, 0.0, 0.0),
                             "head": (14.0, 0.0, 6.0), **both("shoulder", (-8.0, 0.0, 0.0)),
                             **both("finger_1", (24.0, 0.0, -10.0)), **both("finger_2", (8.0, 0.0, -8.0)),
                             **both("finger_3", (-8.0, 0.0, -6.0)), **both("finger_4", (-28.0, 0.0, 0.0)),
                             "@hips": (0.0, 0.32, -0.14), **hands((-0.1, 0.72, 0.62))})
    grab = merge(strike, {"chest": (-38.0, 0.0, 0.0), **both("finger_1", (-6.0, 0.0, 40.0)),
                          **both("finger_2", (-10.0, 0.0, 44.0)), **both("finger_3", (-14.0, 0.0, 44.0)),
                          **both("finger_4", (0.0, 0.0, 40.0)),
                          "@hips": (0.0, 0.36, -0.16), **hands((-0.3, 0.6, 0.48))})
    settle = merge(grab, {"chest": (-32.0, 0.0, 0.0), "@hips": (0.0, 0.33, -0.15), **hands((-0.28, 0.55, 0.4))})
    keys = [(0.0, start), (0.1, strike), (0.2, grab), (0.35, settle)]

    def pose(t):
        return solve(skeleton, make_pose(key_poses(t, keys), lunge_feet(t)))

    return Clip("attack", 0.35, False, pose)


def hit(skeleton):
    flinch = merge(NEUTRAL, {"spine": (4.0, 4.0, 0.0), "chest": (8.0, 14.0, -4.0), "neck": (4.0, 0.0, 0.0),
                             "head": (10.0, -8.0, -6.0), **both("shoulder", (-12.0, 0.0, 0.0)),
                             **both("finger_1", (26.0, 0.0, -14.0)), **both("finger_4", (-30.0, 0.0, 0.0)),
                             "@hips": (0.0, -0.07, -0.05), **hands((0.08, -0.12, 0.2))})
    keys = [(0.0, NEUTRAL), (0.06, flinch), (0.25, NEUTRAL)]
    return Clip("hit", 0.25, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys), planted())))


def stagger(skeleton):
    reel = merge(NEUTRAL, {"hips": (0.0, 6.0, -10.0), "spine": (16.0, 0.0, -4.0), "chest": (24.0, 16.0, -6.0),
                           "neck": (-8.0, 0.0, 0.0), "head": (22.0, -12.0, -16.0), **both("shoulder", (-18.0, 0.0, 0.0)),
                           **both("finger_1", (30.0, 0.0, -20.0)), **both("finger_4", (-36.0, 0.0, 0.0)),
                           "@hips": (0.03, -0.2, -0.05), "@hand_r": (0.3, -0.34, 0.62), "@hand_l": (-0.2, -0.24, 0.36)})
    catch = merge(NEUTRAL, {"hips": (0.0, 4.0, -6.0), "spine": (8.0, 0.0, 0.0), "chest": (10.0, 8.0, 0.0),
                            "head": (8.0, -6.0, -6.0), "@hips": (0.05, -0.3, -0.13),
                            "@hand_r": (0.18, -0.1, 0.2), "@hand_l": (-0.12, -0.05, 0.1)})
    recover = merge(NEUTRAL, {"spine": (-10.0, 0.0, 0.0), "chest": (-22.0, -4.0, 0.0), "head": (-12.0, 0.0, 10.0),
                              "@hips": (0.0, -0.12, -0.08), **hands((0.0, 0.18, 0.08))})
    keys = [(0.0, NEUTRAL), (0.13, reel), (0.32, catch), (0.52, recover), (0.8, NEUTRAL)]
    back = FEET["_r"] + Vector((0.06, -0.38, 0.0))

    def pose(t):
        feet = planted()
        if t < 0.4:
            feet["_r"] = step(t, 0.08, 0.3, FEET["_r"], back, 0.14)
        else:
            feet["_r"] = step(t, 0.48, 0.7, back, FEET["_r"], 0.08)
        return solve(skeleton, make_pose(key_poses(t, keys), feet))

    return Clip("stagger", 0.8, False, pose)


def burn(skeleton):
    length = 1.2
    cycle = 0.6

    def pose(t):
        p = 2.0 * math.pi * t / cycle
        w = 2.0 * math.pi * t / length
        fast = 2.0 * math.pi * t / 0.4
        values = merge(NEUTRAL, {
            "hips": (0.0, 14.0 * math.sin(p), 6.0 * math.cos(p - 1.3)),
            "spine": (6.0 * math.sin(w), -10.0 * math.sin(p + 0.5), 5.0 * math.sin(w + 1.0)),
            "chest": (10.0 * math.sin(w + 0.6), -16.0 * math.sin(p + 1.0), 8.0 * math.sin(2 * w)),
            "neck": (-6.0 + 12.0 * math.sin(2 * w + 0.5), 0.0, 0.0),
            "head": (18.0 * math.sin(3 * w), 20.0 * math.sin(4 * w + 0.3), 22.0 * math.sin(2 * w + 1.0)),
            **both("shoulder", (-20.0 - 10.0 * math.sin(fast), 0.0, 0.0)),
            **both("finger_1", (30.0, 0.0, -20.0 + 30.0 * math.sin(fast))),
            **both("finger_2", (10.0, 0.0, -10.0 + 30.0 * math.sin(fast + 1.0))),
            **both("finger_4", (-36.0, 0.0, 10.0 * math.sin(fast + 2.0))),
            "@hips": (0.04 * math.cos(p - 1.3), 0.0, -0.08 - 0.04 * math.cos(2 * p - 2.6)),
            "@hand_r": (0.25 + 0.22 * math.cos(fast), -0.05 + 0.3 * math.sin(fast), 1.0 + 0.35 * math.sin(fast + 1.0)),
            "@hand_l": (-0.2 - 0.25 * math.cos(p + 2.0), 0.05 + 0.3 * math.sin(p + 2.0), 0.85 + 0.4 * math.cos(p)),
        })
        return solve(skeleton, make_pose(values, gait(t, cycle, 0.4, WALK_SPEED, {"_r": 0.22, "_l": 0.22})))

    return Clip("burn", length, True, pose, speed=WALK_SPEED)


def death(skeleton):
    throe = merge(NEUTRAL, {"spine": (12.0, 0.0, 0.0), "chest": (22.0, 6.0, 0.0), "neck": (-4.0, 0.0, 0.0),
                            "head": (26.0, 0.0, -10.0), **both("shoulder", (-20.0, 0.0, 0.0)),
                            **both("finger_1", (30.0, 0.0, -24.0)), **both("finger_4", (-36.0, 0.0, 0.0)),
                            "@hips": (0.0, -0.05, -0.02), "@hand_r": (0.28, -0.2, 0.9), "@hand_l": (-0.2, -0.1, 0.7)})
    buckle = merge(NEUTRAL, {"hips": (0.0, -6.0, -12.0), "spine": (-18.0, 0.0, -8.0), "chest": (-24.0, 0.0, -6.0),
                             "head": (-20.0, 8.0, 14.0), "@hips": (0.06, 0.06, -0.36),
                             "@hand_r": (0.2, 0.2, -0.05), "@hand_l": (-0.05, 0.25, 0.0)})
    fold = merge(NEUTRAL, {"hips": (0.0, -10.0, -38.0), "spine": (-24.0, 0.0, -16.0), "chest": (-40.0, 0.0, -14.0),
                           "neck": (-10.0, 0.0, 0.0), "head": (-30.0, 12.0, 20.0), "@hips": (0.22, 0.12, -0.62),
                           "@hand_r": (0.5, 0.0, -0.3), "@hand_l": (0.1, 0.4, -0.25)})
    down = merge(fold, {"hips": (0.0, -12.0, -64.0), "chest": (-34.0, 0.0, -20.0), "@hips": (0.38, 0.12, -0.78),
                        "@hand_r": (0.6, 0.0, -0.4), "@hand_l": (0.25, 0.45, -0.35)})
    sunk = merge(down, {"hips": (0.0, -12.0, -72.0), "@hips": (0.42, 0.12, -1.0)})
    keys = [(0.0, NEUTRAL), (0.1, throe), (0.32, buckle), (0.55, fold), (0.75, down), (0.9, sunk)]
    return Clip("death", 0.9, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys), planted())))


def clips(skeleton):
    return [idle(skeleton), move(skeleton), windup(skeleton), attack(skeleton), hit(skeleton),
            stagger(skeleton), burn(skeleton), death(skeleton)]
