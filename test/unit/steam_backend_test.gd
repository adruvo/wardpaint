extends GdUnitTestSuite

const BOARD: String = "time_c1_l1"

var _steam: FakeSteam
var _submitted: Array = []
var _received_boards: Array[String] = []
var _received_success: Array[bool] = []
var _received_entries: Array[LeaderboardEntry] = []


func before_test() -> void:
	_steam = FakeSteam.new()
	_submitted = []
	_received_boards = []
	_received_success = []
	_received_entries = []


func _backend() -> SteamBackend:
	var backend: SteamBackend = SteamBackend.new(_steam, 480)
	backend.score_submitted.connect(_on_submitted)
	backend.leaderboard_received.connect(_on_received)
	return backend


## Runs Steam callbacks until every queued answer (and its follow-up) is delivered.
func _pump(backend: SteamBackend, rounds: int = 6) -> void:
	for index: int in rounds:
		backend.tick()


func _ready_backend() -> SteamBackend:
	var backend: SteamBackend = _backend()
	backend.initialize()
	_pump(backend)
	return backend


func _on_submitted(board: String, success: bool, rank: int) -> void:
	_submitted.append([board, success, rank])


func _on_received(board: String, entries: Array[LeaderboardEntry], success: bool) -> void:
	_received_boards.append(board)
	_received_success.append(success)
	_received_entries = entries


func test_initialize_succeeds() -> void:
	var backend: SteamBackend = _backend()
	assert_bool(backend.initialize()).is_true()
	_pump(backend)
	assert_str(backend.backend_name()).is_equal("steam")
	assert_str(backend.player_id()).is_equal(str(FakeSteam.STEAM_ID))
	assert_str(backend.player_name()).is_equal("Fake Player")
	assert_int(_steam.leaderboard_details_max).is_equal(SteamBackend.DETAILS_MAX)


func test_init_app_id_is_left_to_steam_when_steam_started_the_game() -> void:
	assert_int(SteamBackend.init_app_id(480, "")).is_equal(480)
	assert_int(SteamBackend.init_app_id(480, "2000000")).is_equal(0)
	assert_int(SteamBackend.init_app_id(480, "junk")).is_equal(480)
	assert_int(SteamBackend.init_app_id(480)).is_between(0, 480)


func test_initialize_fails_when_steam_is_not_running() -> void:
	_steam.init_status = 2
	var backend: SteamBackend = _backend()
	assert_bool(backend.initialize()).is_false()
	assert_bool(SteamBackend.new(null, 480).initialize()).is_false()


func test_calls_before_init_are_safe() -> void:
	var backend: SteamBackend = _backend()
	assert_bool(backend.unlock_achievement("A")).is_false()
	assert_bool(backend.is_achievement_unlocked("A")).is_false()
	assert_bool(backend.set_stat_int("s", 1)).is_false()
	assert_bool(backend.set_stat_float("s", 1.0)).is_false()
	assert_int(backend.get_stat_int("s")).is_equal(0)
	assert_float(backend.get_stat_float("s")).is_equal(0.0)
	assert_bool(backend.store_stats()).is_false()
	assert_str(backend.player_name()).is_equal("")
	backend.tick()
	backend.shutdown()
	backend.submit_score(BOARD, 5)
	backend.fetch_top(BOARD)
	assert_bool(backend.clear_achievement("A")).is_false()
	assert_bool(backend.open_store_page()).is_false()
	assert_bool(backend.set_rich_presence("status", "x")).is_false()
	backend.clear_rich_presence()
	assert_array(_submitted).is_equal([[BOARD, false, 0]])
	assert_array(_received_success).is_equal([false])
	assert_int(_steam.callbacks_run).is_equal(0)


