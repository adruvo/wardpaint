"""The mora: a night-hag who comes in through the keyhole. Dry whispered breath, hiss, long hair, nails, joints."""

import numpy as np

from synth import (
    add, band, burst, creak, crunch_grain, density_times, grains, hump, noise, phase, ramp_out, seconds, shape, silence,
    soft_clip, strike, sweep_band,
)
from wards import flutter

NAIL = ((3400, 0.012, 1.0), (5300, 0.009, 0.6), (7900, 0.006, 0.35))
BOARD = ((640, 0.05, 1.0), (1130, 0.04, 0.7), (1870, 0.03, 0.45), (2950, 0.02, 0.3))
KNUCKLE = ((210, 0.025, 1.0), (520, 0.018, 0.6), (1300, 0.01, 0.3))
DOOR = ((180, 0.09, 1.0), (410, 0.07, 0.7), (760, 0.05, 0.5), (1520, 0.03, 0.3))


def _wander(rng, length, step, low, high):
    """A value that drifts between random targets every `step` seconds; returns f(times)."""
    knots = np.arange(0, length + 2 * step, step)
    values = np.exp(rng.uniform(np.log(low), np.log(high), len(knots)))
    return lambda times: np.interp(times, knots, values)


def _curve(t, values):
    """Wraps a per-sample envelope so it can be read at any times, as the frame-based helpers need."""
    return lambda times: np.interp(times, t, values)


def whisper(rng, length, envelope, first, second, fry, sibilance=0.3):
    """Unvoiced breath through a narrow throat: two drifting formants, a sibilant edge, a dry fry rasp at fry(t) Hz."""
    t = seconds(length)

    def gain(times, freqs):
        lf = np.log(freqs + 1)
        return (np.exp(-0.5 * ((lf - np.log(first(times))) / 0.12) ** 2) + 0.8 * np.exp(-0.5 * ((lf - np.log(second(times))) / 0.1) ** 2)
                + sibilance * np.exp(-0.5 * ((lf - np.log(6200)) / 0.25) ** 2))

    breath = shape(rng.standard_normal(len(t)), gain)
    jitter = 0.75 + 0.5 * flutter(rng, length, 5, 40)
    rasp = np.abs(np.sin(phase(fry(t) * jitter) / 2)) ** 6
    return band(breath * (0.3 + rasp), 250, 12000) * envelope(t)


def hiss(rng, length, envelope, centre, width=0.35):
    """A sibilant hiss through bared teeth, its band following centre(times)."""
    t = seconds(length)
    return band(shape(rng.standard_normal(len(t)), sweep_band(centre, width)), 1200, 16000) * envelope(t)


def hair(rng, length, envelope, rate=900):
    """Long dry hair sliding over itself and over wood: a silky band and thousands of tiny strand ticks."""
    t = seconds(length)
    silk = band(rng.standard_normal(len(t)), 2500, 12000) * (0.3 + 0.7 * flutter(rng, length, 15, 90) ** 2)
    strands = grains(rng, length, density_times(rng, length, rate, envelope), crunch_grain(3500, 14000, 0.0002, 0.0007))
    return silk * envelope(t) * 0.25 + strands * 0.6


def swish(rng, length, peak_at, low, high, rate=4000):
    """Hair whipped through the air: a bright sweeping whoosh with strands crackling at its fastest."""
    t = seconds(length)
    speed = hump(length, peak_at, 1.5, 2.5)
    air = shape(band(rng.standard_normal(len(t)), 400, 14000), sweep_band(lambda times: low + (high - low) * np.interp(times, t, speed), 0.5))
    return air * speed**2 + hair(rng, length, _curve(t, speed**3), rate) * 0.7


def nail_tick(rng, _index=0):
    """A fingernail tapping on a board: a hard keratin click over a short wooden knock."""
    scale = rng.uniform(0.85, 1.15)
    click = strike(rng, 0.1, tuple((f * scale, t60, a) for f, t60, a in NAIL), 0.0001)
    knock = strike(rng, 0.1, tuple((f * scale, t60, a) for f, t60, a in BOARD), 0.0003)
    return (click * 0.6 + knock * 0.5) * rng.uniform(0.5, 1.0)


def joint(rng, _index=0):
    """A joint cracking: a knuckle pop and a little gristle right behind it."""
    pop = strike(rng, 0.1, tuple((f * rng.uniform(0.85, 1.2), t60, a) for f, t60, a in KNUCKLE), 0.0002)
    gristle = grains(rng, 0.1, np.sort(rng.uniform(0, 0.025, 7)), crunch_grain(600, 4000, 0.0003, 0.0012))
    return pop + gristle * 0.6


