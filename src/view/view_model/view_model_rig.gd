class_name ViewModelRig
extends Node3D
## The hands on screen: one model per weapon and the brush, each with its clips. Follows
## the weapon state (lower, raise, ready), plays fire and swing clips on events, the paint
## clip while a ward is painted, and adds sway, bob and a landing dip by the settings.

const MODELS: Dictionary[StringName, String] = {
	&"axe": "res://assets/models/viewmodels/axe.glb",
	&"shotgun": "res://assets/models/viewmodels/shotgun.glb",
	&"brush": "res://assets/models/viewmodels/brush.glb",
}
const LOOPS: Array[StringName] = [&"idle"]
const SWAY_ANGLE: float = 0.9
const BOB_SIDE: float = 0.012
const BOB_UP: float = 0.008

var session: Session
var motor: PlayerMotor
var sampler: InputSampler
var muzzle: MuzzleFlash

var _models: Dictionary[StringName, Node3D] = {}
var _players: Dictionary[StringName, AnimationPlayer] = {}
var _shown: StringName = &""
var _painting: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _dip: float = 0.0


func _ready() -> void:
	for id: StringName in MODELS:
		var scene: PackedScene = load(MODELS[id])
		if scene == null:
			push_error("Missing view model %s" % MODELS[id])
			continue
		var model: Node3D = scene.instantiate()
		model.visible = false
		add_child(model)
		ViewModelMaterials.apply(model)
		_models[id] = model
		var player: AnimationPlayer = NodeFind.animation_player(model)
		if player != null:
			_players[id] = player
			for clip: StringName in LOOPS:
				if player.has_animation(clip):
					player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	add_child(ViewModelLight.make())
	muzzle = MuzzleFlash.new()
	var shotgun: Node3D = _models.get(&"shotgun", null)
	var anchor: Node = shotgun.find_child("muzzle", true, false) if shotgun != null else null
	if anchor == null:
		push_error("Shotgun view model has no muzzle node")
		add_child(muzzle)
	else:
		anchor.add_child(muzzle)


func bind(level_session: Session, player_motor: PlayerMotor, input_sampler: InputSampler) -> void:
	session = level_session
	motor = player_motor
	sampler = input_sampler


func on_weapon(event: WeaponEvent) -> void:
	match event.kind:
		WeaponEvent.Kind.SHOT:
			_play(event.weapon.id, &"fire", 0.0)
			muzzle.fire()
		WeaponEvent.Kind.SWING:
			_play(event.weapon.id, &"swing_b" if event.combo == 1 else &"swing_a", 0.0)
		WeaponEvent.Kind.LOWERED:
			_show(session.weapons.current)
			_play(session.weapons.current, &"raise", 0.0)


## The brush comes up and paints; the weapon drops out of sight meanwhile.
func paint(seconds: float) -> void:
	_painting = seconds
	_show(&"brush")
	_play(&"brush", &"paint", 0.0)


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
	rotation = Vector3(
		clampf(-_sway.y, -1.0, 1.0) * deg_to_rad(SWAY_ANGLE),
		clampf(-_sway.x, -1.0, 1.0) * deg_to_rad(SWAY_ANGLE),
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
