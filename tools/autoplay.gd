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

## Scenario from --autoplay=NAME: "smoke" (menus) or "level" (level 1 played by the bot,
## with frame sequences of shots, kills and wards; run it with --fixed-fps 60).
var argument: String = "smoke"
## Frame bursts left per kind of moment, so the sheets show the first few of each.
var _bursts: Dictionary[String, int] = {"shot": 3, "swing": 2, "kill": 3, "ward": 1, "hurt": 1}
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
	for step: int in 4:
		await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	await _wait(0.3)
	await _shot("settings_slovak")
	await _key(KEY_LEFT)
	for step: int in 28:
		await _key(KEY_DOWN)
	await _wait(0.3)
	await _shot("settings_controls")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_scene("MainMenu")
	await _shot("menu_after_settings")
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
	var runner: LevelRunner = await _level_runner()
	if runner == null:
		_fail("the level did not start")
		return
	await _wait(0.5)
	await _shot("level_start")
	var pilot: BotPilot = BotPilot.new()
	pilot.start(runner)
	runner.add_child(pilot)
	runner.loop.weapon_fired.connect(
		func(event: WeaponEvent, _impacts: Array[HitInfo]) -> void:
			_burst("shot" if event.kind == WeaponEvent.Kind.SHOT else "swing", 14)
	)
	runner.loop.creature_happened.connect(
		func(event: CreatureEvent) -> void:
			if event.kind == CreatureEvent.Kind.DIED:
				_burst("kill", 24)
	)
	runner.loop.ward_happened.connect(
		func(event: WardEvent) -> void:
			if event.kind == WardEvent.Kind.STARTED:
				_burst("ward", 40)
	)
	runner.loop.player_hurt.connect(
		func(_amount: float, _from: Vector3) -> void: _burst("hurt", 12)
	)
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


func _fail(message: String) -> void:
	_failed = true
	printerr("AUTOPLAY FAIL: %s" % message)
