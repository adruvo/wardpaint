"""The bubák: a straw bogeyman on a rope frame. Dry straw, creaking rope, and breath that is wrong."""

import numpy as np
from scipy.signal import lfilter

from synth import (
    add, band, burst, creak, crunch_grain, density_times, grains, hump, phase, ramp_out, samples, seconds,
    shape, soft_clip, sweep_band,
)
from wards import crackles, flutter, roar

ROPE = ((310, 0.06, 1.0), (520, 0.05, 0.8), (880, 0.04, 0.5), (1790, 0.025, 0.3))
STRAW_BAND = (1800, 10000)


def straw(rng, length, rate, envelope):
    """Stems cracking and rubbing: granular crunch plus a dry rustle bed."""
    stems = grains(rng, length, density_times(rng, length, rate, envelope), crunch_grain(*STRAW_BAND, 0.0008, 0.004))
    t = seconds(length)
    rustle = band(rng.standard_normal(len(t)), 2200, 9000) * envelope(t) * (0.4 + 0.6 * flutter(rng, length, 8, 40))
    return stems + rustle * 0.12


def wrong_breath(rng, length, envelope, first, second, ring_hz, hollow=0.0047):
    """Breath through a body that is not a throat: narrow drifting formants, a ring rasp, a hollow comb."""
    t = seconds(length)
    air = rng.standard_normal(len(t))
    voiced = shape(air, lambda times, freqs: (np.exp(-0.5 * (np.log((freqs + 1) / first(times)) / 0.09) ** 2)
                                               + 0.7 * np.exp(-0.5 * (np.log((freqs + 1) / second(times)) / 0.07) ** 2)
                                               + 0.15 * np.exp(-0.5 * (np.log((freqs + 1) / 3100) / 0.3) ** 2)))
    rasp = np.abs(np.sin(phase(ring_hz(t)) / 2)) ** 5
    rough = voiced * (0.35 + 0.9 * rasp)
    delay = samples(hollow)
    hollowed = lfilter([1.0], np.concatenate([[1.0], np.zeros(delay - 1), [-0.55]]), rough)
    return band(hollowed, 120, 9000) * envelope(t)


def _rope(rng, length, rate, envelope):
    return creak(rng, length, rate, envelope, ROPE, 0.35)


def bubak_idle(variant):
    def make(rng):
        length = 1.5
        shift = 1.0 + 0.12 * variant
        rustle = straw(rng, length, 120, lambda times: 0.3 + 0.5 * np.sin(np.pi * times / 1.5) ** 2)
        rope = _rope(rng, length, lambda t: 18 + 14 * np.sin(np.pi * t / 1.5) * shift, lambda t: 0.4 + 0.6 * np.sin(np.pi * t / 1.5))
        breath = wrong_breath(rng, length, lambda _t: hump(length, 0.55 + 0.2 * variant, 1.5, 1.2),
                              lambda times: 720 * shift - 260 * times / 1.5, lambda times: 1650 * shift + 500 * times / 1.5,
                              lambda t: np.full(len(t), 27.0 * shift))
        return rustle * 0.5 + rope * 0.35 + breath

    return make


def bubak_alert(rng):
    length = 1.0
    out = straw(rng, length, 2500, lambda times: np.exp(-times / 0.08)) * 0.8
    gasp = wrong_breath(rng, 0.42, lambda t: np.clip(t / 0.4, 0, 1) ** 3 * (t < 0.4), lambda times: 500 + 900 * times,
                        lambda times: 1500 + 2200 * times, lambda t: 40 + 60 * t)
    add(out, gasp * 1.4, 0.06)
    add(out, _rope(rng, 0.3, lambda t: 90 - 200 * t, lambda t: np.exp(-t / 0.1)) * 0.6, 0.0)
    hiss = wrong_breath(rng, 0.4, lambda t: np.exp(-t / 0.12), lambda times: 2600 - 1200 * times, lambda times: 3800 - 900 * times,
                        lambda t: np.full(len(t), 70.0), 0.0031)
    add(out, hiss * 0.8, 0.5)
    return out


