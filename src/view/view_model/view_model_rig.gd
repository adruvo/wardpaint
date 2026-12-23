class_name ViewModelRig
extends Node3D
## The hands on screen: one model per weapon (its WeaponDef names the file) and the brush,
## each with its clips. Follows the weapon state (lower, raise, ready), plays fire and swing
## clips on events, the nail crank's spin up, crank loop and run down, the paint clip while
## a ward is painted, and adds sway, bob and a landing dip by the settings.

const BRUSH: StringName = &"brush"
const BRUSH_MODEL: String = "res://assets/models/viewmodels/brush.glb"
const LOOPS: Array[StringName] = [&"idle", &"crank"]
const SWAY_ANGLE: float = 0.9
const BOB_SIDE: float = 0.012
const BOB_UP: float = 0.008
## Narrower screens than 16:9 (the Deck's 16:10) bring the right edge closer to the middle;
## the hands turn this many degrees right per unit of aspect below 16:9 to keep the centre
## third clear. Wider screens keep the 16:9 place.
const ASPECT_TURN: float = 14.0

var session: Session
var motor: PlayerMotor
var sampler: InputSampler

var _models: Dictionary[StringName, Node3D] = {}
var _players: Dictionary[StringName, AnimationPlayer] = {}
var _muzzles: Dictionary[StringName, Node3D] = {}
var _flashes: Dictionary[StringName, MuzzleFlash] = {}
var _shown: StringName = &""
var _painting: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _dip: float = 0.0


func _ready() -> void:
	for def: WeaponDef in ContentLibrary.weapons():
		_add_model(def.id, def.view_model, def.view_turn_degrees, def.view_offset)
		_add_muzzle(def)
	_add_model(BRUSH, BRUSH_MODEL, Vector3.ZERO, Vector3.ZERO)
	add_child(ViewModelLight.make())


func bind(level_session: Session, player_motor: PlayerMotor, input_sampler: InputSampler) -> void:
	session = level_session
	motor = player_motor
	sampler = input_sampler


## Where the shot leaves the weapon in hand (smoke, tracers, projectiles start there): the
## world point that the camera sees where the muzzle is drawn. The view model is drawn with
## its own narrower FOV, which spreads it out from the centre of the screen by `zoom()`; a
## point at the same depth spread the same way lines up with the drawn muzzle.
func muzzle_position() -> Vector3:
	var anchor: Node3D = _muzzles.get(_shown, null)
	var camera: Camera3D = get_parent() as Camera3D
	if anchor == null or camera == null:
		return global_position + global_basis * Vector3(0.12, -0.12, -0.6)
	var local: Vector3 = camera.global_transform.affine_inverse() * anchor.global_position
	var zoom: float = zoom()
	return camera.global_transform * Vector3(local.x * zoom, local.y * zoom, local.z)


## How much larger the view model is drawn than the world camera would draw it.
func zoom() -> float:
	var camera: Camera3D = get_parent() as Camera3D
	if camera == null:
		return 1.0
	return (
		tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(ViewModelMaterials.VERTICAL_FOV) * 0.5)
	)


func on_weapon(event: WeaponEvent) -> void:
	var id: StringName = event.weapon.id if event.weapon != null else &""
	match event.kind:
		WeaponEvent.Kind.SHOT:
			if event.weapon.spin_up_seconds <= 0.0:
				_play(id, &"fire", 0.0)
			var flash: MuzzleFlash = _flashes.get(id, null)
			if flash != null:
				_place_flash(flash)
				flash.fire()
		WeaponEvent.Kind.SWING:
			_play(id, &"swing_b" if event.combo == 1 else &"swing_a", 0.0)
		WeaponEvent.Kind.SPIN_START:
			_play(id, &"spin_up", 0.0)
			_queue(id, &"crank")
		WeaponEvent.Kind.SPIN_STOP:
			var player: AnimationPlayer = _players.get(id, null)
			if player != null:
				player.clear_queue()
			_play(id, &"spin_down", 0.08)
		WeaponEvent.Kind.LOWERED:
			_show(session.weapons.current)
			_play(session.weapons.current, &"raise", 0.0)


## The brush comes up and paints; the weapon drops out of sight meanwhile.
func paint(seconds: float) -> void:
	_painting = seconds
	_show(BRUSH)
	_play(BRUSH, &"paint", 0.0)


func land(fall_speed: float) -> void:
	if Settings.data.landing_dip and fall_speed > 4.0:
		_dip = clampf((fall_speed - 4.0) / 14.0, 0.2, 1.0) * 0.05


