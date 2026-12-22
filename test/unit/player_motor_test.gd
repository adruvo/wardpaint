extends GdUnitTestSuite
## Every movement number of docs/gdd.md has a test that fails when the number drifts.

const DT: float = 1.0 / 60.0

var _def: MotorDef
var _motor: PlayerMotor
var _height: float = 0.0


func before_test() -> void:
	_def = ContentLibrary.motor()
	_motor = PlayerMotor.new(_def)
	_height = 0.0
	_motor.absorb(Vector3.ZERO, GroundReport.on_floor())


## Moves with the motor on flat ground at height 0 and returns the input used.
func _tick(input: TickInput, surface: GroundReport.Surface = GroundReport.Surface.NORMAL) -> void:
	var velocity: Vector3 = _motor.step(input, DT)
	_height += velocity.y * DT
	var report: GroundReport = GroundReport.in_air()
	if _height <= 0.0 and velocity.y <= 0.0:
		_height = 0.0
		report = GroundReport.on_floor(surface)
	_motor.absorb(velocity, report)


func _forward() -> TickInput:
	var input: TickInput = TickInput.new()
	input.move = Vector2(0.0, 1.0)
	return input


func test_reaches_top_speed_in_a_tenth_of_a_second() -> void:
	var ticks: int = 0
	while _motor.horizontal_speed() < _def.top_speed - 0.001 and ticks < 60:
		_tick(_forward())
		ticks += 1
	assert_float(float(ticks) * DT).is_equal_approx(0.10, DT)
	assert_float(_motor.horizontal_speed()).is_equal_approx(10.0, 0.001)


func test_stops_in_twelve_hundredths_of_a_second() -> void:
	for index: int in 30:
		_tick(_forward())
	var ticks: int = 0
	while _motor.horizontal_speed() > 0.001 and ticks < 60:
		_tick(TickInput.new())
		ticks += 1
	assert_float(float(ticks) * DT).is_equal_approx(0.12, DT)


func test_moves_where_the_camera_looks() -> void:
	var input: TickInput = _forward()
	input.yaw = PI * 0.5
	for index: int in 20:
		_tick(input)
	assert_float(_motor.velocity.x).is_equal_approx(-10.0, 0.01)
	assert_float(_motor.velocity.z).is_equal_approx(0.0, 0.01)


func test_jump_height_and_apex_time_match_the_design() -> void:
	var jump: TickInput = TickInput.new()
	jump.jump_pressed = true
	_tick(jump)
	var peak: float = 0.0
	var apex_ticks: int = 0
	var ticks: int = 1
	while ticks < 120:
		_tick(TickInput.new())
		ticks += 1
		if _height > peak:
			peak = _height
			apex_ticks = ticks
		if _motor.grounded:
			break
	assert_float(peak).is_equal_approx(1.4, 0.08)
	assert_float(float(apex_ticks) * DT).is_equal_approx(0.34, 2.0 * DT)
	assert_float(_def.apex_time()).is_equal_approx(0.342, 0.01)


func test_falls_faster_than_it_rises() -> void:
	assert_float(_def.gravity_down).is_greater(_def.gravity_up)


func test_coyote_time_allows_a_late_jump() -> void:
	_motor.step(TickInput.new(), DT)
	_motor.absorb(Vector3.ZERO, GroundReport.in_air())
	for index: int in 4:
		_motor.step(TickInput.new(), DT)
	var jump: TickInput = TickInput.new()
	jump.jump_pressed = true
	_motor.step(jump, DT)
	assert_bool(_motor.jumped).is_true()


func test_no_jump_after_coyote_time() -> void:
	_motor.step(TickInput.new(), DT)
	_motor.absorb(Vector3.ZERO, GroundReport.in_air())
	for index: int in 8:
		_motor.step(TickInput.new(), DT)
	var jump: TickInput = TickInput.new()
	jump.jump_pressed = true
	_motor.step(jump, DT)
	assert_bool(_motor.jumped).is_false()


func test_jump_buffer_jumps_on_landing() -> void:
	_motor.absorb(Vector3(0.0, -3.0, 0.0), GroundReport.in_air())
	var jump: TickInput = TickInput.new()
	jump.jump_pressed = true
	_motor.step(jump, DT)
	assert_bool(_motor.jumped).is_false()
	for index: int in 5:
		_motor.step(TickInput.new(), DT)
	_motor.absorb(Vector3.ZERO, GroundReport.on_floor())
	_motor.step(TickInput.new(), DT)
	assert_bool(_motor.jumped).is_true()


func test_buffer_expires() -> void:
	_motor.absorb(Vector3(0.0, -3.0, 0.0), GroundReport.in_air())
	var jump: TickInput = TickInput.new()
	jump.jump_pressed = true
	_motor.step(jump, DT)
	for index: int in 9:
		_motor.step(TickInput.new(), DT)
	_motor.absorb(Vector3.ZERO, GroundReport.on_floor())
	_motor.step(TickInput.new(), DT)
	assert_bool(_motor.jumped).is_false()


