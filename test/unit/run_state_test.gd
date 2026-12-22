extends GdUnitTestSuite


func test_clock_counts_only_while_running() -> void:
	var run: RunState = RunState.new(&"c1_l1")
	run.step(1.5)
	run.running = false
	run.step(3.0)
	assert_int(run.elapsed_ms()).is_equal(1500)


func test_checkpoint_round_trip_through_json() -> void:
	var run: RunState = RunState.new(&"c1_l1")
	run.checkpoint = &"c1_l1_cp1"
	run.step(73.4)
	run.kills = 9
	run.creatures_met = 11
	run.deaths = 1
	run.add_secret(&"c1_l1_s1")
	run.remember(run.finished_encounters, &"yard")
	run.remember(run.taken_items, &"shotgun")
	run.remember(run.opened_doors, &"lodge")
	run.sketch = true
	var player: PlayerState = PlayerState.new()
	player.health = 60.0
	player.give_weapon(&"shotgun")
	var text: String = JSON.stringify(run.checkpoint_data(player))
	var parsed: Dictionary = JSON.parse_string(text)
	var restored_player: PlayerState = PlayerState.new()
	var restored: RunState = RunState.from_checkpoint(parsed, restored_player)
	assert_str(String(restored.level_id)).is_equal("c1_l1")
	assert_str(String(restored.checkpoint)).is_equal("c1_l1_cp1")
	assert_int(restored.elapsed_ms()).is_equal(73400)
	assert_int(restored.kills).is_equal(9)
	assert_int(restored.creatures_met).is_equal(11)
	assert_int(restored.deaths).is_equal(1)
	assert_array(restored.secrets).contains_exactly([&"c1_l1_s1"])
	assert_array(restored.finished_encounters).contains_exactly([&"yard"])
	assert_array(restored.taken_items).contains_exactly([&"shotgun"])
	assert_array(restored.opened_doors).contains_exactly([&"lodge"])
	assert_bool(restored.sketch).is_true()
	assert_float(restored_player.health).is_equal_approx(60.0, 0.001)


func test_broken_checkpoint_gives_a_clean_run() -> void:
	var player: PlayerState = PlayerState.new()
	var run: RunState = RunState.from_checkpoint({"level_state": 5, "elapsed_ms": "x"}, player)
	assert_int(run.elapsed_ms()).is_equal(0)
	assert_int(run.secrets.size()).is_equal(0)


func test_secrets_count_once() -> void:
	var run: RunState = RunState.new(&"c1_l1")
	assert_bool(run.add_secret(&"a")).is_true()
	assert_bool(run.add_secret(&"a")).is_false()


func test_record_keeps_the_best_of_every_run() -> void:
	var first: RunState = RunState.new(&"c1_l1")
	first.step(500.0)
	first.add_secret(&"s1")
	var record: Dictionary = LevelRecord.merged({}, first, 480000, 3)
	assert_int(record["best_time_ms"]).is_equal(500000)
	assert_bool(record["par_beaten"]).is_false()
	var second: RunState = RunState.new(&"c1_l1")
	second.step(450.0)
	second.add_secret(&"s2")
	second.sketch = true
	assert_bool(LevelRecord.is_new_best(record, second)).is_true()
	record = LevelRecord.merged(record, second, 480000, 3)
	assert_int(record["best_time_ms"]).is_equal(450000)
	assert_bool(record["par_beaten"]).is_true()
	assert_array(record["secrets"]).contains_exactly(["s1", "s2"])
	assert_bool(record["sketch"]).is_true()
	assert_bool(record["all_secrets"]).is_false()
	var slow: RunState = RunState.new(&"c1_l1")
	slow.step(900.0)
	slow.add_secret(&"s3")
	record = LevelRecord.merged(record, slow, 480000, 3)
	assert_int(record["best_time_ms"]).is_equal(450000)
	assert_bool(record["all_secrets"]).is_true()
	assert_bool(record["finished"]).is_true()
