"""The village at night: wind, lanterns, hearths, doors and gates, ice, far dogs, and the level beats."""

import numpy as np

from instruments import bowed, church_bell, frame_drum, hum, hz, pluck
from player import snow_crunch
from synth import (
    add, band, chime, creak, crunch_grain, density_times, grains, hump, impulse_response, make_loop,
    phase, ramp_out, reverb, samples, seconds, shape, silence, stereo, strike, sweep_band,
)
from wards import crackles, flutter, roar
from weapons import metal_clack
from wolf import canine

DOOR = ((182, 0.2, 1.0), (412, 0.12, 0.8), (733, 0.08, 0.6), (1150, 0.06, 0.4), (1690, 0.05, 0.5), (2480, 0.04, 0.4), (3900, 0.03, 0.2))
GATE = ((118, 0.25, 1.0), (265, 0.15, 0.8), (520, 0.1, 0.6), (910, 0.06, 0.4), (1420, 0.05, 0.3))
ICE = ((74, 0.6, 1.0), (151, 0.45, 0.7), (263, 0.3, 0.5), (420, 0.2, 0.3), (980, 0.1, 0.15))


def _outdoor(rng, length):
    return impulse_response(rng, length, length * 0.9, length * 0.35, early=((0.09, 0.2), (0.23, 0.12)), low=80, high=6000)


def _indoor(rng):
    return impulse_response(rng, 0.6, 0.45, 0.25, early=((0.004, 0.5), (0.007, 0.4), (0.011, 0.3)), low=80, high=8000)


def _gusts(rng, length, slowest):
    """Smooth gust strength 0..1 from a few slow waves that all repeat within the loop."""
    t = seconds(length)
    waves = sum(np.sin(2 * np.pi * k / slowest * t + rng.uniform(0, 6)) / k**0.6 for k in (1, 2, 3, 5, 7))
    return np.clip(0.5 + waves / 3.2, 0.05, 1.0)


def wind(rng):
    """Cold mountain wind: a low roar, a whistle that rides the gusts, snow hiss; 12 s stereo loop."""
    length, blend = 12.0, 2.0
    total = length + blend
    gust = _gusts(rng, total, length)
    sides = []
    for side in range(2):
        lag = np.roll(gust, samples(0.25 + 0.3 * side))
        body = band(rng.standard_normal(len(gust)), 40, 700, 2) * (0.35 + 0.65 * lag)
        whistle = shape(rng.standard_normal(len(gust)), sweep_band(lambda times: 520 + 700 * np.interp(times, seconds(total), lag), 0.06 + 0.02 * side))
        hiss = band(rng.standard_normal(len(gust)), 2000, 9000) * lag**2 * 0.12
        out = body + whistle * lag**2.5 * 1.6 + hiss
        sides.append(make_loop(band(out, 30, 12000), length, blend))
    return stereo(*sides)


def lantern(rng):
    length, blend = 3.0, 0.5
    total = length + blend
    hiss = band(rng.standard_normal(samples(total)), 2500, 12000) * 0.3
    flame = band(rng.standard_normal(len(hiss)), 90, 700) * flutter(rng, total, 4, 15) ** 2 * 1.4
    ticks = crackles(rng, total, 3) * 0.3
    return make_loop(hiss + flame + ticks, length, blend)


def fire(rng):
    length, blend = 4.0, 0.6
    total = length + blend
    t = seconds(total)
    hearth = roar(rng, total, 0.9) + crackles(rng, total, 22) * 0.9
    sap = band(rng.standard_normal(len(t)), 3000, 8000) * np.exp(-((t - 1.3) / 0.12) ** 2) * 0.15
    room = reverb(hearth + sap, _indoor(rng), 0.25)[: len(t)]
    return make_loop(room, length, blend)


def door_creak(rng):
    length = 1.5
    t = seconds(length)
    rate = lambda tt: 45 + 160 * np.sin(np.pi * np.clip(tt / 1.3, 0, 1)) ** 1.5 + 25 * np.sin(2 * np.pi * 3.1 * tt)
    squeal = creak(rng, length, rate, lambda tt: np.sin(np.pi * np.clip(tt / 1.4, 0, 1)) ** 0.8, DOOR, 0.15)
    swing = band(rng.standard_normal(len(t)), 80, 500) * hump(length, 0.7, 2, 2) * 0.02
    return reverb(squeal + swing, _indoor(rng), 0.3)[: len(t)]


