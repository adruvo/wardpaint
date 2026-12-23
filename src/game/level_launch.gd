class_name LevelLaunch
extends RefCounted
## What the next level scene should start: which level, whether it is a new campaign
## run, a run continued from its checkpoint, or a time trial, and on which difficulty a new
## one starts (a continued run keeps its own).

enum Mode { NEW, CONTINUE, TIME_TRIAL }

const SCENE: String = "res://src/game/level.tscn"
const FIRST_LEVEL: String = "res://content/levels/last_lantern.json"
## Time trials use one seed, so every attempt meets the same rolls (gdd "Time trial").
const TIME_TRIAL_SEED: int = 1913

static var level_path: String = FIRST_LEVEL
static var mode: Mode = Mode.NEW
static var difficulty: int = 1


static func start(path: String, launch_mode: Mode) -> void:
	level_path = path
	mode = launch_mode


## The checkpoint of an unfinished run in the save, empty when there is none.
static func saved_run() -> Dictionary:
	var run: Variant = Save.data.get("run", {})
	if run is Dictionary:
		var data: Dictionary = run
		if data.has("level") and data.has("checkpoint"):
			return data
	return {}


## Whether the level was finished once in the campaign (unlocks its time trial).
static func finished(level_id: StringName) -> bool:
	var levels: Variant = Save.data.get("levels", {})
	if not levels is Dictionary:
		return false
	var records: Dictionary = levels
	var record: Variant = records.get(String(level_id), {})
	if record is Dictionary:
		var data: Dictionary = record
		return data.get("finished", false) == true
	return false
