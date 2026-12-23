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


## The first thing on the segment in the given layers, or null when it is free.
func ray(_from: Vector3, _to: Vector3, _mask: int, _exclude: Array[RID] = []) -> HitInfo:
	return null
