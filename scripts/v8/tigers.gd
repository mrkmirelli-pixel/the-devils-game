## Tigers and Goats: the old hunt game on a 5x5 lattice, played as a duel on two boards at once. Each
## player has the goats on one board and the tigers on the other. Four tigers start on the corners; the
## goat side places twenty goats one per turn, then moves them. Tigers slide along the lines or jump a goat
## to take it. Five goats taken wins for the tigers; tigers with no move win for the goats. The first board
## to finish decides the duel. Turns run goat, tiger on the first board, then goat, tiger on the second, so
## each player gets two moves in a row at every switch. An odd player out duels the house.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Tigers and Goats"
const CAP := 200
const INTRO := ["Tigers and Goats.", "Two boards at once. Hunt on one, herd on the other. The first board to finish decides it."]
const RULES := ["Players are paired into duels. An odd player out duels the house.",
	"Two boards are played at once. On the left board you have the goats, on the right board the tigers; your rival the reverse.",
	"Tigers start on the four corners. Goats are placed one a turn, twenty in all, and move only once all are placed. Goats move first on each board.",
	"Pieces step along a line to an empty point. A tiger may jump a neighbouring goat to the empty point beyond and take it.",
	"Five goats taken wins that board for the tigers; tigers with no move win it for the goats. The first board to finish decides the duel.",
	"Turns run: goat then tiger on the left board, goat then tiger on the right board, and round again. After 200 moves the duel goes to whoever has taken more goats.",
	"Ranking: duel winners first, then by goats taken."]

static func _adj(p: int) -> Array:
	var x := p % 5; var y := p / 5
	var A: Array = []
	var D: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if (x + y) % 2 == 0: D += [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	for d in D:
		var nx: int = x + d.x; var ny: int = y + d.y
		if nx >= 0 and ny >= 0 and nx < 5 and ny < 5: A.append([ny * 5 + nx, d])
	return A
static func _pn(p: int) -> String: return "%s%d" % [char(65 + p % 5), p / 5 + 1]


static func _board() -> Dictionary:
	var b: Array = []; b.resize(25); b.fill(0)
	for c in [0, 4, 20, 24]: b[c] = 1
	return {"b": b, "hand": 20, "cap": 0, "side": 2, "turns": 0}

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "pts": 0.0, "g": -1, "won": 0, "took": 0})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "games": []}
	var order: Array = range(names.size())
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var k := 0
	while k < order.size():
		var a: int = order[k]
		var b: int = order[k + 1] if k + 1 < order.size() else -1   # -1 is the house
		# pl[0] has the goats on board 0 and the tigers on board 1; pl[1] the reverse
		(st.games as Array).append({"pl": [a, b], "bd": [_board(), _board()], "ply": 0, "done": false, "win": -2})
		P[a].g = (st.games as Array).size() - 1
		if b >= 0: P[b].g = (st.games as Array).size() - 1
		k += 2
	return st

## ply order: A goat b0, B tiger b0, B goat b1, A tiger b1, then again
static func _slot(g: Dictionary) -> Array:
	var k: int = int(g.ply) % 4
	return [[0, 0], [1, 0], [1, 1], [0, 1]][k]   # [player index in pl, board]
static func _mover(g: Dictionary) -> int: return int(g.pl[int(_slot(g)[0])])
static func _cur_board(g: Dictionary) -> Dictionary: return g.bd[int(_slot(g)[1])]
## seat with the tigers on board k
static func _tiger_of(g: Dictionary, k: int) -> int: return int(g.pl[1]) if k == 0 else int(g.pl[0])
static func _goat_of(g: Dictionary, k: int) -> int: return int(g.pl[0]) if k == 0 else int(g.pl[1])

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	var T: Array = []
	for g in st.games:
		if g.done: continue
		var m := _mover(g)
		if m >= 0: T.append(m)
	return T

static func _gen(b: Array, hand: int, side: int) -> Array:
	var M: Array = []
	if side == 2:
		if hand > 0:
			for p in 25:
				if b[p] == 0: M.append("p%d" % p)
			return M
		for p in 25:
			if b[p] != 2: continue
			for a in _adj(p):
				if b[a[0]] == 0: M.append("m%d,%d" % [p, a[0]])
		return M
	for p in 25:
		if b[p] != 1: continue
		for a in _adj(p):
			var q: int = a[0]
			if b[q] == 0: M.append("m%d,%d" % [p, q])
			elif b[q] == 2:
				var d: Vector2i = a[1]
				var jx: int = q % 5 + d.x; var jy: int = q / 5 + d.y
				if jx >= 0 and jy >= 0 and jx < 5 and jy < 5 and b[jy * 5 + jx] == 0: M.append("j%d,%d,%d" % [p, q, jy * 5 + jx])
	return M
