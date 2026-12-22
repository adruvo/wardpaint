"""The score: three level layers in sync (explore, tension, fight), the menu theme and two stingers.

All three layers share tempo (80 BPM), key (D dorian), length (32 bars, 96 s), the drone and the low
strings, and go through the same reverb, so the game can crossfade them on combat intensity.
"""

import numpy as np

from instruments import bowed, church_bell, drone_flute, drone_reed, flute, frame_drum, hum, hz, pluck, reed
from synth import RATE, add, band, fold_tail, impulse_response, pan, ramp_out, reverb, seconds

BPM, BARS = 80, 32
BEAT = 60 / BPM
LOOP = BARS * 4 * BEAT
D, C, F, G, A = 0, -2, 3, 5, 7
ROOTS = [D, D, C, D, D, D, F, C, D, D, C, D, F, C, G, A, G, G, F, F, D, D, C, A, D, D, C, D, F, G, A, D]
THIRD = {D: 3, C: 4, F: 4, G: 4, A: 3}
LOW = 38
# The motif (beat, midi, beats): A, up to D, then down the dorian scale with its bright B.
MOTIF = [(0, 69, 0.5), (0.5, 74, 1.5), (2, 72, 0.5), (2.5, 69, 0.5), (3, 71, 1), (4, 69, 0.5), (4.5, 67, 0.5),
         (5, 65, 1), (6, 64, 0.5), (6.5, 62, 1.5)]
ANSWER = [(0, 62, 0.5), (0.5, 65, 0.5), (1, 69, 1.5), (2.5, 67, 0.5), (3, 65, 0.5), (3.5, 64, 0.5), (4, 62, 2),
          (6, 60, 0.5), (6.5, 62, 1.5)]


def hall():
    """One space for the whole score, so separately played layers still sit in the same place."""
    rng = np.random.default_rng(1847)
    return [impulse_response(rng, 3.4, 3.0, 1.5, early=((0.031, 0.25), (0.047, 0.2), (0.069, 0.15)), low=50, high=8000) for _ in range(2)]


class Mix:
    """A stereo dry bus and a reverb send; notes are placed in beats with slight human timing."""

    def __init__(self, rng, beats_per_second, loop, tail=6.0):
        self.rng, self.beat, self.loop = rng, 1 / beats_per_second, loop
        self.dry = np.zeros((int((loop + tail) * RATE), 2))
        self.send = np.zeros_like(self.dry)

    def put(self, beat, sound, position, gain, wet=0.35, swing=0.006):
        at = max(0.0, beat * self.beat + self.rng.uniform(-swing, swing))
        placed = pan(sound * gain, position)
        for bus, level in ((self.dry, 1.0), (self.send, wet)):
            for side in range(2):
                add(bus[:, side], placed[:, side] * level, at)

    def hold(self, sound, position, gain, wet=0.35):
        """A part that is already exactly one loop long (drones)."""
        placed = pan(sound * gain, position)
        self.dry[: len(placed)] += placed
        self.send[: len(placed)] += placed * wet

    def render(self, looped=True):
        rooms = hall()
        wet = np.stack([reverb(self.send[:, side], rooms[side], 1.0, 0.0)[: len(self.dry)] for side in range(2)], axis=1)
        mixed = band(self.dry + wet * 0.55, 25, RATE / 2)
        if looped:
            return np.stack([fold_tail(mixed[:, side], self.loop) for side in range(2)], axis=1)
        return ramp_out(mixed[: int(self.loop * RATE)], 0.8)


def beats(count):
    return count * BEAT


def melody(mix, notes, start, play, position, gain, wet=0.4, shift=0):
    for beat, note, length in notes:
        mix.put(start + beat, play(note + shift, beats(length) * 1.05 + 0.15), position, gain, wet)


def flute_note(rng, velocity=0.8):
    return lambda note, length: flute(rng, np.full(len(seconds(length)), hz(note)), velocity * rng.uniform(0.9, 1.05))


def prefuk(rng, mix, start, gain):
    """The fujara flourish: a quick fall down the overtones of D before a phrase."""
    steps = (12, 10, 9, 8, 6, 5, 4)
    curve = np.concatenate([np.full(int(0.075 * RATE), hz(26) * k) for k in steps] + [np.full(int(1.2 * RATE), hz(26) * 4)])
    mix.put(start, flute(rng, curve, 0.7, breath=0.7, attack=0.04, release=0.6), -0.2, gain, 0.5)


def base(rng, mix):
    """Shared by all three layers: the fujara drone on D and low open fifths that follow the roots."""
    mix.hold(drone_flute(rng, 50, LOOP, 1.0), 0.0, 0.28, 0.4)
    for bar in range(0, BARS, 2):
        root = LOW + ROOTS[bar] + 12
        for note, position in ((root - 12, -0.3), (root - 5, 0.3)):
            mix.put(bar * 4, bowed(rng, note, beats(8) + 0.6, 0.6, attack=1.4, release=2.0), position, 0.22, 0.45, 0.0)


