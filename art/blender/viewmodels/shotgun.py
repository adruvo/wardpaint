"""The double-barrelled hunting shotgun: an old side-by-side boxlock with a walnut stock, held
low on the right, the left hand under the fore-end.

The gun is built in its own frame (x right, y along the barrels, z up, origin on the breech
face between the barrels) and placed so the barrels aim at the crosshair 20 m ahead.
"""

from types import SimpleNamespace

from mathutils import Matrix, Vector

from viewmodels import shapes as sh
from viewmodels.hands import Hand, frame
from viewmodels.motion import turn, within
from viewmodels.rig import Rig, Skin, point

HINGE = Vector((0, 0.045, -0.021))
BORE_X = 0.0122
BARREL = 0.52
SHELL = 0.065
OPEN = -38.0
HOLD = Vector((0.27, 0.31, -0.155))
CANT = -5.0
GRIP_R = frame((0.027, -0.141, 0.009), (0.0, 0.55, -0.83), (1, 0, 0.35))
FORE_L = frame((-0.036, 0.06, -0.056), (0.55, 0.8, 0.12), (-0.55, 0, -0.85))
# The left hand pushing two shells home: they lie under its knuckles, 10 cm ahead of the wrist.
SEAT_L = frame((0.0, -0.095, -0.03), (0, 1, 0.35), (-0.6, 0, 1))


def placement():
    """The gun frame: breech face at HOLD, barrels at the point 20 m ahead, slightly canted."""
    return sh.aim(HOLD, (0, 20, 0), (0, 0, 1)) @ turn((0, CANT, 0))


def opened(gun, angle):
    """How the barrels move in armature space when broken open by angle degrees."""
    return within(gun, turn((angle, 0, 0), HINGE))


def build():
    gun = placement()
    rig = Rig("shotgun")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("gun", gun @ Vector((0, -0.12, -0.02)), gun @ Vector((0, 0.0, -0.02)), "root", gun.col[2].xyz)
    rig.bone("barrels", gun @ HINGE, gun @ (HINGE + Vector((0, 0.2, 0))), "gun", gun.col[2].xyz)
    for index, x in enumerate((-BORE_X, BORE_X)):
        rig.bone(f"shell_{index + 1}", gun @ Vector((x, 0, 0)), gun @ Vector((x, SHELL, 0)), "barrels", gun.col[2].xyz)
    right = Hand("r", gun @ GRIP_R, (0.42, -0.3, -0.22), rig, "gun")
    left = Hand("l", gun @ FORE_L, (-0.08, -0.1, -0.5), rig)
    seat = opened(gun, OPEN) @ gun @ SEAT_L
    for index, x in enumerate((-BORE_X, BORE_X)):
        place = left.place @ seat.inverted() @ opened(gun, OPEN) @ gun @ Matrix.Translation((x, 0, 0))
        rig.bone(f"load_{index + 1}", place.translation, place @ Vector((0, SHELL, 0)), left.name, place.col[2].xyz)
    rig.build()
    skin = Skin("shotgun_mesh")
    _stock(skin, gun)
    _action(skin, gun)
    _barrels(skin, gun)
    for index, x in enumerate((-BORE_X, BORE_X)):
        skin.add(shell(), f"shell_{index + 1}", gun @ Matrix.Translation((x, 0, 0)), ("hull", "shell_brass", "shell_brass"))
        skin.add(shell(), f"load_{index + 1}", rig.rest(f"load_{index + 1}"), ("hull", "shell_brass", "shell_brass"))
    right.skin(skin)
    left.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    point("muzzle", rig, "barrels", gun @ Matrix.Translation((0, BARREL + 0.004, 0)))
    point("ejector", rig, "barrels", gun @ Matrix.Translation((0, -0.01, 0.006)) @ turn((140, 0, 0)))
    return SimpleNamespace(rig=rig, gun=gun, right=right, left=left, triangles=triangles)


def shell():
    """A 12 bore paper shell along +y: rim and brass head at y = 0, crimped end at 65 mm."""
    profile = [(0.0, 0.0), (0.0106, 0.0), (0.0106, 0.0016), (0.0097, 0.0018), (0.0097, 0.016),
               (0.0091, 0.0165), (0.0091, SHELL - 0.004), (0.0075, SHELL), (0.0, SHELL)]
    return sh.lathe(profile, 12, edge_rows=(0, 1, 2, 3, 4))


