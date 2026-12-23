extends GdUnitTestSuite
## The campaign rules: order and progression (Campaign), what a finished level hands to the
## next (RunCarry), the least kit a level starts with (Loadout, the level file's
## "loadout"), the demo's limits (DemoDef) and the build's campaign (CampaignFlow).

const CHAPTER_ONE: Array[StringName] = [&"last_lantern", &"painted_houses", &"granary", &"belfry"]

var _dir: String


func before() -> void:
	_dir = create_temp_dir("campaign")


func before_test() -> void:
	Save.use_path(_dir.path_join("save.json"))
	Save.data["run"] = {}
	Save.data["levels"] = {}


func _chapter(number: int, levels: Array[StringName]) -> ChapterDef:
	var chapter: ChapterDef = ChapterDef.new()
	chapter.number = number
	chapter.levels = levels
	return chapter


func _demo() -> DemoDef:
	var demo: DemoDef = DemoDef.new()
	demo.levels = [&"last_lantern", &"painted_houses"]
	demo.time_trials = [&"last_lantern"]
	return demo


func _campaign(built: Array[StringName], demo: DemoDef = null) -> Campaign:
	var chapters: Array[ChapterDef] = [
		_chapter(1, CHAPTER_ONE), _chapter(2, [&"woodcutters_path", &"mill_pond"])
	]
	return Campaign.new(chapters, built, demo)


func test_the_story_runs_through_the_chapters_in_order() -> void:
	var campaign: Campaign = _campaign(CHAPTER_ONE)
	assert_array(campaign.story()).has_size(6)
	assert_str(String(campaign.first())).is_equal("last_lantern")
	assert_str(String(campaign.following(&"last_lantern"))).is_equal("painted_houses")
	assert_str(String(campaign.following(&"belfry"))).is_equal("woodcutters_path")
	assert_str(String(campaign.following(&"mill_pond"))).is_equal("")
	assert_str(String(campaign.following(&"arena"))).is_equal("")


func test_continue_goes_to_the_next_built_level_or_back_to_the_menu() -> void:
	var campaign: Campaign = _campaign([&"last_lantern", &"painted_houses", &"belfry"])
	assert_int(campaign.after(&"last_lantern")).is_equal(Campaign.After.NEXT_LEVEL)
	assert_int(campaign.after(&"painted_houses")).is_equal(Campaign.After.MENU)
	assert_int(campaign.after(&"belfry")).is_equal(Campaign.After.MENU)
	assert_int(campaign.after(&"arena")).is_equal(Campaign.After.MENU)


func test_a_level_without_its_layout_is_not_playable_or_listed() -> void:
	var campaign: Campaign = _campaign([&"last_lantern", &"granary", &"arena"])
	assert_bool(campaign.playable(&"last_lantern")).is_true()
	assert_bool(campaign.playable(&"painted_houses")).is_false()
	assert_bool(campaign.playable(&"arena")).override_failure_message("not in the story").is_false()
	var chapter_one: ChapterDef = campaign.chapters[0]
	assert_array(campaign.levels_of(chapter_one)).is_equal([&"last_lantern", &"granary"])
	assert_array(campaign.shown_chapters()).has_size(1)


func test_the_demo_holds_two_levels_and_ends_after_the_second() -> void:
	var campaign: Campaign = _campaign(CHAPTER_ONE, _demo())
	assert_bool(campaign.is_demo()).is_true()
	assert_bool(campaign.playable(&"painted_houses")).is_true()
	assert_bool(campaign.playable(&"granary")).is_false()
	assert_int(campaign.after(&"last_lantern")).is_equal(Campaign.After.NEXT_LEVEL)
	assert_int(campaign.after(&"painted_houses")).is_equal(Campaign.After.DEMO_END)
	assert_array(campaign.levels_of(campaign.chapters[0])).has_size(2)
	var full: Campaign = _campaign(CHAPTER_ONE)
	assert_int(full.after(&"painted_houses")).is_equal(Campaign.After.NEXT_LEVEL)


func test_levels_open_when_finished_first_or_following_a_finished_one() -> void:
	var campaign: Campaign = _campaign(CHAPTER_ONE)
	var none: Array[StringName] = []
	assert_bool(campaign.open(&"last_lantern", none)).is_true()
	assert_bool(campaign.open(&"painted_houses", none)).is_false()
	var first: Array[StringName] = [&"last_lantern"]
	assert_bool(campaign.open(&"painted_houses", first)).is_true()
	assert_bool(campaign.open(&"granary", first)).is_false()


