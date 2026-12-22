"""Synthesis primitives shared by every sound: noise, filters, resonators, grains, spaces."""

import numpy as np
from scipy.signal import butter, fftconvolve, istft, lfilter, resample_poly, sosfilt, stft

RATE = 44100
NYQUIST_GUARD = 16000.0


def samples(length):
    return int(round(length * RATE))


def seconds(length):
    return np.arange(samples(length)) / RATE


def silence(length):
    return np.zeros(samples(length))


def noise(rng, length):
    return rng.standard_normal(samples(length))


def band(signal, low, high, order=2):
    """Butterworth band, low or high pass; low <= 0 or high >= Nyquist drops that edge."""
    if low <= 0:
        sos = butter(order, high, "lowpass", fs=RATE, output="sos")
    elif high >= RATE / 2:
        sos = butter(order, low, "highpass", fs=RATE, output="sos")
    else:
        sos = butter(order, [low, high], "bandpass", fs=RATE, output="sos")
    return sosfilt(sos, signal, axis=0)


def decay(length, half):
    return np.exp(-seconds(length) * np.log(2) / half)


def ramp_in(signal, length):
    count = min(samples(length), len(signal))
    if count > 0:
        signal[:count] *= np.linspace(0, 1, count)[:, None] if signal.ndim == 2 else np.linspace(0, 1, count)
    return signal


def ramp_out(signal, length):
    count = min(samples(length), len(signal))
    if count > 0:
        curve = np.linspace(1, 0, count) ** 2
        signal[-count:] *= curve[:, None] if signal.ndim == 2 else curve
    return signal


def hump(length, peak_at, rise=2.0, fall=2.0):
    """A smooth one-bump envelope reaching 1 at peak_at seconds."""
    t = seconds(length)
    up = np.clip(t / max(peak_at, 1e-4), 0, 1) ** rise
    down = np.clip((length - t) / max(length - peak_at, 1e-4), 0, 1) ** fall
    return np.where(t < peak_at, up, down)


def burst(rng, length, low, high, half, attack=0.0005):
    """Filtered noise with a short linear attack and an exponential decay."""
    out = band(noise(rng, length), low, high) * decay(length, half)
    return ramp_in(out, attack)


def add(total, piece, at):
    """Mixes piece into total starting at `at` seconds; whatever runs past the end is cut."""
    start = samples(at)
    if start >= len(total):
        return total
    piece = piece[: len(total) - start]
    total[start : start + len(piece)] += piece
    return total


def phase(freq):
    """Phase in radians for a frequency curve (Hz per sample)."""
    return 2 * np.pi * np.cumsum(freq) / RATE


def resonator(signal, freq, bandwidth):
    """Two-pole band-pass with zeros at DC and Nyquist, peak gain about 1."""
    r = np.exp(-np.pi * bandwidth / RATE)
    w = 2 * np.pi * freq / RATE
    gain = (1 - r * r) / 2
    return lfilter([gain, 0.0, -gain], [1.0, -2 * r * np.cos(w), r * r], signal, axis=0)


def modes(excitation, table):
    """Modal body: each (frequency, seconds to -60 dB, amplitude) rings when excited."""
    out = np.zeros_like(excitation, dtype=float)
    for freq, t60, amp in table:
        if freq >= NYQUIST_GUARD:
            continue
        bandwidth = 6.91 / (np.pi * t60)
        r = np.exp(-np.pi * bandwidth / RATE)
        out += resonator(excitation, freq, bandwidth) * amp / (1 - r * r)
    return out


def strike(rng, length, table, hardness=0.0004):
    """A modal body hit by a short noise impulse; hardness is the contact time in seconds."""
    hit = np.zeros(samples(length))
    contact = max(samples(hardness), 2)
    hit[:contact] = rng.standard_normal(contact) * np.hanning(contact)
    return modes(hit, table)


def formants(signal, table):
    """Parallel vocal-tract style resonances: (frequency, bandwidth, gain)."""
    return sum(resonator(signal, f, bw) * g for f, bw, g in table)


def shape(signal, gain):
    """Time-varying spectral shaping: gain(times, freqs) returns a (freqs, frames) matrix."""
    freqs, times, spec = stft(signal, RATE, nperseg=1024, noverlap=768)
    spec *= gain(times[None, :], freqs[:, None])
    _, out = istft(spec, RATE, nperseg=1024, noverlap=768)
    out = out[: len(signal)]
    return np.concatenate([out, np.zeros(len(signal) - len(out))])


def sweep_band(centre, width):
    """Gain function for `shape`: a log-gaussian band that follows centre(times)."""

    def gain(times, freqs):
        middle = centre(times)
        return np.exp(-0.5 * (np.log((freqs + 1) / middle) / width) ** 2)

    return gain


def voice(freq, tilt=1.2, limit=NYQUIST_GUARD, sub=0.0):
    """Band-limited glottal-like pulse train for a frequency curve; sub adds a period-doubled rasp."""
    ph = phase(freq)
    out = np.zeros(len(freq))
    top = int(limit / max(np.min(freq), 30)) + 1
    for k in range(1, min(top, 160)):
        taper = np.clip((limit - k * freq) / 1500, 0, 1)
        out += np.sin(k * ph) * taper / k**tilt
    if sub:
        out += sub * np.sin(ph / 2) * (0.6 + 0.4 * np.sin(ph * 1.5))
    return out


