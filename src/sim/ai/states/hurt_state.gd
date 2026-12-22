class_name HurtState
extends BrainState
## A short flinch on a light hit while moving. Wind-ups and attacks are not interrupted.


func enter(_context: BrainContext) -> void:
	intent().stand(&"hit")


func step(_context: BrainContext) -> StringName:
	return chase_state() if creature().hit_left <= 0.0 else &""
