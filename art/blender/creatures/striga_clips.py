"""The striga's clips. Key poses are dicts of bone rotations (Euler degrees, see
skeleton.py) plus "@hips" (hip offset), "@hand_r" / "@hand_l" (wrist offsets) and
"@distaff" (its forward and sideways tilt); feet are planted, stepped or cycled.

Up-pointing bones (hips, spine, chest, neck, head) lean back with +x and turn left with
+y; down-pointing bones (legs, skirt) swing forward with +x; fingers curl into the palm
with +z on the right (`both` mirrors the left) and fan forward with +x.
"""

import math

from mathutils import Vector

from .bubak_rig import both
from .motion import Clip, foot_cycle, hermite, key_poses, smooth
from .striga_rig import Pose, ankle_for, rest_feet, solve, toe_of

WALK_SPEED = 3.0
LEAP_SPEED = 12.0
FINGERS = ("finger_1", "finger_2", "finger_3", "finger_4", "finger_5")


def merge(*parts):
    result = {}
    for part in parts:
        result.update(part)
    return result


def curl(amount, spread=0.0, side=None):
    """Both joints of every finger curled by `amount` degrees and fanned by `spread`; the
    thumb fans the other way. `side` limits it to one hand."""
    values = {}
    fans = (1.6, 1.0, 0.2, -0.6, -1.2)
    for name, fan in zip(FINGERS, fans):
        for joint, share in (("a", 1.0), ("b", 1.3)):
            pair = both(f"{name}{joint}", (spread * fan * (1.0 if joint == "a" else 0.3), 0.0, amount * share))
            if side:
                pair = {k: v for k, v in pair.items() if k.endswith(side)}
            values.update(pair)
    return values


def grip():
    """The left fist round the distaff."""
    return curl(70.0, 0.0, "_l")


NEUTRAL = merge({
    "spine": (-8.0, 0.0, 0.0), "chest": (-16.0, 0.0, 0.0), "neck": (16.0, 0.0, 0.0), "head": (14.0, 0.0, 0.0),
    **both("shoulder", (0.0, 0.0, 10.0)),
    "@hips": (0.0, 0.0, -0.02), "@hand_r": (-0.03, 0.12, 0.1), "@hand_l": (0.05, 0.1, 0.17),
    "@distaff": (4.0, -3.0),
}, curl(22.0, 4.0, "_r"), grip())


def make_pose(values, feet=None):
    rotations = {k: v for k, v in values.items() if not k.startswith("@")}
    hands = {s: values.get("@hand" + s, (0.0, 0.0, 0.0)) for s in ("_r", "_l")}
    return Pose(rotations, values.get("@hips", (0.0, 0.0, 0.0)), hands, feet,
                distaff=values.get("@distaff", (0.0, 0.0)))


def planted(skeleton):
    return {s: (p, 0.0) for s, p in rest_feet(skeleton).items()}


def step(t, start, end, a, b, lift):
    s = smooth((t - start) / (end - start))
    toe = toe_of(a).lerp(toe_of(b), s)
    toe.z += lift * math.sin(math.pi * s)
    pitch = -20.0 * math.sin(math.pi * s) if 0.0 < s < 1.0 else 0.0
    return ankle_for(toe, pitch), pitch


def idle(skeleton):
    length = 2.4

    def pose(t):
        w = 2.0 * math.pi * t / length
        twitch = max(0.0, math.sin(3 * w + 0.5)) ** 12
        values = merge(NEUTRAL, {
            "hips": (0.0, 2.0 * math.sin(w), 1.5 * math.sin(w + 0.4)),
            "spine": (-8.0 + 1.2 * math.sin(w), 0.0, -1.5 * math.sin(w)),
            "chest": (-16.0 + 2.5 * math.sin(w - 0.4), 3.0 * math.sin(w - 0.8), 0.0),
            "neck": (16.0 - 2.0 * math.sin(w - 0.7), 6.0 * math.sin(w - 1.0), 0.0),
            "head": (14.0 + 3.0 * math.sin(2 * w), 9.0 * math.sin(w - 1.3), 6.0 * math.sin(w - 0.2)),
            "@hips": (0.015 * math.sin(w), 0.0, -0.02 + 0.006 * math.sin(2 * w)),
            "@hand_r": (-0.03 + 0.02 * math.sin(w), 0.12 + 0.03 * math.sin(w - 0.6), 0.1 + 0.02 * math.sin(2 * w)),
            "@distaff": (4.0 + 2.0 * math.sin(w - 0.5), -3.0 + 1.5 * math.sin(w)),
        }, curl(22.0 + 40.0 * twitch, 4.0 + 18.0 * twitch, "_r"))
        return solve(skeleton, make_pose(values, planted(skeleton)))

    return Clip("idle", length, True, pose)


