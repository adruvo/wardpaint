"""Builds the first-person view models of Wardpaint: the painter's bare hands with the double
shotgun, the valaska, the limewash brush, the pepperbox revolver, the bear rifle, the nail crank
and the salt pot sling, rigged and animated, one GLB each; and the salt pot the sling throws, a
static model without a rig (its entry has no animate step).

Usage: blender -b --factory-startup -P art/blender/viewmodels.py -- assets/models/viewmodels [shotgun axe brush revolver rifle nail_crank sling salt_pot]

The camera is at the origin looking along +y (Godot -z), z up, metres. Each model sits where it
is seen on screen. Parts live in art/blender/viewmodels/.
"""

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from viewmodels import (axe, axe_clips, brush, nail_crank, nail_crank_clips, revolver,  # noqa: E402
                        revolver_clips, rifle, rifle_clips, salt_pot, shotgun, shotgun_clips, sling,
                        sling_clips)
from viewmodels.motion import FPS  # noqa: E402
from viewmodels.rig import export  # noqa: E402

MODELS = {
    "shotgun": (shotgun.build, shotgun_clips.animate),
    "axe": (axe.build, axe_clips.animate),
    "brush": (brush.build, brush.animate),
    "revolver": (revolver.build, revolver_clips.animate),
    "rifle": (rifle.build, rifle_clips.animate),
    "nail_crank": (nail_crank.build, nail_crank_clips.animate),
    "sling": (sling.build, sling_clips.animate),
    "salt_pot": (salt_pot.build, None),
}


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:]
    names = arguments[1:] or list(MODELS)
    for name in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = FPS
        build, animate = MODELS[name]
        model = build()
        if animate:
            animate(model)
        export(name, model.triangles)


main()
