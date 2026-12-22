class_name GhostTrack
extends RefCounted
## A recorded pose stream of a time trial run (docs/architecture.md, "Ghosts"): position,
## yaw and the weapon slot at 20 Hz. Nothing is simulated on playback, so a ghost plays
## back the same on every machine. Stored as millimetre deltas, compressed.

const RATE: float = 20.0
const FORMAT: int = 1
const MAGIC: int = 0x57504748

var positions: PackedVector3Array = PackedVector3Array()
var yaws: PackedFloat32Array = PackedFloat32Array()
var slots: PackedByteArray = PackedByteArray()

var _since_sample: float = 1000.0


func sample_count() -> int:
	return positions.size()


func duration() -> float:
	return float(maxi(positions.size() - 1, 0)) / RATE


## Called every tick; keeps one pose per 1/RATE seconds.
func record(dt: float, where: Vector3, yaw: float, slot: int) -> void:
	_since_sample += dt
	if _since_sample + 0.0001 < 1.0 / RATE and not positions.is_empty():
		return
	_since_sample = 0.0
	positions.append(where)
	yaws.append(wrapf(yaw, -PI, PI))
	slots.append(clampi(slot, 0, 255))


## Pose at time t (seconds), interpolated. Holds the last pose after the end.
func position_at(time: float) -> Vector3:
	if positions.is_empty():
		return Vector3.ZERO
	var place: float = clampf(time * RATE, 0.0, float(positions.size() - 1))
	var index: int = floori(place)
	var next: int = mini(index + 1, positions.size() - 1)
	return positions[index].lerp(positions[next], place - float(index))


func yaw_at(time: float) -> float:
	if yaws.is_empty():
		return 0.0
	var place: float = clampf(time * RATE, 0.0, float(yaws.size() - 1))
	var index: int = floori(place)
	var next: int = mini(index + 1, yaws.size() - 1)
	return lerp_angle(yaws[index], yaws[next], place - float(index))


func slot_at(time: float) -> int:
	if slots.is_empty():
		return 0
	return slots[clampi(roundi(time * RATE), 0, slots.size() - 1)]


func to_bytes() -> PackedByteArray:
	var raw: StreamPeerBuffer = StreamPeerBuffer.new()
	raw.put_32(MAGIC)
	raw.put_32(FORMAT)
	raw.put_32(positions.size())
	var last: Vector3i = Vector3i.ZERO
	for index: int in positions.size():
		var now: Vector3i = Vector3i(positions[index] * 1000.0)
		var delta: Vector3i = now - last
		var small: bool = maxi(maxi(absi(delta.x), absi(delta.y)), absi(delta.z)) < 32000
		if index > 0 and small:
			raw.put_8(0)
			raw.put_16(delta.x)
			raw.put_16(delta.y)
			raw.put_16(delta.z)
		else:
			raw.put_8(1)
			raw.put_32(now.x)
			raw.put_32(now.y)
			raw.put_32(now.z)
		last = now
		raw.put_16(roundi(yaws[index] * 10000.0))
		raw.put_u8(slots[index])
	var data: PackedByteArray = raw.data_array
	var packed: PackedByteArray = data.compress(FileAccess.COMPRESSION_ZSTD)
	var result: StreamPeerBuffer = StreamPeerBuffer.new()
	result.put_32(data.size())
	result.put_data(packed)
	return result.data_array


## Reads bytes written by to_bytes(). Returns null for anything broken.
static func from_bytes(bytes: PackedByteArray) -> GhostTrack:
	if bytes.size() < 8:
		return null
	var outer: StreamPeerBuffer = StreamPeerBuffer.new()
	outer.data_array = bytes
	var size: int = outer.get_32()
	if size <= 12 or size > 50_000_000:
		return null
	var data: PackedByteArray = bytes.slice(4).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if data.size() != size:
		return null
	var raw: StreamPeerBuffer = StreamPeerBuffer.new()
	raw.data_array = data
	if raw.get_32() != MAGIC or raw.get_32() != FORMAT:
		return null
	var count: int = raw.get_32()
	if count < 0 or count * 9 > size:
		return null
	var track: GhostTrack = GhostTrack.new()
	var last: Vector3i = Vector3i.ZERO
	for index: int in count:
		if raw.get_available_bytes() < 9:
			return null
		var absolute: bool = raw.get_8() == 1
		if absolute:
			last = Vector3i(raw.get_32(), raw.get_32(), raw.get_32())
		else:
			last += Vector3i(raw.get_16(), raw.get_16(), raw.get_16())
		track.positions.append(Vector3(last) / 1000.0)
		track.yaws.append(float(raw.get_16()) / 10000.0)
		track.slots.append(raw.get_u8())
	return track
