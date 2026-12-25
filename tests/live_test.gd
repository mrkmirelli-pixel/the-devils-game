extends SceneTree
# live pacing check: a human seat plays through one match with bot thinking delays (run unpiped, takes a minute)
func _initialize() -> void:
	var G = root.get_node("G")
	G.new_game(7)
	G.v8_start("bid")
	G.intro_end()
	var t0 := Time.get_ticks_msec()
	var moves := 0
	var seen_busy := false
	while not G.S.m.st.over and Time.get_ticks_msec() - t0 < 100000:
		await create_timer(0.25).timeout
		if G.v8_busy: seen_busy = true
		var mi: int = G._mi()
		var E = G.TG.E("bid")
		if not G.S.m.st.over and E.turn(G.S.m.st).has(mi) and not G.v8_busy and not G.S.m.pend.has(mi):
			var M: Array = E.moves(G.S.m.st, mi)
			if M.is_empty(): print("EMPTY MOVES"); break
			G.v8_act(E.bot(G.S.m.st, mi)); moves += 1
	print("LIVE over=", G.S.m.st.over, " human_moves=", moves, " busy_seen=", seen_busy, " secs=", (Time.get_ticks_msec() - t0) / 1000, " feed=", G.v8_feed.size())
	quit()
