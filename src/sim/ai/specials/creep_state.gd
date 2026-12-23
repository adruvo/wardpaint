class_name CreepState
extends BrainState
## The mora's chase: low and fast, straight at a player she sees (her body climbs the
## fences and walls in the way), along the path to where she last knew them otherwise. Close
## enough, with an attack token, she rears up to pounce. A hit makes her flinch.


func enter(_context: BrainContext) -> void:
	intent().animation = &"move"


func step(context: BrainContext) -> StringName:
	if creature().hit_left > 0.0:
		return &"hurt"
	var def: CreatureDef = creature().def
	var sees: bool = brain.perception.sees
	var goal: Vector3 = brain.chase_goal(context)
	intent().go(goal, def.walk_speed, &"move", sees)
	intent().look_at_point(goal)
	if not brain.perception.remembers(def.memory_seconds):
		return &"idle" if creature().position.distance_to(goal) < 1.5 else &""
	var attack: AttackDef = def.first_attack()
	var distance: float = context.flat_distance(creature().position)
	var in_reach: bool = attack != null and distance <= attack.start_range
	if in_reach and sees and context.player_alive and not creature().on_wall:
		if context.tokens.take(creature().id):
			return &"windup"
	return &""
