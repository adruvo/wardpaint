extends GdUnitTestSuite
## Time trial rules, the ascending local board and TrialBoard (docs/gdd.md "Time trial").

const LEVEL: StringName = &"last_lantern"
const BOARD: String = "time_last_lantern"

var _ranks: Array = []
var _rows: Array[LeaderboardEntry] = []


func before_test() -> void:
	_ranks = []
	_rows = []


func _null_backend() -> NullBackend:
	var backend: NullBackend = NullBackend.new()
	backend.initialize()
	return backend


func _trial(backend: PlatformBackend) -> TrialBoard:
	var trial: TrialBoard = TrialBoard.new(backend, LEVEL)
	trial.ranked.connect(func(rank: int, success: bool) -> void: _ranks.append([rank, success]))
	trial.rows_ready.connect(
		func(entries: Array[LeaderboardEntry], _success: bool) -> void: _rows = entries
	)
	return trial


func test_par_is_own_fastest_rounded_plus_thirty_seconds() -> void:
	assert_int(TimeTrialRules.par_ms(379_300)).is_equal(410_000)
	assert_int(TimeTrialRules.par_ms(375_000)).is_equal(410_000)
	assert_int(TimeTrialRules.par_ms(374_999)).is_equal(400_000)
	assert_int(TimeTrialRules.par_ms(0)).is_equal(0)
	assert_int(TimeTrialRules.par_ms(-5)).is_equal(0)


func test_level_par_comes_from_the_fastest_run() -> void:
	var data: LevelData = LevelData.load_file("res://content/levels/last_lantern.json")
	assert_int(data.par_ms()).is_equal(410_000)
	var arena: LevelData = LevelData.load_file("res://content/levels/arena.json")
	assert_int(arena.par_ms()).is_equal(0)


func test_plausibility_rejects_under_a_third_of_par() -> void:
	assert_bool(TimeTrialRules.is_plausible(150_000, 450_000)).is_true()
	assert_bool(TimeTrialRules.is_plausible(149_999, 450_000)).is_false()
	assert_bool(TimeTrialRules.is_plausible(1, 0)).is_true()
	assert_bool(TimeTrialRules.is_plausible(0, 0)).is_false()


func test_beats_par_and_board_name_and_details() -> void:
	assert_bool(TimeTrialRules.beats_par(410_000, 410_000)).is_true()
	assert_bool(TimeTrialRules.beats_par(410_001, 410_000)).is_false()
	assert_bool(TimeTrialRules.beats_par(5, 0)).is_false()
	assert_str(TimeTrialRules.board_of(LEVEL)).is_equal(BOARD)
	assert_array(Array(TimeTrialRules.details(10203, 2))).is_equal([10203, 2])


func test_build_number_from_version() -> void:
	assert_int(GameConfig.build_number("1.2.3")).is_equal(10203)
	assert_int(GameConfig.build_number("0.4")).is_equal(400)
	assert_int(GameConfig.build_number(GameConfig.version())).is_greater(0)


func test_ascending_board_ranks_lower_times_first() -> void:
	var backend: NullBackend = _null_backend()
	backend.define_board(BOARD, true, true)
	backend.add_local_score(BOARD, "a", "A", 300_000)
	backend.add_local_score(BOARD, "b", "B", 200_000)
	backend.add_local_score(BOARD, "c", "C", 250_000)
	backend.fetch_top(BOARD)
	var received: Array = []
	backend.leaderboard_received.connect(
		func(_board: String, entries: Array[LeaderboardEntry], _ok: bool) -> void:
			received.assign(entries.map(func(entry: LeaderboardEntry) -> int: return entry.score))
	)
	backend.fetch_top(BOARD)
	assert_array(received).is_equal([200_000, 250_000, 300_000])
	assert_bool(backend.is_better(BOARD, 1, 2)).is_true()
	assert_bool(backend.is_better("descending", 1, 2)).is_false()


func test_ascending_board_keeps_the_lower_time() -> void:
	var backend: NullBackend = _null_backend()
	backend.define_board(BOARD, true)
	backend.add_local_score(BOARD, "a", "A", 300_000)
	backend.add_local_score(BOARD, "a", "A", 320_000)
	var scores: Array = []
	backend.leaderboard_received.connect(
		func(_board: String, entries: Array[LeaderboardEntry], _ok: bool) -> void:
			scores.assign(entries.map(func(entry: LeaderboardEntry) -> int: return entry.score))
	)
	backend.fetch_top(BOARD)
	assert_array(scores).is_equal([300_000])
	backend.add_local_score(BOARD, "a", "A", 280_000)
	backend.fetch_top(BOARD)
	assert_array(scores).is_equal([280_000])


