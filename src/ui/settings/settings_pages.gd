class_name SettingsPages
extends RefCounted
## What each tab of the settings screen holds (docs/gdd.md "Accessibility and comfort",
## "Controls and UX"). The bindings tab is SettingsBindings.

enum Page { DISPLAY, ACCESSIBILITY, HUD, CAMERA, AIM, BINDINGS }

const TITLES: PackedStringArray = [
	"SETTINGS_TAB_DISPLAY",
	"SETTINGS_ACCESSIBILITY",
	"SETTINGS_TAB_HUD",
	"SETTINGS_TAB_CAMERA",
	"SETTINGS_AIM",
	"SETTINGS_TAB_BINDINGS",
]
const UI_SCALES: Array[float] = [0.75, 0.9, 1.0, 1.1, 1.25, 1.5]
const TEXT_SIZES: Array[float] = [1.0, 1.15, 1.3, 1.5]
const LANGUAGE_CODES: PackedStringArray = ["", "en", "sk"]
const LANGUAGE_NAMES: PackedStringArray = ["SETTINGS_LANGUAGE_SYSTEM", "English", "Slovenčina"]
const WINDOW_MODES: PackedStringArray = [
	"SETTINGS_WINDOW_WINDOWED", "SETTINGS_WINDOW_BORDERLESS", "SETTINGS_WINDOW_FULLSCREEN"
]
const QUALITY_NAMES: PackedStringArray = [
	"SETTINGS_QUALITY_LOW",
	"SETTINGS_QUALITY_DECK",
	"SETTINGS_QUALITY_MEDIUM",
	"SETTINGS_QUALITY_HIGH",
	"SETTINGS_QUALITY_ULTRA",
]
const CURVE_NAMES: PackedStringArray = [
	"SETTINGS_CURVE_EXPONENTIAL", "SETTINGS_CURVE_LINEAR", "SETTINGS_CURVE_PRECISE"
]
const ASSIST_NAMES: PackedStringArray = [
	"SETTINGS_OFF", "SETTINGS_LOW", "SETTINGS_STANDARD", "SETTINGS_HIGH"
]
const CROSSHAIR_NAMES: PackedStringArray = [
	"SETTINGS_CROSSHAIR_DOT",
	"SETTINGS_CROSSHAIR_CROSS",
	"SETTINGS_CROSSHAIR_CIRCLE",
	"SETTINGS_CROSSHAIR_CROSS_DOT",
	"SETTINGS_CROSSHAIR_CHEVRON",
	"SETTINGS_CROSSHAIR_SUN",
]
const COLOR_NAMES: PackedStringArray = [
	"SETTINGS_COLOR_WHITE",
	"SETTINGS_COLOR_YELLOW",
	"SETTINGS_COLOR_MINT",
	"SETTINGS_COLOR_PINK",
	"SETTINGS_COLOR_BLUE",
]
const CAPTION_SIZE_NAMES: PackedStringArray = [
	"SETTINGS_SIZE_NORMAL", "SETTINGS_SIZE_LARGE", "SETTINGS_SIZE_LARGEST"
]
const CAPTION_BAND_NAMES: PackedStringArray = [
	"SETTINGS_BAND_NONE", "SETTINGS_BAND_DIM", "SETTINGS_BAND_SOLID"
]


static func build(page: Page, rows: SettingsRows) -> void:
	match page:
		Page.DISPLAY:
			_display(rows)
		Page.ACCESSIBILITY:
			_accessibility(rows)
		Page.HUD:
			_hud(rows)
		Page.CAMERA:
			_camera(rows)
		Page.AIM:
			_aim(rows)


static func _display(rows: SettingsRows) -> void:
	var data: SettingsData = Settings.data
	rows.section("SETTINGS_AUDIO")
	rows.slider("SETTINGS_MASTER", data.master_volume, Settings.set_master_volume)
	rows.slider("SETTINGS_MUSIC", data.music_volume, Settings.set_music_volume)
	rows.slider("SETTINGS_SFX", data.sfx_volume, Settings.set_sfx_volume)
	rows.section("SETTINGS_DISPLAY")
	rows.cycle(
		"SETTINGS_WINDOW_MODE",
		WINDOW_MODES,
		int(data.window_mode),
		func(index: int) -> void: Settings.set_window_mode(index as SettingsData.WindowMode)
	)
	rows.switch("SETTINGS_VSYNC", data.vsync, Settings.set_vsync)
	rows.option_cycle("SETTINGS_QUALITY", &"quality", QUALITY_NAMES)
	rows.option_slider(
		"SETTINGS_FOV", &"fov", [SettingsData.FOV_MIN, SettingsData.FOV_MAX, 1.0], "%d°"
	)
	rows.section("SETTINGS_READING")
	var language: int = maxi(LANGUAGE_CODES.find(data.language), 0)
	rows.cycle(
		"SETTINGS_LANGUAGE",
		LANGUAGE_NAMES,
		language,
		func(index: int) -> void: Settings.set_language(LANGUAGE_CODES[index])
	)
	rows.cycle(
		"SETTINGS_UI_SCALE",
		percents(UI_SCALES),
		nearest(UI_SCALES, data.ui_scale),
		func(index: int) -> void: Settings.set_ui_scale(UI_SCALES[index])
	)
	rows.cycle(
		"SETTINGS_TEXT_SIZE",
		percents(TEXT_SIZES),
		nearest(TEXT_SIZES, data.text_size),
		func(index: int) -> void: Settings.set_option(&"text_size", TEXT_SIZES[index])
	)


