extends GdUnitTestSuite
## Content validation: every resource under content/ loads, ids are unique, numbers are in
## range and every referenced file exists (docs/testing.md).


func test_weapons_are_valid() -> void:
	var ids: Array[StringName] = []
	var slots: Array[int] = []
	for def: WeaponDef in ContentLibrary.weapons():
		assert_bool(ids.has(def.id)).is_false()
		assert_bool(slots.has(def.slot)).is_false()
		ids.append(def.id)
		slots.append(def.slot)
		assert_int(def.slot).is_between(1, 6)
		assert_float(def.refire_seconds).is_greater(0.0)
		assert_float(def.damage).is_greater(0.0)
		(
			assert_bool(ResourceLoader.exists(def.view_model))
			. override_failure_message("missing view model %s" % def.view_model)
			. is_true()
		)
		_assert_key(def.name_key)
		if def.fire_kind == WeaponDef.FireKind.MELEE:
			assert_float(def.reach).is_greater(0.0)
			assert_float(def.hit_delay).is_less(def.refire_seconds)
	assert_array(ids).contains([&"axe", &"shotgun"])


func test_creatures_are_valid() -> void:
	for def: CreatureDef in ContentLibrary.creatures():
		assert_float(def.health).is_greater(0.0)
		assert_bool(def.attacks.is_empty()).is_false()
		for attack: AttackDef in def.attacks:
			assert_float(attack.windup_seconds).is_greater_equal(0.4)
			assert_float(attack.damage).is_greater(0.0)
		(
			assert_bool(ResourceLoader.exists(def.scene))
			. override_failure_message("missing creature scene %s" % def.scene)
			. is_true()
		)
		_assert_key(def.name_key)


func test_creature_projectiles_and_lunges_are_slower_than_a_sprinting_player() -> void:
	var motor: MotorDef = ContentLibrary.motor()
	for def: CreatureDef in ContentLibrary.creatures():
		assert_float(def.walk_speed).is_less(motor.top_speed)
		for attack: AttackDef in def.attacks:
			assert_float(attack.lunge_speed).is_less(motor.slide_speed)


func test_wards_are_valid() -> void:
	for def: WardDef in ContentLibrary.wards():
		assert_float(def.cost).is_greater(0.0)
		assert_float(def.paint_seconds).is_equal_approx(0.5, 0.001)
		assert_float(def.lifetime).is_greater(def.warn_seconds)
		_assert_key(def.name_key)


func test_pickups_are_valid() -> void:
	var weapons: Array[StringName] = []
	for weapon: WeaponDef in ContentLibrary.weapons():
		weapons.append(weapon.id)
	for def: PickupDef in ContentLibrary.pickups().values():
		_assert_key(def.name_key)
		assert_bool(def.sound != &"").is_true()
		if def.kind == PickupDef.Kind.WEAPON:
			assert_bool(weapons.has(def.grants)).is_true()


func _assert_key(key: String) -> void:
	assert_bool(key.is_empty()).is_false()
	for locale: String in ["en", "sk"]:
		TranslationServer.set_locale(locale)
		(
			assert_str(tr(key))
			. override_failure_message("no %s text for %s" % [locale, key])
			. is_not_equal(key)
		)
	TranslationServer.set_locale("en")


func test_every_ammunition_has_a_name_a_cap_and_a_pickup() -> void:
	var granted: Array[StringName] = []
	for pickup: PickupDef in ContentLibrary.pickups().values():
		if pickup.kind == PickupDef.Kind.AMMO:
			granted.append(pickup.ammo_type)
	for ammo: AmmoDef in ContentLibrary.ammo().values():
		assert_str(tr(ammo.name_key)).override_failure_message(ammo.name_key).is_not_equal(
			ammo.name_key
		)
		assert_int(ammo.max_amount).is_greater(0)
		assert_bool(granted.has(ammo.id)).override_failure_message(String(ammo.id)).is_true()


func test_every_new_pickup_has_its_own_look() -> void:
	for id: StringName in [&"revolver", &"nail_crank", &"sling", &"rifle", &"salt_pots"]:
		var root: Node3D = Node3D.new()
		assert_bool(PickupLooks.build(root, id)).override_failure_message(String(id)).is_true()
		assert_int(root.get_child_count()).is_greater(0)
		root.free()
	var none: Node3D = Node3D.new()
	assert_bool(PickupLooks.build(none, &"shells")).is_false()
	none.free()
