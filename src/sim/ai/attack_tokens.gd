class_name AttackTokens
extends RefCounted
## At most a few creatures attack at once (docs/gdd.md encounter rules: 3). A creature
## must hold a token from its wind-up to the end of its recovery.

var limit: int = 3
var _holders: Array[int] = []


func _init(max_attackers: int = 3) -> void:
	limit = max_attackers


func take(creature_id: int) -> bool:
	if _holders.has(creature_id):
		return true
	if _holders.size() >= limit:
		return false
	_holders.append(creature_id)
	return true


func release(creature_id: int) -> void:
	_holders.erase(creature_id)


func holds(creature_id: int) -> bool:
	return _holders.has(creature_id)


func count() -> int:
	return _holders.size()


func clear() -> void:
	_holders.clear()
