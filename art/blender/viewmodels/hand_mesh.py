"""The bare hand as one smooth skinned surface: a coarse cage of palm rings with the four
fingers and the thumb pulled out of it, subdivided twice (Catmull-Clark), so the palm, the
finger webs and the thenar flow into each other like flesh instead of being glued rods.

Bone weights are painted on the cage (a joint ring is shared half and half by the bones on
both sides of it) and the subdivision interpolates them, so a bent finger folds softly at the
joint. The skin tint is painted on the cage the same way: cold red over the knuckles and the
finger tips, paler on the palm.

The cage is built in the hand frame of hands.py: wrist at the origin, fingers along +y, the
back of the hand towards +z, the thumb towards -x (a right hand).
"""

import bmesh
import bpy
from mathutils import Vector

from viewmodels.textures import HAND_X, HAND_Y

LEVELS = 2
# Palm rings: (y, half width, top z, bottom z, weights). The last ring is the knuckle line.
PALM = (
    (-0.13, 0.031, 0.019, -0.019, {"forearm": 1.0}),
    (-0.055, 0.03, 0.0175, -0.018, {"forearm": 1.0}),
    (-0.012, 0.029, 0.0155, -0.0165, {"forearm": 0.45, "hand": 0.55}),
    (0.014, 0.034, 0.0165, -0.0205, {"hand": 1.0}),
    (0.046, 0.039, 0.0155, -0.019, {"hand": 1.0}),
    (0.071, 0.041, 0.0135, -0.015, {"hand": 1.0}),
)
# x of the top and bottom row of a ring at the knuckle line: the fingers start between them.
COLUMNS = (-0.0375, -0.0175, 0.0015, 0.0195, 0.0365)
# y of the knuckle line at those columns (the middle finger's knuckle is the furthest).
KNUCKLE_Y = (0.086, 0.091, 0.093, 0.088, 0.081)
TINT_SKIN = (0.96, 0.9, 0.86)
TINT_PALM = (1.0, 0.93, 0.9)
TINT_KNUCKLE = (0.9, 0.62, 0.58)
TINT_TIP = (0.95, 0.74, 0.7)
TINT_WRIST = (0.94, 0.88, 0.85)


class Cage:
    def __init__(self, groups):
        self.mesh = bmesh.new()
        self.groups = groups
        self.deform = self.mesh.verts.layers.deform.verify()
        self.tint = self.mesh.verts.layers.float_color.new("tint")

    def vert(self, at, weights, tint):
        made = self.mesh.verts.new(at)
        for name, weight in weights.items():
            made[self.deform][self.groups.index(name)] = weight
        made[self.tint] = (*tint, 1.0)
        return made

    def bridge(self, low, high):
        """Quads between two rings of the same count, closed around."""
        count = len(low)
        for k in range(count):
            after = (k + 1) % count
            self.mesh.faces.new((low[k], low[after], high[after], high[k]))


def _palm_ring(cage, y, half, top, bottom, weights, elbow, knuckles=False):
    """Five verts across the back from thumb side to little finger side, then five back
    across the palm: a rounded slab section. Rings behind the wrist (y < 0) run along the
    forearm towards `elbow` (a unit direction in the hand frame) instead of along -y."""
    xs = [c * half / 0.0375 for c in COLUMNS]
    back = elbow * -y if y < 0 else Vector((0, y, 0))
    ring = []
    for index, x in enumerate(xs):
        at_y = KNUCKLE_Y[index] if knuckles else back.y
        edge = index in (0, len(xs) - 1)
        ring.append(cage.vert((x + back.x, at_y, top - (0.004 if edge else 0.0) + back.z), weights,
                              TINT_SKIN if y > -0.02 else TINT_WRIST))
    for index in range(len(xs) - 1, -1, -1):
        at_y = KNUCKLE_Y[index] - 0.004 if knuckles else back.y
        edge = index in (0, len(xs) - 1)
        ring.append(cage.vert((xs[index] + back.x, at_y, bottom + (0.004 if edge else 0.0) + back.z), weights,
                              TINT_PALM if y > -0.02 else TINT_WRIST))
    return ring


