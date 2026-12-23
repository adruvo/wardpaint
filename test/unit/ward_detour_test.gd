extends GdUnitTestSuite
## Walkers path round live floor wards when a way round is at most 1.5 times as long
## (docs/gdd.md "Wards" rule 4), through a waypoint beside the ward or another open gate.

const DT: float = 1.0 / 60.0
const BODY: float = 0.4

var _field: WardField
var _query: GridWorldQuery
var _bubak_def: CreatureDef = load("res://content/creatures/bubak.tres")


func before_test() -> void:
	_field = WardField.new(ContentLibrary.wards())
	_query = GridWorldQuery.new()


func _live(ward_id: StringName, where: Vector3) -> Ward:
	var event: WardEvent = _field.place(_field.defs[ward_id], where, Vector3.UP, Vector3.FORWARD)
	for index: int in 60:
		_field.step(DT)
	assert_bool(event.ward.acts()).is_true()
	return event.ward


## A fence along z = 0 from x = -30 to 30 with a gap of two cells from each given x (its
## middle at x + 1).
func _fence_with_gaps(gaps: Array[int]) -> void:
	for x: int in range(-30, 31):
		if gaps.has(x) or gaps.has(x - 1):
			continue
		_query.block(Vector2i(x, 0))


func test_open_ground_goes_round_the_ward() -> void:
	var ward: Ward = _live(&"sun", Vector3(0.0, 0.0, 0.0))
	var from: Vector3 = Vector3(0.2, 0.0, 10.0)
	var goal: Vector3 = Vector3(0.0, 0.0, -10.0)
	var around: Variant = WardDetour.route(from, goal, _field.wards, _query, BODY)
	assert_bool(around is Vector3).is_true()
	var side: Vector3 = around
	assert_bool(ward.touches(side, BODY)).is_false()
	var way: float = from.distance_to(side) + side.distance_to(goal)
	assert_float(way).is_less_equal(from.distance_to(goal) * WardDetour.DETOUR_LIMIT)


func test_no_ward_on_the_way_means_no_detour() -> void:
	_live(&"sun", Vector3(8.0, 0.0, 0.0))
	var around: Variant = WardDetour.route(
		Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, -10.0), _field.wards, _query, BODY
	)
	assert_bool(around == null).is_true()


func test_a_ward_in_the_only_gate_is_walked_through() -> void:
	_fence_with_gaps([0])
	_live(&"sun", Vector3(1.0, 0.0, 0.5))
	var around: Variant = WardDetour.route(
		Vector3(1.0, 0.0, 8.0), Vector3(1.0, 0.0, -8.0), _field.wards, _query, BODY
	)
	assert_bool(around == null).is_true()


func test_a_near_second_gate_is_taken() -> void:
	_fence_with_gaps([0, 6])
	_query.open_passages = PackedVector3Array([Vector3(1.0, 0.0, 0.5), Vector3(7.0, 0.0, 0.5)])
	_live(&"sun", Vector3(1.0, 0.0, 0.5))
	var around: Variant = WardDetour.route(
		Vector3(1.0, 0.0, 8.0), Vector3(1.0, 0.0, -8.0), _field.wards, _query, BODY
	)
	assert_bool(around is Vector3).is_true()
	var side: Vector3 = around
	assert_float(side.x).is_equal_approx(7.0, 0.01)


func test_a_far_second_gate_is_not_worth_it() -> void:
	_fence_with_gaps([0, 20])
	_query.open_passages = PackedVector3Array([Vector3(1.0, 0.0, 0.5), Vector3(21.0, 0.0, 0.5)])
	_live(&"sun", Vector3(1.0, 0.0, 0.5))
	var around: Variant = WardDetour.route(
		Vector3(1.0, 0.0, 8.0), Vector3(1.0, 0.0, -8.0), _field.wards, _query, BODY
	)
	assert_bool(around == null).is_true()


func test_a_washed_ward_or_one_on_a_wall_is_ignored() -> void:
	var washed: Ward = _live(&"sun", Vector3.ZERO)
	washed.washed = true
	_field.place(_field.defs[&"knot"], Vector3(0.0, 1.0, 0.0), Vector3.RIGHT)
	var around: Variant = WardDetour.route(
		Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, -10.0), _field.wards, _query, BODY
	)
	assert_bool(around == null).is_true()


