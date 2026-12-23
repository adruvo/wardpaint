"""Texture pictures of the village craft weapons (the nail crank, the salt pot sling): forged
iron, scorched muzzle iron, end grain, engraved brass, braided wool, leather, clay, linen,
sealing wax and twine. Same contract as textures.py: a dict of colour, rough, metal, height.
"""

import numpy as np

from viewmodels.textures import _mix, _smooth, hexcolour, line, metal, noise, wood


def _grid(width, height=None):
    height = height or width
    v, u = np.mgrid[0:height, 0:width]
    return (u + 0.5) / width, 1 - (v + 0.5) / height


def _wrapped(d):
    return (d + 0.5) % 1.0 - 0.5


def hammered(size=256, seed=91, tone="#3A3B40", worn=0.4):
    """Hand-forged iron: overlapping shallow hammer dents with dark scale in the hollows and
    the ridges between them rubbed bright."""
    rng = np.random.default_rng(seed)
    u, v = _grid(size)
    dents = np.zeros((size, size))
    for _ in range(110):
        cx, cy, r = rng.random(), rng.random(), rng.uniform(0.05, 0.11)
        d = np.hypot(_wrapped(u - cx), _wrapped(v - cy) * 1.4) / r
        dents = np.minimum(dents, np.minimum(d * d - 1.0, 0.0) * rng.uniform(0.6, 1.0))
    ridge = _smooth(-0.25, 0.0, dents)
    scale = noise((size, size), (6, 6), seed + 1, 4)
    colour = hexcolour(tone) * (0.75 + scale[..., None] * 0.4)
    colour = _mix(colour, hexcolour("#8E8C86"), ridge * worn * (0.6 + scale * 0.6))
    colour = _mix(colour, hexcolour("#3A2A20"), _smooth(0.62, 0.8, scale) * 0.35)
    return {"colour": colour, "rough": 0.62 - ridge * 0.2 + scale * 0.1,
            "metal": 0.7 + ridge * 0.25, "height": dents * 0.6 + scale * 0.15}


def scorched(size=256, seed=93):
    """Muzzle iron blackened by the shots: soot over heat tint (straw, plum and blue clouds)
    and bare hammered iron showing through."""
    base = hammered(size, seed, "#3A3534", worn=0.2)
    straw, blue, soot = (noise((size, size), (5, 5), seed + k, 4) for k in (1, 2, 3))
    colour = _mix(base["colour"], hexcolour("#8C6A38"), _smooth(0.5, 0.75, straw) * 0.6)
    colour = _mix(colour, hexcolour("#3E4C7A"), _smooth(0.55, 0.75, blue) * 0.6)
    black = _smooth(0.35, 0.65, soot)
    colour = _mix(colour, hexcolour("#121010"), black * 0.75)
    return {"colour": colour, "rough": base["rough"] * (1 - black) + 0.85 * black,
            "metal": base["metal"] * (1 - black * 0.7), "height": base["height"] + soot * 0.2}


def end_grain(size=128, seed=95, light="#80522E", dark="#4A2C16"):
    """The cut end of a walnut board: arcs of growth rings round a far-off pith, fine rays
    and open pores, darker and rougher than the side grain."""
    u, v = _grid(size)
    warp = noise((size, size), (4, 4), seed, 3)
    r = np.hypot(u + 0.8, v - 1.3) * 26 + warp * 1.5
    rings = _smooth(0.55, 0.95, np.sin(r * 2 * np.pi) * 0.5 + 0.5)
    pores = noise((size, size), (48, 48), seed + 1, 2)
    colour = _mix(hexcolour(light), hexcolour(dark), rings * 0.6 + pores * 0.4)
    return {"colour": colour * 0.85, "rough": 0.7 + pores * 0.1, "metal": np.zeros((size, size)),
            "height": rings * 0.3 + pores * 0.5}


