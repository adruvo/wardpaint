"""The mora's clips. Key poses are dicts of bone rotations (Euler degrees) plus "@hips" (hip
offset); limb targets are planted, stepped, or cycled without sliding at the ground speed.

Forward-pointing bones (hips, chest, neck, head, jaw) pitch up with +x, yaw to the left
with +z and roll the right side down with +y. The jaw opens with -x.
"""

import math

from mathutils import Vector

from .mora_model import LIMBS
from .mora_rig import Pose, rest_tips, solve
from .motion import Clip, foot_cycle, hermite, key_poses, smooth

CRAWL_SPEED = 6.0
NEUTRAL = {"chest": (2.0, 0.0, 0.0), "neck": (0.0, 0.0, 0.0), "head": (0.0, 0.0, 0.0), "jaw": (-4.0, 0.0, 0.0),
           "@hips": (0.0, 0.0, 0.0)}
REARED = {"hips": (14.0, 0.0, 0.0), "chest": (18.0, 0.0, 0.0), "neck": (6.0, 0.0, 0.0), "head": (14.0, 0.0, 0.0),
          "jaw": (-30.0, 0.0, 0.0), "@hips": (0.0, -0.16, 0.03)}


def merge(*parts):
    result = {}
    for part in parts:
        result.update(part)
    return result


def make_pose(values, tips=None, grip=None, hand=None, lift=None, scale=None, carry=0.0):
    rotations = {k: v for k, v in values.items() if not k.startswith("@")}
    return Pose(rotations, values.get("@hips", (0.0, 0.0, 0.0)), tips, grip, hand, lift, scale, carry)


def side_of(limb):
    return 1.0 if limb.endswith("_r") else -1.0


def at(limb, x, y, z):
    """A target given for the right side, mirrored for a left limb."""
    return Vector((x * side_of(limb), y, z))


def step(t, start, end, a, b, lift):
    """A limb moved from `a` to `b` between two times, lifted on the way. Returns (target,
    grip, hand pitch)."""
    s = smooth((t - start) / (end - start))
    bump = math.sin(math.pi * s) if 0.0 < s < 1.0 else 0.0
    target = a.lerp(b, s) + Vector((0.0, 0.0, lift * bump))
    return target, 1.0 - bump, 55.0 * bump


def track(t, keys):
    """A limb following (time, target, grip, hand pitch) keys."""
    target = Vector(hermite(t, [(k, tuple(v)) for k, v, _, _ in keys]))
    grip = float(hermite(t, [(k, g) for k, _, g, _ in keys]))
    hand = float(hermite(t, [(k, h) for k, _, _, h in keys]))
    return target, max(0.0, min(1.0, grip)), hand


def limbs(t, tracks):
    """Targets, grips and hand pitches of limbs given as key tracks (missing limbs rest)."""
    tips, grip, hand = {}, {}, {}
    for limb, keys in tracks.items():
        tips[limb], grip[limb], hand[limb] = track(t, keys)
    return tips, grip, hand


def idle(skeleton):
    length = 2.0
    tips = rest_tips()

    def pose(t):
        w = 2.0 * math.pi * t / length
        tilt = 14.0 * smooth((math.sin(w) + 0.3) * 2.0) - 7.0
        values = merge(NEUTRAL, {
            "chest": (2.0 + 1.6 * math.sin(2 * w), 0.0, 1.5 * math.sin(w)),
            "neck": (2.0 * math.sin(w + 0.5), 0.0, 6.0 * math.sin(w - 0.4)),
            "head": (3.0 * math.sin(2 * w + 1.0), tilt, 5.0 * math.sin(w + 0.8)),
            "jaw": (-4.0 - 5.0 * max(0.0, math.sin(2 * w + 0.4)), 0.0, 0.0),
            "@hips": (0.006 * math.sin(w), 0.0, 0.008 * math.sin(2 * w)),
        })
        lift = {"front_r": {k: 0.035 * max(0.0, math.sin(2 * math.pi * (t / 0.5 - k * 0.18))) * (t < 1.1)
                            for k in range(4)}}
        return solve(skeleton, make_pose(values, tips, lift=lift))

    return Clip("idle", length, True, pose)


