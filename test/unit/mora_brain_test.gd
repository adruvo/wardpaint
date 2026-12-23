extends GdUnitTestSuite
## The mora's brain (docs/gdd.md, the mora): she lurks unseen in a keyhole until the player
## comes near, a star over her way out holds her in, she pours out, creeps, rears up and
## pounces, and pinned under her the player can neither walk nor jump and loses 12 a second
## until any hit throws her off.

const DT: float = BrainHarness.DT

var _h: BrainHarness
var _wards: WardField


func before_test() -> void:
	_h = BrainHarness.new(5)
	_wards = WardField.new(ContentLibrary.wards())
	_h.context.ward_field = _wards


## Clears what one tick wrote into the shared context, as the roster does every tick.
func _fresh_tick() -> void:
	_h.context.player_damage = 0.0
	_h.context.pinned_by = -1


func test_she_starts_inside_out_of_reach_and_comes_out_when_the_player_is_near() -> void:
	var def: CreatureDef = _h.defs[&"mora"]
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -(def.emerge_distance + 3.0)), false)
	assert_str(String(brain.state_name)).is_equal("lurk")
	assert_object(brain._state).is_instanceof(LurkState)
	assert_bool(brain.creature.inside).is_true()
	assert_bool(brain.creature.targetable()).is_false()
	_h.tick(brain, 120)
	assert_str(String(brain.state_name)).is_equal("lurk")
	brain.creature.position = Vector3(0, 0, -(def.emerge_distance - 1.0))
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("emerge")
	assert_object(brain._state).is_instanceof(EmergeState)
	assert_bool(brain.creature.targetable()).is_true()
	assert_int(_h.count(CreatureEvent.Kind.EMERGED)).is_equal(1)
	assert_str(String(brain.intent.animation)).is_equal("emerge")
	_h.tick(brain, roundi(EmergeState.SECONDS / DT) + 1)
	assert_str(String(brain.state_name)).is_equal("creep")
	assert_object(brain._state).is_instanceof(CreepState)


func test_only_creatures_that_come_out_of_a_keyhole_start_inside_it() -> void:
	assert_str(String(BrainSpecials.first_state(_h.defs[&"mora"]))).is_equal("lurk")
	assert_str(String(BrainSpecials.first_state(_h.defs[&"vodnik"]))).is_equal("idle")
	assert_str(String(BrainSpecials.first_state(_h.defs[&"bubak"]))).is_equal("idle")
	assert_str(String(BrainSpecials.CHASE[CreatureDef.BrainKind.MORA])).is_equal("creep")
	assert_str(String(BrainSpecials.CHASE[CreatureDef.BrainKind.VODNIK])).is_equal("wade")


func test_a_star_over_her_way_out_holds_her_in() -> void:
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -4), false)
	var star: WardEvent = _wards.place(
		_wards.defs[&"star"], Vector3(0, 0.6, -4.2), Vector3.BACK, Vector3.FORWARD
	)
	assert_bool(LurkState.held_by_star(brain.creature, _wards)).is_true()
	_h.tick(brain, 60)
	assert_str(String(brain.state_name)).is_equal("lurk")
	_wards.clear()
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("emerge")
	assert_object(star.ward).is_not_null()


func test_she_creeps_straight_at_a_player_she_sees_and_rears_up_close() -> void:
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -12))
	brain.start(_h.context, &"creep")
	_h.tick(brain)
	assert_int(brain.intent.move).is_equal(Intent.Move.DIRECT)
	assert_float(brain.intent.speed).is_equal(brain.creature.def.walk_speed)
	_h.tick(brain, 30)
	assert_str(String(brain.state_name)).is_equal("creep")
	brain.creature.position = Vector3(0, 0, -3)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("windup")
	assert_bool(_h.context.tokens.holds(brain.creature.id)).is_true()


func test_on_a_wall_she_does_not_pounce() -> void:
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -3))
	brain.start(_h.context, &"creep")
	brain.creature.on_wall = true
	_h.tick(brain, 20)
	assert_str(String(brain.state_name)).is_equal("creep")


func test_the_pounce_lands_on_the_chest_and_pins_until_a_hit_throws_her_off() -> void:
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -1.2))
	var attack: AttackDef = brain.creature.def.first_attack()
	brain.aim_attack(_h.context.player_position)
	brain.start(_h.context, &"attack")
	_h.tick(brain)
	assert_object(brain._state).is_instanceof(PinPlayerState)
	assert_float(_h.context.player_damage).is_equal(attack.damage)
	assert_int(_h.count(CreatureEvent.Kind.PINNED)).is_equal(1)
	assert_str(String(brain.intent.animation)).is_equal("pin")
	var held: float = 0.0
	for index: int in 60:
		_fresh_tick()
		_h.tick(brain)
		held += _h.context.player_damage
		assert_int(_h.context.pinned_by).is_equal(brain.creature.id)
	assert_float(held).is_equal_approx(attack.hold_dps, 0.01)
	brain.creature.take_hit(5.0, Vector3.FORWARD, 0.0)
	_fresh_tick()
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("hurt")
	assert_int(_h.context.pinned_by).is_equal(-1)
	assert_int(_h.count(CreatureEvent.Kind.PIN_BROKEN)).is_equal(1)
	assert_float(brain.creature.push.length()).is_equal_approx(PinPlayerState.THROWN_SPEED, 0.01)
	assert_bool(_h.context.tokens.holds(brain.creature.id)).is_false()


func test_a_missed_pounce_ends_in_the_open() -> void:
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -5))
	brain.aim_attack(Vector3(20, 0, -5))
	brain.start(_h.context, &"attack")
	assert_object(brain._state).is_instanceof(PounceState)
	var ticks: int = _h.until(brain, &"recover", 120)
	assert_int(ticks).is_greater(0)
	assert_int(_h.count(CreatureEvent.Kind.PINNED)).is_equal(0)


func test_she_lets_go_of_a_dead_player() -> void:
	var brain: Brain = _h.brain(&"mora", Vector3(0, 0, -1))
	brain.start(_h.context, &"pin")
	_h.tick(brain)
	_h.context.player_alive = false
	_h.tick(brain, 2)
	assert_str(String(brain.state_name)).is_not_equal("pin")
