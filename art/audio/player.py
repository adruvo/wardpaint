"""The painter's body and hands: footsteps, jumps, landings, hurt, death and pickups."""

import numpy as np

from synth import (
    add, band, burst, chime, creak, crunch_grain, decay, density_times, formants, grains, hump, phase,
    samples, seconds, shape, silence, strike, sweep_band, voice,
)
from weapons import STOCK, metal_clack, shell_tink

AH = ((720, 130, 1.0), (1180, 150, 0.6), (2550, 220, 0.25), (3400, 300, 0.12))
UH = ((560, 110, 1.0), (1020, 140, 0.5), (2400, 220, 0.2), (3300, 300, 0.1))
BOARD = ((95, 0.12, 1.0), (212, 0.09, 0.7), (388, 0.06, 0.4), (720, 0.04, 0.25), (1310, 0.03, 0.12))


def snow_crunch(rng, length, lumps, rate=2600):
    """Cold packed snow: many tiny brittle fractures, denser around each (time, width, size) lump."""

    def envelope(times):
        return sum(size * np.exp(-0.5 * ((times - at) / width) ** 2) for at, width, size in lumps)

    return grains(rng, length, density_times(rng, length, rate, lambda times: np.clip(envelope(times), 0, 1)),
                  crunch_grain(1100, 9500, 0.0003, 0.0016))


def step_snow(rng):
    length = 0.36
    heel, toe = rng.uniform(0.025, 0.04), rng.uniform(0.11, 0.15)
    crunch = snow_crunch(rng, length, ((heel, 0.018, 1.0), (toe, 0.035, 0.75)))
    thud = burst(rng, length, 45, 240, 0.028) * 0.9
    squeak = band(rng.standard_normal(len(thud)), 900, 2200) * hump(length, toe, 2, 4) * 0.06
    return crunch * 0.8 + thud + squeak


def step_wood(rng):
    length = 0.4
    out = strike(rng, length, BOARD, 0.004)
    out += burst(rng, length, 70, 900, 0.025) * 0.8 * np.max(np.abs(out))
    add(out, burst(rng, 0.05, 1200, 5000, 0.002) * 0.08, 0.0)
    add(out, strike(rng, 0.3, BOARD, 0.006) * 0.45, rng.uniform(0.07, 0.1))
    groan = creak(rng, 0.25, lambda t: 140 + 300 * t, lambda t: np.sin(np.pi * t / 0.25) ** 2,
                  ((rng.uniform(560, 700), 0.05, 1.0), (rng.uniform(1300, 1600), 0.03, 0.5)))
    add(out, groan * 0.12, 0.09)
    return out


def _breath(rng, length, vowel, peak_at, size):
    air = formants(rng.standard_normal(samples(length)), vowel)
    return air * hump(length, peak_at, 0.7, 2.5) * size


def _cloth(rng, length, peak_at, size):
    t = seconds(length)
    flutter = 0.65 + 0.35 * np.sin(phase(np.full(len(t), 23.0)) + 2 * np.sin(2 * np.pi * 6 * t))
    return band(rng.standard_normal(len(t)), 500, 5000) * hump(length, peak_at, 1.5, 2) * flutter * size


def jump(rng):
    length = 0.35
    out = _cloth(rng, length, 0.07, 0.5) + _breath(rng, length, AH, 0.05, 0.9)
    add(out, snow_crunch(rng, 0.12, ((0.02, 0.015, 0.7),)) * 0.4, 0.0)
    return out


def land_soft(rng):
    length = 0.3
    out = snow_crunch(rng, length, ((0.02, 0.02, 1.0), (0.07, 0.03, 0.6))) * 0.7
    out += burst(rng, length, 45, 260, 0.035) + _cloth(rng, length, 0.04, 0.25)
    return out


def _grunt(rng, length, pitch, vowel, peak_at):
    t = seconds(length)
    freq = pitch * (1 + 0.15 * np.exp(-t / 0.05)) * (1 + 0.01 * np.sin(2 * np.pi * 7 * t))
    glottal = voice(freq, tilt=1.6, limit=5000, sub=0.25)
    breathy = rng.standard_normal(len(t)) * 0.5
    return formants(glottal + breathy, vowel) * hump(length, peak_at, 0.5, 1.6)


def land_hard(rng):
    length = 0.5
    t = seconds(length)
    out = np.sin(phase(48 + 70 * np.exp(-t * 45))) * decay(length, 0.025) * 0.9
    out += burst(rng, length, 40, 320, 0.05) * 1.2
    out += snow_crunch(rng, length, ((0.015, 0.02, 1.0), (0.06, 0.04, 0.8)), 4000) * 0.9
    add(out, metal_clack(rng, 0.2, 1100, 0.25), 0.03)
    add(out, _grunt(rng, 0.25, 98, UH, 0.03) * 0.25, 0.02)
    return out


def slide(rng):
    length = 0.6
    t = seconds(length)
    spray = snow_crunch(rng, length, ((0.1, 0.06, 1.0), (0.3, 0.12, 1.0), (0.48, 0.06, 0.6)), 9000) * 0.6
    hiss = shape(band(rng.standard_normal(len(t)), 600, 12000), sweep_band(lambda times: 5200 - 4000 * times, 0.7))
    hiss *= hump(length, 0.12, 0.8, 1.4) * 0.5
    rumble = band(rng.standard_normal(len(t)), 40, 200) * hump(length, 0.1, 1, 1.5) * 0.7
    return spray + hiss + rumble + _cloth(rng, length, 0.2, 0.2)


