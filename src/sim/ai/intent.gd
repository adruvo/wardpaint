class_name Intent
extends RefCounted
## What a brain wants its body to do until the next decision.

## PATH follows the navigation mesh, DIRECT goes straight (a flyer through the air), LEAP
## bounds to the target on an arc that ignores the ground (a striga between perches).
enum Move { STAND, PATH, DIRECT, LEAP }

var move: Move = Move.STAND
var target: Vector3 = Vector3.ZERO
var speed: float = 0.0
## Point to turn toward; the body keeps its facing when has_face is false.
var face: Vector3 = Vector3.ZERO
var has_face: bool = false
var animation: StringName = &"idle"


func stand(clip: StringName) -> void:
	move = Move.STAND
	speed = 0.0
	animation = clip


func go(where: Vector3, how_fast: float, clip: StringName, straight: bool = false) -> void:
	move = Move.DIRECT if straight else Move.PATH
	target = where
	speed = how_fast
	animation = clip


func look_at_point(point: Vector3) -> void:
	face = point
	has_face = true
