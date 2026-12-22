"""The wolf's clips. Key poses are dicts of bone rotations (Euler degrees) plus "@hips"
(hip offset); paws are planted, stepped, or cycled without sliding at the ground speed.

Forward-pointing bones (hips, spine, chest, neck, head, jaw) pitch up with +x, yaw to the
left with +z and roll the right side down with +y. Ears lie back with +x, the tail drops
with +x, the scapula swings the leg forward with +x.
"""

import math

from mathutils import Vector

from .motion import Clip, foot_cycle, hermite, key_poses, smooth
from .wolf_model import LEGS
from .wolf_rig import FOOT_ANGLE, TOE_FLAT, Pose, leg_parts, rest_tips, solve

TROT_SPEED = 7.0
GALLOP_SPEED = 13.0
HACKLES_UP = (1.0, 1.9, 1.0)

NEUTRAL = {"neck": (-6.0, 0.0, 0.0), "head": (-4.0, 0.0, 0.0), "tail_1": (8.0, 0.0, 0.0),
           "jaw": (-1.0, 0.0, 0.0), "@hips": (0.0, 0.0, -0.025)}
CROUCH = {"hips": (-6.0, 0.0, 0.0), "spine": (4.0, 0.0, 0.0), "chest": (-10.0, 0.0, 0.0), "neck": (-16.0, 0.0, 0.0),
          "head": (8.0, 0.0, 0.0), "jaw": (-14.0, 0.0, 0.0), "ear_r": (70.0, 0.0, 10.0), "ear_l": (70.0, 0.0, -10.0),
          "tail_1": (28.0, 0.0, 0.0), "tail_2": (10.0, 0.0, 0.0), "scapula_r": (-10.0, 0.0, 0.0),
          "scapula_l": (-10.0, 0.0, 0.0), "@hips": (0.0, -0.1, -0.17)}


def merge(*parts):
    result = {}
    for part in parts:
        result.update(part)
    return result


def make_pose(values, paws=None, hackles=0.0, carry=0.0):
    rotations = {k: v for k, v in values.items() if not k.startswith("@")}
    scale = tuple(1.0 + (h - 1.0) * hackles for h in HACKLES_UP)
    scales = {"hackles_1": scale, "hackles_2": scale} if hackles else {}
    return Pose(rotations, values.get("@hips", (0.0, 0.0, 0.0)), paws, scales, carry)


def planted(tips):
    return {leg: (tips[leg], TOE_FLAT, FOOT_ANGLE[leg.split("_")[0]]) for leg in LEGS}


def step(t, start, end, a, b, lift, kind):
    """A paw moved from `a` to `b` between two times, lifted and flexed on the way."""
    s = smooth((t - start) / (end - start))
    tip = a.lerp(b, s)
    bump = math.sin(math.pi * s) if 0.0 < s < 1.0 else 0.0
    tip.z += lift * bump
    return tip, TOE_FLAT - 50.0 * bump, FOOT_ANGLE[kind] - 70.0 * bump


SWING_ANGLE = {"front": [(0.0, -30.0), (0.3, -100.0), (0.7, -40.0), (1.0, 25.0)],
               "hind": [(0.0, -30.0), (0.35, -70.0), (0.75, -10.0), (1.0, 15.0)]}
STANCE_ANGLE = {"front": (25.0, -55.0), "hind": (15.0, -45.0)}
SWING_CURL = [(0.0, 64.0), (0.45, 12.0), (0.8, 35.0)]


def foot_pitch(angle):
    """Pitch of a foot bone (from the wrist or hock down) at an angle from vertical."""
    a = math.radians(angle)
    return math.degrees(math.atan2(-math.cos(a), math.sin(a)))


def swing_toe(swing, angle, landing):
    """Toes curl against the foot in the air and lie flat again at landing."""
    keys = SWING_CURL + [(1.0, TOE_FLAT - foot_pitch(landing))]
    return foot_pitch(angle) + float(hermite(swing, keys))


