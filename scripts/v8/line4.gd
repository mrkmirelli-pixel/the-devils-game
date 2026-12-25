extends RefCounted
## S1 day 6 prize match "4 Player 3 in a Row" (4인 3목).
## Three contestants and one hidden Special Guest (the house) on a 4-by-4 board.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Line of Four"
const INTRO := ["Line of Four.", "Four colours on a 4-by-4 board. Three contestants play a hidden fourth, the house."]
const RULES := [
	"The board is 4 by 4. Each of four colours (red, yellow, green, blue) has five pieces. A cell may hold at most three pieces, stacked. From above, three of the same colour in a row, column or diagonal wins the round.",
	"On your turn, in 90 seconds, you may place a new piece on any cell that is not already three high, or move a top piece of your colour to one of the eight neighbouring cells that is not already three high. If you have no legal action, you pass.",
	"Play order is red, yellow, green, blue, shifting one seat later each round (the show said the order changes by a set rule; this is the natural shift). Four rounds. The unique winner of a round gains 3 Pieces. If two or more colours complete a line on the same action, nobody scores. A line by the hidden house, including a simultaneous one, fails the contestants' prize mission.",
	"As a table game, seats are split into tables of four; one seat at each table is the hidden house, drawn by the seed. Leftover seats at a table smaller than four sit out. Ranking is by Pieces from the round wins. A round with no line after 120 actions, including passes, is a draw (a stand-in so a cycle can end; the show did not print a cap).",
]
const CNAME := ["Red", "Yellow", "Green", "Blue"]
const CHEX := ["c45c5c", "c9a227", "4a8f5c", "4a7ab5"]
const NBR := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "pieces": 3, "vp": 0})
	var st := {
		"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "tables": [], "out": [], "phase": "play",
	}
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var k := 0
	var tid := 0
	while k + 4 <= n:
		var seats: Array = order.slice(k, k + 4)
		var house: int = int(seats[posmod(hash([seed_v, tid, 19]), 4)])
		var cols := {}
		for c in 4:
			cols[int(seats[c])] = c
		var T := {
			"id": tid, "seats": seats, "house": house, "col": cols, "round": 0, "shift": 0,
			"cur": 0, "board": _empty(), "hand": {int(seats[0]): 5, int(seats[1]): 5, int(seats[2]): 5, int(seats[3]): 5},
			"plies": 0, "done": false, "mission": true, "log": [],
		}
		T.cur = _first(T)
		st.tables.append(T)
		k += 4
		tid += 1
	for j in range(k, n):
		st.out.append(int(order[j]))
	if (st.tables as Array).is_empty():
		st.over = true
	return st

static func _empty() -> Array:
	var b: Array = []
	for x in 4:
		var col: Array = []
		for y in 4:
			col.append([])
		b.append(col)
	return b

static func _first(T: Dictionary) -> int:
	var sh: int = int(T.shift)
	for c in 4:
		var col: int = posmod(sh + c, 4)
		for s in T.seats:
			if int(T.col[s]) == col:
				return int(s)
	return int(T.seats[0])

static func _table_of(st: Dictionary, i: int) -> int:
	for t in (st.tables as Array).size():
		if (st.tables[t].seats as Array).has(i):
			return t
	return -1

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	var U: Array = []
	for T in st.tables:
		if not bool(T.done):
			U.append(int(T.cur))
	return U

static func moves(st: Dictionary, i: int) -> Array:
	var t: int = _table_of(st, i)
	if t < 0 or st.over:
		return []
	var T: Dictionary = st.tables[t]
	if bool(T.done) or int(T.cur) != i:
		return []
	return _legal(T, i)

