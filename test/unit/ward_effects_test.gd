extends GdUnitTestSuite
## The knot and the star (docs/gdd.md "Wards"), choosing a shape by slot, and the
## creatures' counters: the striga's erase, the vodník's wash, the mora's smear.

const DT: float = 1.0 / 60.0

var _field: WardField
var _player: PlayerState
var _roster: CreatureRoster


func before_test() -> void:
	_field = WardField.new(ContentLibrary.wards())
	_player = PlayerState.new()
	_player.limewash = 100.0
	_roster = CreatureRoster.new(ContentLibrary.creatures(), SimRng.new(5))


func _place(ward_id: StringName, at: Vector3, normal: Vector3 = Vector3.UP) -> Ward:
	return _field.place(_field.defs[ward_id], at, normal, Vector3.FORWARD).ward


func _count(events: Array[WardEvent], kind: WardEvent.Kind) -> int:
	return events.filter(func(event: WardEvent) -> bool: return event.kind == kind).size()


func test_slots_choose_the_shape_and_skip_shapes_not_owned() -> void:
	_player.give_ward(&"sun")
	_player.give_ward(&"star")
	assert_bool(_field.select_slot(3, _player)).is_true()
	assert_str(String(_field.selected)).is_equal("star")
	assert_bool(_field.select_slot(2, _player)).is_false()
	assert_str(String(_field.selected)).is_equal("star")
	_field.select_next(_player)
	assert_str(String(_field.selected)).is_equal("sun")


func test_a_knot_binds_walkers_to_forty_percent_and_reports_it_once() -> void:
	_place(&"knot", Vector3.ZERO)
	var inside: CreatureState = _roster.spawn(&"bubak", Vector3(0.5, 0, 0), Vector3.BACK)
	var outside: CreatureState = _roster.spawn(&"bubak", Vector3(5, 0, 0), Vector3.BACK)
	var first: Array[WardEvent] = _field.affect(_roster.creatures)
	assert_int(_count(first, WardEvent.Kind.BOUND)).is_equal(1)
	assert_float(inside.slow).is_equal_approx(0.4, 0.001)
	assert_float(outside.slow).is_equal(1.0)
	assert_int(_count(_field.affect(_roster.creatures), WardEvent.Kind.BOUND)).is_equal(0)
	inside.position = Vector3(6, 0, 0)
	_field.affect(_roster.creatures)
	assert_float(inside.slow).is_equal(1.0)


func test_a_star_pushes_back_to_the_side_a_creature_came_from_and_spends_charges() -> void:
	var star: Ward = _place(&"star", Vector3.ZERO)
	var across: Vector3 = star.across()
	var creature: CreatureState = _roster.spawn(&"bubak", across * 2.0, -across)
	_field.affect(_roster.creatures)
	creature.position = across * 0.3
	var events: Array[WardEvent] = _field.affect(_roster.creatures)
	assert_int(_count(events, WardEvent.Kind.REPELLED)).is_equal(1)
	assert_float(creature.push.dot(across)).is_greater(0.0)
	assert_int(star.charges).is_equal(star.def.charges - 1)
	assert_int(_count(_field.affect(_roster.creatures), WardEvent.Kind.REPELLED)).is_equal(0)


func test_a_star_with_no_pushes_left_is_spent() -> void:
	var star: Ward = _place(&"star", Vector3.ZERO)
	star.charges = 0
	var events: Array[WardEvent] = _field.affect(_roster.creatures)
	(
		assert_int(_count(events, WardEvent.Kind.GONE) + _count(events, WardEvent.Kind.WARNING))
		. is_greater(0)
	)
	_field.step(1.5)
	assert_bool(_field.wards.has(star)).is_false()


func test_a_star_strip_runs_across_the_painters_aim() -> void:
	var along: Vector3 = WardField.along_for(Ward.Surface.FLOOR, Vector3.UP, Vector3.FORWARD)
	assert_float(absf(along.dot(Vector3.FORWARD))).is_less(0.01)
	var star: Ward = _place(&"star", Vector3.ZERO)
	assert_bool(star.touches(star.along * 1.1, 0.3)).is_true()
	assert_bool(star.touches(star.across() * 1.1, 0.3)).is_false()


