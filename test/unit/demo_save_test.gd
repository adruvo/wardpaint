extends GdUnitTestSuite
## The demo save carries over (docs/gdd.md "Demo"): the demo path (level 1, its time trial,
## level 2, the run carried to The Granary) writes the committed fixture, the full game
## loads that fixture unchanged, continues the run at The Granary and keeps the records,
## and both builds use one user data folder.

const FIXTURE: String = "res://test/fixtures/saves/demo_end_v3.json"
const LEVEL_ONE: String = "res://content/levels/last_lantern.json"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("demo_save")


func _demo_campaign() -> Campaign:
	return Campaign.new(
		ContentLibrary.chapters(), [&"last_lantern", &"painted_houses"], CampaignFlow.demo_def()
	)


func _full_campaign() -> Campaign:
	var chapters: Array[ChapterDef] = ContentLibrary.chapters()
	return Campaign.new(chapters, chapters[0].levels, null)


func _finished(level_id: StringName, seconds: float, trial: bool) -> RunState:
	var run: RunState = RunState.new(level_id, trial)
	run.difficulty = DifficultyDef.Level.SHEPHERD
	run.lowest_difficulty = DifficultyDef.Level.SHEPHERD
	run.elapsed = seconds
	return run


## What the demo writes, by the same rules LevelRunner._finish uses.
func _write_demo_path(path: String) -> Dictionary:
	var campaign: Campaign = _demo_campaign()
	var par_ms: int = LevelData.load_file(LEVEL_ONE).par_ms()
	var data: Dictionary = SaveMigrations.defaults()
	var levels: Dictionary = data["levels"]
	var first: RunState = _finished(&"last_lantern", 702.5, false)
	first.add_secret(&"hive")
	first.sketch = true
	levels["last_lantern"] = LevelRecord.merged({}, first, par_ms, LevelRunner.SECRET_TOTAL)
	var trial: RunState = _finished(&"last_lantern", 398.25, true)
	var after_level: Dictionary = levels["last_lantern"]
	levels["last_lantern"] = LevelRecord.merged(
		after_level, trial, par_ms, LevelRunner.SECRET_TOTAL
	)
	var second: RunState = _finished(&"painted_houses", 1210.0, false)
	levels["painted_houses"] = LevelRecord.merged({}, second, 0, LevelRunner.SECRET_TOTAL)
	var player: PlayerState = PlayerState.new()
	player.health = 64.0
	player.armour = 25.0
	player.limewash = 40.0
	for weapon: StringName in [&"axe", &"shotgun", &"revolver"]:
		player.give_weapon(weapon)
	player.give_ward(&"sun")
	player.give_key(&"chapel_key")
	player.ammo[&"shells"] = 18
	player.ammo[&"bullets"] = 30
	assert_int(campaign.after(&"painted_houses")).is_equal(Campaign.After.DEMO_END)
	data["run"] = RunCarry.next_run(campaign, second, player)
	assert_int(SaveStore.new(path).save_data(data)).is_equal(OK)
	return data


func _parse(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		var data: Dictionary = parsed
		return data
	return {}


func test_the_demo_path_writes_the_committed_fixture() -> void:
	var path: String = _dir.path_join("demo_save.json")
	_write_demo_path(path)
	var written: Dictionary = _parse(path)
	var fixture: Dictionary = _parse(FIXTURE)
	assert_dict(fixture).is_not_empty()
	assert_str(JSON.stringify(written, "", true)).is_equal(JSON.stringify(fixture, "", true))


func test_the_full_game_continues_a_demo_run_and_keeps_its_records() -> void:
	var path: String = _dir.path_join("full_save.json")
	DirAccess.copy_absolute(FIXTURE, path)
	var store: SaveStore = SaveStore.new(path)
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.OK)
	var full: Campaign = _full_campaign()
	var run: Dictionary = data["run"]
	var level: StringName = StringName(str(run["level"]))
	assert_str(String(level)).is_equal("granary")
	assert_bool(full.playable(level)).is_true()
	(
		assert_bool(_demo_campaign().playable(level))
		. override_failure_message("the demo itself does not offer it")
		. is_false()
	)
	var player: PlayerState = PlayerState.new()
	var restored: RunState = RunState.from_checkpoint(run, player)
	assert_str(String(restored.checkpoint)).is_equal("start")
	assert_bool(RunCarry.at_start(restored.checkpoint)).is_true()
	assert_array(player.weapons).is_equal([&"axe", &"shotgun", &"revolver"])
	assert_float(player.health).is_equal(100.0)
	assert_array(player.keys).is_empty()
	var levels: Dictionary = data["levels"]
	var first: Dictionary = levels["last_lantern"]
	assert_float(first["best_time_ms"]).is_equal(398250.0)
	assert_bool(first["sketch"]).is_true()
	var finished: Array[StringName] = [&"last_lantern", &"painted_houses"]
	assert_bool(full.trial_open(&"painted_houses", finished)).is_true()
	assert_bool(full.open(&"granary", finished)).is_true()


func test_demo_and_full_game_share_one_user_folder() -> void:
	assert_bool(ProjectSettings.get_setting("application/config/use_custom_user_dir")).is_true()
	(
		assert_str(str(ProjectSettings.get_setting("application/config/custom_user_dir_name")))
		. is_equal("Wardpaint")
	)
	var project: String = FileAccess.get_file_as_string("res://project.godot")
	(
		assert_bool(project.contains("custom_user_dir_name."))
		. override_failure_message("no feature override may give the demo its own folder")
		. is_false()
	)
	assert_bool(project.contains("use_custom_user_dir.")).is_false()
	assert_bool(project.contains("config/name.")).is_false()


func test_demo_exports_leave_out_every_level_the_demo_does_not_hold() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load("res://export_presets.cfg")).is_equal(OK)
	var demo: DemoDef = CampaignFlow.demo_def()
	var story: Array[StringName] = _full_campaign().story()
	var demo_presets: int = 0
	for section: String in presets.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		var features: String = str(presets.get_value(section, "custom_features", ""))
		var excluded: String = str(presets.get_value(section, "exclude_filter", ""))
		var is_demo: bool = features.split(",").has("demo")
		if is_demo:
			demo_presets += 1
		for level_id: StringName in story:
			var named: bool = excluded.contains("content/levels/%s.json" % level_id)
			var should: bool = is_demo and not demo.levels.has(level_id)
			assert_bool(named).override_failure_message("%s %s" % [section, level_id]).is_equal(
				should
			)
	assert_int(demo_presets).is_equal(2)
