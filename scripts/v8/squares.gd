## Three Squares: ten tiles in a pyramid, each a sign and a number. Pick three different tiles in order; the
## first tile's sign is ignored, and the sum is worked out with times and divide before plus and minus. A new
## set that hits the target is +1; a wrong or repeated set is -1. Ten boards; a board ends when every set is
## found or its turns run out. Calls are sealed each turn and read in a turning order.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Three Squares"
const BOARDS := 10
const CALLS := 6
const BUDGET := 30
const INTRO := ["Three Squares.", "Ten tiles, one target. Name three that make it before anyone else does."]
const RULES := ["Ten tiles, each a sign and a number. Choose three different tiles in order. The first tile's sign is ignored.",
	"Work the sum out the usual way: times and divide before plus and minus.",
	"Each turn everyone seals one call: three tiles, or Pass. Calls are read in a turning order, so the first to name a set gets it.",
	"A new set that hits the target is +1. A wrong set, or one already found, is -1.",
	"A board ends when every set is found or after six turns. Ten boards. Most points wins."]
const SIGNS := ["+", "-", "*", "/"]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "pts": 0, "chk": {}, "cur": 0})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "seed": seed_v, "board": 0, "calls": 0, "log": []}
	_new_board(st)
	return st

static func _ap(x: float, o: String, y: float):
	match o:
		"+": return x + y
		"-": return x - y
		"*": return x * y
	if y == 0.0: return null
	return x / y
## first tile's sign ignored; times and divide bind tighter than plus and minus
static func _val(t: Array, a: int, b: int, c: int):
	var x := float(t[a].n); var y := float(t[b].n); var z := float(t[c].n)
	var o1: String = t[b].s; var o2: String = t[c].s
	var hi := func(o): return o == "*" or o == "/"
	if hi.call(o2) and not hi.call(o1):
		var r = _ap(y, o2, z)
		if r == null: return null
		return _ap(x, o1, float(r))
	var l = _ap(x, o1, y)
	if l == null: return null
	return _ap(float(l), o2, z)
static func _new_board(st: Dictionary) -> void:
	st.board = int(st.board) + 1
	st.calls = 0
	var R := XRng.new(int(st.seed) * 17 + int(st.board) * 131)
	var t: Array = []
	for k in 10: t.append({"s": SIGNS[R.pick_i(4)], "n": 1 + R.pick_i(9)})
	# the target: an integer with 2 to 5 solutions, picked from the board itself
	var cnt := {}
	for a in 10:
		for b in 10:
			for c in 10:
				if a == b or b == c or a == c: continue
				var v = _val(t, a, b, c)
				if v == null or absf(float(v) - round(float(v))) > 1e-6: continue
				var iv := int(round(float(v)))
				if iv < 1 or iv > 40: continue
				cnt[iv] = int(cnt.get(iv, 0)) + 1
	var cands: Array = cnt.keys().filter(func(k): return int(cnt[k]) >= 2 and int(cnt[k]) <= 5)
	cands.sort()
	if cands.is_empty(): cands = cnt.keys(); cands.sort()
	var target: int = int(cands[R.pick_i(cands.size())])
	st.tiles = t
	st.target = target
	st.found = {}
	var sol: Array = []
	for a in 10:
		for b in 10:
			for c in 10:
				if a == b or b == c or a == c: continue
				var v = _val(t, a, b, c)
				if v != null and absf(float(v) - float(target)) < 1e-6: sol.append("%d,%d,%d" % [a, b, c])
	st.sol = sol
	for p in st.players: p.chk = {}; p.cur = 0

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return range(int(st.n))

