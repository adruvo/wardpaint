class_name HookWindupState
extends BrainState
## The vodník swings his hook on its rope over his head: the tell before the throw, with
## the rattle of its chain, at least 0.4 s like every wind-up (docs/gdd.md).


func enter(context: BrainContext) -> void:
	intent().stand(&"hook_windup")
	intent().look_at_point(context.player_position)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.HOOK_WINDUP, creature().id))


func step(context: BrainContext) -> StringName:
	intent().look_at_point(context.player_position)
	if time >= creature().def.attack_named(&"hook").windup_seconds:
		brain.aim_attack(context.player_position)
		return &"hook"
	return &""