def mora_idle(variant):
    """Variant 0 whispers words that are almost words; variant 1 breathes in and out slowly, rasping."""

    def make(rng):
        length = 1.6
        t = seconds(length)
        if variant == 0:
            words = np.clip((flutter(rng, length, 3, 9) - 0.4) * 4, 0, 1) * hump(length, 0.6, 1.2, 1.0)
        else:
            words = np.sin(np.pi * t / 0.8) ** 2 * (0.5 + 0.5 * flutter(rng, length, 2, 6)) * np.where(t < 0.8, 0.6, 1.0)
        breath = whisper(rng, length, _curve(t, words), _wander(rng, length, 0.14, 450, 950), _wander(rng, length, 0.11, 1300, 2700),
                         lambda tt: np.full(len(tt), 30.0 + 9 * variant), 0.25 + 0.2 * variant)
        rustle = hair(rng, length, lambda times: 0.25 + 0.45 * np.sin(np.pi * times / length) ** 2, 500)
        ticks = grains(rng, length, np.sort(rng.uniform(0.1, 1.45, 3 + variant)), nail_tick)
        return breath + rustle * 0.35 + ticks * 0.15

    return make


def mora_alert(rng):
    """A sharp breath drawn in through the teeth, her hair whipping round, a short hiss out."""
    length = 0.9
    t = seconds(length)
    draw = np.clip(t / 0.3, 0, 1) ** 2 * np.clip((0.34 - t) / 0.03, 0, 1)
    out = hiss(rng, length, _curve(t, draw), lambda times: 2200 + 4000 * np.clip(times / 0.32, 0, 1), 0.3)
    out += whisper(rng, length, _curve(t, draw * 0.8), lambda times: 700 + 600 * times, lambda times: 2000 + 1500 * times,
                   lambda tt: 45 + 60 * tt, 0.5) * 0.7
    add(out, swish(rng, 0.4, 0.12, 900, 7000) * 0.9, 0.3)
    out_breath = hiss(rng, 0.45, lambda tt: np.clip(tt / 0.01, 0, 1) * np.exp(-tt / 0.12), lambda times: 5200 - 1500 * times, 0.4)
    add(out, out_breath * 0.6, 0.4)
    add(out, joint(rng) * 0.3, 0.33)
    return ramp_out(out, 0.15)


def mora_emerge(rng):
    """Squeezing out of a keyhole: the door groans, hair slides through the gap, her joints crack back into place."""
    length = 1.0
    t = seconds(length)
    groan = creak(rng, length, lambda tt: 14 + 26 * np.sin(np.pi * tt / length), lambda tt: 0.3 + 0.7 * np.sin(np.pi * tt / length), DOOR, 0.3)
    pour = np.clip(t / 0.15, 0, 1) * np.clip((0.85 - t) / 0.2, 0, 1)
    slide = hair(rng, length, _curve(t, pour), 1600)
    squeeze = shape(band(rng.standard_normal(len(t)), 1500, 9000), sweep_band(lambda times: 3500 + 1500 * np.sin(7 * times), 0.15)) * pour
    out = groan * 0.25 + slide * 1.5 + squeeze * 0.2
    for at in (0.42, 0.58, 0.66, 0.84):
        add(out, joint(rng) * rng.uniform(0.6, 1.0), at)
    sigh = whisper(rng, 0.3, lambda tt: hump(0.3, 0.08, 1.5, 1.5), lambda _times: 600, lambda _times: 1700,
                   lambda tt: np.full(len(tt), 28.0), 0.15)
    add(out, sigh * 0.6, 0.68)
    return out


def mora_windup(rng):
    """A breathy hiss rising and tightening for half a second, then nothing: she is about to spring."""
    length = 0.6
    t = seconds(length)
    swell = np.clip(t / 0.49, 0, 1) ** 2.4 * np.clip((0.5 - t) / 0.012, 0, 1)
    rising = hiss(rng, length, _curve(t, swell), lambda times: 1800 + 5200 * np.clip(times / 0.5, 0, 1) ** 1.3, 0.28)
    throat = whisper(rng, length, _curve(t, swell), lambda times: 500 + 700 * times / 0.5, lambda times: 1500 + 1800 * times / 0.5,
                     lambda tt: 35 + 90 * tt / 0.5, 0.4)
    coil = hair(rng, length, _curve(t, 0.2 + 0.8 * swell), 2500)
    tight = rising * 1.0 + throat * 0.8 + coil * 0.4
    add(tight, joint(rng) * 0.8, 0.12)
    add(tight, joint(rng) * 0.6, 0.31)
    return soft_clip(tight / np.max(np.abs(tight)) * 1.5, 1.3) * np.clip((0.505 - t) / 0.005, 0, 1)


def mora_attack(rng):
    length = 0.45
    t = seconds(length)
    lunge = shape(band(rng.standard_normal(len(t)), 150, 9000), sweep_band(lambda times: 400 + 2200 * np.clip(times / 0.13, 0, 1), 0.7))
    lunge *= hump(length, 0.12, 1.5, 3) ** 2
    huff = hiss(rng, length, lambda tt: hump(length, 0.1, 1.2, 4), lambda _times: 4200, 0.45)
    return lunge * 0.8 + swish(rng, length, 0.18, 1200, 8000) + huff * 0.5


