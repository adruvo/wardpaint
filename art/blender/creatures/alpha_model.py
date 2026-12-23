"""The alpha wolf: the leader of the white pass. The ordinary wolf's skeleton, mesh and clips
(wolf_model, wolf_body, wolf_clips) in a paler, frost-heavy coat of his own, with a crest of
icicles frozen into the fur of his neck and back and white scars on the muzzle, brow and
shoulder. creatures.py scales the whole armature by SCALE, so he stands 1.3 m where the wolf
stands 0.9 m. Faces +Y, origin on the ground under the middle of the body.
"""

import numpy as np

from . import textures as tex
from . import wolf_model

SCALE = 1.44
ICE = "alpha_ice"
SCAR = "alpha_scar"
ICE_COLOUR = (0.62, 0.76, 0.92)
ICE_GLOW = (0.32, 0.46, 0.66)
# Materials the wolf's mesh builders name; renamed to the alpha's own after the build.
RENAMES = {wolf_model.FUR: "alpha_fur", wolf_model.MOUTH: "alpha_mouth", wolf_model.EYES: "alpha_eyes"}


def build_skeleton():
    """The wolf's bones unchanged: the ice is rigid and rides on the spine, chest and neck."""
    return wolf_model.build_skeleton()


def chains():
    return wolf_model.chains()


def coat(seed):
    """512 x 512 fur ramp like textures.fur, paler: smoke grey flanks, a slate back and a
    heavy hoar frost that starts lower on the back and shoulders (v = 0 belly, 1 frost)."""
    rng = np.random.default_rng(seed)
    size = 512
    v = (1.0 - np.arange(size) / (size - 1))[:, None].repeat(size, axis=1)
    keys = [(0.0, "#D6D2C8"), (0.22, "#BDB8AC"), (0.45, "#979187"), (0.66, "#6B665E"),
            (0.82, "#4A4641"), (0.9, "#433F3B")]
    rgb = np.zeros((size, size, 3))
    for (v0, c0), (v1, c1) in zip(keys, keys[1:]):
        band = ((v >= v0) & (v <= v1))[..., None]
        rgb = np.where(band, tex.mix(tex.colour(c0), tex.colour(c1), (v - v0) / (v1 - v0)), rgb)
    streak = tex.noise(rng, size, size, 170, 6) * 0.7 + tex.noise(rng, size, size, 60, 3) * 0.3
    guard = (tex.noise(rng, size, size, 256, 40) > 0.74) * 0.3
    rgb = rgb * (0.72 + 0.45 * streak + guard)[..., None]
    frost_cover = np.clip((v - 0.84) / 0.08, 0.0, 1.0) * (0.7 + 0.3 * tex.noise(rng, size, size, 128, 24))
    frost = tex.mix(tex.colour("#A7B9D2"), tex.colour("#E6EEF8"), streak)
    rgb = tex.mix(rgb, frost, frost_cover)
    return tex.rgba(rgb), tex.normal_map(streak, 3.0)


def materials(scene):
    fur_rgb, fur_normal = coat(31)
    scene.material(wolf_model.FUR, scene.image("alpha_fur", fur_rgb),
                   scene.image("alpha_fur_n", fur_normal, False), roughness=0.9)
    scene.material(wolf_model.MOUTH, scene.image("alpha_mouth", tex.mouth(32)), roughness=0.55)
    scene.material(wolf_model.EYES, roughness=0.3, base=(0.6, 0.7, 0.8), emission=wolf_model.EYE_COLOUR,
                   strength=7.0)
    scene.material(ICE, roughness=0.12, base=ICE_COLOUR, emission=ICE_GLOW, strength=0.55)
    scene.material(SCAR, roughness=0.8, base=(0.86, 0.84, 0.8), double_sided=True)