def gait(skeleton, t, cycle, duty, speed, lift):
    contact = speed * duty * cycle
    feet = {}
    for s, shift in (("_r", 0.0), ("_l", 0.5)):
        rest = rest_feet(skeleton)[s]
        along, up, stance, swing = foot_cycle(t / cycle + shift, duty, contact, lift)
        if stance is not None:
            pitch = -24.0 * smooth((stance - 0.7) / 0.3)
        else:
            pitch = float(hermite(swing, [(0.0, -24.0), (0.5, -8.0), (1.0, 0.0)]))
        toe = toe_of(Vector((rest.x, rest.y + along + 0.04, rest.z))) + Vector((0.0, 0.0, up))
        feet[s] = (ankle_for(toe, pitch), pitch)
    return feet


def move(skeleton):
    """A hunched glide: short quick steps hidden under the skirts, the body low and level,
    the right hand reaching ahead with its long fingers trailing."""
    length = 0.7

    def pose(t):
        p = 2.0 * math.pi * t / length
        bob = math.cos(2 * p)
        values = merge(NEUTRAL, {
            "hips": (0.0, 4.0 * math.sin(p), 3.0 * math.cos(p)),
            "spine": (-8.0, -2.0 * math.sin(p), 0.0),
            "chest": (-10.0 + 1.5 * bob, -3.0 * math.sin(p - 0.4), 0.0),
            "neck": (10.0, 2.0 * math.sin(p - 0.8), 0.0),
            "head": (12.0 - 2.0 * bob, 3.0 * math.sin(p - 1.0), 0.0),
            "@hips": (0.02 * math.cos(p), 0.04, -0.1 - 0.015 * bob),
            "@hand_r": (-0.06, 0.32 + 0.05 * math.sin(p), 0.18 + 0.03 * bob),
            "@hand_l": (0.05, 0.16 - 0.04 * math.sin(p), 0.15),
            "@distaff": (10.0 + 3.0 * math.sin(p), -3.0),
        }, curl(10.0, 10.0, "_r"))
        return solve(skeleton, make_pose(values, gait(skeleton, t, length, 0.5, WALK_SPEED, 0.07)))

    return Clip("move", length, True, pose, speed=WALK_SPEED)


COIL = merge(NEUTRAL, {
    "hips": (0.0, -10.0, 0.0), "spine": (6.0, -14.0, 0.0), "chest": (12.0, -18.0, -4.0),
    "neck": (-4.0, 14.0, 0.0), "head": (-6.0, 18.0, 6.0), **both("shoulder", (0.0, 0.0, -10.0)),
    "@hips": (0.0, -0.08, -0.06), "@hand_r": (-0.12, -0.3, 1.38), "@hand_l": (0.0, 0.06, 0.2),
    "@distaff": (-6.0, -8.0),
}, curl(-30.0, 26.0, "_r"))
RAISED = merge(COIL, {"chest": (14.0, -20.0, -4.0), "@hand_r": (-0.14, -0.34, 1.44)}, curl(-36.0, 30.0, "_r"))
BACK_STEP = Vector((0.03, -0.22, 0.0))


def windup(skeleton):
    """The right hand rises high with the long fingers spread wide; she coils back and turns
    her glare on the player."""
    gather = merge(NEUTRAL, {"spine": (-6.0, 0.0, 0.0), "chest": (-10.0, -6.0, 0.0), "head": (14.0, 6.0, 0.0),
                             "@hips": (0.0, 0.02, -0.05), "@hand_r": (0.05, 0.25, 0.35)}, curl(60.0, 0.0, "_r"))
    keys = [(0.0, NEUTRAL), (0.15, gather), (0.45, COIL), (0.6, RAISED)]
    rest = rest_feet(skeleton)["_r"]

    def pose(t):
        feet = planted(skeleton)
        feet["_r"] = step(t, 0.1, 0.35, rest, rest + BACK_STEP, 0.06)
        return solve(skeleton, make_pose(key_poses(t, keys), feet))

    return Clip("windup", 0.6, False, pose)