func test_air_control_is_seventy_percent_of_ground_acceleration() -> void:
	_motor.absorb(Vector3(0.0, 5.0, 0.0), GroundReport.in_air())
	var input: TickInput = TickInput.new()
	input.move = Vector2(1.0, 0.0)
	for index: int in 6:
		_motor.step(input, DT)
	var expected: float = _def.ground_acceleration() * _def.air_control * 6.0 * DT
	assert_float(_motor.horizontal_speed()).is_equal_approx(expected, 0.01)
	assert_float(_def.air_control).is_equal_approx(0.7, 0.001)


func test_strafe_jumping_gains_speed_but_stops_at_the_cap() -> void:
	_motor.absorb(Vector3(0.0, 0.0, -10.0), GroundReport.in_air())
	var input: TickInput = TickInput.new()
	input.move = Vector2(1.0, 1.0).normalized()
	var top: float = 0.0
	for index: int in 600:
		var direction: Vector3 = Vector3(_motor.velocity.x, 0.0, _motor.velocity.z).normalized()
		input.yaw = atan2(-direction.x, -direction.z) - deg_to_rad(42.0)
		_motor.step(input, DT)
		_motor.velocity.y = 0.0
		top = maxf(top, _motor.horizontal_speed())
	assert_float(top).is_greater(10.5)
	assert_float(top).is_less_equal(12.5 + 0.001)


func test_slide_bursts_to_fourteen_and_falls_to_ten() -> void:
	for index: int in 20:
		_tick(_forward())
	var slide: TickInput = _forward()
	slide.crouch_held = true
	_tick(slide)
	assert_bool(_motor.sliding).is_true()
	assert_float(_motor.horizontal_speed()).is_equal_approx(14.0, 0.4)
	for index: int in 34:
		_tick(slide)
	assert_float(_motor.horizontal_speed()).is_equal_approx(10.0, 0.4)
	for index: int in 3:
		_tick(slide)
	assert_bool(_motor.sliding).is_false()


func test_slide_has_a_cooldown() -> void:
	for index: int in 20:
		_tick(_forward())
	var slide: TickInput = _forward()
	slide.crouch_held = true
	for index: int in 40:
		_tick(slide)
	for index: int in 20:
		_tick(_forward())
	_tick(slide)
	assert_bool(_motor.sliding).is_false()
	for index: int in 60:
		_tick(_forward())
	assert_bool(_motor.sliding).is_false()
	_tick(_forward())
	_tick(slide)
	assert_bool(_motor.sliding).is_true()


func test_crouch_walks_at_five() -> void:
	var input: TickInput = TickInput.new()
	input.move = Vector2(0.0, 1.0)
	input.crouch_held = true
	for index: int in 30:
		_tick(input)
	assert_bool(_motor.sliding).is_false()
	assert_float(_motor.horizontal_speed()).is_equal_approx(5.0, 0.01)
	assert_float(_motor.height()).is_equal_approx(1.0, 0.001)


func test_cannot_stand_under_a_low_ceiling() -> void:
	var report: GroundReport = GroundReport.on_floor()
	report.can_stand = false
	_motor.absorb(Vector3.ZERO, report)
	_motor.step(TickInput.new(), DT)
	assert_bool(_motor.crouching).is_true()


func test_deep_snow_slows_to_seventy_percent_and_blocks_slides() -> void:
	_motor.absorb(Vector3.ZERO, GroundReport.on_floor(GroundReport.Surface.DEEP_SNOW))
	for index: int in 30:
		_tick(_forward(), GroundReport.Surface.DEEP_SNOW)
	assert_float(_motor.horizontal_speed()).is_equal_approx(7.0, 0.01)
	var slide: TickInput = _forward()
	slide.crouch_held = true
	_tick(slide, GroundReport.Surface.DEEP_SNOW)
	assert_bool(_motor.sliding).is_false()


func test_ice_takes_four_times_longer_to_start() -> void:
	_motor.absorb(Vector3.ZERO, GroundReport.on_floor(GroundReport.Surface.ICE))
	var ticks: int = 0
	while _motor.horizontal_speed() < _def.top_speed - 0.001 and ticks < 120:
		_tick(_forward(), GroundReport.Surface.ICE)
		ticks += 1
	assert_float(float(ticks) * DT).is_equal_approx(0.40, DT)


func test_painting_halves_the_speed() -> void:
	_motor.speed_factor = 0.5
	for index: int in 30:
		_tick(_forward())
	assert_float(_motor.horizontal_speed()).is_equal_approx(5.0, 0.01)


func test_landing_reports_the_fall_speed() -> void:
	_motor.absorb(Vector3(0.0, -9.0, 0.0), GroundReport.in_air())
	_motor.absorb(Vector3.ZERO, GroundReport.on_floor())
	assert_bool(_motor.landed).is_true()
	assert_float(_motor.landing_speed).is_equal_approx(9.0, 0.001)
