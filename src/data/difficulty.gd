class_name Difficulty
extends RefCounted
## The four difficulty levels from content/difficulty, by level and by id.

static var _all: Array[DifficultyDef] = []


## Easiest first; read from content once.
static func all() -> Array[DifficultyDef]:
	if _all.is_empty():
		_all = ContentLibrary.difficulties()
	return _all


## The definition of a level (0 Pilgrim to 3 Hollow Night); Shepherd when it is missing.
static func by_level(level: DifficultyDef.Level) -> DifficultyDef:
	for def: DifficultyDef in all():
		if def.level == level:
			return def
	push_error("No difficulty for level %d" % level)
	var fallback: DifficultyDef = DifficultyDef.new()
	fallback.level = DifficultyDef.Level.SHEPHERD
	return fallback


## Name of the level a spawn mask uses in level layouts ("pilgrim" .. "hollow_night").
static func level_of(id: String) -> int:
	for def: DifficultyDef in all():
		if String(def.id) == id:
			return def.level
	return -1
