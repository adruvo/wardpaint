class_name IdleState
extends BrainState
## Stands and listens until the creature notices the player.


func enter(_context: BrainContext) -> void:
	intent().stand(&"idle")


func step(_context: BrainContext) -> StringName:
	return &"alert" if brain.perception.alerted else &""
