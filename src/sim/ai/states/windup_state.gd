class_name WindupState
extends BrainState
## The readable tell before every attack: a pose and a sound, at least 0.4 s (docs/gdd.md).


func enter(context: BrainContext) -> void:
	intent().stand(&"windup")
	intent().look_at_point(context.player_position)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.WINDUP, creature().id))


func step(context: BrainContext) -> StringName:
	var attack: AttackDef = creature().def.first_attack()
	intent().look_at_point(context.player_position)
	if time >= attack.windup_seconds:
		brain.aim_attack(context.player_position)
		return &"attack"
	return &""
