class_name CreatureEvent
extends RefCounted
## Something a creature did or suffered this tick, for the view, sounds and captions.

enum Kind {
	ALERTED, HOWL, WINDUP, ATTACK, HIT_PLAYER, HURT, STAGGERED, IGNITED, DIED, FLED, LEAPT, PINNED
}

var kind: Kind = Kind.HURT
var creature_id: int = -1
var amount: float = 0.0
var direction: Vector3 = Vector3.ZERO


static func make(event_kind: Kind, id: int, value: float = 0.0) -> CreatureEvent:
	var event: CreatureEvent = CreatureEvent.new()
	event.kind = event_kind
	event.creature_id = id
	event.amount = value
	return event