static func _accessibility(rows: SettingsRows) -> void:
	var data: SettingsData = Settings.data
	rows.section("SETTINGS_SEEING")
	rows.switch("SETTINGS_COLOR_SAFE", data.color_safe_palette, Settings.set_color_safe_palette)
	rows.option_switch("SETTINGS_FLASH_REDUCTION", &"flash_reduction")
	rows.switch("SETTINGS_REDUCED_MOTION", data.reduced_motion, Settings.set_reduced_motion)
	rows.section("SETTINGS_CAPTIONS_SECTION")
	rows.option_switch("SETTINGS_SUBTITLES", &"subtitles")
	rows.option_switch("SETTINGS_CAPTIONS", &"captions")
	rows.option_cycle("SETTINGS_CAPTION_SIZE", &"caption_size", CAPTION_SIZE_NAMES)
	rows.option_cycle("SETTINGS_CAPTION_BACKGROUND", &"caption_background", CAPTION_BAND_NAMES)
	rows.option_switch("SETTINGS_CAPTION_DIRECTION", &"caption_direction")
	rows.section("SETTINGS_PLAYING")
	rows.option_switch("SETTINGS_PROMPTS", &"prompts")
	rows.option_switch("SETTINGS_CROUCH_TOGGLE", &"crouch_toggle")
	rows.option_switch("SETTINGS_AUTO_SWITCH", &"auto_weapon_switch")


static func _hud(rows: SettingsRows) -> void:
	rows.section("SETTINGS_HUD")
	rows.option_percent("SETTINGS_HUD_SCALE", &"hud_scale", 0.75, 1.5)
	rows.option_percent("SETTINGS_HUD_OPACITY", &"hud_opacity", 0.25, 1.0)
	rows.option_switch("SETTINGS_MINIMAL_HUD", &"minimal_hud")
	rows.option_switch("SETTINGS_HUD_OUTLINE", &"hud_outline")
	rows.section("SETTINGS_CROSSHAIR_SECTION")
	rows.option_cycle("SETTINGS_CROSSHAIR", &"crosshair_shape", CROSSHAIR_NAMES)
	rows.option_cycle("SETTINGS_CROSSHAIR_COLOR", &"crosshair_color", COLOR_NAMES)
	rows.option_percent("SETTINGS_CROSSHAIR_SIZE", &"crosshair_size", 0.5, 2.0)
	rows.option_percent("SETTINGS_CROSSHAIR_OPACITY", &"crosshair_opacity", 0.2, 1.0)
	rows.option_switch("SETTINGS_CROSSHAIR_OUTLINE", &"crosshair_outline")
	rows.option_switch("SETTINGS_CENTRE_DOT", &"centre_dot")


static func _camera(rows: SettingsRows) -> void:
	var data: SettingsData = Settings.data
	rows.section("SETTINGS_FEEL")
	rows.option_percent("SETTINGS_HEAD_BOB", &"head_bob", 0.0, 1.0)
	rows.option_percent("SETTINGS_WEAPON_SWAY", &"weapon_sway", 0.0, 1.0)
	rows.slider("SETTINGS_SCREEN_SHAKE", data.screen_shake, Settings.set_screen_shake)
	rows.option_switch("SETTINGS_LANDING_DIP", &"landing_dip")
	rows.option_switch("SETTINGS_RECOIL_KICK", &"recoil_kick")
	rows.option_switch("SETTINGS_HIT_PAUSE", &"hit_pause")


static func _aim(rows: SettingsRows) -> void:
	var data: SettingsData = Settings.data
	rows.section("SETTINGS_MOUSE")
	var mouse: HSlider = rows.option_slider(
		"SETTINGS_MOUSE_SENSITIVITY",
		&"mouse_sensitivity",
		[SettingsData.SENSITIVITY_MIN, SettingsData.SENSITIVITY_MAX, 0.1],
		SettingsRows.CM_PER_TURN
	)
	var dpis: PackedStringArray = PackedStringArray()
	for dpi: int in SettingsData.DPI_CHOICES:
		dpis.append(str(dpi))
	rows.cycle(
		"SETTINGS_MOUSE_DPI",
		dpis,
		SettingsData.DPI_CHOICES.find(data.mouse_dpi),
		func(index: int) -> void:
			Settings.set_option(&"mouse_dpi", SettingsData.DPI_CHOICES[index])
			var label: Label = mouse.get_parent().get_child(1)
			label.text = SettingsRows.shown_text(SettingsRows.CM_PER_TURN, mouse.value)
	)
	rows.option_switch("SETTINGS_INVERT_Y", &"invert_y")
	rows.section("SETTINGS_GAMEPAD")
	var pad_range: Array[float] = [
		SettingsData.PAD_SENSITIVITY_MIN, SettingsData.PAD_SENSITIVITY_MAX, 0.05
	]
	rows.option_slider("SETTINGS_PAD_SENSITIVITY", &"pad_sensitivity", pad_range, "%.2f")
	rows.option_slider("SETTINGS_PAD_SENSITIVITY_Y", &"pad_sensitivity_y", pad_range, "%.2f")
	rows.option_cycle("SETTINGS_PAD_CURVE", &"pad_curve", CURVE_NAMES)
	rows.option_percent("SETTINGS_INNER_DEADZONE", &"pad_inner_deadzone", 0.0, 0.4, 0.01)
	rows.option_percent("SETTINGS_OUTER_DEADZONE", &"pad_outer_deadzone", 0.6, 1.0, 0.01)
	rows.option_cycle("SETTINGS_AIM_ASSIST", &"aim_assist", ASSIST_NAMES)


static func percents(values: Array[float]) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for value: float in values:
		result.append("%d%%" % roundi(value * 100.0))
	return result


static func nearest(values: Array[float], value: float) -> int:
	var best: int = 0
	for index: int in values.size():
		if absf(values[index] - value) < absf(values[best] - value):
			best = index
	return best
