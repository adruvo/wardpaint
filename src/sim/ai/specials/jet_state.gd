class_name JetState
extends BrainState
## The vodník spits his water jet on the line locked at the end of the wind-up, in an arc
## that lands on the player's chest. It hurts and knocks back on a hit and washes out the
## floor wards where it lands (ProjectileRules.wash). Salt during the wind-up leaves him
## dry: the spit comes out empty.

## Height above the player's feet the jet is aimed at.
const CHEST: float = 1.1


func enter(context: BrainContext) -> void:
	var attack: AttackDef = creature().def.first_attack()
	intent().stand(&"attack")
	intent().look_at_point(context.player_position)
	brain.cool_down(attack)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.ATTACK, creature().id))
	if creature().doused_left <= 0.0:
		throw_water(creature(), context, attack, context.player_position + Vector3.UP * CHEST)


func step(_context: BrainContext) -> StringName:
	return &"recover" if time >= creature().def.first_attack().active_seconds else &""


## Launches the attack's projectile from its launch point onto the target. Returns it, or
## null when the brain has no flight list (an error in the setup).
static func throw_water(
	subject: CreatureState, context: BrainContext, attack: AttackDef, target: Vector3
) -> Projectile:
	if context.projectiles == null or attack.projectile == null:
		push_error("Creature %s cannot throw %s" % [subject.def.id, attack.id])
		return null
	var from: Vector3 = subject.local_point(attack.launch_offset)
	var def: ProjectileDef = attack.projectile
	var direction: Vector3 = Ballistics.direction(from, target, def.speed, def.gravity)
	var shot: Projectile = context.projectiles.launch(
		def, from, direction, Projectile.Thrower.CREATURE, attack.damage
	)
	context.launched.append(shot)
	return shot
