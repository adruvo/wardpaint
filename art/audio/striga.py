"""The striga: a tall hunched witch in linen and indigo with a distaff. Dry muttering breath that
never makes words, heavy folk cloth, a creaking distaff, ash, and a curse that lands with a hollow
thump and a violet fizz."""

import numpy as np

from synth import (
    add, band, burst, creak, crunch_grain, density_times, grains, hump, phase, ramp_out, seconds, shape,
    soft_clip, sweep_band,
)
from bubak import wrong_breath
from wards import crackles, flutter

DISTAFF = ((240, 0.07, 1.0), (410, 0.05, 0.7), (730, 0.04, 0.45), (1460, 0.03, 0.25))


def mutter(rng, length, base, envelope, rate=7.0):
    """Muttering without words: a dry whispered breath whose two formants hop between vowel-like
    places a few times a second, with the breath gated into syllables."""
    t = seconds(length)
    steps = rng.uniform(0, 1, int(length * rate) + 2)
    vowel = np.interp(t * rate, np.arange(len(steps)), steps)
    first = lambda times: base * (0.75 + 0.6 * np.interp(times * rate, np.arange(len(steps)), steps))
    second = lambda times: base * (2.1 + 1.2 * (1 - np.interp(times * rate, np.arange(len(steps)), steps)))
    syllables = np.clip(np.sin(phase(np.full(len(t), rate) * (0.85 + 0.3 * vowel))) * 1.6 + 0.4, 0, 1) ** 1.5
    breath = wrong_breath(rng, length, lambda times: np.interp(times, t, envelope(t) * syllables), first, second,
                          lambda times: np.full(len(times), 22.0), 0.0061)
    lips = grains(rng, length, density_times(rng, length, 14, envelope), crunch_grain(1500, 6000, 0.0005, 0.0015))
    return breath + band(lips, 1200, 7000) * 0.06


def cloth(rng, length, envelope, low=180, high=5200):
    """Heavy linen and wool moving: a soft broadband rush whose colour moves with speed, plus
    the occasional fold catching."""
    t = seconds(length)
    speed = envelope(t)
    rush = shape(band(rng.standard_normal(len(t)), low, high), sweep_band(lambda times: low * 2 + high * 0.4 * np.interp(times, t, speed), 0.9))
    folds = grains(rng, length, density_times(rng, length, 60, envelope), crunch_grain(400, 2600, 0.002, 0.008))
    return rush * speed * (0.6 + 0.4 * flutter(rng, length, 6, 30)) + folds * 0.3


def ash(rng, length, envelope, rate=1600):
    """Dry ash and old skin flaking off: a fine papery crackle with a grey breathy puff."""
    flakes = grains(rng, length, density_times(rng, length, rate, envelope), crunch_grain(2500, 11000, 0.0004, 0.0016))
    t = seconds(length)
    puff = band(rng.standard_normal(len(t)), 900, 7000) * envelope(t)
    return flakes * 0.7 + puff * 0.18


def _distaff(rng, length, rate, envelope):
    return creak(rng, length, rate, envelope, DISTAFF, 0.3)


def _cough(rng, length, base):
    """A short dry rasp that ends in a cough of ash."""
    rasp = wrong_breath(rng, length, lambda t: np.clip(t / 0.006, 0, 1) * np.exp(-t / 0.09), lambda times: base - 300 * times,
                        lambda times: base * 2.4 - 500 * times, lambda t: np.full(len(t), 48.0), 0.0042)
    return rasp + ash(rng, length, lambda t: np.exp(-((t - 0.09) / 0.05) ** 2), 2400) * 0.8


def _violet(rng, length, envelope):
    """The curse's lingering fizz: narrow high hiss bands that wander, beating against each other."""
    t = seconds(length)
    out = np.zeros(len(t))
    for centre, rate in ((2900, 3.1), (4300, 4.7), (6100, 6.3)):
        wander = centre * (1 + 0.08 * np.sin(phase(np.full(len(t), rate)) + rng.uniform(0, 6.3)))
        out += shape(rng.standard_normal(len(t)), sweep_band(lambda times, w=wander: np.interp(times, t, w), 0.08))
    sparkle = crackles(rng, length, 70, envelope) * 0.35
    return out * envelope(t) * 0.5 + sparkle


