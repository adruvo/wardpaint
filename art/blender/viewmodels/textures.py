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


# Where the hand picture lies on the hand (hand frame metres): x from HAND_X[0] over
# HAND_X[1], y from HAND_Y[0] over HAND_Y[1]. The left half of the picture is the back of
# the hand, the right half the palm.
HAND_X = (-0.1, 0.16)
HAND_Y = (-0.14, 0.34)


def hand(fingers, thumb, size=1024, seed=11):
    """The skin of the hand, painted in the hand's own frame so the detail sits where it
    belongs: tendons fanning from the wrist to the knuckles, wrinkles over every finger
    joint, faint veins, palm creases, soft mottling and a few dried limewash specks.
    fingers: name -> (x, knuckle y, segment lengths, radius); thumb: (base, way, lengths)."""
    height_px, width_px = size, size * 2
    v, u = np.mgrid[0:height_px, 0:width_px]
    u = (u + 0.5) / width_px
    v = 1 - (v + 0.5) / height_px
    palm = u >= 0.5
    x = HAND_X[0] + ((u * 2) % 1) * HAND_X[1]
    y = HAND_Y[0] + v * HAND_Y[1]
    shape = (height_px, width_px)
    mottle = noise(shape, (8, 16), seed)
    blotch = _smooth(0.6, 0.9, noise(shape, (10, 20), seed + 1, 3))
    pores = noise(shape, (192, 384), seed + 2, 1)
    ridge = np.zeros(shape)
    crease = np.zeros(shape)
    vein = np.zeros(shape)
    for index, (fx, fy, lengths, radius) in enumerate(fingers.values()):
        # A tendon from the middle of the wrist to the knuckle, on the back only.
        t = np.clip((y - 0.0) / max(fy - 0.004, 1e-3), 0, 1)
        path = fx * (0.35 + 0.65 * t)
        ridge += line(x - path, 0.0024) * _smooth(-0.01, 0.015, y) * _smooth(fy - 0.004, fy - 0.022, y) * 0.5
        # Wrinkles: arcs over the knuckle, short lines over the two finger joints.
        joints = (fy, fy + lengths[0], fy + lengths[0] + lengths[1])
        for joint, (jy, count, spread) in enumerate(zip(joints, (3, 4, 3), (0.0022, 0.0016, 0.0013))):
            across = np.abs(x - fx) < radius * (1.1 if joint else 1.3)
            bend = (x - fx) ** 2 * (26 if joint else 18)
            for k in range(count):
                offset = (k - (count - 1) / 2) * spread
                crease += line(y - jy - offset + bend, 0.00045) * across * (0.8 - 0.15 * abs(k - (count - 1) / 2))
        # Palm side: a fold at the root of the finger and across both finger joints.
        for jy in (fy - 0.012, joints[1], joints[2]):
            crease += line(y - jy, 0.0008) * (np.abs(x - fx) < radius * 1.1) * palm * 1.2
    base, way, lengths = thumb
    flush = np.zeros(shape)
    for fx, fy, lengths_f, radius in fingers.values():
        near = np.abs(x - fx) < radius * 1.3
        flush += np.exp(-((y - fy) / 0.012) ** 2) * near * 0.8
        flush += _smooth(fy + sum(lengths_f) - 0.03, fy + sum(lengths_f), y) * near
    for along in (lengths[0], lengths[0] + lengths[1]):
        jx, jy = base[0] + way[0] * along, base[1] + way[1] * along
        across = line((x - jx) * way[0] + (y - jy) * way[1], 0.0006)
        crease += across * _smooth(0.009, 0.005, np.hypot(x - jx, y - jy)) * 0.6
    # Veins: two soft branching lines over the back of the hand.
    for start, end in (((-0.005, -0.03), (-0.02, 0.07)), ((0.012, -0.03), (0.022, 0.065))):
        t = np.clip((y - start[1]) / (end[1] - start[1]), 0, 1)
        path = start[0] + (end[0] - start[0]) * t + 0.004 * np.sin(t * 7 + start[0] * 100)
        vein += line(x - path, 0.0016) * _smooth(start[1], start[1] + 0.02, y) * _smooth(end[1], end[1] - 0.02, y)
    # Palm lines: the life line round the thumb root and two across the palm.
    life = line(np.hypot((x + 0.032) * 1.1, (y - 0.0) * 0.8) - 0.042, 0.0009) * (x > -0.03) * (y > 0.0) * (y < 0.06)
    head = line(y - 0.055 - (x + 0.03) * 0.25, 0.0008) * (x > -0.03) * (x < 0.03)
    heart = line(y - 0.072 + (x - 0.0) ** 2 * 6, 0.0008) * (x > -0.02) * (x < 0.035)
    crease += (life + head + heart) * palm
    ridge *= ~palm
    vein *= ~palm
    # A shepherd's hands out in the cold: the back weathered a warm tan, the palm paler and
    # pinker, knuckles and finger ends flushed red with the frost, never the flat beige of
    # clay. Blood shows under the thin skin over the joints; the veins read blue-grey.
    back = _mix(hexcolour("#C48A69"), hexcolour("#D39C7B"), mottle)
    inner = _mix(hexcolour("#D9A188"), hexcolour("#E3B097"), mottle)
    colour = np.where(palm[..., None], inner, back)
    colour = _mix(colour, hexcolour("#B8604E"), blotch * 0.3)
    colour = _mix(colour, hexcolour("#B5604F"), np.clip(flush, 0, 1) * 0.45)
    colour = _mix(colour, hexcolour("#8C8AA6"), vein * 0.22)
    colour = colour * (0.97 + pores[..., None] * 0.05) * (1 - np.clip(crease, 0, 1)[..., None] * 0.22)
    colour = colour * (1 + ridge[..., None] * 0.06)
    specks = _smooth(0.86, 0.92, noise(shape, (40, 80), seed + 4, 2)) * _smooth(0.62, 0.72, noise(shape, (4, 8), seed + 5))
    colour = _mix(colour, LIMEWASH, specks * 0.75)
    rough = 0.52 + pores * 0.1 + np.clip(crease, 0, 1) * 0.12 + specks * 0.3
    height = pores * 0.12 - np.clip(crease, 0, 1) * 0.9 + ridge * 1.2 + vein * 0.3 + specks * 0.25
    return {"colour": colour, "rough": rough, "metal": np.zeros(shape), "height": height}


