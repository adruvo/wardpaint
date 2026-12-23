class_name CreatureView
extends Node3D
## The look of one creature: its model and clips, a short warm glint where a hit lands,
## fire while it burns, a cold blue rim while a knot ward holds it, eyes that glow warm
## during a wind-up (art bible: warm means about to hurt), and a death that is a material
## event (straw burns, fur smokes) instead of a body: the body is gone a fraction of a
## second after the burst starts. A bludička's light (its glow materials and the light it
## carries) takes the wisp colour of the palette, colour-safe or not; a creature inside its
## shield gets a rim of that light; the alpha's breath fogs at his head.

const BLEND: float = 0.12
const LOOPS: Array[StringName] = [&"idle", &"move", &"run", &"burn", &"pinned", &"leap", &"erase"]
const OVERLAY: Shader = preload("res://assets/shaders/creature_overlay.gdshader")
const EYES_COLD: Color = Color(0.75, 0.86, 1.0)
const EYES_WARM: Color = Color(1.0, 0.55, 0.18)
## Eyes glow but stay inside the tone mapper: two cold points, not white squares.
const EYES_COLD_ENERGY: float = 1.1
const EYES_WARM_ENERGY: float = 2.2
## The body collapses into its burst: from DEATH_SHRINK_FROM it shrinks towards its core
## (where the burst starts), and by DEATH_HIDE_AT it is gone.
const DEATH_SHRINK_FROM: float = 0.02
const DEATH_HIDE_AT: float = 0.1
## How long the glint of a hit lasts.
const FLASH_SECONDS: float = 0.09
## The carried light swells by this much during a wind-up.
const LIGHT_WINDUP: float = 1.8
const BREATH_BONE: String = "head"
## The muzzle's tip from the head bone, along the bone (the wolf rig, before scaling).
const BREATH_REACH: float = 0.45

## The socket materials without specular, shared by every creature of a kind.
static var _mattes: Dictionary[Material, StandardMaterial3D] = {}

var def: CreatureDef
var state: CreatureState
var dying: float = -1.0

var _model: Node3D
var _player: AnimationPlayer
## One overlay per mesh: a mesh whose cloth has holes cut by alpha gets its own, reading the
## same alpha, so a glint never fills the holes.
var _overlays: Array[ShaderMaterial] = []
var _eyes: Array[StandardMaterial3D] = []
var _clip: StringName = &""
var _flash: float = 0.0
var _warm: float = 0.0
var _bind: float = 0.0
var _slow: float = 1.0
var _died_burning: bool = false
var _glows: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _shield: float = 0.0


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
	var flicker_seed: float = randf() * 10.0
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node
		var overlay: ShaderMaterial = ShaderMaterial.new()
		overlay.shader = OVERLAY
		overlay.set_shader_parameter(&"seed", flicker_seed)
		var cutout: Texture2D = _cutout_of(mesh_instance)
		if cutout != null:
			overlay.set_shader_parameter(&"use_cutout", true)
			overlay.set_shader_parameter(&"cutout", cutout)
		mesh_instance.material_overlay = overlay
		_overlays.append(overlay)
		_prepare_surfaces(mesh_instance)
	if def.light_energy > 0.0:
		_light = OmniLight3D.new()
		_light.omni_range = def.light_range
		_light.light_energy = def.light_energy
		_light.position = Vector3.UP * def.core_height
		_light.shadow_enabled = false
		add_child(_light)
	if def.breath_fog:
		_breathe()


## Plays a clip by name with a short blend; move clips follow the actual ground speed.
## slow is the knot's hold (1 free); it shows as the blue rim, and the move clips slow with
## the ground speed it causes. Attack clips keep their pace: the rules' timings do too.
func animate(clip: StringName, speed: float, slow: float = 1.0) -> void:
	_slow = slow
	if _player == null:
		return
	if clip != _clip and _player.has_animation(clip):
		_clip = clip
		_player.play(clip, BLEND)
	if clip == &"move" or clip == &"burn":
		_player.speed_scale = clampf(speed / maxf(def.walk_speed, 0.1), 0.35, 1.6)
	elif clip == &"run":
		_player.speed_scale = clampf(speed / maxf(def.run_speed, 0.1), 0.35, 1.4)
	else:
		_player.speed_scale = 1.0


## A glint round the point that was hit (world space).
func hit_flash(amount: float, point: Vector3) -> void:
	_flash = maxf(_flash, clampf(amount, 0.35, 1.0))
	_set_overlays(&"hit_point", point)


## A hit the rules report without a point (a burn, a push): glints at the body's core,
## unless a weapon's glint is already showing.
func hurt_flash() -> void:
	if _flash <= 0.0:
		hit_flash(0.6, state.core())


