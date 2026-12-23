class_name EmergeState
extends BrainState
## The mora pours out of her keyhole: hair first, then the limbs unfold (the emerge clip).
## She can be shot while she comes out; then she hunts.

## Length of the emerge clip.
const SECONDS: float = 1.0


func enter(context: BrainContext) -> void:
	intent().stand(&"emerge")
	intent().look_at_point(context.player_position)
	brain.perception.alert_at(context.player_position)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.EMERGED, creature().id))


func step(context: BrainContext) -> StringName:
	intent().look_at_point(context.player_position)
	return chase_state() if time >= SECONDS else &""
