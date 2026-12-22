extends GdUnitTestSuite
## Brains on a flat test world: approach, wind-up timing, attack tokens, wolf circling and
## lunges one at a time, the pack breaking, burning, stagger.

var _driver: CreatureDriver


func before_test() -> void:
	_driver = CreatureDriver.new(7)


func _spawn(kind: StringName, where: Vector3, pack: StringName = &"") -> CreatureState:
	return _driver.roster.spawn(kind, where, -where, &"", pack, true)


func test_bubak_walks_up_winds_up_and_grabs() -> void:
	var bubak: CreatureState = _spawn(&"bubak", Vector3(0, 0, -12))
	_driver.run(2.0)
	assert_float(bubak.position.z).is_greater(-12.0 + 3.5)
	_driver.run(4.0)
	assert_int(_driver.count(CreatureEvent.Kind.WINDUP)).is_greater_equal(1)
	assert_int(_driver.count(CreatureEvent.Kind.HIT_PLAYER)).is_greater_equal(1)
	assert_float(_driver.damage_taken).is_greater_equal(15.0)


func test_windup_lasts_at_least_four_tenths_before_the_hit() -> void:
	_spawn(&"bubak", Vector3(0, 0, -1.8))
	var windup_tick: int = -1
	for tick: int in 120:
		var before: int = _driver.count(CreatureEvent.Kind.WINDUP)
		var hits_before: int = _driver.count(CreatureEvent.Kind.HIT_PLAYER)
		_driver.tick()
		if windup_tick < 0 and _driver.count(CreatureEvent.Kind.WINDUP) > before:
			windup_tick = tick
		if _driver.count(CreatureEvent.Kind.HIT_PLAYER) > hits_before:
			assert_int(windup_tick).is_not_equal(-1)
			assert_float(float(tick - windup_tick) / 60.0).is_greater_equal(0.4)
			return
	fail("the bubák never hit")


func test_never_more_than_three_attack_at_once() -> void:
	for index: int in 8:
		var angle: float = TAU * float(index) / 8.0
		_spawn(&"bubak", Vector3(sin(angle), 0, cos(angle)) * 6.0)
	_driver.run(12.0)
	assert_int(_driver.most_attackers).is_equal(3)


func test_an_unalerted_creature_notices_only_what_it_sees() -> void:
	var bubak: CreatureState = _driver.roster.spawn(
		&"bubak", Vector3(0, 0, -10), Vector3.BACK, &"", &"", false
	)
	_driver.query.block_line(Vector2i(-3, -5), Vector2i(3, -5))
	_driver.run(1.0)
	assert_str(String(_driver.state_of(bubak))).is_equal("idle")
	_driver.query.blocked.clear()
	_driver.run(0.5)
	assert_str(String(_driver.state_of(bubak))).is_not_equal("idle")


func test_a_shot_wakes_creatures_in_hearing_range() -> void:
	var near: CreatureState = _driver.roster.spawn(&"bubak", Vector3(0, 0, -20), Vector3.FORWARD)
	var far: CreatureState = _driver.roster.spawn(&"bubak", Vector3(0, 0, -80), Vector3.FORWARD)
	var woken: Array[CreatureEvent] = _driver.roster.noise(Vector3.ZERO, 40.0)
	assert_int(woken.size()).is_equal(1)
	assert_int(woken[0].creature_id).is_equal(near.id)
	assert_bool(_driver.roster.brain_of(far.id).perception.alerted).is_false()


func test_wolves_circle_then_lunge_one_at_a_time() -> void:
	for index: int in 4:
		var angle: float = TAU * float(index) / 4.0
		_spawn(&"wolf", Vector3(sin(angle), 0, cos(angle)) * 14.0, &"pack")
	_driver.run(1.0)
	var circling: int = 0
	for creature: CreatureState in _driver.roster.creatures:
		if _driver.state_of(creature) in [&"circle", &"alert"]:
			circling += 1
	assert_int(circling).is_equal(4)
	_driver.run(15.0)
	assert_int(_driver.count(CreatureEvent.Kind.ATTACK)).is_greater_equal(3)
	assert_int(_driver.most_lungers).is_equal(1)
	assert_int(_driver.count(CreatureEvent.Kind.HOWL)).is_equal(1)


