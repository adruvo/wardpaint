extends GdUnitTestSuite
## Achievement conditions, the stat tally, the service that unlocks and stores them and the
## achievement content (docs/release.md "Achievements and stats").

var _toasts: Array[String] = []


func before_test() -> void:
	_toasts = []
	TranslationServer.set_locale("en")


func _chapter(number: int, levels: Array[StringName]) -> ChapterDef:
	var chapter: ChapterDef = ChapterDef.new()
	chapter.number = number
	chapter.levels = levels
	return chapter


func _def(kind: AchievementDef.Kind) -> AchievementDef:
	var def: AchievementDef = AchievementDef.new()
	def.id = "TEST_%d" % kind
	def.name_key = "ACH_LAST_LANTERN_NAME"
	def.kind = kind
	return def


func _facts(run: RunState = null, finished: bool = true) -> AchievementFacts:
	var facts: AchievementFacts = AchievementFacts.new()
	facts.chapters = [_chapter(1, [&"a", &"boss"])]
	facts.run = run
	facts.finished = finished
	return facts


func _finished_record(difficulty: int) -> Dictionary:
	return {"finished": true, "best_difficulty": difficulty}


func test_level_finished_only_in_the_campaign() -> void:
	var def: AchievementDef = _def(AchievementDef.Kind.LEVEL_FINISHED)
	def.level = &"a"
	assert_bool(AchievementRules.earned(def, _facts(RunState.new(&"a")))).is_true()
	assert_bool(AchievementRules.earned(def, _facts(RunState.new(&"a"), false))).is_false()
	assert_bool(AchievementRules.earned(def, _facts(RunState.new(&"a", true)))).is_false()
	assert_bool(AchievementRules.earned(def, _facts(RunState.new(&"boss")))).is_false()
	assert_bool(AchievementRules.earned(def, _facts(null))).is_false()


func test_chapter_finished_needs_every_level_on_the_difficulty() -> void:
	var def: AchievementDef = _def(AchievementDef.Kind.CHAPTER_FINISHED)
	def.chapter = 1
	def.difficulty = 2
	var facts: AchievementFacts = _facts(null, false)
	facts.records = {"a": _finished_record(3), "boss": _finished_record(1)}
	assert_bool(AchievementRules.earned(def, facts)).is_false()
	facts.records["boss"] = _finished_record(2.0)
	assert_bool(AchievementRules.earned(def, facts)).is_true()
	facts.records["a"] = {"finished": false, "best_difficulty": 3}
	assert_bool(AchievementRules.earned(def, facts)).is_false()
	def.chapter = 9
	assert_bool(AchievementRules.earned(def, facts)).is_false()


func test_chapter_secrets_and_par_need_the_flag_everywhere() -> void:
	for kind: AchievementDef.Kind in [
		AchievementDef.Kind.CHAPTER_SECRETS, AchievementDef.Kind.CHAPTER_PAR
	]:
		var def: AchievementDef = _def(kind)
		def.chapter = 1
		var key: String = (
			"all_secrets" if kind == AchievementDef.Kind.CHAPTER_SECRETS else "par_beaten"
		)
		var facts: AchievementFacts = _facts(null, false)
		facts.records = {"a": {key: true}, "boss": {}}
		assert_bool(AchievementRules.earned(def, facts)).is_false()
		facts.records["boss"] = {key: true}
		assert_bool(AchievementRules.earned(def, facts)).is_true()


func test_all_sketches_skips_boss_arenas() -> void:
	var def: AchievementDef = _def(AchievementDef.Kind.ALL_SKETCHES)
	var facts: AchievementFacts = _facts(null, false)
	facts.chapters.append(_chapter(2, [&"b", &"c", &"boss_two"]))
	facts.records = {"a": {"sketch": true}, "b": {"sketch": true}}
	assert_bool(AchievementRules.earned(def, facts)).is_false()
	facts.records["c"] = {"sketch": true}
	assert_bool(AchievementRules.earned(def, facts)).is_true()
	facts.chapters = []
	assert_bool(AchievementRules.earned(def, facts)).is_false()


func test_boss_untouched_by_its_signature_attack() -> void:
	var def: AchievementDef = _def(AchievementDef.Kind.BOSS_UNTOUCHED)
	def.level = &"boss"
	def.attack = &"bell_curse"
	var run: RunState = RunState.new(&"boss")
	run.took_attack(&"claw")
	assert_bool(AchievementRules.earned(def, _facts(run))).is_true()
	run.took_attack(&"bell_curse")
	assert_bool(AchievementRules.earned(def, _facts(run))).is_false()


