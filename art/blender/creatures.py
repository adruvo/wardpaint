"""Builds the creatures of Wardpaint as rigged, animated glTF models, from nothing but code.

Usage: blender -b --factory-startup -P art/blender/creatures.py -- assets/models/creatures [name ...]
       (names: bubak, wolf, bludicka, striga, alpha_wolf, mora, vodnik; all when none is given)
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
from creatures import mora_body, mora_clips, mora_model  # noqa: E402
from creatures import vodnik_body, vodnik_clips, vodnik_model  # noqa: E402
from creatures import wolf_body, wolf_clips, wolf_model  # noqa: E402
from creatures.motion import bake  # noqa: E402


def bubak(folder):
    build(folder, "bubak", bubak_model, bubak_body, bubak_clips)


def wolf(folder):
    build(folder, "wolf", wolf_model, wolf_body, wolf_clips)


def bludicka(folder):
    from creatures import bludicka_body, bludicka_clips, bludicka_model
    build(folder, "bludicka", bludicka_model, bludicka_body, bludicka_clips)


def striga(folder):
    from creatures import striga_body, striga_clips, striga_model
    build(folder, "striga", striga_model, striga_body, striga_clips)


def alpha_wolf(folder):
    """The alpha is the wolf's rig and clips, his own coat, icicle mane and scars, and a
    whole-body scale (alpha_model.SCALE) on the armature."""
    from creatures import alpha_body, alpha_model
    scene.reset()
    alpha_model.materials(scene)
    skeleton = alpha_model.build_skeleton()
    armature = skeleton.create("alpha_wolf")
    body = alpha_body.build(skeleton, armature)
    bake(armature, skeleton, alpha_model.chains(), wolf_clips.clips(skeleton))
    armature.scale = (alpha_model.SCALE,) * 3
    report(scene.export(folder, "alpha_wolf"), body, skeleton)


def build(folder, name, model, body_module, clip_module):
    """The common build of a creature from its model (materials, skeleton, chains), body
    (the skinned meshes) and clips modules."""
    scene.reset()
    model.materials(scene)
    skeleton = model.build_skeleton()
    armature = skeleton.create(name)
    body = body_module.build(skeleton, armature)
    bake(armature, skeleton, model.chains(), clip_module.clips(skeleton))
    report(scene.export(folder, name), body, skeleton)


def mora(folder):
    build(folder, "mora", mora_model, mora_body, mora_clips)


def vodnik(folder):
    build(folder, "vodnik", vodnik_model, vodnik_body, vodnik_clips)


def report(path, body, skeleton):
    """`body` is the skinned mesh object, or a list of them."""
    parts = body if isinstance(body, list) else [body]
    print(f"BUILT {path}: {sum(scene.triangles(part) for part in parts)} triangles, {len(skeleton.order)} bones")


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not arguments:
        raise SystemExit("usage: blender -b --factory-startup -P creatures.py -- OUT_FOLDER [name ...]")
    folder = arguments[0]
    builders = {"bubak": bubak, "wolf": wolf, "bludicka": bludicka, "striga": striga, "alpha_wolf": alpha_wolf,
                "mora": mora, "vodnik": vodnik}
    for name in arguments[1:] or list(builders):
        builders[name](folder)


main()
