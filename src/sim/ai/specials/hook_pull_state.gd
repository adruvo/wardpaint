class_name HookPullState
extends BrainState
## The hook flies (docs/gdd.md: a hook pull from 12 m): a player still in its reach and in
## his sight is caught, bitten and yanked toward him, off their feet, into the reach of his
## water. A player who stepped behind cover or out of reach is missed.


func enter(context: BrainContext) -> void:
	var attack: AttackDef = creature().def.attack_named(&"hook")
	intent().stand(&"hook")
	intent().look_at_point(context.player_position)
	brain.cool_down(attack)
	var reach: float = context.flat_distance(creature().position)
	var caught: bool = context.player_alive and brain.perception.sees and reach <= attack.hit_range
	var thrown: CreatureEvent = CreatureEvent.make(
		CreatureEvent.Kind.HOOKED, creature().id, 1.0 if caught else 0.0
	)
	thrown.direction = brain.attack_direction
	context.events.append(thrown)
	if not caught:
		return
	var toward: Vector3 = creature().position - context.player_position
	toward.y = 0.0
	context.player_push += toward.normalized() * attack.push_speed + Vector3.UP * attack.push_lift
	context.player_damage += attack.damage
	context.player_damage_from = creature().position
	context.events.append(
		CreatureEvent.make(CreatureEvent.Kind.HIT_PLAYER, creature().id, attack.damage)
	)


func step(_context: BrainContext) -> StringName:
	var active: float = creature().def.attack_named(&"hook").active_seconds
	return &"recover" if time >= active else &""
