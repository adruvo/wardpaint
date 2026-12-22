extends GdUnitTestSuite
## Session: one level attempt built from content. Reset starts over with a new seed,
## restore returns to a checkpoint with finished encounters kept finished, and creature
## damage reaches the player after the difficulty factor and armour.

const LEVEL: StringName = &"c1_l1"

var _markers: Dictionary[StringName, Vector3] = {&"gate": Vector3(0, 0, -20)}
var _query: GridWorldQuery


func before_test() -> void:
	_query = GridWorldQuery.new()


func _session(seed_value: int = 4) -> Session:
	return Session.new(LEVEL, seed_value, _markers)


func _yard() -> EncounterDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.creature = &"bubak"
	spawn.marker = &"gate"
	var wave: WaveDef = WaveDef.new()
	wave.spawns = [spawn]
	var def: EncounterDef = EncounterDef.new()
	def.id = &"yard"
	def.waves = [wave]
	return def


## Steps the creatures of the session until an attack lands; returns the damage of it.
func _first_creature_damage(session: Session) -> float:
	session.roster.spawn(&"bubak", Vector3(0, 0, -1.8), Vector3.BACK, &"", &"", true)
	for tick: int in 300:
		var context: BrainContext = session.roster.step(
			1.0 / 60.0, Vector3.ZERO, Vector3.UP * 1.6, true, _query
		)
		if context.player_damage > 0.0:
			return context.player_damage
	return 0.0


func test_a_new_session_is_a_clean_attempt_of_the_level() -> void:
	var session: Session = _session(4)
	assert_str(String(session.run.level_id)).is_equal("c1_l1")
	assert_bool(session.run.time_trial).is_false()
	assert_int(session.run.elapsed_ms()).is_equal(0)
	assert_float(session.player.health).is_equal(PlayerState.MAX_HEALTH)
	assert_array(session.player.weapons).is_empty()
	assert_str(String(session.weapons.current)).is_equal("")
	assert_int(session.wards.live_count()).is_equal(0)
	assert_array(session.roster.creatures).is_empty()
	assert_object(session.roster.rng).is_same(session.rng)
	assert_bool(session.roster.defs.has(&"bubak")).is_true()
	assert_bool(session.director.any_running()).is_false()
	assert_array(session.director.finished).is_empty()
	assert_int(session.rng.get_seed()).is_equal(4)
	assert_object(session.motor).is_not_null()
	assert_bool(session.pickups.has(&"shotgun")).is_true()


func test_reset_builds_fresh_rule_objects_and_keeps_the_motor() -> void:
	var session: Session = _session(4)
	var motor: PlayerMotor = session.motor
	var player: PlayerState = session.player
	var weapons: WeaponState = session.weapons
	var wards: WardField = session.wards
	var roster: CreatureRoster = session.roster
	var director: EncounterDirector = session.director
	var run: RunState = session.run
	session.player.health = 12.0
	session.run.step(40.0)
	session.reset(9)
	assert_object(session.motor).is_same(motor)
	assert_object(session.player).is_not_same(player)
	assert_object(session.weapons).is_not_same(weapons)
	assert_object(session.wards).is_not_same(wards)
	assert_object(session.roster).is_not_same(roster)
	assert_object(session.director).is_not_same(director)
	assert_object(session.run).is_not_same(run)
	assert_float(session.player.health).is_equal(PlayerState.MAX_HEALTH)
	assert_int(session.run.elapsed_ms()).is_equal(0)
	assert_str(String(session.run.level_id)).is_equal("c1_l1")
	assert_int(session.rng.get_seed()).is_equal(9)
	assert_object(session.roster.rng).is_same(session.rng)


func test_reset_keeps_a_time_trial_a_time_trial_and_a_campaign_run_a_campaign_run() -> void:
	var trial: Session = _session()
	trial.run.time_trial = true
	trial.reset(1)
	assert_bool(trial.run.time_trial).is_true()
	var campaign: Session = _session()
	campaign.reset(1)
	assert_bool(campaign.run.time_trial).is_false()


func test_reset_drops_creatures_and_started_encounters() -> void:
	var session: Session = _session()
	assert_bool(session.director.start(_yard())).is_true()
	session.director.step(0.1, session.roster, Vector3.UP, _query)
	assert_int(session.roster.creatures.size()).is_equal(1)
	session.reset(2)
	assert_array(session.roster.creatures).is_empty()
	assert_bool(session.director.is_running(&"yard")).is_false()
	assert_bool(session.director.start(_yard())).is_true()