def _barrels(skin, gun):
    names = ("iron", "iron_edge", "bore")
    for x in (-BORE_X, BORE_X):
        profile = [(0.0, 0.0), (0.0126, 0.0), (0.0126, 0.035), (0.0119, 0.12), (0.0113, BARREL - 0.003),
                   (0.0108, BARREL), (0.0093, BARREL), (0.0093, BARREL - 0.05), (0.0, BARREL - 0.05)]
        skin.add(sh.lathe(profile, 16, edge_rows=(0, 4), third_rows=(5, 6)), "barrels",
                 gun @ Matrix.Translation((x, 0, 0)), names)
    skin.add(sh.box((0.0075, BARREL - 0.01, 0.0055), 0.0015), "barrels", gun @ sh.frame((0, BARREL / 2, 0.0112)), names)
    skin.add(sh.box((0.009, BARREL - 0.03, 0.007), 0.0015), "barrels", gun @ sh.frame((0, BARREL / 2, -0.0105)), names)
    skin.add(sh.ellipsoid((0.0021, 0.0021, 0.0021), 8, 5), "barrels", gun @ sh.frame((0, BARREL - 0.008, 0.0152)), ("brass",))
    skin.add(sh.box((0.026, 0.05, 0.016), 0.003), "barrels", gun @ sh.frame((0, 0.03, -0.016)), names)
    fore = sh.box((0.036, 0.15, 0.024), 0.009, 3)
    for vert in fore.verts:
        vert.co.x *= 1 - 0.15 * max(vert.co.y, 0) / 0.075
    skin.add(fore, "barrels", gun @ sh.frame((0, 0.135, -0.023)), ("walnut",))
    skin.add(sh.box((0.03, 0.03, 0.008), 0.002), "barrels", gun @ sh.frame((0, 0.07, -0.034)), names)


def _action(skin, gun):
    names = ("iron", "iron_edge", "plate")
    skin.add(sh.box((0.042, 0.066, 0.046), 0.004), "gun", gun @ sh.frame((0, -0.033, -0.008)), names)
    skin.add(sh.box((0.042, 0.06, 0.02), 0.004), "gun", gun @ sh.frame((0, 0.025, -0.026)), names)
    skin.add(sh.lathe([(0.0, -0.022), (0.009, -0.022), (0.009, 0.022), (0.0, 0.022)], 12, edge_rows=(0, 2)),
             "gun", gun @ sh.frame(HINGE, (0, 0, 90)), names)
    outline = [(-0.064, 0.006), (-0.059, 0.012), (-0.004, 0.012), (0.0, 0.008), (0.0, -0.026),
               (-0.008, -0.033), (-0.05, -0.033), (-0.064, -0.02)]
    for side in (-1, 1):
        skin.add(sh.prism(outline, 0.003, 0.0008, carved=True), "gun",
                 gun @ sh.frame((0.0214 * side, 0, 0), (0, 0, 90)), names)
    lever = sh.tube([(0, -0.075, 0.017), (0.006, -0.058, 0.019), (0.02, -0.048, 0.02)], (0.004, 0.0045, 0.005), 8)
    skin.add(lever, "gun", gun, names)
    skin.add(sh.box((0.007, 0.012, 0.004), 0.0012), "gun", gun @ sh.frame((0, -0.085, 0.016)), names)
    guard = sh.tube([(0, -0.012, -0.03), (0, -0.022, -0.05), (0, -0.045, -0.06), (0, -0.075, -0.056),
                     (0, -0.1, -0.045), (0, -0.125, -0.036)], (0.0028,) * 6, 8)
    skin.add(guard, "gun", gun, names)
    for y, length in ((-0.038, 0.022), (-0.052, 0.02)):
        blade = sh.tube([(0, y, -0.03), (0, y - 0.003, -0.03 - length * 0.6), (0, y - 0.008, -0.03 - length)],
                        (0.0022, 0.002, 0.0017), 6)
        skin.add(blade, "gun", gun, names)


def _stock(skin, gun):
    """Wrist (darkened grip) and butt, oval in section."""
    points = [(0, -0.062, -0.006), (0, -0.09, -0.012), (0, -0.13, -0.022), (0, -0.165, -0.032),
              (0, -0.2, -0.045), (0, -0.28, -0.055), (0, -0.36, -0.062), (0, -0.4, -0.063)]
    radii = (0.021, 0.018, 0.0175, 0.02, 0.032, 0.045, 0.054, 0.054)
    stock = sh.tube(points, radii, 14, third_rows=(0, 1, 2))
    for vert in stock.verts:
        vert.co.x *= 0.72 if vert.co.y > -0.17 else 0.42
    skin.add(stock, "gun", gun, ("walnut", "walnut_edge", "walnut_grip"))
