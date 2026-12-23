"""Named materials of the view models: generated pictures packed into the file, glTF friendly
node trees (base colour, roughness and metal in one picture, a normal map).

Every material has a tile: how many metres of surface one picture covers (u, v). Pieces whose
texture coordinates are already 0..1 use a tile of (1, 1).
"""

import bpy
import numpy as np

from viewmodels import engravings, hands, profiles
from viewmodels import textures as tx
from viewmodels import textures_folk as folk


def _lock_plate():
    outline, aspect = profiles.in_texture(profiles.LOCK_PLATE)
    width = 1024
    return tx.engraving(width, round(width / aspect), 53, lambda u, v: tx.sun_rosette(u, v, aspect, outline))


def _stock_inlay():
    return tx.inlay(512, 128, 63, lambda u, v: tx.tulip_band(u, v, 4.0))


def _forged(size, seed):
    return tx.metal(size, seed, "#2C2C30", 0.55, worn=0.35)


def _axe_carved():
    return tx.engraving(512, 512, 57, tx.axe_carving, steel=_forged)


def _brass(size, seed):
    return tx.metal(size, seed, "#C49A56", 0.34, level=0.6)


def _pepperbox_frame():
    outline, aspect = profiles.in_texture(profiles.PEPPERBOX_FRAME)
    width = 1024
    return tx.engraving(width, round(width / aspect), 61,
                        lambda u, v: engravings.pepperbox_vine(u, v, aspect, outline),
                        steel=_brass, ink="#24160A", grime=0.45)


def _pepperbox_inlay():
    return tx.inlay(384, 288, 69, lambda u, v: engravings.daisy_wheel(u, v, 384 / 288))


def _blued(size, seed):
    return tx.metal(size, seed, "#3A4660", 0.3, worn=0.12, level=0.7)


def _rifle_plate(outline, draw, seed):
    points, aspect = profiles.in_texture(outline)
    width = 1024
    return tx.engraving(width, round(width / aspect), seed, lambda u, v: draw(u, v, aspect, points), steel=_blued)


