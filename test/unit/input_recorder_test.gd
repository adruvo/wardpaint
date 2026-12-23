extends GdUnitTestSuite
## Input recordings and determinism (docs/architecture.md "Determinism and replays"): the
## same inputs on the same seed give the same state hashes, a changed rule or seed is found
## at the first hash after it, and the committed replays still play back.

const REPLAYS: String = "res://test/fixtures/replays"
const TICKS: int = 600


func _record(seed_value: int, style: int, ticks: int = TICKS) -> InputRecorder:
	var world: ReplayWorld = ReplayWorld.new(seed_value)
	var recorder: InputRecorder = InputRecorder.new(&"replay_yard", seed_value)
	for tick: int in ticks:
		var input: TickInput = ReplayWorld.scripted(tick, style)
		world.step(input)
		recorder.record(input, world.state_hash)
	return recorder


func _replay(recorder: InputRecorder, seed_value: int) -> int:
	var world: ReplayWorld = ReplayWorld.new(seed_value)
	return recorder.replay(world.step, world.state_hash)


func test_the_same_run_twice_gives_the_same_hashes() -> void:
	var first: InputRecorder = _record(7, 0)
	var second: InputRecorder = _record(7, 0)
	assert_int(first.hashes.size()).is_equal(TICKS / InputRecorder.HASH_EVERY)
	assert_array(Array(second.hashes)).is_equal(Array(first.hashes))
	assert_int(_replay(first, 7)).is_equal(-1)


func test_the_scripted_run_actually_plays() -> void:
	var world: ReplayWorld = ReplayWorld.new(7)
	for tick: int in TICKS:
		world.step(ReplayWorld.scripted(tick, 0))
	assert_float(world.position.length()).is_greater(3.0)
	assert_int(world.session.player.ammo[&"nails"]).is_less(80)
	assert_int(world.session.wards.wards.size()).is_greater(0)
	assert_str(String(world.session.weapons.current)).is_not_empty()


func test_a_different_seed_is_caught_at_a_hash() -> void:
	var recorder: InputRecorder = _record(7, 1)
	var bad: int = _replay(recorder, 8)
	assert_int(bad).is_greater(0)
	assert_int(bad % InputRecorder.HASH_EVERY).is_equal(0)


func test_inputs_survive_bytes() -> void:
	var recorder: InputRecorder = _record(9, 2, 130)
	var copy: InputRecorder = InputRecorder.from_bytes(recorder.to_bytes())
	assert_object(copy).is_not_null()
	assert_int(copy.tick_count()).is_equal(130)
	assert_int(copy.seed_value).is_equal(9)
	assert_str(String(copy.level_id)).is_equal("replay_yard")
	assert_array(Array(copy.hashes)).is_equal(Array(recorder.hashes))
	for tick: int in [0, 2, 61, 129]:
		var expected: TickInput = ReplayWorld.scripted(tick, 2)
		var got: TickInput = copy.input_at(tick)
		assert_vector(got.move).is_equal_approx(expected.move, Vector2(0.0001, 0.0001))
		assert_float(got.yaw).is_equal(expected.yaw)
		assert_float(got.pitch).is_equal(expected.pitch)
		for button: StringName in InputRecorder.BUTTONS:
			assert_bool(got.get(button)).override_failure_message(String(button)).is_equal(
				expected.get(button)
			)
		assert_int(got.weapon_slot).is_equal(expected.weapon_slot)
	assert_int(_replay(copy, 9)).is_equal(-1)


func test_broken_bytes_give_null() -> void:
	assert_object(InputRecorder.from_bytes(PackedByteArray([1, 2, 3]))).is_null()
	var bytes: PackedByteArray = _record(3, 0, 70).to_bytes()
	bytes.resize(bytes.size() - 10)
	assert_object(InputRecorder.from_bytes(bytes)).is_null()


func test_hash_names_the_state_not_the_last_float_bit() -> void:
	var world: ReplayWorld = ReplayWorld.new(5)
	var before: int = world.state_hash()
	world.position += Vector3(0.0001, 0.0, 0.0)
	assert_int(world.state_hash()).is_equal(before)
	world.position += Vector3(0.5, 0.0, 0.0)
	assert_int(world.state_hash()).is_not_equal(before)


func test_committed_replays_still_meet_every_hash() -> void:
	var files: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(REPLAYS):
		if file.ends_with(".replay"):
			files.append(file)
	assert_int(files.size()).is_greater_equal(3)
	for file: String in files:
		var recorder: InputRecorder = InputRecorder.from_bytes(
			FileAccess.get_file_as_bytes(REPLAYS.path_join(file))
		)
		assert_object(recorder).override_failure_message(file).is_not_null()
		var bad: int = _replay(recorder, recorder.seed_value)
		(
			assert_int(bad)
			. override_failure_message(
				(
					(
						"%s differs at tick %d: a rule changed. If on purpose, run "
						+ "tools\\record_replays.cmd and commit the new replays"
					)
					% [file, bad]
				)
			)
			. is_equal(-1)
		)
