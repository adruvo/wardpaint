class_name AchievementDef
extends Resource
## One Steam achievement and the condition that earns it (docs/gdd.md "Achievements",
## the list in docs/release.md). AchievementRules checks the condition; the id is the API
## name set in Steamworks.

enum Kind {
	## The level finished in the campaign (level).
	LEVEL_FINISHED,
	## Every level of the chapter finished on difficulty or higher (chapter, difficulty).
	CHAPTER_FINISHED,
	## All secrets of every level of the chapter (chapter).
	CHAPTER_SECRETS,
	## Par beaten in every level of the chapter (chapter).
	CHAPTER_PAR,
	## Every painter's sketch of the campaign.
	ALL_SKETCHES,
	## The boss level finished without being hit by its signature attack (level, attack).
	BOSS_UNTOUCHED,
	## A stat reached amount (stat, amount).
	STAT_AT_LEAST,
	## A campaign level finished while a run count stayed at zero (count).
	FINISH_WITHOUT,
	## Any time trial finished.
	TRIAL_FINISHED,
	## A time trial finished faster than the ghost of the personal best.
	TRIAL_BEAT_GHOST,
}
## What FINISH_WITHOUT keeps at zero.
enum Count { WARDS_PAINTED, OTHER_WEAPONS, DEATHS }

@export var id: String = ""
@export var name_key: String = ""
@export var description_key: String = ""
@export var kind: Kind = Kind.LEVEL_FINISHED
@export var level: StringName = &""
@export var chapter: int = 0
@export var difficulty: int = 0
@export var stat: String = ""
@export var amount: int = 0
@export var count: Count = Count.WARDS_PAINTED
@export var attack: StringName = &""