def move(skeleton):
    tips = rest_tips()
    length = 0.2
    duty = 0.4
    phases = {"front_r": 0.0, "hind_l": 0.03, "front_l": 0.5, "hind_r": 0.53}
    contact = CRAWL_SPEED * duty * length

    def pose(t):
        p = 2.0 * math.pi * t / length
        values = merge(NEUTRAL, {
            "hips": (0.0, 3.0 * math.sin(p), 5.0 * math.sin(p + 0.4)),
            "chest": (0.0, -4.0 * math.sin(p), -6.0 * math.sin(p + 0.4)),
            "neck": (4.0, 0.0, 3.0 * math.sin(p + 0.6)),
            "head": (4.0, 0.0, -2.0 * math.sin(p)),
            "jaw": (-8.0, 0.0, 0.0),
            "@hips": (0.0, 0.0, -0.03 + 0.018 * math.cos(2 * p)),
        })
        targets, grip, hand = {}, {}, {}
        for limb in LIMBS:
            along, up, stance, swing = foot_cycle(t / length - phases[limb], duty, contact, 0.11)
            rest = tips[limb]
            reach = -0.02 if limb.startswith("front") else -0.02
            targets[limb] = Vector((rest.x - 0.03 * side_of(limb), rest.y + reach + along, rest.z + up))
            lifted = math.sin(math.pi * swing) if swing is not None else 0.0
            grip[limb] = 1.0 - lifted
            hand[limb] = 60.0 * lifted
        return solve(skeleton, make_pose(values, targets, grip, hand))

    return Clip("move", length, True, pose, speed=CRAWL_SPEED)


def windup(skeleton):
    tips = rest_tips()
    raised = {limb: at(limb, 0.46, 0.5, 0.44) for limb in ("front_r", "front_l")}

    def pose(t):
        s = smooth(t / 0.38)
        values = key_poses(t, [(0.0, NEUTRAL), (0.38, REARED), (0.5, merge(REARED, {"head": (20.0, 0.0, 0.0)}))])
        targets = dict(tips)
        grip, hand = {}, {}
        for limb in ("hind_r", "hind_l"):
            targets[limb] = tips[limb] + Vector((0.0, 0.08 * s, 0.0))
        for limb, high in raised.items():
            targets[limb] = tips[limb].lerp(high, s)
            grip[limb] = 1.0 - s
            hand[limb] = -25.0 * s
        lift = {limb: {k: 0.12 * s for k in range(4)} for limb in raised}
        return solve(skeleton, make_pose(values, targets, grip, hand, lift))

    return Clip("windup", 0.5, False, pose)


def attack(skeleton):
    start = merge(REARED, {"head": (20.0, 0.0, 0.0)})
    launch = {"hips": (4.0, 0.0, 0.0), "chest": (6.0, 0.0, 0.0), "neck": (6.0, 0.0, 0.0), "head": (20.0, 0.0, 0.0),
              "jaw": (-34.0, 0.0, 0.0), "@hips": (0.0, 0.12, 0.16)}
    flight = merge(launch, {"hips": (-4.0, 0.0, 0.0), "chest": (-2.0, 0.0, 0.0), "head": (24.0, 0.0, 0.0),
                            "jaw": (-40.0, 0.0, 0.0), "@hips": (0.0, 0.4, 0.22)})
    grab = merge(NEUTRAL, {"hips": (-6.0, 0.0, 0.0), "chest": (-8.0, 0.0, 0.0), "head": (6.0, 0.0, 0.0),
                           "jaw": (-14.0, 0.0, 0.0), "@hips": (0.0, 0.4, -0.04)})
    settle = merge(NEUTRAL, {"@hips": (0.0, 0.22, -0.01)})
    keys = [(0.0, start), (0.1, launch), (0.22, flight), (0.33, grab), (0.45, settle)]
    front = [(0.0, (0.46, 0.5, 0.44), 0.0, -25.0), (0.1, (0.34, 0.95, 0.52), 0.0, -10.0),
             (0.22, (0.3, 1.2, 0.3), 0.0, 10.0), (0.33, (0.36, 1.08, 0.035), 0.4, 20.0),
             (0.45, (0.42, 0.82, 0.032), 1.0, 0.0)]
    hind = [(0.0, (0.44, -0.58, 0.05), 1.0, 0.0), (0.1, (0.44, -0.62, 0.05), 1.0, 0.0),
            (0.22, (0.36, -0.36, 0.3), 0.0, 50.0), (0.33, (0.42, -0.24, 0.05), 0.7, 10.0),
            (0.45, (0.44, -0.44, 0.05), 1.0, 0.0)]

    def pose(t):
        tracks = {limb: [(k, at(limb, *p), g, h) for k, p, g, h in (front if limb.startswith("front") else hind)]
                  for limb in LIMBS}
        tips, grip, hand = limbs(t, tracks)
        return solve(skeleton, make_pose(key_poses(t, keys), tips, grip, hand))

    return Clip("attack", 0.45, False, pose)


