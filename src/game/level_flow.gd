class_name LevelFlow
extends Node
## The level's own rules around the fights: pickups, doors and keys, trigger zones
## (encounters, the keeper's ward, prompts, checkpoints, secrets, the exit), boards the axe
## breaks. Talks to the session and tells the view what happened through signals.

signal picked(def: PickupDef, where: Vector3)
signal refused(def: PickupDef)
signal prompt(text_key: String, action: StringName)
signal door_opened(where: Vector3)
signal door_locked(where: Vector3)
signal secret_found(secret: StringName, where: Vector3)
signal checkpoint_reached(checkpoint: StringName)
signal exit_reached
signal ward_placed(event: WardEvent)
signal board_broken(where: Vector3)

const USE_REACH: float = 2.4

var world: LevelWorld
var session: Session
var encounters: Dictionary[StringName, EncounterDef] = {}
var time_trial: bool = false

var _waiting: Array[PickupNode] = []


func setup(level_world: LevelWorld, level_session: Session) -> void:
	world = level_world
	session = level_session
	encounters = world.data.encounters()
	for node: PickupNode in world.pickups.values():
		node.touched.connect(_on_pickup)
	for zone: TriggerZone in world.zones:
		zone.allow = _zone_allowed
		zone.entered.connect(_on_zone)
	for board: Smashable in world.smashables.values():
		board.smashed.connect(
			func(node: Smashable) -> void: board_broken.emit(node.global_position)
		)


func _physics_process(_delta: float) -> void:
	for node: PickupNode in _waiting.duplicate():
		if not node.visible or not node.overlapping_player():
			_waiting.erase(node)
		elif session.take_pickup(node.pickup_id):
			_waiting.erase(node)
			_taken(node)


## The "use" action: opens the nearest door in reach when the player may.
func use(from: Vector3) -> void:
	var best: DoorNode = null
	var best_distance: float = USE_REACH
	for door: DoorNode in world.doors.values():
		var middle: Vector3 = door.global_transform * Vector3(door.width * 0.5, 1.0, 0.0)
		var distance: float = middle.distance_to(from)
		if not door.is_open and distance < best_distance:
			best = door
			best_distance = distance
	if best == null:
		return
	if best.can_open(session.player.keys):
		best.open()
		session.run.remember(session.run.opened_doors, best.door_id)
		door_opened.emit(best.global_position)
	else:
		door_locked.emit(best.global_position)


## Puts the level back to the state of the run: taken pickups gone, doors as opened,
## zones armed again unless what they do is already done.
func restore() -> void:
	_waiting.clear()
	for node: PickupNode in world.pickups.values():
		node.visible = not session.run.taken_items.has(node.item_id)
		node.set_deferred(&"monitoring", false)
	_arm_pickups()
	for door: DoorNode in world.doors.values():
		if session.run.opened_doors.has(door.door_id):
			door.open(true)
	for zone: TriggerZone in world.zones:
		zone.used = _zone_done(zone)
	for item: StringName in session.run.taken_items:
		var node: PickupNode = world.pickups.get(item, null)
		if node == null:
			continue
		var entry: Dictionary = node.get_meta(&"entry", {})
		_start(StringName(LevelData.text(entry, "start")))


## Turns pickups back on two physics ticks later, once the physics server has the player
## at the spawn: a pickup must not see the body where it stood before the restart.
func _arm_pickups() -> void:
	for tick: int in 2:
		await get_tree().physics_frame
	for node: PickupNode in world.pickups.values():
		node.monitoring = node.visible


## Time trial rules (gdd "Time trial"): the level's own weapons and wards from the start,
## full limewash. Their pickups count as taken.
func arm_time_trial() -> void:
	for node: PickupNode in world.pickups.values():
		var kind: PickupDef.Kind = node.def.kind
		if kind == PickupDef.Kind.WEAPON or kind == PickupDef.Kind.WARD:
			session.take_pickup(node.pickup_id)
			session.run.remember(session.run.taken_items, node.item_id)
	session.player.limewash = PlayerState.MAX_LIMEWASH
	session.arm_best()


