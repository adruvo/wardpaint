class_name PlayerBody
extends CharacterBody3D
## Moves the player's capsule with the velocity PlayerMotor asks for and reports back
## what it touched. Steps up stairs and sills up to the step height, ducks the capsule for
## crouches and slides, and knows what surface it stands on. No rules here.

const FLOOR_SNAP: float = 0.5

var motor: PlayerMotor
## What the capsule stands on, from the floor collider's "surface" metadata.
var surface: GroundReport.Surface = GroundReport.Surface.NORMAL

var _shape: CapsuleShape3D
var _collision: CollisionShape3D
var _report: GroundReport = GroundReport.new()


func setup(player_motor: MotorDef) -> void:
	motor = PlayerMotor.new(player_motor)
	collision_layer = 1 << 1
	# World and creatures: walking into a creature would put the eye inside its shape,
	# where shots start inside it and miss.
	collision_mask = 1 | (1 << 2)
	floor_max_angle = deg_to_rad(player_motor.max_slope_degrees)
	floor_snap_length = FLOOR_SNAP
	floor_constant_speed = true
	_shape = CapsuleShape3D.new()
	_shape.radius = player_motor.radius
	_shape.height = player_motor.stand_height
	_collision = CollisionShape3D.new()
	_collision.shape = _shape
	_collision.position.y = player_motor.stand_height * 0.5
	add_child(_collision)


## One fixed tick: motor velocity in, collisions out.
func advance(input: TickInput, dt: float) -> void:
	_set_height(motor.height())
	velocity = motor.step(input, dt)
	var was_on_floor: bool = is_on_floor()
	var wanted: Vector3 = velocity
	move_and_slide()
	if was_on_floor and is_on_wall() and Vector2(wanted.x, wanted.z).length() > 0.5:
		_try_step_up(wanted, dt)
	_report.grounded = is_on_floor()
	_report.floor_normal = get_floor_normal() if _report.grounded else Vector3.UP
	_report.surface = _floor_surface()
	_report.can_stand = _headroom()
	motor.absorb(velocity, _report)


## Eye position in world space, at the current crouch height.
func eye() -> Vector3:
	return global_position + Vector3.UP * motor.eye_height()


func teleport(where: Vector3) -> void:
	global_position = where
	velocity = Vector3.ZERO
	motor.velocity = Vector3.ZERO
	reset_physics_interpolation()


func _set_height(height: float) -> void:
	if is_equal_approx(_shape.height, height):
		return
	_shape.height = height
	_collision.position.y = height * 0.5


func _headroom() -> bool:
	if is_equal_approx(_shape.height, motor.def.stand_height):
		return true
	var lift: Vector3 = Vector3.UP * (motor.def.stand_height - _shape.height)
	return not test_move(global_transform, lift)


## Climbs a step no higher than the step height: up, across, then back down to the floor.
func _try_step_up(wanted: Vector3, dt: float) -> void:
	var flat: Vector3 = Vector3(wanted.x, 0.0, wanted.z) * dt
	var up: Vector3 = Vector3.UP * motor.def.step_height
	var start: Transform3D = global_transform
	if test_move(start, up):
		return
	var raised: Transform3D = start.translated(up)
	if test_move(raised, flat):
		return
	var moved: Transform3D = raised.translated(flat)
	var down: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(moved, -up * 1.05, down):
		return
	if down.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return
	global_position = moved.origin + down.get_travel()
	velocity.x = wanted.x
	velocity.z = wanted.z
	apply_floor_snap()


func _floor_surface() -> GroundReport.Surface:
	if not is_on_floor():
		return surface
	for index: int in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(index)
		if hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
			continue
		var collider: Object = hit.get_collider()
		if collider != null and collider.has_meta(&"surface"):
			var kind: int = collider.get_meta(&"surface", 0)
			surface = clampi(kind, 0, GroundReport.Surface.size() - 1) as GroundReport.Surface
			return surface
		surface = GroundReport.Surface.NORMAL
		return surface
	return surface
