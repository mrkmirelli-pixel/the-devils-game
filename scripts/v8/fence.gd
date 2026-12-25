## Fence Line: a 7x7 board per table of up to four. Each player places two counters. On your turn, move
## one counter up to two steps in straight lines, without passing walls or counters, then build a wall
## on one side of the square it stopped on. When no area holds two players' counters, each player scores
## the squares in their closed areas. Tables are compared by squares, then by the largest single area.
## Once per game, on your turn, you may knock down one wall beside one of your counters before moving.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Fence Line"
const N := 7
const INTRO := ["Fence Line.", "Move, then build. When the walls close, the squares you hold are your score."]
const RULES := ["Tables of up to four share a 7 by 7 board. Each player places two counters, one at a time, in turn.",
	"On your turn move one counter zero, one or two steps, up, down, left or right, never through a wall or another counter.",
	"Then build a wall on one side of the square that counter stopped on.", "When no open area holds two players' counters, the board is closed. Your score is the number of squares in your closed areas.",
	"Once per game, on your turn, you may knock down one wall on a side of a square holding your counter, then move and build as usual.",
	"Every table is ranked together by squares; a tie goes to the larger single area."]
const DIRS := {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "w": Vector2i(-1, 0), "e": Vector2i(1, 0)}
const DNAME := {"n": "north", "s": "south", "w": "west", "e": "east"}
const COLS := ["#c0392b", "#2e86c1", "#d4ac0d", "#27ae60"]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "pcs": [], "score": 0, "t": 0, "done": false, "brk": 1, "big": 0})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "tabs": [], "turns": 0}
	var T: Array = TG.tables(st, 4)
	var tabs: Array = []
	for t in T.size():
		var order: Array = T[t]
		var place: Array = order + order.duplicate()
		var rev: Array = order.duplicate(); rev.reverse()
		place = order + rev
		for i in order: P[i].t = t
		tabs.append({"seats": order, "walls": {}, "place": place, "pi": 0, "turn": 0, "closed": false, "moves": 0})
	st.tabs = tabs
	return st

static func label(c: Vector2i) -> String: return "%s%d" % [char(65 + c.x), c.y + 1]

static func _occ(tb: Dictionary, st: Dictionary) -> Dictionary:
	var o := {}
	for i in tb.seats:
		for c in st.players[i].pcs: o[c] = i
	return o
static func _wkey(c: Vector2i, d: String) -> String:
	var dv: Vector2i = DIRS[d]
	var o := c + dv
	var a := c if (c.x < o.x or c.y < o.y) else o
	return "%s%d,%d" % ["h" if dv.y != 0 else "v", a.x, a.y]
static func _open(tb: Dictionary, c: Vector2i, d: String) -> bool:
	var o: Vector2i = c + DIRS[d]
	if o.x < 0 or o.y < 0 or o.x >= N or o.y >= N: return false
	return not (tb.walls as Dictionary).has(_wkey(c, d))

static func _cur(st: Dictionary, tb: Dictionary) -> int:
	if tb.closed: return -1
	if int(tb.pi) < (tb.place as Array).size(): return int(tb.place[int(tb.pi)])
	return int(tb.seats[int(tb.turn) % (tb.seats as Array).size()])

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	var A: Array = []
	for tb in st.tabs:
		var c := _cur(st, tb)
		if c >= 0: A.append(c)
	return A

static func moves(st: Dictionary, i: int) -> Array:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	var occ := _occ(tb, st)
	var M: Array = []
	if int(tb.pi) < (tb.place as Array).size():
		for y in N:
			for x in N:
				var c := Vector2i(x, y)
				if not occ.has(c): M.append({"id": "p%d,%d" % [x, y], "parts": ["Place at %s" % label(c)]})
		return M
	if int(st.players[i].brk) > 0:
		for s0 in st.players[i].pcs:
			for d0 in DIRS:
				var o0: Vector2i = s0 + DIRS[d0]
				if o0.x < 0 or o0.y < 0 or o0.x >= N or o0.y >= N: continue
				var wk := _wkey(s0, d0)
				if (tb.walls as Dictionary).has(wk): M.append({"id": "b" + wk, "parts": ["Knock down the wall %s of %s" % [DNAME[d0], label(s0)]]})
	for k in (st.players[i].pcs as Array).size():
		var s: Vector2i = st.players[i].pcs[k]
		var dests := {s: true}
		for d1 in DIRS:
			if not _open(tb, s, d1): continue
			var a: Vector2i = s + DIRS[d1]
			if occ.has(a): continue
			dests[a] = true
			for d2 in DIRS:
				if not _open(tb, a, d2): continue
				var b: Vector2i = a + DIRS[d2]
				if occ.has(b) and b != s: continue
				dests[b] = true
		for c in dests:
			for d in ["n", "e", "s", "w"]:
				if _open(tb, c, d):
					M.append({"id": "m%d,%d,%d,%s" % [k, c.x, c.y, d], "parts": ["Counter at %s" % label(s), "to %s" % label(c), "wall %s" % DNAME[d]]})
	return M

