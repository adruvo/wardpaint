"""The milestone 2 weapons: the pepperbox, the nail crank, the salt sling and its pots, the
bear rifle, their ammunition pickups. Built from the same pieces as the shotgun."""

import numpy as np

from synth import (
    add, band, burst, chime, crunch_grain, decay, density_times, grains, hump, make_loop, phase,
    ramp_out, seconds, shape, silence, soft_clip, stereo, strike, sweep_band,
)
from weapons import STOCK, metal_clack, shell_tink, tail_house, tail_yard

CYLINDER = ((2240, 0.05, 1.0), (3710, 0.035, 0.6), (5980, 0.02, 0.35))
LONG_BARREL = ((820, 0.4, 1.0), (2150, 0.28, 0.7), (3560, 0.18, 0.45), (5420, 0.1, 0.3))


def _gun(left, right, drive):
    peak = max(np.max(np.abs(left)), np.max(np.abs(right)))
    return stereo(soft_clip(left / peak * drive, drive + 0.2), soft_clip(right / peak * drive, drive + 0.2))


def _pistol_blast(rng, length):
    """A smaller charge than the shotgun: a sharper crack, less body, a short iron ring."""
    t = seconds(length)
    crack = burst(rng, length, 900, 16000, 0.004, 0.0001) * 1.8
    punch = burst(rng, length, 200, 3200, 0.012, 0.0002) * 1.3
    thump = np.sin(phase(80 + 160 * np.exp(-t * 60))) * decay(length, 0.02) * 0.6
    ring = strike(rng, length, CYLINDER, 0.0002) * 0.04
    return crack + punch + thump + ring


def _rifle_blast(rng, length):
    """A long heavy charge: supersonic crack first, then a deep shove and a long barrel ring."""
    t = seconds(length)
    snap = burst(rng, length, 1500, 17000, 0.0025, 0.00005) * 2.2
    crack = burst(rng, length, 400, 14000, 0.008, 0.0002) * 1.6
    shove = burst(rng, length, 40, 900, 0.05, 0.0006) * 2.2
    thump = np.sin(phase(42 + 120 * np.exp(-t * 30))) * decay(length, 0.05) * 1.2
    ring = strike(rng, length, LONG_BARREL, 0.0002) * 0.06
    return snap + crack + shove + thump + ring


def revolver_fire(rng):
    length = 0.4
    shared = _pistol_blast(rng, length)
    left = shared + burst(rng, length, 1500, 15000, 0.004) * 0.4
    right = shared + burst(rng, length, 1500, 15000, 0.004) * 0.4
    return ramp_out(_gun(left, right, 2.2), 0.12)


def revolver_tail_yard(rng):
    return tail_yard(rng, _pistol_blast(rng, 0.3) * 0.6, 1.6)


def revolver_tail_house(rng):
    return tail_house(rng, _pistol_blast(rng, 0.3) * 0.6, 0.7)


def revolver_turn(rng):
    """The barrel cluster turns one chamber and the hand locks it: a ratchet and a click."""
    out = silence(0.3)
    for at in (0.0, 0.025, 0.05):
        add(out, metal_clack(rng, 0.06, 2900, 0.25), at)
    add(out, metal_clack(rng, 0.2, 1900, 1.0), 0.085)
    return stereo(out, out * 0.94)


def revolver_empty(rng):
    out = metal_clack(rng, 0.2, 2600, 0.8)
    add(out, metal_clack(rng, 0.1, 3300, 0.35), 0.04)
    return stereo(out, out * 0.9)


def nail_fire(rng):
    """A nail driven out by the crank's spring: a dull thwack, a hiss of iron, a rattle."""
    length = 0.2
    t = seconds(length)
    thwack = burst(rng, length, 180, 2500, 0.01, 0.0002) * 1.4
    spit = burst(rng, length, 2500, 14000, 0.004, 0.0001) * 0.9
    zing = np.sin(phase(np.full(len(t), rng.uniform(3200, 3600)) * (1 - t * 0.6))) * decay(length, 0.02) * 0.1
    drum = strike(rng, length, ((610, 0.04, 1.0), (1390, 0.03, 0.5)), 0.001) * 0.4
    mono = thwack + spit + zing + drum
    return stereo(mono, mono * 0.95)


def crank_spin(rng):
    """The drum turning: gear teeth clicking 32 times a second over a low wooden rumble."""
    length, blend = 1.0, 0.2
    total = length + blend
    t = seconds(total)
    teeth = grains(rng, total, np.arange(0, total, 1 / 32) + rng.uniform(-0.002, 0.002, int(np.ceil(total * 32))),
                   lambda r, _index: metal_clack(r, 0.03, r.uniform(2600, 3200), r.uniform(0.15, 0.25)))
    rumble = band(rng.standard_normal(len(t)), 70, 400) * (0.7 + 0.3 * np.sin(2 * np.pi * 8 * t)) * 0.3
    wood = strike(rng, total, STOCK, 0.002) * 0.05
    mono = make_loop(teeth + rumble + wood, length, blend)
    return stereo(mono, mono * 0.96)


def crank_empty(rng):
    out = silence(0.35)
    for at in (0.0, 0.05, 0.1, 0.15):
        add(out, metal_clack(rng, 0.08, 2800, 0.35), at)
    add(out, strike(rng, 0.2, STOCK, 0.002) * 0.4, 0.2)
    return stereo(out, out * 0.92)