func test_wolf_lunge_hits_for_twenty() -> void:
	_spawn(&"wolf", Vector3(0, 0, -10), &"lone")
	_driver.run(8.0)
	assert_int(_driver.count(CreatureEvent.Kind.HIT_PLAYER)).is_greater_equal(1)
	var hits: Array[CreatureEvent] = _driver.events.filter(
		func(event: CreatureEvent) -> bool: return event.kind == CreatureEvent.Kind.HIT_PLAYER
	)
	assert_float(hits[0].amount).is_equal_approx(20.0, 0.001)


func test_pack_flees_when_one_is_left() -> void:
	var wolves: Array[CreatureState] = []
	for index: int in 3:
		wolves.append(_spawn(&"wolf", Vector3(float(index) * 3.0, 0, -12), &"pack"))
	_driver.run(0.5)
	_driver.roster.hit(wolves[0].id, 100.0, Vector3.FORWARD, 0.0, Vector3.ZERO)
	_driver.run(0.2)
	assert_str(String(_driver.state_of(wolves[2]))).is_not_equal("flee")
	_driver.roster.hit(wolves[1].id, 100.0, Vector3.FORWARD, 0.0, Vector3.ZERO)
	_driver.run(0.2)
	assert_str(String(_driver.state_of(wolves[2]))).is_equal("flee")
	_driver.run(6.0)
	assert_bool(wolves[2].fled).is_true()
	assert_int(_driver.count(CreatureEvent.Kind.FLED)).is_equal(1)
	assert_int(_driver.roster.active_count()).is_equal(0)


func test_a_burning_wolf_scatters_and_a_burning_bubak_keeps_coming() -> void:
	var wolf: CreatureState = _spawn(&"wolf", Vector3(0, 0, -12), &"pack")
	_spawn(&"wolf", Vector3(4, 0, -12), &"pack")
	var bubak: CreatureState = _spawn(&"bubak", Vector3(0, 0, 12))
	_driver.run(2.0)
	wolf.ignite(3.0, 0.1)
	bubak.ignite(6.0, 0.1)
	_driver.run(0.1)
	assert_str(String(_driver.state_of(wolf))).is_equal("flee")
	assert_str(String(_driver.state_of(bubak))).is_equal("approach")
	assert_str(String(roster_brain(bubak).intent.animation)).is_equal("burn")
	_driver.run(3.5)
	assert_str(String(_driver.state_of(wolf))).is_not_equal("flee")


func test_a_heavy_hit_staggers_out_of_a_windup() -> void:
	var bubak: CreatureState = _spawn(&"bubak", Vector3(0, 0, -1.8))
	for tick: int in 60:
		_driver.tick()
		if _driver.state_of(bubak) == &"windup":
			break
	assert_str(String(_driver.state_of(bubak))).is_equal("windup")
	_driver.roster.hit(bubak.id, 30.0, Vector3.FORWARD, 4.0, Vector3.ZERO)
	_driver.tick()
	assert_str(String(_driver.state_of(bubak))).is_equal("stagger")
	assert_bool(_driver.roster.tokens.holds(bubak.id)).is_false()
	assert_int(_driver.count(CreatureEvent.Kind.HIT_PLAYER)).is_equal(0)


func test_a_light_hit_flinches_and_pushes_back() -> void:
	var bubak: CreatureState = _spawn(&"bubak", Vector3(0, 0, -10))
	_driver.run(0.5)
	var events: Array[CreatureEvent] = _driver.roster.hit(
		bubak.id, 10.0, Vector3.FORWARD, 2.0, Vector3.ZERO
	)
	assert_int(events.size()).is_equal(1)
	_driver.tick()
	assert_str(String(_driver.state_of(bubak))).is_equal("hurt")
	assert_float(bubak.push.length()).is_greater(0.0)


func test_death_ends_the_brain() -> void:
	var bubak: CreatureState = _spawn(&"bubak", Vector3(0, 0, -10))
	var events: Array[CreatureEvent] = _driver.roster.hit(
		bubak.id, 80.0, Vector3.FORWARD, 4.0, Vector3.ZERO
	)
	assert_int(events.back().kind).is_equal(CreatureEvent.Kind.DIED)
	_driver.tick()
	assert_str(String(_driver.state_of(bubak))).is_equal("dead")
	_driver.roster.forget(bubak.id)
	assert_int(_driver.roster.creatures.size()).is_equal(0)


func roster_brain(creature: CreatureState) -> Brain:
	return _driver.roster.brain_of(creature.id)
