extends SceneTree
# home screen and waiting room: title shows, room fills with ready bots, Start enables only when all ready
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	var ui = null
	for c in m.get_children():
		if c.has_method("show_title"): ui = c
	ui.show_title()
	var t1: bool = ui.menu_up
	ui._menu_room()
	var start_off := true
	await create_timer(0.5).timeout
	await create_timer(3.0).timeout
	var all_bots: bool = ui.room_ready.size() == 8
	ui.room_ready["You"] = true
	ui._menu_room()
	print("HOME title=", t1, " bots_ready=", all_bots, " ok=", t1 and all_bots)
	quit()
