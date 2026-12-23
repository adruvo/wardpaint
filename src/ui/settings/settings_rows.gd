class_name SettingsRows
extends RefCounted
## Builds the rows of one settings page into a column: section titles and rows with a
## label on the left and a slider, switch or choice on the right. Every control applies
## its change at once through Settings. Returns the controls so the page can focus them.

const CM_PER_TURN: String = "cm/360"

var rows: VBoxContainer
## The first focusable control built, for the page's first focus.
var first: Control


func _init(column: VBoxContainer) -> void:
	rows = column


func section(title: String) -> void:
	var label: Label = Label.new()
	label.theme_type_variation = &"SectionLabel"
	label.text = title
	label.uppercase = true
	var holder: MarginContainer = MarginContainer.new()
	holder.add_theme_constant_override("margin_top", 18 if rows.get_child_count() > 0 else 0)
	holder.add_theme_constant_override("margin_left", 8)
	holder.add_child(label)
	rows.add_child(holder)


func row(title: String, control: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	var box: HBoxContainer = HBoxContainer.new()
	box.custom_minimum_size = Vector2(0.0, 60.0)
	panel.add_child(box)
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(control)
	rows.add_child(panel)
	if first == null:
		first = control


## A slider row; limits is [min, max, step] and the label shows value * scale in shown.
func slider(
	title: String,
	value: float,
	setter: Callable,
	limits: Array[float] = [0.0, 1.0, 0.05],
	shown: String = "%d%%",
	scale: float = 100.0
) -> HSlider:
	var holder: HBoxContainer = HBoxContainer.new()
	holder.add_theme_constant_override("separation", 20)
	var bar: HSlider = HSlider.new()
	bar.min_value = limits[0]
	bar.max_value = limits[1]
	bar.step = limits[2]
	bar.value = value
	bar.custom_minimum_size = Vector2(380.0, 44.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_child(bar)
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.custom_minimum_size = Vector2(110.0, 0.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.text = shown_text(shown, value * scale)
	holder.add_child(label)
	bar.value_changed.connect(
		func(changed: float) -> void:
			setter.call(changed)
			label.text = shown_text(shown, changed * scale)
			Audio.play_ui(&"ui_hover")
	)
	row(title, holder)
	first = bar if first == holder else first
	return bar


func switch(title: String, value: bool, setter: Callable) -> CheckButton:
	var toggle: CheckButton = CheckButton.new()
	toggle.button_pressed = value
	toggle.toggled.connect(setter)
	row(title, toggle)
	return toggle


func cycle(
	title: String, options: PackedStringArray, current: int, handler: Callable
) -> OptionCycle:
	var choice: OptionCycle = OptionCycle.new()
	choice.set_options(options, current)
	choice.selected.connect(handler)
	row(title, choice)
	return choice


## A slider for a plain option; limits is [min, max, step], shown is value * scale.
func option_slider(
	title: String, key: StringName, limits: Array[float], shown: String, scale: float = 1.0
) -> HSlider:
	var value: float = Settings.data.get(key)
	return slider(
		title,
		value,
		func(changed: float) -> void: Settings.set_option(key, changed),
		limits,
		shown,
		scale
	)


## A percentage slider for a plain option from low to high (steps of 5 % unless given).
func option_percent(
	title: String, key: StringName, low: float, high: float, step: float = 0.05
) -> HSlider:
	return option_slider(title, key, [low, high, step], "%d%%", 100.0)


func option_switch(title: String, key: StringName) -> CheckButton:
	var value: bool = Settings.data.get(key)
	return switch(title, value, func(enabled: bool) -> void: Settings.set_option(key, enabled))


func option_cycle(title: String, key: StringName, names: PackedStringArray) -> OptionCycle:
	var current: int = Settings.data.get(key)
	return cycle(title, names, current, func(index: int) -> void: Settings.set_option(key, index))


## The text next to a slider. CM_PER_TURN shows the mouse sensitivity with the distance of
## one full turn, so the number means the same as in other games (gdd "Settings").
static func shown_text(shown: String, value: float) -> String:
	if shown == CM_PER_TURN:
		return "%.1f  %d cm" % [value, roundi(Settings.data.cm_per_turn())]
	if shown.contains("%d"):
		return shown % roundi(value)
	return shown % value