def engraved_brass(size, seed, draw):
    """Old brass with lines cut into it and darkened by grime; the high flats polished by
    hands. draw(u, v) gives 0..1 line strength."""
    u, v = _grid(size)
    lines = np.clip(draw(u, v), 0, 1)
    brass = metal(size, seed, "#B08E5A", 0.34)
    tarnish = noise((size, size), (5, 5), seed + 1, 4)
    colour = _mix(brass["colour"], hexcolour("#6E5228"), _smooth(0.55, 0.8, tarnish) * 0.5)
    colour = _mix(colour, hexcolour("#2A1E10"), lines * 0.85)
    cut = _smooth(0.0, 0.6, lines)
    return {"colour": colour, "rough": brass["rough"] + lines * 0.3 + tarnish * 0.1,
            "metal": 1.0 - lines * 0.6, "height": -cut + tarnish * 0.05}


def folk_sun(u, v):
    """A round brass cover: a beaded double border, a ring of alternating long and short
    rays, the six-petal sun rose drawn with a compass (circles through one centre), a wheel
    of small rings between the petals and a boss in the middle."""
    x, y = (u - 0.5) * 2, (v - 0.5) * 2
    r, a = np.hypot(x, y), np.arctan2(y, x)
    result = line(r - 0.95, 0.012) + line(r - 0.86, 0.01)
    nearest = np.round(a * 24 / (2 * np.pi)) * 2 * np.pi / 24
    beads = np.hypot(x - np.cos(nearest) * 0.905, y - np.sin(nearest) * 0.905) < 0.026
    result = result + beads
    ray = np.round(a * 16 / (2 * np.pi))
    reach = np.where(ray % 2 == 0, 0.83, 0.73)
    across = np.abs(a - ray * 2 * np.pi / 16) * r
    result = result + (across < 0.05 * (reach - r) / (reach - 0.6)) * (r > 0.6)
    result = result + line(r - 0.56, 0.01) + line(r - 0.52, 0.008)
    for k in range(6):
        c = 2 * np.pi * k / 6
        result = result + line(np.hypot(x - np.cos(c) * 0.24, y - np.sin(c) * 0.24) - 0.24, 0.01) * (r < 0.49)
        result = result + line(np.hypot(x - np.cos(c + np.pi / 6) * 0.38, y - np.sin(c + np.pi / 6) * 0.38) - 0.045, 0.008)
    result = result + line(r - 0.24, 0.01) + (r < 0.06)
    return result


def braid(width=256, height=256, seed=97):
    """A shepherd's braided wool cord in red and white: v runs along the cord, u around it.
    Strands cross in a herringbone; a white strand runs every third lane so the braid shows
    a stepped diamond pattern along its length."""
    u, v = _grid(width, height)
    fluff = noise((height, width), (32, 8), seed, 3)
    a, b = (u * 4 + v * 8) % 1.0, (u * 4 - v * 8) % 1.0
    lane_a, lane_b = np.floor((u * 4 + v * 8) % 3), np.floor((u * 4 - v * 8 + 7) % 3)
    upper = (np.floor(v * 16) % 2) == 0
    strand = np.where(upper, a, b)
    lane = np.where(upper, lane_a, lane_b)
    bulge = np.sin(strand * np.pi)
    red = hexcolour("#A3222A") * (0.8 + fluff[..., None] * 0.3)
    white = hexcolour("#E6DFD0") * (0.85 + fluff[..., None] * 0.2)
    colour = _mix(red, white, (lane == 0) * 1.0)
    colour = colour * (0.55 + bulge[..., None] * 0.45)
    return {"colour": colour, "rough": 0.9 + fluff * 0.08, "metal": np.zeros((height, width)),
            "height": bulge * 0.8 + fluff * 0.3}


def leather(size=256, seed=99, tone="#8E5A34"):
    """Old oiled sheep leather: a pebbled grain, creases where it folds, darker worn patches."""
    u, v = _grid(size)
    pebbles = noise((size, size), (40, 40), seed, 2)
    creases = line(_wrapped(v * 3 + noise((size, size), (3, 3), seed + 1, 3) * 1.5), 0.02)
    patches = noise((size, size), (4, 4), seed + 2, 4)
    colour = hexcolour(tone) * (0.75 + pebbles[..., None] * 0.3)
    colour = _mix(colour, hexcolour("#2E1A10"), _smooth(0.5, 0.8, patches) * 0.5 + creases * 0.3)
    return {"colour": colour, "rough": 0.55 + pebbles * 0.2 - patches * 0.1, "metal": np.zeros((size, size)),
            "height": pebbles * 0.4 - creases * 0.5}


