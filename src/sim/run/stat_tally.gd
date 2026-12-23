class_name StatTally
extends RefCounted
## Stat increments counted during play and not yet sent to the platform. The game sends
## them at checkpoints and at the level end (docs/release.md "Achievements and stats"),
## never every frame.

## Steam stat API names.
const CREATURES_SLAIN: String = "creatures_slain"
const CREATURES_BURNED: String = "creatures_burned"
const WARDS_PAINTED: String = "wards_painted"
const LEVELS_FINISHED: String = "levels_finished"
const SECRETS_FOUND: String = "secrets_found"
const DEATHS: String = "deaths"
const ALL: PackedStringArray = [
	CREATURES_SLAIN, CREATURES_BURNED, WARDS_PAINTED, LEVELS_FINISHED, SECRETS_FOUND, DEATHS
]

var _pending: Dictionary[String, int] = {}


func add(stat: String, amount: int = 1) -> void:
	if not ALL.has(stat):
		push_error("Unknown stat %s" % stat)
		return
	if amount > 0:
		_pending[stat] = _pending.get(stat, 0) + amount


func pending(stat: String) -> int:
	return _pending.get(stat, 0)


## Returns what was counted and starts again from nothing.
func take() -> Dictionary[String, int]:
	var taken: Dictionary[String, int] = _pending
	_pending = {}
	return taken
