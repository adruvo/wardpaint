class_name MenuScenery
extends Node3D
## The main menu background (art bible "Menus and motion"): a composed shot of a painted
## village at night, its own layout in content/menu/backdrop.json so changes to the levels
## never break the frame. Ornamented houses lit by lanterns, snow, the moon, and a bubák
## standing still between the houses. The camera never moves; only the world does (lantern
## flicker, snow, the creature's breathing idle, wind).

const BACKDROP: String = "res://content/menu/backdrop.json"

var _wind: AudioStreamPlayer


func _ready() -> void:
	var data: LevelData = LevelData.load_file(BACKDROP)
	if data == null:
		return
	var world: LevelWorld = LevelBuilder.new().build(data)
	add_child(world)
	var shot: Dictionary = data.section("camera")
	var camera: Camera3D = Camera3D.new()
	# A fixed lens: the frame is composed, so it ignores the player's field of view.
	camera.fov = LevelData.num(shot, "fov", 44.0)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(camera)
	camera.look_at_from_position(LevelData.vec3(shot, "at"), LevelData.vec3(shot, "look"))
	camera.make_current()
	_creature(data.section("creature"), world.terrain)
	_wind = AudioStreamPlayer.new()
	_wind.stream = load("res://assets/audio/sfx/wind.wav")
	_wind.bus = &"SFX"
	_wind.volume_db = -16.0
	add_child(_wind)
	_wind.play()
	var snow: SnowFall = SnowFall.new()
	snow.target = camera
	add_child(snow)


## The creature of the shot, standing on the ground and playing its idle clip in a loop.
func _creature(entry: Dictionary, terrain: Terrain) -> void:
	var path: String = LevelData.text(entry, "scene")
	if path.is_empty():
		return
	var scene: PackedScene = load(path)
	if scene == null:
		push_error("Menu creature %s cannot be loaded" % path)
		return
	var model: Node3D = scene.instantiate()
	var at: Vector3 = LevelData.vec3(entry, "at")
	model.position = Vector3(at.x, terrain.height_at(at.x, at.z), at.z)
	model.rotation.y = deg_to_rad(LevelData.num(entry, "yaw", 0.0))
	add_child(model)
	var player: AnimationPlayer = NodeFind.animation_player(model)
	var clip: StringName = StringName(LevelData.text(entry, "clip", "idle"))
	if player == null or not player.has_animation(clip):
		push_error("Menu creature %s has no clip %s" % [path, clip])
		return
	player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(clip)
