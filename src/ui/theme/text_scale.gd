class_name TextScale
extends RefCounted
## The text size setting: scales every font size of the theme from the sizes it was built
## with, so every menu grows together (the HUD has its own scale).

const BASE_META: StringName = &"text_scale_base"


static func apply(theme: Theme, factor: float) -> void:
	var base: Dictionary = _base_sizes(theme)
	var default_size: int = base["default"]
	theme.default_font_size = roundi(default_size * factor)
	for type: String in theme.get_font_size_type_list():
		for name: String in theme.get_font_size_list(type):
			var key: String = "%s/%s" % [type, name]
			if base.has(key):
				var size: int = base[key]
				theme.set_font_size(name, type, roundi(size * factor))


## The sizes before any scaling, kept on the theme the first time.
static func _base_sizes(theme: Theme) -> Dictionary:
	if theme.has_meta(BASE_META):
		var stored: Dictionary = theme.get_meta(BASE_META)
		return stored
	var base: Dictionary = {"default": theme.default_font_size}
	for type: String in theme.get_font_size_type_list():
		for name: String in theme.get_font_size_list(type):
			base["%s/%s" % [type, name]] = theme.get_font_size(name, type)
	theme.set_meta(BASE_META, base)
	return base
