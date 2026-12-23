class_name SessionHash
extends RefCounted
## One number for the state of the rules of a run, for input recordings (InputRecorder):
## the random stream, the clock, the player (where it stands, its motor, health, ammo,
## limewash), the weapon, wards, things in flight and every creature with its brain state.
## Values are rounded (centimetres, hundredths) so the hash names the state, not the last
## bit of a float.


static func of(session: Session, player_position: Vector3) -> int:
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	out.put_64(session.rng.get_state())
	out.put_64(session.run.elapsed_ms())
	out.put_32(session.run.kills)
	_vector(out, player_position)
	_vector(out, session.motor.velocity)
	out.put_8(1 if session.motor.grounded else 0)
	var player: PlayerState = session.player
	_number(out, player.health)
	_number(out, player.armour)
	_number(out, player.limewash)
	var ammo_types: PackedStringArray = PackedStringArray()
	for ammo_type: StringName in player.ammo:
		ammo_types.append(String(ammo_type))
	ammo_types.sort()
	for ammo_type: String in ammo_types:
		out.put_utf8_string(ammo_type)
		out.put_32(player.ammo[StringName(ammo_type)])
	out.put_utf8_string(String(session.weapons.current))
	_number(out, session.weapons.refire_left())
	for ward: Ward in session.wards.wards:
		out.put_32(ward.id)
		out.put_8(ward.stage)
		_vector(out, ward.position)
		_number(out, ward.age)
		out.put_32(ward.charges)
	for shot: Projectile in session.projectiles.shots:
		out.put_32(shot.id)
		_vector(out, shot.position)
	for creature: CreatureState in session.roster.creatures:
		out.put_32(creature.id)
		_vector(out, creature.position)
		_number(out, creature.health)
		var brain: Brain = session.roster.brain_of(creature.id)
		out.put_utf8_string(String(brain.state_name) if brain != null else "")
	var hashing: HashingContext = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(out.data_array)
	return hashing.finish().decode_s64(0)


static func _vector(out: StreamPeerBuffer, value: Vector3) -> void:
	out.put_32(roundi(value.x * 100.0))
	out.put_32(roundi(value.y * 100.0))
	out.put_32(roundi(value.z * 100.0))


static func _number(out: StreamPeerBuffer, value: float) -> void:
	out.put_32(roundi(value * 100.0))
