extends GdUnitTestSuite
## Perception: sight needs range, the view cone (unless alerted or very close) and a clear
## line; hearing is limited by both the noise and the creature's ears; memory fades.

var _bubak: CreatureDef
var _query: GridWorldQuery


func before_test() -> void:
	_query = GridWorldQuery.new()
	for def: CreatureDef in ContentLibrary.creatures():
		if def.id == &"bubak":
			_bubak = def


## A bubák at the origin looking along -z.
func _creature() -> CreatureState:
	var creature: CreatureState = CreatureState.new(_bubak, 1, Vector3.ZERO)
	creature.facing = Vector3.FORWARD
	return creature


func _eye(x: float, z: float) -> Vector3:
	return Vector3(x, 1.7, z)


func test_a_player_in_front_and_in_range_is_seen_and_alerts_once() -> void:
	var perception: Perception = Perception.new()
	var creature: CreatureState = _creature()
	assert_bool(perception.sense(creature, _eye(0.0, -10.0), _query, 0.05)).is_true()
	assert_bool(perception.sees).is_true()
	assert_bool(perception.alerted).is_true()
	assert_vector(perception.last_known).is_equal(_eye(0.0, -10.0))
	assert_float(perception.since_seen).is_equal(0.0)
	assert_bool(perception.sense(creature, _eye(0.0, -9.0), _query, 0.05)).is_false()
	assert_bool(perception.sees).is_true()
	assert_vector(perception.last_known).is_equal(_eye(0.0, -9.0))


func test_a_player_beyond_sight_range_is_not_seen() -> void:
	var perception: Perception = Perception.new()
	var far: float = _bubak.sight_range + 5.0
	assert_bool(perception.sense(_creature(), _eye(0.0, -far), _query, 0.05)).is_false()
	assert_bool(perception.sees).is_false()
	assert_bool(perception.alerted).is_false()


func test_an_unalerted_creature_misses_a_player_behind_it() -> void:
	var perception: Perception = Perception.new()
	assert_bool(perception.sense(_creature(), _eye(0.0, 10.0), _query, 0.05)).is_false()
	assert_bool(perception.sees).is_false()


func test_a_player_within_three_metres_is_noticed_even_from_behind() -> void:
	var perception: Perception = Perception.new()
	assert_bool(perception.sense(_creature(), _eye(0.0, 2.0), _query, 0.05)).is_true()
	assert_bool(perception.sees).is_true()


func test_an_alerted_creature_sees_all_around() -> void:
	var perception: Perception = Perception.new()
	perception.alert_at(Vector3(0, 0, -5))
	perception.sense(_creature(), _eye(0.0, 10.0), _query, 0.05)
	assert_bool(perception.sees).is_true()
	assert_vector(perception.last_known).is_equal(_eye(0.0, 10.0))


func test_a_wall_in_between_blocks_sight_and_memory_ages() -> void:
	var perception: Perception = Perception.new()
	perception.alert_at(Vector3(0, 0, -10))
	_query.block_line(Vector2i(-3, -5), Vector2i(3, -5))
	perception.sense(_creature(), _eye(0.0, -10.0), _query, 0.5)
	perception.sense(_creature(), _eye(0.0, -10.0), _query, 0.5)
	assert_bool(perception.sees).is_false()
	assert_float(perception.since_seen).is_equal_approx(1.0, 0.0001)
	assert_vector(perception.last_known).is_equal(Vector3(0, 0, -10))


func test_memory_lasts_only_while_alerted_and_recent() -> void:
	var perception: Perception = Perception.new()
	assert_bool(perception.remembers(_bubak.memory_seconds)).is_false()
	perception.alert_at(Vector3.ZERO)
	assert_bool(perception.remembers(_bubak.memory_seconds)).is_true()
	perception.since_seen = _bubak.memory_seconds + 0.1
	assert_bool(perception.remembers(_bubak.memory_seconds)).is_false()


func test_a_shot_is_heard_only_within_the_smaller_of_noise_and_hearing_range() -> void:
	var perception: Perception = Perception.new()
	var creature: CreatureState = _creature()
	var beyond_ears: Vector3 = Vector3(0, 0, _bubak.hearing_range + 1.0)
	assert_bool(perception.hear(creature, beyond_ears, 100.0)).is_false()
	assert_bool(perception.hear(creature, Vector3(0, 0, 12), 10.0)).is_false()
	assert_bool(perception.alerted).is_false()
	assert_bool(perception.hear(creature, Vector3(0, 0, 8), 10.0)).is_true()
	assert_bool(perception.alerted).is_true()
	assert_vector(perception.last_known).is_equal(Vector3(0, 0, 8))
	assert_bool(perception.hear(creature, Vector3(0, 0, 6), 10.0)).is_false()
	assert_vector(perception.last_known).is_equal(Vector3(0, 0, 6))


func test_hearing_gives_a_lead_of_half_the_memory_but_never_shortens_a_fresher_one() -> void:
	var perception: Perception = Perception.new()
	var creature: CreatureState = _creature()
	perception.hear(creature, Vector3(0, 0, 5), 20.0)
	assert_float(perception.since_seen).is_equal_approx(_bubak.memory_seconds * 0.5, 0.0001)
	perception.since_seen = 1.0
	perception.hear(creature, Vector3(0, 0, 5), 20.0)
	assert_float(perception.since_seen).is_equal_approx(1.0, 0.0001)