def gait(t, cycle, duty, speed, phases, lifts, tips, reach=(0.02, 0.0)):
    """Paws of a four-legged cycle; each leg plants at its phase."""
    contact = speed * duty * cycle
    paws = {}
    for leg in LEGS:
        kind, _, _ = leg_parts(leg)
        along, up, stance, swing = foot_cycle(t / cycle - phases[leg], duty, contact, lifts[kind])
        if stance is not None:
            start, change = STANCE_ANGLE[kind]
            angle = start + change * stance
            pitch = TOE_FLAT - 40.0 * smooth((stance - 0.65) / 0.35)
        else:
            angle = float(hermite(swing, SWING_ANGLE[kind]))
            pitch = swing_toe(swing, angle, SWING_ANGLE[kind][-1][1])
        rest = tips[leg]
        forward = reach[0] if kind == "front" else reach[1]
        paws[leg] = (Vector((rest.x, rest.y + forward + along, rest.z + up)), pitch, angle)
    return paws


def pulse(t, at, width, period):
    d = (t - at + period / 2) % period - period / 2
    return math.exp(-(d / width) ** 2)


def idle(skeleton):
    tips = rest_tips(skeleton)
    length = 2.0

    def pose(t):
        w = 2.0 * math.pi * t / length
        flick_r = pulse(t, 0.6, 0.05, length)
        flick_l = pulse(t, 1.45, 0.05, length) + pulse(t, 1.62, 0.04, length)
        values = merge(NEUTRAL, {
            "spine": (0.8 * math.sin(2 * w), 0.0, 1.5 * math.sin(w)),
            "chest": (1.2 * math.sin(2 * w - 0.4), 1.5 * math.sin(w - 0.3), 0.0),
            "neck": (-6.0 + 2.0 * math.sin(w + 0.4), 0.0, 11.0 * math.sin(w)),
            "head": (-4.0 + 3.0 * math.sin(2 * w + 0.6), 3.0 * math.sin(w - 0.4), 8.0 * math.sin(w - 0.6)),
            "jaw": (-1.0 - 2.5 * max(0.0, math.sin(2 * w)), 0.0, 0.0),
            "ear_r": (8.0 + 30.0 * flick_r, 0.0, -12.0 * flick_r), "ear_l": (6.0 + 26.0 * flick_l, 0.0, 10.0 * flick_l),
            "tail_1": (8.0, 0.0, 5.0 * math.sin(w - 0.8)),
            "@hips": (0.01 * math.sin(w), 0.0, -0.025 + 0.005 * math.sin(2 * w)),
        })
        return solve(skeleton, make_pose(values, planted(tips)), tips)

    return Clip("idle", length, True, pose)


def move(skeleton):
    tips = rest_tips(skeleton)
    length = 0.35
    phases = {"front_r": 0.0, "hind_l": 0.04, "front_l": 0.5, "hind_r": 0.54}

    def pose(t):
        p = 2.0 * math.pi * t / length
        values = merge(NEUTRAL, {
            "hips": (2.0 * math.cos(2 * p), 3.0 * math.sin(p), 4.0 * math.sin(p + 0.5)),
            "spine": (0.0, 0.0, -3.0 * math.sin(p + 0.5)),
            "chest": (-2.0 * math.cos(2 * p - 0.6), -3.0 * math.sin(p), 0.0),
            "neck": (-12.0 + 2.0 * math.cos(2 * p - 1.2), 0.0, 2.0 * math.sin(p)),
            "head": (5.0 - 2.0 * math.cos(2 * p - 1.6), 0.0, -2.0 * math.sin(p - 0.4)),
            "ear_r": (20.0, 0.0, 0.0), "ear_l": (20.0, 0.0, 0.0),
            "tail_1": (-12.0, 0.0, 6.0 * math.sin(p - 1.0)),
            "scapula_r": (20.0 * math.cos(p - 0.9), 0.0, 0.0), "scapula_l": (-20.0 * math.cos(p - 0.9), 0.0, 0.0),
            "@hips": (0.0, 0.0, -0.06 - 0.025 * math.cos(2 * p - 2 * math.pi * 0.3)),
        })
        paws = gait(t, length, 0.26, TROT_SPEED, phases, {"front": 0.16, "hind": 0.14}, tips, (0.04, -0.02))
        return solve(skeleton, make_pose(values, paws), tips)

    return Clip("move", length, True, pose, speed=TROT_SPEED)