## the open areas of one table: list of {cells, owners}
static func _areas(st: Dictionary, tb: Dictionary) -> Array:
	var occ := _occ(tb, st)
	var seen := {}
	var R: Array = []
	for y in N:
		for x in N:
			var c0 := Vector2i(x, y)
			if seen.has(c0): continue
			var q: Array = [c0]
			seen[c0] = true
			var cells := 0
			var own := {}
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				cells += 1
				if occ.has(c): own[occ[c]] = true
				for d in DIRS:
					if _open(tb, c, d):
						var o: Vector2i = c + DIRS[d]
						if not seen.has(o): seen[o] = true; q.append(o)
			R.append({"cells": cells, "own": own.keys()})
	return R

static func _close_check(st: Dictionary, tb: Dictionary) -> bool:
	var A := _areas(st, tb)
	for a in A:
		if (a.own as Array).size() > 1: return false
	for i in tb.seats: st.players[i].score = 0; st.players[i].big = 0
	for a in A:
		if (a.own as Array).size() == 1:
			var o: int = int(a.own[0])
			st.players[o].score += int(a.cells)
			st.players[o].big = maxi(int(st.players[o].big), int(a.cells))
	return true

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		var id: String = mv[i]
		if id == "x":
			tb.turn = int(tb.turn) + 1
			continue
		if id[0] == "b":
			# the once-a-game knock-down: the same player then moves and builds
			(tb.walls as Dictionary).erase(id.substr(1))
			st.players[i].brk = 0
			L.append("%s knocks down a wall." % st.players[i].name)
			continue
		var s: PackedStringArray = id.substr(1).split(",")
		if id[0] == "p":
			(st.players[i].pcs as Array).append(Vector2i(int(s[0]), int(s[1])))
			tb.pi = int(tb.pi) + 1
		else:
			var k := int(s[0])
			var c := Vector2i(int(s[1]), int(s[2]))
			st.players[i].pcs[k] = c
			tb.walls[_wkey(c, s[3])] = true
			tb.moves = int(tb.moves) + 1
			L.append("%s moves to %s and builds a wall %s." % [st.players[i].name, label(c), DNAME[s[3]]])
			if _close_check(st, tb) or int(tb.moves) > 160:
				tb.closed = true
				if int(tb.moves) > 160: _vor_score(st, tb)
				L.append("Table %d is closed." % (int(st.players[i].t) + 1))
		# next player at this table with a move
		if not tb.closed and int(tb.pi) >= (tb.place as Array).size():
			var ns: int = (tb.seats as Array).size()
			var found := false
			for step in ns:
				tb.turn = int(tb.turn) + 1
				var nx: int = int(tb.seats[int(tb.turn) % ns])
				if _active(st, tb, nx) and moves(st, nx).size() > 0: found = true; break
			if not found:
				tb.closed = true
				_vor_score(st, tb)
	st.turns = int(st.turns) + 1
	var all := true
	for tb in st.tabs:
		if not tb.closed: all = false
	if all: st.over = true
	return L

## a player still shares an area with a rival
static func _active(st: Dictionary, tb: Dictionary, i: int) -> bool:
	for a in _areas(st, tb):
		if (a.own as Array).has(i) and (a.own as Array).size() > 1: return true
	return false

