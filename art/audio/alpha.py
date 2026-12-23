"""The alpha wolf: the wolf's voice from a bigger chest and a longer muzzle. Every vowel sits
lower (DEEP scales the formants), the pitch is a fourth to a fifth under the pack's, and his
breath steams: a huff of air on the out-breath."""

import numpy as np

from player import snow_crunch
from synth import (
    add, band, burst, hump, impulse_response, phase, ramp_out, reverb, samples, seconds, shape,
    silence, soft_clip, strike, sweep_band,
)
from wolf import HOWL_VOWEL, SNARL_VOWEL, TEETH, YELP_VOWEL, canine

DEEP = 0.78


def deep(vowel):
    return tuple((freq * DEEP, width * DEEP, gain) for freq, width, gain in vowel)


HOWL = deep(HOWL_VOWEL)
SNARL = deep(SNARL_VOWEL)
YELP = deep(YELP_VOWEL)
BARK = deep(((820, 200, 1.0), (1450, 240, 0.6), (2700, 350, 0.25)))


def _growl(rng, length, pitch, wobble, breath=0.9):
    """A rolling chest growl: a low wandering pitch with period doubling."""
    t = seconds(length)
    freq = pitch * (1 + 0.1 * band(rng.standard_normal(len(t)), 0.5, 10, 1) / 0.05 * wobble)
    return canine(rng, np.clip(freq, 30, 300), SNARL, breath, sub=1.0, tilt=1.0, limit=5000)


def _huff(rng, length, at, size):
    """Breath pushed out through the nose into the frost."""
    t = seconds(length)
    air = band(rng.standard_normal(len(t)), 250, 2400) * np.exp(-((t - at) / 0.09) ** 2)
    return air * size


def alpha_idle(variant):
    def make(rng):
        length = 1.8
        t = seconds(length)
        out_breath = np.clip(np.sin(np.pi * t / 1.15), 0, 1) ** 1.5 * (t < 1.15)
        in_breath = np.clip(np.sin(np.pi * (t - 1.25) / 0.5), 0, 1) * (t > 1.25) * (t < 1.75)
        pitch = 54.0 + 6.0 * variant - 6.0 * t / length
        growl = _growl(rng, length, np.full(len(t), pitch), 0.8) * (out_breath * 0.9 + in_breath * 0.35)
        huff = _huff(rng, length, 1.05 + 0.08 * variant, 0.2)
        return band(growl, 45, 6000) + huff

    return make


def alpha_alert(rng):
    length = 0.6
    t = seconds(length)
    freq = 330 * np.exp(-t * 3.0) + 85
    bark = canine(rng, freq, BARK, 1.0, sub=0.6, tilt=1.1) * np.clip(t / 0.008, 0, 1) * np.exp(-t / 0.1)
    chest = burst(rng, length, 50, 260, 0.06) * 0.8
    yard = impulse_response(rng, 0.7, 0.7, 0.35, low=80, high=5500)
    return reverb(bark + chest, yard, 0.25)[: len(t)]


def alpha_windup(rng):
    """A deep snarl that swells for the whole wind-up and opens to bare teeth at the end."""
    length = 0.55
    t = seconds(length)
    swell = np.clip(t / 0.5, 0, 1) ** 1.5 * np.clip((0.54 - t) / 0.02, 0, 1)
    pitch = 68 + 40 * t / length
    snarl = _growl(rng, length, pitch, 1.4)
    opened = shape(snarl, sweep_band(lambda times: 450 + 700 * times / length, 1.0))
    teeth = band(rng.standard_normal(len(t)), 2500, 8000) * (0.5 + 0.5 * np.abs(np.sin(phase(pitch) / 2)) ** 4)
    throat = snarl * 0.6 + opened * 0.9
    return (soft_clip(throat / np.max(np.abs(throat)) * 1.8, 1.5) + teeth / np.std(teeth) * 0.03) * swell


