extends Control
## Main menu over a live shot of the village: continue the saved run, start a new game,
## the chapter screen once a level was finished (levels again, time trials, records),
## settings and quit. Works with keyboard, gamepad and mouse.

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

var _campaign: Campaign

@onready var _content: MarginContainer = %Content
@onready var _continue: Button = %Continue
@onready var _play: Button = %Play
@onready var _chapters: Button = %Chapters
@onready var _settings: Button = %Settings
@onready var _quit: Button = %Quit
@onready var _demo_badge: PanelContainer = %DemoBadge
@onready var _version: Label = %Version
@onready var _hints: HintBar = %Hints


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_campaign = CampaignFlow.current()
	_continue.pressed.connect(_on_continue)
	_play.pressed.connect(_on_new_game.bind(_campaign.first()))
	_chapters.pressed.connect(_on_chapters)
	_settings.pressed.connect(_on_settings)
	_quit.pressed.connect(_on_quit)
	_continue.visible = not CampaignFlow.continuable_run(_campaign).is_empty()
	_chapters.visible = _any_finished()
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


## Whether a level this build plays was finished once (the chapter screen has something).
func _any_finished() -> bool:
	for level_id: StringName in CampaignFlow.finished_levels():
		if _campaign.playable(level_id):
			return true
	return false


## A new run from a level (the first one, or one from the chapter screen): asks first when
## a saved run would be lost, then picks the difficulty. blocked is the screen below.
func _on_new_game(level_id: StringName, blocked: Control = null) -> void:
	var below: Control = blocked if blocked != null else _content
	if LevelLaunch.saved_run().is_empty():
		_choose_difficulty(level_id, below)
		return
	var from_chapters: bool = blocked != null
	var dialog: ConfirmDialog = ConfirmDialog.create(
		"CHAPTER_NEW_RUN_TITLE" if from_chapters else "NEW_GAME_TITLE",
		"NEW_GAME_TEXT",
		"CHAPTER_NEW_RUN_CONFIRM" if from_chapters else "NEW_GAME_CONFIRM"
	)
	UiOverlay.open(below, dialog, self)
	dialog.finished.connect(
		func(confirmed: bool) -> void:
			if confirmed:
				_choose_difficulty(level_id, below)
	)


## A new run starts on the difficulty picked here (default Shepherd).
func _choose_difficulty(level_id: StringName, below: Control) -> void:
	var dialog: DifficultyDialog = DifficultyDialog.create(LevelLaunch.difficulty, true)
	UiOverlay.open(below, dialog, self)
	dialog.chosen.connect(
		func(level: int) -> void:
			LevelLaunch.difficulty = level
			_launch(level_id, LevelLaunch.Mode.NEW)
	)


func _on_continue() -> void:
	var run: Dictionary = CampaignFlow.continuable_run(_campaign)
	_launch(StringName(str(run.get("level", _campaign.first()))), LevelLaunch.Mode.CONTINUE)


func _on_chapters() -> void:
	var screen: ChapterScreen = ChapterScreen.create(_campaign, CampaignFlow.records())
	UiOverlay.open(_content, screen, self)
	screen.level_chosen.connect(func(level_id: StringName) -> void: _on_new_game(level_id, screen))
	screen.trial_chosen.connect(_launch.bind(LevelLaunch.Mode.TIME_TRIAL))


func _launch(level_id: StringName, mode: LevelLaunch.Mode) -> void:
	if mode == LevelLaunch.Mode.NEW:
		Save.data["run"] = {}
		Save.save_game()
	LevelLaunch.start(CampaignFlow.path_of(level_id), mode)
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