# ---------- the Genius player ----------
## squares each player reaches first (shared ties split), walls respected
static func _vor(st: Dictionary, tb: Dictionary) -> Dictionary:
	var dist := {}
	var who := {}
	var q: Array = []
	for i in tb.seats:
		for c in st.players[i].pcs:
			dist[c] = 0; who[c] = [i]; q.append(c)
	var h := 0
	while h < q.size():
		var c: Vector2i = q[h]; h += 1
		for d in DIRS:
			if not _open(tb, c, d): continue
			var o: Vector2i = c + DIRS[d]
			if not dist.has(o):
				dist[o] = int(dist[c]) + 1; who[o] = (who[c] as Array).duplicate(); q.append(o)
			elif int(dist[o]) == int(dist[c]) + 1:
				for w in who[c]:
					if not (who[o] as Array).has(w): who[o].append(w)
	var sc := {}
	for i in tb.seats: sc[i] = 0.0
	for c in who:
		var w: Array = who[c]
		for k in w: sc[k] += 1.0 / float(w.size())
	return sc
static func _vor_score(st: Dictionary, tb: Dictionary) -> void:
	var v := _vor(st, tb)
	for i in tb.seats: st.players[i].score = int(round(float(v[i])))

static func _eval(st: Dictionary, tb: Dictionary, i: int) -> float:
	var v := _vor(st, tb)
	var best := 0.0
	for j in tb.seats:
		if j != i: best = maxf(best, float(v[j]))
	# closed areas are certain: weigh them over contested reach
	var sure := 0.0
	for a in _areas(st, tb):
		if (a.own as Array).size() == 1 and int(a.own[0]) == i: sure += float(a.cells)
	# keep the once-a-game knock-down unless using it gains more than this
	return float(v[i]) - 0.6 * best + 0.3 * sure + 1.5 * float(st.players[i].brk)

static func bot(st: Dictionary, i: int) -> String:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	var M: Array = moves(st, i)
	if M.is_empty(): return "x"
	var bv := -1e9
	var best: String = M[0].id
	var off: int = TG.rot(st, i) * 7
	for jj in M.size():
		var m: Dictionary = M[(jj + off) % M.size()]
		var sv := _snap(st, tb)
		apply_quiet(st, tb, i, m.id)
		var v := _eval(st, tb, i)
		_restore(st, tb, sv)
		if v > bv + 1e-6: bv = v; best = m.id
	return best

static func _snap(st: Dictionary, tb: Dictionary) -> Dictionary:
	var pc := {}
	var br := {}
	for i in tb.seats:
		pc[i] = (st.players[i].pcs as Array).duplicate()
		br[i] = int(st.players[i].brk)
	return {"pc": pc, "w": (tb.walls as Dictionary).duplicate(), "br": br}
static func _restore(st: Dictionary, tb: Dictionary, sv: Dictionary) -> void:
	for i in sv.pc:
		st.players[i].pcs = sv.pc[i]
		st.players[i].brk = sv.br[i]
	tb.walls = sv.w
static func apply_quiet(st: Dictionary, tb: Dictionary, i: int, id: String) -> void:
	if id[0] == "b":
		(tb.walls as Dictionary).erase(id.substr(1))
		st.players[i].brk = 0
		return
	var s: PackedStringArray = id.substr(1).split(",")
	if id[0] == "p": (st.players[i].pcs as Array).append(Vector2i(int(s[0]), int(s[1]))); return
	var c := Vector2i(int(s[1]), int(s[2]))
	st.players[i].pcs[int(s[0])] = c
	tb.walls[_wkey(c, s[3])] = true

static func score(st: Dictionary, i: int) -> float: return float(st.players[i].score) + 0.01 * float(st.players[i].big)
static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(score(st, i))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	return "table %d  |  %d squares" % [int(st.players[i].t) + 1, int(st.players[i].score)]

