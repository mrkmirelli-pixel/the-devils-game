## Knight Run: a knight's tour on 6x6, then 7x7, then 8x8. Visit every square once with
## a legal L-shaped knight step. The first placement is free. After that, a shared 60-minute
## bank runs across all three boards. Landing with no legal step left, or choosing to clear
## the board, resets that round only; the clock keeps running. On the 7x7 board a complete
## tour is only possible from a square the same colour as a corner (a fact of the board).
## When several players take part, each has a private attempt. Rank is boards finished,
## then less time used, then fewer resets. A Genius bot always finishes; its time is a
## seeded duration, not wall-clock, so seats stay fair.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Knight Run"
const SIZES := [6, 7, 8]
const BANK := 3600.0
const DELTAS := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]
const INTRO := ["Knight Run.", "A knight's tour on three boards. Every square once, in sixty minutes."]
const RULES := ["Move the knight in an L: two steps in one direction and then one to the side, as in chess.",
	"You must visit every square of the board exactly once. The tour does not have to return to the start.",
	"Place the knight on any square to begin a board. The sixty-minute clock starts after that first placement and runs through all three rounds.",
	"The boards are 6 by 6, then 7 by 7, then 8 by 8. Finish all three within the hour to complete the run.",
	"If you have no legal step left before the board is full, that board is cleared and you start the same round again. You may also clear the board yourself. The clock does not stop.",
	"On the 7 by 7 board a complete tour is only possible if you start on a square the same colour as a corner.",
	"When more than one player takes part, each has a private board and a private hour. Rank is by boards finished, then by less time used, then by fewer resets."]
## open tours from A1, found by Warnsdorff with a fixed tie-break
const TOUR6 := [0, 8, 4, 17, 28, 32, 24, 13, 2, 6, 19, 30, 26, 34, 21, 10, 23, 15, 11, 3, 7, 18, 31, 27, 35, 22, 14, 1, 9, 5, 16, 29, 33, 20, 12, 25]
const TOUR7 := [0, 9, 4, 13, 26, 41, 46, 33, 48, 39, 34, 47, 38, 43, 28, 15, 2, 7, 22, 35, 44, 29, 42, 37, 24, 11, 6, 19, 10, 1, 14, 23, 8, 3, 12, 17, 32, 27, 18, 5, 20, 25, 16, 21, 30, 45, 36, 31, 40]
const TOUR8 := [0, 10, 4, 14, 31, 46, 63, 53, 47, 62, 52, 58, 48, 33, 16, 1, 11, 5, 15, 21, 6, 23, 38, 55, 61, 51, 57, 40, 25, 8, 2, 17, 32, 42, 59, 49, 34, 24, 9, 3, 18, 12, 27, 44, 29, 19, 36, 26, 41, 56, 50, 35, 20, 30, 13, 7, 22, 28, 43, 37, 54, 39, 45, 60]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "boards": 0, "resets": 0, "used": 0.0, "done": false, "ok": false})
	var rot: int = posmod(hash([seed_v, 17]), maxi(1, names.size()))
	var st := {"n": names.size(), "players": P, "over": false, "rot": rot, "seed": seed_v, "cur": 0, "sz": 0, "path": [], "clock": 0, "turns": 0}
	var order: Array = range(names.size())
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	st.cur = int(order[0])
	return st

static func label(x: int, y: int) -> String: return "%s%d" % [char(65 + x), y + 1]
static func _n(st: Dictionary) -> int: return int(SIZES[int(st.sz)])
static func _tour(sz: int) -> Array: return [TOUR6, TOUR7, TOUR8][sz]
static func _idx(st: Dictionary, x: int, y: int) -> int: return y * _n(st) + x
static func _xy(st: Dictionary, p: int) -> Vector2i: return Vector2i(p % _n(st), int(p / _n(st)))
static func _used(st: Dictionary) -> Dictionary:
	var u := {}
	for p in st.path: u[int(p)] = true
	return u
static func _hops(st: Dictionary, p: int) -> Array:
	var n: int = _n(st)
	var c := _xy(st, p)
	var A: Array = []
	for d in DELTAS:
		var o: Vector2i = c + d
		if o.x >= 0 and o.y >= 0 and o.x < n and o.y < n: A.append(o.y * n + o.x)
	return A
