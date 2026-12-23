class_name DifficultyDialog
extends Control
## Picks one of the four difficulty levels (docs/gdd.md "Difficulty"): a button per level
## with its name and what it changes, focus on the current one. Hollow Night asks once more
## when it is chosen for a new game (warn_first_play). Emits chosen, or nothing on cancel.
##
##   var dialog := DifficultyDialog.create(current, true)
##   UiOverlay.open(content, dialog, self)
##   dialog.chosen.connect(...)

signal chosen(level: int)
signal cancelled

var _current: int = DifficultyDef.Level.SHEPHERD
var _warn: bool = false
var _panel: OrnamentPanel
var _buttons: Array[Button] = []
var _done: bool = false


## warn: a new game, where a level marked warn_first_play asks for confirmation.
static func create(current: int, warn: bool) -> DifficultyDialog:
	var dialog: DifficultyDialog = DifficultyDialog.new()
	dialog._current = current
	dialog._warn = warn
	return dialog


func _ready() -> void:
	name = "DifficultyDialog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = OrnamentPanel.new()
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_panel.add_child(column)
	var title: Label = Label.new()
	title.text = "DIFFICULTY_TITLE"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	for def: DifficultyDef in Difficulty.all():
		column.add_child(_row(def))
	UiOverlay.focus(_buttons[clampi(_current, 0, _buttons.size() - 1)])
	Juice.fade_in(self, 0.14)


func _unhandled_input(event: InputEvent) -> void:
	if _panel.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		_close()
		cancelled.emit()


## The buttons in order, easiest first (tests and the scripted runs press them).
func buttons() -> Array[Button]:
	return _buttons


func _row(def: DifficultyDef) -> Control:
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	var button: Button = Button.new()
	button.name = String(def.id).to_pascal_case()
	button.text = def.name_key
	button.custom_minimum_size = Vector2(640, 60)
	if def.level == _current:
		button.theme_type_variation = &"PrimaryButton"
	button.pressed.connect(_pick.bind(def))
	row.add_child(button)
	_buttons.append(button)
	var text: Label = Label.new()
	text.text = def.description_key
	text.theme_type_variation = &"DimLabel"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(640, 0)
	row.add_child(text)
	return row


func _pick(def: DifficultyDef) -> void:
	if not _warn or not def.warn_first_play:
		_close()
		chosen.emit(def.level)
		return
	var dialog: ConfirmDialog = ConfirmDialog.create(
		def.name_key, "DIFFICULTY_HOLLOW_NIGHT_WARNING", "NEW_GAME_CONFIRM"
	)
	UiOverlay.open(_panel, dialog, self)
	dialog.finished.connect(
		func(confirmed: bool) -> void:
			if confirmed:
				_close()
				chosen.emit(def.level)
	)


func _close() -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
