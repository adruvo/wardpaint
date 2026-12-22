class_name Lantern
extends Node3D
## A lantern on a post or a hook: a hexagonal iron cage (LanternMesh), glass that shows its
## candle and flame, and a real light with a soft flicker (art bible "Lighting"). A hanging
## lantern can swing. A dead lantern is dark glass round a burnt-out candle.

const COLOR: Color = Color("ffb35c")
const GLASS_SHADER: Shader = preload("res://assets/shaders/lantern_glass.gdshader")
## Where the flame burns, in lantern space (LanternMesh): the light sits there.
const FLAME: Vector3 = Vector3(0.0, -0.33, 0.0)

static var _cage_mesh: ArrayMesh
static var _glass_mesh: ArrayMesh
static var _glass_material: ShaderMaterial

var lit: bool = true
var energy: float = 2.2
var light_range: float = 8.0
## Swing amplitude in degrees (0 = still); the first room's lantern swings toward the door.
var swing_degrees: float = 0.0
var casts_shadow: bool = false

var _light: OmniLight3D
var _body: Node3D
var _time: float = 0.0
var _seed: float = 0.0


func _ready() -> void:
	_seed = float(hash(name) % 1000) * 0.37
	_body = Node3D.new()
	add_child(_body)
	var cage: MeshInstance3D = MeshInstance3D.new()
	cage.mesh = _cage()
	_body.add_child(cage)
	var glass: MeshInstance3D = MeshInstance3D.new()
	glass.mesh = _glass()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lit:
		glass.material_override = _glass_shader()
		glass.set_instance_shader_parameter(&"flicker_seed", _seed)
	else:
		glass.material_override = Materials.plain(&"lantern_dead")
	_body.add_child(glass)
	if lit:
		_light = OmniLight3D.new()
		_light.light_color = COLOR
		_light.light_energy = energy
		_light.omni_range = light_range
		_light.omni_attenuation = 1.3
		_light.shadow_enabled = casts_shadow
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 45.0
		_light.distance_fade_length = 15.0
		_light.position = FLAME
		_body.add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	if swing_degrees > 0.0:
		_body.rotation.x = deg_to_rad(swing_degrees) * sin(_time * 1.9)
		_body.rotation.z = deg_to_rad(swing_degrees * 0.3) * sin(_time * 1.3 + 0.7)
	if _light != null:
		var flicker: float = (
			0.9 + 0.06 * sin(_time * 7.3 + _seed) + 0.04 * sin(_time * 17.9 + _seed * 2.0)
		)
		_light.light_energy = energy * flicker


static func _cage() -> ArrayMesh:
	if _cage_mesh == null:
		_cage_mesh = MeshKit.finish(LanternMesh.cage(), Materials.plain(&"iron"))
	return _cage_mesh


static func _glass() -> ArrayMesh:
	if _glass_mesh == null:
		_glass_mesh = MeshKit.finish(LanternMesh.glass(), null)
	return _glass_mesh


static func _glass_shader() -> ShaderMaterial:
	if _glass_material == null:
		_glass_material = ShaderMaterial.new()
		_glass_material.shader = GLASS_SHADER
	return _glass_material