# name: (picture maker, tile in metres, normal strength)
TABLE = {
    "skin": (lambda: tx.hand(hands.FINGERS, (hands.THUMB_BASE, hands.THUMB_WAY, hands.THUMB)), (1.0, 1.0), 0.5),
    "nail": (lambda: tx.plain(tx.hexcolour("#EBCDC0"), 0.55, size=64, seed=15, variation=0.05), (0.02, 0.02), 0.2),
    "sleeve": (lambda: tx.blueprint(512, 21), (0.2, 0.2), 0.8),
    "cuff": (lambda: tx.cuff_band(512, 128), (1.0, 1.0), 1.2),
    "walnut": (lambda: tx.wood(512, 41, "#9C6A40", "#4A2C16"), (0.25, 0.25), 1.0),
    "walnut_grip": (lambda: tx.wood(512, 43, "#7A5232", "#3A2412", grip=1.0), (0.1, 0.1), 1.4),
    "walnut_edge": (lambda: tx.plain(tx.hexcolour("#A8774C"), 0.5, size=64, seed=45), (0.1, 0.1), 0.3),
    "blued": (lambda: tx.metal(256, 51, "#3A4660", 0.3, worn=0.12, level=0.7), (0.2, 0.2), 0.4),
    # The pepperbox's barrels face the eye end on, where blued steel only mirrors the black
    # sky: a lighter, rougher plum-grey blue keeps their shape in the dark.
    "pepper_blued": (lambda: tx.metal(256, 57, "#5C6886", 0.42, worn=0.2, level=0.5), (0.2, 0.2), 0.4),
    "case": (lambda: tx.case_hardened(256, 81), (0.12, 0.12), 0.4),
    "iron": (lambda: tx.metal(256, 51, "#30384C", 0.4, worn=0.15), (0.2, 0.2), 0.4),
    "iron_edge": (lambda: tx.metal(256, 52, "#C4C0B6", 0.25), (0.1, 0.1), 0.4),
    "bore": (lambda: tx.plain(tx.hexcolour("#0B0C10"), 0.6, 1.0, size=32, seed=54), (0.1, 0.1), 0.0),
    "plate": (_lock_plate, (1.0, 1.0), 1.5),
    "inlay": (_stock_inlay, (1.0, 1.0), 1.0),
    "brass": (lambda: tx.metal(128, 55, "#C49A58", 0.3), (0.1, 0.1), 0.3),
    "hull": (lambda: tx.plain(tx.hexcolour("#A3301F"), 0.62, size=64, seed=73), (0.05, 0.05), 0.4),
    "shell_brass": (lambda: tx.metal(64, 56, "#D8B46C", 0.25), (0.05, 0.05), 0.2),
    "primer": (lambda: tx.metal(32, 57, "#B88A5C", 0.35), (0.02, 0.02), 0.1),
    "axe_iron": (lambda: tx.metal(256, 58, "#2C2C30", 0.55, worn=0.35), (0.12, 0.12), 0.6),
    "axe_edge": (lambda: tx.metal(128, 59, "#B9B6AE", 0.28), (0.08, 0.08), 0.3),
    "axe_carved": (_axe_carved, (1.0, 1.0), 1.5),
    "shaft": (lambda: tx.wood(512, 47, "#7E5534", "#3A2414"), (0.3, 0.3), 1.0),
    "shaft_edge": (lambda: tx.plain(tx.hexcolour("#8C6443"), 0.65, size=64, seed=48), (0.1, 0.1), 0.3),
    "brush_wood": (lambda: tx.splashed(tx.wood(512, 49, "#8C6A47", "#59402A"), 50, 6, 0.05), (0.2, 0.2), 1.0),
    "bristles": (lambda: tx.bristles(256, 61), (1.0, 1.0), 1.2),
    "pepper_frame": (_pepperbox_frame, (1.0, 1.0), 2.0),
    "pepper_brass": (lambda: _brass(256, 62), (0.08, 0.08), 0.3),
    "brass_edge": (lambda: tx.metal(128, 63, "#E4CB8E", 0.2), (0.05, 0.05), 0.2),
    "copper": (lambda: tx.metal(64, 64, "#B5653A", 0.36), (0.02, 0.02), 0.2),
    "walnut_dark": (lambda: tx.wood(512, 65, "#7A4C2C", "#2A170B"), (0.12, 0.12), 1.0),
    "walnut_dark_edge": (lambda: tx.plain(tx.hexcolour("#93653F"), 0.48, size=64, seed=66), (0.05, 0.05), 0.3),
    "pepper_inlay": (_pepperbox_inlay, (1.0, 1.0), 1.0),
    "rifle_side": (lambda: _rifle_plate(profiles.RIFLE_SIDE, engravings.bear_walk, 81), (1.0, 1.0), 1.4),
    "rifle_floor": (lambda: _rifle_plate(profiles.RIFLE_FLOOR, engravings.floor_paw, 82), (1.0, 1.0), 1.4),
    "rifle_shroud": (lambda: tx.engraving(256, 256, 83, engravings.shroud_paw, steel=_blued), (1.0, 1.0), 1.2),
    "bolt": (lambda: tx.metal(256, 84, "#B4B2AC", 0.22, worn=0.0), (0.1, 0.1), 0.3),
    "horn": (lambda: tx.wood(256, 85, "#4A382A", "#140E0A"), (0.06, 0.06), 0.6),
    "leather": (lambda: tx.wood(256, 86, "#6A4428", "#3A2414"), (0.15, 0.15), 0.8),
    "leather_edge": (lambda: tx.plain(tx.hexcolour("#2E1C10"), 0.75, size=64, seed=87), (0.05, 0.05), 0.3),
    "limewash": (lambda: tx.plain(tx.LIMEWASH, 0.45, size=64, seed=75, variation=0.03), (0.1, 0.1), 0.2),
    "smith_iron": (lambda: folk.hammered(256, 91), (0.1, 0.1), 0.9),
    "scorched": (lambda: folk.scorched(256, 93), (0.08, 0.08), 0.8),
    "sun_cover": (lambda: folk.engraved_brass(512, 109, folk.folk_sun), (1.0, 1.0), 1.6),
    "nail_iron": (lambda: folk.hammered(128, 111, "#56504A", worn=0.7), (0.03, 0.03), 0.5),
    "aged_brass": (lambda: folk.engraved_brass(256, 115, lambda u, v: u * 0.0), (0.08, 0.08), 0.4),
    "box_end": (lambda: folk.joinery(512, 480, 119, 0.17, folk.TAILS), (1.0, 1.0), 1.0),
    "box_side": (lambda: folk.joinery(1024, 320, 121, 0.057, folk.PINS), (1.0, 1.0), 1.0),
    "back_panel": (lambda: folk.carved_wood(416, 512, 117, lambda u, v: folk.chip_rosette(u, v, 416 / 512)), (1.0, 1.0), 1.4),
    "clay": (lambda: folk.clay(256, 101), (0.12, 0.12), 0.8),
    "clay_rim": (lambda: folk.clay(128, 123), (0.05, 0.05), 0.5),
    "linen": (lambda: folk.linen(256, 103), (0.05, 0.05), 1.0),
    "twine": (lambda: folk.twine(128, 107), (0.01, 0.02), 0.8),
    "wax": (lambda: folk.wax(128, 105), (0.03, 0.03), 0.4),
    "wax_seal": (lambda: folk.stamped_wax(256, 125, folk.folk_sun), (1.0, 1.0), 1.4),
    "sling_leather": (lambda: folk.leather(256, 99), (0.1, 0.1), 1.0),
    "sling_leather_edge": (lambda: folk.leather(64, 127, "#3A2216"), (0.02, 0.02), 0.4),
    "braid": (lambda: folk.braid(256, 256, 97), (0.022, 0.05), 1.2),
    "knob_wood": (lambda: tx.wood(256, 113, "#A0703E", "#4E2E14"), (0.06, 0.06), 0.8),
}


