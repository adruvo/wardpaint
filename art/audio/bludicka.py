"""The bludička: a cold light over the bog. Glass that sings by itself, a whisper with no throat
behind it, sparks that crackle like frost."""

import numpy as np

from synth import add, band, burst, chime, hump, phase, ramp_out, samples, seconds, shape, silence, strike, sweep_band
from wards import crackles, flutter

# Partials of the light's own hum: (ratio, level); slightly detuned pairs so it beats.
HUM = ((1.0, 1.0), (1.004, 0.7), (2.71, 0.35), (2.725, 0.3), (4.13, 0.12))
GLASS = ((2300, 0.25, 1.0), (3920, 0.18, 0.6), (5480, 0.12, 0.4), (7700, 0.08, 0.25))


def glass_hum(rng, length, base, envelope, wobble=0.004):
    """Glass rubbed into tone: beating partials that wander a little in pitch."""
    t = seconds(length)
    drift = 1 + wobble * np.sin(2 * np.pi * (0.7 + rng.uniform(0, 0.4)) * t + rng.uniform(0, 6))
    out = np.zeros(len(t))
    for ratio, level in HUM:
        out += np.sin(phase(base * ratio * drift) + rng.uniform(0, 6)) * level
    return out * envelope(t)


def whisper(rng, length, centre, envelope):
    """Breath without a throat: noise through one narrow formant that drifts."""
    t = seconds(length)
    air = band(rng.standard_normal(len(t)), 600, 11000)
    voiced = shape(air, sweep_band(centre, 0.18))
    return voiced * envelope(t) * (0.5 + 0.5 * flutter(rng, length, 3, 18))


def frost(rng, length, rate, envelope=lambda times: np.ones_like(times)):
    """Sparks: crackle filtered high and thin, frost rather than fire."""
    return band(crackles(rng, length, rate, envelope), 1800, 15000)


def bludicka_idle(variant):
    def make(rng):
        length = 1.5
        base = 660.0 * (1.0 + 0.09 * variant)
        hum = glass_hum(rng, length, base, lambda t: np.sin(np.pi * t / length) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 1.7 * t)))
        breath = whisper(rng, length, lambda times: 2200 + 900 * np.sin(np.pi * times / length + variant),
                         lambda t: hump(length, 0.5 + 0.3 * variant, 1.5, 1.5))
        return hum * 0.25 + breath * 0.9

    return make


def bludicka_alert(rng):
    length = 0.6
    t = seconds(length)
    rise = np.zeros(len(t))
    for ratio, level in HUM:
        rise += np.sin(phase((700 + 900 * np.clip(t / 0.35, 0, 1) ** 0.7) * ratio)) * level
    rise *= hump(length, 0.15, 0.6, 1.8)
    out = rise * 0.4 + whisper(rng, length, lambda times: 1800 + 4000 * times, lambda tt: hump(length, 0.2, 1, 2)) * 0.8
    add(out, chime(rng, 1760, 0.4) * 0.25, 0.02)
    return out


def bludicka_windup(rng):
    """Rises for the whole half second: the hum climbs and thickens, the whisper opens and
    frost crackles faster and faster."""
    length = 0.55
    t = seconds(length)
    swell = np.clip(t / 0.5, 0, 1) ** 1.8 * np.clip((length - t) / 0.04, 0, 1)
    hum = np.zeros(len(t))
    for ratio, level in HUM:
        hum += np.sin(phase((520 + 700 * (t / length) ** 1.4) * ratio * (1 + 0.01 * np.sin(2 * np.pi * 14 * t)))) * level
    shimmer = whisper(rng, length, lambda times: 1500 + 6000 * times / length, lambda tt: np.ones_like(tt))
    sparks = frost(rng, length, 160, lambda times: (times / length) ** 2)
    return (hum * 0.45 + shimmer * 0.7 + sparks * 0.6) * swell


def bludicka_attack(rng):
    length = 0.4
    out = silence(length)
    spit = burst(rng, 0.25, 2000, 12000, 0.05) * 0.9
    hiss = whisper(rng, length, lambda times: 6000 - 3500 * times / length, lambda t: np.exp(-t / 0.12))
    add(out, spit, 0.0)
    add(out, hiss * 0.8, 0.0)
    add(out, frost(rng, 0.3, 300, lambda times: np.exp(-times / 0.08)) * 0.7, 0.0)
    return out


def bludicka_hit(variant):
    def make(rng):
        length = 0.4
        out = strike(rng, length, tuple((f * (1 + 0.07 * variant), t60, a) for f, t60, a in GLASS), 0.0001)
        add(out, frost(rng, 0.2, 400, lambda times: np.exp(-times / 0.05)) * 0.6, 0.005)
        dip = glass_hum(rng, length, 540 - 40 * variant, lambda t: np.exp(-t / 0.08) * np.clip(t / 0.01, 0, 1))
        return out + dip * 0.25

    return make


def bludicka_death(rng):
    """The light breaks: one sharp crack, then many small chimes scattering and fading."""
    length = 1.2
    out = silence(length)
    add(out, strike(rng, 0.5, GLASS, 0.00008) * 1.0, 0.0)
    add(out, burst(rng, 0.2, 3000, 14000, 0.03) * 0.6, 0.0)
    for _ in range(18):
        at = rng.uniform(0.03, 0.8) ** 1.3
        add(out, chime(rng, rng.uniform(1800, 5200), 0.4) * rng.uniform(0.08, 0.3) * (1.0 - at), at)
    fall = whisper(rng, length, lambda times: 4000 - 2500 * times / length, lambda t: np.exp(-t / 0.35))
    return ramp_out(out + fall * 0.4, 0.25)


def spark_burst(rng):
    length = 0.4
    out = burst(rng, length, 300, 4000, 0.03) * 0.6
    add(out, frost(rng, 0.35, 500, lambda times: np.exp(-times / 0.07)), 0.0)
    return out


def impact_light(variant):
    """A shot through the light: a bright glass crack with a short crackle."""

    def make(rng):
        length = 0.3
        out = strike(rng, length, tuple((f * (1.05 + 0.1 * variant), t60 * 0.6, a) for f, t60, a in GLASS), 0.00006)
        add(out, burst(rng, 0.05, 4000, 15000, 0.006) * 0.8, 0.0)
        add(out, frost(rng, 0.15, 600, lambda times: np.exp(-times / 0.03)) * 0.5, 0.003)
        return out

    return make


def axe_hit_light(rng):
    """The axe cuts through: a sharp shear of glass and a fizz as the light closes."""
    length = 0.4
    t = seconds(length)
    shear = shape(band(rng.standard_normal(len(t)), 1500, 14000), sweep_band(lambda times: 9000 - 6000 * times / length, 0.35))
    out = shear * np.exp(-t / 0.06)
    add(out, strike(rng, 0.3, GLASS, 0.00008) * 0.7, 0.0)
    add(out, frost(rng, 0.35, 250, lambda times: np.exp(-times / 0.12)) * 0.6, 0.04)
    return out + band(rng.standard_normal(samples(length)), 5000, 12000) * np.exp(-t / 0.15) * 0.15
