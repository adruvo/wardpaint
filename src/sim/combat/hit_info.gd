class_name HitInfo
extends RefCounted
## One ray or melee hit measured by the world layer and handed to the rules.

## Creature id, or -1 for the world.
var creature_id: int = -1
var point: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
var distance: float = 0.0
var matter: Matter.Kind = Matter.Kind.NONE
var weak_point: bool = false
## The closed soul pot it landed on (-1: none) and that pot's damage multiplier.
var pot: int = -1
var pot_multiplier: float = 1.0
## Direction the hit travelled, for knockback.
var direction: Vector3 = Vector3.FORWARD
## Scene path of what was hit in the world (doors, breakable walls), empty for none.
var collider_path: NodePath = NodePath()
## The world layer's handle of what was hit, so a piercing round can pass it next time.
var rid: RID = RID()


func hits_creature() -> bool:
	return creature_id >= 0
