"""The armature: bone specs, building it in Blender, forward kinematics and aiming bones.

Every bone is rolled so its local X axis is as close as possible to world +X (the
creature's right). A rotation about local X is then a pitch in the side view for spine,
legs, neck and tail alike: positive turns the bone's tip from forward (+Y) towards up (+Z),
from up towards back, from down towards forward.

Pose matrices follow Blender's rule: pose = parent pose @ (parent rest^-1 @ rest) @ basis.
"""

import math

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

from .geometry import frame

IDENTITY = Matrix.Identity(4)


class Skeleton:
    def __init__(self):
        self.specs = {}
        self.order = []
        self.rest = {}
        self.relative = {}
        self.length = {}

    def add(self, name, parent, head, tail, deform=True):
        self.specs[name] = (parent, Vector(head), Vector(tail), deform)
        self.order.append(name)

    def mirror(self, name, parent, head, tail, deform=True):
        """Adds <name>_r as given (+X, the creature's right) and <name>_l mirrored to -X.
        A parent written with "{s}" gets the same side suffix."""
        for suffix, sign in (("_r", 1.0), ("_l", -1.0)):
            flip = Vector((sign, 1.0, 1.0))
            own_parent = parent.format(s=suffix) if parent else parent
            self.add(name + suffix, own_parent, Vector(head) * flip, Vector(tail) * flip, deform)

    def segments(self, names):
        return [(name, self.specs[name][1], self.specs[name][2]) for name in names]

    def head(self, name):
        return self.specs[name][1].copy()

    def create(self, name):
        data = bpy.data.armatures.new(name)
        item = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(item)
        bpy.context.view_layer.objects.active = item
        bpy.ops.object.mode_set(mode="EDIT")
        for bone_name in self.order:
            parent, head, tail, deform = self.specs[bone_name]
            bone = data.edit_bones.new(bone_name)
            bone.head = head
            bone.tail = tail
            direction = (tail - head).normalized()
            side, _ = frame(direction)
            bone.align_roll(side.cross(direction))
            bone.use_deform = deform
            if parent:
                bone.parent = data.edit_bones[parent]
                bone.use_connect = False
        bpy.ops.object.mode_set(mode="OBJECT")
        for bone in data.bones:
            self.rest[bone.name] = bone.matrix_local.copy()
            self.length[bone.name] = bone.length
            parent = self.specs[bone.name][0]
            self.relative[bone.name] = (self.rest[parent].inverted() @ bone.matrix_local) if parent else bone.matrix_local.copy()
        for pose_bone in item.pose.bones:
            pose_bone.rotation_mode = "QUATERNION"
        return item


def basis(rotation=(0.0, 0.0, 0.0), location=None, scale=None):
    """A pose basis from Euler degrees in the bone's own axes."""
    quaternion = Euler([math.radians(a) for a in rotation], "XYZ").to_quaternion()
    matrix = quaternion.to_matrix().to_4x4()
    if scale is not None:
        matrix = matrix @ Matrix.Diagonal((*scale, 1.0))
    if location is not None:
        matrix = Matrix.Translation(location) @ matrix
    return matrix


def offset(skeleton, name, armature_offset):
    """A bone location that moves the bone by `armature_offset` in armature space (the bone's
    parent must be at rest orientation, as `root` always is)."""
    return skeleton.rest[name].to_3x3().inverted() @ Vector(armature_offset)


def solve(skeleton, bases, poses=None, start=None):
    """Pose matrices for every bone, in order. With `poses` and `start`, only bones from
    `start` on in the bone order are recomputed."""
    poses = {} if poses is None else poses
    begin = skeleton.order.index(start) if start else 0
    for name in skeleton.order[begin:]:
        parent = skeleton.specs[name][0]
        above = poses[parent] if parent else IDENTITY
        poses[name] = above @ skeleton.relative[name] @ bases.get(name, IDENTITY)
    return poses


def pose_one(skeleton, bases, poses, name):
    parent = skeleton.specs[name][0]
    above = poses[parent] if parent else IDENTITY
    poses[name] = above @ skeleton.relative[name] @ bases.get(name, IDENTITY)


def aim(skeleton, bases, poses, name, direction, twist=0.0):
    """Turns the bone (from its parent's current pose) so its tip points along `direction`."""
    parent = skeleton.specs[name][0]
    unturned = (poses[parent] if parent else IDENTITY) @ skeleton.relative[name]
    rest_axes = unturned.to_3x3()
    current = rest_axes @ Vector((0.0, 1.0, 0.0))
    turn = current.rotation_difference(direction.normalized())
    if turn.angle > 2.6:
        side = rest_axes @ Vector((1.0, 0.0, 0.0))
        target = direction.normalized()
        angle = math.atan2(side.dot(current.cross(target)), current.dot(target))
        turn = Quaternion(side, angle)
    local = (rest_axes.inverted() @ turn.to_matrix() @ rest_axes).to_quaternion()
    if twist:
        local = local @ Quaternion((0.0, 1.0, 0.0), math.radians(twist))
    bases[name] = local.to_matrix().to_4x4()
    pose_one(skeleton, bases, poses, name)


def tail_of(skeleton, poses, name):
    return poses[name] @ Vector((0.0, skeleton.length[name], 0.0))


def two_bone(skeleton, bases, poses, upper, lower, target, pole):
    """Aims `upper` and `lower` so the end of `lower` reaches `target` (clamped to reach),
    bending towards `pole`."""
    start = poses[upper].translation.copy()
    first = skeleton.length[upper]
    second = skeleton.length[lower]
    reach = target - start
    distance = max(abs(first - second) + 1e-3, min(first + second - 1e-3, reach.length))
    along = reach.normalized()
    bend = pole - along * pole.dot(along)
    bend = bend.normalized() if bend.length > 1e-6 else Vector((0.0, 1.0, 0.0))
    cosine = (first * first + distance * distance - second * second) / (2.0 * first * distance)
    angle = math.acos(max(-1.0, min(1.0, cosine)))
    knee = start + (along * math.cos(angle) + bend * math.sin(angle)) * first
    aim(skeleton, bases, poses, upper, knee - start)
    aim(skeleton, bases, poses, lower, start + along * distance - tail_of(skeleton, poses, upper))
