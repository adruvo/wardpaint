extends "res://tools/level_bench.gd"
## The "all creatures" bench (docs/plan.md milestone 2): the level bench in the pasture with
## every creature kind of the game in the ring at once, in turn (bubák, wolf, bludička,
## striga, mora, vodník, alpha wolf and any added later, in content order), topped up as
## the shotgun kills them. Wolves and alphas come in packs. Same measurement and report.
##
## Run: tools\creature_bench.cmd [deck|low|medium|high|ultra] [WxH] [kind,kind]
## The optional third argument keeps only the named kinds, to find which one costs.

var _kinds: Array[StringName] = []
var _pack_kinds: Array[StringName] = []


func _kind_for(index: int) -> StringName:
	if _kinds.is_empty():
		var only: PackedStringArray = (
			DevTools.argument(DevTools.user_arguments(), "--bench-kinds").split(",", false)
		)
		for def: CreatureDef in ContentLibrary.creatures():
			if not only.is_empty() and not only.has(String(def.id)):
				continue
			_kinds.append(def.id)
			if def.brain == CreatureDef.BrainKind.PACK_HUNTER:
				_pack_kinds.append(def.id)
	if _kinds.is_empty():
		push_error("BENCH: no creature kind matches --bench-kinds, using the bubák")
		_kinds.append(&"bubak")
	return _kinds[index % _kinds.size()]


func _packs(kind: StringName) -> bool:
	return _pack_kinds.has(kind)


func _scene() -> String:
	return "level 1 pasture, every creature kind"


func _csv_name() -> String:
	return "all_creatures_" + argument