static func _do(g: Dictionary, mv: String) -> void:
	var a: PackedStringArray = mv.substr(1).split(",")
	var b: Array = g.b
	match mv[0]:
		"p": b[int(a[0])] = 2; g.hand = int(g.hand) - 1
		"m": b[int(a[1])] = b[int(a[0])]; b[int(a[0])] = 0
		"j": b[int(a[2])] = 1; b[int(a[0])] = 0; b[int(a[1])] = 0; g.cap = int(g.cap) + 1
	g.side = 1 if int(g.side) == 2 else 2
	g.turns = int(g.turns) + 1

static func _lbl(mv: String) -> Array:
	var a: PackedStringArray = mv.substr(1).split(",")
	match mv[0]:
		"p": return ["Place at %s" % _pn(int(a[0]))]
		"m": return ["Piece at %s" % _pn(int(a[0])), "to %s" % _pn(int(a[1]))]
	return ["Piece at %s" % _pn(int(a[0])), "to %s" % _pn(int(a[2]))]

static func moves(st: Dictionary, i: int) -> Array:
	var gi: int = int(st.players[i].g)
	if gi < 0: return []
	var g: Dictionary = st.games[gi]
	if g.done or _mover(g) != i: return []
	var bd: Dictionary = _cur_board(g)
	return _gen(bd.b, int(bd.hand), int(bd.side)).map(func(m): return {"id": m, "parts": _lbl(m)})

static func _finish(st: Dictionary, g: Dictionary, winner: int, L: Array, why: String) -> void:
	g.done = true
	g.win = winner
	for k in 2:
		var t := _tiger_of(g, k)
		if t >= 0: st.players[t].took = int(st.players[t].took) + int(g.bd[k].cap)
	for s in g.pl:
		if int(s) < 0: continue
		var p: Dictionary = st.players[int(s)]
		p.won = 1 if int(s) == winner else 0
		p.pts = float(p.won) * 100.0 + float(p.took)
	var nm := func(s): return st.players[s].name if s >= 0 else "The house"
	L.append("%s wins the duel: %s." % [nm.call(winner), why])

static func _step(st: Dictionary, g: Dictionary, mv: String, L: Array) -> void:
	var k: int = int(_slot(g)[1])
	var bd: Dictionary = g.bd[k]
	if mv == "x": bd.side = 1 if int(bd.side) == 2 else 2
	else: _do(bd, mv)
	g.ply = int(g.ply) + 1
	if int(bd.cap) >= 5: return _finish(st, g, _tiger_of(g, k), L, "five goats taken on the %s board" % ["left", "right"][k])
	if int(bd.side) == 1 and _gen(bd.b, int(bd.hand), 1).is_empty(): return _finish(st, g, _goat_of(g, k), L, "the tigers are penned on the %s board" % ["left", "right"][k])
	if mv.begins_with("j"): L.append("A tiger takes a goat on the %s board." % ["left", "right"][k])
	if int(g.ply) >= CAP:
		# goats taken by each player as tigers; then the seat-neutral order
		var ta: int = int(g.bd[1].cap); var tb: int = int(g.bd[0].cap)
		var w: int = int(g.pl[0]) if ta > tb else (int(g.pl[1]) if tb > ta else (int(g.pl[0]) if int(g.pl[1]) < 0 or TG.rot(st, int(g.pl[0])) < TG.rot(st, int(g.pl[1])) else int(g.pl[1])))
		_finish(st, g, w, L, "time, more goats taken")

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		_step(st, st.games[int(st.players[i].g)], str(mv[i]), L)
	for g in st.games:
		var guard := 0
		while not g.done and _mover(g) < 0 and guard < 4:
			guard += 1
			_step(st, g, _best(_cur_board(g), 2), L)
	var all := true
	for g in st.games:
		if not g.done: all = false
	if all: st.over = true
	return L

# ---------- the Genius player: alpha-beta on the board it is moving on ----------
static func _ev(b: Array, hand: int, cap: int) -> float:
	# from the tigers' view
	var v := 12.0 * float(cap)
	var tm := _gen(b, hand, 1)
	var jumps := 0
	var mob := {}
	for m in tm:
		if str(m).begins_with("j"): jumps += 1
		mob[str(m).substr(1).split(",")[0]] = true
	v += 0.4 * float(tm.size()) + 3.0 * float(jumps)
	if tm.is_empty(): v -= 200.0
	v += 2.0 * float(4 - mob.size()) * -1.0
	if cap >= 5: v += 200.0
	return v
