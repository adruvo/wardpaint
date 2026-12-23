"""The alpha wolf: the leader of the white pass. The ordinary wolf's skeleton, body lofts and
clips (wolf_model, wolf_body, wolf_clips) under a head of his own (broad skull, heavy brow,
small deep-set eyes), a pale shaggy coat with a frosted back (alpha_fur), a crest of icicles
frozen into the fur of his neck and spine (alpha_ice) and white scars across the muzzle, the
left brow and the right cheek. creatures.py scales the whole armature by SCALE, so he stands
1.3 m where the wolf stands 0.9 m. Faces +Y, origin on the ground under the middle of the body.
"""

import numpy as np

from . import textures as tex
from . import wolf_model

SCALE = 1.44
ICE = "alpha_ice"
SCAR = "alpha_scar"
ICE_GLOW = (0.3, 0.46, 0.7)
# Materials the wolf's mesh builders name; renamed to the alpha's own after the build.
RENAMES = {wolf_model.FUR: "alpha_fur", wolf_model.MOUTH: "alpha_mouth", wolf_model.EYES: "alpha_eyes"}


def build_skeleton():
    """The wolf's bones unchanged: the ice is rigid and rides on the spine, chest and neck."""
    return wolf_model.build_skeleton()


def chains():
    return wolf_model.chains()


def coat(seed):
    """512 x 512 fur ramp like textures.fur, paler: ash white belly, smoke grey flanks, a
    pewter back and a heavy hoar frost on the back and shoulders (v = 0 belly, 1 frost)."""
    rng = np.random.default_rng(seed)
    size = 512
    v = (1.0 - np.arange(size) / (size - 1))[:, None].repeat(size, axis=1)
    keys = [(0.0, "#DAD7CF"), (0.22, "#C4C0B6"), (0.45, "#A6A197"), (0.66, "#8C887F"),
            (0.82, "#79756E"), (0.9, "#716E68")]
    rgb = np.zeros((size, size, 3))
    for (v0, c0), (v1, c1) in zip(keys, keys[1:]):
        band = ((v >= v0) & (v <= v1))[..., None]
        rgb = np.where(band, tex.mix(tex.colour(c0), tex.colour(c1), (v - v0) / (v1 - v0)), rgb)
    # Short broken strands (many cells along u) rather than the wolf's long streaks, so the
    # coat reads as hair and not as wood grain where the ramp bends round the body.
    streak = tex.noise(rng, size, size, 170, 28) * 0.6 + tex.noise(rng, size, size, 85, 10) * 0.4
    rgb = rgb * (0.8 + 0.32 * streak)[..., None]
    frost_cover = np.clip((v - 0.84) / 0.08, 0.0, 1.0) * (0.75 + 0.25 * tex.noise(rng, size, size, 128, 24))
    frost = tex.mix(tex.colour("#B4C4DA"), tex.colour("#EEF3FA"), streak)
    rgb = tex.mix(rgb, frost, frost_cover)
    return tex.rgba(rgb), tex.normal_map(streak, 2.0)


def ice(seed):
    """64 x 256 ice ramp along an icicle (v = 0 the root in the fur, 1 the tip): a deep blue
    core at the root clearing to near white at the tip, with streaks of trapped air along it."""
    rng = np.random.default_rng(seed)
    height, width = 256, 64
    v = (1.0 - np.arange(height) / (height - 1))[:, None].repeat(width, axis=1)
    streak = tex.noise(rng, height, width, 4, 16)
    depth = np.clip(v ** 1.5 * 1.15 + (streak - 0.5) * 0.3, 0.0, 1.0)
    rgb = tex.mix(tex.colour("#3F6FA8"), tex.colour("#EAF3FC"), depth)
    rgb = rgb * (0.9 + 0.2 * (tex.noise(rng, height, width, 8, 32) > 0.7))[..., None]
    return tex.rgba(rgb)


def materials(scene):
    fur_rgb, fur_normal = coat(31)
    scene.material(wolf_model.FUR, scene.image("alpha_fur", fur_rgb),
                   scene.image("alpha_fur_n", fur_normal, False), roughness=0.92, double_sided=True)
    scene.material(wolf_model.MOUTH, scene.image("alpha_mouth", tex.mouth(32)), roughness=0.55)
    scene.material(wolf_model.EYES, roughness=0.3, base=(0.6, 0.7, 0.8), emission=wolf_model.EYE_COLOUR,
                   strength=7.0)
    scene.material(ICE, scene.image("alpha_ice_ramp", ice(33)), roughness=0.08, emission=ICE_GLOW, strength=0.38)
    scene.material(SCAR, roughness=0.75, base=(0.93, 0.91, 0.87), emission=(0.5, 0.5, 0.48), strength=0.12,
                   double_sided=True)
