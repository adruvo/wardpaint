class_name HookLine
extends Node3D
## The vodník's hook on its rope, thrown out and hauled back in the moment of the throw: a
## dark wet rope from his hand to where the hook went, the iron hook at its end, gone after
## a short moment. One at a time is enough: there is one vodník to a fight.

const SECONDS: float = 0.45
const ROPE_RADIUS: float = 0.018

var _rope: MeshInstance3D
var _hook: MeshInstance3D
var _from: Vector3
var _to: Vector3
var _left: float = 0.0


func _ready() -> void:
	var rope_mesh: CylinderMesh = CylinderMesh.new()
	rope_mesh.top_radius = ROPE_RADIUS
	rope_mesh.bottom_radius = ROPE_RADIUS
	rope_mesh.height = 1.0
	rope_mesh.radial_segments = 6
	var rope_material: StandardMaterial3D = StandardMaterial3D.new()
	rope_material.albedo_color = Color("2e2a22")
	rope_material.roughness = 0.35
	rope_mesh.material = rope_material
	_rope = MeshInstance3D.new()
	_rope.mesh = rope_mesh
	add_child(_rope)
	var hook_mesh: TorusMesh = TorusMesh.new()
	hook_mesh.inner_radius = 0.07
	hook_mesh.outer_radius = 0.1
	var iron: StandardMaterial3D = StandardMaterial3D.new()
	iron.albedo_color = Color("4a4640")
	iron.metallic = 0.85
	iron.roughness = 0.35
	hook_mesh.material = iron
	_hook = MeshInstance3D.new()
	_hook.mesh = hook_mesh
	add_child(_hook)
	visible = false


func show_line(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to
	_left = SECONDS
	visible = true


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		visible = false
		return
	# Out in the first third, held, then hauled back to the hand.
	var share: float = clampf((SECONDS - _left) / (SECONDS / 3.0), 0.0, 1.0)
	share = minf(share, clampf(_left / (SECONDS / 3.0), 0.0, 1.0))
	var tip: Vector3 = _from.lerp(_to, share)
	var span: Vector3 = tip - _from
	var length: float = maxf(span.length(), 0.01)
	var up: Vector3 = span / length
	var other: Vector3 = Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT
	var side: Vector3 = up.cross(other).normalized()
	var ahead: Vector3 = side.cross(up)
	_rope.global_transform = Transform3D(Basis(side, up * length, ahead), _from + span * 0.5)
	_hook.global_transform = Transform3D(Basis(side, up, ahead), tip)
