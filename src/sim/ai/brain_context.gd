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


func flat_distance(from: Vector3) -> float:
	return Vector2(player_position.x - from.x, player_position.z - from.z).length()
