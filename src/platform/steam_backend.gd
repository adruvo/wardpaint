class_name SteamBackend
extends PlatformBackend
## Adapter for the GodotSteam GDExtension 4.24 (https://godotsteam.com, Steamworks SDK 1.65).
##
## The Steam singleton is passed in as a plain Object and only reached through call(), so
## this file compiles and is unit tested without the extension (test/fixtures/fake_steam.gd
## mirrors the real method and signal signatures). tools\steam_check.cmd runs it against the
## real Steam client; docs/steam-integration.md lists what that run verified.
## Uses only services Steam hosts: achievements, stats, leaderboards (time trials), rich
## presence and the store page. Cloud saves are Steam Auto-Cloud (configured in Steamworks,
## no code). Single player: no lobbies, no networking, no item store.

const RESULT_OK: int = 1
## Steam.SteamAPIInitResult.STEAM_API_INIT_RESULT_OK
const INIT_OK: int = 0
## Steam.LeaderboardDataRequest
const REQUEST_GLOBAL: int = 0
const REQUEST_AROUND_USER: int = 1
const REQUEST_FRIENDS: int = 2
## Steam.LeaderboardSortMethod and Steam.LeaderboardDisplayType
const SORT_ASCENDING: int = 1
const SORT_DESCENDING: int = 2
const DISPLAY_NUMERIC: int = 1
const DISPLAY_TIME_MILLISECONDS: int = 3
## Most rows a friends request asks for (Steam ignores the range for friends).
const FRIENDS_MAX: int = 100
## The Steamworks limit for details per leaderboard entry.
const DETAILS_MAX: int = 64
const STORE_URL: String = "https://store.steampowered.com/app/%d"
## Steam sets this for a game it starts. Then the app id comes from Steam (full game, demo).
const APP_ID_ENVIRONMENT: String = "SteamAppId"

## Opens a web address when the overlay is not there. Tests replace it.
var open_url: Callable = OS.shell_open

var _steam: Object
var _app_id: int
var _ready: bool = false
var _steam_id: int = 0
var _board_handles: Dictionary[String, int] = {}
## Sort method and display type of each declared board.
var _board_orders: Dictionary[String, PackedInt32Array] = {}
var _misordered: PackedStringArray = PackedStringArray()
var _board_ops: Array[Dictionary] = []
var _board_busy: bool = false


func _init(steam_singleton: Object, app_id: int) -> void:
	_steam = steam_singleton
	_app_id = app_id


func backend_name() -> String:
	return "steam"


func initialize() -> bool:
	if _steam == null:
		return false
	# steamInitEx(app_id, embed_callbacks). With an app id GodotSteam sets the SteamAppId
	# environment itself, so development runs need no steam_appid.txt. 0 keeps the id Steam
	# gave the process. Callbacks are not embedded: tick() pumps them.
	var response: Variant = _steam.call("steamInitEx", init_app_id(_app_id), false)
	if not response is Dictionary:
		return false
	var result: Dictionary = response
	var status: int = result.get("status", -1)
	if status != INIT_OK:
		print("Steam not used: %s" % str(result.get("verbal", "unknown")))
		return false
	_steam_id = _steam.call("getSteamID")
	_connect("leaderboard_find_result", _on_board_found)
	_connect("leaderboard_score_uploaded", _on_score_uploaded)
	_connect("leaderboard_scores_downloaded", _on_scores_downloaded)
	_steam.set("leaderboard_details_max", DETAILS_MAX)
	_ready = true
	return true


## The id to give steamInitEx: 0 when Steam started the process and already set the id.
static func init_app_id(app_id: int, environment_value: String = "?") -> int:
	var value: String = environment_value
	if value == "?":
		value = OS.get_environment(APP_ID_ENVIRONMENT)
	return 0 if value.is_valid_int() and value.to_int() > 0 else app_id


func shutdown() -> void:
	if not _ready:
		return
	_ready = false
	_steam.call("storeStats")
	_steam.call("steamShutdown")


func tick() -> void:
	if _ready:
		_steam.call("run_callbacks")