def player_hurt(pitch, vowel):
    def make(rng):
        length = 0.45
        out = _grunt(rng, length, pitch, vowel, 0.03) + _breath(rng, length, vowel, 0.04, 0.6)
        add(out, burst(rng, 0.25, 50, 320, 0.03) * 1.4, 0.0)
        return out

    return make


def player_death(rng):
    length = 1.5
    t = seconds(length)
    out = silence(length)
    add(out, burst(rng, 0.3, 45, 600, 0.035) * 4.0 + burst(rng, 0.3, 600, 4000, 0.01) * 1.5, 0.0)
    freq = 104 * np.exp(-t * 0.35) * (1 + 0.012 * np.sin(2 * np.pi * 5 * t))
    groan = formants(voice(freq, tilt=1.7, limit=4500, sub=0.45) + rng.standard_normal(len(t)) * 0.6, UH)
    out += groan * hump(length, 0.08, 0.5, 1.2) * 0.8
    add(out, snow_crunch(rng, 0.3, ((0.03, 0.03, 1.0),), 3500) * 0.6 + burst(rng, 0.3, 50, 300, 0.04), 0.48)
    add(out, snow_crunch(rng, 0.45, ((0.03, 0.04, 1.0), (0.12, 0.06, 0.6)), 5000) * 0.8 + burst(rng, 0.45, 35, 260, 0.07) * 1.6, 0.86)
    add(out, _breath(rng, 0.45, UH, 0.1, 0.25), 1.02)
    return out


def pickup_shells(rng):
    out = silence(0.8)
    for at in (0.0, 0.03):
        add(out, shell_tink(rng, 0.2) * 0.6, at)
    add(out, burst(rng, 0.1, 300, 2500, 0.015) * 0.5, 0.005)
    add(out, chime(rng, 1174.7, 0.5) * 0.5, 0.04)
    add(out, chime(rng, 1760.0, 0.45) * 0.45, 0.1)
    return out


def _slosh(rng, length):
    t = seconds(length)
    water = band(rng.standard_normal(len(t)), 150, 1400) * hump(length, 0.08, 1, 2) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t))

    def bubble(r, _index):
        size = r.uniform(0.012, 0.03)
        bt = seconds(size * 3)
        f0 = r.uniform(500, 1600)
        return np.sin(phase(f0 * (1 + bt * 18))) * np.exp(-bt / size) * r.uniform(0.3, 1.0)

    return water * 0.5 + grains(rng, length, density_times(rng, length, 50, lambda times: np.exp(-times / 0.15)), bubble) * 0.7


def pickup_limewash(rng):
    out = _slosh(rng, 0.8)
    add(out, chime(rng, 1760.0, 0.55) * 0.55, 0.03)
    add(out, chime(rng, 2637.0, 0.45) * 0.35, 0.09)
    return out


def pickup_health(rng):
    out = silence(0.8)
    add(out, strike(rng, 0.3, ((1870, 0.18, 1.0), (4620, 0.1, 0.5), (7100, 0.06, 0.3)), 0.0002) * 0.4, 0.0)
    add(out, _slosh(rng, 0.35) * 0.4, 0.02)
    add(out, chime(rng, 1174.7, 0.5) * 0.5, 0.05)
    add(out, chime(rng, 1568.0, 0.45) * 0.5, 0.13)
    return out


def pickup_armour(rng):
    length = 0.8
    out = _cloth(rng, length, 0.06, 0.6) + burst(rng, length, 120, 900, 0.03) * 0.8
    leather = creak(rng, 0.3, lambda t: 70 + 200 * t, lambda t: np.sin(np.pi * t / 0.3), ((620, 0.04, 1.0), (1450, 0.03, 0.6), (2600, 0.02, 0.3)))
    add(out, leather * 0.35, 0.06)
    add(out, chime(rng, 880.0, 0.5) * 0.35, 0.08)
    add(out, chime(rng, 1318.5, 0.45) * 0.3, 0.12)
    return out


def pickup_weapon(rng):
    length = 1.0
    out = silence(length)
    add(out, metal_clack(rng, 0.3, 800, 0.4) + strike(rng, 0.3, STOCK, 0.002) * 0.5, 0.0)
    add(out, _cloth(rng, 0.4, 0.1, 0.3), 0.0)
    for at, base, size in ((0.03, 587.3, 0.7), (0.08, 880.0, 0.7), (0.13, 1174.7, 0.8), (0.19, 1760.0, 0.6)):
        add(out, chime(rng, base, 0.8) * size, at)
    t = seconds(length)
    bloom = sum(np.sin(phase(np.full(len(t), f))) for f in (73.4, 110.0, 146.8)) * hump(length, 0.25, 1.5, 1.5) * 0.25
    return out + bloom


def pickup_key(rng):
    length = 0.6
    out = silence(length)
    for at in np.concatenate([[0.0], np.sort(rng.uniform(0, 0.22, 6))]):
        base = rng.uniform(2300, 3400)
        ring = strike(rng, 0.35, ((base, 0.22, 1.0), (base * 1.47, 0.14, 0.6), (base * 2.13, 0.09, 0.4), (base * 2.9, 0.05, 0.2)), 0.0001)
        add(out, ring * rng.uniform(0.4, 1.0), at)
    add(out, chime(rng, 2349.3, 0.4) * 0.35, 0.05)
    return out
