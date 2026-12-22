"""Draws the ornament motifs of content/ornament/motifs.json into one signed distance
field atlas (docs/art-bible.md, "The ornament system"). Our own geometric drawings in the
manner of white lime painting on dark logs; no real house is copied.

Channels: R = signed distance (0.5 on the edge, brighter inside), G = brush order 0 to 1
(the stroke reveal follows it), B = distance from the edge inside the paint (thicker paint
in the middle of strokes). Bands tile horizontally.

Usage: python tools/ornament/build_atlas.py
Needs: pip install numpy pillow scipy
"""

import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
CELL = 256
SCALE = 4
BIG = CELL * SCALE
SPREAD = 24.0


def polar(cx, cy, radius, angle):
    return (cx + radius * math.cos(angle), cy + radius * math.sin(angle))


def petal(draw, center, inner, outer, angle, width):
    cx, cy = center
    points = []
    for step in range(21):
        t = step / 20.0
        radius = inner + (outer - inner) * t
        half = width * math.sin(math.pi * t) ** 0.8
        points.append(polar(cx, cy, radius, angle) if half == 0 else None)
        base = polar(cx, cy, radius, angle)
        normal = angle + math.pi / 2
        points[-1] = (base[0] + half * math.cos(normal), base[1] + half * math.sin(normal))
    for step in range(20, -1, -1):
        t = step / 20.0
        radius = inner + (outer - inner) * t
        half = width * math.sin(math.pi * t) ** 0.8
        base = polar(cx, cy, radius, angle)
        normal = angle - math.pi / 2
        points.append((base[0] + half * math.cos(normal), base[1] + half * math.sin(normal)))
    draw.polygon(points, fill=255)


def ring(draw, center, radius, width):
    cx, cy = center
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), outline=255, width=int(width))


def dot(draw, center, radius):
    cx, cy = center
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=255)


def sun(draw, petals, dots=False):
    c = (BIG / 2, BIG / 2)
    for index in range(petals):
        angle = index / petals * 2 * math.pi - math.pi / 2
        petal(draw, c, BIG * 0.1, BIG * 0.36, angle, BIG * (0.21 / petals) * 2.2)
        ray = angle + math.pi / petals
        draw.line([polar(*c, BIG * 0.3, ray), polar(*c, BIG * 0.46, ray)], fill=255, width=int(BIG * 0.022))
        if dots:
            dot(draw, polar(*c, BIG * 0.43, angle), BIG * 0.028)
    ring(draw, c, BIG * 0.08, BIG * 0.03)
    dot(draw, c, BIG * 0.035)
    ring(draw, c, BIG * 0.475, BIG * 0.018)


def knot(draw):
    c = BIG / 2
    width = BIG * 0.07
    for horizontal in (True, False):
        for offset in (-0.12, 0.12):
            o = BIG * offset
            if horizontal:
                draw.rounded_rectangle((BIG * 0.1, c + o - width / 2, BIG * 0.9, c + o + width / 2), radius=width / 2, fill=255)
            else:
                draw.rounded_rectangle((c + o - width / 2, BIG * 0.1, c + o + width / 2, BIG * 0.9), radius=width / 2, fill=255)
    for corner in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        x = c + corner[0] * BIG * 0.36
        y = c + corner[1] * BIG * 0.36
        ring(draw, (x, y), BIG * 0.08, width * 0.8)
    for gap in ((-0.12, -0.12), (0.12, 0.12)):
        x = c + gap[0] * BIG
        y = c + gap[1] * BIG
        draw.rectangle((x - width * 0.9, y - width * 0.25, x + width * 0.9, y + width * 0.25), fill=0)


def star(draw):
    c = BIG / 2
    for rotation in (0.0, math.pi / 4):
        points = [polar(c, c, BIG * 0.42, rotation + index * math.pi / 2) for index in range(4)]
        draw.polygon(points, outline=255, width=int(BIG * 0.06))
    inner = [polar(c, c, BIG * (0.24 if index % 2 == 0 else 0.11), index * math.pi / 8) for index in range(16)]
    draw.polygon(inner, fill=255)


HEART_ROWS = [(1, 2, 3), (0, 1, 2, 3, 4), (0, 1, 2, 3, 4), (0, 1, 2, 3), (0, 1, 2), (0, 1), (0,)]


