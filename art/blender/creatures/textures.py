"""Generated textures as numpy arrays in sRGB (rows top to bottom), all tileable.

Atlases keep each creature at three materials: the straw atlas has pale straw, weathered
straw and rope side by side; the cloth atlas indigo, folk red and linen; the fur texture is
a colour ramp in v (belly at the bottom, frost at the top) with streaks along u.
"""

import numpy as np

STRAW_PALE = 0.375
STRAW_DARK = 0.75
CLOTH_RED = 1.0 / 3.0
CLOTH_LINEN = 2.0 / 3.0


def colour(hex_code):
    value = int(hex_code.lstrip("#"), 16)
    return np.array([(value >> 16) / 255.0, (value >> 8 & 255) / 255.0, (value & 255) / 255.0])


def noise(rng, height, width, cells_y, cells_x):
    """Smooth value noise in 0..1 that tiles in both directions."""
    grid = rng.random((cells_y, cells_x))
    y = np.arange(height) * cells_y / height
    x = np.arange(width) * cells_x / width
    y0 = np.floor(y).astype(int)
    x0 = np.floor(x).astype(int)
    fy = y - y0
    fx = x - x0
    fy = (fy * fy * (3 - 2 * fy))[:, None]
    fx = (fx * fx * (3 - 2 * fx))[None, :]
    y1 = (y0 + 1) % cells_y
    x1 = (x0 + 1) % cells_x
    top = grid[y0][:, x0] * (1 - fx) + grid[y0][:, x1] * fx
    bottom = grid[y1][:, x0] * (1 - fx) + grid[y1][:, x1] * fx
    return top * (1 - fy) + bottom * fy


def fbm(rng, height, width, cells_y, cells_x, octaves=4):
    total = np.zeros((height, width))
    weight = 0.0
    for octave in range(octaves):
        scale = 2 ** octave
        total += noise(rng, height, width, cells_y * scale, cells_x * scale) / scale
        weight += 1.0 / scale
    return total / weight


def mix(a, b, t):
    t = np.clip(t, 0.0, 1.0)[..., None]
    return a * (1 - t) + b * t


