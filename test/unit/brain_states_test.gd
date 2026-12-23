extends GdUnitTestSuite
## The chase and attack states of a brain, one creature at a time: idle, alert, approach,
## circle, wind-up, attack and recovery, with their intents, events, tokens and damage.

const DT: float = BrainHarness.DT

var _h: BrainHarness


func before_test() -> void:
	_h = BrainHarness.new(11)


func test_idle_stands_until_alerted_then_alert_announces_it() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -20), false)
	brain.creature.facing = Vector3.FORWARD
	_h.tick(brain, 10)
	assert_str(String(brain.state_name)).is_equal("idle")
	assert_object(brain._state).is_instanceof(IdleState)
	assert_int(brain.intent.move).is_equal(Intent.Move.STAND)
	assert_str(String(brain.intent.animation)).is_equal("idle")
	brain.perception.alert_at(Vector3.ZERO)
	_h.tick(brain)
	assert_object(brain._state).is_instanceof(AlertState)
	assert_int(_h.count(CreatureEvent.Kind.ALERTED)).is_equal(1)
	assert_bool(brain.intent.has_face).is_true()
	assert_vector(brain.intent.face).is_equal(_h.context.player_position)


func test_alert_lasts_half_a_second_then_a_walker_approaches() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -10))
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("alert")
	_h.tick(brain, 28)
	assert_str(String(brain.state_name)).is_equal("alert")
	_h.tick(brain, 4)
	assert_str(String(brain.state_name)).is_equal("approach")
	assert_object(brain._state).is_instanceof(ApproachState)


func test_the_first_wolf_of_a_pack_howls_longer_and_the_next_only_alerts() -> void:
	var pack: Pack = Pack.new()
	var first: Brain = _h.brain(&"wolf", Vector3(-3, 0, -14), true, pack)
	var second: Brain = _h.brain(&"wolf", Vector3(3, 0, -14), true, pack)
	_h.tick(first)
	_h.tick(second)
	assert_bool(pack.howled).is_true()
	assert_str(String(first.intent.animation)).is_equal("howl")
	assert_str(String(second.intent.animation)).is_equal("idle")
	assert_int(_h.count(CreatureEvent.Kind.HOWL)).is_equal(1)
	assert_int(_h.count(CreatureEvent.Kind.ALERTED)).is_equal(1)
	_h.tick(first, 40)
	_h.tick(second, 40)
	assert_str(String(first.state_name)).is_equal("alert")
	assert_str(String(second.state_name)).is_equal("circle")
	_h.tick(first, 70)
	assert_str(String(first.state_name)).is_equal("circle")
	assert_object(first._state).is_instanceof(CircleState)


func test_approach_walks_the_path_to_the_player_at_walk_speed() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -10))
	assert_int(_h.until(brain, &"approach")).is_not_equal(-1)
	_h.tick(brain)
	assert_int(brain.intent.move).is_equal(Intent.Move.PATH)
	assert_vector(brain.intent.target).is_equal(_h.context.player_position)
	assert_float(brain.intent.speed).is_equal(brain.creature.def.walk_speed)
	assert_str(String(brain.intent.animation)).is_equal("move")
	assert_vector(brain.intent.face).is_equal(_h.context.player_position)


func test_approach_in_reach_takes_a_token_and_winds_up() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	assert_int(_h.until(brain, &"windup")).is_not_equal(-1)
	assert_object(brain._state).is_instanceof(WindupState)
	assert_bool(_h.context.tokens.holds(brain.creature.id)).is_true()
	assert_int(_h.count(CreatureEvent.Kind.WINDUP)).is_equal(1)
	assert_int(brain.intent.move).is_equal(Intent.Move.STAND)
	assert_str(String(brain.intent.animation)).is_equal("windup")


func test_approach_waits_while_every_token_is_taken() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	for other: int in [101, 102, 103]:
		_h.context.tokens.take(other)
	assert_int(_h.until(brain, &"approach")).is_not_equal(-1)
	_h.tick(brain, 60)
	assert_str(String(brain.state_name)).is_equal("approach")
	assert_int(_h.count(CreatureEvent.Kind.WINDUP)).is_equal(0)
	_h.context.tokens.release(101)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("windup")