def stepped_heart(draw, step, top):
    """A heart of square steps, mirrored about the vertical axis; column 0 is the middle."""
    c = BIG / 2
    for row, columns in enumerate(HEART_ROWS):
        y = top + row * step
        for column in columns:
            for side in (-1, 1):
                x = c + side * column * step
                draw.rectangle((x - step * 0.5, y, x + step * 0.5, y + step), fill=255)


def heart(draw):
    stepped_heart(draw, BIG * 0.1, BIG * 0.15)
    draw.rectangle((BIG / 2 - BIG * 0.05, BIG * 0.15 + BIG * 0.1, BIG / 2 + BIG * 0.05, BIG * 0.15 + BIG * 0.2), fill=0)


def tree(draw):
    c = BIG / 2
    draw.line([(c, BIG * 0.92), (c, BIG * 0.1)], fill=255, width=int(BIG * 0.055))
    for level in range(4):
        y = BIG * (0.78 - level * 0.17)
        reach = BIG * (0.3 - level * 0.05)
        for side in (-1, 1):
            draw.line([(c, y), (c + side * reach, y - BIG * 0.12)], fill=255, width=int(BIG * 0.045))
            x = c + side * reach
            d = BIG * 0.055
            draw.polygon([(x, y - BIG * 0.12 - d), (x + d, y - BIG * 0.12), (x, y - BIG * 0.12 + d), (x - d, y - BIG * 0.12)], fill=255)
    d = BIG * 0.06
    draw.polygon([(c, BIG * 0.05), (c + d, BIG * 0.11), (c, BIG * 0.17), (c - d, BIG * 0.11)], fill=255)


def cross(draw):
    width = int(BIG * 0.075)
    draw.line([(BIG * 0.15, BIG * 0.15), (BIG * 0.85, BIG * 0.85)], fill=255, width=width)
    draw.line([(BIG * 0.85, BIG * 0.15), (BIG * 0.15, BIG * 0.85)], fill=255, width=width)
    for x, y in ((0.5, 0.22), (0.78, 0.5), (0.5, 0.78), (0.22, 0.5)):
        dot(draw, (BIG * x, BIG * y), BIG * 0.045)


def spiral(draw):
    c = BIG / 2
    points = [(c, c)]
    length = BIG * 0.1
    direction = 0
    x, y = c - BIG * 0.05, c - BIG * 0.05
    points = [(x, y)]
    for index in range(9):
        dx, dy = [(1, 0), (0, 1), (-1, 0), (0, -1)][direction % 4]
        x += dx * length
        y += dy * length
        points.append((x, y))
        direction += 1
        if index % 2 == 1:
            length += BIG * 0.1
    draw.line(points, fill=255, width=int(BIG * 0.065), joint="curve")


def rosette_small(draw):
    c = (BIG / 2, BIG / 2)
    for index in range(6):
        angle = index / 6 * 2 * math.pi
        petal(draw, c, BIG * 0.05, BIG * 0.4, angle, BIG * 0.09)
    dot(draw, c, BIG * 0.06)


def diamond(draw):
    c = BIG / 2
    for scale, fill in ((0.42, 255), (0.3, 0), (0.18, 255)):
        d = BIG * scale
        draw.polygon([(c, c - d), (c + d, c), (c, c + d), (c - d, c)], fill=fill)


def teeth(draw):
    for index in range(4):
        x = index * BIG / 4
        draw.polygon([(x, BIG * 0.8), (x + BIG / 8, BIG * 0.25), (x + BIG / 4, BIG * 0.8)], fill=255)
    draw.rectangle((0, BIG * 0.82, BIG, BIG * 0.9), fill=255)


def zigzag(draw, rows=1):
    width = int(BIG * (0.09 if rows == 1 else 0.075))
    for row in range(rows):
        offset = (row - (rows - 1) / 2) * BIG * 0.3
        points = []
        for index in range(9):
            x = index * BIG / 8
            y = BIG / 2 + offset + (BIG * 0.16 if index % 2 else -BIG * 0.16)
            points.append((x, y))
        draw.line(points, fill=255, width=width, joint="curve")


def dots(draw):
    for index in range(4):
        dot(draw, (index * BIG / 4 + BIG / 8, BIG / 2), BIG * 0.085)


