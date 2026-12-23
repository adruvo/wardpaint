class_name AttackState
extends BrainState
## The active window of an attack: a grab in place, a lunge along the aimed line, or a
## shot thrown at the player (a spark straight at the chest, a curse bolt on its arc). A
## grab or a lunge hurts the player once, on the first tick of the window in hit range;
## a shot hurts when it arrives (ProjectileSystem).

## Height above the player's feet that shots aim at.
const AIM_HEIGHT: float = 1.2

var _connected: bool = false
var _start: Vector3 = Vector3.ZERO


func enter(context: BrainContext) -> void:
	_connected = false
	_start = creature().position
	var attack: AttackDef = creature().def.first_attack()
	if attack.lunge_speed > 0.0:
		var end: Vector3 = _start + brain.attack_direction * attack.lunge_distance
		intent().go(end, attack.lunge_speed, &"attack", true)
	else:
		intent().stand(&"attack")
	intent().look_at_point(_start + brain.attack_direction * 4.0)
	context.tokens.take(creature().id)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.ATTACK, creature().id))
	if attack.is_ranged():
		_connected = true
		_shoot(attack, context)


func step(context: BrainContext) -> StringName:
	var attack: AttackDef = creature().def.first_attack()
	if not _connected and context.player_alive:
		var reach: float = creature().position.distance_to(context.player_position)
		if reach <= attack.hit_range:
			_connected = true
			context.player_damage += attack.damage
			context.player_damage_from = creature().position
			var hit: CreatureEvent = CreatureEvent.make(
				CreatureEvent.Kind.HIT_PLAYER, creature().id, attack.damage
			)
			context.events.append(hit)
	var travelled: float = creature().position.distance_to(_start)
	var lunge_over: bool = attack.lunge_speed > 0.0 and travelled >= attack.lunge_distance
	if time >= attack.active_seconds or lunge_over:
		return &"recover"
	return &""


func _shoot(attack: AttackDef, context: BrainContext) -> void:
	var def: ProjectileDef = attack.projectile
	var from: Vector3 = creature().position + Vector3.UP * attack.launch_height
	from += brain.attack_direction * creature().def.radius
	var target: Vector3 = context.player_position + Vector3.UP * AIM_HEIGHT
	var direction: Vector3 = Ballistics.launch_direction(from, target, def.speed, def.gravity)
	var shot: Projectile = context.projectiles.launch(
		def, from, direction, Projectile.Thrower.CREATURE, attack.damage
	)
	context.projectile_events.append(
		ProjectileEvent.make(ProjectileEvent.Kind.LAUNCHED, shot, from)
	)