static func _legal(T: Dictionary, i: int) -> Array:
	var M: Array = []
	var col: int = int(T.col[i])
	var b: Array = T.board
	if int(T.hand[i]) > 0:
		for x in 4:
			for y in 4:
				if (b[x][y] as Array).size() < 3:
					M.append({"id": "p:%d:%d" % [x, y], "parts": ["Place a piece", "%d,%d" % [x, y]]})
	for x in 4:
		for y in 4:
			var stck: Array = b[x][y]
			if stck.is_empty() or int(stck[stck.size() - 1]) != col:
				continue
			for d in NBR:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx > 3 or ny > 3:
					continue
				if (b[nx][ny] as Array).size() < 3:
					M.append({"id": "m:%d:%d:%d:%d" % [x, y, nx, ny], "parts": ["Move a piece", "from %d,%d" % [x, y], "to %d,%d" % [nx, ny]]})
	if M.is_empty():
		M.append({"id": "pass", "parts": ["Pass"]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if st.over:
		return lines
	for k in mv.keys():
		var i := int(k)
		var t: int = _table_of(st, i)
		if t < 0:
			continue
		var T: Dictionary = st.tables[t]
		if bool(T.done) or int(T.cur) != i:
			continue
		_play(st, T, i, str(mv[k]), lines)
	var all_done := true
	for T2 in st.tables:
		if not bool(T2.done):
			all_done = false
			break
	if all_done:
		st.over = true
		st.phase = "over"
	return lines

static func _play(st: Dictionary, T: Dictionary, i: int, id: String, lines: Array) -> void:
	var col: int = int(T.col[i])
	var b: Array = T.board
	if id == "pass":
		lines.append("%s passes." % st.players[i].name)
	elif id.begins_with("p:"):
		var p: PackedStringArray = id.split(":")
		var x := int(p[1])
		var y := int(p[2])
		(b[x][y] as Array).append(col)
		T.hand[i] = int(T.hand[i]) - 1
		lines.append("%s places %s at %d, %d." % [st.players[i].name, CNAME[col], x, y])
	elif id.begins_with("m:"):
		var p2: PackedStringArray = id.split(":")
		var x2 := int(p2[1])
		var y2 := int(p2[2])
		var nx := int(p2[3])
		var ny := int(p2[4])
		(b[x2][y2] as Array).pop_back()
		(b[nx][ny] as Array).append(col)
		lines.append("%s moves %s from %d, %d to %d, %d." % [st.players[i].name, CNAME[col], x2, y2, nx, ny])
	T.plies = int(T.plies) + 1
	var W: Array = _winners(b)
	if not W.is_empty() or int(T.plies) >= 120 or _all_must_pass(T):
		_end_round(st, T, W, lines)
		return
	_next(T)

static func _all_must_pass(T: Dictionary) -> bool:
	for s in T.seats:
		var M: Array = _legal(T, int(s))
		if M.size() != 1 or str(M[0].id) != "pass":
			return false
	return true

static func _next(T: Dictionary) -> void:
	var cur_c: int = int(T.col[int(T.cur)])
	var nxt: int = posmod(cur_c + 1, 4)
	for s in T.seats:
		if int(T.col[s]) == nxt:
			T.cur = int(s)
			return

static func _end_round(st: Dictionary, T: Dictionary, W: Array, lines: Array) -> void:
	var rnd: int = int(T.round) + 1
	if W.is_empty():
		lines.append("Table %d, round %d is a draw." % [int(T.id) + 1, rnd])
	elif W.size() == 1:
		var col: int = int(W[0])
		var who := _seat_of_col(T, col)
		st.players[who].vp = int(st.players[who].vp) + 3
		st.players[who].pieces = int(st.players[who].pieces) + 3
		lines.append("%s wins table %d, round %d, and takes 3 Pieces." % [st.players[who].name, int(T.id) + 1, rnd])
		if who == int(T.house):
			T.mission = false
			lines.append("The house takes the round. The prize mission fails.")
	else:
		lines.append("Table %d, round %d: simultaneous lines, nobody scores." % [int(T.id) + 1, rnd])
		for col2 in W:
			if _seat_of_col(T, int(col2)) == int(T.house):
				T.mission = false
				lines.append("The house is in the simultaneous line. The prize mission fails.")
	T.round = rnd
	if rnd >= 4:
		T.done = true
		if bool(T.mission):
			lines.append("Table %d: the contestants hold the prize mission." % [int(T.id) + 1])
		return
	T.shift = posmod(int(T.shift) + 1, 4)
	T.board = _empty()
	T.plies = 0
	for s in T.seats:
		T.hand[int(s)] = 5
	T.cur = _first(T)

static func _seat_of_col(T: Dictionary, col: int) -> int:
	for s in T.seats:
		if int(T.col[s]) == col:
			return int(s)
	return int(T.seats[0])

static func _top(b: Array, x: int, y: int) -> int:
	var stck: Array = b[x][y]
	if stck.is_empty():
		return -1
	return int(stck[stck.size() - 1])

static func _winners(b: Array) -> Array:
	var found := {}
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
	for y in 4:
		for x in 4:
			var c: int = _top(b, x, y)
			if c < 0:
				continue
			for d in dirs:
				var ok := true
				for k in 3:
					var xx: int = x + d.x * k
					var yy: int = y + d.y * k
					if xx < 0 or yy < 0 or xx > 3 or yy > 3 or _top(b, xx, yy) != c:
						ok = false
						break
				if ok:
					found[c] = 1
	return found.keys()

static func _clone_board(b: Array) -> Array:
	var n: Array = []
	for x in 4:
		var col: Array = []
		for y in 4:
			col.append((b[x][y] as Array).duplicate())
		n.append(col)
	return n

static func _apply_id(T: Dictionary, i: int, id: String) -> Array:
	var b: Array = _clone_board(T.board)
	var col: int = int(T.col[i])
	if id.begins_with("p:"):
		var p: PackedStringArray = id.split(":")
		(b[int(p[1])][int(p[2])] as Array).append(col)
	elif id.begins_with("m:"):
		var p2: PackedStringArray = id.split(":")
		(b[int(p2[1])][int(p2[2])] as Array).pop_back()
		(b[int(p2[3])][int(p2[4])] as Array).append(col)
	return b

static func _threats(b: Array, col: int, hand: int) -> int:
	# how many winning replies this colour has from the current position, assuming it is their turn
	# We fake a seat-less check: places if hand>0, and moves of this colour.
	var n := 0
	if hand > 0:
		for x in 4:
			for y in 4:
				if (b[x][y] as Array).size() < 3:
					var nb: Array = _clone_board(b)
					(nb[x][y] as Array).append(col)
					var W: Array = _winners(nb)
					if W.has(col) and W.size() == 1:
						n += 1
	for x in 4:
		for y in 4:
			if _top(b, x, y) != col:
				continue
			for d in NBR:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx > 3 or ny > 3:
					continue
				if (b[nx][ny] as Array).size() >= 3:
					continue
				var nb2: Array = _clone_board(b)
				(nb2[x][y] as Array).pop_back()
				(nb2[nx][ny] as Array).append(col)
				var W2: Array = _winners(nb2)
				if W2.has(col) and W2.size() == 1:
					n += 1
	return n

static func bot(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "pass"
	var T: Dictionary = st.tables[t]
	var M: Array = _legal(T, i)
	if M.is_empty():
		return "pass"
	var house: bool = i == int(T.house)
	var me_c: int = int(T.col[i])
	var best_id := str(M[0].id)
	var best := -99999.0
	var best_k := 0
	for k in M.size():
		var id: String = str(M[k].id)
		var sc: float = _score_move(T, i, id, house, me_c)
		sc += 0.001 * float(posmod(hash([int(st.seed), i, k, 31]), 100))
		if sc > best:
			best = sc
			best_id = id
			best_k = k
	return best_id

static func _score_move(T: Dictionary, i: int, id: String, house: bool, me_c: int) -> float:
	if id == "pass":
		return -50.0
	var b: Array = _apply_id(T, i, id)
	var W: Array = _winners(b)
	if W.has(me_c) and W.size() == 1:
		return 10000.0
	if W.has(me_c) and W.size() > 1:
		if house:
			return 6000.0
		if W.has(int(T.col[int(T.house)])):
			return 4000.0
		return -100.0
	if W.size() == 1:
		return -8000.0
	if W.size() > 1:
		return (-200.0 if not house else 1000.0)
	var sc := 0.0
	# block unique threats of others, especially the house
	for s in T.seats:
		if int(s) == i:
			continue
		var c: int = int(T.col[s])
		var th: int = _threats(b, c, int(T.hand[s]))
		var w: float = 80.0 if int(s) == int(T.house) and not house else 40.0
		sc -= float(th) * w
	sc += float(_threats(b, me_c, int(T.hand[i]) - (1 if id.begins_with("p:") else 0))) * 35.0
	# prefer covering a rival top, prefer the centre
	if id.begins_with("p:") or id.begins_with("m:"):
		var parts: PackedStringArray = id.split(":")
		var tx: int
		var ty: int
		if id.begins_with("p:"):
			tx = int(parts[1])
			ty = int(parts[2])
		else:
			tx = int(parts[3])
			ty = int(parts[4])
		sc += (1.5 - absf(float(tx) - 1.5)) + (1.5 - absf(float(ty) - 1.5))
		if id.begins_with("p:") and not (T.board[tx][ty] as Array).is_empty():
			var under: int = int((T.board[tx][ty] as Array)[(T.board[tx][ty] as Array).size() - 1])
			if under != me_c:
				sc += 8.0 if (not house and under == int(T.col[int(T.house)])) else 3.0
	return sc

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		sc.append(float(st.players[i].pieces) + float(st.players[i].vp) * 0.001)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "%s  sits out.  %d Pieces" % [st.players[i].name, int(st.players[i].pieces)]
	var T: Dictionary = st.tables[t]
	var col: int = int(T.col[i])
	var role := ""
	if st.over or i == int(T.house):
		role = "  (house)" if i == int(T.house) else "  (contestant)"
	return "%s  %s%s  %d in hand  %d Pieces" % [st.players[i].name, CNAME[col], role, int(T.hand[i]), int(st.players[i].pieces)]

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var myt: int = _table_of(st, me)
	var ti: int = myt if myt >= 0 else 0
	if (st.tables as Array).is_empty():
		return {"cells": C, "info": ["No table"]}
	var T: Dictionary = st.tables[ti]
	var mine_turn: bool = myt >= 0 and not st.over and not bool(T.done) and int(T.cur) == me
	var M: Array = moves(st, me) if mine_turn else []
	# which cells are lit now, from the click-tree step
	var lit := {}
	var ctl := {}
	if mine_turn:
		if sel.is_empty():
			for m in M:
				ctl[str(m.parts[0])] = 1
		else:
			for m in M:
				var pp: Array = m.parts
				if pp.size() > sel.size() and pp.slice(0, sel.size()) == sel:
					lit[str(pp[sel.size()])] = 1
	var mycol: int = int(T.col[me]) if myt >= 0 else -1
	var turn_name := ""
	if not bool(T.done):
		turn_name = str(st.players[int(T.cur)].name)
	var bn: String = "Table over" if bool(T.done) else ("Your move" if mine_turn else "%s to move" % turn_name)
	C.append({"x": 0.0, "z": -0.62, "w": 0.8, "d": 0.085, "h": 0.01, "col": "3a2a0c" if mine_turn else "2a2230", "txt": "Round %d of 4   |   %s" % [mini(int(T.round) + 1, 4), bn], "act": "", "sel": ""})
	for y in 4:
		for x in 4:
			var stck: Array = T.board[x][3 - y]
			var cols: PackedStringArray = PackedStringArray()
			for q in stck:
				cols.append(str(CHEX[int(q)]))
			var topc: int = int(stck[stck.size() - 1]) if not stck.is_empty() else -1
			var key := "%d,%d" % [x, 3 - y]
			var tok := ""
			if sel.size() == 1 and str(sel[0]) == "Place a piece" and lit.has(key):
				tok = key
			elif sel.size() == 1 and str(sel[0]) == "Move a piece" and lit.has("from " + key):
				tok = "from " + key
			elif sel.size() == 2 and lit.has("to " + key):
				tok = "to " + key
			var tip := "empty" if stck.is_empty() else "%s on top, %d high" % [CNAME[topc], stck.size()]
			var cell := {"x": (x - 1.5) * 0.2, "z": (y - 1.5) * 0.2 + 0.02, "w": 0.185, "d": 0.185, "h": 0.02, "col": "c4b89a", "txt": ",".join(cols), "gt": ",".join(cols), "gl": "stack", "act": "", "sel": tok, "tip": tip, "mine": topc >= 0 and topc == mycol}
			if stck.is_empty() and tok != "":
				cell.gt2 = "hint"
			C.append(cell)
	# controls for the first step
	var bx := [-0.27, 0.0, 0.27]
	var bi := 0
	for lab in ["Place a piece", "Move a piece", "Pass"]:
		if ctl.has(lab):
			C.append({"x": bx[bi], "z": 0.66, "w": 0.25, "d": 0.085, "h": 0.012, "col": "6b5a3a", "txt": lab, "act": "", "sel": lab})
		bi += 1
	if mine_turn and not sel.is_empty():
		C.append({"x": 0.0, "z": 0.66, "w": 0.7, "d": 0.085, "h": 0.01, "col": "2a2230", "txt": "Pick a lit square (Back to change)", "act": "", "sel": ""})
	# legend: the four colours and who plays them (the house stays hidden until the end)
	for s in T.seats:
		var c2: int = int(T.col[s])
		var tail := ""
		if st.over and int(s) == int(T.house):
			tail = " (house)"
		C.append({"x": (c2 - 1.5) * 0.43, "z": 0.53, "w": 0.4, "d": 0.085, "h": 0.01, "col": str(CHEX[c2]), "txt": "%s %d in hand%s" % [st.players[int(s)].name, int(T.hand[int(s)]), tail], "act": "", "sel": "", "mine": int(s) == me})
	info.append("Table %d, round %d of 4" % [ti + 1, mini(int(T.round) + 1, 4)])
	if st.over:
		info.append("Over")
	for i in st.n:
		info.append(seat_info(st, i) if i == me or st.over else _public_info(st, i))
	return {"cells": C, "info": info}

static func _public_info(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "%s  sits out" % st.players[i].name
	var T: Dictionary = st.tables[t]
	return "%s  %s  %d in hand  %d Pieces" % [st.players[i].name, CNAME[int(T.col[i])], int(T.hand[i]), int(st.players[i].pieces)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 90.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)