static func _ab(b: Array, hand: int, side: int, cap: int, dep: int, a: float, bt: float) -> float:
	if dep <= 0 or cap >= 5: return _ev(b, hand, cap)
	var M := _gen(b, hand, side)
	if M.is_empty(): return _ev(b, hand, cap)
	if side == 1:
		var best := -1e9
		for m in M:
			var g := {"b": b.duplicate(), "hand": hand, "cap": cap, "side": 1, "turns": 0}
			_do(g, m)
			best = maxf(best, _ab(g.b, g.hand, 2, g.cap, dep - 1, a, bt)); a = maxf(a, best)
			if bt <= a: break
		return best
	var worst := 1e9
	for m in M:
		var g := {"b": b.duplicate(), "hand": hand, "cap": cap, "side": 2, "turns": 0}
		_do(g, m)
		worst = minf(worst, _ab(g.b, g.hand, 1, g.cap, dep - 1, a, bt)); bt = minf(bt, worst)
		if bt <= a: break
	return worst
static func _best(g: Dictionary, dep: int, off: int = 0) -> String:
	var side: int = int(g.side)
	var M := _gen(g.b, int(g.hand), side)
	if M.is_empty(): return "x"
	var best: String = M[0]
	var bv := -1e9
	for jj in M.size():
		var m: String = M[(jj + off) % M.size()]
		var c := {"b": (g.b as Array).duplicate(), "hand": g.hand, "cap": g.cap, "side": side, "turns": 0}
		_do(c, m)
		var v := _ab(c.b, c.hand, c.side, c.cap, dep - 1, -1e9, 1e9)
		if side == 2: v = -v
		if v > bv + 1e-6: bv = v; best = m
	return best
static func bot(st: Dictionary, i: int) -> String:
	var g: Dictionary = st.games[int(st.players[i].g)]
	var opp: int = int(g.pl[1]) if int(g.pl[0]) == i else int(g.pl[0])
	var dep: int = 3 if opp == int(st.get("hum", -1)) else 2
	return _best(_cur_board(g), dep, posmod(TG.rot(st, i) + int(g.ply), 97))

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(st.players[i].pts))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var g: Dictionary = st.games[int(st.players[i].g)]
	if g.done: return ("won" if int(g.win) == i else "lost") + ", took %d" % int(st.players[i].took)
	var o: int = int(g.pl[1]) if int(g.pl[0]) == i else int(g.pl[0])
	return "vs %s" % (st.players[o].name if o >= 0 else "the house")

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var gi: int = int(st.players[me].g) if me >= 0 else 0
	var g: Dictionary = st.games[gi]
	var C: Array = []
	var S := 0.13
	var M: Array = moves(st, me) if me >= 0 else []
	var lvl := sel.size()
	var click := {}
	for m in M:
		var ok := true
		for k in lvl:
			if k >= (m.parts as Array).size() or m.parts[k] != sel[k]: ok = false
		if ok and lvl < (m.parts as Array).size(): click[m.parts[lvl]] = true
	var active: int = int(_slot(g)[1])
	for k in 2:
		var bd: Dictionary = g.bd[k]
		var ox: float = (-0.38 if k == 0 else 0.38) - S * 2.0
		var oz := -S * 2.0
		for y in 5:
			C.append({"x": ox + S * 2.0, "z": oz + S * y, "w": S * 4 + 0.01, "d": 0.008, "h": 0.003, "col": "#3a2a20", "txt": "", "act": ""})
			C.append({"x": ox + S * y, "z": oz + S * 2.0, "w": 0.008, "d": S * 4 + 0.01, "h": 0.003, "col": "#3a2a20", "txt": "", "act": ""})
		for p in 25:
			var nm := _pn(p)
			var sl := ""
			if k == active:
				for pre in ["Place at ", "Piece at ", "to "]:
					if click.has(pre + nm): sl = pre + nm
			var v: int = bd.b[p]
			C.append({"x": ox + S * (p % 5), "z": oz + S * (p / 5), "w": 0.05 if v == 0 else 0.075, "d": 0.05 if v == 0 else 0.075, "h": 0.004 if v == 0 else (0.05 if v == 1 else 0.03),
				"col": ("#f3e3a0" if sl != "" else "#bfb39a") if v == 0 else ("#d35400" if v == 1 else "#ecf0f1"), "txt": "", "act": "", "sel": sl, "mine": me >= 0 and v > 0 and me == (_tiger_of(g, k) if v == 1 else _goat_of(g, k))})
	var nmf := func(s): return st.players[s].name if s >= 0 else "the house"
	var info: Array = ["Left board: %s goats, %s tigers. Right board: the reverse." % [nmf.call(int(g.pl[0])), nmf.call(int(g.pl[1]))],
		"Left: %d to place, %d taken.  Right: %d to place, %d taken." % [int(g.bd[0].hand), int(g.bd[0].cap), int(g.bd[1].hand), int(g.bd[1].cap)],
		"Now moving on the %s board." % ["left", "right"][active]]
	return {"cells": C, "info": info}
