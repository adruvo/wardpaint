"""The vodník's generated textures as numpy arrays in sRGB (rows top to bottom), all tileable.

Skin: grey-green, mottled like a frog's back, with darker warts; u beyond SKIN_MOUTH is the
wet dark inside of the mouth and the lips. Coat: green-black wool, soaked, with streaks where
the water runs down and a paler crust of dried weed. Hat: battered black felt with a rotten
red-brown band beyond HAT_BAND. Pot: red-brown clay with a dark glaze dribbled from the rim,
hairline cracks; u beyond POT_ROPE is the tarred cord that ties the lids on. Weed: hanging
strands of pond weed with alpha between them.
"""

import numpy as np

from .textures import colour, fbm, mix, noise, normal_map, rgba

SKIN_MOUTH = 0.8
HAT_BAND = 0.8
POT_ROPE = 0.78


def skin(seed):
    """512 x 512 (albedo, normal)."""
    rng = np.random.default_rng(seed)
    size = 512
    mottle = fbm(rng, size, size, 6, 6)
    blotch = noise(rng, size, size, 18, 18)
    warts = np.clip((noise(rng, size, size, 48, 48) - 0.66) * 5.0, 0.0, 1.0)
    rgb = mix(colour("#4C5A48"), colour("#8A9A7A"), mottle * 1.3 - 0.15)
    rgb = mix(rgb, colour("#2E3A2E"), np.clip((blotch - 0.55) * 3.0, 0.0, 0.8))
    rgb = mix(rgb, colour("#24301F"), warts * 0.6)
    rgb = mix(rgb, colour("#9AA486"), np.clip((warts - 0.7) * 3.0, 0.0, 1.0) * 0.5)
    u = (np.arange(size) / size)[None, :].repeat(size, axis=0)
    v = (np.arange(size) / size)[:, None].repeat(size, axis=1)
    mouth = mix(colour("#140808"), colour("#3E1D1A"), noise(rng, size, size, 16, 8) * 0.6 + v * 0.3)
    is_mouth = (u >= SKIN_MOUTH)[..., None]
    rgb = np.where(is_mouth, mouth, rgb)
    bump = np.where(is_mouth[..., 0], 0.5, mottle * 0.4 + warts * 1.4)
    return rgba(rgb), normal_map(bump, 3.0)


def coat(seed):
    """512 x 512 (albedo, normal, roughness): waterlogged wool. Felted fibre everywhere, darker
    soaked patches that are glossier than the dry wool, and green algae crusted on it. The
    roughness map keeps the roughness in its green channel, as glTF reads it."""
    rng = np.random.default_rng(seed)
    size = 512
    fibre = fbm(rng, size, size, 32, 32)
    felt = fbm(rng, size, size, 8, 8)
    wet = np.clip((fbm(rng, size, size, 3, 3) - 0.48) * 3.0, 0.0, 1.0)
    algae = np.clip((fbm(rng, size, size, 6, 6) - 0.6) * 4.0, 0.0, 1.0) * (1.0 - wet * 0.5)
    pills = np.clip((noise(rng, size, size, 96, 96) - 0.7) * 5.0, 0.0, 1.0)
    rgb = mix(colour("#1C221A"), colour("#36402F"), felt * 1.1 + fibre * 0.4 - 0.25)
    rgb = mix(rgb, colour("#0A0E0B"), wet * 0.75)
    rgb = mix(rgb, colour("#3E5428"), algae * 0.6)
    rgb = mix(rgb, colour("#4A5040"), pills * 0.25 * (1.0 - wet))
    rough = 0.76 - 0.32 * wet - 0.05 * algae
    roughness = np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], axis=-1)
    bump = fibre * 0.6 + felt * 0.5 + pills * 0.3 - wet * 0.2
    return rgba(rgb), normal_map(bump, 2.5), rgba(roughness)


