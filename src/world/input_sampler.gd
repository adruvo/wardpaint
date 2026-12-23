class_name InputSampler
extends Node

## The pad's weapon wheel opened (Y held) or closed (Y let go, or play stopped).
signal wheel_opened
signal wheel_closed
## Turns devices into TickInput records. Mouse look turns the camera on every event (no
## frame of delay); the stick turns it every rendered frame with the chosen response curve
## and aim assist friction. Presses are latched until the next tick reads them, so a press
## shorter than a tick (a mouse wheel notch) is never lost.

const PITCH_LIMIT: float = deg_to_rad(88.0)
const PAD_YAW_DEGREES: float = 280.0
const PAD_PITCH_DEGREES: float = 190.0
const LATCHED: Array[StringName] = [
	&"jump",
	&"fire",
	&"ward",
	&"next_ward",
	&"ward_1",
	&"ward_2",
	&"ward_3",
	&"weapon_next",
	&"weapon_prev",
	&"weapon_1",
	&"weapon_2",
	&"weapon_3",
	&"weapon_4",
	&"weapon_5",
	&"weapon_6",
	&"weapon_last",
	&"quick_axe",
	&"use",
	&"crouch",
]

var yaw: float = 0.0
var pitch: float = 0.0
## Set by the game loop: returns the aim assist friction for the current aim (1 = none).
var friction: Callable = func() -> float: return 1.0
## True while the player may look and act (false in menus and during death).
var active: bool = true
## Last look movement in radians, read by the view model sway.
var look_delta: Vector2 = Vector2.ZERO
## Y on the pad: tapped cycles the ward, held opens the weapon wheel.
var wheel: WeaponWheel = WeaponWheel.new()
## Kept by the game loop: the slots of the weapons the player carries (for the wheel).
var carried: Array[int] = []

var _latched: Dictionary[StringName, bool] = {}
var _crouch_toggled: bool = false
var _pad_aiming: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		_turn(Settings.data.mouse_radians(motion.screen_relative.x), _mouse_pitch(motion))
		_pad_aiming = false
		return
	if event is InputEventJoypadButton and event.is_action(&"next_ward", true):
		_wheel_button(event.is_pressed())
		return
	for action: StringName in LATCHED:
		if event.is_action_pressed(action, false, true):
			_latched[action] = true
			if action == &"crouch":
				_crouch_toggled = not _crouch_toggled


func _process(delta: float) -> void:
	if not active:
		if wheel.is_open:
			wheel.cancel()
			wheel_closed.emit()
		return
	var stick: Vector2 = Input.get_vector(
		&"look_left", &"look_right", &"look_up", &"look_down", 0.0
	)
	if wheel.step(delta / maxf(Engine.time_scale, 0.01)) == WeaponWheel.Happening.OPENED:
		wheel_opened.emit()
	if wheel.is_open:
		wheel.point(stick, carried)
		return
	var options: SettingsData = Settings.data
	var shaped: Vector2 = shape_stick(
		stick, options.pad_curve, options.pad_inner_deadzone, options.pad_outer_deadzone
	)
	if shaped.length_squared() <= 0.0:
		return
	_pad_aiming = true
	var assist: float = friction.call()
	var scale_x: float = options.pad_sensitivity * assist
	var scale_y: float = options.pad_sensitivity_y * assist
	var turn_x: float = deg_to_rad(PAD_YAW_DEGREES) * shaped.x * scale_x * delta
	var turn_y: float = deg_to_rad(PAD_PITCH_DEGREES) * shaped.y * scale_y * delta
	_turn(turn_x, turn_y * (-1.0 if Settings.data.invert_y else 1.0))


## True when the stick aimed last (aim assist applies only then, never to mouse or gyro).
func pad_aiming() -> bool:
	return _pad_aiming


## Builds the record for one tick and clears the latched presses.
func take(input: TickInput) -> void:
	var live: bool = active
	input.move = (
		Input.get_vector(&"move_left", &"move_right", &"move_down", &"move_up")
		if live
		else Vector2.ZERO
	)
	input.yaw = yaw
	input.pitch = pitch
	input.jump_pressed = live and _latched.get(&"jump", false)
	input.jump_held = live and Input.is_action_pressed(&"jump")
	var crouch_held: bool = Input.is_action_pressed(&"crouch")
	input.crouch_held = live and (_crouch_toggled if Settings.data.crouch_toggle else crouch_held)
	input.fire_pressed = live and _latched.get(&"fire", false)
	input.fire_held = live and (Input.is_action_pressed(&"fire") or input.fire_pressed)
	input.ward_pressed = live and _latched.get(&"ward", false)
	input.next_ward_pressed = live and _latched.get(&"next_ward", false)
	input.ward_slot = 0
	for ward_slot: int in range(1, 4):
		if live and _latched.get(StringName("ward_%d" % ward_slot), false):
			input.ward_slot = ward_slot
	input.weapon_slot = 0
	for slot: int in range(1, 7):
		if live and _latched.get(StringName("weapon_%d" % slot), false):
			input.weapon_slot = slot
	input.weapon_step = 0
	if live and _latched.get(&"weapon_next", false):
		input.weapon_step = 1
	elif live and _latched.get(&"weapon_prev", false):
		input.weapon_step = -1
	input.last_weapon_pressed = live and _latched.get(&"weapon_last", false)
	input.quick_axe_pressed = live and _latched.get(&"quick_axe", false)
	input.use_pressed = live and _latched.get(&"use", false)
	_latched.clear()


func _wheel_button(pressed: bool) -> void:
	if pressed:
		wheel.press()
		return
	match wheel.release():
		WeaponWheel.Happening.TAP:
			_latched[&"next_ward"] = true
		WeaponWheel.Happening.CLOSED:
			if wheel.pointed > 0:
				_latched[StringName("weapon_%d" % wheel.pointed)] = true
			wheel_closed.emit()


func set_look(new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = clampf(new_pitch, -PITCH_LIMIT, PITCH_LIMIT)


## Dead zones and the response curve of a stick (docs/gdd.md, "Pad aiming"): nothing
## inside the inner zone, full turn from the outer zone on.
static func shape_stick(
	stick: Vector2, curve: SettingsData.PadCurve, inner: float, outer: float
) -> Vector2:
	var length: float = stick.length()
	if length <= inner:
		return Vector2.ZERO
	var amount: float = clampf((length - inner) / maxf(outer - inner, 0.05), 0.0, 1.0)
	match curve:
		SettingsData.PadCurve.EXPONENTIAL:
			amount = amount * amount
		SettingsData.PadCurve.PRECISE:
			amount = amount * 0.6 if amount < 0.8 else lerpf(0.48, 1.0, (amount - 0.8) / 0.2)
	return stick / length * amount


func _mouse_pitch(motion: InputEventMouseMotion) -> float:
	var sign_y: float = -1.0 if Settings.data.invert_y else 1.0
	return Settings.data.mouse_radians(motion.screen_relative.y) * sign_y


func _turn(right: float, down: float) -> void:
	yaw -= right
	pitch = clampf(pitch - down, -PITCH_LIMIT, PITCH_LIMIT)
	look_delta += Vector2(right, down)
