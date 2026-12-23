class_name EraseWardState
extends BrainState
## The striga's counter to wards (docs/gdd.md "Wards" rule 5): she turns to the nearest
## ward within her reach and her grey wash creeps over it for erase_seconds. A hit breaks
## it off, the wash recedes (WardField) and she waits erase_cooldown before she tries again.

var _ward: Ward
var _done: bool = false


func enter(context: BrainContext) -> void:
	_done = false
	_ward = context.ward_field.nearest(creature().position, creature().def.erase_reach)
	intent().stand(&"erase")
	if _ward != null:
		intent().look_at_point(_ward.position)


func step(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	var field: WardField = context.ward_field
	if _ward == null or not field.wards.has(_ward) or not _ward.acts():
		_done = true
		return chase_state()
	if creature().hit_left > 0.0:
		return chase_state()
	if creature().position.distance_to(_ward.position) > def.erase_reach:
		_done = true
		return chase_state()
	intent().look_at_point(_ward.position)
	for event: WardEvent in field.erase(_ward, def.erase_seconds, context.dt):
		context.ward_events.append(event)
		if event.kind == WardEvent.Kind.ERASED:
			_done = true
	return chase_state() if _done else &""


func exit(_context: BrainContext) -> void:
	if not _done:
		brain.erase_cooldown = creature().def.erase_cooldown
