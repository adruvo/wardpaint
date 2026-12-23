"""Limewash wards: the wet brush, the chime of a live ward, its fire, and what burning sounds like."""

import numpy as np

from synth import (
    add, band, burst, chime, crunch_grain, density_times, grains, hump, make_loop, phase, ramp_in, samples,
    seconds, shape, silence, strike, sweep_band,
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


def ward_hum(rng):
    """A knot holding: a low cold drone that breathes, a little frost crackle in it."""
    length, blend = 2.4, 0.6
    total = length + blend
    t = seconds(total)
    breath = 0.65 + 0.35 * np.sin(2 * np.pi * t / 2.4)
    tone = sum(np.sin(phase(np.full(len(t), f))) * a for f, a in ((196.0, 1.0), (293.7, 0.6), (392.0, 0.35), (587.3, 0.15)))
    air = band(rng.standard_normal(len(t)), 1800, 7000) * flutter(rng, total, 1, 4) * 0.12
    frost = grains(rng, total, density_times(rng, total, 12, lambda times: np.ones_like(times)),
                   crunch_grain(3500, 11000, 0.0003, 0.001)) * 0.2
    return make_loop((tone * 0.1 + air) * breath + frost, length, blend)


def ward_bind(rng):
    """A creature steps into a knot: a cold downward chime and a tightening creak."""
    length = 0.9
    t = seconds(length)
    out = silence(length)
    add(out, chime(rng, 1318.5, 0.8) * 0.5, 0.0)
    add(out, chime(rng, 987.8, 0.8) * 0.45, 0.06)
    pull = shape(band(rng.standard_normal(len(t)), 200, 3000), sweep_band(lambda times: 1800 * np.exp(-times * 4) + 250, 0.4))
    return out + pull * hump(length, 0.12, 1.5, 3) * 0.35 + _bloom(length, 0.1, (98.0, 146.8)) * 0.06


def ward_bell(rng):
    """A star pushes: a struck bell and a short shove of air outward."""
    length = 1.4
    t = seconds(length)
    out = silence(length)
    add(out, chime(rng, 1568.0, 1.3) * 0.7, 0.0)
    add(out, chime(rng, 2349.3, 1.1) * 0.4, 0.0)
    shove = shape(band(rng.standard_normal(len(t)), 80, 6000), sweep_band(lambda times: 300 + 2200 * np.exp(-times * 12), 0.8))
    return out + shove * hump(length, 0.03, 2, 4) * 0.5 + burst(rng, length, 50, 300, 0.03) * 0.5


def ward_erase(rng):
    """A grey wash creeping over the paint: a dry rasp of a rag, a low falling whine."""
    length = 1.2
    t = seconds(length)
    rag = band(rng.standard_normal(len(t)), 900, 6000) * (0.5 + 0.5 * flutter(rng, length, 3, 9)) * 0.35
    whine = np.sin(phase(440.0 * np.exp(-t * 0.6))) * hump(length, 0.4, 1.5, 1.5) * 0.06
    return (rag + whine) * hump(length, 0.3, 1.2, 1.6)


def ward_wash(rng):
    """Water over limewash: a splash, the paint running off in a hiss."""
    length = 1.0
    t = seconds(length)
    splash = burst(rng, length, 200, 5000, 0.05) * 1.2
    run = band(rng.standard_normal(len(t)), 1500, 9000) * np.exp(-t / 0.4) * hump(length, 0.1, 1, 1) * 0.4
    return splash + run + _bloom(length, 0.02, (110.0,)) * np.exp(-t / 0.2) * 0.04


def ward_smear(rng):
    """Claws dragged through wet paint: a slick squelch and a scratch."""
    length = 0.6
    t = seconds(length)
    slick = shape(band(rng.standard_normal(len(t)), 150, 2500), sweep_band(lambda times: 400 + 600 * times, 0.5))
    scratch = band(rng.standard_normal(len(t)), 2500, 9000) * (0.5 + 0.5 * flutter(rng, length, 20, 60)) * 0.25
    return (slick * 0.6 + scratch) * hump(length, 0.15, 1.5, 2)


def pickup_ward(rng):
    length = 1.0
    out = silence(length)
    add(out, chime(rng, 880.0, 0.9) * 0.5, 0.0)
    add(out, chime(rng, 1318.5, 0.8) * 0.45, 0.06)
    add(out, chime(rng, 1760.0, 0.7) * 0.4, 0.12)
    return out + _bloom(length, 0.25, (73.4, 110.0)) * 0.08
