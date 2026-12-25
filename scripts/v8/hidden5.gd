## Hidden Five (recreates the first season's secret-room Blind Gomoku). Free-style gomoku on a 15x15 board:
## five or more of your own stones in a line wins, no forbidden shapes. Every stone shows only a coloured
## face (seven colours); its owner's mark is underneath. Black picks a colour for each stone and White must
## answer with the same colour, so nobody can tell whose stone is whose: you have to remember. The stones
## turn over when someone makes five, or when the board fills (a draw).
## Players are paired and play twice, once with each colour; an odd player out plays the house.
## Score: 10 per win, plus a little for winning quickly.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Hidden Five"
const N := 15
const MEM := 24
const COLS := ["Red", "Orange", "Yellow", "Green", "Blue", "Violet", "Pink"]
const HEX := ["#a8433a", "#c47a35", "#cfae4a", "#5b8a52", "#3f6a9a", "#6d5591", "#c4788a"]
const INTRO := ["Hidden Five.", "Five in a row, but every stone looks alike underneath. Remember which are yours."]
const RULES := ["Five or more of your own stones in a line wins. No forbidden shapes. A full board is a draw.",
	"Stones show only a coloured face. Black chooses a colour for each stone and White must use the same colour, so ownership is hidden. Remember yours.",
	"Pairs play two games, once as Black and once as White. An odd player out plays the house.",
	"10 points per win, plus a little for a quick win."]
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "pts": 0.0, "g": -1, "wins": 0})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "games": []}
	var order: Array = range(names.size())
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var k := 0
	while k < order.size():
		var a: int = order[k]
		var b: int = order[k + 1] if k + 1 < order.size() else -1
		(st.games as Array).append(_fresh([a, b], 0))
		P[a].g = (st.games as Array).size() - 1
		if b >= 0: P[b].g = (st.games as Array).size() - 1
		k += 2
	return st
static func _fresh(pl: Array, leg: int) -> Dictionary:
	var bd: Array = []; bd.resize(N * N); bd.fill(-1)
	var cl: Array = []; cl.resize(N * N); cl.fill(-1)
	# pl[0] is Black in this leg; the second leg swaps colours
	return {"pl": pl, "b": bd, "c": cl, "ply": [], "turn": 0, "leg": leg, "done": false, "win": -1, "res": []}

static func _pn(p: int) -> String: return "%s%d" % [char(65 + p % N), p / N + 1]
static func turn(st: Dictionary) -> Array:
	if st.over: return []
	var T: Array = []
	for g in st.games:
		if not g.done and int(g.pl[int(g.turn)]) >= 0: T.append(int(g.pl[int(g.turn)]))
	return T

static func moves(st: Dictionary, i: int) -> Array:
	var gi: int = int(st.players[i].g)
	if gi < 0: return []
	var g: Dictionary = st.games[gi]
	if g.done or int(g.pl[int(g.turn)]) != i: return []
	var M: Array = []
	var black: bool = int(g.turn) == 0
	for p in N * N:
		if g.b[p] != -1: continue
		if black:
			for c in COLS.size(): M.append({"id": "%d,%d" % [p, c], "parts": [COLS[c], "Row %d" % (p / N + 1), "Stone at %s" % _pn(p)]})
		else: M.append({"id": "%d,-1" % p, "parts": ["Row %d" % (p / N + 1), "Stone at %s (%s)" % [_pn(p), COLS[_last_col(g)]]]})
	return M
static func _last_col(g: Dictionary) -> int:
	var pl: Array = g.ply
	return int(g.c[int(pl[pl.size() - 1])]) if pl.size() > 0 else 0

static func _five(b: Array, p: int, s: int) -> bool:
	for d in DIRS:
		var c := 1
		for sg in [1, -1]:
			var x: int = p % N + d.x * sg; var y: int = p / N + d.y * sg
			while x >= 0 and y >= 0 and x < N and y < N and b[y * N + x] == s:
				c += 1; x += d.x * sg; y += d.y * sg
		if c >= 5: return true
	return false

