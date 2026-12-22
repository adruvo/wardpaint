extends GdUnitTestSuite

const DT: float = 1.0 / 60.0

var _field: WardField
var _player: PlayerState
var _bubak_def: CreatureDef = load("res://content/creatures/bubak.tres")
var _wolf_def: CreatureDef = load("res://content/creatures/wolf.tres")


func before_test() -> void:
	_field = WardField.new(ContentLibrary.wards())
	_player = PlayerState.new()
	_player.give_ward(&"sun")
	_player.limewash = 100.0
	_field.selected = &"sun"


func _floor_at(where: Vector3) -> SurfaceReport:
	return SurfaceReport.at(where, Vector3.UP, 2.0)


func _run(seconds: float) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	for index: int in roundi(seconds / DT):
		events.append_array(_field.step(DT))
	return events


func _count(events: Array[WardEvent], kind: WardEvent.Kind) -> int:
	return events.filter(func(event: WardEvent) -> bool: return event.kind == kind).size()


func test_paint_costs_limewash_and_goes_live_after_the_stroke() -> void:
	var event: WardEvent = _field.paint(_floor_at(Vector3(0, 0, -2)), _player)
	assert_int(event.kind).is_equal(WardEvent.Kind.STARTED)
	assert_float(_player.limewash).is_equal_approx(80.0, 0.001)
	assert_bool(event.ward.acts()).is_false()
	assert_int(_count(_run(0.45), WardEvent.Kind.LIVE)).is_equal(0)
	assert_int(_count(_run(0.1), WardEvent.Kind.LIVE)).is_equal(1)
	assert_bool(event.ward.acts()).is_true()


func test_rules_refuse_bad_places() -> void:
	var far: SurfaceReport = SurfaceReport.at(Vector3(0, 0, -9), Vector3.UP, 9.0)
	assert_int(_field.paint(far, _player).reason).is_equal(WardEvent.Reason.TOO_FAR)
	var ceiling: SurfaceReport = SurfaceReport.at(Vector3(0, 3, 0), Vector3.DOWN, 2.0)
	assert_int(_field.paint(ceiling, _player).reason).is_equal(WardEvent.Reason.BAD_SURFACE)
	var missed: SurfaceReport = SurfaceReport.new()
	assert_int(_field.paint(missed, _player).reason).is_equal(WardEvent.Reason.TOO_FAR)
	_player.limewash = 10.0
	var poor: WardEvent = _field.paint(_floor_at(Vector3.ZERO), _player)
	assert_int(poor.reason).is_equal(WardEvent.Reason.NO_LIMEWASH)
	var nobody: PlayerState = PlayerState.new()
	nobody.limewash = 100.0
	assert_int(_field.paint(_floor_at(Vector3.ZERO), nobody).reason).is_equal(
		WardEvent.Reason.NO_WARD
	)


func test_walls_take_wards_too() -> void:
	var wall: SurfaceReport = SurfaceReport.at(Vector3(0, 1, -2), Vector3.BACK, 2.0)
	var event: WardEvent = _field.paint(wall, _player)
	assert_int(event.kind).is_equal(WardEvent.Kind.STARTED)
	assert_int(event.ward.surface).is_equal(Ward.Surface.WALL)


func test_one_stroke_at_a_time() -> void:
	_field.paint(_floor_at(Vector3.ZERO), _player)
	assert_int(_field.paint(_floor_at(Vector3.ONE), _player).reason).is_equal(WardEvent.Reason.BUSY)


func test_lives_twenty_seconds_and_warns_one_second_before() -> void:
	_field.paint(_floor_at(Vector3.ZERO), _player)
	var events: Array[WardEvent] = _run(0.5 + 18.9)
	assert_int(_count(events, WardEvent.Kind.WARNING)).is_equal(0)
	events = _run(0.2)
	assert_int(_count(events, WardEvent.Kind.WARNING)).is_equal(1)
	assert_int(_count(_run(0.85), WardEvent.Kind.GONE)).is_equal(0)
	assert_int(_count(_run(0.1), WardEvent.Kind.GONE)).is_equal(1)
	assert_int(_field.wards.size()).is_equal(0)


func test_a_fourth_ward_fades_the_oldest() -> void:
	var first: Ward = _field.paint(_floor_at(Vector3(0, 0, 0)), _player).ward
	for index: int in 3:
		_run(0.6)
		_field.paint(_floor_at(Vector3(float(index + 1) * 3.0, 0, 0)), _player)
	_run(0.6)
	assert_int(first.stage).is_equal(Ward.Stage.FADING)
	assert_bool(first.warning()).is_true()
	assert_int(_field.live_count()).is_equal(3)
	_run(1.05)
	assert_bool(_field.wards.has(first)).is_false()


func test_sun_sets_walkers_on_fire_and_bubaci_burn_twice_as_long() -> void:
	_field.paint(_floor_at(Vector3.ZERO), _player)
	_run(0.6)
	var bubak: CreatureState = CreatureState.new(_bubak_def, 1, Vector3(0.5, 0, 0))
	var wolf: CreatureState = CreatureState.new(_wolf_def, 2, Vector3(9, 0, 0))
	var creatures: Array[CreatureState] = [bubak, wolf]
	var events: Array[WardEvent] = _field.affect(creatures)
	assert_int(_count(events, WardEvent.Kind.IGNITED)).is_equal(1)
	assert_float(bubak.burn_left).is_equal_approx(6.0, 0.001)
	assert_bool(wolf.is_burning()).is_false()
	assert_int(_count(_field.affect(creatures), WardEvent.Kind.IGNITED)).is_equal(0)


func test_burning_kills_a_bubak_in_under_two_seconds() -> void:
	var bubak: CreatureState = CreatureState.new(_bubak_def, 1, Vector3.ZERO)
	bubak.ignite(6.0, 25.0)
	var died: bool = false
	for index: int in 110:
		for event: CreatureEvent in bubak.step_status(DT):
			died = died or event.kind == CreatureEvent.Kind.DIED
	assert_bool(died).is_true()


func test_wall_ward_touches_creatures_crossing_the_doorway() -> void:
	var wall: SurfaceReport = SurfaceReport.at(Vector3(0, 1, 0), Vector3.BACK, 2.0)
	var ward: Ward = _field.paint(wall, _player).ward
	assert_bool(ward.touches(Vector3(0.3, 0, 0.2), 0.4)).is_true()
	assert_bool(ward.touches(Vector3(0.3, 0, 3.0), 0.4)).is_false()


func test_next_shape_cycles_owned_wards() -> void:
	assert_bool(_field.select_next(_player)).is_false()
	var none: PlayerState = PlayerState.new()
	assert_bool(_field.select_next(none)).is_false()


func test_a_placed_ward_is_live_at_once_and_costs_nothing() -> void:
	_player.limewash = 0.0
	var event: WardEvent = _field.place(_field.defs[&"sun"], Vector3(0, 0, 3), Vector3.UP)
	assert_int(event.kind).is_equal(WardEvent.Kind.LIVE)
	assert_bool(event.ward.acts()).is_true()
	assert_float(_player.limewash).is_equal(0.0)
	var bubak: CreatureState = CreatureState.new(_bubak_def, 1, Vector3(0, 0, 3.4))
	var creatures: Array[CreatureState] = [bubak]
	assert_int(_count(_field.affect(creatures), WardEvent.Kind.IGNITED)).is_equal(1)