def blueprint(size=512, seed=21):
    """Blueprint-dyed linen (modrotlac): indigo cloth with a resist-printed pattern of small
    pale rosettes in a half-drop grid, dotted vines between them, a fine plain weave and a
    few limewash splashes."""
    shape = (size, size)
    y, x = np.mgrid[0:size, 0:size] / size
    repeat = 4
    cy = (y * repeat) % 1
    hx = (x * repeat + (np.floor(y * repeat) % 2) * 0.5) % 1
    dx, dy = hx - 0.5, cy - 0.5
    r, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    petals = (r < 0.15 + 0.07 * np.cos(6 * a)) * (r > 0.045)
    centre = r < 0.028
    vine = (np.abs(np.sin(hx * np.pi * 2) * 0.12 - dy) < 0.018) * (r > 0.26)
    dots = (np.hypot((hx * 6) % 1 - 0.5, (cy * 6) % 1 - 0.5) < 0.13) * (r > 0.32)
    pattern = np.clip(petals * 1.0 + centre + vine * 0.8 + dots * 0.7, 0, 1)
    ragged = noise(shape, (64, 64), seed, 2)
    pattern = pattern * _smooth(0.25, 0.45, ragged + 0.2)
    weave = (np.sin(x * size * np.pi * 0.5) * np.sin(y * size * np.pi * 0.5)) * 0.5 + 0.5
    tone = noise(shape, (6, 6), seed + 1)
    cloth = _mix(hexcolour("#1C2650"), hexcolour("#2E3F7A"), tone * 0.8 + weave * 0.2)
    colour = _mix(cloth, hexcolour("#B9C6E0"), pattern * 0.85)
    stains = _stains(shape, seed + 2, 1, 0.05)
    colour = _mix(colour, np.asarray(LIMEWASH) * 0.95, stains * 0.8)
    return {"colour": colour, "rough": np.full(shape, 0.92), "metal": np.zeros(shape),
            "height": weave * 0.4 + pattern * 0.2 + stains * 0.3}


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
    """Walnut: grain running along v (the length of a turned, lofted or boxed piece), dark
    figure lines and open pores; grip darkens it (hand oil) and adds a fine checkering."""
    shape = (size, size)
    y, x = np.mgrid[0:size, 0:size] / size
    warp = noise(shape, (6, 2), seed, 3)
    rings = np.sin((x * 9 + warp * 3) * 2 * np.pi) * 0.5 + 0.5
    figure = _smooth(0.7, 0.95, np.sin((x * 23 + warp * 5) * 2 * np.pi) * 0.5 + 0.5)
    streak = noise(shape, (2, 64), seed + 1, 3)
    pores = noise(shape, (16, 160), seed + 2, 2)
    grain = rings * 0.5 + streak * 0.35 + figure * 0.35
    colour = _mix(hexcolour(light), hexcolour(dark), np.clip(grain * 0.85 + pores * 0.15, 0, 1))
    rough = 0.5 + pores * 0.15 + figure * 0.05
    height = grain * 0.4 + pores * 0.35
    if grip:
        check = np.abs(np.sin((x + y) * 160 * np.pi)) * np.abs(np.sin((x - y) * 160 * np.pi))
        colour = colour * (1 - grip * 0.35) * (0.8 + check[..., None] * 0.25)
        rough = rough + grip * 0.1
        height = height + check * 0.8
    return {"colour": colour, "rough": rough, "metal": np.zeros(shape), "height": height}


