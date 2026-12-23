"""The bear rifle: a heavy bolt-action mountain rifle with a long octagonal-to-round blued
barrel, a big blade front sight and a folding rear leaf, a round receiver with a flat engraved
left side plate, a polished bolt with a straight handle and a pear-shaped knob, an engraved
bolt shroud and floorplate, a walnut stock with a horn schnabel tip and a cheek piece, a steel
buttplate and a leather sling hanging from the fore-end swivel. Both hands on it.

The rifle is built in its own frame (x right, y along the barrel, z up, origin on the bore
axis at the front of the receiver) and placed so the barrel runs from the lower right towards
the middle of the screen, turned so its left side reads. Pieces are drawn a little larger than
life (SCALE); the hands keep their size.
"""

import math
from types import SimpleNamespace

import bmesh
from mathutils import Matrix, Vector

from viewmodels import profiles
from viewmodels import shapes as sh
from viewmodels.hands import Hand, wrap
from viewmodels.motion import turn
from viewmodels.rig import Rig, Skin, point

SCALE = 1.4
BARREL = 0.5
OCTAGON = 0.22
EIGHT = 0.0138
RECEIVER = 0.0165
BOLT = 0.0088
BOLT_FRONT = -0.006
HANDLE_Y = -0.16
HANDLE = Vector((0.05, -0.008, -0.019))
TRAVEL = 0.088
CASE = 0.072
SWIVEL = Vector((0, 0.28, -0.035))
TRIGGER = Vector((0, -0.138, -0.048))
HOLD = Vector((0.07, 0.651, -0.136))
AIM = Vector((-0.695, 3.546, 0.065))
CANT = 10.0
RANCHOR = Vector((0.3, 0.05, -0.6))
LANCHOR = Vector((-0.2, 0.3, -0.7))
BLUED = ("blued", "iron_edge", "bore")
STEEL = ("bolt", "iron_edge")
WOOD = ("walnut", "walnut_edge", "walnut_grip")
BRASS = ("brass", "brass")


def scaled(centre):
    return Vector(centre) * SCALE


GRIP_R = wrap("r", scaled((0, -0.226, -0.026)), (0, 1, 0.3), (0.4, 0, 0.9), 0.019, 20)
FORE_L = wrap("l", scaled((0, 0.2, -0.027)), (0, 1, 0), (-0.6, 0, -0.8), 0.024, 40)


def placement():
    """The rifle frame: receiver front at HOLD, barrel towards AIM, canted a little."""
    return sh.aim(HOLD, AIM, (0, 0, 1)) @ turn((0, CANT, 0))


def knob(size=1.0):
    """The knob's frame in the rifle frame, the bolt closed: at the end of the handle, +y along
    the handle, +z up. size 1 is life size; SCALE gives where it is drawn."""
    root = Vector((BOLT, HANDLE_Y, 0.0)) * size
    return sh.aim(root + HANDLE * size, root + HANDLE * size * 1.5, (0, 0, 1))


