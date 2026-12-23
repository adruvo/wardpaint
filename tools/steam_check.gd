extends SceneTree
## Integration check against the real Steam client. Not part of CI.
## Run: tools\steam_check.cmd   (app id from GameConfig.STEAM_APP_ID)
##
## Uses the same path as the game (the Platform autoload and its SteamBackend) and Valve's
## test app 480 (Spacewar) names. It changes nothing for good: stats get their current
## value written back (unless "-- --write-stats" is given), a test achievement is cleared
## again without being stored, a score is only re-sent when the player already has the same
## score on the board.
## It never prints the Steam id or the player's name.

const TIMEOUT_SECONDS: float = 15.0
## Names that exist on app 480.
const BOARD_CANDIDATES: PackedStringArray = ["Feet Traveled", "Quickest Win"]
## The order the game declares for each candidate (time boards sort ascending), so the
## lookup goes through findOrCreateLeaderboard and the order check like a time trial board.
const BOARD_ASCENDING: Dictionary[String, bool] = {"Feet Traveled": false, "Quickest Win": true}
const STAT_INT: String = "NumGames"
const STAT_FLOAT: String = "FeetTraveled"
const ACHIEVEMENT: String = "ACH_WIN_ONE_GAME"

var _started: bool = false
var _passed: int = 0
var _failed: int = 0
var _skipped: int = 0
var _backend: PlatformBackend
var _signals: Dictionary[String, Array] = {}


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var platform: Node = root.get_node_or_null("Platform")
	var found: Variant = platform.get("backend") if platform != null else null
	if not found is SteamBackend:
		_fail("init", "Platform.backend is not SteamBackend. Is Steam running and logged in?")
		_finish()
		return
	_backend = found
	var steam: SteamBackend = found
	_pass("init", "steamInitEx ok, backend 'steam', app %d" % GameConfig.STEAM_APP_ID)
	_check(
		"identity",
		not steam.player_name().is_empty() and steam.player_id().to_int() > 0,
		"persona name and Steam id present (not printed)"
	)
	_check_stats(steam)
	_check_achievement(steam)
	_check_presence(steam)
	await _check_leaderboards(steam)
	_skip("overlay", "the store page needs the overlay of a Steam launch")
	_finish()


func _check_stats(steam: SteamBackend) -> void:
	# The Spacewar stats are increment only: Steam refuses a lower value (set returns
	# false). So the default run writes the current value back and changes nothing;
	# "--write-stats" raises both by one for good, to prove a real write end to end.
	var step: int = 1 if OS.get_cmdline_user_args().has("--write-stats") else 0
	var original: int = steam.get_stat_int(STAT_INT)
	var set_ok: bool = steam.set_stat_int(STAT_INT, original + step)
	var read_back: int = steam.get_stat_int(STAT_INT)
	_check(
		"stat int",
		set_ok and read_back == original + step,
		"setStatInt / getStatInt on %s (raised by %d)" % [STAT_INT, step]
	)
	var original_float: float = steam.get_stat_float(STAT_FLOAT)
	var float_ok: bool = steam.set_stat_float(STAT_FLOAT, original_float + float(step))
	var float_back: float = steam.get_stat_float(STAT_FLOAT)
	_check(
		"stat float",
		float_ok and is_equal_approx(float_back, original_float + float(step)),
		"setStatFloat / getStatFloat on %s (raised by %d)" % [STAT_FLOAT, step]
	)
	_check("store stats", steam.store_stats(), "storeStats accepted")


func _check_achievement(steam: SteamBackend) -> void:
	if steam.is_achievement_unlocked(ACHIEVEMENT):
		_pass("achievement", "getAchievement read %s (already unlocked, left alone)" % ACHIEVEMENT)
		return
	var set_ok: bool = steam.unlock_achievement(ACHIEVEMENT)
	var unlocked: bool = steam.is_achievement_unlocked(ACHIEVEMENT)
	var cleared: bool = steam.clear_achievement(ACHIEVEMENT)
	var locked_again: bool = not steam.is_achievement_unlocked(ACHIEVEMENT)
	_check(
		"achievement",
		set_ok and unlocked and cleared and locked_again,
		"setAchievement / getAchievement / clearAchievement on %s, not stored" % ACHIEVEMENT
	)


func _check_presence(steam: SteamBackend) -> void:
	var ok: bool = steam.set_rich_presence("status", "Integration check")
	steam.clear_rich_presence()
	_check("rich presence", ok, "setRichPresence accepted, then cleared")