def striga_idle(variant):
    def make(rng):
        length = 1.6
        base = 520 * (1.0 + 0.1 * variant)
        peak = 0.5 + 0.15 * variant
        talk = mutter(rng, length, base, lambda times: 0.1 + 0.9 * np.where(
            times < peak, np.clip(times / peak, 0, 1) ** 1.3, np.clip((length - times) / (length - peak), 0, 1) ** 1.4))
        wood = _distaff(rng, length, lambda t: 9 + 10 * np.sin(np.pi * t / length + variant) ** 2,
                        lambda t: 0.25 + 0.75 * np.exp(-((t - 0.3 - 0.8 * variant) / 0.2) ** 2))
        rustle = cloth(rng, length, lambda times: 0.08 + 0.12 * np.sin(np.pi * times / length) ** 2)
        return talk + band(wood, 150, 3000) * 0.12 + rustle * 0.3

    return make


def striga_alert(rng):
    """A sharp intake through the teeth, then a long spitting hiss."""
    length = 0.6
    intake = wrong_breath(rng, 0.2, lambda t: np.clip(t / 0.18, 0, 1) ** 2 * (t < 0.19), lambda times: 900 + 2500 * times,
                          lambda times: 2400 + 3000 * times, lambda t: 60 + 200 * t, 0.0035)
    out = np.zeros(len(seconds(length)))
    add(out, intake * 0.8, 0.0)
    hiss = wrong_breath(rng, 0.42, lambda t: np.clip(t / 0.01, 0, 1) * np.exp(-t / 0.16), lambda times: 3400 - 900 * times,
                        lambda times: 5200 - 1200 * times, lambda t: np.full(len(t), 85.0), 0.0029)
    add(out, hiss * 1.3, 0.18)
    add(out, cloth(rng, 0.3, lambda t: np.exp(-t / 0.08)) * 0.5, 0.17)
    return ramp_out(out, 0.05)


def striga_windup(rng):
    """A rising incantation breath, muttering faster and higher, crackle gathering in her hand,
    cut off dead at the throw."""
    length = 0.6
    t = seconds(length)
    swell = np.clip(t / 0.55, 0, 1) ** 1.8 * np.clip((0.585 - t) / 0.015, 0, 1)
    talk = mutter(rng, length, 600, lambda times: np.interp(times, t, swell), 16.0)
    rise = wrong_breath(rng, length, lambda times: np.interp(times, t, swell), lambda times: 500 + 1500 * (times / 0.6) ** 1.6,
                        lambda times: 1500 + 2600 * (times / 0.6) ** 1.6, lambda times: 30 + 90 * times / 0.6, 0.0037)
    gather = crackles(rng, length, 260, lambda times: np.clip(times / 0.55, 0, 1) ** 2 * (times < 0.585))
    fizz = _violet(rng, length, lambda times: np.clip(times / 0.55, 0, 1) ** 3 * (times < 0.585))
    mix = talk * 0.8 + rise * 1.3 + gather * 0.6 + fizz * 0.5
    return soft_clip(mix / np.max(np.abs(mix)) * 1.4, 1.3)


def striga_attack(rng):
    """The sleeve whips through the air and the bolt leaves her fingers with a tearing hiss."""
    length = 0.4
    t = seconds(length)
    speed = hump(length, 0.09, 1.5, 2.2)
    whoosh = cloth(rng, length, lambda times: np.interp(times, t, speed), 150, 6000) * 1.2
    bolt = np.zeros(len(t))
    tear = shape(rng.standard_normal(len(seconds(0.3))), sweep_band(lambda times: 6500 - 9000 * times, 0.25))
    add(bolt, tear * np.exp(-seconds(0.3) / 0.09) * 0.9, 0.08)
    add(bolt, _violet(rng, 0.3, lambda times: np.exp(-times / 0.1)) * 0.7, 0.09)
    return whoosh + bolt + burst(rng, length, 70, 400, 0.025) * 0.25


