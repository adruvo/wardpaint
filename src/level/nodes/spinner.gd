class_name Spinner
extends Node3D
## Turns slowly around its local x axis: the mill wheel that still turns in the frozen race
## (gdd "Premise"). Rendering only; nothing collides with the turning part.

var degrees_per_second: float = 9.0


func _process(delta: float) -> void:
	rotate_object_local(Vector3.RIGHT, deg_to_rad(degrees_per_second) * delta)
