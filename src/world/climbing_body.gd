class_name ClimbingBody
extends CreatureBody
## The body of a creature that climbs (the mora). Crawling at a fence or a wall it is
## pushed into, it goes up the wall instead of stopping, over the top and down the far
## side; it lets go when its goal is behind it or a roof edge stops it. It reports to the
## rules when it is on a wall (floor wards cannot touch it there, wall wards are smeared).
## While inside its keyhole it has no body at all; while it pins the player it clings in
## front of their chest. The model lies flat on whatever it holds: the ground, a wall or the
## player.

## Speed it presses into the wall, how long a roof edge may stop it before it lets go, and
## how fast the model turns onto a new surface.
const STICK: float = 1.5
const LEAVE_SECONDS: float = 0.4
const TILT_RATE: float = 10.0
## Height above the player's feet where it clings during a pin.
const CHEST: float = 0.65
## Height above its lowest point where it feels for the wall it climbs.
const FOOT_CLEARANCE: float = 0.05

## The player's body, so a pin does not shove the two apart.
var player: PhysicsBody3D

var _wall_normal: Vector3 = Vector3.ZERO
var _blocked: float = 0.0
var _clinging: bool = false


func _move(intent: Intent, direction: Vector3, dt: float) -> void:
	_collision.disabled = state.inside
	view.visible = not state.inside
	if state.inside:
		velocity = Vector3.ZERO
		return
	var pinning: bool = brain.state_name == &"pin"
	_set_clinging(pinning)
	if pinning:
		_cling(intent)
	else:
		var wanted: Vector3 = direction * intent.speed * state.slow
		if _wall_normal != Vector3.ZERO:
			_climb(wanted, dt)
		else:
			_crawl(wanted, dt)
	state.on_wall = _wall_normal != Vector3.ZERO or pinning
	state.wall_normal = _wall_normal
	_tilt(dt)


func _turn(intent: Intent, direction: Vector3, dt: float) -> void:
	if _wall_normal == Vector3.ZERO:
		super._turn(intent, direction, dt)
		return
	look_at(global_position - _wall_normal, Vector3.UP)


func _crawl(wanted: Vector3, dt: float) -> void:
	var push: Vector3 = _take_push(dt)
	velocity.x = wanted.x + push.x
	velocity.z = wanted.z + push.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * dt
	move_and_slide()
	if wanted.length() < 0.5 or not is_on_wall():
		return
	var normal: Vector3 = get_wall_normal()
	var flat: Vector3 = Vector3(normal.x, 0.0, normal.z)
	if absf(normal.y) > 0.35 or wanted.normalized().dot(-flat.normalized()) < 0.4:
		return
	_wall_normal = flat.normalized()
	_blocked = 0.0


## Up the wall, sideways along it as far as the goal asks; over the top when the wall
## ends; off it when the goal is behind or a roof stops the climb.
func _climb(wanted: Vector3, dt: float) -> void:
	var normal: Vector3 = _wall_normal
	if wanted.length() > 0.1 and wanted.normalized().dot(normal) > 0.3:
		_let_go(normal * 2.0)
		return
	var along: Vector3 = wanted - normal * wanted.dot(normal)
	var up: float = state.def.climb_speed if wanted.length() > 0.1 else 0.0
	velocity = along * 0.5 + Vector3.UP * up - normal * STICK
	move_and_slide()
	_blocked = _blocked + dt if is_on_ceiling() else 0.0
	if _blocked > LEAVE_SECONDS:
		_let_go(normal * 2.0)
	elif not _wall_ahead(normal):
		_let_go(-normal * state.def.climb_speed + Vector3.UP * 2.0)


func _let_go(launch: Vector3) -> void:
	_wall_normal = Vector3.ZERO
	velocity = launch


## True while the wall still stands in front of the body's lowest part: it climbs until
## its belly clears the top, so it never lets go with its body still against the edge.
func _wall_ahead(normal: Vector3) -> bool:
	var from: Vector3 = global_position + Vector3.UP * FOOT_CLEARANCE
	var reach: Vector3 = -normal * (state.def.radius * 2.0 + 0.4)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + reach, WorldQuery.WORLD_MASK, [get_rid()]
	)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Pinned to the player: in front of their chest, where the rules hold her.
func _cling(intent: Intent) -> void:
	_wall_normal = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = intent.target + Vector3.UP * CHEST


func _set_clinging(on: bool) -> void:
	if on == _clinging or player == null:
		return
	_clinging = on
	if on:
		add_collision_exception_with(player)
	else:
		remove_collision_exception_with(player)


## Lies the model on the surface it holds: flat on the ground, or turned up onto the wall
## or the player's chest (its back away from the surface, its head to the sky), pressed
## against the surface instead of standing off it by the body's width.
func _tilt(dt: float) -> void:
	var upright: bool = state.on_wall
	var wanted: Basis = Basis(Vector3.RIGHT, PI * 0.5) if upright else Basis.IDENTITY
	var hug: float = state.def.radius if upright else 0.0
	var where: Vector3 = Vector3(0.0, hug, -hug) if upright else Vector3.ZERO
	var share: float = clampf(dt * TILT_RATE, 0.0, 1.0)
	view.basis = view.basis.slerp(wanted, share)
	view.position = view.position.lerp(where, share)
