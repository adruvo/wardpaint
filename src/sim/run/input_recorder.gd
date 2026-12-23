class_name InputRecorder
extends RefCounted
## A run as the stream of its TickInput records plus a hash of the rules' state every 60
## ticks (docs/architecture.md "Determinism and replays"). Replaying the stream on the same
## build and machine must meet every hash; the first tick where one differs tells where a
## rule stopped being deterministic. Saved as a small compressed file.

const HASH_EVERY: int = 60
const MAGIC: int = 0x57505250
const FORMAT: int = 1
## Bytes of one tick: move (2 x float), yaw and pitch (2 x double), button bits, ward slot,
## weapon slot, weapon step.
const RECORD_SIZE: int = 29
const BUTTONS: Array[StringName] = [
	&"jump_pressed",
	&"jump_held",
	&"crouch_held",
	&"fire_held",
	&"fire_pressed",
	&"ward_pressed",
	&"next_ward_pressed",
	&"last_weapon_pressed",
	&"quick_axe_pressed",
	&"use_pressed",
]

var level_id: StringName = &""
var seed_value: int = 0
## Hash after tick HASH_EVERY, 2 x HASH_EVERY, and so on.
var hashes: PackedInt64Array = PackedInt64Array()

var _stream: StreamPeerBuffer = StreamPeerBuffer.new()
var _ticks: int = 0


func _init(level: StringName = &"", seed_number: int = 0) -> void:
	level_id = level
	seed_value = seed_number


func tick_count() -> int:
	return _ticks


## Keeps the input of a tick that was just stepped. state_hash (returns int) is called
## after every HASH_EVERY ticks.
func record(input: TickInput, state_hash: Callable) -> void:
	_stream.put_float(input.move.x)
	_stream.put_float(input.move.y)
	_stream.put_double(input.yaw)
	_stream.put_double(input.pitch)
	var bits: int = 0
	for index: int in BUTTONS.size():
		if input.get(BUTTONS[index]) == true:
			bits |= 1 << index
	_stream.put_u16(bits)
	_stream.put_u8(clampi(input.ward_slot, 0, 255))
	_stream.put_u8(clampi(input.weapon_slot, 0, 255))
	_stream.put_8(clampi(input.weapon_step, -1, 1))
	_ticks += 1
	if _ticks % HASH_EVERY == 0:
		var value: int = state_hash.call()
		hashes.append(value)


## The input of a recorded tick (0 based).
func input_at(index: int) -> TickInput:
	var input: TickInput = TickInput.new()
	if index < 0 or index >= _ticks:
		push_error("Replay has no tick %d" % index)
		return input
	_stream.seek(index * RECORD_SIZE)
	input.move = Vector2(_stream.get_float(), _stream.get_float())
	input.yaw = _stream.get_double()
	input.pitch = _stream.get_double()
	var bits: int = _stream.get_u16()
	for button: int in BUTTONS.size():
		input.set(BUTTONS[button], bits & (1 << button) != 0)
	input.ward_slot = _stream.get_u8()
	input.weapon_slot = _stream.get_u8()
	input.weapon_step = _stream.get_8()
	_stream.seek(_stream.get_size())
	return input


## Steps the run again from its start: step (takes a TickInput) once per tick, state_hash
## (returns int) where a hash was recorded. Returns the first tick whose hash differs, or
## -1 when every hash matched.
func replay(step: Callable, state_hash: Callable) -> int:
	for index: int in _ticks:
		step.call(input_at(index))
		var tick: int = index + 1
		if tick % HASH_EVERY != 0:
			continue
		var value: int = state_hash.call()
		if value != hashes[tick / HASH_EVERY - 1]:
			return tick
	return -1


func to_bytes() -> PackedByteArray:
	var raw: PackedByteArray = _stream.data_array
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	out.put_32(MAGIC)
	out.put_32(FORMAT)
	out.put_64(seed_value)
	out.put_utf8_string(String(level_id))
	out.put_32(_ticks)
	out.put_32(hashes.size())
	for value: int in hashes:
		out.put_64(value)
	out.put_32(raw.size())
	out.put_data(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out.data_array


## Reads bytes written by to_bytes(). Returns null (and logs why) for anything broken.
static func from_bytes(bytes: PackedByteArray) -> InputRecorder:
	var data: StreamPeerBuffer = StreamPeerBuffer.new()
	data.data_array = bytes
	if bytes.size() < 24 or data.get_32() != MAGIC or data.get_32() != FORMAT:
		push_error("Not a replay of this format")
		return null
	var recorder: InputRecorder = InputRecorder.new()
	recorder.seed_value = data.get_64()
	recorder.level_id = StringName(data.get_utf8_string())
	var ticks: int = data.get_32()
	var hash_count: int = data.get_32()
	if ticks < 0 or hash_count != ticks / HASH_EVERY or data.get_available_bytes() < hash_count * 8:
		push_error("Replay header is broken")
		return null
	for index: int in hash_count:
		recorder.hashes.append(data.get_64())
	var size: int = data.get_32()
	var packed: PackedByteArray = bytes.slice(data.get_position())
	var raw: PackedByteArray = packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if size != ticks * RECORD_SIZE or raw.size() != size:
		push_error("Replay input stream is broken")
		return null
	recorder._stream.data_array = raw
	recorder._stream.seek(raw.size())
	recorder._ticks = ticks
	return recorder
