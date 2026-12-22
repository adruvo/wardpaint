class_name GraphicsQuality
extends RefCounted
## The quality presets of architecture.md "Performance budgets": Low, Deck (the Steam Deck
## default at 1280x800), Medium, High, Ultra. Each sets moon shadows, SSAO, SSIL, the
## volumetric fog, anti-aliasing and the 3D render scale.


class Preset:
	var shadow_size: int = 2048
	var cascades: int = 2
	var ssao: bool = true
	var ssil: bool = false
	var volumetric: bool = true
	var ssao_quality: RenderingServer.EnvironmentSSAOQuality = RenderingServer.ENV_SSAO_QUALITY_LOW
	var ssao_half: bool = true
	var scale: float = 1.0
	var smaa: bool = false
	var omni_shadow: int = 2048
	var fog_size: int = 64
	var fog_depth: int = 48


static func apply(quality: SettingsData.Quality, night: NightEnvironment) -> void:
	var environment: Environment = night.environment
	var moon: DirectionalLight3D = night.moon
	var preset: Preset = preset_of(quality)
	RenderingServer.directional_shadow_atlas_set_size(preset.shadow_size, true)
	moon.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if preset.cascades <= 2
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	)
	environment.ssao_enabled = preset.ssao
	environment.ssil_enabled = preset.ssil
	environment.volumetric_fog_enabled = preset.volumetric
	environment.sdfgi_enabled = false
	RenderingServer.environment_set_ssao_quality(
		preset.ssao_quality, preset.ssao_half, 0.5, 2, 50.0, 300.0
	)
	RenderingServer.environment_set_volumetric_fog_volume_size(preset.fog_size, preset.fog_depth)
	RenderingServer.environment_set_volumetric_fog_filter_active(preset.volumetric)
	var viewport: Viewport = night.get_viewport()
	if viewport == null:
		return
	viewport.screen_space_aa = (
		Viewport.SCREEN_SPACE_AA_SMAA if preset.smaa else Viewport.SCREEN_SPACE_AA_FXAA
	)
	viewport.scaling_3d_scale = preset.scale
	viewport.positional_shadow_atlas_size = preset.omni_shadow


static func preset_of(quality: SettingsData.Quality) -> Preset:
	var preset: Preset = Preset.new()
	match quality:
		SettingsData.Quality.LOW:
			preset.shadow_size = 1024
			preset.ssao = false
			preset.volumetric = false
			preset.scale = 0.75
			preset.omni_shadow = 1024
		SettingsData.Quality.DECK:
			pass
		SettingsData.Quality.MEDIUM:
			preset.ssao_quality = RenderingServer.ENV_SSAO_QUALITY_MEDIUM
			preset.fog_size = 96
			preset.fog_depth = 64
		SettingsData.Quality.HIGH:
			_high(preset)
		SettingsData.Quality.ULTRA:
			_high(preset)
			preset.ssao_quality = RenderingServer.ENV_SSAO_QUALITY_ULTRA
			preset.fog_size = 160
			preset.fog_depth = 128
	return preset


static func _high(preset: Preset) -> void:
	preset.shadow_size = 4096
	preset.cascades = 4
	preset.ssil = true
	preset.ssao_quality = RenderingServer.ENV_SSAO_QUALITY_HIGH
	preset.ssao_half = false
	preset.smaa = true
	preset.omni_shadow = 4096
	preset.fog_size = 128
	preset.fog_depth = 96
