extends GdUnitTestSuite
## The vodník's brain (docs/gdd.md, the vodník): he wades slowly, spits water in an arc that
## lands on the player's chest, washes out floor wards in his way, throws his hook from up
## to 12 m to pull the player in, and salt keeps his water out.

const DT: float = BrainHarness.DT

var _h: BrainHarness
var _wards: WardField
var _flights: ProjectileSystem


func before_test() -> void:
	_h = BrainHarness.new(9)
	_wards = WardField.new(ContentLibrary.wards())
	_flights = ProjectileSystem.new()
	_h.context.ward_field = _wards
	_h.context.projectiles = _flights


## Flies everything thrown for up to the seconds; returns the events.
func _fly(seconds: float) -> Array[ProjectileEvent]:
	var events: Array[ProjectileEvent] = []
	var none: Array[CreatureState] = []
	for index: int in roundi(seconds / DT):
		events.append_array(_flights.step(DT, none, Vector3.ZERO, _h.query, _wards))
	return events


func _wade(where: Vector3) -> Brain:
	var brain: Brain = _h.brain(&"vodnik", where)
	brain.start(_h.context, &"wade")
	return brain


func test_out_of_reach_he_wades_slowly_toward_the_player() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -25))
	_h.tick(brain, 30)
	assert_str(String(brain.state_name)).is_equal("wade")
	assert_object(brain._state).is_instanceof(WadeState)
	assert_float(brain.intent.speed).is_equal(4.0)
	assert_vector(brain.intent.target).is_equal(Vector3.ZERO)


func test_his_jet_flies_in_an_arc_onto_the_players_chest() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -13))
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("windup")
	var jet: AttackDef = brain.creature.def.attack_named(&"jet")
	_h.tick(brain, roundi(jet.windup_seconds / DT) + 1)
	assert_object(brain._state).is_instanceof(JetState)
	assert_int(_h.context.launched.size()).is_equal(1)
	var shot: Projectile = _h.context.launched[0]
	assert_int(shot.thrower).is_equal(Projectile.Thrower.CREATURE)
	assert_float(shot.damage).is_equal(25.0)
	assert_float(shot.velocity.y).is_greater(0.0)
	var events: Array[ProjectileEvent] = _fly(3.0)
	assert_int(events.size()).is_equal(1)
	assert_int(events[0].kind).is_equal(ProjectileEvent.Kind.HIT_PLAYER)
	assert_float(Vector2(events[0].point.x, events[0].point.z).length()).is_less(0.8)
	assert_float(events[0].point.y).is_between(0.6, 1.6)
	assert_bool(brain.is_ready(jet.id)).is_false()


func test_salted_he_winds_up_but_spits_nothing() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -13))
	_h.tick(brain)
	assert_bool(brain.creature.douse()).is_true()
	_h.tick(brain, 60)
	assert_int(_h.count(CreatureEvent.Kind.ATTACK)).is_equal(1)
	assert_int(_h.context.launched.size()).is_equal(0)
	assert_bool(brain.creature.douse()).is_false()


func test_dry_he_does_not_start_a_jet() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -13))
	brain.creature.douse()
	_h.tick(brain, 20)
	assert_str(String(brain.state_name)).is_equal("wade")
	var dry: int = _h.until(brain, &"windup", roundi(brain.creature.def.salt_seconds / DT) + 30)
	assert_float(dry * DT).is_greater(brain.creature.def.salt_seconds - 0.5)


func test_the_hook_pulls_a_player_in_reach_off_their_feet_toward_him() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -9))
	var hook: AttackDef = brain.creature.def.attack_named(&"hook")
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("hook_windup")
	assert_object(brain._state).is_instanceof(HookWindupState)
	assert_int(_h.count(CreatureEvent.Kind.HOOK_WINDUP)).is_equal(1)
	var pulled: Vector3 = Vector3.ZERO
	var hurt: float = 0.0
	for index: int in roundi(hook.windup_seconds / DT) + 1:
		_h.context.player_push = Vector3.ZERO
		_h.context.player_damage = 0.0
		_h.tick(brain)
		pulled += _h.context.player_push
		hurt += _h.context.player_damage
	assert_object(brain._state).is_instanceof(HookPullState)
	assert_float(pulled.z).is_less(-hook.push_speed * 0.9)
	assert_float(pulled.y).is_equal(hook.push_lift)
	assert_float(hurt).is_equal(hook.damage)
	var thrown: Array[CreatureEvent] = _h.context.events.filter(
		func(event: CreatureEvent) -> bool: return event.kind == CreatureEvent.Kind.HOOKED
	)
	assert_float(thrown[0].amount).is_equal(1.0)
	assert_bool(brain.is_ready(hook.id)).is_false()


func test_the_hook_misses_a_player_he_cannot_see() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -9))
	_h.tick(brain)
	brain.perception.sees = false
	_h.query.block_line(Vector2i(-3, -5), Vector2i(3, -5))
	_h.context.player_push = Vector3.ZERO
	_h.until(brain, &"hook", 120)
	assert_vector(_h.context.player_push).is_equal(Vector3.ZERO)
	var thrown: Array[CreatureEvent] = _h.context.events.filter(
		func(event: CreatureEvent) -> bool: return event.kind == CreatureEvent.Kind.HOOKED
	)
	assert_float(thrown[0].amount).is_equal(0.0)


func test_too_close_for_the_hook_he_spits_instead() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -3))
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("windup")


func test_he_washes_out_a_floor_ward_in_his_way() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -13))
	var sun: WardEvent = _wards.place(_wards.defs[&"sun"], Vector3(0, 0, -6), Vector3.UP)
	assert_object(WashWardState.target(brain.creature, _h.context, 14.0)).is_same(sun.ward)
	_h.tick(brain)
	assert_str(String(brain.state_name)).is_equal("wash")
	assert_object(brain._state).is_instanceof(WashWardState)
	_h.tick(brain, roundi(brain.creature.def.attack_named(&"jet").windup_seconds / DT) + 1)
	assert_int(_h.context.launched.size()).is_equal(1)
	var washed: int = 0
	for event: ProjectileEvent in _fly(3.0):
		washed += ProjectileRules.wash(event, _wards).size()
	assert_int(washed).is_equal(1)
	assert_bool(sun.ward.acts()).is_false()


func test_a_ward_behind_him_or_on_a_wall_is_not_in_his_way() -> void:
	var brain: Brain = _wade(Vector3(0, 0, -13))
	_wards.place(_wards.defs[&"sun"], Vector3(0, 0, -17), Vector3.UP)
	_wards.place(_wards.defs[&"star"], Vector3(0, 1, -6), Vector3.BACK)
	assert_object(WashWardState.target(brain.creature, _h.context, 14.0)).is_null()
