"""Draws the effect textures (muzzle flash, smoke, embers, flames, straw bundles, single
straw strands, fur bits, splinters, pickup ring, the mora's hair, water drops) from numbers. White shapes on transparency:
the game tints them.

Usage: python art/textures/build_fx.py assets/textures/fx
Needs: pip install numpy pillow scipy
"""

import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

RNG = np.random.default_rng(1913)


def grid(size):
    axis = (np.arange(size) + 0.5) / size * 2.0 - 1.0
    return np.meshgrid(axis, axis)


def fbm(size, octaves=5, seed=0):
    rng = np.random.default_rng(seed)
    result = np.zeros((size, size))
    amplitude = 1.0
    for octave in range(octaves):
        cells = 4 * 2**octave
        coarse = rng.random((cells + 1, cells + 1))
        image = Image.fromarray((coarse * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
        result += np.asarray(image, dtype=np.float64) / 255.0 * amplitude
        amplitude *= 0.5
    return result / (2.0 - 2.0 ** (1 - octaves))


def periodic_noise(size, falloff, seed):
    """Noise that tiles in both directions (filtered in the frequency domain), 0 to 1."""
    rng = np.random.default_rng(seed)
    frequency = np.hypot(*np.meshgrid(np.fft.fftfreq(size), np.fft.fftfreq(size)))
    spectrum = np.fft.fft2(rng.standard_normal((size, size)))
    spectrum /= np.maximum(frequency, 1.0 / size) ** falloff
    field = np.real(np.fft.ifft2(spectrum))
    field -= field.min()
    return field / field.max()


def save(alpha, path, color=(255, 255, 255)):
    alpha = np.clip(alpha, 0.0, 1.0)
    rgba = np.zeros(alpha.shape + (4,), dtype=np.uint8)
    rgba[..., 0], rgba[..., 1], rgba[..., 2] = color
    rgba[..., 3] = (alpha * 255).astype(np.uint8)
    Image.fromarray(rgba).save(path)


def save_rgba(rgba, path):
    Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8)).save(path)


def muzzle_star(points, seed, size=256):
    x, y = grid(size)
    radius = np.hypot(x, y)
    angle = np.arctan2(y, x)
    rng = np.random.default_rng(seed)
    lengths = rng.uniform(0.5, 1.0, points)
    widths = rng.uniform(0.13, 0.22, points)
    star = np.zeros_like(radius)
    for index in range(points):
        center = index / points * 2 * np.pi + rng.uniform(-0.2, 0.2)
        offset = np.angle(np.exp(1j * (angle - center)))
        spike = np.exp(-(offset / (widths[index] * (1.2 - radius))) ** 2)
        spike *= np.clip(1.0 - radius / lengths[index], 0.0, 1.0) ** 0.7
        star = np.maximum(star, spike)
    core = np.exp(-(radius / 0.3) ** 2)
    noise = fbm(size, 4, seed)
    lumps = np.clip(1.0 - radius / (0.35 + noise * 0.3), 0.0, 1.0) ** 0.5
    return np.clip(star * (0.6 + noise * 0.5) + core * 1.3 + lumps * 0.6, 0.0, 1.0)


def puff(seed, size=256, softness=0.55):
    x, y = grid(size)
    radius = np.hypot(x, y)
    noise = fbm(size, 5, seed)
    shape = np.clip(1.0 - radius / (0.62 + noise * 0.38), 0.0, 1.0)
    return gaussian_filter(shape ** softness * (0.55 + noise * 0.6), 2.0)


def soft_dot(size=64):
    x, y = grid(size)
    return np.exp(-(np.hypot(x, y) / 0.45) ** 2)


def strands(seed, size=128, count=9, width=0.035, bend=0.25):
    rng = np.random.default_rng(seed)
    x, y = grid(size)
    alpha = np.zeros_like(x)
    for _ in range(count):
        angle = rng.uniform(0, np.pi)
        offset = rng.uniform(-0.3, 0.3)
        curve = rng.uniform(-bend, bend)
        along = x * np.cos(angle) + y * np.sin(angle)
        across = -x * np.sin(angle) + y * np.cos(angle) - offset - curve * along**2
        length = rng.uniform(0.5, 0.95)
        line = np.exp(-(across / width) ** 2) * (np.abs(along) < length)
        alpha = np.maximum(alpha, line * rng.uniform(0.7, 1.0))
    return gaussian_filter(alpha, 0.6)


