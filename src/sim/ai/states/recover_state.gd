class_name RecoverState
extends BrainState
## The opening after an attack. The token is held until it ends, so the next creature's
## attack never lands on top of this one.


func enter(_context: BrainContext) -> void:
	intent().stand(&"idle")


func step(context: BrainContext) -> StringName:
	intent().look_at_point(context.player_position)
	if time >= creature().def.first_attack().recovery_seconds:
		return chase_state()
	return &""


func exit(context: BrainContext) -> void:
	brain.release_attack(context)
	brain.attack_cooldown = creature().def.first_attack().cooldown_seconds