func test_defining_a_board_resorts_rows_already_there() -> void:
	var backend: NullBackend = _null_backend()
	backend.add_local_score(BOARD, "a", "A", 100)
	backend.add_local_score(BOARD, "b", "B", 50)
	var scores: Array = []
	backend.leaderboard_received.connect(
		func(_board: String, entries: Array[LeaderboardEntry], _ok: bool) -> void:
			scores.assign(entries.map(func(entry: LeaderboardEntry) -> int: return entry.score))
	)
	backend.fetch_top(BOARD)
	assert_array(scores).is_equal([100, 50])
	backend.define_board(BOARD, true)
	backend.fetch_top(BOARD)
	assert_array(scores).is_equal([50, 100])


func test_friends_offline_is_the_own_row_only() -> void:
	var backend: NullBackend = _null_backend()
	var sizes: Array[int] = []
	backend.leaderboard_received.connect(
		func(_board: String, entries: Array[LeaderboardEntry], _ok: bool) -> void:
			sizes.append(entries.size())
	)
	backend.fetch_friends(BOARD)
	backend.add_local_score(BOARD, "rival", "Rival", 10)
	backend.submit_score(BOARD, 20)
	backend.fetch_friends(BOARD)
	assert_array(sizes).is_equal([0, 1])


func test_trial_board_submits_with_details_and_shows_neighbours() -> void:
	var backend: NullBackend = _null_backend()
	for index: int in 6:
		backend.add_local_score(BOARD, "r%d" % index, "Rival %d" % index, 400_000 + index * 1000)
	var trial: TrialBoard = _trial(backend)
	assert_bool(trial.submit(402_500, 410_000, 2)).is_true()
	assert_array(_ranks).is_equal([[4, true]])
	assert_int(_rows.size()).is_equal(5)
	var own: Array[LeaderboardEntry] = _rows.filter(
		func(entry: LeaderboardEntry) -> bool: return entry.is_local_player
	)
	assert_int(own[0].rank).is_equal(4)
	var build: int = GameConfig.build_number(GameConfig.version())
	assert_array(Array(own[0].details)).is_equal([build, 2])


func test_trial_board_refuses_an_implausible_time() -> void:
	var backend: NullBackend = _null_backend()
	var trial: TrialBoard = _trial(backend)
	assert_bool(trial.submit(100_000, 410_000, 1)).is_false()
	assert_array(_ranks).is_empty()
	var sizes: Array[int] = []
	backend.leaderboard_received.connect(
		func(_board: String, entries: Array[LeaderboardEntry], _ok: bool) -> void:
			sizes.append(entries.size())
	)
	backend.fetch_top(BOARD)
	assert_array(sizes).is_equal([0])


func test_trial_board_ignores_other_boards() -> void:
	var backend: NullBackend = _null_backend()
	_trial(backend)
	backend.submit_score("time_arena", 5000)
	assert_array(_ranks).is_empty()


func test_ghost_track_keeps_pitch_and_actions_between_samples() -> void:
	var track: GhostTrack = GhostTrack.new()
	track.record(0.0, Vector3.ZERO, 0.0, 1)
	track.record(0.03, Vector3(0.1, 0, 0), 0.1, 1, 0.2, GhostTrack.FIRED)
	track.record(0.03, Vector3(0.2, 0, 0), 0.2, 1, 0.3, GhostTrack.PAINTED)
	track.record(0.05, Vector3(1, 0, 0), 0.5, 2, 0.4)
	var copy: GhostTrack = GhostTrack.from_bytes(track.to_bytes())
	assert_int(copy.sample_count()).is_equal(3)
	assert_int(copy.actions_at(0.0)).is_equal(0)
	assert_int(copy.actions_at(0.05)).is_equal(GhostTrack.FIRED | GhostTrack.PAINTED)
	assert_int(copy.actions_at(0.1)).is_equal(0)
	assert_float(copy.pitch_at(0.05)).is_equal_approx(0.3, 0.001)
	assert_float(copy.pitch_at(0.1)).is_equal_approx(0.4, 0.001)
	assert_int(copy.slot_at(0.1)).is_equal(2)
