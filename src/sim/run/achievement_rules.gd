class_name AchievementRules
extends RefCounted
## Whether an achievement's condition holds for the facts (docs/release.md has the list).
## Every condition is earnable in single player without grinding (gdd "Achievements").


static func earned(def: AchievementDef, facts: AchievementFacts) -> bool:
	match def.kind:
		AchievementDef.Kind.LEVEL_FINISHED:
			return _campaign_finish(facts) and facts.run.level_id == def.level
		AchievementDef.Kind.CHAPTER_FINISHED:
			return _every_level(facts, def, "best_difficulty")
		AchievementDef.Kind.CHAPTER_SECRETS:
			return _every_level(facts, def, "all_secrets")
		AchievementDef.Kind.CHAPTER_PAR:
			return _every_level(facts, def, "par_beaten")
		AchievementDef.Kind.ALL_SKETCHES:
			return _all_sketches(facts)
		AchievementDef.Kind.BOSS_UNTOUCHED:
			return (
				_campaign_finish(facts)
				and facts.run.level_id == def.level
				and facts.run.attacks_taken.get(def.attack, 0) == 0
			)
		AchievementDef.Kind.STAT_AT_LEAST:
			return def.amount > 0 and facts.stat(def.stat) >= def.amount
		AchievementDef.Kind.FINISH_WITHOUT:
			return _campaign_finish(facts) and count_of(def.count, facts.run) == 0
		AchievementDef.Kind.TRIAL_FINISHED:
			return _trial_finish(facts)
		AchievementDef.Kind.TRIAL_BEAT_GHOST:
			return _trial_finish(facts) and facts.beat_ghost
	return false


## The ids of the achievements the facts earn.
static func earned_ids(defs: Array[AchievementDef], facts: AchievementFacts) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for def: AchievementDef in defs:
		if earned(def, facts):
			result.append(def.id)
	return result


static func count_of(count: AchievementDef.Count, run: RunState) -> int:
	match count:
		AchievementDef.Count.WARDS_PAINTED:
			return run.wards_painted
		AchievementDef.Count.OTHER_WEAPONS:
			return run.weapons_used.filter(func(id: StringName) -> bool: return id != &"axe").size()
		AchievementDef.Count.DEATHS:
			return run.deaths
	return 1


static func _campaign_finish(facts: AchievementFacts) -> bool:
	return facts.finished and facts.run != null and not facts.run.time_trial


static func _trial_finish(facts: AchievementFacts) -> bool:
	return facts.finished and facts.run != null and facts.run.time_trial


## Every level of the def's chapter has the record key: a true flag, or for
## "best_difficulty" a finish on the def's difficulty or higher.
static func _every_level(facts: AchievementFacts, def: AchievementDef, key: String) -> bool:
	var chapter: ChapterDef = facts.chapter(def.chapter)
	if chapter == null or chapter.levels.is_empty():
		return false
	for level: StringName in chapter.levels:
		var record: Dictionary = facts.record_of(level)
		if key != "best_difficulty" and record.get(key, false) != true:
			return false
		if key == "best_difficulty" and not _finished_on(record, def.difficulty):
			return false
	return true


static func _finished_on(record: Dictionary, difficulty: int) -> bool:
	var best: Variant = record.get("best_difficulty", -1)
	var level: int = -1
	if best is int or best is float:
		var number: float = best
		level = int(number)
	return record.get("finished", false) == true and level >= difficulty


static func _all_sketches(facts: AchievementFacts) -> bool:
	if facts.chapters.is_empty():
		return false
	for chapter: ChapterDef in facts.chapters:
		for level: StringName in chapter.levels:
			var is_boss: bool = level == chapter.boss()
			if not is_boss and facts.record_of(level).get("sketch", false) != true:
				return false
	return true
