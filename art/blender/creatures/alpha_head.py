"""The alpha's head: a broader, heavier skull than the wolf's on the same bones, a deep stop
under a heavy brow ridge, small narrow eyes in dark sockets beneath it (the game drives
their glow through the eye material), tall ears that stand clear of the ice crest, and the
wolf's jaw, teeth and nose (wolf_body), which fit the muzzle unchanged."""

import math

from mathutils import Vector

from . import geometry as g
from . import wolf_body
from .wolf_model import EYES, FUR, LEATHER, MOUTH

HEAD = (  # y, centre height, half width, top, bottom: the skull wider and higher than the wolf's
    (0.5, 0.79, 0.11, 0.095, 0.075), (0.57, 0.805, 0.15, 0.108, 0.085), (0.64, 0.805, 0.14, 0.098, 0.072),
    (0.7, 0.79, 0.106, 0.08, 0.056), (0.76, 0.772, 0.08, 0.062, 0.045), (0.84, 0.76, 0.068, 0.053, 0.038),
    (0.9, 0.752, 0.058, 0.047, 0.033), (0.955, 0.745, 0.043, 0.036, 0.028),
)
EAR = ((0.072, 0.592, 0.88), (0.11, 0.565, 1.035), 0.042, 0.024, (1.0, 0.25, 0.0))  # base, tip, width,
# inner width, wide axis: the alpha's ears face forward, the wolf's turn their edge
EYE_AT = (3.05, 0.155)  # ring and angle round the section of the right eye on the head loft
EYE_SIZE = (0.012, 0.0032)  # half length and half height of the slit
SOCKET_SIZE = (0.021, 0.011)
SLANT = 0.32  # the outer corner of each eye sits higher
# The brow ridge in the eye's own frame: (across to the outer corner, up, out of the skin) and
# the ring (half height, out, in) at each point.
BROW = (((-0.032, 0.015, -0.002), (0.009, 0.004, 0.008)), ((-0.015, 0.016, 0.001), (0.011, 0.007, 0.01)),
        ((0.004, 0.015, 0.001), (0.011, 0.007, 0.01)), ((0.024, 0.007, -0.002), (0.007, 0.004, 0.006)))


def head(mesh, skeleton, fur, rng):
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [Vector((0.0, y, z)) for y, z, *_ in HEAD]
    surface = g.loft(mesh, centers, [row[2:] for row in HEAD], 16, FUR, caps=(False, True))
    mesh.bind(start, skeleton.segments(["neck", "head"]), sharp=5.0)
    mesh.remap(first, wolf_body.fur_uv(lift=0.06), lip_line)
    wolf_body.jaw(mesh, skeleton)
    wolf_body.teeth(mesh, rng)
    wolf_body.nose(mesh)
    base, tip, width, inner, flat = EAR
    for side in (1.0, -1.0):
        eye(mesh, surface, side)
        wolf_body.ear(mesh, side, base, tip, width, inner, (flat[0], flat[1] * side, flat[2]))
    fur.head(surface, skeleton.segments(["neck", "head"]))


def lip_line(centre, normal):
    """The dark leather of the lips under the muzzle and round the end of the nose."""
    if centre.y > 0.92 and normal.y > 0.3 and normal.z < 0.35:
        return MOUTH
    return MOUTH if centre.y > 0.74 and normal.z < -0.5 else None


def eye_frame(surface, side):
    """Centre on the skin, then (across to the outer corner, up, out) of one eye."""
    ring, angle = EYE_AT
    point, normal, _ = surface.at(ring, angle if side > 0 else 0.5 - angle)
    out = (normal + Vector((0.0, 0.8, 0.0))).normalized()
    across, up = g.frame(out)
    across = (across * side + up * SLANT).normalized()
    up = out.cross(across).normalized()
    return point, across, up, out


def eye(mesh, surface, side):
    point, across, up, out = eye_frame(surface, side)
    almond(mesh, point + out * 0.003, across, up, out, SOCKET_SIZE, MOUTH, (sum(LEATHER) / 2, 0.5))
    almond(mesh, point + out * 0.0045, across, up, out, EYE_SIZE, EYES, (0.5, 0.5))
    brow(mesh, point, across, up, out)


def almond(mesh, centre, across, up, out, size, material, uv):
    """A flat almond facing `out`: pointed at both corners, fuller in the middle."""
    weights = {"head": 1.0}
    middle = mesh.vert(centre + out * 0.001, weights, out)
    ring = []
    for k in range(10):
        a = 2.0 * math.pi * k / 10
        height = math.sin(a) * size[1] * (1.0 - 0.45 * abs(math.cos(a)) ** 2)
        ring.append(mesh.vert(centre + across * math.cos(a) * size[0] + up * height, weights, out))
    for k in range(10):
        verts = (ring[k], ring[(k + 1) % 10], middle)
        a, b, c = (mesh.co[i] for i in verts)
        if (b - a).cross(c - a).dot(out) < 0.0:
            verts = (verts[1], verts[0], verts[2])
        mesh.face(verts, (uv, uv, uv), material)


def brow(mesh, point, across, up, out):
    """The heavy ridge over one eye, a short tube from the stop to the outer corner."""
    first = len(mesh.faces)
    start = len(mesh.co)
    centers = [point + across * a + up * b + out * c for (a, b, c), _ in BROW]
    g.loft(mesh, centers, [ring for _, ring in BROW], 6, FUR, caps=(True, True), side=up)
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = {"head": 1.0}
    mesh.remap(first, wolf_body.fur_uv(lift=0.02))
