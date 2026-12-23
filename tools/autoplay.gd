extends Node
## Scripted visual playtest. Walks menu -> settings -> menu -> quit with simulated key and
## gamepad events and saves a PNG after each step to out/autoplay/.
## Needs a real window (not --headless), screenshots come from the rendered viewport.
##
## Run: tools\autoplay.cmd            (or: godot --path . -- --autoplay=smoke)
## Exit code 0 means every step saw the screen it expected.

const OUT_DIR: String = "res://out/autoplay"
const SETTINGS_PATH: String = "user://autoplay_settings.cfg"
const SAVE_PATH: String = "user://autoplay_save.json"
const ARENA: String = "res://content/levels/arena.json"

## Scenario from --autoplay=NAME: "smoke" (menus), "level" (level 1 played by the bot,
## with frame sequences of shots, kills and wards), "arena" (the proving yard: every
## weapon, the three wards and the creatures' counters to them) or "viewmodels" (every
## weapon idle and firing, for the framing sheet). Run all but the first with
## --fixed-fps 60.
var argument: String = "smoke"
## Frame bursts left per kind of moment, so the sheets show the first few of each.
var _bursts: Dictionary[String, int] = {
	"shot": 3,
	"swing": 2,
	"kill": 3,
	"ward": 1,
	"hurt": 1,
	"shot_revolver": 2,
	"shot_nail_crank": 1,
	"shot_sling": 2,
	"shot_rifle": 2,
	"shot_shotgun": 1,
	"burst": 2,
	"ward_knot": 1,
	"ward_star": 1,
	"bound": 1,
	"repelled": 2,
	"emerged": 1,
	"pinned": 1,
	"pot": 1,
	"hooked": 1,
	"jet": 1,
	"kill_mora": 1,
	"kill_vodnik": 1,
}
var _bursting: bool = false

var _shot_index: int = 0
var _failed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Keeps Godot from importing the screenshots as project assets.
	FileAccess.open("res://out/.gdignore", FileAccess.WRITE).close()
	# Never touch the developer's real settings and save.
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Settings.set_language("en")
	Save.use_path(SAVE_PATH)
	if argument == "level":
		await _level()
	elif argument == "arena":
		await _arena()
	elif argument == "viewmodels":
		await _viewmodels()
	else:
		await _smoke()
	if _failed:
		get_tree().quit(1)


func _smoke() -> void:
	await _wait(1.0)
	_expect_scene("MainMenu")
	await _shot("menu")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _shot("menu_gamepad_hints")
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("SettingsScreen")
	await _shot("settings")
	for step: int in 3:
		await _key(KEY_LEFT)
	# Down to vertical sync and toggle it (window mode is skipped: it would resize the
	# window in the middle of a screenshot run).
	for step: int in 4:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _shot("settings_changed")
	await _key(KEY_ENTER)
	for step: int in 3:
		await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	await _wait(0.3)
	await _shot("settings_slovak")
	await _key(KEY_LEFT)
	# Every other tab: accessibility, HUD, camera, aim (by pad shoulder), bindings.
	for tab: String in ["accessibility", "hud", "camera"]:
		await _key(KEY_E)
		await _wait(0.3)
		await _shot("settings_" + tab)
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(0.3)
	await _shot("settings_aim")
	await _key(KEY_E)
	await _wait(0.3)
	await _shot("settings_controls")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_scene("MainMenu")
	await _shot("menu_after_settings")
	await _results_card()
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_node("ConfirmDialog")
	await _shot("quit_confirm")
	if _failed:
		return
	print("AUTOPLAY OK: %d screenshots in %s" % [_shot_index, OUT_DIR])
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)


func _level() -> void:
	await _wait(1.5)
	_expect_scene("MainMenu")
	await _shot("menu")
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("DifficultyDialog")
	await _shot("difficulty")
	await _key(KEY_ENTER)
	var runner: LevelRunner = await _level_runner()
	if runner == null:
		_fail("the level did not start")
		return
	await _wait(0.5)
	await _shot("level_start")
	var pilot: BotPilot = _watch(runner)
	var paused: bool = false
	var since_shot: float = 0.0
	while (
		runner.state != LevelRunner.State.FINISHED
		and pilot.report.seconds < BotPilot.GIVE_UP_SECONDS
	):
		await get_tree().process_frame
		since_shot += get_process_delta_time()
		if since_shot > 3.0 and not _bursting:
			since_shot = 0.0
			await _shot("walk")
		if not paused and pilot.report.seconds > 12.0:
			paused = true
			await _key(KEY_ESCAPE)
			_expect_node("PauseMenu")
			await _shot("pause")
			await _key(KEY_ESCAPE)
	await _wait(4.0)
	_expect_node("ResultsCard")
	await _shot("results")
	print(pilot.report.text())
	await _key(KEY_ENTER)
	await _wait(1.5)
	_expect_scene("MainMenu")
	await _shot("menu_after_level")
	if not _failed:
		print("AUTOPLAY OK: %d screenshots in %s" % [_shot_index, OUT_DIR])
	get_tree().quit(0 if not _failed else 1)


