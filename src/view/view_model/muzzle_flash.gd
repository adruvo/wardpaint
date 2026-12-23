class_name MuzzleFlash
extends Node3D
## The shot's flash: a star-shaped burst for two frames (33 ms) and a real warm light
## that lights the yard and fades out over 90 ms (art bible VFX). It never covers the target: the
## burst sits at the muzzle, low on the screen.

const SECONDS: float = 0.034
## The light on the yard outlives the burst and fades fast (DUSK about 83 ms, CULTIC
## 100 to 133 ms in 60 fps footage, docs/gdd.md "Feel numbers").
const LIGHT_SECONDS: float = 0.09
const LIGHT_ENERGY: float = 7.0
## The hands get their own, much weaker share of the flash: the yard light would burn the
## skin next to the muzzle out to a pink blob. A warm touch on the hands, never a glare.
const HAND_ENERGY: float = 0.45
const VIEW_MODEL_LAYER: int = 1 << 1
const STAR_COLOR: Color = Color(2.4, 1.7, 1.0)
const TEXTURES: Array[String] = [
	"res://assets/textures/fx/muzzle_star_1.png", "res://assets/textures/fx/muzzle_star_2.png"
]

## 1 for the shotgun's flash; smaller guns show a smaller burst and a dimmer light.
var size: float = 1.0

var _quad: MeshInstance3D
var _light: OmniLight3D
var _hand_light: OmniLight3D
var _materials: Array[StandardMaterial3D] = []
var _left: float = 0.0
var _light_left: float = 0.0


func _ready() -> void:
	_quad = MeshInstance3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(0.32, 0.32) * size
	_quad.mesh = mesh
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.layers = 1 << 1
	for path: String in TEXTURES:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_texture = load(path)
		material.albedo_color = STAR_COLOR
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.no_depth_test = true
		material.render_priority = 10
		_materials.append(material)
	add_child(_quad)
	_light = OmniLight3D.new()
	_light.light_color = Color("ffc070")
	_light.omni_range = 11.0 * sqrt(size)
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.light_cull_mask = ~VIEW_MODEL_LAYER
	add_child(_light)
	_hand_light = OmniLight3D.new()
	_hand_light.light_color = _light.light_color
	_hand_light.omni_range = 1.2
	_hand_light.light_energy = 0.0
	_hand_light.light_specular = 0.2
	_hand_light.shadow_enabled = false
	_hand_light.light_cull_mask = VIEW_MODEL_LAYER
	add_child(_hand_light)
	_quad.visible = false


func fire() -> void:
	var material: StandardMaterial3D = _materials[randi() % _materials.size()]
	material.albedo_color = FlashLimit.sprite(STAR_COLOR)
	_quad.material_override = material
	_quad.rotation.z = randf() * TAU
	_quad.scale = Vector3.ONE * randf_range(0.85, 1.15)
	_light.light_energy = FlashLimit.light(LIGHT_ENERGY * size)
	_hand_light.light_energy = HAND_ENERGY * minf(size, 1.0)
	_left = SECONDS
	_light_left = LIGHT_SECONDS
	_quad.visible = true


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_quad.visible = false
	if _light_left > 0.0:
		_light_left = maxf(_light_left - delta, 0.0)
		var share: float = _light_left / LIGHT_SECONDS
		_light.light_energy = FlashLimit.light(LIGHT_ENERGY * size) * share * share
		_hand_light.light_energy = HAND_ENERGY * minf(size, 1.0) * share * share


## True while the burst or its light is on screen.
func burning() -> bool:
	return _left > 0.0 or _light_left > 0.0
