class_name PauseMenu
extends Control
## The pause menu over a running level: resume, restart from the checkpoint, difficulty
## (changeable at any time), settings, back to the main menu. Pauses the tree while open;
## works on keyboard, pad and mouse.

signal resumed
signal restart_requested
signal quit_requested
signal difficulty_chosen(level: int)

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

## The difficulty in force, for the dialog's focus.
var difficulty: int = 1
## False in a time trial, which always runs on Shepherd.
var allow_difficulty: bool = true

var _panel: OrnamentPanel
var _resume: Button


func _ready() -> void:
	name = "PauseMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = OrnamentPanel.new()
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 16)
	_panel.add_child(column)
	var title: Label = Label.new()
	title.text = "PAUSE_TITLE"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_resume = _button(column, "PAUSE_RESUME", func() -> void: close())
	_button(column, "PAUSE_RESTART", func() -> void: restart_requested.emit())
	if allow_difficulty:
		_button(column, "DIFFICULTY_OPTION", _on_difficulty)
	_button(column, "MENU_SETTINGS", _on_settings)
	_button(column, "PAUSE_QUIT", func() -> void: quit_requested.emit())
	UiOverlay.focus(_resume)


func _unhandled_input(event: InputEvent) -> void:
	if _panel.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	resumed.emit()
	queue_free()


func _on_difficulty() -> void:
	var dialog: DifficultyDialog = DifficultyDialog.create(difficulty, false)
	UiOverlay.open(_panel, dialog, self)
	dialog.chosen.connect(
		func(level: int) -> void:
			difficulty = level
			difficulty_chosen.emit(level)
	)


func _on_settings() -> void:
	var screen: Control = SETTINGS_SCENE.instantiate()
	UiOverlay.open(_panel, screen, self)


static func _button(parent: Control, text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(420, 64)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
