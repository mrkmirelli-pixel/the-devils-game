## Blind Paths: the S2 game Unknown, on a compact 11-by-11 board. Race to the
## black centre by rolling a six-colour cube one square at a time. Hidden rules
## are applied in silence and revealed one per round, as on the show. The three
## practice rounds use a different board there; here they are treated as already
## played, so a Genius bot knows the hidden rules from the start. The official
## table was larger, with numbers up to 132; this board keeps twelve grey starts,
## a centre goal, six colours, and numbers that rise toward the goal.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Blind Paths"
const N := 11
const GOAL := 60
const MAXR := 40
const INTRO := ["Blind Paths.", "Roll a six-colour cube toward the centre. Hidden rules are in force from the first move."]
const RULES := ["Each player places a cube on a free grey starting square and chooses a top colour. Play order is then the starting numbers, low first, and that order never changes.",
	"On a turn, roll the cube one square north, south, east or west. If the square is occupied, that cube is rolled one square further the same way. A cube may not return to a starting square except by banishment.",
	"The first cube to reach the black centre wins. Everyone else is ranked by the number of the square they stand on, high first. First place receives 3 Pieces, and 2nd to 5th receive 1. The first two players to collect three banishment marks return 3 Pieces.",
	"Hidden rules are applied by the dealer without being named, and one is revealed at the end of each of the first eight rounds. A pushed cube does not trigger the other hidden rules, except banishment.",
	"A white top, or a white square, sends the cube back to a starting square of its owner's choice and gives it a banishment mark. If none of the eight neighbouring colours match the top, the top must be changed to one of those colours.",
	"If the 3-by-3 around the cube holds three or more of the top colour, counting the top itself, another cube of that colour is moved one square; if the colour is yellow, any other cube may be moved. A straight line of three of the top colour, including diagonals, grants an extra turn once the other rules have been applied, and only if the line still holds."]
const HIDDEN := [
	"A white top, or a white square, sends the cube back to a starting square and gives it a banishment mark.",
	"The first two players to collect three banishment marks return three Pieces.",
	"A piece that is pushed does not trigger the other hidden rules, except banishment.",
	"If none of the eight neighbouring colours match the top face, the top face must be changed.",
	"The new top colour must be one of those neighbouring colours.",
	"If the 3-by-3 around the cube holds three or more of the top colour, including the top itself, another cube of that colour is moved one square.",
	"If that colour is yellow, any other cube may be moved.",
	"If three squares in a line, including diagonals, show the top colour, the player takes an extra turn after the other rules have been applied, and only if the line still holds.",
]
const ROWS := ["ABYABYRAYRA", "GRPGRPGRPGR", "PBWPBWPBWPB", "ARBGRBWRBGA", "PGYPGYPWYPG", "YRWYRKYRWYR", "PGRWGRPGRPG", "APBYWBYPBYA", "BGWBGWBGWBG", "YPGYPGYPGYP", "AYRAYRBARBA"]
const NUMS := [1,16,17,2,18,19,20,3,21,22,4,15,44,45,46,47,48,49,50,51,52,23,14,43,75,76,77,78,79,80,81,53,24,12,42,74,98,99,100,101,102,82,54,5,13,41,73,97,113,114,115,103,83,55,25,40,72,96,112,120,0,116,104,84,56,26,39,71,95,111,119,118,117,105,85,57,27,11,70,94,110,109,108,107,106,86,58,6,38,69,93,92,91,90,89,88,87,59,28,37,68,67,66,65,64,63,62,61,60,29,10,36,35,9,34,33,32,8,31,30,7]
const CNAME := {"R": "red", "Y": "yellow", "G": "green", "B": "blue", "P": "purple", "W": "white"}
const CHEX := {"R": "#b33b3b", "Y": "#d4ac0d", "G": "#3d7a4a", "B": "#2c5aa0", "P": "#6b4c9a", "W": "#e8e0d0", "A": "#8a8680", "K": "#1a1a1a"}
const FACES := ["R", "Y", "G", "B", "P", "W"]
const OPP := {"R": "B", "B": "R", "G": "P", "P": "G", "W": "Y", "Y": "W"}
# canonical (north, east) for each top, from the show's net (white above green, yellow under red)
const FACE0 := {"G": ["W", "R"], "Y": ["G", "R"], "P": ["Y", "R"], "B": ["W", "G"], "R": ["W", "P"], "W": ["P", "R"]}
const DIRS := ["N", "S", "E", "W"]
const DELTA := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}
const DLAB := {"N": "North", "S": "South", "E": "East", "W": "West"}

