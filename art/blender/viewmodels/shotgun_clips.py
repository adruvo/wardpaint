"""Clips of the shotgun: idle, fire (hammers fall, kick, top lever, break open, eject, load,
snap shut, all inside the 0.75 s refire), raise, lower.

Gun motion is keyed in the gun's own frame as an offset (x right, y along the barrels, z up, in
metres) and a turn (pitch, roll, yaw in degrees) about the right hand on the grip.
"""

import math

from viewmodels import shotgun as sg
from viewmodels.hands import GRIPS, Grips, blend, frame
from viewmodels.motion import Path, Track, bake, move, turn, within

PIVOT = (0, -0.13, -0.02)
BELOW = ((0.04, -0.12, -0.3), (-40, -18, 8))
REST = ((0, 0, 0), (0, 0, 0))
LOAD = ((0.0, 0.03, 0.045), (14, -28, 12))
# Where the left hand fetches two shells from the bandolier, below the screen (armature space).
PICK = frame((0.06, 0.32, -0.46), (0.1, 0.6, 0.8), (0.3, -0.8, 0.2))

FIRE_GUN = Track(
    (0.0, REST[0] + REST[1]),
    (0.032, (0.01, -0.125, 0.046, 23, -5, -4), "snap"),
    (0.1, (0.0, 0.014, -0.016, -4.5, 1.5, 0.8), "smooth"),
    (0.165, (0.0, -0.004, 0.003, 1.0, 0.0, 0.0), "smooth"),
    (0.27, LOAD[0] + LOAD[1], "out"),
    (0.32, (0.0, 0.035, 0.052, 11, -29, 12), "out"),
    (0.38, LOAD[0] + LOAD[1], "smooth"),
    (0.49, (0.0, 0.032, 0.048, 16, -26, 11), "smooth"),
    (0.535, (0.0, 0.038, 0.042, 14, -27, 12), "out"),
    (0.59, (0.0, 0.032, 0.048, 16, -26, 11), "smooth"),
    (0.635, (0.0, 0.012, 0.024, 10, -7, 3), "snap"),
    (0.67, (0.0, -0.006, -0.012, -4, -1, 0), "snap"),
    (0.71, (0.0, 0.002, 0.002, 0.8, 0, 0), "smooth"),
    (0.75, REST[0] + REST[1], "smooth"),
)
FIRE_OPEN = Track((0.21, (0,)), (0.3, (sg.OPEN,), "back"), (0.6, (sg.OPEN,)), (0.635, (0,), "in"))
FIRE_TRIGGER = Track((0.0, (0,)), (0.02, (1,), "snap"), (0.12, (0,), "smooth"))
FIRE_HAMMERS = Track((0.0, (0,)), (0.015, (1,), "snap"), (0.22, (1,)), (0.29, (0,), "out"))
FIRE_LEVER = Track((0.16, (0,)), (0.21, (1,), "out"), (0.6, (1,)), (0.64, (0,), "snap"))
THUMB = Track((0.15, (0,)), (0.2, (1,), "out"), (0.26, (0,), "smooth"))
EJECT = Track(
    (0.28, (0, 0, 0, 0)),
    (0.3, (0, -0.035, 0.002, 0), "snap"),
    (0.36, (0.07, -0.22, 0.09, 260), "linear"),
    (0.42, (0.12, -0.38, 0.1, 480), "linear"),
)
LEVER_DEGREES = 30.0


def shape(model, pose, gun, angle=0.0, trigger=0.0, left=None, shells=True, loads=False, eject=None, t=0.0,
          hammers=0.0, lever=0.0, thumb=0.0):
    """One frame: gun offset and turn, barrels open angle, trigger 0..1, hammers 0 cocked ..
    1 fallen, top lever 0..1, the right thumb on the lever 0..1, the left hand as (a Path in
    the barrels' frame, curls) or on the fore-end, shells shown or flying."""
    pose.world("gun", within(model.gun, move(gun[:3], gun[3:6], PIVOT)))
    pose.local("barrels", turn((angle, 0, 0)))
    pose.local("lever", turn((0, 0, LEVER_DEGREES * lever)))
    for index, side in enumerate((-1, 1)):
        pose.local(f"hammer_{index + 1}", turn((-sg.FALL * hammers, 0, 0)))
        name = f"shell_{index + 1}"
        if eject is not None:
            x, y, z, spin = eject
            pose.local(name, move((x * (1 + 0.25 * side), y * (1 - 0.1 * side), z * (1 + 0.3 * side)),
                                  (-spin, 0, spin * 0.3 * side)))
        elif not shells:
            pose.hide(name)
    curls = blend(blend(GRIPS["trigger"], GRIPS["fist"], trigger), GRIPS["thumb_push"], thumb)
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
        gun = (0.0015 * math.sin(2 * a), 0.002 * math.sin(a + 1.0), 0.005 * math.sin(a),
               0.8 * math.sin(a + 0.6), 0.45 * math.sin(a + 2.0), 0.3 * math.sin(2 * a + 0.3))
        shape(model, pose, gun)
    return poser


def _fire(model):
    hand = Path(
        (0.3, sg.FORE_L),
        (0.4, PICK, "in", True),
        (0.48, sg.SEAT_L @ move((0, -0.055, 0.004)), "out"),
        (0.535, sg.SEAT_L, "snap"),
        (0.59, sg.FORE_L, "out"),
    )
    fingers = Grips((0.3, "cradle"), (0.37, "pinch"), (0.535, "pinch"), (0.585, "cradle"))

    def poser(pose, t):
        loading = 0.3 < t < 0.59
        eject = EJECT(t) if 0.28 <= t < 0.42 else None
        shape(model, pose, FIRE_GUN(t), FIRE_OPEN(t)[0], FIRE_TRIGGER(t)[0],
              left=(hand, fingers(t)) if loading else None, t=t,
              shells=not (0.42 <= t < 0.535), loads=0.4 <= t < 0.535, eject=eject,
              hammers=FIRE_HAMMERS(t)[0], lever=FIRE_LEVER(t)[0], thumb=THUMB(t)[0])
    return poser


def _move(start, end, kind, length):
    track = Track((0.0, start[0] + start[1]), (length, end[0] + end[1], kind))

    def maker(model):
        return lambda pose, t: shape(model, pose, track(t))
    return maker


CLIPS = (
    ("idle", 3.0, _idle),
    ("fire", 0.75, _fire),
    ("raise", 0.22, _move(BELOW, REST, "back", 0.22)),
    ("lower", 0.12, _move(REST, BELOW, "in", 0.12)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))
