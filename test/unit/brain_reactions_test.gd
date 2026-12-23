extends GdUnitTestSuite
## What overrides a brain's plan: light hits, heavy hits, fire, a broken pack and death,
## plus the shared rules of BrainState and Brain (chase state, sensing rate, aiming).

const DT: float = BrainHarness.DT

var _h: BrainHarness


func before_test() -> void:
	_h = BrainHarness.new(5)


func test_a_light_hit_flinches_a_moving_creature_for_its_hit_time() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -10))
	_h.until(brain, &"approach")
	brain.creature.take_hit(10.0, Vector3.FORWARD, 0.0)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("hurt")
	assert_object(brain._state).is_instanceof(HurtState)
	assert_int(brain.intent.move).is_equal(Intent.Move.STAND)
	assert_str(String(brain.intent.animation)).is_equal("hit")
	var ticks: int = _h.until(brain, &"approach")
	assert_float(float(ticks + 1) * DT).is_equal_approx(
		brain.creature.def.hit_react_seconds, 2.0 * DT
	)


func test_a_light_hit_does_not_interrupt_a_windup() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"windup")
	brain.creature.take_hit(10.0, Vector3.FORWARD, 0.0)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("windup")
	assert_int(_h.until(brain, &"attack")).is_not_equal(-1)


func test_a_heavy_hit_staggers_a_windup_frees_the_token_and_then_chases_again() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"windup")
	brain.creature.take_hit(30.0, Vector3.FORWARD, 0.0)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("stagger")
	assert_object(brain._state).is_instanceof(StaggerState)
	assert_str(String(brain.intent.animation)).is_equal("stagger")
	assert_bool(_h.context.tokens.holds(brain.creature.id)).is_false()
	var ticks: int = _h.until(brain, &"approach")
	assert_float(float(ticks + 1) * DT).is_equal_approx(
		brain.creature.def.stagger_seconds, 2.0 * DT
	)
	assert_int(_h.count(CreatureEvent.Kind.ATTACK)).is_equal(0)


func test_a_burning_wolf_runs_away_until_the_fire_is_out() -> void:
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -14))
	_h.until(wolf, &"circle")
	wolf.creature.ignite(1.0, 0.1)
	_h.tick(wolf)
	assert_str(String(wolf.state_name)).is_equal("flee")
	assert_object(wolf._state).is_instanceof(FleeState)
	assert_vector(wolf.intent.target).is_equal_approx(Vector3(0, 0, -22), Vector3.ONE * 0.001)
	assert_float(wolf.intent.speed).is_equal(wolf.creature.def.run_speed)
	assert_str(String(wolf.intent.animation)).is_equal("burn")
	var ticks: int = _h.until(wolf, &"circle")
	assert_float(float(ticks + 1) * DT).is_equal_approx(1.0, 2.0 * DT)
	assert_bool(wolf.creature.fled).is_false()


func test_a_burning_bubak_keeps_coming() -> void:
	var bubak: Brain = _h.brain(&"bubak", Vector3(0, 0, -10))
	_h.until(bubak, &"approach")
	bubak.creature.ignite(2.0, 0.1)
	_h.tick(bubak, 30)
	assert_str(String(bubak.state_name)).is_equal("approach")
	assert_str(String(bubak.intent.animation)).is_equal("burn")


func test_a_broken_pack_leaves_the_fight_only_when_far_enough_and_long_enough() -> void:
	var pack: Pack = Pack.new()
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -10), true, pack)
	var mate: Brain = _h.brain(&"wolf", Vector3(3, 0, -12), true, pack)
	_h.tick(wolf)
	mate.creature.take_hit(1000.0, Vector3.FORWARD, 0.0)
	_h.tick(mate)
	assert_bool(pack.fleeing).is_true()
	_h.tick(wolf)
	assert_str(String(wolf.state_name)).is_equal("flee")
	assert_str(String(wolf.intent.animation)).is_equal("run")
	_h.tick(wolf, 120)
	wolf.creature.position = Vector3(0, 0, -12)
	_h.tick(wolf, 90)
	assert_bool(wolf.creature.fled).is_false()
	assert_str(String(wolf.state_name)).is_equal("flee")
	wolf.creature.position = Vector3(0, 0, -20)
	_h.tick(wolf)
	assert_bool(wolf.creature.fled).is_true()
	_h.tick(wolf, 60)
	assert_str(String(wolf.state_name)).is_equal("flee")
	assert_int(_h.count(CreatureEvent.Kind.FLED)).is_equal(1)