static func _legal(st: Dictionary) -> Array:
	if (st.path as Array).is_empty(): return []
	var u := _used(st)
	var A: Array = []
	for q in _hops(st, int(st.path.back())):
		if not u.has(q): A.append(q)
	return A
static func _clocked(st: Dictionary) -> bool: return int(st.clock) > 0
static func _elapsed(st: Dictionary) -> float:
	if not _clocked(st): return 0.0
	return (Time.get_ticks_msec() - int(st.clock)) / 1000.0

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return [int(st.cur)]

static func moves(st: Dictionary, i: int) -> Array:
	if st.over or i != int(st.cur) or st.players[i].done: return []
	var n: int = _n(st)
	var M: Array = []
	if (st.path as Array).is_empty():
		for y in n:
			for x in n: M.append({"id": str(_idx(st, x, y)), "parts": ["Row %d" % (y + 1), "Place at %s" % label(x, y)]})
		return M
	for q in _legal(st):
		var c := _xy(st, q)
		M.append({"id": str(q), "parts": ["to %s" % label(c.x, c.y)]})
	M.append({"id": "reset", "parts": ["Clear this board"]})
	return M

static func _finish(st: Dictionary, i: int, timed_out: bool) -> void:
	var p: Dictionary = st.players[i]
	p.done = true
	if timed_out:
		p.used = BANK
	elif int(st.get("hum", -1)) == i and _clocked(st):
		p.used = minf(BANK, _elapsed(st))
	else:
		# Genius solve time: 5 to 20 minutes, hashed from the seed and seat so it is deterministic and seat-fair over seeds
		p.used = 300.0 + float(posmod(hash([int(st.seed), i, 91]), 9000))
	p.ok = int(p.boards) >= 3
	st.path = []
	st.clock = 0
	st.sz = 0
	var nxt := -1
	var best := 99
	for j in st.n:
		if st.players[j].done: continue
		var r: int = TG.rot(st, j)
		if r < best: best = r; nxt = j
	if nxt < 0: st.over = true
	else: st.cur = nxt

static func _reset_board(st: Dictionary, i: int) -> void:
	st.players[i].resets = int(st.players[i].resets) + 1
	st.path = []

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var i: int = int(st.cur)
	if not mv.has(i): return L
	var id: String = str(mv[i])
	var p: Dictionary = st.players[i]
	if int(st.get("hum", -1)) == i and (st.path as Array).size() == 1 and not _clocked(st):
		st.clock = Time.get_ticks_msec()
	if id == "timeout" or (int(st.get("hum", -1)) == i and _clocked(st) and _elapsed(st) >= BANK):
		_finish(st, i, true)
		L.append("%s runs out of time after %d board%s." % [p.name, int(p.boards), "" if int(p.boards) == 1 else "s"])
		return L
	if id == "reset":
		if (st.path as Array).is_empty(): return L
		_reset_board(st, i)
		L.append("%s clears the %dx%d board." % [p.name, _n(st), _n(st)])
		st.turns = int(st.turns) + 1
		return L
	var q: int = int(id)
	var n: int = _n(st)
	if q < 0 or q >= n * n: return L
	if (st.path as Array).is_empty():
		st.path = [q]
		var c := _xy(st, q)
		L.append("%s starts the %dx%d at %s." % [p.name, n, n, label(c.x, c.y)])
		if int(st.get("hum", -1)) == i: st.clock = Time.get_ticks_msec()
	else:
		if not _legal(st).has(q):
			_reset_board(st, i)
			L.append("%s steps off the path. The %dx%d is cleared." % [p.name, n, n])
			st.turns = int(st.turns) + 1
			return L
		(st.path as Array).append(q)
		if (st.path as Array).size() == n * n:
			p.boards = int(p.boards) + 1
			L.append("%s finishes the %dx%d." % [p.name, n, n])
			if int(p.boards) >= 3:
				_finish(st, i, false)
				L.append("%s completes all three boards." % p.name)
			else:
				st.sz = int(p.boards)
				st.path = []
		elif _legal(st).is_empty():
			_reset_board(st, i)
			L.append("%s has no legal step left. The %dx%d is cleared." % [p.name, n, n])
	st.turns = int(st.turns) + 1
	return L

