class_name WeaponState
extends RefCounted
## The weapon in the hands: switching (lower, then raise), refire timing, ammo use, pellet
## spread from SimRng, the axe's delayed hit and two-swing combo, the nail crank's spin-up.
## No reloads (docs/gdd.md).

enum Phase { NONE, READY, LOWERING, RAISING }

const COMBO_WINDOW: float = 0.35
## Timers count down in fixed ticks; this keeps float rounding from costing a tick.
const EPSILON: float = 0.0001

var defs: Dictionary[StringName, WeaponDef] = {}
var current: StringName = &""
var previous: StringName = &""
var phase: Phase = Phase.NONE
## Seconds the hands are busy with something else (painting a ward).
var blocked: float = 0.0

var _pending: StringName = &""
var _phase_left: float = 0.0
var _refire: float = 0.0
var _combo: int = 0
var _since_swing: float = 1000.0
var _melee_left: float = -1.0
var _melee_combo: int = 0
var _spin: float = 0.0


func _init(weapon_defs: Array[WeaponDef]) -> void:
	for def: WeaponDef in weapon_defs:
		defs[def.id] = def


func current_def() -> WeaponDef:
	return defs.get(current, null)


func is_ready() -> bool:
	return phase == Phase.READY and blocked <= EPSILON


## Seconds until the weapon can fire again, 0 when it can.
func refire_left() -> float:
	return maxf(_refire, 0.0)


## Starts switching to the weapon. Returns false when not owned or already in hand.
func select(weapon: StringName, player: PlayerState) -> bool:
	if not player.weapons.has(weapon) or not defs.has(weapon):
		return false
	if weapon == current and phase != Phase.LOWERING:
		return false
	_pending = weapon
	if phase == Phase.NONE:
		_begin_raise()
	elif phase != Phase.LOWERING:
		phase = Phase.LOWERING
		_phase_left = current_def().lower_seconds
	return true


## Weapon in the given slot (1 to 6) that the player owns, or "" when none.
func weapon_in_slot(slot: int, player: PlayerState) -> StringName:
	for weapon: StringName in player.weapons:
		if defs.has(weapon) and defs[weapon].slot == slot:
			return weapon
	return &""


## Next or previous owned weapon by slot order.
func cycled(step: int, player: PlayerState) -> StringName:
	var owned: Array[WeaponDef] = []
	for weapon: StringName in player.weapons:
		if defs.has(weapon):
			owned.append(defs[weapon])
	if owned.is_empty():
		return &""
	owned.sort_custom(func(a: WeaponDef, b: WeaponDef) -> bool: return a.slot < b.slot)
	var index: int = 0
	for position: int in owned.size():
		if owned[position].id == current:
			index = position
	return owned[posmod(index + step, owned.size())].id


func step(input: TickInput, player: PlayerState, rng: SimRng, dt: float) -> Array[WeaponEvent]:
	var events: Array[WeaponEvent] = []
	_handle_selection(input, player)
	blocked = maxf(blocked - dt, 0.0)
	_refire -= dt
	_since_swing += dt
	_advance_phase(dt, events)
	_advance_melee(dt, events)
	var wants: bool = input.fire_held and is_ready()
	var def: WeaponDef = current_def()
	if def != null and def.spin_up_seconds > 0.0:
		wants = (
			_advance_spin(def, wants and _has_ammo(def, player), dt, events)
			or (wants and not _has_ammo(def, player))
		)
	if wants and _refire <= EPSILON:
		_fire(input, player, rng, events)
	return events


## Seconds the crank has turned while the trigger is held, 0 when it stands still.
func spin() -> float:
	return _spin


func _has_ammo(def: WeaponDef, player: PlayerState) -> bool:
	return not def.uses_ammo() or player.ammo_of(def.ammo_type) >= def.ammo_per_shot


## Winds the crank while the trigger is held; true once it turns fast enough to fire.
func _advance_spin(def: WeaponDef, held: bool, dt: float, events: Array[WeaponEvent]) -> bool:
	if not held:
		_stop_spin(events)
		return false
	if _spin <= 0.0:
		events.append(WeaponEvent.make(WeaponEvent.Kind.SPIN_START, def))
	_spin += dt
	return _spin >= def.spin_up_seconds - EPSILON


