extends SceneTree
# opens the rulebook on a live v8 match and turns every page
func _initialize() -> void:
	var G = root.get_node("G")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	G.new_game(7)
	G.v8_start("market"); await create_timer(0.5).timeout; G.intro_end()
	var ui = null
	for c in m.get_children():
		if c.has_method("open_book"): ui = c
	if ui == null:
		for c in root.get_children():
			if c.has_method("open_book"): ui = c
	print("UI found=", ui != null, " stage=", G.S.stage)
	ui.open_book(true)
	var n: int = ui.bk_pages.size()
	for i in n + 1:
		ui._bk_turn(1)
	for i in n + 1:
		ui._bk_turn(-1)
	print("BOOKUI pages=", n, " ok=", n > 3)
	quit()
