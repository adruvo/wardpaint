"""The pepperbox revolver: a cluster of six blued barrels that turns a sixth of a turn per
shot, percussion nipples with copper caps at the back of each barrel, a bar hammer lying on
the top strap, a slim trigger in an oval guard, an engraved brass frame and a bag-shaped grip
of dark walnut with a carved bone rosette. Held in the right hand; the left stays off screen.

The gun is built in its own frame (x right, y along the barrels, z up, origin on the cluster's
axis at its rear face) and placed so the barrels run from the lower right towards the middle
of the screen. Its pieces are drawn larger than life (SCALE) so a small pistol still reads;
the hand keeps its size.
"""

import math
from types import SimpleNamespace

from mathutils import Matrix, Vector

from viewmodels import profiles
from viewmodels import shapes as sh
from viewmodels.hands import Hand, wrap
from viewmodels.motion import turn
from viewmodels.rig import Rig, Skin, point

SCALE = 1.5
BARRELS = 6
# Barrel centres lie RING from the axis; neighbouring tubes overlap, so the cluster is fluted.
RING = 0.0114
TUBE = 0.0066
BORE = 0.0035
LENGTH = 0.104
BREECH = 0.0184
BREECH_LENGTH = 0.016
NIPPLE_Y = 0.008
HAMMER = Vector((0, -0.036, 0.0151))
TRIGGER = Vector((0, -0.0205, -0.0175))
GRIP_TOP = Vector((0, -0.046, -0.002))
GRIP_WAY = Vector((0, -0.4, -0.917)).normalized()
GRIP_SECTIONS = [(0.0, 0.0092, 0.0114, 0.0), (0.02, 0.0098, 0.0122, -0.0006), (0.048, 0.0108, 0.0136, -0.0014),
                 (0.072, 0.0118, 0.015, -0.0022), (0.088, 0.0112, 0.0144, -0.0026)]
HOLD = Vector((-0.005, 0.32, -0.07))
AIM = Vector((-2.0, 2.55, 0.19))
CANT = -8.0
RANCHOR = Vector((0.36, 0.02, -0.62))
# Where the grip crosses the palm (life size, gun frame) and how the back of the hand looks.
GRIP_HOLD = 0.032
BACK = Vector((1.0, -0.75, 0.25))
BLUED = ("pepper_blued", "iron_edge", "bore")
BRASS = ("pepper_brass", "brass_edge", "pepper_frame")
WALNUT = ("walnut_dark", "walnut_dark_edge")
IRON = ("case", "iron_edge")


def placement():
    """The gun frame: the cluster's rear at HOLD, barrels towards AIM, rolled by CANT so the
    back of the gripping hand turns up and towards the eye."""
    return sh.aim(HOLD, AIM, (0, 0, 1)) @ turn((0, CANT, 0))


def grip_place():
    """The grip's own frame (life size): +y down the grip from its top, +z to its front."""
    return sh.aim(GRIP_TOP, GRIP_TOP + GRIP_WAY, (0, 1, 0))


def hand_place():
    """The right hand's frame in the gun frame (metres, the gun at its drawn size)."""
    centre = (GRIP_TOP + GRIP_WAY * GRIP_HOLD) * SCALE
    return wrap("r", centre, -GRIP_WAY, BACK, 0.0118 * SCALE, 4)


def build():
    gun = placement()
    body = gun @ Matrix.Scale(SCALE, 4)
    up = gun.col[2].xyz
    rig = Rig("revolver")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("gun", body @ GRIP_TOP, body @ (GRIP_TOP + Vector((0, 0.08, 0))), "root", up)
    rig.bone("cluster", body @ Vector((0, 0, 0)), body @ Vector((0, 0.05, 0)), "gun", up)
    rig.bone("hammer", body @ HAMMER, body @ (HAMMER + Vector((0, 0.02, 0))), "gun", up)
    rig.bone("trigger", body @ TRIGGER, body @ (TRIGGER + Vector((0, 0.01, 0))), "gun", up)
    right = Hand("r", gun @ hand_place(), RANCHOR, rig, "gun", follow=0.35)
    rig.build()
    skin = Skin("revolver_mesh")
    _cluster(skin, body)
    _frame(skin, body)
    _lock(skin, body)
    _grip(skin, body)
    right.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    point("muzzle", rig, "gun", body @ Matrix.Translation((0, LENGTH + 0.004, RING)))
    return SimpleNamespace(rig=rig, gun=gun, right=right, triangles=triangles)


