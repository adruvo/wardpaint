class_name DoorNode
extends AnimatableBody3D
## A plank door hung in a doorway. Opens with "use" when the player is near; a locked door
## needs its key (the run remembers it was opened, for checkpoints).

signal opened(door: DoorNode)
signal shut(door: DoorNode)

const OPEN_SECONDS: float = 0.6

var door_id: StringName = &""
var key: StringName = &""
var width: float = 1.1
var height: float = 2.05
var is_open: bool = false

var _leaf: Node3D


func _ready() -> void:
	set_meta(&"matter", Matter.Kind.WOOD)
	sync_to_physics = false
	_leaf = Node3D.new()
	add_child(_leaf)
	var st: SurfaceTool = MeshKit.begin()
	var boards: int = 4
	for index: int in boards:
		var x: float = (index + 0.5) * width / boards
		MeshKit.box(
			st,
			Transform3D(Basis.IDENTITY, Vector3(x, height * 0.5, 0)),
			Vector3(width / boards - 0.015, height, 0.07)
		)
	for y: float in [0.35, height - 0.35]:
		MeshKit.box(
			st,
			Transform3D(Basis.IDENTITY, Vector3(width * 0.5, y, -0.05)),
			Vector3(width - 0.1, 0.12, 0.04)
		)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = MeshKit.finish(st, Materials.wood(&"plain"))
	_leaf.add_child(mesh)
	if key != &"":
		var lock: MeshInstance3D = MeshInstance3D.new()
		var lock_mesh: BoxMesh = BoxMesh.new()
		lock_mesh.size = Vector3(0.14, 0.2, 0.05)
		lock.mesh = lock_mesh
		lock.material_override = Materials.plain(&"iron")
		lock.position = Vector3(width - 0.18, 1.0, 0.06)
		_leaf.add_child(lock)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(width, height, 0.1)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(width * 0.5, height * 0.5, 0)
	add_child(collision)
	if is_open:
		rotation.y += deg_to_rad(100.0)


## Whether the player with these keys may open it now.
func can_open(keys: Array[StringName]) -> bool:
	return not is_open and (key == &"" or keys.has(key))


## Shut again without animation (time trial restart).
func close_instant() -> void:
	if not is_open:
		return
	is_open = false
	rotation.y -= deg_to_rad(100.0)
	shut.emit(self)


func open(instant: bool = false) -> void:
	if is_open:
		return
	is_open = true
	if instant:
		rotation.y += deg_to_rad(100.0)
	else:
		var tween: Tween = create_tween()
		tween.tween_property(self, "rotation:y", rotation.y + deg_to_rad(100.0), OPEN_SECONDS)
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	opened.emit(self)
