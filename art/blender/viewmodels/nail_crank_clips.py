"""Clips of the nail crank: idle, spin_up (0.15 s, the crank speeds up from rest to full speed),
crank (0.20 s loop, one full turn, two nails, two recoil pulses, two drum steps), spin_down
(0.35 s, the crank coasts to a stop and the hand settles), raise and lower.

The crank's turn is a phase in degrees: 0 at rest, rising as the knob goes round (the knob's
angle is nc.REST minus the phase). Gun motion is keyed in the gun's own frame as an offset (x
right, y along the barrel, z up, metres) and a turn (pitch, roll, yaw, degrees) about the right
hand on the grip.
"""

import math

from mathutils import Matrix

from viewmodels import nail_crank as nc
from viewmodels.hands import GRIPS, blend
from viewmodels.motion import Track, bake, ease, mix, move, turn, within

PIVOT = tuple(nc.GRIP_CENTRE)
SPEED = 1800.0
SPIN_UP = 0.15
CRANK = 0.2
SPIN_DOWN = 0.35
# Phase at the end of the spin-up: constant acceleration from rest to SPEED.
STARTED = SPEED * SPIN_UP / 2
# The coast: phase rises by COAST with an ease-out of power POWER, which leaves the knob back
# at rest after whole turns and starts at full speed.
COAST = 360.0 - STARTED % 360.0
POWER = SPEED * SPIN_DOWN / COAST
REST = (0, 0, 0, 0, 0, 0)
# Leaning into the crank: the gun is pulled in and down a little while it runs.
BRACE = (0.002, -0.006, -0.004, -1.2, 0.8, 0.0)
PULSE = (0.0, -0.014, 0.004, 3.2, -0.6, 0.8)
BELOW = (0.04, -0.1, -0.3, -38, -14, 10)
# Where the left hand waits below the screen during raise and lower: a drop in armature space
# and a turn of the hand about its wrist.
LEFT_DROP = Matrix.Translation((-0.06, -0.08, -0.3))
LEFT_TURN = turn((-40, 0, 25))


def kick(t):
    """One recoil pulse 0..1..0 over a nail's 0.1 s: a hard 15 ms snap, a slower recovery."""
    t = t % 0.1
    if t < 0.015:
        return ease("snap", t / 0.015)
    return 1.0 - ease("smooth", (t - 0.015) / 0.07)


def wobble(phase, amount):
    """The pull of the hand on the knob rocks the gun a little in step with the crank."""
    a = math.radians(nc.REST - phase)
    return (0.0, 0.0012 * math.cos(a) * amount, 0.0016 * math.sin(a) * amount,
            0.5 * math.sin(a) * amount, 0.4 * math.cos(a) * amount, 0.0)


def add(*offsets):
    return tuple(sum(values) for values in zip(*offsets))


def scaled(offset, f):
    return tuple(v * f for v in offset)


def shape(model, pose, gun, phase=0.0, steps=0.0, curls=None, left=0.0):
    """One frame: gun offset and turn, crank phase in degrees, drum steps, the left fingers,
    and how far the left hand has dropped off the knob towards its place below the screen."""
    motion = within(model.gun, move(gun[:3], gun[3:6], PIVOT))
    pose.world("gun", motion)
    pose.local("crank", turn((0, phase, 0)))
    pose.local("knob", turn((0, -phase, 0)))
    pose.local("drum", turn((0, -steps * nc.STEP, 0)))
    model.right.pose(pose, motion @ model.right.place, GRIPS["fist"])
    place = nc.knob_hand(motion @ model.gun, nc.REST - phase)
    if left:
        place = mix(place, LEFT_DROP @ place @ LEFT_TURN, left)
    model.left.pose(pose, place, curls or GRIPS["fist"])


def _idle(model):
    def poser(pose, t):
        a = 2 * math.pi * t / 3.0
        gun = (0.0015 * math.sin(2 * a), 0.002 * math.sin(a), 0.005 * math.sin(a),
               0.8 * math.sin(a), 0.45 * math.sin(2 * a), 0.3 * math.sin(a))
        regrip = 0.25 * max(0.0, math.sin(2 * a)) ** 3
        shape(model, pose, gun, 2.5 * math.sin(a), curls=blend(GRIPS["fist"], GRIPS["cradle"], regrip))
    return poser


def _spin_up(model):
    def poser(pose, t):
        f = t / SPIN_UP
        phase = 0.5 * SPEED / SPIN_UP * t * t
        gun = add(scaled(BRACE, ease("out", f)), wobble(phase, f))
        shape(model, pose, gun, phase)
    return poser


def _crank(model):
    def poser(pose, t):
        phase = STARTED + SPEED * t
        steps = ease("snap", t / 0.03) + ease("snap", (t - 0.1) / 0.03)
        gun = add(BRACE, wobble(phase, 1.0), scaled(PULSE, kick(t)))
        shape(model, pose, gun, phase, steps)
    return poser


def _spin_down(model):
    def poser(pose, t):
        f = t / SPIN_DOWN
        phase = STARTED + COAST * (1 - (1 - f) ** POWER)
        speed = (1 - f) ** (POWER - 1)
        settle = ease("smooth", min(f / 0.8, 1.0))
        gun = add(scaled(BRACE, 1 - settle), wobble(phase, speed))
        shape(model, pose, gun, phase, 2.0)
    return poser


def _raise(model):
    track = Track((0.0, BELOW), (0.28, REST, "back"))
    hand = Track((0.0, (1.0,)), (0.06, (1.0,)), (0.24, (0.0,), "out"))
    fingers = Track((0.16, (0.0,)), (0.26, (1.0,), "out"))

    def poser(pose, t):
        curls = blend(GRIPS["open"], GRIPS["fist"], fingers(t)[0])
        shape(model, pose, track(t), curls=curls, left=hand(t)[0])
    return poser


def _lower(model):
    track = Track((0.0, REST), (0.03, REST), (0.14, BELOW, "in"))
    hand = Track((0.0, (0.0,)), (0.1, (1.0,), "in"))
    fingers = Track((0.0, (1.0,)), (0.05, (0.0,), "out"))

    def poser(pose, t):
        curls = blend(GRIPS["open"], GRIPS["fist"], fingers(t)[0])
        shape(model, pose, track(t), curls=curls, left=hand(t)[0])
    return poser


CLIPS = (
    ("idle", 3.0, _idle),
    ("spin_up", SPIN_UP, _spin_up),
    ("crank", CRANK, _crank),
    ("spin_down", SPIN_DOWN, _spin_down),
    ("raise", 0.28, _raise),
    ("lower", 0.14, _lower),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))
