"""Builds the first-person view models of Wardpaint: the painter's gloved hands with the double
shotgun, the valaska and the limewash brush, rigged and animated, one GLB each.

Usage: blender -b --factory-startup -P art/blender/viewmodels.py -- assets/models/viewmodels [shotgun axe brush]

The camera is at the origin looking along +y (Godot -z), z up, metres. Each model sits where it
is seen on screen. Parts live in art/blender/viewmodels/.
"""

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from viewmodels import axe, axe_clips, brush, shotgun, shotgun_clips  # noqa: E402
from viewmodels.motion import FPS  # noqa: E402
from viewmodels.rig import export  # noqa: E402

MODELS = {
    "shotgun": (shotgun.build, shotgun_clips.animate),
    "axe": (axe.build, axe_clips.animate),
    "brush": (brush.build, brush.animate),
}


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:]
    names = arguments[1:] or list(MODELS)
    for name in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = FPS
        build, animate = MODELS[name]
        model = build()
        animate(model)
        export(name, model.triangles)


main()
