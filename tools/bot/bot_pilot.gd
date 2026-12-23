class_name BotPilot
extends Node
## Plays a running level with real input actions (docs/testing.md, "Bot playthroughs"):
## follows the level's authored route over the navigation mesh, aims at visible creatures
## with a human-like reaction (180 ms) and turn speed, fights with the weapon that fits
## (BotArms), keeps off walls, presses use, jump and the ward (of a chosen shape) where the
## route says. Never teleports.

signal finished(report: BotReport)

const REACTION: float = 0.18
const TURN_DEGREES_PER_SECOND: float = 540.0
const SIGHT: float = 30.0
const ARRIVE: float = 0.7
const STUCK_SECONDS: float = 0.8
const GIVE_UP_SECONDS: float = 1200.0
## After this long at a wait (or at the end of the route) with nothing in sight, the bot
## goes looking for the creatures still in the fight, as a player would.
const HUNT_AFTER: float = 6.0
## After this long fighting from range the bot walks in, as a player does with a circling pack.
const CLOSE_IN_AFTER: float = 6.0
const STICK_ACTIONS: Array[StringName] = [
	&"move_up",
	&"move_down",
	&"move_left",
	&"move_right",
	&"look_up",
	&"look_down",
	&"look_left",
	&"look_right",
]

var runner: LevelRunner
var report: BotReport = BotReport.new()
## The e2e run sets this to an encounter id: while it runs the bot stands still, once, so
## the level kills it and the restart from the checkpoint is measured for real.
var passive_at: String = ""

var _route: Array[Dictionary] = []
var _step: int = 0
var _path: PackedVector3Array = PackedVector3Array()
var _path_index: int = 0
var _seen: float = 0.0
var _target: CreatureState
var _stuck: float = 0.0
## Times the bot got stuck since the current route step began.
var _stuck_times: int = 0
var _waited: float = 0.0
var _last_health: float = 0.0
var _done: bool = false
var _was_dead: bool = false
## The weapon the route asks for (proving yard), empty when the bot chooses alone.
var _prefer: StringName = &""


func start(level_runner: LevelRunner) -> void:
	runner = level_runner
	process_physics_priority = -20
	_mute_sticks()
	_route = runner.data.items("bot_route")
	_last_health = runner.session.player.health
	_resume()
	runner.loop.player_died.connect(func() -> void: report.deaths += 1)
	runner.loop.weapon_fired.connect(
		func(event: WeaponEvent, _impacts: Array[HitInfo]) -> void:
			var fired: bool = (
				event.kind == WeaponEvent.Kind.SHOT or event.kind == WeaponEvent.Kind.SWING
			)
			if fired and not report.weapons_used.has(event.weapon.id):
				report.weapons_used.append(event.weapon.id)
	)


## Lets go of every control and stops playing (a script takes over the player).
func stop() -> void:
	_done = true
	BotKeys.release_all()


func _physics_process(dt: float) -> void:
	if runner == null or _done:
		return
	report.seconds += dt
	_track(dt)
	if runner.state == LevelRunner.State.FINISHED:
		_finish(true)
		return
	if report.seconds > GIVE_UP_SECONDS:
		report.failure = (
			"time out at route step %d, standing at %s, path %s, stuck %d times; still fighting: %s"
			% [_step, runner.player.global_position.round(), _path, _stuck_times, _left()]
		)
		_finish(false)
		return
	var feet: Vector3 = runner.player.global_position
	if feet.y < _ground(feet).y - 1.0:
		report.failure = "under the ground at %s, route step %d" % [feet, _step]
		_finish(false)
		return
	if runner.state != LevelRunner.State.PLAYING:
		_was_dead = _was_dead or runner.state == LevelRunner.State.DEAD
		BotKeys.release_all()
		return
	if _was_dead:
		_was_dead = false
		passive_at = ""
		_resume()
	if _is_passive():
		BotKeys.release_all()
		return
	_target = _pick_target()
	if _target != null:
		_seen += dt
		_fight(dt)
		return
	_seen = 0.0
	if _step >= _route.size():
		_waited += dt
		if _waited < HUNT_AFTER or not _hunt(dt):
			BotKeys.release_all()
		return
	_follow(dt, _route[_step])


