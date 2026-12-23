class_name PlayerMotor
extends RefCounted
## Velocity of the player from input, one fixed tick at a time. The world layer moves the
## capsule with the returned velocity and reports back with absorb(). Ground: instant
## start and stop at the times in MotorDef. Air: Quake style acceleration along the wished
## direction (strafe jumping gains speed up to the cap). Jump buffer, coyote time, slide.

var def: MotorDef
var velocity: Vector3 = Vector3.ZERO
var grounded: bool = false
var crouching: bool = false
var sliding: bool = false
var surface: GroundReport.Surface = GroundReport.Surface.NORMAL
## Multiplier set by the game, for example 0.5 while painting a ward.
var speed_factor: float = 1.0
## Held down (the mora's pin): no walking, no jumping, no sliding until she is thrown off.
var held: bool = false
## Events of the last tick, read by the view (sounds, landing dip).
var jumped: bool = false
var landed: bool = false
var landing_speed: float = 0.0
var slide_started: bool = false

var _coyote: float = 0.0
var _buffer: float = 0.0
var _slide_left: float = 0.0
var _slide_cooldown: float = 0.0
var _slide_direction: Vector3 = Vector3.FORWARD
var _can_stand: bool = true


func _init(motor_def: MotorDef) -> void:
	def = motor_def


## Returns the velocity the capsule should move with during this tick.
func step(input: TickInput, dt: float) -> Vector3:
	jumped = false
	slide_started = false
	_coyote = def.coyote_time if grounded else maxf(_coyote - dt, 0.0)
	_buffer = def.jump_buffer if input.jump_pressed and not held else maxf(_buffer - dt, 0.0)
	_slide_cooldown = maxf(_slide_cooldown - dt, 0.0)
	var wish: Vector3 = Vector3.ZERO if held else input.wish_direction()
	_update_crouch(input, wish, dt)
	if _buffer > 0.0 and (grounded or _coyote > 0.0):
		_jump()
	if grounded and not jumped:
		_ground_move(wish, dt)
	else:
		_air_move(wish, dt)
	return velocity


## The world layer reports the velocity after collisions and what it stands on.
func absorb(actual_velocity: Vector3, report: GroundReport) -> void:
	landed = report.grounded and not grounded
	landing_speed = maxf(-velocity.y, 0.0) if landed else 0.0
	velocity = actual_velocity
	grounded = report.grounded
	surface = report.surface
	_can_stand = report.can_stand
	if grounded and velocity.y < 0.0:
		velocity.y = 0.0


## A shove from outside (a water jet's knockback, a hook's pull); an upward part lifts the
## player off the ground so friction does not eat it at once.
func shove(push: Vector3) -> void:
	velocity += push
	if push.y > 0.0:
		grounded = false
		_coyote = 0.0


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Capsule height to use now.
func height() -> float:
	return def.crouch_height if crouching else def.stand_height


func eye_height() -> float:
	return def.eye_height - (def.stand_height - height())


func _jump() -> void:
	velocity.y = def.jump_velocity()
	grounded = false
	jumped = true
	_coyote = 0.0
	_buffer = 0.0
	if sliding:
		_end_slide()


func _update_crouch(input: TickInput, wish: Vector3, dt: float) -> void:
	if sliding:
		_slide_left -= dt
		if _slide_left <= 0.0 or not input.crouch_held or not grounded:
			_end_slide()
		else:
			_steer_slide(wish, dt)
	elif input.crouch_held and grounded and _can_start_slide():
		_start_slide()
	if not sliding:
		crouching = input.crouch_held or not _can_stand


func _can_start_slide() -> bool:
	return (
		not crouching
		and _slide_cooldown <= 0.0
		and surface != GroundReport.Surface.DEEP_SNOW
		and horizontal_speed() >= def.slide_min_speed
	)


func _start_slide() -> void:
	sliding = true
	crouching = true
	slide_started = true
	_slide_left = def.slide_time
	_slide_direction = Vector3(velocity.x, 0.0, velocity.z).normalized()


func _end_slide() -> void:
	sliding = false
	_slide_cooldown = def.slide_cooldown


func _steer_slide(wish: Vector3, dt: float) -> void:
	if wish.length_squared() < 0.01:
		return
	var angle: float = _slide_direction.signed_angle_to(wish.normalized(), Vector3.UP)
	var turn: float = clampf(angle, -def.slide_steer * dt, def.slide_steer * dt)
	_slide_direction = _slide_direction.rotated(Vector3.UP, turn)


func _slide_speed() -> float:
	var progress: float = 1.0 - clampf(_slide_left / def.slide_time, 0.0, 1.0)
	return lerpf(def.slide_speed, def.slide_end_speed, progress)


func _max_ground_speed() -> float:
	var speed: float = def.crouch_speed if crouching else def.top_speed
	if surface == GroundReport.Surface.DEEP_SNOW:
		speed *= def.deep_snow_factor
	return speed * speed_factor


func _ground_move(wish: Vector3, dt: float) -> void:
	velocity.y = 0.0
	if sliding:
		var speed: float = maxf(_slide_speed(), 0.0)
		velocity.x = _slide_direction.x * speed
		velocity.z = _slide_direction.z * speed
		return
	var slow: float = def.ice_factor if surface == GroundReport.Surface.ICE else 1.0
	var horizontal: Vector2 = Vector2(velocity.x, velocity.z)
	var target: Vector2 = Vector2(wish.x, wish.z) * _max_ground_speed()
	var has_wish: bool = target.length_squared() > 0.0001
	var rate: float = def.ground_acceleration() if has_wish else def.ground_deceleration()
	if has_wish and horizontal.length() > target.length():
		rate = def.ground_deceleration()
	horizontal = horizontal.move_toward(target, rate / slow * dt)
	velocity.x = horizontal.x
	velocity.z = horizontal.y


func _air_move(wish: Vector3, dt: float) -> void:
	var horizontal: Vector2 = Vector2(velocity.x, velocity.z)
	var before: float = horizontal.length()
	var direction: Vector2 = Vector2(wish.x, wish.z)
	var amount: float = direction.length()
	if amount > 0.0001:
		direction /= amount
		var wished_speed: float = def.top_speed * amount * speed_factor
		var add: float = wished_speed - horizontal.dot(direction)
		if add > 0.0:
			horizontal += direction * minf(add, def.air_acceleration() * dt)
		var after: float = horizontal.length()
		if after > def.strafe_cap and after > before:
			horizontal = horizontal.normalized() * maxf(before, def.strafe_cap)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	var gravity: float = def.gravity_up if velocity.y > 0.0 else def.gravity_down
	velocity.y = maxf(velocity.y - gravity * dt, -def.max_fall_speed)
