class_name CircleState
extends BrainState
## Pack hunters orbit the player at the circle radius, then one at a time asks the pack
## and the attack tokens for a lunge (docs/gdd.md: "circle at 10 m, then one lunges").
## While a leader lives, a second wolf joins a lunge at once (lunges in pairs), and the
## leader stops to howl the strays back.
## A wolf that has lost sight of the player for a moment stops orbiting and closes in along
## the navigation path, so a ring point behind a wall or a fence never becomes a stand-off
## in which neither side can see the other.

const LOST_SIGHT_SECONDS: float = 1.5
## A wolf joins its partner's lunge after this beat, so the pair reads as two.
const PAIR_DELAY: float = 0.25

var _wait: float = 2.0
var _direction: float = 1.0


func enter(context: BrainContext) -> void:
	var def: CreatureDef = creature().def
	_wait = context.rng.range_float(def.circle_min_seconds, def.circle_max_seconds)
	_direction = 1.0 if context.rng.chance(0.5) else -1.0
	intent().animation = &"move"


func step(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	var center: Vector3 = brain.chase_goal(context)
	var offset: Vector3 = creature().position - center
	offset.y = 0.0
	if offset.length_squared() < 0.01:
		offset = Vector3.FORWARD
	var radius: float = offset.length()
	var angle: float = atan2(offset.x, offset.z)
	var step_angle: float = _direction * def.circle_speed / maxf(def.circle_radius, 1.0) * 0.5
	var ring: Vector3 = center + Vector3(sin(angle + step_angle), 0.0, cos(angle + step_angle))
	ring = center + (ring - center).normalized() * def.circle_radius
	var far_off: bool = absf(radius - def.circle_radius) > 4.0
	var speed: float = def.run_speed if far_off else def.circle_speed
	if brain.perception.since_seen >= LOST_SIGHT_SECONDS:
		intent().go(center, def.run_speed, &"run")
	else:
		intent().go(ring, speed, &"run" if far_off else &"move")
	intent().look_at_point(context.player_position)
	if not brain.perception.remembers(def.memory_seconds):
		if not brain.perception.follow_scent(creature().position, context.player_position):
			return &"idle"
	var pack: Pack = creature().pack
	if pack != null and pack.leader == creature() and pack.wants_call(context.player_position):
		return &"call"
	var ready: bool = time >= _wait or (pack != null and pack.pair_open() and time >= PAIR_DELAY)
	if ready and brain.perception.sees and context.player_alive:
		if _may_lunge(context):
			return &"windup"
	return &""


func _may_lunge(context: BrainContext) -> bool:
	var attack: AttackDef = creature().def.first_attack()
	if attack == null or context.flat_distance(creature().position) > attack.start_range:
		return false
	var pack: Pack = creature().pack
	if pack != null and not pack.try_lunge(creature().id):
		return false
	if context.tokens.take(creature().id):
		return true
	if pack != null:
		pack.end_lunge(creature().id)
	return false
