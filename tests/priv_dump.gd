extends SceneTree
# dumps the human view (board info and cell texts) of every game after a few moves; seat 0 is the viewer
func _initialize() -> void:
	var TG = load("res://scripts/v8/tg.gd")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g="): only = a.substr(4)
	for k in TG.ENG.keys():
		if only != "" and k != only: continue
		var E = TG.E(k)
		var names: Array = []
		for i in 6: names.append("P%d" % i)
		var st: Dictionary = E.create(names, 12345)
		var steps := 0
		while not st.over and steps < 6:
			var tn: Array = E.turn(st)
			if tn.is_empty(): break
			var mv := {}
			for i in tn: mv[i] = E.bot(st, i)
			E.apply(st, mv)
			steps += 1
		var bd: Dictionary = E.board(st, 0, [])
		var tx: Array = []
		for c in bd.cells:
			if str(c.get("txt", "")) != "": tx.append(str(c.txt))
		print("== ", k, " cells=", bd.cells.size(), " cellTxt=", tx.slice(0, 12))
		for l in bd.info: print("   ", l)
	quit()
