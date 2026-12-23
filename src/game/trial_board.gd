class_name TrialBoard
extends RefCounted
## The Steam leaderboard of one level's time trial (docs/release.md "Leaderboards"): an
## ascending board "time_<level id>" with the build and difficulty in each entry's details.
## Sends a finished time unless it is implausible, then fetches the rows around the player
## for the results card.

## The send was answered: rank is the global rank, 0 when unknown or failed.
signal ranked(rank: int, success: bool)
signal rows_ready(entries: Array[LeaderboardEntry], success: bool)

const AROUND: int = 2

var backend: PlatformBackend
var board: String = ""


func _init(platform: PlatformBackend, level_id: StringName) -> void:
	backend = platform
	board = TimeTrialRules.board_of(level_id)
	backend.define_board(board, true, true)
	backend.score_submitted.connect(_on_submitted)
	backend.leaderboard_received.connect(_on_received)


## Sends the time; false (logged, nothing sent) when it is under a third of par.
func submit(time_ms: int, par_ms: int, difficulty: int) -> bool:
	if not TimeTrialRules.is_plausible(time_ms, par_ms):
		push_warning(
			(
				"Time trial %s: %d ms is under a third of par %d ms, not sent"
				% [board, time_ms, par_ms]
			)
		)
		return false
	var build: int = GameConfig.build_number(GameConfig.version())
	backend.submit_score(board, time_ms, TimeTrialRules.details(build, difficulty), true)
	return true


func _on_submitted(answered: String, success: bool, rank: int) -> void:
	if answered != board:
		return
	ranked.emit(rank if success else 0, success)
	backend.fetch_around_player(board, AROUND, AROUND)


func _on_received(answered: String, entries: Array[LeaderboardEntry], success: bool) -> void:
	if answered == board:
		rows_ready.emit(entries, success)