def build():
    gun = placement()
    body = gun @ Matrix.Scale(SCALE, 4)
    up = gun.col[2].xyz
    rig = Rig("rifle")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    rig.bone("gun", body @ Vector((0, -0.2, -0.02)), body @ Vector((0, 0.0, -0.02)), "root", up)
    rig.bone("bolt", body @ Vector((0, HANDLE_Y, 0)), body @ Vector((0, HANDLE_Y + 0.1, 0)), "gun", up)
    rig.bone("case", body @ Vector((0, BOLT_FRONT, 0)), body @ Vector((0, BOLT_FRONT + CASE, 0)), "gun", up)
    rig.bone("trigger", body @ TRIGGER, body @ (TRIGGER + Vector((0, 0.01, 0))), "gun", up)
    rig.bone("sling_1", body @ SWIVEL, body @ (SWIVEL + Vector((0, -0.02, -0.1))), "gun", gun.col[1].xyz)
    rig.bone("sling_2", body @ (SWIVEL + Vector((0, -0.02, -0.1))), body @ (SWIVEL + Vector((0, -0.08, -0.2))),
             "sling_1", gun.col[1].xyz)
    right = Hand("r", gun @ GRIP_R, RANCHOR, rig, "gun", follow=0.3)
    left = Hand("l", gun @ FORE_L, LANCHOR, rig, follow=0.15)
    rig.build()
    skin = Skin("rifle_mesh")
    _barrel(skin, body)
    _sights(skin, body)
    _receiver(skin, body)
    _bolt(skin, body)
    _bottom(skin, body)
    _stock(skin, body)
    _sling(skin, body)
    skin.add(cartridge(), "case", body @ Matrix.Translation((0, BOLT_FRONT, 0)), ("shell_brass", "shell_brass", "primer"))
    right.skin(skin)
    left.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    point("muzzle", rig, "gun", body @ Matrix.Translation((0, BARREL + 0.004, 0)))
    port = Vector((0.012, -0.075, 0.012))
    point("ejector", rig, "gun", body @ sh.aim(port, port + Vector((0.7, -0.3, 0.65)), (0, 1, 0)))
    return SimpleNamespace(rig=rig, gun=gun, right=right, left=left, triangles=triangles)


def cartridge():
    """A big rimless brass case along +y: an extractor groove and a primer at y = 0, a long
    body, a sloped shoulder and a short neck, emptied."""
    profile = [(0.0, 0.0), (0.0024, 0.0), (0.0024, -0.0003), (0.0062, -0.0003), (0.0063, 0.0012),
               (0.0052, 0.0016), (0.0052, 0.0032), (0.0064, 0.0036), (0.006, 0.056), (0.0046, 0.062),
               (0.0044, CASE), (0.0038, CASE), (0.0038, CASE - 0.01), (0.0, CASE - 0.01)]
    return sh.lathe(profile, 14, edge_rows=(3, 4, 9, 10), third_rows=(0,))


def _barrel(skin, body):
    """The octagonal breech half of the barrel, a collar, the round muzzle half, the bright
    crown and the dark bore."""
    octagon = sh.lathe([(0.0, -0.001), (EIGHT, -0.001), (EIGHT, OCTAGON), (0.0, OCTAGON)], 8, edge_rows=(0,))
    skin.add(octagon, "gun", body @ turn((0, 22.5, 0)), BLUED)
    collar = sh.lathe([(0.0, OCTAGON - 0.002), (0.0124, OCTAGON - 0.002), (0.0128, OCTAGON + 0.002),
                       (0.0124, OCTAGON + 0.006), (0.0, OCTAGON + 0.006)], 20, edge_rows=(1, 2))
    skin.add(collar, "gun", body, BLUED)
    profile = [(0.0, OCTAGON), (0.0117, OCTAGON), (0.0098, BARREL - 0.003), (0.0094, BARREL),
               (0.0052, BARREL), (0.0046, BARREL - 0.0008), (0.0046, BARREL - 0.05), (0.0, BARREL - 0.05)]
    skin.add(sh.lathe(profile, 20, edge_rows=(2, 3), third_rows=(4, 5)), "gun", body, BLUED)


def _sights(skin, body):
    """The big blade front sight on its ramp with a brass bead, and the folding rear leaf on a
    base, one leaf up and one folded flat."""
    top = EIGHT * math.cos(math.radians(22.5))
    ramp = sh.box((0.008, 0.03, 0.004), 0.0012)
    skin.add(ramp, "gun", body @ sh.frame((0, 0.478, 0.0105)), BLUED)
    blade = sh.prism(list(profiles.FRONT_SIGHT), 0.0028, 0.0005)
    skin.add(blade, "gun", body @ sh.frame((0, 0.48, 0.011), (0, 0, 90)), BLUED)
    skin.add(sh.ellipsoid((0.0017, 0.0017, 0.0017), 8, 5), "gun", body @ sh.frame((0, 0.4825, 0.0236)), BRASS)
    base = sh.box((0.014, 0.018, 0.0032), 0.0008)
    skin.add(base, "gun", body @ sh.frame((0, 0.16, top + 0.0014)), BLUED)
    leaf = sh.prism(list(profiles.REAR_LEAF), 0.0015, 0.0003)
    skin.add(leaf, "gun", body @ sh.frame((0, 0.163, top + 0.0028)), BLUED)
    folded = sh.box((0.016, 0.012, 0.0012), 0.0003)
    skin.add(folded, "gun", body @ sh.frame((0, 0.153, top + 0.0034)), BLUED)
    skin.add(sh.box((0.0004, 0.0004, 0.0035), 0.0), "gun", body @ sh.frame((0, 0.1622, top + 0.0062)), ("limewash",))