def hit(skeleton):
    tips = rest_tips()
    flinch = merge(NEUTRAL, {"hips": (0.0, 6.0, 0.0), "chest": (12.0, 10.0, 8.0), "neck": (14.0, 0.0, -14.0),
                             "head": (14.0, -16.0, -18.0), "jaw": (-26.0, 0.0, 0.0), "@hips": (0.03, -0.07, 0.04)})
    keys = [(0.0, NEUTRAL), (0.06, flinch), (0.25, NEUTRAL)]

    def pose(t):
        targets = dict(tips)
        targets["front_r"], grip, hand = step(t, 0.0, 0.2, tips["front_r"], tips["front_r"], 0.14)
        return solve(skeleton, make_pose(key_poses(t, keys), targets, {"front_r": grip}, {"front_r": hand}))

    return Clip("hit", 0.25, False, pose)


def stagger(skeleton):
    tips = rest_tips()
    recoil = merge(NEUTRAL, {"hips": (8.0, -14.0, 0.0), "chest": (20.0, -16.0, 10.0), "neck": (16.0, 0.0, 12.0),
                             "head": (24.0, 14.0, 16.0), "jaw": (-34.0, 0.0, 0.0), "@hips": (0.06, -0.16, 0.08)})
    buckle = merge(NEUTRAL, {"hips": (-6.0, 18.0, 0.0), "chest": (-10.0, 14.0, -8.0), "neck": (-10.0, 0.0, -10.0),
                             "head": (-24.0, -10.0, 0.0), "jaw": (-18.0, 0.0, 0.0), "@hips": (0.03, -0.1, -0.12)})
    keys = [(0.0, NEUTRAL), (0.14, recoil), (0.4, buckle), (0.65, merge(NEUTRAL, {"@hips": (0.0, -0.03, 0.0)})),
            (0.8, NEUTRAL)]

    def pose(t):
        tracks = {}
        for limb in LIMBS:
            rest = tips[limb]
            curled = Vector((rest.x * 0.55, rest.y * 0.55, 0.22))
            sagged = Vector((rest.x * 0.8, rest.y * 0.8, 0.06))
            tracks[limb] = [(0.0, rest, 1.0, 0.0), (0.16, curled, 0.0, 60.0), (0.42, sagged, 0.8, 10.0),
                            (0.68, rest + Vector((0.0, 0.0, 0.03)), 0.9, 0.0), (0.8, rest, 1.0, 0.0)]
        targets, grip, hand = limbs(t, tracks)
        return solve(skeleton, make_pose(key_poses(t, keys), targets, grip, hand))

    return Clip("stagger", 0.8, False, pose)


def death(skeleton):
    tips = rest_tips()
    jolt = merge(NEUTRAL, {"hips": (10.0, 0.0, 0.0), "chest": (26.0, 0.0, 0.0), "neck": (20.0, 0.0, 0.0),
                           "head": (30.0, 0.0, 0.0), "jaw": (-44.0, 0.0, 0.0), "@hips": (0.0, -0.04, 0.06)})
    fall = merge(NEUTRAL, {"hips": (-4.0, 10.0, 0.0), "chest": (-6.0, 8.0, 0.0), "neck": (14.0, 0.0, 8.0),
                           "head": (16.0, 12.0, 10.0), "jaw": (-30.0, 0.0, 0.0), "@hips": (0.02, -0.02, -0.26)})
    flat = merge(fall, {"neck": (22.0, 0.0, 10.0), "head": (20.0, 16.0, 14.0), "@hips": (0.02, -0.02, -0.33)})
    keys = [(0.0, NEUTRAL), (0.08, jolt), (0.32, fall), (0.6, flat)]

    def pose(t):
        tracks = {}
        for limb in LIMBS:
            rest = tips[limb]
            spread = Vector((rest.x * 1.08, rest.y * 1.08, 0.3))
            folded = Vector((rest.x * 0.45, rest.y * 0.5, 0.04))
            tracks[limb] = [(0.0, rest, 1.0, 0.0), (0.1, spread, 0.0, 30.0), (0.34, folded, 0.4, 40.0),
                            (0.6, folded, 0.2, 50.0)]
        targets, grip, hand = limbs(t, tracks)
        return solve(skeleton, make_pose(key_poses(t, keys), targets, grip, hand))

    return Clip("death", 0.6, False, pose)


