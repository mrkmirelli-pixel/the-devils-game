extends SceneTree
# host and client over loopback play one v8 match: the client seat is a remote human, moves go through the host
func _initialize() -> void:
	var host: bool = "--role=host" in OS.get_cmdline_user_args()
	var G = root.get_node("G")
	var n = load("res://scripts/net.gd").new()
	root.add_child(n)
	G.net_hook(n)
	await process_frame
	var go := [false]
	var flows := []
	n.flow_in.connect(func(ev, a): flows.append(ev))
	n.started.connect(func(sd, _s): go[0] = true; G.new_game(sd))
	if host: n.host_room("Hosty")
	else: n.join_room("127.0.0.1", "Guesty")
	var t := 0.0
	while t < 15.0 and not go[0]:
		await create_timer(0.25).timeout
		t += 0.25
		if n.roster.size() == 2:
			var me := "1" if host else str(n.multiplayer.get_unique_id())
			if not n.roster[me].ready: n.set_ready(true)
			if host and n.all_ready(): n.start(777)
	if not go[0]: print("NETM no start"); quit(); return
	await create_timer(2.5 if host else 1.0).timeout
	var kind := "bigsmall"
	if host:
		G.v8_start(kind)
		await create_timer(0.5).timeout
		G.intro_end()
	var E = G.TG.E(kind)
	var mine := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 150000:
		await create_timer(0.3).timeout
		if G.S.m == null or G.S.stage != "v8": continue
		var st: Dictionary = G.S.m.st
		if st.over: break
		var mi: int = G._mi()
		if not host and mi >= 0 and E.turn(st).has(mi) and not G.S.m.pend.has(mi):
			if E.moves(st, mi).is_empty(): print("NETM empty moves"); break
			G.v8_act(E.bot(st, mi)); mine += 1
		elif host and mi >= 0 and E.turn(st).has(mi) and not G.v8_busy and not G.S.m.pend.has(mi):
			G.v8_act(E.bot(st, mi))
	await create_timer(1.5).timeout
	print("NETM ", "host" if host else "client", " over=", G.S.m.st.over if G.S.m else null, " my_moves=", mine, " seat=", G._mi(), " flows=", flows, " intro_client=", G.intro_on, " paid=", G.S.m.paid if G.S.m else -1, " win=", (G.S.m.res.rows[0].name if G.S.m and G.S.m.has("res") else "none"), " rounds=", G.S.m.st.get("round", -1) if G.S.m else -1)
	quit()
