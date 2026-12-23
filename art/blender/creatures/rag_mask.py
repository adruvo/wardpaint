"""The bubák's face: a sackcloth rag sewn over the head bundle, drawn as one 512 x 512 picture
mapped over the mask (u from the left cheek round to the right, v from the torn hem up to the
brow). Two torn eye holes with loose threads (alpha 0, so they are real holes), soot rubbed
round them, a mouth stitched shut with folk red thread, a seam up the forehead with running
stitches, a faded limewash cross on the brow and a frayed hem.

The eye centres match bubak_model.EYE_HOLES on the mask grid of bubak_body.mask.
"""

import numpy as np

from .textures import colour, fbm, mix, noise, normal_map

SIZE = 512
EYES = ((0.377, 0.734), (0.623, 0.734))
EYE_RADII = (0.074, 0.1)
MOUTH = (0.5, 0.47)
MOUTH_HALF = 0.105
THREAD_RED = "#7A1E1E"
THREAD_DARK = "#2E241B"


def picture(seed):
    """(albedo with alpha, normal) arrays."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    u = x / SIZE
    v = 1.0 - y / SIZE
    warp = np.sin((x % 4 + 0.5) / 4 * np.pi)
    weft = np.sin((y % 4 + 0.5) / 4 * np.pi)
    over = ((x // 4 + y // 4) % 2).astype(float)
    weave = np.where(over > 0, warp, weft)
    slub = noise(rng, SIZE, SIZE, 128, 8) * 0.5 + noise(rng, SIZE, SIZE, 8, 128) * 0.5
    fade = fbm(rng, SIZE, SIZE, 5, 5)
    stain = fbm(rng, SIZE, SIZE, 7, 7)
    rgb = mix(colour("#5E5442"), colour("#9A8B6E"), fade * 1.2 - 0.1)
    rgb = rgb * (0.74 + 0.2 * weave + 0.12 * slub)[..., None]
    grime = np.clip((stain - 0.5) * 2.0, 0.0, 0.5) + np.clip(0.3 - v, 0.0, 0.3) * 1.4
    grime += np.clip(np.abs(u - 0.5) - 0.36, 0.0, 0.2) * 2.5
    rgb = rgb * (1.0 - np.clip(grime, 0.0, 0.7))[..., None]
    alpha = np.ones((SIZE, SIZE))
    height = weave * 0.5 + slub * 0.3
    rgb, height = _limewash_cross(rgb, height, u, v, noise(rng, SIZE, SIZE, 40, 40))
    rgb, height = _seam(rgb, height, u, v)
    rgb, height = _mouth(rgb, height, u, v)
    ragged = noise(rng, SIZE, SIZE, 24, 24)
    thread_length = rng.random(SIZE)[x]
    for centre in EYES:
        du = (u - centre[0]) / EYE_RADII[0]
        dv = (v - centre[1]) / EYE_RADII[1]
        distance = np.sqrt(du * du + dv * dv) + (ragged - 0.5) * 0.45
        soot = np.clip((1.7 - distance) / 0.7, 0.0, 1.0) ** 1.5
        rgb = rgb * (1.0 - 0.78 * soot)[..., None]
        loose = (x % 4 == 1) & (thread_length > 0.45) & (distance > 1.0 - (thread_length - 0.45) * 1.2)
        hole = (distance < 1.0) & ~loose
        alpha = np.where(hole, 0.0, alpha)
        height = height - soot * 0.3
    fringe = (x % 3 == 0) & (thread_length > 0.4)
    hem = v < 0.025 + ragged * 0.07 - fringe * 0.05
    alpha = np.where(hem, 0.0, alpha)
    pixels = np.concatenate([np.clip(rgb, 0.0, 1.0), alpha[..., None]], axis=-1)
    return pixels, normal_map(height, 2.0)


def _limewash_cross(rgb, height, u, v, breakup):
    """The 'cross with dots' motif, painted long ago and half rubbed off."""
    du = (u - 0.5) * 0.8
    dv = v - 0.88
    arms = (np.abs(np.abs(du) - np.abs(dv)) < 0.012) & (np.abs(du) < 0.05) & (np.abs(dv) < 0.05)
    dots = np.zeros_like(u, dtype=bool)
    for ox, oy in ((0.0, 0.055), (0.0, -0.055), (0.055, 0.0), (-0.055, 0.0)):
        dots |= (du - ox) ** 2 + (dv - oy) ** 2 < 0.011 ** 2
    paint = (arms | dots) * np.clip((breakup - 0.3) * 2.2, 0.0, 0.75)
    return mix(rgb, colour("#D9D3C4"), paint), height + paint * 0.4


def _seam(rgb, height, u, v):
    """A seam up the forehead from the brow between the eyes, sewn with dark running stitches."""
    up = v > 0.7
    fold = up * np.clip(1.0 - np.abs(u - 0.5) / 0.006, 0.0, 1.0)
    stitch = up & (np.abs(u - 0.5) < 0.014) & ((v * 40.0) % 1.0 < 0.3)
    rgb = rgb * (1.0 - 0.5 * fold)[..., None]
    rgb = np.where(stitch[..., None], colour(THREAD_DARK), rgb)
    return rgb, height - fold * 0.4 + stitch * 0.6


def _mouth(rgb, height, u, v):
    """The mouth: a dark slit, the cloth puckered round it, sewn shut with slanted red
    stitches."""
    du = u - MOUTH[0]
    dv = v - MOUTH[1]
    across = np.abs(du) < MOUTH_HALF
    curve = dv + (du / MOUTH_HALF) ** 2 * 0.012
    slit = across & (np.abs(curve) < 0.0055)
    pucker = across * np.clip(1.0 - np.abs(curve) / 0.04, 0.0, 1.0)
    rgb = rgb * (1.0 - 0.35 * pucker)[..., None]
    rgb = np.where(slit[..., None], colour("#0E0B09"), rgb)
    stitch = np.zeros_like(u, dtype=bool)
    for k in range(-4, 5):
        offset = du - k * 0.022 - curve * 0.35
        stitch |= (np.abs(offset) < 0.0045) & (np.abs(curve) < 0.03) & (np.abs(du) < MOUTH_HALF + 0.01)
    rgb = np.where(stitch[..., None], colour(THREAD_RED), rgb)
    return rgb, height - pucker * 0.3 - slit * 0.5 + stitch * 0.7
