class_name Materials
extends RefCounted
## Shared materials of level props, made once per kind so meshes that use them batch.

const WOOD_SHADER: Shader = preload("res://assets/shaders/wood.gdshader")

static var _cache: Dictionary[StringName, Material] = {}


static func wood(kind: StringName = &"plain") -> Material:
	if _cache.has(kind):
		return _cache[kind]
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = WOOD_SHADER
	match kind:
		&"snowy":
			material.set_shader_parameter(&"snow_on_top", 1.0)
		&"grey":
			material.set_shader_parameter(&"color_dark", Color("2a2724"))
			material.set_shader_parameter(&"color_light", Color("4d4740"))
			material.set_shader_parameter(&"snow_on_top", 1.0)
		&"pale":
			material.set_shader_parameter(&"color_dark", Color("5a4330"))
			material.set_shader_parameter(&"color_light", Color("8a6a4a"))
	_cache[kind] = material
	return material


static func plain(kind: StringName) -> Material:
	if _cache.has(kind):
		return _cache[kind]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	match kind:
		&"iron":
			material.albedo_color = Color("26262a")
			material.metallic = 0.7
			material.roughness = 0.55
		&"lantern_dead":
			material.albedo_color = Color("1a1c22")
			material.roughness = 0.3
		&"straw":
			material.albedo_color = Color("9a7a3e")
			material.roughness = 0.95
		&"fir":
			material.albedo_color = Color("142019")
			material.roughness = 0.9
		&"fir_snow":
			material.albedo_color = Color("c9d4e4")
			material.roughness = 0.85
		&"stone":
			material.albedo_color = Color("6a6e78")
			material.roughness = 0.9
		&"ice":
			material.albedo_color = Color("2a4a6e")
			material.roughness = 0.08
			material.metallic_specular = 0.9
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		&"limewash":
			material.albedo_color = Color("f2eee3")
			material.roughness = 0.95
		&"cloth_red":
			material.albedo_color = Color("b3262e")
			material.roughness = 0.9
		&"paper":
			material.albedo_color = Color("e9dfc4")
			material.roughness = 0.9
		&"honey":
			material.albedo_color = Color("c9822e")
			material.roughness = 0.6
			material.emission_enabled = true
			material.emission = Color("ffb35c")
			material.emission_energy_multiplier = 0.25
		&"herb":
			material.albedo_color = Color("4f6b38")
			material.roughness = 0.9
		&"fleece":
			material.albedo_color = Color("d8d0bf")
			material.roughness = 1.0
		&"brass":
			material.albedo_color = Color("b08a3e")
			material.metallic = 0.85
			material.roughness = 0.35
		&"clay":
			material.albedo_color = Color("9a5a34")
			material.roughness = 0.8
		&"glow_knot", &"glow_star":
			var glow: Color = (
				Color(0.56, 0.78, 1.0) if kind == &"glow_knot" else Color(1.0, 0.95, 0.84)
			)
			material.albedo_color = glow
			material.emission_enabled = true
			material.emission = glow
			material.emission_energy_multiplier = 1.4
			material.roughness = 0.9
		_:
			push_error("Unknown material %s" % kind)
	_cache[kind] = material
	return material
