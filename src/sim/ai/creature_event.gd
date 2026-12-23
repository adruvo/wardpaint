class_name CreatureEvent
extends RefCounted
## Something a creature did or suffered this tick, for the view, sounds and captions.

## EMERGED: out of its keyhole. PINNED, PIN_BROKEN: the mora holds the player down and is
## thrown off. HOOK_WINDUP, HOOKED: the vodník swings his hook and throws it (amount 1 when
## it caught the player). POT_OPENED: a soul pot was shot open (amount is its index).
## DOUSED: salt put out his water. LEAPT: a striga bounds to a perch. NAILED: a nail pinned
## the creature to a wall.
enum Kind {
	ALERTED,
	HOWL,
	WINDUP,
	ATTACK,
	HIT_PLAYER,
	HURT,
	STAGGERED,
	IGNITED,
	DIED,
	FLED,
	EMERGED,
	PINNED,
	PIN_BROKEN,
	HOOK_WINDUP,
	HOOKED,
	POT_OPENED,
	DOUSED,
	LEAPT,
	NAILED,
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