def bubak_windup(rng):
    """A rising rasping inhale that stops dead, over a tightening rope and straw bunching up."""
    length = 0.6
    t = seconds(length)
    swell = np.clip(t / 0.54, 0, 1) ** 2.2 * np.clip((0.585 - t) / 0.02, 0, 1)
    inhale = wrong_breath(rng, length, lambda tt: np.interp(tt, t, swell), lambda times: 420 + 900 * (times / 0.6) ** 1.5,
                          lambda times: 1200 + 1700 * (times / 0.6) ** 1.5, lambda tt: 38 + 70 * tt / 0.6)
    tight = _rope(rng, length, lambda tt: 30 + 220 * tt / 0.6, lambda tt: 0.2 + 0.8 * tt / 0.6)
    bunch = straw(rng, length, 1800, lambda times: 0.2 + 0.8 * np.clip(times / 0.55, 0, 1) * (times < 0.585))
    rasp = inhale * 1.5 + tight * 0.45 + bunch * 0.5
    return soft_clip(rasp / np.max(np.abs(rasp)) * 1.4, 1.3)


def bubak_attack(rng):
    length = 0.35
    t = seconds(length)
    speed = hump(length, 0.1, 1.5, 2.5)
    swish = shape(band(rng.standard_normal(len(t)), 300, 11000), sweep_band(lambda times: 700 + 3200 * np.interp(times, t, speed), 0.5)) * speed**2
    grab = straw(rng, length, 3000, lambda times: np.exp(-((times - 0.12) / 0.03) ** 2))
    return swish + grab * 0.7 + burst(rng, length, 60, 300, 0.03) * 0.3


def bubak_hit(variant):
    def make(rng):
        length = 0.55
        out = straw(rng, length, 4000, lambda times: np.exp(-times / (0.05 + 0.02 * variant)))
        out += burst(rng, length, 70, 400, 0.03) * 0.8
        add(out, _rope(rng, 0.2, lambda t: 160 - 400 * t, lambda t: np.exp(-t / 0.05)) * 0.6, 0.01)
        choke = wrong_breath(rng, 0.3, lambda t: np.exp(-t / 0.07) * np.clip(t / 0.005, 0, 1), lambda times: 900 - 300 * variant * times,
                             lambda _times: 2100 + 400 * variant, lambda t: np.full(len(t), 55.0 + 20 * variant))
        add(out, choke * 0.9, 0.02)
        return out

    return make


def bubak_death(rng):
    length = 1.5
    t = seconds(length)
    out = straw(rng, length, 6000, lambda times: np.exp(-times / 0.12) + 0.3 * np.exp(-((times - 0.62) / 0.05) ** 2))
    add(out, burst(rng, 0.3, 50, 350, 0.05) * 1.3, 0.3)
    add(out, burst(rng, 0.3, 40, 260, 0.06) * 1.1, 0.62)
    last = wrong_breath(rng, 0.9, lambda tt: np.clip(tt / 0.05, 0, 1) * np.exp(-tt / 0.3), lambda times: 800 - 500 * times,
                        lambda times: 1900 - 900 * times, lambda tt: 30 - 15 * tt)
    add(out, last * 0.9, 0.02)
    catch = np.clip((t - 0.3) / 0.25, 0, 1) * np.exp(-np.clip(t - 0.6, 0, None) / 0.6)
    out += roar(rng, length, 1.0) * catch * 0.7
    out += crackles(rng, length, 90, lambda times: np.clip((times - 0.35) / 0.2, 0, 1)) * 0.6
    return ramp_out(out, 0.25)


def bubak_step(rng):
    length = 0.3
    shuffle = straw(rng, length, 600, lambda times: np.exp(-0.5 * ((times - 0.06) / 0.04) ** 2))
    pad = burst(rng, length, 50, 250, 0.03) * 0.7
    rope = _rope(rng, length, lambda t: 25 + 30 * t, lambda t: np.exp(-t / 0.1)) * 0.25
    return shuffle + pad + rope
