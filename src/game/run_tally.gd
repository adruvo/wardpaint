class_name RunTally
extends Node
## Counts what the achievements and the Steam stats ask about a run from the rules'
## signals: creatures slain and set burning, wards painted, the weapons that attacked,
## secrets, deaths and the player hits by attack id. Counts only; the rules decide.

var session: Session
var tally: StatTally = StatTally.new()


func bind(loop: GameLoop, flow: LevelFlow, level_session: Session) -> void:
	session = level_session
	loop.creature_happened.connect(_on_creature)
	loop.ward_happened.connect(_on_ward)
	loop.weapon_fired.connect(_on_weapon)
	loop.player_died.connect(func() -> void: tally.add(StatTally.DEATHS))
	flow.secret_found.connect(
		func(_secret: StringName, _where: Vector3) -> void: tally.add(StatTally.SECRETS_FOUND)
	)


func _on_creature(event: CreatureEvent) -> void:
	match event.kind:
		CreatureEvent.Kind.DIED:
			tally.add(StatTally.CREATURES_SLAIN)
		CreatureEvent.Kind.HIT_PLAYER:
			var creature: CreatureState = session.roster.by_id(event.creature_id)
			if creature != null and creature.def.first_attack() != null:
				session.run.took_attack(creature.def.first_attack().id)


func _on_ward(event: WardEvent) -> void:
	match event.kind:
		WardEvent.Kind.STARTED:
			session.run.wards_painted += 1
			tally.add(StatTally.WARDS_PAINTED)
		WardEvent.Kind.IGNITED:
			session.run.burned += 1
			tally.add(StatTally.CREATURES_BURNED)


func _on_weapon(event: WeaponEvent, _impacts: Array[HitInfo]) -> void:
	var attacked: bool = event.kind == WeaponEvent.Kind.SHOT or event.kind == WeaponEvent.Kind.SWING
	if attacked and event.weapon != null:
		session.run.remember(session.run.weapons_used, event.weapon.id)
