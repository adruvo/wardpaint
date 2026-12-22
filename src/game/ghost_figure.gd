class_name GhostFigure
extends Node3D
## The personal best of a time trial played back as a translucent painter: a cloaked
## figure with a brush, pale limewash white, fading out up close so it never blocks aim.

const PATH: String = "user://ghosts/%s.ghost"

var track: GhostTrack
var time: float = 0.0
var viewer: Node3D

var _material: StandardMaterial3D


static func load_best(level_id: StringName) -> GhostTrack:
	var path: String = PATH % level_id
	if not FileAccess.file_exists(path):
		return null
	var track: GhostTrack = GhostTrack.from_bytes(FileAccess.get_file_as_bytes(path))
	if track == null:
		push_error("Ghost file %s is broken, ignored" % path)
	return track


static func save_best(level_id: StringName, best: GhostTrack) -> void:
	DirAccess.make_dir_recursive_absolute("user://ghosts")
	var file: FileAccess = FileAccess.open(PATH % level_id, FileAccess.WRITE)
	if file == null:
		push_error("Cannot save ghost: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_buffer(best.to_bytes())


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.95, 0.93, 0.89, 0.35)
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var st: SurfaceTool = MeshKit.begin()
	MeshKit.log_piece(st, Vector3(0, 0.1, 0), Vector3(0, 1.45, 0), 0.32, 0.0, 0.0, 0, Vector3.UP)
	MeshKit.log_piece(st, Vector3(0, 1.45, 0), Vector3(0, 1.75, 0), 0.16, 0.0, 0.0, 0, Vector3.UP)
	var brush: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0.36, 1.15, -0.3))
	MeshKit.box(st, brush, Vector3(0.05, 0.05, 0.7))
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 1.82, 0)), Vector3(0.5, 0.06, 0.5))
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = MeshKit.finish(st, _material)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _process(delta: float) -> void:
	if track == null or track.sample_count() == 0:
		visible = false
		return
	time += delta
	global_position = track.position_at(time)
	rotation.y = track.yaw_at(time)
	var near: float = 1.0
	if viewer != null:
		near = clampf((viewer.global_position.distance_to(global_position) - 1.5) / 3.0, 0.0, 1.0)
	_material.albedo_color.a = 0.35 * near
	visible = near > 0.01
