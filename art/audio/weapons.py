"""The double shotgun, the shepherd's axe and what their hits sound like."""

import numpy as np

from synth import (
    add, band, burst, crunch_grain, decay, density_times, grains, hump, impulse_response, phase, ramp_out,
    reverb, seconds, shape, silence, soft_clip, stereo, strike, sweep_band,
)

BARREL = ((1180, 0.28, 1.0), (2870, 0.2, 0.7), (4630, 0.13, 0.45), (6810, 0.08, 0.3), (9120, 0.05, 0.2))
HAMMER = ((3150, 0.025, 1.0), (5420, 0.018, 0.7), (7930, 0.012, 0.5), (11200, 0.008, 0.3))
STOCK = ((182, 0.07, 1.0), (431, 0.05, 0.6), (893, 0.03, 0.35))


def blast(rng, length):
    """The dry shot: a broadband crack, a punch, a short low body thump and the iron of the barrels."""
    t = seconds(length)
    crack = burst(rng, length, 400, 15000, 0.006, 0.0002) * 1.6
    crack += burst(rng, length, 2500, 15000, 0.0015, 0.0001) * 1.2
    punch = burst(rng, length, 120, 2400, 0.02, 0.0003) * 1.8
    thump = np.sin(phase(52 + 140 * np.exp(-t * 45))) * decay(length, 0.032) * 0.9
    thump *= np.clip(t / 0.0012, 0, 1)
    rumble = burst(rng, length, 28, 200, 0.07, 0.001) * 1.4
    ring = strike(rng, length, BARREL, 0.0002) * 0.05
    return crack + punch + thump + rumble + ring


def shotgun_fire(rng):
    """Near layer: the hammer click, then the blast 0.6 ms later, slightly different per ear."""
    length, gap = 0.5, 0.0006
    shared = blast(rng, length - gap)
    click = strike(rng, length, HAMMER, 0.00008) * 0.03
    sides = []
    for side in range(2):
        out = click * (0.9 + 0.2 * side)
        add(out, shared + burst(rng, length - gap, 1200, 15000, 0.006, 0.0002) * 0.5, gap)
        sides.append(out)
    peak = max(np.max(np.abs(side)) for side in sides)
    return ramp_out(stereo(*(soft_clip(side / peak * 2.4, 2.6) for side in sides)), 0.15)


def shotgun_tail_yard(rng):
    """The valley answers: a ground bounce, houses near, hills far, each duller than the last."""
    return tail_yard(rng, blast(rng, 0.4))


def tail_yard(rng, dry, length=2.2):
    """The outdoor echo of any shot: slaps off the houses and hills, then the valley's wash."""
    sides = [silence(length), silence(length)]
    slaps = ((0.012, 0.55, 3800, 0), (0.16, 0.42, 2600, 1), (0.29, 0.34, 2100, 0), (0.52, 0.3, 1400, 1),
             (0.78, 0.2, 1100, 0), (1.07, 0.14, 800, 1), (1.42, 0.08, 600, 0))
    smear = [impulse_response(rng, 0.25, 0.22, 0.12, early=(), low=50, high=6000) for _ in range(2)]
    for delay_at, size, top, side in slaps:
        dull = band(dry, 45, top, 2) * size
        for channel in range(2):
            near = 1.0 if channel == side else 0.55
            wet = reverb(dull, smear[channel], 1.0, 0.25) * near
            add(sides[channel], wet, delay_at + (0.006 if channel != side else 0.0))
    for channel in range(2):
        valley = impulse_response(rng, 2.0, 1.7, 0.55, early=(), low=40, high=4500)
        diffuse = reverb(band(dry, 40, 3000), valley, 0.5, 0.0)
        add(sides[channel], diffuse, 0.035)
    return ramp_out(stereo(*sides), 0.6)


def shotgun_tail_house(rng):
    """A small log room: dense early reflections and a short woody boom."""
    return tail_house(rng, blast(rng, 0.4))