static func bot(st: Dictionary, i: int) -> String:
	var path: Array = _tour(int(st.sz))
	var k: int = (st.path as Array).size()
	return str(int(path[k]))

static func decision_sec(st: Dictionary, _i: int) -> float:
	if not _clocked(st): return BANK  # the bank starts at the first placement, but the move page must open
	return maxf(0.1, BANK - _elapsed(st))
static func on_timeout(_st: Dictionary, _i: int) -> String: return "timeout"

static func score(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	return float(p.boards) * 1000000.0 - float(p.used) * 10.0 - float(p.resets)
static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(score(st, i))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if p.done:
		if p.ok: return "finished in %s" % _mmss(float(p.used))
		return "%d of 3 boards, time up" % int(p.boards)
	if i == int(st.cur):
		var n: int = _n(st)
		return "%dx%d  |  %d / %d  |  %d reset%s" % [n, n, (st.path as Array).size(), n * n, int(p.resets), "" if int(p.resets) == 1 else "s"]
	return "waiting"
static func _mmss(sec: float) -> String:
	var s: int = int(round(sec))
	return "%d:%02d" % [int(s / 60), s % 60]

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.085, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var view: int = me if me >= 0 else int(st.cur)
	var live: bool = view == int(st.cur) and not st.players[view].done
	var n: int = _n(st) if live else 6
	var S: float = 1.12 / float(n)
	var o: float = -S * (float(n) - 1.0) * 0.5
	var C: Array = []
	var path: Array = st.path if live else []
	var u := {}
	for k in path.size(): u[int(path[k])] = k + 1
	var at: int = int(path.back()) if not path.is_empty() else -1
	var legal := {}
	if live and me == int(st.cur):
		if path.is_empty():
			for p in n * n: legal[p] = "Place at %s" % label(p % n, int(p / n))
		else:
			for q in _legal(st): legal[q] = "to %s" % label(q % n, int(q / n))
	# banner, then the clock and progress pills above the grid
	var banner: String = "Round %d of 3: %dx%d" % [int(st.sz) + 1, n, n] if live else str(st.players[view].name)
	C.append(_pill(0.0, -0.74, 1.12, banner, "3a2a0c"))
	if live:
		var clk: String = "Time left %s" % _mmss(maxf(0.0, BANK - _elapsed(st))) if _clocked(st) and int(st.get("hum", -1)) == view else "Clock starts on first move"
		C.append(_pill(-0.29, -0.64, 0.54, clk, "2a2230"))
		C.append(_pill(0.29, -0.64, 0.54, "%d of %d squares  |  %d reset%s" % [path.size(), n * n, int(st.players[view].resets), "" if int(st.players[view].resets) == 1 else "s"], "2a2230"))
	for y in n:
		for x in n:
			var p: int = y * n + x
			var dark: bool = (x + y) % 2 == 0
			var col := "#5a4632" if dark else "#d9c9a3"
			var txt := ""
			var gt := ""
			if u.has(p):
				txt = str(u[p])
				col = "#3e3228" if dark else "#c4b28a"
			var sl: String = str(legal.get(p, ""))
			var cell := {"x": o + S * x, "z": o + S * y, "w": S * 0.92, "d": S * 0.92, "h": 0.006, "col": col, "txt": txt, "act": "", "sel": sl}
			if p == at:
				cell.gl = "knight"; cell.gt = "k"; cell.txt = ""
			elif sl != "" and not path.is_empty():
				cell.gl = "knight"; cell.gt = "hint"
			C.append(cell)
	# a clear control under the grid, only once the knight is down
	if live and me == int(st.cur) and not path.is_empty():
		C.append({"x": 0.0, "z": 0.72, "w": 0.7, "d": 0.11, "h": 0.012, "col": "#6b5a3a", "txt": "Clear this board", "act": "", "sel": "Clear this board"})
	var info: Array = []
	if live:
		info.append("Round %d of 3: %d by %d" % [int(st.sz) + 1, n, n])
		info.append("%d of %d squares" % [path.size(), n * n])
		if n == 7: info.append("Start on a dark square, the same colour as a corner")
	else:
		info.append(seat_info(st, view))
	return {"cells": C, "info": info}