func test_stat_at_least() -> void:
	var def: AchievementDef = _def(AchievementDef.Kind.STAT_AT_LEAST)
	def.stat = StatTally.CREATURES_BURNED
	def.amount = 100
	var facts: AchievementFacts = _facts(null, false)
	facts.stats[StatTally.CREATURES_BURNED] = 99
	assert_bool(AchievementRules.earned(def, facts)).is_false()
	facts.stats[StatTally.CREATURES_BURNED] = 100
	assert_bool(AchievementRules.earned(def, facts)).is_true()
	def.amount = 0
	assert_bool(AchievementRules.earned(def, facts)).is_false()


func test_finish_without_each_count() -> void:
	var def: AchievementDef = _def(AchievementDef.Kind.FINISH_WITHOUT)
	var run: RunState = RunState.new(&"a")
	run.remember(run.weapons_used, &"axe")
	for count: AchievementDef.Count in [
		AchievementDef.Count.WARDS_PAINTED,
		AchievementDef.Count.OTHER_WEAPONS,
		AchievementDef.Count.DEATHS
	]:
		def.count = count
		assert_bool(AchievementRules.earned(def, _facts(run))).is_true()
	run.wards_painted = 1
	run.remember(run.weapons_used, &"shotgun")
	run.deaths = 2
	for count: AchievementDef.Count in [
		AchievementDef.Count.WARDS_PAINTED,
		AchievementDef.Count.OTHER_WEAPONS,
		AchievementDef.Count.DEATHS
	]:
		def.count = count
		assert_bool(AchievementRules.earned(def, _facts(run))).is_false()
	assert_int(AchievementRules.count_of(AchievementDef.Count.OTHER_WEAPONS, run)).is_equal(1)


func test_trial_achievements() -> void:
	var finished: AchievementDef = _def(AchievementDef.Kind.TRIAL_FINISHED)
	var ghost: AchievementDef = _def(AchievementDef.Kind.TRIAL_BEAT_GHOST)
	var facts: AchievementFacts = _facts(RunState.new(&"a", true))
	assert_bool(AchievementRules.earned(finished, facts)).is_true()
	assert_bool(AchievementRules.earned(ghost, facts)).is_false()
	facts.beat_ghost = true
	assert_bool(AchievementRules.earned(ghost, facts)).is_true()
	facts.run = RunState.new(&"a")
	assert_bool(AchievementRules.earned(finished, facts)).is_false()
	var defs: Array[AchievementDef] = [finished, ghost]
	assert_array(Array(AchievementRules.earned_ids(defs, facts))).is_empty()


func test_stat_tally_counts_known_stats_and_empties_on_take() -> void:
	var tally: StatTally = StatTally.new()
	tally.add(StatTally.CREATURES_SLAIN)
	tally.add(StatTally.CREATURES_SLAIN, 2)
	tally.add(StatTally.DEATHS, 0)
	assert_int(tally.pending(StatTally.CREATURES_SLAIN)).is_equal(3)
	var taken: Dictionary[String, int] = tally.take()
	assert_dict(taken).is_equal({StatTally.CREATURES_SLAIN: 3})
	assert_dict(tally.take()).is_empty()


func test_service_sends_stats_unlocks_once_and_toasts_offline() -> void:
	var backend: NullBackend = NullBackend.new()
	backend.initialize()
	var burn: AchievementDef = _def(AchievementDef.Kind.STAT_AT_LEAST)
	burn.stat = StatTally.CREATURES_BURNED
	burn.amount = 3
	var service: AchievementService = AchievementService.new(backend, [burn], [])
	var toast: Callable = func(text: String) -> void: _toasts.append(text)
	Events.toast_requested.connect(toast)
	var tally: StatTally = StatTally.new()
	tally.add(StatTally.CREATURES_BURNED, 2)
	assert_array(Array(service.settle(tally, {}, null, false))).is_empty()
	tally.add(StatTally.CREATURES_BURNED)
	assert_array(Array(service.settle(tally, {}, null, false))).is_equal([burn.id])
	assert_int(backend.get_stat_int(StatTally.CREATURES_BURNED)).is_equal(3)
	assert_bool(backend.is_achievement_unlocked(burn.id)).is_true()
	tally.add(StatTally.CREATURES_BURNED)
	assert_array(Array(service.settle(tally, {}, null, false))).is_empty()
	Events.toast_requested.disconnect(toast)
	assert_int(_toasts.size()).is_equal(1)
	assert_str(_toasts[0]).contains(tr("ACH_LAST_LANTERN_NAME"))