func is_online() -> bool:
	return _ready


func player_id() -> String:
	return str(_steam_id)


func player_name() -> String:
	if not _ready:
		return ""
	return str(_steam.call("getPersonaName"))


# Achievements and stats. Since Steamworks SDK 1.61 the client loads the player's stats
# before the game starts; there is no requestCurrentStats any more.


func unlock_achievement(id: String) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setAchievement", id)
	return ok


func is_achievement_unlocked(id: String) -> bool:
	if not _ready:
		return false
	var response: Variant = _steam.call("getAchievement", id)
	if response is Dictionary:
		var result: Dictionary = response
		var achieved: bool = result.get("achieved", false)
		return achieved
	return false


## The Steam overlay shows its own notice for an unlocked achievement.
func notifies_unlocks() -> bool:
	return true


## For development and tools only: takes an achievement back.
func clear_achievement(id: String) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("clearAchievement", id)
	return ok


func set_stat_int(id: String, value: int) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setStatInt", id, value)
	return ok


func get_stat_int(id: String) -> int:
	if not _ready:
		return 0
	var value: int = _steam.call("getStatInt", id)
	return value


func set_stat_float(id: String, value: float) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setStatFloat", id, value)
	return ok


func get_stat_float(id: String) -> float:
	if not _ready:
		return 0.0
	var value: float = _steam.call("getStatFloat", id)
	return value


func store_stats() -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("storeStats")
	return ok


## A declared board is found or created with its order. Steamworks may hold the board with
## the other order (made by hand): that is logged and listed in misordered_boards().
func define_board(board: String, ascending: bool, shows_time: bool = false) -> void:
	var sort: int = SORT_ASCENDING if ascending else SORT_DESCENDING
	var display: int = DISPLAY_TIME_MILLISECONDS if shows_time else DISPLAY_NUMERIC
	_board_orders[board] = PackedInt32Array([sort, display])
	if _ready and _board_handles.has(board):
		_check_order(board, _board_handles[board])


## Boards whose order in Steamworks is not the declared one.
func misordered_boards() -> PackedStringArray:
	return _misordered.duplicate()


func submit_score(
	board: String,
	score: int,
	details: PackedInt32Array = PackedInt32Array(),
	keep_best: bool = true
) -> void:
	_queue_board_op(
		{"kind": "submit", "board": board, "score": score, "details": details, "keep": keep_best}
	)


func fetch_top(board: String, count: int = 10) -> void:
	_queue_board_op({"kind": "top", "board": board, "count": count})


func fetch_around_player(board: String, before: int = 4, after: int = 4) -> void:
	_queue_board_op({"kind": "around", "board": board, "before": before, "after": after})


func fetch_friends(board: String) -> void:
	_queue_board_op({"kind": "friends", "board": board})


func open_store_page(app_id: int = 0) -> bool:
	if not _ready:
		return false
	var target: int = app_id if app_id > 0 else _app_id
	var overlay: bool = _steam.call("isOverlayEnabled")
	if overlay:
		# Second argument: Steam.OverlayToStoreFlag.OVERLAY_TO_STORE_FLAG_NONE
		_steam.call("activateGameOverlayToStore", target, 0)
		return true
	# No overlay (started outside Steam, or the player turned it off): use the browser.
	open_url.call(STORE_URL % target)
	return true


func set_rich_presence(key: String, value: String) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setRichPresence", key, value)
	return ok


func clear_rich_presence() -> void:
	if _ready:
		_steam.call("clearRichPresence")


func _connect(signal_name: String, target: Callable) -> void:
	if _steam.has_signal(signal_name) and not _steam.is_connected(signal_name, target):
		_steam.connect(signal_name, target)


# Leaderboards: Steam answers without telling which request it was, so requests run one at
# a time through a queue.


func _queue_board_op(op: Dictionary) -> void:
	if not _ready:
		_fail_board_op(op)
		return
	_board_ops.append(op)
	_pump_board_ops()


