"""The vodník: a heavy water goblin in a soaked coat. Gurgles, drips, a drowned bellow, ceramic soul pots, water."""

import numpy as np

from synth import (
    RATE, add, band, burst, chime, crunch_grain, density_times, formants, grains, hump, noise, phase, ramp_in, ramp_out,
    seconds, shape, silence, soft_clip, strike, sweep_band, voice,
)
from wards import crackles, flutter

POT = ((1180, 0.35, 1.0), (2630, 0.22, 0.6), (3910, 0.15, 0.45), (5480, 0.1, 0.3), (7350, 0.06, 0.2))
LID = ((2050, 0.12, 1.0), (4420, 0.08, 0.5), (6900, 0.05, 0.3))
HUM = ((240, 80, 1.0), (1000, 200, 0.12), (2400, 300, 0.04))
BELLOW = ((380, 140, 1.0), (820, 180, 0.7), (2300, 350, 0.15))
GRUNT = ((450, 160, 1.0), (1000, 220, 0.5), (2500, 400, 0.1))


def bubble(freq, half, rise=0.15):
    """One bubble: a sine whose pitch rises as it rings down, like a bubble forming under water."""
    t = seconds(half * 8)
    return np.sin(phase(freq * (1 + rise * t / half))) * np.exp(-t * np.log(2) / half)


def bubbles(rng, length, rate, envelope, low, high, ring=3.0, rise=0.15):
    """Many bubbles at random sizes; small ones ring higher and shorter."""

    def make(r, _index):
        freq = np.exp(r.uniform(np.log(low), np.log(high)))
        return bubble(freq, r.uniform(0.6, 1.4) * ring / freq, rise) * r.uniform(0.2, 1.0) ** 1.5

    return grains(rng, length, density_times(rng, length, rate, envelope), make)


def drip(rng, _index=0):
    """A drop falling off the coat into a puddle: a tiny click and a fast rising plink."""
    freq = rng.uniform(1100, 3200)
    ring = bubble(freq, rng.uniform(4, 8) / freq, rng.uniform(0.5, 1.0))
    return add(ring, burst(rng, 0.01, 2000, 12000, 0.0006) * 0.3, 0.0) * rng.uniform(0.4, 1.0)


def slosh(rng, length, envelope):
    """Water moving in a soaked coat and a full belly: a wandering wet band and mid bubbles."""
    t = seconds(length)
    move = 0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(1.5, 3.0) * t + rng.uniform(0, 6))
    wash = shape(band(noise(rng, length), 120, 4000), sweep_band(lambda times: 350 + 900 * np.interp(times, t, move), 0.45))
    return wash * (0.3 + 0.7 * flutter(rng, length, 4, 20)) * envelope(t) + bubbles(rng, length, 120, envelope, 250, 1400) * 0.5


def drowned_voice(rng, freq, vowel, breath=0.4, drown=0.6):
    """A deep voice from a throat full of water: jittery glottal source, gurgle beating through it, muffled top."""
    length = len(freq) / RATE
    gargle = flutter(rng, length, 8, 28)
    source = voice(freq * (1 + 0.04 * (gargle - 0.5)), tilt=1.4, limit=5000, sub=0.5) + rng.standard_normal(len(freq)) * breath
    return band(formants(source, vowel) * (1 - drown + drown * gargle**2), 40, 2600)


def splash(rng, length, size=1.0, half=0.08):
    """Water hitting something: a broad wash of noise, a body thump and a spray of droplets falling after."""
    t = seconds(length)
    wash = shape(band(noise(rng, length), 150, 12000), sweep_band(lambda times: 2500 * np.exp(-times * 4) + 500, 0.9)) * np.exp(-t / half)
    spray = bubbles(rng, length, 600, lambda times: np.exp(-times / (half * 2.5)), 900, 4500, 4.0, 0.6)
    return ramp_in(wash, 0.002) + burst(rng, length, 40, 250, 0.03) * size * 0.8 + spray * 0.5


