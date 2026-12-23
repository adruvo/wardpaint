class_name PinnedState
extends BrainState
## Nailed to a wall: the creature hangs where the nail holds it, unable to fly or shoot,
## until the pin lets go.


func enter(context: BrainContext) -> void:
	intent().stand(&"pinned")
	brain.release_attack(context)


func step(_context: BrainContext) -> StringName:
	return chase_state() if not creature().is_pinned() else &""