## Back to the very start without reloading (time trial restart).
func reset_all() -> void:
	for door: DoorNode in world.doors.values():
		door.close_instant()
	for board: Smashable in world.smashables.values():
		board.restore()
	restore()


func _zone_done(zone: TriggerZone) -> bool:
	var actions: Dictionary = zone.actions
	if actions.has("exit"):
		return false
	var encounter: StringName = StringName(LevelData.text(actions, "start"))
	if encounter != &"":
		return session.director.is_finished(encounter)
	if actions.has("secret"):
		return session.run.secrets.has(StringName(LevelData.text(actions, "secret")))
	if actions.has("checkpoint"):
		return session.run.checkpoint == StringName(LevelData.text(actions, "checkpoint"))
	return zone.used


func _on_pickup(node: PickupNode) -> void:
	if not node.visible:
		return
	if session.take_pickup(node.pickup_id):
		_taken(node)
	else:
		refused.emit(node.def)
		if not _waiting.has(node):
			_waiting.append(node)


func _taken(node: PickupNode) -> void:
	node.visible = false
	node.set_deferred(&"monitoring", false)
	session.run.remember(session.run.taken_items, node.item_id)
	picked.emit(node.def, node.global_position)
	var entry: Dictionary = node.get_meta(&"entry", {})
	_actions(entry)


func _zone_allowed(zone: TriggerZone) -> bool:
	var actions: Dictionary = zone.actions
	var ward: String = LevelData.text(actions, "requires_ward")
	if ward != "" and not session.player.wards.has(StringName(ward)):
		return false
	var weapon: String = LevelData.text(actions, "requires_weapon")
	if weapon != "" and not session.player.weapons.has(StringName(weapon)):
		return false
	var item: String = LevelData.text(actions, "requires_item")
	if item != "" and not session.player.keys.has(StringName(item)):
		return false
	var encounter: String = LevelData.text(actions, "requires_encounter")
	var needed: bool = encounter != "" and not time_trial
	if needed and not session.director.is_finished(StringName(encounter)):
		return false
	return true


func _on_zone(zone: TriggerZone) -> void:
	var actions: Dictionary = zone.actions
	_actions(actions)
	if actions.has("keeper_ward"):
		_keeper_ward(LevelData.vec3(actions, "keeper_ward"))
	if actions.has("checkpoint") and not time_trial:
		var checkpoint: StringName = StringName(LevelData.text(actions, "checkpoint"))
		session.run.checkpoint = checkpoint
		checkpoint_reached.emit(checkpoint)
	if actions.has("secret"):
		var secret: StringName = StringName(LevelData.text(actions, "secret"))
		if session.run.add_secret(secret):
			secret_found.emit(secret, zone.global_position)
	if actions.has("exit"):
		exit_reached.emit()


## Prompt and encounter start shared by zones and pickups.
func _actions(entry: Dictionary) -> void:
	var text_key: String = LevelData.text(entry, "prompt")
	if text_key != "":
		prompt.emit(text_key, StringName(LevelData.text(entry, "action")))
	_start(StringName(LevelData.text(entry, "start")))


func _start(encounter: StringName) -> void:
	if encounter == &"":
		return
	if not encounters.has(encounter):
		push_error("Level %s has no encounter %s" % [world.data.id, encounter])
		return
	session.director.start(encounters[encounter])


func _keeper_ward(at: Vector3) -> void:
	var def: WardDef = session.wards.defs.get(&"sun", null)
	if def == null:
		push_error("The keeper's ward needs the sun ward in content")
		return
	var ground: Vector3 = Vector3(at.x, world.terrain.height_at(at.x, at.z) + 0.13, at.z)
	ward_placed.emit(session.wards.place(def, ground, Vector3.UP))