func test_bosses_take_the_bind_at_half_strength() -> void:
	var source: CreatureDef = load("res://content/creatures/bubak.tres")
	var boss: CreatureDef = source.duplicate()
	boss.size_class = CreatureDef.SizeClass.BOSS
	var creature: CreatureState = CreatureState.new(boss, 99, Vector3.ZERO)
	assert_float(WardEffects.strength(creature)).is_equal(0.5)
	_place(&"knot", Vector3.ZERO)
	var creatures: Array[CreatureState] = [creature]
	_field.affect(creatures)
	assert_float(creature.slow).is_equal_approx(0.7, 0.001)


func test_erasing_takes_two_seconds_and_recedes_when_interrupted() -> void:
	var ward: Ward = _place(&"knot", Vector3.ZERO)
	var events: Array[WardEvent] = []
	for tick: int in 60:
		events.append_array(_field.erase(ward, 2.0, DT))
		_field.step(DT)
	assert_int(_count(events, WardEvent.Kind.ERASING)).is_equal(1)
	assert_float(ward.erase_progress).is_equal_approx(0.5, 0.02)
	_field.step(0.5)
	assert_float(ward.erase_progress).is_less(0.5)
	for tick: int in 140:
		events.append_array(_field.erase(ward, 2.0, DT))
		_field.step(DT)
	assert_int(_count(events, WardEvent.Kind.ERASED)).is_equal(1)
	assert_bool(_field.wards.has(ward)).is_false()


func test_water_washes_floor_wards_and_leaves_wall_wards() -> void:
	var floor_ward: Ward = _place(&"sun", Vector3.ZERO)
	var wall_ward: Ward = _place(&"sun", Vector3(0.5, 1.2, 0), Vector3.BACK)
	var events: Array[WardEvent] = _field.wash_at(Vector3(0.3, 0, 0), 1.5)
	assert_int(_count(events, WardEvent.Kind.WASHED)).is_equal(1)
	assert_bool(floor_ward.acts()).is_false()
	assert_bool(wall_ward.acts()).is_true()
	_field.step(1.0)
	assert_bool(_field.wards.has(floor_ward)).is_false()


func test_a_smear_halves_what_is_left_and_only_on_walls() -> void:
	var wall_ward: Ward = _place(&"sun", Vector3(0, 1.2, 0), Vector3.BACK)
	_field.step(4.0)
	var left: float = wall_ward.def.lifetime - wall_ward.live_age
	assert_int(_count(_field.smear(wall_ward), WardEvent.Kind.SMEARED)).is_equal(1)
	assert_float(wall_ward.def.lifetime - wall_ward.live_age).is_equal_approx(left * 0.5, 0.001)
	assert_float(wall_ward.smear).is_equal(0.5)
	var floor_ward: Ward = _place(&"sun", Vector3(3, 0, 0))
	assert_int(_field.smear(floor_ward).size()).is_equal(0)


func test_the_nearest_acting_ward_is_the_strigas_target() -> void:
	var near: Ward = _place(&"sun", Vector3(2, 0, 0))
	_place(&"knot", Vector3(8, 0, 0))
	assert_object(_field.nearest(Vector3.ZERO, 10.0)).is_same(near)
	assert_object(_field.nearest(Vector3(30, 0, 0), 10.0)).is_null()


func test_the_resting_glow_of_each_shape() -> void:
	var star: Ward = _place(&"star", Vector3.ZERO)
	var full: float = WardRenderer.resting_glow(star, 0.0)
	star.charges = 0
	assert_float(WardRenderer.resting_glow(star, 0.0)).is_less(full)
	var knot: Ward = _place(&"knot", Vector3(4, 0, 0))
	assert_float(WardRenderer.resting_glow(knot, 0.0)).is_between(0.1, 0.18)
