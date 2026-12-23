class_name SettingsData
extends RefCounted
## Player settings as plain values, stored in a ConfigFile. No engine side effects here:
## the Settings autoload applies them.

enum WindowMode { WINDOWED, BORDERLESS_FULLSCREEN, EXCLUSIVE_FULLSCREEN }
enum Quality { LOW, DECK, MEDIUM, HIGH, ULTRA }
enum PadCurve { EXPONENTIAL, LINEAR, PRECISE }

const SECTION_AUDIO: String = "audio"
const SECTION_VIDEO: String = "video"
const SECTION_GAME: String = "game"
const SECTION_INPUT: String = "input"
const SECTION_INPUT_OPTIONS: String = "input_options"
const UI_SCALE_MIN: float = 0.75
const UI_SCALE_MAX: float = 1.5
const FOV_MIN: float = 75.0
const FOV_MAX: float = 120.0
const SENSITIVITY_MIN: float = 0.3
const SENSITIVITY_MAX: float = 10.0
const PAD_SENSITIVITY_MIN: float = 0.3
const PAD_SENSITIVITY_MAX: float = 2.5
const CROSSHAIR_SHAPES: int = 6
const CROSSHAIR_COLORS: int = 5
const DPI_CHOICES: Array[int] = [400, 800, 1600, 3200]
## Quake's degrees per mouse count at sensitivity 1, so numbers match the genre's habits.
const DEGREES_PER_COUNT: float = 0.022

var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var window_mode: WindowMode = WindowMode.WINDOWED
var vsync: bool = true
var ui_scale: float = 1.0
## Empty means follow the system language.
var language: String = ""
var reduced_motion: bool = false
var screen_shake: float = 1.0
var color_safe_palette: bool = false
var quality: Quality = default_quality()
## Horizontal field of view in degrees at 16:9 (wider screens see more).
var fov: float = 100.0
var head_bob: float = 0.3
var weapon_sway: float = 1.0
var landing_dip: bool = true
var recoil_kick: bool = true
var hit_pause: bool = true
var mouse_sensitivity: float = 2.5
## Only used to show the sensitivity in centimetres per full turn.
var mouse_dpi: int = 800
var invert_y: bool = false
var pad_sensitivity: float = 1.0
var pad_curve: PadCurve = PadCurve.EXPONENTIAL
## AimAssist.Strength: off, low, standard, high.
var aim_assist: int = 2
var crosshair_shape: int = 0
var crosshair_color: int = 0
var crosshair_size: float = 1.0
var subtitles: bool = true
var captions: bool = true
## One-line onboarding prompts with the device's glyph.
var prompts: bool = true
var crouch_toggle: bool = false
## Options of SettingsSchema (read, written and reset through its table).
var crosshair_opacity: float = 1.0
var crosshair_outline: bool = true
## Always-on dot in the middle of the screen, also with the HUD off (motion comfort).
var centre_dot: bool = false
var hud_scale: float = 1.0
var hud_opacity: float = 1.0
## Numbers only: no carved boards, bucket or icons (art bible "HUD").
var minimal_hud: bool = false
## A heavy black outline round HUD numbers and captions.
var hud_outline: bool = false
## Scale of menu text over the theme's sizes.
var text_size: float = 1.0
## Muzzle and burst lights capped, flashes dimmed.
var flash_reduction: bool = false
var auto_weapon_switch: bool = true
## 0 normal, 1 large, 2 largest.
var caption_size: int = 0
## 0 none, 1 dimmed band, 2 solid band.
var caption_background: int = 1
## Captions say where a sound came from ("wolf howls, left").
var caption_direction: bool = true
## pad_sensitivity turns sideways, this one up and down.
var pad_sensitivity_y: float = 1.0
var pad_inner_deadzone: float = 0.12
var pad_outer_deadzone: float = 0.95
## Action name to Array[InputEvent]. Only actions the player changed are stored.
var input_bindings: Dictionary[String, Array] = {}


func reset() -> void:
	var fresh: SettingsData = SettingsData.new()
	master_volume = fresh.master_volume
	music_volume = fresh.music_volume
	sfx_volume = fresh.sfx_volume
	window_mode = fresh.window_mode
	vsync = fresh.vsync
	ui_scale = fresh.ui_scale
	language = fresh.language
	reduced_motion = fresh.reduced_motion
	screen_shake = fresh.screen_shake
	color_safe_palette = fresh.color_safe_palette
	quality = default_quality()
	fov = fresh.fov
	head_bob = fresh.head_bob
	weapon_sway = fresh.weapon_sway
	landing_dip = fresh.landing_dip
	recoil_kick = fresh.recoil_kick
	hit_pause = fresh.hit_pause
	mouse_sensitivity = fresh.mouse_sensitivity
	mouse_dpi = fresh.mouse_dpi
	invert_y = fresh.invert_y
	pad_sensitivity = fresh.pad_sensitivity
	pad_curve = fresh.pad_curve
	aim_assist = fresh.aim_assist
	crosshair_shape = fresh.crosshair_shape
	crosshair_color = fresh.crosshair_color
	crosshair_size = fresh.crosshair_size
	subtitles = fresh.subtitles
	captions = fresh.captions
	prompts = fresh.prompts
	crouch_toggle = fresh.crouch_toggle
	SettingsSchema.reset(self)
	input_bindings = {}


