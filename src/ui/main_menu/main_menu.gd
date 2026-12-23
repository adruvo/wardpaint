extends Control
## Main menu over a live shot of the village: continue the saved run, start a new game,
## the time trial once the level was finished, settings and quit. Works with keyboard,
## gamepad and mouse.

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

@onready var _content: MarginContainer = %Content
@onready var _continue: Button = %Continue
@onready var _play: Button = %Play
@onready var _time_trial: Button = %TimeTrial
@onready var _settings: Button = %Settings
@onready var _quit: Button = %Quit
@onready var _demo_badge: PanelContainer = %DemoBadge
@onready var _version: Label = %Version
@onready var _hints: HintBar = %Hints


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_continue.pressed.connect(_launch.bind(LevelLaunch.Mode.CONTINUE))
	_play.pressed.connect(_on_new_game)
	_time_trial.pressed.connect(_launch.bind(LevelLaunch.Mode.TIME_TRIAL))
	_settings.pressed.connect(_on_settings)
	_quit.pressed.connect(_on_quit)
	_continue.visible = not LevelLaunch.saved_run().is_empty()
	_time_trial.visible = LevelLaunch.finished(&"last_lantern")
	_demo_badge.visible = Platform.entitlements.is_demo()
	RichPresence.menu(Platform.backend)
	_version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", ""))
	_hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_QUIT"])
	_content.add_child(MenuFocus.new())
	UiOverlay.focus(_continue if _continue.visible else _play)
	Juice.slide_in(_content, Vector2(-60.0, 0.0), 0.4)


func _unhandled_input(event: InputEvent) -> void:
	if _is_blocked():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_quit()


func _is_blocked() -> bool:
	return _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED


func _on_new_game() -> void:
	if LevelLaunch.saved_run().is_empty():
		_choose_difficulty()
		return
	var dialog: ConfirmDialog = ConfirmDialog.create(
		"NEW_GAME_TITLE", "NEW_GAME_TEXT", "NEW_GAME_CONFIRM"
	)
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(
		func(confirmed: bool) -> void:
			if confirmed:
				_choose_difficulty()
	)


## A new game starts on the difficulty picked here (default Shepherd).
func _choose_difficulty() -> void:
	var dialog: DifficultyDialog = DifficultyDialog.create(LevelLaunch.difficulty, true)
	UiOverlay.open(_content, dialog, self)
	dialog.chosen.connect(
		func(level: int) -> void:
			LevelLaunch.difficulty = level
			_launch(LevelLaunch.Mode.NEW)
	)


func _launch(mode: LevelLaunch.Mode) -> void:
	if mode == LevelLaunch.Mode.NEW:
		Save.data["run"] = {}
		Save.save_game()
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, mode)
	SceneRouter.go_to(LevelLaunch.SCENE)


func _on_settings() -> void:
	var screen: Control = SETTINGS_SCENE.instantiate()
	UiOverlay.open(_content, screen, self)


func _on_quit() -> void:
	var dialog: ConfirmDialog = ConfirmDialog.create("QUIT_TITLE", "QUIT_TEXT", "QUIT_CONFIRM")
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_quit_answer)


func _on_quit_answer(confirmed: bool) -> void:
	if confirmed:
		SceneRouter.quit_game()