func _pump_board_ops() -> void:
	if _board_busy or _board_ops.is_empty():
		return
	_board_busy = true
	var op: Dictionary = _board_ops[0]
	var board: String = op["board"]
	if _board_handles.has(board):
		_run_board_op(op)
	elif _board_orders.has(board):
		var order: PackedInt32Array = _board_orders[board]
		_steam.call("findOrCreateLeaderboard", board, order[0], order[1])
	else:
		_steam.call("findLeaderboard", board)


func _run_board_op(op: Dictionary) -> void:
	var board: String = op["board"]
	var handle: int = _board_handles[board]
	var kind: String = op["kind"]
	match kind:
		"submit":
			_steam.call("uploadLeaderboardScore", op["score"], op["keep"], op["details"], handle)
		"top":
			var count: int = op["count"]
			_steam.call("downloadLeaderboardEntries", 1, maxi(count, 1), REQUEST_GLOBAL, handle)
		"around":
			var before: int = op["before"]
			var after: int = op["after"]
			_steam.call("downloadLeaderboardEntries", -before, after, REQUEST_AROUND_USER, handle)
		"friends":
			_steam.call("downloadLeaderboardEntries", 1, FRIENDS_MAX, REQUEST_FRIENDS, handle)


func _finish_board_op() -> void:
	if not _board_ops.is_empty():
		_board_ops.pop_front()
	_board_busy = false
	_pump_board_ops()


func _fail_board_op(op: Dictionary) -> void:
	var board: String = op["board"]
	var kind: String = op["kind"]
	if kind == "submit":
		score_submitted.emit(board, false, 0)
	else:
		leaderboard_received.emit(board, [] as Array[LeaderboardEntry], false)


func _on_board_found(handle: int, found: int) -> void:
	if _board_ops.is_empty():
		_board_busy = false
		return
	var op: Dictionary = _board_ops[0]
	if found == 0 or handle == 0:
		_fail_board_op(op)
		_finish_board_op()
		return
	var board: String = op["board"]
	_board_handles[board] = handle
	if _board_orders.has(board):
		_check_order(board, handle)
	_run_board_op(op)


func _check_order(board: String, handle: int) -> void:
	var expected: int = _board_orders[board][0]
	var actual: int = _steam.call("getLeaderboardSortMethod", handle)
	if actual == expected:
		return
	if not _misordered.has(board):
		_misordered.append(board)
	push_error(
		(
			"Leaderboard %s sorts %s in Steamworks, the game expects %s"
			% [board, _order_name(actual), _order_name(expected)]
		)
	)


static func _order_name(sort: int) -> String:
	match sort:
		SORT_ASCENDING:
			return "ascending"
		SORT_DESCENDING:
			return "descending"
	return "unsorted"


func _on_score_uploaded(success: bool, _handle: int, score: Dictionary) -> void:
	if _board_ops.is_empty():
		return
	var op: Dictionary = _board_ops[0]
	var board: String = op["board"]
	var rank: int = score.get("global_rank_new", 0)
	score_submitted.emit(board, success, rank)
	_finish_board_op()


func _on_scores_downloaded(_message: String, _handle: int, rows: Array) -> void:
	if _board_ops.is_empty():
		return
	var op: Dictionary = _board_ops[0]
	var board: String = op["board"]
	var entries: Array[LeaderboardEntry] = []
	for item: Variant in rows:
		if not item is Dictionary:
			continue
		var row: Dictionary = item
		var steam_id: int = row.get("steam_id", 0)
		var rank: int = row.get("global_rank", 0)
		var score: int = row.get("score", 0)
		# Empty or "[unknown]" until Steam has loaded that player's name.
		var display_name: String = str(_steam.call("getFriendPersonaName", steam_id))
		var entry: LeaderboardEntry = LeaderboardEntry.create(
			rank, str(steam_id), display_name, score, steam_id == _steam_id
		)
		var details: Variant = row.get("details", PackedInt32Array())
		if details is PackedInt32Array:
			entry.details = details
		entries.append(entry)
	leaderboard_received.emit(board, entries, true)
	_finish_board_op()
