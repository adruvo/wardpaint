class_name Loadout
extends RefCounted
## The least a level starts the painter with (the level file's "loadout",
## content/levels/README.md): weapons, wards, ammunition per type, limewash, health and
## armour. A level played without a carried run (level select, time trial, bot, tests) starts
## with exactly this; a carried run keeps the more of each.

var weapons: Array[StringName] = []
var wards: Array[StringName] = []
var ammo: Dictionary[StringName, int] = {}
var limewash: float = 0.0
var health: float = 0.0
var armour: float = 0.0


## Reads a "loadout" object; missing fields give nothing, broken ones are logged.
static func from_data(data: Dictionary) -> Loadout:
	var loadout: Loadout = Loadout.new()
	loadout.weapons = _names(data.get("weapons", []), "weapons")
	loadout.wards = _names(data.get("wards", []), "wards")
	var raw_ammo: Variant = data.get("ammo", {})
	if raw_ammo is Dictionary:
		var table: Dictionary = raw_ammo
		for key: Variant in table:
			var amount: float = _number(table[key], "ammo")
			if amount > 0.0:
				loadout.ammo[StringName(str(key))] = int(amount)
	else:
		push_error("Loadout field ammo is not an object")
	loadout.limewash = maxf(_number(data.get("limewash", 0), "limewash"), 0.0)
	loadout.health = maxf(_number(data.get("health", 0), "health"), 0.0)
	loadout.armour = maxf(_number(data.get("armour", 0), "armour"), 0.0)
	return loadout


func is_empty() -> bool:
	return (
		weapons.is_empty()
		and wards.is_empty()
		and ammo.is_empty()
		and limewash <= 0.0
		and health <= 0.0
		and armour <= 0.0
	)


## Raises the player to the loadout: every weapon and ward of it, and of each amount the
## more of what the player has and what the loadout gives, within the player's caps.
func apply(player: PlayerState) -> void:
	for weapon: StringName in weapons:
		player.give_weapon(weapon)
	for ward: StringName in wards:
		player.give_ward(ward)
	for ammo_type: StringName in ammo:
		var cap: int = player.ammo_max.get(ammo_type, 0)
		player.ammo[ammo_type] = clampi(maxi(player.ammo_of(ammo_type), ammo[ammo_type]), 0, cap)
	player.limewash = clampf(maxf(player.limewash, limewash), 0.0, PlayerState.MAX_LIMEWASH)
	player.health = clampf(maxf(player.health, health), 0.0, PlayerState.MAX_OVERHEAL)
	player.armour = clampf(maxf(player.armour, armour), 0.0, PlayerState.MAX_ARMOUR)


static func _names(value: Variant, field: String) -> Array[StringName]:
	var result: Array[StringName] = []
	if not value is Array:
		push_error("Loadout field %s is not a list" % field)
		return result
	var items: Array = value
	for item: Variant in items:
		if item is String:
			result.append(StringName(str(item)))
		else:
			push_error("Loadout field %s holds a non-name" % field)
	return result


static func _number(value: Variant, field: String) -> float:
	if value is float or value is int:
		var number: float = value
		if is_finite(number):
			return number
	push_error("Loadout field %s is not a number" % field)
	return 0.0
