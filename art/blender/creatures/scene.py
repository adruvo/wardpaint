"""The empty scene, materials with generated textures and the glTF export."""

import os

import bpy
import numpy as np

FPS = 40


def reset():
    """Starts from an empty file at the frame rate every clip length divides into."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def image(name, pixels, colour=True):
    """A packed image from an (height, width, 4) array whose first row is the top."""
    height, width = pixels.shape[:2]
    made = bpy.data.images.new(name, width, height, alpha=True)
    if not colour:
        made.colorspace_settings.name = "Non-Color"
    made.pixels.foreach_set(np.ascontiguousarray(pixels[::-1], dtype=np.float32).ravel())
    made.file_format = "PNG"
    made.pack()
    return made


def material(name, albedo=None, normal=None, roughness=0.85, emission=None, strength=0.0,
             base=(1.0, 1.0, 1.0), double_sided=False, alpha_clip=False):
    """A principled material. `albedo` and `normal` are images; `emission` a linear colour.
    `alpha_clip` cuts holes where the albedo's alpha is below one half (glTF alpha mask)."""
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    made.use_backface_culling = not double_sided
    nodes = made.node_tree.nodes
    links = made.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Base Color"].default_value = (*base, 1.0)
    if albedo is not None:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = albedo
        links.new(texture.outputs["Color"], shader.inputs["Base Color"])
        if alpha_clip:
            cut = nodes.new("ShaderNodeMath")
            cut.operation = "ROUND"
            links.new(texture.outputs["Alpha"], cut.inputs[0])
            links.new(cut.outputs["Value"], shader.inputs["Alpha"])
    if normal is not None:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = normal
        mapper = nodes.new("ShaderNodeNormalMap")
        links.new(texture.outputs["Color"], mapper.inputs["Color"])
        links.new(mapper.outputs["Normal"], shader.inputs["Normal"])
    if emission is not None:
        shader.inputs["Emission Color"].default_value = (*emission, 1.0)
        shader.inputs["Emission Strength"].default_value = strength
    return made


def triangles(item):
    """Triangles the mesh object will have in the game."""
    return sum(len(polygon.vertices) - 2 for polygon in item.data.polygons)


def export(folder, name):
    """Writes <folder>/<name>.glb with the rig, skin and every action."""
    folder = os.path.abspath(folder)
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_yup=True, export_apply=False,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_anim_slide_to_zero=True, export_reset_pose_bones=True, export_skins=True,
        export_influence_nb=4, export_def_bones=False, export_leaf_bone=False,
        export_materials="EXPORT", export_image_format="AUTO", export_cameras=False,
        export_lights=False, export_morph=False, export_tangents=False,
        export_optimize_animation_size=True,
    )
    return path
