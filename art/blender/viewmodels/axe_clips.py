"""Clips of the valaska: idle, swing_a (forehand, upper right to lower left), swing_b (backhand,
lower left to upper right), raise and lower.

A swing turns the arm and the axe about the shoulder through a strike pose in which the middle
of the blade's edge lies exactly on the line of sight, so the blade crosses the screen centre
at 0.10 s. A wrist cock tilts the axe about the head's plane on top of that.
"""

import math

from mathutils import Matrix, Vector

from viewmodels import axe as ax
from viewmodels.hands import GRIPS
from viewmodels.motion import Track, bake, ease, mix, move

SHOULDER = Vector((0.24, -0.08, -0.2))
CENTRE = Vector((0.0, 1.04, 0.0))
GRIP_AT_HIT = Vector((0.2, 0.5, -0.17))
HIT = 0.10
# Anticipation: the arm lifts and cocks back and slows at the top, then the arc whips through
# the hit at full speed and the follow-through carries on past it and settles.
WIND = 0.05
SWING = Track((WIND, (-14, 24)), (HIT, (0, 0), "in"), (0.18, (26, -12), "out"), (0.26, (30, -16), "smooth"))
BELOW = move((0.03, -0.06, -0.34), (-35, 0, 10))


def strike(direction):
    """The axe frame at the moment of the hit and the axis it swings about, for a blade
    travelling in `direction` across the screen."""
    shaft = (CENTRE - GRIP_AT_HIT).normalized()
    blade = Vector(direction).normalized()
    blade = (blade - shaft * blade.dot(shaft)).normalized()
    grip = CENTRE - shaft * ax.HEAD - blade * ax.EDGE.x
    axis = (CENTRE - SHOULDER).cross(blade).normalized()
    return ax.placed(grip, grip + shaft, blade), axis


def arc(hit, axis, swing, cock):
    spin = Matrix.Translation(SHOULDER) @ Matrix.Rotation(math.radians(swing), 4, axis) @ Matrix.Translation(-SHOULDER)
    return spin @ hit @ Matrix.Rotation(math.radians(cock), 4, "Z")


def hold(model, pose, place, curls=None):
    """The axe at a placement (an axe frame in armature space), the hand around it."""
    pose.world("axe", place @ ax.IDLE.inverted())
    model.hand.pose(pose, place @ ax.GRIP, curls or GRIPS["fist"])


def _swing(direction):
    def maker(model):
        hit, axis = strike(direction)
        start = arc(hit, axis, *SWING(SWING.keys[0][0]))
        end = arc(hit, axis, *SWING(SWING.keys[-1][0]))

        def poser(pose, t):
            if t < WIND:
                place = mix(ax.IDLE, start, ease("out", t / WIND))
            elif t <= SWING.keys[-1][0]:
                place = arc(hit, axis, *SWING(t))
            else:
                place = mix(end, ax.IDLE, ease("smooth", (t - SWING.keys[-1][0]) / (0.45 - SWING.keys[-1][0])))
            hold(model, pose, place)
        return poser
    return maker


def _idle(model):
    def poser(pose, t):
        a = 2 * math.pi * t / 3.0
        sway = move((0.002 * math.sin(2 * a), 0.0, 0.005 * math.sin(a)),
                    (1.2 * math.sin(a + 0.7), 0.6 * math.sin(a + 2.1), 0.5 * math.sin(2 * a)))
        hold(model, pose, ax.IDLE @ sway)
    return poser


def _move(start, end, kind, length):
    def maker(model):
        def poser(pose, t):
            hold(model, pose, mix(ax.IDLE @ start, ax.IDLE @ end, ease(kind, t / length)))
        return poser
    return maker


CLIPS = (
    ("idle", 3.0, _idle),
    ("swing_a", 0.45, _swing((-1.0, 0.1, -0.8))),
    ("swing_b", 0.45, _swing((1.0, 0.1, 0.8))),
    ("raise", 0.2, _move(BELOW, Matrix.Identity(4), "back", 0.2)),
    ("lower", 0.12, _move(Matrix.Identity(4), BELOW, "in", 0.12)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))

