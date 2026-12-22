class_name CreatureView
extends Node3D
## The look of one creature: its model and clips, a white flash on hits, fire while it
## burns, eyes that glow warm during a wind-up (art bible: warm means about to hurt), and
## a death that is a material event (straw burns, fur smokes) instead of a body.

const BLEND: float = 0.12
const LOOPS: Array[StringName] = [&"idle", &"move", &"run", &"burn"]
const OVERLAY: Shader = preload("res://assets/shaders/creature_overlay.gdshader")
const EYES_COLD: Color = Color(0.75, 0.86, 1.0)
const EYES_WARM: Color = Color(1.0, 0.55, 0.18)
const DEATH_HIDE_AT: float = 0.55
const DEATH_SHRINK: float = 0.3

var def: CreatureDef
var state: CreatureState
var dying: float = -1.0

var _model: Node3D
var _player: AnimationPlayer
var _overlay: ShaderMaterial
var _eyes: Array[StandardMaterial3D] = []
var _clip: StringName = &""
var _flash: float = 0.0
var _warm: float = 0.0
var _died_burning: bool = false


func setup(creature: CreatureState, model: PackedScene) -> void:
	state = creature
	def = creature.def
	_model = model.instantiate()
	add_child(_model)
	_player = NodeFind.animation_player(_model)
	if _player == null:
		push_error("Creature model %s has no AnimationPlayer" % def.id)
	else:
		for clip: StringName in LOOPS:
			if _player.has_animation(clip):
				_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_overlay = ShaderMaterial.new()
	_overlay.shader = OVERLAY
	_overlay.set_shader_parameter(&"seed", randf() * 10.0)
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node
		mesh_instance.material_overlay = _overlay
		_collect_eyes(mesh_instance)


## Plays a clip by name with a short blend; move clips follow the actual ground speed.
func animate(clip: StringName, speed: float) -> void:
	if _player == null:
		return
	if clip != _clip and _player.has_animation(clip):
		_clip = clip
		_player.play(clip, BLEND)
	if clip == &"move" or clip == &"burn":
		_player.speed_scale = clampf(speed / maxf(def.walk_speed, 0.1), 0.6, 1.6)
	elif clip == &"run":
		_player.speed_scale = clampf(speed / maxf(def.run_speed, 0.1), 0.6, 1.4)
	else:
		_player.speed_scale = 1.0


func hit_flash(amount: float) -> void:
	_flash = maxf(_flash, clampf(amount, 0.35, 1.0))


func set_warm_eyes(on: bool) -> void:
	_warm = 1.0 if on else 0.0


func start_death() -> void:
	if dying < 0.0:
		dying = 0.0
		_warm = 0.0
		_died_burning = state.burn_left > 0.0


## True once the material burst has replaced the body and the node can go.
func death_done() -> bool:
	return dying >= DEATH_HIDE_AT + DEATH_SHRINK


func is_hidden_by_burst() -> bool:
	return dying >= DEATH_HIDE_AT


func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	var burning: float = 1.0 if state.is_burning() or _died_burning else 0.0
	_overlay.set_shader_parameter(&"flash", _flash)
	_overlay.set_shader_parameter(&"burn", burning)
	for material: StandardMaterial3D in _eyes:
		material.emission = EYES_COLD.lerp(EYES_WARM, _warm)
		material.emission_energy_multiplier = lerpf(2.5, 6.0, _warm)
	if dying >= 0.0:
		dying += delta
		var shrink: float = clampf((dying - DEATH_HIDE_AT) / DEATH_SHRINK, 0.0, 1.0)
		_model.scale = Vector3.ONE * (1.0 - shrink * shrink)


func _collect_eyes(mesh_instance: MeshInstance3D) -> void:
	var mesh: Mesh = mesh_instance.mesh
	if mesh == null:
		return
	for surface: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		if material == null or not material.resource_name.contains("eyes"):
			continue
		if material is StandardMaterial3D:
			var own: StandardMaterial3D = material.duplicate()
			own.emission_enabled = true
			mesh_instance.set_surface_override_material(surface, own)
			_eyes.append(own)