def clay(size=256, seed=101):
    """Unglazed red earthenware from the village potter: throwing rings round the pot (along
    u), grog speckles, a smoky firing patch."""
    u, v = _grid(size)
    rings = np.sin(v * 2 * np.pi * 18 + noise((size, size), (2, 6), seed, 3) * 4) * 0.5 + 0.5
    grog = _smooth(0.84, 0.9, noise((size, size), (128, 128), seed + 1, 1))
    smoke = noise((size, size), (3, 3), seed + 2, 4)
    colour = _mix(hexcolour("#B4643A"), hexcolour("#7C3E22"), rings * 0.3 + smoke * 0.3)
    colour = _mix(colour, hexcolour("#2C1E18"), _smooth(0.6, 0.8, smoke) * 0.6)
    colour = _mix(colour, hexcolour("#D2B08A"), grog * 0.45)
    return {"colour": colour, "rough": 0.85 - rings * 0.05, "metal": np.zeros((size, size)),
            "height": rings * 0.5 + grog * 0.3}


def linen(size=256, seed=103):
    """Coarse undyed linen: a plain weave of uneven threads, greyed by handling and salt."""
    u, v = _grid(size)
    slub = noise((size, size), (4, 64), seed, 2)
    warp = np.sin(u * 2 * np.pi * 48 + slub * 2) * 0.5 + 0.5
    weft = np.sin(v * 2 * np.pi * 48) * 0.5 + 0.5
    over = (np.floor(u * 48) + np.floor(v * 48)) % 2
    weave = np.where(over == 0, warp, weft)
    dirt = noise((size, size), (5, 5), seed + 1, 4)
    colour = _mix(hexcolour("#D8CDB4"), hexcolour("#8E826A"), weave * 0.3 + _smooth(0.5, 0.8, dirt) * 0.5)
    return {"colour": colour, "rough": 0.92 + weave * 0.05, "metal": np.zeros((size, size)),
            "height": weave * 0.7 + slub * 0.2}


def wax(size=128, seed=105):
    """Dark red sealing wax, glossy where it pooled, dull and cracked at the drips."""
    dull = noise((size, size), (6, 6), seed, 4)
    colour = _mix(hexcolour("#8E1A1C"), hexcolour("#4A0A0E"), dull)
    return {"colour": colour, "rough": 0.25 + dull * 0.35, "metal": np.zeros((size, size)), "height": dull * 0.4}


def stamped_wax(size, seed, draw):
    """Sealing wax with a stamp pressed into it: draw(u, v) gives 0..1 where the stamp's
    lines lie; they sit lower and stay glossy, the field round them dulls."""
    u, v = _grid(size)
    lines = np.clip(draw(u, v), 0, 1)
    base = wax(size, seed)
    colour = _mix(base["colour"], hexcolour("#3A0608"), lines * 0.6)
    return {"colour": colour, "rough": base["rough"] * (1 - lines * 0.5), "metal": np.zeros((size, size)),
            "height": base["height"] - _smooth(0.0, 0.6, lines)}


def twine(size=128, seed=107):
    """Red-dyed hemp twine: twisted plies as diagonal stripes along the cord (v)."""
    u, v = _grid(size)
    ply = np.sin((u * 3 + v * 6) * 2 * np.pi) * 0.5 + 0.5
    fuzz = noise((size, size), (16, 16), seed, 2)
    colour = hexcolour("#9A2420") * (0.6 + ply[..., None] * 0.45 + fuzz[..., None] * 0.1)
    return {"colour": colour, "rough": 0.9 + fuzz * 0.05, "metal": np.zeros((size, size)), "height": ply}


