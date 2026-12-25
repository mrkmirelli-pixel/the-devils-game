extends SceneTree
const A := preload("res://scripts/v8/arrow.gd")
func _init() -> void:
	var st: Dictionary = A.create(["You", "B", "C", "D"], 7)
	var steps := 0
	var click_opens := 0
	var lot_clicks := 0
	var bad := 0
	while not st.over and steps < 400:
		steps += 1
		var tt: Array = A.turn(st)
		if tt.is_empty():
			bad += 1
			break
		var mv := {}
		for i in tt:
			var id: String
			if i == 0:
				var b: Dictionary = A.board(st, 0)
				var acts: Array = (b.cells as Array).filter(func(c): return str(c.act) != "").map(func(c): return str(c.act))
				var ids: Array = A.moves(st, 0).map(func(m): return str(m.id))
				for a in acts:
					if not ids.has(a):
						bad += 1
				if str(st.phase) == "pick":
					if acts.is_empty():
						bad += 1
					else:
						lot_clicks += 1
						id = acts[0]
				elif str(st.phase) == "search" and not acts.is_empty():
					click_opens += 1
					id = acts[0]
				else:
					id = ids[0] if str(st.phase) != "bid" else "bid:3"
			else:
				id = A.bot(st, i)
			mv[i] = id
		A.apply(st, mv)
	print("ARROWHUMAN steps=%d over=%s clicks=%d lots=%d bad=%d laid=%d" % [steps, st.over, click_opens, lot_clicks, bad, (st.players[0].laid as Dictionary).size()])
	quit()