def attack(skeleton):
    """The fling: the arm whips forward and down, the fingers snap open after the bolt."""
    whip = merge(NEUTRAL, {"hips": (0.0, 8.0, 0.0), "spine": (-12.0, 10.0, 0.0), "chest": (-22.0, 16.0, 0.0),
                           "neck": (14.0, -8.0, 0.0), "head": (16.0, -10.0, 0.0), "@hips": (0.0, 0.12, -0.08),
                           "@hand_r": (-0.18, 0.62, 0.55)}, curl(40.0, -6.0, "_r"))
    release = merge(whip, {"chest": (-26.0, 18.0, 0.0), "@hand_r": (-0.12, 0.64, 0.25)}, curl(-30.0, 30.0, "_r"))
    settle = merge(release, {"chest": (-20.0, 12.0, 0.0), "@hand_r": (-0.06, 0.5, 0.2)}, curl(0.0, 20.0, "_r"))
    keys = [(0.0, RAISED), (0.1, whip), (0.2, release), (0.35, settle)]
    rest = rest_feet(skeleton)["_r"]

    def pose(t):
        feet = planted(skeleton)
        feet["_r"] = step(t, 0.05, 0.3, rest + BACK_STEP, rest, 0.05)
        return solve(skeleton, make_pose(key_poses(t, keys), feet))

    return Clip("attack", 0.35, False, pose)


def hit(skeleton):
    flinch = merge(NEUTRAL, {"spine": (6.0, 4.0, 0.0), "chest": (12.0, 10.0, -6.0), "neck": (-6.0, 0.0, 0.0),
                             "head": (14.0, -10.0, -8.0), "@hips": (0.0, -0.06, -0.04),
                             "@hand_r": (0.06, -0.05, 0.3)}, curl(-20.0, 20.0, "_r"))
    keys = [(0.0, NEUTRAL), (0.06, flinch), (0.25, NEUTRAL)]
    return Clip("hit", 0.25, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys), planted(skeleton))))


def stagger(skeleton):
    reel = merge(NEUTRAL, {"hips": (0.0, 8.0, -8.0), "spine": (14.0, 0.0, -6.0), "chest": (22.0, 14.0, -8.0),
                           "neck": (-10.0, 0.0, 0.0), "head": (20.0, -14.0, -14.0), "@hips": (0.03, -0.18, -0.06),
                           "@hand_r": (0.3, -0.2, 0.6), "@hand_l": (-0.1, -0.05, 0.3), "@distaff": (-14.0, -12.0)},
                 curl(-30.0, 30.0, "_r"))
    catch = merge(NEUTRAL, {"spine": (4.0, 0.0, 0.0), "chest": (6.0, 6.0, 0.0), "head": (6.0, -6.0, -4.0),
                            "@hips": (0.03, -0.26, -0.12), "@hand_r": (0.15, 0.0, 0.2), "@distaff": (-4.0, -6.0)})
    keys = [(0.0, NEUTRAL), (0.12, reel), (0.3, catch), (0.6, NEUTRAL)]
    rest = rest_feet(skeleton)["_r"]
    back = rest + Vector((0.04, -0.32, 0.0))

    def pose(t):
        feet = planted(skeleton)
        feet["_r"] = step(t, 0.06, 0.25, rest, back, 0.1) if t < 0.32 else step(t, 0.36, 0.56, back, rest, 0.06)
        return solve(skeleton, make_pose(key_poses(t, keys), feet))

    return Clip("stagger", 0.6, False, pose)


