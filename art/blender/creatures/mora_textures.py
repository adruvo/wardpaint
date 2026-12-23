"""The mora's generated textures (sRGB arrays, rows top to bottom).

Skin: pale grey-blue with a faint lilac of blood under it, blue-grey bruising, faint dark veins and a
bony grain in the normal map; the right end of the atlas (u from 0.84) is the near black of
the eye hollows and the mouth. Hair: long bone-white to grey strands along v (v = 0 at the
scalp, 1 at the tips) on a transparent card, some ending early, so a card reads as a lock
of loose strands.
"""

import numpy as np

from .textures import colour, fbm, mix, noise, normal_map, rgba


def skin(seed):
    """512 x 512: (albedo, normal)."""
    rng = np.random.default_rng(seed)
    size = 512
    u = (np.arange(size) / size)[None, :].repeat(size, axis=0)
    blotch = fbm(rng, size, size, 6, 6)
    fine = noise(rng, size, size, 96, 96)
    ridge = np.abs(noise(rng, size, size, 10, 10) - 0.5)
    veins = np.clip(1.0 - ridge / 0.022, 0.0, 1.0) * (noise(rng, size, size, 4, 4) > 0.45)
    pale = mix(colour("#A3ACB4"), colour("#CDD3D6"), fine * 0.45 + blotch * 0.55)
    # Blood showing faintly through thin skin: a cold lilac-grey wash in the blotches.
    pale = mix(pale, colour("#B4A8B0"), np.clip((blotch - 0.55) * 2.5, 0.0, 1.0) * 0.35)
    bruise = colour("#76839A")
    rgb = mix(pale, bruise, np.clip((blotch - 0.6) * 3.0, 0.0, 1.0) * 0.6)
    rgb = mix(rgb, colour("#5A6984"), veins * 0.5)
    hollow = (u >= 0.84)[..., None]
    rgb = np.where(hollow, mix(colour("#060507"), colour("#15121A"), fine), rgb)
    bump = blotch * 0.5 + fine * 0.3 - veins * 0.25
    return rgba(rgb), normal_map(bump, 2.2)


def hair(seed):
    """256 wide, 512 long: locks of strands with alpha (1 where a strand is)."""
    rng = np.random.default_rng(seed)
    height, width = 512, 256
    rows = np.arange(height)[:, None]
    along = rows / (height - 1)
    columns = np.arange(width)[None, :] + 0.5
    alpha = np.zeros((height, width))
    tone = np.zeros((height, width))
    count = 98
    for index in range(count):
        clump = (index // 7 + rng.uniform(0.2, 0.8)) * width / (count // 7)
        centre = clump + rng.normal(0.0, width / count * 1.6)
        wander = (noise(rng, height, 1, int(rng.integers(3, 7)), 1)[:, :1] - 0.5) * rng.uniform(4.0, 14.0)
        half = rng.uniform(1.8, 3.0) * (1.0 - 0.5 * along)
        ends = rng.uniform(0.7, 1.0)
        distance = np.abs(columns - centre - wander)
        distance = np.minimum(distance, width - distance)
        strand = np.clip(1.5 - distance / half, 0.0, 1.0) * (along < ends)
        taper = np.clip((ends - along) * 10.0, 0.0, 1.0)
        strand = strand * taper
        take = strand > alpha
        alpha = np.where(take, strand, alpha)
        tone = np.where(take, rng.uniform(0.0, 1.0), tone)
    shine = noise(rng, height, width, 60, 12)
    # Wet: long bright streaks along the strands over a cold pale grey.
    rgb = mix(colour("#8E949A"), colour("#E6E8E6"), tone * 0.6 + shine * 0.4)
    rgb = rgb * (0.85 + 0.15 * np.clip(along * 6.0, 0.0, 1.0))[..., None]
    picture = rgba(rgb)
    picture[..., 3] = np.clip(alpha * 1.6, 0.0, 1.0)
    return picture


def eye_point():
    """16 x 16 cold glint for the eye material's albedo."""
    rgb = np.ones((16, 16, 3)) * colour("#BFD6FF")
    return rgba(rgb)
