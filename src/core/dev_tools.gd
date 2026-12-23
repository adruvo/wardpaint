class_name DevTools
extends RefCounted
## Starts development tools from user command line arguments (after "--"):
##   --autoplay=smoke   scripted visual playtest with screenshots (tools/autoplay.gd)
##   --bench=2000       performance bench with N pooled objects (tools/bench.gd)
##   --bot=1            bot playthrough of level 1 or of a level file (tools/bot.gd)
##   --e2e              end-to-end run from the menu through level 1 (tools/e2e.gd)
##   --level-bench=deck level 1 bench at a quality preset (tools/level_bench.gd)
##   --creature-bench=deck  the same with every creature kind (tools/creature_bench.gd)
##   --trailer=PATH     a level played by the bot for the trailer (tools/trailer_record.gd)
##   --store-art        key art and capsules for the store page (tools/store_art.gd)
## The tools folder is not in release exports, so those ignore these arguments.

const TOOLS: Dictionary[String, String] = {
	"--autoplay": "res://tools/autoplay.gd",
	"--bench": "res://tools/bench.gd",
	"--bot": "res://tools/bot.gd",
	"--e2e": "res://tools/e2e.gd",
	"--level-bench": "res://tools/level_bench.gd",
	"--creature-bench": "res://tools/creature_bench.gd",
	"--trailer": "res://tools/trailer_record.gd",
	"--store-art": "res://tools/store_art.gd",
}

## Tests set this so a window that loses focus does not open the pause menu mid-test.
static var force_automated: bool = false


## Value of "--name=value" in the arguments, "" when absent. "--name" alone gives "1".
static func argument(arguments: PackedStringArray, name: String) -> String:
	for raw: String in arguments:
		if raw == name:
			return "1"
		if raw.begins_with(name + "="):
			return raw.substr(name.length() + 1)
	return ""


## Arguments after "--".
static func user_arguments() -> PackedStringArray:
	return OS.get_cmdline_user_args()


## True when a script drives the game instead of a player: a dev tool from the command
## line, or a test that set force_automated. The game then does not pause itself when
## the window loses focus.
static func is_automated() -> bool:
	if force_automated:
		return true
	var arguments: PackedStringArray = user_arguments()
	for flag: String in TOOLS:
		if not argument(arguments, flag).is_empty():
			return true
	return false


static func attach_if_requested(host: Node) -> void:
	var arguments: PackedStringArray = user_arguments()
	for flag: String in TOOLS:
		var value: String = argument(arguments, flag)
		if value.is_empty() or not ResourceLoader.exists(TOOLS[flag]):
			continue
		var script: GDScript = load(TOOLS[flag])
		var tool_node: Node = script.new()
		tool_node.set("argument", value)
		host.add_child.call_deferred(tool_node)


## Before a tool quits: the audio server drops the streams of stopped players only on its
## next mix, which runs in real time. A tool running at a fixed frame rate can reach quit()
## before that and the engine reports the streams as leaked, so wait for two mixes.
static func settle_audio(tree: SceneTree) -> void:
	await tree.process_frame
	OS.delay_msec(60)
	await tree.process_frame