def pot_strike(rng, table, scale=1.0, hardness=0.00015):
    """Glazed earthenware struck: a pot or lid mode table, tuned by scale."""
    return strike(rng, 0.6, tuple((f * scale, t60, a) for f, t60, a in table), hardness)


def vodnik_idle(variant):
    def make(rng):
        length = 2.0
        t = seconds(length)
        pitch = np.full(len(t), 55.0 + 6 * variant) * (1 + 0.04 * np.sin(2 * np.pi * 0.4 * t))
        hum = drowned_voice(rng, pitch, HUM, 0.2, 0.5) * hump(length, 0.7 + 0.4 * variant, 1.3, 1.3)
        swell = hump(length, 0.6 + 0.6 * variant, 1, 1)
        throat = bubbles(rng, length, 50 + 20 * variant, lambda times: np.interp(times, t, swell), 120, 600, 4.0, 0.3)
        drops = grains(rng, length, np.sort(rng.uniform(0.05, 1.9, 4 + variant)), drip)
        return hum * 0.8 + throat * 0.2 + drops * 0.35 + slosh(rng, length, lambda tt: 0.15 + 0.1 * np.sin(np.pi * tt / length)) * 0.2

    return make


def vodnik_alert(rng):
    """A deep bellow through a throat full of water, gurgling, with spray off the lips."""
    length = 1.2
    t = seconds(length)
    pitch = np.interp(t, (0, 0.15, 0.6, 1.2), (70, 96, 88, 62))
    bellow = drowned_voice(rng, pitch, BELLOW, 0.5, 0.55) * np.clip(t / 0.05, 0, 1) * hump(length, 0.25, 0.8, 1.6)
    throat = bubbles(rng, length, 260, lambda times: np.exp(-times / 0.5), 150, 900, 4.0, 0.3)
    spray = band(noise(rng, length), 2500, 10000) * hump(length, 0.12, 1, 3) * 0.08
    return ramp_out(bellow + throat * 0.1 + spray, 0.25)


def vodnik_windup(rng):
    """A big gulping breath, water bubbling up through it louder every moment, cut off dead."""
    length = 0.7
    t = seconds(length)
    swell = np.clip(t / 0.58, 0, 1) ** 1.8 * np.clip((0.6 - t) / 0.01, 0, 1)
    inhale = shape(band(noise(rng, length), 150, 6000), sweep_band(lambda times: 300 + 1300 * np.clip(times / 0.6, 0, 1) ** 1.5, 0.5))
    rising = bubbles(rng, length, 700, lambda times: 0.2 + 0.8 * np.clip(times / 0.6, 0, 1), 150, 900, 4.0, 0.4)
    out = inhale * 0.6 + rising * 0.25
    for at, freq in ((0.1, 150), (0.27, 175), (0.43, 205)):
        gt = seconds(0.09)
        gulp = np.sin(phase(freq * (1 + 4 * gt))) * hump(0.09, 0.012, 1, 2) + burst(rng, 0.09, 80, 600, 0.015) * 0.5
        add(out, gulp * 0.9, at)
    hum = drowned_voice(rng, 70 + 40 * t / 0.6, GRUNT, 0.6, 0.7) * 0.35
    dense = (out + hum) * swell
    return soft_clip(dense / np.max(np.abs(dense)) * 1.5, 1.3) * np.clip((0.605 - t) / 0.005, 0, 1)


def vodnik_attack(rng):
    """Pressurised water spat out: a lip pop, then a hissing gush with a heavy low core."""
    length = 0.5
    t = seconds(length)
    pressure = np.clip((t - 0.01) / 0.02, 0, 1) * np.exp(-np.clip(t - 0.2, 0, None) / 0.08)
    jet = band(noise(rng, length), 700, 12000) * (0.5 + 0.5 * flutter(rng, length, 30, 120))
    core = band(noise(rng, length), 90, 700) * (0.4 + 0.6 * flutter(rng, length, 8, 30))
    fizz = bubbles(rng, length, 1500, lambda times: np.interp(times, t, pressure), 700, 3500, 3.0, 0.5)
    pop = burst(rng, length, 60, 400, 0.012) + burst(rng, length, 1000, 6000, 0.002) * 0.5
    return (jet * 0.35 + core * 0.7 + fizz * 0.4) * pressure + pop * 0.9