func test_the_same_seed_gives_the_same_random_sequence_after_reset() -> void:
	var session: Session = _session(77)
	var first: int = session.rng.next_int()
	session.rng.next_int()
	session.reset(77)
	assert_int(session.rng.next_int()).is_equal(first)


func test_restore_returns_to_the_checkpoint_and_keeps_finished_encounters_finished() -> void:
	var session: Session = _session(4)
	session.run.checkpoint = &"c1_l1_cp1"
	session.run.step(30.0)
	session.run.kills = 4
	session.run.difficulty = 2
	session.run.remember(session.run.finished_encounters, &"yard")
	session.player.health = 55.0
	session.player.give_weapon(&"axe")
	session.player.give_weapon(&"shotgun")
	session.player.give_ward(&"sun")
	var text: String = JSON.stringify(session.run.checkpoint_data(session.player))
	var saved: Dictionary = JSON.parse_string(text)
	session.player.health = 5.0
	session.roster.spawn(&"bubak", Vector3(0, 0, -5), Vector3.BACK)
	session.restore(saved, 21)
	assert_str(String(session.run.checkpoint)).is_equal("c1_l1_cp1")
	assert_int(session.run.elapsed_ms()).is_equal(30000)
	assert_int(session.run.kills).is_equal(4)
	assert_int(session.run.difficulty).is_equal(2)
	assert_float(session.player.health).is_equal(55.0)
	assert_bool(session.director.is_finished(&"yard")).is_true()
	assert_bool(session.director.start(_yard())).is_false()
	assert_array(session.roster.creatures).is_empty()
	assert_int(session.wards.live_count()).is_equal(0)
	assert_str(String(session.weapons.current)).is_equal("shotgun")
	assert_str(String(session.wards.selected)).is_equal("sun")
	assert_int(session.rng.get_seed()).is_equal(21)


func test_restore_without_weapons_or_wards_leaves_the_hands_empty() -> void:
	var session: Session = _session()
	var saved: Dictionary = session.run.checkpoint_data(PlayerState.new())
	session.restore(saved, 3)
	assert_str(String(session.weapons.current)).is_equal("")
	assert_str(String(session.wards.selected)).is_equal("")
	assert_array(session.director.finished).is_empty()


func test_hurt_player_goes_through_armour_and_returns_the_health_lost() -> void:
	var session: Session = _session()
	session.player.armour = 50.0
	assert_float(session.hurt_player(20.0)).is_equal(10.0)
	assert_float(session.player.health).is_equal(90.0)
	assert_float(session.player.armour).is_equal(40.0)
	assert_float(session.hurt_player(0.0)).is_equal(0.0)
	session.player.armour = 0.0
	assert_float(session.hurt_player(500.0)).is_equal(90.0)
	assert_bool(session.player.is_alive()).is_false()
	assert_float(session.hurt_player(10.0)).is_equal(0.0)


func test_creature_damage_is_scaled_by_the_difficulty_factor_before_it_hurts() -> void:
	var gentle: Session = _session()
	gentle.roster.damage_factor = 0.5
	var gentle_damage: float = _first_creature_damage(gentle)
	assert_float(gentle_damage).is_equal(7.5)
	assert_float(gentle.hurt_player(gentle_damage)).is_equal(7.5)
	var hard: Session = _session()
	hard.roster.damage_factor = 2.0
	var hard_damage: float = _first_creature_damage(hard)
	assert_float(hard_damage).is_equal(30.0)
	assert_float(hard.hurt_player(hard_damage)).is_equal(30.0)
	assert_float(hard.player.health).is_equal(70.0)


func test_a_weapon_pickup_puts_the_weapon_in_hand_and_the_sketch_marks_the_run() -> void:
	var session: Session = _session()
	assert_bool(session.take_pickup(&"shotgun")).is_true()
	assert_array(session.player.weapons).contains([&"shotgun"])
	assert_str(String(session.weapons.current)).is_equal("shotgun")
	assert_bool(session.run.sketch).is_false()
	assert_bool(session.take_pickup(&"sketch")).is_true()
	assert_bool(session.run.sketch).is_true()
