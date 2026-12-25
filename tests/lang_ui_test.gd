extends SceneTree
# first-launch language screen: opens, picks Japanese, closes, saves; Settings shows the language button
func _initialize() -> void:
	DirAccess.remove_absolute("user://lang.cfg")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	var ui = null
	for c in m.get_children():
		if c.has_method("open_lang"): ui = c
	var first_open: bool = ui.ov_kind == "lang"
	ui.open_lang(true)
	var Lang = load("res://scripts/lang.gd")
	Lang.set_lang("ja"); ui.close_ov()
	ui.open_settings()
	print("LANGUI first_open=", first_open, " saved=", Lang.saved(), " settings=", ui.ov_kind, " ok=", first_open and Lang.saved() == "ja" and ui.ov_kind == "settings")
	DirAccess.remove_absolute("user://lang.cfg")
	quit()
