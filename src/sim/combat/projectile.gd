class_name Projectile
extends RefCounted
## One thing in flight: where it is, how fast, who threw it and how hard it hits.

enum Thrower { PLAYER, CREATURE }

var id: int = 0
var def: ProjectileDef
var thrower: Thrower = Thrower.PLAYER
## Damage of a direct hit, or at the centre of the splash.
var damage: float = 0.0
## The weapon that launched it (player projectiles), for falloff, knockback and weak points.
var weapon: WeaponDef
var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var age: float = 0.0
var bounces_left: int = 0
var alive: bool = true
