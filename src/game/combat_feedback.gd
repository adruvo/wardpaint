class_name CombatFeedback
extends Node
## What the player's weapons look and sound like when they fire: the shot and its echo,
## the loading sound in time with the view model, the nail crank's spinning, camera kick,
## muzzle smoke, the rifle's trail through the snow, things in flight, impact bursts, hit
## markers, the salt pot's burst, the splash of a creature's water jet. No rules of its own.

const IMPACT_SOUNDS_PER_SHOT: int = 3
const MATTER_SOUND: Dictionary[Matter.Kind, StringName] = {
	Matter.Kind.STRAW: &"straw",
	Matter.Kind.FUR: &"fur",
	Matter.Kind.WOOD: &"wood",
	Matter.Kind.STONE: &"wood",
	Matter.Kind.SNOW: &"snow",
	Matter.Kind.ICE: &"snow",
	Matter.Kind.NONE: &"snow",
	Matter.Kind.LIGHT: &"light",
	Matter.Kind.ASH: &"ash",
	Matter.Kind.HAIR: &"hair",
	Matter.Kind.WATER: &"water",
}

var loop: GameLoop
var cues: AudioCues
var effects: ImpactEffects
var rig: CameraRig
var view_model: ViewModelRig
var projectiles: ProjectileView
var trails: ShotTrail
var hud: Hud
## What the creatures' own shots look and sound like when they land.
var creature_shots: CreatureShotFeedback

var _spin: AudioStreamPlayer


func bind(game_loop: GameLoop) -> void:
	loop = game_loop
	loop.weapon_fired.connect(_on_weapon)
	loop.projectile_happened.connect(_on_projectile)


func _on_weapon(event: WeaponEvent, impacts: Array[HitInfo]) -> void:
	view_model.on_weapon(event)
	var def: WeaponDef = event.weapon
	match event.kind:
		WeaponEvent.Kind.SHOT:
			_shot(def, impacts)
		WeaponEvent.Kind.SWING:
			cues.own(def.fire_sound, -2.0, 0.08)
		WeaponEvent.Kind.MELEE_HIT:
			_impacts(impacts, &"axe_hit")
		WeaponEvent.Kind.EMPTY:
			cues.own(def.empty_sound)
		WeaponEvent.Kind.SPIN_START:
			_spin_loop(def.spin_sound, true)
		WeaponEvent.Kind.SPIN_STOP:
			_spin_loop(def.spin_sound, false)
		WeaponEvent.Kind.LOWERED:
			_spin_loop(&"", false)
			cues.own(&"weapon_raise", -6.0)


func _shot(def: WeaponDef, impacts: Array[HitInfo]) -> void:
	cues.own(def.fire_sound, 0.0, 0.06 if def.spin_up_seconds > 0.0 else 0.03)
	if def.tail_sound != &"":
		var room: String = "house" if _indoors() else "yard"
		cues.own(StringName("%s_%s" % [def.tail_sound, room]), -2.0)
	if def.reload_sound != &"":
		_play_later(def.reload_sound, def.reload_sound_delay)
	rig.kick(def.recoil_pitch_degrees, def.recoil_recover_seconds)
	var muzzle: Vector3 = view_model.muzzle_position()
	if def.muzzle_flash > 0.0:
		effects.play(ParticleKit.Kind.MUZZLE_SMOKE, muzzle, -loop.aim_basis().z)
	if def.trail:
		var end: Vector3 = muzzle - loop.aim_basis().z * def.max_range
		if not impacts.is_empty():
			end = impacts[impacts.size() - 1].point
		trails.show_trail(muzzle, end, rig.camera.global_position)
	_impacts(impacts, &"impact")


func _on_projectile(event: ProjectileEvent) -> void:
	var shot: Projectile = event.projectile
	if CreatureShotFeedback.handles(shot):
		creature_shots.on_event(event)
		return
	match event.kind:
		ProjectileEvent.Kind.LAUNCHED:
			var thrown_by_player: bool = shot.thrower == Projectile.Thrower.PLAYER
			var start: Vector3 = view_model.muzzle_position() if thrown_by_player else shot.position
			projectiles.launched(shot, start)
		ProjectileEvent.Kind.HIT_CREATURE, ProjectileEvent.Kind.HIT_WORLD:
			if shot.def.splashes():
				return
			var hit: HitInfo = HitInfo.new()
			hit.point = event.point
			hit.normal = event.normal
			hit.matter = event.matter
			hit.creature_id = event.creature_id
			_impacts([hit], &"impact")
		ProjectileEvent.Kind.BOUNCE:
			cues.at(shot.def.bounce_sound, event.point, -2.0)
			effects.play(ParticleKit.Kind.SNOW_PUFF, event.point, event.normal)
		ProjectileEvent.Kind.BURST:
			cues.at(shot.def.burst_sound, event.point)
			if shot.def.washes_wards:
				effects.play(ParticleKit.Kind.WATER_SPLASH, event.point, Vector3.UP)
				return
			effects.play(ParticleKit.Kind.SALT_BURST, event.point, Vector3.UP)
			effects.play(ParticleKit.Kind.SALT_CLOUD, event.point, Vector3.UP)
			if event.creature_id >= 0:
				hud.hit_marker(false)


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
				hud.hit_marker(hit.weak_point or hit.pot >= 0)
				marked = true


## The crank's rattle runs while it turns; an empty name only stops it.
func _spin_loop(sound: StringName, on: bool) -> void:
	if _spin != null:
		_spin.stop()
		_spin.queue_free()
		_spin = null
	if on and sound != &"":
		_spin = cues.ambience(sound, -4.0)


func _play_later(sound: StringName, seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	cues.own(sound, -3.0)


## A roof within 5 m above the player: the shot's tail is the short room echo.
func _indoors() -> bool:
	var eye: Vector3 = loop.player.eye()
	return loop.query != null and not loop.query.line_of_sight(eye, eye + Vector3.UP * 5.0)
