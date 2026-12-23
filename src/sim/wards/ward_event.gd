class_name WardEvent
extends RefCounted
## Something a ward did this tick, for the view and the sounds.

## IGNITED: a sun set a creature on fire. BOUND: a creature stepped into a knot.
## REPELLED: a star pushed a creature back (one charge). ERASING, ERASED, WASHED and
## SMEARED: the creatures' counters (gdd "Wards" rule 5).
enum Kind {
	STARTED,
	LIVE,
	WARNING,
	GONE,
	IGNITED,
	INVALID,
	BOUND,
	REPELLED,
	ERASING,
	ERASED,
	WASHED,
	SMEARED,
}
enum Reason { NONE, TOO_FAR, BAD_SURFACE, NO_LIMEWASH, NO_WARD, BUSY }

var kind: Kind = Kind.STARTED
var ward: Ward
var creature_id: int = -1
var reason: Reason = Reason.NONE


static func make(event_kind: Kind, subject: Ward) -> WardEvent:
	var event: WardEvent = WardEvent.new()
	event.kind = event_kind
	event.ward = subject
	return event


static func invalid(why: Reason) -> WardEvent:
	var event: WardEvent = WardEvent.new()
	event.kind = Kind.INVALID
	event.reason = why
	return event
