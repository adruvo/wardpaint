class_name BrainSpecials
extends RefCounted
## The states only some creatures have (docs/architecture.md, "Enemy AI"): the mora lurks
## in a keyhole, comes out, creeps and climbs, pounces and pins the player (PinPlayer); the
## vodník wades, spits water, washes wards out (WashWard) and throws his hook (HookPull).
## Which states a brain kind adds or replaces, where it starts and which state chases.

const CHASE: Dictionary[CreatureDef.BrainKind, StringName] = {
	CreatureDef.BrainKind.MORA: &"creep",
	CreatureDef.BrainKind.VODNIK: &"wade",
}


static func add_states(brain: Brain) -> void:
	match brain.creature.def.brain:
		CreatureDef.BrainKind.MORA:
			brain.add_state(&"lurk", LurkState.new())
			brain.add_state(&"emerge", EmergeState.new())
			brain.add_state(&"creep", CreepState.new())
			brain.add_state(&"attack", PounceState.new())
			brain.add_state(&"pin", PinPlayerState.new())
		CreatureDef.BrainKind.VODNIK:
			brain.add_state(&"wade", WadeState.new())
			brain.add_state(&"attack", JetState.new())
			brain.add_state(&"wash", WashWardState.new())
			brain.add_state(&"hook_windup", HookWindupState.new())
			brain.add_state(&"hook", HookPullState.new())


## A creature that comes out of a keyhole starts inside it; the rest stand and listen.
static func first_state(def: CreatureDef) -> StringName:
	return &"lurk" if def.emerge_distance > 0.0 else &"idle"
