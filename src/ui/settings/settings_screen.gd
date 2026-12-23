class_name SettingsScreen
extends Control
## Settings overlay used from the main menu and the pause menu, in six tabs (display and
## sound, accessibility, HUD and crosshair, camera, aim, bindings). LB and RB (Q and E,
## Page Up and Page Down) switch tabs; the mouse clicks them. Every change applies at
## once; the file is written when the screen closes.

signal closed

## Width of one tab; six of them set the panel's width, so it keeps its size from tab to
## tab instead of following the widest row of each page.
const TAB_WIDTH: float = 150.0

var page: SettingsPages.Page = SettingsPages.Page.DISPLAY

var _first_control: Control
var _tab_buttons: Array[Button] = []
var _bindings: SettingsBindings
var _closing: bool = false

@onready var _content: MarginContainer = %Content
@onready var _scroll: ScrollContainer = %Scroll
@onready var _rows: VBoxContainer = %Rows
@onready var _hints: HintBar = %Hints
@onready var _reset: Button = %Reset
@onready var _back: Button = %Back


func _ready() -> void:
	_bindings = SettingsBindings.new()
	add_child(_bindings)
	_build_tabs()
	_build_rows()
	_back.pressed.connect(close)
	_reset.pressed.connect(_on_reset)
	_hints.set_hints(
		[&"ui_tab_next", &"ui_left", &"ui_accept", &"ui_cancel"],
		["HINT_TAB", "HINT_CHANGE", "HINT_SELECT", "HINT_BACK"]
	)
	UiOverlay.focus(_first_control)
	Juice.fade_in(self, 0.16)
	Juice.slide_in(_content, Vector2(0.0, 40.0), 0.3)


func _unhandled_input(event: InputEvent) -> void:
	if _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()
	elif event.is_action_pressed(&"ui_tab_next") or event.is_action_pressed(&"ui_tab_prev"):
		get_viewport().set_input_as_handled()
		var step: int = 1 if event.is_action_pressed(&"ui_tab_next") else -1
		show_page(posmod(page + step, SettingsPages.TITLES.size()) as SettingsPages.Page)
		UiOverlay.focus(_first_control)


func close() -> void:
	if _closing:
		return
	_closing = true
	Settings.save()
	UiOverlay.close(self)
	closed.emit()


func is_listening() -> bool:
	return _bindings.is_listening()


## Shows a tab: its rows replace the ones on screen, the scroll goes back to the top.
func show_page(which: SettingsPages.Page) -> void:
	if which == page and _rows.get_child_count() > 0:
		return
	page = which
	Audio.play_ui(&"ui_click")
	_build_rows()


func _build_tabs() -> void:
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override(&"separation", 8)
	var column: Node = _scroll.get_parent()
	column.add_child(tabs)
	column.move_child(tabs, _scroll.get_index())
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in SettingsPages.TITLES.size():
		var button: Button = Button.new()
		button.theme_type_variation = &"SmallButton"
		button.text = SettingsPages.TITLES[index]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == page
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(TAB_WIDTH, 56.0)
		button.pressed.connect(func() -> void: show_page(index as SettingsPages.Page))
		tabs.add_child(button)
		_tab_buttons.append(button)


func _build_rows() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for index: int in _tab_buttons.size():
		_tab_buttons[index].set_pressed_no_signal(index == page)
	var rows: SettingsRows = SettingsRows.new(_rows)
	if page == SettingsPages.Page.BINDINGS:
		_bindings.build(rows)
	else:
		SettingsPages.build(page, rows)
	_first_control = rows.first
	_scroll.scroll_vertical = 0


func _on_reset() -> void:
	var dialog: ConfirmDialog = ConfirmDialog.create(
		"SETTINGS_RESET_TITLE", "SETTINGS_RESET_TEXT", "SETTINGS_RESET_CONFIRM"
	)
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_reset_answer)


func _on_reset_answer(confirmed: bool) -> void:
	if not confirmed:
		return
	Settings.reset_to_defaults()
	_build_rows()
	UiOverlay.focus(_first_control)
	Events.toast_requested.emit("TOAST_SETTINGS_RESET")
