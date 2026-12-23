class_name SettingsSchema
extends RefCounted
## The accessibility, HUD and pad options of milestone 2 (docs/gdd.md "Accessibility and
## comfort", "Pad aiming") as one table: where each is stored and its limits. The value's
## type comes from the default in SettingsData: a bool is a switch, an int a choice from 0
## to the maximum, a float a value clamped to its range. Read, write and reset go through
## this table, so a new option is a field, a row here, a row on the settings screen and
## its texts.

const SECTION_HUD: String = "hud"
const SECTION_COMFORT: String = "comfort"
const SECTION_CAPTIONS: String = "captions"
const SECTION_PAD: String = "pad"
## Caption sizes and backgrounds (choices of caption_size and caption_background).
const CAPTION_SIZES: int = 3
const CAPTION_BACKGROUNDS: int = 3
## key: [section, minimum, maximum]
const OPTIONS: Dictionary[StringName, Array] = {
	&"crosshair_opacity": [SECTION_HUD, 0.2, 1.0],
	&"crosshair_outline": [SECTION_HUD, 0, 1],
	&"centre_dot": [SECTION_HUD, 0, 1],
	&"hud_scale": [SECTION_HUD, 0.75, 1.5],
	&"hud_opacity": [SECTION_HUD, 0.25, 1.0],
	&"minimal_hud": [SECTION_HUD, 0, 1],
	&"hud_outline": [SECTION_HUD, 0, 1],
	&"text_size": [SECTION_COMFORT, 1.0, 1.5],
	&"flash_reduction": [SECTION_COMFORT, 0, 1],
	&"auto_weapon_switch": [SECTION_COMFORT, 0, 1],
	&"caption_size": [SECTION_CAPTIONS, 0, CAPTION_SIZES - 1],
	&"caption_background": [SECTION_CAPTIONS, 0, CAPTION_BACKGROUNDS - 1],
	&"caption_direction": [SECTION_CAPTIONS, 0, 1],
	&"pad_sensitivity_y": [SECTION_PAD, 0.3, 2.5],
	&"pad_inner_deadzone": [SECTION_PAD, 0.0, 0.4],
	&"pad_outer_deadzone": [SECTION_PAD, 0.6, 1.0],
}


static func keys() -> Array[StringName]:
	var result: Array[StringName] = []
	for key: StringName in OPTIONS:
		result.append(key)
	return result


## Reads every option of the table; a missing or bad value keeps the default.
static func read(data: SettingsData, config: ConfigFile) -> void:
	var fresh: SettingsData = SettingsData.new()
	for key: StringName in OPTIONS:
		var spec: Array = OPTIONS[key]
		var fallback: Variant = fresh.get(key)
		var stored: Variant = config.get_value(str(spec[0]), String(key), fallback)
		data.set(key, clean(key, stored, fallback))


static func write(data: SettingsData, config: ConfigFile) -> void:
	for key: StringName in OPTIONS:
		config.set_value(str(OPTIONS[key][0]), String(key), data.get(key))


static func reset(data: SettingsData) -> void:
	var fresh: SettingsData = SettingsData.new()
	for key: StringName in OPTIONS:
		data.set(key, fresh.get(key))


## The value as the option's type, inside its limits; fallback when it is not usable.
static func clean(key: StringName, value: Variant, fallback: Variant) -> Variant:
	var spec: Array = OPTIONS[key]
	if fallback is bool:
		return value if value is bool else fallback
	if not (value is int or value is float):
		return fallback
	var number: float = value
	var low: float = spec[1]
	var high: float = spec[2]
	if not is_finite(number):
		return fallback
	if fallback is int:
		return clampi(int(number), int(low), int(high))
	return clampf(number, low, high)