## The bot owns movement and look: stick axes of a connected pad (a drifting stick on the
## machine that runs the autoplay) are taken out of the move and look actions.
static func _mute_sticks() -> void:
	for action: StringName in STICK_ACTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)


## Continues the route at the step marked with the run's checkpoint ("resume"), or at the
## start when the run has none.
func _resume() -> void:
	var checkpoint: String = String(runner.session.run.checkpoint)
	_step = 0
	for index: int in _route.size():
		if checkpoint != "" and LevelData.text(_route[index], "resume") == checkpoint:
			_step = index
	_waited = 0.0
	_path = PackedVector3Array()
	_path_index = 0


func _is_passive() -> bool:
	return not passive_at.is_empty() and runner.session.director.is_running(StringName(passive_at))


func _follow(dt: float, step: Dictionary) -> void:
	BotKeys.release_fire()
	if step.has("wait"):
		var encounter: StringName = StringName(LevelData.text(step, "wait"))
		_waited += dt
		if runner.session.director.is_finished(encounter) or _waited > 60.0:
			_next()
		elif _waited > HUNT_AFTER and not _hunt(dt, encounter):
			BotKeys.release_all()
		return
	var goal: Vector3 = _ground(LevelData.vec3(step, "to"))
	var me: Vector3 = runner.player.global_position
	if _flat(goal - me).length() < ARRIVE:
		BotKeys.release_all()
		_arrive(step, dt)
		return
	if step.has("jump_at") and _flat(LevelData.vec3(step, "jump_at") - me).length() < 1.3:
		BotKeys.tap(&"jump")
	if _path.is_empty():
		# A straight step that keeps sticking (a fight pushed the bot off its line) is walked
		# along the navigation mesh instead.
		var straight: bool = LevelData.flag(step, "straight", false) and _stuck_times < 3
		_plan(goal, straight)
	var point: Vector3 = _path[mini(_path_index, _path.size() - 1)]
	if _flat(point - me).length() < 0.45 and _path_index < _path.size() - 1:
		_path_index += 1
		point = _path[_path_index]
	_look_toward(Vector3(point.x, runner.player.eye().y, point.z), dt)
	var way: Vector3 = _flat(point - me).normalized()
	# Keep off walls, unless the bot is already stuck: in a tight gap the feelers on both
	# sides would hold it in place.
	_drive(way if _stuck_times > 0 else BotArms.clearance(runner.loop.query, me, way))
	_unstick(dt)


## At a waypoint: turns to its look or ward point at the bot's turn speed, then presses
## use or the ward, then moves on.
func _arrive(step: Dictionary, dt: float) -> void:
	var look_key: String = "ward_at" if step.has("ward_at") else "look"
	if step.has(look_key) and _look_toward(LevelData.vec3(step, look_key), dt) > deg_to_rad(2.0):
		return
	if LevelData.flag(step, "use", false):
		BotKeys.tap(&"use")
	if step.has("ward_slot") and not _ward_selected(int(LevelData.num(step, "ward_slot", 1.0))):
		return
	if step.has("ward_at"):
		BotKeys.tap(&"ward")
		report.wards += 1
	_next()


## True when the ward of the slot is selected; otherwise asks for it (Shift+number) and
## the paint waits a tick.
func _ward_selected(slot: int) -> bool:
	var field: WardField = runner.session.wards
	var def: WardDef = field.defs.get(field.selected, null)
	if def != null and def.slot == slot:
		return true
	BotKeys.tap(StringName("ward_%d" % slot))
	return false


