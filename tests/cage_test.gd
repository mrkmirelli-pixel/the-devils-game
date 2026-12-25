extends SceneTree
# prison duel check: autoplay seasons, count v8 cage duels (live and simulated), errors and stuck runs
func _initialize() -> void:
	var G = root.get_node("G")
	G.AUTO = true
	var fin_live := 0; var live := 0; var sims := 0; var stuck := 0; var kinds := {}
	for sd in [11, 23, 37, 51, 77, 91]:
		G.new_game(sd)
		var g := 0
		var last_m = null
		while g < 20000 and G.S.get("end") == null:
			g += 1
			if G.S.stage == "v8" and G.S.m != null and G.S.m.get("cage", 0) and G.S.m != last_m:
				last_m = G.S.m; live += 1; kinds[G.S.m.kind] = 1
				if G.S.cg != null and G.S.cg.final: fin_live += 1
			G.auto_step()
		if G.S.get("end") == null: stuck += 1
		for c in G.S.get("cage_log", []): sims += 1
	print("CAGE live=", live, " cages=", sims, " finlive=", fin_live, " stuck=", stuck, " kinds=", kinds.keys())
	quit()