## The proving yard: the bot takes every weapon and ward from the bench and plays the
## fights; then the creatures' counters are shown on wards painted for them, and the
## difficulty is changed mid run.
func _arena() -> void:
	LevelLaunch.start(ARENA, LevelLaunch.Mode.NEW)
	LevelLaunch.difficulty = DifficultyDef.Level.SHEPHERD
	get_tree().change_scene_to_file(LevelLaunch.SCENE)
	var runner: LevelRunner = await _level_runner()
	if runner == null:
		_fail("the arena did not start")
		return
	await _wait(0.5)
	await _shot("arena_start")
	# The yard is about the weapons and wards: no kill sheets (level 1 has them).
	_bursts["kill"] = 0
	_bursts["shot"] = 0
	_bursts["shot_revolver"] = 1
	_bursts["shot_sling"] = 1
	var pilot: BotPilot = _watch(runner)
	_bursts.merge(ArenaSetPieces.BURSTS)
	runner.loop.creature_happened.connect(
		func(event: CreatureEvent) -> void: _burst(ArenaSetPieces.moment(runner, event), 24)
	)
	while runner.state == LevelRunner.State.PLAYING and pilot.report.seconds < 600.0:
		await get_tree().process_frame
		if runner.session.director.is_finished(&"alpha"):
			break
	pilot.stop()
	print(pilot.report.text())
	var used: Array[StringName] = pilot.report.weapons_used
	for weapon: StringName in [&"revolver", &"nail_crank", &"sling", &"rifle", &"shotgun"]:
		if not used.has(weapon):
			_fail("the bot never fired the %s in the arena" % weapon)
	for encounter: StringName in [&"mora", &"vodnik", &"wisps", &"striga", &"alpha"]:
		if not runner.session.director.is_finished(encounter):
			_fail("the bot did not win the %s fight" % encounter)
	await ArenaCreatures.new().show_all(runner, self)
	await ArenaCounters.new().show_all(runner, self)
	runner.set_difficulty(DifficultyDef.Level.HOLLOW_NIGHT)
	await _wait(0.3)
	await _shot("difficulty_changed")
	if runner.session.run.lowest_difficulty != DifficultyDef.Level.SHEPHERD:
		_fail("the run forgot that Shepherd was played")
	if not _failed:
		print("AUTOPLAY OK: %d screenshots in %s" % [_shot_index, OUT_DIR])
	get_tree().quit(0 if not _failed else 1)


## Every weapon idle and firing at a standing target, for the view model framing sheet.
func _viewmodels() -> void:
	LevelLaunch.start(ARENA, LevelLaunch.Mode.NEW)
	get_tree().change_scene_to_file(LevelLaunch.SCENE)
	var runner: LevelRunner = await _level_runner()
	if runner == null:
		_fail("the arena did not start")
		return
	await _wait(0.5)
	await ViewModelSheet.new().show_all(runner, self)
	if not _failed:
		print("AUTOPLAY OK: %d screenshots in %s" % [_shot_index, OUT_DIR])
	get_tree().quit(0 if not _failed else 1)