def vodnik_hook_windup(rng):
    """A wet rope whirled overhead faster and faster, the sodden sleeve flapping, drops flung off."""
    length = 0.7
    t = seconds(length)
    turns = np.cumsum(3.0 + 3.0 * t / length) / RATE
    passing = np.abs(np.sin(np.pi * turns)) ** 6
    whirl = shape(band(noise(rng, length), 200, 8000), sweep_band(lambda times: 500 + 1800 * np.interp(times, t, passing), 0.5))
    whirl *= passing * (0.4 + 0.6 * t / length)
    flap = band(noise(rng, length), 150, 2500) * np.abs(np.sin(np.pi * turns * 2 + 0.6)) ** 10 * (0.4 + 0.6 * t / length)
    drops = grains(rng, length, np.sort(rng.uniform(0.1, 0.65, 6)), drip)
    return ramp_in(whirl + flap * 0.6 + drops * 0.25, 0.05)


def vodnik_hook(rng):
    """The hook thrown: a heavy whoosh, the rope paying out, a hard snap at full length, spray off the rope."""
    length = 0.6
    t = seconds(length)
    throw = shape(band(noise(rng, length), 150, 9000), sweep_band(lambda times: 400 + 2500 * np.clip(times / 0.18, 0, 1), 0.6))
    throw *= hump(length, 0.12, 1.5, 3)
    rope = band(noise(rng, length), 600, 5000) * np.abs(np.sin(phase(np.full(len(t), 140.0)))) ** 3
    rope *= np.clip((t - 0.08) / 0.05, 0, 1) * np.clip((0.33 - t) / 0.02, 0, 1)
    out = throw * 0.8 + rope * 0.35
    snap = burst(rng, 0.2, 1500, 14000, 0.003) + strike(rng, 0.2, ((900, 0.05, 1.0), (2100, 0.03, 0.5)), 0.0002) * 0.4
    add(out, snap * 1.4 + burst(rng, 0.2, 60, 400, 0.02) * 0.6, 0.33)
    add(out, splash(rng, 0.27, 0.2, 0.03) * 0.5, 0.335)
    return out


def vodnik_hit(variant):
    def make(rng):
        length = 0.6
        t = seconds(length)
        pitch = np.interp(t, (0, 0.05, 0.4), (90 + 12 * variant, 110 + 15 * variant, 70))
        grunt = drowned_voice(rng, pitch, GRUNT, 0.5, 0.5) * np.clip(t / 0.01, 0, 1) * np.exp(-t / (0.12 + 0.04 * variant))
        slap = burst(rng, length, 250, 3500, 0.01) * 0.9 + burst(rng, length, 50, 300, 0.03) * 0.8
        water = slosh(rng, length, lambda tt: np.clip(tt / 0.02, 0, 1) * np.exp(-tt / 0.15))
        return grunt + slap + water * 0.6

    return make


def vodnik_death(rng):
    """A groan, the heavy body coming down, the water in him bursting out and running away; the pots clink."""
    length = 2.0
    t = seconds(length)
    out = silence(length)
    groan = drowned_voice(rng, np.interp(t, (0, 0.1, 0.5), (85, 95, 55)), BELLOW, 0.5, 0.7)
    out += groan * np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.25) * 1.6
    fall = np.sin(phase(38 + 50 * np.exp(-np.clip(t - 0.45, 0, None) * 25))) * np.exp(-np.clip(t - 0.45, 0, None) / 0.12) * (t > 0.45)
    out += fall * 0.9
    add(out, burst(rng, 0.5, 30, 250, 0.08) * 1.2, 0.45)
    add(out, splash(rng, 1.5, 1.0, 0.18) * 1.1, 0.46)
    running = np.clip((t - 0.55) / 0.2, 0, 1) * np.exp(-np.clip(t - 0.7, 0, None) / 0.5)
    out += slosh(rng, length, lambda tt: np.interp(tt, t, running)) * 0.6
    out += bubbles(rng, length, 120, lambda times: np.interp(times, t, running), 200, 1200, 4.0, 0.3) * 0.3
    for at, scale in ((0.5, 1.0), (0.56, 1.13), (0.63, 0.92)):
        add(out, pot_strike(rng, POT, scale, 0.0003) * 0.12, at)
    add(out, grains(rng, 0.7, np.sort(rng.uniform(0.05, 0.65, 5)), drip) * 0.3, 1.25)
    return ramp_out(out, 0.3)


