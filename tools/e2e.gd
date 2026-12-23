extends Node
## End-to-end run (docs/testing.md): main menu, new game, level 1 to its checkpoint with the
## bot, pause and quit to the menu, continue, check the restored state, one real death and
## the restart from the checkpoint (under 3 s), the rest of the level, the results card, the
## save record and the run carried to level 2, Continue into level 2 when it is built (else
## the menu), the chapter screen with the time trial open. Real input events for every menu
## step.
##
## Run: tools\e2e.cmd   (headless, fixed 60 fps). Exit code 0 and "E2E OK".

const SETTINGS_PATH: String = "user://e2e_settings.cfg"
const SAVE_PATH: String = "user://e2e_save.json"
const RESTART_LIMIT: float = 3.0

var argument: String = "1"
var _failed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Settings.set_language("en")
	Save.use_path(SAVE_PATH)
	await _run()
	print("E2E OK" if not _failed else "E2E FAILED")
	await DevTools.settle_audio(get_tree())
	get_tree().quit(0 if not _failed else 1)


func _run() -> void:
	await _frames(30)
	_check(_focused() == "Play", "menu focuses New game, got %s" % _focused())
	await _key(KEY_ENTER)
	await _frames(10)
	_check(_focused() == "Shepherd", "difficulty picker focuses Shepherd, got %s" % _focused())
	await _key(KEY_ENTER)
	var runner: LevelRunner = await _runner()
	if runner == null:
		_check(false, "the level did not start")
		return
	var pilot: BotPilot = _pilot(runner)
	while runner.session.run.checkpoint != &"lodge" and pilot.report.failure.is_empty():
		await _frames(1)
	await _frames(30)
	var saved: Dictionary = Save.data.get("run", {})
	_check(str(saved.get("checkpoint", "")) == "lodge", "checkpoint written to the save")
	var health: float = runner.session.player.health
	var deaths_before: int = pilot.report.deaths
	await _key(KEY_ESCAPE)
	_check(get_tree().current_scene.find_child("PauseMenu", true, false) != null, "pause menu open")
	for step: int in 4:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _frames(60)
	_check(get_tree().current_scene.name == "MainMenu", "quit to the menu")
	_check(_focused() == "Continue", "menu focuses Continue, got %s" % _focused())
	await _key(KEY_ENTER)
	runner = await _runner()
	if runner == null:
		_check(false, "continue did not start the level")
		return
	_check_restored(runner, health)
	await _change_difficulty(runner)
	pilot = _pilot(runner)
	pilot.passive_at = "pack"
	while (
		runner.state == LevelRunner.State.PLAYING
		and pilot.report.seconds < BotPilot.GIVE_UP_SECONDS
	):
		await _frames(1)
	_check(runner.state == LevelRunner.State.DEAD, "the passive bot died in the pack fight")
	var frames_dead: int = 0
	while runner.state == LevelRunner.State.DEAD:
		await _frames(1)
		frames_dead += 1
	var restart_seconds: float = frames_dead / 60.0
	print("E2E restart after death: %.2f s of game time" % restart_seconds)
	_check(restart_seconds < RESTART_LIMIT, "restart under %.0f s" % RESTART_LIMIT)
	_check(runner.session.run.checkpoint == &"lodge", "restart at the lodge checkpoint")
	var report: BotReport = await pilot.finished
	print(report.text())
	_check(report.finished, "the bot finished the level")
	await _frames(300)
	var card: ResultsCard = get_tree().current_scene.find_child("ResultsCard", true, false)
	_check(card != null, "results card shown")
	if card != null:
		_check_card(card, runner, deaths_before + report.deaths)
	_check(LevelLaunch.finished(&"last_lantern"), "level record saved as finished")
	var carried: Dictionary = LevelLaunch.saved_run()
	_check(str(carried.get("level", "")) == "painted_houses", "run carried to level 2")
	_check(str(carried.get("checkpoint", "")) == "start", "carried run starts at level 2's start")
	var weapons: Array[StringName] = runner.session.player.weapons.duplicate()
	await _key(KEY_ENTER)
	await _after_level_one(weapons)
	await _open_time_trial()


