class_name LevelRecord
extends RefCounted
## The best results of a level kept in the save ("levels" in docs/architecture.md).


## Merges a finished run into the stored record and returns the new record.
static func merged(stored: Dictionary, run: RunState, par_ms: int, secret_total: int) -> Dictionary:
	var record: Dictionary = stored.duplicate(true)
	record["finished"] = true
	var best: int = _int(record.get("best_time_ms"), 0)
	var time: int = run.elapsed_ms()
	if best <= 0 or time < best:
		record["best_time_ms"] = time
	var secrets: Array = []
	var old: Variant = record.get("secrets")
	if old is Array:
		var old_list: Array = old
		for item: Variant in old_list:
			if item is String and not secrets.has(item):
				secrets.append(item)
	for secret: StringName in run.secrets:
		if not secrets.has(String(secret)):
			secrets.append(String(secret))
	record["secrets"] = secrets
	record["sketch"] = record.get("sketch", false) == true or run.sketch
	var played: int = mini(run.lowest_difficulty, run.difficulty)
	record["best_difficulty"] = maxi(_int(record.get("best_difficulty"), -1), played)
	var beaten: bool = TimeTrialRules.beats_par(time, par_ms)
	record["par_beaten"] = record.get("par_beaten", false) == true or beaten
	record["all_secrets"] = secrets.size() >= secret_total
	return record


static func is_new_best(stored: Dictionary, run: RunState) -> bool:
	var best: int = _int(stored.get("best_time_ms"), 0)
	return best <= 0 or run.elapsed_ms() < best


static func _int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		var number: float = value
		return int(number)
	return fallback