def tile(name):
    return TABLE[name][1]


def get(name):
    """The material of that name, made on first use."""
    found = bpy.data.materials.get(name)
    return found or _make(name)


def _image(name, rgb, data):
    h, w = rgb.shape[:2]
    pixels = np.ones((h, w, 4), np.float32)
    pixels[..., :3] = np.clip(np.flipud(rgb), 0, 1)
    image = bpy.data.images.new(name, w, h, alpha=False)
    if data:
        image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels.ravel())
    image.file_format = "PNG"
    image.pack()
    return image


def _normal(height, strength):
    h = np.flipud(height)
    du = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dv = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-du, -dv, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.flipud(n * 0.5 + 0.5)


def _make(name):
    maker, _, strength = TABLE[name]
    picture = maker()
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    colour = nodes.new("ShaderNodeTexImage")
    colour.image = _image(name + "_colour", picture["colour"], False)
    links.new(colour.outputs["Color"], shader.inputs["Base Color"])
    orm = np.stack([np.ones_like(picture["rough"]), np.clip(picture["rough"], 0.05, 1), picture["metal"]], -1)
    surface = nodes.new("ShaderNodeTexImage")
    surface.image = _image(name + "_surface", orm, True)
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(surface.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], shader.inputs["Roughness"])
    links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    bump = nodes.new("ShaderNodeTexImage")
    size = picture["height"].shape[1]
    bump.image = _image(name + "_normal", _normal(picture["height"], strength * size / 256), True)
    mapper = nodes.new("ShaderNodeNormalMap")
    links.new(bump.outputs["Color"], mapper.inputs["Color"])
    links.new(mapper.outputs["Normal"], shader.inputs["Normal"])
    return material