def death(skeleton):
    """She jolts upright with her fingers flung wide, then folds down into her skirts."""
    jolt = merge(NEUTRAL, {"spine": (14.0, 0.0, 0.0), "chest": (24.0, 0.0, 0.0), "neck": (-10.0, 0.0, 0.0),
                           "head": (26.0, 0.0, 0.0), "@hips": (0.0, -0.04, 0.03),
                           "@hand_r": (0.35, -0.1, 0.8), "@hand_l": (-0.25, -0.05, 0.55), "@distaff": (-18.0, -20.0)},
                 curl(-40.0, 34.0, "_r"))
    sag = merge(NEUTRAL, {"spine": (-16.0, 0.0, 4.0), "chest": (-26.0, 6.0, 4.0), "neck": (16.0, 0.0, 0.0),
                          "head": (-10.0, 10.0, 8.0), "@hips": (0.0, 0.08, -0.35),
                          "@hand_r": (0.1, 0.2, -0.05), "@hand_l": (0.05, 0.25, 0.0), "@distaff": (30.0, -14.0)},
                curl(30.0, 0.0, "_r"))
    fold = merge(sag, {"spine": (-30.0, 0.0, 6.0), "chest": (-40.0, 8.0, 6.0), "head": (-20.0, 14.0, 10.0),
                       "@hips": (0.02, 0.16, -0.72), "@hand_r": (0.25, 0.3, -0.25), "@hand_l": (-0.1, 0.35, -0.2),
                       "@distaff": (60.0, -20.0)})
    down = merge(fold, {"chest": (-46.0, 8.0, 6.0), "@hips": (0.02, 0.2, -0.9), "@distaff": (80.0, -24.0)})
    keys = [(0.0, NEUTRAL), (0.08, jolt), (0.3, sag), (0.62, fold), (0.9, down)]
    return Clip("death", 0.9, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys), planted(skeleton))))


def leap(skeleton):
    """Airborne: knees drawn up under the skirts, arms flung wide like a crow's wings beating
    slowly, the fingers spread, scarf and skirts streaming."""
    length = 0.6
    feet = rest_feet(skeleton)

    def pose(t):
        w = 2.0 * math.pi * t / length
        beat = math.sin(w)
        values = merge(NEUTRAL, {
            "hips": (-20.0, 0.0, 0.0), "spine": (-14.0, 0.0, 0.0), "chest": (-12.0 + 4.0 * beat, 0.0, 0.0),
            "neck": (14.0, 0.0, 0.0), "head": (18.0 - 3.0 * beat, 0.0, 0.0),
            **both("shoulder", (0.0, 0.0, -14.0 - 8.0 * beat)),
            "@hips": (0.0, 0.0, 0.02 * beat),
            "@hand_r": (0.46, -0.32, 0.62 + 0.22 * beat), "@hand_l": (-0.36, -0.28, 0.55 + 0.2 * beat),
            "@distaff": (-24.0, -38.0 - 8.0 * beat),
        }, curl(-24.0, 30.0, "_r"))
        tuck = {s: (feet[s] + Vector((0.0, 0.18, 0.46)), -40.0) for s in feet}
        return solve(skeleton, make_pose(values, tuck))

    return Clip("leap", length, True, pose, speed=LEAP_SPEED)


def erase(skeleton):
    """Crouched over a ward, the right hand reaches down and its spread fingers sweep side to
    side over the paint."""
    length = 1.0
    feet = rest_feet(skeleton)

    def pose(t):
        w = 2.0 * math.pi * t / length
        sweep = math.sin(w)
        values = merge(NEUTRAL, {
            "hips": (0.0, 6.0 * sweep, 0.0), "spine": (-16.0, 4.0 * sweep, 0.0), "chest": (-26.0, 8.0 * sweep, 0.0),
            "neck": (22.0, -4.0 * sweep, 0.0), "head": (14.0, -8.0 * sweep, 0.0),
            "@hips": (0.0, 0.06, -0.34 - 0.02 * math.cos(2 * w)),
            "@hand_r": (-0.3 + 0.32 * sweep, 0.5, -0.12 + 0.05 * math.cos(2 * w)),
            "@hand_l": (0.02, 0.2, 0.12), "@distaff": (14.0, -6.0),
        }, curl(-18.0 + 14.0 * math.cos(2 * w), 28.0, "_r"))
        braced = {"_r": (feet["_r"] + Vector((0.04, 0.08, 0.0)), 0.0),
                  "_l": (feet["_l"] + Vector((-0.04, -0.12, 0.0)), -10.0)}
        return solve(skeleton, make_pose(values, braced))

    return Clip("erase", length, True, pose)


def clips(skeleton):
    return [idle(skeleton), move(skeleton), windup(skeleton), attack(skeleton), hit(skeleton),
            stagger(skeleton), death(skeleton), leap(skeleton), erase(skeleton)]
