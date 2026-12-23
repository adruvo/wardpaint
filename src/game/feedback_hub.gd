class_name FeedbackHub
extends Node
## Turns what the rules report into what the player sees and hears: footsteps and
## landings, the ward renderer and the wards' sounds, creature sounds, glints and deaths,
## pickups, doors, secrets, the HUD's damage arcs, the hit pause. Weapons and things in
## flight are CombatFeedback's. No rules of its own.

const STEP_DISTANCE: float = 2.1
## Seconds between a creature's idle sounds, and the states it makes them in.
const IDLE_MIN: float = 4.0
const IDLE_MAX: float = 9.0
const IDLE_STATES: Array[StringName] = [
	&"idle", &"alert", &"approach", &"circle", &"hover", &"keep_distance"
]

var loop: GameLoop
var flow: LevelFlow
var cues: AudioCues
var effects: ImpactEffects
var rig: CameraRig
var view_model: ViewModelRig
var wards: WardRenderer
var hud: Hud

var _walked: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _burn_loops: Dictionary[int, AudioStreamPlayer3D] = {}
var _last_hit_pause: int = -100000
var _next_idle: Dictionary[int, float] = {}


func bind(game_loop: GameLoop, level_flow: LevelFlow) -> void:
	loop = game_loop
	flow = level_flow
	loop.ward_happened.connect(_on_ward)
	loop.creature_happened.connect(_on_creature)
	loop.player_hurt.connect(_on_hurt)
	loop.player_died.connect(func() -> void: cues.own(&"player_death"))
	loop.point_blank_kill.connect(_on_point_blank_kill)
	flow.picked.connect(_on_picked)
	flow.refused.connect(func(def: PickupDef) -> void: hud.message(_refused_text(def)))
	flow.door_opened.connect(func(at: Vector3) -> void: cues.at(&"door_creak", at))
	flow.door_locked.connect(_on_locked)
	flow.secret_found.connect(_on_secret)
	flow.checkpoint_reached.connect(_on_checkpoint)
	flow.ward_placed.connect(_on_ward)
	flow.board_broken.connect(_on_board)
	flow.prompt.connect(hud.prompt)
	cues.caption.connect(hud.caption)


func _physics_process(_delta: float) -> void:
	if loop == null or loop.player == null:
		return
	_idle_voices(_delta)
	var motor: PlayerMotor = loop.player.motor
	if motor.jumped:
		cues.own(&"jump", -4.0)
	if motor.landed:
		var hard: bool = motor.landing_speed > 12.0
		cues.own(&"land_hard" if hard else &"land_soft", -3.0)
		rig.land(motor.landing_speed)
		view_model.land(motor.landing_speed)
	if motor.slide_started:
		cues.own(&"slide", -3.0)
	var here: Vector3 = loop.player.global_position
	if motor.grounded and not motor.sliding:
		_walked += Vector2(here.x - _last_position.x, here.z - _last_position.z).length()
		if _walked >= STEP_DISTANCE:
			_walked = 0.0
			cues.own(&"step_wood" if _on_wood() else &"step_snow", -8.0, 0.08)
	_last_position = here


## Now and then every living creature that has an idle sound makes it, while it is not
## attacking, so creatures are heard before they are seen (docs/gdd.md, "Audio").
func _idle_voices(dt: float) -> void:
	for body: CreatureBody in loop.bodies():
		var sound: StringName = body.state.def.idle_sound
		if sound == &"" or not body.state.is_alive():
			continue
		var left: float = _next_idle.get(body.creature_id, randf_range(0.5, IDLE_MAX)) - dt
		if left <= 0.0:
			left = randf_range(IDLE_MIN, IDLE_MAX)
			if IDLE_STATES.has(body.brain.state_name):
				cues.at(sound, body.global_position + Vector3.UP * body.state.def.core_height, -3.0)
		_next_idle[body.creature_id] = left


func _on_ward(event: WardEvent) -> void:
	wards.on_event(event)
	match event.kind:
		WardEvent.Kind.STARTED:
			cues.own(&"ward_brush")
			view_model.paint(event.ward.def.paint_seconds)
		WardEvent.Kind.LIVE:
			cues.at(&"ward_live", event.ward.position)
			var live_sound: StringName = event.ward.def.live_sound
			if live_sound != &"":
				_burn_loops[event.ward.id] = cues.at(live_sound, event.ward.position, -6.0, 0.0)
		WardEvent.Kind.WARNING:
			cues.at(&"ward_warm", event.ward.position, -4.0)
		WardEvent.Kind.IGNITED, WardEvent.Kind.BOUND, WardEvent.Kind.REPELLED:
			_ward_touch(event)
		WardEvent.Kind.ERASING:
			cues.at(&"ward_erase", event.ward.position)
		WardEvent.Kind.WASHED:
			cues.at(&"ward_wash", event.ward.position)
			_stop_loop(event.ward.id)
		WardEvent.Kind.SMEARED:
			cues.at(&"ward_smear", event.ward.position)
		WardEvent.Kind.GONE:
			cues.at(&"ward_fade", event.ward.position, -4.0)
			_stop_loop(event.ward.id)
		WardEvent.Kind.INVALID:
			cues.own(&"ward_invalid")
			hud.ward_refused(event.reason)


