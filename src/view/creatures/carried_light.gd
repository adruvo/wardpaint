class_name CarriedLight
extends Node3D
## The light a creature carries (the bludička): an omni light on the ground and walls round
## it and a soft halo that keeps it readable as a light at 30 m in fog. Both take the
## colour they are given each frame, so the colour-safe palette applies at once.

## The halo's texture: a soft round falloff, made once.
static var _falloff: GradientTexture2D

var _light: OmniLight3D
var _halo: MeshInstance3D
var _halo_material: StandardMaterial3D
var _energy: float = 1.0


func setup(def: CreatureDef) -> void:
	position = Vector3.UP * def.core_height
	_energy = def.light_energy
	_light = OmniLight3D.new()
	_light.omni_range = def.light_range
	_light.light_energy = def.light_energy
	_light.shadow_enabled = false
	add_child(_light)
	if def.halo_size <= 0.0:
		return
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * def.halo_size
	_halo_material = StandardMaterial3D.new()
	_halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_material.disable_receive_shadows = true
	_halo_material.albedo_texture = _falloff_texture()
	quad.material = _halo_material
	_halo = MeshInstance3D.new()
	_halo.mesh = quad
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)


## Colour, how much brighter than at rest (a wind-up swells it) and whether it shows.
func shine(color: Color, swell: float, shown: bool) -> void:
	_light.light_color = color
	_light.light_energy = _energy * swell
	visible = shown
	if _halo_material != null:
		_halo_material.albedo_color = Color(color.r, color.g, color.b, clampf(0.45 * swell, 0, 1))


static func _falloff_texture() -> GradientTexture2D:
	if _falloff == null:
		var gradient: Gradient = Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.25, Color(1, 1, 1, 0.55))
		_falloff = GradientTexture2D.new()
		_falloff.gradient = gradient
		_falloff.fill = GradientTexture2D.FILL_RADIAL
		_falloff.fill_from = Vector2(0.5, 0.5)
		_falloff.fill_to = Vector2(1.0, 0.5)
		_falloff.width = 64
		_falloff.height = 64
	return _falloff