def carved_wood(width, height, seed, draw, light="#8E5E36", dark="#3E2412"):
    """Walnut with chip carving cut into it: draw(u, v) gives 0..1 cut depth. The cuts are
    darker with old grime and rougher than the oiled flats."""
    u, v = _grid(width, height)
    cut = np.clip(draw(u, v), 0, 1)
    walnut = wood(max(width, height), seed, light, dark)
    colour = walnut["colour"][:height, :width]
    colour = _mix(colour, hexcolour("#24140A"), cut * 0.75)
    return {"colour": colour, "rough": walnut["rough"][:height, :width] + cut * 0.25,
            "metal": np.zeros((height, width)), "height": walnut["height"][:height, :width] * 0.3 - cut * 1.2}


def chip_rosette(u, v, aspect):
    """A chip-carved panel: the six-petal rose in a ring, a border of triangular chips and a
    small sun wheel in each corner."""
    x, y = (u - 0.5) * aspect, v - 0.5
    r = np.hypot(x, y)
    size = 0.27
    cuts = line(r - size * 1.02, 0.02) + line(r - size * 1.12, 0.012)
    for k in range(6):
        c = 2 * np.pi * k / 6
        cuts = cuts + line(np.hypot(x - np.cos(c) * size / 2, y - np.sin(c) * size / 2) - size / 2, 0.018) * (r < size)
    cuts = cuts + (r < 0.03)
    edge = np.minimum(np.minimum(u * aspect, (1 - u) * aspect), np.minimum(v, 1 - v))
    along = np.where(np.minimum(u, 1 - u) * aspect < np.minimum(v, 1 - v), v, u * aspect)
    teeth = np.abs((along * 14) % 1 - 0.5) * 2
    cuts = cuts + (edge < 0.09 * teeth) * (edge > 0.012)
    for cx in (0.13, aspect - 0.13):
        for cy in (0.13, 0.87):
            d = np.hypot(x + aspect / 2 - cx, y + 0.5 - cy)
            spokes = np.abs(np.sin(np.arctan2(y + 0.5 - cy, x + aspect / 2 - cx) * 4)) > 0.85
            cuts = cuts + line(d - 0.05, 0.01) + spokes * (d < 0.045)
    return cuts


def _lying(picture, width, height):
    """A square picture turned a quarter so its grain runs along u, cut to width x height."""
    return {k: np.swapaxes(a, 0, 1)[:height, :width] for k, a in picture.items()}


# Dovetails of the nail crank's box, in the face pictures' v units: (v centre, width at the
# edge, width inside). The tails show on the end faces, the pins on the sides.
TAILS = ((0.167, 0.24, 0.15), (0.5, 0.24, 0.15), (0.833, 0.24, 0.15))
PINS = ((0.0, 0.14, 0.24), (0.31, 0.12, 0.18), (0.69, 0.12, 0.18), (1.0, 0.14, 0.24))


def joinery(width, height, seed, depth, joints):
    """One face of the dovetailed box: walnut lying along u, and at both ends (u < depth and
    u > 1 - depth) the end grain of the joints as trapezoids, each (v centre, width at the
    edge, width inside) in v units, with a dark glue line round them. carving(u, v), if given,
    cuts a chip carving into the middle."""
    u, v = _grid(width, height)
    size = max(width, height)
    board = _lying(wood(size, seed, "#9C6A40", "#4A2C16"), width, height)
    ends = _lying(end_grain(size, seed + 1), width, height)
    inside = np.minimum(u, 1 - u) / depth
    mask, core = np.zeros(u.shape), np.zeros(u.shape)
    for centre, edge, inner in joints:
        half = (edge + (inner - edge) * np.clip(inside, 0, 1)) / 2
        mask = np.maximum(mask, (np.abs(v - centre) < half) * (inside < 1))
        core = np.maximum(core, (np.abs(v - centre) < half - 0.012) * (inside < 0.97))
    glue = mask - core
    colour = _mix(board["colour"], ends["colour"], core)
    colour = _mix(colour, hexcolour("#1E1008"), glue * 0.8)
    height_map = board["height"] * (1 - core) + ends["height"] * core - glue * 0.6
    rough = board["rough"] * (1 - core) + ends["rough"] * core
    return {"colour": colour, "rough": rough, "metal": np.zeros(u.shape), "height": height_map}
