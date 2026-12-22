"""Menus and the results card: a hollow wood block, a small bell, a brush tick, a wooden stamp."""

import numpy as np

from synth import add, band, burst, chime, hump, samples, silence, strike


def results_tick(rng):
    length = 0.08
    flick = band(rng.standard_normal(samples(length)), 2500, 9000) * hump(length, 0.012, 1, 3)
    return flick + strike(rng, length, ((1900, 0.02, 1.0), (4300, 0.012, 0.4)), 0.0003) * 0.08


def results_stamp(rng):
    length = 0.7
    out = strike(rng, length, ((150, 0.09, 1.0), (380, 0.06, 0.7), (820, 0.04, 0.4)), 0.002)
    out += burst(rng, length, 300, 3000, 0.012) * 0.3 * np.max(np.abs(out))
    add(out, chime(rng, 1174.7, 0.6) * 0.3 * np.max(np.abs(out)), 0.015)
    add(out, chime(rng, 1760.0, 0.55) * 0.2 * np.max(np.abs(out)), 0.025)
    return out


BLOCK = ((820, 0.12, 1.0), (2250, 0.05, 0.4), (3710, 0.03, 0.2))


def _block(rng, length, pitch, size):
    return strike(rng, length, tuple((f * pitch, t60, a) for f, t60, a in BLOCK), 0.0005) * size


def ui_hover(rng):
    return _block(rng, 0.07, 1.45, 1.0)


def ui_click(rng):
    return _block(rng, 0.15, 1.0, 1.0)


def ui_confirm(rng):
    out = _block(rng, 0.6, 1.0, 1.0)
    add(out, chime(rng, 1760.0, 0.4) * 0.35 * np.max(np.abs(out)), 0.03)
    return out


def ui_back(rng):
    out = _block(rng, 0.22, 0.9, 1.0)
    add(out, _block(rng, 0.15, 0.68, 0.8), 0.07)
    return out


def ui_error(rng):
    out = silence(0.3)
    for at, pitch in ((0.0, 0.42), (0.09, 0.36)):
        add(out, band(_block(rng, 0.2, pitch, 1.0), 60, 1400), at)
    return out
