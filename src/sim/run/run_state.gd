class_name RunState
extends RefCounted
## One attempt at a level: the clock, kills, secrets, the sketch, the checkpoint and what
## the level must remember when it restarts there (docs/architecture.md, "run").

var level_id: StringName = &""
var difficulty: int = 1
## The easiest level played in this run (difficulty can change at any time); the level
## record counts this one.
var lowest_difficulty: int = 3
var time_trial: bool = false
## Time in seconds, advanced by fixed ticks only.
var elapsed: float = 0.0
var kills: int = 0
var creatures_met: int = 0
var deaths: int = 0
var secrets: Array[StringName] = []
var sketch: bool = false
var checkpoint: StringName = &""
var finished_encounters: Array[StringName] = []
var taken_items: Array[StringName] = []
var opened_doors: Array[StringName] = []
## What the achievements ask about a run (docs/release.md): wards painted, the weapons that
## attacked, creatures a sun ward set burning, and the player hits taken by attack id.
var wards_painted: int = 0
var weapons_used: Array[StringName] = []
var burned: int = 0
var attacks_taken: Dictionary[StringName, int] = {}
var running: bool = true


func _init(level: StringName, is_time_trial: bool = false) -> void:
	level_id = level
	time_trial = is_time_trial


func step(dt: float) -> void:
	if running:
		elapsed += dt


func elapsed_ms() -> int:
	return roundi(elapsed * 1000.0)


func add_secret(secret: StringName) -> bool:
	if secrets.has(secret):
		return false
	secrets.append(secret)
	return true


func remember(list: Array[StringName], item: StringName) -> void:
	if not list.has(item):
		list.append(item)


func took_attack(attack: StringName) -> void:
	attacks_taken[attack] = attacks_taken.get(attack, 0) + 1


## The "run" entry of the save for a checkpoint (docs/architecture.md).
func checkpoint_data(player: PlayerState) -> Dictionary:
	return {
		"level": String(level_id),
		"checkpoint": String(checkpoint),
		"difficulty": difficulty,
		"lowest_difficulty": lowest_difficulty,
		"player": player.snapshot(),
		"level_state":
		{
			"dead_spawns": _strings(finished_encounters),
			"taken_items": _strings(taken_items),
			"opened_doors": _strings(opened_doors),
			"found_secrets": _strings(secrets),
			"sketch": sketch,
			"kills": kills,
			"creatures_met": creatures_met,
			"deaths": deaths,
			"wards_painted": wards_painted,
			"weapons_used": _strings(weapons_used),
			"burned": burned,
			"attacks_taken": _counts_out(attacks_taken),
		},
		"elapsed_ms": elapsed_ms(),
	}


## Restores what a checkpoint stored. Unknown or broken entries are ignored.
static func from_checkpoint(data: Dictionary, player: PlayerState) -> RunState:
	var run: RunState = RunState.new(StringName(str(data.get("level", ""))))
	run.checkpoint = StringName(str(data.get("checkpoint", "")))
	run.difficulty = clampi(_int(data.get("difficulty"), 1), 0, 3)
	run.lowest_difficulty = clampi(
		_int(data.get("lowest_difficulty"), run.difficulty), 0, run.difficulty
	)
	run.elapsed = float(maxi(_int(data.get("elapsed_ms"), 0), 0)) / 1000.0
	var player_data: Variant = data.get("player")
	if player_data is Dictionary:
		var player_dictionary: Dictionary = player_data
		player.restore(player_dictionary)
	var state_value: Variant = data.get("level_state")
	var state: Dictionary = state_value if state_value is Dictionary else {}
	run.finished_encounters = _names(state.get("dead_spawns"))
	run.taken_items = _names(state.get("taken_items"))
	run.opened_doors = _names(state.get("opened_doors"))
	run.secrets = _names(state.get("found_secrets"))
	run.sketch = state.get("sketch", false) == true
	run.kills = maxi(_int(state.get("kills"), 0), 0)
	run.creatures_met = maxi(_int(state.get("creatures_met"), 0), 0)
	run.deaths = maxi(_int(state.get("deaths"), 0), 0)
	run.wards_painted = maxi(_int(state.get("wards_painted"), 0), 0)
	run.weapons_used = _names(state.get("weapons_used"))
	run.burned = maxi(_int(state.get("burned"), 0), 0)
	run.attacks_taken = _counts_in(state.get("attacks_taken"))
	return run


static func _counts_out(counts: Dictionary[StringName, int]) -> Dictionary:
	var result: Dictionary = {}
	for key: StringName in counts:
		result[String(key)] = counts[key]
	return result


static func _counts_in(value: Variant) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if value is Dictionary:
		var raw: Dictionary = value
		for key: Variant in raw:
			var count: int = _int(raw[key], 0)
			if key is String and count > 0:
				result[StringName(str(key))] = count
	return result


static func _strings(items: Array[StringName]) -> Array:
	var result: Array = []
	for item: StringName in items:
		result.append(String(item))
	return result


static func _names(value: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if value is Array:
		var items: Array = value
		for item: Variant in items:
			if item is String:
				result.append(StringName(str(item)))
	return result


static func _int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		var number: float = value
		return int(number) if is_finite(number) else fallback
	return fallback