def emerge(skeleton):
    """Out of the keyhole: a thin bundle grows into the body and the limbs unfold one by one."""
    tips = rest_tips()
    order = {"front_r": 0.3, "front_l": 0.42, "hind_r": 0.55, "hind_l": 0.66}
    tight = merge(NEUTRAL, {"chest": (-8.0, 0.0, 0.0), "neck": (-6.0, 0.0, 0.0), "head": (-20.0, 0.0, 0.0)})
    keys = [(0.0, tight), (0.55, tight), (1.0, NEUTRAL)]

    def pose(t):
        width = 0.05 + 0.95 * smooth((t - 0.05) / 0.7)
        long = 0.3 + 0.7 * smooth(t / 0.6)
        high = 0.1 + 0.9 * smooth((t - 0.1) / 0.6)
        targets, grip, hand = {}, {}, {}
        for limb in LIMBS:
            rest = tips[limb]
            folded = Vector((0.1 * side_of(limb), 0.55 if limb.startswith("front") else -0.5, 0.05))
            begin = order[limb]
            targets[limb], grip[limb], hand[limb] = step(t, begin, begin + 0.3, folded, rest, 0.22)
        return solve(skeleton, make_pose(key_poses(t, keys), targets, grip, hand, scale=(width, long, high)))

    return Clip("emerge", 1.0, False, pose)


def pin(skeleton):
    """Clinging to the painter's chest (the surface): all four limbs grip, the head pitches
    down to the face in front of her, the jaw works, the front hands claw in turn."""
    tips = rest_tips()
    length = 1.2

    def pose(t):
        w = 2.0 * math.pi * t / length
        push = 0.5 + 0.5 * math.sin(w)
        values = {"hips": (-4.0, 0.0, 0.0), "chest": (6.0 + 6.0 * push, 2.0 * math.sin(w), 0.0),
                  "neck": (4.0 + 6.0 * push, 0.0, 6.0 * math.sin(2 * w)),
                  "head": (-6.0 - 10.0 * push, 8.0 * math.sin(w + 1.0), 4.0 * math.sin(3 * w)),
                  "jaw": (-14.0 - 22.0 * max(0.0, math.sin(4 * w)), 0.0, 0.0), "@hips": (0.0, 0.06 * push, -0.1)}
        targets = {limb: tips[limb] * 0.82 + Vector((0.0, 0.0, 0.02)) for limb in LIMBS}
        grip, hand = {}, {}
        for limb, offset in (("front_r", 0.0), ("front_l", 0.5)):
            phase = (t / length + offset) % 1.0
            rest = targets[limb]
            reach = rest + Vector((-0.08 * side_of(limb), 0.16, 0.0))
            if phase < 0.35:
                targets[limb], grip[limb], hand[limb] = step(phase, 0.0, 0.35, rest, reach, 0.12)
            else:
                targets[limb] = reach.lerp(rest, (phase - 0.35) / 0.65)
                grip[limb], hand[limb] = 1.0, -10.0
        lift = {"hind_r": {k: 0.02 * max(0.0, math.sin(w * 2 + k)) for k in range(4)}}
        return solve(skeleton, make_pose(values, targets, grip, hand, lift))

    return Clip("pin", length, True, pose)


def clips(skeleton):
    return [idle(skeleton), move(skeleton), windup(skeleton), attack(skeleton), hit(skeleton), stagger(skeleton),
            death(skeleton), emerge(skeleton), pin(skeleton)]
