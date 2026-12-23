class_name PounceState
extends BrainState
## The mora's leap along the line locked at the end of her wind-up. Reaching the player
## she lands on their chest and pins them; a missed leap ends in the open (recover).

var _start: Vector3 = Vector3.ZERO


func enter(context: BrainContext) -> void:
	var attack: AttackDef = creature().def.first_attack()
	_start = creature().position
	var end: Vector3 = _start + brain.attack_direction * attack.lunge_distance
	intent().go(end, attack.lunge_speed, &"attack", true)
	intent().look_at_point(end)
	context.tokens.take(creature().id)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.ATTACK, creature().id))


func step(context: BrainContext) -> StringName:
	var attack: AttackDef = creature().def.first_attack()
	var reach: float = creature().position.distance_to(context.player_position)
	if context.player_alive and reach <= attack.hit_range:
		context.player_damage += attack.damage
		context.player_damage_from = creature().position
		context.events.append(
			CreatureEvent.make(CreatureEvent.Kind.HIT_PLAYER, creature().id, attack.damage)
		)
		return &"pin"
	var travelled: float = creature().position.distance_to(_start)
	if time >= attack.active_seconds or travelled >= attack.lunge_distance:
		return &"recover"
	return &""
