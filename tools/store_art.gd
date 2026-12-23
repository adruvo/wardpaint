extends Node
## Renders the raw pictures of the store page art from the game itself (docs/store.md):
## for each composition of tools/store/compositions.json it opens the level, stops the rules,
## poses creatures, paints live wards and renders the scene from a free camera into a
## viewport of each size the composition is used at. The pictures carry no text;
## tools/store_art.py lays the logo over them and writes the finished capsules to store/.
##
## Run: tools\store_art.cmd [composition,composition]   (a real window, about a minute each)

const COMPOSITIONS: String = "res://tools/store/compositions.json"
const OUT_DIR: String = "res://out/store/raw"
const SETTINGS_PATH: String = "user://store_settings.cfg"
const SAVE_PATH: String = "user://store_save.json"
## Everything but the view model layer (ViewModelMaterials puts hands and guns on layer 2).
const WORLD_LAYERS: int = 0xFFFFF & ~(1 << 1)
const SETTLE_FRAMES: int = 40

## "1" for all compositions, or a comma list of composition ids.
var argument: String = "1"

var _failed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Save.use_path(SAVE_PATH)
	Settings.data.quality = SettingsData.Quality.ULTRA
	Settings.data.captions = false
	Settings.data.subtitles = false
	# The store page and the trailer are in English; other languages get their own later.
	Settings.data.language = "en"
	TranslationServer.set_locale("en")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var compositions: Array = _load_compositions()
	var wanted: PackedStringArray = argument.split(",", false) if argument != "1" else []
	for entry: Variant in compositions:
		if not entry is Dictionary:
			_fail("a composition is not an object")
			continue
		var composition: Dictionary = entry
		if not wanted.is_empty() and not wanted.has(LevelData.text(composition, "id")):
			continue
		await _render(composition)
	print("STORE ART %s" % ("FAILED" if _failed else "OK"))
	await DevTools.settle_audio(get_tree())
	get_tree().quit(1 if _failed else 0)


func _load_compositions() -> Array:
	var text: String = FileAccess.get_file_as_string(COMPOSITIONS)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		_fail("cannot read %s" % COMPOSITIONS)
		return []
	var root: Dictionary = parsed
	var list: Variant = root.get("compositions", [])
	return list if list is Array else []


func _render(composition: Dictionary) -> void:
	var id: String = LevelData.text(composition, "id")
	LevelLaunch.start(LevelData.text(composition, "level"), LevelLaunch.Mode.NEW)
	LevelLaunch.difficulty = DifficultyDef.Level.SHEPHERD
	get_tree().change_scene_to_file(LevelLaunch.SCENE)
	var runner: LevelRunner = await _runner()
	if runner == null:
		_fail("%s: the level did not start" % id)
		return
	runner.loop.clear_creatures()
	await _frames(3)
	runner.loop.running = false
	runner.hud.visible = false
	var surface: Callable = func(x: float, z: float) -> float:
		return runner.world.terrain.height_at(x, z)
	_pose_creatures(runner, composition, surface)
	_paint_wards(runner, composition, surface)
	var camera_at: Vector3 = _grounded(LevelData.vec3(composition, "at"), surface)
	var look: Vector3 = _grounded(LevelData.vec3(composition, "look"), surface)
	# The player stands near the camera, so lights, fog and snow that follow them are there.
	var floor_y: float = surface.call(camera_at.x, camera_at.z)
	runner.player.teleport(Vector3(camera_at.x, floor_y + 0.1, camera_at.z))
	await _frames(SETTLE_FRAMES)
	for size: Variant in composition.get("sizes", []):
		var pair: Array = size if size is Array else []
		if pair.size() != 2:
			_fail("%s: a size is not [w, h]" % id)
			continue
		var width: float = pair[0]
		var height: float = pair[1]
		await _shoot(id, Vector2i(int(width), int(height)), camera_at, look, composition)


func _pose_creatures(runner: LevelRunner, composition: Dictionary, surface: Callable) -> void:
	for entry: Dictionary in LevelData.list(composition, "creatures"):
		var at: Vector3 = _grounded(LevelData.vec3(entry, "at"), surface)
		var facing: Vector3 = LevelData.vec3(entry, "facing", Vector3.FORWARD).normalized()
		var state: CreatureState = runner.loop.spawn(
			StringName(LevelData.text(entry, "kind")), at, facing
		)
		if state == null:
			_fail("cannot spawn %s" % LevelData.text(entry, "kind"))
			continue
		state.inside = false
		var body: CreatureBody = runner.loop.body_of(state.id)
		body.view.visible = true
		var clip: String = LevelData.text(entry, "clip")
		body.view.animate(StringName(clip if not clip.is_empty() else "idle"), 0.0)
		body.view.set_warm_eyes(LevelData.flag(entry, "warm_eyes", false))


func _paint_wards(runner: LevelRunner, composition: Dictionary, surface: Callable) -> void:
	var field: WardField = runner.session.wards
	for entry: Dictionary in LevelData.list(composition, "wards"):
		var def: WardDef = field.defs.get(StringName(LevelData.text(entry, "ward")), null)
		if def == null:
			_fail("unknown ward %s" % LevelData.text(entry, "ward"))
			continue
		var at: Vector3 = _grounded(LevelData.vec3(entry, "at"), surface)
		var normal: Vector3 = LevelData.vec3(entry, "normal")
		if normal == Vector3.ZERO:
			normal = Vector3.UP
		var aim: Vector3 = LevelData.vec3(entry, "aim")
		var event: WardEvent = field.place(
			def, at, normal.normalized(), aim if aim != Vector3.ZERO else Vector3.FORWARD
		)
		runner.loop.ward_happened.emit(event)


## A picture of the scene from the composition's camera at one size, through a viewport
## that shares the level's world.
func _shoot(
	id: String, size: Vector2i, at: Vector3, look: Vector3, composition: Dictionary
) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	var camera: Camera3D = Camera3D.new()
	camera.cull_mask = WORLD_LAYERS
	camera.near = 0.05
	camera.far = 500.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = LevelData.num(composition, "fov", 50.0)
	# A wide picture (library hero, header) keeps the subject by widening, not cropping.
	if float(size.x) / float(size.y) > 2.2:
		camera.fov = LevelData.num(composition, "wide_fov", camera.fov * 0.62)
	viewport.add_child(camera)
	add_child(viewport)
	camera.global_position = at
	camera.look_at(look)
	camera.current = true
	await _frames(12)
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var file: String = "%s/%s_%dx%d.png" % [OUT_DIR, id, size.x, size.y]
	var error: Error = image.save_png(ProjectSettings.globalize_path(file))
	if error != OK:
		_fail("cannot save %s: %s" % [file, error_string(error)])
	else:
		print("store_art: %s" % file)
	viewport.queue_free()
	await _frames(2)


static func _grounded(point: Vector3, surface: Callable) -> Vector3:
	var ground: float = surface.call(point.x, point.z)
	return Vector3(point.x, ground + point.y, point.z)


func _runner() -> LevelRunner:
	for frame: int in 600:
		await get_tree().process_frame
		var runner: LevelRunner = get_tree().current_scene as LevelRunner
		if runner != null and runner.loop != null:
			return runner
	return null


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _fail(message: String) -> void:
	_failed = true
	push_error("STORE ART: %s" % message)
