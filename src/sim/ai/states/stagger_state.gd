class_name StaggerState
extends BrainState
## A heavy hit knocks the creature out of whatever it did, wind-ups included.


func enter(context: BrainContext) -> void:
	intent().stand(&"stagger")
	brain.release_attack(context)


func step(_context: BrainContext) -> StringName:
	return chase_state() if creature().stagger_left <= 0.0 else &""
