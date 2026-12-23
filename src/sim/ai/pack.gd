class_name Pack
extends RefCounted
## A wolf pack: one lunge at a time, and the pack flees when too few are left. A leader
## (the alpha wolf) changes that while he lives: the pack holds, two lunge at once, and
## his howl calls strays back (docs/gdd.md, "Creatures").

var members: Array[CreatureState] = []
var flee_below: int = 2
var lunger: int = -1
## The second lunger of a pair, only while a leader lives.
var partner: int = -1
var fleeing: bool = false
## Only the first wolf to notice the player howls (the leader, when there is one).
var howled: bool = false
## The leader of the pack, or null.
var leader: CreatureState
## Howls the leader has given; members answer each new one.
var calls: int = 0
var since_call: float = 0.0
## Members fallen since the last call.
var fallen: int = 0

var _dead: Array[int] = []


func add(creature: CreatureState) -> void:
	members.append(creature)
	creature.pack = self
	if creature.def.leads_pack and leader == null:
		leader = creature


func alive_count() -> int:
	var count: int = 0
	for member: CreatureState in members:
		if member.is_alive() and not member.fled:
			count += 1
	return count


func leader_alive() -> bool:
	return leader != null and leader.is_alive()


## Called each tick; once the pack breaks it stays broken. A living leader holds it.
func update(dt: float = 0.0) -> void:
	since_call += dt
	var breaks: bool = alive_count() < flee_below and members.size() >= flee_below
	if not fleeing and breaks and not leader_alive():
		fleeing = true
	for member: CreatureState in members:
		if not member.is_alive() and not _dead.has(member.id):
			_dead.append(member.id)
			fallen += 1
			end_lunge(member.id)


func try_lunge(creature_id: int) -> bool:
	if lunger == -1 or lunger == creature_id:
		lunger = creature_id
		return true
	if leader_alive() and (partner == -1 or partner == creature_id):
		partner = creature_id
		return true
	return false


## True while a lunge is under way that a second wolf may join.
func pair_open() -> bool:
	return leader_alive() and lunger != -1 and partner == -1


func end_lunge(creature_id: int) -> void:
	if lunger == creature_id:
		lunger = partner
		partner = -1
	elif partner == creature_id:
		partner = -1


## True when the leader should howl the pack back: a member strayed beyond the call
## distance from the player or fell since the last call, and the cooldown is over.
func wants_call(player_position: Vector3) -> bool:
	if not leader_alive() or since_call < leader.def.call_cooldown:
		return false
	if fallen > 0:
		return true
	for member: CreatureState in members:
		if member == leader or not member.is_alive() or member.fled:
			continue
		var gap: Vector3 = member.position - player_position
		if Vector2(gap.x, gap.z).length() > leader.def.call_distance:
			return true
	return false


func call_back() -> void:
	calls += 1
	since_call = 0.0
	fallen = 0