def striga_hit(variant):
    def make(rng):
        length = 0.42
        out = burst(rng, length, 60, 500, 0.03) * 0.7
        add(out, _cough(rng, 0.38, 800 + 180 * variant), 0.008)
        add(out, cloth(rng, 0.25, lambda t: np.exp(-t / 0.05)) * 0.4, 0.0)
        return ramp_out(out, 0.05)

    return make


def striga_death(rng):
    """A long rasping exhale that dries into ash, the body crumbling, and the cloth falling in on
    itself with a soft heavy flop at the end."""
    length = 1.4
    t = seconds(length)
    exhale = wrong_breath(rng, 1.0, lambda tt: np.clip(tt / 0.03, 0, 1) * np.exp(-tt / 0.35), lambda times: 950 - 600 * times,
                          lambda times: 2300 - 1100 * times, lambda tt: 40 - 25 * tt, 0.0052)
    out = np.zeros(len(t))
    add(out, exhale * 1.2, 0.0)
    out += ash(rng, length, lambda times: np.clip((times - 0.2) / 0.3, 0, 1) * np.exp(-np.clip(times - 0.6, 0, None) / 0.35), 3000) * 0.9
    out += cloth(rng, length, lambda times: 0.15 + 0.85 * np.exp(-((times - 0.85) / 0.18) ** 2), 120, 4000) * 0.6
    add(out, burst(rng, 0.4, 40, 260, 0.06) * 1.1, 0.95)
    add(out, _distaff(rng, 0.3, lambda tt: 60 - 120 * tt, lambda tt: np.exp(-tt / 0.08)) * 0.5, 0.7)
    return ramp_out(out, 0.25)


def striga_leap(rng):
    """Skirts and scarf thrown open: a heavy cloth flap and the rush of air past her."""
    length = 0.5
    t = seconds(length)
    flap = burst(rng, length, 90, 1200, 0.04) * 0.8
    add(flap, burst(rng, 0.3, 120, 1500, 0.03) * 0.5, 0.11)
    rush = cloth(rng, length, lambda times: np.interp(times, t, hump(length, 0.22, 1.5, 1.6)), 200, 7000)
    return flap + rush


def curse_burst(rng):
    """The bolt bursting on the ground or a wall: a hollow thump, then a violet fizz that hangs on."""
    length = 0.8
    t = seconds(length)
    hollow = np.sin(phase(70 + 120 * np.exp(-t * 40))) * np.exp(-t / 0.07) * 0.9
    thump = burst(rng, length, 50, 600, 0.035) * 0.8
    fizz = _violet(rng, length, lambda times: np.clip(times / 0.02, 0, 1) * np.exp(-times / 0.3))
    return ramp_out(hollow + thump + fizz * 0.8, 0.12)


def impact_ash(variant):
    def make(rng):
        """A bullet, pellet or nail into her: a dry papery thud and a puff of ash and cloth."""
        length = 0.3
        thud = burst(rng, length, 55, 320, 0.03 + 0.008 * variant) * 1.4
        paper = grains(rng, length, np.sort(rng.uniform(0, 0.012, 10)), crunch_grain(1200, 7000, 0.0006, 0.002))
        puff = ash(rng, length, lambda t: np.clip(t / 0.01, 0, 1) * np.exp(-t / (0.06 + 0.02 * variant)), 1800)
        return ramp_out(thud + paper * 0.8 + puff * 0.7, 0.04)

    return make


def axe_hit_ash(rng):
    """The axe through her cloth and dry body: a heavy chop, cloth tearing, and ash bursting out."""
    length = 0.4
    chop = burst(rng, length, 50, 450, 0.035) * 1.3
    tear = grains(rng, length, density_times(rng, length, 700, lambda t: np.exp(-t / 0.04)), crunch_grain(600, 4000, 0.001, 0.004))
    puff = ash(rng, length, lambda t: np.clip(t / 0.015, 0, 1) * np.exp(-t / 0.1), 2200)
    return ramp_out(chop + tear * 0.7 + puff * 0.8, 0.05)
