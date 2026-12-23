class_name AchievementFacts
extends RefCounted
## What the achievement conditions look at: the level records of the save, the platform's
## stats, the chapters, and the run that just ended (null at a checkpoint).

var chapters: Array[ChapterDef] = []
## The "levels" part of the save: level id to record (LevelRecord).
var records: Dictionary = {}
var stats: Dictionary[String, int] = {}
var run: RunState
## The run finished its level (not only reached a checkpoint).
var finished: bool = false
## A time trial run that finished faster than an existing personal best ghost.
var beat_ghost: bool = false


func record_of(level_id: StringName) -> Dictionary:
	var value: Variant = records.get(String(level_id), {})
	if value is Dictionary:
		var record: Dictionary = value
		return record
	return {}


func chapter(number: int) -> ChapterDef:
	for candidate: ChapterDef in chapters:
		if candidate.number == number:
			return candidate
	return null


func stat(stat_name: String) -> int:
	return stats.get(stat_name, 0)
