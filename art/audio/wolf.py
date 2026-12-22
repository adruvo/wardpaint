"""Wolves: a voiced throat through a long muzzle, with breath, rasp and paws in snow."""

import numpy as np

from player import snow_crunch
from synth import (
    add, band, burst, formants, hump, impulse_response, make_loop, phase, ramp_out, reverb, samples,
    seconds, shape, silence, soft_clip, strike, sweep_band, voice,
)

HOWL_VOWEL = ((620, 160, 1.0), (1250, 200, 0.5), (2750, 300, 0.18), (3900, 400, 0.08))
SNARL_VOWEL = ((480, 220, 1.0), (1150, 260, 0.7), (2350, 350, 0.4), (3600, 500, 0.2))
YELP_VOWEL = ((700, 200, 1.0), (1950, 260, 0.6), (3000, 400, 0.25))
TEETH = ((2240, 0.03, 1.0), (3710, 0.022, 0.7), (5150, 0.015, 0.5), (7300, 0.01, 0.3))


def canine(rng, freq, vowel, breath, sub=0.0, tilt=1.5, limit=8000):
    """Glottal source (with jitter) plus breath noise, through a muzzle-shaped vocal tract."""
    wander = 1 + 0.012 * np.cumsum(rng.standard_normal(len(freq))) / np.sqrt(len(freq))
    source = voice(freq * wander, tilt=tilt, limit=limit, sub=sub)
    return formants(source + rng.standard_normal(len(freq)) * breath, vowel)


def _howl_pitch(t, base, rise_to, top):
    climb = base + (rise_to - base) * np.clip(t / 0.45, 0, 1) ** 0.7
    drift = (top - rise_to) * np.clip((t - 0.45) / 1.2, 0, 1)
    fall = np.clip((t - 1.75) / 0.75, 0, 1) ** 1.5 * (top - base * 0.85)
    vibrato = 1 + 0.014 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.5) / 0.4, 0, 1)
    return (climb + drift - fall) * vibrato


def wolf_howl(rng):
    length = 2.5
    t = seconds(length)
    lead = canine(rng, _howl_pitch(t, 330, 525, 560), HOWL_VOWEL, 0.25, tilt=2.0)
    lead *= hump(length, 0.5, 0.8, 1.4) * np.clip(t / 0.18, 0, 1)
    other = canine(rng, _howl_pitch(np.clip(t - 0.7, 0, None), 300, 470, 495), HOWL_VOWEL, 0.3, tilt=2.1)
    other *= np.clip((t - 0.7) / 0.4, 0, 1) * np.clip((length - t) / 0.7, 0, 1) * 0.35
    dry = band(lead + other, 150, 7000)
    valley = impulse_response(rng, 2.0, 2.2, 0.9, early=((0.21, 0.15), (0.38, 0.1)), low=100, high=5000)
    return ramp_out(reverb(dry, valley, 0.45)[: len(t)], 0.4)


def _growl_source(rng, length, pitch, wobble):
    t = seconds(length)
    freq = pitch * (1 + 0.08 * band(rng.standard_normal(len(t)), 0.5, 12, 1) / 0.05 * wobble)
    return canine(rng, np.clip(freq, 40, 400), SNARL_VOWEL, 0.9, sub=0.8, tilt=1.1, limit=6000)


def wolf_growl(rng):
    """Two breaths per loop: a rolling growl out, a rasping catch in."""
    length, blend = 2.0, 0.5
    total = length + blend
    t = seconds(total)
    cycle = (t % 1.0)
    breath = np.where(cycle < 0.72, 0.55 + 0.45 * np.sin(np.pi * cycle / 0.72), 0.3 + 0.1 * np.sin(np.pi * (cycle - 0.72) / 0.28))
    pitch = np.where(cycle < 0.72, 72.0, 95.0)
    growl = _growl_source(rng, total, band(pitch, 0, 8, 1), 1.0) * breath
    return make_loop(band(growl, 60, 7000), length, blend)


def wolf_alert(rng):
    length = 0.5
    t = seconds(length)
    freq = 560 * np.exp(-t * 3.5) + 120
    bark = canine(rng, freq, ((820, 200, 1.0), (1450, 240, 0.6), (2700, 350, 0.25)), 1.2, sub=0.3, tilt=1.2)
    bark *= np.clip(t / 0.006, 0, 1) * np.exp(-t / 0.07)
    out = bark + burst(rng, length, 600, 5000, 0.01) * 0.4
    yard = impulse_response(rng, 0.6, 0.6, 0.3, low=100, high=6000)
    return reverb(out, yard, 0.2)[: len(t)]


