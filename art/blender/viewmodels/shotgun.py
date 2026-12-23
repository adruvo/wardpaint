"""The double-barrelled hunting shotgun: an old side-by-side hammer gun with a ribbed pair of
barrels, a rounded splinter fore-end, engraved lock plates, two outside hammers, a brass-capped
hinge pin and a walnut stock with bone inlays. Held low on the right, big in frame, both hands
on it.

The gun is built in its own frame (x right, y along the barrels, z up, origin on the breech
face between the barrels) and placed so the barrels run from the lower right towards the
middle of the screen. Its pieces are drawn a fifth larger than life (SCALE) so the gun, not the
sleeves, fills the frame; the hands keep their size.
"""

from types import SimpleNamespace

from mathutils import Matrix, Vector

from viewmodels import profiles
from viewmodels import shapes as sh
from viewmodels.hands import Hand, frame, wrap
from viewmodels.motion import turn, within
from viewmodels.rig import Rig, Skin, point

HINGE = Vector((0, 0.05, -0.025))
BORE_X = 0.0128
BARREL = 0.68
SHELL = 0.065
OPEN = -40.0
HOLD = Vector((0.11, 0.5, -0.16))
AIM = Vector((-0.55, 3.0, 0.0))
CANT = 12.0
# The shoulders the forearms come from (armature space): the left forearm rises steeply from
# below the screen to the fore-end, so only the hand and the cuff show.
RANCHOR = Vector((0.3, 0.05, -0.6))
LANCHOR = Vector((-0.2, 0.3, -0.7))
SCALE = 1.2
# Hammers: pivot on each lock plate, modelled cocked (turned back by FALL degrees from
# resting on the striker); they fall forward by FALL degrees.
HAMMER = Vector((0.0265, -0.04, 0.004))
FALL = 38.0
LEVER = Vector((0, -0.05, 0.019))


def scaled(place):
    """A hand frame given in life-size gun units, moved to where it lies on the larger gun."""
    result = place.copy()
    result.translation = place.translation * SCALE
    return result


GRIP_R = scaled(wrap("r", (0, -0.135, -0.019), (0, 1, 0.25), (0.4, 0, 0.9), 0.016, 20))
FORE_L = scaled(wrap("l", (0, 0.17, -0.022), (0, 1, 0), (-0.6, 0, -0.8), 0.02, 40))
# The left hand pushing two shells home, reaching over from the left so its forearm stays
# out of the middle of the picture; the shells lie under its fingers.
SEAT_L = scaled(frame((-0.075, -0.035, -0.02), (0.85, 0.5, 0.25), (-0.2, -0.3, 1)))
BLUED = ("blued", "iron_edge", "bore")
CASE = ("case", "iron_edge", "plate")
SHELL_MATERIALS = ("hull", "shell_brass", "primer")
INLAY = ("walnut", "walnut", "inlay")


def placement():
    """The gun frame: breech face at HOLD, barrels towards AIM, canted a little."""
    return sh.aim(HOLD, AIM, (0, 0, 1)) @ turn((0, CANT, 0))


def opened(gun, angle):
    """How the barrels move in armature space when broken open by angle degrees."""
    return within(gun, turn((angle, 0, 0), HINGE * SCALE))


def build():
    gun = placement()
    body = gun @ Matrix.Scale(SCALE, 4)
    up = gun.col[2].xyz
    rig = Rig("shotgun")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("gun", body @ Vector((0, -0.12, -0.02)), body @ Vector((0, 0.0, -0.02)), "root", up)
    rig.bone("barrels", body @ HINGE, body @ (HINGE + Vector((0, 0.2, 0))), "gun", up)
    rig.bone("lever", body @ LEVER, body @ (LEVER + Vector((0, -0.03, 0))), "gun", up)
    for index, side in enumerate((-1, 1)):
        pivot = Vector((HAMMER.x * side, HAMMER.y, HAMMER.z))
        rig.bone(f"hammer_{index + 1}", body @ pivot, body @ (pivot + Vector((0, 0.02, 0))), "gun", up)
        rig.bone(f"shell_{index + 1}", body @ Vector((BORE_X * side, 0, 0)), body @ Vector((BORE_X * side, SHELL, 0)), "barrels", up)
    right = Hand("r", gun @ GRIP_R, RANCHOR, rig, "gun", follow=0.3)
    left = Hand("l", gun @ FORE_L, LANCHOR, rig, follow=0.15)
    seat = opened(gun, OPEN) @ gun @ SEAT_L
    for index, side in enumerate((-1, 1)):
        place = left.place @ seat.inverted() @ opened(gun, OPEN) @ body @ Matrix.Translation((BORE_X * side, 0, 0))
        rig.bone(f"load_{index + 1}", place.translation, place @ Vector((0, SHELL, 0)), left.name, place.col[2].xyz)
    rig.build()
    skin = Skin("shotgun_mesh")
    _stock(skin, body)
    _action(skin, body)
    _hammers(skin, body)
    _barrels(skin, body)
    _fore_end(skin, body)
    for index, side in enumerate((-1, 1)):
        skin.add(shell(), f"shell_{index + 1}", body @ Matrix.Translation((BORE_X * side, 0, 0)), SHELL_MATERIALS)
        skin.add(shell(), f"load_{index + 1}", rig.rest(f"load_{index + 1}"), SHELL_MATERIALS)
    right.skin(skin)
    left.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    point("muzzle", rig, "barrels", body @ Matrix.Translation((0, BARREL + 0.004, 0)))
    point("ejector", rig, "barrels", body @ Matrix.Translation((0, -0.01, 0.006)) @ turn((140, 0, 0)))
    return SimpleNamespace(rig=rig, gun=gun, right=right, left=left, triangles=triangles)


