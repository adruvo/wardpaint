"""The details of the vodník's face that make it a water spirit's and not a cartoon frog's: a
heavy brow ridge that shades the eyes, small sunk yellow-green eyes with a dark slit pupil
and a swollen lower lid, the wide mouth slit kept inside the head, a drooping lower lip on the
jaw, and gill folds down both sides of the neck."""

import math

from mathutils import Vector

from . import geometry as g
from .vodnik_model import EYES, MOUTH_AREA, SKIN, SKIN_AREA


def _weigh(mesh, start, weights):
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = dict(weights)


def on_head(rows, centre_y, angle, z, lift=1.0):
    """A point on the head's surface at an azimuth (0 forward) and height, from the head rings
    (height, half width, back, front), pushed out by `lift`."""
    below = max([r for r in rows if r[0] <= z], default=rows[0], key=lambda r: r[0])
    above = min([r for r in rows if r[0] >= z], default=rows[-1], key=lambda r: r[0])
    share = 0.0 if above[0] == below[0] else (z - below[0]) / (above[0] - below[0])
    half = below[1] + (above[1] - below[1]) * share
    front = below[3] + (above[3] - below[3]) * share
    back = below[2] + (above[2] - below[2]) * share
    depth = front if math.cos(angle) >= 0.0 else back
    return Vector((math.sin(angle) * half * lift, centre_y + math.cos(angle) * depth * lift, z))


def brow(mesh, rows, centre_y):
    """A thick ridge over both eyes that overhangs them, sagging over the nose."""
    points = []
    for k in range(11):
        angle = math.radians(-58.0 + 116.0 * k / 10)
        point = on_head(rows, centre_y, angle, 1.787 - 0.012 * math.cos(angle * 3.0), 1.06)
        points.append(point)
    start = len(mesh.co)
    sizes = [(0.03 + 0.016 * math.sin(math.pi * k / 10), 0.03, 0.026) for k in range(11)]
    g.loft(mesh, points, sizes, 6, SKIN, SKIN_AREA, 3.0, caps=(True, True))
    _weigh(mesh, start, {"head": 1.0})


def mouth(mesh, rows, centre_y, jaw_rows):
    """The closed mouth: a dark slit round the front of the head, its corners turned down and
    stopping short of the sides; under it a heavy lower lip that hangs at the middle."""
    lip_z = rows[0][0]
    slit = []
    for k in range(11):
        angle = math.radians(-46.0 + 92.0 * k / 10)
        corner = (abs(angle) / math.radians(46.0)) ** 2
        slit.append(on_head(rows, centre_y, angle, lip_z + 0.004 - 0.024 * corner, 1.0 - 0.02 * corner))
    start = len(mesh.co)
    g.loft(mesh, slit, [(0.006, 0.006, 0.005)] * len(slit), 5, SKIN, MOUTH_AREA, 3.0, caps=(True, True))
    _weigh(mesh, start, {"head": 1.0})
    lip = []
    for k in range(9):
        angle = math.radians(-42.0 + 84.0 * k / 8)
        sag = math.cos(angle * 1.6) * 0.012
        lip.append(on_head(jaw_rows, centre_y, angle, jaw_rows[-1][0] - 0.036 - sag, 1.03))
    start = len(mesh.co)
    sizes = [(0.012 + 0.012 * math.sin(math.pi * k / 8), 0.016, 0.012) for k in range(9)]
    g.loft(mesh, lip, sizes, 6, SKIN, SKIN_AREA, 3.0, caps=(True, True))
    _weigh(mesh, start, {"jaw": 1.0})


def eye(mesh, rows, centre_y, side):
    """A small ball sunk in the head under the brow, a dark slit pupil on its front and a
    swollen lid under it."""
    angle = math.radians(28.0 * side)
    surface = on_head(rows, centre_y, angle, 1.742)
    inward = (surface - Vector((0.0, centre_y, 1.742))).normalized()
    radius = 0.021
    centre = surface - inward * 0.008
    start = len(mesh.co)
    rings = [centre + inward * (radius * (-1.0 + 2.0 * k / 4)) for k in range(5)]
    radii = [0.003, radius * 0.86, radius, radius * 0.86, 0.003]
    g.loft(mesh, rings, [(r, r, r) for r in radii], 8, EYES, (0.0, 1.0), caps=(True, True))
    _weigh(mesh, start, {"head": 1.0})
    pupil = len(mesh.co)
    front = centre + inward * (radius * 0.98)
    g.loft(mesh, [front - inward * 0.002, front + inward * 0.002], [(0.009, 0.004, 0.004)] * 2, 6, SKIN,
           MOUTH_AREA, caps=(True, True), side=Vector((inward.y, -inward.x, 0.0)).normalized())
    _weigh(mesh, pupil, {"head": 1.0})
    lid = len(mesh.co)
    across = Vector((inward.y, -inward.x, 0.0)).normalized()
    arc = [centre + inward * 0.006 + across * (0.026 * math.cos(a)) + Vector((0, 0, 0.022 * math.sin(a)))
           for a in (math.radians(d) for d in (190, 230, 270, 310, 350))]
    g.loft(mesh, arc, [(0.012, 0.011, 0.009)] * len(arc), 5, SKIN, SKIN_AREA, 3.0, caps=(True, True))
    _weigh(mesh, lid, {"head": 1.0})


def gills(mesh, jaw_rows, centre_y):
    """Three slanting folds of skin down each side of the throat, under the jaw's hinge."""
    for side in (1.0, -1.0):
        for k in range(3):
            z = 1.585 - 0.04 * k
            angle = math.radians(side * (92.0 + 6.0 * k))
            top = on_head(jaw_rows, centre_y, angle, z, 0.99)
            low = on_head(jaw_rows, centre_y, angle + math.radians(side * 22.0), z - 0.05, 0.98)
            middle = top.lerp(low, 0.5) + (top - Vector((0.0, centre_y, top.z))).normalized() * 0.012
            start = len(mesh.co)
            g.loft(mesh, [top, middle, low], [(0.006, 0.009, 0.006), (0.009, 0.012, 0.009), (0.005, 0.007, 0.005)],
                   5, SKIN, SKIN_AREA, 3.0, caps=(True, True))
            _weigh(mesh, start, {"head": 0.6, "neck": 0.4})