def tail_house(rng, dry, length=0.9):
    sides = []
    for channel in range(2):
        early = tuple((at + channel * 0.0007, size) for at, size in
                      ((0.0026, 0.9), (0.0041, 0.75), (0.0063, 0.6), (0.0078, 0.55), (0.0097, 0.45), (0.0121, 0.35), (0.0158, 0.3)))
        room = impulse_response(rng, 0.85, 0.5, 0.26, early=early, low=70, high=7000)
        wet = reverb(dry, room, 1.0, 0.0)
        boards = strike(rng, length, ((112, 0.35, 1.0), (167, 0.3, 0.8), (243, 0.22, 0.6), (390, 0.15, 0.3)), 0.004)
        out = silence(length)
        add(out, wet, 0.0015)
        add(out, boards * np.max(np.abs(wet)) * 0.12, 0.003)
        sides.append(out)
    return ramp_out(stereo(*sides), 0.3)


def metal_clack(rng, length, low, size):
    body = strike(rng, length, tuple((f * low / 1000, t, a) for f, t, a in
                                     ((1000, 0.05, 1.0), (2370, 0.035, 0.7), (3910, 0.02, 0.5), (6150, 0.012, 0.3))), 0.00015)
    return (body + burst(rng, length, 1500, 12000, 0.0015) * 0.3) * size


def shell_tink(rng, length):
    base = rng.uniform(3300, 4100)
    return strike(rng, length, ((base, 0.06, 1.0), (base * 1.63, 0.04, 0.6), (base * 2.41, 0.025, 0.4)), 0.0001)


def _shell_slide(rng, length):
    t = seconds(length)
    rub = band(rng.standard_normal(len(t)), 1800, 7500) * np.clip(t / 0.035, 0, 1) ** 2
    rub *= t < 0.04
    seat = metal_clack(rng, length, 1500, 1.0)
    out = rub * 0.35 * np.max(np.abs(seat))
    add(out, seat, 0.04)
    return out


def shotgun_reload(rng):
    """Timed to the view model: open 0.22, eject 0.28, shells 0.42 and 0.52, shut 0.62."""
    length = 0.75
    mono = silence(length)
    open_click = metal_clack(rng, 0.2, 1700, 1.0) + strike(rng, 0.2, STOCK, 0.002) * 0.5
    add(mono, open_click, 0.22)
    for at in (0.28, 0.296):
        add(mono, shell_tink(rng, 0.2) * 2.5, at)
    for at in (0.42, 0.52):
        add(mono, _shell_slide(rng, 0.15), at - 0.04)
    shut = metal_clack(rng, 0.3, 900, 1.4) + strike(rng, 0.3, STOCK, 0.0015) * 1.2
    add(mono, shut, 0.62)
    add(mono, metal_clack(rng, 0.1, 2400, 0.4), 0.627)
    room = [impulse_response(rng, 0.3, 0.2, 0.12, low=200, high=8000) for _ in range(2)]
    return stereo(*(reverb(mono, ir, 0.12)[: len(mono)] for ir in room))


def shotgun_empty(rng):
    out = metal_clack(rng, 0.2, 2100, 1.0)
    return stereo(out, out * 0.92)


def axe_swing(centre):
    def make(rng):
        length = 0.3
        speed = hump(length, 0.12, 1.6, 2.2)
        frames = np.linspace(0, length, len(speed))
        air = shape(band(rng.standard_normal(len(speed)), 150, 9000),
                    sweep_band(lambda times: centre * (0.55 + 0.9 * np.interp(times, frames, speed)), 0.55))
        rush = band(rng.standard_normal(len(speed)), 90, 500) * 0.35
        return (air + rush) * speed**2.2

    return make


def axe_hit_straw(rng):
    length = 0.45
    thud = burst(rng, length, 60, 400, 0.03) * 1.2
    crunch = grains(rng, length, density_times(rng, length, 1400, lambda t: np.exp(-t / 0.06)),
                    crunch_grain(1800, 9000, 0.0008, 0.003))
    stems = grains(rng, length, rng.uniform(0, 0.05, 5),
                   lambda r, _index: strike(r, 0.05, ((r.uniform(2000, 4200), 0.03, 1.0), (r.uniform(4500, 7000), 0.02, 0.5)), 0.0002) * 0.3)
    rustle = band(rng.standard_normal(len(thud)), 1500, 8000) * decay(length, 0.09) * 0.12
    return thud + crunch * 0.9 + stems + rustle


