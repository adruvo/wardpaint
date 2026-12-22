"""Texture pictures made from noise and simple geometry with numpy, all tileable and seeded.

Each maker returns a dict: colour (h, w, 3) in sRGB 0..1, rough (h, w), metal (h, w) and
height (h, w) for the normal map. Pictures are square unless named otherwise.
"""

import numpy as np

LIMEWASH = (0.949, 0.933, 0.890)
FOLK_RED = (0.702, 0.149, 0.180)
INDIGO = (0.180, 0.247, 0.478)


def hexcolour(text):
    return np.array([int(text[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def noise(shape, cells, seed, octaves=4):
    """Tileable value noise 0..1: `cells` lattice cells across the first octave."""
    rng = np.random.default_rng(seed)
    h, w = shape
    total, weight = np.zeros(shape), 0.0
    for octave in range(octaves):
        cy, cx = cells[0] * 2 ** octave, cells[1] * 2 ** octave
        grid = rng.random((cy, cx))
        y = np.linspace(0, cy, h, endpoint=False)
        x = np.linspace(0, cx, w, endpoint=False)
        y0, x0 = np.floor(y).astype(int), np.floor(x).astype(int)
        fy, fx = y - y0, x - x0
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        y1, x1 = (y0 + 1) % cy, (x0 + 1) % cx
        top = grid[y0][:, x0] * (1 - fx) + grid[y0][:, x1] * fx
        bottom = grid[y1][:, x0] * (1 - fx) + grid[y1][:, x1] * fx
        amplitude = 0.5 ** octave
        total += (top * (1 - fy)[:, None] + bottom * fy[:, None]) * amplitude
        weight += amplitude
    return total / weight


def _mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def _smooth(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)


def _stains(shape, seed, count, size):
    """Splashes of limewash 0..1: a ragged main blot, spatter around it and a run below."""
    h, w = shape
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    ragged = noise(shape, (24, 24), seed + 1, 3)
    wash = noise(shape, (12, 12), seed + 2, 2)
    mask = np.zeros(shape)
    for _ in range(count):
        cy, cx = rng.random(2)
        stretch = rng.uniform(0.5, 1.6)
        for blob in range(9):
            main = blob == 0
            oy, ox = (rng.random(2) - 0.5) * size * (0.3 if main else 3.0)
            r = size * (1.0 if main else rng.uniform(0.05, 0.18))
            dy = (y - cy - oy + 0.5) % 1 - 0.5
            dx = (x - cx - ox + 0.5) % 1 - 0.5
            d = np.sqrt((dx * stretch) ** 2 + (dy / stretch) ** 2) / r
            mask = np.maximum(mask, _smooth(1.0, 0.7, d + (ragged - 0.5) * (1.1 if main else 0.4)))
        run = np.abs((x - cx + 0.5) % 1 - 0.5) < size * 0.08
        below = ((cy - y) % 1 < size * rng.uniform(1.5, 3.0)) & ((cy - y) % 1 > 0)
        mask = np.maximum(mask, run * below * 0.8)
    return mask * (0.65 + wash * 0.35)


def leather(size=512, seed=11):
    shape = (size, size)
    mottle = noise(shape, (4, 4), seed)
    fine = noise(shape, (32, 32), seed + 1, 3)
    crease = 1 - np.abs(noise(shape, (6, 3), seed + 2, 4) * 2 - 1)
    creases = _smooth(0.9, 0.98, crease)
    worn = _smooth(0.6, 0.75, noise(shape, (3, 3), seed + 3))
    colour = _mix(hexcolour("#3A2B22"), hexcolour("#634C3B"), worn * 0.8 + mottle * 0.25)
    colour = colour * (0.9 + fine[..., None] * 0.15) * (1 - creases[..., None] * 0.3)
    stains = _stains(shape, seed + 4, 2, 0.05)
    colour = _mix(colour, LIMEWASH, stains * 0.92)
    rough = 0.68 + fine * 0.1 - worn * 0.12 + stains * 0.25
    return {"colour": colour, "rough": rough, "metal": np.zeros(shape),
            "height": fine * 0.25 - creases * 0.4 + stains * 0.3}


def wool(size=512, seed=21, base=INDIGO):
    """Knitted rib: rows of small V stitches, fuzz and a few limewash splashes."""
    shape = (size, size)
    y, x = np.mgrid[0:size, 0:size] / size
    columns, rows = 48, 64
    u = (x * columns) % 1
    v = (y * rows + np.abs(u - 0.5) * 1.2) % 1
    stitch = np.sin(np.pi * u) * (0.55 + 0.45 * np.sin(np.pi * v))
    fuzz = noise(shape, (64, 64), seed, 2)
    tone = noise(shape, (5, 5), seed + 1)
    colour = np.asarray(base) * (0.55 + stitch[..., None] * 0.5 + fuzz[..., None] * 0.15)
    colour = colour * (0.85 + tone[..., None] * 0.3)
    stains = _stains(shape, seed + 2, 1, 0.06)
    colour = _mix(colour, np.asarray(LIMEWASH) * 0.95, stains * 0.85)
    return {"colour": colour, "rough": np.full(shape, 0.96), "metal": np.zeros(shape),
            "height": stitch + fuzz * 0.3 + stains * 0.3}


def cuff_band(width=512, height=128):
    """Cross stitch embroidery: a red band with a white stepped diamond row and white borders.
    One picture is two repeats of the motif across, the band's full width down."""
    stitches_x, stitches_y = 64, 16
    y, x = np.mgrid[0:height, 0:width]
    i, j = x * stitches_x // width, y * stitches_y // height
    fu, fv = (x * stitches_x / width) % 1, (y * stitches_y / height) % 1
    period = 16
    di, dj = np.abs(i % period - period // 2 + 0.5) - 0.5, np.abs(j - stitches_y // 2 + 0.5) - 0.5
    diamond = (di + dj).astype(int)
    white = (diamond == 5) | (diamond == 1) | (j == 1) | (j == stitches_y - 2)
    cross = np.maximum(1 - np.abs(fu - fv) * 3, 1 - np.abs(fu + fv - 1) * 3)
    thread = np.clip(cross, 0, 1)
    base = _mix(FOLK_RED, LIMEWASH, white.astype(float))
    cloth = np.asarray(FOLK_RED) * 0.55
    colour = _mix(cloth, base, 0.35 + thread * 0.65)
    colour *= 0.9 + noise((height, width), (4, 16), 31, 2)[..., None] * 0.2
    return {"colour": colour, "rough": np.full((height, width), 0.9), "metal": np.zeros((height, width)),
            "height": thread}


def wood(size=512, seed=41, light="#6A4429", dark="#33200F", grip=0.0):
    """Walnut-like grain along u; grip darkens it (hand oil) and adds a fine checkering."""
    shape = (size, size)
    y, x = np.mgrid[0:size, 0:size] / size
    warp = noise(shape, (2, 6), seed, 3)
    rings = np.sin((y * 18 + warp * 6) * 2 * np.pi) * 0.5 + 0.5
    streak = noise(shape, (64, 2), seed + 1, 3)
    pores = noise(shape, (128, 16), seed + 2, 2)
    grain = rings * 0.55 + streak * 0.45
    colour = _mix(hexcolour(light), hexcolour(dark), grain * 0.9 + pores * 0.2)
    rough = 0.72 + pores * 0.12
    height = grain * 0.5 + pores * 0.3
    if grip:
        check = np.abs(np.sin((x + y) * 160 * np.pi)) * np.abs(np.sin((x - y) * 160 * np.pi))
        colour = colour * (1 - grip * 0.45) * (0.8 + check[..., None] * 0.25)
        rough = rough - grip * 0.1
        height = height + check * 0.8
    return {"colour": colour, "rough": rough, "metal": np.zeros(shape), "height": height}


def metal(size=256, seed=51, tone="#1D2433", rough=0.45, worn=0.0):
    """Iron or brass: brushed streaks; worn mixes in bright scratched steel."""
    shape = (size, size)
    brushed = noise(shape, (64, 2), seed, 3)
    patches = noise(shape, (4, 4), seed + 1)
    colour = hexcolour(tone) * (0.85 + brushed[..., None] * 0.3)
    wear = _smooth(0.55, 0.8, patches) * worn
    colour = _mix(colour, hexcolour("#8E8C86"), wear)
    return {"colour": colour, "rough": rough + brushed * 0.1 - wear * 0.1, "metal": np.ones(shape),
            "height": brushed * 0.2}


def engraving(width, height, seed, draw):
    """Bright cut lines on dark blued iron. draw(u, v) gives 0..1 line strength."""
    v, u = np.mgrid[0:height, 0:width]
    u, v = (u + 0.5) / width, 1 - (v + 0.5) / height
    lines = np.clip(draw(u, v), 0, 1)
    base = metal(1, seed)["colour"][0, 0]
    shade = noise((height, width), (8, 8), seed, 3)
    colour = _mix(np.asarray(base) * (0.8 + shade[..., None] * 0.35), hexcolour("#C9C5B8"), lines * 0.85)
    return {"colour": colour, "rough": 0.42 - lines * 0.1, "metal": np.ones((height, width)),
            "height": -lines}


def line(distance, width):
    return _smooth(width, width * 0.4, np.abs(distance))


def sun_rosette(u, v, aspect):
    """An engraved sun: ring, six round petals made of circle arcs, rays and a scroll border."""
    x, y = (u - 0.5) * aspect, v - 0.5
    r, a = np.hypot(x, y), np.arctan2(y, x)
    result = line(r - 0.3, 0.012) + line(r - 0.06, 0.01)
    for k in range(6):
        c = 2 * np.pi * k / 6
        px, py = np.cos(c) * 0.13, np.sin(c) * 0.13
        result += line(np.hypot(x - px, y - py) - 0.13, 0.01) * (r < 0.29)
    rays = np.abs(np.sin(a * 12)) > 0.985
    result += rays * (r > 0.33) * (r < 0.42)
    border = np.minimum(np.minimum(u, 1 - u) * aspect, np.minimum(v, 1 - v))
    result += line(border - 0.05, 0.008) + line(border - 0.075, 0.006) * (np.sin(u * 80) > 0)
    return result


def axe_carving(u, v):
    """The valaska head: stepped zigzag across the neck, teeth along the top, dots on the blade."""
    zig = np.abs((u * 9) % 2 - 1)
    stepped = np.floor(zig * 4) / 4
    band = (v > 0.42) & (v < 0.62)
    lines = line(v - (0.45 + stepped * 0.14), 0.012) * band * (u < 0.55)
    lines += (line(v - 0.42, 0.008) + line(v - 0.62, 0.008)) * (u < 0.55)
    teeth = np.abs((u * 14) % 1 - 0.5) * 2
    lines += line(v - (0.82 - teeth * 0.08), 0.01) * (u < 0.5)
    for k in range(5):
        cx, cy = 0.62 + 0.07 * k, 0.5 + 0.12 * np.sin(k * 1.3)
        lines += line(np.hypot((u - cx) * 1.6, v - cy) - 0.025, 0.012)
    return lines


def bristles(size=256, seed=61):
    """Hog bristle stained with limewash, whiter towards the tip (v = 1)."""
    shape = (size, size)
    strands = noise(shape, (2, 96), seed, 2)
    clumps = noise(shape, (6, 12), seed + 1)
    y = np.linspace(1, 0, size)[:, None] * np.ones(shape)
    white = _smooth(0.0, 0.35, y + clumps * 0.4 - 0.2)
    colour = _mix(hexcolour("#4A3B2C") * (0.7 + strands[..., None] * 0.6), LIMEWASH, white * 0.95)
    return {"colour": colour, "rough": 0.9 + strands * 0.08, "metal": np.zeros(shape),
            "height": strands}


def plain(colour, rough, metal=0.0, size=64, seed=71, variation=0.08):
    shape = (size, size)
    tone = noise(shape, (4, 4), seed, 3)
    picture = np.asarray(colour) * (1 - variation + tone[..., None] * variation * 2)
    return {"colour": picture, "rough": np.full(shape, rough), "metal": np.full(shape, metal),
            "height": tone * 0.2}


def splashed(picture, seed, count=3, size=0.06):
    """The same picture with limewash splashes on it."""
    shape = picture["rough"].shape
    stains = _stains(shape, seed, count, size)
    return {"colour": _mix(picture["colour"], LIMEWASH, stains * 0.9),
            "rough": picture["rough"] * (1 - stains) + 0.95 * stains,
            "metal": picture["metal"] * (1 - stains), "height": picture["height"] + stains * 0.4}
