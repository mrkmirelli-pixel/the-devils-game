extends SceneTree
const Lang := preload("res://scripts/lang.gd")
func _init() -> void:
	Lang.setup()
	var bad := 0
	var t: Dictionary = Lang.load_table()
	for l in Lang.LANGS:
		var c: String = l[0]
		if c == "en": continue
		TranslationServer.set_locale(c)
		var a := TranslationServer.translate("Settings")
		var n: int = (t[c] as Dictionary).size()
		if a == "Settings" or n != 399: bad += 1
		print(c, " ", a, " n=", n)
	var F := load("res://fonts/Inter.woff2") as Font
	F.fallbacks = [load("res://fonts/NotoSans.ttf"), load("res://fonts/DroidSansFallback.ttf"), load("res://fonts/NotoSansGeorgian-Regular.ttf")]
	for ch in ["日", "한", "简", "ქ", "Ж"]:
		if not F.has_char(ch.unicode_at(0)) and not F.fallbacks.any(func(f): return (f as Font).has_char(ch.unicode_at(0))): bad += 1; print("missing ", ch)
	for c in ["ja", "ka", "de"]:
		TranslationServer.set_locale(c)
		var tt := TranslationServer.translate("Gradation.")
		print(c, " ", tt)
		if tt == "Gradation.": bad += 1
	print("lang bad=", bad)
	quit()