def mora_pin(rng):
    """Her weight drops onto the chest, then a pressing hiss that chokes as she leans in."""
    length = 1.2
    t = seconds(length)
    out = silence(length)
    thump = np.sin(phase(48 + 70 * np.exp(-t * 40))) * np.exp(-t / 0.06) * np.clip(t / 0.002, 0, 1)
    out += thump * 1.3 + burst(rng, length, 40, 500, 0.04) * 0.8 + burst(rng, length, 500, 4000, 0.015) * 0.25
    add(out, hair(rng, 0.4, lambda times: np.exp(-times / 0.08), 3000) * 0.6, 0.0)
    press = np.clip((t - 0.08) / 0.15, 0, 1) * (0.55 + 0.45 * np.sin(2 * np.pi * 2.6 * t) ** 2) * np.clip((length - t) / 0.3, 0, 1)
    strain = whisper(rng, length, _curve(t, press), lambda times: 420 + 120 * np.sin(5 * times), lambda times: 1500 + 300 * np.sin(3 * times),
                     lambda tt: 26 + 18 * np.abs(np.sin(2 * np.pi * 2.6 * tt)), 0.6)
    teeth = hiss(rng, length, _curve(t, press ** 1.5), lambda times: 3600 + 900 * np.sin(2 * np.pi * 2.6 * times) ** 2, 0.25)
    out += strain * 0.8 + teeth * 0.5
    for at in (0.3, 0.71, 0.95):
        add(out, joint(rng) * 0.4, at)
    return out


def mora_hit(variant):
    def make(rng):
        length = 0.5
        t = seconds(length)
        top = 2600 + 500 * variant
        whistle = np.interp(t, (0, 0.04, 0.18, 0.5), (1900, top, top * 0.85, 1400))
        envelope = np.clip(t / 0.004, 0, 1) * np.exp(-t / (0.09 + 0.03 * variant))
        shriek = band(rng.standard_normal(len(t)), 300, 14000)
        sharp = shape(shriek, sweep_band(lambda times: np.interp(times, t, whistle), 0.05)) * envelope
        out = sharp * 1.5 + hiss(rng, length, _curve(t, envelope), lambda _times: 5000 - 800 * variant, 0.4) * 0.7
        out += whisper(rng, length, _curve(t, envelope), lambda _times: 900, lambda _times: 2300, lambda tt: np.full(len(tt), 60.0), 0.3) * 0.5
        add(out, swish(rng, 0.25, 0.04, 2000, 6000) * 0.4, 0.0)
        return out

    return make


def mora_death(rng):
    """The hiss runs out and falls apart into hair: strands slipping loose and drifting down in a dry rustle."""
    length = 1.5
    t = seconds(length)
    fading = np.clip(t / 0.01, 0, 1) * np.exp(-t / 0.28)
    out = hiss(rng, length, _curve(t, fading), lambda times: 5200 * np.exp(-times * 1.8) + 1500, 0.35)
    out += whisper(rng, length, _curve(t, fading), lambda times: 800 - 300 * np.clip(times, 0, 1), lambda times: 2200 - 700 * np.clip(times, 0, 1),
                   lambda tt: 40 * np.exp(-tt * 2) + 8, 0.3) * 0.8
    add(out, burst(rng, 0.3, 40, 300, 0.05) * 0.6, 0.38)
    loose = np.clip((t - 0.25) / 0.3, 0, 1) * np.exp(-np.clip(t - 0.6, 0, None) / 0.35)
    out += hair(rng, length, _curve(t, loose), 2200) * 0.8

    def strand(r, _index):
        size = r.uniform(0.04, 0.14)
        centre = r.uniform(3000, 9000)
        slip = shape(band(noise(r, size), 2000, 14000), sweep_band(lambda times: centre * (1 - times), 0.3))
        return slip * hump(size, size * 0.3) * r.uniform(0.3, 1.0)

    out += grains(rng, length, density_times(rng, length, 30, _curve(t, loose)), strand) * 0.35
    add(out, joint(rng) * 0.5, 0.42)
    add(out, joint(rng) * 0.3, 0.55)
    return ramp_out(out, 0.3)


def impact_hair(rng):
    """Shot into thin flesh under a mass of hair: a soft thud, a spray of strands, a short swish."""
    length = 0.4
    t = seconds(length)
    thud = np.sin(phase(70 + 80 * np.exp(-t * 60))) * np.exp(-t / 0.03) * np.clip(t / 0.001, 0, 1)
    slap = burst(rng, length, 300, 2500, 0.01)
    pellets = grains(rng, length, np.sort(rng.uniform(0, 0.014, 10)), lambda r, _index: burst(r, 0.03, 800, 6000, 0.004) * r.uniform(0.4, 1.0))
    return thud * 1.2 + burst(rng, length, 50, 350, 0.03) * 0.8 + slap * 0.6 + pellets * 0.5 + swish(rng, length, 0.04, 2500, 7000) * 0.6
