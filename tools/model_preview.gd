extends SceneTree
## Renders a model under the game's night light and saves every animation as a frame
## sequence, so a person can judge silhouettes and motion from contact sheets.
##
## Run: tools\model_preview.cmd res://assets/models/creatures/wolf.glb [creature|viewmodel|face]
## Frames go to out/models/<model>/<clip>/NN.png and a still to out/models/<model>/still.png.
## "creature" frames the model from a 3/4 front view at 6 m in moonlight with fog behind;
## "viewmodel" puts the model at a first person camera (100 degrees horizontal FOV); "face"
## looks at the creature's head from 1.4 m, as a player sees it at point blank.

const OUT_ROOT: String = "res://out/models"
const FRAMES_PER_SECOND: float = 20.0
const MOON: Color = Color("9fb8e0")
const SKY: Color = Color("0b0f1a")
const HORIZON: Color = Color("1a2540")
const SNOW: Color = Color("5c6e8c")

var _model_path: String = ""
var _mode: String = "creature"
var _camera: Camera3D
var _instance: Node3D


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for raw: String in arguments:
		if raw.begins_with("--model="):
			_model_path = raw.substr(8)
		elif raw.begins_with("--mode="):
			_mode = raw.substr(7)
	if _model_path.is_empty() or not ResourceLoader.exists(_model_path):
		printerr("model_preview: missing --model=res://... (%s)" % _model_path)
		quit(1)
		return
	_build_stage()
	_run.call_deferred()


func _build_stage() -> void:
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = HORIZON
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.fog_enabled = true
	environment.fog_light_color = HORIZON
	environment.fog_density = 0.03
	environment.glow_enabled = true
	environment.ssao_enabled = true
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.light_color = MOON
	moon.light_energy = 1.6
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-28.0, 150.0, 0.0)
	world.add_child(moon)
	var lantern: OmniLight3D = OmniLight3D.new()
	lantern.light_color = Color("ffb35c")
	lantern.light_energy = 1.4
	lantern.omni_range = 8.0
	lantern.position = Vector3(-2.5, 2.2, -1.5)
	world.add_child(lantern)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	ground.mesh = plane
	var snow: StandardMaterial3D = StandardMaterial3D.new()
	snow.albedo_color = SNOW.lightened(0.35)
	snow.roughness = 0.9
	ground.material_override = snow
	ground.visible = _mode != "viewmodel"
	world.add_child(ground)
	var scene: PackedScene = load(_model_path)
	_instance = scene.instantiate()
	world.add_child(_instance)
	if _mode == "viewmodel":
		# The game draws hands with the view model shader; the preview must show the same.
		ViewModelMaterials.apply(_instance)
	_camera = Camera3D.new()
	world.add_child(_camera)
	if _mode == "viewmodel":
		_camera.add_child(ViewModelLight.make())
	_camera.current = true


func _place_camera() -> void:
	if _mode == "viewmodel":
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = 100.0
		_camera.near = 0.02
		_camera.position = Vector3.ZERO
		return
	var height: float = _height_of(_instance)
	if _mode == "face":
		_camera.position = Vector3(0.25, height * 0.8, -1.4)
		_camera.look_at(Vector3(0.0, height * 0.78, 0.0))
		_camera.fov = 70.0
		return
	var distance: float = maxf(height * 2.6, 3.2)
	_camera.position = Vector3(distance * 0.55, height * 0.55, -distance * 0.85)
	_camera.look_at(Vector3(0.0, height * 0.45, 0.0))
	_camera.fov = 45.0


func _run() -> void:
	await process_frame
	_place_camera()
	var name: String = _model_path.get_file().get_basename()
	var folder: String = ProjectSettings.globalize_path(OUT_ROOT.path_join(name))
	DirAccess.make_dir_recursive_absolute(folder)
	FileAccess.open("res://out/.gdignore", FileAccess.WRITE).close()
	await _capture(folder.path_join("still.png"))
	var player: AnimationPlayer = _find_player(_instance)
	if player == null:
		print("model_preview: %s has no animations" % name)
		quit(0)
		return
	for clip: StringName in player.get_animation_list():
		var animation: Animation = player.get_animation(clip)
		var clip_folder: String = folder.path_join(String(clip))
		DirAccess.make_dir_recursive_absolute(clip_folder)
		player.play(clip)
		var frames: int = maxi(ceili(animation.length * FRAMES_PER_SECOND), 1)
		for frame: int in frames + 1:
			player.seek(minf(float(frame) / FRAMES_PER_SECOND, animation.length), true)
			await _capture(clip_folder.path_join("%02d.png" % frame))
		print("model_preview: %s/%s %d frames, %.2f s" % [name, clip, frames + 1, animation.length])
	quit(0)


func _capture(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var error: Error = image.save_png(path)
	if error != OK:
		printerr("model_preview: cannot save %s: %s" % [path, error_string(error)])


static func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		var player: AnimationPlayer = node
		return player
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_player(child)
		if found != null:
			return found
	return null


static func _height_of(node: Node) -> float:
	var top: float = 0.5
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = child
		var box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		top = maxf(top, box.end.y)
	return top
