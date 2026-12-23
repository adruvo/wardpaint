extends GdUnitTestSuite
## The playtest session log (docs/playtest.md): only on request, one JSON line per event.

const FOLDER: String = "user://test_playtest_log"


func after_test() -> void:
	var global: String = ProjectSettings.globalize_path(FOLDER)
	for file: String in DirAccess.get_files_at(global):
		DirAccess.remove_absolute(global.path_join(file))
	DirAccess.remove_absolute(global)


func test_playtest_log_only_on_request() -> void:
	assert_bool(PlaytestLog.requested(PackedStringArray(["--playtest"]))).is_true()
	assert_bool(PlaytestLog.requested(PackedStringArray(["--bot=1"]))).is_false()
	assert_bool(PlaytestLog.requested(PackedStringArray([]))).is_false()


func test_playtest_log_line_is_json_with_time_and_fields() -> void:
	var text: String = PlaytestLog.line("death", 12.345, {"level": "last_lantern"})
	var parsed: Variant = JSON.parse_string(text)
	assert_bool(parsed is Dictionary).is_true()
	var entry: Dictionary = parsed
	assert_str(str(entry["event"])).is_equal("death")
	assert_float(float(str(entry["t"]))).is_equal_approx(12.3, 0.001)
	assert_str(str(entry["level"])).is_equal("last_lantern")


func test_playtest_log_writes_session_start_and_events() -> void:
	var log: PlaytestLog = PlaytestLog.new()
	assert_bool(log.open_in(FOLDER, "test")).is_true()
	log.write("level_start", {"level": "last_lantern"})
	log.free()
	var lines: PackedStringArray = (
		FileAccess.get_file_as_string(FOLDER + "/session_test.jsonl").strip_edges().split("\n")
	)
	assert_int(lines.size()).is_equal(3)
	assert_str(lines[0]).contains('"session_start"')
	assert_str(lines[1]).contains('"level_start"')
	assert_str(lines[2]).contains('"session_end"')
