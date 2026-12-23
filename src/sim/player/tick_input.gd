class_name TickInput
extends RefCounted
## What the player asks for during one simulation tick. Built by the world layer from
## devices (InputSampler), by bots, and by tests.

## x: strafe right, y: forward. Length at most 1 (analog sticks give less).
var move: Vector2 = Vector2.ZERO
## Camera yaw and pitch in radians (yaw 0 looks along -Z).
var yaw: float = 0.0
var pitch: float = 0.0
var jump_pressed: bool = false
var jump_held: bool = false
var crouch_held: bool = false
var fire_held: bool = false
var fire_pressed: bool = false
var ward_pressed: bool = false
var next_ward_pressed: bool = false
## Ward shape asked for directly this tick (Shift+1 to 3), 0 for none.
var ward_slot: int = 0
## Weapon slot asked for this tick (1 to 6), 0 for none.
var weapon_slot: int = 0
## -1 previous weapon, +1 next weapon, 0 none.
var weapon_step: int = 0
var last_weapon_pressed: bool = false
var quick_axe_pressed: bool = false
var use_pressed: bool = false


## Horizontal unit vector the camera looks along.
func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## Full aim direction including pitch.
func aim() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


## Wished horizontal direction in world space, length 0 to 1.
func wish_direction() -> Vector3:
	var stick: Vector2 = move.limit_length(1.0)
	return right() * stick.x + forward() * stick.y