## Moves on to the next route step; its weapon wish counts at once, also in a fight that
## started before the bot walked there.
func _next() -> void:
	_step += 1
	if _step < _route.size() and _route[_step].has("weapon"):
		_prefer = StringName(LevelData.text(_route[_step], "weapon"))
	_waited = 0.0
	_stuck_times = 0
	_path = PackedVector3Array()
	_path_index = 0
	report.steps = _step


func _plan(goal: Vector3, straight: bool) -> void:
	var from: Vector3 = runner.player.global_position
	if not straight:
		var map: RID = runner.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, from, goal, true)
	var reaches: bool = (
		not _path.is_empty() and _flat(_path[_path.size() - 1] - goal).length() < 1.0
	)
	if straight or not reaches:
		_path = PackedVector3Array([goal])
	_path_index = 0


## Jumps when the bot pushes but does not move (a fence, a step it did not plan for).
func _unstick(dt: float) -> void:
	var speed: float = _flat(runner.player.velocity).length()
	_stuck = _stuck + dt if speed < 0.6 else 0.0
	if _stuck > STUCK_SECONDS:
		BotKeys.tap(&"jump")
		_stuck = 0.0
		_stuck_times += 1
		_path = PackedVector3Array()


func _fight(dt: float) -> void:
	var core: Vector3 = BotArms.target_point(_target, runner.player.eye())
	var me: Vector3 = runner.player.global_position
	var distance: float = _flat(core - me).length()
	var crowd: int = BotArms.crowd_at(runner.session.roster, _target.position, 3.0)
	var weapons: WeaponState = runner.session.weapons
	var prefer: WeaponDef = weapons.defs.get(_prefer, null)
	var weapon: StringName = BotArms.best_weapon(runner.session.player, distance, crowd, prefer)
	if weapon != weapons.current and weapons.is_ready():
		BotKeys.tap(StringName("weapon_%d" % weapons.defs[weapon].slot))
	var aim: Vector3 = BotArms.aim_point(weapons.defs[weapon], core, runner.player.eye())
	var error: float = _look_toward(aim, dt)
	var reach: float = clampf(weapons.defs[weapon].falloff_start, 12.0, 30.0)
	var away: Vector3 = _flat(me - core).normalized()
	var side: Vector3 = away.cross(Vector3.UP)
	if weapon == &"axe":
		_drive(_toward(core) if distance > 1.6 else side)
	elif distance < 5.0:
		# Back off, unless a wall or a doorway is right behind (it would back into a house).
		var waist: Vector3 = me + Vector3.UP
		var behind: HitInfo = runner.loop.query.ray(
			waist, waist + away * 2.5, WorldQuery.WORLD_MASK
		)
		_drive((away + side * 0.4).normalized() if behind == null else side)
	elif distance > reach or (_seen > CLOSE_IN_AFTER and reach < 20.0):
		# Out of the weapon's reach, or a long fight at range with a short weapon (wolves
		# circle out of shotgun reach): close in. A long gun holds its ground.
		_drive(_toward(core))
	elif reach > 12.0:
		# A long gun steps from side to side around where it stands instead of circling.
		_drive(side * signf(sin(report.seconds * 2.5)))
	else:
		_drive(side)
	_unstick(dt)
	var ready: bool = _seen >= REACTION and error < deg_to_rad(4.0)
	var in_reach: bool = weapon != &"axe" or distance < 2.4
	if ready and in_reach:
		Input.action_press(&"fire")
		BotKeys.tap(&"fire")
	else:
		BotKeys.release_fire()


func _pick_target() -> CreatureState:
	var best: CreatureState = null
	var best_distance: float = SIGHT
	var eye: Vector3 = runner.player.eye()
	for creature: CreatureState in runner.session.roster.creatures:
		if not creature.targetable():
			continue
		var distance: float = eye.distance_to(creature.core())
		if distance < best_distance and runner.loop.query.line_of_sight(eye, creature.core()):
			best = creature
			best_distance = distance
	return best


