"""Loudness: a BS.1770 style estimate (K-weighted, gated RMS) used to set the music level."""

import numpy as np
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import lfilter

from synth import RATE, samples


def _biquad_shelf():
    gain, q, centre = 4.0, 1 / np.sqrt(2), 1500.0
    a_gain = 10 ** (gain / 40)
    w0 = 2 * np.pi * centre / RATE
    alpha = np.sin(w0) / (2 * q)
    root = 2 * np.sqrt(a_gain) * alpha
    b = [a_gain * ((a_gain + 1) + (a_gain - 1) * np.cos(w0) + root), -2 * a_gain * ((a_gain - 1) + (a_gain + 1) * np.cos(w0)),
         a_gain * ((a_gain + 1) + (a_gain - 1) * np.cos(w0) - root)]
    a = [(a_gain + 1) - (a_gain - 1) * np.cos(w0) + root, 2 * ((a_gain - 1) - (a_gain + 1) * np.cos(w0)),
         (a_gain + 1) - (a_gain - 1) * np.cos(w0) - root]
    return b, a


def _biquad_high_pass():
    w0 = 2 * np.pi * 38.0 / RATE
    alpha = np.sin(w0) / (2 * 0.5)
    b = [(1 + np.cos(w0)) / 2, -(1 + np.cos(w0)), (1 + np.cos(w0)) / 2]
    a = [1 + alpha, -2 * np.cos(w0), 1 - alpha]
    return b, a


def integrated(signal):
    """Gated loudness in LUFS (estimate): 400 ms blocks, 75 % overlap, -70 absolute and -10 relative gates."""
    weighted = lfilter(*_biquad_shelf(), signal, axis=0)
    weighted = lfilter(*_biquad_high_pass(), weighted, axis=0)
    power = np.sum(weighted**2, axis=1) if weighted.ndim == 2 else weighted**2
    window, hop = int(0.4 * RATE), int(0.1 * RATE)
    power = np.concatenate([power, np.zeros(max(0, window - len(power)))])
    sums = np.concatenate([[0.0], np.cumsum(power)])
    starts = np.arange(0, len(power) - window + 1, hop)
    blocks = (sums[starts + window] - sums[starts]) / window
    level = -0.691 + 10 * np.log10(blocks + 1e-20)
    loud = blocks[level > -70]
    relative = -0.691 + 10 * np.log10(np.mean(loud)) - 10
    return -0.691 + 10 * np.log10(np.mean(blocks[(level > -70) & (level > relative)]))


def limit(signal, ceiling_db, looped):
    """Look-ahead peak limiter: the gain dips smoothly over about 30 ms around each peak that is too high."""
    ceiling = 10 ** (ceiling_db / 20)
    level = np.max(np.abs(signal), axis=1) if signal.ndim == 2 else np.abs(signal)
    gain = np.minimum(1.0, ceiling / np.maximum(level, 1e-12))
    span = samples(0.015)
    mode = "wrap" if looped else "nearest"
    gain = uniform_filter1d(minimum_filter1d(gain, 2 * span + 1, mode=mode), span + 1, mode=mode)
    return signal * (gain[:, None] if signal.ndim == 2 else gain), float(np.min(gain))


def to_loudness(signal, target, looped, ceiling_db=-1.5):
    """Scales to the target LUFS estimate, limiting the few peaks that would pass the ceiling.

    Returns the signal and the deepest gain reduction in dB (0 when nothing was limited)."""
    deepest = 1.0
    for _ in range(4):
        signal = signal * 10 ** ((target - integrated(signal)) / 20)
        signal, least = limit(signal, ceiling_db, looped)
        deepest *= least
    return signal, 20 * np.log10(deepest)