func test_service_leaves_the_popup_to_steam() -> void:
	var steam: FakeSteam = FakeSteam.new()
	var backend: SteamBackend = SteamBackend.new(steam, 480)
	backend.initialize()
	var def: AchievementDef = _def(AchievementDef.Kind.TRIAL_FINISHED)
	var service: AchievementService = AchievementService.new(backend, [def], [])
	var toast: Callable = func(text: String) -> void: _toasts.append(text)
	Events.toast_requested.connect(toast)
	var unlocked: PackedStringArray = service.settle(
		StatTally.new(), {}, RunState.new(&"a", true), true
	)
	Events.toast_requested.disconnect(toast)
	assert_array(Array(unlocked)).is_equal([def.id])
	assert_bool(steam.achievements.get(def.id, false)).is_true()
	assert_array(_toasts).is_empty()


func test_content_has_thirty_achievements_with_texts() -> void:
	var defs: Array[AchievementDef] = ContentLibrary.achievements()
	assert_int(defs.size()).is_equal(30)
	var ids: Dictionary[String, bool] = {}
	for def: AchievementDef in defs:
		assert_bool(ids.has(def.id)).override_failure_message(def.id).is_false()
		ids[def.id] = true
		assert_str(def.id).starts_with("ACH_")
		for key: String in [def.name_key, def.description_key]:
			for locale: String in ["en", "sk"]:
				TranslationServer.set_locale(locale)
				assert_str(tr(key)).override_failure_message(key + " " + locale).is_not_equal(key)
	TranslationServer.set_locale("en")


func test_content_achievements_point_at_real_chapters_levels_and_stats() -> void:
	var chapters: Array[ChapterDef] = ContentLibrary.chapters()
	assert_int(chapters.size()).is_equal(3)
	var levels: Array[StringName] = []
	for chapter: ChapterDef in chapters:
		assert_int(chapter.level_name_keys.size()).is_equal(chapter.levels.size())
		levels.append_array(chapter.levels)
	for def: AchievementDef in ContentLibrary.achievements():
		match def.kind:
			AchievementDef.Kind.LEVEL_FINISHED, AchievementDef.Kind.BOSS_UNTOUCHED:
				assert_array(levels).contains([def.level])
			AchievementDef.Kind.CHAPTER_FINISHED, AchievementDef.Kind.CHAPTER_SECRETS:
				assert_int(def.chapter).is_between(1, 3)
			AchievementDef.Kind.STAT_AT_LEAST:
				assert_array(Array(StatTally.ALL)).contains([def.stat])
	assert_int(ContentLibrary.chapter_of(&"last_lantern").number).is_equal(1)
	assert_object(ContentLibrary.chapter_of(&"arena")).is_null()


func test_run_tally_counts_from_the_rules_signals() -> void:
	var session: Session = Session.new(&"arena", 3, {})
	var wolf: CreatureState = session.roster.spawn(&"wolf", Vector3.ZERO, Vector3.FORWARD)
	var loop: GameLoop = auto_free(GameLoop.new())
	var flow: LevelFlow = auto_free(LevelFlow.new())
	var counter: RunTally = auto_free(RunTally.new())
	counter.bind(loop, flow, session)
	var ward: Ward = Ward.new()
	loop.ward_happened.emit(WardEvent.make(WardEvent.Kind.STARTED, ward))
	loop.ward_happened.emit(WardEvent.make(WardEvent.Kind.IGNITED, ward))
	loop.creature_happened.emit(CreatureEvent.make(CreatureEvent.Kind.HIT_PLAYER, wolf.id))
	loop.creature_happened.emit(CreatureEvent.make(CreatureEvent.Kind.DIED, wolf.id))
	var axes: Array[HitInfo] = []
	loop.weapon_fired.emit(
		WeaponEvent.make(WeaponEvent.Kind.SWING, session.weapons.defs[&"axe"]), axes
	)
	loop.weapon_fired.emit(
		WeaponEvent.make(WeaponEvent.Kind.SHOT, session.weapons.defs[&"shotgun"]), axes
	)
	loop.player_died.emit()
	flow.secret_found.emit(&"s1", Vector3.ZERO)
	var run: RunState = session.run
	assert_int(run.wards_painted).is_equal(1)
	assert_int(run.burned).is_equal(1)
	assert_int(run.attacks_taken.get(wolf.def.first_attack().id, 0)).is_equal(1)
	assert_array(run.weapons_used).contains_exactly([&"axe", &"shotgun"])
	var taken: Dictionary[String, int] = counter.tally.take()
	(
		assert_dict(taken)
		. is_equal(
			{
				StatTally.WARDS_PAINTED: 1,
				StatTally.CREATURES_BURNED: 1,
				StatTally.CREATURES_SLAIN: 1,
				StatTally.DEATHS: 1,
				StatTally.SECRETS_FOUND: 1,
			}
		)
	)
