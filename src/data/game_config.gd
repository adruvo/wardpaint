class_name GameConfig
extends RefCounted
## The one place for ids that are fixed by Steamworks.

## Used for file names and logs. Lower snake case.
const GAME_ID: String = "wardpaint"

## Steam app id of the full game. 480 is Valve's public test app (Spacewar) until the real
## id exists (docs/release.md).
const STEAM_APP_ID: int = 480

const SUPPORTED_LOCALES: PackedStringArray = ["en", "sk"]


## The version from the project settings ("0.1.0").
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## A version as one number for leaderboard details: 1.2.3 is 10203.
static func build_number(text: String) -> int:
	var parts: PackedStringArray = text.split(".")
	var number: int = 0
	for index: int in 3:
		var part: String = parts[index] if index < parts.size() else "0"
		number = number * 100 + clampi(part.to_int(), 0, 99)
	return number
