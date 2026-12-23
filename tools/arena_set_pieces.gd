class_name ArenaSetPieces
extends RefCounted
## The moments of the bludička's, the striga's and the alpha wolf's set pieces in the
## proving yard that the autoplay saves a frame sequence of: each creature first noticing
## the player, the striga leaping to a perch and a nail pinning a wisp to a wall.

## One sequence of each.
const BURSTS: Dictionary[String, int] = {
	"meet_bludicka": 1,
	"meet_striga": 1,
	"meet_alpha_wolf": 1,
	"leapt": 1,
	"nailed": 1,
}


## The kind of moment the event starts, or "" when it is none of them.
static func moment(runner: LevelRunner, event: CreatureEvent) -> String:
	match event.kind:
		CreatureEvent.Kind.LEAPT:
			return "leapt"
		CreatureEvent.Kind.NAILED:
			return "nailed"
		CreatureEvent.Kind.ALERTED, CreatureEvent.Kind.HOWL:
			var creature: CreatureState = runner.session.roster.by_id(event.creature_id)
			if creature != null:
				return "meet_%s" % creature.def.id
	return ""
