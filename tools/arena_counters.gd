class_name ArenaCounters
extends RefCounted
## The creatures' counters to wards (docs/gdd.md "Wards" rule 5), shown in the proving yard
## before the creatures that use them exist (milestone 2b brings the striga, the vodník and
## the mora): wards are painted where the camera sees them, then the same WardField calls
## those creatures will make run frame by frame, and the autoplay saves what they look like.
## Fails the run when a counter does not do what the rules say.

const FLOOR_AHEAD: float = 3.2

var _runner: LevelRunner
var _host: Node


func show_all(runner: LevelRunner, host: Node) -> void:
	_runner = runner
	_host = host
	runner.loop.clear_creatures()
	await _erase()
	await _wash()
	await _smear()


## A striga's grey wash creeps over a knot for 2 s; at 1.2 s she is hit and it recedes.
func _erase() -> void:
	_stand(Vector3(0.0, 0.0, 18.0), 0.0, -0.5)
	var ward: Ward = _paint_floor(&"knot")
	await _frames(40)
	await _shot("counter_knot_live")
	var field: WardField = _runner.session.wards
	for frame: int in 72:
		_emit(field.erase(ward, 2.0, 1.0 / 60.0))
		if frame in [24, 48, 71]:
			await _shot("counter_erase_%02d" % frame)
		else:
			await _frames(1)
	var partial: float = ward.erase_progress
	await _frames(30)
	_check(ward.erase_progress < partial, "the grey wash recedes when the striga stops")
	await _shot("counter_erase_receding")
	for frame: int in 130:
		_emit(field.erase(ward, 2.0, 1.0 / 60.0))
		await _frames(1)
	_check(not field.wards.has(ward), "an erased ward is gone")
	await _shot("counter_erased")


## Water from a vodník's jet washes a floor sun out: its flames die and the paint runs off.
func _wash() -> void:
	_stand(Vector3(0.0, 0.0, 18.0), 0.0, -0.5)
	var ward: Ward = _paint_floor(&"sun")
	await _frames(70)
	await _shot("counter_sun_live")
	var field: WardField = _runner.session.wards
	_emit(field.wash_at(ward.position + Vector3(0.4, 0.0, 0.0), 1.0))
	_check(ward.washed and not ward.acts(), "a washed ward stops acting")
	for frame: int in 54:
		_emit(field.step(1.0 / 60.0))
		if frame in [10, 30, 48]:
			await _shot("counter_wash_%02d" % frame)
		else:
			await _frames(1)
	_check(not field.wards.has(ward), "a washed ward runs away")


## A mora crawls over a wall knot twice: each smear drags claw streaks through the paint
## and halves the time it has left.
func _smear() -> void:
	var wall: SurfaceReport = _wall_ahead()
	if wall == null:
		_check(false, "no wall in front of the camera for the smear")
		return
	var field: WardField = _runner.session.wards
	var event: WardEvent = field.place(field.defs[&"knot"], wall.point, wall.normal, wall.aim)
	_emit([event])
	var ward: Ward = event.ward
	await _frames(80)
	await _shot("counter_wall_live")
	var left: float = ward.def.lifetime - ward.live_age
	_emit(field.smear(ward))
	_check(
		absf((ward.def.lifetime - ward.live_age) - left * 0.5) < 0.05,
		"a smear halves the time left"
	)
	await _frames(20)
	await _shot("counter_smear_1")
	_emit(field.smear(ward))
	await _frames(20)
	await _shot("counter_smear_2")


func _paint_floor(ward_id: StringName) -> Ward:
	var field: WardField = _runner.session.wards
	var eye: Vector3 = _runner.player.eye()
	var forward: Vector3 = -_runner.loop.aim_basis().z
	var flat: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var at: Vector3 = eye + flat * FLOOR_AHEAD
	at.y = _runner.world.terrain.height_at(at.x, at.z) + 0.05
	var event: WardEvent = field.place(field.defs[ward_id], at, Vector3.UP, forward)
	_emit([event])
	return event.ward


## The shed's long wall, seen from the yard.
func _wall_ahead() -> SurfaceReport:
	_stand(Vector3(-8.5, 0.0, 6.0), PI * 0.5, -0.05)
	var eye: Vector3 = _runner.player.eye()
	var report: SurfaceReport = _runner.loop.query.surface(eye, Vector3.LEFT, 8.0)
	return report if report.hit else null


func _stand(at: Vector3, yaw: float, pitch: float) -> void:
	var ground: float = _runner.world.terrain.height_at(at.x, at.z)
	_runner.player.teleport(Vector3(at.x, ground + 0.1, at.z))
	_runner.sampler.set_look(yaw, pitch)


func _emit(events: Array[WardEvent]) -> void:
	for event: WardEvent in events:
		_runner.loop.ward_happened.emit(event)


func _frames(count: int) -> void:
	for frame: int in count:
		await _host.get_tree().physics_frame


func _shot(label: String) -> void:
	await _host.call("shot", label)


func _check(condition: bool, what: String) -> void:
	if not condition:
		push_error("ARENA FAIL: %s" % what)
		_host.call("fail", what)
