"""Builds the creatures of Wardpaint as rigged, animated glTF models, from nothing but code.

Usage: blender -b --factory-startup -P art/blender/creatures.py -- assets/models/creatures [bubak] [wolf]
       (or tools\\build_models.cmd creatures)

Every creature faces +Y in Blender (-Z in Godot), stands with its origin on the ground
between its feet, is measured in metres and has one armature with the bones `root`,
`chest` and `head`. Each clip is an action exported as its own glTF animation. Building is
deterministic: every random choice comes from a fixed seed.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from creatures import bubak_body, bubak_clips, bubak_model, scene  # noqa: E402
from creatures import wolf_body, wolf_clips, wolf_model  # noqa: E402
from creatures.motion import bake  # noqa: E402


def bubak(folder):
    scene.reset()
    bubak_model.materials(scene)
    skeleton = bubak_model.build_skeleton()
    armature = skeleton.create("bubak")
    body = bubak_body.build(skeleton, armature)
    bake(armature, skeleton, bubak_model.chains(), bubak_clips.clips(skeleton))
    report(scene.export(folder, "bubak"), body, skeleton)


def wolf(folder):
    scene.reset()
    wolf_model.materials(scene)
    skeleton = wolf_model.build_skeleton()
    armature = skeleton.create("wolf")
    body = wolf_body.build(skeleton, armature)
    bake(armature, skeleton, wolf_model.chains(), wolf_clips.clips(skeleton))
    report(scene.export(folder, "wolf"), body, skeleton)


def report(path, body, skeleton):
    """`body` is the skinned mesh object, or a list of them."""
    parts = body if isinstance(body, list) else [body]
    print(f"BUILT {path}: {sum(scene.triangles(part) for part in parts)} triangles, {len(skeleton.order)} bones")


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("usage: blender -b --factory-startup -P creatures.py -- OUT_FOLDER [bubak] [wolf]")
    folder = arguments[0]
    builders = {"bubak": bubak, "wolf": wolf}
    for name in arguments[1:] or list(builders):
        builders[name](folder)


main()