def _frame_of(quad):
    """Centre, outward normal and the two in-plane axes of a quad (v0 -> v1 is the first)."""
    points = [v.co.copy() for v in quad]
    centre = sum(points, Vector()) / 4
    first = ((points[1] - points[0]) + (points[2] - points[3])).normalized()
    second = ((points[0] - points[3]) + (points[1] - points[2])).normalized()
    normal = first.cross(second).normalized()
    return centre, normal, first, second


def _chain(cage, quad, rings, outward):
    """Pulls a finger out of a quad of the cage: rings of (centre, direction, half width,
    half height, weights, tint, top lift), the last closed by a cap. The quad's own face is
    removed so the finger is open into the palm."""
    centre, normal, first, second = _frame_of(quad)
    if normal.dot(outward) < 0:
        normal = -normal
    signs = [((v.co - centre).dot(first) >= 0, (v.co - centre).dot(second) >= 0) for v in quad]
    previous = list(quad)
    for at, way, half_width, half_height, weights, tint, lift in rings:
        turn = normal.rotation_difference(Vector(way).normalized()).to_matrix()
        a, b = turn @ first, turn @ second
        ring = []
        for right, up in signs:
            offset = a * (half_width if right else -half_width) + b * ((half_height + lift) if up else -half_height)
            ring.append(cage.vert(Vector(at) + offset, weights, tint))
        cage.bridge(previous, ring)
        previous = ring
    cage.mesh.faces.new(previous[::-1])


def _remove_face(cage, quad):
    for face in list(cage.mesh.faces):
        if set(face.verts) == set(quad):
            cage.mesh.faces.remove(face)
            return


def build(fingers, thumb_base, thumb_way, thumb_lengths, finger_name, thumb_name, elbow):
    """The cage of a right hand. fingers: name -> (x, knuckle y, segment lengths, radius) as
    in hands.FINGERS; bone names come from finger_name(finger, joint); elbow: the unit
    direction from the wrist to the elbow in the hand frame."""
    groups = ["forearm", "hand"]
    groups += [finger_name(finger, joint) for finger in fingers for joint in range(3)]
    groups += [thumb_name(joint) for joint in range(3)]
    cage = Cage(groups)
    rings = [_palm_ring(cage, y, half, top, bottom, weights, elbow) for y, half, top, bottom, weights in PALM]
    knuckle = _palm_ring(cage, 0.0, 0.0375, 0.0125, -0.0135, {"hand": 1.0}, elbow, knuckles=True)
    rings.append(knuckle)
    for low, high in zip(rings, rings[1:]):
        cage.bridge(low, high)
    for index, (finger, (x, y, lengths, radius)) in enumerate(fingers.items()):
        quad = (knuckle[index], knuckle[index + 1], knuckle[9 - index - 1], knuckle[9 - index])
        bones = [finger_name(finger, joint) for joint in range(3)]
        start = Vector((x, y, -0.0005))
        ahead = Vector((0, 1, 0))
        joints = [start + ahead * sum(lengths[:k]) for k in range(4)]
        w, h = radius * 1.18, radius * 1.05
        chain = [
            (start + ahead * 0.006, ahead, w * 1.02, h, {"hand": 0.4, bones[0]: 0.6}, TINT_KNUCKLE, radius * 0.45),
            (start + ahead * lengths[0] * 0.55, ahead, w * 0.97, h * 0.92, {bones[0]: 1.0}, TINT_SKIN, 0.0),
            (joints[1], ahead, w * 0.95, h * 0.9, {bones[0]: 0.5, bones[1]: 0.5}, TINT_KNUCKLE, radius * 0.22),
            (joints[1] + ahead * lengths[1] * 0.55, ahead, w * 0.88, h * 0.84, {bones[1]: 1.0}, TINT_SKIN, 0.0),
            (joints[2], ahead, w * 0.85, h * 0.8, {bones[1]: 0.5, bones[2]: 0.5}, TINT_SKIN, radius * 0.1),
            (joints[2] + ahead * lengths[2] * 0.6, ahead, w * 0.82, h * 0.74, {bones[2]: 1.0}, TINT_TIP, 0.0),
            (joints[3] - ahead * radius * 0.1, ahead, w * 0.62, h * 0.55, {bones[2]: 1.0}, TINT_TIP, 0.0),
        ]
        _chain(cage, quad, chain, ahead)
        _remove_face(cage, quad)
    # The thumb grows out of the thumb side of the palm between the 2nd and 3rd hand rings.
    side = (rings[3][0], rings[4][0], rings[4][9], rings[3][9])
    way = Vector(thumb_way).normalized()
    base = Vector(thumb_base)
    bones = [thumb_name(joint) for joint in range(3)]
    reach = [sum(thumb_lengths[:k]) for k in range(4)]
    r = 0.0135
    thumb = [
        (base + way * 0.016, way, r * 1.35, r * 1.2, {"hand": 0.45, bones[0]: 0.55}, TINT_SKIN, 0.0),
        (base + way * reach[1], way, r * 1.15, r * 1.02, {bones[0]: 0.5, bones[1]: 0.5}, TINT_SKIN, r * 0.15),
        (base + way * (reach[1] + thumb_lengths[1] * 0.55), way, r * 1.05, r * 0.92, {bones[1]: 1.0}, TINT_SKIN, 0.0),
        (base + way * reach[2], way, r * 1.0, r * 0.86, {bones[1]: 0.5, bones[2]: 0.5}, TINT_KNUCKLE, r * 0.18),
        (base + way * (reach[2] + thumb_lengths[2] * 0.55), way, r * 0.95, r * 0.78, {bones[2]: 1.0}, TINT_TIP, 0.0),
        (base + way * (reach[3] - r * 0.1), way, r * 0.7, r * 0.55, {bones[2]: 1.0}, TINT_TIP, 0.0),
    ]
    _chain(cage, side, thumb, Vector((-1, 0.2, -0.3)))
    _remove_face(cage, side)
    return _subdivided(cage)


