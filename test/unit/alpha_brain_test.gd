extends GdUnitTestSuite
## The alpha wolf leads a pack: he gives the only howl, two wolves lunge at once while he
## lives, his howl calls strays back, and the pack does not break until he falls.

var _driver: CreatureDriver


func before_test() -> void:
	_driver = CreatureDriver.new(7)


func _pack(wolves: int) -> Array[CreatureState]:
	var members: Array[CreatureState] = []
	members.append(_driver.roster.spawn(&"alpha_wolf", Vector3(0, 0, -14), Vector3.BACK, &"", &"p"))
	for index: int in wolves:
		var angle: float = TAU * float(index + 1) / float(wolves + 1)
		var where: Vector3 = Vector3(sin(angle), 0, -cos(angle)) * 14.0
		members.append(_driver.roster.spawn(&"wolf", where, Vector3.BACK, &"", &"p"))
	return members


func _alert_all() -> void:
	for creature: CreatureState in _driver.roster.creatures:
		var brain: Brain = _driver.roster.brain_of(creature.id)
		brain.perception.alert_at(_driver.player)
		brain.perception.sees = true


func test_only_the_alpha_howls_when_the_pack_notices_the_player() -> void:
	var members: Array[CreatureState] = _pack(3)
	_alert_all()
	_driver.tick()
	assert_int(_driver.count(CreatureEvent.Kind.HOWL)).is_equal(1)
	var howls: Array[CreatureEvent] = _driver.events.filter(
		func(event: CreatureEvent) -> bool: return event.kind == CreatureEvent.Kind.HOWL
	)
	assert_int(howls[0].creature_id).is_equal(members[0].id)


func test_wolves_lunge_in_pairs_while_the_alpha_lives() -> void:
	_pack(3)
	_alert_all()
	_driver.run(15.0)
	assert_int(_driver.most_lungers).is_equal(2)
	assert_int(_driver.most_attackers).is_less_equal(3)


func test_the_pack_holds_after_losses_while_the_alpha_lives() -> void:
	var members: Array[CreatureState] = _pack(2)
	_alert_all()
	_driver.run(0.5)
	_driver.roster.hit(members[1].id, 200.0, Vector3.FORWARD, 0.0, Vector3.ZERO)
	_driver.roster.hit(members[2].id, 200.0, Vector3.FORWARD, 0.0, Vector3.ZERO)
	_driver.run(0.5)
	assert_str(String(_driver.state_of(members[0]))).is_not_equal("flee")
	assert_bool(members[0].pack.fleeing).is_false()


func test_the_alpha_howls_a_stray_back() -> void:
	var members: Array[CreatureState] = _pack(1)
	_alert_all()
	_driver.run(members[0].def.call_cooldown)
	var stray: CreatureState = members[1]
	var stray_brain: Brain = _driver.roster.brain_of(stray.id)
	var far: Vector3 = Vector3(0, 0, members[0].def.call_distance + 20.0)
	stray_brain.perception.alerted = false
	for index: int in 240:
		stray.position = far
		_driver.tick()
	assert_int(_driver.count(CreatureEvent.Kind.HOWL)).is_greater_equal(2)
	assert_int(members[0].pack.calls).is_greater_equal(1)
	var alpha: Brain = _driver.roster.brain_of(members[0].id)
	assert_object(alpha._states[&"call"]).is_instanceof(CallState)
	assert_bool(stray_brain.perception.alerted).is_true()