static func _step(st: Dictionary, gi: int, mvs: String, L: Array) -> void:
	var g: Dictionary = st.games[gi]
	var a: PackedStringArray = mvs.split(",")
	var p := int(a[0]); var c := int(a[1])
	var s: int = int(g.turn)
	if s == 1 or c < 0: c = _last_col(g)
	g.b[p] = s; g.c[p] = c; (g.ply as Array).append(p)
	g.turn = 1 - s
	var who: String = st.players[int(g.pl[s])].name if int(g.pl[s]) >= 0 else "The house"
	if _five(g.b, p, s):
		g.win = s
		L.append("Five. The stones turn over: %s wins in %d moves." % [who, (g.ply as Array).size()])
		_end_leg(st, gi, L)
	elif (g.ply as Array).size() >= N * N:
		L.append("The board is full. A draw.")
		_end_leg(st, gi, L)

static func _end_leg(st: Dictionary, gi: int, L: Array) -> void:
	var g: Dictionary = st.games[gi]
	if g.win >= 0:
		var seat: int = int(g.pl[int(g.win)])
		if seat >= 0:
			st.players[seat].wins = int(st.players[seat].wins) + 1
			st.players[seat].pts = float(st.players[seat].pts) + 10.0 + float(N * N - (g.ply as Array).size()) / 100.0
	(g.res as Array).append(int(g.pl[int(g.win)]) if g.win >= 0 else -2)
	if int(g.leg) == 0:
		var res: Array = g.res
		var ng := _fresh([g.pl[1], g.pl[0]], 1)
		ng.res = res
		st.games[gi] = ng
		L.append("Second game: colours swap.")
	else:
		g.done = true

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv: _step(st, int(st.players[i].g), mv[i], L)
	for gi in (st.games as Array).size():
		var guard := 0
		while not st.games[gi].done and int(st.games[gi].pl[int(st.games[gi].turn)]) < 0 and guard < 4:
			guard += 1
			_step(st, gi, _best(st.games[gi], 0), L)
	var all := true
	for g in st.games:
		if not g.done: all = false
	if all: st.over = true
	return L

# ---------- the Genius player ----------
## It remembers the owner of only the last 24 stones placed (as a sharp human can); older stones are just
## stones to it, blocking lines for both sides. On what it remembers it plays a threat-window evaluation:
## win now, block a remembered four, then build and block weighted lines, near the action.
const SC := [0.0, 1.0, 10.0, 90.0, 900.0, 50000.0]
static func _belief(g: Dictionary, s: int) -> Array:
	var B: Array = []; B.resize(N * N); B.fill(-1)
	var pl: Array = g.ply
	for k in pl.size():
		var p: int = pl[k]
		B[p] = int(g.b[p]) if k >= pl.size() - MEM else 2
	return B
static func _val(B: Array, s: int, p: int) -> float:
	var me := 0.0
	var them := 0.0
	for d in DIRS:
		for back in 5:
			var x0: int = p % N - d.x * back; var y0: int = p / N - d.y * back
			var cm := 0; var co := 0; var ok := true
			for k in 5:
				var x: int = x0 + d.x * k; var y: int = y0 + d.y * k
				if x < 0 or y < 0 or x >= N or y >= N: ok = false; break
				var q: int = y * N + x
				if q == p: continue
				var v: int = B[q]
				if v == s: cm += 1
				elif v == 1 - s: co += 1
				elif v == 2: ok = false; break
			if not ok: continue
			if co == 0: me += SC[cm + 1]
			if cm == 0: them += SC[co + 1] * 0.8
	var cx: float = absf(float(p % N) - 7.0) + absf(float(p / N) - 7.0)
	return me + them - 0.02 * cx