def grains(rng, length, times, make):
    """Scatters grains: make(rng, index) returns a short signal placed at each time."""
    total = silence(length)
    for index, at in enumerate(times):
        add(total, make(rng, index), at)
    return total


def crunch_grain(low, high, half_low, half_high):
    """A brittle fracture: a tiny noise click in a random band."""

    def make(rng, _index):
        centre = np.exp(rng.uniform(np.log(low), np.log(high)))
        half = rng.uniform(half_low, half_high)
        size = rng.uniform(0.2, 1.0) ** 1.5
        return burst(rng, half * 8, centre * 0.7, min(centre * 1.6, 20000), half, 0.0001) * size

    return make


def creak(rng, length, rate, loudness, table, jitter=0.25):
    """Stick-slip friction: an irregular pulse train (rate(t) pulses per second) ringing a modal body."""
    t = seconds(length)
    count = np.floor(np.cumsum(rate(t)) / RATE)
    starts = np.nonzero(np.diff(count))[0]
    pulses = np.zeros(len(t))
    for start in starts:
        at = int(start + rng.uniform(-jitter, jitter) * RATE / max(rate(t[start]), 1.0))
        if 0 <= at < len(t):
            pulses[at] += loudness(t[start]) * rng.uniform(0.4, 1.0)
    return modes(pulses, table)


def chime(rng, base, length, partials=((1.0, 1.1, 1.0), (2.01, 0.6, 0.5), (2.66, 0.42, 0.32), (3.98, 0.26, 0.22), (5.43, 0.16, 0.14))):
    """A small bell: inharmonic partials over a base frequency, struck with a hard mallet."""
    return strike(rng, length, tuple((base * ratio, t60, amp) for ratio, t60, amp in partials), 0.00012)


def density_times(rng, length, rate, envelope):
    """Poisson event times whose rate follows envelope(t) (0..1) times `rate` per second."""
    count = rng.poisson(rate * length)
    candidates = np.sort(rng.uniform(0, length, count * 3))
    keep = rng.uniform(0, 1, len(candidates)) < envelope(candidates) / 3
    return candidates[keep]


def impulse_response(rng, length, rt_low, rt_high, crossover=1800, early=(), low=60, high=9000):
    """Synthetic space: diffuse decaying noise, slower in the lows, plus discrete early echoes."""
    t = seconds(length)
    lows = band(noise(rng, length), low, crossover) * np.exp(-6.91 * t / rt_low)
    highs = band(noise(rng, length), crossover, high) * np.exp(-6.91 * t / rt_high)
    tail = (lows + highs) * np.clip(t / 0.004, 0, 1)
    for at, size in early:
        start = samples(at)
        if start < len(tail):
            tail[start] += size * rng.choice((-1, 1)) * 30
    return tail / np.sqrt(np.sum(tail**2))


def reverb(signal, ir, wet, dry=1.0):
    """Convolves with an impulse response; the result is longer by the response length."""
    wet_part = fftconvolve(signal, ir)
    out = wet_part * wet
    out[: len(signal)] += signal * dry
    return out


def stereo(left, right):
    size = max(len(left), len(right))
    out = np.zeros((size, 2))
    out[: len(left), 0] = left
    out[: len(right), 1] = right
    return out


def pan(signal, position):
    """Equal-power pan, position -1 (left) to 1 (right)."""
    angle = (position + 1) * np.pi / 4
    return np.stack([signal * np.cos(angle), signal * np.sin(angle)], axis=1)


def soft_clip(signal, drive):
    """Tape-like saturation, run at four times the rate so its new harmonics do not fold back."""
    wide = resample_poly(signal, 4, 1, axis=0)
    return resample_poly(np.tanh(wide * drive) / np.tanh(drive), 1, 4, axis=0)[: len(signal)]


def make_loop(signal, length, blend):
    """Seamless loop: the material after `length` is equal-power faded over the start."""
    count, overlap = samples(length), samples(blend)
    head = signal[:count].copy()
    tail = signal[count : count + overlap]
    angle = np.linspace(0, np.pi / 2, overlap)
    fade_in, fade_out = np.sin(angle), np.cos(angle)
    if signal.ndim == 2:
        fade_in, fade_out = fade_in[:, None], fade_out[:, None]
    head[:overlap] = head[:overlap] * fade_in + tail * fade_out
    return head


def fold_tail(signal, length):
    """Music loop: whatever rings past the loop end is added back onto its start."""
    count = samples(length)
    out = signal[:count].copy()
    rest = signal[count:]
    while len(rest):
        piece = rest[:count]
        out[: len(piece)] += piece
        rest = rest[count:]
    return out


def true_peak(signal):
    """Peak between the samples too, from four times oversampling."""
    return float(np.max(np.abs(resample_poly(signal, 4, 1, axis=0))))


def finish(signal, peak_db, loop=False):
    """Removes DC and rumble, scales the true peak to peak_db dBFS, and fades the ends of one-shots."""
    out = band(signal, 20, RATE / 2, 2) if not loop else signal - np.mean(signal, axis=0)
    if not loop:
        out = ramp_out(ramp_in(out, 0.0001), min(0.25, max(0.01, 0.15 * len(out) / RATE)))
    peak = true_peak(out)
    return out / max(peak, 1e-12) * 10 ** (peak_db / 20)
