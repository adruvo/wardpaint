class_name BrainContext
extends RefCounted
## Everything a brain state may read or write during one tick.

var dt: float = 1.0 / 60.0
var player_position: Vector3 = Vector3.ZERO
var player_alive: bool = true
## The wards on the ground and walls (live or not); creatures path round the live ones.
var wards: Array[Ward] = []
var tokens: AttackTokens
var rng: SimRng
var events: Array[CreatureEvent] = []
## Damage the player takes this tick from attacks that connected.
var player_damage: float = 0.0
var player_damage_from: Vector3 = Vector3.ZERO
## What the creatures throw goes into the level's flight list; this tick's throws are
## listed for the view.
var projectiles: ProjectileSystem
var launched: Array[Projectile] = []
## The live wards, for creatures that read them (the vodník washes them out, the mora
## stays in her keyhole behind a star, the striga erases them) and what the brains did to
## them this tick.
var ward_field: WardField
## Speed to add to the player this tick (a hook's pull).
var player_push: Vector3 = Vector3.ZERO
## The creature holding the player down this tick (the mora's pin), -1 for none.
var pinned_by: int = -1
var ward_events: Array[WardEvent] = []
## Roof ridges and wall tops a perching creature may leap to.
var perches: Array[Vector3] = []


func flat_distance(from: Vector3) -> float:
	return Vector2(player_position.x - from.x, player_position.z - from.z).length()