func _stop_spin(events: Array[WeaponEvent]) -> void:
	if _spin <= 0.0:
		return
	_spin = 0.0
	events.append(WeaponEvent.make(WeaponEvent.Kind.SPIN_STOP, current_def()))


func _handle_selection(input: TickInput, player: PlayerState) -> void:
	var wanted: StringName = &""
	if input.weapon_slot > 0:
		wanted = weapon_in_slot(input.weapon_slot, player)
	elif input.weapon_step != 0:
		wanted = cycled(input.weapon_step, player)
	elif input.last_weapon_pressed and previous != &"":
		wanted = previous
	elif input.quick_axe_pressed:
		wanted = weapon_in_slot(1, player)
	if wanted != &"" and wanted != current:
		select(wanted, player)


func _advance_phase(dt: float, events: Array[WeaponEvent]) -> void:
	if phase != Phase.LOWERING and phase != Phase.RAISING:
		return
	_phase_left -= dt
	if _phase_left > EPSILON:
		return
	if phase == Phase.LOWERING:
		events.append(WeaponEvent.make(WeaponEvent.Kind.LOWERED, current_def()))
		_begin_raise()
	else:
		phase = Phase.READY
		events.append(WeaponEvent.make(WeaponEvent.Kind.RAISED, current_def()))


func _begin_raise() -> void:
	if _pending != current and current != &"":
		previous = current
	current = _pending
	phase = Phase.RAISING
	_phase_left = current_def().raise_seconds
	_melee_left = -1.0
	_combo = 0


func _advance_melee(dt: float, events: Array[WeaponEvent]) -> void:
	if _melee_left < 0.0:
		return
	_melee_left -= dt
	if _melee_left > EPSILON:
		return
	_melee_left = -1.0
	var def: WeaponDef = current_def()
	var hit: WeaponEvent = WeaponEvent.make(WeaponEvent.Kind.MELEE_HIT, def)
	hit.combo = _melee_combo
	if _melee_combo == 1 and def.combo_damage > 0.0:
		hit.damage = def.combo_damage
	events.append(hit)


func _fire(input: TickInput, player: PlayerState, rng: SimRng, events: Array[WeaponEvent]) -> void:
	var def: WeaponDef = current_def()
	if def.uses_ammo() and player.ammo_of(def.ammo_type) < def.ammo_per_shot:
		if input.fire_pressed:
			events.append(WeaponEvent.make(WeaponEvent.Kind.EMPTY, def))
			_refire = 0.25
		return
	if def.uses_ammo():
		player.spend_ammo(def.ammo_type, def.ammo_per_shot)
	_refire = def.refire_seconds
	if def.fire_kind == WeaponDef.FireKind.MELEE:
		_swing(def, events)
		return
	var shot: WeaponEvent = WeaponEvent.make(WeaponEvent.Kind.SHOT, def)
	shot.offsets = spread_offsets(def, rng)
	events.append(shot)


func _swing(def: WeaponDef, events: Array[WeaponEvent]) -> void:
	_combo = 1 - _combo if _since_swing <= def.refire_seconds + COMBO_WINDOW else 0
	_since_swing = 0.0
	_melee_combo = _combo
	_melee_left = def.hit_delay
	var swing: WeaponEvent = WeaponEvent.make(WeaponEvent.Kind.SWING, def)
	swing.combo = _combo
	events.append(swing)


## Pellet offsets in degrees: evenly spread around the cone with jitter, never clumped.
static func spread_offsets(def: WeaponDef, rng: SimRng) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var count: int = maxi(def.pellets, 1)
	var half: float = def.spread_degrees * 0.5
	if count == 1:
		var angle: float = rng.range_float(0.0, TAU)
		var radius: float = half * sqrt(rng.next_float())
		result.append(Vector2(cos(angle), sin(angle)) * radius)
		return result
	for index: int in count:
		var angle: float = TAU * (float(index) + rng.next_float()) / float(count)
		var radius: float = half * sqrt(rng.range_float(0.12, 1.0))
		result.append(Vector2(cos(angle), sin(angle)) * radius)
	return result
