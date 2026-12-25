## Wall Go II (월 고 2): three players on a 7 by 7 board (S3 prison day 4, episode 10 transcript). Each has a square and a round
## counter. Move, then build a wall on a side of the square you stopped on. When walls part every counter, the largest
## territory survives; the other two replay with four counters each and no wall breaker.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Wall Go II"
const N := 7
const INTRO := ["Wall Go II.", "Move a counter, then build a wall. When the walls part every player, the biggest territory survives."]
const RULES := ["Tables of three share a 7 by 7 board (the board size was not stated on air, so 7 by 7 is a stand-in). Each player has one square counter and one round counter. Leftover players sit out and rank below.",
	"Placement: starting with the first player, each places either counter on any free square; the second counter is placed in reverse player order.",
	"The square counter moves one or two squares in a straight line. The round counter moves one square, or one square and then turns left or right for one more square (so it can end on a diagonal square if the corner route is open). Stand-in: a counter must leave its square, never returns through it, and cannot pass through or end on another counter.",
	"After moving you must build a wall on one side of the square your counter is on, on a side with no wall. Stand-in: the outer edge of the board takes no walls. If no side is free, that move is not allowed.",
	"Each player has one wall breaker in the first game. It can remove one wall that directly blocks the path of the move being made. Breaking is chosen with the destination (marked break).",
	"Each turn lasts 90 seconds. On air a wall is placed at random when time runs out; here the bot move is played instead.",
	"The game ends when walls part every counter from every rival. Each player's territory is the squares in the areas holding only their counters. A tie goes to the player with the single largest connected territory, then to the seat order.",
	"The largest territory survives and earns the Piece. The other two play a rematch on a fresh board: each has two square and two round counters, placed in a snake order (the better first-game result places first; the show did not state this), and no wall breaker. The larger territory in the rematch survives; the other is eliminated.",
	"A table of two plays the same first game (one square and one round counter, wall breaker allowed) and the larger territory survives, with no rematch. Stand-in: all tables are ranked together by result (three-player winner, then rematch or two-player winner, then the eliminated), then squares. A game that has not closed after 160 moves is scored by the squares each player reaches first."]
const DIRS := {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "w": Vector2i(-1, 0), "e": Vector2i(1, 0)}
const DNAME := {"n": "north", "s": "south", "w": "west", "e": "east"}
const COLS := ["#c0392b", "#2e86c1", "#d4ac0d", "#27ae60"]
const TNAME := ["Square", "Round"]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "pcs": [], "typ": [], "score": 0, "t": 0, "brk": 1, "big": 0, "res": 0})
	var st := {"n": names.size(), "players": P, "over": false, "rot": int(hash([seed_v, names.size(), "wallgo"]) % names.size()), "tabs": [], "turns": 0}
	var T: Array = TG.tables(st, 3)
	var tabs: Array = []
	for t in T.size():
		var order: Array = T[t]
		for i in order: P[i].t = t
		var tb := {"seats": order, "all": order.duplicate(), "walls": {}, "place": [], "pi": 0, "turn": 0, "closed": false, "moves": 0, "stage": 0, "need": 1}
		_start_place(tb, order, 1)
		tabs.append(tb)
	st.tabs = tabs
	return st

static func _start_place(tb: Dictionary, order: Array, need: int) -> void:
	var pl: Array = []
	var rev: Array = order.duplicate(); rev.reverse()
	for r in need * 2: pl += (order if r % 2 == 0 else rev)
	tb.place = pl; tb.pi = 0; tb.turn = 0; tb.need = need; tb.moves = 0

static func _start_rematch(st: Dictionary, tb: Dictionary, two: Array) -> void:
	tb.stage = 1; tb.seats = two; tb.walls = {}; tb.closed = false
	for i in two:
		st.players[i].pcs = []; st.players[i].typ = []; st.players[i].brk = 0
	_start_place(tb, two, 2)

