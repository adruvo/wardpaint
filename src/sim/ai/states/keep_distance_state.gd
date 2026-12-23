class_name KeepDistanceState
extends BrainState
## A skirmisher (the striga) holds keep_min to keep_max from the player. With perches in
## the level (roof ridges, wall tops) she leaps to the one that keeps her in that band and
## stays there; on the ground she walks back or closer. She erases the nearest ward within
## her reach and throws a curse bolt whenever her attack is ready.

## A perch still counts as in the band this much outside it, so she does not leap back and
## forth when the player stands near an edge.
const SLACK: float = 3.0
## Seconds on a perch before she leaps again.
const SETTLE_SECONDS: float = 1.2
## A perch closer than this is the one she stands on.
const ON_PERCH: float = 1.0
## How far she walks off in one decision when the player comes too close.
const RETREAT: float = 6.0


func enter(_context: BrainContext) -> void:
	intent().stand(&"idle")


func step(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	if not brain.perception.remembers(def.memory_seconds):
		return &"idle"
	intent().look_at_point(context.player_position)
	if _may_erase(context):
		return &"erase"
	if may_shoot(context):
		return &"windup"
	if def.leap_speed > 0.0 and not context.perches.is_empty():
		var next: StringName = _perch(context)
		if next != &"" or creature().perched:
			return next
	var distance: float = context.flat_distance(creature().position)
	if distance < def.keep_min:
		var away: Vector3 = creature().position - context.player_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
		intent().go(creature().position + away * RETREAT, def.run_speed, &"move")
	elif distance > def.keep_max:
		intent().go(brain.chase_goal(context), def.walk_speed, &"move")
	else:
		intent().stand(&"idle")
	return &""


func _may_erase(context: BrainContext) -> bool:
	var def: CreatureDef = creature().def
	if def.erase_reach <= 0.0 or brain.erase_cooldown > 0.0 or context.ward_field == null:
		return false
	return context.ward_field.nearest(creature().position, def.erase_reach) != null


## On a perch in the band she stays; otherwise she leaps to the nearest perch in the band
## once she has settled. Returns "leap", or nothing to stay.
func _perch(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	var here: Vector3 = creature().position
	var best: Vector3 = Vector3.INF
	var best_gap: float = INF
	for perch: Vector3 in context.perches:
		var gap: float = perch.distance_to(here)
		var standing: bool = gap < ON_PERCH
		var slack: float = SLACK if standing else 0.0
		var from_player: float = context.flat_distance(perch)
		if from_player < def.keep_min - slack or from_player > def.keep_max + slack:
			continue
		if standing:
			intent().stand(&"idle")
			return &""
		if gap < best_gap:
			best = perch
			best_gap = gap
	if best_gap == INF:
		return &""
	intent().stand(&"idle")
	if time < SETTLE_SECONDS:
		return &""
	brain.leap_target = best
	return &"leap"
