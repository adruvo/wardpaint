class_name PlatformBackend
extends RefCounted
## Interface to the store platform the game runs on (Steam, or nothing).
##
## Game code talks to Platform.backend and never to a platform SDK. Requests that need the
## network answer through signals; connect before calling. Subclasses override everything.

## Result of submit_score. global_rank is 0 when unknown.
signal score_submitted(board: String, success: bool, global_rank: int)
## Result of fetch_top / fetch_around_player.
signal leaderboard_received(board: String, entries: Array[LeaderboardEntry], success: bool)


func backend_name() -> String:
	return "base"


## Returns false when the platform is not usable; the factory then falls back.
func initialize() -> bool:
	return false


func shutdown() -> void:
	pass


## Called every frame by the Platform autoload (SDK callbacks).
func tick() -> void:
	pass


## True when scores and achievements go to an online service (Steam), false when they
## stay on this computer.
func is_online() -> bool:
	return false


func player_id() -> String:
	return ""


func player_name() -> String:
	return ""


# Achievements and stats


func unlock_achievement(_id: String) -> bool:
	return false


func is_achievement_unlocked(_id: String) -> bool:
	return false


func set_stat_int(_id: String, _value: int) -> bool:
	return false


func get_stat_int(_id: String) -> int:
	return 0


func set_stat_float(_id: String, _value: float) -> bool:
	return false


func get_stat_float(_id: String) -> float:
	return 0.0


## Convenience: read, add, write. Returns the new value.
func add_stat_int(id: String, amount: int) -> int:
	var value: int = get_stat_int(id) + amount
	set_stat_int(id, value)
	return value


## True when the platform shows its own notice for an unlocked achievement (the Steam
## overlay); otherwise the game shows one.
func notifies_unlocks() -> bool:
	return false


## Sends changed stats and achievements to the platform. Call at checkpoints, not per frame.
func store_stats() -> bool:
	return false


# Leaderboards


## Declares how a board sorts: ascending for times (lower is better), descending for points.
## Call before the first request on the board. shows_time asks for a time display where the
## platform shows boards itself.
func define_board(_board: String, _ascending: bool, _shows_time: bool = false) -> void:
	pass


## keep_best true keeps the player's best score, false always overwrites.
func submit_score(
	_board: String,
	_score: int,
	_details: PackedInt32Array = PackedInt32Array(),
	_keep_best: bool = true
) -> void:
	pass


func fetch_top(_board: String, _count: int = 10) -> void:
	pass


func fetch_around_player(_board: String, _before: int = 4, _after: int = 4) -> void:
	pass


## The player's friends on the board (the player included), best first.
func fetch_friends(_board: String) -> void:
	pass


# Store page and presence


## Opens the store page of an app (0 = this game) in the platform overlay or the browser.
## False when the platform has no store page to show.
func open_store_page(_app_id: int = 0) -> bool:
	return false


## Text other players see next to the player's name. Keys are platform defined.
func set_rich_presence(_key: String, _value: String) -> bool:
	return false


func clear_rich_presence() -> void:
	pass
