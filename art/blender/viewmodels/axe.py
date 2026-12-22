"""The valaska: a shepherd's axe on a long slim hardwood shaft, a small narrow head with a
hammer-like poll, brass inlay bands and a carved geometric pattern on the head. Held in the
right hand; the left arm stays off screen.

The axe is built in its own frame: origin where the hand grips, +y up the shaft to the head,
+x the way the blade faces, z through the flat sides of the head.
"""

from types import SimpleNamespace

from mathutils import Vector

from viewmodels import shapes as sh
from viewmodels.hands import Hand, wrap
from viewmodels.rig import Rig, Skin

HEAD = 0.6
SIZE = 1.3
EDGE = Vector((0.104 * SIZE, HEAD, 0.0))
SHAFT = (-0.28, HEAD + 0.05)


def placed(grip, shaft_end, blade):
    """An axe frame: grip point, a point up the shaft, the way the blade faces."""
    way = (Vector(shaft_end) - Vector(grip)).normalized()
    return sh.aim(grip, shaft_end, Vector(blade).cross(way))


IDLE = placed((0.16, 0.42, -0.12), (0.12, 0.77, 0.13), (-0.6, 0.8, 0.0))
ANCHOR = (0.35, 0.0, -0.6)
# The right hand's fist around the shaft, the thumb towards the head, the back of the hand
# turned out to the right and a little towards the eye.
GRIP = wrap("r", (0, 0, 0), (0, 1, 0), IDLE.to_3x3().inverted() @ Vector((1.0, -0.3, 0.2)), 0.0142, 8)
HEAD_OUTLINE = [
    (0.012, 0.017), (0.045, 0.011), (0.08, 0.017), (0.1, 0.025), (0.106, 0.008), (0.104, -0.012),
    (0.1, -0.032), (0.078, -0.027), (0.048, -0.012), (0.012, -0.017), (-0.012, -0.017),
    (-0.026, -0.01), (-0.034, -0.016), (-0.05, -0.017), (-0.054, 0.0), (-0.05, 0.017),
    (-0.034, 0.016), (-0.026, 0.01), (-0.012, 0.017),
]


def build():
    rig = Rig("axe")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("axe", IDLE.translation, IDLE @ Vector((0, 0.2, 0)), "root", IDLE.col[2].xyz)
    hand = Hand("r", IDLE @ GRIP, ANCHOR, rig, "root", follow=0.3)
    rig.build()
    skin = Skin("axe_mesh")
    _shaft(skin)
    _head(skin)
    hand.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    return SimpleNamespace(rig=rig, hand=hand, triangles=triangles)


def _shaft(skin):
    low, high = SHAFT
    profile = [(0.0, low), (0.0128, low), (0.0138, low + 0.05), (0.0142, 0.0), (0.0136, 0.3),
               (0.0128, HEAD - 0.04), (0.0124, high), (0.0, high)]
    skin.add(sh.lathe(profile, 12, edge_rows=(0, 6)), "axe", IDLE, ("shaft", "shaft_edge"))
    for y, width in ((low + 0.012, 0.014), (0.08, 0.006), (0.095, 0.006), (HEAD - 0.08, 0.01),
                     (HEAD - 0.058, 0.005), (high - 0.008, 0.012)):
        radius = 0.0146 if y < 0.3 else 0.0134
        band = sh.lathe([(radius - 0.001, y - width / 2), (radius, y - width / 2 + 0.001),
                         (radius, y + width / 2 - 0.001), (radius - 0.001, y + width / 2)], 12)
        skin.add(band, "axe", IDLE, ("brass",))
    skin.add(sh.ellipsoid((0.0135, 0.008, 0.0135), 12, 6), "axe", IDLE @ sh.frame((0, high, 0)), ("brass",))


def _head(skin):
    outline = [(x * SIZE, z * SIZE) for x, z in HEAD_OUTLINE]
    head = sh.prism(outline, 0.016 * SIZE, bevel=0.0012, carved=True)
    for vert in head.verts:
        x = vert.co.x / SIZE
        if x > 0.045:
            vert.co.y *= 1.0 - 0.72 * min((x - 0.045) / 0.06, 1.0)
        if x < -0.03:
            vert.co.y *= 1.25
    for face in head.faces:
        if face.calc_center_median().x > 0.094 * SIZE:
            face.material_index = sh.EDGE
    skin.add(head, "axe", IDLE @ sh.frame((0, HEAD, 0), (-90, 0, 0)), ("axe_iron", "axe_edge", "axe_carved"))
    collar = sh.lathe([(0.0, -0.028), (0.0165, -0.028), (0.0178, -0.023), (0.0178, 0.023),
                       (0.0165, 0.028), (0.0, 0.028)], 12, edge_rows=(1, 3))
    skin.add(collar, "axe", IDLE @ sh.frame((0, HEAD, 0)), ("axe_iron", "axe_edge"))