static func _best(g: Dictionary, off: int) -> String:
	var s: int = int(g.turn)
	var B := _belief(g, s)
	var best := 7 * N + 7
	var bv := -1e9
	var pl: Array = g.ply
	for jj in N * N:
		var p: int = (jj + off) % (N * N)
		if g.b[p] != -1: continue
		if not pl.is_empty():
			var near := false
			for q in pl:
				if absi(int(q) % N - p % N) <= 2 and absi(int(q) / N - p / N) <= 2: near = true; break
			if not near: continue
		var v := _val(B, s, p)
		if v > bv + 1e-6: bv = v; best = p
	var c: int = posmod((pl.size() / 2) * 3 + off, COLS.size())
	return "%d,%d" % [best, c]
static func bot(st: Dictionary, i: int) -> String:
	var g: Dictionary = st.games[int(st.players[i].g)]
	var mv: String = _best(g, posmod(TG.rot(st, i) * 5 + (g.ply as Array).size(), N * N))
	if int(g.turn) == 1:
		mv = mv.split(",")[0] + ",-1"   # white stones copy the last colour: same id as moves()
	return mv

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(st.players[i].pts))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var g: Dictionary = st.games[int(st.players[i].g)]
	if g.done: return "%d wins" % int(st.players[i].wins)
	var o: int = int(g.pl[1]) if int(g.pl[0]) == i else int(g.pl[0])
	return "game %d vs %s" % [int(g.leg) + 1, st.players[o].name if o >= 0 else "the house"]

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var gi: int = int(st.players[me].g) if me >= 0 else 0
	var g: Dictionary = st.games[gi]
	var s: int = (g.pl as Array).find(me) if me >= 0 else -1
	var C: Array = []
	var S := 0.062
	var o := -S * 7.0
	var myturn: bool = me >= 0 and not g.done and int(g.pl[int(g.turn)]) == me
	var black_pick: bool = myturn and int(g.turn) == 0
	var ready: bool = not black_pick or sel.size() >= 1
	var last: int = int((g.ply as Array)[(g.ply as Array).size() - 1]) if (g.ply as Array).size() > 0 else -1
	for p in N * N:
		var v: int = g.b[p]
		var col := "#6b5436"
		var hgt := 0.004
		var wd := S * 0.9
		if v >= 0:
			hgt = 0.05
			wd = S * 0.92
			# ownership stays hidden until the stones turn over
			col = ("#141012" if v == 0 else "#f4efe6") if g.done else HEX[int(g.c[p])]
		var cell := {"x": o + S * (p % N), "z": o + S * (p / N), "w": wd, "d": wd, "h": hgt,
			"col": col, "txt": "", "act": ("Stone at %s" % _pn(p) if black_pick else "%d,-1" % p) if myturn and ready and v < 0 else "", "tip": _pn(p)}
		if p == last: cell.mine = true
		C.append(cell)
	if black_pick:
		for c in COLS.size():
			C.append({"x": o + S * (1.0 + float(c) * 2.2), "z": o + S * 16.0, "w": S * 1.9, "d": S * 1.1, "h": 0.012, "col": HEX[c], "txt": COLS[c], "act": COLS[c], "sel": COLS[c]})
	var hint := ""
	if g.done: hint = "Stones turned over: black and white show who owned what"
	elif black_pick: hint = "You are Black: pick a colour, then a point. The colour shows on the stone, not whose it is"
	elif myturn: hint = "Place a stone in %s, the colour Black chose" % COLS[_last_col(g)]
	elif s >= 0: hint = "Waiting for the other player"
	if hint != "" and not black_pick:
		C.append({"x": 0.0, "z": o + S * 16.0, "w": S * 13.0, "d": 0.08, "h": 0.01, "col": "#2a2230", "txt": hint, "act": "", "sel": ""})
	var info: Array = []
	if s >= 0: info.append("Game %d of 2: you play %s" % [int(g.leg) + 1, "Black, choose a colour then a point" if s == 0 else "White, answering in %s" % COLS[_last_col(g)]])
	info.append("Stones on the board: %d" % (g.ply as Array).size())
	if g.done: info.append("Stones turned over")
	return {"cells": C, "info": info}
