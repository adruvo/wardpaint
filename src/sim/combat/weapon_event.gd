class_name WeaponEvent
extends RefCounted
## Something a weapon did this tick, for the world layer (rays, damage) and the view.

## SPIN_START and SPIN_STOP: the nail crank begins to turn or comes to rest.
enum Kind { SHOT, SWING, MELEE_HIT, EMPTY, LOWERED, RAISED, SPIN_START, SPIN_STOP }

var kind: Kind = Kind.SHOT
var weapon: WeaponDef
## Shots: one entry per pellet, the angular offset from the aim in degrees (x yaw, y pitch).
var offsets: Array[Vector2] = []
## Melee: 0 for the first swing, 1 for the combo swing.
var combo: int = 0
## Damage of one pellet or of the melee hit before falloff and weak points.
var damage: float = 0.0


static func make(event_kind: Kind, def: WeaponDef) -> WeaponEvent:
	var event: WeaponEvent = WeaponEvent.new()
	event.kind = event_kind
	event.weapon = def
	event.damage = def.damage if def != null else 0.0
	return event