## A ward acting on a creature: its effect sound where the creature is, and for a knot the
## cold wisps, for a star the ring of light that pushes.
func _ward_touch(event: WardEvent) -> void:
	var body: CreatureBody = loop.body_of(event.creature_id)
	var at: Vector3 = body.global_position if body != null else event.ward.position
	cues.at(event.ward.def.effect_sound, at)
	match event.kind:
		WardEvent.Kind.BOUND:
			effects.play(ParticleKit.Kind.BIND_WISPS, at + Vector3.UP * 0.4, Vector3.UP)
		WardEvent.Kind.REPELLED:
			effects.play(ParticleKit.Kind.STAR_PUSH, at + Vector3.UP * 0.5, event.ward.across())
			if body != null:
				body.view.hurt_flash()


func _stop_loop(ward_id: int) -> void:
	var sound: AudioStreamPlayer3D = _burn_loops.get(ward_id, null)
	if sound != null:
		sound.stop()
	_burn_loops.erase(ward_id)


func _on_creature(event: CreatureEvent) -> void:
	var body: CreatureBody = loop.body_of(event.creature_id)
	if body == null:
		return
	var prefix: StringName = body.state.def.sound_prefix
	var at: Vector3 = body.global_position + Vector3.UP
	match event.kind:
		CreatureEvent.Kind.ALERTED:
			cues.at(StringName("%s_alert" % prefix), at)
		CreatureEvent.Kind.HOWL:
			cues.at(StringName("%s_howl" % prefix), at, 2.0, 0.02)
		CreatureEvent.Kind.WINDUP:
			cues.at(StringName("%s_windup" % prefix), at, 2.0)
			body.view.set_warm_eyes(true)
		CreatureEvent.Kind.ATTACK:
			cues.at(StringName("%s_attack" % prefix), at)
			body.view.set_warm_eyes(false)
		CreatureEvent.Kind.HURT, CreatureEvent.Kind.STAGGERED:
			cues.at(StringName("%s_hit" % prefix), at, 0.0, 0.08)
			body.view.hurt_flash()
		CreatureEvent.Kind.DIED:
			cues.at(StringName("%s_death" % prefix), at)
			body.view.start_death()
			var core: Vector3 = body.state.core()
			var spray: Vector3 = ImpactEffects.toward_eye(core, rig.camera.global_position)
			for kind: ParticleKit.Kind in ImpactEffects.death_kinds(body.state.def.matter):
				effects.play(kind, core, spray)
			hud.kill_marker()
		CreatureEvent.Kind.LEAPT:
			cues.at(StringName("%s_leap" % prefix), at)
		CreatureEvent.Kind.PINNED:
			cues.at(StringName("%s_hit" % prefix), at, 2.0)


func _on_hurt(amount: float, from: Vector3) -> void:
	cues.own(&"player_hurt", -2.0, 0.06)
	hud.damage_from(from, amount)


func _on_point_blank_kill() -> void:
	if not Settings.data.hit_pause or Juice.reduced_motion:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_hit_pause < 1000:
		return
	_last_hit_pause = now
	HitStop.trigger(get_tree(), 0.04, 0.05)


func _on_picked(def: PickupDef, where: Vector3) -> void:
	cues.own(def.sound if def.sound != &"" else &"pickup_health")
	hud.picked(def)
	effects.play(ParticleKit.Kind.EMBERS, where + Vector3.UP * 0.5, Vector3.UP)


func _on_locked(at: Vector3) -> void:
	cues.at(&"door_locked", at)
	hud.message(tr("HUD_LOCKED"))


func _on_secret(_secret: StringName, where: Vector3) -> void:
	cues.own(&"secret_found")
	hud.message(tr("HUD_SECRET") % [flow.session.run.secrets.size(), 3])
	effects.play(ParticleKit.Kind.EMBERS, where + Vector3.UP, Vector3.UP)


func _on_checkpoint(_checkpoint: StringName) -> void:
	cues.own(&"checkpoint")
	hud.message(tr("HUD_CHECKPOINT"))


func _on_board(where: Vector3) -> void:
	cues.at(&"axe_hit_wood", where)
	effects.play(ParticleKit.Kind.SPLINTERS, where, -loop.aim_basis().z * -1.0)


func _refused_text(def: PickupDef) -> String:
	return tr("HUD_FULL") % tr(def.name_key)


func _on_wood() -> bool:
	if loop.query == null:
		return false
	var feet: Vector3 = loop.player.global_position + Vector3.UP * 0.2
	var hit: HitInfo = loop.query.ray(feet, feet - Vector3.UP * 0.6, WorldQuery.WORLD_MASK)
	return hit != null and hit.matter == Matter.Kind.WOOD
