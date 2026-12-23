extends GdUnitTestSuite
## The four difficulty levels (docs/gdd.md "Difficulty"): their numbers, how a session
## applies them at any time, the spawn masks of the encounters, and the record that counts
## the easiest level played.

var _markers: Dictionary[StringName, Vector3] = {&"gate": Vector3(0, 0, -20)}


func _spawn(from_level: int) -> SpawnDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.creature = &"bubak"
	spawn.marker = &"gate"
	spawn.from_level = from_level
	return spawn


func _encounter() -> EncounterDef:
	var wave: WaveDef = WaveDef.new()
	wave.spawns = [_spawn(0), _spawn(1), _spawn(2), _spawn(3)]
	var def: EncounterDef = EncounterDef.new()
	def.id = &"masked"
	def.waves = [wave]
	return def


func _spawned_on(level: int) -> int:
	var driver: CreatureDriver = CreatureDriver.new(2)
	var director: EncounterDirector = EncounterDirector.new(_markers)
	director.difficulty = level
	director.start(_encounter())
	director.step(0.1, driver.roster, Vector3.UP, driver.query)
	return driver.roster.creatures.size()


func test_four_levels_in_order_with_the_design_numbers() -> void:
	var all: Array[DifficultyDef] = Difficulty.all()
	assert_int(all.size()).is_equal(4)
	for index: int in all.size():
		assert_int(all[index].level).is_equal(index)
	var pilgrim: DifficultyDef = Difficulty.by_level(DifficultyDef.Level.PILGRIM)
	assert_float(pilgrim.damage_taken).is_equal(0.5)
	assert_float(pilgrim.projectile_speed).is_equal(0.85)
	assert_float(pilgrim.limewash_cost).is_equal(0.75)
	assert_int(pilgrim.aim_assist_floor).is_equal(AimAssist.Strength.STANDARD)
	var hollow: DifficultyDef = Difficulty.by_level(DifficultyDef.Level.HOLLOW_NIGHT)
	assert_float(hollow.damage_taken).is_equal(2.0)
	assert_bool(hollow.limewash_floor).is_false()
	assert_bool(hollow.warn_first_play).is_true()
	assert_int(Difficulty.level_of("night_watch")).is_equal(2)
	assert_int(Difficulty.level_of("nonsense")).is_equal(-1)


func test_spawn_masks_give_fewer_creatures_on_pilgrim_and_more_on_the_hard_levels() -> void:
	assert_int(_spawned_on(DifficultyDef.Level.PILGRIM)).is_equal(1)
	assert_int(_spawned_on(DifficultyDef.Level.SHEPHERD)).is_equal(2)
	assert_int(_spawned_on(DifficultyDef.Level.NIGHT_WATCH)).is_equal(3)
	assert_int(_spawned_on(DifficultyDef.Level.HOLLOW_NIGHT)).is_equal(4)


func test_a_session_applies_a_difficulty_everywhere_and_remembers_the_lowest() -> void:
	var session: Session = Session.new(&"c1_l1", 3, _markers)
	assert_int(session.difficulty.level).is_equal(DifficultyDef.Level.SHEPHERD)
	session.apply_difficulty(Difficulty.by_level(DifficultyDef.Level.HOLLOW_NIGHT))
	assert_float(session.roster.damage_factor).is_equal(2.0)
	assert_float(session.projectiles.creature_speed_factor).is_equal(1.2)
	assert_float(session.wards.cost_factor).is_equal(1.5)
	assert_bool(session.player.limewash_floor_refill).is_false()
	assert_int(session.director.difficulty).is_equal(3)
	assert_int(session.run.lowest_difficulty).is_equal(DifficultyDef.Level.SHEPHERD)
	session.reset(4)
	assert_int(session.difficulty.level).is_equal(DifficultyDef.Level.HOLLOW_NIGHT)
	assert_float(session.roster.damage_factor).is_equal(2.0)
	assert_int(session.run.lowest_difficulty).is_equal(DifficultyDef.Level.HOLLOW_NIGHT)


func test_a_checkpoint_keeps_the_difficulty_and_the_lowest_played() -> void:
	var session: Session = Session.new(&"c1_l1", 3, _markers)
	session.apply_difficulty(Difficulty.by_level(DifficultyDef.Level.PILGRIM))
	session.apply_difficulty(Difficulty.by_level(DifficultyDef.Level.NIGHT_WATCH))
	var saved: Dictionary = session.run.checkpoint_data(session.player)
	var restored: Session = Session.new(&"c1_l1", 5, _markers)
	restored.restore(saved, 6)
	assert_int(restored.difficulty.level).is_equal(DifficultyDef.Level.NIGHT_WATCH)
	assert_int(restored.run.lowest_difficulty).is_equal(DifficultyDef.Level.PILGRIM)
	assert_float(restored.roster.damage_factor).is_equal(1.35)


func test_the_record_counts_the_easiest_level_played() -> void:
	var run: RunState = RunState.new(&"c1_l1")
	run.difficulty = DifficultyDef.Level.HOLLOW_NIGHT
	run.lowest_difficulty = DifficultyDef.Level.PILGRIM
	var record: Dictionary = LevelRecord.merged({}, run, 0, 3)
	var best: int = record["best_difficulty"]
	assert_int(best).is_equal(DifficultyDef.Level.PILGRIM)


func test_level_layouts_name_known_difficulties() -> void:
	var data: LevelData = LevelData.load_file("res://content/levels/last_lantern.json")
	var counts: Dictionary[int, int] = {}
	for encounter: EncounterDef in data.encounters().values():
		for wave: WaveDef in encounter.waves:
			for spawn: SpawnDef in wave.spawns:
				counts[spawn.from_level] = counts.get(spawn.from_level, 0) + 1
	assert_int(counts.get(DifficultyDef.Level.SHEPHERD, 0)).is_greater(10)
	assert_int(counts.get(DifficultyDef.Level.NIGHT_WATCH, 0)).is_greater(5)
	assert_int(counts.get(DifficultyDef.Level.HOLLOW_NIGHT, 0)).is_greater(5)
