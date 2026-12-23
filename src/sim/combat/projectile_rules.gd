class_name ProjectileRules
extends RefCounted
## What a projectile's touch does to creatures: a direct hit with the weapon's weak point
## multiplier, or a burst whose splash falls off to the edge, is stopped by walls and pushes
## light creatures outward (docs/gdd.md, "Weapons"). A nail that hits a creature that can
## be pinned (the bludička) nails it to the wall behind it, when one is close enough.

## Splash is measured from a little above the burst, so a pot on the snow still sees a
## creature standing next to it.
const SPLASH_LIFT: float = 0.3


## Applies a player projectile's event. Returns the creature events it caused.
static func apply(
	event: ProjectileEvent, roster: CreatureRoster, query: WorldQuery, player_eye: Vector3
) -> Array[CreatureEvent]:
	var shot: Projectile = event.projectile
	if shot.thrower != Projectile.Thrower.PLAYER:
		return []
	match event.kind:
		ProjectileEvent.Kind.HIT_CREATURE:
			return _direct(event, roster, query, player_eye)
		ProjectileEvent.Kind.BURST:
			return splash(event.point, shot, roster, query, player_eye)
	return []


## Damage of a burst on every creature in reach, by distance to its body, through no wall.
static func splash(
	point: Vector3, shot: Projectile, roster: CreatureRoster, query: WorldQuery, player_eye: Vector3
) -> Array[CreatureEvent]:
	var events: Array[CreatureEvent] = []
	var def: ProjectileDef = shot.def
	var centre: Vector3 = point + Vector3.UP * SPLASH_LIFT
	for creature: CreatureState in roster.creatures.duplicate():
		if not creature.targetable():
			continue
		var distance: float = distance_to_body(centre, creature)
		if distance > def.splash_radius:
			continue
		if not query.line_of_sight(centre, creature.core()):
			continue
		var share: float = lerpf(1.0, def.splash_min, distance / def.splash_radius)
		var away: Vector3 = creature.core() - point
		away.y = 0.0
		if away.length_squared() < 0.0001:
			away = Vector3.FORWARD
		var knockback: float = def.splash_knockback * share * creature.def.knockback_scale
		events.append_array(
			roster.hit(creature.id, shot.damage * share, away.normalized(), knockback, player_eye)
		)
		if def.douses:
			events.append_array(roster.douse(creature.id))
	return events


## Water from a creature's throw washes out the floor wards where it lands or splashes
## (docs/gdd.md "Wards" rule 5): on a burst, on the snow, on a wall or on the player.
static func wash(event: ProjectileEvent, wards: WardField) -> Array[WardEvent]:
	var def: ProjectileDef = event.projectile.def
	if not def.washes_wards:
		return []
	match event.kind:
		ProjectileEvent.Kind.BURST, ProjectileEvent.Kind.HIT_WORLD, ProjectileEvent.Kind.HIT_PLAYER:
			return wards.wash_at(event.point, def.splash_radius)
	return []


## Distance from a point to the nearest part of a creature's standing column.
static func distance_to_body(point: Vector3, creature: CreatureState) -> float:
	var low: float = creature.position.y
	var high: float = low + creature.def.height
	var flat: float = Vector2(point.x - creature.position.x, point.z - creature.position.z).length()
	var across: float = maxf(flat - creature.def.radius, 0.0)
	var up: float = 0.0
	if point.y < low:
		up = low - point.y
	elif point.y > high:
		up = point.y - high
	return Vector2(across, up).length()


static func _direct(
	event: ProjectileEvent, roster: CreatureRoster, query: WorldQuery, player_eye: Vector3
) -> Array[CreatureEvent]:
	var shot: Projectile = event.projectile
	var creature: CreatureState = roster.by_id(event.creature_id)
	if creature == null:
		return []
	var amount: float = shot.damage
	var knockback: float = 0.0
	if shot.weapon != null:
		var hit: HitInfo = HitInfo.new()
		hit.distance = player_eye.distance_to(event.point)
		hit.weak_point = creature.is_weak_point(event.point)
		DamageModel.mark_pot(hit, creature)
		amount = DamageModel.damage_of(shot.weapon, shot.damage, hit)
		knockback = DamageModel.knockback_of(shot.weapon, amount, creature.def)
		var events: Array[CreatureEvent] = roster.hit(
			creature.id, amount, shot.velocity.normalized(), knockback, player_eye
		)
		if hit.pot >= 0:
			events.append_array(roster.open_pots(creature.id, [hit.pot]))
		if shot.def.pins and pin(creature, event.point, shot.velocity.normalized(), query):
			events.append(CreatureEvent.make(CreatureEvent.Kind.NAILED, creature.id))
		return events
	return roster.hit(creature.id, amount, shot.velocity.normalized(), knockback, player_eye)


## Nails a living creature that can be pinned to the first wall behind it along the
## nail's flight within its pin reach. Returns true when it was pinned.
static func pin(
	creature: CreatureState, point: Vector3, direction: Vector3, query: WorldQuery
) -> bool:
	var def: CreatureDef = creature.def
	if def.pin_reach <= 0.0 or not creature.is_alive():
		return false
	var wall: HitInfo = query.ray(point, point + direction * def.pin_reach, WorldQuery.WORLD_MASK)
	if wall == null:
		return false
	creature.pin(wall.point - direction * def.radius, def.pin_seconds)
	return true