## Loads from a file. Missing file or missing keys keep defaults; bad values are clamped.
func load_from(file_path: String) -> Error:
	var config: ConfigFile = ConfigFile.new()
	var error: Error = config.load(file_path)
	if error != OK:
		return error
	read_config(config)
	return OK


func save_to(file_path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	return to_config().save(file_path)


func read_config(config: ConfigFile) -> void:
	master_volume = _unit(config.get_value(SECTION_AUDIO, "master", master_volume), master_volume)
	music_volume = _unit(config.get_value(SECTION_AUDIO, "music", music_volume), music_volume)
	sfx_volume = _unit(config.get_value(SECTION_AUDIO, "sfx", sfx_volume), sfx_volume)
	var mode: int = _int(config.get_value(SECTION_VIDEO, "window_mode", window_mode), 0)
	window_mode = clampi(mode, 0, WindowMode.size() - 1) as WindowMode
	vsync = _bool(config.get_value(SECTION_VIDEO, "vsync", vsync), vsync)
	var scale: float = _float(config.get_value(SECTION_VIDEO, "ui_scale", ui_scale), ui_scale)
	ui_scale = clampf(scale, UI_SCALE_MIN, UI_SCALE_MAX)
	var stored_language: Variant = config.get_value(SECTION_GAME, "language", language)
	language = str(stored_language) if stored_language is String else ""
	reduced_motion = _bool(config.get_value(SECTION_GAME, "reduced_motion", false), false)
	screen_shake = _unit(config.get_value(SECTION_GAME, "screen_shake", screen_shake), 1.0)
	color_safe_palette = _bool(config.get_value(SECTION_GAME, "color_safe_palette", false), false)
	_read_video(config)
	_read_game(config)
	SettingsSchema.read(self, config)
	input_bindings = {}
	if config.has_section(SECTION_INPUT):
		for action: String in config.get_section_keys(SECTION_INPUT):
			var events: Array = _events(config.get_value(SECTION_INPUT, action, []))
			if not events.is_empty():
				input_bindings[action] = events


func to_config() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION_AUDIO, "master", master_volume)
	config.set_value(SECTION_AUDIO, "music", music_volume)
	config.set_value(SECTION_AUDIO, "sfx", sfx_volume)
	config.set_value(SECTION_VIDEO, "window_mode", int(window_mode))
	config.set_value(SECTION_VIDEO, "vsync", vsync)
	config.set_value(SECTION_VIDEO, "ui_scale", ui_scale)
	config.set_value(SECTION_GAME, "language", language)
	config.set_value(SECTION_GAME, "reduced_motion", reduced_motion)
	config.set_value(SECTION_GAME, "screen_shake", screen_shake)
	config.set_value(SECTION_GAME, "color_safe_palette", color_safe_palette)
	_write_video_and_game(config)
	SettingsSchema.write(self, config)
	for action: String in input_bindings:
		config.set_value(SECTION_INPUT, action, input_bindings[action])
	return config


## The Deck preset on a Steam Deck (Valve sets SteamDeck=1 there), High elsewhere.
static func default_quality() -> Quality:
	return Quality.DECK if OS.get_environment("SteamDeck") == "1" else Quality.HIGH


## Centimetres of mouse travel for one full turn at the given dots per inch.
func cm_per_turn(dpi: int = -1) -> float:
	var dots: float = float(mouse_dpi if dpi <= 0 else dpi)
	var counts: float = 360.0 / (DEGREES_PER_COUNT * mouse_sensitivity)
	return counts / dots * 2.54


## Look turn in radians for a mouse movement in counts.
func mouse_radians(counts: float) -> float:
	return deg_to_rad(counts * DEGREES_PER_COUNT * mouse_sensitivity)


func _read_video(config: ConfigFile) -> void:
	var stored_quality: int = _int(config.get_value(SECTION_VIDEO, "quality", -1), -1)
	quality = (
		clampi(stored_quality, 0, Quality.size() - 1) as Quality
		if stored_quality >= 0
		else default_quality()
	)
	fov = clampf(_float(config.get_value(SECTION_VIDEO, "fov", 100.0), 100.0), FOV_MIN, FOV_MAX)
	head_bob = _unit(config.get_value(SECTION_VIDEO, "head_bob", 0.3), 0.3)
	weapon_sway = _unit(config.get_value(SECTION_VIDEO, "weapon_sway", 1.0), 1.0)
	landing_dip = _bool(config.get_value(SECTION_VIDEO, "landing_dip", true), true)
	recoil_kick = _bool(config.get_value(SECTION_VIDEO, "recoil_kick", true), true)
	hit_pause = _bool(config.get_value(SECTION_VIDEO, "hit_pause", true), true)
	crosshair_shape = clampi(
		_int(config.get_value(SECTION_VIDEO, "crosshair_shape", 0), 0), 0, CROSSHAIR_SHAPES - 1
	)
	crosshair_color = clampi(
		_int(config.get_value(SECTION_VIDEO, "crosshair_color", 0), 0), 0, CROSSHAIR_COLORS - 1
	)
	crosshair_size = clampf(
		_float(config.get_value(SECTION_VIDEO, "crosshair_size", 1.0), 1.0), 0.5, 2.0
	)


