class_name SpawnDef
extends Resource
## One creature of a wave: which kind, at which marker of the level scene, in which pack.

@export var creature: StringName = &""
@export var marker: StringName = &""
## Creatures with the same pack key hunt together (wolves).
@export var pack: StringName = &""
## Seconds after the wave starts.
@export var delay: float = 0.0
## Spawned already hunting the player instead of idle.
@export var alerted: bool = true
