class_name AttackState
extends BrainState
## The active window of an attack: a grab in place or a lunge along the aimed line. The
## player is hurt once, on the first tick of the window inside hit range.

var _connected: bool = false
var _start: Vector3 = Vector3.ZERO


func enter(context: BrainContext) -> void:
	_connected = false
	_start = creature().position
	var attack: AttackDef = creature().def.first_attack()
	if attack.lunge_speed > 0.0:
		var end: Vector3 = _start + brain.attack_direction * attack.lunge_distance
		intent().go(end, attack.lunge_speed, &"attack", true)
	else:
		intent().stand(&"attack")
	intent().look_at_point(_start + brain.attack_direction * 4.0)
	context.tokens.take(creature().id)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.ATTACK, creature().id))


func step(context: BrainContext) -> StringName:
	var attack: AttackDef = creature().def.first_attack()
	if not _connected and context.player_alive:
		var reach: float = creature().position.distance_to(context.player_position)
		if reach <= attack.hit_range:
			_connected = true
			context.player_damage += attack.damage
			context.player_damage_from = creature().position
			var hit: CreatureEvent = CreatureEvent.make(
				CreatureEvent.Kind.HIT_PLAYER, creature().id, attack.damage
			)
			context.events.append(hit)
	var travelled: float = creature().position.distance_to(_start)
	var lunge_over: bool = attack.lunge_speed > 0.0 and travelled >= attack.lunge_distance
	if time >= attack.active_seconds or lunge_over:
		return &"recover"
	return &""