func _read_game(config: ConfigFile) -> void:
	mouse_sensitivity = clampf(
		_float(config.get_value(SECTION_INPUT_OPTIONS, "mouse_sensitivity", 2.5), 2.5),
		SENSITIVITY_MIN,
		SENSITIVITY_MAX
	)
	var dpi: int = _int(config.get_value(SECTION_INPUT_OPTIONS, "mouse_dpi", 800), 800)
	mouse_dpi = dpi if DPI_CHOICES.has(dpi) else 800
	invert_y = _bool(config.get_value(SECTION_INPUT_OPTIONS, "invert_y", false), false)
	pad_sensitivity = clampf(
		_float(config.get_value(SECTION_INPUT_OPTIONS, "pad_sensitivity", 1.0), 1.0),
		PAD_SENSITIVITY_MIN,
		PAD_SENSITIVITY_MAX
	)
	var curve: int = _int(config.get_value(SECTION_INPUT_OPTIONS, "pad_curve", 0), 0)
	pad_curve = clampi(curve, 0, PadCurve.size() - 1) as PadCurve
	aim_assist = clampi(_int(config.get_value(SECTION_INPUT_OPTIONS, "aim_assist", 2), 2), 0, 3)
	crouch_toggle = _bool(config.get_value(SECTION_INPUT_OPTIONS, "crouch_toggle", false), false)
	subtitles = _bool(config.get_value(SECTION_GAME, "subtitles", true), true)
	captions = _bool(config.get_value(SECTION_GAME, "captions", true), true)
	prompts = _bool(config.get_value(SECTION_GAME, "prompts", true), true)


func _write_video_and_game(config: ConfigFile) -> void:
	config.set_value(SECTION_VIDEO, "quality", int(quality))
	config.set_value(SECTION_VIDEO, "fov", fov)
	config.set_value(SECTION_VIDEO, "head_bob", head_bob)
	config.set_value(SECTION_VIDEO, "weapon_sway", weapon_sway)
	config.set_value(SECTION_VIDEO, "landing_dip", landing_dip)
	config.set_value(SECTION_VIDEO, "recoil_kick", recoil_kick)
	config.set_value(SECTION_VIDEO, "hit_pause", hit_pause)
	config.set_value(SECTION_VIDEO, "crosshair_shape", crosshair_shape)
	config.set_value(SECTION_VIDEO, "crosshair_color", crosshair_color)
	config.set_value(SECTION_VIDEO, "crosshair_size", crosshair_size)
	config.set_value(SECTION_INPUT_OPTIONS, "mouse_sensitivity", mouse_sensitivity)
	config.set_value(SECTION_INPUT_OPTIONS, "mouse_dpi", mouse_dpi)
	config.set_value(SECTION_INPUT_OPTIONS, "invert_y", invert_y)
	config.set_value(SECTION_INPUT_OPTIONS, "pad_sensitivity", pad_sensitivity)
	config.set_value(SECTION_INPUT_OPTIONS, "pad_curve", int(pad_curve))
	config.set_value(SECTION_INPUT_OPTIONS, "aim_assist", aim_assist)
	config.set_value(SECTION_INPUT_OPTIONS, "crouch_toggle", crouch_toggle)
	config.set_value(SECTION_GAME, "subtitles", subtitles)
	config.set_value(SECTION_GAME, "captions", captions)
	config.set_value(SECTION_GAME, "prompts", prompts)


func set_binding(action: String, events: Array[InputEvent]) -> void:
	var stored: Array = []
	for event: InputEvent in events:
		stored.append(event)
	input_bindings[action] = stored


func clear_bindings() -> void:
	input_bindings = {}


## Language to use: the stored one when supported, else the system one, else the first.
func resolve_language(system_locale: String, supported: PackedStringArray) -> String:
	if supported.has(language):
		return language
	var short: String = system_locale.substr(0, 2).to_lower()
	if supported.has(short):
		return short
	return supported[0] if not supported.is_empty() else "en"


static func _events(value: Variant) -> Array:
	var result: Array = []
	if value is Array:
		var items: Array = value
		for item: Variant in items:
			if item is InputEvent:
				result.append(item)
	return result


static func _unit(value: Variant, fallback: float) -> float:
	return clampf(_float(value, fallback), 0.0, 1.0)


static func _float(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback


static func _int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		var number: float = value
		return int(number)
	return fallback


static func _bool(value: Variant, fallback: bool) -> bool:
	if value is bool:
		var flag: bool = value
		return flag
	return fallback
