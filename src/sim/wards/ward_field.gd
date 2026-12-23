class_name WardField
extends RefCounted
## The live wards of the level and the painter's brush: placement rules, cost, the limit
## of three, lifetimes, and the creatures' counters (erase, wash, smear) (docs/gdd.md,
## "Wards"). What the wards do to creatures is WardEffects.

const MAX_LIVE: int = 3
const FADE_SECONDS: float = 1.0
const WASH_SECONDS: float = 0.9
const ERASE_RECEDE: float = 0.5
const WALL_MIN_DEGREES: float = 60.0
const WALL_MAX_DEGREES: float = 110.0

var defs: Dictionary[StringName, WardDef] = {}
var wards: Array[Ward] = []
## Ward shape the HUD shows and the brush paints.
var selected: StringName = &""
## Multiplier of the cost (difficulty); 1 on Shepherd.
var cost_factor: float = 1.0
## Seconds since the level started, for the star's push cooldown.
var clock: float = 0.0

var _next_id: int = 1
var _painting: Ward
var _erased_now: Array[int] = []


func _init(ward_defs: Array[WardDef]) -> void:
	for def: WardDef in ward_defs:
		defs[def.id] = def


func is_painting() -> bool:
	return _painting != null


func cost_of(def: WardDef) -> float:
	return def.cost * cost_factor


## Picks the next owned ward shape in slot order. Returns true when the selection changed.
func select_next(player: PlayerState) -> bool:
	var owned: Array[WardDef] = _owned(player)
	if owned.is_empty():
		return false
	var index: int = -1
	for position: int in owned.size():
		if owned[position].id == selected:
			index = position
	var next: StringName = owned[(index + 1) % owned.size()].id
	var changed: bool = next != selected
	selected = next
	return changed


## Picks the owned ward of a slot (Shift+1 to 3). Returns true when the selection changed.
func select_slot(slot: int, player: PlayerState) -> bool:
	for def: WardDef in _owned(player):
		if def.slot == slot and def.id != selected:
			selected = def.id
			return true
	return false


## Surface kind for a normal, or -1 when the surface cannot take a ward (ceilings).
func surface_of(normal: Vector3, def: WardDef) -> int:
	var degrees: float = rad_to_deg(normal.normalized().angle_to(Vector3.UP))
	if degrees <= def.floor_max_degrees:
		return Ward.Surface.FLOOR
	if degrees >= WALL_MIN_DEGREES and degrees <= WALL_MAX_DEGREES:
		return Ward.Surface.WALL
	return -1


## Why a ward cannot be painted there, NONE when it can.
func check(report: SurfaceReport, player: PlayerState) -> WardEvent.Reason:
	if _painting != null:
		return WardEvent.Reason.BUSY
	if selected == &"" or not player.wards.has(selected) or not defs.has(selected):
		return WardEvent.Reason.NO_WARD
	var def: WardDef = defs[selected]
	if not report.hit or report.distance > def.max_distance:
		return WardEvent.Reason.TOO_FAR
	if not report.paintable or surface_of(report.normal, def) < 0:
		return WardEvent.Reason.BAD_SURFACE
	if player.limewash + 0.0001 < cost_of(def):
		return WardEvent.Reason.NO_LIMEWASH
	return WardEvent.Reason.NONE


## Starts the brush stroke when allowed. The ward goes live when the stroke ends.
func paint(report: SurfaceReport, player: PlayerState) -> WardEvent:
	var reason: WardEvent.Reason = check(report, player)
	if reason != WardEvent.Reason.NONE:
		return WardEvent.invalid(reason)
	var def: WardDef = defs[selected]
	player.spend_limewash(cost_of(def))
	var ward: Ward = _make(def, report.point, report.normal)
	ward.along = along_for(ward.surface, report.normal, report.aim)
	_painting = ward
	return WardEvent.make(WardEvent.Kind.STARTED, ward)


