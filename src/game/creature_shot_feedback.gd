class_name CreatureShotFeedback
extends Node
## What the creatures' own shots look and sound like where they land: a spark bursts into
## cold motes, a curse bolt into a violet fizz (its slowing patch is drawn by
## SlowPatchView). The vodník's water jet is CombatFeedback's, as the player's throws are.
## No rules of its own.

const BURSTS: Dictionary[StringName, ParticleKit.Kind] = {
	&"spark": ParticleKit.Kind.SPARK_BURST,
	&"curse_bolt": ParticleKit.Kind.CURSE_BURST,
}

var cues: AudioCues
var effects: ImpactEffects


## True for the creature shots drawn here (sparks and curse bolts).
static func handles(shot: Projectile) -> bool:
	return shot.thrower == Projectile.Thrower.CREATURE and BURSTS.has(shot.def.look)


func on_event(event: ProjectileEvent) -> void:
	var def: ProjectileDef = event.projectile.def
	match event.kind:
		ProjectileEvent.Kind.HIT_WORLD, ProjectileEvent.Kind.HIT_PLAYER:
			_burst(def, event.point, event.normal)
		ProjectileEvent.Kind.EXPIRED, ProjectileEvent.Kind.BURST:
			_burst(def, event.point, Vector3.UP)


func _burst(def: ProjectileDef, point: Vector3, normal: Vector3) -> void:
	if def.burst_sound != &"":
		cues.at(def.burst_sound, point)
	effects.play(BURSTS[def.look], point, normal)
