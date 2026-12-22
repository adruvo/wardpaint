class_name TriggerZone
extends Area3D
## A box in the level that does something once when the player is inside it and its
## condition holds: starts an encounter, sets a checkpoint, shows a prompt, counts a
## secret, ends the level. The level runner reads its actions (layout entry) and gives
## the condition (an item the player must hold, an encounter that must be over).

signal entered(zone: TriggerZone)

var zone_id: StringName = &""
var actions: Dictionary = {}
var size: Vector3 = Vector3(4, 3, 4)
var used: bool = false
## Returns true when the zone may fire now.
var allow: Callable = func(_zone: TriggerZone) -> bool: return true


func _ready() -> void:
	collision_layer = 1 << 3
	collision_mask = 1 << 1
	monitorable = false
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3.UP * size.y * 0.5
	add_child(collision)


func _physics_process(_delta: float) -> void:
	if used or not has_overlapping_bodies():
		return
	for body: Node3D in get_overlapping_bodies():
		if body is PlayerBody and allow.call(self):
			used = true
			entered.emit(self)
			return