def shell():
    """A 12 bore paper shell along +y: a brass head with a rim and a copper primer cup at
    y = 0, the red paper hull rolled into a crimp at 65 mm."""
    profile = [(0.0, -0.0004), (0.0027, -0.0004), (0.0027, 0.0), (0.0108, 0.0), (0.0108, 0.0016),
               (0.0099, 0.0018), (0.0099, 0.016), (0.0093, 0.0165), (0.0093, SHELL - 0.005),
               (0.0084, SHELL - 0.0015), (0.0062, SHELL), (0.0, SHELL - 0.002)]
    return sh.lathe(profile, 16, edge_rows=(2, 3, 4, 5, 6), third_rows=(0, 1))


def _barrels(skin, gun):
    """Two tubes, thick over the chambers (open at the breech, with a bright ring round each
    chamber mouth), joined by a raised top rib with a brass bead and a flat bottom rib, and
    the lumps that lock into the action."""
    for side in (-1, 1):
        profile = [(0.0, 0.03), (0.0099, 0.03), (0.0099, 0.0), (0.0142, 0.0), (0.0142, 0.06), (0.0132, 0.12),
                   (0.0122, 0.4), (0.0118, BARREL - 0.006), (0.0123, BARREL - 0.003), (0.0121, BARREL),
                   (0.0095, BARREL), (0.0095, BARREL - 0.05), (0.0, BARREL - 0.05)]
        skin.add(sh.lathe(profile, 18, edge_rows=(2, 7, 8), third_rows=(0, 1, 9, 10)), "barrels",
                 gun @ Matrix.Translation((BORE_X * side, 0, 0)), BLUED)
    rib = sh.box((0.0095, BARREL - 0.004, 0.009), 0.0015)
    for vert in rib.verts:
        if vert.co.z > 0:
            vert.co.z -= 0.003 * (vert.co.y + BARREL / 2) / BARREL
    skin.add(rib, "barrels", gun @ sh.frame((0, BARREL / 2, 0.0098)), BLUED)
    skin.add(sh.box((0.011, BARREL - 0.04, 0.008), 0.0015), "barrels", gun @ sh.frame((0, BARREL / 2 + 0.01, -0.0095)), BLUED)
    skin.add(sh.ellipsoid((0.0024, 0.0024, 0.0024), 8, 5), "barrels", gun @ sh.frame((0, BARREL - 0.01, 0.0135)), ("brass",))
    skin.add(sh.box((0.026, 0.05, 0.016), 0.003), "barrels", gun @ sh.frame((0, 0.03, -0.017)), BLUED)


def _fore_end(skin, gun):
    """The rounded splinter fore-end under the barrels, its iron, and a bone inlay on the side
    that faces the player."""
    wood = sh.loft([(0.06, 0.017, 0.011, -0.02), (0.09, 0.022, 0.016, -0.022), (0.2, 0.022, 0.0165, -0.022),
                    (0.27, 0.019, 0.014, -0.02), (0.3, 0.014, 0.01, -0.018)], 16, 2.4, (0.0, 0.012))
    skin.add(wood, "barrels", gun, ("walnut",))
    iron = sh.loft([(0.045, 0.019, 0.011, -0.022), (0.075, 0.021, 0.014, -0.023)], 16, 2.6, (0.004, 0.006))
    skin.add(iron, "barrels", gun, CASE)
    inlay = sh.prism([(-0.055, 0.0), (-0.04, 0.007), (0.04, 0.007), (0.055, 0.0), (0.04, -0.007), (-0.04, -0.007)],
                     0.002, carved=True)
    skin.add(inlay, "barrels", gun @ sh.frame((-0.0212, 0.175, -0.022), (0, 0, 90)), INLAY)


