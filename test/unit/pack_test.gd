extends GdUnitTestSuite
## Pack: one lunge at a time, the pack breaks for good when too few members are left, and
## a dead lunger frees the lunge.

var _wolf: CreatureDef


func before_test() -> void:
	for def: CreatureDef in ContentLibrary.creatures():
		if def.id == &"wolf":
			_wolf = def


func _pack_of(size: int) -> Pack:
	var pack: Pack = Pack.new()
	pack.flee_below = _wolf.flee_below
	for index: int in size:
		pack.add(CreatureState.new(_wolf, index + 1, Vector3(float(index), 0.0, 0.0)))
	return pack


func test_adding_a_member_links_it_to_the_pack() -> void:
	var pack: Pack = Pack.new()
	var wolf: CreatureState = CreatureState.new(_wolf, 1, Vector3.ZERO)
	pack.add(wolf)
	assert_object(wolf.pack).is_same(pack)
	assert_int(pack.alive_count()).is_equal(1)


func test_alive_count_leaves_out_dead_and_fled_members() -> void:
	var pack: Pack = _pack_of(4)
	pack.members[0].health = 0.0
	pack.members[1].fled = true
	assert_int(pack.alive_count()).is_equal(2)


func test_the_pack_breaks_below_the_threshold_and_stays_broken() -> void:
	var pack: Pack = _pack_of(3)
	pack.members[0].health = 0.0
	pack.update()
	assert_bool(pack.fleeing).is_false()
	pack.members[1].health = 0.0
	pack.update()
	assert_bool(pack.fleeing).is_true()
	pack.members[0].health = 10.0
	pack.members[1].health = 10.0
	pack.update()
	assert_bool(pack.fleeing).is_true()


func test_a_lone_wolf_smaller_than_a_pack_never_breaks() -> void:
	var pack: Pack = _pack_of(1)
	pack.update()
	assert_bool(pack.fleeing).is_false()


func test_only_one_member_may_lunge_at_a_time() -> void:
	var pack: Pack = _pack_of(3)
	assert_bool(pack.try_lunge(1)).is_true()
	assert_bool(pack.try_lunge(1)).is_true()
	assert_bool(pack.try_lunge(2)).is_false()
	pack.end_lunge(2)
	assert_int(pack.lunger).is_equal(1)
	pack.end_lunge(1)
	assert_int(pack.lunger).is_equal(-1)
	assert_bool(pack.try_lunge(2)).is_true()


func test_a_dead_lunger_frees_the_lunge_on_update() -> void:
	var pack: Pack = _pack_of(3)
	pack.try_lunge(2)
	pack.update()
	assert_int(pack.lunger).is_equal(2)
	pack.members[1].health = 0.0
	pack.update()
	assert_int(pack.lunger).is_equal(-1)
	assert_bool(pack.try_lunge(3)).is_true()


func _led_pack(size: int) -> Pack:
	var pack: Pack = _pack_of(size)
	var alpha: CreatureDef = null
	for def: CreatureDef in ContentLibrary.creatures():
		if def.id == &"alpha_wolf":
			alpha = def
	pack.add(CreatureState.new(alpha, 99, Vector3(0, 0, -3)))
	return pack


func test_the_first_leading_member_becomes_the_leader() -> void:
	var pack: Pack = _led_pack(2)
	assert_int(pack.leader.id).is_equal(99)
	assert_bool(_pack_of(2).leader_alive()).is_false()


func test_a_led_pack_holds_while_the_leader_lives_and_breaks_when_he_falls() -> void:
	var pack: Pack = _led_pack(3)
	pack.members[0].health = 0.0
	pack.members[1].health = 0.0
	pack.members[2].health = 0.0
	pack.update(0.1)
	assert_bool(pack.fleeing).is_false()
	pack.leader.health = 0.0
	pack.update(0.1)
	assert_bool(pack.fleeing).is_true()
	assert_int(pack.alive_count()).is_equal(0)


func test_a_led_pack_lunges_in_pairs() -> void:
	var pack: Pack = _led_pack(3)
	assert_bool(pack.pair_open()).is_false()
	assert_bool(pack.try_lunge(1)).is_true()
	assert_bool(pack.pair_open()).is_true()
	assert_bool(pack.try_lunge(2)).is_true()
	assert_bool(pack.pair_open()).is_false()
	assert_bool(pack.try_lunge(3)).is_false()
	pack.end_lunge(1)
	assert_int(pack.lunger).is_equal(2)
	assert_int(pack.partner).is_equal(-1)
	pack.leader.health = 0.0
	pack.end_lunge(2)
	assert_bool(pack.try_lunge(3)).is_true()
	assert_bool(pack.try_lunge(1)).is_false()


func test_the_leader_calls_when_a_member_strays_or_falls_after_his_cooldown() -> void:
	var pack: Pack = _led_pack(2)
	var cooldown: float = pack.leader.def.call_cooldown
	pack.update(cooldown + 0.1)
	assert_bool(pack.wants_call(Vector3.ZERO)).is_false()
	pack.members[0].position = Vector3(0, 0, pack.leader.def.call_distance + 2.0)
	assert_bool(pack.wants_call(Vector3.ZERO)).is_true()
	pack.call_back()
	assert_int(pack.calls).is_equal(1)
	assert_bool(pack.wants_call(Vector3.ZERO)).is_false()
	pack.members[0].position = Vector3.ZERO
	pack.members[1].health = 0.0
	pack.update(cooldown + 0.1)
	assert_int(pack.fallen).is_equal(1)
	assert_bool(pack.wants_call(Vector3.ZERO)).is_true()
	pack.call_back()
	assert_int(pack.fallen).is_equal(0)