def around(index):
    """Where barrel `index` lies round the axis at rest (radians from +x); barrel 0 on top."""
    return math.pi / 2 + 2 * math.pi * index / BARRELS


def _cluster(skin, body):
    """The turning cluster: a breech ring with the nipples and caps, six bored barrels whose
    muzzles are bright rings round dark bores, a core between them and the arbor's nut."""
    ring = sh.lathe([(0.0, 0.0), (BREECH - 0.0012, 0.0), (BREECH, 0.0012), (BREECH, BREECH_LENGTH - 0.0015),
                     (BREECH - 0.0014, BREECH_LENGTH), (0.0, BREECH_LENGTH)], 30, edge_rows=(1, 3))
    skin.add(ring, "cluster", body, BLUED)
    band = TUBE + 0.0006
    barrel = [(0.0, BREECH_LENGTH - 0.004), (TUBE, BREECH_LENGTH - 0.004), (TUBE, LENGTH - 0.0095),
              (band, LENGTH - 0.0085), (band, LENGTH - 0.0016), (band - 0.0007, LENGTH),
              (BORE + 0.0007, LENGTH), (BORE, LENGTH - 0.0007), (BORE, LENGTH - 0.03), (0.0, LENGTH - 0.03)]
    for index in range(BARRELS):
        a = around(index)
        centre = Vector((math.cos(a) * RING, 0, math.sin(a) * RING))
        tube = sh.lathe(barrel, 20, edge_rows=(2, 4, 5, 6), third_rows=(7, 8))
        skin.add(tube, "cluster", body @ Matrix.Translation(centre) @ turn((0, math.degrees(-a), 0)), BLUED)
        _nipple(skin, body, a)
    core = sh.lathe([(0.0, BREECH_LENGTH), (RING * 0.9, BREECH_LENGTH), (RING * 0.9, LENGTH - 0.002),
                     (0.0, LENGTH - 0.002)], 12)
    skin.add(core, "cluster", body, BLUED)
    nut = sh.lathe([(0.0, LENGTH - 0.003), (0.0034, LENGTH - 0.003), (0.0034, LENGTH + 0.0012),
                    (0.0022, LENGTH + 0.0026), (0.0, LENGTH + 0.0028)], 12, edge_rows=(2, 3))
    skin.add(nut, "gun", body, IRON)


def _nipple(skin, body, a):
    """A percussion nipple screwed into the breech ring, pointing out from the axis, and the
    copper cap pressed onto it with its skirt split by four slits."""
    outward = Vector((math.cos(a), 0, math.sin(a)))
    place = body @ sh.aim(outward * (BREECH - 0.0008) + Vector((0, NIPPLE_Y, 0)),
                          outward * 0.05 + Vector((0, NIPPLE_Y, 0)), (0, 1, 0))
    nipple = sh.lathe([(0.0, 0.0), (0.0033, 0.0), (0.0033, 0.0016), (0.0023, 0.0026), (0.0016, 0.0045),
                       (0.0, 0.0045)], 12, edge_rows=(1,))
    skin.add(nipple, "cluster", place, IRON)
    cap = sh.lathe([(0.0, 0.0072), (0.0022, 0.0072), (0.0027, 0.0067), (0.0027, 0.0036), (0.0031, 0.0028),
                    (0.0024, 0.0028), (0.0, 0.0034)], 12, edge_rows=(0, 3))
    skin.add(cap, "cluster", place, ("copper", "copper"))


