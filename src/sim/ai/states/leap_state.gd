class_name LeapState
extends BrainState
## A perching creature (the striga) bounds through the air to her next perch on a high
## arc: no path and no gravity, the body draws the arc. She lands clinging to it.

## Seconds over the expected flight after which she counts as landed anyway.
const GRACE: float = 1.0
## Closer than this to the perch she has landed.
const LANDED: float = 0.3

var _flight: float = 1.0


func enter(context: BrainContext) -> void:
	var def: CreatureDef = creature().def
	creature().perched = false
	_flight = creature().position.distance_to(brain.leap_target) / maxf(def.leap_speed, 0.1)
	intent().go(brain.leap_target, def.leap_speed, &"leap", true)
	intent().move = Intent.Move.LEAP
	intent().look_at_point(brain.leap_target)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.LEAPT, creature().id))


func step(_context: BrainContext) -> StringName:
	var arrived: bool = creature().position.distance_to(brain.leap_target) < LANDED
	if arrived or time >= _flight + GRACE:
		creature().perched = true
		return chase_state()
	return &""