func test_a_cornered_wolf_of_a_broken_pack_turns_and_fights() -> void:
	var pack: Pack = Pack.new()
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -8), true, pack)
	pack.add(CreatureState.new(_h.defs[&"wolf"], 99, Vector3(0, 0, -30)))
	pack.fleeing = true
	_h.tick(wolf)
	assert_str(String(wolf.state_name)).is_equal("flee")
	_h.tick(wolf, int(FleeState.CORNER_SECONDS / DT) + 2)
	assert_bool(wolf.cornered).is_true()
	assert_str(String(wolf.state_name)).is_not_equal("flee")
	assert_bool(wolf.creature.fled).is_false()
	_h.tick(wolf, 60)
	assert_str(String(wolf.state_name)).is_not_equal("flee")


func test_a_far_wolf_of_a_broken_pack_waits_three_seconds_before_it_is_gone() -> void:
	var pack: Pack = Pack.new()
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -25), true, pack)
	pack.add(CreatureState.new(_h.defs[&"wolf"], 99, Vector3(0, 0, -30)))
	pack.fleeing = true
	_h.tick(wolf)
	var ticks: int = 0
	while not wolf.creature.fled and ticks < 600:
		_h.tick(wolf)
		ticks += 1
	assert_float(float(ticks) * DT).is_equal_approx(FleeState.GONE_SECONDS, 2.0 * DT)


func test_fleeing_drops_a_held_attack_and_the_pack_lunge() -> void:
	var pack: Pack = Pack.new()
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -9), true, pack)
	_h.brain(&"wolf", Vector3(3, 0, -9), true, pack)
	_h.until(wolf, &"windup")
	assert_int(pack.lunger).is_equal(wolf.creature.id)
	pack.fleeing = true
	_h.tick(wolf)
	assert_str(String(wolf.state_name)).is_equal("flee")
	assert_bool(_h.context.tokens.holds(wolf.creature.id)).is_false()
	assert_int(pack.lunger).is_equal(-1)


func test_death_overrides_everything_and_releases_the_attack() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -1.8))
	_h.until(brain, &"windup")
	brain.creature.take_hit(1000.0, Vector3.FORWARD, 0.0)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("dead")
	assert_object(brain._state).is_instanceof(DeadState)
	assert_int(brain.intent.move).is_equal(Intent.Move.STAND)
	assert_str(String(brain.intent.animation)).is_equal("death")
	assert_bool(_h.context.tokens.holds(brain.creature.id)).is_false()
	brain.creature.stagger_left = 1.0
	_h.tick(brain, 120)
	assert_str(String(brain.state_name)).is_equal("dead")
	assert_int(_h.count(CreatureEvent.Kind.ATTACK)).is_equal(0)


func test_the_chase_state_is_circling_for_pack_hunters_and_approach_for_walkers() -> void:
	var bubak: Brain = _h.brain(&"bubak", Vector3(0, 0, -10))
	var wolf: Brain = _h.brain(&"wolf", Vector3(0, 0, -10))
	var bubak_state: BrainState = bubak._state
	var wolf_state: BrainState = wolf._state
	assert_str(String(bubak_state.chase_state())).is_equal("approach")
	assert_str(String(wolf_state.chase_state())).is_equal("circle")
	assert_object(bubak_state.creature()).is_same(bubak.creature)
	assert_object(bubak_state.intent()).is_same(bubak.intent)
	assert_object(bubak_state.brain).is_same(bubak)


func test_a_plain_brain_state_stays_put_and_does_nothing() -> void:
	var state: BrainState = BrainState.new()
	state.enter(_h.context)
	assert_str(String(state.step(_h.context))).is_equal("")
	state.exit(_h.context)
	assert_int(_h.context.events.size()).is_equal(0)


func test_perception_runs_every_third_tick_staggered_by_creature_id() -> void:
	var first: Brain = _h.brain(&"bubak", Vector3(-2, 0, -10), false)
	var second: Brain = _h.brain(&"bubak", Vector3(2, 0, -10), false)
	assert_int(first.creature.id % Brain.SENSE_EVERY_TICKS).is_equal(1)
	_h.tick(second)
	assert_bool(second.perception.alerted).is_true()
	_h.tick(first)
	assert_bool(first.perception.alerted).is_false()
	_h.tick(first)
	assert_bool(first.perception.alerted).is_true()


func test_an_attack_aims_flat_and_keeps_the_facing_without_a_direction() -> void:
	var brain: Brain = _h.brain(&"bubak", Vector3(0, 0, -10))
	brain.aim_attack(Vector3(10, 5, -10))
	assert_vector(brain.attack_direction).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.001)
	brain.aim_attack(Vector3(0, 3, -10))
	assert_vector(brain.attack_direction).is_equal(brain.creature.facing)
