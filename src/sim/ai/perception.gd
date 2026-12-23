class_name Perception
extends RefCounted
## What a creature knows about the player: seen now, last known position, heard shots.
## Sight needs range, the view cone and a clear line; an alerted creature sees all around.

## A creature that has lost its lead in a fight still knows roughly where the player went
## while the player is this close (scent and noise): it keeps hunting instead of standing
## at the last place it saw them, so a fight never stalls with both sides out of sight.
const SCENT_RANGE: float = 40.0

var alerted: bool = false
var sees: bool = false
var last_known: Vector3 = Vector3.ZERO
var since_seen: float = 1000.0


## Updates sight. Cheap tests first; the line-of-sight ray only when they pass.
func sense(
	creature: CreatureState, player_eye: Vector3, query: WorldQuery, dt_since_last: float
) -> bool:
	since_seen += dt_since_last
	sees = false
	var eye: Vector3 = creature.position + Vector3.UP * creature.def.height * 0.85
	var offset: Vector3 = player_eye - eye
	var distance: float = offset.length()
	if distance > creature.def.sight_range:
		return false
	if not alerted and distance > 3.0:
		var flat: Vector3 = Vector3(offset.x, 0.0, offset.z).normalized()
		var half_cone: float = deg_to_rad(creature.def.view_cone_degrees * 0.5)
		if creature.facing.angle_to(flat) > half_cone:
			return false
	if not query.line_of_sight(eye, player_eye):
		return false
	sees = true
	last_known = player_eye
	since_seen = 0.0
	var newly: bool = not alerted
	alerted = true
	return newly


## A shot or a loud sound at the point. Returns true when it alerted the creature.
func hear(creature: CreatureState, source: Vector3, loudness_radius: float) -> bool:
	var reach: float = minf(loudness_radius, creature.def.hearing_range)
	if creature.position.distance_to(source) > reach:
		return false
	last_known = source
	since_seen = minf(since_seen, creature.def.memory_seconds * 0.5)
	var newly: bool = not alerted
	alerted = true
	return newly


## Follows the player's trail when they are within scent range; true when it did.
func follow_scent(eye: Vector3, player_position: Vector3) -> bool:
	if not alerted:
		return false
	var flat: Vector3 = player_position - eye
	flat.y = 0.0
	if flat.length() > SCENT_RANGE:
		return false
	last_known = player_position
	return true


## The creature still has a lead on the player.
func remembers(memory_seconds: float) -> bool:
	return alerted and since_seen <= memory_seconds


func alert_at(point: Vector3) -> void:
	alerted = true
	last_known = point
	since_seen = 0.0