static func _tl(t: Array, k: int) -> String: return "%d (%s%d)" % [k + 1, {"+": "+", "-": "-", "*": "×", "/": "÷"}[t[k].s], int(t[k].n)]
static func moves(st: Dictionary, i: int) -> Array:
	var t: Array = st.tiles
	var M: Array = [{"id": "pass", "parts": ["Pass"]}]
	for a in 10:
		for b in 10:
			for c in 10:
				if a == b or b == c or a == c: continue
				M.append({"id": "%d,%d,%d" % [a, b, c], "parts": ["Tile %s" % _tl(t, a), "then %s" % _tl(t, b), "then %s" % _tl(t, c)]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var order: Array = range(int(st.n))
	var sh: int = int(st.calls) + int(st.board) * 3
	order.sort_custom(func(a, b): return posmod(TG.rot(st, a) + sh, int(st.n)) < posmod(TG.rot(st, b) + sh, int(st.n)))
	var end := false
	for i in order:
		var m: String = mv[i]
		var p: Dictionary = st.players[i]
		if m == "pass" or end: continue
		if (st.sol as Array).has(m) and not (st.found as Dictionary).has(m):
			st.found[m] = i; p.pts += 1
			L.append("%s finds %s: +1." % [p.name, " ".join(Array(m.split(",")).map(func(x): return str(int(x) + 1)))])
		else:
			p.pts -= 1
			L.append("%s calls %s: wrong, -1." % [p.name, " ".join(Array(m.split(",")).map(func(x): return str(int(x) + 1)))])
	st.calls = int(st.calls) + 1
	if (st.found as Dictionary).size() >= (st.sol as Array).size(): end = true
	if end or int(st.calls) >= CALLS:
		if int(st.board) >= BOARDS: st.over = true
		else:
			_new_board(st)
			L.append("Board %d. Target %d." % [int(st.board), int(st.target)])
	return L

# ---------- the Genius player ----------
## A fixed search pace: each turn it checks the next 30 ordered sets in its own scan order (which starts at a
## seat-neutral offset), remembers every one, and calls any unclaimed hit.
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var t: Array = st.tiles
	var start: int = posmod(TG.rot(st, i) * 97 + int(st.board) * 31, 1000)
	var checked := 0
	while checked < BUDGET and int(p.cur) < 1000:
		var idx: int = (start + int(p.cur)) % 1000
		p.cur = int(p.cur) + 1
		var a := idx / 100; var b := (idx / 10) % 10; var c := idx % 10
		if a == b or b == c or a == c: continue
		checked += 1
		var v = _val(t, a, b, c)
		if v != null and absf(float(v) - float(st.target)) < 1e-6: p.chk["%d,%d,%d" % [a, b, c]] = true
	for k in p.chk:
		if not (st.found as Dictionary).has(k): return k
	return "pass"

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(st.players[i].pts))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String: return "%d pts" % int(st.players[i].pts)

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var t: Array = st.tiles
	var k := 0
	var picked: Array = sel.map(func(s): return str(s).replace("then ", "").replace("Tile ", ""))
	for row in 4:
		for j in row + 1:
			var tok := _tl(t, k)
			var lvl := sel.size()
			var sl := ""
			if me >= 0 and not st.over and lvl < 3 and not picked.has(tok): sl = ("Tile " if lvl == 0 else "then ") + tok
			C.append({"x": (float(j) - float(row) * 0.5) * 0.17, "z": -0.3 + 0.17 * row, "w": 0.15, "d": 0.15, "h": 0.012 if not picked.has(tok) else 0.03,
				"col": "#e9dfc6" if not picked.has(tok) else "#d8b45a", "txt": "%s%d" % [{"+": "+", "-": "-", "*": "×", "/": "÷"}[t[k].s], int(t[k].n)], "act": "", "sel": sl})
			k += 1
	var info: Array = ["Board %d of %d  |  Target %d  |  Turn %d of %d" % [int(st.board), BOARDS, int(st.target), int(st.calls) + 1, CALLS], "Found %d" % (st.found as Dictionary).size()]
	for f in st.found: info.append("  %s by %s" % [" ".join(Array(str(f).split(",")).map(func(x): return str(int(x) + 1))), st.players[int(st.found[f])].name])
	return {"cells": C, "info": info}