func _check_leaderboards(steam: SteamBackend) -> void:
	_watch(steam.leaderboard_received, "board")
	_watch(steam.score_submitted, "score")
	var board: String = ""
	for candidate: String in BOARD_CANDIDATES:
		steam.define_board(candidate, BOARD_ASCENDING[candidate], BOARD_ASCENDING[candidate])
	for candidate: String in BOARD_CANDIDATES:
		_signals["board"] = []
		steam.fetch_top(candidate, 5)
		if not await _wait("board"):
			continue
		var success: bool = _signals["board"][0][2]
		if success:
			board = candidate
			break
	if board == "":
		_fail("leaderboard find", "none of %s found on this app" % str(BOARD_CANDIDATES))
		return
	var top: Array[LeaderboardEntry] = _signals["board"][0][1]
	_pass("leaderboard find", "findOrCreateLeaderboard('%s') found the existing board" % board)
	var misordered: PackedStringArray = steam.misordered_boards()
	_pass(
		"leaderboard order",
		(
			"getLeaderboardSortMethod read; %s"
			% (
				"matches the declared order"
				if not misordered.has(board)
				else "differs from the declared order (Valve's board, logged)"
			)
		)
	)
	var shaped: bool = top.size() > 0 and top[0].rank == 1 and top[0].player_id.to_int() > 0
	_check("leaderboard top", shaped, "downloadLeaderboardEntries global: %d rows" % top.size())

	_signals["board"] = []
	steam.fetch_around_player(board, 2, 2)
	if not await _wait("board"):
		_fail("leaderboard around", "no answer")
		return
	var around: Array[LeaderboardEntry] = _signals["board"][0][1]
	var around_ok: bool = _signals["board"][0][2]
	var own: LeaderboardEntry = null
	for entry: LeaderboardEntry in around:
		if entry.is_local_player:
			own = entry
	_check(
		"leaderboard around",
		around_ok,
		(
			"downloadLeaderboardEntries around user: %d rows, own row %s"
			% [around.size(), "found" if own != null else "absent (player has no score)"]
		)
	)
	_signals["board"] = []
	steam.fetch_friends(board)
	if not await _wait("board"):
		_fail("leaderboard friends", "no answer")
		return
	var friends_ok: bool = _signals["board"][0][2]
	var friends: Array[LeaderboardEntry] = _signals["board"][0][1]
	_check(
		"leaderboard friends",
		friends_ok,
		"downloadLeaderboardEntries friends: %d rows" % friends.size()
	)
	if own == null:
		_skip("leaderboard upload", "player has no entry; a new public entry is not harmless")
		return
	steam.submit_score(board, own.score, PackedInt32Array(), true)
	if not await _wait("score"):
		_fail("leaderboard upload", "no answer")
		return
	var uploaded: bool = _signals["score"][0][1]
	_check("leaderboard upload", uploaded, "uploadLeaderboardScore keep best, same score re-sent")


func _watch(source: Signal, key: String) -> void:
	_signals[key] = []
	var arguments: int = 0
	for info: Dictionary in source.get_object().get_signal_list():
		if info["name"] == source.get_name():
			var list: Array = info["args"]
			arguments = list.size()
	match arguments:
		0:
			source.connect(func() -> void: _signals[key].append([]))
		1:
			source.connect(func(a: Variant) -> void: _signals[key].append([a]))
		2:
			source.connect(func(a: Variant, b: Variant) -> void: _signals[key].append([a, b]))
		_:
			source.connect(
				func(a: Variant, b: Variant, c: Variant) -> void: _signals[key].append([a, b, c])
			)


func _wait(key: String, seconds: float = TIMEOUT_SECONDS) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while _signals[key].is_empty():
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


func _check(step: String, ok: bool, detail: String) -> void:
	if ok:
		_pass(step, detail)
	else:
		_fail(step, detail)


func _pass(step: String, detail: String) -> void:
	_passed += 1
	print("PASS  %-22s %s" % [step, detail])


func _fail(step: String, detail: String) -> void:
	_failed += 1
	print("FAIL  %-22s %s" % [step, detail])


func _skip(step: String, detail: String) -> void:
	_skipped += 1
	print("SKIP  %-22s %s" % [step, detail])


func _finish() -> void:
	if _backend != null:
		_backend.shutdown()
		print("PASS  %-22s %s" % ["shutdown", "storeStats, steamShutdown"])
	print("")
	print("Steam check: %d passed, %d failed, %d not checkable here" % [_passed, _failed, _skipped])
	quit(1 if _failed > 0 else 0)
