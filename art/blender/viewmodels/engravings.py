"""Engraved and inlaid pictures of the pepperbox and the bear rifle, drawn with numpy for
textures.engraving and textures.inlay. Each takes texture coordinates u, v (0..1 over the
carved face's bounds) and returns 0..1 line or bone strength.
"""

import numpy as np

from viewmodels import textures as tx


def tulip(x, y, size, up=0.0):
    """A folk tulip drawn in outline around (0, 0): a round cup below, three pointed petals
    above (the middle one tallest) and two lines parting the petals. up turns it (radians)."""
    c, s = np.cos(-up), np.sin(-up)
    x, y = x * c - y * s, x * s + y * c
    r, a = np.hypot(x, y), np.arctan2(x, y)
    lobes = 0.55 + 0.45 * np.cos(3 * a) ** 2
    upper = np.abs(a) < np.pi / 2
    edge = np.where(upper, size * lobes * (1.15 - 0.25 * np.abs(a)), size * 0.62)
    result = tx.line(r - edge, size * 0.12)
    for side in (-1, 1):
        part = tx.line(a - side * 0.5, 0.09) * (r < edge * 0.75) * (r > size * 0.15)
        result = result + part
    return result


def spiral(x, y, size, turn):
    """A curling tendril: one and a half turns winding in towards (0, 0)."""
    r, a = np.hypot(x, y) / size, np.arctan2(y, x) * turn
    wound = (r - (a + np.pi) / (2 * np.pi) * 0.42) % 0.42
    return tx.line(wound - 0.21, 0.05) * (r < 1.0) * (r > 0.12)


def pepperbox_vine(u, v, aspect, outline):
    """The pepperbox frame: a double border along the frame's outline (the inner one a row of
    punched dots), a wavy vine with curling tendrils and tulips turned alternately up and down,
    and a stippled ground between them."""
    x, y = u * aspect, v
    edge = tx.outline_distance(u, v, outline, aspect)
    inside = edge < -0.09
    border = tx.line(edge + 0.045, 0.016)
    beads = np.hypot((x * 26) % 1 - 0.5, 0) < 0.3
    border = border + tx.line(edge + 0.08, 0.012) * beads
    period = 0.58
    wave = 0.52 + 0.13 * np.sin(x * 2 * np.pi / period)
    lines = tx.line(y - wave, 0.011) * inside
    for k in range(6):
        cx = period * (0.25 + 0.5 * k)
        side = 1 if k % 2 == 0 else -1
        cy = 0.52 + 0.13 * side
        if k % 2 == 0:
            lines = lines + tulip(x - cx - 0.02, y - cy - side * 0.17, 0.12, 0.0 if side > 0 else np.pi) * inside
        else:
            lines = lines + spiral(x - cx - 0.06, y - cy - side * 0.14, 0.15, side) * inside
        leaf = np.hypot((x - cx - 0.15) * 1.0, (y - cy + side * 0.02) * 2.2)
        lines = lines + tx.line(leaf - 0.06, 0.01) * inside
    ground = np.hypot((x * 60) % 1 - 0.5, (y * 60 + np.floor(x * 60) * 0.5) % 1 - 0.5) < 0.2
    stipple = ground * inside * (lines < 0.05) * 0.55
    return border + lines + stipple


def daisy_wheel(u, v, aspect):
    """Carved bone for the pepperbox grip: an oval of bone with a six-petal compass rosette cut
    into it (arcs of circles round the rim), a ring of sun rays round it and a dotted border.
    Grooves are where the bone is cut away and the dark walnut shows."""
    x, y = (u - 0.5) * aspect, v - 0.5
    oval = np.hypot(x / (aspect * 0.5), y / 0.5)
    bone = (oval < 0.97).astype(float)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    size = 0.26
    cuts = tx.line(r - size, 0.016) + tx.line(r - 0.035, 0.012)
    for k in range(6):
        c = np.pi / 3 * k
        cuts = cuts + tx.line(np.hypot(x - size * np.cos(c), y - size * np.sin(c)) - size, 0.014) * (r < size)
    rays = (np.abs(np.sin(a * 8)) > 0.55) * (r > size + 0.04) * (r < size + 0.1)
    cuts = cuts + rays * 0.9
    dots = np.hypot(((a / (2 * np.pi)) * 30) % 1 - 0.5, (oval - 0.84) * 10) < 0.28
    cuts = cuts + dots
    return np.clip(bone - np.clip(cuts, 0, 1), 0, 1)


