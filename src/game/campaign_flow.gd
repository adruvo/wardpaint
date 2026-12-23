class_name CampaignFlow
extends RefCounted
## The campaign of this build: the chapters from content, the levels whose layout file
## exists (a level not built yet is simply not there), and the demo's limits in a demo
## build (Platform.entitlements). Also reads the level records of the save.

const LEVEL_PATH: String = "res://content/levels/%s.json"
const DEMO: String = "res://content/demo/demo.tres"


static func current() -> Campaign:
	var chapters: Array[ChapterDef] = ContentLibrary.chapters()
	var demo: DemoDef = demo_def() if Platform.entitlements.is_demo() else null
	return Campaign.new(chapters, built(chapters), demo)


static func path_of(level_id: StringName) -> String:
	return LEVEL_PATH % level_id


## The level ids of the chapters whose layout exists in this build.
static func built(chapters: Array[ChapterDef]) -> Array[StringName]:
	var result: Array[StringName] = []
	for chapter: ChapterDef in chapters:
		for level_id: StringName in chapter.levels:
			if FileAccess.file_exists(path_of(level_id)):
				result.append(level_id)
	return result


static func demo_def() -> DemoDef:
	var loaded: Resource = load(DEMO)
	if loaded is DemoDef:
		var def: DemoDef = loaded
		return def
	push_error("Missing demo definition %s" % DEMO)
	return DemoDef.new()


## The level records of the save ("levels"), empty when broken.
static func records() -> Dictionary:
	var levels: Variant = Save.data.get("levels", {})
	if levels is Dictionary:
		var table: Dictionary = levels
		return table
	return {}


static func record_of(level_id: StringName) -> Dictionary:
	var record: Variant = records().get(String(level_id), {})
	if record is Dictionary:
		var data: Dictionary = record
		return data
	return {}


## The levels finished once in the campaign.
static func finished_levels() -> Array[StringName]:
	var result: Array[StringName] = []
	var table: Dictionary = records()
	for key: Variant in table:
		if key is String and record_of(StringName(str(key))).get("finished", false) == true:
			result.append(StringName(str(key)))
	return result


## The saved run if this build can continue it (its level exists here and, in the demo,
## belongs to the demo), else empty.
static func continuable_run(campaign: Campaign) -> Dictionary:
	var run: Dictionary = LevelLaunch.saved_run()
	if run.is_empty() or not campaign.playable(StringName(str(run.get("level", "")))):
		return {}
	return run
