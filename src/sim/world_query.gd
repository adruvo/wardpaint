class_name WorldQuery
extends RefCounted
## What the rules may ask about the level's geometry. GodotWorldQuery answers with the
## physics server in the game; GridWorldQuery answers from a small grid in unit tests.

## Collision layers: the level's static world and the creature bodies.
const WORLD_MASK: int = 1
const CREATURE_MASK: int = 1 << 2


## True when nothing solid blocks the straight line between the two points.
func line_of_sight(_from: Vector3, _to: Vector3) -> bool:
	return true


## The walkable way from one point to another as a polyline (the navigation mesh in the
## game); straight here. A path to a point that cannot be reached ends nearest to it.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return PackedVector3Array([from, to])


## Middles of the level's doorways and gates that are open now: the ways from one space
## into another that a creature may take round a ward in a choke point.
func passages() -> PackedVector3Array:
	return PackedVector3Array()


## The first thing on the segment in the given layers, or null when it is free.
func ray(_from: Vector3, _to: Vector3, _mask: int, _exclude: Array[RID] = []) -> HitInfo:
	return null
