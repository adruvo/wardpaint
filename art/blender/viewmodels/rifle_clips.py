"""Clips of the bear rifle: idle, fire (a heavy kick that settles by 0.35 s, then the right
hand works the bolt: lift, draw back with the empty case flying out of the port, push home,
turn down and back to the wrist, all inside the 1.3 s refire), raise, lower.

Gun motion is keyed in the rifle's own frame as an offset (x right, y along the barrel, z up,
in metres) and a turn (pitch, roll, yaw in degrees) about the right hand on the wrist. The
sling follows the gun like a hanging strap: a damped spring pulls it back towards hanging
straight down whenever the gun turns.
"""

import math

from mathutils import Matrix, Vector

from viewmodels import rifle as rf
from viewmodels.hands import GRIPS, Grips, blend, frame
from viewmodels.motion import Track, bake, ease, mix, move, turn, within

PIVOT = (0, -0.25, -0.03)
BELOW = ((0.05, -0.14, -0.32), (-38, -20, 10))
REST = ((0, 0, 0), (0, 0, 0))
CYCLE = (0.004, 0.02, 0.03, 5.0, -22.0, 7.0)
LIFT = 78.0
PULL = 18.0
# The right hand on the bolt knob, in the knob's frame (+y out along the handle, +z up, so
# +x points back along the rifle): it takes the knob from behind and above between the
# thumb and the curled fingers, the back of the hand up and turned out.
KNOB_R = frame((0.095, 0.01, 0.045), (-1.0, -0.1, -0.55), (0.1, 0.35, 1.0))
# The case's flight once it leaves the port, in the rifle frame: metres per second and spin.
THROW = Vector((0.9, -0.35, 1.25))
SPIN = 1500.0

FIRE_GUN = Track(
    (0.0, REST[0] + REST[1]),
    (0.03, (0.016, -0.19, 0.04, 14.0, -8.0, -4.0), "snap"),
    (0.045, (0.017, -0.2, 0.044, 15.5, -8.5, -4.2), "out"),
    (0.16, (0.0, 0.022, -0.022, -3.5, 2.0, 1.0), "smooth"),
    (0.26, (0.0, -0.006, 0.004, 1.5, -0.3, 0.0), "smooth"),
    (0.34, (0.0, 0.0, 0.0, 0.0, 0.0, 0.0), "smooth"),
    (0.45, CYCLE, "out"),
    (0.5, (0.004, 0.018, 0.034, 6.0, -24.0, 7.0), "smooth"),
    (0.61, (0.004, 0.012, 0.03, 6.5, -23.0, 7.5), "smooth"),
    (0.64, (0.004, 0.006, 0.026, 5.0, -22.5, 7.2), "snap"),
    (0.69, CYCLE, "smooth"),
    (0.78, (0.004, 0.03, 0.03, 4.0, -21.0, 6.8), "smooth"),
    (0.8, (0.004, 0.036, 0.027, 3.0, -20.0, 6.6), "snap"),
    (0.86, (0.004, 0.024, 0.032, 4.6, -19.0, 6.4), "smooth"),
    (0.9, (0.004, 0.02, 0.03, 4.0, -17.0, 6.0), "snap"),
    (1.02, (0.0, -0.004, -0.006, -1.2, 1.2, -0.4), "smooth"),
    (1.14, (0.0, 0.001, 0.002, 0.4, -0.3, 0.1), "smooth"),
    (1.3, REST[0] + REST[1], "smooth"),
)
FIRE_TRIGGER = Track((0.0, (0,)), (0.012, (1,), "snap"), (0.1, (1,)), (0.25, (0,), "smooth"))
FIRE_LIFT = Track((0.0, (0,)), (0.45, (0,)), (0.5, (1,), "out"), (0.8, (1,)), (0.86, (0,), "snap"))
FIRE_DRAW = Track((0.0, (0,)), (0.5, (0,)), (0.615, (1,), "out"), (0.69, (1,)), (0.8, (0,), "in"))
# How far the right hand is from the wrist (0) to the knob (1), and its fingers.
FIRE_REACH = Track((0.0, (0,)), (0.35, (0,)), (0.45, (1,), "out"), (0.86, (1,)), (0.98, (0,), "smooth"))
FIRE_FINGERS = Grips((0.0, "trigger"), (0.35, "trigger"), (0.4, "open"), (0.45, "pinch"), (0.87, "pinch"),
                     (0.94, "open"), (0.99, "trigger"))
EJECT = 0.6
FLIGHT = 0.22


def knob_frame(model):
    """The knob's frame in armature space with the bolt closed, at the drawn size."""
    return model.gun @ rf.knob(rf.SCALE)


