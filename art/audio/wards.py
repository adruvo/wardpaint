"""Limewash wards: the wet brush, the chime of a live ward, its fire, and what burning sounds like."""

import numpy as np

from synth import (
    add, band, burst, chime, density_times, grains, hump, make_loop, phase, ramp_in, samples, seconds,
    shape, silence, strike, sweep_band,
)


def flutter(rng, length, low, high):
    """Slow random motion between 0 and 1, as flames and wind move."""
    wobble = band(rng.standard_normal(samples(length) + 4410), low, high, 1)[4410:]
    return np.clip(0.5 + wobble / (4 * np.std(wobble)), 0, 1)


def roar(rng, length, body=1.0):
    """Burning: a low turbulent rumble and a brighter flame layer, both moving with the draught."""
    low = band(rng.standard_normal(samples(length)), 45, 700, 2) * (0.35 + 0.65 * flutter(rng, length, 1.5, 9))
    mid = band(rng.standard_normal(len(low)), 500, 3500, 2) * flutter(rng, length, 3, 14) ** 2
    return low * body + mid * 0.35


def crackles(rng, length, rate, envelope=lambda times: np.ones_like(times)):
    """Sap and fibre bursting: sharp pops, some ringing a little like small splinters."""

    def pop(r, _index):
        if r.random() < 0.3:
            base = r.uniform(1500, 4500)
            return strike(r, 0.03, ((base, 0.02, 1.0), (base * 1.7, 0.012, 0.5)), 0.0001) * r.uniform(0.3, 1.0)
        return burst(r, 0.012, r.uniform(800, 2500), 14000, r.uniform(0.0004, 0.0015), 0.0001) * r.uniform(0.2, 1.0) ** 2

    return grains(rng, length, density_times(rng, length, rate, envelope), pop)


def ward_brush(rng):
    length = 0.5
    t = seconds(length)
    stroke = hump(length, 0.12, 1.2, 1.4)
    bristles = band(rng.standard_normal(len(t)), 900, 7500) * (0.6 + 0.4 * flutter(rng, length, 20, 70))
    squish = band(rng.standard_normal(len(t)), 180, 900) * (0.5 + 0.5 * flutter(rng, length, 6, 25))

    def wet_pop(r, _index):
        size = r.uniform(0.001, 0.003)
        bt = seconds(size * 4)
        return np.sin(phase(r.uniform(2500, 6000) * (1 + bt * 60))) * np.exp(-bt / size) * r.uniform(0.2, 1.0)

    pops = grains(rng, length, density_times(rng, length, 160, lambda times: np.interp(times, t, stroke)), wet_pop)
    return (bristles * 0.35 + squish * 0.5) * stroke + pops * 0.25


def _bloom(length, peak_at, notes=(73.4, 110.0, 146.8)):
    t = seconds(length)
    tone = sum(np.sin(phase(np.full(len(t), f))) + 0.3 * np.sin(phase(np.full(len(t), f * 2.0))) for f in notes)
    return tone * hump(length, peak_at, 1.4, 1.8)


def ward_live(rng):
    length = 1.2
    out = _bloom(length, 0.18) * 0.1
    out += shape(band(rng.standard_normal(len(out)), 80, 1500), sweep_band(lambda times: 200 + 900 * times, 0.6)) * hump(length, 0.15, 1.5, 2) * 0.25
    add(out, chime(rng, 1174.7, 1.1) * 0.6, 0.0)
    add(out, chime(rng, 1760.0, 1.0) * 0.45, 0.06)
    add(out, chime(rng, 2349.3, 0.9) * 0.3, 0.12)
    return out


def ward_burn(rng):
    length, blend = 2.0, 0.6
    total = length + blend
    flames = roar(rng, total, 1.2) + crackles(rng, total, 40) * 0.5
    return make_loop(flames, length, blend)


def ward_warm(rng):
    length = 0.9
    air = shape(band(rng.standard_normal(samples(length)), 80, 2500), sweep_band(lambda times: 350 + 500 * np.sin(np.pi * times / 0.9), 0.7))
    return air * hump(length, 0.35, 1.5, 1.5) + _bloom(length, 0.4, (146.8, 220.0)) * 0.05


def ward_fade(rng):
    length = 1.0
    t = seconds(length)
    hiss = band(rng.standard_normal(len(t)), 2000, 10000) * np.exp(-t / 0.3) * 0.25
    fizz = crackles(rng, length, 140, lambda times: np.exp(-times / 0.25)) * 0.5
    sink = sum(np.sin(phase(f * np.exp(-t * 1.4))) * a for f, a in ((1174.7, 1.0), (2361.2, 0.5), (3124.7, 0.3))) * np.exp(-t / 0.2) * 0.05
    return ramp_in(hiss + fizz + sink + _bloom(length, 0.02, (146.8,)) * np.exp(-t / 0.2) * 0.05, 0.01)


def ward_invalid(rng):
    length = 0.32
    out = silence(length)
    for at, base in ((0.0, 330.0), (0.11, 247.0)):
        knock = strike(rng, 0.2, ((base, 0.09, 1.0), (base * 2.7, 0.04, 0.3)), 0.003)
        add(out, band(knock, 60, 1200), at)
    return out


def creature_ignite(rng):
    length = 0.8
    t = seconds(length)
    swell = np.clip(t / 0.09, 0, 1) ** 2 * np.exp(-np.clip(t - 0.09, 0, None) / 0.35)
    whoosh = shape(band(rng.standard_normal(len(t)), 60, 9000), sweep_band(lambda times: 250 + 2500 * np.clip(times / 0.12, 0, 1), 0.9))
    thump = np.sin(phase(55 + 50 * np.exp(-np.clip(t - 0.07, 0, None) * 25))) * hump(length, 0.09, 2, 6) * 0.45
    fire = roar(rng, length) * np.clip((t - 0.06) / 0.1, 0, 1) * np.exp(-t / 0.5) * 0.8
    return whoosh * swell + thump + fire + crackles(rng, length, 70, lambda times: np.clip((times - 0.08) / 0.1, 0, 1)) * 0.5