## A ward someone else painted, already live and free (the lantern keeper's sun on the
## threshold of level 1). Counts toward the limit of three like any other.
func place(
	def: WardDef, point: Vector3, normal: Vector3, aim: Vector3 = Vector3.FORWARD
) -> WardEvent:
	var ward: Ward = _make(def, point, normal)
	ward.along = along_for(ward.surface, normal, aim)
	ward.stage = Ward.Stage.LIVE
	ward.age = def.paint_seconds
	_fade_oldest_over_limit(ward)
	return WardEvent.make(WardEvent.Kind.LIVE, ward)


## The direction a strip runs: across the painter's aim on a floor, level along a wall.
static func along_for(surface: Ward.Surface, normal: Vector3, aim: Vector3) -> Vector3:
	if surface == Ward.Surface.WALL:
		var level: Vector3 = Vector3(normal.x, 0.0, normal.z).cross(Vector3.UP)
		return level.normalized() if level.length_squared() > 0.0001 else Vector3.RIGHT
	var flat: Vector3 = Vector3(aim.x, 0.0, aim.z)
	if flat.length_squared() < 0.0001:
		return Vector3.RIGHT
	return Vector3.UP.cross(flat.normalized()).normalized()


func step(dt: float) -> Array[WardEvent]:
	clock += dt
	var events: Array[WardEvent] = []
	for ward: Ward in wards:
		_age(ward, dt, events)
		if not _erased_now.has(ward.id):
			ward.erase_progress = maxf(ward.erase_progress - ERASE_RECEDE * dt, 0.0)
	_erased_now.clear()
	wards = wards.filter(func(ward: Ward) -> bool: return ward.stage != Ward.Stage.GONE)
	return events


## A striga's grey wash creeps over the ward: it is gone after `seconds` of uninterrupted
## erasing; when she stops (she is hit) the wash recedes. Call once per tick while she
## erases. Returns ERASING on the first tick and ERASED when it is gone.
func erase(ward: Ward, seconds: float, dt: float) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	if not ward.acts() or not wards.has(ward):
		return events
	if ward.erase_progress <= 0.0:
		events.append(WardEvent.make(WardEvent.Kind.ERASING, ward))
	_erased_now.append(ward.id)
	ward.erase_progress = minf(ward.erase_progress + dt / maxf(seconds, 0.001), 1.0)
	if ward.erase_progress >= 1.0:
		events.append(WardEvent.make(WardEvent.Kind.ERASED, ward))
		_remove(ward, events)
	return events


## Water (the vodník's jets) washes out every floor ward it splashes; wall wards stay.
func wash_at(point: Vector3, splash_radius: float) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	for ward: Ward in wards:
		if ward.surface != Ward.Surface.FLOOR or not ward.acts():
			continue
		if not ward.touches(point, splash_radius):
			continue
		ward.washed = true
		ward.stage = Ward.Stage.FADING
		ward.fade_left = WASH_SECONDS
		events.append(WardEvent.make(WardEvent.Kind.WASHED, ward))
	return events


## A mora crawling over a wall ward smears it: half of the time it had left is gone.
func smear(ward: Ward) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	if not ward.acts() or ward.surface != Ward.Surface.WALL or ward.stage != Ward.Stage.LIVE:
		return events
	var left: float = ward.def.lifetime - ward.live_age
	ward.live_age = ward.def.lifetime - left * 0.5
	ward.smear = minf(ward.smear + 0.5, 1.0)
	events.append(WardEvent.make(WardEvent.Kind.SMEARED, ward))
	return events


## The nearest acting ward within reach of a point, or null (the striga picks her target).
func nearest(point: Vector3, reach: float) -> Ward:
	var best: Ward = null
	var best_distance: float = reach
	for ward: Ward in wards:
		var distance: float = ward.position.distance_to(point)
		if ward.acts() and distance <= best_distance:
			best = ward
			best_distance = distance
	return best


