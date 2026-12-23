class_name WadeState
extends BrainState
## The vodník's chase: slow and heavy along the path. On the way he washes out a floor
## ward that lies toward the player, throws his hook at a player between arm's length and
## its reach, and spits water at a player within the jet's reach. Salt keeps his water out
## (CreatureState.doused_left); the hook still flies.


func enter(_context: BrainContext) -> void:
	intent().animation = &"move"


func step(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	var goal: Vector3 = brain.chase_goal(context)
	intent().go(goal, def.walk_speed, &"move")
	intent().look_at_point(goal)
	if not brain.perception.remembers(def.memory_seconds):
		return &"idle" if creature().position.distance_to(goal) < 1.5 else &""
	if not brain.perception.sees or not context.player_alive:
		return &""
	return _choose(context)


func _choose(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	var jet: AttackDef = def.attack_named(&"jet")
	var hook: AttackDef = def.attack_named(&"hook")
	var distance: float = context.flat_distance(creature().position)
	var wet: bool = creature().doused_left <= 0.0 and jet != null and brain.is_ready(jet.id)
	var choice: StringName = &""
	if wet and WashWardState.target(creature(), context, jet.start_range) != null:
		choice = &"wash"
	elif (
		hook != null
		and brain.is_ready(hook.id)
		and distance <= hook.start_range
		and distance >= hook.min_range
	):
		choice = &"hook_windup"
	elif wet and distance <= jet.start_range:
		choice = &"windup"
	if choice != &"" and context.tokens.take(creature().id):
		return choice
	return &""
