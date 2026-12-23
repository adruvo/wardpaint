class_name RichPresence
extends RefCounted
## What friends see next to the player's name (docs/release.md "Rich presence"). Steam
## shows the localised token named by steam_display (ci/steam/rich_presence_*.vdf, made
## from locale/strings.csv by tools\rich_presence_tokens.cmd) with the chapter and level
## filled in; "status" carries the same line in the game's own language for other views.

const DISPLAY: String = "steam_display"
const MENU: String = "#Menu"
const CAMPAIGN: String = "#Campaign"
const TIME_TRIAL: String = "#TimeTrial"
const LEVEL: String = "#Level"
## Steam token of a level's name: "#Level_" + level id.
const LEVEL_TOKEN: String = "#Level_%s"


static func menu(backend: PlatformBackend) -> void:
	_show(backend, MENU, {}, TranslationServer.translate("PRESENCE_MENU"))


## A level is being played: "Chapter 1 - The Last Lantern", "Time trial - The Last
## Lantern", or the level's name alone outside the campaign (the proving yard).
static func level(
	backend: PlatformBackend, level_id: StringName, name_key: String, time_trial: bool
) -> void:
	var level_name: String = TranslationServer.translate(name_key)
	var chapter: ChapterDef = ContentLibrary.chapter_of(level_id)
	var params: Dictionary[String, String] = {"level": String(level_id)}
	if time_trial:
		var trial: String = TranslationServer.translate("PRESENCE_TIME_TRIAL")
		_show(backend, TIME_TRIAL, params, trial.format({"level": level_name}))
	elif chapter != null:
		params["chapter"] = str(chapter.number)
		var line: String = TranslationServer.translate("PRESENCE_CAMPAIGN")
		_show(
			backend, CAMPAIGN, params, line.format({"chapter": chapter.number, "level": level_name})
		)
	else:
		_show(backend, LEVEL, params, level_name)


## Every level that can show in rich presence (the campaign's and the files in
## content/levels) with its name key, for the token files.
static func level_names() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	for chapter: ChapterDef in ContentLibrary.chapters():
		for level_id: StringName in chapter.levels:
			result[String(level_id)] = chapter.name_key_of(level_id)
	var folder: String = "res://content/levels"
	for file: String in ResourceLoader.list_directory(folder):
		if not file.ends_with(".json"):
			continue
		var data: LevelData = LevelData.load_file(folder.path_join(file))
		if data != null and data.name_key != "":
			result[String(data.id)] = data.name_key
	return result


static func _show(
	backend: PlatformBackend, token: String, params: Dictionary[String, String], status: String
) -> void:
	backend.clear_rich_presence()
	for key: String in params:
		backend.set_rich_presence(key, params[key])
	backend.set_rich_presence("status", status)
	if not backend.set_rich_presence(DISPLAY, token):
		push_warning("Rich presence %s not accepted by %s" % [token, backend.backend_name()])