def _shell(inner, outer, y0, y1, a0, a1, steps=14):
    """A thick-walled part of a tube along y: from angle a0 to a1 (degrees from +x towards
    +z), with closed edges, so the bolt shows through the opening."""
    piece = bmesh.new()
    uv = piece.loops.layers.uv.verify()
    rings = []
    for step in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * step / steps)
        c, s = math.cos(a), math.sin(a)
        rings.append([piece.verts.new((c * r, y, s * r)) for r, y in ((outer, y0), (outer, y1), (inner, y1), (inner, y0))])
    for low, high in zip(rings, rings[1:]):
        for k in range(4):
            face = piece.faces.new((low[k], low[(k + 1) % 4], high[(k + 1) % 4], high[k]))
            face.material_index = sh.MAIN if k == 0 else sh.EDGE
    for ring, way in ((rings[0], 1), (rings[-1], -1)):
        face = piece.faces.new(ring[::way])
        face.material_index = sh.EDGE
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces)
    for face in piece.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv].uv = (math.atan2(co.z, co.x) * outer, co.y)
    return piece


def _receiver(skin, body):
    """The front ring, the rear bridge, the walls between them open at the top right (the
    ejection port), the engraved flat side plate and the tang screw."""
    ring = sh.lathe([(BOLT, 0.0), (RECEIVER - 0.001, 0.0), (RECEIVER, -0.0012), (RECEIVER, -0.036),
                     (BOLT, -0.036)], 24, edge_rows=(0, 1))
    skin.add(ring, "gun", body, BLUED)
    bridge = sh.lathe([(BOLT, -0.118), (RECEIVER, -0.118), (RECEIVER, -0.148), (RECEIVER - 0.004, -0.154),
                       (BOLT, -0.154)], 24, edge_rows=(0, 2))
    skin.add(bridge, "gun", body, BLUED)
    skin.add(_shell(BOLT + 0.0004, RECEIVER, -0.119, -0.035, 105, 352), "gun", body, BLUED)
    plate = sh.prism(list(profiles.RIFLE_SIDE), 0.0024, 0.0006, carved=True)
    skin.add(plate, "gun", body @ sh.frame((-0.0156, 0, 0), (0, 0, 90)), ("blued", "iron_edge", "rifle_side"))
    for y in (-0.02, -0.135):
        screw = sh.lathe([(0.0, 0.0), (0.0022, 0.0), (0.0022, 0.0006), (0.0012, 0.0011), (0.0, 0.0012)], 10, edge_rows=(1, 2))
        skin.add(screw, "gun", body @ sh.frame((-0.0168, y, -0.003), (0, 0, 90)), STEEL)


