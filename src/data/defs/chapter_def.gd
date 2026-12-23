class_name ChapterDef
extends Resource
## One chapter of the campaign (docs/gdd.md "Levels"): its levels in order, the boss arena
## last. Achievements and rich presence read chapters from here.

@export var number: int = 1
## Level ids in playing order; the last one is the boss arena.
@export var levels: Array[StringName] = []
## Translation key of each level's name, same order as levels.
@export var level_name_keys: Array[String] = []


func has_level(level_id: StringName) -> bool:
	return levels.has(level_id)


func boss() -> StringName:
	return levels[levels.size() - 1] if not levels.is_empty() else &""


func name_key_of(level_id: StringName) -> String:
	var index: int = levels.find(level_id)
	return level_name_keys[index] if index >= 0 and index < level_name_keys.size() else ""