def explore_parts(rng, mix):
    play = flute_note(rng)
    for bar, phrase, shift in ((1, MOTIF, 0), (9, ANSWER, 0), (17, MOTIF, -2), (25, MOTIF, 0), (29, ANSWER, 0)):
        melody(mix, phrase, bar * 4, play, -0.2, 0.55, 0.45, shift)
    prefuk(rng, mix, 23 * 4 + 1, 0.3)
    for bar in (4, 12, 20, 28):
        root = LOW + ROOTS[bar] + 24
        for note, position in ((root + 7, -0.5), (root + 12, 0.5)):
            mix.put(bar * 4, bowed(rng, note, beats(10), 0.5, attack=2.5, release=3.0), position, 0.12, 0.6)
    for bar, note in ((0, 62), (8, 57), (16, 62), (24, 57)):
        mix.put(bar * 4 + 2, church_bell(rng, hz(note), 6.0, 1.0, distance=0.7), 0.45, 0.08, 0.8)


def drum_hit(rng, velocity, size=1.0, edge=0.0):
    return frame_drum(rng, velocity * rng.uniform(0.88, 1.06), size, edge)


def tension_parts(rng, mix):
    for bar in range(BARS):
        mix.put(bar * 4, drum_hit(rng, 1.0), -0.05, 0.4, 0.25, 0.012)
        mix.put(bar * 4 + 2, drum_hit(rng, 0.7), -0.05, 0.5, 0.25, 0.012)
        if bar % 2:
            mix.put(bar * 4 + 3.5, drum_hit(rng, 0.4, edge=0.6), -0.05, 0.5, 0.25, 0.012)
    for bar in range(0, BARS, 2):
        root = LOW + ROOTS[bar] + 24
        for note, position in ((root, -0.6), (root + THIRD[ROOTS[bar]], 0.6), (root + 7, 0.1)):
            mix.put(bar * 4, bowed(rng, note, beats(8) + 0.3, 0.5, attack=0.6, release=0.8, tremolo=80 / 60 * 4), position, 0.1, 0.4)
    for bar in range(0, BARS, 4):
        root = LOW + ROOTS[bar] + 12
        for note, position in ((root, -0.35), (root + 7, 0.35), (root + 12, 0.0)):
            mix.put(bar * 4, hum(rng, note, beats(16) + 0.5, 0.7), position, 0.3, 0.5)
    hum_line = lambda note, length: hum(rng, note, length, 0.8, voices=3)
    melody(mix, [(b * 2, n - 12, l * 2) for b, n, l in MOTIF], 24 * 4, hum_line, 0.15, 0.4, 0.5)
    melody(mix, MOTIF, 8 * 4, flute_note(rng, 0.7), -0.2, 0.45, 0.45)


def fight_parts(rng, mix):
    accents = (1.0, 0.35, 0.6, 0.35, 0.9, 0.35, 0.65, 0.5)
    for bar in range(BARS):
        for step, size in enumerate(accents):
            edge = 0.0 if size > 0.8 else 0.7
            mix.put(bar * 4 + step / 2, drum_hit(rng, size, 0.9, edge), -0.15, 0.3, 0.2, 0.008)
        for beat in (0, 1.5, 2.5):
            mix.put(bar * 4 + beat, drum_hit(rng, 1.0 if beat == 0 else 0.8, 1.6), 0.15, 0.36, 0.2, 0.008)
        if bar % 4 == 3:
            for step in range(4):
                mix.put(bar * 4 + 3 + step / 4, drum_hit(rng, 0.45 + 0.12 * step, 0.9, 0.5), -0.15, 0.3, 0.2, 0.006)
        root = LOW + ROOTS[bar]
        for step, offset in enumerate((0, 0, 12, 0, 7, 0, 10, 7)):
            mix.put(bar * 4 + step / 2, bowed(rng, root + offset, beats(0.45), 0.9 if step % 2 == 0 else 0.6, attack=0.02, release=0.08, voices=2), 0.0, 0.3, 0.15, 0.004)
    mix.hold(drone_reed(rng, (50, 57), LOOP, 1.0), 0.25, 0.09, 0.35)
    minor = [(b, 70 if n == 71 else n, l) for b, n, l in MOTIF]
    play = lambda note, length: reed(rng, note, length, 0.8)
    for bar, phrase, shift in ((4, minor, 0), (12, ANSWER, 0), (20, minor, 0), (28, minor, 0), (30, ANSWER, 0)):
        for beat, note, length in phrase:
            mix.put(bar * 4 + beat - 0.08, reed(rng, 79, 0.05, 0.6), 0.25, 0.22, 0.35, 0.002)
            mix.put(bar * 4 + beat, play(note + shift, beats(length) * 0.92), 0.25, 0.24, 0.35, 0.004)


