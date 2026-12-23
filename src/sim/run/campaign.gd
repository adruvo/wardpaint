class_name Campaign
extends RefCounted
## The order of the campaign and what this build may play (docs/gdd.md "Levels", "Demo",
## "Time trial"): chapters in order, each with its levels and the boss arena last. A level
## is playable when its layout exists in this build and, in the demo, when the demo holds
## it. A finished campaign level leads to the next one of the story, to the demo's end or
## back to the menu once the story runs out.

enum After { NEXT_LEVEL, DEMO_END, MENU }

var chapters: Array[ChapterDef] = []
## Level ids whose layout file exists in this build.
var available: Array[StringName] = []
## Null in the full game.
var demo: DemoDef


func _init(chapter_list: Array[ChapterDef], built: Array[StringName], demo_def: DemoDef) -> void:
	chapters = chapter_list
	available = built
	demo = demo_def


func is_demo() -> bool:
	return demo != null


## Every level of the story in playing order, built or not.
func story() -> Array[StringName]:
	var result: Array[StringName] = []
	for chapter: ChapterDef in chapters:
		result.append_array(chapter.levels)
	return result


func in_story(level_id: StringName) -> bool:
	return story().has(level_id)


func playable(level_id: StringName) -> bool:
	if not available.has(level_id) or not in_story(level_id):
		return false
	return demo == null or demo.levels.has(level_id)


## The first level of the story; a new game starts there.
func first() -> StringName:
	var levels: Array[StringName] = story()
	return levels[0] if not levels.is_empty() else &""


## The level after this one in the story, across chapters; empty after the last one or
## for a level outside the campaign.
func following(level_id: StringName) -> StringName:
	var levels: Array[StringName] = story()
	var index: int = levels.find(level_id)
	if index < 0 or index + 1 >= levels.size():
		return &""
	return levels[index + 1]


## Where the Continue of a finished campaign level leads.
func after(level_id: StringName) -> After:
	var next: StringName = following(level_id)
	if next == &"":
		return After.MENU
	if demo != null and demo.levels.has(level_id) and not demo.levels.has(next):
		return After.DEMO_END
	return After.NEXT_LEVEL if playable(next) else After.MENU


## The translation key of a level's name, "" outside the campaign.
func name_key_of(level_id: StringName) -> String:
	for chapter: ChapterDef in chapters:
		if chapter.has_level(level_id):
			return chapter.name_key_of(level_id)
	return ""


## The playable levels of a chapter, in order, for the chapter screen.
func levels_of(chapter: ChapterDef) -> Array[StringName]:
	var result: Array[StringName] = []
	for level_id: StringName in chapter.levels:
		if playable(level_id):
			result.append(level_id)
	return result


## Chapters with at least one playable level.
func shown_chapters() -> Array[ChapterDef]:
	var result: Array[ChapterDef] = []
	for chapter: ChapterDef in chapters:
		if not levels_of(chapter).is_empty():
			result.append(chapter)
	return result


## A level may be started from the chapter screen once it was finished, and so may the
## first level and the one after a finished level (a save from before the chapter screen
## never leaves the player stuck).
func open(level_id: StringName, finished: Array[StringName]) -> bool:
	if not playable(level_id):
		return false
	if finished.has(level_id) or level_id == first():
		return true
	var levels: Array[StringName] = story()
	var index: int = levels.find(level_id)
	return index > 0 and finished.has(levels[index - 1])


## A level's time trial opens after finishing it once (gdd "Time trial"); the demo opens
## only its own trials.
func trial_open(level_id: StringName, finished: Array[StringName]) -> bool:
	if not playable(level_id) or not finished.has(level_id):
		return false
	return demo == null or demo.time_trials.has(level_id)


## Whether the demo leaves this level's time trial to the full game.
func trial_in_full_game(level_id: StringName) -> bool:
	return demo != null and playable(level_id) and not demo.time_trials.has(level_id)
