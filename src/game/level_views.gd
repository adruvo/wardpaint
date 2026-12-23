class_name LevelViews
extends Node
## Builds the presentation of a level around the runner: view model, sounds and captions,
## impact bursts, the ward renderer, music layers, wind, and the hub that wires the rules'
## signals to them. Also shows the death veil and makes the results card.

var cues: AudioCues
var effects: ImpactEffects
var wards: WardRenderer
var music: MusicDirector
var view_model: ViewModelRig
var feedback: FeedbackHub
var combat: CombatFeedback
var projectiles: ProjectileView
var patches: SlowPatchView

var _runner: LevelRunner
var _veil: ColorRect
var _veil_text: Label


func build(runner: LevelRunner) -> void:
	_runner = runner
	view_model = ViewModelRig.new()
	runner.rig.camera.add_child(view_model)
	view_model.bind(runner.session, runner.player.motor, runner.sampler)
	cues = AudioCues.new()
	runner.add_child(cues)
	cues.listener = runner.rig.camera
	effects = ImpactEffects.new()
	runner.add_child(effects)
	wards = WardRenderer.new()
	wards.session = runner.session
	wards.loop = runner.loop
	wards.eye = runner.rig.camera
	runner.add_child(wards)
	music = MusicDirector.new()
	add_child(music)
	music.start()
	cues.ambience(&"wind", -14.0)
	var snow: SnowFall = SnowFall.new()
	snow.target = runner.rig.camera
	runner.add_child(snow)
	runner.hud.bind(runner.session, runner.rig.camera)
	var wheel: WeaponWheelView = WeaponWheelView.new()
	runner.hud.add_child(wheel)
	wheel.bind(runner.session, runner.sampler)
	feedback = FeedbackHub.new()
	feedback.cues = cues
	feedback.effects = effects
	feedback.rig = runner.rig
	feedback.view_model = view_model
	feedback.wards = wards
	feedback.hud = runner.hud
	add_child(feedback)
	feedback.bind(runner.loop, runner.flow)
	_build_combat(runner)
	_build_veil()


func _process(_delta: float) -> void:
	if _runner != null:
		music.intensity = _runner.session.director.intensity


func _build_combat(runner: LevelRunner) -> void:
	projectiles = ProjectileView.new()
	projectiles.session = runner.session
	runner.add_child(projectiles)
	var trails: ShotTrail = ShotTrail.new()
	runner.add_child(trails)
	patches = SlowPatchView.new()
	patches.session = runner.session
	runner.add_child(patches)
	var creature_shots: CreatureShotFeedback = CreatureShotFeedback.new()
	creature_shots.cues = cues
	creature_shots.effects = effects
	add_child(creature_shots)
	combat = CombatFeedback.new()
	combat.cues = cues
	combat.effects = effects
	combat.rig = runner.rig
	combat.view_model = view_model
	combat.projectiles = projectiles
	combat.trails = trails
	combat.hud = runner.hud
	combat.creature_shots = creature_shots
	add_child(combat)
	combat.bind(runner.loop)


## Clears the wards' visuals and everything drawn in flight (checkpoint restart).
func clear_wards() -> void:
	wards.clear()
	projectiles.clear()
	patches.clear()


## The screen goes dark red and says so; the runner restarts after the given seconds.
func death_veil(seconds: float) -> void:
	_veil.visible = true
	_veil.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(_veil, "modulate:a", 1.0, seconds * 0.6)
	tween.tween_interval(seconds * 0.3)
	tween.tween_property(_veil, "modulate:a", 0.0, seconds * 0.1)
	tween.tween_callback(func() -> void: _veil.visible = false)


func results(run: RunState, par_ms: int, new_best: bool, record: Dictionary) -> ResultsCard:
	music.stop()
	cues.own(&"level_exit")
	var card: ResultsCard = ResultsCard.new()
	card.title_key = _runner.data.name_key
	card.new_best = new_best
	card.stamped = (
		record.get("par_beaten", false) == true or record.get("all_secrets", false) == true
	)
	var best: int = int(LevelData.num(record, "best_time_ms", 0.0))
	card.rows = [
		["RESULTS_TIME", RunClock.format(run.elapsed_ms()) + ("  *" if new_best else "")],
		["RESULTS_BEST", RunClock.format(best)],
		["RESULTS_PAR", RunClock.format(par_ms) if par_ms > 0 else "-"],
		["RESULTS_KILLS", "%d / %d" % [run.kills, run.creatures_met]],
		["RESULTS_SECRETS", "%d / %d" % [run.secrets.size(), LevelRunner.SECRET_TOTAL]],
		["RESULTS_SKETCH", tr("RESULTS_YES") if run.sketch else tr("RESULTS_NO")],
		["RESULTS_DEATHS", str(run.deaths)],
		["RESULTS_DIFFICULTY", tr(_played_difficulty(run).name_key)],
	]
	return card


## The easiest difficulty played in the run, the one the record counts.
static func _played_difficulty(run: RunState) -> DifficultyDef:
	var level: int = mini(run.lowest_difficulty, run.difficulty)
	return Difficulty.by_level(level as DifficultyDef.Level)


func _build_veil() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	_veil = ColorRect.new()
	_veil.color = Color(0.18, 0.02, 0.03, 0.85)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	layer.add_child(_veil)
	_veil_text = Label.new()
	_veil_text.text = "DEATH_TEXT"
	_veil_text.theme_type_variation = &"TitleLabel"
	_veil_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_veil_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_veil_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_veil_text.grow_vertical = Control.GROW_DIRECTION_BOTH
	_veil.add_child(_veil_text)
