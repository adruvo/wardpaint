class_name RunCarry
extends RefCounted
## What a finished campaign level hands to the next one (docs/architecture.md "run"): the
## painter's weapons, wards, ammunition, limewash and armour, health back to at least 100,
## no keys (they open doors of one level only). It is saved as the run's checkpoint at the
## next level's start, so a player who quits between levels continues there.

const START: StringName = &"start"


## The "run" entry of the save after finishing a level; empty when the story ends there.
static func next_run(campaign: Campaign, run: RunState, player: PlayerState) -> Dictionary:
	var next: StringName = campaign.following(run.level_id)
	if next == &"":
		return {}
	var kit: PlayerState = PlayerState.new()
	kit.restore(player.snapshot())
	kit.health = maxf(kit.health, PlayerState.MAX_HEALTH)
	kit.keys.clear()
	var entry: RunState = RunState.new(next)
	entry.checkpoint = START
	entry.difficulty = run.difficulty
	entry.lowest_difficulty = run.difficulty
	return entry.checkpoint_data(kit)


## Whether a run entry starts its level from the beginning (where the loadout applies).
static func at_start(checkpoint: StringName) -> bool:
	return checkpoint == &"" or checkpoint == START