def vodnik_pot(rng):
    """A soul pot's lid cracks off and the soul rises out of it as a breathy whistle and a few cold chimes."""
    length = 1.0
    t = seconds(length)
    out = silence(length)
    crack = pot_strike(rng, POT, 1.0) * 0.6 + grains(rng, 0.6, np.sort(rng.uniform(0, 0.02, 14)), crunch_grain(1500, 9000, 0.0004, 0.002)) * 0.8
    add(out, crack, 0.0)
    add(out, pot_strike(rng, LID, 1.0, 0.0001) * 0.35, 0.09)
    add(out, pot_strike(rng, LID, 1.06, 0.0001) * 0.2, 0.16)
    rise = np.clip((t - 0.08) / 0.2, 0, 1) * np.clip((length - t) / 0.4, 0, 1)
    whistle = shape(noise(rng, length), sweep_band(lambda times: 700 * 2 ** (2.2 * np.clip((times - 0.08) / 0.85, 0, 1)), 0.03))
    airy = band(noise(rng, length), 1500, 9000) * 0.15
    out += (whistle * 2.0 + airy) * rise
    for at, base in ((0.3, 1568.0), (0.45, 2093.0), (0.6, 2637.0)):
        add(out, chime(rng, base, 0.6) * 0.12, at)
    return out


def vodnik_douse(rng):
    """Salt on wet skin: a hissing fizz, and the water in his throat chokes off."""
    length = 1.0
    t = seconds(length)
    burn = np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.4)
    sizzle = band(noise(rng, length), 3000, 12000) * (0.5 + 0.5 * flutter(rng, length, 20, 80)) * burn
    fizz = crackles(rng, length, 900, lambda times: np.interp(times, t, burn))
    choke = bubbles(rng, length, 300, lambda times: np.clip(1 - times / 0.35, 0, 1), 150, 700, 4.0, 0.3)
    gag = drowned_voice(rng, np.full(len(t), 80.0), GRUNT, 0.8, 0.9) * hump(length, 0.18, 1, 3) * (t < 0.38) * 0.4
    return sizzle * 0.3 + fizz * 0.5 + choke * 0.5 + ramp_out(gag, 0.02)


def water_splash(rng):
    """A thrown jet of water landing on snow and boards and spattering out."""
    length = 0.6
    out = splash(rng, length, 0.8, 0.06)
    add(out, bubbles(rng, 0.4, 200, lambda times: np.exp(-times / 0.15), 1500, 5000, 5.0, 0.8) * 0.4, 0.08)
    return out


def impact_water(rng):
    """Shot into a waterlogged body: a wet slap, a squelch, water spraying out of the cloth."""
    length = 0.4
    t = seconds(length)
    thud = np.sin(phase(55 + 90 * np.exp(-t * 60))) * np.exp(-t / 0.025) * np.clip(t / 0.001, 0, 1)
    slaps = grains(rng, length, np.sort(rng.uniform(0, 0.014, 10)), lambda r, _index: burst(r, 0.04, 300, 4000, 0.006) * r.uniform(0.5, 1.0))
    squelch = shape(burst(rng, length, 200, 3000, 0.05), sweep_band(lambda times: 1400 * np.exp(-times * 9) + 250, 0.35))
    return thud + slaps * 0.9 + squelch * 1.2 + splash(rng, length, 0.4, 0.05) * 0.5
