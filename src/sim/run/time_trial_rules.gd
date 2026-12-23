class_name TimeTrialRules
extends RefCounted
## The numbers of a time trial (docs/gdd.md "Time trial"): par set the way Romero set
## Doom's (our own fastest run rounded, plus 30 seconds), the board of a level, what an
## entry carries, and the local plausibility check (architecture.md "Determinism and
## replays": a time under a third of par is not sent).

const PAR_ROUNDING_MS: int = 10_000
const PAR_MARGIN_MS: int = 30_000
const BOARD_PREFIX: String = "time_"


## Par from the fastest run we made ourselves; 0 (no par) when there is none.
static func par_ms(fastest_ms: int) -> int:
	if fastest_ms <= 0:
		return 0
	var rounded: int = roundi(float(fastest_ms) / float(PAR_ROUNDING_MS)) * PAR_ROUNDING_MS
	return rounded + PAR_MARGIN_MS


## False for a time no person can run: under a third of par (or not positive at all).
static func is_plausible(time_ms: int, par: int) -> bool:
	if time_ms <= 0:
		return false
	return par <= 0 or time_ms * 3 >= par


static func board_of(level_id: StringName) -> String:
	return BOARD_PREFIX + String(level_id)


## The details of a board entry: the build that ran it and the difficulty, so a board can
## be told apart after a level changes (gdd "Time trial").
static func details(build: int, difficulty: int) -> PackedInt32Array:
	return PackedInt32Array([build, difficulty])


## Beating par stamps the level.
static func beats_par(time_ms: int, par: int) -> bool:
	return par > 0 and time_ms > 0 and time_ms <= par