def _bolt(skin, body):
    """The polished bolt body with its locking lug, the straight handle with a pear knob and
    the engraved shroud at the back. All of it follows the bolt bone."""
    rod = sh.lathe([(0.0, BOLT_FRONT), (BOLT - 0.0008, BOLT_FRONT), (BOLT, BOLT_FRONT - 0.001),
                    (BOLT, -0.168), (0.0, -0.168)], 18, edge_rows=(0, 1))
    skin.add(rod, "bolt", body, STEEL)
    skin.add(sh.box((0.004, 0.012, 0.003), 0.0008), "bolt", body @ sh.frame((-0.006, -0.016, 0.006), (0, 45, 0)), STEEL)
    root = Vector((BOLT - 0.001, HANDLE_Y, 0.0))
    handle = sh.tube([root, root + HANDLE * 0.5, root + HANDLE], (0.0046, 0.0036, 0.0032), 10)
    skin.add(handle, "bolt", body, STEEL)
    pear = sh.lathe([(0.0, -0.002), (0.0038, 0.0), (0.0072, 0.006), (0.0084, 0.012), (0.0074, 0.018),
                     (0.0042, 0.022), (0.0, 0.0232)], 14, edge_rows=(3,))
    skin.add(pear, "bolt", body @ knob(), STEEL)
    shroud = sh.lathe([(0.0, -0.166), (0.0108, -0.166), (0.0118, -0.17), (0.0118, -0.186), (0.0104, -0.19),
                       (0.0, -0.19)], 20, edge_rows=(1, 3))
    skin.add(shroud, "bolt", body, BLUED)
    disc = sh.prism([(0.0098 * math.cos(2 * math.pi * k / 24), 0.0098 * math.sin(2 * math.pi * k / 24)) for k in range(24)],
                    0.0012, carved=True)
    skin.add(disc, "bolt", body @ sh.frame((0, -0.1905, 0)), ("blued", "iron_edge", "rifle_shroud"))
    skin.add(sh.box((0.003, 0.01, 0.006), 0.001), "bolt", body @ sh.frame((0, -0.18, 0.012)), BLUED)


def _bottom(skin, body):
    """The engraved floorplate under the action, the trigger guard and the trigger."""
    lie = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    floor = sh.prism(list(profiles.RIFLE_FLOOR), 0.0026, 0.0006, carved=True)
    skin.add(floor, "gun", body @ Matrix.Translation((0, -0.025, -0.0497)) @ lie, ("blued", "iron_edge", "rifle_floor"))
    guard = sh.tube([(0, -0.116, -0.049), (0, -0.12, -0.062), (0, -0.136, -0.071), (0, -0.158, -0.069),
                     (0, -0.178, -0.058), (0, -0.196, -0.046)], (0.0028,) * 6, 10)
    for vert in guard.verts:
        vert.co.x *= 1.6
    skin.add(guard, "gun", body, BLUED)
    blade = sh.tube([(0, 0.0, 0.002), (0, -0.002, -0.008), (0, -0.006, -0.015), (0, -0.0095, -0.018)],
                    (0.0024, 0.0022, 0.002, 0.0016), 8)
    for vert in blade.verts:
        vert.co.x *= 0.7
    skin.add(blade, "trigger", body @ Matrix.Translation(TRIGGER), STEEL)


def _stock(skin, body):
    """The walnut: the belly round the action running into the fore-end under the barrel,
    which ends in a horn schnabel tip, the chequered wrist, the butt with a cheek piece on
    the left, the steel buttplate and the brass swivel studs."""
    fore = sh.loft([(-0.19, 0.019, 0.019, -0.026), (-0.15, 0.02, 0.019, -0.03), (-0.012, 0.02, 0.019, -0.03),
                    (0.03, 0.0205, 0.021, -0.017), (0.2, 0.019, 0.019, -0.015), (0.33, 0.0168, 0.0165, -0.013),
                    (0.358, 0.0158, 0.0152, -0.012)], 18, 2.5)
    skin.add(fore, "gun", body, WOOD)
    tip = sh.loft([(0.356, 0.0158, 0.0152, -0.012), (0.366, 0.0162, 0.016, -0.0125), (0.378, 0.0155, 0.0162, -0.0145),
                   (0.386, 0.012, 0.012, -0.0168)], 18, 2.4, (0.0, 0.004))
    skin.add(tip, "gun", body, ("horn", "horn"))
    points = [(0, -0.17, -0.012), (0, -0.2, -0.018), (0, -0.23, -0.027), (0, -0.26, -0.034), (0, -0.3, -0.044),
              (0, -0.35, -0.052), (0, -0.45, -0.06), (0, -0.6, -0.068), (0, -0.64, -0.068)]
    radii = (0.019, 0.0182, 0.0176, 0.0185, 0.025, 0.036, 0.048, 0.053, 0.053)
    stock = sh.tube(points, radii, 18, third_rows=(1, 2))
    for vert in stock.verts:
        behind = min(max((-0.27 - vert.co.y) / 0.12, 0.0), 1.0)
        vert.co.x *= 0.78 - 0.33 * behind
    skin.add(stock, "gun", body, WOOD)
    cheek = sh.loft([(-0.36, 0.006, 0.016, 0.0), (-0.42, 0.008, 0.022, 0.0), (-0.52, 0.008, 0.022, 0.0),
                     (-0.56, 0.006, 0.018, 0.0)], 14, 2.2, (0.02, 0.01))
    skin.add(cheek, "gun", body @ sh.frame((-0.019, 0, -0.045)), WOOD)
    plate = sh.loft([(-0.643, 0.019, 0.055, -0.068), (-0.646, 0.0185, 0.054, -0.068)], 18, 2.4)
    skin.add(plate, "gun", body, STEEL)
    for at in (SWIVEL, Vector((0, -0.5, -0.12))):
        stud = sh.lathe([(0.0, 0.0), (0.0034, 0.0), (0.0034, 0.004), (0.0026, 0.007), (0.0, 0.007)], 10, edge_rows=(2,))
        skin.add(stud, "gun", body @ sh.frame(at + Vector((0, 0, 0.004)), (180, 0, 0)) @ turn((90, 0, 0)), BRASS)


