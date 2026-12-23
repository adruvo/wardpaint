"""The striga's own generated textures (numpy arrays in sRGB, rows top to bottom).

There is no thread pattern: a weave a few pixels wide shimmers into a grid of moire on the
screen at a few metres, so the cloth reads by its folds, nap, stains and fading instead.
"""

import numpy as np

from . import textures as tex


def cloth(seed):
    """512 x 512 homespun atlas in the bands of `textures.cloth` (indigo, folk red, linen
    across u): fulled wool and greyed linen, faded and grimy. (albedo, normal)"""
    rng = np.random.default_rng(seed)
    size = 512
    fade = tex.fbm(rng, size, size, 6, 6)
    stain = tex.fbm(rng, size, size, 4, 4)
    nap = tex.noise(rng, size, size, 64, 64)
    u = (np.arange(size) / size)[None, :].repeat(size, axis=0)
    indigo = tex.mix(tex.colour("#1A2244"), tex.colour("#3D4A78"), fade * 1.3 - 0.2)
    red = tex.mix(tex.colour("#64151B"), tex.colour("#A42C33"), fade * 1.2)
    linen = tex.mix(tex.colour("#6F695B"), tex.colour("#A0988A"), fade * 1.2)
    rgb = np.where((u < tex.CLOTH_RED)[..., None], indigo, np.where((u < tex.CLOTH_LINEN)[..., None], red, linen))
    grime = np.clip((stain - 0.45) * 2.2, 0.0, 0.6)
    rgb = rgb * ((0.92 + 0.16 * nap) * (1.0 - grime * 0.6))[..., None]
    return tex.rgba(rgb), tex.normal_map(nap * 0.4 + stain * 0.5, 2.0)


def kerchief(seed):
    """512 x 512 bleached linen: soft crumples and long creases down v, a few yellowed age
    stains, kept pale so the triangle reads against the night. (albedo, normal)"""
    rng = np.random.default_rng(seed)
    size = 512
    crumple = tex.fbm(rng, size, size, 4, 4)
    crease = tex.noise(rng, size, size, 3, 22) * 0.6 + tex.noise(rng, size, size, 6, 40) * 0.4
    age = tex.fbm(rng, size, size, 5, 5)
    rgb = tex.mix(tex.colour("#B7B09E"), tex.colour("#E6E1D3"), crumple * 1.3 - 0.1)
    rgb = rgb * (0.93 + 0.07 * crease)[..., None]
    rgb = tex.mix(rgb, tex.colour("#A0967C"), np.clip((age - 0.6) * 3.0, 0.0, 0.55))
    return tex.rgba(rgb), tex.normal_map(crumple * 0.8 + crease * 0.6, 2.5)


def skin(seed, relief, heights, marks):
    """1024 x 1024 grey old skin. The left half is plain skin for the hands; the right half is
    the face, unrolled round the head axis (u = 0.5 + (azimuth + 180) / 720, v from the chin
    to the crown over `heights`): the sockets fade to black, hollows go cold and dark, the
    brow and cheekbones stay pale, with a thin pressed mouth, deep creases from the nose and
    lines on the brow and round the lips. `relief(azimuth, height, names)` is the face's
    shape; `marks` = (eye azimuth, eye height, mouth height). The noise cells are about 3.6
    times as many across as down, so on the unrolled face (1.2 m of u against 0.34 m of v)
    they come out round. (albedo, normal)"""
    rng = np.random.default_rng(seed)
    size = 1024
    mottle = tex.fbm(rng, size, size, 6, 22)
    pores = tex.noise(rng, size, size, 36, 128)
    wrinkle = tex.noise(rng, size, size, 20, 72) * 0.6 + tex.noise(rng, size, size, 34, 122) * 0.4
    spots = np.clip((tex.noise(rng, size, size, 9, 32) - 0.7) * 4.0, 0.0, 1.0)
    rgb = tex.mix(tex.colour("#6F6F69"), tex.colour("#A9A79D"), mottle * 0.9 + 0.05)
    rgb = tex.mix(rgb, tex.colour("#63605A"), spots * 0.7)
    crease = np.clip((wrinkle - 0.6) * 4.0, 0.0, 1.0)
    rgb = rgb * (1.0 - 0.3 * crease)[..., None] * (0.95 + 0.08 * pores)[..., None]
    y, x = np.mgrid[0:size, 0:size]
    face = x >= size // 2
    azimuth = ((x + 0.5) / size - 0.5) * 720.0 - 180.0
    low, high = heights
    height = low + (1.0 - (y + 0.5) / size) * (high - low)
    shade, lines = face_marks(relief, azimuth, height, marks)
    rgb = np.where(face[..., None], rgb * shade[..., None], rgb)
    rgb = np.where(face[..., None], tex.mix(rgb, tex.colour("#171312"), sockets(azimuth, height, marks)), rgb)
    bump = wrinkle * 0.5 + pores * 0.15 + mottle * 0.3 + np.where(face, lines, 0.0)
    return tex.rgba(rgb), tex.normal_map(bump, 3.0)


def sockets(azimuth, height, marks):
    """How far each face pixel has faded into the black of the eye sockets, 0..0.95."""
    eye_azimuth, eye_height, _ = marks
    side = np.abs(azimuth)
    deep = np.exp(-((side - eye_azimuth) / 10.0) ** 2 - ((height - eye_height) / 0.015) ** 2)
    return np.clip(deep * 1.15, 0.0, 0.92)


def face_marks(relief, azimuth, height, marks):
    """(brightness multiplier, wrinkle height) of the face: dark hollows and bags, pale ridges,
    the mouth, the creases from the nose and the lines on the brow and round the lips."""
    _, eye_height, mouth = marks
    side = np.abs(azimuth)
    hollow = np.clip(relief(azimuth, height, ("cheek", "temple", "mouth")) / -0.016, 0.0, 1.0)
    ridge = np.clip(relief(azimuth, height, ("brow", "cheekbone", "chin")) / 0.011, 0.0, 1.0)
    bags = np.exp(-((side - 24.0) / 11.0) ** 2 - ((height - eye_height + 0.026) / 0.008) ** 2)
    shade = (1.0 - 0.45 * hollow) * (1.0 + 0.2 * ridge) * (1.0 - 0.3 * bags)
    corner = np.clip((17.0 - side) / 3.0, 0.0, 1.0)
    slit = np.exp(-((height - mouth) / 0.0024) ** 2) * corner
    lips = np.exp(-((height - mouth) / 0.007) ** 2) * corner
    shade = shade * (1.0 - 0.85 * slit) * (1.0 - 0.18 * lips)
    along = np.clip((-0.045 - height) / 0.07, 0.0, 1.0)
    fold_azimuth = 10.0 + 9.0 * along
    window = (height < -0.04) & (height > -0.125)
    fold = np.exp(-((side - fold_azimuth) / 2.4) ** 2) * window
    shade = shade * (1.0 - 0.38 * fold)
    brow_lines = (0.5 + 0.5 * np.sin(height / 0.0095 * 2.0 * np.pi)) * np.clip((height - 0.075) / 0.015, 0.0, 1.0)
    brow_lines = brow_lines * np.clip((0.14 - height) / 0.02, 0.0, 1.0) * np.clip((42.0 - side) / 10.0, 0.0, 1.0)
    pucker = (0.5 + 0.5 * np.sin(azimuth / 5.5 * 2.0 * np.pi)) * np.exp(-((height - mouth) / 0.008) ** 2) * corner
    shade = shade * (1.0 - 0.05 * pucker)
    return shade, brow_lines * 0.6 + pucker * 0.3 + fold * 0.8
