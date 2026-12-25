## Language support: the list of languages, the saved choice, and the translations. Source text in the game is English,
## so tr("English text") (and every Label or Button text, which Godot translates by itself) looks up data/ui_tr.json.
extends RefCounted
const PATH := "user://lang.cfg"
const JSON_PATH := "res://data/ui_tr.json"
const ENG_PATH := "res://data/eng_tr.json"  ## game titles and intro blurbs of the 40 engines
const RULES_PATH := "res://data/rules_tr.json"  ## RULES paragraphs, translated game by game
const LANGS := [["en", "English"], ["ja", "日本語"], ["ko", "한국어"], ["es", "Español"], ["fr", "Français"],
	["de", "Deutsch"], ["ru", "Русский"], ["ka", "ქართული"], ["zh_CN", "简体中文"]]
static var cur := "en"
static var _ready_ := false

static func saved() -> String:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK: return ""
	return str(cf.get_value("lang", "code", ""))

static func has_saved() -> bool: return saved() != ""

## load the translation table once and apply the saved locale (English when nothing is saved)
static func setup() -> void:
	if not _ready_:
		_ready_ = true
		var tr_ := load_table()
		for code in tr_:
			var t := Translation.new()
			t.locale = code
			for k in tr_[code]: t.add_message(k, tr_[code][k])
			TranslationServer.add_translation(t)
	var s := saved()
	set_lang(s if s != "" else "en", false)

## {locale: {english: translated}}
static func load_table() -> Dictionary:
	var out := {}
	for path in [JSON_PATH, ENG_PATH, RULES_PATH]:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null: continue
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) != TYPE_DICTIONARY: continue
		for k in d:
			for code in d[k]:
				if not out.has(code): out[code] = {}
				out[code][k] = d[k][code]
	return out

static func set_lang(code: String, save: bool = true) -> void:
	cur = code
	TranslationServer.set_locale(code)
	if save:
		var cf := ConfigFile.new()
		cf.set_value("lang", "code", code)
		cf.save(PATH)
