"""Clips of the salt pot sling: idle (3.0 s loop, the pouch swinging gently under the drifting
hand), fire (0.90 s: a hard flick that throws the pot within 0.06 s, the empty pouch flapping
and settling, the left hand seating a new pot), raise and lower.

A frame of the sling is a state: the right hand's offset and turn about the grip (metres and
degrees in armature axes), the pouch's swing forward (phi) and to the side (psi), how far the
cords trail the swing (lag, metres), and how far the pouch's end flaps fold (flap, degrees).
"""

import math

from mathutils import Matrix

from viewmodels import cords
from viewmodels import sling as sl
from viewmodels.hands import GRIPS, Grips
from viewmodels.motion import Path, Track, bake, ease, turn

PERIOD = 0.75
REST = (0.0,) * 6
SEAT = sl.POUCH.inverted() @ sl.SEAT_L
ABOVE = sl.POUCH.inverted() @ Matrix.Translation((-0.025, -0.02, 0.06)) @ sl.SEAT_L
BELOW = (0.03, -0.08, -0.3, -30.0, 10.0, 10.0)


def idle_state(t):
    """(hand, phi, psi, lag, flap) of the idle loop at time t."""
    a = 2 * math.pi * t / 3.0
    b = 2 * math.pi * t / PERIOD
    hand = (0.002 * math.sin(a), 0.002 * math.sin(2 * a), 0.004 * math.sin(a),
            1.0 * math.sin(a), 0.6 * math.sin(2 * a), 0.5 * math.sin(a))
    phi = 7.0 * math.sin(b) + 2.0 * math.sin(a)
    psi = 3.0 * math.sin(2 * math.pi * t / 1.0)
    lag = -0.003 * math.cos(b)
    flap = 4.0 * math.sin(b + 0.8)
    return hand, phi, psi, lag, flap


START = idle_state(0.0)
FIRE_HAND = Track(
    (0.0, REST),
    (0.025, (0.006, -0.022, -0.018, -14.0, 2.0, 5.0), "out"),
    (sl.RELEASE, sl.RELEASE_HAND, "snap"),
    (0.09, (-0.006, 0.05, 0.026, 24.0, -4.0, -6.0), "smooth"),
    (0.2, (0.002, -0.006, -0.004, -4.0, 1.0, 1.0), "smooth"),
    (0.3, (0.0, 0.003, 0.002, 1.5, 0.0, 0.0), "smooth"),
    (0.45, (0.004, 0.004, 0.006, 2.0, 0.0, -2.0), "smooth"),
    (0.64, (0.003, 0.002, 0.004, 1.5, 0.0, -1.5), "smooth"),
    (0.9, REST, "smooth"),
)
FIRE_SWING = Track(
    (0.0, (START[1], START[2])),
    (0.025, (-16.0, 1.0), "out"),
    (sl.RELEASE, (sl.RELEASE_PHI, -6.0), "smooth"),
    (0.08, (150.0, -2.0), "out"),
    (0.2, (0.0, 8.0), "in"),
    (0.27, (-38.0, 2.0), "out"),
    (0.37, (22.0, -5.0), "smooth"),
    (0.47, (-12.0, 3.0), "smooth"),
    (0.56, (4.0, 0.0), "smooth"),
    (0.62, (0.0, 0.0), "smooth"),
    (0.72, (-4.0, 0.0), "smooth"),
    (0.82, (2.0, 0.0), "smooth"),
    (0.9, (START[1], START[2]), "smooth"),
)
FIRE_LAG = Track(
    (0.0, (START[3],)), (0.025, (0.012,), "out"), (sl.RELEASE, (-0.02,), "snap"), (0.09, (-0.01,)),
    (0.15, (0.018,)), (0.25, (-0.012,)), (0.35, (0.008,)), (0.5, (-0.004,)), (0.65, (0.002,)),
    (0.9, (START[3],)),
)
FIRE_FLAP = Track(
    (0.0, (START[4],)), (sl.RELEASE, (START[4],)), (0.08, (-28.0,), "snap"), (0.14, (22.0,)), (0.2, (-16.0,)),
    (0.27, (10.0,)), (0.36, (-6.0,)), (0.45, (3.0,)), (0.55, (0.0,)), (0.62, (0.0,)), (0.9, (START[4],)),
)
LEAVE = 0.035
GONE = 0.06
SEATED = 0.6


