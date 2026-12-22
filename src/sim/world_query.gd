class_name WorldQuery
extends RefCounted
## What the rules may ask about the level's geometry. GodotWorldQuery answers with the
## physics server in the game; GridWorldQuery answers from a small grid in unit tests.


## True when nothing solid blocks the straight line between the two points.
func line_of_sight(_from: Vector3, _to: Vector3) -> bool:
	return true