def metal(size=256, seed=51, tone="#1D2433", rough=0.45, worn=0.0, level=1.0):
    """Iron or brass: brushed streaks along v; worn mixes in bright scratched steel; level is
    how metallic it is (blued steel is partly a dark lacquer)."""
    shape = (size, size)
    brushed = noise(shape, (2, 64), seed, 3)
    patches = noise(shape, (4, 4), seed + 1)
    colour = hexcolour(tone) * (0.85 + brushed[..., None] * 0.3)
    wear = _smooth(0.55, 0.8, patches) * worn
    colour = _mix(colour, hexcolour("#9C9A92"), wear)
    return {"colour": colour, "rough": rough + brushed * 0.1 - wear * 0.1,
            "metal": np.full(shape, level) + wear * (1 - level), "height": brushed * 0.2}


def case_hardened(size=256, seed=81):
    """Colour case hardened steel of an old action: grey steel clouded with straw, blue and
    plum patches, polished so it catches the light."""
    shape = (size, size)
    straw, blue, plum = (noise(shape, (5, 5), seed + k, 4) for k in range(3))
    colour = hexcolour("#8C8A86") * np.ones(shape + (3,))
    colour = _mix(colour, hexcolour("#A88A5A"), _smooth(0.55, 0.75, straw) * 0.7)
    colour = _mix(colour, hexcolour("#4E6488"), _smooth(0.55, 0.75, blue) * 0.75)
    colour = _mix(colour, hexcolour("#6A4E72"), _smooth(0.6, 0.8, plum) * 0.6)
    fine = noise(shape, (48, 48), seed + 4, 2)
    colour = colour * (0.9 + fine[..., None] * 0.15)
    return {"colour": colour, "rough": 0.28 + fine * 0.12, "metal": np.full(shape, 0.85),
            "height": fine * 0.15}


def engraving(width, height, seed, draw, steel=case_hardened, ink="#E4DDCC", grime=-0.08):
    """Cut lines on steel (case hardened unless another maker is given). draw(u, v) gives 0..1
    line strength. ink is the colour of the cuts (bright on steel; dark on brass, where the
    cuts hold old oil and soot) and grime how much rougher the cuts are than the metal."""
    v, u = np.mgrid[0:height, 0:width]
    u, v = (u + 0.5) / width, 1 - (v + 0.5) / height
    lines = np.clip(draw(u, v), 0, 1)
    base = steel(max(width, height), seed)
    colour = base["colour"][:height, :width] * 0.8
    colour = _mix(colour, hexcolour(ink), lines * 0.9)
    cut = _smooth(0.0, 0.6, lines)
    return {"colour": colour, "rough": base["rough"][:height, :width] + lines * grime,
            "metal": base["metal"][:height, :width] * (1 - lines * max(grime, 0.0)), "height": -cut}


def outline_distance(u, v, outline, aspect):
    """Distance (in v units) from every texel to a closed outline given in 0..1 texture
    coordinates, negative inside."""
    points = np.asarray(outline, dtype=float)
    best = np.full(u.shape, np.inf)
    inside = np.zeros(u.shape, dtype=bool)
    x, y = u * aspect, v
    for (ax, ay), (bx, by) in zip(points, np.roll(points, -1, axis=0)):
        ax, bx = ax * aspect, bx * aspect
        ex, ey = bx - ax, by - ay
        t = np.clip(((x - ax) * ex + (y - ay) * ey) / max(ex * ex + ey * ey, 1e-12), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - ex * t, y - ay - ey * t))
        crosses = ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / np.where(by - ay == 0, 1e-12, by - ay) + ax)
        inside ^= crosses
    return np.where(inside, -best, best)


