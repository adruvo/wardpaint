class_name Smashable
extends StaticBody3D
## Old boards nailed over a gap: the axe breaks them (CombatResolver finds this node by
## its collider path and calls smash). Secrets hide behind them.

signal smashed(node: Smashable)

var smash_id: StringName = &""
var size: Vector3 = Vector3(1.2, 1.2, 0.1)
var broken: bool = false


func _ready() -> void:
	set_meta(&"matter", Matter.Kind.WOOD)
	var st: SurfaceTool = MeshKit.begin()
	var boards: int = 3
	for index: int in boards:
		var y: float = -size.y * 0.5 + (index + 0.5) * size.y / boards
		var tilt: Basis = Basis(Vector3.BACK, (index - 1) * 0.06)
		MeshKit.box(
			st,
			Transform3D(tilt, Vector3(0, y, 0)),
			Vector3(size.x + 0.2, size.y / boards - 0.04, size.z)
		)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = MeshKit.finish(st, Materials.wood(&"pale"))
	add_child(mesh)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
	if broken:
		_hide()


func smash() -> void:
	if broken:
		return
	broken = true
	_hide()
	smashed.emit(self)


## Whole again (time trial restart).
func restore() -> void:
	if not broken:
		return
	broken = false
	visible = true
	collision_layer = 1
	for child: Node in get_children():
		if child is CollisionShape3D:
			var collision: CollisionShape3D = child
			collision.set_deferred(&"disabled", false)


func _hide() -> void:
	visible = false
	collision_layer = 0
	for child: Node in get_children():
		if child is CollisionShape3D:
			var collision: CollisionShape3D = child
			collision.set_deferred(&"disabled", true)
