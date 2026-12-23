class_name AchievementService
extends RefCounted
## Sends the run's counted stats to the platform, unlocks every achievement the facts now
## earn and stores both, at checkpoints, at the level end and when the player leaves a
## level (docs/release.md "Achievements and stats"). Without a platform popup (NullBackend)
## an unlock shows as a toast.

var backend: PlatformBackend
var defs: Array[AchievementDef] = []
var chapters: Array[ChapterDef] = []


func _init(
	platform: PlatformBackend,
	achievement_defs: Array[AchievementDef] = ContentLibrary.achievements(),
	chapter_defs: Array[ChapterDef] = ContentLibrary.chapters()
) -> void:
	backend = platform
	defs = achievement_defs
	chapters = chapter_defs


## Returns the ids unlocked by this call. run is null when only stats changed.
func settle(
	tally: StatTally, records: Dictionary, run: RunState, finished: bool, beat_ghost: bool = false
) -> PackedStringArray:
	var counted: Dictionary[String, int] = tally.take()
	for stat: String in counted:
		backend.add_stat_int(stat, counted[stat])
	var facts: AchievementFacts = AchievementFacts.new()
	facts.chapters = chapters
	facts.records = records
	facts.run = run
	facts.finished = finished
	facts.beat_ghost = beat_ghost
	for stat: String in StatTally.ALL:
		facts.stats[stat] = backend.get_stat_int(stat)
	var unlocked: PackedStringArray = PackedStringArray()
	for def: AchievementDef in defs:
		if backend.is_achievement_unlocked(def.id) or not AchievementRules.earned(def, facts):
			continue
		if not backend.unlock_achievement(def.id):
			push_error("Achievement %s was not accepted by %s" % [def.id, backend.backend_name()])
			continue
		unlocked.append(def.id)
		if not backend.notifies_unlocks():
			Events.toast_requested.emit(tr("TOAST_ACHIEVEMENT") % tr(def.name_key))
	if not backend.store_stats():
		push_error("Stats and achievements were not stored by %s" % backend.backend_name())
	return unlocked