func set_warm_eyes(on: bool) -> void:
	_warm = 1.0 if on else 0.0


func start_death() -> void:
	if dying < 0.0:
		dying = 0.0
		_warm = 0.0
		_died_burning = state.burn_left > 0.0


## True once the material burst has replaced the body and the node can go.
func death_done() -> bool:
	return dying >= DEATH_HIDE_AT


func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta / FLASH_SECONDS)
	var burning: float = 1.0 if state.is_burning() or _died_burning else 0.0
	_set_overlays(&"flash", _flash)
	_set_overlays(&"burn", burning)
	_bind = move_toward(_bind, 1.0 if _slow < 1.0 else 0.0, delta * 4.0)
	_set_overlays(&"bind", _bind)
	_shield = move_toward(_shield, 1.0 if state.shield < 1.0 else 0.0, delta * 3.0)
	_set_overlays(&"shield", _shield)
	_light_up()
	for material: StandardMaterial3D in _eyes:
		material.emission = EYES_COLD.lerp(EYES_WARM, _warm)
		material.emission_energy_multiplier = lerpf(EYES_COLD_ENERGY, EYES_WARM_ENERGY, _warm)
	if dying >= 0.0:
		dying += delta
		var shrink: float = clampf(
			(dying - DEATH_SHRINK_FROM) / (DEATH_HIDE_AT - DEATH_SHRINK_FROM), 0.0, 1.0
		)
		var left: float = (1.0 - shrink) * (1.0 - shrink)
		_model.scale = Vector3.ONE * maxf(left, 0.001)
		_model.position = Vector3.UP * def.core_height * (1.0 - left)
		_model.visible = shrink < 1.0


## The wisp's light in the palette's wisp colour (it follows the colour-safe setting),
## brighter while it winds up.
func _light_up() -> void:
	var wisp: Color = Palette.wisp()
	_set_overlays(&"shield_color", Vector3(wisp.r, wisp.g, wisp.b))
	for material: StandardMaterial3D in _glows:
		material.emission = wisp
	if _light != null:
		_light.light_color = wisp
		_light.light_energy = def.light_energy * lerpf(1.0, LIGHT_WINDUP, _warm)
		_light.visible = dying < 0.0


## Breath fog that puffs at the head bone, in the rhythm of the particles' cycle.
func _breathe() -> void:
	var found: Array[Node] = _model.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = found[0] as Skeleton3D if not found.is_empty() else null
	if skeleton == null or skeleton.find_bone(BREATH_BONE) < 0:
		push_error("Creature model %s has no %s bone for its breath" % [def.id, BREATH_BONE])
		return
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	attachment.bone_name = BREATH_BONE
	skeleton.add_child(attachment)
	var breath: GPUParticles3D = ParticleKit.make(ParticleKit.Kind.BREATH)
	breath.position = Vector3(0.0, BREATH_REACH, 0.0)
	attachment.add_child(breath)


func _set_overlays(parameter: StringName, value: Variant) -> void:
	for overlay: ShaderMaterial in _overlays:
		overlay.set_shader_parameter(parameter, value)


## The albedo texture of a mesh whose material cuts holes by alpha, or null.
static func _cutout_of(mesh_instance: MeshInstance3D) -> Texture2D:
	var mesh: Mesh = mesh_instance.mesh
	if mesh == null:
		return null
	for surface: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		if material is BaseMaterial3D:
			var base: BaseMaterial3D = material
			if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				return base.albedo_texture
	return null


## Eyes get their own material each (their glow follows this creature's wind-up); the dark
## sockets behind the bubák's rag lose their specular, which would otherwise catch a
## lantern and light the hole up brown.
func _prepare_surfaces(mesh_instance: MeshInstance3D) -> void:
	var mesh: Mesh = mesh_instance.mesh
	if mesh == null:
		return
	for surface: int in mesh.get_surface_count():
		var found: Material = mesh.surface_get_material(surface)
		if not found is StandardMaterial3D:
			continue
		var material: StandardMaterial3D = found
		if material.resource_name.contains("glow"):
			var lit: StandardMaterial3D = material.duplicate()
			lit.emission_enabled = true
			mesh_instance.set_surface_override_material(surface, lit)
			_glows.append(lit)
		elif material.resource_name.contains("eyes"):
			var own: StandardMaterial3D = material.duplicate()
			own.emission_enabled = true
			mesh_instance.set_surface_override_material(surface, own)
			_eyes.append(own)
		elif material.resource_name.contains("socket"):
			mesh_instance.set_surface_override_material(surface, _matte(material))


static func _matte(material: StandardMaterial3D) -> StandardMaterial3D:
	if not _mattes.has(material):
		var matte: StandardMaterial3D = material.duplicate()
		matte.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mattes[material] = matte
	return _mattes[material]
