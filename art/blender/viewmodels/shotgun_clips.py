"""Clips of the shotgun: idle, fire (kick, break open, eject, load, snap shut), raise, lower.

Gun motion is keyed in the gun's own frame as an offset (x right, y along the barrels, z up, in
metres) and a turn (pitch, roll, yaw in degrees) about the right hand on the grip.
"""

import math

from viewmodels import shotgun as sg
from viewmodels.hands import GRIPS, Grips, blend, frame
from viewmodels.motion import Path, Track, bake, move, turn, within

PIVOT = (0, -0.11, -0.02)
BELOW = ((0.03, -0.1, -0.3), (-40, -18, 8))
REST = ((0, 0, 0), (0, 0, 0))
LOAD = ((0.0, 0.05, 0.06), (20, -35, 26))
# Where the left hand fetches two shells, below the screen (armature space).
PICK = frame((0.16, 0.3, -0.42), (0.1, 0.6, 0.8), (0.3, -0.8, 0.2))

FIRE_GUN = Track(
    (0.0, REST[0] + REST[1]),
    (0.06, (0.004, -0.078, 0.026, 16, -3, -2), "snap"),
    (0.12, (0.0, 0.006, -0.008, -3, 0.5, 0.5), "smooth"),
    (0.18, (0.0, 0.0, 0.0, 0.0, 0.0, 0.0), "smooth"),
    (0.25, LOAD[0] + LOAD[1], "out"),
    (0.31, (0.0, 0.05, 0.07, 16, -36, 26), "out"),
    (0.36, LOAD[0] + LOAD[1], "smooth"),
    (0.5, (0.0, 0.052, 0.062, 19, -33, 25), "smooth"),
    (0.545, (0.0, 0.058, 0.058, 17, -34, 26), "out"),
    (0.6, (0.0, 0.052, 0.062, 19, -33, 25), "smooth"),
    (0.645, (0.0, 0.015, 0.025, 12, -10, 6), "snap"),
    (0.69, (0.0, 0.003, 0.0, -1.5, -1, 0), "smooth"),
    (0.75, REST[0] + REST[1], "smooth"),
)
FIRE_OPEN = Track((0.22, (0,)), (0.31, (sg.OPEN,), "back"), (0.6, (sg.OPEN,)), (0.64, (0,), "in"))
FIRE_TRIGGER = Track((0.0, (0,)), (0.025, (1,), "snap"), (0.12, (0,), "smooth"))
EJECT = Track(
    (0.29, (0, 0, 0, 0)),
    (0.31, (0, -0.03, 0.002, 0), "snap"),
    (0.37, (0.06, -0.2, 0.08, 260), "linear"),
    (0.42, (0.11, -0.36, 0.1, 480), "linear"),
)


def shape(model, pose, gun, angle=0.0, trigger=0.0, left=None, shells=True, loads=False, eject=None, t=0.0):
    """One frame: gun offset and turn, barrels open angle, trigger 0..1, the left hand as
    (a Path in the barrels' frame, curls) or on the fore-end, shells shown or flying."""
    pose.world("gun", within(model.gun, move(gun[:3], gun[3:6], PIVOT)))
    pose.local("barrels", turn((angle, 0, 0)))
    for index, side in enumerate((-1, 1)):
        name = f"shell_{index + 1}"
        if eject is not None:
            x, y, z, spin = eject
            pose.local(name, move((x * (1 + 0.25 * side), y * (1 - 0.1 * side), z * (1 + 0.3 * side)),
                                  (-spin, 0, spin * 0.3 * side)))
        elif not shells:
            pose.hide(name)
    curls = blend(GRIPS["trigger"], GRIPS["fist"], trigger)
    model.right.pose(pose, pose.motion("gun") @ model.right.place, curls)
    barrels = pose.motion("barrels") @ model.gun
    if left is None:
        model.left.pose(pose, barrels @ sg.FORE_L, GRIPS["cradle"])
    else:
        model.left.pose(pose, left[0].at(t, barrels), left[1])
    for index in range(2):
        if not loads:
            pose.hide(f"load_{index + 1}")


def _idle(model):
    def poser(pose, t):
        a = 2 * math.pi * t / 3.0
        gun = (0.0015 * math.sin(2 * a), 0.002 * math.sin(a + 1.0), 0.004 * math.sin(a),
               0.7 * math.sin(a + 0.6), 0.4 * math.sin(a + 2.0), 0.25 * math.sin(2 * a + 0.3))
        shape(model, pose, gun)
    return poser


def _fire(model):
    hand = Path(
        (0.36, sg.FORE_L),
        (0.44, PICK, "in", True),
        (0.5, sg.SEAT_L @ move((0, -0.055, 0.004)), "out"),
        (0.545, sg.SEAT_L, "snap"),
        (0.59, sg.FORE_L, "out"),
    )
    fingers = Grips((0.36, "cradle"), (0.41, "pinch"), (0.545, "pinch"), (0.585, "cradle"))

    def poser(pose, t):
        loading = 0.36 < t < 0.59
        eject = EJECT(t) if 0.29 <= t < 0.42 else None
        shape(model, pose, FIRE_GUN(t), FIRE_OPEN(t)[0], FIRE_TRIGGER(t)[0],
              left=(hand, fingers(t)) if loading else None, t=t,
              shells=not (0.42 <= t < 0.545), loads=0.415 <= t < 0.545, eject=eject)
    return poser


def _move(start, end, kind, length):
    track = Track((0.0, start[0] + start[1]), (length, end[0] + end[1], kind))

    def maker(model):
        return lambda pose, t: shape(model, pose, track(t))
    return maker


CLIPS = (
    ("idle", 3.0, _idle),
    ("fire", 0.75, _fire),
    ("raise", 0.25, _move(BELOW, REST, "back", 0.25)),
    ("lower", 0.18, _move(REST, BELOW, "in", 0.18)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))

