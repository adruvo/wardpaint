class_name WardField
extends RefCounted
## The live wards of the level and the painter's brush: placement rules, cost, the limit
## of three, lifetimes, and what the wards do to creatures (docs/gdd.md, "Wards").

const MAX_LIVE: int = 3
const FADE_SECONDS: float = 1.0
const WALL_MIN_DEGREES: float = 60.0
const WALL_MAX_DEGREES: float = 110.0

var defs: Dictionary[StringName, WardDef] = {}
var wards: Array[Ward] = []
## Ward shape the HUD shows and the brush paints.
var selected: StringName = &""
## Multiplier of the cost (difficulty); 1 on Shepherd.
var cost_factor: float = 1.0

var _next_id: int = 1
var _painting: Ward


func _init(ward_defs: Array[WardDef]) -> void:
	for def: WardDef in ward_defs:
		defs[def.id] = def


func is_painting() -> bool:
	return _painting != null


func cost_of(def: WardDef) -> float:
	return def.cost * cost_factor


## Picks the next owned ward shape. Returns true when the selection changed.
func select_next(player: PlayerState) -> bool:
	if player.wards.is_empty():
		return false
	var index: int = player.wards.find(selected)
	var next: StringName = player.wards[(index + 1) % player.wards.size()]
	var changed: bool = next != selected
	selected = next
	return changed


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
	var ward: Ward = Ward.new()
	ward.id = _next_id
	_next_id += 1
	ward.def = def
	ward.position = report.point
	ward.normal = report.normal
	ward.surface = surface_of(report.normal, def) as Ward.Surface
	wards.append(ward)
	_painting = ward
	return WardEvent.make(WardEvent.Kind.STARTED, ward)


## A ward someone else painted, already live and free (the lantern keeper's sun on the
## threshold of level 1). Counts toward the limit of three like any other.
func place(def: WardDef, point: Vector3, normal: Vector3) -> WardEvent:
	var ward: Ward = Ward.new()
	ward.id = _next_id
	_next_id += 1
	ward.def = def
	ward.position = point
	ward.normal = normal
	ward.surface = maxi(surface_of(normal, def), 0) as Ward.Surface
	ward.stage = Ward.Stage.LIVE
	ward.age = def.paint_seconds
	wards.append(ward)
	_fade_oldest_over_limit(ward)
	return WardEvent.make(WardEvent.Kind.LIVE, ward)


func step(dt: float) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	for ward: Ward in wards:
		_age(ward, dt, events)
	wards = wards.filter(func(ward: Ward) -> bool: return ward.stage != Ward.Stage.GONE)
	return events


## Applies the wards to creatures: a walker touching a sun catches fire.
func affect(creatures: Array[CreatureState]) -> Array[WardEvent]:
	var events: Array[WardEvent] = []
	for ward: Ward in wards:
		if not ward.acts() or ward.def.effect != WardDef.Effect.BURN:
			continue
		for creature: CreatureState in creatures:
			if not creature.is_alive() or not ward.touches(creature.position, creature.def.radius):
				continue
			var seconds: float = ward.def.burn_seconds * creature.def.burn_multiplier
			if creature.ignite(seconds, ward.def.burn_dps):
				var event: WardEvent = WardEvent.make(WardEvent.Kind.IGNITED, ward)
				event.creature_id = creature.id
				events.append(event)
	return events


func live_count() -> int:
	return wards.filter(func(ward: Ward) -> bool: return ward.stage != Ward.Stage.FADING).size()


func clear() -> void:
	wards.clear()
	_painting = null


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
	if ward.warning() and not was_warning and ward.stage != Ward.Stage.GONE:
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
	ward.stage = Ward.Stage.GONE
	events.append(WardEvent.make(WardEvent.Kind.GONE, ward))