def _flesh(rng, length, low_hz, weight):
    t = seconds(length)
    thump = np.sin(phase(low_hz + 90 * np.exp(-t * 60))) * decay(length, 0.018) * weight * 0.5
    meat = burst(rng, length, 60, 450, 0.035, 0.0008) * weight
    slap = burst(rng, length, 300, 2800, 0.012) * 1.3
    squelch = shape(burst(rng, length, 250, 3000, 0.05), sweep_band(lambda times: 1500 * np.exp(-times * 9) + 300, 0.35))
    fur = band(rng.standard_normal(len(t)), 900, 6000) * hump(length, 0.02, 1, 3) * 0.3
    return thump + meat + slap + squelch * 1.4 + fur


def axe_hit_fur(rng):
    return _flesh(rng, 0.4, 58, 1.4)


def axe_hit_wood(rng):
    length = 0.5
    chop = strike(rng, length, ((420, 0.1, 1.0), (980, 0.07, 0.7), (1730, 0.05, 0.5), (2900, 0.035, 0.35)), 0.0009)
    blade = strike(rng, length, ((2650, 0.4, 1.0), (4310, 0.25, 0.6), (6800, 0.14, 0.35)), 0.0001) * 0.18
    splinters = grains(rng, length, density_times(rng, 0.08, 500, lambda t: np.exp(-t / 0.03)),
                       crunch_grain(1200, 6000, 0.0006, 0.002))
    return chop + blade + splinters * 0.5 + burst(rng, length, 80, 600, 0.04) * 1.5 * np.max(np.abs(chop))


def _snow_puff(rng, length, size):
    thump = burst(rng, length, 50, 300, 0.035) * size
    spray = grains(rng, length, density_times(rng, length, 1800, lambda t: np.exp(-t / 0.05)),
                   crunch_grain(1500, 10000, 0.0004, 0.0015))
    hiss = band(rng.standard_normal(len(thump)), 2500, 11000) * decay(length, 0.06) * 0.15
    return thump + spray * 0.5 + hiss


def axe_hit_snow(rng):
    return _snow_puff(rng, 0.4, 1.3)


def _pellets(rng, length, make, count=10, spread=0.014):
    return grains(rng, length, np.sort(rng.uniform(0, spread, count)), make)


def impact_straw(rng):
    length = 0.4
    hits = _pellets(rng, length, lambda r, _index: grains(r, 0.03, r.uniform(0, 0.006, 12), crunch_grain(1500, 8000, 0.0006, 0.002)))
    thump = burst(rng, length, 55, 280, 0.045) * 1.6
    debris = grains(rng, length, density_times(rng, length, 900, lambda t: np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.09)),
                    crunch_grain(2000, 9000, 0.0008, 0.003))
    return hits * 0.8 + thump + debris * 0.45


def impact_fur(rng):
    length = 0.4
    hits = _pellets(rng, length, lambda r, _index: burst(r, 0.04, 200, 1400, 0.007) * r.uniform(0.5, 1.0))
    return _flesh(rng, length, 52, 1.8) + hits * 0.9


def impact_wood(rng):
    length = 0.35
    hits = _pellets(rng, length, lambda r, _index: strike(r, 0.08, ((r.uniform(900, 1500), 0.04, 1.0), (r.uniform(2200, 3600), 0.025, 0.6),
                                                            (r.uniform(4000, 6500), 0.015, 0.3)), 0.0002))
    board = strike(rng, length, ((205, 0.12, 1.0), (470, 0.08, 0.5)), 0.003) * 0.6
    splinters = grains(rng, length, density_times(rng, 0.1, 300, lambda t: np.exp(-t / 0.04)), crunch_grain(1500, 7000, 0.0005, 0.0015))
    return hits + board + splinters * 0.4


def impact_snow(rng):
    length = 0.35
    puffs = _pellets(rng, length, lambda r, _index: burst(r, 0.05, 250, 3000, 0.008) * r.uniform(0.4, 1.0))
    return puffs + _snow_puff(rng, length, 0.6)


def weapon_raise(rng):
    length = 0.4
    t = seconds(length)
    cloth = band(rng.standard_normal(len(t)), 700, 5500) * hump(length, 0.1, 1.5, 2) * (0.7 + 0.3 * np.sin(2 * np.pi * 27 * t))
    out = cloth * 0.25
    add(out, metal_clack(rng, 0.2, 1300, 0.8), 0.17)
    add(out, strike(rng, 0.2, STOCK, 0.002) * 0.4, 0.172)
    return out
