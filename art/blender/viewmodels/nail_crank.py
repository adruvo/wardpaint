"""The nail crank: a village smith's hand-cranked nail thrower. A stout dovetailed walnut box
bound with riveted iron straps, a short smithed barrel with a flared, scorched muzzle, a brass
drum of square forged nails on top that turns one step per nail, a crank on the left side
behind an engraved brass gear cover, and a carved pistol grip under the back.

Held low on the right with the barrel towards the middle of the screen. The right hand holds
the grip; the left forearm rises from the lower left and the left hand turns the crank knob.
One full turn of the crank throws two nails.

The gun is built in its own frame (x right, y along the barrel, z up, origin in the middle of
the box body), see nail_crank_parts.py, and placed by placement(). Like the shotgun its pieces
are drawn larger than life (SCALE) so the gun, not the hands, fills the frame; the hands keep
their size.
"""

import math
from types import SimpleNamespace

from mathutils import Matrix, Vector

from viewmodels import nail_crank_parts as parts
from viewmodels import shapes as sh
from viewmodels.hands import Hand, wrap
from viewmodels.motion import turn
from viewmodels.rig import Rig, Skin, point

SCALE = 1.3
HOLD = Vector((0.085, 0.64, -0.138))
AIM = Vector((-1.65, 3.0, 0.32))
CANT = 20.0
# The knob's angle at rest (degrees, 0 forward along the barrel, 90 up) and the way the
# crank turns: the top of the circle moves forward, the angle falls.
REST = 205.0
STEP = 360.0 / parts.CHAMBERS
RANCHOR = Vector((0.32, 0.05, -0.62))
LANCHOR = Vector((-0.45, 0.2, -0.62))
# The right hand round the pistol grip (gun frame), back of the hand to the right.
GRIP_CENTRE = (parts.GRIP_TOP + parts.GRIP_WAY * 0.05) * SCALE
GRIP_R = wrap("r", GRIP_CENTRE, -parts.GRIP_WAY, (1.0, -0.1, 0.25), 0.017 * SCALE, 6)
# The left fist round the crank knob (crank frame: +x along the arm, +y out along the knob):
# the knob across the palm, the thumb towards the crank arm, the back of the hand towards
# the eye and a little down.
KNOB_CENTRE = Vector((parts.ARM, parts.KNOB[0] + parts.KNOB[1] * 0.52, 0.0))


def placement():
    """The gun frame: body centre at HOLD, barrel towards AIM, canted a little."""
    return sh.aim(HOLD, AIM, (0, 0, 1)) @ turn((0, CANT, 0))


def body_of(gun):
    """The frame the gun's pieces are laid in: the gun frame drawn SCALE times larger."""
    return gun @ Matrix.Scale(SCALE, 4)


def knob_hand(gun, angle):
    """The left hand frame on the knob when the crank stands at `angle` degrees. The hand does
    not turn with the crank (the knob spins on its pin), it only rolls a little round the
    knob as the wrist follows the circle."""
    centre = parts.crank_frame(body_of(gun), angle) @ KNOB_CENTRE
    back = gun.to_3x3() @ Vector((0.0, -1.0, -0.5))
    place = wrap("l", (0, 0, 0), gun.to_3x3() @ Vector((1, 0, 0)), back, 0.0122 * SCALE, -16)
    roll = 16.0 * math.sin(math.radians(angle - REST))
    spin = Matrix.Rotation(math.radians(roll), 4, gun.to_3x3() @ Vector((1, 0, 0)))
    return Matrix.Translation(centre) @ spin @ place


def build():
    gun = placement()
    body = body_of(gun)
    up = gun.col[2].xyz
    rig = Rig("nail_crank")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("gun", body @ Vector((0, -0.1, 0)), body @ Vector((0, 0.05, 0)), "root", up)
    crank = parts.crank_frame(body, REST)
    rig.bone("crank", crank.translation, crank @ Vector((0, 0.02, 0)), "gun", crank.col[0].xyz)
    knob = crank @ Vector((parts.ARM, 0.024, 0))
    rig.bone("knob", knob, crank @ Vector((parts.ARM, 0.06, 0)), "crank", crank.col[0].xyz)
    rig.bone("drum", body @ Vector((0, parts.DRUM_Y[0], parts.DRUM_Z)), body @ Vector((0, parts.DRUM_Y[1], parts.DRUM_Z)), "gun", up)
    right = Hand("r", gun @ GRIP_R, RANCHOR, rig, "gun", follow=0.3)
    # The left hand's bind pose waits below the screen: every clip puts it on the knob with
    # its fingers closed, and a flat bind hand on the knob would show through in a still.
    left = Hand("l", Matrix.Translation((0.0, -0.1, -0.4)) @ knob_hand(gun, REST), LANCHOR, rig, follow=0.2)
    rig.build()
    skin = Skin("nail_crank_mesh")
    for piece in (parts.body, parts.back_panel, parts.straps, parts.barrel, parts.drum, parts.cover, parts.grip):
        piece(skin, body)
    parts.crank(skin, crank)
    right.skin(skin)
    left.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    point("muzzle", rig, "gun", gun @ Matrix.Translation(Vector((0, parts.BARREL[1] + 0.004, parts.BORE_Z)) * SCALE))
    return SimpleNamespace(rig=rig, gun=gun, right=right, left=left, triangles=triangles)
