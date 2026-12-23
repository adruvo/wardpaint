class_name WashWardState
extends BrainState
## The vodník's counter to wards (docs/gdd.md "Wards" rule 5): he turns to a floor ward
## that lies toward the player, draws water and spits it onto the ward, which washes it out
## where the jet lands. The wind-up is the jet's own, with its sound and pose.

## Widest angle between the ward and the player, seen from him, for a ward "in the way".
const CONE_DEGREES: float = 60.0

var _target: Vector3 = Vector3.ZERO
var _thrown: bool = false


func enter(context: BrainContext) -> void:
	var ward: Ward = target(creature(), context, creature().def.first_attack().start_range)
	_target = ward.position if ward != null else context.player_position
	_thrown = false
	intent().stand(&"windup")
	intent().look_at_point(_target)
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.WINDUP, creature().id))


func step(context: BrainContext) -> StringName:
	var attack: AttackDef = creature().def.first_attack()
	intent().look_at_point(_target)
	if not _thrown and time >= attack.windup_seconds:
		_thrown = true
		brain.aim_attack(_target)
		brain.cool_down(attack)
		intent().stand(&"attack")
		context.events.append(CreatureEvent.make(CreatureEvent.Kind.ATTACK, creature().id))
		if creature().doused_left <= 0.0:
			JetState.throw_water(creature(), context, attack, _target)
	if _thrown and time >= attack.windup_seconds + attack.active_seconds:
		return &"recover"
	return &""


## The live floor ward within reach that lies toward the player, nearest first, or null.
static func target(subject: CreatureState, context: BrainContext, reach: float) -> Ward:
	if context.ward_field == null:
		return null
	var toward: Vector3 = context.player_position - subject.position
	toward.y = 0.0
	var best: Ward = null
	var best_distance: float = reach
	for ward: Ward in context.ward_field.wards:
		if ward.surface != Ward.Surface.FLOOR or not ward.acts():
			continue
		var offset: Vector3 = ward.position - subject.position
		offset.y = 0.0
		var distance: float = offset.length()
		if distance > best_distance or distance < 0.5:
			continue
		if rad_to_deg(offset.angle_to(toward)) <= CONE_DEGREES:
			best = ward
			best_distance = distance
	return best