## squares of areas that hold exactly one player's counters, mapped to that player (shown as tints once walls exist)
static func _owner_map(st: Dictionary, tb: Dictionary) -> Dictionary:
	var R := {}
	if (tb.walls as Dictionary).is_empty(): return R
	var occ := _occ(tb, st)
	var seen := {}
	for y in N:
		for x in N:
			var c0 := Vector2i(x, y)
			if seen.has(c0): continue
			var q: Array = [c0]; seen[c0] = true
			var mem: Array = []; var own := {}
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				mem.append(c)
				if occ.has(c): own[occ[c]] = true
				for d in DIRS:
					if _open(tb, c, d):
						var o2: Vector2i = c + DIRS[d]
						if not seen.has(o2): seen[o2] = true; q.append(o2)
			if own.size() == 1 and mem.size() < N * N / 2:
				for c in mem: R[c] = own.keys()[0]
	return R

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var tbi: int = int(st.players[me].t) if me >= 0 else 0
	var tb: Dictionary = st.tabs[tbi]
	var C: Array = []
	var S := 0.16
	var o := -S * 3.0
	var occ := _occ(tb, st)
	var M: Array = moves(st, me) if me >= 0 and _cur(st, tb) == me else []
	var lvl := sel.size()
	var clickable := {}
	for m in M:
		var ok := true
		for k in lvl:
			if m.parts[k] != sel[k]: ok = false
		if ok and lvl < (m.parts as Array).size(): clickable[m.parts[lvl]] = true
	# closed areas held by one player are tinted in that colour
	var own_at := _owner_map(st, tb)
	for y in N:
		for x in N:
			var c := Vector2i(x, y)
			var nm := label(c)
			var sl := ""
			for pre in ["Place at ", "Counter at ", "to "]:
				if clickable.has(pre + nm): sl = pre + nm
			var col := "#e2d6b8" if sl == "" else "#f3e3a0"
			if sl == "" and own_at.has(c): col = Color("#e2d6b8").lerp(Color(COLS[(tb.seats as Array).find(own_at[c]) % 4]), 0.38).to_html(false)
			C.append({"x": o + S * x, "z": o + S * y, "w": S * 0.94, "d": S * 0.94, "h": 0.006, "col": col, "txt": "", "act": "", "sel": sl})
			if occ.has(c):
				var ow: int = int(occ[c])
				C.append({"x": o + S * x, "z": o + S * y, "w": S * 0.62, "d": S * 0.62, "h": 0.05, "col": COLS[(tb.seats as Array).find(ow) % 4], "txt": str(st.players[ow].name).substr(0, 1), "act": "", "sel": sl, "mine": ow == me})
	for k in tb.walls:
		var s: String = k
		var p: PackedStringArray = s.substr(1).split(",")
		var x := int(p[0]); var y := int(p[1])
		if s[0] == "h": C.append({"x": o + S * x, "z": o + S * (y + 0.5), "w": S * 0.98, "d": 0.022, "h": 0.06, "col": "#b97c3c", "txt": "", "act": "", "gl": "fence"})
		else: C.append({"x": o + S * (x + 0.5), "z": o + S * y, "w": 0.022, "d": S * 0.98, "h": 0.06, "col": "#b97c3c", "txt": "", "act": "", "gl": "fence"})
	# coordinate labels
	for i in N:
		C.append({"x": o + S * i, "z": o - S * 0.72, "w": S * 0.5, "d": S * 0.3, "h": 0.006, "col": "#4a3018", "txt": char(65 + i), "act": ""})
		C.append({"x": o - S * 0.72, "z": o + S * i, "w": S * 0.3, "d": S * 0.5, "h": 0.006, "col": "#4a3018", "txt": str(i + 1), "act": ""})
	# wall slots around the chosen destination
	if lvl == 2:
		var dst: String = str(sel[1]).substr(3)
		var dc := Vector2i(dst.unicode_at(0) - 65, int(dst.substr(1)) - 1)
		for d in DIRS:
			var lab: String = "wall %s" % DNAME[d]
			if clickable.has(lab):
				var dv: Vector2i = DIRS[d]
				C.append({"x": o + S * (dc.x + dv.x * 0.5), "z": o + S * (dc.y + dv.y * 0.5), "w": S * (0.9 if dv.y != 0 else 0.03), "d": S * (0.9 if dv.x != 0 else 0.03), "h": 0.03, "col": "#d8b45a", "txt": "", "act": "", "sel": lab, "gl": "fence", "gt": "slot"})
	var info: Array = ["Table %d" % (tbi + 1)]
	for i in tb.seats: info.append("%s: %s" % [st.players[i].name, ["red", "blue", "yellow", "green"][(tb.seats as Array).find(i) % 4]])
	return {"cells": C, "info": info}