## A bot playing the runner's level, with frame bursts on the moments worth a sheet.
func _watch(runner: LevelRunner) -> BotPilot:
	var pilot: BotPilot = BotPilot.new()
	pilot.start(runner)
	runner.add_child(pilot)
	runner.loop.weapon_fired.connect(
		func(event: WeaponEvent, _impacts: Array[HitInfo]) -> void:
			if event.kind == WeaponEvent.Kind.SHOT:
				var own: String = "shot_%s" % event.weapon.id
				_burst(own if _bursts.get(own, 0) > 0 else "shot", 14)
			elif event.kind == WeaponEvent.Kind.SWING:
				_burst("swing", 14)
	)
	runner.loop.projectile_happened.connect(
		func(event: ProjectileEvent) -> void:
			if event.kind == ProjectileEvent.Kind.BURST:
				_burst("burst", 16)
			elif event.kind == ProjectileEvent.Kind.LAUNCHED and event.projectile.def.washes_wards:
				_burst("jet", 24)
	)
	runner.loop.creature_happened.connect(
		func(event: CreatureEvent) -> void:
			match event.kind:
				CreatureEvent.Kind.DIED:
					var body: CreatureBody = runner.loop.body_of(event.creature_id)
					var own: String = "kill_%s" % body.state.def.id if body != null else "kill"
					_burst(own if _bursts.get(own, 0) > 0 else "kill", 24)
				CreatureEvent.Kind.EMERGED:
					_burst("emerged", 30)
				CreatureEvent.Kind.PINNED:
					_burst("pinned", 30)
				CreatureEvent.Kind.POT_OPENED:
					_burst("pot", 20)
				CreatureEvent.Kind.HOOKED:
					_burst("hooked", 20)
	)
	runner.loop.ward_happened.connect(
		func(event: WardEvent) -> void:
			match event.kind:
				WardEvent.Kind.STARTED:
					var own: String = "ward_%s" % event.ward.def.id
					_burst(own if _bursts.get(own, 0) > 0 else "ward", 40)
				WardEvent.Kind.BOUND:
					_burst("bound", 20)
				WardEvent.Kind.REPELLED:
					_burst("repelled", 14)
	)
	runner.loop.player_hurt.connect(
		func(_amount: float, _from: Vector3) -> void: _burst("hurt", 12)
	)
	return pilot


func _level_runner() -> LevelRunner:
	for frame: int in 600:
		await get_tree().process_frame
		var runner: LevelRunner = get_tree().current_scene as LevelRunner
		if runner != null and runner.loop != null:
			return runner
	return null


## Saves the next frames one by one (a frame sequence for a contact sheet).
func _burst(kind: String, frames: int) -> void:
	if _bursting or _bursts.get(kind, 0) <= 0:
		return
	_bursts[kind] -= 1
	_bursting = true
	for frame: int in frames:
		await _shot("%s_%d_f%02d" % [kind, _bursts[kind], frame])
	_bursting = false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.06)
	await _wait(0.12)


## The time trial results card with its board panel, over the menu: a local board seeded
## with rivals in memory (nothing written), the run placed fourth.
func _results_card() -> void:
	var backend: NullBackend = NullBackend.new()
	backend.initialize()
	backend.define_board(TimeTrialRules.board_of(&"last_lantern"), true, true)
	var rivals: PackedStringArray = ["Zuzka", "Matej", "Bohdana", "Ondrej", "Kvetka"]
	for index: int in rivals.size():
		backend.add_local_score(
			TimeTrialRules.board_of(&"last_lantern"),
			"r%d" % index,
			rivals[index],
			371_000 + index * 9_000
		)
	var card: ResultsCard = ResultsCard.new()
	card.title_key = "LEVEL_LAST_LANTERN"
	card.new_best = true
	card.stamped = true
	card.rows = [
		["RESULTS_TIME", RunClock.format(394_250) + "  *"],
		["RESULTS_BEST", RunClock.format(394_250)],
		["RESULTS_PAR", RunClock.format(410_000)],
		["RESULTS_KILLS", "31 / 34"],
		["RESULTS_SECRETS", "2 / 3"],
		["RESULTS_SKETCH", tr("RESULTS_YES")],
		["RESULTS_DEATHS", "0"],
		["RESULTS_DIFFICULTY", tr("DIFFICULTY_SHEPHERD")],
	]
	var board: TrialBoard = TrialBoard.new(backend, &"last_lantern")
	card.board = board
	get_tree().current_scene.add_child(card)
	board.submit(394_250, 410_000, 1)
	# The rows count up one after another; the stamp lands after the last.
	await _wait(5.0)
	await _shot("results_trial")
	card.queue_free()
	await _wait(0.3)


## A screenshot named by label (ArenaCounters calls this too).
func shot(label: String) -> void:
	await _shot(label)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_shot_index += 1
	var file: String = "%s/%02d_%s.png" % [OUT_DIR, _shot_index, label]
	var error: Error = image.save_png(ProjectSettings.globalize_path(file))
	if error != OK:
		_fail("cannot save %s" % file)


func _expect_scene(scene_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.name != scene_name:
		_fail("expected scene %s, got %s" % [scene_name, scene.name if scene != null else "null"])


func _expect_node(node_name: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or scene.find_child(node_name, true, false) == null:
		_fail("expected node %s on screen" % node_name)


## Marks the run failed (ArenaCounters calls this too).
func fail(message: String) -> void:
	_fail(message)


func _fail(message: String) -> void:
	_failed = true
	printerr("AUTOPLAY FAIL: %s" % message)
