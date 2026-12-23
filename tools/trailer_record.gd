extends Node
## Records a level played by the bot for the trailer (docs/store.md): run with Godot's movie
## maker (`--write-movie`, fixed 60 fps) by tools\trailer_record.cmd, it starts the level as
## a new game on Shepherd with a fixed seed, lets BotPilot play and writes the moments worth
## cutting (kills, wards going live, burns, a creature's special moves) with the movie frame
## they were drawn on to out/trailer/<level>_events.json. tools/trailer.py cuts the trailer
## from those moments, so the cut does not depend on timings that a rule change can move.
##
## Run: tools\trailer_record.cmd res://content/levels/last_lantern.json [seconds]

const SETTINGS_PATH: String = "user://trailer_settings.cfg"
const SAVE_PATH: String = "user://trailer_save.json"
const OUT_DIR: String = "res://out/trailer"
## One seed for every recording, so a second recording of the same build plays the same.
const SEED: int = 1913

## Level file from --trailer=PATH.
var argument: String = ""

var _events: Array[Dictionary] = []
var _runner: LevelRunner


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Save.use_path(SAVE_PATH)
	# Captions are an accessibility aid; a trailer shows the sound itself.
	Settings.data.captions = false
	Settings.data.subtitles = false
	# The store page and the trailer are in English; other languages get their own later.
	Settings.data.language = "en"
	TranslationServer.set_locale("en")
	seed(SEED)
	LevelLaunch.start(argument, LevelLaunch.Mode.NEW)
	LevelLaunch.difficulty = DifficultyDef.Level.SHEPHERD
	get_tree().change_scene_to_file(LevelLaunch.SCENE)
	await get_tree().process_frame
	await get_tree().process_frame
	_runner = get_tree().current_scene as LevelRunner
	if _runner == null or _runner.data == null:
		push_error("TRAILER: the level %s did not start" % argument)
		get_tree().quit(1)
		return
	_listen()
	var pilot: BotPilot = BotPilot.new()
	pilot.start(_runner)
	_runner.add_child(pilot)
	var limit: float = float(DevTools.argument(DevTools.user_arguments(), "--seconds"))
	while not pilot.report.finished and (limit <= 0.0 or pilot.report.seconds < limit):
		if pilot.report.seconds >= BotPilot.GIVE_UP_SECONDS:
			break
		await get_tree().process_frame
	pilot.stop()
	_mark("end", "")
	var saved: bool = _write(String(_runner.data.id))
	print("TRAILER: %d moments, %.1f s of play" % [_events.size(), pilot.report.seconds])
	_runner.queue_free()
	await DevTools.settle_audio(get_tree())
	get_tree().quit(0 if saved else 1)


func _listen() -> void:
	_runner.loop.creature_happened.connect(_on_creature)
	_runner.loop.ward_happened.connect(
		func(event: WardEvent) -> void:
			match event.kind:
				WardEvent.Kind.LIVE:
					_mark("ward_live", "")
				WardEvent.Kind.IGNITED:
					_mark("ward_burn", "")
				WardEvent.Kind.ERASING:
					_mark("ward_erasing", "")
	)
	_runner.loop.weapon_fired.connect(
		func(event: WeaponEvent, _impacts: Array[HitInfo]) -> void:
			if event.kind == WeaponEvent.Kind.SHOT:
				var weapon: WeaponDef = _runner.session.weapons.current_def()
				_mark("shot", String(weapon.id) if weapon != null else "")
	)
	_runner.flow.checkpoint_reached.connect(func(id: StringName) -> void: _mark("checkpoint", id))


func _on_creature(event: CreatureEvent) -> void:
	var names: Dictionary[CreatureEvent.Kind, String] = {
		CreatureEvent.Kind.DIED: "kill",
		CreatureEvent.Kind.IGNITED: "burning",
		CreatureEvent.Kind.HOWL: "howl",
		CreatureEvent.Kind.EMERGED: "emerged",
		CreatureEvent.Kind.LEAPT: "leapt",
		CreatureEvent.Kind.STAGGERED: "staggered",
	}
	if not names.has(event.kind):
		return
	var body: CreatureBody = _runner.loop.body_of(event.creature_id)
	var kind: String = String(body.state.def.id) if body != null else ""
	_mark(names[event.kind], kind)


func _mark(kind: String, detail: String) -> void:
	_events.append({"frame": Engine.get_frames_drawn(), "kind": kind, "detail": detail})


func _write(level_id: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var path: String = "%s/%s_events.json" % [OUT_DIR, level_id]
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error(
			"TRAILER: cannot write %s: %s" % [path, error_string(FileAccess.get_open_error())]
		)
		return false
	file.store_string(JSON.stringify({"level": level_id, "fps": 60, "events": _events}, "\t"))
	file.close()
	return true