def diamond_chain(draw):
    for index in range(3):
        cx = index * BIG / 3 + BIG / 6
        d = BIG / 6.5
        draw.polygon([(cx, BIG / 2 - d), (cx + d, BIG / 2), (cx, BIG / 2 + d), (cx - d, BIG / 2)], outline=255, width=int(BIG * 0.06))
        dot(draw, (cx, BIG / 2), BIG * 0.04)
    draw.line([(0, BIG / 2), (BIG, BIG / 2)], fill=255, width=int(BIG * 0.04))


def border(draw, kind):
    """Edges of a register band: two lines, or two rows of dots."""
    for y in (BIG * 0.06, BIG * 0.94):
        if kind == "line":
            draw.rectangle((0, y - BIG * 0.03, BIG, y + BIG * 0.03), fill=255)
        else:
            for x in (BIG * 0.25, BIG * 0.75):
                dot(draw, (x, y), BIG * 0.05)


def rosette_row(draw):
    c = (BIG / 2, BIG / 2)
    for index in range(6):
        petal(draw, c, BIG * 0.04, BIG * 0.36, index / 6 * 2 * math.pi, BIG * 0.1)
    dot(draw, c, BIG * 0.06)
    border(draw, "dots")


def heart_row(draw):
    stepped_heart(draw, BIG * 0.095, BIG * 0.17)
    border(draw, "line")


def cross_row(draw):
    width = int(BIG * 0.095)
    draw.line([(BIG * 0.2, BIG * 0.2), (BIG * 0.8, BIG * 0.8)], fill=255, width=width)
    draw.line([(BIG * 0.8, BIG * 0.2), (BIG * 0.2, BIG * 0.8)], fill=255, width=width)
    for x in (0.0, 1.0):
        d = BIG * 0.12
        cx = BIG * x
        draw.polygon([(cx, BIG / 2 - d), (cx + d, BIG / 2), (cx, BIG / 2 + d), (cx - d, BIG / 2)], fill=255)
    border(draw, "dots")


def sprig_row(draw):
    c = BIG / 2
    draw.line([(c, BIG * 0.84), (c, BIG * 0.2)], fill=255, width=int(BIG * 0.08))
    for level in range(3):
        y = BIG * (0.7 - level * 0.16)
        reach = BIG * (0.32 - level * 0.06)
        for side in (-1, 1):
            draw.line([(c, y), (c + side * reach, y - BIG * 0.12)], fill=255, width=int(BIG * 0.07))
    dot(draw, (c, BIG * 0.18), BIG * 0.06)
    draw.rectangle((0, BIG * 0.88, BIG, BIG * 0.95), fill=255)


def star_row(draw):
    c = BIG / 2
    inner = [polar(c, c, BIG * (0.4 if index % 2 == 0 else 0.17), index * math.pi / 8) for index in range(16)]
    draw.polygon(inner, fill=255)
    dot(draw, (c, c), BIG * 0.07)
    draw.ellipse((c - BIG * 0.05, c - BIG * 0.05, c + BIG * 0.05, c + BIG * 0.05), fill=0)
    border(draw, "line")


def hook_row(draw):
    """Running hooks: a square spiral that hands its line to the next tile."""
    w = int(BIG * 0.1)
    points = [(0, BIG * 0.78), (BIG * 0.72, BIG * 0.78), (BIG * 0.72, BIG * 0.24), (BIG * 0.28, BIG * 0.24),
              (BIG * 0.28, BIG * 0.58), (BIG * 0.52, BIG * 0.58), (BIG * 0.52, BIG * 0.42)]
    draw.line(points, fill=255, width=w, joint="curve")
    draw.line([(BIG * 0.72, BIG * 0.78), (BIG, BIG * 0.78)], fill=255, width=w)


def comb(draw):
    """A frame band: a solid line with teeth on both sides, read from both edges."""
    draw.rectangle((0, BIG * 0.42, BIG, BIG * 0.58), fill=255)
    for index in range(3):
        x = index * BIG / 3 + BIG / 6
        for direction in (-1, 1):
            tip = BIG / 2 + direction * BIG * 0.42
            base = BIG / 2 + direction * BIG * 0.08
            draw.polygon([(x - BIG * 0.1, base), (x + BIG * 0.1, base), (x, tip)], fill=255)


