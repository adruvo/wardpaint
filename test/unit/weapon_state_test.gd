extends GdUnitTestSuite

const DT: float = 1.0 / 60.0

var _weapons: WeaponState
var _player: PlayerState
var _rng: SimRng


func before_test() -> void:
	_weapons = WeaponState.new(ContentLibrary.weapons())
	_player = PlayerState.new()
	_player.give_weapon(&"axe")
	_player.give_weapon(&"shotgun")
	_player.add_ammo(&"shells", 10)
	_rng = SimRng.new(42)


func _run(seconds: float, input: TickInput) -> Array[WeaponEvent]:
	var events: Array[WeaponEvent] = []
	for index: int in roundi(seconds / DT):
		events.append_array(_weapons.step(input, _player, _rng, DT))
	return events


func _ready_with(weapon: StringName) -> void:
	_weapons.select(weapon, _player)
	_run(1.0, TickInput.new())


func _count(events: Array[WeaponEvent], kind: WeaponEvent.Kind) -> int:
	return events.filter(func(event: WeaponEvent) -> bool: return event.kind == kind).size()


func test_raise_takes_its_time_before_firing() -> void:
	_weapons.select(&"shotgun", _player)
	var fire: TickInput = TickInput.new()
	fire.fire_held = true
	var early: Array[WeaponEvent] = _run(0.15, fire)
	assert_int(_count(early, WeaponEvent.Kind.SHOT)).is_equal(0)
	var later: Array[WeaponEvent] = _run(0.1, fire)
	assert_int(_count(later, WeaponEvent.Kind.SHOT)).is_equal(1)


func test_shotgun_refire_and_ammo() -> void:
	_ready_with(&"shotgun")
	var fire: TickInput = TickInput.new()
	fire.fire_held = true
	var events: Array[WeaponEvent] = _run(3.0, fire)
	assert_int(_count(events, WeaponEvent.Kind.SHOT)).is_equal(4)
	assert_int(_player.ammo_of(&"shells")).is_equal(6)


func test_empty_click_and_no_shot_without_shells() -> void:
	_player.ammo[&"shells"] = 0
	_ready_with(&"shotgun")
	var fire: TickInput = TickInput.new()
	fire.fire_held = true
	fire.fire_pressed = true
	var events: Array[WeaponEvent] = _weapons.step(fire, _player, _rng, DT)
	assert_int(_count(events, WeaponEvent.Kind.EMPTY)).is_equal(1)
	assert_int(_count(events, WeaponEvent.Kind.SHOT)).is_equal(0)


func test_pellets_stay_inside_the_cone_and_repeat_with_the_seed() -> void:
	var def: WeaponDef = _weapons.defs[&"shotgun"]
	var first: Array[Vector2] = WeaponState.spread_offsets(def, SimRng.new(9))
	var second: Array[Vector2] = WeaponState.spread_offsets(def, SimRng.new(9))
	assert_int(first.size()).is_equal(10)
	for index: int in first.size():
		assert_float(first[index].length()).is_less_equal(3.0 + 0.0001)
		assert_vector(first[index]).is_equal(second[index])


func test_pellets_cover_every_direction() -> void:
	var def: WeaponDef = _weapons.defs[&"shotgun"]
	var offsets: Array[Vector2] = WeaponState.spread_offsets(def, SimRng.new(3))
	var quadrants: Dictionary[int, bool] = {}
	for offset: Vector2 in offsets:
		quadrants[int(offset.x >= 0.0) * 2 + int(offset.y >= 0.0)] = true
	assert_int(quadrants.size()).is_equal(4)


func test_axe_connects_after_the_hit_delay_and_alternates_swings() -> void:
	_ready_with(&"axe")
	var fire: TickInput = TickInput.new()
	fire.fire_held = true
	var events: Array[WeaponEvent] = _weapons.step(fire, _player, _rng, DT)
	assert_int(_count(events, WeaponEvent.Kind.SWING)).is_equal(1)
	var hits: Array[WeaponEvent] = _run(0.1, TickInput.new())
	assert_int(_count(hits, WeaponEvent.Kind.MELEE_HIT)).is_equal(1)
	var swing_two: Array[WeaponEvent] = _run(0.5, fire)
	var combo: Array[WeaponEvent] = swing_two.filter(
		func(event: WeaponEvent) -> bool: return event.kind == WeaponEvent.Kind.MELEE_HIT
	)
	assert_int(combo.size()).is_equal(1)
	assert_int(combo[0].combo).is_equal(1)
	assert_float(combo[0].damage).is_equal_approx(70.0, 0.001)


func test_blocked_hands_do_not_fire() -> void:
	_ready_with(&"shotgun")
	_weapons.blocked = 0.5
	var fire: TickInput = TickInput.new()
	fire.fire_held = true
	assert_int(_count(_run(0.4, fire), WeaponEvent.Kind.SHOT)).is_equal(0)
	assert_int(_count(_run(0.2, fire), WeaponEvent.Kind.SHOT)).is_equal(1)


func test_slot_wheel_and_last_weapon() -> void:
	_ready_with(&"axe")
	var input: TickInput = TickInput.new()
	input.weapon_slot = 3
	_weapons.step(input, _player, _rng, DT)
	_run(1.0, TickInput.new())
	assert_str(String(_weapons.current)).is_equal("shotgun")
	var back: TickInput = TickInput.new()
	back.last_weapon_pressed = true
	_weapons.step(back, _player, _rng, DT)
	_run(1.0, TickInput.new())
	assert_str(String(_weapons.current)).is_equal("axe")
	assert_str(String(_weapons.cycled(1, _player))).is_equal("shotgun")
	assert_str(String(_weapons.cycled(-1, _player))).is_equal("shotgun")


func test_cannot_select_unowned() -> void:
	var player: PlayerState = PlayerState.new()
	assert_bool(_weapons.select(&"shotgun", player)).is_false()


func test_damage_falloff() -> void:
	var def: WeaponDef = _weapons.defs[&"shotgun"]
	assert_float(DamageModel.falloff(def, 5.0)).is_equal_approx(1.0, 0.001)
	assert_float(DamageModel.falloff(def, 14.0)).is_equal_approx(0.75, 0.001)
	assert_float(DamageModel.falloff(def, 30.0)).is_equal_approx(0.5, 0.001)
	var hit: HitInfo = HitInfo.new()
	hit.distance = 20.0
	assert_float(DamageModel.damage_of(def, 8.0, hit)).is_equal_approx(4.0, 0.001)


func test_knockback_scales_with_damage_dealt() -> void:
	var def: WeaponDef = _weapons.defs[&"shotgun"]
	var wolf: CreatureDef = load("res://content/creatures/wolf.tres")
	assert_float(DamageModel.knockback_of(def, 80.0, wolf)).is_equal_approx(4.0, 0.001)
	assert_float(DamageModel.knockback_of(def, 40.0, wolf)).is_equal_approx(2.0, 0.001)
