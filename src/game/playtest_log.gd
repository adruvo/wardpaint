class_name PlaytestLog
extends Node
## The session log of an outside playtest (docs/playtest.md). Only when the game is started
## with "-- --playtest": every level start, checkpoint, death (where and from what), secret,
## finish and quit is written as one JSON line to user://playtest/session_<time>.jsonl, with
## the seconds of real time since the game started. Nothing leaves the machine; the player
## sends the file by hand. tools/playtest_report.py turns many files into the numbers the
## kit asks for (median play time, share of players who finish level 1, where they die).

const FLAG: String = "--playtest"
const FOLDER: String = "user://playtest"
## The main menu scene's root node (src/ui/main_menu/main_menu.tscn).
const MENU_NAME: StringName = &"MainMenu"

var path: String = ""

var _file: FileAccess
var _started_msec: int = 0
var _runner: LevelRunner


## True when the player started the game for a playtest.
static func requested(arguments: PackedStringArray) -> bool:
	return not DevTools.argument(arguments, FLAG).is_empty()


## One line of the log: the event, the seconds since the game started and its fields.
static func line(event: String, seconds: float, fields: Dictionary) -> String:
	var entry: Dictionary = {"event": event, "t": snappedf(seconds, 0.1)}
	entry.merge(fields)
	return JSON.stringify(entry)


## Opens a new log file in a folder (user://playtest in the game, a temp folder in tests).
func open_in(folder: String, stamp: String) -> bool:
	var error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if error != OK:
		push_error("PlaytestLog: cannot make %s: %s" % [folder, error_string(error)])
		return false
	path = "%s/session_%s.jsonl" % [folder, stamp]
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error(
			"PlaytestLog: cannot open %s: %s" % [path, error_string(FileAccess.get_open_error())]
		)
		return false
	_started_msec = Time.get_ticks_msec()
	write(
		"session_start",
		{
			"version": GameConfig.version(),
			"demo": Platform.entitlements.is_demo(),
			"os": OS.get_name(),
			"screen":
			"%dx%d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
			"quality": Settings.data.quality,
		}
	)
	return true


func write(event: String, fields: Dictionary = {}) -> void:
	if _file == null:
		return
	var seconds: float = float(Time.get_ticks_msec() - _started_msec) / 1000.0
	_file.store_line(line(event, seconds, fields))
	_file.flush()


func _ready() -> void:
	if _file == null:
		var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
		open_in(FOLDER, stamp)
	get_tree().node_added.connect(_on_node_added)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _file != null:
			_level_left("closed")
			write("session_end")
			_file.close()
			_file = null


func _on_node_added(node: Node) -> void:
	if node is LevelRunner:
		var runner: LevelRunner = node
		runner.ready.connect(_watch.bind(runner), CONNECT_ONE_SHOT)
	elif node.name == MENU_NAME and node.get_parent() == get_tree().root:
		_level_left("menu")


## Follows one level from its start: the runner has built its rules when it is ready.
func _watch(runner: LevelRunner) -> void:
	if runner.data == null or runner.loop == null:
		return
	_runner = runner
	var level: String = String(runner.data.id)
	write(
		"level_start",
		{
			"level": level,
			"difficulty": runner.session.difficulty.level,
			"trial": runner.time_trial,
			"checkpoint": String(runner.session.run.checkpoint),
		}
	)
	runner.loop.player_died.connect(func() -> void: write("death", _where(runner)))
	runner.flow.checkpoint_reached.connect(
		func(id: StringName) -> void:
			write("checkpoint", {"level": level, "checkpoint": String(id), "run_s": _run_s(runner)})
	)
	runner.flow.secret_found.connect(
		func(id: StringName, _where_found: Vector3) -> void:
			write("secret", {"level": level, "secret": String(id)})
	)
	runner.flow.exit_reached.connect(
		func() -> void:
			write(
				"level_finish",
				{
					"level": level,
					"run_s": _run_s(runner),
					"deaths": runner.session.run.deaths,
					"kills": runner.session.run.kills,
					"secrets": runner.session.run.secrets.size(),
				}
			)
			_runner = null
	)


func _level_left(how: String) -> void:
	if _runner == null or not is_instance_valid(_runner):
		_runner = null
		return
	var fields: Dictionary = _where(_runner)
	fields["how"] = how
	write("level_quit", fields)
	_runner = null


func _where(runner: LevelRunner) -> Dictionary:
	var at: Vector3 = runner.player.global_position
	return {
		"level": String(runner.data.id),
		"checkpoint": String(runner.session.run.checkpoint),
		"at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)],
		"run_s": _run_s(runner),
	}


static func _run_s(runner: LevelRunner) -> float:
	return snappedf(runner.session.run.elapsed, 0.1)