def wolf_windup(rng):
    """A snarl that rises and opens: lips back, teeth hiss, the throat louder every moment."""
    length = 0.5
    t = seconds(length)
    swell = np.clip(t / 0.46, 0, 1) ** 1.6 * np.clip((0.49 - t) / 0.02, 0, 1)
    snarl = _growl_source(rng, length, 95 + 50 * t / 0.5, 1.6)
    opened = shape(snarl, sweep_band(lambda times: 600 + 900 * times / 0.5, 1.0))
    teeth = band(rng.standard_normal(len(t)), 3000, 9000) * (0.5 + 0.5 * np.abs(np.sin(phase(95 + 50 * t / 0.5) / 2)) ** 4)
    throat = snarl * 0.6 + opened * 0.8
    return (soft_clip(throat / np.max(np.abs(throat)) * 1.6, 1.4) + teeth * 0.1 / np.std(teeth) * 0.3) * swell


def wolf_attack(rng):
    length = 0.4
    t = seconds(length)
    lunge = shape(band(rng.standard_normal(len(t)), 200, 8000), sweep_band(lambda times: 500 + 1800 * np.clip(times / 0.15, 0, 1), 0.6))
    lunge *= hump(length, 0.12, 1.5, 4) * 0.5
    out = lunge
    for at, size in ((0.16, 1.0), (0.215, 0.45)):
        clack = strike(rng, 0.12, TEETH, 0.00012) + strike(rng, 0.12, ((420, 0.04, 1.0), (980, 0.03, 0.5)), 0.0008) * 0.5
        add(out, clack * size, at)
    huff = canine(rng, np.full(len(t), 110.0), SNARL_VOWEL, 1.2, sub=0.6) * hump(length, 0.14, 0.6, 2) * 0.35
    return out + huff


def wolf_hit(variant):
    def make(rng):
        length = 0.5
        t = seconds(length)
        top = 1150 + 180 * variant
        freq = np.interp(t, (0, 0.04, 0.16, 0.5), (850, top, 700, 420))
        yelp = canine(rng, freq, YELP_VOWEL, 0.4, tilt=1.3) * np.clip(t / 0.008, 0, 1) * np.exp(-t / 0.11)
        snarl = _growl_source(rng, length, 115.0, 1.0) * hump(length, 0.22, 1.5, 2) * 0.45
        return yelp + snarl + burst(rng, length, 60, 300, 0.025) * 0.7

    return make


def wolf_death(rng):
    length = 1.5
    t = seconds(length)
    out = silence(length)
    first = np.interp(t, (0, 0.05, 0.3), (900, 1250, 650))
    add(out, canine(rng, first, YELP_VOWEL, 0.4, tilt=1.3) * np.clip(t / 0.008, 0, 1) * np.exp(-t / 0.13), 0.0)
    for at, top in ((0.42, 720), (0.62, 640), (0.8, 560)):
        wt = seconds(0.2)
        whine = canine(rng, top * np.exp(-wt * 1.8), YELP_VOWEL, 0.6, tilt=1.6) * hump(0.2, 0.04, 1, 1.5) * 0.35
        add(out, whine, at)
    add(out, snow_crunch(rng, 0.4, ((0.02, 0.03, 1.0), (0.1, 0.05, 0.5)), 4000) * 0.7 + burst(rng, 0.4, 40, 260, 0.06) * 1.3, 0.36)
    last = canine(rng, np.full(samples(0.5), 70.0), SNARL_VOWEL, 2.0, sub=0.5) * hump(0.5, 0.08, 0.7, 1.5) * 0.3
    add(out, last, 0.95)
    return ramp_out(out, 0.2)


def wolf_step(rng):
    length = 0.25
    out = silence(length)
    for at, size in ((0.0, 1.0), (rng.uniform(0.035, 0.06), 0.7)):
        paw = snow_crunch(rng, 0.12, ((0.012, 0.01, 1.0),), 2200) * 0.6 + burst(rng, 0.12, 60, 300, 0.015) * 0.6
        add(out, paw * size, at)
    add(out, strike(rng, 0.05, ((3200, 0.01, 1.0), (5400, 0.008, 0.5)), 0.0001) * 0.05, 0.005)
    return out
