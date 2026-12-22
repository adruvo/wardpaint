class_name SfxSynth
extends RefCounted
## Tiny procedural interface sounds, made in code with no asset files.
## Replace the entries in Audio with real streams per game.

const MIX_RATE: int = 44100


## One enveloped tone that can glide from freq_start to freq_end. 16 bit mono.
static func tone(
	freq_start: float,
	freq_end: float,
	duration: float,
	volume: float = 0.4,
	noise_mix: float = 0.0,
	seed_value: int = 7
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(frames * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase: float = 0.0
	var attack: float = minf(0.004 * float(MIX_RATE), float(frames) * 0.2)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var freq: float = lerpf(freq_start, freq_end, progress)
		phase += TAU * freq / float(MIX_RATE)
		var envelope: float = minf(float(frame) / maxf(attack, 1.0), 1.0) * pow(1.0 - progress, 2.2)
		var value: float = sin(phase) * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		var sample: int = int(clampf(value * envelope * volume, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(frame * 2, sample)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream


static func hover() -> AudioStreamWAV:
	return tone(880.0, 990.0, 0.035, 0.16)


static func click() -> AudioStreamWAV:
	return tone(660.0, 440.0, 0.07, 0.32)


static func confirm() -> AudioStreamWAV:
	return tone(520.0, 1040.0, 0.14, 0.3)


static func back() -> AudioStreamWAV:
	return tone(440.0, 260.0, 0.11, 0.3)


static func error() -> AudioStreamWAV:
	return tone(180.0, 120.0, 0.18, 0.34, 0.25)