func test_brain_bends_its_path_and_flyers_do_not() -> void:
	_live(&"sun", Vector3(0.0, 0.0, 0.0))
	var creature: CreatureState = CreatureState.new(_bubak_def, 1, Vector3(0.2, 0.0, 10.0))
	var intent: Intent = Intent.new()
	intent.go(Vector3(0.0, 0.0, -10.0), 3.5, &"move")
	var detour: WardDetour = WardDetour.new()
	detour.apply(intent, creature, _field.wards, _query, DT)
	assert_bool(detour.active).is_true()
	assert_vector(intent.target).is_equal(detour.waypoint)
	var lunge: Intent = Intent.new()
	lunge.go(Vector3(0.0, 0.0, -10.0), 13.0, &"lunge", true)
	detour.apply(lunge, creature, _field.wards, _query, DT)
	assert_vector(lunge.target).is_equal(Vector3(0.0, 0.0, -10.0))
	var flyer_def: CreatureDef = _bubak_def.duplicate()
	flyer_def.fears_wards = false
	var flyer: CreatureState = CreatureState.new(flyer_def, 2, Vector3(0.2, 0.0, 10.0))
	var straight: Intent = Intent.new()
	straight.go(Vector3(0.0, 0.0, -10.0), 3.5, &"move")
	WardDetour.new().apply(straight, flyer, _field.wards, _query, DT)
	assert_vector(straight.target).is_equal(Vector3(0.0, 0.0, -10.0))


func test_reaching_the_waypoint_heads_for_the_goal_again() -> void:
	_live(&"sun", Vector3(0.0, 0.0, 0.0))
	var creature: CreatureState = CreatureState.new(_bubak_def, 1, Vector3(0.2, 0.0, 10.0))
	var detour: WardDetour = WardDetour.new()
	var intent: Intent = Intent.new()
	intent.go(Vector3(0.0, 0.0, -10.0), 3.5, &"move")
	detour.apply(intent, creature, _field.wards, _query, DT)
	creature.position = detour.waypoint
	var next: Intent = Intent.new()
	next.go(Vector3(0.0, 0.0, -10.0), 3.5, &"move")
	detour.apply(next, creature, _field.wards, _query, DT)
	assert_bool(detour.active).is_false()
	assert_vector(next.target).is_equal(Vector3(0.0, 0.0, -10.0))


func test_a_creature_held_on_its_way_round_gives_up_and_walks_straight_on() -> void:
	_live(&"sun", Vector3(0.0, 0.0, 0.0))
	var creature: CreatureState = CreatureState.new(_bubak_def, 1, Vector3(0.2, 0.0, 10.0))
	var detour: WardDetour = WardDetour.new()
	var goal: Vector3 = Vector3(0.0, 0.0, -10.0)
	var ticks: int = int(WardDetour.STALL_SECONDS / DT) + 4
	var intent: Intent = Intent.new()
	for index: int in ticks:
		intent.go(goal, 3.5, &"move")
		detour.apply(intent, creature, _field.wards, _query, DT)
	assert_bool(detour.active).is_false()
	assert_vector(intent.target).is_equal(goal)
	for index: int in int(WardDetour.BRAVE_SECONDS / DT) - 10:
		intent.go(goal, 3.5, &"move")
		detour.apply(intent, creature, _field.wards, _query, DT)
		assert_vector(intent.target).is_equal(goal)
	for index: int in 20:
		intent.go(goal, 3.5, &"move")
		detour.apply(intent, creature, _field.wards, _query, DT)
	assert_bool(detour.active).is_true()


func test_only_wards_a_detour_could_reach_are_looked_at() -> void:
	var near: Ward = _live(&"sun", Vector3(2.0, 0.0, 0.0))
	_live(&"sun", Vector3(40.0, 0.0, 0.0))
	var found: Array[Ward] = WardDetour.near_wards(
		Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, -10.0), _field.wards, BODY
	)
	assert_int(found.size()).is_equal(1)
	assert_object(found[0]).is_same(near)


func test_creatures_spread_their_looks_over_the_ticks() -> void:
	_live(&"sun", Vector3(0.0, 0.0, 0.0))
	var creature: CreatureState = CreatureState.new(_bubak_def, 15, Vector3(0.2, 0.0, 10.0))
	var detour: WardDetour = WardDetour.new(creature.id)
	var intent: Intent = Intent.new()
	intent.go(Vector3(0.0, 0.0, -10.0), 3.5, &"move")
	detour.apply(intent, creature, _field.wards, _query, DT)
	assert_bool(detour.active).is_false()
	for index: int in int(WardDetour.RECHECK_SECONDS / DT):
		intent.go(Vector3(0.0, 0.0, -10.0), 3.5, &"move")
		detour.apply(intent, creature, _field.wards, _query, DT)
	assert_bool(detour.active).is_true()