def layer(parts):
    def make(rng):
        mix = Mix(rng, BPM / 60, LOOP)
        base(np.random.default_rng(97), mix)
        parts(rng, mix)
        return mix.render()

    return make


music_explore = layer(explore_parts)
music_tension = layer(tension_parts)
music_fight = layer(fight_parts)

MENU_BPM, MENU_BARS = 64, 16
MENU_ROOTS = [D, D, C, D, F, C, D, D, G, G, F, C, D, C, A, D]


def music_menu(rng):
    """The theme alone at night: drone, slow strings, the motif on the flute and a cimbalom's echo."""
    loop = MENU_BARS * 4 * 60 / MENU_BPM
    mix = Mix(rng, MENU_BPM / 60, loop)
    beat = 60 / MENU_BPM
    mix.hold(drone_flute(rng, 50, loop, 1.0), 0.0, 0.3, 0.45)
    for bar in range(0, MENU_BARS, 2):
        root = LOW + MENU_ROOTS[bar] + 12
        for note, position in ((root, -0.4), (root + 7, 0.4), (root + 12 + THIRD[MENU_ROOTS[bar]], 0.0)):
            mix.put(bar * 4, bowed(rng, note, 8 * beat + 1.0, 0.5, attack=2.0, release=2.5), position, 0.16, 0.5)
    play = lambda note, length: flute(rng, np.full(len(seconds(length)), hz(note)), 0.8)
    for bar, phrase, shift in ((2, MOTIF, 0), (4, ANSWER, 0), (10, MOTIF, -2), (12, ANSWER, 0)):
        for at, note, length in phrase:
            mix.put(bar * 4 + at, play(note + shift, length * beat * 1.05 + 0.2), -0.2, 0.5, 0.5)
    for at, note, length in MOTIF:
        mix.put(6 * 4 + at, pluck(rng, note + 12, 2.5, 0.6), 0.4, 0.22, 0.55)
    prefuk(rng, mix, 9 * 4 + 1, 0.3)
    for bar, note in ((0, 62), (8, 57), (14, 62)):
        mix.put(bar * 4, church_bell(rng, hz(note), 6.0, 1.0, distance=0.75), 0.5, 0.08, 0.8)
    return mix.render()


def stinger_results(rng):
    """The dominant, then D major: warm strings, the hum, the flute landing on the tonic, a bell."""
    mix = Mix(rng, 1.0, 4.0, tail=0.0)
    for note in (45, 57, 61, 64):
        mix.put(0.0, bowed(rng, note, 1.15, 0.5, attack=0.15, release=0.3), 0.0 if note < 50 else 0.3, 0.2, 0.4)
    for note, position in ((38, 0.0), (50, -0.3), (57, 0.3), (62, -0.1), (66, 0.2), (69, 0.0)):
        mix.put(1.0, bowed(rng, note, 3.0, 0.55, attack=0.25, release=1.6), position, 0.2, 0.45)
    for note in (50, 57, 62):
        mix.put(1.0, hum(rng, note, 3.0, 0.6), 0.0, 0.25, 0.5)
    for at, note, length in ((0.0, 69, 0.5), (0.45, 73, 0.55), (0.95, 74, 2.6)):
        mix.put(at, flute(rng, np.full(len(seconds(length)), hz(note)), 0.8, attack=0.05, release=0.9), -0.2, 0.5, 0.45)
    mix.put(1.0, church_bell(rng, hz(74), 3.0, 1.0, distance=0.3), 0.4, 0.12, 0.5)
    return mix.render(looped=False)


def stinger_death(rng):
    """A heavy drum, low strings sinking into a cluster, a muffled bell and the flute falling."""
    length = 2.5
    mix = Mix(rng, 1.0, length, tail=0.0)
    mix.put(0.0, frame_drum(rng, 1.0, 1.8), 0.0, 0.4, 0.35)
    for note, position in ((26, 0.0), (38, -0.3), (41, 0.3), (37, 0.0)):
        mix.put(0.05, bowed(rng, note, 2.4, 0.6, attack=0.4, release=1.4), position, 0.22, 0.4)
    t = seconds(2.2)
    mix.put(0.25, flute(rng, hz(62) * np.exp(-t * 0.06), 0.7, breath=0.8, release=1.0), -0.2, 0.45, 0.5)
    mix.put(0.0, church_bell(rng, hz(50), 2.5, 1.0, distance=0.85), 0.3, 0.3, 0.6)
    return mix.render(looped=False)
