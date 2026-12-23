extends GdUnitTestSuite


func test_armour_absorbs_half_the_damage() -> void:
	var player: PlayerState = PlayerState.new()
	player.armour = 25.0
	var lost: float = player.take_damage(20.0)
	assert_float(lost).is_equal_approx(10.0, 0.001)
	assert_float(player.armour).is_equal_approx(15.0, 0.001)
	assert_float(player.health).is_equal_approx(90.0, 0.001)


func test_armour_runs_out() -> void:
	var player: PlayerState = PlayerState.new()
	player.armour = 4.0
	player.take_damage(20.0)
	assert_float(player.armour).is_equal_approx(0.0, 0.001)
	assert_float(player.health).is_equal_approx(84.0, 0.001)


func test_death_at_zero() -> void:
	var player: PlayerState = PlayerState.new()
	player.take_damage(500.0)
	assert_bool(player.is_alive()).is_false()
	assert_float(player.health).is_equal_approx(0.0, 0.001)
	assert_float(player.take_damage(10.0)).is_equal_approx(0.0, 0.001)


func test_herb_does_not_overheal_and_stays_when_full() -> void:
	var player: PlayerState = PlayerState.new()
	assert_bool(player.heal(10.0)).is_false()
	player.health = 95.0
	assert_bool(player.heal(10.0)).is_true()
	assert_float(player.health).is_equal_approx(100.0, 0.001)


func test_honey_cake_overheals_to_150_and_decays_1_per_second() -> void:
	var player: PlayerState = PlayerState.new()
	assert_bool(player.heal(50.0, 150.0)).is_true()
	assert_float(player.health).is_equal_approx(150.0, 0.001)
	for index: int in 60:
		player.step(1.0 / 60.0)
	assert_float(player.health).is_equal_approx(149.0, 0.01)


func test_limewash_floor_refills_to_twenty_only() -> void:
	var player: PlayerState = PlayerState.new()
	player.limewash = 5.0
	for index: int in 600:
		player.step(0.1)
	assert_float(player.limewash).is_equal_approx(20.0, 0.001)
	player.limewash_floor_refill = false
	player.limewash = 5.0
	player.step(1.0)
	assert_float(player.limewash).is_equal_approx(5.0, 0.001)


func test_ammo_capped_and_spent() -> void:
	var player: PlayerState = PlayerState.new()
	assert_bool(player.add_ammo(&"shells", 50)).is_true()
	assert_int(player.ammo_of(&"shells")).is_equal(40)
	assert_bool(player.add_ammo(&"shells", 1)).is_false()
	assert_bool(player.spend_ammo(&"shells", 1)).is_true()
	assert_int(player.ammo_of(&"shells")).is_equal(39)
	assert_bool(player.add_ammo(&"no_such_ammo", 5)).is_false()
	assert_bool(player.add_ammo(&"nails", 250)).is_true()
	assert_int(player.ammo_of(&"nails")).is_equal(200)


func test_snapshot_round_trip() -> void:
	var player: PlayerState = PlayerState.new()
	player.health = 87.0
	player.armour = 25.0
	player.limewash = 60.0
	player.give_weapon(&"axe")
	player.give_weapon(&"shotgun")
	player.give_ward(&"sun")
	player.give_key(&"iron_key")
	player.add_ammo(&"shells", 18)
	var copy: PlayerState = PlayerState.new()
	var stored: Dictionary = JSON.parse_string(JSON.stringify(player.snapshot()))
	copy.restore(stored)
	assert_float(copy.health).is_equal_approx(87.0, 0.001)
	assert_float(copy.armour).is_equal_approx(25.0, 0.001)
	assert_float(copy.limewash).is_equal_approx(60.0, 0.001)
	assert_array(copy.weapons).contains_exactly([&"axe", &"shotgun"])
	assert_array(copy.wards).contains_exactly([&"sun"])
	assert_array(copy.keys).contains_exactly([&"iron_key"])
	assert_int(copy.ammo_of(&"shells")).is_equal(18)


func test_restore_ignores_broken_values() -> void:
	var player: PlayerState = PlayerState.new()
	player.restore({"health": "lots", "ammo": {"shells": 9999}, "weapons": [1, "axe"]})
	assert_float(player.health).is_equal_approx(100.0, 0.001)
	assert_int(player.ammo_of(&"shells")).is_equal(40)
	assert_array(player.weapons).contains_exactly([&"axe"])


func test_pickups_give_or_stay() -> void:
	var pickups: Dictionary[StringName, PickupDef] = ContentLibrary.pickups()
	var player: PlayerState = PlayerState.new()
	var wards: WardField = WardField.new(ContentLibrary.wards())
	assert_bool(PickupRules.apply(pickups[&"herb"], player, wards)).is_false()
	assert_bool(PickupRules.apply(pickups[&"shotgun"], player, wards)).is_true()
	assert_bool(player.weapons.has(&"shotgun")).is_true()
	assert_int(player.ammo_of(&"shells")).is_equal(12)
	assert_bool(PickupRules.apply(pickups[&"brush"], player, wards)).is_true()
	assert_str(String(wards.selected)).is_equal("sun")
	assert_float(player.limewash).is_equal_approx(40.0, 0.001)
	assert_bool(PickupRules.apply(pickups[&"iron_key"], player, wards)).is_true()
	assert_bool(PickupRules.apply(pickups[&"iron_key"], player, wards)).is_false()
	assert_bool(PickupRules.apply(pickups[&"honey_cake"], player, wards)).is_true()
	assert_float(player.health).is_equal_approx(150.0, 0.001)
	assert_bool(PickupRules.apply(pickups[&"sheepskin"], player, wards)).is_true()
	assert_bool(PickupRules.apply(pickups[&"sketch"], player, wards)).is_true()
