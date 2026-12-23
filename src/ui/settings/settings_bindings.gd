class_name SettingsBindings
extends Node
## The bindings tab: one row per action with the binding of the device in use; pressing a
## row waits for a key, mouse button or pad button (Esc or B cancels). Rebinding replaces
## only the binding of the same device kind (Settings.rebind).

var _buttons: Dictionary[StringName, Button] = {}
var _listening: StringName = &""


func build(rows: SettingsRows) -> void:
	_buttons.clear()
	_listening = &""
	rows.section("SETTINGS_CONTROLS")
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		var button: Button = Button.new()
		button.theme_type_variation = &"SmallButton"
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size = Vector2(300.0, 52.0)
		button.pressed.connect(_listen.bind(action))
		_buttons[action] = button
		rows.row("ACTION_" + String(action).to_upper(), button)
	var reset: Button = Button.new()
	reset.theme_type_variation = &"SmallButton"
	reset.text = "SETTINGS_RESET_CONTROLS"
	reset.pressed.connect(_on_reset)
	rows.row("", reset)
	refresh()


func is_listening() -> bool:
	return _listening != &""


func _ready() -> void:
	Events.input_device_changed.connect(
		func(_device: int) -> void:
			if not is_listening():
				refresh()
	)


func _input(event: InputEvent) -> void:
	if _listening == &"":
		return
	var is_key: bool = event is InputEventKey or event is InputEventMouseButton
	var is_pad: bool = event is InputEventJoypadButton
	if not (is_key or is_pad) or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var action: StringName = _listening
	_listening = &""
	if not event.is_action(&"ui_cancel"):
		Settings.rebind(action, clean_event(event))
		Audio.play_ui(&"ui_confirm")
	refresh()


func refresh() -> void:
	for action: StringName in _buttons:
		var button: Button = _buttons[action]
		if not is_instance_valid(button):
			continue
		if action == _listening:
			button.text = tr("SETTINGS_PRESS_KEY")
			continue
		var device: int = InputHints.device
		if device == InputGlyphs.Device.TOUCH:
			device = InputGlyphs.Device.KEYBOARD
		var glyph: String = InputGlyphs.action_text(action, device)
		button.text = glyph if not glyph.is_empty() else "-"


func _listen(action: StringName) -> void:
	_listening = action
	refresh()


func _on_reset() -> void:
	Settings.reset_bindings()
	refresh()
	Events.toast_requested.emit("TOAST_CONTROLS_RESET")


## Copy with only what identifies the binding, so the saved file stays small and stable.
static func clean_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var source: InputEventKey = event
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = source.physical_keycode
		if key.physical_keycode == KEY_NONE:
			key.keycode = source.keycode
		return key
	if event is InputEventMouseButton:
		var mouse_source: InputEventMouseButton = event
		var mouse: InputEventMouseButton = InputEventMouseButton.new()
		mouse.button_index = mouse_source.button_index
		return mouse
	if event is InputEventJoypadButton:
		var pad_source: InputEventJoypadButton = event
		var pad: InputEventJoypadButton = InputEventJoypadButton.new()
		pad.button_index = pad_source.button_index
		return pad
	return event
