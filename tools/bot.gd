extends Node
## Bot playthrough (docs/testing.md): starts a level as a new game and lets BotPilot play
## it with real input actions. Prints the report; exit code 0 only when it finished.
##
## Run: tools\bot.cmd [level json | trial]   (headless, fixed 60 fps, as fast as the CPU
## allows; "trial" plays level 1 as a time trial). --difficulty=NAME picks the difficulty
## (default shepherd).

const SETTINGS_PATH: String = "user://bot_settings.cfg"
const SAVE_PATH: String = "user://bot_save.json"

## Level file from --bot=PATH; "1" means the first level, "trial" its time trial.
var argument: String = "1"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Save.use_path(SAVE_PATH)
	Engine.max_physics_steps_per_frame = 8
	var named: bool = argument == "1" or argument == "trial"
	var level: String = LevelLaunch.FIRST_LEVEL if named else argument
	var mode: LevelLaunch.Mode = (
		LevelLaunch.Mode.TIME_TRIAL if argument == "trial" else LevelLaunch.Mode.NEW
	)
	LevelLaunch.start(level, mode)
	var difficulty: String = DevTools.argument(DevTools.user_arguments(), "--difficulty")
	var chosen: int = Difficulty.level_of(difficulty if not difficulty.is_empty() else "shepherd")
	if chosen < 0:
		push_error("BOT: unknown difficulty %s" % difficulty)
		get_tree().quit(1)
		return
	LevelLaunch.difficulty = chosen
	print("BOT: difficulty %s" % Difficulty.by_level(chosen as DifficultyDef.Level).id)
	get_tree().change_scene_to_file(LevelLaunch.SCENE)
	await get_tree().process_frame
	await get_tree().process_frame
	var runner: LevelRunner = get_tree().current_scene as LevelRunner
	if runner == null or runner.data == null:
		push_error("BOT: the level did not start")
		get_tree().quit(1)
		return
	var pilot: BotPilot = BotPilot.new()
	pilot.start(runner)
	runner.add_child(pilot)
	var report: BotReport = await pilot.finished
	print(report.text())
	runner.queue_free()
	await DevTools.settle_audio(get_tree())
	get_tree().quit(0 if report.finished else 1)
