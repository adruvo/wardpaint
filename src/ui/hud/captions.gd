class_name Captions
extends VBoxContainer
## Sound captions above the bottom of the screen (docs/gdd.md "Seeing and reading"): up to
## three lines, newest at the bottom, each fading out on its own. Size, background band and
## the direction word follow the settings; the same caption again only renews its line.

const LIMIT: int = 3
const SECONDS: float = 2.4
const FADE: float = 0.4
const SIZES: Array[int] = [28, 36, 46]
const BANDS: Array[float] = [0.0, 0.55, 0.92]

var _lines: Array[PanelContainer] = []
var _left: Dictionary[PanelContainer, float] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 6)
	anchor_left = 0.15
	anchor_right = 0.85
	anchor_top = 0.55
	anchor_bottom = 0.84
	offset_left = 0.0
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0


## key is the caption's translation key, direction a CAPTION_ direction key.
func show_caption(key: String, direction: String) -> void:
	var options: SettingsData = Settings.data
	var text: String = tr(key)
	if options.caption_direction and direction != "":
		text = tr("CAPTION_WITH_DIRECTION") % [text, tr(direction)]
	for line: PanelContainer in _lines:
		var label: Label = line.get_child(0)
		if label.text == text:
			_left[line] = SECONDS
			return
	if _lines.size() >= LIMIT:
		_remove(_lines[0])
	var line: PanelContainer = _make_line(text)
	add_child(line)
	_lines.append(line)
	_left[line] = SECONDS


## Applies size, band and outline to the lines on screen (a setting changed).
func restyle() -> void:
	for line: PanelContainer in _lines:
		_style(line)


func _process(delta: float) -> void:
	for line: PanelContainer in _lines.duplicate():
		var left: float = _left[line] - delta
		_left[line] = left
		line.modulate.a = clampf(left / FADE, 0.0, 1.0)
		if left <= 0.0:
			_remove(line)


func _make_line(text: String) -> PanelContainer:
	var line: PanelContainer = PanelContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label: Label = Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", Palette.TEXT)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	line.add_child(label)
	_style(line)
	return line


func _style(line: PanelContainer) -> void:
	var options: SettingsData = Settings.data
	var label: Label = line.get_child(0)
	var size_index: int = clampi(options.caption_size, 0, SIZES.size() - 1)
	label.add_theme_font_size_override(&"font_size", SIZES[size_index])
	var band: float = BANDS[clampi(options.caption_background, 0, BANDS.size() - 1)]
	label.add_theme_constant_override(&"outline_size", 12 if options.hud_outline else 8)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(Palette.BACKGROUND_DEEP, band)
	box.set_corner_radius_all(6)
	box.content_margin_left = 18.0
	box.content_margin_right = 18.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	line.add_theme_stylebox_override(&"panel", box)


func _remove(line: PanelContainer) -> void:
	_lines.erase(line)
	_left.erase(line)
	line.queue_free()