def _subdivided(cage):
    """The cage through a subdivision modifier, back as a bmesh with a deform layer (group
    names in the returned list) and a per vertex colour layer named "tint"."""
    mesh = bpy.data.meshes.new("hand_cage")
    bmesh.ops.recalc_face_normals(cage.mesh, faces=cage.mesh.faces)
    cage.mesh.to_mesh(mesh)
    cage.mesh.free()
    item = bpy.data.objects.new("hand_cage", mesh)
    bpy.context.scene.collection.objects.link(item)
    for name in cage.groups:
        item.vertex_groups.new(name=name)
    modifier = item.modifiers.new("smooth", "SUBSURF")
    modifier.levels = modifier.render_levels = LEVELS
    graph = bpy.context.evaluated_depsgraph_get()
    result = bmesh.new()
    result.from_object(item, graph)
    bpy.data.objects.remove(item)
    bpy.data.meshes.remove(mesh)
    _project_uv(result)
    return result, cage.groups


def _project_uv(piece):
    """Texture coordinates from the hand frame, as textures.hand paints them: the back of
    the hand on the left half of the picture, the palm on the right half."""
    uv = piece.loops.layers.uv.verify()
    piece.normal_update()
    for face in piece.faces:
        n = face.normal
        half = 0.5 if n.z < 0 else 0.0
        # Faces that look along the hand (the wrist seen from behind, the finger tips) would
        # smear the picture along y; they read it along their height instead.
        endwise = abs(n.y) > max(abs(n.x), abs(n.z))
        for loop in face.loops:
            co = loop.vert.co
            u = min(max((co.x - HAND_X[0]) / HAND_X[1], 0.001), 0.999)
            along = co.y + (co.z if n.y > 0 else -co.z) if endwise else co.y
            loop[uv].uv = (half + u * 0.5, (along - HAND_Y[0]) / HAND_Y[1])
