extends SceneTree
## Writes the rich presence localisation files for Steamworks (ci/steam/rich_presence_*.vdf)
## from locale/strings.csv. Run after changing a PRESENCE_ or LEVEL_ text, then upload the
## files in Steamworks > Rich Presence. test/unit/rich_presence_test.gd fails when a
## committed file and the texts drift apart.
##
## Run: tools\rich_presence_tokens.cmd

const OUT: String = "res://ci/steam/rich_presence_%s.vdf"


func _init() -> void:
	var levels: Dictionary[String, String] = RichPresence.level_names()
	for locale: String in PresenceTokens.STEAM_LANGUAGES:
		var path: String = OUT % PresenceTokens.STEAM_LANGUAGES[locale]
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write %s" % path)
			quit(1)
			return
		file.store_string(PresenceTokens.vdf(locale, PresenceTokens.texts_of(locale), levels))
		file.close()
		print("Wrote %s" % path)
	quit(0)