def rosette_eight(draw):
    c = (BIG / 2, BIG / 2)
    for index in range(8):
        petal(draw, c, BIG * 0.06, BIG * 0.42, index / 8 * 2 * math.pi, BIG * 0.08)
    ring(draw, c, BIG * 0.47, BIG * 0.04)
    dot(draw, c, BIG * 0.07)


def tulip(draw):
    """Stepped tulip on a stem, a common panel motif of painted walls."""
    c = BIG / 2
    draw.line([(c, BIG * 0.94), (c, BIG * 0.4)], fill=255, width=int(BIG * 0.06))
    for side in (-1, 1):
        petal(draw, (c, BIG * 0.68), 0.0, BIG * 0.3, -math.pi / 2 + side * 0.9, BIG * 0.07)
    petal(draw, (c, BIG * 0.42), 0.0, BIG * 0.36, -math.pi / 2, BIG * 0.09)
    for side in (-1, 1):
        petal(draw, (c, BIG * 0.42), 0.0, BIG * 0.32, -math.pi / 2 + side * 0.5, BIG * 0.07)
    dot(draw, (c, BIG * 0.06), BIG * 0.04)


DRAW = {
    "sun": lambda d: sun(d, 8),
    "sun_twelve": lambda d: sun(d, 12),
    "sun_dotted": lambda d: sun(d, 6, dots=True),
    "knot": knot,
    "star": star,
    "heart": heart,
    "tree": tree,
    "cross": cross,
    "spiral": spiral,
    "rosette_small": rosette_small,
    "diamond": diamond,
    "teeth": teeth,
    "zigzag": zigzag,
    "dots": dots,
    "diamond_chain": diamond_chain,
    "double_zigzag": lambda d: zigzag(d, 2),
    "rosette_row": rosette_row,
    "heart_row": heart_row,
    "cross_row": cross_row,
    "sprig_row": sprig_row,
    "star_row": star_row,
    "hook_row": hook_row,
    "comb": comb,
    "rosette_eight": rosette_eight,
    "tulip": tulip,
}


def cell_channels(motif):
    canvas = Image.new("L", (BIG, BIG), 0)
    DRAW[motif["id"]](ImageDraw.Draw(canvas))
    mask = np.asarray(canvas, dtype=np.float64) > 127
    if motif["kind"] == "band":
        wide = np.concatenate([mask, mask, mask], axis=1)
        inside = distance_transform_edt(wide)[:, BIG:2 * BIG]
        outside = distance_transform_edt(~wide)[:, BIG:2 * BIG]
    else:
        inside = distance_transform_edt(mask)
        outside = distance_transform_edt(~mask)
    distance = (inside - outside) / SCALE
    sdf = np.clip(0.5 + distance / (2.0 * SPREAD), 0.0, 1.0)
    axis = (np.arange(BIG) + 0.5) / BIG - 0.5
    x, y = np.meshgrid(axis, axis)
    if motif["kind"] == "band":
        order = x + 0.5
    else:
        order = (np.arctan2(x, -y) / (2 * np.pi)) % 1.0
    thickness = np.clip(inside / SCALE / 12.0, 0.0, 1.0)
    channels = np.stack([sdf, order, thickness], axis=-1)
    small = Image.fromarray((channels * 255).astype(np.uint8)).resize((CELL, CELL), Image.LANCZOS)
    return np.asarray(small)


def main():
    with open(os.path.join(ROOT, "content", "ornament", "motifs.json"), encoding="utf-8") as handle:
        index = json.load(handle)
    grid = index["grid"]
    atlas = np.zeros((grid * CELL, grid * CELL, 3), dtype=np.uint8)
    for motif in index["motifs"]:
        row, column = divmod(motif["cell"], grid)
        atlas[row * CELL:(row + 1) * CELL, column * CELL:(column + 1) * CELL] = cell_channels(motif)
    out = os.path.join(ROOT, "assets", "textures", "ornament")
    os.makedirs(out, exist_ok=True)
    Image.fromarray(atlas).save(os.path.join(out, "ornament_atlas.png"))
    preview = (atlas[..., 0] > 127).astype(np.uint8) * 255
    print("atlas written,", len(index["motifs"]), "motifs; inked share %.3f" % (preview.mean() / 255))


if __name__ == "__main__":
    main()