func test_time_trials_open_after_finishing_and_only_the_demos_own_in_the_demo() -> void:
	var both: Array[StringName] = [&"last_lantern", &"painted_houses"]
	var full: Campaign = _campaign(CHAPTER_ONE)
	assert_bool(full.trial_open(&"last_lantern", [])).is_false()
	assert_bool(full.trial_open(&"painted_houses", both)).is_true()
	assert_bool(full.trial_in_full_game(&"painted_houses")).is_false()
	var demo: Campaign = _campaign(CHAPTER_ONE, _demo())
	assert_bool(demo.trial_open(&"last_lantern", both)).is_true()
	assert_bool(demo.trial_open(&"painted_houses", both)).is_false()
	assert_bool(demo.trial_in_full_game(&"painted_houses")).is_true()
	assert_bool(demo.trial_in_full_game(&"last_lantern")).is_false()


func _kit() -> PlayerState:
	var player: PlayerState = PlayerState.new()
	player.health = 42.0
	player.armour = 30.0
	player.limewash = 55.0
	player.give_weapon(&"axe")
	player.give_weapon(&"shotgun")
	player.give_ward(&"sun")
	player.give_key(&"iron_key")
	player.ammo[&"shells"] = 17
	return player


func test_a_finished_level_carries_the_kit_to_the_next_levels_start() -> void:
	var run: RunState = RunState.new(&"last_lantern")
	run.difficulty = DifficultyDef.Level.NIGHT_WATCH
	run.lowest_difficulty = DifficultyDef.Level.PILGRIM
	run.kills = 30
	run.elapsed = 400.0
	var entry: Dictionary = RunCarry.next_run(_campaign(CHAPTER_ONE), run, _kit())
	assert_str(str(entry["level"])).is_equal("painted_houses")
	assert_str(str(entry["checkpoint"])).is_equal("start")
	assert_int(entry["difficulty"]).is_equal(DifficultyDef.Level.NIGHT_WATCH)
	assert_int(entry["lowest_difficulty"]).is_equal(DifficultyDef.Level.NIGHT_WATCH)
	assert_int(entry["elapsed_ms"]).is_equal(0)
	var carried: PlayerState = PlayerState.new()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(entry))
	var restored: RunState = RunState.from_checkpoint(parsed, carried)
	assert_int(restored.kills).is_equal(0)
	assert_float(carried.health).override_failure_message("health back to 100").is_equal(100.0)
	assert_float(carried.armour).is_equal(30.0)
	assert_float(carried.limewash).is_equal(55.0)
	assert_array(carried.weapons).is_equal([&"axe", &"shotgun"])
	assert_array(carried.wards).is_equal([&"sun"])
	assert_array(carried.keys).override_failure_message("keys stay in their level").is_empty()
	assert_int(carried.ammo_of(&"shells")).is_equal(17)


func test_overheal_is_carried_and_the_story_end_carries_nothing() -> void:
	var player: PlayerState = _kit()
	player.health = 140.0
	var run: RunState = RunState.new(&"last_lantern")
	var entry: Dictionary = RunCarry.next_run(_campaign(CHAPTER_ONE), run, player)
	var restored: PlayerState = PlayerState.new()
	RunState.from_checkpoint(entry, restored)
	assert_float(restored.health).is_equal(140.0)
	var last: RunState = RunState.new(&"mill_pond")
	assert_dict(RunCarry.next_run(_campaign(CHAPTER_ONE), last, player)).is_empty()
	(
		assert_dict(RunCarry.next_run(_campaign(CHAPTER_ONE), RunState.new(&"arena"), player))
		. is_empty()
	)
	assert_bool(RunCarry.at_start(&"start")).is_true()
	assert_bool(RunCarry.at_start(&"")).is_true()
	assert_bool(RunCarry.at_start(&"lodge")).is_false()


func test_a_loadout_reads_every_field() -> void:
	var loadout: Loadout = (
		Loadout
		. from_data(
			{
				"weapons": ["axe", "shotgun"],
				"wards": ["sun"],
				"ammo": {"shells": 24, "bullets": 0},
				"limewash": 60,
				"health": 100,
				"armour": 25.5,
			}
		)
	)
	assert_array(loadout.weapons).is_equal([&"axe", &"shotgun"])
	assert_array(loadout.wards).is_equal([&"sun"])
	assert_dict(loadout.ammo).is_equal({&"shells": 24})
	assert_float(loadout.limewash).is_equal(60.0)
	assert_float(loadout.health).is_equal(100.0)
	assert_float(loadout.armour).is_equal(25.5)
	assert_bool(loadout.is_empty()).is_false()
	assert_bool(Loadout.from_data({}).is_empty()).is_true()