def scrolls(u, v, aspect, seed):
    """Acanthus scroll engraving: curling spirals with leaf flicks scattered over the field."""
    rng = np.random.default_rng(seed)
    x, y = u * aspect, v
    result = np.zeros(u.shape)
    for _ in range(9):
        cx, cy = rng.uniform(0, aspect), rng.uniform(0.1, 0.9)
        size = rng.uniform(0.06, 0.11)
        turn = rng.choice((-1.0, 1.0))
        dx, dy = x - cx, y - cy
        r, a = np.hypot(dx, dy) / size, np.arctan2(dy, dx) * turn
        spiral = np.abs(((r - (a + np.pi) / (2 * np.pi) * 0.35) % 0.35) - 0.175) < 0.03
        result += spiral * (r < 1.0) * (r > 0.08)
        flick = line(np.hypot(dx - size * 1.1, dy) / size - 0.35, 0.05) * (dy > 0)
        result += flick
    return result


def inlay(width, height, seed, draw):
    """Bone set into dark oiled walnut: draw(u, v) gives 0..1 where the bone lies. The bone is
    a little yellowed and sits a hair proud of the wood."""
    v, u = np.mgrid[0:height, 0:width]
    u, v = (u + 0.5) / width, 1 - (v + 0.5) / height
    shape = (height, width)
    bone = np.clip(draw(u, v), 0, 1)
    walnut = wood(max(width, height), seed, "#5A3820", "#2A180B")["colour"][:height, :width]
    tone = noise(shape, (6, 6), seed + 1, 3)
    ivory = _mix(hexcolour("#E6DCC2"), hexcolour("#BFAE88"), tone)
    colour = _mix(walnut * 0.85, ivory, bone)
    return {"colour": colour, "rough": 0.55 - bone * 0.2, "metal": np.zeros(shape),
            "height": bone * 0.8 + tone * 0.1}


def tulip_band(u, v, aspect):
    """A Slovak folk inlay: a six-petal rosette in the middle, a tulip on a curling stem to
    either side and a dot border, filled shapes for bone."""
    x, y = (u - 0.5) * aspect, v - 0.5
    r, a = np.hypot(x, y), np.arctan2(y, x)
    petals = r < 0.2 + 0.17 * np.abs(np.cos(3 * a))
    result = petals * (r > 0.07) * 1.0 + (r < 0.045)
    for side in (-1, 1):
        sx = x * side
        stem = line(y - 0.12 * np.sin((sx - 0.4) * 5), 0.03) * (sx > 0.38) * (sx < aspect / 2 - 0.42)
        cx = aspect / 2 - 0.32
        tulip = (np.hypot((sx - cx) * 1.3, y) < 0.2) * (y < 0.08 + 0.08 * np.abs(np.cos((sx - cx) * 16)))
        cup = (np.hypot(sx - cx, y + 0.02) < 0.06)
        leaf = np.hypot((sx - 0.62) * 0.7, (y - 0.17) * 1.8) < 0.1
        leaf2 = np.hypot((sx - 0.8) * 0.7, (y + 0.17) * 1.8) < 0.1
        result = result + stem + tulip * (1 - cup) + leaf + leaf2
    border = np.minimum(np.minimum(u, 1 - u) * aspect, np.minimum(v, 1 - v))
    dots = (np.abs(np.sin(u * aspect * 34)) > 0.7) * (np.abs(border - 0.06) < 0.025)
    return np.clip(result, 0, 1) + dots


def line(distance, width):
    return _smooth(width, width * 0.4, np.abs(distance))


def sun_rosette(u, v, aspect, outline):
    """The lock plate: an engraved double border that follows the plate's outline, a
    six-petal sun rosette inside a ring of rays at the hammer end, scrolls over the rest."""
    x, y = (u - 0.62) * aspect, v - 0.55
    r, a = np.hypot(x, y), np.arctan2(y, x)
    rosette = line(r - 0.24, 0.012) + line(r - 0.05, 0.01)
    for k in range(6):
        c = 2 * np.pi * k / 6
        rosette += line(np.hypot(x - np.cos(c) * 0.1, y - np.sin(c) * 0.1) - 0.1, 0.01) * (r < 0.23)
    rays = (np.abs(np.sin(a * 12)) > 0.97) * (r > 0.27) * (r < 0.34)
    edge = outline_distance(u, v, outline, aspect)
    border = line(edge + 0.06, 0.009) + line(edge + 0.095, 0.006) * (np.sin(u * aspect * 90) > -0.2)
    field = (edge < -0.12) * (r > 0.37)
    return rosette + rays + border + scrolls(u, v, aspect, 7) * field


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