def hat(seed):
    """256 x 256 albedo."""
    rng = np.random.default_rng(seed)
    size = 256
    felt = fbm(rng, size, size, 6, 6)
    rgb = mix(colour("#0E0D0C"), colour("#2C2925"), felt * 1.3 - 0.2)
    worn = np.clip((noise(rng, size, size, 8, 8) - 0.6) * 3.0, 0.0, 1.0)
    rgb = mix(rgb, colour("#3F4A34"), worn * 0.5)
    stain = np.clip((fbm(rng, size, size, 4, 4) - 0.55) * 3.0, 0.0, 1.0)
    rgb = mix(rgb, colour("#1E2A1A"), stain * 0.6)
    rgb = rgb * (0.85 + 0.3 * fbm(rng, size, size, 24, 24))[..., None]
    u = (np.arange(size) / size)[None, :].repeat(size, axis=0)
    band = mix(colour("#1E0C0A"), colour("#3E1A14"), noise(rng, size, size, 32, 8))
    return rgba(np.where((u >= HAT_BAND)[..., None], band, rgb))


def pot(seed):
    """256 x 256 (albedo, normal): v runs from the foot of the pot (0) to its rim (1)."""
    rng = np.random.default_rng(seed)
    size = 256
    v = (1.0 - np.arange(size) / (size - 1))[:, None].repeat(size, axis=1)
    u = (np.arange(size) / size)[None, :].repeat(size, axis=0)
    grain = fbm(rng, size, size, 8, 8)
    clay = mix(colour("#7A3E22"), colour("#B8754A"), grain * 1.2 - 0.1)
    dribble = noise(rng, size, size, 2, 24)
    glazed = np.clip((v - 0.35 - 0.45 * dribble) * 6.0, 0.0, 1.0)
    rgb = mix(clay, colour("#2A1A12"), glazed * 0.85)
    crack = np.abs(noise(rng, size, size, 20, 20) - 0.5) < 0.012
    rgb = np.where(crack[..., None], rgb * 0.45, rgb)
    ply = np.sin((((u * size) * 2.0 + v * size) / 24.0 % 1.0) * np.pi) ** 0.6
    cord = mix(colour("#1A140E"), colour("#5A4630"), ply)
    is_cord = (u >= POT_ROPE)[..., None]
    rgb = np.where(is_cord, cord, rgb)
    bump = np.where(is_cord[..., 0], ply, grain * 0.5 - crack * 0.6)
    return rgba(rgb), normal_map(bump, 2.0)


def weed(seed):
    """256 x 256 RGBA: strands of weed running down (v), alpha zero between them."""
    rng = np.random.default_rng(seed)
    size = 256
    x = np.arange(size)[None, :].repeat(size, axis=0)
    wander = (noise(rng, size, size, 4, 3) - 0.5) * 30.0
    strand = np.sin((x + wander) / size * np.pi * 9.0) * 0.5 + 0.5
    breaks = noise(rng, size, size, 12, 14)
    alpha = ((strand > 0.22) & (breaks > 0.3)).astype(float)
    tone = noise(rng, size, size, 10, 20)
    rgb = mix(colour("#2E3A1C"), colour("#6A7436"), tone)
    rgb = mix(rgb, colour("#3A2E1A"), np.clip((breaks - 0.75) * 3.0, 0.0, 1.0))
    return np.concatenate([np.clip(rgb, 0.0, 1.0), alpha[..., None]], axis=-1)


def eye(seed):
    """64 x 64: a pale yellow-green iris, flecked and darker at the rim."""
    rng = np.random.default_rng(seed)
    size = 64
    fleck = noise(rng, size, size, 16, 16)
    rgb = mix(colour("#8E9A3C"), colour("#D8DC8A"), fleck)
    return rgba(rgb)


def flat(hex_code, size=16):
    """A plain square, for the seam light of the souls."""
    return rgba(np.ones((size, size, 3)) * colour(hex_code))
