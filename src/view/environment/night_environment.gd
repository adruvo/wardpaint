class_name NightEnvironment
extends Node3D
## The level's sky, moon, fog and post effects (art bible "Lighting"): one cool low moon
## with shadows, ambient light from the sky, low blue volumetric fog, glow on emissives,
## AgX with fixed exposure. GraphicsQuality turns the costly parts up or down.
##
## Layout fields ("light"): moon_pitch, moon_yaw (degrees), moon_energy, ambient, fog,
## exposure.

const SKY_SHADER: Shader = preload("res://assets/shaders/night_sky.gdshader")
const MOON_COLOR: Color = Color("9fb8e0")

var environment: Environment
var moon: DirectionalLight3D
var world: WorldEnvironment


func setup(light: Dictionary) -> void:
	environment = Environment.new()
	var sky_material: ShaderMaterial = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	var sky: Sky = Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5c6e8c")
	environment.ambient_light_energy = LevelData.num(light, "ambient", 0.35)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = LevelData.num(light, "exposure", 1.0)
	environment.glow_enabled = true
	environment.glow_intensity = 0.7
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.1
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = Color("1a2540")
	environment.fog_density = LevelData.num(light, "fog", 0.012)
	environment.fog_sky_affect = 0.3
	environment.fog_height = 1.5
	environment.fog_height_density = 0.06
	environment.volumetric_fog_albedo = Color("8fa2c4")
	environment.volumetric_fog_density = LevelData.num(light, "volumetric_fog", 0.018)
	environment.volumetric_fog_emission = Color("0f1626")
	environment.volumetric_fog_anisotropy = 0.5
	environment.volumetric_fog_length = 60.0
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.6
	environment.ssil_radius = 4.0
	environment.ssil_intensity = 0.6
	world = WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = MOON_COLOR
	moon.light_energy = LevelData.num(light, "moon_energy", 0.9)
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.directional_shadow_max_distance = 70.0
	moon.light_angular_distance = 0.6
	moon.rotation_degrees = Vector3(
		-LevelData.num(light, "moon_pitch", 28.0), LevelData.num(light, "moon_yaw", 150.0), 0.0
	)
	add_child(moon)
	GraphicsQuality.apply(Settings.data.quality, self)
	Events.setting_changed.connect(_on_setting_changed)


func _on_setting_changed(key: StringName) -> void:
	if key == &"quality" or key == &"":
		GraphicsQuality.apply(Settings.data.quality, self)
