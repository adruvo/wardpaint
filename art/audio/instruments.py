"""Instruments for the score: overtone flute, bowed strings, frame drums, male hum, reeds, bells, pluck."""

import numpy as np
from scipy.signal import lfilter

from synth import RATE, band, formants, make_loop, phase, resonator, seconds, strike

LIMIT = 14000.0
STRING_BODY = ((280, 90, 1.0), (460, 120, 0.8), (1050, 260, 0.5), (2600, 600, 0.35), (3900, 900, 0.15))
HUM = ((290, 70, 1.0), (860, 140, 0.22), (2250, 220, 0.07), (2900, 280, 0.04))
REED_BODY = ((680, 220, 0.7), (1350, 260, 1.0), (2700, 420, 0.6), (4300, 700, 0.25))
MEMBRANE = ((1.0, 0.55, 1.0), (1.59, 0.35, 0.55), (2.14, 0.25, 0.4), (2.30, 0.22, 0.3), (2.65, 0.18, 0.25),
            (2.92, 0.15, 0.18), (3.16, 0.12, 0.12), (3.50, 0.1, 0.1))
CHURCH = ((0.5, 9.0, 0.5), (1.0, 6.0, 0.6), (1.183, 4.5, 0.45), (1.506, 3.2, 0.3), (2.0, 3.5, 0.55),
          (2.514, 2.0, 0.25), (2.662, 1.8, 0.2), (3.011, 1.4, 0.18), (4.166, 0.9, 0.12), (5.433, 0.6, 0.07))


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def envelope(length, attack, release, curve=1.5):
    t = seconds(length)
    rise = np.clip(t / max(attack, 1e-3), 0, 1) ** curve
    fall = np.clip((length - t) / max(release, 1e-3), 0, 1) ** curve
    return rise * fall


def vibrato(length, rate, depth, delay):
    t = seconds(length)
    return 1 + depth * np.sin(2 * np.pi * rate * t) * np.clip((t - delay) / 0.4, 0, 1)


def flute(rng, freq, velocity, breath=0.5, attack=0.09, release=0.18):
    """Overtone flute: a scooped onset with a chiff, delayed vibrato, breath ringing in the bore."""
    length = len(freq) / RATE
    t = seconds(length)
    scoop = 1 - 0.025 * np.exp(-t / 0.05)
    curve = freq * scoop * vibrato(length, 5.1 + rng.uniform(-0.3, 0.3), 0.006, 0.25)
    ph = phase(curve)
    tone = np.zeros(len(t))
    for k, amp in enumerate((1.0, 0.55, 0.38, 0.22, 0.16, 0.1, 0.07, 0.05), start=1):
        if k * np.max(freq) > LIMIT:
            break
        drift = 1 + 0.25 * np.sin(2 * np.pi * rng.uniform(0.2, 0.7) * t + rng.uniform(0, 6))
        tone += np.sin(k * ph + rng.uniform(0, 6)) * amp * drift
    base = float(np.median(freq))
    air = rng.standard_normal(len(t))
    bore = sum(resonator(air, base * k, 25 + 15 * k) * (5.0 / k) for k in (1, 2, 3)) + band(air, 1200, 6000) * 0.03
    chiff = band(rng.standard_normal(len(t)), 1500, 7000) * np.exp(-t / 0.03) * 0.4
    env = envelope(length, attack, release)
    return (tone * (1 - breath * 0.4) + bore * breath + chiff) * env * velocity


def periodic(freq, loop):
    """Rounds a frequency so that it completes whole cycles in the loop."""
    return max(1, round(freq * loop)) / loop


def drone_flute(rng, note, loop, velocity, breath=0.55):
    """A held fujara note whose overtones swell and fade; exactly periodic over the loop."""
    t = seconds(loop)
    base = periodic(hz(note), loop)
    sway = periodic(0.25, loop)
    ph = 2 * np.pi * base * t + 0.004 * base / sway * np.sin(2 * np.pi * sway * t)
    tone = np.zeros(len(t))
    for k in range(1, 13):
        if k * base > LIMIT:
            break
        slow = periodic(rng.uniform(0.02, 0.09), loop)
        swell = (0.5 + 0.5 * np.sin(2 * np.pi * slow * t + rng.uniform(0, 6))) ** (3 if k > 3 else 1)
        tone += np.sin(k * ph) * swell / k**0.9
    air = rng.standard_normal(len(t) + RATE)
    bore = make_loop(sum(resonator(air, base * k, 30 + 10 * k) * (4.0 / k) for k in range(1, 7)), loop, 1.0)
    return (tone + bore * breath) * velocity