static func _col(c: int) -> String:
	if c < 0 or c >= N * N: return ""
	return ROWS[int(c / N)][c % N]
static func _num(c: int) -> int:
	if c < 0 or c >= N * N: return 0
	return int(NUMS[c])
static func _id(x: int, y: int) -> int:
	return y * N + x
static func _in(x: int, y: int) -> bool:
	return x >= 0 and x < N and y >= 0 and y < N
static func _add(c: int, d: String) -> int:
	if not DELTA.has(d): return -1
	var x: int = (c % N) + int(DELTA[d].x)
	var y: int = int(c / N) + int(DELTA[d].y)
	return _id(x, y) if _in(x, y) else -1
static func _starts() -> Array:
	var A: Array = []
	for c in N * N:
		if _col(c) == "A": A.append(c)
	A.sort_custom(func(a, b): return _num(a) < _num(b))
	return A
static func _occ(st: Dictionary) -> Dictionary:
	var o := {}
	for i in st.n:
		var c: int = int(st.players[i].cell)
		if c >= 0: o[c] = i
	return o
static func _orient(top: String) -> Array:
	var p: Array = FACE0[top]
	return [top, str(p[0]), str(p[1])]
static func _roll_one(top: String, north: String, east: String, d: String) -> Array:
	match d:
		"N": return [OPP[north], top, east]
		"S": return [north, OPP[top], east]
		"E": return [OPP[east], north, top]
		"W": return [east, north, OPP[top]]
	return [top, north, east]
static func _set_face(p: Dictionary, o: Array) -> void:
	p.top = o[0]; p.north = o[1]; p.east = o[2]
static func _vis(st: Dictionary, c: int) -> String:
	var o: Dictionary = _occ(st)
	if o.has(c): return str(st.players[int(o[c])].top)
	return _col(c)
static func _nset(st: Dictionary, c: int) -> Dictionary:
	var S := {}
	var x: int = c % N
	var y: int = int(c / N)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0: continue
			if not _in(x + dx, y + dy): continue
			var v: String = _vis(st, _id(x + dx, y + dy))
			if CNAME.has(v): S[v] = true
	return S
static func _need_recolor(st: Dictionary, i: int) -> bool:
	var p: Dictionary = st.players[i]
	var t: String = str(p.top)
	return not _nset(st, int(p.cell)).has(t)
static func _count9(st: Dictionary, i: int) -> int:
	var p: Dictionary = st.players[i]
	var t: String = str(p.top)
	var n := 0
	var x: int = int(p.cell) % N
	var y: int = int(int(p.cell) / N)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if not _in(x + dx, y + dy): continue
			var id: int = _id(x + dx, y + dy)
			var v: String = t if id == int(p.cell) else _vis(st, id)
			if v == t: n += 1
	return n
static func _line3(st: Dictionary, i: int) -> bool:
	var p: Dictionary = st.players[i]
	var t: String = str(p.top)
	var x: int = int(p.cell) % N
	var y: int = int(int(p.cell) / N)
	for ax in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		for s in [-2, -1, 0]:
			var ok := true
			for k in 3:
				var xx: int = x + (s + k) * int(ax.x)
				var yy: int = y + (s + k) * int(ax.y)
				if not _in(xx, yy):
					ok = false; break
				var id: int = _id(xx, yy)
				var v: String = t if id == int(p.cell) else _vis(st, id)
				if v != t:
					ok = false; break
			if ok: return true
	return false
