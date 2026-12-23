class_name PresenceTokens
extends RefCounted
## The rich presence localisation file Steamworks takes for one language (Steamworks >
## Rich Presence), made from the game's own texts so the two never drift apart. A
## "{chapter}" in a text becomes Steam's "%chapter%", a "{level}" the level's own token.

const STEAM_LANGUAGES: Dictionary[String, String] = {"en": "english", "sk": "slovak"}
const LINES: Dictionary[String, String] = {
	"#Menu": "PRESENCE_MENU",
	"#Campaign": "PRESENCE_CAMPAIGN",
	"#TimeTrial": "PRESENCE_TIME_TRIAL",
	"#Level": "PRESENCE_LEVEL",
}

const STRINGS: String = "res://locale/strings.csv"


## The texts of one language from the translation table: key to text.
static func texts_of(locale: String, path: String = STRINGS) -> Dictionary:
	var result: Dictionary = {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s" % path)
		return result
	var header: PackedStringArray = file.get_csv_line()
	var column: int = header.find(locale)
	if column < 1:
		push_error("%s has no column %s" % [path, locale])
		return result
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() > column:
			result[row[0]] = row[column]
	return result


## texts maps translation keys to the text in this language; levels maps level ids to
## their name keys.
static func vdf(locale: String, texts: Dictionary, levels: Dictionary[String, String]) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append('"lang"')
	lines.append("{")
	lines.append('\t"Language"\t"%s"' % STEAM_LANGUAGES.get(locale, locale))
	lines.append('\t"Tokens"')
	lines.append("\t{")
	for token: String in LINES:
		var text: String = str(texts.get(LINES[token], ""))
		text = text.replace("{chapter}", "%chapter%").replace("{level}", "{#Level_%level%}")
		lines.append('\t\t"%s"\t"%s"' % [token, text])
	var ids: Array = levels.keys()
	ids.sort()
	for id: Variant in ids:
		lines.append('\t\t"#Level_%s"\t"%s"' % [id, str(texts.get(levels[str(id)], ""))])
	lines.append("\t}")
	lines.append("}")
	return "\n".join(lines) + "\n"