def alpha_attack(rng):
    length = 0.45
    t = seconds(length)
    lunge = shape(band(rng.standard_normal(len(t)), 120, 7000),
                  sweep_band(lambda times: 380 + 1400 * np.clip(times / 0.16, 0, 1), 0.6))
    out = lunge * hump(length, 0.13, 1.5, 4) * 0.5
    low_teeth = tuple((freq * 0.8, t60 * 1.3, amp) for freq, t60, amp in TEETH)
    for at, size in ((0.18, 1.0), (0.24, 0.5)):
        clack = strike(rng, 0.14, low_teeth, 0.00015) + strike(rng, 0.14, ((300, 0.05, 1.0), (720, 0.04, 0.5)),
                                                                0.001) * 0.7
        add(out, clack * size, at)
    huff = canine(rng, np.full(len(t), 80.0), SNARL, 1.2, sub=0.8) * hump(length, 0.16, 0.6, 2) * 0.4
    return out + huff + burst(rng, length, 40, 200, 0.08) * 0.4


def alpha_hit(variant):
    def make(rng):
        length = 0.5
        t = seconds(length)
        top = 760 + 120 * variant
        freq = np.interp(t, (0, 0.04, 0.18, 0.5), (560, top, 460, 260))
        yelp = canine(rng, freq, YELP, 0.5, tilt=1.2) * np.clip(t / 0.008, 0, 1) * np.exp(-t / 0.12)
        snarl = _growl(rng, length, 82.0, 1.2) * hump(length, 0.2, 1.5, 2) * 0.55
        return yelp + snarl + burst(rng, length, 40, 240, 0.03) * 0.8

    return make


def alpha_death(rng):
    length = 1.8
    t = seconds(length)
    out = silence(length)
    first = np.interp(t, (0, 0.06, 0.4), (600, 820, 420))
    add(out, canine(rng, first, YELP, 0.5, tilt=1.2) * np.clip(t / 0.01, 0, 1) * np.exp(-t / 0.16), 0.0)
    whine_t = seconds(0.75)
    whine = canine(rng, 470 * np.exp(-whine_t * 1.6), YELP, 0.7, tilt=1.5) * hump(0.75, 0.08, 1, 1.4) * 0.4
    add(out, whine, 0.38)
    fall = snow_crunch(rng, 0.5, ((0.02, 0.04, 1.0), (0.12, 0.06, 0.6)), 2500) * 0.35 + burst(rng, 0.5, 30, 200, 0.09) * 2.2
    add(out, fall, 0.62)
    last = canine(rng, np.full(samples(0.7), 52.0), SNARL, 2.0, sub=0.6) * hump(0.7, 0.1, 0.7, 1.5) * 0.3
    add(out, last, 1.05)
    return ramp_out(out, 0.25)


def _howl_pitch(t, base, top, length):
    climb = base + (top - base) * np.clip(t / 0.6, 0, 1) ** 0.6
    fall = np.clip((t - (length - 0.9)) / 0.9, 0, 1) ** 1.6 * (top - base * 0.8)
    vibrato = 1 + 0.012 * np.sin(2 * np.pi * 4.4 * t) * np.clip((t - 0.7) / 0.5, 0, 1)
    return (climb - fall) * vibrato


def alpha_howl(rng):
    """The call to the pack: low, long and level, one held note that carries over the valley."""
    length = 2.8
    t = seconds(length)
    lead = canine(rng, _howl_pitch(t, 210, 360, length), HOWL, 0.2, sub=0.15, tilt=1.9)
    lead *= np.clip(t / 0.22, 0, 1) * np.clip((length - 0.1 - t) / 0.6, 0, 1)
    chest = canine(rng, _howl_pitch(t, 105, 180, length), SNARL, 0.15, tilt=1.6) * 0.18
    chest *= np.clip(t / 0.3, 0, 1) * np.clip((length - 0.4 - t) / 0.6, 0, 1)
    dry = band(lead + chest, 90, 6500)
    valley = impulse_response(rng, 2.6, 2.8, 1.1, early=((0.26, 0.2), (0.47, 0.14), (0.8, 0.08)), low=80,
                              high=4500)
    return ramp_out(reverb(dry, valley, 0.5)[: len(t)], 0.45)