func test_approach_does_not_attack_a_dead_player() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.context.player_alive = false
	_h.tick(brain, 120)
	assert_str(String(brain.state_name)).is_equal("approach")
	assert_int(_h.context.tokens.count()).is_equal(0)


func test_approach_gives_up_at_the_last_known_place_when_the_lead_is_gone() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -10), false)
	brain.start(_h.context, &"approach")
	brain.perception.alerted = true
	brain.perception.last_known = Vector3(0, 0, -9.5)
	brain.perception.since_seen = brain.creature.def.memory_seconds + 1.0
	_h.context.player_position = Vector3(0, 0, 60)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("idle")


func test_a_creature_that_lost_the_player_nearby_follows_the_scent_instead_of_idling() -> void:
	var bubak: Brain = _h.brain(&"bubak", Vector3(0, 0, -10), false)
	bubak.start(_h.context, &"approach")
	var wolf: Brain = _h.brain(&"wolf", Vector3(20, 0, -10), false)
	wolf.start(_h.context, &"circle")
	_h.query.block_line(Vector2i(-30, -4), Vector2i(30, -4))
	_h.context.player_position = Vector3(5, 0, 20)
	for brain: Brain in [bubak, wolf]:
		brain.perception.alerted = true
		brain.perception.last_known = brain.creature.position
		brain.perception.since_seen = brain.creature.def.memory_seconds + 1.0
		_h.tick(brain, 3)
		assert_str(String(brain.state_name)).is_not_equal("idle")
		assert_vector(brain.perception.last_known).is_equal(_h.context.player_position)
		assert_int(brain.intent.move).is_equal(Intent.Move.PATH)
		assert_vector(brain.intent.target).is_equal(_h.context.player_position)


func test_windup_lasts_its_seconds_then_aims_at_the_player() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"windup")
	var ticks: int = _h.until(brain, &"attack")
	var attack: AttackDef = brain.creature.def.first_attack()
	assert_float(float(ticks) * DT).is_greater_equal(attack.windup_seconds - 0.001)
	assert_float(float(ticks) * DT).is_less(attack.windup_seconds + 3.0 * DT)
	assert_vector(brain.attack_direction).is_equal_approx(Vector3.BACK, Vector3.ONE * 0.001)


func test_a_grab_hurts_the_player_once_then_recovers() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"attack")
	assert_object(brain._state).is_instanceof(AttackState)
	assert_int(_h.count(CreatureEvent.Kind.ATTACK)).is_equal(1)
	assert_int(brain.intent.move).is_equal(Intent.Move.STAND)
	assert_str(String(brain.intent.animation)).is_equal("attack")
	var ticks: int = _h.until(brain, &"recover")
	var attack: AttackDef = brain.creature.def.first_attack()
	assert_float(float(ticks) * DT).is_greater_equal(attack.active_seconds - 0.001)
	assert_float(_h.context.player_damage).is_equal(attack.damage)
	assert_vector(_h.context.player_damage_from).is_equal(brain.creature.position)
	assert_int(_h.count(CreatureEvent.Kind.HIT_PLAYER)).is_equal(1)


func test_an_attack_misses_a_player_who_stepped_out_of_reach() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"windup")
	_h.context.player_position = Vector3(0, 0, 5)
	assert_int(_h.until(brain, &"recover")).is_not_equal(-1)
	assert_float(_h.context.player_damage).is_equal(0.0)
	assert_int(_h.count(CreatureEvent.Kind.HIT_PLAYER)).is_equal(0)


func test_recover_holds_the_token_to_its_end_then_returns_to_the_chase() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"recover")
	assert_object(brain._state).is_instanceof(RecoverState)
	assert_str(String(brain.intent.animation)).is_equal("idle")
	var ticks: int = 0
	while brain.state_name == &"recover" and ticks < 600:
		assert_bool(_h.context.tokens.holds(brain.creature.id)).is_true()
		_h.tick(brain)
		ticks += 1
	var recovery: float = brain.creature.def.first_attack().recovery_seconds
	assert_float(float(ticks) * DT).is_equal_approx(recovery, 2.0 * DT)
	assert_str(String(brain.state_name)).is_equal("approach")
	assert_bool(_h.context.tokens.holds(brain.creature.id)).is_false()


