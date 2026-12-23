class_name AlertState
extends BrainState
## A short beat that turns the creature toward the player and lets it be heard: an alert
## sound, or for the first wolf of a pack (its leader, when it has one) a howl.

const SECONDS: float = 0.5
const HOWL_SECONDS: float = 1.6

var _length: float = SECONDS


func enter(context: BrainContext) -> void:
	var pack: Pack = creature().pack
	var may_howl: bool = pack != null and (pack.leader == null or pack.leader == creature())
	if may_howl and not pack.howled:
		pack.howled = true
		_length = HOWL_SECONDS
		intent().stand(&"howl")
		context.events.append(CreatureEvent.make(CreatureEvent.Kind.HOWL, creature().id))
	else:
		_length = SECONDS
		intent().stand(&"idle")
		context.events.append(CreatureEvent.make(CreatureEvent.Kind.ALERTED, creature().id))
	intent().look_at_point(context.player_position)


func step(context: BrainContext) -> StringName:
	intent().look_at_point(context.player_position)
	return chase_state() if time >= _length else &""