def sling_throw(rng):
    """The sling whirls once and lets go: a rising whoosh, the snap of the cord."""
    length = 0.45
    speed = hump(length, 0.14, 2.0, 3.0)
    frames = np.linspace(0, length, len(speed))
    air = shape(band(rng.standard_normal(len(speed)), 120, 8000),
                sweep_band(lambda times: 500 * (0.5 + 1.2 * np.interp(times, frames, speed)), 0.6))
    out = air * speed**2
    add(out, burst(rng, 0.05, 1200, 9000, 0.003) * 0.8, 0.13)
    return stereo(out, out * 0.9)


def sling_load(rng):
    """A pot taken from the bag and set in the pouch: cloth, a clay knock."""
    length = 0.4
    t = seconds(length)
    cloth = band(rng.standard_normal(len(t)), 600, 5000) * hump(length, 0.1, 1.5, 2) * 0.3
    out = cloth
    add(out, _clay_knock(rng, 0.2) * 0.8, 0.17)
    return stereo(out, out * 0.92)


def sling_empty(rng):
    length = 0.3
    t = seconds(length)
    out = band(rng.standard_normal(len(t)), 500, 4000) * hump(length, 0.08, 1.5, 2) * 0.4
    return stereo(out, out * 0.9)


def _clay_knock(rng, length):
    return strike(rng, length, ((420, 0.05, 1.0), (1130, 0.035, 0.6), (2310, 0.02, 0.3)), 0.0012)


def pot_bounce(rng):
    length = 0.3
    out = _clay_knock(rng, length) + burst(rng, length, 60, 500, 0.02) * 0.6
    return out + grains(rng, length, density_times(rng, 0.1, 200, lambda t: np.exp(-t / 0.03)),
                        crunch_grain(2000, 9000, 0.0004, 0.0012)) * 0.25


def pot_burst(rng):
    """The pot breaks and the salt sprays: shards, a dry hiss of grains, a soft thump."""
    length = 0.9
    t = seconds(length)
    crack = _clay_knock(rng, length) * 1.2 + burst(rng, length, 300, 6000, 0.01) * 1.0
    shards = grains(rng, length, density_times(rng, 0.25, 160, lambda times: np.exp(-times / 0.06)),
                    lambda r, _index: strike(r, 0.06, ((r.uniform(1800, 4200), 0.03, 1.0), (r.uniform(4500, 7500), 0.02, 0.4)), 0.0002) * r.uniform(0.2, 0.6))
    salt = band(rng.standard_normal(len(t)), 3000, 13000) * np.exp(-t / 0.22) * hump(length, 0.04, 1, 1) * 0.6
    thump = burst(rng, length, 50, 300, 0.04) * 1.2
    return crack + shards + salt + thump


def rifle_fire(rng):
    length = 0.7
    shared = _rifle_blast(rng, length)
    left = shared + burst(rng, length, 900, 16000, 0.006) * 0.5
    right = shared + burst(rng, length, 900, 16000, 0.006) * 0.5
    return ramp_out(_gun(left, right, 2.8), 0.25)


def rifle_tail_yard(rng):
    return tail_yard(rng, _rifle_blast(rng, 0.5) * 1.2, 2.8)


def rifle_tail_house(rng):
    return tail_house(rng, _rifle_blast(rng, 0.5) * 1.1, 1.1)


def rifle_bolt(rng):
    """Timed to the view model: lift 0.0, back 0.1 with the case thrown, forward 0.3, down 0.42."""
    length = 0.75
    mono = silence(length)
    add(mono, metal_clack(rng, 0.15, 1400, 0.8), 0.0)
    rub = band(rng.standard_normal(int(0.08 * 44100)), 1500, 7000) * 0.2
    add(mono, rub, 0.04)
    add(mono, metal_clack(rng, 0.15, 1100, 1.0), 0.12)
    for at in (0.36, 0.38):
        add(mono, shell_tink(rng, 0.2) * 1.4, at)
    add(mono, rub * 0.8, 0.24)
    add(mono, metal_clack(rng, 0.2, 900, 1.3) + strike(rng, 0.2, STOCK, 0.0015) * 0.7, 0.32)
    add(mono, metal_clack(rng, 0.15, 1700, 0.9), 0.44)
    return stereo(mono, mono * 0.93)


def rifle_empty(rng):
    out = metal_clack(rng, 0.25, 1300, 1.0)
    return stereo(out, out * 0.9)


def pickup_bullets(rng):
    out = silence(0.8)
    for at in (0.0, 0.02, 0.045):
        add(out, shell_tink(rng, 0.2) * 0.5, at)
    add(out, chime(rng, 1318.5, 0.5) * 0.5, 0.05)
    add(out, chime(rng, 1975.5, 0.45) * 0.4, 0.11)
    return out


def pickup_nails(rng):
    out = silence(0.8)
    rattle = grains(rng, 0.25, np.sort(rng.uniform(0, 0.2, 14)),
                    lambda r, _index: metal_clack(r, 0.05, r.uniform(2400, 3600), r.uniform(0.1, 0.3)))
    add(out, rattle, 0.0)
    add(out, chime(rng, 1174.7, 0.5) * 0.45, 0.06)
    add(out, chime(rng, 1568.0, 0.45) * 0.4, 0.12)
    return out


def pickup_pots(rng):
    out = silence(0.8)
    for at in (0.0, 0.06):
        add(out, _clay_knock(rng, 0.2) * 0.8, at)
    add(out, chime(rng, 1046.5, 0.5) * 0.45, 0.07)
    add(out, chime(rng, 1568.0, 0.45) * 0.4, 0.13)
    return out
