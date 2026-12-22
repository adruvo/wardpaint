class_name WardEvent
extends RefCounted
## Something a ward did this tick, for the view and the sounds.

enum Kind { STARTED, LIVE, WARNING, GONE, IGNITED, INVALID }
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
