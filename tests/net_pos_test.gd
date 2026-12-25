extends SceneTree
func _initialize() -> void:
	var host: bool = "--role=host" in OS.get_cmdline_user_args()
	var n = load("res://scripts/net.gd").new()
	root.add_child(n)
	await process_frame
	var got := [false]
	n.started.connect(func(sd, seats): got[0] = true; print("NET ", "host" if host else "client", " started seed=", sd, " seats=", seats))
	var Lk = load("res://scripts/looks.gd")
	n.my_look = Lk.default_look() if host else Lk.clean({"hair": "P_afro", "tone": 4})
	if host: n.host_room("Hosty")
	else: n.join_room("127.0.0.1", "Guesty")
	var t := 0.0
	while t < 12.0 and not got[0]:
		await create_timer(0.25).timeout
		t += 0.25
		if n.roster.size() == 2:
			if not n.roster[("1" if host else str(n.multiplayer.get_unique_id()))].ready: n.set_ready(true)
			if host and n.all_ready(): n.start(777)
	var pg := [false]
	n.pos_in.connect(func(seat, x, y, z, yw, st): pg[0] = true; print("NET ", "host" if host else "client", " pos seat=", seat, " x=", x, " st=", st))
	for i in 8:
		n.send_pos(1.5, 0.0, -2.0, 0.3, true)
		await create_timer(0.25).timeout
	print("NET ", "host" if host else "client", " pos_ok=", pg[0])
	var seen := ""
	for k in n.roster: seen += str(n.roster[k].get("look", {}).get("hair", "-")) + " "
	print("NET ", "host" if host else "client", " hairs=", seen)
	print("NET ", "host" if host else "client", " ok=", got[0], " roster=", n.roster.size())
	quit()
