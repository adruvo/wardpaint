class_name MoraVeil
extends Node
## The mora outside light (docs/gdd.md: invisible except as a dark distortion; lanterns,
## fire, muzzle flashes and burning wards reveal her). Her materials are swapped for the
## veil shader; every frame the lights round her (every omni light of the level: lanterns,
## the muzzle flash, ward glows and fires) set how far she shows. She shows fast and fades
## slowly, so a shot's flash leaves her visible for a moment. Burning, or on the player's
## chest, she shows in full.

const SHADER: Shader = preload("res://assets/shaders/mora_veil.gdshader")
## How much light shows her in full, how fast she shows and fades (per second), and how
## often the list of lights is gathered again. The list is shared by every mora and
## gathered once for all of them: walking the whole scene tree costs a few milliseconds.
const FULL_LIGHT: float = 0.9
const SHOW_RATE: float = 12.0
const FADE_RATE: float = 1.6
const GATHER_SECONDS: float = 1.0
const PINNED_REVEAL: float = 0.85

static var _lights: Array[OmniLight3D] = []
static var _gathered_msec: int = -1000000
static var _gathered_scene: int = 0

var reveal: float = 0.0

var _view: CreatureView
var _materials: Array[ShaderMaterial] = []


func setup(view: CreatureView, model: Node3D) -> void:
	_view = view
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node
		_veil(mesh_instance)


## How much one light shows a point: its energy, falling off to nothing at its range.
static func light_share(distance: float, light_range: float, energy: float) -> float:
	if light_range <= 0.0 or distance >= light_range:
		return 0.0
	var falloff: float = 1.0 - distance / light_range
	return energy * falloff * falloff


func _process(delta: float) -> void:
	_gather_if_old()
	var wanted: float = clampf(_light_at(_view.state.core()) / FULL_LIGHT, 0.0, 1.0)
	if _view.state.is_burning() or _view.dying >= 0.0:
		wanted = 1.0
	if _view.state.on_wall and _pinning():
		wanted = maxf(wanted, PINNED_REVEAL)
	var rate: float = SHOW_RATE if wanted > reveal else FADE_RATE
	reveal = move_toward(reveal, wanted, delta * rate)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"reveal", reveal)


func _light_at(point: Vector3) -> float:
	var total: float = 0.0
	for light: OmniLight3D in _lights:
		if not is_instance_valid(light) or not light.is_visible_in_tree():
			continue
		var distance: float = light.global_position.distance_to(point)
		total += light_share(distance, light.omni_range, light.light_energy)
	return total


func _gather_if_old() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var now: int = Time.get_ticks_msec()
	var fresh: bool = now - _gathered_msec < int(GATHER_SECONDS * 1000.0)
	if fresh and _gathered_scene == scene.get_instance_id():
		return
	_gathered_msec = now
	_gathered_scene = scene.get_instance_id()
	_lights.clear()
	for node: Node in scene.find_children("*", "OmniLight3D", true, false):
		var light: OmniLight3D = node
		_lights.append(light)


func _pinning() -> bool:
	var body: CreatureBody = _view.get_parent() as CreatureBody
	return body != null and body.brain.state_name == &"pin"


## Every surface but the eyes (two cold points that show in the dark) gets the veil.
func _veil(mesh_instance: MeshInstance3D) -> void:
	var mesh: Mesh = mesh_instance.mesh
	if mesh == null:
		return
	for surface: int in mesh.get_surface_count():
		var found: Material = mesh.surface_get_material(surface)
		if not found is BaseMaterial3D or found.resource_name.contains("eyes"):
			continue
		var base: BaseMaterial3D = found
		var veil: ShaderMaterial = ShaderMaterial.new()
		veil.shader = SHADER
		veil.set_shader_parameter(&"albedo_texture", base.albedo_texture)
		veil.set_shader_parameter(&"normal_texture", base.normal_texture)
		veil.set_shader_parameter(&"use_normal", base.normal_texture != null)
		var cut: bool = base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		veil.set_shader_parameter(&"cutout", cut)
		veil.set_shader_parameter(&"roughness", base.roughness)
		mesh_instance.set_surface_override_material(surface, veil)
		_materials.append(veil)
