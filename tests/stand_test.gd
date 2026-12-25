extends SceneTree
# stand up from the match seat, walk, talk to a bot, sit down again
func _initialize() -> void:
	var G = root.get_node("G")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	G.new_game(7)
	G.v8_start("market"); await create_timer(0.5).timeout; G.intro_end()
	await create_timer(0.5).timeout
	var w = m.world
	G.paused = false
	var ok := true
	print("STAND flags prep=", G.prep_on, " intro=", G.intro_on, " mi=", G._mi(), " paused=", G.paused, " walk=", w.walk, " stage=", G.S.stage)
	w.stand_toggle(); await create_timer(0.3).timeout
	print("STAND stood=", w.stood, " roam=", w.roam, " stage=", G.S.stage)
	ok = ok and w.stood and w.roam
	var p0: Vector3 = w.player.global_position
	for i in 10: await create_timer(0.1).timeout
	print("STAND pos=", p0, " y_after=", w.player.global_position.y)
	ok = ok and w.player.global_position.y > 3.0
	G.sync_hook() if G.has_method("sync_hook") else null
	w.sync(); print("STAND after sync stood=", w.stood)
	ok = ok and w.stood
	w.stand_toggle(); await create_timer(0.2).timeout
	print("STAND sat roam=", w.roam, " stood=", w.stood)
	ok = ok and not w.stood and not w.roam
	var ui = null
	for c in m.get_children():
		if c.has_method("open_chat"): ui = c
	var bn: String = ""
	for pp in G.S.players:
		if not pp.human: bn = pp.name; break
	ui.open_chat(bn); await create_timer(0.3).timeout
	var Cx = load("res://scripts/chatx.gd")
	var r = Cx.reply(G, bn, "what are the rules of this game")
	print("STAND chat open=", ui.chat_name == bn, " reply=", str(r).substr(0, 80))
	ok = ok and ui.chat_name == bn
	print("STAND ok=", ok)
	quit()
