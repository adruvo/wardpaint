class_name CreatureCues
extends RefCounted
## The sounds and sights of what only some creatures do (FeedbackHub hands these events
## here): the mora squeezing out of her keyhole and pinning the player, the vodník's hook,
## his soul pots breaking and salt putting out his water. Also every creature's idle sound
## now and then, so a creature can be heard before it is seen.

## How far off an idle sound is still played, and how much its gap varies.
const IDLE_RANGE: float = 35.0
const IDLE_JITTER: float = 0.35
## The states a creature makes its idle sound in (not while it winds up or attacks).
const IDLE_STATES: Array[StringName] = [
	&"idle", &"lurk", &"chase", &"wade", &"creep", &"circle", &"hover", &"keep_distance"
]
## Where the vodník holds the hook, in his own space (x right, y up, z ahead).
const HOOK_HAND: Vector3 = Vector3(0.45, 1.6, 0.35)

var loop: GameLoop
var cues: AudioCues
var effects: ImpactEffects
var hooks: HookLine

var _next_idle: Dictionary[int, float] = {}


## Plays an event no other code handles; the ones it does not know stay silent.
func on_event(event: CreatureEvent, body: CreatureBody) -> void:
	var state: CreatureState = body.state
	var prefix: StringName = state.def.sound_prefix
	var core: Vector3 = state.core()
	match event.kind:
		CreatureEvent.Kind.EMERGED:
			cues.at(StringName("%s_emerge" % prefix), core)
			effects.play(ParticleKit.Kind.HAIR_BURST, core, Vector3.UP)
		CreatureEvent.Kind.PINNED:
			cues.at(StringName("%s_pin" % prefix), core, 2.0)
		CreatureEvent.Kind.PIN_BROKEN:
			effects.play(ParticleKit.Kind.HAIR_BURST, core, Vector3.UP)
		CreatureEvent.Kind.HOOK_WINDUP:
			cues.at(StringName("%s_hook_windup" % prefix), core, 2.0)
			body.view.set_warm_eyes(true)
		CreatureEvent.Kind.HOOKED:
			cues.at(StringName("%s_hook" % prefix), core)
			body.view.set_warm_eyes(false)
			_throw_hook(body, event.amount > 0.0)
		CreatureEvent.Kind.POT_OPENED:
			var pot: Vector3 = state.local_point(state.def.pot_offsets[int(event.amount)])
			cues.at(StringName("%s_pot" % prefix), pot, 2.0)
			effects.play(ParticleKit.Kind.POT_SHARDS, pot, (pot - core).normalized())
			effects.play(ParticleKit.Kind.SOUL_MOTES, pot, Vector3.UP)
		CreatureEvent.Kind.DOUSED:
			cues.at(StringName("%s_douse" % prefix), core)
			effects.play(ParticleKit.Kind.SALT_CLOUD, core, Vector3.UP)


## Idle sounds: each living creature in earshot sounds every idle_sound_seconds or so,
## unless it is busy attacking.
func step(now: float) -> void:
	if loop == null or loop.player == null:
		return
	var ear: Vector3 = loop.player.global_position
	for body: CreatureBody in loop.bodies():
		var state: CreatureState = body.state
		var gap: float = state.def.idle_sound_seconds
		if gap <= 0.0 or not state.is_alive():
			continue
		var due: float = _next_idle.get(state.id, now + gap * randf())
		if now >= due:
			due = now + gap * randf_range(1.0 - IDLE_JITTER, 1.0 + IDLE_JITTER)
			var near: bool = state.position.distance_to(ear) <= IDLE_RANGE
			if near and body.brain.state_name in IDLE_STATES:
				cues.at(StringName("%s_idle" % state.def.sound_prefix), state.core(), -2.0, 0.1)
		_next_idle[state.id] = due


func _throw_hook(body: CreatureBody, caught: bool) -> void:
	var state: CreatureState = body.state
	var hand: Vector3 = state.local_point(HOOK_HAND)
	var reach: float = state.def.attack_named(&"hook").hit_range
	var end: Vector3 = state.local_point(Vector3(HOOK_HAND.x, HOOK_HAND.y - 0.5, reach))
	if caught:
		end = loop.player.global_position + Vector3.UP * 1.1
	hooks.show_line(hand, end)