func test_a_wolf_lunge_runs_straight_along_the_aimed_line() -> void:
	var brain: Brain = _h.brain(&"wolf", Vector3(0, 0, -10))
	assert_int(_h.until(brain, &"attack")).is_not_equal(-1)
	var attack: AttackDef = brain.creature.def.first_attack()
	var end: Vector3 = Vector3(0, 0, -10) + Vector3.BACK * attack.lunge_distance
	assert_int(brain.intent.move).is_equal(Intent.Move.DIRECT)
	assert_vector(brain.intent.target).is_equal_approx(end, Vector3.ONE * 0.001)
	assert_float(brain.intent.speed).is_equal(attack.lunge_speed)
	brain.creature.position = brain.intent.target
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("recover")
	assert_float(_h.context.player_damage).is_equal(attack.damage)


func test_circle_runs_back_to_the_ring_and_orbits_on_it() -> void:
	var far: Brain = _h.brain(&"wolf", Vector3(0, 0, -20))
	var near: Brain = _h.brain(&"wolf", Vector3(0, 0, -10))
	for brain: Brain in [far, near]:
		_h.until(brain, &"circle")
		_h.tick(brain)
		var ring: Vector3 = brain.intent.target - _h.context.player_position
		assert_float(ring.length()).is_equal_approx(brain.creature.def.circle_radius, 0.001)
		assert_vector(brain.intent.face).is_equal(_h.context.player_position)
	assert_float(far.intent.speed).is_equal(far.creature.def.run_speed)
	assert_str(String(far.intent.animation)).is_equal("run")
	assert_float(near.intent.speed).is_equal(near.creature.def.circle_speed)
	assert_str(String(near.intent.animation)).is_equal("move")


func test_a_circling_wolf_waits_while_a_packmate_lunges() -> void:
	var pack: Pack = Pack.new()
	var wolf: Brain = _h.brain(&"wolf", Vector3(-3, 0, -9), true, pack)
	var mate: Brain = _h.brain(&"wolf", Vector3(3, 0, -9), true, pack)
	pack.try_lunge(mate.creature.id)
	_h.tick(wolf, 300)
	assert_str(String(wolf.state_name)).is_equal("circle")
	assert_bool(_h.context.tokens.holds(wolf.creature.id)).is_false()
	pack.end_lunge(mate.creature.id)
	assert_int(_h.until(wolf, &"windup")).is_not_equal(-1)
	assert_int(pack.lunger).is_equal(wolf.creature.id)
	assert_bool(_h.context.tokens.holds(wolf.creature.id)).is_true()


func test_a_wolf_gives_back_the_pack_lunge_when_no_token_is_free() -> void:
	var pack: Pack = Pack.new()
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -9), true, pack)
	for other: int in [101, 102, 103]:
		_h.context.tokens.take(other)
	_h.tick(wolf, 300)
	assert_str(String(wolf.state_name)).is_equal("circle")
	assert_int(pack.lunger).is_equal(-1)


func test_a_circling_wolf_that_lost_sight_closes_in_instead_of_orbiting() -> void:
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -10))
	_h.until(wolf, &"circle")
	_h.query.block_line(Vector2i(-6, -4), Vector2i(6, -4))
	_h.tick(wolf, int(CircleState.LOST_SIGHT_SECONDS / DT) + 10)
	assert_str(String(wolf.state_name)).is_equal("circle")
	assert_int(wolf.intent.move).is_equal(Intent.Move.PATH)
	assert_vector(wolf.intent.target).is_equal(_h.context.player_position)
	assert_float(wolf.intent.speed).is_equal(wolf.creature.def.run_speed)
	_h.query.blocked.clear()
	_h.tick(wolf, 10)
	var ring: Vector3 = wolf.intent.target - _h.context.player_position
	assert_float(ring.length()).is_equal_approx(wolf.creature.def.circle_radius, 0.001)


func test_circle_goes_idle_when_the_lead_is_lost() -> void:
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -10), false)
	wolf.start(_h.context, &"circle")
	wolf.perception.alerted = true
	wolf.perception.since_seen = wolf.creature.def.memory_seconds + 1.0
	_h.context.player_position = Vector3(0, 0, 60)
	_h.tick(wolf)
	assert_str(String(wolf.state_name)).is_equal("idle")