def run(skeleton):
    tips = rest_tips(skeleton)
    length = 0.4
    phases = {"hind_l": 0.0, "hind_r": 0.08, "front_r": 0.42, "front_l": 0.5}

    def pose(t):
        p = 2.0 * math.pi * t / length
        flex = math.cos(p - 2 * math.pi * 0.9)
        values = merge(NEUTRAL, {
            "hips": (5.0 * flex, 0.0, 0.0),
            "spine": (4.0 * flex, 0.0, 0.0),
            "chest": (-8.0 * flex, 0.0, 0.0),
            "neck": (-6.0 + 2.0 * flex, 0.0, 0.0),
            "head": (6.0 - 2.0 * flex, 0.0, 0.0),
            "jaw": (-10.0, 0.0, 0.0), "ear_r": (55.0, 0.0, 0.0), "ear_l": (55.0, 0.0, 0.0),
            "tail_1": (-22.0, 0.0, 0.0),
            "scapula_r": (22.0 * math.cos(p - 2 * math.pi * 0.55), 0.0, 0.0),
            "scapula_l": (22.0 * math.cos(p - 2 * math.pi * 0.63), 0.0, 0.0),
            "@hips": (0.0, 0.05 * flex, -0.06 + 0.03 * math.sin(p - 2 * math.pi * 0.1) - 0.04 * flex),
        })
        paws = gait(t, length, 0.13, GALLOP_SPEED, phases, {"front": 0.22, "hind": 0.2}, tips, (0.08, -0.04))
        return solve(skeleton, make_pose(values, paws), tips)

    return Clip("run", length, True, pose, speed=GALLOP_SPEED)


def windup(skeleton):
    tips = rest_tips(skeleton)
    partial = merge(NEUTRAL, {"chest": (-4.0, 0.0, 0.0), "neck": (-12.0, 0.0, 0.0), "ear_r": (40.0, 0.0, 5.0),
                              "ear_l": (40.0, 0.0, -5.0), "jaw": (-6.0, 0.0, 0.0), "@hips": (0.0, -0.04, -0.07)})
    tremble = merge(CROUCH, {"neck": (-17.0, 0.0, 2.0), "@hips": (0.0, -0.11, -0.18)})
    keys = [(0.0, NEUTRAL), (0.14, partial), (0.35, CROUCH), (0.45, tremble)]

    def pose(t):
        return solve(skeleton, make_pose(key_poses(t, keys), planted(tips), hackles=smooth(t / 0.3)), tips)

    return Clip("windup", 0.45, False, pose)