## Applies the wards to creatures (WardEffects); a star with no pushes left is spent.
func affect(creatures: Array[CreatureState]) -> Array[WardEvent]:
	var events: Array[WardEvent] = WardEffects.apply(wards, creatures, clock)
	_smear_under_climbers(creatures, events)
	for ward: Ward in wards:
		var spent: bool = ward.def.effect == WardDef.Effect.REPEL and ward.charges <= 0
		if spent and ward.acts():
			_remove(ward, events)
	return events


## Speed of a creature projectile at the point: slowed inside a live knot.
func projectile_factor_at(point: Vector3) -> float:
	var factor: float = 1.0
	for ward: Ward in wards:
		if ward.acts() and ward.def.effect == WardDef.Effect.BIND and ward.touches(point, 0.0):
			factor = minf(factor, ward.def.bind_projectiles)
	return factor


func live_count() -> int:
	return wards.filter(func(ward: Ward) -> bool: return ward.stage != Ward.Stage.FADING).size()


func clear() -> void:
	wards.clear()
	_painting = null


## A climber that crawls onto a wall ward smears it, once per crawl over (rule 5).
func _smear_under_climbers(creatures: Array[CreatureState], events: Array[WardEvent]) -> void:
	for ward: Ward in wards:
		if ward.surface != Ward.Surface.WALL or not ward.acts():
			continue
		for creature: CreatureState in creatures:
			if not creature.def.climbs_walls or not creature.targetable():
				continue
			var crawling: bool = (
				creature.on_wall and ward.touches(creature.position, creature.def.radius)
			)
			if not crawling:
				ward.crawled_by.erase(creature.id)
			elif not ward.crawled_by.has(creature.id):
				ward.crawled_by[creature.id] = true
				for event: WardEvent in smear(ward):
					event.creature_id = creature.id
					events.append(event)


func _owned(player: PlayerState) -> Array[WardDef]:
	var owned: Array[WardDef] = []
	for id: StringName in player.wards:
		if defs.has(id):
			owned.append(defs[id])
	owned.sort_custom(func(a: WardDef, b: WardDef) -> bool: return a.slot < b.slot)
	return owned


func _make(def: WardDef, point: Vector3, normal: Vector3) -> Ward:
	var ward: Ward = Ward.new()
	ward.id = _next_id
	_next_id += 1
	ward.def = def
	ward.position = point
	ward.normal = normal
	ward.surface = maxi(surface_of(normal, def), 0) as Ward.Surface
	ward.charges = def.charges
	wards.append(ward)
	return ward


func _age(ward: Ward, dt: float, events: Array[WardEvent]) -> void:
	var was_warning: bool = ward.warning()
	ward.age += dt
	match ward.stage:
		Ward.Stage.PAINTING:
			if ward.age >= ward.def.paint_seconds:
				ward.stage = Ward.Stage.LIVE
				_painting = null
				_fade_oldest_over_limit(ward)
				events.append(WardEvent.make(WardEvent.Kind.LIVE, ward))
		Ward.Stage.LIVE:
			ward.live_age += dt
			if ward.live_age >= ward.def.lifetime:
				_remove(ward, events)
		Ward.Stage.FADING:
			ward.fade_left -= dt
			if ward.fade_left <= 0.0:
				_remove(ward, events)
	var gone: bool = ward.stage == Ward.Stage.GONE
	if ward.warning() and not was_warning and not gone and not ward.washed:
		events.append(WardEvent.make(WardEvent.Kind.WARNING, ward))


func _fade_oldest_over_limit(newest: Ward) -> void:
	var live: Array[Ward] = []
	for ward: Ward in wards:
		if ward.stage == Ward.Stage.LIVE:
			live.append(ward)
	if live.size() <= MAX_LIVE:
		return
	for ward: Ward in live:
		if ward != newest:
			ward.stage = Ward.Stage.FADING
			ward.fade_left = FADE_SECONDS
			return


func _remove(ward: Ward, events: Array[WardEvent]) -> void:
	if ward.stage == Ward.Stage.GONE:
		return
	ward.stage = Ward.Stage.GONE
	if _painting == ward:
		_painting = null
	events.append(WardEvent.make(WardEvent.Kind.GONE, ward))