## Continue on level 1's results: level 2 with the carried weapons when its layout is in the
## build (then back to the menu from its pause menu), else straight back to the menu.
func _after_level_one(weapons: Array[StringName]) -> void:
	if CampaignFlow.current().after(&"last_lantern") == Campaign.After.NEXT_LEVEL:
		var next: LevelRunner = await _runner()
		_check(next != null and next.data.id == &"painted_houses", "Continue starts level 2")
		if next == null:
			return
		for weapon: StringName in weapons:
			_check(next.session.player.weapons.has(weapon), "%s carried to level 2" % weapon)
		_check(next.session.player.health >= 100.0, "level 2 starts with at least 100 health")
		await _frames(30)
		await _key(KEY_ESCAPE)
		for step: int in 4:
			await _key(KEY_DOWN)
		await _key(KEY_ENTER)
	await _frames(60)
	_check(get_tree().current_scene.name == "MainMenu", "back in the menu")


## The chapter screen lists level 1 with its time trial open.
func _open_time_trial() -> void:
	for step: int in 4:
		if _focused() == "Chapters":
			break
		await _key(KEY_DOWN)
	_check(_focused() == "Chapters", "menu offers the chapter screen")
	await _key(KEY_ENTER)
	await _frames(10)
	var screen: ChapterScreen = get_tree().current_scene.find_child("ChapterScreen", true, false)
	_check(screen != null, "chapter screen open")
	if screen != null:
		var trial: Button = screen.trial_button(&"last_lantern")
		_check(trial != null and trial.visible, "time trial unlocked")


func _check_restored(runner: LevelRunner, health: float) -> void:
	var run: RunState = runner.session.run
	var player: PlayerState = runner.session.player
	_check(run.checkpoint == &"lodge", "continued at the lodge")
	for encounter: StringName in [&"threshold", &"gate", &"yard"]:
		_check(runner.session.director.is_finished(encounter), "%s stays finished" % encounter)
	_check(run.opened_doors.has(&"lodge_door"), "the lodge door stays open")
	_check(player.keys.has(&"iron_key"), "the key is kept")
	_check(player.weapons.has(&"axe"), "the axe is kept")
	_check(
		absf(player.health - health) < 0.01,
		"health restored (%.1f, %.1f)" % [player.health, health]
	)
	var spawn: Vector3 = runner.world.spawn_of(&"lodge")[0]
	_check(runner.player.global_position.distance_to(spawn) < 1.0, "player at the lodge spawn")


## Pause, Difficulty, one step down from Shepherd to Night Watch, back to the game.
func _change_difficulty(runner: LevelRunner) -> void:
	await _frames(30)
	await _key(KEY_ESCAPE)
	var pause: Node = get_tree().current_scene.find_child("PauseMenu", true, false)
	_check(pause != null, "pause menu open for the difficulty")
	for step: int in 2:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _frames(10)
	_check(_focused() == "Shepherd", "difficulty picker opens on Shepherd, got %s" % _focused())
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _frames(10)
	await _key(KEY_ESCAPE)
	await _frames(10)
	var level: int = runner.session.difficulty.level
	_check(level == DifficultyDef.Level.NIGHT_WATCH, "difficulty changed to Night Watch")
	_check(runner.session.director.difficulty == level, "encounters follow the new difficulty")
	_check(runner.session.run.lowest_difficulty == 1, "the run remembers Shepherd as lowest")
	_check(runner.state == LevelRunner.State.PLAYING, "the game runs again")


## The forced death in the pack fight is one; the bot may die again in a later fight, so the
## count must match the deaths the two pilots saw.
func _check_card(card: ResultsCard, runner: LevelRunner, seen: int) -> void:
	var deaths: String = str(runner.session.run.deaths)
	var found: bool = false
	for row: Array in card.rows:
		if str(row[0]) == "RESULTS_DEATHS":
			found = str(row[1]) == deaths
	_check(found, "results card shows %s deaths" % deaths)
	var counted: int = runner.session.run.deaths
	_check(counted >= 1 and counted == seen, "deaths counted %d, seen %d" % [counted, seen])


func _pilot(runner: LevelRunner) -> BotPilot:
	var pilot: BotPilot = BotPilot.new()
	pilot.start(runner)
	runner.add_child(pilot)
	return pilot


func _runner() -> LevelRunner:
	for frame: int in 600:
		await _frames(1)
		var runner: LevelRunner = get_tree().current_scene as LevelRunner
		if runner != null and runner.loop != null:
			return runner
	return null


func _focused() -> String:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return String(focused.name) if focused != null else ""


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)
	await _frames(6)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failed = true
		printerr("E2E FAIL: %s" % what)