def segment(x, y, start, end):
    """Distance from every texel to the segment from start to end."""
    ax, ay = start
    ex, ey = end[0] - ax, end[1] - ay
    t = np.clip(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey), 0, 1)
    return np.hypot(x - ax - ex * t, y - ay - ey * t)


def paw(x, y, size, up=0.0):
    """A bear's track in outline around (0, 0): a wide pad bowed at the back, five oval toes
    in an arc above it and a claw cut in front of each toe. up turns it (radians)."""
    c, s = np.cos(-up), np.sin(-up)
    x, y = (x * c - y * s) / size, (x * s + y * c) / size
    pad = np.hypot(x / 1.15, (y + 0.3 - 0.22 * x * x) / 0.6)
    result = tx.line(pad - 1.0, 0.08)
    for k in range(5):
        a = np.radians(-52 + 26 * k)
        cx, cy = np.sin(a) * 1.3, 0.25 + np.cos(a) * 0.85
        toe = np.hypot((x - cx) / 0.22, (y - cy) / 0.28)
        result = result + tx.line(toe - 1.0, 0.22)
        tip = (cx + np.sin(a) * 0.32, cy + np.cos(a) * 0.32)
        claw = (cx + np.sin(a) * 0.62, cy + np.cos(a) * 0.62)
        result = result + tx.line(segment(x, y, tip, claw), 0.06)
    return result


def fir(x, y, size, up=0.0):
    """A fir sprig: a stem with needles slanting forward on both sides."""
    c, s = np.cos(-up), np.sin(-up)
    x, y = (x * c - y * s) / size, (x * s + y * c) / size
    stem = tx.line(x, 0.035) * (np.abs(y) < 1.0)
    needles = tx.line(np.abs(x) * 0.8 - ((y * 5) % 1.0) * 0.6, 0.05) * (np.abs(x) < 0.45) * (np.abs(y) < 0.9)
    return stem + needles


def bear_walk(u, v, aspect, outline):
    """The rifle's left side plate: a double border along the outline, a bear's track walking
    along it between fir sprigs, and a stippled ground."""
    x, y = u * aspect, v
    edge = tx.outline_distance(u, v, outline, aspect)
    inside = edge < -0.08
    border = tx.line(edge + 0.04, 0.012) + tx.line(edge + 0.075, 0.008)
    lines = np.zeros(u.shape)
    for k, cx in enumerate(np.arange(0.85, aspect - 0.5, 1.0)):
        lines = lines + paw(x - cx, y - 0.5 - 0.05 * (-1) ** k, 0.15, -np.pi / 2) * inside
    for cx in np.arange(0.35, aspect - 0.3, 1.0):
        lines = lines + fir(x - cx, y - 0.5, 0.24, 0.0) * inside
    ground = np.hypot((x * 55) % 1 - 0.5, (y * 55) % 1 - 0.5) < 0.18
    stipple = ground * inside * (lines < 0.05) * 0.5
    return border + lines + stipple


def floor_paw(u, v, aspect, outline):
    """The floorplate: a border with a row of cut teeth along the outline and one big bear's
    track in the middle, walking forward, with fir sprigs before and behind it."""
    x, y = u * aspect, v
    edge = tx.outline_distance(u, v, outline, aspect)
    border = tx.line(edge + 0.06, 0.015)
    teeth = (np.abs(((x * 14) % 1.0) - 0.5) * 2 > (edge + 0.2) / 0.1) * (edge > -0.2) * (edge < -0.1)
    middle = paw(x - aspect * 0.5, y - 0.5, 0.25, np.pi / 2)
    sprigs = fir(x - aspect * 0.2, y - 0.5, 0.3, np.pi / 2) + fir(x - aspect * 0.8, y - 0.5, 0.3, np.pi / 2)
    return border + teeth + (middle + sprigs) * (edge < -0.1)


def shroud_paw(u, v):
    """The bolt shroud's round end: a bear's track inside a ring of punched dots."""
    x, y = u - 0.5, v - 0.5
    r, a = np.hypot(x, y), np.arctan2(y, x)
    ring = tx.line(r - 0.44, 0.012) + tx.line(r - 0.33, 0.01)
    dots = (np.hypot(((a / (2 * np.pi)) * 24) % 1 - 0.5, (r - 0.385) * 12) < 0.3)
    return ring + dots + paw(x, y + 0.03, 0.15)
