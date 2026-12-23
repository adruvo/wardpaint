extends Node
## Builds a level from its layout and saves stills from named viewpoints, so the look of
## the level (houses, ornaments, light, fog) can be judged without playing.
##
## A scene (tools/level_preview.tscn) so the autoloads exist.
## Run: tools\level_preview.cmd res://content/levels/last_lantern.json [quality]
## Shots go to out/level/<level>/<view>.png. Views: the layout's "views" list when there is
## one, else a fixed set along the path. --only=a,b renders just those views.

const OUT_ROOT: String = "res://out/level"
const DEFAULT_VIEWS: Array[Dictionary] = [
	{"id": "shed", "at": [0, 1.6, 64.6], "look": [0, 1.4, 55]},
	{"id": "lane", "at": [0, 1.6, 50], "look": [0, 1.2, 38]},
	{"id": "threshold", "at": [0.5, 1.6, 42], "look": [-6, 1.5, 31]},
	{"id": "keeper_wall", "at": [-5, 1.6, 37.5], "look": [-9, 1.4, 33.7]},
	{"id": "painted_wall", "at": [-3, 1.7, 14], "look": [-11, 1.5, 10]},
	{"id": "gate", "at": [0, 1.6, 33], "look": [0, 1.2, 22]},
	{"id": "yard", "at": [2, 1.6, 20], "look": [-11, 2.0, 9]},
	{"id": "lodge", "at": [-2, 1.6, 14], "look": [10, 1.8, 7]},
	{"id": "bridge", "at": [0, 1.6, 0], "look": [0, 1.0, -14]},
	{"id": "pasture", "at": [0, 1.6, -14], "look": [0, 1.2, -46]},
	{"id": "exit", "at": [-3, 1.6, -40], "look": [1, 2.0, -50]},
]

var _level: String = ""
var _only: PackedStringArray = []
var _camera: Camera3D
var _world: LevelWorld


func _ready() -> void:
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--level="):
			_level = raw.substr(8)
		elif raw.begins_with("--only="):
			_only = raw.substr(7).split(",", false)
		elif raw.begins_with("--quality="):
			Settings.data.quality = int(raw.substr(10)) as SettingsData.Quality
	var data: LevelData = LevelData.load_file(_level)
	if data == null:
		get_tree().quit(1)
		return
	var started: int = Time.get_ticks_msec()
	_world = LevelBuilder.new().build(data)
	add_child(_world)
	print("level_preview: built in %d ms" % (Time.get_ticks_msec() - started))
	_camera = Camera3D.new()
	_camera.fov = CameraRig.vertical_fov(100.0)
	_camera.near = 0.05
	_camera.far = 400.0
	add_child(_camera)
	_run.call_deferred()


func _run() -> void:
	var folder: String = "%s/%s" % [OUT_ROOT, _world.data.id]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var views: Array[Dictionary] = _world.data.items("views")
	if views.is_empty():
		views = DEFAULT_VIEWS
	for view: Dictionary in views:
		if not _only.is_empty() and not _only.has(LevelData.text(view, "id")):
			continue
		var at: Vector3 = LevelData.vec3(view, "at")
		var look: Vector3 = LevelData.vec3(view, "look")
		at.y += _world.terrain.height_at(at.x, at.z)
		look.y += _world.terrain.height_at(look.x, look.z)
		_camera.global_position = at
		_camera.look_at(look)
		for frame: int in 12:
			await get_tree().process_frame
		var image: Image = get_viewport().get_texture().get_image()
		var path: String = "%s/%s.png" % [folder, LevelData.text(view, "id")]
		var error: Error = image.save_png(ProjectSettings.globalize_path(path))
		if error != OK:
			printerr("level_preview: cannot save %s: %s" % [path, error_string(error)])
	get_tree().quit(0)
