class_name SaveMigrations
extends RefCounted
## Save format versions and the chain that upgrades old files step by step.
##
## To change the format: bump CURRENT_VERSION, add _vN_to_vN+1 and call it in migrate(),
## add test/fixtures/saves/vN+1.json and a test. Never edit an old step.
##
## v1: {version, levels: {level_id: record}, run: {}}
##     The shape of a level record and of the run checkpoint is in docs/architecture.md.
## v2: the run checkpoint also holds "lowest_difficulty" (difficulty changes at any time
##     since milestone 2; the record counts the easiest level played).
## v3: the run checkpoint's level_state also counts what the achievements ask about a run:
##     wards_painted, weapons_used, burned, attacks_taken.

const CURRENT_VERSION: int = 3


static func defaults() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"levels": {},
		"run": {},
	}


## Version stored in the data, 0 when missing or not a whole number.
static func version_of(data: Dictionary) -> int:
	var raw: Variant = data.get("version", 0)
	if raw is int:
		var whole: int = raw
		return whole
	if raw is float:
		var number: float = raw
		if number == floor(number):
			return int(number)
	return 0


static func can_migrate(data: Dictionary) -> bool:
	var version: int = version_of(data)
	return version >= 1 and version <= CURRENT_VERSION


## Returns upgraded data at CURRENT_VERSION, or an empty dictionary when the version is
## unknown (missing, zero, or newer than this build).
static func migrate(data: Dictionary) -> Dictionary:
	if not can_migrate(data):
		return {}
	var result: Dictionary = data.duplicate(true)
	if version_of(result) == 1:
		result = _v1_to_v2(result)
	if version_of(result) == 2:
		result = _v2_to_v3(result)
	return _fill_missing(result, defaults())


## A checkpoint from v1 was played on one difficulty only: the lowest is that one.
static func _v1_to_v2(data: Dictionary) -> Dictionary:
	var run: Variant = data.get("run")
	if run is Dictionary:
		var checkpoint: Dictionary = run
		if checkpoint.has("difficulty") and not checkpoint.has("lowest_difficulty"):
			checkpoint["lowest_difficulty"] = checkpoint["difficulty"]
	data["version"] = 2
	return data


## A run saved before v3 was not counted: it is taken as one that painted and used a weapon
## other than the axe, so it cannot earn "without painting" or "axe only" by accident.
static func _v2_to_v3(data: Dictionary) -> Dictionary:
	var run: Variant = data.get("run")
	if run is Dictionary:
		var checkpoint: Dictionary = run
		var state: Variant = checkpoint.get("level_state")
		if state is Dictionary:
			var level_state: Dictionary = state
			level_state["wards_painted"] = 1
			level_state["weapons_used"] = ["unknown"]
			level_state["burned"] = 0
			level_state["attacks_taken"] = {}
	data["version"] = 3
	return data


## Adds keys that exist in the defaults but not in the data. Keeps everything else.
static func _fill_missing(data: Dictionary, template: Dictionary) -> Dictionary:
	for key: Variant in template:
		if not data.has(key):
			data[key] = template[key]
		elif data[key] is Dictionary and template[key] is Dictionary:
			var child: Dictionary = data[key]
			var child_template: Dictionary = template[key]
			data[key] = _fill_missing(child, child_template)
	return data
