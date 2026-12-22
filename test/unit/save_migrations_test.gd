extends GdUnitTestSuite


func test_defaults_are_current_version() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_bool(SaveMigrations.can_migrate(data)).is_true()
	assert_dict(data["levels"]).is_empty()
	assert_dict(data["run"]).is_empty()


func test_version_of_handles_json_numbers_and_garbage() -> void:
	assert_int(SaveMigrations.version_of({"version": 1.0})).is_equal(1)
	assert_int(SaveMigrations.version_of({"version": 1})).is_equal(1)
	assert_int(SaveMigrations.version_of({"version": 1.5})).is_equal(0)
	assert_int(SaveMigrations.version_of({"version": "1"})).is_equal(0)
	assert_int(SaveMigrations.version_of({})).is_equal(0)


func test_current_version_is_kept_and_missing_keys_filled() -> void:
	var source: Dictionary = {"version": 1, "levels": {"c1_l1": {"finished": true}}, "x": "kept"}
	var data: Dictionary = SaveMigrations.migrate(source)
	var levels: Dictionary = data["levels"]
	assert_bool(levels.has("c1_l1")).is_true()
	assert_str(str(data["x"])).is_equal("kept")
	assert_bool(data.has("run")).is_true()
	assert_bool(source.has("run")).is_false()


func test_unknown_versions_are_rejected() -> void:
	assert_dict(SaveMigrations.migrate({"version": 99})).is_empty()
	assert_dict(SaveMigrations.migrate({"version": 0})).is_empty()
	assert_dict(SaveMigrations.migrate({"levels": {}})).is_empty()
	assert_bool(SaveMigrations.can_migrate({"version": 99})).is_false()


func test_wrong_value_types_are_kept_for_the_reader_to_check() -> void:
	var data: Dictionary = SaveMigrations.migrate({"version": 1, "levels": "broken"})
	assert_str(str(data["levels"])).is_equal("broken")
	assert_dict(data["run"]).is_empty()
