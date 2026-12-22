class_name OrnamentLibrary
extends RefCounted
## Reads content/ornament/motifs.json: which atlas cell holds which motif, and whether a
## motif is a band that repeats along an edge.

const INDEX: String = "res://content/ornament/motifs.json"


static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var file: FileAccess = FileAccess.open(INDEX, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s: %s" % [INDEX, error_string(FileAccess.get_open_error())])
		return result
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Broken ornament index %s" % INDEX)
		return result
	var index: Dictionary = parsed
	var motifs: Variant = index.get("motifs", [])
	if motifs is Array:
		var items: Array = motifs
		for item: Variant in items:
			if item is Dictionary:
				result.append(item)
	return result


## Motif id to atlas cell.
static func cells() -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for entry: Dictionary in entries():
		var cell: float = entry.get("cell", 0)
		result[StringName(str(entry.get("id", "")))] = int(cell)
	return result


## Ids of one kind: "motif" (a centred figure) or "band" (repeats along an edge).
static func ids_of_kind(kind: String) -> Array[StringName]:
	var result: Array[StringName] = []
	for entry: Dictionary in entries():
		if entry.get("kind", "") == kind and entry.get("ward", false) != true:
			result.append(StringName(str(entry.get("id", ""))))
	return result