def attack(skeleton):
    tips = rest_tips(skeleton)
    start = merge(CROUCH, {"neck": (-17.0, 0.0, 2.0), "@hips": (0.0, -0.11, -0.18)})
    launch = merge(CROUCH, {"hips": (4.0, 0.0, 0.0), "chest": (8.0, 0.0, 0.0), "neck": (-6.0, 0.0, 0.0),
                            "head": (6.0, 0.0, 0.0), "jaw": (-24.0, 0.0, 0.0), "@hips": (0.0, 0.1, -0.02)})
    stretch = merge(launch, {"hips": (-2.0, 0.0, 0.0), "spine": (-4.0, 0.0, 0.0), "chest": (4.0, 0.0, 0.0),
                             "neck": (-4.0, 0.0, 0.0), "head": (10.0, 0.0, 0.0), "jaw": (-42.0, 0.0, 0.0),
                             "tail_1": (-20.0, 0.0, 0.0), "scapula_r": (30.0, 0.0, 0.0), "scapula_l": (30.0, 0.0, 0.0),
                             "@hips": (0.0, 0.24, 0.16)})
    bite = merge(stretch, {"jaw": (2.0, 0.0, 0.0), "head": (-14.0, 0.0, 0.0), "neck": (-12.0, 0.0, 0.0),
                           "chest": (-6.0, 0.0, 0.0), "scapula_r": (8.0, 0.0, 0.0), "scapula_l": (8.0, 0.0, 0.0),
                           "@hips": (0.0, 0.18, 0.0)})
    land = merge(NEUTRAL, {"neck": (-10.0, 0.0, 0.0), "jaw": (-4.0, 0.0, 0.0), "ear_r": (40.0, 0.0, 0.0),
                           "ear_l": (40.0, 0.0, 0.0), "@hips": (0.0, 0.06, -0.06)})
    keys = [(0.0, start), (0.08, launch), (0.18, stretch), (0.29, bite), (0.4, land)]

    def leap(leg, t):
        kind, _, sign = leg_parts(leg)
        rest = tips[leg]
        if kind == "front":
            reach = Vector((rest.x, 0.72, 0.32))
            track = [(0.0, (rest, TOE_FLAT, 19.0)), (0.08, (rest + Vector((0, 0.05, 0.08)), -60.0, -60.0)),
                     (0.18, (reach, -30.0, 70.0)), (0.29, (rest + Vector((0, 0.3, 0.06)), -20.0, 40.0)),
                     (0.4, (rest + Vector((0, 0.08, 0.0)), TOE_FLAT, 19.0))]
        else:
            trail = Vector((rest.x, -0.82, 0.3))
            track = [(0.0, (rest, TOE_FLAT, 12.0)), (0.08, (rest + Vector((0, -0.02, 0.0)), -60.0, -40.0)),
                     (0.18, (trail, -80.0, -70.0)), (0.29, (rest + Vector((0, -0.14, 0.12)), -60.0, -30.0)),
                     (0.4, (rest + Vector((0, 0.04, 0.0)), TOE_FLAT, 12.0))]
        tip = hermite(t, [(k, tuple(v[0])) for k, v in track])
        pitch = float(hermite(t, [(k, v[1]) for k, v in track]))
        angle = float(hermite(t, [(k, v[2]) for k, v in track]))
        return Vector(tip), pitch, angle

    def pose(t):
        paws = {leg: leap(leg, t) for leg in LEGS}
        return solve(skeleton, make_pose(key_poses(t, keys), paws, hackles=1.0 - 0.6 * smooth(t / 0.4)), tips)

    return Clip("attack", 0.4, False, pose)


def hit(skeleton):
    tips = rest_tips(skeleton)
    flinch = merge(NEUTRAL, {"spine": (0.0, 0.0, 8.0), "chest": (4.0, -10.0, 0.0), "neck": (6.0, 0.0, -16.0),
                             "head": (10.0, -8.0, -12.0), "jaw": (-16.0, 0.0, 0.0), "ear_r": (50.0, 0.0, 0.0),
                             "ear_l": (50.0, 0.0, 0.0), "tail_1": (26.0, 0.0, 0.0), "@hips": (0.04, -0.06, -0.04)})
    keys = [(0.0, NEUTRAL), (0.06, flinch), (0.25, NEUTRAL)]
    return Clip("hit", 0.25, False, lambda t: solve(skeleton, make_pose(key_poses(t, keys), planted(tips)), tips))


def stagger(skeleton):
    tips = rest_tips(skeleton)
    reel = merge(NEUTRAL, {"spine": (0.0, 0.0, 12.0), "chest": (6.0, 18.0, 0.0), "neck": (10.0, 0.0, -24.0),
                           "head": (14.0, -12.0, -20.0), "jaw": (-20.0, 0.0, 0.0), "ear_r": (60.0, 0.0, 0.0),
                           "ear_l": (60.0, 0.0, 0.0), "tail_1": (30.0, 0.0, 0.0), "@hips": (0.08, -0.15, -0.06)})
    sag = merge(NEUTRAL, {"spine": (0.0, 0.0, 6.0), "chest": (-6.0, 10.0, 0.0), "neck": (-20.0, 0.0, -8.0),
                          "head": (-12.0, 10.0, 8.0), "ear_r": (40.0, 0.0, 0.0), "ear_l": (40.0, 0.0, 0.0),
                          "@hips": (0.06, -0.12, -0.13)})
    recover = merge(NEUTRAL, {"chest": (2.0, -4.0, 0.0), "neck": (-4.0, 0.0, 10.0), "head": (0.0, 6.0, 10.0),
                              "@hips": (-0.02, 0.03, -0.03)})
    keys = [(0.0, NEUTRAL), (0.12, reel), (0.3, sag), (0.5, recover), (0.7, NEUTRAL)]
    out = tips["front_r"] + Vector((0.14, -0.05, 0.0))
    back = tips["hind_r"] + Vector((0.1, -0.12, 0.0))

    def pose(t):
        paws = planted(tips)
        if t < 0.4:
            paws["front_r"] = step(t, 0.05, 0.22, tips["front_r"], out, 0.1, "front")
            paws["hind_r"] = step(t, 0.1, 0.3, tips["hind_r"], back, 0.08, "hind")
        else:
            paws["front_r"] = step(t, 0.42, 0.6, out, tips["front_r"], 0.08, "front")
            paws["hind_r"] = step(t, 0.48, 0.66, back, tips["hind_r"], 0.06, "hind")
        return solve(skeleton, make_pose(key_poses(t, keys), paws), tips)

    return Clip("stagger", 0.7, False, pose)


