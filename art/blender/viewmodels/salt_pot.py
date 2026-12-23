"""The salt pot: a small round pot of red village earthenware, its mouth closed with a linen
cloth tied round the neck with red twine (two turns and a bow with hanging ends) and sealed on
top with a blob of dark red wax pressed with the sun stamp. About 0.11 m tall.

The pot is built around its own centre, upright along +z. pieces() lays it into a skin at a
placement (the sling's pouch and the left hand use it); build() makes the standalone static
model the game throws (salt_pot.glb: no rig, origin at the centre).
"""

import math
from types import SimpleNamespace

from mathutils import Vector

from viewmodels import shapes as sh
from viewmodels.rig import Skin

HEIGHT = 0.11
BELLY = 0.045
# The pot's own frame: lathes are turned about +y, the pot stands along +z.
UPRIGHT = sh.frame(turn=(90, 0, 0))
CLAY = [(0.0, -0.053), (0.024, -0.053), (0.029, -0.05), (0.031, -0.046), (0.04, -0.033), (0.0455, -0.014),
        (0.0448, 0.004), (0.04, 0.019), (0.031, 0.03), (0.025, 0.036), (0.0245, 0.04), (0.029, 0.043),
        (0.03, 0.047), (0.026, 0.049), (0.0, 0.049)]
NECK = 0.0395


def _cloth():
    """The linen cap: a low dome over the mouth that drapes over the lip and hangs below the
    twine in a hem that waves in and out."""
    profile = [(0.0, 0.0535), (0.012, 0.0532), (0.024, 0.0512), (0.0318, 0.0472), (0.0322, 0.043),
               (0.0284, NECK), (0.0298, 0.0345), (0.0334, 0.029), (0.0372, 0.0225), (0.0392, 0.019),
               (0.0386, 0.0182)]
    piece = sh.lathe(profile, 36)
    for vert in piece.verts:
        if vert.co.y < 0.036:
            around = math.atan2(vert.co.z, vert.co.x)
            reach = (0.036 - vert.co.y) / 0.017
            wave = math.sin(around * 7) * 0.5 + math.sin(around * 3 + 1.0) * 0.35 + math.sin(around * 13) * 0.15
            vert.co.y += wave * 0.004 * reach
            vert.co.x *= 1 + wave * 0.09 * reach
            vert.co.z *= 1 + wave * 0.09 * reach
    return piece


def _twine(skin, bone, place):
    """Two turns of red twine round the neck over the cloth, a bow and two hanging ends."""
    for y in (NECK - 0.0012, NECK + 0.0018):
        ring = sh.lathe([(0.0292, y - 0.0014), (0.0306, y), (0.0292, y + 0.0014), (0.0278, y)], 24)
        skin.add(ring, bone, place @ UPRIGHT, ("twine",))
    knot = Vector((0.0, -0.031, NECK))
    skin.add(sh.ellipsoid((0.004, 0.0035, 0.0035), 10, 5), bone, place @ sh.frame(knot), ("twine",))
    for side in (-1, 1):
        loop = sh.tube([knot, knot + Vector((0.006 * side, -0.004, 0.004)), knot + Vector((0.013 * side, -0.003, 0.002)),
                        knot + Vector((0.011 * side, -0.002, -0.003)), knot + Vector((0.003 * side, -0.001, -0.001))],
                       (0.0013,) * 5, 6)
        skin.add(loop, bone, place, ("twine",))
        tail = sh.tube([knot, knot + Vector((0.003 * side, -0.006, -0.008)), knot + Vector((0.004 * side, -0.01, -0.018)),
                        knot + Vector((0.006 * side, -0.012, -0.026))], (0.0013, 0.0013, 0.0012, 0.001), 6)
        skin.add(tail, bone, place, ("twine",))


def _seal(skin, bone, place):
    """The wax seal on the cloth: a pooled blob with a raised disc pressed with the sun."""
    blob = sh.ellipsoid((0.0135, 0.0042, 0.0135), 16, 6)
    for vert in blob.verts:
        around = math.atan2(vert.co.z, vert.co.x)
        vert.co.x *= 1 + 0.12 * math.sin(around * 5)
        vert.co.z *= 1 + 0.12 * math.sin(around * 5)
    skin.add(blob, bone, place @ sh.frame((0, 0, 0.0525)) @ UPRIGHT, ("wax",))
    stamp = sh.prism([(math.cos(a) * 0.0088, math.sin(a) * 0.0088) for a in (2 * math.pi * k / 20 for k in range(20))],
                     0.0022, 0.0006, carved=True)
    skin.add(stamp, bone, place @ sh.frame((0, 0, 0.0558)) @ UPRIGHT, ("wax", "wax", "wax_seal"))


def pieces(skin, bone, place):
    """Lays the salt pot into a skin on a bone at a placement of its centre."""
    skin.add(sh.lathe(CLAY, 24, edge_rows=(10, 11, 12)), bone, place @ UPRIGHT, ("clay", "clay_rim"))
    skin.add(_cloth(), bone, place @ UPRIGHT, ("linen",))
    _twine(skin, bone, place)
    _seal(skin, bone, place)


def build():
    skin = Skin("salt_pot_mesh")
    pieces(skin, "pot", sh.frame((0, 0, -0.002)))
    triangles = skin.triangles()
    skin.build()
    return SimpleNamespace(triangles=triangles)
