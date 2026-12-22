class_name MenuScenery
extends Node3D
## The main menu background (art bible "Menus and motion"): a live shot of the first
## level's village at night with snow and lanterns. The camera never moves; only the world
## does (lantern flicker and swing, snow, wind).

const LEVEL: String = "res://content/levels/last_lantern.json"
const CAMERA_AT: Vector3 = Vector3(-2.4, 1.75, 16.5)
const CAMERA_LOOK: Vector3 = Vector3(-10.5, 2.2, 9.0)

var _wind: AudioStreamPlayer


func _ready() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	if data == null:
		return
	add_child(LevelBuilder.new().build(data))
	var camera: Camera3D = Camera3D.new()
	camera.fov = CameraRig.vertical_fov(Settings.data.fov)
	add_child(camera)
	camera.look_at_from_position(CAMERA_AT, CAMERA_LOOK)
	camera.make_current()
	_wind = AudioStreamPlayer.new()
	_wind.stream = load("res://assets/audio/sfx/wind.wav")
	_wind.bus = &"SFX"
	_wind.volume_db = -16.0
	add_child(_wind)
	_wind.play()
	var snow: SnowFall = SnowFall.new()
	snow.target = camera
	add_child(snow)