def normal_map(height_field, strength):
    """Tangent space normal map (OpenGL, +v up) from a height field."""
    dx = (np.roll(height_field, -1, axis=1) - np.roll(height_field, 1, axis=1)) * strength
    dy = (np.roll(height_field, 1, axis=0) - np.roll(height_field, -1, axis=0)) * strength
    normal = np.stack([-dx, -dy, np.ones_like(height_field)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return rgba(normal * 0.5 + 0.5)


def rgba(rgb):
    return np.concatenate([np.clip(rgb, 0.0, 1.0), np.ones(rgb.shape[:2] + (1,))], axis=-1)


def _strands(rng, width, sizes=(2, 6)):
    """Strand edges across the texture: (start of each strand in pixels, its width), and the
    number of strands. Widths are whole pixels so the pattern tiles."""
    starts = []
    widths = []
    x = 0
    while x < width:
        size = int(rng.integers(*sizes))
        size = min(size, width - x)
        starts.append(x)
        widths.append(size)
        x += size
    return np.array(starts, dtype=float), np.array(widths, dtype=float), len(starts)


def _combed(rng, height, width, starts, widths):
    """Strands that wander a little sideways down the bundle instead of standing in columns:
    (strand index, profile) per pixel. The sideways drift is continuous, so a stalk running
    at a slant keeps a smooth edge up close instead of stepping a pixel at a time (a zig-zag
    once the camera is at point blank)."""
    drift = (noise(rng, height, width, 4, 6) - 0.5) * 5.0 + (noise(rng, height, width, 16, 48) - 0.5) * 2.0
    position = (np.arange(width)[None, :] + 0.5 + drift) % width
    index = np.clip(np.searchsorted(starts, position, side="right") - 1, 0, len(starts) - 1)
    within = (position - starts[index]) / widths[index]
    return index, np.sin(np.clip(within, 0.0, 1.0) * np.pi)


def straw(seed):
    """1024 x 1024 straw and rope atlas: (albedo, normal). Fine stalks a few millimetres wide
    that wander down the bundle, each made of long pieces whose ends narrow to a point where
    the next stalk shows (so the bundle reads as layered stalks, not as a woven mat or a wall
    of bamboo), with faint nodes, a few grey-green and dark stalks and darker valleys between
    clumps."""
    rng = np.random.default_rng(seed)
    height, width = 1024, 1024
    starts, widths, count = _strands(rng, width, (2, 6))
    index, profile = _combed(rng, height, width, starts, widths)
    rows = np.arange(height)[:, None]
    piece_length = rng.integers(320, 900, count)[index]
    phase = rng.integers(0, 4096, count)[index]
    piece = (rows + phase) // piece_length
    within = ((rows + phase) % piece_length) / piece_length
    taper = np.clip(np.minimum(within, 1.0 - within) * 9.0, 0.0, 1.0)
    stalk = np.clip(1.0 - (1.0 - profile) / np.maximum(taper, 0.05), 0.0, 1.0)
    tone = (np.sin(index * 12.9898 + piece * 78.233) * 43758.5453) % 1.0
    node_gap = rng.integers(160, 330, count)[index]
    node = (((rows + phase * 3) % node_gap) < 2) * 0.1 * stalk
    clump = noise(rng, height, width, 3, 26)
    along = noise(rng, height, width, 30, 64)
    shade = (0.34 + 0.66 * stalk ** 0.7) * (0.72 + 0.4 * clump) * (0.9 + 0.2 * along) * (1.0 - node)
    kind = rng.random(count)[index]
    pale = mix(colour("#9C7636"), colour("#EBD296"), tone * 0.8 + 0.2 * along)
    pale = np.where((kind < 0.06)[..., None], mix(colour("#7D774D"), colour("#A39C68"), tone), pale)
    pale = np.where(((kind >= 0.06) & (kind < 0.17))[..., None], mix(colour("#5E4426"), colour("#806036"), tone), pale)
    weathered = mix(colour("#5F533F"), colour("#A1855A"), tone * 0.8 + 0.3 * along)
    u = (np.arange(width) / width)[None, :].repeat(height, axis=0)
    rgb = np.where((u < STRAW_PALE)[..., None], pale, weathered) * shade[..., None]
    twist = ((np.arange(width)[None, :] * 2.0 + rows * 1.0) / 48.0) % 1.0
    ply = np.sin(twist * np.pi) ** 0.6
    fibre = 0.85 + 0.15 * noise(rng, height, width, 256, 128)
    rope = mix(colour("#2C231B"), colour("#7A6650"), ply * fibre)
    is_rope = (u >= STRAW_DARK)[..., None]
    rgb = np.where(is_rope, rope, rgb)
    bump = np.where(is_rope[..., 0], ply, stalk * 0.8 + clump * 0.5 - node)
    return rgba(rgb), normal_map(bump, 2.5)


def cloth(seed):
    """512 x 512 cloth atlas: indigo, folk red and linen bands across u. (albedo, normal)"""
    rng = np.random.default_rng(seed)
    size = 512
    y, x = np.mgrid[0:size, 0:size]
    over = ((x // 4 + y // 4) % 2).astype(float)
    thread = np.where(over > 0, np.sin((x % 4 + 0.5) / 4 * np.pi), np.sin((y % 4 + 0.5) / 4 * np.pi))
    weave = 0.78 + 0.22 * thread
    stain = fbm(rng, size, size, 4, 4)
    fade = fbm(rng, size, size, 6, 6)
    u = x / size
    indigo = mix(colour("#1D274D"), colour("#4C5A86"), fade * 1.3 - 0.2)
    red = mix(colour("#6E161C"), colour("#C0333A"), fade * 1.2)
    linen = mix(colour("#8F8470"), colour("#CFC6B0"), fade * 1.2)
    rgb = np.where((u < CLOTH_RED)[..., None], indigo, np.where((u < CLOTH_LINEN)[..., None], red, linen))
    grime = np.clip((stain - 0.45) * 2.2, 0.0, 0.6)
    rgb = rgb * weave[..., None] * (1.0 - grime[..., None] * 0.7)
    return rgba(rgb), normal_map(thread * 0.6 + stain * 0.4, 1.5)


def fur(seed):
    """512 x 512 fur ramp: v = 0 belly, 0.85 the back, 1.0 frost; streaks run along u."""
    rng = np.random.default_rng(seed)
    size = 512
    v = (1.0 - np.arange(size) / (size - 1))[:, None].repeat(size, axis=1)
    keys = [(0.0, "#A39882"), (0.22, "#857A68"), (0.45, "#5F554A"), (0.66, "#3A332C"),
            (0.84, "#1C1916"), (0.9, "#1A1715")]
    rgb = np.zeros((size, size, 3))
    for (v0, c0), (v1, c1) in zip(keys, keys[1:]):
        band = ((v >= v0) & (v <= v1))[..., None]
        rgb = np.where(band, mix(colour(c0), colour(c1), (v - v0) / (v1 - v0)), rgb)
    streak = noise(rng, size, size, 170, 6) * 0.7 + noise(rng, size, size, 60, 3) * 0.3
    guard = (noise(rng, size, size, 256, 40) > 0.78) * 0.25
    rgb = rgb * (0.7 + 0.5 * streak + guard)[..., None]
    frost_cover = np.clip((v - 0.9) / 0.06, 0.0, 1.0) * (0.55 + 0.45 * noise(rng, size, size, 128, 24))
    frost = mix(colour("#8FA3BF"), colour("#DCE6F2"), streak)
    rgb = mix(rgb, frost, frost_cover)
    return rgba(rgb), normal_map(streak, 3.0)


def mouth(seed):
    """256 x 128: u < 0.25 nose leather and claws, 0.25..0.5 gums and mouth, > 0.5 teeth."""
    rng = np.random.default_rng(seed)
    height, width = 128, 256
    u = (np.arange(width) / width)[None, :].repeat(height, axis=0)
    v = (1.0 - np.arange(height) / height)[:, None].repeat(width, axis=1)
    grain = noise(rng, height, width, 32, 64)
    leather = mix(colour("#0D0B0A"), colour("#2A2420"), grain)
    gums = mix(colour("#2A0E0E"), colour("#6A2A28"), grain * 0.6 + v * 0.4)
    teeth = mix(colour("#6E6352"), colour("#DCD3BE"), v * 0.8 + grain * 0.3)
    rgb = np.where((u < 0.25)[..., None], leather, np.where((u < 0.5)[..., None], gums, teeth))
    return rgba(rgb)
