"""Clips of the pepperbox: idle, fire (the shot flips the gun up and back, the trigger lets go
while the hammer rises, the cluster turns a sixth of a turn and the hammer drops onto the next
cap, all inside the 0.22 s refire), raise, lower.

Gun motion is keyed in the gun's own frame as an offset (x right, y along the barrels, z up, in
metres) and a turn (pitch, roll, yaw in degrees) about the hand on the grip.
"""

import math

from viewmodels import revolver as rv
from viewmodels.hands import blend
from viewmodels.motion import Track, bake, move, turn, within

PIVOT = (0, -0.075, -0.055)
BELOW = ((0.03, -0.1, -0.26), (-48, -14, 10))
REST = ((0, 0, 0), (0, 0, 0))
COCK = 24.0
PULL = 20.0
STEP = 360.0 / rv.BARRELS
# The right hand round the grip: index on the trigger, the thumb lying along the frame.
HOLD = {"index": (30, 62, 42), "middle": (78, 84, 44), "ring": (80, 84, 44), "pinky": (82, 80, 40),
        "thumb": (18, 8, 4)}
SQUEEZE = {"index": (44, 60, 30), "middle": (82, 86, 46), "ring": (84, 86, 46), "pinky": (86, 82, 42),
           "thumb": (22, 10, 6)}

FIRE_GUN = Track(
    (0.0, REST[0] + REST[1]),
    (0.02, (0.002, -0.026, 0.012, 7.0, -1.2, -0.8), "snap"),
    (0.03, (0.002, -0.03, 0.014, 8.0, -1.5, -1.0), "out"),
    (0.085, (0.0, 0.004, -0.004, -1.4, 0.3, 0.2), "smooth"),
    (0.15, (0.0, -0.001, 0.001, 0.35, 0.0, 0.0), "smooth"),
    (0.22, REST[0] + REST[1], "smooth"),
)
FIRE_TRIGGER = Track((0.0, (0,)), (0.012, (1,), "snap"), (0.05, (1,)), (0.15, (0,), "smooth"))
FIRE_HAMMER = Track((0.0, (0,)), (0.04, (0,)), (0.11, (1,), "out"), (0.148, (1,)), (0.162, (0,), "in"),
                    (0.172, (0.07,), "out"), (0.185, (0,), "in"))
FIRE_CLUSTER = Track((0.0, (0,)), (0.075, (0,)), (0.145, (STEP,), "smooth"))


def shape(model, pose, gun, cluster=0.0, hammer=0.0, trigger=0.0, squeeze=0.0):
    """One frame: gun offset and turn, the cluster turned by `cluster` degrees, the hammer
    0 down .. 1 cocked, the trigger 0 forward .. 1 pulled, the hand's squeeze 0..1."""
    pose.world("gun", within(model.gun, move(gun[:3], gun[3:6], PIVOT)))
    pose.local("cluster", turn((0, -cluster, 0)))
    pose.local("hammer", turn((COCK * hammer, 0, 0)))
    pose.local("trigger", turn((-PULL * trigger, 0, 0)))
    curls = blend(HOLD, SQUEEZE, max(trigger, squeeze))
    model.right.pose(pose, pose.motion("gun") @ model.right.place, curls)


def _idle(model):
    def poser(pose, t):
        a = 2 * math.pi * t / 3.0
        gun = (0.0012 * math.sin(2 * a), 0.0018 * math.sin(a + 1.0), 0.0045 * math.sin(a),
               0.7 * math.sin(a + 0.6), 0.5 * math.sin(a + 2.0), 0.3 * math.sin(2 * a + 0.3))
        settle = 0.12 * (0.5 - 0.5 * math.cos(a))
        shape(model, pose, gun, squeeze=settle)
    return poser


def _fire(model):
    def poser(pose, t):
        shape(model, pose, FIRE_GUN(t), FIRE_CLUSTER(t)[0], FIRE_HAMMER(t)[0], FIRE_TRIGGER(t)[0])
    return poser


def _move(start, end, kind, length):
    track = Track((0.0, start[0] + start[1]), (length, end[0] + end[1], kind))

    def maker(model):
        return lambda pose, t: shape(model, pose, track(t))
    return maker


CLIPS = (
    ("idle", 3.0, _idle),
    ("fire", 0.22, _fire),
    ("raise", 0.18, _move(BELOW, REST, "back", 0.18)),
    ("lower", 0.10, _move(REST, BELOW, "in", 0.10)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))
