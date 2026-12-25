extends SceneTree
# host call before exile, prison and final: clock, then automatic start
func _initialize() -> void:
	var G = root.get_node("G")
	G.new_game(7)
	G.cd_skip(); await create_timer(0.3).timeout
	G.intro_end(); G.cd_skip(); await create_timer(0.3).timeout
	var ok := true
	for k in ["sundown", "final"]:
		G.S.stage = "house"
		if k == "sundown": G.sundown_start()
		else: G.final_start()
		ok = ok and G.S.stage == "lobby" and G.cd_kind == "gate" and G.S.gate == k
		G.cd_skip()
		var w := 0
		while G.cd_kind != "" and w < 400:
			G.host_q.clear(); G.host_cur = ""; await create_timer(0.05).timeout; w += 1
		ok = ok and G.cd_kind == "" and G.S.stage == ("sundown" if k == "sundown" else "final") and G.S.gate == ""
		print(k, " ", G.S.stage, " gate=", G.S.gate, " cd=", G.cd_kind)
	print("GATE ok=", ok)
	quit()