static func label(c: Vector2i) -> String: return "%s%d" % [char(65 + c.x), c.y + 1]
static func _inb(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N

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
	if not _inb(c + DIRS[d]): return false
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

static func decision_sec(_st: Dictionary, _i: int) -> float: return 90.0
static func on_timeout(st: Dictionary, i: int) -> String: return bot(st, i)

## every legal step plan of one counter: {dest, brk (wall key or "")}
static func _plans(tb: Dictionary, occ: Dictionary, s: Vector2i, typ: int, may_break: bool) -> Array:
	var R: Array = []
	var seen := {}
	var paths: Array = []   # each: list of [from, dir]
	for d1 in DIRS:
		paths.append([[s, d1]])
		if typ == 0: paths.append([[s, d1], [s + DIRS[d1], d1]])
		else:
			var perp: Array = ["e", "w"] if d1 in ["n", "s"] else ["n", "s"]
			for d2 in perp: paths.append([[s, d1], [s + DIRS[d1], d2]])
	for p in paths:
		var cell := s
		var broken := ""
		var ok := true
		for st1 in p:
			var f: Vector2i = st1[0]
			var d: String = st1[1]
			var o: Vector2i = f + DIRS[d]
			if not _inb(o) or occ.has(o): ok = false; break
			if (tb.walls as Dictionary).has(_wkey(f, d)):
				if not may_break or broken != "": ok = false; break
				broken = _wkey(f, d)
			cell = o
		if not ok: continue
		var key := "%d,%d,%s" % [cell.x, cell.y, broken]
		if seen.has(key): continue
		seen[key] = true
		R.append({"dest": cell, "brk": broken})
	return R

static func moves(st: Dictionary, i: int) -> Array:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	if _cur(st, tb) != i: return []
	var occ := _occ(tb, st)
	var M: Array = []
	var P: Dictionary = st.players[i]
	if int(tb.pi) < (tb.place as Array).size():
		var cnt := [0, 0]
		for t in P.typ: cnt[int(t)] += 1
		for t in 2:
			if cnt[t] >= int(tb.need): continue
			for y in N:
				for x in N:
					var c := Vector2i(x, y)
					if not occ.has(c): M.append({"id": "p%d,%d,%d" % [t, x, y], "parts": ["Place %s" % String(TNAME[t]).to_lower(), "at %s" % label(c)]})
		return M
	for k in (P.pcs as Array).size():
		var s: Vector2i = P.pcs[k]
		var t: int = int(P.typ[k])
		for pl in _plans(tb, occ, s, t, int(P.brk) > 0):
			var c: Vector2i = pl.dest
			var bk: String = pl.brk
			for d in DIRS:
				var o: Vector2i = c + DIRS[d]
				if not _inb(o): continue
				var wk := _wkey(c, d)
				if (tb.walls as Dictionary).has(wk) and wk != bk: continue
				M.append({"id": "m%d:%d:%d:%s:%s" % [k, c.x, c.y, d, bk if bk != "" else "-"],
					"parts": ["%s at %s" % [TNAME[t], label(s)], "to %s%s" % [label(c), " break" if bk != "" else ""], "wall %s" % DNAME[d]]})
	return M

## the open areas of one table: list of {cells, own}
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

static func _active(st: Dictionary, tb: Dictionary, i: int) -> bool:
	for a in _areas(st, tb):
		if (a.own as Array).has(i) and (a.own as Array).size() > 1: return true
	return false

## seats of a closed game ordered best first
static func _order(st: Dictionary, tb: Dictionary) -> Array:
	var o: Array = (tb.seats as Array).duplicate()
	o.sort_custom(func(a, b):
		if int(st.players[a].score) != int(st.players[b].score): return int(st.players[a].score) > int(st.players[b].score)
		if int(st.players[a].big) != int(st.players[b].big): return int(st.players[a].big) > int(st.players[b].big)
		return TG.rot(st, a) < TG.rot(st, b))
	return o

static func _finish(st: Dictionary, tb: Dictionary, L: Array) -> void:
	var o := _order(st, tb)
	if int(tb.stage) == 0 and o.size() == 2:
		st.players[o[0]].res = 2
		st.players[o[1]].res = 1
		tb.closed = true
		L.append("%s holds the larger territory and survives." % st.players[o[0]].name)
	elif int(tb.stage) == 0:
		st.players[o[0]].res = 3
		L.append("%s holds the largest territory and survives." % st.players[o[0]].name)
		for i in o: st.players[i].msc = st.players[i].score
		_start_rematch(st, tb, [o[1], o[2]])
		L.append("%s and %s play the rematch." % [st.players[o[1]].name, st.players[o[2]].name])
	else:
		st.players[o[0]].res = 2
		st.players[o[1]].res = 1
		tb.closed = true
		L.append("%s wins the rematch." % st.players[o[0]].name)

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		var id: String = mv[i]
		var P: Dictionary = st.players[i]
		if id == "x":
			pass
		elif id[0] == "p":
			var s: PackedStringArray = id.substr(1).split(",")
			(P.pcs as Array).append(Vector2i(int(s[1]), int(s[2])))
			(P.typ as Array).append(int(s[0]))
			tb.pi = int(tb.pi) + 1
			L.append("%s places the %s counter at %s." % [P.name, String(TNAME[int(s[0])]).to_lower(), label(Vector2i(int(s[1]), int(s[2])))])
		else:
			var s: PackedStringArray = id.substr(1).split(":")
			var c := Vector2i(int(s[1]), int(s[2]))
			if s[4] != "-":
				(tb.walls as Dictionary).erase(s[4])
				P.brk = 0
				L.append("%s breaks a wall." % P.name)
			P.pcs[int(s[0])] = c
			tb.walls[_wkey(c, s[3])] = true
			tb.moves = int(tb.moves) + 1
			L.append("%s moves to %s and builds a wall %s." % [P.name, label(c), DNAME[s[3]]])
			if _close_check(st, tb): _finish(st, tb, L)
			elif int(tb.moves) > 160:
				_vor_score(st, tb); _finish(st, tb, L)
		if (id == "x" or id[0] == "m") and not tb.closed and int(tb.pi) >= (tb.place as Array).size():
			_advance(st, tb, L)
	st.turns = int(st.turns) + 1
	var all := true
	for tb in st.tabs:
		if not tb.closed: all = false
	if all: st.over = true
	return L

static func _advance(st: Dictionary, tb: Dictionary, L: Array) -> void:
	var ns: int = (tb.seats as Array).size()
	var found := false
	for step in ns:
		tb.turn = int(tb.turn) + 1
		var nx: int = int(tb.seats[int(tb.turn) % ns])
		if _active(st, tb, nx) and moves_any(st, tb, nx): found = true; break
	if not found:
		_vor_score(st, tb)
		_finish(st, tb, L)

static func moves_any(st: Dictionary, tb: Dictionary, i: int) -> bool:
	var occ := _occ(tb, st)
	var P: Dictionary = st.players[i]
	for k in (P.pcs as Array).size():
		for pl in _plans(tb, occ, P.pcs[k], int(P.typ[k]), int(P.brk) > 0):
			for d in DIRS:
				var c: Vector2i = pl.dest
				if _inb(c + DIRS[d]):
					var wk := _wkey(c, d)
					if not (tb.walls as Dictionary).has(wk) or wk == pl.brk: return true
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
	for i in tb.seats: st.players[i].score = int(round(float(v[i]))); st.players[i].big = 0

static func _eval(st: Dictionary, tb: Dictionary, i: int) -> float:
	var v := _vor(st, tb)
	var best := 0.0
	for j in tb.seats:
		if j != i: best = maxf(best, float(v[j]))
	var sure := 0.0
	if (tb.walls as Dictionary).size() >= 6:
		for a in _areas(st, tb):
			if (a.own as Array).size() == 1 and int(a.own[0]) == i: sure += float(a.cells)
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
		if m.id[0] == "p" and (int(m.id.substr(3).split(",")[0]) + int(m.id.split(",")[2])) % 2 != 0: continue
		var sv := _snap(st, tb)
		_quiet(st, tb, i, m.id)
		var v := _eval(st, tb, i)
		_restore(st, tb, sv)
		if v > bv + 1e-6: bv = v; best = m.id
	return best

static func _snap(st: Dictionary, tb: Dictionary) -> Dictionary:
	var pc := {}
	var ty := {}
	var br := {}
	for i in tb.seats:
		pc[i] = (st.players[i].pcs as Array).duplicate()
		ty[i] = (st.players[i].typ as Array).duplicate()
		br[i] = int(st.players[i].brk)
	return {"pc": pc, "ty": ty, "w": (tb.walls as Dictionary).duplicate(), "br": br}
static func _restore(st: Dictionary, tb: Dictionary, sv: Dictionary) -> void:
	for i in sv.pc:
		st.players[i].pcs = sv.pc[i]
		st.players[i].typ = sv.ty[i]
		st.players[i].brk = sv.br[i]
	tb.walls = sv.w
static func _quiet(st: Dictionary, tb: Dictionary, i: int, id: String) -> void:
	if id[0] == "p":
		var s: PackedStringArray = id.substr(1).split(",")
		(st.players[i].pcs as Array).append(Vector2i(int(s[1]), int(s[2])))
		(st.players[i].typ as Array).append(int(s[0]))
		return
	var s2: PackedStringArray = id.substr(1).split(":")
	var c := Vector2i(int(s2[1]), int(s2[2]))
	if s2[4] != "-":
		(tb.walls as Dictionary).erase(s2[4]); st.players[i].brk = 0
	st.players[i].pcs[int(s2[0])] = c
	tb.walls[_wkey(c, s2[3])] = true

static func score(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	return float(p.res) * 100.0 + float(p.score) + 0.01 * float(p.big)
static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(score(st, i))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var tb: Dictionary = st.tabs[int(p.t)]
	var stage := "rematch" if int(tb.stage) == 1 else "first game"
	return "table %d  |  %s  |  %d squares" % [int(p.t) + 1, stage, int(p.score)]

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
	for y in N:
		for x in N:
			var c := Vector2i(x, y)
			var nm := label(c)
			var sl := ""
			for pre in ["at ", "Square at ", "Round at ", "to ", "to %s break"]:
				var key: String = (pre % nm) if pre.contains("%s") else pre + nm
				if clickable.has(key): sl = key
			if sl == "" and clickable.has("to " + nm + " break"): sl = "to " + nm + " break"
			C.append({"x": o + S * x, "z": o + S * y, "w": S * 0.92, "d": S * 0.92, "h": 0.006, "col": "#e2d6b8" if sl == "" else "#f3e3a0", "txt": "", "act": "", "sel": sl})
			if occ.has(c):
				var ow: int = int(occ[c])
				var tp := 0
				var pcs: Array = st.players[ow].pcs
				tp = int(st.players[ow].typ[pcs.find(c)])
				C.append({"x": o + S * x, "z": o + S * y, "w": S * (0.5 if tp == 0 else 0.36), "d": S * (0.5 if tp == 0 else 0.36), "h": 0.05 if tp == 0 else 0.08, "col": COLS[(tb.all as Array).find(ow) % 4], "txt": "S" if tp == 0 else "R", "act": "", "sel": sl, "mine": ow == me})
	for k in tb.walls:
		var s: String = k
		var p: PackedStringArray = s.substr(1).split(",")
		var x := int(p[0]); var y := int(p[1])
		if s[0] == "h": C.append({"x": o + S * x, "z": o + S * (y + 0.5), "w": S, "d": 0.02, "h": 0.06, "col": "#3a2a20", "txt": "", "act": ""})
		else: C.append({"x": o + S * (x + 0.5), "z": o + S * y, "w": 0.02, "d": S, "h": 0.06, "col": "#3a2a20", "txt": "", "act": ""})
	if lvl == 2:
		var dst: String = str(sel[1]).substr(3).split(" ")[0]
		var dc := Vector2i(dst.unicode_at(0) - 65, int(dst.substr(1)) - 1)
		for d in DIRS:
			var lab: String = "wall %s" % DNAME[d]
			if clickable.has(lab):
				var dv: Vector2i = DIRS[d]
				C.append({"x": o + S * (dc.x + dv.x * 0.45), "z": o + S * (dc.y + dv.y * 0.45), "w": S * (0.8 if dv.y != 0 else 0.12), "d": S * (0.8 if dv.x != 0 else 0.12), "h": 0.03, "col": "#d8b45a", "txt": "", "act": "", "sel": lab})
	var info: Array = ["Table %d  |  %s" % [tbi + 1, "rematch" if int(tb.stage) == 1 else "first game"]]
	for i in tb.all: info.append("%s: %s" % [st.players[i].name, ["red", "blue", "yellow", "green"][(tb.all as Array).find(i) % 4]])
	return {"cells": C, "info": info}
