extends GdUnitTestSuite
## The milestone 2 weapons in the rules: the nail crank's spin-up, ammunition per shot of
## the pepperbox, the sling and the bear rifle, weak points, and the content numbers that
## make each weapon what docs/gdd.md says it is.

const DT: float = 1.0 / 60.0

var _weapons: WeaponState
var _player: PlayerState
var _rng: SimRng


func before_test() -> void:
	_weapons = WeaponState.new(ContentLibrary.weapons())
	_player = PlayerState.new()
	for weapon: StringName in [&"revolver", &"nail_crank", &"sling", &"rifle"]:
		_player.give_weapon(weapon)
	_player.add_ammo(&"bullets", 100)
	_player.add_ammo(&"nails", 100)
	_player.add_ammo(&"salt_pots", 6)
	_rng = SimRng.new(7)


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


func _held() -> TickInput:
	var fire: TickInput = TickInput.new()
	fire.fire_held = true
	return fire


func test_the_crank_spins_up_before_the_first_nail_then_fires_ten_a_second() -> void:
	_ready_with(&"nail_crank")
	var start: Array[WeaponEvent] = _run(0.1, _held())
	assert_int(_count(start, WeaponEvent.Kind.SPIN_START)).is_equal(1)
	assert_int(_count(start, WeaponEvent.Kind.SHOT)).is_equal(0)
	var spun: Array[WeaponEvent] = _run(0.1, _held())
	assert_int(_count(spun, WeaponEvent.Kind.SHOT)).is_equal(1)
	var held: Array[WeaponEvent] = _run(1.0, _held())
	assert_int(_count(held, WeaponEvent.Kind.SHOT)).is_between(9, 11)
	var stop: Array[WeaponEvent] = _run(0.1, TickInput.new())
	assert_int(_count(stop, WeaponEvent.Kind.SPIN_STOP)).is_equal(1)
	assert_float(_weapons.spin()).is_equal(0.0)


func test_the_crank_does_not_spin_without_nails() -> void:
	_player.ammo[&"nails"] = 0
	_ready_with(&"nail_crank")
	var fire: TickInput = _held()
	fire.fire_pressed = true
	var events: Array[WeaponEvent] = _weapons.step(fire, _player, _rng, DT)
	assert_int(_count(events, WeaponEvent.Kind.EMPTY)).is_equal(1)
	assert_int(_count(_run(0.5, _held()), WeaponEvent.Kind.SPIN_START)).is_equal(0)


func test_ammunition_per_shot() -> void:
	_ready_with(&"revolver")
	assert_int(_count(_run(0.6, _held()), WeaponEvent.Kind.SHOT)).is_equal(3)
	assert_int(_player.ammo_of(&"bullets")).is_equal(97)
	_ready_with(&"sling")
	assert_int(_count(_run(1.0, _held()), WeaponEvent.Kind.SHOT)).is_equal(2)
	assert_int(_player.ammo_of(&"salt_pots")).is_equal(4)
	_ready_with(&"rifle")
	assert_int(_count(_run(0.1, _held()), WeaponEvent.Kind.SHOT)).is_equal(1)
	assert_int(_player.ammo_of(&"bullets")).is_equal(92)


func test_the_rifle_has_no_bullets_for_a_shot_below_five() -> void:
	_player.ammo[&"bullets"] = 4
	_ready_with(&"rifle")
	var fire: TickInput = _held()
	fire.fire_pressed = true
	var events: Array[WeaponEvent] = _weapons.step(fire, _player, _rng, DT)
	assert_int(_count(events, WeaponEvent.Kind.EMPTY)).is_equal(1)
	assert_int(_player.ammo_of(&"bullets")).is_equal(4)


func test_the_weapons_match_the_design_table() -> void:
	var revolver: WeaponDef = _weapons.defs[&"revolver"]
	assert_int(revolver.slot).is_equal(2)
	assert_float(revolver.damage).is_equal(24.0)
	assert_float(revolver.weak_point_multiplier).is_equal(1.5)
	var crank: WeaponDef = _weapons.defs[&"nail_crank"]
	assert_bool(crank.is_projectile()).is_true()
	assert_float(crank.projectile.speed).is_equal(900.0)
	assert_float(crank.spin_up_seconds).is_equal(0.15)
	var sling: WeaponDef = _weapons.defs[&"sling"]
	assert_int(sling.fire_kind).is_equal(WeaponDef.FireKind.LOB)
	assert_float(sling.projectile.splash_radius).is_equal(3.0)
	assert_int(sling.projectile.bounces).is_equal(1)
	var rifle: WeaponDef = _weapons.defs[&"rifle"]
	assert_int(rifle.pierce).is_equal(2)
	assert_int(rifle.ammo_per_shot).is_equal(5)
	assert_bool(rifle.trail).is_true()
	assert_float(sling.muzzle_flash).is_equal(0.0)


func test_weak_points_sit_on_the_head_of_each_creature() -> void:
	var def: CreatureDef = load("res://content/creatures/bubak.tres")
	var bubak: CreatureState = CreatureState.new(def, 1, Vector3.ZERO)
	bubak.facing = Vector3.FORWARD
	var head: Vector3 = Vector3(0.0, 1.76, 0.0) + Vector3.FORWARD * 0.4
	assert_bool(bubak.is_weak_point(head)).is_true()
	assert_bool(bubak.is_weak_point(Vector3(0.0, 0.9, 0.0))).is_false()
	bubak.facing = Vector3.BACK
	assert_bool(bubak.is_weak_point(head)).is_false()
