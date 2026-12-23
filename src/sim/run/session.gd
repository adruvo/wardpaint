class_name Session
extends RefCounted
## All rule objects of one level attempt, created from content. The world layer steps the
## parts in order each tick (GameLoop) and feeds them what it measured.

var player: PlayerState
var motor: PlayerMotor
var weapons: WeaponState
var wards: WardField
var projectiles: ProjectileSystem
var roster: CreatureRoster
var director: EncounterDirector
var run: RunState
var rng: SimRng
var pickups: Dictionary[StringName, PickupDef] = {}
## The difficulty in force; changeable at any time (apply_difficulty).
var difficulty: DifficultyDef
## Patches the curse bolts leave that slow the player.
var patches: SlowPatches
## Roof ridges and wall tops of the level a perching creature may leap to.
var perches: Array[Vector3] = []:
	set(value):
		perches = value
		if roster != null:
			roster.perches = value
## A weapon picked up goes into the hands (setting "auto weapon switch on pickup").
var auto_switch: bool = true

var _level_id: StringName = &""
var _markers: Dictionary[StringName, Vector3] = {}


func _init(level_id: StringName, seed_value: int, markers: Dictionary[StringName, Vector3]) -> void:
	_level_id = level_id
	_markers = markers
	motor = PlayerMotor.new(ContentLibrary.motor())
	pickups = ContentLibrary.pickups()
	difficulty = Difficulty.by_level(DifficultyDef.Level.SHEPHERD)
	reset(seed_value)


## A fresh attempt of the same level: new player, weapons, wards, creatures, encounters
## and run, with the given seed. The motor stays (the world layer owns its body).
func reset(seed_value: int) -> void:
	var time_trial: bool = run != null and run.time_trial
	rng = SimRng.new(seed_value)
	player = PlayerState.new()
	weapons = WeaponState.new(ContentLibrary.weapons())
	wards = WardField.new(ContentLibrary.wards())
	projectiles = ProjectileSystem.new()
	roster = CreatureRoster.new(ContentLibrary.creatures(), rng)
	roster.perches = perches
	patches = SlowPatches.new()
	roster.attach(projectiles, wards)
	director = EncounterDirector.new(_markers)
	run = RunState.new(_level_id)
	run.time_trial = time_trial
	apply_difficulty(difficulty)


## Back to a checkpoint stored by RunState.checkpoint_data: everything as at that moment,
## finished encounters stay finished. Creatures and wards start empty.
func restore(checkpoint: Dictionary, seed_value: int) -> void:
	reset(seed_value)
	run = RunState.from_checkpoint(checkpoint, player)
	for encounter: StringName in run.finished_encounters:
		director.mark_finished(encounter)
	apply_difficulty(Difficulty.by_level(run.difficulty as DifficultyDef.Level))
	arm_best()


## Applies a pickup by id. Returns true when it was taken.
func take_pickup(pickup_id: StringName) -> bool:
	if not pickups.has(pickup_id):
		push_error("Unknown pickup %s" % pickup_id)
		return false
	var def: PickupDef = pickups[pickup_id]
	var taken: bool = PickupRules.apply(def, player, wards)
	if taken and def.kind == PickupDef.Kind.WEAPON and auto_switch:
		weapons.select(def.grants, player)
	if taken and def.kind == PickupDef.Kind.SKETCH:
		run.sketch = true
	return taken


## Arms the player from a checkpoint: the weapon with the highest slot goes in hand.
func arm_best() -> void:
	var best: StringName = &""
	var best_slot: int = 0
	for weapon: StringName in player.weapons:
		if weapons.defs.has(weapon) and weapons.defs[weapon].slot > best_slot:
			best = weapon
			best_slot = weapons.defs[weapon].slot
	if best != &"":
		weapons.select(best, player)
	if wards.selected == &"" and not player.wards.is_empty():
		wards.selected = player.wards[0]


## Sets the difficulty for everything that reads it: damage taken, creature projectile
## speed, ward cost, the limewash floor and which spawns the encounters let through. The
## run remembers the lowest level played, for the level record (docs/gdd.md "Difficulty").
func apply_difficulty(def: DifficultyDef) -> void:
	difficulty = def
	roster.damage_factor = def.damage_taken
	projectiles.creature_speed_factor = def.projectile_speed
	wards.cost_factor = def.limewash_cost
	player.limewash_floor_refill = def.limewash_floor
	director.difficulty = def.level
	run.difficulty = def.level
	run.lowest_difficulty = mini(run.lowest_difficulty, def.level)


## Damage from creature attacks this tick, after the difficulty factor.
func hurt_player(amount: float) -> float:
	return player.take_damage(amount)