func test_a_loadout_raises_the_kit_and_keeps_the_more_of_each() -> void:
	var loadout: Loadout = (
		Loadout
		. from_data(
			{
				"weapons": ["axe", "revolver"],
				"wards": ["sun"],
				"ammo": {"shells": 10, "bullets": 12},
				"limewash": 80,
				"health": 100,
				"armour": 10,
			}
		)
	)
	var player: PlayerState = _kit()
	loadout.apply(player)
	assert_array(player.weapons).is_equal([&"axe", &"shotgun", &"revolver"])
	assert_array(player.wards).is_equal([&"sun"])
	assert_int(player.ammo_of(&"shells")).override_failure_message("carried 17").is_equal(17)
	assert_int(player.ammo_of(&"bullets")).is_equal(12)
	assert_float(player.limewash).is_equal(80.0)
	assert_float(player.health).is_equal(100.0)
	assert_float(player.armour).override_failure_message("carried 30").is_equal(30.0)
	var greedy: Loadout = Loadout.from_data({"ammo": {"shells": 9999}, "limewash": 500})
	var fresh: PlayerState = PlayerState.new()
	greedy.apply(fresh)
	assert_int(fresh.ammo_of(&"shells")).is_equal(fresh.ammo_max[&"shells"])
	assert_float(fresh.limewash).is_equal(PlayerState.MAX_LIMEWASH)


func test_the_demo_definition_names_levels_one_and_two_and_the_first_trial() -> void:
	var demo: DemoDef = CampaignFlow.demo_def()
	assert_array(demo.levels).is_equal([&"last_lantern", &"painted_houses"])
	assert_array(demo.time_trials).is_equal([&"last_lantern"])
	var chapter: ChapterDef = ContentLibrary.chapters()[0]
	for level_id: StringName in demo.levels:
		assert_bool(chapter.has_level(level_id)).is_true()


func test_the_build_campaign_lists_only_levels_whose_file_exists() -> void:
	var campaign: Campaign = CampaignFlow.current()
	assert_bool(campaign.is_demo()).is_false()
	for level_id: StringName in campaign.story():
		var exists: bool = FileAccess.file_exists(CampaignFlow.path_of(level_id))
		(
			assert_bool(campaign.playable(level_id))
			. override_failure_message(String(level_id))
			. is_equal(exists)
		)
	assert_bool(campaign.playable(&"last_lantern")).is_true()
	assert_str(CampaignFlow.path_of(&"last_lantern")).is_equal(LevelLaunch.FIRST_LEVEL)
	assert_str(campaign.name_key_of(&"granary")).is_equal("LEVEL_GRANARY")
	assert_str(campaign.name_key_of(&"arena")).is_equal("")


func test_the_demo_build_campaign_is_limited_to_the_demo() -> void:
	var full: Entitlements = Platform.entitlements
	Platform.entitlements = Entitlements.new(true)
	var campaign: Campaign = CampaignFlow.current()
	Platform.entitlements = full
	assert_bool(campaign.is_demo()).is_true()
	assert_bool(campaign.playable(&"granary")).is_false()
	assert_bool(campaign.playable(&"last_lantern")).is_true()


func test_records_finished_levels_and_the_continuable_run_come_from_the_save() -> void:
	Save.data["levels"] = {
		"last_lantern": {"finished": true, "best_time_ms": 400000},
		"painted_houses": {"finished": false},
		"broken": "x",
	}
	assert_array(CampaignFlow.finished_levels()).is_equal([&"last_lantern"])
	assert_int(CampaignFlow.record_of(&"last_lantern")["best_time_ms"]).is_equal(400000)
	assert_dict(CampaignFlow.record_of(&"broken")).is_empty()
	var campaign: Campaign = _campaign([&"last_lantern"])
	Save.data["run"] = {"level": "painted_houses", "checkpoint": "start"}
	assert_dict(CampaignFlow.continuable_run(campaign)).is_empty()
	Save.data["run"] = {"level": "last_lantern", "checkpoint": "lodge"}
	assert_str(str(CampaignFlow.continuable_run(campaign)["checkpoint"])).is_equal("lodge")
