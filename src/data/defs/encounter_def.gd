class_name EncounterDef
extends Resource
## A fight of one arena, started by a trigger of the level.

@export var id: StringName = &""
@export var waves: Array[WaveDef] = []


func spawn_count() -> int:
	var count: int = 0
	for wave: WaveDef in waves:
		count += wave.spawns.size()
	return count
