class_name WardEffects
extends RefCounted
## What live wards do to the creatures touching them each tick (docs/gdd.md, "Wards"):
## a sun sets them on fire, a knot binds them to 40 % speed, a star pushes them back to the
## side they came from and spends one of its charges per push. Bosses take the burn and the
## bind at half strength and only half the push. Flyers (the bludička) float over floor
## wards: only wall and door wards touch them, and only near the ward's height (rule 2).

## Seconds a creature is left alone after a star pushed it, so one shove costs one charge.
const PUSH_COOLDOWN: float = 0.45


static func apply(
	wards: Array[Ward], creatures: Array[CreatureState], clock: float
) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	var was_bound: Dictionary[int, bool] = {}
	for creature: CreatureState in creatures:
		was_bound[creature.id] = creature.slow < 1.0
		creature.slow = 1.0
	for ward: Ward in wards:
		if not ward.acts():
			continue
		for creature: CreatureState in creatures:
			if not creature.targetable():
				continue
			# Floor wards act on walkers; a climber on a wall is out of their reach (rule 2).
			if ward.surface == Ward.Surface.FLOOR and creature.on_wall:
				continue
			match ward.def.effect:
				WardDef.Effect.BURN:
					_burn(ward, creature, events)
				WardDef.Effect.BIND:
					_bind(ward, creature, was_bound[creature.id], events)
				WardDef.Effect.REPEL:
					_repel(ward, creature, clock, events)
	return events


## True when the ward touches the creature: walkers by their feet; flyers only on a wall,
## with their body within the ward's reach up and down.
static func reaches(ward: Ward, creature: CreatureState) -> bool:
	if not creature.def.flies():
		return ward.touches(creature.position, creature.def.radius)
	if ward.surface != Ward.Surface.WALL:
		return false
	var rise: float = absf(creature.core().y - ward.position.y)
	return (
		rise <= ward.radius() + creature.def.radius
		and ward.touches(creature.position, creature.def.radius)
	)


static func strength(creature: CreatureState) -> float:
	return 0.5 if creature.def.size_class == CreatureDef.SizeClass.BOSS else 1.0


static func _burn(ward: Ward, creature: CreatureState, events: Array[WardEvent]) -> void:
	if not reaches(ward, creature):
		return
	var seconds: float = ward.def.burn_seconds * creature.def.burn_multiplier
	if creature.ignite(seconds, ward.def.burn_dps * strength(creature)):
		var event: WardEvent = WardEvent.make(WardEvent.Kind.IGNITED, ward)
		event.creature_id = creature.id
		events.append(event)


static func _bind(ward: Ward, creature: CreatureState, was: bool, events: Array[WardEvent]) -> void:
	if not reaches(ward, creature):
		return
	var slowed: float = lerpf(1.0, ward.def.bind_speed, strength(creature))
	var fresh: bool = creature.slow >= 1.0 and not was
	creature.slow = minf(creature.slow, slowed)
	if fresh:
		var event: WardEvent = WardEvent.make(WardEvent.Kind.BOUND, ward)
		event.creature_id = creature.id
		events.append(event)


## Remembers which side of the strip each creature is on while it is outside; a creature
## that steps in is pushed back out to that side.
static func _repel(
	ward: Ward, creature: CreatureState, clock: float, events: Array[WardEvent]
) -> void:
	var across: Vector3 = ward.across()
	var offset: Vector3 = creature.position - ward.position
	var side_now: float = 1.0 if offset.dot(across) >= 0.0 else -1.0
	if not reaches(ward, creature):
		ward.sides[creature.id] = side_now
		return
	if clock - ward.pushed_at.get(creature.id, -1000.0) < PUSH_COOLDOWN or ward.charges <= 0:
		return
	var side: float = ward.sides.get(creature.id, side_now)
	ward.pushed_at[creature.id] = clock
	ward.charges -= 1
	creature.push = across * side * ward.def.push_speed * strength(creature)
	creature.stagger_left = maxf(creature.stagger_left, 0.3)
	var event: WardEvent = WardEvent.make(WardEvent.Kind.REPELLED, ward)
	event.creature_id = creature.id
	events.append(event)
