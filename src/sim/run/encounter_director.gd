class_name EncounterDirector
extends RefCounted
## Runs the encounters of a level: waves, spawn delays, the difficulty mask of each spawn,
## the rule that nothing appears in the player's view within 8 m, completion, and the
## combat intensity (0 to 1) that the music layers follow.

const NO_SPAWN_IN_VIEW: float = 8.0
const INTENSITY_RISE: float = 1.5
const INTENSITY_FALL: float = 0.25

## Encounter id to the creature ids it spawned.
var spawned: Dictionary[StringName, Array] = {}
var finished: Array[StringName] = []
var intensity: float = 0.0
## Difficulty in force (DifficultyDef.Level): spawns marked for a harder one are skipped.
## Read when each spawn is due, so a change applies to everything not spawned yet.
var difficulty: int = 1

var _markers: Dictionary[StringName, Vector3] = {}
var _running: Array[RunningEncounter] = []


class RunningEncounter:
	var def: EncounterDef
	var wave: int = -1
	var wave_time: float = 0.0
	var pending: Array[SpawnDef] = []
	var wave_ids: Array[int] = []


func _init(markers: Dictionary[StringName, Vector3]) -> void:
	_markers = markers


func is_running(encounter_id: StringName) -> bool:
	for running: RunningEncounter in _running:
		if running.def.id == encounter_id:
			return true
	return false


func is_finished(encounter_id: StringName) -> bool:
	return finished.has(encounter_id)


func any_running() -> bool:
	return not _running.is_empty()


## Starts an encounter once; later calls are ignored.
func start(def: EncounterDef) -> bool:
	if is_running(def.id) or is_finished(def.id):
		return false
	var running: RunningEncounter = RunningEncounter.new()
	running.def = def
	_running.append(running)
	spawned[def.id] = []
	return true


## Marks an encounter done without fighting it (restored from a checkpoint).
func mark_finished(encounter_id: StringName) -> void:
	if not finished.has(encounter_id):
		finished.append(encounter_id)


func step(
	dt: float, roster: CreatureRoster, player_eye: Vector3, query: WorldQuery
) -> Array[CreatureState]:
	var made: Array[CreatureState] = []
	for running: RunningEncounter in _running.duplicate():
		_advance(running, dt, roster, player_eye, query, made)
	_update_intensity(dt, roster)
	return made


func _advance(
	running: RunningEncounter,
	dt: float,
	roster: CreatureRoster,
	player_eye: Vector3,
	query: WorldQuery,
	made: Array[CreatureState]
) -> void:
	running.wave_time += dt
	var left: int = _fighting(running.wave_ids, roster)
	var next: int = running.wave + 1
	if running.pending.is_empty() and next < running.def.waves.size():
		var wave: WaveDef = running.def.waves[next]
		var ready: bool = running.wave < 0 or left <= wave.after_left
		if ready:
			running.wave = next
			running.wave_time = -wave.delay
			running.pending = wave.spawns.duplicate()
			running.wave_ids = []
	for spawn: SpawnDef in running.pending.duplicate():
		if running.wave_time < spawn.delay:
			continue
		if spawn.from_level > difficulty:
			running.pending.erase(spawn)
			continue
		var index: int = running.def.waves[running.wave].spawns.find(spawn)
		var spawn_id: StringName = spawn_id_of(running.def.id, running.wave, index)
		if not _markers.has(spawn.marker):
			push_error("Encounter %s: no marker %s" % [running.def.id, spawn.marker])
			running.pending.erase(spawn)
			continue
		var where: Vector3 = _markers[spawn.marker]
		if not may_spawn_at(where, player_eye, query):
			continue
		var facing: Vector3 = player_eye - where
		var creature: CreatureState = roster.spawn(
			spawn.creature, where, facing, spawn_id, spawn.pack, spawn.alerted
		)
		running.pending.erase(spawn)
		if creature == null:
			continue
		running.wave_ids.append(creature.id)
		spawned[running.def.id].append(creature.id)
		made.append(creature)
	var last_wave: bool = running.wave >= running.def.waves.size() - 1
	if last_wave and running.pending.is_empty() and _fighting(running.wave_ids, roster) == 0:
		_running.erase(running)
		mark_finished(running.def.id)


## A spawn point the player sees from closer than 8 m waits until it is out of view.
static func may_spawn_at(where: Vector3, player_eye: Vector3, query: WorldQuery) -> bool:
	if where.distance_to(player_eye) > NO_SPAWN_IN_VIEW:
		return true
	return not query.line_of_sight(player_eye, where + Vector3.UP)


## Stable id of one spawn of an encounter, stored in checkpoints.
static func spawn_id_of(encounter_id: StringName, wave: int, index: int) -> StringName:
	return StringName("%s/%d/%d" % [encounter_id, wave, index])


static func _fighting(ids: Array[int], roster: CreatureRoster) -> int:
	var count: int = 0
	for creature_id: int in ids:
		var creature: CreatureState = roster.by_id(creature_id)
		if creature != null and creature.is_alive() and not creature.fled:
			count += 1
	return count


func _update_intensity(dt: float, roster: CreatureRoster) -> void:
	var hunting: int = 0
	for creature: CreatureState in roster.creatures:
		var brain: Brain = roster.brain_of(creature.id)
		if creature.is_alive() and not creature.fled and brain.perception.alerted:
			hunting += 1
	var target: float = clampf(float(hunting) / 4.0, 0.0, 1.0)
	var rate: float = INTENSITY_RISE if target > intensity else INTENSITY_FALL
	intensity = move_toward(intensity, target, rate * dt)
