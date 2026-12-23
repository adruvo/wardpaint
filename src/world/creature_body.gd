class_name CreatureBody
extends CharacterBody3D
## Moves one creature the way its brain intends: along the navigation path, or straight
## for lunges and circling, plus knockback and gravity; a flyer straight through the air;
## a leap on an arc that ignores the ground; held fast while pinned or perched. Reports its
## position back to the rules. The look and the animation live in the CreatureView child.

const GRAVITY: float = 24.0
const PUSH_DECAY: float = 30.0
const REPATH_DISTANCE: float = 0.75
## A leap rises a quarter of its length above the straight line, at least LEAP_RISE.
const LEAP_ARC: float = 0.25
const LEAP_RISE: float = 1.5
## How fast a nailed creature is carried to the wall.
const PIN_SPEED: float = 25.0

var creature_id: int = -1
var matter: Matter.Kind = Matter.Kind.STRAW
var state: CreatureState
var brain: Brain
var view: CreatureView

var _agent: NavigationAgent3D
var _collision: CollisionShape3D
var _speed: float = 0.0
var _leap_from: Vector3 = Vector3.ZERO
var _leap_to: Vector3 = Vector3.ZERO
var _leap_time: float = -1.0


func setup(creature: CreatureState, creature_brain: Brain, model: PackedScene) -> void:
	state = creature
	brain = creature_brain
	creature_id = creature.id
	matter = creature.def.matter
	collision_layer = 1 << 2
	collision_mask = 1 | (1 << 1) | (1 << 2)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = creature.def.radius
	capsule.height = maxf(creature.def.height, creature.def.radius * 2.0 + 0.05)
	_collision = CollisionShape3D.new()
	_collision.shape = capsule
	_collision.position.y = capsule.height * 0.5
	if creature.def.height < creature.def.radius * 3.0:
		_collision.rotation.x = PI * 0.5
		_collision.position.y = creature.def.radius
	add_child(_collision)
	_agent = NavigationAgent3D.new()
	_agent.radius = creature.def.radius
	_agent.height = creature.def.height
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.5
	_agent.path_max_distance = 3.0
	add_child(_agent)
	view = CreatureView.new()
	add_child(view)
	view.setup(creature, model)
	global_position = creature.position
	look_at(global_position + creature.facing, Vector3.UP)


func advance(dt: float) -> void:
	if not state.is_alive():
		_collision.disabled = true
		view.animate(&"death", 0.0)
		return
	var intent: Intent = brain.intent
	var direction: Vector3 = Vector3.ZERO
	if intent.move == Intent.Move.LEAP:
		_leap(intent, dt)
	elif state.is_pinned():
		_hold(state.pin_point, dt)
	elif state.perched:
		velocity = Vector3.ZERO
		_speed = 0.0
	else:
		_leap_time = -1.0
		if intent.move != Intent.Move.STAND:
			direction = _direction_to(intent)
		_move(intent, direction, dt)
	_turn(intent, direction, dt)
	state.position = global_position
	state.facing = -global_basis.z
	view.animate(intent.animation, _speed, state.slow)


## Walks: the intended speed plus knockback, with gravity; a flyer moves in 3D without
## gravity. Climbers move their own way.
func _move(intent: Intent, direction: Vector3, dt: float) -> void:
	var wanted: Vector3 = direction * intent.speed * state.slow
	var push: Vector3 = _take_push(dt)
	velocity.x = wanted.x + push.x
	velocity.z = wanted.z + push.z
	if state.def.flies():
		velocity.y = wanted.y + push.y
	else:
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * dt
	move_and_slide()
	_speed = velocity.length() if state.def.flies() else Vector2(velocity.x, velocity.z).length()


## This tick's knockback, which then decays.
func _take_push(dt: float) -> Vector3:
	var push: Vector3 = state.push
	state.push = push.move_toward(Vector3.ZERO, PUSH_DECAY * dt)
	return push


## Bounds along an arc from where the leap began to its target, through walls and roofs.
func _leap(intent: Intent, dt: float) -> void:
	if _leap_time < 0.0 or not _leap_to.is_equal_approx(intent.target):
		_leap_from = global_position
		_leap_to = intent.target
		_leap_time = 0.0
	var length: float = _leap_from.distance_to(_leap_to)
	var flight: float = length / maxf(intent.speed, 0.1)
	_leap_time += dt
	var share: float = clampf(_leap_time / maxf(flight, 0.01), 0.0, 1.0)
	var rise: float = maxf(length * LEAP_ARC, LEAP_RISE) * 4.0 * share * (1.0 - share)
	var before: Vector3 = global_position
	global_position = _leap_from.lerp(_leap_to, share) + Vector3.UP * rise
	velocity = (global_position - before) / maxf(dt, 0.0001)
	_speed = intent.speed


## Carried to a point and held there (a nailed creature).
func _hold(point: Vector3, dt: float) -> void:
	global_position = global_position.move_toward(point, PIN_SPEED * dt)
	velocity = Vector3.ZERO
	_speed = 0.0


func _direction_to(intent: Intent) -> Vector3:
	var target: Vector3 = intent.target
	if state.def.flies():
		var through_air: Vector3 = target - global_position
		return through_air.normalized() if through_air.length() > 0.15 else Vector3.ZERO
	if intent.move == Intent.Move.PATH:
		if _agent.target_position.distance_to(target) > REPATH_DISTANCE:
			_agent.target_position = target
		if not _agent.is_navigation_finished():
			var next: Vector3 = _agent.get_next_path_position()
			if next.distance_to(global_position) > 0.05:
				target = next
	var offset: Vector3 = target - global_position
	offset.y = 0.0
	if offset.length() < 0.15:
		return Vector3.ZERO
	return offset.normalized()


func _turn(intent: Intent, direction: Vector3, dt: float) -> void:
	var look: Vector3 = direction
	if intent.has_face:
		look = intent.face - global_position
	look.y = 0.0
	if look.length_squared() < 0.0001:
		return
	var current: Vector3 = -global_basis.z
	current.y = 0.0
	var angle: float = current.signed_angle_to(look.normalized(), Vector3.UP)
	var limit: float = deg_to_rad(state.def.turn_speed_degrees) * dt
	rotate_y(clampf(angle, -limit, limit))
