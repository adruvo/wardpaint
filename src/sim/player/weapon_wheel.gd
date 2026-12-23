class_name WeaponWheel
extends RefCounted
## The pad's weapon wheel (docs/gdd.md "Controls and UX"): Y tapped cycles the ward shape,
## Y held opens the wheel; the right stick points at a weapon and letting go of Y takes it.
## Six sectors, slot 1 at the top, clockwise. Pointing at a weapon the player does not
## carry highlights nothing. Pure rules; InputSampler feeds it real time and the stick.

enum Happening { NONE, TAP, OPENED, CLOSED }

const HOLD_SECONDS: float = 0.25
const SLOTS: int = 6
## The stick must lean at least this far to point; inside, the last pointed weapon stays.
const POINT_DEADZONE: float = 0.5

var is_open: bool = false
## The slot pointed at (1 to 6), 0 for none.
var pointed: int = 0

var _held: bool = false
var _held_for: float = 0.0


func press() -> void:
	_held = true
	_held_for = 0.0
	pointed = 0


## Letting go of Y: a tap if the wheel never opened, else the wheel closes (the caller
## then takes `pointed` when it is not 0).
func release() -> Happening:
	if not _held:
		return Happening.NONE
	_held = false
	if is_open:
		is_open = false
		return Happening.CLOSED
	return Happening.TAP


## Seconds of real time while Y is held; opens the wheel once it was held long enough.
func step(real_seconds: float) -> Happening:
	if not _held or is_open:
		return Happening.NONE
	_held_for += real_seconds
	if _held_for >= HOLD_SECONDS:
		is_open = true
		return Happening.OPENED
	return Happening.NONE


## Closes without choosing (pause, death).
func cancel() -> void:
	_held = false
	is_open = false
	pointed = 0


## Points with the stick (x right, y down as Godot's axes give it). `carried` are the
## slots of the weapons the player has.
func point(stick: Vector2, carried: Array[int]) -> void:
	if not is_open or stick.length() < POINT_DEADZONE:
		return
	var slot: int = sector(stick)
	pointed = slot if carried.has(slot) else 0


## The slot under a stick direction: slot 1 straight up, then clockwise.
static func sector(stick: Vector2) -> int:
	var clockwise_from_up: float = fposmod(atan2(stick.x, -stick.y), TAU)
	var width: float = TAU / float(SLOTS)
	return int(fposmod(clockwise_from_up + width * 0.5, TAU) / width) % SLOTS + 1


## Centre direction of a slot's sector on screen (y down), for the view.
static func direction(slot: int) -> Vector2:
	var angle: float = TAU * float(slot - 1) / float(SLOTS)
	return Vector2(sin(angle), -cos(angle))


## Whether time slows to a quarter while the wheel is open: only on the gentle difficulty
## levels and never in a time trial.
static func slows(difficulty: DifficultyDef, time_trial: bool) -> bool:
	return difficulty != null and difficulty.wheel_slows and not time_trial
