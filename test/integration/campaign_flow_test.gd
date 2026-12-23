extends GdUnitTestSuite
## The campaign in the real level scene: the results card's Continue saves the carried run
## at the next level's start and launches that level, the next level starts with the
## carried kit, a level's "loadout" arms a fresh start, a time trial and a carried run, the
## demo ends on its end card. Scene changes go to a recorder (no SceneRouter in tests).

const LEVEL: String = "res://content/levels/last_lantern.json"
const NEXT: String = "res://content/levels/arena.json"

var _dir: String
var _scenes: Array[String] = []


func before() -> void:
	_dir = create_temp_dir("campaign_flow")
	DevTools.force_automated = true


func after() -> void:
	DevTools.force_automated = false
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, LevelLaunch.Mode.NEW)


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	Save.use_path(_dir.path_join("save.json"))
	Save.data["run"] = {}
	Save.data["levels"] = {}
	_scenes.clear()


func after_test() -> void:
	Settings.set_reduced_motion(false)


func _start(path: String, mode: LevelLaunch.Mode) -> GdUnitSceneRunner:
	LevelLaunch.start(path, mode)
	var runner: GdUnitSceneRunner = scene_runner(LevelLaunch.SCENE)
	await runner.simulate_frames(3)
	var level: LevelRunner = runner.scene()
	level.change_scene = func(scene: String) -> void: _scenes.append(scene)
	return runner


## A two level chapter: level 1, then the proving yard as the next level.
func _two_levels(demo: DemoDef = null) -> Campaign:
	var chapter: ChapterDef = ChapterDef.new()
	chapter.levels = [&"last_lantern", &"arena"]
	chapter.level_name_keys = ["LEVEL_LAST_LANTERN", "LEVEL_ARENA"]
	return Campaign.new([chapter], [&"last_lantern", &"arena"], demo)


func _finish(runner: GdUnitSceneRunner) -> ResultsCard:
	var level: LevelRunner = runner.scene()
	level.flow.exit_reached.emit()
	await runner.simulate_frames(5)
	return runner.find_child("ResultsCard")


func _press(runner: GdUnitSceneRunner, key: Key) -> void:
	runner.simulate_key_pressed(key)
	await runner.await_input_processed()
	await runner.simulate_frames(3)


func test_continue_saves_the_carried_run_and_launches_the_next_level() -> void:
	var runner: GdUnitSceneRunner = await _start(LEVEL, LevelLaunch.Mode.NEW)
	var level: LevelRunner = runner.scene()
	level.campaign = _two_levels()
	var player: PlayerState = level.session.player
	player.give_weapon(&"axe")
	player.give_weapon(&"shotgun")
	player.give_ward(&"sun")
	player.give_key(&"iron_key")
	player.ammo[&"shells"] = 13
	player.health = 35.0
	player.armour = 20.0
	var card: ResultsCard = await _finish(runner)
	assert_object(card).is_not_null()
	var saved: Dictionary = LevelLaunch.saved_run()
	assert_str(str(saved.get("level"))).is_equal("arena")
	assert_str(str(saved.get("checkpoint"))).is_equal("start")
	assert_bool(LevelLaunch.finished(&"last_lantern")).is_true()
	assert_array(_scenes).override_failure_message("no scene change before Continue").is_empty()
	await _press(runner, KEY_ENTER)
	assert_array(_scenes).is_equal([LevelLaunch.SCENE])
	assert_str(LevelLaunch.level_path).is_equal(NEXT)
	assert_int(LevelLaunch.mode).is_equal(LevelLaunch.Mode.CONTINUE)
	var next: GdUnitSceneRunner = await _start(NEXT, LevelLaunch.Mode.CONTINUE)
	var arrived: LevelRunner = next.scene()
	var kit: PlayerState = arrived.session.player
	assert_str(String(arrived.data.id)).is_equal("arena")
	assert_str(String(arrived.session.run.checkpoint)).is_equal("start")
	assert_array(kit.weapons).is_equal([&"axe", &"shotgun"])
	assert_array(kit.wards).is_equal([&"sun"])
	assert_array(kit.keys).is_empty()
	assert_int(kit.ammo_of(&"shells")).is_equal(13)
	assert_float(kit.health).is_equal(100.0)
	assert_float(kit.armour).is_equal(20.0)
	assert_object(arrived.session.weapons.current_def()).is_not_null()
	var spawn: Vector3 = arrived.world.spawn_of(&"start")[0]
	assert_float(arrived.player.global_position.distance_to(spawn)).is_less(0.5)


func test_the_last_built_level_goes_back_to_the_menu_and_keeps_the_run() -> void:
	var runner: GdUnitSceneRunner = await _start(LEVEL, LevelLaunch.Mode.NEW)
	var level: LevelRunner = runner.scene()
	var chapter: ChapterDef = ChapterDef.new()
	chapter.levels = [&"last_lantern", &"painted_houses"]
	level.campaign = Campaign.new([chapter], [&"last_lantern"], null)
	await _finish(runner)
	assert_str(str(LevelLaunch.saved_run().get("level"))).is_equal("painted_houses")
	await _press(runner, KEY_ENTER)
	assert_array(_scenes).is_equal([SceneRouter.MAIN_MENU])