def death(skeleton):
    tips = rest_tips(skeleton)
    jolt = merge(NEUTRAL, {"chest": (8.0, 0.0, 0.0), "neck": (14.0, 0.0, 0.0), "head": (18.0, 0.0, 0.0),
                           "jaw": (-24.0, 0.0, 0.0), "ear_r": (60.0, 0.0, 0.0), "ear_l": (60.0, 0.0, 0.0),
                           "@hips": (0.0, -0.05, -0.02)})
    buckle = merge(NEUTRAL, {"hips": (0.0, 14.0, 0.0), "chest": (-10.0, 20.0, 0.0), "neck": (-24.0, 0.0, -10.0),
                             "head": (-16.0, 10.0, 0.0), "jaw": (-10.0, 0.0, 0.0), "ear_r": (40.0, 0.0, 0.0),
                             "ear_l": (40.0, 0.0, 0.0), "tail_1": (20.0, 0.0, 0.0), "@hips": (0.05, 0.0, -0.3)})
    fall = merge(buckle, {"hips": (0.0, 55.0, 0.0), "chest": (-6.0, 20.0, 0.0), "neck": (-10.0, 10.0, -20.0),
                          "head": (-10.0, 10.0, -10.0), "@hips": (0.25, 0.0, -0.48)})
    lie = merge(fall, {"hips": (0.0, 82.0, 0.0), "chest": (0.0, 6.0, 0.0), "neck": (-4.0, 0.0, -24.0),
                       "head": (-6.0, 0.0, -14.0), "jaw": (-14.0, 0.0, 0.0), "@hips": (0.42, 0.0, -0.58)})
    keys = [(0.0, NEUTRAL), (0.12, jolt), (0.35, buckle), (0.6, fall), (0.8, lie)]

    def pose(t):
        carry = smooth((t - 0.3) / 0.4)
        return solve(skeleton, make_pose(key_poses(t, keys), planted(tips), carry=carry), tips)

    return Clip("death", 0.8, False, pose)


def howl(skeleton):
    tips = rest_tips(skeleton)
    sing = merge(NEUTRAL, {"hips": (-6.0, 0.0, 0.0), "chest": (16.0, 0.0, 0.0), "neck": (46.0, 0.0, 0.0),
                           "head": (26.0, 0.0, 0.0), "jaw": (-20.0, 0.0, 0.0), "ear_r": (28.0, 0.0, 0.0),
                           "ear_l": (28.0, 0.0, 0.0), "tail_1": (14.0, 0.0, 0.0), "@hips": (0.0, -0.06, -0.09)})
    keys = [(0.0, NEUTRAL), (0.45, sing), (1.65, sing), (2.0, NEUTRAL)]

    def pose(t):
        values = key_poses(t, keys)
        hold = smooth((t - 0.4) / 0.2) * (1.0 - smooth((t - 1.55) / 0.2))
        x, y, z = values["jaw"]
        values["jaw"] = (x - hold * 4.0 * math.sin(2 * math.pi * 5.0 * t), y, z)
        x, y, z = values["head"]
        values["head"] = (x + hold * 4.0 * math.sin(2 * math.pi * 0.8 * t), y, z + hold * 3.0 * math.sin(math.pi * t))
        return solve(skeleton, make_pose(values, planted(tips), hackles=0.3 * hold), tips)

    return Clip("howl", 2.0, False, pose)


def clips(skeleton):
    return [idle(skeleton), move(skeleton), run(skeleton), windup(skeleton), attack(skeleton), hit(skeleton),
            stagger(skeleton), death(skeleton), howl(skeleton)]
