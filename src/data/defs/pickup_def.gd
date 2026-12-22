class_name PickupDef
extends Resource
## A pickup lying in a level. A pickup the player cannot use stays in the world.

enum Kind { HEALTH, ARMOUR, LIMEWASH, AMMO, WEAPON, WARD, KEY, SKETCH }

@export var id: StringName = &""
@export var name_key: String = ""
@export var kind: Kind = Kind.HEALTH
@export var amount: float = 10.0
## Health pickups: the most health this one may give (100, or 150 for the honey cake).
@export var health_cap: float = 100.0
@export var ammo_type: StringName = &""
## Weapon, ward or key id this pickup grants.
@export var grants: StringName = &""
@export var sound: StringName = &""
@export var scene: String = ""
