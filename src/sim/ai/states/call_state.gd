class_name CallState
extends BrainState
## The pack leader howls his pack back: he stands with his head up for the length of a
## howl and every member hears where the player is (Brain answers the call).


func enter(context: BrainContext) -> void:
	intent().stand(&"howl")
	intent().look_at_point(context.player_position)
	creature().pack.call_back()
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.HOWL, creature().id))


func step(_context: BrainContext) -> StringName:
	return chase_state() if time >= AlertState.HOWL_SECONDS else &""
