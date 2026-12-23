"""The armature, the skinned mesh laid on it, the attachment points and the GLB export.

Every piece of mesh follows exactly one bone (rigid skinning): fingers, sleeves and wood never
stretch. Bones are made from a head, a tail and an up direction; a bone's rest frame has +y
along the bone and +z towards `up`.
"""

import os
import sys

import bmesh
import bpy
from mathutils import Matrix

from viewmodels import materials
from viewmodels.shapes import aim

SMOOTH_DEGREES = 40.0


class Rig:
    def __init__(self, name):
        self.name = name
        self.specs = {}
        self.object = None

    def bone(self, name, head, tail, parent=None, up=(0, 0, 1)):
        self.specs[name] = (head, tail, parent, up)

    def rest(self, name):
        """The rest frame of a bone in armature space."""
        if self.object is not None:
            return self.object.data.bones[name].matrix_local.copy()
        head, tail, _, up = self.specs[name]
        return aim(head, tail, up)

    def parent(self, name):
        return self.specs[name][2]

    def order(self):
        """Bone names, parents before children."""
        done = []
        while len(done) < len(self.specs):
            for name, (_, _, parent, _) in self.specs.items():
                if name not in done and (parent is None or parent in done):
                    done.append(name)
        return done

    def build(self):
        data = bpy.data.armatures.new(self.name)
        self.object = bpy.data.objects.new("rig", data)
        bpy.context.scene.collection.objects.link(self.object)
        bpy.context.view_layer.objects.active = self.object
        bpy.ops.object.mode_set(mode="EDIT")
        for name in self.order():
            head, tail, parent, up = self.specs[name]
            frame = aim(head, tail, up)
            edit = data.edit_bones.new(name)
            edit.head, edit.tail = head, tail
            edit.align_roll(frame.col[2].xyz)
            if parent:
                edit.parent = data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        for bone in self.object.pose.bones:
            bone.rotation_mode = "QUATERNION"
        return self.object


class Skin:
    """Collects pieces into one mesh; each piece names its bone and its materials by face
    material index (main, edge, third)."""

    def __init__(self, name):
        self.name = name
        self.mesh = bmesh.new()
        self.uv = self.mesh.loops.layers.uv.new("UVMap")
        self.deform = self.mesh.verts.layers.deform.verify()
        self.tint = self.mesh.verts.layers.float_color.new("tint")
        self.materials, self.bones = [], []
        self.pieces = 0

    def _slot(self, items, name):
        if name not in items:
            items.append(name)
        return items.index(name)

    def add(self, piece, bone, place=None, names=("skin",)):
        """A rigid piece: every vertex follows `bone`."""
        self.add_weighted(piece, {bone: 1.0}, place, names)

    def add_weighted(self, piece, bones, place=None, names=("skin",)):
        """A piece whose vertices follow several bones. `bones` is either one weighting for the
        whole piece ({bone: weight}) or, for a piece with its own deform layer, the bone name of
        each of its groups (a list). A "tint" colour layer of the piece is kept; other pieces
        are untinted (white)."""
        place = place or Matrix.Identity(4)
        piece.transform(place)
        if place.determinant() < 0:
            bmesh.ops.reverse_faces(piece, faces=piece.faces, flip_multires=False)
        own = piece.verts.layers.deform.active if isinstance(bones, list) else None
        tint = piece.verts.layers.float_color.get("tint")
        slots = [self._slot(self.bones, name) for name in bones] if own is not None else None
        fixed = {self._slot(self.bones, name): weight for name, weight in bones.items()} if own is None else None
        source = piece.loops.layers.uv.verify()
        self.pieces += 1
        shift = ((self.pieces * 0.618) % 1.0, (self.pieces * 0.382 + 0.5) % 1.0)
        copies = {}
        for vert in piece.verts:
            made = self.mesh.verts.new(vert.co)
            weights = fixed if own is None else {slots[g]: w for g, w in vert[own].items() if w > 1e-4}
            for group, weight in weights.items():
                made[self.deform][group] = weight
            made[self.tint] = vert[tint] if tint is not None else (1.0, 1.0, 1.0, 1.0)
            copies[vert] = made
        for face in piece.faces:
            name = names[min(face.material_index, len(names) - 1)]
            tile = materials.tile(name)
            try:
                made = self.mesh.faces.new([copies[v] for v in face.verts])
            except ValueError:
                continue
            made.material_index = self._slot(self.materials, name)
            made.smooth = True
            for to_loop, from_loop in zip(made.loops, face.loops):
                u, v = from_loop[source].uv
                if tile == (1.0, 1.0):
                    to_loop[self.uv].uv = (u, v)
                else:
                    to_loop[self.uv].uv = (u / tile[0] + shift[0], v / tile[1] + shift[1])
        piece.free()

    def triangles(self):
        return sum(len(face.verts) - 2 for face in self.mesh.faces)

    def build(self, rig=None):
        """The mesh object, skinned to the rig; without a rig a plain static mesh."""
        for edge in self.mesh.edges:
            if len(edge.link_faces) == 2:
                edge.smooth = edge.calc_face_angle(0.0) < SMOOTH_DEGREES * 0.0174533
        data = bpy.data.meshes.new(self.name)
        self.mesh.to_mesh(data)
        self.mesh.free()
        data.color_attributes.active_color_name = "tint"
        data.color_attributes.render_color_index = data.color_attributes.find("tint")
        for name in self.materials:
            data.materials.append(materials.get(name))
        item = bpy.data.objects.new(self.name, data)
        bpy.context.scene.collection.objects.link(item)
        if rig is None:
            return item
        for bone in self.bones:
            item.vertex_groups.new(name=bone)
        item.parent = rig.object
        modifier = item.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig.object
        return item


def point(name, rig, bone, place):
    """An empty that follows a bone, at a placement in armature space (rest pose)."""
    item = bpy.data.objects.new(name, None)
    item.empty_display_size = 0.02
    bpy.context.scene.collection.objects.link(item)
    item.parent = rig.object
    item.parent_type = "BONE"
    item.parent_bone = bone
    bpy.context.view_layer.update()
    item.matrix_world = rig.object.matrix_world @ place
    return item


def out_path(name):
    """<folder after -->/<name>.glb"""
    folder = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(folder, exist_ok=True)
    return os.path.join(os.path.abspath(folder), name + ".glb")


def export(name, triangles):
    bpy.ops.export_scene.gltf(
        filepath=out_path(name), export_format="GLB", export_yup=True, export_apply=False,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_frame_step=1, export_optimize_animation_size=False, export_cameras=False, export_lights=False, export_materials="EXPORT",
        export_skins=True, export_morph=False, export_vertex_color="ACTIVE", export_extras=False,
    )
    clips = sorted(action.name for action in bpy.data.actions)
    print(f"BUILT {name}: {triangles} triangles, clips {clips}")
