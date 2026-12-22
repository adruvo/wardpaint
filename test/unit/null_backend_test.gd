extends GdUnitTestSuite

const BOARD: String = "time_c1_l1"

var _path: String
var _submitted: Array = []
var _received: Array[LeaderboardEntry] = []


func before_test() -> void:
	_path = create_temp_dir("null_backend").path_join("platform.json")
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	_submitted = []
	_received = []


func _backend(path: String = "") -> NullBackend:
	var backend: NullBackend = NullBackend.new(path)
	backend.initialize()
	backend.score_submitted.connect(_on_submitted)
	backend.leaderboard_received.connect(_on_received)
	return backend


func _on_submitted(board: String, success: bool, rank: int) -> void:
	_submitted.append([board, success, rank])


func _on_received(_board: String, entries: Array[LeaderboardEntry], _success: bool) -> void:
	_received = entries


func test_base_interface_is_inert() -> void:
	var base: PlatformBackend = PlatformBackend.new()
	assert_bool(base.initialize()).is_false()
	assert_str(base.backend_name()).is_equal("base")
	assert_bool(base.unlock_achievement("A")).is_false()
	assert_bool(base.is_achievement_unlocked("A")).is_false()
	assert_int(base.add_stat_int("s", 3)).is_equal(3)
	assert_float(base.get_stat_float("s")).is_equal(0.0)
	assert_bool(base.set_stat_float("s", 1.0)).is_false()
	assert_bool(base.store_stats()).is_false()
	assert_str(base.player_id() + base.player_name()).is_equal("")
	base.tick()
	base.submit_score(BOARD, 1)
	base.fetch_top(BOARD)
	base.fetch_around_player(BOARD)
	base.shutdown()


func test_identity() -> void:
	var backend: NullBackend = _backend()
	assert_str(backend.backend_name()).is_equal("null")
	assert_str(backend.player_id()).is_equal(NullBackend.LOCAL_PLAYER_ID)
	assert_str(backend.player_name()).is_equal("Player")


func test_achievements() -> void:
	var backend: NullBackend = _backend()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_false()
	assert_bool(backend.unlock_achievement("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_true()


func test_stats() -> void:
	var backend: NullBackend = _backend()
	assert_int(backend.get_stat_int("runs")).is_equal(0)
	backend.set_stat_int("runs", 4)
	assert_int(backend.add_stat_int("runs", 2)).is_equal(6)
	backend.set_stat_float("time", 1.5)
	assert_float(backend.get_stat_float("time")).is_equal(1.5)
	assert_bool(backend.store_stats()).is_true()


func test_submit_score_reports_rank() -> void:
	var backend: NullBackend = _backend()
	backend.add_local_score(BOARD, "r1", "Rival", 50)
	backend.submit_score(BOARD, 30, PackedInt32Array([7]))
	assert_array(_submitted).is_equal([[BOARD, true, 2]])
	backend.submit_score(BOARD, 80)
	var second: Array = _submitted[1]
	assert_array(second).is_equal([BOARD, true, 1])


func test_keep_best_and_overwrite() -> void:
	var backend: NullBackend = _backend()
	backend.submit_score(BOARD, 40)
	backend.submit_score(BOARD, 10)
	backend.fetch_top(BOARD)
	assert_int(_received[0].score).is_equal(40)
	backend.submit_score(BOARD, 10, PackedInt32Array(), false)
	backend.fetch_top(BOARD)
	assert_int(_received[0].score).is_equal(10)
	assert_int(_received.size()).is_equal(1)


func test_fetch_top_is_sorted_and_limited() -> void:
	var backend: NullBackend = _backend()
	for index: int in 15:
		backend.add_local_score(BOARD, "r%d" % index, "Rival %d" % index, index * 10)
	backend.fetch_top(BOARD, 5)
	assert_int(_received.size()).is_equal(5)
	assert_int(_received[0].score).is_equal(140)
	assert_int(_received[0].rank).is_equal(1)
	assert_int(_received[4].rank).is_equal(5)
	assert_bool(_received[0].is_local_player).is_false()
	assert_str(_received[0].player_name).is_equal("Rival 14")


func test_fetch_around_player() -> void:
	var backend: NullBackend = _backend()
	for index: int in 20:
		backend.add_local_score(BOARD, "r%d" % index, "Rival", (index + 1) * 10)
	backend.submit_score(BOARD, 105, PackedInt32Array([3, 4]))
	backend.fetch_around_player(BOARD, 2, 2)
	assert_int(_received.size()).is_equal(5)
	assert_int(_received[2].score).is_equal(105)
	assert_bool(_received[2].is_local_player).is_true()
	assert_array(Array(_received[2].details)).is_equal([3, 4])
	assert_int(_received[0].rank).is_equal(_received[2].rank - 2)


func test_fetch_around_player_without_score_gives_top() -> void:
	var backend: NullBackend = _backend()
	backend.add_local_score(BOARD, "r1", "Rival", 5)
	backend.fetch_around_player(BOARD, 2, 2)
	assert_int(_received.size()).is_equal(1)
	backend.fetch_top("unknown_board")
	assert_int(_received.size()).is_equal(0)


func test_board_size_is_capped() -> void:
	var backend: NullBackend = _backend()
	for index: int in NullBackend.MAX_ROWS_PER_BOARD + 20:
		backend.add_local_score(BOARD, "r%d" % index, "Rival", index)
	backend.fetch_top(BOARD, 1000)
	assert_int(_received.size()).is_equal(NullBackend.MAX_ROWS_PER_BOARD)


func test_everything_persists_to_json() -> void:
	var backend: NullBackend = _backend(_path)
	backend.local_player_name = "Ada"
	backend.unlock_achievement("ACH")
	backend.set_stat_int("runs", 9)
	backend.set_stat_float("time", 2.5)
	backend.add_local_score(BOARD, "r1", "Rival", 50)
	backend.submit_score(BOARD, 70, PackedInt32Array([1, 2]))
	backend.shutdown()

	var again: NullBackend = _backend(_path)
	assert_str(again.player_name()).is_equal("Ada")
	assert_bool(again.is_achievement_unlocked("ACH")).is_true()
	assert_int(again.get_stat_int("runs")).is_equal(9)
	assert_float(again.get_stat_float("time")).is_equal(2.5)
	again.fetch_top(BOARD)
	assert_int(_received.size()).is_equal(2)
	assert_int(_received[0].score).is_equal(70)
	assert_bool(_received[0].is_local_player).is_true()
	assert_array(Array(_received[0].details)).is_equal([1, 2])


func test_broken_storage_file_is_ignored() -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("][ not json")
	file.close()
	var backend: NullBackend = _backend(_path)
	assert_int(backend.get_stat_int("runs")).is_equal(0)
	file = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string('{"boards": {"time_c1_l1": "wrong"}, "stats": 5}')
	file.close()
	var second: NullBackend = _backend(_path)
	second.fetch_top(BOARD)
	assert_int(_received.size()).is_equal(0)


func test_store_page_and_rich_presence_are_local() -> void:
	var backend: NullBackend = _backend()
	assert_bool(backend.open_store_page()).is_false()
	assert_bool(backend.set_rich_presence("status", "Menu")).is_true()
	assert_str(backend.rich_presence()["status"]).is_equal("Menu")
	backend.clear_rich_presence()
	assert_dict(backend.rich_presence()).is_empty()
	var base: PlatformBackend = PlatformBackend.new()
	assert_bool(base.open_store_page()).is_false()
	assert_bool(base.set_rich_presence("a", "b")).is_false()
	base.clear_rich_presence()