def _frame(skin, body):
    """The brass frame with engraved sides, the round recoil shield behind the cluster, the
    trigger guard, screws and the arbor running through the cluster."""
    frame = sh.prism(list(profiles.PEPPERBOX_FRAME), 0.019, 0.0012, carved=True)
    skin.add(frame, "gun", body @ sh.frame(turn=(0, 0, 90)), BRASS)
    shield = sh.lathe([(0.0, -0.0045), (0.0178, -0.0045), (0.0194, -0.003), (0.0194, -0.0012),
                       (0.0183, -0.0005), (0.0, -0.0005)], 30, edge_rows=(1, 2, 3))
    skin.add(shield, "gun", body, BRASS)
    arbor = sh.lathe([(0.0, -0.001), (0.0026, -0.001), (0.0026, LENGTH - 0.002), (0.0, LENGTH - 0.002)], 10)
    skin.add(arbor, "gun", body, IRON)
    guard = sh.tube([(0, -0.002, -0.0172), (0, 0.003, -0.026), (0, -0.002, -0.035), (0, -0.014, -0.0405),
                     (0, -0.028, -0.041), (0, -0.04, -0.0375), (0, -0.0478, -0.0305)], (0.0025,) * 7, 10)
    skin.add(guard, "gun", body, ("pepper_brass", "brass_edge"))
    for side in (-1, 1):
        for at in (HAMMER, Vector((0, -0.022, -0.009)), Vector((0, -0.05, 0.002))):
            screw = sh.lathe([(0.0, 0.0), (0.0021, 0.0), (0.0021, 0.0006), (0.0013, 0.0011), (0.0, 0.0012)], 10,
                             edge_rows=(1, 2))
            skin.add(screw, "gun", body @ sh.frame(at + Vector((0.0094 * side, 0, 0)), (0, 0, -90 * side)), IRON)


def _lock(skin, body):
    """The bar hammer resting on the top cap, and the slim trigger hanging in the guard."""
    hammer = sh.prism(list(profiles.BAR_HAMMER), 0.0056, 0.0009)
    skin.add(hammer, "hammer", body @ Matrix.Translation(HAMMER) @ sh.frame(turn=(0, 0, 90)), IRON)
    blade = sh.tube([(0, 0.0, 0.003), (0, -0.003, -0.003), (0, -0.0072, -0.008), (0, -0.0092, -0.013),
                     (0, -0.0082, -0.0178)], (0.0019, 0.0018, 0.0017, 0.0015, 0.0012), 8)
    for vert in blade.verts:
        vert.co.x *= 0.6
    skin.add(blade, "trigger", body @ Matrix.Translation(TRIGGER), IRON)


def _grip(skin, body):
    """The bag-shaped grip of dark walnut swelling to the rear and rounded under the hand, a
    brass escutcheon screw and the carved bone rosette on the side that faces the player."""
    place = body @ grip_place()
    wood = sh.loft(GRIP_SECTIONS, 18, 2.3, (0.0, 0.011))
    skin.add(wood, "gun", place, WALNUT)
    for side in (-1, 1):
        screw = sh.lathe([(0.0, 0.0), (0.0024, 0.0), (0.0024, 0.0005), (0.0014, 0.001), (0.0, 0.0011)], 10,
                         edge_rows=(1,))
        skin.add(screw, "gun", place @ sh.frame((0.0108 * side, 0.03, -0.0012), (0, 0, -90 * side)),
                 ("pepper_brass", "brass_edge"))
    oval = [(0.0105 * math.cos(2 * math.pi * k / 20), 0.0082 * math.sin(2 * math.pi * k / 20)) for k in range(20)]
    inlay = sh.prism(oval, 0.0016, carved=True)
    skin.add(inlay, "gun", place @ sh.frame((-0.0117, 0.077, -0.0022), (0, 0, 90)),
             ("walnut_dark", "walnut_dark", "pepper_inlay"))
