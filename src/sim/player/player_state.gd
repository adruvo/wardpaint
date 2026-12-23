class_name PlayerState
extends RefCounted
## Health, armour, limewash, ammo, weapons, wards and keys of the player (docs/gdd.md,
## "Health, armour, pickups" and "Wards" rule 6).

const MAX_HEALTH: float = 100.0
const MAX_OVERHEAL: float = 150.0
const OVERHEAL_DECAY: float = 1.0
const MAX_ARMOUR: float = 100.0
const ARMOUR_SHARE: float = 0.5
const MAX_LIMEWASH: float = 100.0
const LIMEWASH_FLOOR: float = 20.0
const LIMEWASH_FLOOR_RATE: float = 1.0

var health: float = MAX_HEALTH
var armour: float = 0.0
var limewash: float = 0.0
var ammo: Dictionary[StringName, int] = {}
## How much of each ammunition the painter can carry (content/ammo).
var ammo_max: Dictionary[StringName, int] = {}
var weapons: Array[StringName] = []
var wards: Array[StringName] = []
var keys: Array[StringName] = []
## Rule 6 of the wards: below the floor limewash refills slowly (off on Hollow Night).
var limewash_floor_refill: bool = true
## Seconds since the last damage, for the view (red vignette) and captions.
var since_damage: float = 1000.0


func _init() -> void:
	var kinds: Dictionary[StringName, AmmoDef] = ContentLibrary.ammo()
	for ammo_type: StringName in kinds:
		ammo_max[ammo_type] = kinds[ammo_type].max_amount


func is_alive() -> bool:
	return health > 0.0


## Applies damage after armour; returns the health actually lost.
func take_damage(amount: float) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	var absorbed: float = minf(armour, amount * ARMOUR_SHARE)
	armour -= absorbed
	var lost: float = minf(amount - absorbed, health)
	health -= lost
	since_damage = 0.0
	return lost


## Heals up to the cap (100, or 150 for the honey cake). False when it would give nothing,
## so the pickup stays in the world.
func heal(amount: float, cap: float = MAX_HEALTH) -> bool:
	if health >= cap or not is_alive():
		return false
	health = minf(health + amount, cap)
	return true


func add_armour(amount: float) -> bool:
	if armour >= MAX_ARMOUR:
		return false
	armour = minf(armour + amount, MAX_ARMOUR)
	return true


func add_limewash(amount: float) -> bool:
	if limewash >= MAX_LIMEWASH:
		return false
	limewash = minf(limewash + amount, MAX_LIMEWASH)
	return true


func spend_limewash(cost: float) -> bool:
	if limewash + 0.0001 < cost:
		return false
	limewash = maxf(limewash - cost, 0.0)
	return true


func ammo_of(ammo_type: StringName) -> int:
	return ammo.get(ammo_type, 0)


func add_ammo(ammo_type: StringName, amount: int) -> bool:
	var cap: int = ammo_max.get(ammo_type, 0)
	var have: int = ammo_of(ammo_type)
	if have >= cap:
		return false
	ammo[ammo_type] = mini(have + amount, cap)
	return true


func spend_ammo(ammo_type: StringName, amount: int) -> bool:
	var have: int = ammo_of(ammo_type)
	if have < amount:
		return false
	ammo[ammo_type] = have - amount
	return true


## True when the weapon was new.
func give_weapon(weapon: StringName) -> bool:
	if weapons.has(weapon):
		return false
	weapons.append(weapon)
	return true


func give_ward(ward: StringName) -> bool:
	if wards.has(ward):
		return false
	wards.append(ward)
	return true


func give_key(key: StringName) -> bool:
	if keys.has(key):
		return false
	keys.append(key)
	return true


func step(dt: float) -> void:
	since_damage += dt
	if health > MAX_HEALTH:
		health = maxf(health - OVERHEAL_DECAY * dt, MAX_HEALTH)
	if limewash_floor_refill and limewash < LIMEWASH_FLOOR:
		limewash = minf(limewash + LIMEWASH_FLOOR_RATE * dt, LIMEWASH_FLOOR)


## Plain data for the checkpoint in the save (docs/architecture.md, "run.player").
func snapshot() -> Dictionary:
	var ammo_copy: Dictionary = {}
	for ammo_type: StringName in ammo:
		ammo_copy[String(ammo_type)] = ammo[ammo_type]
	return {
		"health": health,
		"armour": armour,
		"limewash": limewash,
		"weapons": _strings(weapons),
		"wards": _strings(wards),
		"keys": _strings(keys),
		"ammo": ammo_copy,
	}


## Restores from snapshot(); bad or missing values keep a safe default.
func restore(data: Dictionary) -> void:
	health = clampf(_number(data.get("health"), MAX_HEALTH), 1.0, MAX_OVERHEAL)
	armour = clampf(_number(data.get("armour"), 0.0), 0.0, MAX_ARMOUR)
	limewash = clampf(_number(data.get("limewash"), 0.0), 0.0, MAX_LIMEWASH)
	weapons = _names(data.get("weapons"))
	wards = _names(data.get("wards"))
	keys = _names(data.get("keys"))
	ammo = {}
	var stored: Variant = data.get("ammo")
	if stored is Dictionary:
		var table: Dictionary = stored
		for key: Variant in table:
			var amount: float = _number(table[key], 0.0)
			var ammo_type: StringName = StringName(str(key))
			var cap: int = ammo_max.get(ammo_type, 0)
			ammo[ammo_type] = clampi(int(amount), 0, cap)


static func _strings(names: Array[StringName]) -> Array:
	var result: Array = []
	for item: StringName in names:
		result.append(String(item))
	return result


static func _names(value: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if value is Array:
		var items: Array = value
		for item: Variant in items:
			if item is String:
				result.append(StringName(str(item)))
	return result


static func _number(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback
