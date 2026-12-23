# gdlint: disable=function-name,max-public-methods
class_name FakeSteam
extends RefCounted
## Stand-in for the GodotSteam 4.24 singleton: the same method names, argument order, return
## shapes and signal signatures as the real extension (checked against its ClassDB and
## source, and through tools\steam_check.cmd). Lets SteamBackend be tested
## without Steam. Like the real thing, answers to requests arrive in run_callbacks().

signal leaderboard_find_result(leaderboard_handle: int, found: int)
signal leaderboard_score_uploaded(success: bool, this_handle: int, this_score: Dictionary)
signal leaderboard_scores_downloaded(
	message: String, leaderboard_handle: int, leaderboard_entries: Array
)

const STEAM_ID: int = 76561190000000001

## Property of the real singleton: how many detail ints a downloaded entry carries.
var leaderboard_details_max: int = 0

var init_status: int = 0
var init_app_ids: Array[int] = []
var callbacks_run: int = 0
var calls: PackedStringArray = PackedStringArray()
var achievements: Dictionary[String, bool] = {}
var stats: Dictionary[String, float] = {}
var boards: Dictionary[String, int] = {"time_c1_l1": 11}
## Sort method of each board handle (Steam.LeaderboardSortMethod: 1 ascending, 2 descending).
var sort_methods: Dictionary[int, int] = {11: 1}
var display_types: Dictionary[int, int] = {}
var rows: Array[Dictionary] = []
var overlay_enabled: bool = false
var rich_presence: Dictionary[String, String] = {}
var shut_down: bool = false

var _queue: Array[Callable] = []


func steamInitEx(app_id: int = 0, _embed_callbacks: bool = false) -> Dictionary:
	calls.append("steamInitEx")
	init_app_ids.append(app_id)
	return {"status": init_status, "verbal": "fake"}


func steamShutdown() -> void:
	calls.append("steamShutdown")
	shut_down = true


func getSteamID() -> int:
	return STEAM_ID


func getPersonaName() -> String:
	return "Fake Player"


func getFriendPersonaName(steam_id: int) -> String:
	return "Fake Player" if steam_id == STEAM_ID else "Rival %d" % steam_id


## Delivers what was queued before this call; answers queued meanwhile wait for the next.
func run_callbacks() -> void:
	callbacks_run += 1
	var batch: Array[Callable] = _queue.duplicate()
	_queue.clear()
	for callback: Callable in batch:
		callback.call()


func setAchievement(achievement_name: String) -> bool:
	achievements[achievement_name] = true
	return true


func clearAchievement(achievement_name: String) -> bool:
	achievements[achievement_name] = false
	return true


func getAchievement(achievement_name: String) -> Dictionary:
	return {"ret": true, "achieved": achievements.get(achievement_name, false)}


func setStatInt(stat_name: String, value: int) -> bool:
	stats[stat_name] = float(value)
	return true


func getStatInt(stat_name: String) -> int:
	var value: float = stats.get(stat_name, 0.0)
	return int(value)


func setStatFloat(stat_name: String, value: float) -> bool:
	stats[stat_name] = value
	return true


func getStatFloat(stat_name: String) -> float:
	return stats.get(stat_name, 0.0)


func storeStats() -> bool:
	calls.append("storeStats")
	return true


func findLeaderboard(leaderboard_name: String) -> void:
	calls.append("findLeaderboard:" + leaderboard_name)
	if boards.has(leaderboard_name):
		_queue.append(leaderboard_find_result.emit.bind(boards[leaderboard_name], 1))
	else:
		_queue.append(leaderboard_find_result.emit.bind(0, 0))


## Like Steam: an existing board is found as it is; a missing one is made with the given
## sort and display.
func findOrCreateLeaderboard(leaderboard_name: String, sort_method: int, display_type: int) -> void:
	calls.append("findOrCreate:%s:%d:%d" % [leaderboard_name, sort_method, display_type])
	if not boards.has(leaderboard_name):
		var handle: int = 100 + boards.size()
		boards[leaderboard_name] = handle
		sort_methods[handle] = sort_method
		display_types[handle] = display_type
	_queue.append(leaderboard_find_result.emit.bind(boards[leaderboard_name], 1))


func getLeaderboardSortMethod(this_leaderboard: int = 0) -> int:
	return sort_methods.get(this_leaderboard, 0)


func uploadLeaderboardScore(
	score: int,
	keep_best: bool = true,
	details: PackedInt32Array = PackedInt32Array(),
	this_leaderboard: int = 0
) -> void:
	calls.append("upload:%d:%s" % [score, keep_best])
	rows.append({"score": score, "steam_id": STEAM_ID, "global_rank": 1, "details": details})
	var result: Dictionary = {
		"score": score, "score_changed": 1, "global_rank_new": 1, "global_rank_prev": 0
	}
	_queue.append(leaderboard_score_uploaded.emit.bind(true, this_leaderboard, result))


func downloadLeaderboardEntries(
	start: int, end: int, type: int = 0, this_leaderboard: int = 0
) -> void:
	calls.append("download:%d:%d:%d" % [start, end, type])
	var entries: Array = []
	for row: Dictionary in rows:
		var entry: Dictionary = row.duplicate()
		entry["ugc_handle"] = 0
		# The real extension leaves "details" out unless leaderboard_details_max is set.
		if leaderboard_details_max <= 0:
			entry.erase("details")
		entries.append(entry)
	_queue.append(leaderboard_scores_downloaded.emit.bind("", this_leaderboard, entries))


func isOverlayEnabled() -> bool:
	return overlay_enabled


func activateGameOverlayToStore(app_id: int = 0, store_flag: int = 0) -> void:
	calls.append("overlayStore:%d:%d" % [app_id, store_flag])


func setRichPresence(key: String, value: String) -> bool:
	rich_presence[key] = value
	return true


func clearRichPresence() -> void:
	rich_presence.clear()
