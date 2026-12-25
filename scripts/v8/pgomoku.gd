extends RefCounted
## S3 final exile "Point Gomoku" (포인트 오목), S3 episode 13.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Point Gomoku"
const INTRO := ["Point Gomoku.", "Two players. The selector marks three points, both bid points in secret, the higher bid places a stone."]
const RULES := [
	"Two players on a 15 by 15 board, one colour each. The first to make five or more in a row wins. If both make fives on the same round, the one with more fives wins; equal is a draw.",
	"Each round the selector marks three empty points (the show allowed 90 seconds to mark three points; the exact meaning of consecutive was unclear, so any three empty points are allowed). Selectors alternate each round.",
	"Each player has 10 points a round, plus half of what was left last round, rounded down. You bid a whole number, at least 1, on every marked point, in secret. The higher bid places its stone there. A tie goes to the non-selector. Bids and remaining points are never shown.",
	"As a table game, seats are split into tables of two; the first selector is set by the seed. The winner gains 3 Pieces. A full board is a draw. Stand-ins: board size 15, one game per table, no time limit on bids, a leftover seat sits out.",
]
const N := 15
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
const COLS := "ABCDEFGHJKLMNOP"

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "pieces": 3})
	var st := {"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 23]), maxi(1, n)), "seed": seed_v, "tables": [], "out": []}
	var tl: Array = TG.tables(st, 2)
	for k in tl.size():
		var s: Array = tl[k]
		if s.size() < 2:
			for q in s: st.out.append(int(q))
			continue
		var b: Array = []
		for x in N:
			var col: Array = []
			col.resize(N)
			col.fill(-1)
			b.append(col)
		var first: int = posmod(hash([seed_v, k, 29]), 2)
		st.tables.append({"id": k, "seats": s, "b": b, "sel": first, "round": 0, "phase": "pick", "spots": [], "bids": [[], []], "pend": [-1, -1],
			"pool": [10, 10], "done": false, "win": -1, "stones": 0})
	if (st.tables as Array).is_empty():
		st.over = true
	return st

static func _tof(st: Dictionary, i: int) -> int:
	for t in (st.tables as Array).size():
		if (st.tables[t].seats as Array).has(i): return t
	return -1

static func _side(T: Dictionary, i: int) -> int:
	return (T.seats as Array).find(i)

static func turn(st: Dictionary) -> Array:
	var U: Array = []
	if st.over: return U
	for T in st.tables:
		if bool(T.done): continue
		if T.phase == "pick":
			U.append(int(T.seats[int(T.sel)]))
		else:
			for s in 2:
				if int(T.pend[s]) < 0: U.append(int(T.seats[s]))
	return U

static func _spent(T: Dictionary, s: int) -> int:
	var t := 0
	for v in T.bids[s]: t += int(v)
	return t

static func _max_bid(T: Dictionary, s: int) -> int:
	var left: int = (T.spots as Array).size() - (T.bids[s] as Array).size() - 1
	return int(T.pool[s]) - _spent(T, s) - left

static func moves(st: Dictionary, i: int) -> Array:
	var t: int = _tof(st, i)
	if t < 0 or st.over: return []
	var T: Dictionary = st.tables[t]
	if bool(T.done): return []
	var s: int = _side(T, i)
	var M: Array = []
	if T.phase == "pick":
		if s != int(T.sel): return []
		for y in range(N - 1, -1, -1):
			for x in N:
				if int(T.b[x][y]) < 0 and not _marked(T, x, y):
					M.append({"id": "s:%d:%d" % [x, y], "parts": ["Col %s" % COLS[x], "Row %d" % (y + 1)]})
		return M
	if int(T.pend[s]) >= 0: return []
	for a in range(1, _max_bid(T, s) + 1):
		M.append({"id": "b:%d" % a, "parts": ["Bid %d" % a]})
	return M

static func _marked(T: Dictionary, x: int, y: int) -> bool:
	for p in T.spots:
		if int(p.x) == x and int(p.y) == y: return true
	return false

static func _empties(T: Dictionary) -> int:
	var c := 0
	for x in N:
		for y in N:
			if int(T.b[x][y]) < 0: c += 1
	return c

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if st.over: return lines
	for k in mv.keys():
		var i := int(k)
		var t: int = _tof(st, i)
		if t < 0: continue
		var T: Dictionary = st.tables[t]
		if bool(T.done): continue
		var s: int = _side(T, i)
		var id := str(mv[k])
		if T.phase == "pick" and s == int(T.sel) and id.begins_with("s:"):
			var p: PackedStringArray = id.split(":")
			if _marked(T, int(p[1]), int(p[2])) or int(T.b[int(p[1])][int(p[2])]) >= 0: continue
			T.spots.append(Vector2i(int(p[1]), int(p[2])))
			if (T.spots as Array).size() >= mini(3, _empties(T)):
				T.phase = "bid"
				lines.append("Table %d: %s marks three points." % [t + 1, st.players[i].name])
		elif T.phase == "bid" and id.begins_with("b:") and int(T.pend[s]) < 0:
			var a := clampi(int(id.substr(2)), 1, maxi(1, _max_bid(T, s)))
			T.pend[s] = a
		if T.phase == "bid" and int(T.pend[0]) >= 0 and int(T.pend[1]) >= 0:
			for q in 2:
				(T.bids[q] as Array).append(int(T.pend[q]))
				T.pend[q] = -1
			if (T.bids[0] as Array).size() >= (T.spots as Array).size():
				_resolve(st, T, lines)
	var all := true
	for T2 in st.tables:
		if not bool(T2.done): all = false
	if all: st.over = true
	return lines

static func _resolve(st: Dictionary, T: Dictionary, lines: Array) -> void:
	var sel: int = int(T.sel)
	for k in (T.spots as Array).size():
		var p: Vector2i = T.spots[k]
		var a0: int = int(T.bids[0][k])
		var a1: int = int(T.bids[1][k])
		var w: int
		if a0 == a1: w = 1 - sel
		else: w = 0 if a0 > a1 else 1
		T.b[p.x][p.y] = w
		T.stones = int(T.stones) + 1
		lines.append("%s takes %s%d." % [st.players[T.seats[w]].name, COLS[p.x], p.y + 1])
	var f0 := _fives(T.b, 0)
	var f1 := _fives(T.b, 1)
	T.round = int(T.round) + 1
	if f0 > 0 or f1 > 0 or _empties(T) == 0:
		T.done = true
		if f0 > f1: T.win = 0
		elif f1 > f0: T.win = 1
		if int(T.win) >= 0:
			var wi: int = int(T.seats[int(T.win)])
			st.players[wi].pieces = int(st.players[wi].pieces) + 3
			lines.append("%s makes five and wins table %d, gaining 3 Pieces." % [st.players[wi].name, int(T.id) + 1])
		else:
			lines.append("Table %d ends in a draw." % (int(T.id) + 1))
		return
	for q in 2:
		T.pool[q] = 10 + (int(T.pool[q]) - _spent(T, q)) / 2
		T.bids[q] = []
	T.spots = []
	T.phase = "pick"
	T.sel = 1 - sel

static func _fives(b: Array, w: int) -> int:
	var c := 0
	for x in N:
		for y in N:
			if int(b[x][y]) != w: continue
			for d in DIRS:
				var px: int = x - d.x
				var py: int = y - d.y
				if px >= 0 and py >= 0 and px < N and py < N and int(b[px][py]) == w: continue
				var r := 0
				var xx: int = x
				var yy: int = y
				while xx >= 0 and yy >= 0 and xx < N and yy < N and int(b[xx][yy]) == w:
					r += 1
					xx += d.x
					yy += d.y
				if r >= 5: c += 1
	return c

## value of putting colour w on an empty point
static func _val(b: Array, x: int, y: int, w: int) -> float:
	var tot := 0.0
	for d in DIRS:
		var run := 1
		var open := 0
		for sgn in [1, -1]:
			var xx: int = x + d.x * sgn
			var yy: int = y + d.y * sgn
			while xx >= 0 and yy >= 0 and xx < N and yy < N and int(b[xx][yy]) == w:
				run += 1
				xx += d.x * sgn
				yy += d.y * sgn
			if xx >= 0 and yy >= 0 and xx < N and yy < N and int(b[xx][yy]) < 0: open += 1
		if run >= 5: tot += 100000.0
		elif run == 4: tot += 6000.0 if open == 2 else (2500.0 if open == 1 else 0.0)
		elif run == 3: tot += 500.0 if open == 2 else (60.0 if open == 1 else 0.0)
		elif run == 2: tot += 40.0 if open == 2 else (6.0 if open == 1 else 0.0)
		else: tot += 3.0 if open == 2 else 1.0
	return tot

static func _w(T: Dictionary, x: int, y: int, s: int) -> float:
	var near := 0.0
	return _val(T.b, x, y, s) + 0.85 * _val(T.b, x, y, 1 - s) + near - 0.1 * (absf(x - 7.0) + absf(y - 7.0))

static func bot(st: Dictionary, i: int) -> String:
	var t: int = _tof(st, i)
	if t < 0: return "pass"
	var T: Dictionary = st.tables[t]
	var s: int = _side(T, i)
	if T.phase == "pick":
		var best := -1e18
		var bid := ""
		for x in N:
			for y in N:
				if int(T.b[x][y]) >= 0 or _marked(T, x, y): continue
				var v: float = _w(T, x, y, s) + 0.01 * float(posmod(hash([int(st.seed), x, y, int(T.round), 31]), 100))
				if v > best:
					best = v
					bid = "s:%d:%d" % [x, y]
		return bid
	var k: int = (T.bids[s] as Array).size()
	var ws: Array = []
	var sum := 0.0
	for j in range(k, (T.spots as Array).size()):
		var p: Vector2i = T.spots[j]
		var v: float = maxf(1.0, _val(T.b, p.x, p.y, s) + 0.85 * _val(T.b, p.x, p.y, 1 - s))
		ws.append(v)
		sum += v
	var budget: float = float(int(T.pool[s]) - _spent(T, s)) * 0.9
	var amt: int = int(round(budget * float(ws[0]) / sum))
	if s == int(T.sel): amt += 1
	if amt > 3: amt += posmod(hash([int(st.seed), i, int(T.round), k, 37]), 3) - 1
	return "b:%d" % clampi(amt, 1, maxi(1, _max_bid(T, s)))

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(st.players[i].pieces))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var t: int = _tof(st, i)
	if t < 0: return "%s  sits out  %d Pieces" % [st.players[i].name, int(st.players[i].pieces)]
	var T: Dictionary = st.tables[t]
	var s: int = _side(T, i)
	var role := "selector" if int(T.sel) == s and not bool(T.done) else ""
	return "%s  %s  %d points  %s  %d Pieces" % [st.players[i].name, "Black" if s == 0 else "White", int(T.pool[s]) - _spent(T, s), role, int(st.players[i].pieces)]

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var myt: int = _tof(st, me)
	for ti in (st.tables as Array).size():
		var T: Dictionary = st.tables[ti]
		var ox: float = 0.0 if ti == _shown(st, me) else 999.0
		for y in N:
			for x in N:
				var v: int = int(T.b[x][N - 1 - y])
				var col := "c4b89a"
				var h := 0.02
				if v == 0:
					col = "1a1a1a"
					h = 0.04
				elif v == 1:
					col = "f0ece0"
					h = 0.04
				var yy: int = N - 1 - y
				var txt := ""
				if _marked(T, x, yy):
					col = "c9a227"
					txt = "?"
				var act := ""
				if ti == myt and v < 0 and not _marked(T, x, yy): act = "s:%d:%d" % [x, yy]
				C.append({"x": ox + (x - 7) * 0.16, "z": (y - 7) * 0.16, "w": 0.14, "d": 0.14, "h": h, "col": col, "txt": txt, "act": act, "sel": "", "mine": ti == myt and v >= 0 and v == _side(T, me)})
		var lab := "Table %d, round %d, %s" % [ti + 1, int(T.round) + 1, "over" if bool(T.done) else ("marking" if T.phase == "pick" else "bidding")]
		info.append(lab)
	for i in st.n: info.append(seat_info(st, i) if i == me or st.over else _pub(st, i))
	C = C.filter(func(c): return absf(float(c.x)) < 50.0)   # board clarity: only your own table is drawn, centred
	return {"cells": C, "info": info}

static func _pub(st: Dictionary, i: int) -> String:
	var t: int = _tof(st, i)
	if t < 0: return "%s  sits out" % st.players[i].name
	return "%s  %s  %d Pieces" % [st.players[i].name, "Black" if _side(st.tables[t], i) == 0 else "White", int(st.players[i].pieces)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 90.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

## board clarity: the table drawn in front of you (yours, else the first)
static func _shown(st: Dictionary, me: int) -> int:
	return maxi(0, _tof(st, me)) if me >= 0 else 0
