class_name BotHarmWatch
extends RefCounted
## A target the bot fights for NO_HARM_SECONDS without taking any health off it (behind a
## locked gate, out of reach of what it carries) is left alone for IGNORE_SECONDS, so the
## route and its waits go on instead of a fight that can never end.

const NO_HARM_SECONDS: float = 10.0
const IGNORE_SECONDS: float = 20.0

## Creature id to the report time until which the bot leaves it alone.
var ignored: Dictionary[int, float] = {}

var _id: int = -1
var _health: float = 0.0
var _time: float = 0.0


func watch(target: CreatureState, dt: float, now: float) -> void:
	if target.id != _id or target.health < _health - 0.01:
		_id = target.id
		_health = target.health
		_time = 0.0
		return
	_time += dt
	if _time >= NO_HARM_SECONDS:
		ignored[target.id] = now + IGNORE_SECONDS
		_id = -1
