class_name DeadState
extends BrainState
## The end. The view turns the body into its material (straw and fire, fur and smoke).


func enter(context: BrainContext) -> void:
	intent().stand(&"death")
	brain.release_attack(context)


func step(_context: BrainContext) -> StringName:
	return &""