def _sling(skin, body):
    """The leather sling hanging slack from the fore-end swivel: a brass loop through the stud,
    a flat strap bending down and back and twisting as it hangs, and a brass buckle at its
    loose end. Its
    upper half follows sling_1, its lower half sling_2, blended where they meet."""
    loop = sh.tube([(0, -0.006 * math.cos(a), -0.006 * math.sin(a) - 0.004) for a in
                    (math.radians(d) for d in range(0, 361, 30))], (0.0011,) * 13, 6, up=(1, 0, 0))
    skin.add(loop, "sling_1", body @ Matrix.Translation(SWIVEL), BRASS)
    path = [(0, 0.0, -0.014), (0, -0.004, -0.05), (0, -0.012, -0.1), (0, -0.026, -0.15), (0, -0.046, -0.19),
            (0, -0.072, -0.222), (0, -0.1, -0.244)]
    strap = sh.tube(path, (0.012,) * len(path), 8, up=(0, 1, 0))
    layer = strap.verts.layers.deform.verify()
    for vert in strap.verts:
        drop = min(max(-vert.co.z / 0.24, 0.0), 1.0)
        middle = _along(path, vert.co.z)
        twist = math.radians(75.0 * drop)
        side, ahead = vert.co.x * 0.16, vert.co.y - middle
        vert.co.x = side * math.cos(twist) - ahead * math.sin(twist)
        vert.co.y = middle + side * math.sin(twist) + ahead * math.cos(twist)
        lower = min(max((-0.08 - vert.co.z) / 0.06, 0.0), 1.0)
        vert[layer][0] = 1.0 - lower
        vert[layer][1] = lower
    skin.add_weighted(strap, ["sling_1", "sling_2"], body @ Matrix.Translation(SWIVEL), ("leather", "leather_edge"))
    buckle = sh.tube([(0, -0.012, 0.0), (0, 0.012, 0.0), (0, 0.012, -0.018), (0, -0.012, -0.018), (0, -0.012, 0.0)],
                     (0.0013,) * 5, 6, up=(1, 0, 0))
    skin.add(buckle, "sling_2", body @ Matrix.Translation(SWIVEL + Vector((0, -0.06, -0.2))) @ turn((35, 0, 0)), BRASS)


def _along(path, z):
    """Where a path hanging down through (x, y, z) points is along y at height z."""
    for (_, y0, z0), (_, y1, z1) in zip(path, path[1:]):
        if z1 <= z <= z0:
            return y0 + (y1 - y0) * (z - z0) / (z1 - z0)
    return path[0][1] if z > path[0][2] else path[-1][1]