def bowed(rng, note, length, velocity, attack=0.35, release=0.5, tremolo=0.0, voices=3):
    """Section strings: detuned sawtooth voices through a wooden body, bow noise on top."""
    t = seconds(length)
    f = hz(note)
    out = np.zeros(len(t))
    for voice in range(voices):
        detune = 1 + rng.uniform(-0.003, 0.003)
        curve = f * detune * vibrato(length, rng.uniform(4.8, 5.8), 0.004, 0.3)
        ph = phase(np.full(len(t), 1.0) * curve) + rng.uniform(0, 6)
        for k in range(1, 30):
            if k * f > LIMIT * 0.7:
                break
            out += np.sin(k * ph) / k**1.15
    out = formants(out / voices, STRING_BODY)
    out += band(rng.standard_normal(len(t)), 2000, 6000) * 0.015
    if tremolo:
        stroke = np.abs(np.sin(np.pi * tremolo * t + rng.uniform(0, 1))) ** 0.7
        out *= 0.35 + 0.65 * stroke
    return out * envelope(length, attack, release) * velocity


def frame_drum(rng, velocity, size=1.0, edge=0.0):
    """A skin on a wide frame: membrane modes with a falling pitch, a slap, a little frame wood."""
    length = 1.2 * size
    t = seconds(length)
    root = 82.0 / size * rng.uniform(0.98, 1.02)
    bend = 1 + 0.09 * velocity * np.exp(-t / 0.035)
    out = np.zeros(len(t))
    for ratio, t60, amp in MEMBRANE:
        weight = amp * (1 - edge * 0.85) if ratio == 1.0 else amp * (1 + edge * 1.5)
        out += np.sin(phase(root * ratio * bend)) * np.exp(-6.91 * t / (t60 * size * (1 - edge * 0.5))) * weight
    slap = band(rng.standard_normal(len(t)), 900, 6000) * np.exp(-t / 0.006) * (0.3 + edge)
    frame = strike(rng, length, ((620, 0.05, 1.0), (1530, 0.03, 0.5)), 0.0006) * 0.02 * edge
    hit = out + slap + frame
    return hit * np.clip(t / 0.0015, 0, 1) * velocity


def hum(rng, note, length, velocity, voices=4):
    """Low male voices humming through closed lips."""
    t = seconds(length)
    out = np.zeros(len(t))
    f = hz(note)
    for _ in range(voices):
        curve = f * (1 + rng.uniform(-0.004, 0.004)) * vibrato(length, rng.uniform(4.5, 5.5), 0.005, 0.5)
        ph = phase(curve) + rng.uniform(0, 6)
        source = sum(np.sin(k * ph) / k**1.9 for k in range(1, 24) if k * f < 4500)
        out += source
    out = formants(out / voices, HUM) + band(rng.standard_normal(len(t)), 150, 700) * 0.01
    return out * envelope(length, 0.45, 0.7) * velocity


def reed_tone(freq, rng):
    """A double-reed buzz: strong odd harmonics, a nasal body, a fast slight waver."""
    ph = phase(freq * (1 + 0.0015 * np.sin(2 * np.pi * 6.3 * np.arange(len(freq)) / RATE))) + rng.uniform(0, 6)
    top = float(np.max(freq))
    tone = sum(np.sin(k * ph) * (1.0 if k % 2 else 0.45) / k**0.85 for k in range(1, 40) if k * top < LIMIT * 0.8)
    return formants(tone, REED_BODY)


def reed(rng, note, length, velocity):
    return reed_tone(np.full(len(seconds(length)), hz(note)), rng) * envelope(length, 0.012, 0.04, 1.0) * velocity


def drone_reed(rng, notes, loop, velocity):
    """Bagpipe drones, exactly periodic over the loop."""
    t = seconds(loop)
    out = np.zeros(len(t))
    for note in notes:
        base = periodic(hz(note), loop)
        ph = 2 * np.pi * base * t + rng.uniform(0, 6)
        out += sum(np.sin(k * ph) * (1.0 if k % 2 else 0.5) / k**0.9 for k in range(1, 40) if k * base < LIMIT * 0.8)
    return formants(out, REED_BODY) * velocity


def church_bell(rng, base, length, velocity, distance=0.0):
    """A cast bell: hum, prime, minor tierce, quint, nominal and the upper partials, dulled by distance."""
    ring = strike(rng, length, tuple((base * r, t60, a) for r, t60, a in CHURCH), 0.0003)
    clank = band(rng.standard_normal(len(ring)), 1500, 8000) * np.exp(-seconds(length) / 0.008) * 0.02
    out = ring + clank * np.max(np.abs(ring))
    if distance:
        out = band(out, 80, 5000 * (1 - distance) + 900)
    return out * velocity


def pluck(rng, note, length, velocity):
    """A struck string (cimbalom-like): Karplus-Strong loop with a soft hammer."""
    period = RATE / hz(note) - 0.5
    delay = int(period)
    frac = period - delay
    excite = np.zeros(len(seconds(length)))
    excite[:delay] = band(rng.standard_normal(delay) * np.hanning(delay), 0, 6000)
    loss = 0.997
    a = np.zeros(delay + 3)
    a[0] = 1.0
    a[delay : delay + 3] = -loss * np.array([0.5 * (1 - frac), 0.5, 0.5 * frac])
    string = lfilter([1.0], a, excite)
    return string * envelope(length, 0.001, 0.3, 1.0) * velocity
