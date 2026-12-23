class_name FeedbackHub
extends Node
## Turns what the rules report into what the player sees and hears: sounds, impact bursts,
## the view model, camera kick and landing dip, the ward renderer, creature glints and
## deaths, the HUD's hit markers and damage arcs, the hit pause. No rules of its own.

const STEP_DISTANCE: float = 2.1
const IMPACT_SOUNDS_PER_SHOT: int = 3
const MATTER_SOUND: Dictionary[Matter.Kind, StringName] = {
	Matter.Kind.STRAW: &"straw",
	Matter.Kind.FUR: &"fur",
	Matter.Kind.WOOD: &"wood",
	Matter.Kind.STONE: &"wood",
	Matter.Kind.SNOW: &"snow",
	Matter.Kind.ICE: &"snow",
	Matter.Kind.NONE: &"snow",
}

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


func bind(game_loop: GameLoop, level_flow: LevelFlow) -> void:
	loop = game_loop
	flow = level_flow
	loop.weapon_fired.connect(_on_weapon)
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


func _on_weapon(event: WeaponEvent, impacts: Array[HitInfo]) -> void:
	view_model.on_weapon(event)
	var def: WeaponDef = event.weapon
	match event.kind:
		WeaponEvent.Kind.SHOT:
			cues.own(def.fire_sound)
			cues.own(
				StringName("%s_%s" % [def.tail_sound, "house" if _indoors() else "yard"]), -2.0
			)
			if def.reload_sound != &"":
				_play_later(def.reload_sound, def.refire_seconds * 0.35)
			rig.kick(def.recoil_pitch_degrees, def.recoil_recover_seconds)
			effects.play(
				ParticleKit.Kind.MUZZLE_SMOKE,
				view_model.muzzle.global_position,
				-loop.aim_basis().z
			)
			_impacts(impacts, &"impact")
		WeaponEvent.Kind.SWING:
			cues.own(def.fire_sound, -2.0, 0.08)
		WeaponEvent.Kind.MELEE_HIT:
			_impacts(impacts, &"axe_hit")
		WeaponEvent.Kind.EMPTY:
			cues.own(&"shotgun_empty")
		WeaponEvent.Kind.LOWERED:
			cues.own(&"weapon_raise", -6.0)


## Bursts at every impact; a few sounds per shot so ten pellets do not stack ten sounds.
func _impacts(impacts: Array[HitInfo], prefix: StringName) -> void:
	var sounded: int = 0
	var marked: bool = false
	for hit: HitInfo in impacts:
		effects.play(ImpactEffects.kind_for(hit.matter), hit.point, hit.normal)
		if sounded < IMPACT_SOUNDS_PER_SHOT:
			var matter: StringName = MATTER_SOUND.get(hit.matter, &"snow")
			var sound: StringName = StringName("%s_%s" % [prefix, matter])
			cues.at(sound, hit.point, -2.0 if prefix == &"impact" else 0.0)
			sounded += 1
		if hit.creature_id >= 0:
			var body: CreatureBody = loop.body_of(hit.creature_id)
			if body != null:
				body.view.hit_flash(0.8, hit.point)
			if not marked:
				hud.hit_marker(hit.weak_point)
				marked = true


func _on_ward(event: WardEvent) -> void:
	wards.on_event(event)
	match event.kind:
		WardEvent.Kind.STARTED:
			cues.own(&"ward_brush")
			view_model.paint(event.ward.def.paint_seconds)
		WardEvent.Kind.LIVE:
			cues.at(&"ward_live", event.ward.position)
			if event.ward.def.effect == WardDef.Effect.BURN:
				_burn_loops[event.ward.id] = cues.at(&"ward_burn", event.ward.position, -6.0, 0.0)
		WardEvent.Kind.WARNING:
			cues.at(&"ward_warm", event.ward.position, -4.0)
		WardEvent.Kind.IGNITED:
			var body: CreatureBody = loop.body_of(event.creature_id)
			cues.at(
				&"creature_ignite", body.global_position if body != null else event.ward.position
			)
		WardEvent.Kind.GONE:
			cues.at(&"ward_fade", event.ward.position, -4.0)
			var burn: AudioStreamPlayer3D = _burn_loops.get(event.ward.id, null)
			if burn != null:
				burn.stop()
			_burn_loops.erase(event.ward.id)
		WardEvent.Kind.INVALID:
			cues.own(&"ward_invalid")
			hud.ward_refused(event.reason)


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
			cues.at(&"wolf_howl", at, 2.0, 0.02)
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
			if body.state.def.matter == Matter.Kind.STRAW:
				effects.play(ParticleKit.Kind.STRAW_DEATH, core, spray)
				effects.play(ParticleKit.Kind.STRAW_SMOKE, core, spray)
				effects.play(ParticleKit.Kind.EMBERS, core, spray)
			else:
				effects.play(ParticleKit.Kind.FUR_DEATH, core, spray)
				effects.play(ParticleKit.Kind.FUR_TUFT, core, spray)
			hud.kill_marker()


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


func _play_later(sound: StringName, seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	cues.own(sound, -3.0)


## A roof within 5 m above the player: the shot's tail is the short room echo.
func _indoors() -> bool:
	var eye: Vector3 = loop.player.eye()
	return loop.query != null and not loop.query.line_of_sight(eye, eye + Vector3.UP * 5.0)


func _on_wood() -> bool:
	if loop.query == null:
		return false
	var feet: Vector3 = loop.player.global_position + Vector3.UP * 0.2
	var hit: HitInfo = loop.query.ray(feet, feet - Vector3.UP * 0.6, GodotWorldQuery.WORLD_MASK)
	return hit != null and hit.matter == Matter.Kind.WOOD
