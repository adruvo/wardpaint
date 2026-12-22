class_name PickupRules
extends RefCounted
## What a pickup gives. A pickup that would give nothing stays in the world.


## Applies the pickup. Returns true when it was taken.
static func apply(def: PickupDef, player: PlayerState, wards: WardField) -> bool:
	match def.kind:
		PickupDef.Kind.HEALTH:
			return player.heal(def.amount, def.health_cap)
		PickupDef.Kind.ARMOUR:
			return player.add_armour(def.amount)
		PickupDef.Kind.LIMEWASH:
			return player.add_limewash(def.amount)
		PickupDef.Kind.AMMO:
			return player.add_ammo(def.ammo_type, int(def.amount))
		PickupDef.Kind.WEAPON:
			var new_weapon: bool = player.give_weapon(def.grants)
			var got_ammo: bool = (
				def.ammo_type != &"" and player.add_ammo(def.ammo_type, int(def.amount))
			)
			return new_weapon or got_ammo
		PickupDef.Kind.WARD:
			var new_ward: bool = player.give_ward(def.grants)
			if new_ward and wards.selected == &"":
				wards.selected = def.grants
			var got_paint: bool = player.add_limewash(def.amount)
			return new_ward or got_paint
		PickupDef.Kind.KEY:
			return player.give_key(def.grants)
		PickupDef.Kind.SKETCH:
			return true
	return false
