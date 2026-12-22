class_name CameraRig
extends Node3D
## The player's eyes. Follows the capsule's interpolated position at eye height, turns with
## the look input every rendered frame, and adds only what the settings allow: head bob
## (default 30 %), a landing dip, and the small recoil pitch kick that fully recovers. No
## shake on shots (art bible rule 5).

const BOB_RATE: float = 1.9
const BOB_HEIGHT: float = 0.035
const DIP_DEPTH: float = 0.09
const DIP_RECOVER: float = 7.0
const EYE_SMOOTH: float = 14.0

var camera: Camera3D
var player: PlayerBody
var sampler: InputSampler

var _eye_height: float = 1.6
var _bob_phase: float = 0.0
var _bob: float = 0.0
var _dip: float = 0.0
var _kick: float = 0.0
var _kick_rate: float = 0.0


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 400.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(camera)


func follow(body: PlayerBody, input_sampler: InputSampler) -> void:
	player = body
	sampler = input_sampler
	_eye_height = player.motor.eye_height()
	camera.current = true


## Landing from a fall: a dip that grows with the fall speed.
func land(fall_speed: float) -> void:
	if not Settings.data.landing_dip or fall_speed < 4.0:
		return
	_dip = maxf(_dip, clampf((fall_speed - 4.0) / 14.0, 0.15, 1.0) * DIP_DEPTH)


## Recoil of a shot: a pitch kick in degrees that recovers over the given seconds.
func kick(degrees: float, recover_seconds: float) -> void:
	if not Settings.data.recoil_kick or Juice.reduced_motion:
		return
	_kick = deg_to_rad(degrees)
	_kick_rate = _kick / maxf(recover_seconds, 0.01)


## Vertical field of view for a horizontal one at 16:9 (Hor+: wider screens see more).
static func vertical_fov(horizontal_degrees: float) -> float:
	var half: float = deg_to_rad(horizontal_degrees) * 0.5
	return rad_to_deg(2.0 * atan(tan(half) * 9.0 / 16.0))


func _process(delta: float) -> void:
	if player == null:
		return
	camera.fov = vertical_fov(Settings.data.fov)
	_eye_height = lerpf(_eye_height, player.motor.eye_height(), 1.0 - exp(-EYE_SMOOTH * delta))
	var speed: float = player.motor.horizontal_speed() if player.motor.grounded else 0.0
	var share: float = clampf(speed / player.motor.def.top_speed, 0.0, 1.0)
	var bob_amount: float = Settings.data.head_bob * share
	if player.motor.sliding:
		bob_amount = 0.0
	_bob_phase += delta * BOB_RATE * TAU * clampf(speed / player.motor.def.top_speed, 0.3, 1.2)
	_bob = lerpf(_bob, sin(_bob_phase * 2.0) * BOB_HEIGHT * bob_amount, 1.0 - exp(-10.0 * delta))
	_dip = move_toward(_dip, 0.0, delta * DIP_DEPTH * DIP_RECOVER)
	_kick = move_toward(_kick, 0.0, _kick_rate * delta)
	var base: Vector3 = player.get_global_transform_interpolated().origin
	global_position = base + Vector3.UP * (_eye_height + _bob - _dip)
	global_basis = Basis.from_euler(Vector3(sampler.pitch + _kick, sampler.yaw, 0.0))
	sampler.look_delta = sampler.look_delta.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
