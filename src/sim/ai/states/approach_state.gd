class_name ApproachState
extends BrainState
## Walks to the player along the navigation path and starts the attack when close enough
## and an attack token is free.


func enter(_context: BrainContext) -> void:
	intent().animation = &"move"


func step(context: BrainContext) -> StringName:
	var attack: AttackDef = creature().def.first_attack()
	var goal: Vector3 = brain.chase_goal(context)
	var clip: StringName = &"burn" if creature().is_burning() else &"move"
	intent().go(goal, creature().def.walk_speed, clip)
	intent().look_at_point(goal)
	if not brain.perception.remembers(creature().def.memory_seconds) and _arrived(goal):
		if not brain.perception.follow_scent(creature().position, context.player_position):
			return &"idle"
	var distance: float = context.flat_distance(creature().position)
	var in_reach: bool = attack != null and distance <= attack.start_range
	if in_reach and brain.perception.sees and context.player_alive:
		if context.tokens.take(creature().id):
			return &"windup"
	return &""


func _arrived(goal: Vector3) -> bool:
	return creature().position.distance_to(goal) < 1.5