def hair(seed, size=128, count=3):
    """Long pale hairs that wave along the whole tile: the mora comes apart into them."""
    rng = np.random.default_rng(seed)
    x, y = grid(size)
    alpha = np.zeros_like(x)
    for _ in range(count):
        phase = rng.uniform(0, 2 * np.pi)
        offset = rng.uniform(-0.25, 0.25)
        across = x - offset - 0.12 * np.sin(y * rng.uniform(4.0, 7.0) + phase)
        taper = np.clip(1.0 - np.abs(y) ** 3, 0.0, 1.0)
        alpha = np.maximum(alpha, np.exp(-(across / 0.018) ** 2) * taper * rng.uniform(0.75, 1.0))
    return gaussian_filter(alpha, 0.5)


def droplet(size=64):
    """A drop of water, longer than wide, brightest at its leading end."""
    x, y = grid(size)
    body = np.exp(-((x / 0.32) ** 2 + ((y + 0.15) / 0.62) ** 2) * 2.0)
    glint = np.exp(-(((x + 0.1) / 0.1) ** 2 + ((y + 0.35) / 0.12) ** 2))
    return np.clip(body * 0.8 + glint * 0.5, 0.0, 1.0)


def splinter(seed, size=128):
    rng = np.random.default_rng(seed)
    x, y = grid(size)
    alpha = np.zeros_like(x)
    for _ in range(4):
        angle = rng.uniform(0, np.pi)
        along = x * np.cos(angle) + y * np.sin(angle)
        across = -x * np.sin(angle) + y * np.cos(angle) - rng.uniform(-0.3, 0.3)
        taper = np.clip(1.0 - np.abs(along) / rng.uniform(0.5, 0.9), 0.0, 1.0)
        alpha = np.maximum(alpha, (np.abs(across) < 0.045 * taper) * 1.0)
    return gaussian_filter(alpha, 0.5)


def flame_sheet(frames=4, size=128):
    """A 4 x 4 flipbook of a licking flame: a wide base that breaks into tongues as noise
    rises through it. White core to transparent edge; the game tints it gold to ember."""
    sheet = np.zeros((frames * size, frames * size))
    tall = periodic_noise(size * 2, 1.6, 300)[:, : size * 2 : 2]
    x, y = grid(size)
    rise = (1.0 - y) * 0.5
    count = frames * frames
    for index in range(count):
        start = int((1.0 - index / count) * size * 2) % (size * 2)
        noise = np.roll(tall, -start, axis=0)[:size, :size]
        sway = 0.1 * np.sin(index / count * 2 * np.pi + rise * 3.0) * rise
        width = 0.8 * (1.0 - rise) ** 0.45
        body = np.clip(1.0 - np.abs(x - sway) / np.maximum(width, 1e-3), 0.0, 1.0)
        flame = body - rise * 0.55 - (noise - 0.5) * (0.4 + rise * 1.1)
        flame *= np.clip((y + 0.92) * 5.0, 0.0, 1.0)
        tile = gaussian_filter(np.clip(flame * 2.2, 0.0, 1.0), 1.2)
        row, column = divmod(index, frames)
        sheet[row * size:(row + 1) * size, column * size:(column + 1) * size] = tile
    return sheet


def ring(size=256):
    x, y = grid(size)
    radius = np.hypot(x, y)
    return np.exp(-((radius - 0.78) / 0.08) ** 2) + np.exp(-(radius / 0.5) ** 2) * 0.18


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(muzzle_star(7, 11), os.path.join(out, "muzzle_star_1.png"))
    save(muzzle_star(9, 12), os.path.join(out, "muzzle_star_2.png"))
    save(puff(21), os.path.join(out, "smoke.png"))
    save(puff(22, softness=0.9), os.path.join(out, "snow_puff.png"))
    save(soft_dot(), os.path.join(out, "soft_dot.png"))
    save(strands(31), os.path.join(out, "straw.png"))
    save(strands(61, count=2, width=0.05, bend=0.2), os.path.join(out, "straw_strand.png"))
    save(strands(41, count=26, width=0.02, bend=0.6), os.path.join(out, "fur.png"))
    save(splinter(51), os.path.join(out, "splinter.png"))
    save(flame_sheet(), os.path.join(out, "flame_sheet.png"))
    save(ring(), os.path.join(out, "ring.png"))
    save(hair(81), os.path.join(out, "hair_strand.png"))
    save(droplet(), os.path.join(out, "droplet.png"))
    print("fx textures written to", out)


if __name__ == "__main__":
    main()
