class_name LurkState
extends BrainState
## The mora before she comes out: inside a keyhole or a crack, unseen and out of reach. She
## feels the sleeper rather than seeing them: she comes out when the player is near, unless
## a star painted over her way out (on the door or across its threshold) holds her in
## (docs/gdd.md, the mora).


func enter(_context: BrainContext) -> void:
	creature().inside = true
	intent().stand(&"lurk")


func step(context: BrainContext) -> StringName:
	if not context.player_alive or held_by_star(creature(), context.ward_field):
		return &""
	if context.flat_distance(creature().position) <= creature().def.emerge_distance:
		return &"emerge"
	return &""


func exit(_context: BrainContext) -> void:
	creature().inside = false


## True while a live star covers the place the creature would come out of.
static func held_by_star(subject: CreatureState, wards: WardField) -> bool:
	if wards == null:
		return false
	for ward: Ward in wards.wards:
		var star: bool = ward.def.effect == WardDef.Effect.REPEL
		if star and ward.acts() and ward.touches(subject.position, subject.def.radius):
			return true
	return false
