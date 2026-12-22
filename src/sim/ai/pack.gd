class_name Pack
extends RefCounted
## A wolf pack: one lunge at a time, and the pack flees when too few are left.

var members: Array[CreatureState] = []
var flee_below: int = 2
var lunger: int = -1
var fleeing: bool = false
## Only the first wolf to notice the player howls.
var howled: bool = false


func add(creature: CreatureState) -> void:
	members.append(creature)
	creature.pack = self


func alive_count() -> int:
	var count: int = 0
	for member: CreatureState in members:
		if member.is_alive() and not member.fled:
			count += 1
	return count


## Called each tick; once the pack breaks it stays broken.
func update() -> void:
	if not fleeing and alive_count() < flee_below and members.size() >= flee_below:
		fleeing = true
	if lunger >= 0:
		for member: CreatureState in members:
			if member.id == lunger and not member.is_alive():
				lunger = -1


func try_lunge(creature_id: int) -> bool:
	if lunger == -1 or lunger == creature_id:
		lunger = creature_id
		return true
	return false


func end_lunge(creature_id: int) -> void:
	if lunger == creature_id:
		lunger = -1
