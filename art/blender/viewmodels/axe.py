"""The valaska: a shepherd's axe on a long slim hardwood shaft, a small narrow forged head
with a hammer-like poll and a honed edge, brass inlay bands and a carved geometric pattern on
the head. Held in the right hand; the left arm stays off screen.

The axe is built in its own frame: origin where the hand grips, +y up the shaft to the head,
+x the way the blade faces, z through the flat sides of the head.
"""

import math
from types import SimpleNamespace

import bmesh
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
    head = forged_head()
    skin.add(head, "axe", IDLE @ sh.frame((0, HEAD, 0), (-90, 0, 0)), ("axe_iron", "axe_edge", "axe_carved"))
    collar = sh.lathe([(0.0, -0.028), (0.0165, -0.028), (0.0178, -0.023), (0.0178, 0.023),
                       (0.0165, 0.028), (0.0, 0.028)], 12, edge_rows=(1, 3))
    skin.add(collar, "axe", IDLE @ sh.frame((0, HEAD, 0)), ("axe_iron", "axe_edge"))


# Thickness of the forging (metres, before SIZE) along x from the poll to the edge: a square
# hammer poll, a swelling round the eye, a thinning neck, then cheeks that taper to the edge.
THICKNESS = [(-0.054, 0.022), (-0.036, 0.02), (-0.026, 0.017), (-0.012, 0.026), (0.012, 0.026),
             (0.03, 0.016), (0.05, 0.011), (0.08, 0.006), (0.096, 0.0028), (0.104, 0.0007)]
# How square the cross section is (0 a box, 1 a lens): the poll is square, the blade a lens.
SQUARENESS = [(-0.054, 0.25), (-0.026, 0.35), (0.0, 0.55), (0.05, 0.85), (0.104, 1.0)]
STATIONS = 26
RING = 14


def _chains():
    """The outline split into its top and bottom edges, each as (x, z) running poll to edge."""
    top = sorted({(x, z) for x, z in HEAD_OUTLINE if z >= 0.0})
    bottom = sorted({(x, z) for x, z in HEAD_OUTLINE if z <= 0.0} | {(0.106, 0.008)})
    return top, bottom


def _interp(table, x):
    xs = [p[0] for p in table]
    if x <= xs[0]:
        return table[0][1]
    for (x0, y0), (x1, y1) in zip(table, table[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return y0 + (y1 - y0) * (t * t * (3 - 2 * t))
    return table[-1][1]


def forged_head():
    """The head as a forging instead of a flat cut-out: lofted cross sections from the poll
    to the edge, square and thick at the hammer poll, swelling round the eye, then cheeks
    that thin to a lens and a honed edge that curves (the bright second bevel, with a couple
    of small nicks). The flat cheeks carry the carved picture."""
    top, bottom = _chains()
    piece = bmesh.new()
    rings = []
    start, end = -0.0535, 0.104
    for i in range(STATIONS):
        t = i / (STATIONS - 1)
        x = start + (end - start) * (1 - (1 - t) ** 1.3)
        z_top = _interp(top, x)
        z_low = _interp(bottom, x)
        mid, half = (z_top + z_low) / 2, max((z_top - z_low) / 2, 0.004)
        thick = _interp(THICKNESS, x) / 2
        square = _interp(SQUARENESS, x)
        power = 0.18 + 0.82 * square
        ring = []
        for k in range(RING):
            angle = 2 * math.pi * k / RING
            c, s = math.cos(angle), math.sin(angle)
            y = thick * math.copysign(abs(c) ** power, c)
            z = mid + half * math.copysign(abs(s) ** power, s)
            bulge = 0.0
            if x > 0.088:
                across = (z - mid) / half
                bulge = 0.006 * (1 - across * across) * (x - 0.088) / (end - 0.088)
            nick = -0.0012 if x > 0.1 and k in (3, 10) else 0.0
            ring.append(piece.verts.new(((x + bulge + nick) * SIZE, y * SIZE, z * SIZE)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(RING):
            piece.faces.new((a[k], a[(k + 1) % RING], b[(k + 1) % RING], b[k]))
    piece.faces.new(list(reversed(rings[0])))
    piece.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces)
    sh._box_uv(piece)
    uv = piece.loops.layers.uv.verify()
    for face in piece.faces:
        centre = face.calc_center_median()
        x = centre.x / SIZE
        if x > 0.093:
            face.material_index = sh.EDGE
        elif -0.02 < x < 0.09 and abs(face.normal.y) > 0.75:
            face.material_index = sh.THIRD
            for loop in face.loops:
                u = (loop.vert.co.x / SIZE + 0.054) / 0.16
                v = (loop.vert.co.z / SIZE + 0.032) / 0.057
                loop[uv].uv = (u if face.normal.y < 0 else 1 - u, v)
    return piece