def shape(model, pose, gun, trigger=0.0, lift=0.0, draw=0.0, reach=0.0, fingers=None, case="hidden",
          sling=(0.0, 0.0)):
    """One frame: gun offset and turn, trigger 0..1, bolt lift and draw 0..1, the right hand
    from the wrist (0) to the knob (1) with its finger curls, the case ("hidden", "ride" with
    the bolt, or seconds of flight out of the port) and the sling's angles in degrees."""
    pose.world("gun", within(model.gun, move(gun[:3], gun[3:6], PIVOT)))
    back = rf.TRAVEL * rf.SCALE * draw
    pose.local("bolt", Matrix.Translation((0, -back, 0)) @ turn((0, -LIFT * lift, 0)))
    if case == "hidden":
        pose.hide("case")
    elif case == "ride":
        pose.local("case", Matrix.Translation((0, -back, 0)))
    else:
        flight = case
        start = Vector((0, -rf.TRAVEL * rf.SCALE, 0))
        spot = start + THROW * flight + Vector((0, 0, -4.9 * flight * flight))
        pose.local("case", move(spot, (-SPIN * flight, 0, 0.3 * SPIN * flight), (0, rf.CASE * rf.SCALE / 2, 0)))
    pose.local("trigger", turn((-PULL * trigger, 0, 0)))
    pose.local("sling_1", turn((sling[0], 0, 0)))
    pose.local("sling_2", turn((sling[1], 0, 0)))
    moved = pose.motion("gun")
    wrist = moved @ model.right.place
    if reach > 0:
        on_knob = pose.motion("bolt") @ knob_frame(model) @ KNOB_R
        wrist = mix(wrist, on_knob, reach)
    model.right.pose(pose, wrist, fingers or blend(GRIPS["trigger"], GRIPS["fist"], trigger))
    model.left.pose(pose, moved @ model.left.place, GRIPS["cradle"])


class Sling:
    """A hanging strap as a damped spring: it lags behind the gun's pitch and swings back."""

    def __init__(self, pitch, length, stiffness=260.0, damping=7.0, step=0.0025):
        self.angles = []
        angle, speed = -pitch(0.0), 0.0
        lower, lower_speed = 0.0, 0.0
        for index in range(int(length / step) + 2):
            t = index * step
            target = -pitch(t)
            speed += (stiffness * (target - angle) - damping * speed) * step
            angle += speed * step
            lower_speed += (stiffness * 1.6 * (0.6 * (angle - target) - lower) - damping * lower_speed) * step
            lower += lower_speed * step
            self.angles.append((angle, lower))
        self.step = step
        self.length = length

    def __call__(self, t, settle=0.15):
        angle, lower = self.angles[min(int(t / self.step), len(self.angles) - 1)]
        fade = 1.0 - ease("smooth", (t - (self.length - settle)) / settle)
        return angle * fade, lower * fade


def _pitch(track):
    return lambda t: track(t)[3]


def _idle(model):
    def poser(pose, t):
        a = 2 * math.pi * t / 3.0
        gun = (0.0015 * math.sin(2 * a), 0.002 * math.sin(a + 1.0), 0.006 * math.sin(a),
               0.9 * math.sin(a + 0.6), 0.5 * math.sin(a + 2.0), 0.35 * math.sin(2 * a + 0.3))
        sway = (-0.9 * math.sin(a + 0.1) + 1.2 * math.sin(2 * a + 0.9), 1.6 * math.sin(2 * a + 0.4))
        shape(model, pose, gun, sling=sway)
    return poser


def _fire(model):
    sling = Sling(_pitch(FIRE_GUN), 1.3)

    def poser(pose, t):
        case = "hidden"
        if FIRE_LIFT.keys[2][0] <= t < EJECT:
            case = "ride"
        elif EJECT <= t < EJECT + FLIGHT:
            case = t - EJECT
        shape(model, pose, FIRE_GUN(t), FIRE_TRIGGER(t)[0], FIRE_LIFT(t)[0], FIRE_DRAW(t)[0], FIRE_REACH(t)[0],
              FIRE_FINGERS(t), case, sling(t))
    return poser


def _move(start, end, kind, length):
    track = Track((0.0, start[0] + start[1]), (length, end[0] + end[1], kind))

    def maker(model):
        sling = Sling(_pitch(track), length, 400.0, 9.0)
        return lambda pose, t: shape(model, pose, track(t), sling=sling(t, length * 0.4))
    return maker


CLIPS = (
    ("idle", 3.0, _idle),
    ("fire", 1.3, _fire),
    ("raise", 0.32, _move(BELOW, REST, "back", 0.32)),
    ("lower", 0.16, _move(REST, BELOW, "in", 0.16)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))