## Turns toward a point at the bot's turn speed; returns the angle still left.
func _look_toward(point: Vector3, dt: float) -> float:
	var wanted: Vector2 = _angles_to(point)
	var sampler: InputSampler = runner.sampler
	var step: float = deg_to_rad(TURN_DEGREES_PER_SECOND) * dt
	var yaw_left: float = wrapf(wanted.x - sampler.yaw, -PI, PI)
	var pitch_left: float = wanted.y - sampler.pitch
	var new_yaw: float = sampler.yaw + clampf(yaw_left, -step, step)
	sampler.set_look(new_yaw, sampler.pitch + clampf(pitch_left, -step, step))
	return Vector2(wrapf(wanted.x - sampler.yaw, -PI, PI), wanted.y - sampler.pitch).length()


func _angles_to(point: Vector3) -> Vector2:
	var direction: Vector3 = (point - runner.player.eye()).normalized()
	return Vector2(atan2(-direction.x, -direction.z), asin(clampf(direction.y, -1.0, 1.0)))


func _track(dt: float) -> void:
	var player: PlayerState = runner.session.player
	if player.health < _last_health:
		report.add_damage(_arena(), _last_health - player.health)
	_last_health = player.health
	report.sample(dt, player.ammo_of(&"shells"), player.limewash)


func _arena() -> String:
	for encounter: StringName in runner.session.director.spawned:
		if runner.session.director.is_running(encounter):
			return String(encounter)
	return "route"


func _finish(success: bool) -> void:
	_done = true
	BotKeys.release_all()
	report.finished = success
	var run: RunState = runner.session.run
	report.secrets_missed = LevelRunner.SECRET_TOTAL - run.secrets.size()
	report.kills = run.kills
	report.creatures_met = run.creatures_met
	finished.emit(report)


## Walks toward the nearest creature still in the fight (of the encounter the bot waits
## for, when one of its creatures is left: a straggler of an old fight stuck behind a fence
## would otherwise pull the bot away from the fight that holds the exit); false when there
## is none.
func _hunt(dt: float, encounter: StringName = &"") -> bool:
	var me: Vector3 = runner.player.global_position
	var nearest: CreatureState = null
	var prefix: String = String(encounter) + "/"
	var fighting: Array[CreatureState] = runner.session.roster.creatures.filter(
		func(creature: CreatureState) -> bool: return creature.is_alive() and not creature.fled
	)
	var own: Array[CreatureState] = fighting.filter(
		func(creature: CreatureState) -> bool: return String(creature.spawn_id).begins_with(prefix)
	)
	for creature: CreatureState in own if not own.is_empty() else fighting:
		if nearest == null or me.distance_to(creature.position) < me.distance_to(nearest.position):
			nearest = creature
	if nearest == null:
		return false
	var direction: Vector3 = _toward(nearest.position)
	_look_toward(runner.player.eye() + direction, dt)
	_drive(direction)
	_unstick(dt)
	return true


## The flat direction of the first corner of the navigation path to a point, so the bot
## walks around fences and houses instead of into them (to the nearest reachable place when
## the point is off the mesh). A path that starts away from the bot (it stands off the mesh,
## the nearest mesh is behind a wall) is no help: then it heads straight there.
func _toward(point: Vector3) -> Vector3:
	var me: Vector3 = runner.player.global_position
	var map: RID = runner.get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, me, point, true)
	var corner: Vector3 = point
	if not path.is_empty() and _flat(path[0] - me).length() < 1.0:
		for step: Vector3 in path:
			if _flat(step - me).length() > 0.6:
				corner = step
				break
	return _flat(corner - me).normalized()


## The creatures still in the fight, so a failed run says who is stuck where, what its
## brain is doing and whether the bot could see it.
func _left() -> String:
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


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, runner.world.terrain.height_at(at.x, at.z), at.z)


func _drive(direction: Vector3) -> void:
	BotKeys.drive(runner.sampler.yaw, direction)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
