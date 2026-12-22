"""The limewash brush in the left hand: a wide whitewash brush with a wooden handle and a
block of thick bristles soaked white and dripping, and its clips: raise, paint (a sun rosette
drawn in the air towards the floor ahead) and lower. The right hand stays off screen.

The brush is built in its own frame: origin where the hand grips, +y along the handle to the
bristles, x across the bristles' width, z through their thickness.
"""

import math
from types import SimpleNamespace

from mathutils import Matrix, Vector

from viewmodels import shapes as sh
from viewmodels.hands import GRIPS, Hand, wrap
from viewmodels.motion import Track, bake, ease, mix, move
from viewmodels.rig import Rig, Skin, point

STOCK = (0.095, 0.135)
TIP = 0.205
HOLD = sh.aim((-0.15, 0.45, -0.12), (-0.03, 0.56, -0.08), (0.1, -0.2, 1.0))
ANCHOR = (-0.35, 0.0, -0.6)
# The left hand's fist around the handle, the thumb towards the bristles, the back of the hand
# turned out to the left and a little towards the eye.
GRIP = wrap("l", (0, 0, 0), (0, 1, 0), HOLD.to_3x3().inverted() @ Vector((-1.0, -0.3, 0.3)), 0.014, 8)
BELOW = move((-0.04, -0.06, -0.3), (-30, 0, -10))
FLOOR = Vector((0.0, 2.0, -1.6))
CENTRE = Vector((-0.04, 0.64, -0.2))
DRIPS = ((-0.04, 0.006, 0.03), (0.012, -0.004, 0.022), (0.045, 0.004, 0.026))


def build():
    rig = Rig("brush")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("brush", HOLD.translation, HOLD @ Vector((0, 0.15, 0)), "root", HOLD.col[2].xyz)
    hand = Hand("l", HOLD @ GRIP, ANCHOR, rig, "root", follow=0.3)
    rig.build()
    skin = Skin("brush_mesh")
    _handle(skin)
    _bristles(skin)
    hand.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    point("tip", rig, "brush", HOLD @ Matrix.Translation((0, TIP, 0)))
    return SimpleNamespace(rig=rig, hand=hand, triangles=triangles)


def _handle(skin):
    profile = [(0.0, -0.07), (0.011, -0.07), (0.014, -0.06), (0.015, -0.03), (0.0135, 0.02),
               (0.0125, 0.06), (0.016, STOCK[0] - 0.004), (0.0, STOCK[0])]
    skin.add(sh.lathe(profile, 12, edge_rows=(0, 1)), "brush", HOLD, ("brush_wood", "brush_wood"))
    stock = sh.box((0.13, STOCK[1] - STOCK[0], 0.034), 0.006, 2)
    skin.add(stock, "brush", HOLD @ sh.frame((0, (STOCK[0] + STOCK[1]) / 2, 0)), ("brush_wood",))
    band = sh.box((0.134, 0.012, 0.037), 0.002, 1)
    skin.add(band, "brush", HOLD @ sh.frame((0, STOCK[1] - 0.008, 0)), ("iron", "iron_edge"))


def _bristles(skin):
    """Clumps of bristles splaying a little towards the tip, mapped so white grows to the tip."""
    for row, z in enumerate((-0.007, 0.0, 0.007)):
        for column in range(8 - row % 2):
            x = -0.056 + column * 0.016 + (row % 2) * 0.008
            reach = TIP - STOCK[1] + 0.005 * math.sin(column * 2.3 + row * 1.3)
            spread = x * 0.14 + 0.002 * math.sin(column * 1.7 + row * 2.1)
            clump = sh.tube([(x, STOCK[1] - 0.004, z), (x + spread * 0.5, STOCK[1] + reach * 0.5, z * 1.2),
                             (x + spread, STOCK[1] + reach, z * 1.4)], (0.0115, 0.0115, 0.0065), 8)
            _along(clump, STOCK[1] - 0.004, reach + 0.004)
            skin.add(clump, "brush", HOLD, ("bristles",))
    for x, z, length in DRIPS:
        drop = sh.tube([(x, TIP - 0.004, z), (x, TIP + length * 0.6, z), (x, TIP + length, z)],
                       (0.004, 0.0022, 0.0035), 8)
        skin.add(drop, "brush", HOLD, ("limewash",))


def _along(piece, start, length):
    """Texture v from 0 at the stock to 1 at the tip, u across the clump."""
    uv = piece.loops.layers.uv.verify()
    for face in piece.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv].uv = ((co.x * 6 + co.z * 4) % 1.0, min(max((co.y - start) / length, 0.0), 1.0))


def held(model, pose, place):
    pose.world("brush", place @ HOLD.inverted())
    model.hand.pose(pose, place @ GRIP, GRIPS["fist"])


def rosette(turn):
    """A point of the painted sun around CENTRE: six round petals, in the plane facing the
    floor point ahead."""
    radius = 0.075 * (0.72 + 0.28 * abs(math.cos(3 * turn)))
    ahead = (FLOOR - CENTRE).normalized()
    side = ahead.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(ahead)
    return CENTRE + (side * math.cos(turn) + up * math.sin(turn)) * radius


def stroke(turn):
    """The brush placement whose tip is on the rosette at that turn, bristles towards the floor."""
    tip = rosette(turn)
    ahead = (FLOOR - tip).normalized()
    way = (ahead * 0.25 + Vector((0.85, 0.1, -0.6))).normalized()
    grip = tip - way * TIP
    return sh.aim(grip, tip, (-0.3 + 0.15 * math.sin(turn), -0.7, 0.6))


PAINT = Track((0.0, (0.0,)), (0.1, (0.0,)), (0.42, (2 * math.pi,), "smooth"), (0.5, (2 * math.pi,)))


def _paint(model):
    def poser(pose, t):
        if t < 0.1:
            place = mix(HOLD, stroke(0.0), ease("out", t / 0.1))
        elif t <= 0.42:
            place = stroke(PAINT(t)[0])
        else:
            place = mix(stroke(2 * math.pi), HOLD, ease("smooth", (t - 0.42) / 0.08))
        held(model, pose, place)
    return poser


def _move(start, end, kind, length):
    def maker(model):
        return lambda pose, t: held(model, pose, mix(HOLD @ start, HOLD @ end, ease(kind, t / length)))
    return maker


CLIPS = (
    ("raise", 0.12, _move(BELOW, Matrix.Identity(4), "out", 0.12)),
    ("paint", 0.5, _paint),
    ("lower", 0.12, _move(Matrix.Identity(4), BELOW, "in", 0.12)),
)


def animate(model):
    for name, length, maker in CLIPS:
        bake(model.rig, name, length, maker(model))