func test_achievements_and_stats() -> void:
	var backend: SteamBackend = _ready_backend()
	assert_bool(backend.unlock_achievement("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("OTHER")).is_false()
	backend.set_stat_int("runs", 3)
	assert_int(backend.add_stat_int("runs", 2)).is_equal(5)
	backend.set_stat_float("time", 0.5)
	assert_float(backend.get_stat_float("time")).is_equal(0.5)
	assert_bool(backend.store_stats()).is_true()
	assert_bool(backend.clear_achievement("ACH")).is_true()
	assert_bool(backend.is_achievement_unlocked("ACH")).is_false()
	backend.shutdown()
	backend.shutdown()
	assert_int(_steam.calls.count("storeStats")).is_equal(2)
	assert_bool(_steam.shut_down).is_true()
	assert_int(_steam.calls.count("steamShutdown")).is_equal(1)


func test_tick_runs_callbacks() -> void:
	var backend: SteamBackend = _ready_backend()
	var before: int = _steam.callbacks_run
	backend.tick()
	backend.tick()
	assert_int(_steam.callbacks_run).is_equal(before + 2)


func test_submit_score_finds_board_once() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score(BOARD, 120, PackedInt32Array([1]))
	backend.submit_score(BOARD, 150)
	_pump(backend)
	assert_array(_submitted).is_equal([[BOARD, true, 1], [BOARD, true, 1]])
	assert_int(_steam.calls.count("findLeaderboard:" + BOARD)).is_equal(1)
	assert_bool(_steam.calls.has("upload:150:true")).is_true()


func test_unknown_board_fails_cleanly_and_queue_continues() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score("missing", 5)
	backend.fetch_top("missing")
	backend.submit_score(BOARD, 9)
	_pump(backend)
	assert_array(_submitted).is_equal([["missing", false, 0], [BOARD, true, 1]])
	assert_array(_received_success).is_equal([false])


func test_fetch_top_and_around_player() -> void:
	_steam.rows = [
		{"score": 300, "steam_id": 42, "global_rank": 1, "details": PackedInt32Array([9])},
		{"score": 200, "steam_id": FakeSteam.STEAM_ID, "global_rank": 2},
	]
	var backend: SteamBackend = _ready_backend()
	backend.fetch_top(BOARD, 10)
	backend.fetch_around_player(BOARD, 3, 4)
	_pump(backend)
	assert_bool(_steam.calls.has("download:1:10:0")).is_true()
	assert_bool(_steam.calls.has("download:-3:4:1")).is_true()
	assert_array(_received_success).is_equal([true, true])
	assert_int(_received_entries.size()).is_equal(2)
	assert_str(_received_entries[0].player_name).is_equal("Rival 42")
	assert_int(_received_entries[0].score).is_equal(300)
	assert_array(Array(_received_entries[0].details)).is_equal([9])
	assert_bool(_received_entries[0].is_local_player).is_false()
	assert_bool(_received_entries[1].is_local_player).is_true()
	assert_int(_received_entries[1].rank).is_equal(2)


func test_keep_best_false_is_passed_on() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score(BOARD, 7, PackedInt32Array(), false)
	_pump(backend)
	assert_bool(_steam.calls.has("upload:7:false")).is_true()


func test_store_page_uses_overlay_or_browser() -> void:
	var opened: Array[String] = []
	var backend: SteamBackend = _ready_backend()
	backend.open_url = func(url: String) -> void: opened.append(url)
	assert_bool(backend.open_store_page()).is_true()
	assert_array(opened).is_equal(["https://store.steampowered.com/app/480"])
	_steam.overlay_enabled = true
	assert_bool(backend.open_store_page(1234)).is_true()
	assert_bool(_steam.calls.has("overlayStore:1234:0")).is_true()
	assert_int(opened.size()).is_equal(1)


func test_rich_presence() -> void:
	var backend: SteamBackend = _ready_backend()
	assert_bool(backend.set_rich_presence("status", "In a run")).is_true()
	assert_str(_steam.rich_presence["status"]).is_equal("In a run")
	backend.clear_rich_presence()
	assert_dict(_steam.rich_presence).is_empty()


func test_declared_board_is_found_or_created_with_its_order() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.define_board("time_new", true, true)
	backend.submit_score("time_new", 300_000)
	_pump(backend)
	assert_bool(_steam.calls.has("findOrCreate:time_new:1:3")).is_true()
	assert_int(_steam.calls.count("findLeaderboard:time_new")).is_equal(0)
	assert_array(_submitted).is_equal([["time_new", true, 1]])
	assert_array(Array(backend.misordered_boards())).is_empty()


func test_board_with_the_wrong_order_is_reported() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.define_board(BOARD, false)
	backend.submit_score(BOARD, 5)
	_pump(backend)
	assert_bool(_steam.calls.has("findOrCreate:%s:2:1" % BOARD)).is_true()
	assert_array(Array(backend.misordered_boards())).is_equal([BOARD])


func test_order_is_checked_at_once_for_a_known_board() -> void:
	var backend: SteamBackend = _ready_backend()
	backend.submit_score(BOARD, 5)
	_pump(backend)
	backend.define_board(BOARD, true, true)
	assert_array(Array(backend.misordered_boards())).is_empty()
	backend.define_board(BOARD, false)
	assert_array(Array(backend.misordered_boards())).is_equal([BOARD])


func test_fetch_friends_asks_for_the_friends_board() -> void:
	_steam.rows = [{"score": 200, "steam_id": FakeSteam.STEAM_ID, "global_rank": 7}]
	var backend: SteamBackend = _ready_backend()
	backend.fetch_friends(BOARD)
	_pump(backend)
	(
		assert_bool(
			_steam.calls.has(
				"download:1:%d:%d" % [SteamBackend.FRIENDS_MAX, SteamBackend.REQUEST_FRIENDS]
			)
		)
		. is_true()
	)
	assert_array(_received_success).is_equal([true])
	assert_int(_received_entries[0].rank).is_equal(7)


func test_online_and_unlock_popups() -> void:
	var backend: SteamBackend = _backend()
	assert_bool(backend.is_online()).is_false()
	backend.initialize()
	assert_bool(backend.is_online()).is_true()
	assert_bool(backend.notifies_unlocks()).is_true()
	var offline: NullBackend = NullBackend.new()
	assert_bool(offline.is_online()).is_false()
	assert_bool(offline.notifies_unlocks()).is_false()
