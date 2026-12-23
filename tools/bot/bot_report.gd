class_name BotReport
extends RefCounted
## What a bot playthrough measured: finished or not, time, deaths, damage per arena, ammo
## and limewash over time (one sample every 5 s), secrets missed.

const SAMPLE_SECONDS: float = 5.0

var finished: bool = false
var failure: String = ""
var seconds: float = 0.0
var deaths: int = 0
var steps: int = 0
var wards: int = 0
var secrets_missed: int = 0
var kills: int = 0
var creatures_met: int = 0
var damage: Dictionary[String, float] = {}
## Every weapon that fired a shot or a swing, in the order first used.
var weapons_used: Array[StringName] = []
var ammo: PackedInt32Array = PackedInt32Array()
var limewash: PackedFloat32Array = PackedFloat32Array()

var _since_sample: float = SAMPLE_SECONDS


func add_damage(arena: String, amount: float) -> void:
	damage[arena] = damage.get(arena, 0.0) + amount


func sample(dt: float, shells: int, lime: float) -> void:
	_since_sample += dt
	if _since_sample < SAMPLE_SECONDS:
		return
	_since_sample = 0.0
	ammo.append(shells)
	limewash.append(lime)


func text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append(
		(
			"BOT %s in %.1f s, deaths %d, route steps %d, wards %d, secrets missed %d"
			% ["FINISHED" if finished else "FAILED", seconds, deaths, steps, wards, secrets_missed]
		)
	)
	lines.append("creatures killed %d of %d met" % [kills, creatures_met])
	if not failure.is_empty():
		lines.append("failure: %s" % failure)
	for arena: String in damage:
		lines.append("damage taken in %s: %.0f" % [arena, damage[arena]])
	lines.append("shells every 5 s: %s" % str(Array(ammo)))
	lines.append("weapons used: %s" % ", ".join(PackedStringArray(weapons_used)))
	lines.append("limewash every 5 s: %s" % str(Array(limewash)))
	return "\n".join(lines)


## The creatures still in the fight, so a failed run says who is stuck where, what its
## brain is doing and whether the bot could see it.
static func left_in_fight(runner: LevelRunner) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var eye: Vector3 = runner.player.eye()
	for creature: CreatureState in runner.session.roster.creatures:
		if creature.is_alive() and not creature.fled:
			var brain: Brain = runner.session.roster.brain_of(creature.id)
			var seen: bool = runner.loop.query.line_of_sight(eye, creature.core())
			parts.append(
				(
					"%s at %s (%s, %s, going to %s%s)"
					% [
						creature.def.id,
						creature.position.round(),
						brain.state_name if brain != null else &"none",
						"in sight" if seen else "hidden",
						brain.intent.target.round() if brain != null else Vector3.ZERO,
						" round a ward" if brain != null and brain.detour.active else ""
					]
				)
			)
	return ", ".join(parts)
