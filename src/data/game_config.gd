class_name GameConfig
extends RefCounted
## The one place for ids that are fixed by Steamworks.

## Used for file names and logs. Lower snake case.
const GAME_ID: String = "wardpaint"

## Steam app id of the full game. 480 is Valve's public test app (Spacewar) until the real
## id exists (docs/release.md).
const STEAM_APP_ID: int = 480

const SUPPORTED_LOCALES: PackedStringArray = ["en", "sk"]