def _action(skin, gun):
    """The action body with its fences, the bar running forward to the hinge, the engraved
    lock plates, the hinge pin, the top lever, the trigger guard and the two triggers."""
    skin.add(sh.loft([(-0.08, 0.02, 0.022, -0.01), (-0.03, 0.022, 0.025, -0.008), (0.0, 0.022, 0.025, -0.008)],
                     16, 3.6, (0.006, 0.0)), "gun", gun, CASE)
    skin.add(sh.loft([(0.0, 0.021, 0.012, -0.024), (0.06, 0.02, 0.011, -0.025)], 16, 3.0, (0.0, 0.008)), "gun", gun, CASE)
    for side in (-1, 1):
        skin.add(sh.ellipsoid((0.012, 0.009, 0.012), 12, 6), "gun", gun @ sh.frame((BORE_X * side, -0.006, 0.0)), CASE)
        cap = sh.lathe([(0.0, 0.0), (0.0062, 0.0), (0.0062, 0.0018), (0.004, 0.0028), (0.0, 0.0028)], 12)
        skin.add(cap, "gun", gun @ sh.frame(HINGE + Vector((0.0235 * side, 0, 0)), (0, 0, -90 * side)), ("brass",))
    pin = sh.lathe([(0.0, -0.024), (0.009, -0.024), (0.009, 0.024), (0.0, 0.024)], 12, edge_rows=(0, 2))
    skin.add(pin, "gun", gun @ sh.frame(HINGE, (0, 0, 90)), CASE)
    for side in (-1, 1):
        skin.add(sh.prism(list(profiles.LOCK_PLATE), 0.003, 0.0008, carved=True), "gun",
                 gun @ sh.frame((0.0215 * side, 0, 0), (0, 0, 90)), CASE)
    # The top lever seen from above: a flat bar along the top strap that sweeps to the right
    # into a chequered thumb piece. Points are (x, back) in metres.
    plan = [(-0.0045, -0.004), (0.0045, -0.004), (0.006, 0.014), (0.014, 0.024), (0.026, 0.028),
            (0.029, 0.034), (0.022, 0.038), (0.01, 0.033), (-0.002, 0.02)]
    lever = sh.prism(plan, 0.0042, 0.001)
    skin.add(lever, "lever", gun @ Matrix.Translation(LEVER) @ turn((90, 0, 0)), CASE)
    guard = sh.tube([(0, -0.012, -0.034), (0, -0.022, -0.054), (0, -0.045, -0.065), (0, -0.075, -0.061),
                     (0, -0.1, -0.05), (0, -0.13, -0.04)], (0.003,) * 6, 8)
    skin.add(guard, "gun", gun, CASE)
    for y, length in ((-0.038, 0.024), (-0.054, 0.022)):
        blade = sh.tube([(0, y, -0.034), (0, y - 0.003, -0.034 - length * 0.6), (0, y - 0.009, -0.034 - length)],
                        (0.0024, 0.0022, 0.0018), 6)
        skin.add(blade, "gun", gun, CASE)


def _hammers(skin, gun):
    """Outside hammers on the lock plates: flat swan-necked hammers with a bevelled edge that
    catches the light, cocked back, and a screw head on the pivot."""
    for index, side in enumerate((-1, 1)):
        bone = f"hammer_{index + 1}"
        pivot = Vector((HAMMER.x * side, HAMMER.y, HAMMER.z))
        hammer = sh.prism(list(profiles.HAMMER), 0.0062, 0.0011)
        skin.add(hammer, bone, gun @ Matrix.Translation(pivot) @ turn((FALL, 0, 0)) @ sh.frame(turn=(0, 0, 90)), CASE)
        screw = sh.lathe([(0.0, 0.0), (0.0042, 0.0), (0.0042, 0.0012), (0.003, 0.0022), (0.0, 0.0022)], 12, edge_rows=(1, 2))
        skin.add(screw, bone, gun @ sh.frame(pivot + Vector((0.0031 * side, 0, 0)), (0, 0, -90 * side)), CASE)


def _stock(skin, gun):
    """Wrist (chequered, darkened by the hand) and butt, oval in section, a bone inlay on the
    side that faces the player."""
    points = [(0, -0.07, -0.006), (0, -0.1, -0.013), (0, -0.14, -0.023), (0, -0.175, -0.033),
              (0, -0.21, -0.045), (0, -0.29, -0.056), (0, -0.37, -0.063), (0, -0.41, -0.064)]
    radii = (0.022, 0.0195, 0.019, 0.021, 0.033, 0.046, 0.055, 0.055)
    stock = sh.tube(points, radii, 16, third_rows=(1, 2))
    for vert in stock.verts:
        vert.co.x *= 0.74 if vert.co.y > -0.18 else 0.44
    skin.add(stock, "gun", gun, ("walnut", "walnut_edge", "walnut_grip"))
    inlay = sh.prism([(-0.045, 0.0), (-0.032, 0.009), (0.032, 0.009), (0.045, 0.0), (0.032, -0.009), (-0.032, -0.009)],
                     0.002, carved=True)
    skin.add(inlay, "gun", gun @ sh.frame((-0.0192, -0.28, -0.055), (0, 0, 90)), INLAY)