func test_the_demo_ends_on_its_card_with_the_run_saved_for_the_full_game() -> void:
	var runner: GdUnitSceneRunner = await _start(LEVEL, LevelLaunch.Mode.NEW)
	var level: LevelRunner = runner.scene()
	var demo: DemoDef = DemoDef.new()
	demo.levels = [&"last_lantern"]
	level.campaign = _two_levels(demo)
	await _finish(runner)
	assert_str(str(LevelLaunch.saved_run().get("level"))).is_equal("arena")
	await _press(runner, KEY_ENTER)
	var card: DemoEndCard = runner.find_child("DemoEndCard")
	assert_object(card).is_not_null()
	assert_object(runner.find_child("ResultsCard", true, false)).is_null()
	assert_array(_scenes).is_empty()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(card.wishlist_button())
	var texts: Array[String] = []
	for label: Label in card.find_children("*", "Label", true, false):
		texts.append(label.text)
	(
		assert_bool(texts.any(func(text: String) -> bool: return text.contains("Proving Yard")))
		. is_true()
	)
	await _press(runner, KEY_ENTER)
	assert_bool(card.wishlist()).override_failure_message("no store without Steam").is_false()
	assert_str(SceneRouter.toast_text()).is_equal("DEMO_STORE_UNAVAILABLE")
	await _press(runner, KEY_ESCAPE)
	assert_array(_scenes).is_equal([SceneRouter.MAIN_MENU])


func test_a_time_trial_continues_to_the_menu_and_leaves_the_run_alone() -> void:
	Save.data["run"] = {"level": "last_lantern", "checkpoint": "lodge"}
	var runner: GdUnitSceneRunner = await _start(LEVEL, LevelLaunch.Mode.TIME_TRIAL)
	var level: LevelRunner = runner.scene()
	level.campaign = _two_levels()
	await _finish(runner)
	assert_str(str(LevelLaunch.saved_run().get("checkpoint"))).is_equal("lodge")
	await _press(runner, KEY_ENTER)
	assert_array(_scenes).is_equal([SceneRouter.MAIN_MENU])


## Level 1 with a loadout added, written to a temporary file.
func _level_with_loadout() -> String:
	var root: Dictionary = LevelData.load_file(LEVEL).root
	root["loadout"] = {
		"weapons": ["axe", "shotgun"],
		"wards": ["sun"],
		"ammo": {"shells": 20},
		"limewash": 50,
		"armour": 25,
	}
	var path: String = _dir.path_join("loadout_level.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(root))
	file.close()
	return path


func test_a_loadout_arms_a_fresh_start_and_a_time_trial() -> void:
	var path: String = _level_with_loadout()
	var runner: GdUnitSceneRunner = await _start(path, LevelLaunch.Mode.NEW)
	var level: LevelRunner = runner.scene()
	var kit: PlayerState = level.session.player
	assert_array(kit.weapons).is_equal([&"axe", &"shotgun"])
	assert_int(kit.ammo_of(&"shells")).is_equal(20)
	assert_float(kit.limewash).is_equal(50.0)
	assert_float(kit.armour).is_equal(25.0)
	assert_str(String(level.session.weapons.current)).is_equal("shotgun")
	kit.ammo[&"shells"] = 2
	level.loop.player_died.emit()
	await runner.simulate_frames(int(LevelRunner.DEATH_SECONDS * 50.0) + 30, 20)
	assert_int(level.state).is_equal(LevelRunner.State.PLAYING)
	(
		assert_int(level.session.player.ammo_of(&"shells"))
		. override_failure_message("a death restarts with the loadout")
		. is_equal(20)
	)
	var trial: GdUnitSceneRunner = await _start(path, LevelLaunch.Mode.TIME_TRIAL)
	var racer: PlayerState = (trial.scene() as LevelRunner).session.player
	assert_array(racer.weapons).contains([&"axe", &"shotgun"])
	(
		assert_int(racer.ammo_of(&"shells"))
		. override_failure_message("the loadout and the shotgun's own")
		. is_greater_equal(20)
	)
	assert_float(racer.limewash).is_equal(PlayerState.MAX_LIMEWASH)


func test_a_carried_run_keeps_the_more_of_each_against_the_loadout() -> void:
	var path: String = _level_with_loadout()
	Save.data["run"] = {
		"level": "last_lantern",
		"checkpoint": "start",
		"difficulty": 1,
		"player":
		{"health": 100, "armour": 60, "limewash": 10, "weapons": ["axe"], "ammo": {"shells": 40}},
	}
	var runner: GdUnitSceneRunner = await _start(path, LevelLaunch.Mode.CONTINUE)
	var kit: PlayerState = (runner.scene() as LevelRunner).session.player
	assert_array(kit.weapons).is_equal([&"axe", &"shotgun"])
	assert_int(kit.ammo_of(&"shells")).is_equal(40)
	assert_float(kit.limewash).is_equal(50.0)
	assert_float(kit.armour).is_equal(60.0)