static func _dgoal(c: int) -> int:
	# lazy: manhattan to centre, whites add a small penalty later in eval
	var x: int = abs((c % N) - 5)
	var y: int = abs(int(c / N) - 5)
	return x + y

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "cell": -1, "top": "G", "north": "W", "east": "R", "marks": 0, "ord": 0, "score": 0})
	return {"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)), "seed": seed_v, "round": 1, "turns": 0, "phase": "place", "placed": 0, "order": [], "cur": 0, "revealed": 0, "extra": 0, "pend": "", "penal": [], "pts": [], "winner": -1, "chain": 0}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	if str(st.phase) == "place":
		return [posmod(int(st.rot) + int(st.placed), int(st.n))]
	return [int(st.cur)]

static func _free_starts(st: Dictionary) -> Array:
	var o: Dictionary = _occ(st)
	var A: Array = []
	for c in _starts():
		if not o.has(c): A.append(c)
	return A
static func _legal_step(st: Dictionary, frm: int, d: String) -> int:
	var dest: int = _add(frm, d)
	if dest < 0: return -1
	if _col(dest) == "A": return -1
	var o: Dictionary = _occ(st)
	if not o.has(dest): return dest
	var push: int = _add(dest, d)
	if push < 0: return -1
	if _col(push) == "A": return -1
	if o.has(push): return -1
	return dest
static func moves(st: Dictionary, i: int) -> Array:
	if st.over or not turn(st).has(i): return []
	var M: Array = []
	var ph: String = str(st.phase)
	if ph == "place" or ph == "banish":
		for c in _free_starts(st):
			for f in FACES:
				M.append({"id": "p,%d,%s" % [c, f], "parts": ["Start at %d" % _num(c), "Top %s" % CNAME[f]]})
		return M
	if ph == "recolor":
		var S: Dictionary = _nset(st, int(st.players[i].cell))
		for f in FACES:
			if S.has(f): M.append({"id": "c,%s" % f, "parts": ["Change to %s" % CNAME[f]]})
		if M.is_empty():
			for f in FACES: M.append({"id": "c,%s" % f, "parts": ["Change to %s" % CNAME[f]]})
		return M
	if ph == "shift":
		var need: String = str(st.pend)
		for j in st.n:
			if j == i: continue
			if need != "Y" and str(st.players[j].top) != need: continue
			if int(st.players[j].cell) < 0: continue
			for d in DIRS:
				if _legal_step(st, int(st.players[j].cell), d) >= 0:
					M.append({"id": "s,%d,%s" % [j, d], "parts": ["Move %s" % st.players[j].name, DLAB[d]]})
		if M.is_empty(): M.append({"id": "skip", "parts": ["No piece to move"]})
		return M
	# play
	var c: int = int(st.players[i].cell)
	for d in DIRS:
		var dest: int = _legal_step(st, c, d)
		if dest >= 0: M.append({"id": d, "parts": [DLAB[d], "to %d" % (_num(dest) if dest != GOAL else 0)]})
	if M.is_empty(): M.append({"id": "skip", "parts": ["No legal step"]})
	return M

static func _advance(st: Dictionary, L: Array) -> void:
	if st.over: return
	if int(st.extra) > 0:
		st.extra = int(st.extra) - 1
		st.phase = "play"
		return
	st.chain = 0
	var ord: Array = st.order
	var k: int = ord.find(int(st.cur))
	if k < 0: k = 0
	if k + 1 >= ord.size():
		if int(st.revealed) < HIDDEN.size():
			L.append("Hidden rule %d: %s" % [int(st.revealed) + 1, HIDDEN[int(st.revealed)]])
			st.revealed = int(st.revealed) + 1
		st.round = int(st.round) + 1
		if int(st.round) > MAXR:
			_finish(st, L, -1)
			return
		st.cur = int(ord[0])
	else:
		st.cur = int(ord[k + 1])
	st.phase = "play"
static func _banish(st: Dictionary, i: int, L: Array) -> void:
	var p: Dictionary = st.players[i]
	p.marks = int(p.marks) + 1
	L.append("%s is sent back to a starting square." % p.name)
	if int(p.marks) == 3 and (st.penal as Array).size() < 2 and not (st.penal as Array).has(i):
		(st.penal as Array).append(i)
		L.append("%s is the %s to collect three banishment marks." % [p.name, "first" if st.penal.size() == 1 else "second"])
	st.phase = "banish"
	st.cur = i
static func _after_land(st: Dictionary, i: int, pushed: bool, L: Array) -> void:
	if st.over: return
	var p: Dictionary = st.players[i]
	if int(p.cell) == GOAL:
		_finish(st, L, i)
		return
	var white_sq: bool = _col(int(p.cell)) == "W"
	if pushed:
		if white_sq or str(p.top) == "W":
			_banish(st, i, L)
		return
	if _need_recolor(st, i):
		st.phase = "recolor"
		st.cur = i
		L.append("The top face must be changed.")
		return
	_after_color(st, i, L)
static func _after_color(st: Dictionary, i: int, L: Array) -> void:
	if st.over: return
	var p: Dictionary = st.players[i]
	if int(p.cell) == GOAL:
		_finish(st, L, i)
		return
	if _col(int(p.cell)) == "W" or str(p.top) == "W":
		_banish(st, i, L)
		return
	# maybe shift another piece
	var t: String = str(p.top)
	if _count9(st, i) >= 3:
		var has := false
		for j in st.n:
			if j == i: continue
			if t == "Y" or str(st.players[j].top) == t:
				has = true; break
		if has:
			st.phase = "shift"
			st.pend = t
			st.cur = i
			L.append("Another piece must be moved.")
			return
	_maybe_extra(st, i, L)
static func _maybe_extra(st: Dictionary, i: int, L: Array) -> void:
	if st.over: return
	if _line3(st, i):
		if int(st.chain) < 8:
			st.chain = int(st.chain) + 1
			st.extra = int(st.extra) + 1
			L.append("An extra turn is granted.")
	_advance(st, L)
static func _pay(st: Dictionary) -> void:
	var n: int = int(st.n)
	var sc: Array = []
	for i in n: sc.append(0)
	var rows: Array = []
	for i in n:
		var num: int = _num(int(st.players[i].cell)) if int(st.players[i].cell) >= 0 else 0
		if i == int(st.winner): num = 1000
		rows.append({"i": i, "num": num, "rot": TG.rot(st, i)})
	rows.sort_custom(func(a, b):
		if int(a.num) != int(b.num): return int(a.num) > int(b.num)
		return int(a.rot) < int(b.rot))
	if int(st.winner) >= 0:
		sc[int(st.winner)] = 3
		var k := 0
		for r in rows:
			if int(r.i) == int(st.winner): continue
			if k < 4: sc[int(r.i)] = 1
			k += 1
	else:
		for j in mini(5, rows.size()):
			sc[int(rows[j].i)] = 3 if j == 0 else 1
	for i in st.penal:
		sc[int(i)] = maxi(0, int(sc[int(i)]) - 3)
	st.pts = sc
	for i in n: st.players[i].score = int(sc[i])
static func _finish(st: Dictionary, L: Array, win: int) -> void:
	st.over = true
	st.phase = "over"
	st.winner = win
	if win >= 0: L.append("%s reaches the centre." % st.players[win].name)
	else: L.append("Forty rounds have passed with no one at the centre.")
	_pay(st)
static func _do_roll(st: Dictionary, i: int, d: String) -> void:
	var p: Dictionary = st.players[i]
	var o: Array = _roll_one(str(p.top), str(p.north), str(p.east), d)
	_set_face(p, o)
	p.cell = _add(int(p.cell), d)
static func _place(st: Dictionary, i: int, a: String, L: Array) -> void:
	var bits: PackedStringArray = a.split(",")
	if bits.size() < 3: return
	var c: int = int(bits[1])
	var f: String = str(bits[2])
	if not FACES.has(f) or _col(c) != "A": return
	if _occ(st).has(c): return
	var p: Dictionary = st.players[i]
	p.cell = c
	_set_face(p, _orient(f))
	if str(st.phase) == "place":
		p.ord = _num(c)
		L.append("%s starts at %d, with a %s top." % [p.name, _num(c), CNAME[f]])
	else:
		L.append("%s returns to %d, with a %s top." % [p.name, _num(c), CNAME[f]])
static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.over: return L
	var who: Array = turn(st)
	if who.is_empty(): return L
	var i: int = int(who[0])
	var a: String = str(mv.get(i, "skip"))
	var ph: String = str(st.phase)
	if ph == "place":
		_place(st, i, a, L)
		if int(st.players[i].cell) < 0:
			# timeout or bad move: take the first free start, green
			var fs: Array = _free_starts(st)
			if not fs.is_empty(): _place(st, i, "p,%d,G" % int(fs[0]), L)
		st.placed = int(st.placed) + 1
		if int(st.placed) >= int(st.n):
			var ord: Array = range(int(st.n))
			ord.sort_custom(func(a, b):
				if int(st.players[a].ord) != int(st.players[b].ord): return int(st.players[a].ord) < int(st.players[b].ord)
				return TG.rot(st, a) < TG.rot(st, b))
			st.order = ord
			st.cur = int(ord[0])
			st.phase = "play"
			st.round = 1
			L.append("Play order is the starting numbers, low first.")
		st.turns = int(st.turns) + 1
		return L
	if ph == "banish":
		_place(st, i, a, L)
		if _col(int(st.players[i].cell)) != "A":
			var fs: Array = _free_starts(st)
			if not fs.is_empty(): _place(st, i, "p,%d,G" % int(fs[0]), L)
		_advance(st, L)
		st.turns = int(st.turns) + 1
		return L
	if ph == "recolor":
		var f: String = a.substr(2) if a.begins_with("c,") else ""
		var S: Dictionary = _nset(st, int(st.players[i].cell))
		if not S.has(f):
			# first legal, prefer not white
			f = ""
			for g in FACES:
				if S.has(g) and g != "W": f = g; break
			if f == "":
				for g in FACES:
					if S.has(g): f = g; break
		if f != "":
			var p: Dictionary = st.players[i]
			var o: Array = _orient(f)
			# keep the current north axis as close as we can: just set a canonical top
			_set_face(p, o)
			L.append("The top face is now %s." % CNAME[f])
		_after_color(st, i, L)
		st.turns = int(st.turns) + 1
		return L
	if ph == "shift":
		if a.begins_with("s,"):
			var bits: PackedStringArray = a.split(",")
			var j: int = int(bits[1])
			var d: String = str(bits[2]) if bits.size() > 2 else "N"
			if j != i and j >= 0 and j < int(st.n) and _legal_step(st, int(st.players[j].cell), d) >= 0:
				var dest0: int = int(st.players[j].cell)
				var occ: Dictionary = _occ(st)
				var dest: int = _add(dest0, d)
				if occ.has(dest):
					_do_roll(st, int(occ[dest]), d)
				_do_roll(st, j, d)
				L.append("%s is moved %s." % [st.players[j].name, DLAB[d].to_lower()])
				if int(st.players[j].cell) == GOAL:
					_finish(st, L, j)
				elif _col(int(st.players[j].cell)) == "W" or str(st.players[j].top) == "W":
					# pushed/shifted piece: banishment still applies. If the mover still needs to continue, we queue after?
					# The shifted player may be sent back; the mover then checks extra.
					# Handle immediately: if they must pick a start, that interrupts. Simpler: auto-place later if we banish mid-shift? We set phase banish for j, but then the mover's extra is pending.
					# Faithful: dealer applies banishment, the banished player chooses a start, then the mover's extra (if any) is resolved. That needs a queue. For a lean table, auto-return the shifted player to the lowest free start with a non-white top (green), then continue the mover.
					var marks_before: int = int(st.players[j].marks)
					st.players[j].marks = marks_before + 1
					L.append("%s is sent back to a starting square." % st.players[j].name)
					if int(st.players[j].marks) == 3 and (st.penal as Array).size() < 2 and not (st.penal as Array).has(j):
						(st.penal as Array).append(j)
					var fs: Array = _free_starts(st)
					# they have left dest, so starts are whatever is free; they currently sit on a white / had white top
					st.players[j].cell = -1
					if not fs.is_empty():
						st.players[j].cell = int(fs[0])
						_set_face(st.players[j], _orient("G"))
		_maybe_extra(st, i, L)
		st.turns = int(st.turns) + 1
		return L
	# play
	if a == "skip" or not DIRS.has(a):
		_advance(st, L)
		st.turns = int(st.turns) + 1
		return L
	var frm: int = int(st.players[i].cell)
	var dest: int = _legal_step(st, frm, a)
	if dest < 0:
		_advance(st, L)
		st.turns = int(st.turns) + 1
		return L
	var occ: Dictionary = _occ(st)
	var pushed := -1
	if occ.has(dest):
		pushed = int(occ[dest])
		_do_roll(st, pushed, a)
	_do_roll(st, i, a)
	var lab: String = "the centre" if int(st.players[i].cell) == GOAL else str(_num(int(st.players[i].cell)))
	L.append("%s rolls %s to %s, %s top." % [st.players[i].name, DLAB[a].to_lower(), lab, CNAME[str(st.players[i].top)]])
	if pushed >= 0:
		if int(st.players[pushed].cell) == GOAL:
			_finish(st, L, pushed)
			st.turns = int(st.turns) + 1
			return L
		if _col(int(st.players[pushed].cell)) == "W" or str(st.players[pushed].top) == "W":
			# auto-return the pushed player so the mover's landing can resolve without a nested banish phase
			st.players[pushed].marks = int(st.players[pushed].marks) + 1
			L.append("%s is sent back to a starting square." % st.players[pushed].name)
			if int(st.players[pushed].marks) == 3 and (st.penal as Array).size() < 2 and not (st.penal as Array).has(pushed):
				(st.penal as Array).append(pushed)
			st.players[pushed].cell = -1
			var fs: Array = _free_starts(st)
			if not fs.is_empty():
				st.players[pushed].cell = int(fs[0])
				_set_face(st.players[pushed], _orient("G"))
	_after_land(st, i, false, L)
	st.turns = int(st.turns) + 1
	return L

static var _ORIS: Array = []
static var _OID := {}
static var _PD := {}
static func _spin(o: Array) -> Array:
	return [o[0], OPP[str(o[2])], o[1]]
static func _ensure() -> void:
	if not _ORIS.is_empty(): return
	for t in FACES:
		var o: Array = _orient(t)
		for k in 4:
			_OID[str(o)] = _ORIS.size()
			_ORIS.append(o)
			o = _spin(o)
	# safe path lengths to the goal, empty board, no banishment
	var adj := {}
	for c in N * N:
		for oi in _ORIS.size():
			var outs: Array = []
			var o: Array = _ORIS[oi]
			for d in DIRS:
				var dest: int = _add(c, d)
				if dest < 0 or _col(dest) == "A": continue
				var r: Array = _roll_one(str(o[0]), str(o[1]), str(o[2]), d)
				if dest == GOAL:
					outs.append(-1)
					continue
				if _col(dest) == "W": continue
				var S: Dictionary = _nset({"n": 0, "players": []}, dest)
				if str(r[0]) == "W" and S.has("W"): continue
				if S.has(str(r[0])):
					if str(r[0]) == "W": continue
					var nk: String = str(r)
					if _OID.has(nk): outs.append(dest * 24 + int(_OID[nk]))
				else:
					for f in FACES:
						if f == "W" or not S.has(f): continue
						var no: Array = _orient(f)
						outs.append(dest * 24 + int(_OID[str(no)]))
			if not outs.is_empty(): adj[c * 24 + oi] = outs
	var dist := {}
	var q: Array = []
	for k in adj:
		for n in adj[k]:
			if int(n) == -1 and not dist.has(int(k)):
				dist[int(k)] = 1
				q.append(int(k))
	var rev := {}
	for k in adj:
		for n in adj[k]:
			if int(n) < 0: continue
			if not rev.has(int(n)): rev[int(n)] = []
			rev[int(n)].append(int(k))
	var h := 0
	while h < q.size():
		var s: int = int(q[h]); h += 1
		if not rev.has(s): continue
		for p2 in rev[s]:
			var p: int = int(p2)
			if not dist.has(p):
				dist[p] = int(dist[s]) + 1
				q.append(p)
	_PD = dist
static func _oid(top: String, north: String, east: String) -> int:
	_ensure()
	return int(_OID.get(str([top, north, east]), -1))
static func _plen(cell: int, top: String, north: String, east: String) -> int:
	_ensure()
	if cell == GOAL: return 0
	var oi: int = _oid(top, north, east)
	if oi < 0: return 99
	return int(_PD.get(cell * 24 + oi, 99))
static func _after_roll(p: Dictionary, d: String) -> Dictionary:
	var r: Array = _roll_one(str(p.top), str(p.north), str(p.east), d)
	var dest: int = _add(int(p.cell), d)
	return {"cell": dest, "top": r[0], "north": r[1], "east": r[2]}
static func _path_after(st: Dictionary, i: int, a: String) -> float:
	# one-ply, then remaining safe path. Lower is better. Banish is 80.
	var p: Dictionary = st.players[i]
	var ph: String = str(st.phase)
	if ph == "place" or ph == "banish":
		var bits: PackedStringArray = a.split(",")
		if bits.size() < 3: return 90.0
		var c: int = int(bits[1])
		var f: String = str(bits[2])
		var o: Array = _orient(f)
		var best := 90
		for d in DIRS:
			var dest: int = _legal_step(st, c, d)
			if dest < 0: continue
			var r: Array = _roll_one(str(o[0]), str(o[1]), str(o[2]), d)
			var v: int = _path_of(dest, str(r[0]), str(r[1]), str(r[2]))
			if v < best: best = v
		# slight preference for a lower start number (earlier turn)
		return float(best) + 0.02 * float(_num(c))
	if ph == "recolor":
		var f: String = a.substr(2) if a.begins_with("c,") else ""
		if f == "W": return 80.0
		var o: Array = _orient(f)
		return float(_plen(int(p.cell), str(o[0]), str(o[1]), str(o[2])))
	if ph == "shift":
		if not a.begins_with("s,"): return 20.0
		var bits: PackedStringArray = a.split(",")
		var j: int = int(bits[1])
		var d: String = str(bits[2]) if bits.size() > 2 else "N"
		var dest: int = _legal_step(st, int(st.players[j].cell), d)
		if dest == GOAL: return 50.0
		var r: Array = _roll_one(str(st.players[j].top), str(st.players[j].north), str(st.players[j].east), d)
		var ban: bool = dest >= 0 and (_col(dest) == "W" or str(r[0]) == "W")
		# send a closer rival farther, or back to a start
		var their: int = _dgoal(int(st.players[j].cell))
		var after: int = _dgoal(dest) if dest >= 0 else 12
		var v: float = float(_plen(int(p.cell), str(p.top), str(p.north), str(p.east)))
		v -= 0.8 * float(after - their)
		if ban: v -= 3.0
		return v
	# play
	if not DIRS.has(a): return 40.0
	var dest2: int = _legal_step(st, int(p.cell), a)
	if dest2 < 0: return 90.0
	if dest2 == GOAL: return -1.0
	var r2: Array = _roll_one(str(p.top), str(p.north), str(p.east), a)
	return float(_path_of(dest2, str(r2[0]), str(r2[1]), str(r2[2])))
static func _path_of(cell: int, top: String, north: String, east: String) -> int:
	if cell < 0: return 90
	if cell == GOAL: return 0
	if _col(cell) == "W" or top == "W":
		# banish unless a forced recolour can save a white top on a non-white square
		if _col(cell) == "W": return 80
		var S: Dictionary = _nset({"n": 0, "players": []}, cell)
		if S.has(top): return 80
		# must recolour; take the best non-white neighbour colour
		var best := 80
		for f in FACES:
			if f == "W" or not S.has(f): continue
			var o: Array = _orient(f)
			var v: int = _plen(cell, str(o[0]), str(o[1]), str(o[2]))
			if v < best: best = v
		return best
	var S2: Dictionary = _nset({"n": 0, "players": []}, cell)
	if S2.has(top):
		return _plen(cell, top, north, east)
	var best2 := 80
	for f in FACES:
		if f == "W" or not S2.has(f): continue
		var o2: Array = _orient(f)
		var v2: int = _plen(cell, str(o2[0]), str(o2[1]), str(o2[2]))
		if v2 < best2: best2 = v2
	return best2
static func bot(st: Dictionary, i: int) -> String:
	_ensure()
	var M: Array = moves(st, i)
	if M.is_empty(): return "skip"
	var best: String = str(M[0].id)
	var best_v := 9999.0
	for m in M:
		var v: float = _path_after(st, i, str(m.id))
		v += 0.0001 * float(posmod(hash([int(st.seed), i, int(st.round), str(m.id)]), 97))
		if v < best_v:
			best_v = v
			best = str(m.id)
	return best

static func ranking(st: Dictionary) -> Array:
	if (st.pts as Array).is_empty():
		var z: Array = []
		for i in st.n:
			z.append(0.02 * float(_num(int(st.players[i].cell))) if int(st.players[i].cell) >= 0 else 0.0)
		return TG.rank_rows(st, z)
	var sc: Array = []
	for v in st.pts: sc.append(float(v))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var bits: Array = []
	if int(p.cell) == GOAL: bits.append("centre")
	elif int(p.cell) >= 0: bits.append("sq %d, %s top" % [_num(int(p.cell)), CNAME[str(p.top)]])
	else: bits.append("not placed")
	if int(p.marks) > 0: bits.append("%d mark%s" % [int(p.marks), "s" if int(p.marks) != 1 else ""])
	if st.over: bits.append("%d pts" % int(p.score))
	return "  |  ".join(bits)

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	if str(st.phase) == "place": info.append("Choose a starting square and a top colour")
	else: info.append("Round %d of %d" % [int(st.round), MAXR])
	if st.over: info.append("The game is over")
	var click := {}
	if me >= 0 and not st.over and turn(st).has(me):
		for m in moves(st, me):
			var parts: Array = m.parts
			if sel.is_empty() or (parts.size() and parts[0] == (sel[0] if sel.size() else "")):
				if sel.is_empty() and parts.size() >= 1: click[str(parts[0])] = str(m.id)
				elif parts.size() >= 2: click[str(parts[1])] = str(m.id)
				elif parts.size() >= 1: click[str(parts[0])] = str(m.id)
	var S: float = 1.16 / float(N)
	var o: float = -S * (float(N) - 1.0) * 0.5
	var occ: Dictionary = _occ(st)
	for y in N:
		for x in N:
			var id: int = _id(x, y)
			var k: String = _col(id)
			var col: String = str(CHEX.get(k, "#888888"))
			var txt := ""
			if k == "K": txt = "Goal"
			elif k == "A": txt = str(_num(id))
			else: txt = str(_num(id))
			var sl := ""
			if k == "A":
				var lab: String = "Start at %d" % _num(id)
				if click.has(lab): sl = lab
			if me >= 0 and int(st.players[me].cell) >= 0:
				for d in DIRS:
					if click.has(DLAB[d]) and _legal_step(st, int(st.players[me].cell), d) == id:
						sl = DLAB[d]
			if me >= 0:
				for d in DIRS:
					var mlab: String = DLAB[d]
					# shift: after choosing a piece, dest cells use the direction part
					if sel.size() >= 1 and click.has(mlab) and str(st.phase) == "shift":
						# filled below via the piece's follow-up parts
						pass
			C.append({"x": o + S * x, "z": o + S * y, "w": S * 0.92, "d": S * 0.92, "h": 0.008 if k != "K" else 0.016, "col": col, "txt": txt, "act": "", "sel": sl})
			if occ.has(id):
				var j: int = int(occ[id])
				var t: String = str(st.players[j].top)
				var pc: String = str(CHEX.get(t, "#cfc6b0"))
				if j == me: pc = "#d4ac0d"
				var psl := ""
				var mlab: String = "Move %s" % st.players[j].name
				if click.has(mlab): psl = mlab
				C.append({"x": o + S * x, "z": o + S * y, "w": S * 0.82, "d": S * 0.82, "h": 0.05, "col": pc, "txt": str(st.players[j].name).substr(0, 1), "act": "", "sel": psl, "mine": j == me, "tip": "%s, %s top" % [st.players[j].name, CNAME[t]]})
	# banner, then colour / direction chips under the grid
	var who := "Game over"
	if not st.over:
		var tn: Array = turn(st)
		var tw: int = int(tn[0]) if not tn.is_empty() else -1
		who = "Your move" if tw == me else "%s to move" % st.players[tw].name
		if str(st.phase) == "place": who += ": choose a start and a top colour"
		elif tw == me:
			match str(st.phase):
				"recolor": who += ": change your top colour"
				"shift": who += ": move another cube"
				"banish": who += ": return to a start"
				_: who += ": roll one square"
	var mine_t: bool = me >= 0 and not st.over and turn(st).has(me)
	C.append({"x": 0.0, "z": -0.69, "w": 1.16, "d": 0.08, "h": 0.01, "col": "3a2a0c" if mine_t else "2a2230", "txt": "Round %d of %d   |   %s" % [int(st.round), MAXR, who] if str(st.phase) != "place" else who, "act": "", "sel": ""})
	if me >= 0 and not st.over:
		var chips: Array = []
		for f in FACES:
			for lab in ["Top %s" % CNAME[f], "Change to %s" % CNAME[f]]:
				if click.has(lab): chips.append([lab, str(CHEX[f])])
		for d in DIRS:
			if click.has(DLAB[d]): chips.append([DLAB[d], "6b5a3a"])
		for lab in ["No piece to move", "No legal step"]:
			if click.has(lab): chips.append([lab, "6b5a3a"])
		for q in chips.size():
			C.append({"x": (float(q) - float(chips.size() - 1) * 0.5) * 0.2, "z": 0.7, "w": 0.18, "d": 0.085, "h": 0.012, "col": chips[q][1], "txt": str(chips[q][0]).replace("Change to ", "").replace("Top ", "").capitalize(), "act": "", "sel": chips[q][0]})
		var p: Dictionary = st.players[me]
		if int(p.cell) >= 0:
			info.append("You are on %s, with a %s top" % ["the centre" if int(p.cell) == GOAL else str(_num(int(p.cell))), CNAME[str(p.top)]])
			if int(p.marks) > 0: info.append("Banishment marks: %d" % int(p.marks))
		if turn(st).has(me):
			match str(st.phase):
				"recolor": info.append("Change the top colour")
				"shift": info.append("Move another piece one square")
				"banish": info.append("Return to a starting square")
				"play": info.append("Your turn to roll")
		var hint := "Cube colour is the top face. Teal ring is you."
		if int(p.cell) >= 0: hint = "You: %s top, %d banishment marks. Teal ring is you." % [CNAME[str(p.top)], int(p.marks)]
		C.append({"x": 0.0, "z": 0.79, "w": 1.16, "d": 0.07, "h": 0.01, "col": "2a2230", "txt": hint, "act": "", "sel": ""})
	if int(st.revealed) > 0:
		info.append("Hidden rules revealed: %d of 8" % int(st.revealed))
		if int(st.revealed) <= HIDDEN.size():
			info.append(HIDDEN[int(st.revealed) - 1])
	for i in st.n:
		if int(st.players[i].cell) >= 0:
			info.append("%s, %s" % [st.players[i].name, seat_info(st, i).replace("  |  ", ", ")])
	return {"cells": C, "info": info}
