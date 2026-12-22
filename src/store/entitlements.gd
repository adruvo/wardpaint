class_name Entitlements
extends RefCounted
## Answers "what may this player use". The only place game code asks about ownership.
##
## Wardpaint is a premium Steam game: buying it is the unlock. The demo is a separate build
## exported with the feature tag "demo" and holds only the demo levels (docs/gdd.md).

const DEMO_FEATURE: String = "demo"

var _demo: bool


func _init(demo: bool) -> void:
	_demo = demo


## True for builds exported with the "demo" feature tag.
static func detect_demo() -> bool:
	return OS.has_feature(DEMO_FEATURE)


func is_demo() -> bool:
	return _demo


func is_full_game() -> bool:
	return not _demo
