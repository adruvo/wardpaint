class_name DamageModel
extends RefCounted
## Damage by distance, weak points and difficulty; knockback by creature size.


## 1 up to falloff_start, then linear down to falloff_min at falloff_end and beyond.
static func falloff(def: WeaponDef, distance: float) -> float:
	if distance <= def.falloff_start:
		return 1.0
	if distance >= def.falloff_end or def.falloff_end <= def.falloff_start:
		return def.falloff_min
	var progress: float = (distance - def.falloff_start) / (def.falloff_end - def.falloff_start)
	return lerpf(1.0, def.falloff_min, progress)


## Damage of one pellet or blade hit.
static func damage_of(def: WeaponDef, base: float, hit: HitInfo) -> float:
	var amount: float = base * falloff(def, hit.distance)
	if hit.pot >= 0:
		amount *= hit.pot_multiplier
	elif hit.weak_point:
		amount *= def.weak_point_multiplier
	return amount


## Marks a hit that lands on a closed soul pot: the creature's own multiplier replaces the
## weapon's weak point (docs/gdd.md, the vodník: pots x2).
static func mark_pot(hit: HitInfo, creature: CreatureState) -> void:
	hit.pot = creature.pot_at(hit.point)
	if hit.pot >= 0:
		hit.pot_multiplier = creature.def.pot_multiplier


## Knockback speed for a creature, scaled by the share of the full weapon damage dealt.
static func knockback_of(def: WeaponDef, dealt: float, creature: CreatureDef) -> float:
	var full: float = def.damage * float(maxi(def.pellets, 1))
	if full <= 0.0:
		return 0.0
	return def.knockback * clampf(dealt / full, 0.0, 1.0) * creature.knockback_scale