func _process(delta: float) -> void:
	if session == null:
		return
	var weapons: WeaponState = session.weapons
	if _painting > 0.0:
		_painting -= delta
		if _painting <= 0.0:
			_show(weapons.current)
			_play(weapons.current, &"raise", 0.0)
	elif _shown != weapons.current and weapons.current != &"":
		_show(weapons.current)
		_play(weapons.current, &"raise", 0.0)
	if weapons.phase == WeaponState.Phase.LOWERING:
		_play(_shown, &"lower", -1.0)
	_idle_when_done()
	_move(delta)
	var flash: MuzzleFlash = _flashes.get(_shown, null)
	if flash != null and flash.burning():
		_place_flash(flash)


## The model inside a frame that turns it round the eye, then shifted (WeaponDef).
func _add_model(id: StringName, path: String, turn_degrees: Vector3, offset: Vector3) -> void:
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if scene == null:
		push_error("Missing view model %s" % path)
		return
	var frame: Node3D = Node3D.new()
	frame.name = "Frame_%s" % id
	frame.rotation_degrees = turn_degrees
	frame.visible = false
	add_child(frame)
	var model: Node3D = scene.instantiate()
	model.position = offset
	frame.add_child(model)
	ViewModelMaterials.apply(model)
	_models[id] = frame
	var player: AnimationPlayer = NodeFind.animation_player(model)
	if player == null:
		push_error("View model %s has no AnimationPlayer" % path)
		return
	_players[id] = player
	for clip: StringName in LOOPS:
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


## Every ranged weapon names where its shot leaves (a "muzzle" node: the bore, or the
## sling's pouch); the ones that burn powder also get a flash there.
func _add_muzzle(def: WeaponDef) -> void:
	if def.fire_kind == WeaponDef.FireKind.MELEE or not _models.has(def.id):
		return
	var anchor: Node3D = _models[def.id].find_child("muzzle", true, false) as Node3D
	if anchor == null:
		push_error("View model of %s has no muzzle node" % def.id)
		return
	_muzzles[def.id] = anchor
	if def.muzzle_flash <= 0.0:
		return
	var flash: MuzzleFlash = MuzzleFlash.new()
	flash.size = def.muzzle_flash
	flash.top_level = true
	add_child(flash)
	_flashes[def.id] = flash


## The flash where the muzzle is drawn, as large as the drawn gun would show it.
func _place_flash(flash: MuzzleFlash) -> void:
	flash.global_position = muzzle_position()
	flash.scale = Vector3.ONE * zoom()


func _idle_when_done() -> void:
	var player: AnimationPlayer = _players.get(_shown, null)
	if player == null:
		return
	if not player.is_playing() and player.has_animation(&"idle"):
		player.play(&"idle", 0.15)


func _move(delta: float) -> void:
	var amount: float = Settings.data.weapon_sway
	_sway = _sway.lerp(sampler.look_delta * 60.0 * amount, 1.0 - exp(-12.0 * delta))
	var speed: float = motor.horizontal_speed() if motor.grounded else 0.0
	var share: float = clampf(speed / motor.def.top_speed, 0.0, 1.0) * amount
	_bob_phase += delta * TAU * 1.9 * clampf(speed / motor.def.top_speed, 0.3, 1.2)
	_dip = move_toward(_dip, 0.0, delta * 0.35)
	position = Vector3(
		sin(_bob_phase) * BOB_SIDE * share, -absf(cos(_bob_phase)) * BOB_UP * share - _dip, 0.0
	)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = screen.x / maxf(screen.y, 1.0)
	var narrow: float = minf(aspect - 16.0 / 9.0, 0.0) * deg_to_rad(ASPECT_TURN)
	rotation = Vector3(
		clampf(-_sway.y, -1.0, 1.0) * deg_to_rad(SWAY_ANGLE),
		clampf(-_sway.x, -1.0, 1.0) * deg_to_rad(SWAY_ANGLE) + narrow,
		0.0
	)


func _show(id: StringName) -> void:
	if id == _shown:
		return
	for key: StringName in _models:
		_models[key].visible = key == id
	_shown = id


## Plays a clip from the start (blend 0) or keeps it when it is already playing (-1).
func _play(id: StringName, clip: StringName, blend: float) -> void:
	var player: AnimationPlayer = _players.get(id, null)
	if player == null or not player.has_animation(clip):
		return
	if blend < 0.0 and player.current_animation == clip:
		return
	player.play(clip, maxf(blend, 0.0))
	if blend >= 0.0:
		player.seek(0.0, true)


## A clip that follows the one playing now (the crank loop after its spin up).
func _queue(id: StringName, clip: StringName) -> void:
	var player: AnimationPlayer = _players.get(id, null)
	if player != null and player.has_animation(clip):
		player.queue(clip)