def shape(model, pose, hand, phi, psi, lag, flap, pot="pouch", leave=0.0, left=None):
    """One frame. pot: where the pot is ("pouch", "hand" on the left hand, or "gone");
    leave 0..1 lifts it out of the pouch; left is (hand frame, finger curls) or None for the
    left hand waiting below the screen."""
    motion = sl.hand_motion(hand)
    model.right.pose(pose, motion @ sl.HAND_R, GRIPS["fist"])
    pouch = sl.pouch_frame(motion, phi, psi)
    pose.world("pouch", pouch @ sl.POUCH.inverted())
    flaps = []
    for index, side in enumerate((1, -1)):
        name = f"pouch_{index + 1}"
        pose.local(name, turn((0, 0, flap * side)))
        flaps.append(pose.motion(name))
    if pot == "pouch":
        lift = ease("in", leave)
        pose.local("pot", Matrix.Translation((0.0, 0.03 * lift, 0.05 * lift)))
    else:
        pose.hide("pot")
    up = pouch.col[1].xyz
    for index, (start, end) in enumerate(sl.cord_ends(motion, pouch, flaps)):
        points = sl.cord_points(start, end, pouch, 1.0, lag)
        cords.pose(pose, model.rig, f"cord_{index + 1}", points, up)
    if left is None:
        model.left.pose(pose, model.left.place, GRIPS["open"])
    else:
        model.left.pose(pose, left[0], left[1])
    if pot != "hand":
        pose.hide("load")
    return pouch


def _idle(model):
    return lambda pose, t: shape(model, pose, *idle_state(t))


def _fire(model):
    hand = Path(
        (0.28, sl.LEFT_REST, "smooth", True),
        (0.5, ABOVE, "out"),
        (SEATED, SEAT, "smooth"),
        (0.64, SEAT, "hold"),
        (0.8, sl.LEFT_REST, "in", True),
    )
    fingers = Grips((0.28, "cradle"), (SEATED, "cradle"), (0.67, "open"))

    def poser(pose, t):
        phi, psi = FIRE_SWING(t)
        motion = sl.hand_motion(FIRE_HAND(t))
        pouch = sl.pouch_frame(motion, phi, psi)
        left = (hand.at(t, pouch), fingers(t)) if 0.28 <= t <= 0.8 else None
        if t < GONE:
            pot, leave = "pouch", max(0.0, (t - LEAVE) / (GONE - LEAVE))
        elif t < SEATED:
            pot, leave = ("hand" if t >= 0.28 else "gone"), 0.0
        else:
            pot, leave = "pouch", 0.0
        shape(model, pose, FIRE_HAND(t), phi, psi, FIRE_LAG(t)[0], FIRE_FLAP(t)[0], pot, leave, left)
    return poser


def _move(start, end, swing, kind, length):
    """raise and lower: the hand between below the screen and rest, the pouch lagging."""
    def maker(model):
        track = Track((0.0, start), (length, end, kind))

        def poser(pose, t):
            phi, lag = swing(t)
            shape(model, pose, track(t), phi, 0.0, lag, START[4])
        return poser
    return maker


RAISE_SWING = Track((0.0, (-25.0, 0.01)), (0.12, (14.0, -0.006), "smooth"), (0.2, (START[1], START[3]), "smooth"))
LOWER_SWING = Track((0.0, (START[1], START[3])), (0.12, (30.0, 0.012), "in"))

CLIPS = (
    ("idle", 3.0, _idle),
    ("fire", 0.9, _fire),
    ("raise", 0.2, _move(BELOW, REST, RAISE_SWING, "back", 0.2)),
    ("lower", 0.12, _move(REST, BELOW, LOWER_SWING, "in", 0.12)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))