def gate_open(rng):
    length = 2.0
    t = seconds(length)
    out = silence(length)
    add(out, metal_clack(rng, 0.3, 650, 1.0), 0.02)
    add(out, metal_clack(rng, 0.3, 900, 0.6), 0.12)
    rate = lambda tt: 22 + 70 * np.sin(np.pi * np.clip(tt / 1.3, 0, 1))
    add(out, creak(rng, 1.4, rate, lambda tt: np.sin(np.pi * np.clip(tt / 1.4, 0, 1)) ** 0.7, GATE, 0.3) * 0.9, 0.25)
    drag = band(rng.standard_normal(len(t)), 300, 4000) * np.clip((t - 0.3) / 0.2, 0, 1) * np.clip((1.75 - t) / 0.2, 0, 1) * 0.04
    out += drag + snow_crunch(rng, length, ((0.6, 0.2, 0.3), (1.2, 0.25, 0.3)), 900) * 0.3
    add(out, strike(rng, 0.25, GATE, 0.002) * 0.8 + metal_clack(rng, 0.25, 700, 0.3), 1.72)
    return reverb(out, _outdoor(rng, 1.2), 0.25)[: len(t)]


def door_locked(rng):
    length = 0.8
    out = silence(length)
    for at, size in ((0.0, 1.0), (0.09, 0.8), (0.17, 0.9), (0.46, 0.7), (0.54, 0.6)):
        add(out, metal_clack(rng, 0.2, 750 * rng.uniform(0.9, 1.1), size * 0.8), at)
        add(out, strike(rng, 0.25, DOOR[:4], 0.003) * size * 0.7, at + 0.004)
    return reverb(out, _indoor(rng), 0.25)[: len(out)]


def checkpoint(rng):
    length = 1.5
    out = silence(length)
    bell = church_bell(rng, hz(69), length, 1.0, distance=0.6)
    out += reverb(bell, _outdoor(rng, 1.4), 0.6)[: len(out)] * 1.6 / np.max(np.abs(bell))
    for note in (50, 57, 62, 66):
        add(out, bowed(rng, note, 1.35, 0.6, attack=0.25, release=0.6) * 0.3, 0.05)
    add(out, chime(rng, 1760.0, 0.8) * 0.25, 0.04)
    return out


def secret_found(rng):
    length = 1.5
    out = silence(length)
    for index, note in enumerate((74, 76, 77, 81, 86)):
        add(out, pluck(rng, note, 1.0, 0.7 + 0.06 * index), index * 0.075)
    add(out, chime(rng, 2349.3, 1.0) * 0.4, 0.38)
    add(out, hum(rng, 50, 1.3, 0.5) * 0.6, 0.0)
    return reverb(out, _indoor(rng), 0.3)[: len(out)]


def level_exit(rng):
    length = 2.0
    t = seconds(length)
    out = silence(length)
    add(out, frame_drum(rng, 1.0, 1.4), 0.0)
    for at, note in ((0.05, 62), (0.35, 69)):
        add(out, church_bell(rng, hz(note), 1.9, 0.5, distance=0.3), at)
    for note in (50, 57, 62, 66, 69):
        add(out, bowed(rng, note, 1.9, 0.5, attack=0.5, release=0.7) * 0.35, 0.05)
    rush = shape(band(rng.standard_normal(len(t)), 100, 8000), sweep_band(lambda times: 300 + 2400 * times / 2, 0.8)) * hump(length, 1.2, 2, 2) * 0.12
    return ramp_out(reverb(out + rush, _outdoor(rng, 1.5), 0.35)[: len(t)], 0.5)


def ice_creak(rng):
    length = 1.5
    t = seconds(length)
    swell = hump(length, 0.55, 1.3, 1.5)
    groan = creak(rng, length, lambda tt: 14 + 45 * np.sin(np.pi * np.clip(tt / 1.2, 0, 1)), lambda tt: np.interp(tt, t, swell), ICE, 0.4)
    ping_t = seconds(0.35)
    ping = np.sin(phase(380 + 5200 * np.exp(-ping_t / 0.025))) * np.exp(-ping_t / 0.07) * 0.2
    out = groan
    add(out, ping, 0.62)
    add(out, grains(rng, 0.2, density_times(rng, 0.2, 400, lambda times: np.exp(-times / 0.04)), crunch_grain(1200, 6000, 0.0004, 0.0015)) * 0.2, 0.6)
    return reverb(out, _outdoor(rng, 1.4), 0.3)[: len(t)]


def dog_bark_far(rng):
    length = 1.0
    out = silence(length)
    for at in (0.0, 0.3):
        bt = seconds(0.25)
        freq = 640 * np.exp(-bt * 4) + 220
        bark = canine(rng, freq, ((900, 220, 1.0), (1600, 260, 0.6)), 1.0, sub=0.2, tilt=1.2) * np.clip(bt / 0.006, 0, 1) * np.exp(-bt / 0.06)
        add(out, bark, at)
    far = band(out, 150, 1800, 2)
    return ramp_out(reverb(far, _outdoor(rng, 1.5), 0.9, 0.5)[: len(out)], 0.3)
