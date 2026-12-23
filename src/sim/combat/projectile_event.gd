class_name ProjectileEvent
extends RefCounted
## Something a projectile did this tick, for the rules (damage) and the view.

## HIT_CREATURE and HIT_PLAYER: a direct hit. HIT_WORLD: it stopped in a wall or the snow.
## BOUNCE: it glanced off and flies on. BURST: it broke and splashed. EXPIRED: it dropped.
enum Kind { LAUNCHED, HIT_CREATURE, HIT_PLAYER, HIT_WORLD, BOUNCE, BURST, EXPIRED }

var kind: Kind = Kind.LAUNCHED
var projectile: Projectile
var point: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
var creature_id: int = -1
var matter: Matter.Kind = Matter.Kind.NONE


static func make(event_kind: Kind, subject: Projectile, where: Vector3) -> ProjectileEvent:
	var event: ProjectileEvent = ProjectileEvent.new()
	event.kind = event_kind
	event.projectile = subject
	event.point = where
	return event
