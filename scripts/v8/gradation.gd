extends RefCounted
## S3 prison day 6: Gradation. Seven shaded cups, hidden cubes, one cup per round, higher number scores.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Gradation"
const INTRO := ["Gradation.", "Seven cups, darker at both ends. Hide your cubes in them in rising order, then lead or answer one cup per round. The higher number takes the point."]
const RULES := [
	"Three players. Each has seven cups in a row, darkest at both ends and lightest in the middle, and twenty number cubes: two each of 0 to 9. Each cup holds one cube. Within five minutes you place a cube in every cup, left to right. Each number must be equal to or higher than the one before it, and the seven numbers may total at most 30. Your arrangement stays hidden.",
	"Players draw balls. The players who draw one and two play the first match. A match has seven rounds and each cup is played once. The leader picks one of their cups from behind the screen. Only its shade is shown. The other player then picks one of their cups. Both numbers are revealed. The higher number scores one point, a tie scores nothing.",
	"The winner of a round leads the next one. After a tied round the same player leads again. The player with more points after seven rounds wins the match. A tied match is played again.",
	"The winner of a match plays the remaining player in the next match and leads its first round. The first player to win two matches advances to the final. The other two are eliminated.",
	"Stand-ins: the arrangement is kept for every match and numbers shown in earlier matches stay public, so bots deduce from them. A rematch leader is set by the seat rotation. After three tied rematches the match goes to the seat rotation. A table of two plays one match. Unique winner earns 3 Pieces. 3 starting Pieces."]
const NC := 7
const CAP := 30
const WINS := 2
const MAXRE := 3
const TMPL := [[1, 2, 3, 4, 5, 7, 8], [0, 3, 3, 4, 5, 7, 8], [2, 2, 3, 4, 5, 6, 8], [0, 0, 4, 5, 6, 7, 8], [1, 1, 2, 6, 6, 7, 7], [0, 1, 2, 3, 6, 8, 9], [3, 3, 4, 4, 5, 5, 6], [0, 0, 1, 2, 8, 9, 9]]
const SHADE := ["lightest", "light", "dark", "darkest"]

static func _shade(p: int) -> int: return absi(p - 3)

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 38]), maxi(1, n)), "seed": seed_v, "tabs": [], "seqs": _seqs()}
	for i in n: st.players.append({"name": names[i], "pieces": 3, "pts": 0, "t": -1, "out": false})
	var T: Array = TG.tables(st, 3)
	for t in T.size():
		var o: Array = (T[t] as Array).duplicate()
		o.sort_custom(func(a, b): return hash([seed_v, 381, a]) < hash([seed_v, 381, b]))
		var tb := {"seats": T[t], "ord": o, "arr": {}, "phase": "setup", "ma": -1, "mb": -1, "sa": 0, "sb": 0, "rnd": 0, "lead": -1, "lc": -1,
			"used": {}, "mw": {}, "rp": {}, "rev": {}, "cur": {}, "re": 0, "idle": -1, "log": [], "over": false, "res": [], "last": ""}
		for s in T[t]:
			st.players[s].t = t
			tb.arr[s] = []
			tb.used[s] = []
			tb.mw[s] = 0
			tb.rp[s] = 0
			tb.rev[s] = []
			tb.cur[s] = []
		if T[t].size() < 2:
			tb.over = true
			tb.res = T[t]
		st.tabs.append(tb)
	_chk(st)
	return st

static func _seqs() -> Array:
	var R: Array = []
	_gen(R, [], 0)
	return R
static func _gen(R: Array, a: Array, sum: int) -> void:
	if a.size() == NC:
		R.append(a.duplicate())
		return
	var lo: int = a[a.size() - 1] if not a.is_empty() else 0
	for v in range(lo, 10):
		if a.count(v) >= 2: continue
		if sum + v + _mincomp(a, v) > CAP: continue
		a.append(v)
		_gen(R, a, sum + v)
		a.pop_back()
## smallest possible total of the cups after placing v on top of picks a
static func _mincomp(a: Array, v: int) -> int:
	var r: int = NC - a.size() - 1
	var tot := 0
	var cur: int = v
	var cnt: int = a.count(v) + 1
	while r > 0:
		if cnt >= 2:
			cur += 1
			cnt = 0
			if cur > 9: return 999
		cnt += 1
		tot += cur
		r -= 1
	return tot
static func _feas(a: Array) -> Array:
	var F: Array = []
	var sum := 0
	for x in a: sum += int(x)
	var lo: int = int(a[a.size() - 1]) if not a.is_empty() else 0
	for v in range(lo, 10):
		if a.count(v) >= 2: continue
		if sum + v + _mincomp(a, v) <= CAP: F.append(v)
	return F

static func _chk(st: Dictionary) -> void:
	for tb in st.tabs:
		if not bool(tb.over): _try_start(st, tb, [])

static func _nm(st: Dictionary, i: int) -> String: return str(st.players[i].name)
static func _log(tb: Dictionary, L: Array, s: String) -> void:
	L.append(s)
	(tb.log as Array).append(s)

static func turn(st: Dictionary) -> Array:
	var A: Array = []
	if st.over: return A
	for tb in st.tabs:
		if bool(tb.over): continue
		match str(tb.phase):
			"setup":
				for s in tb.seats:
					if (tb.arr[s] as Array).size() < NC: A.append(s)
			"lead": A.append(int(tb.lead))
			"follow": A.append(_other(tb, int(tb.lead)))
	return A
static func _other(tb: Dictionary, s: int) -> int:
	return int(tb.mb) if s == int(tb.ma) else int(tb.ma)

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if st.over or int(st.players[i].t) < 0: return M
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	if bool(tb.over) or not (turn(st) as Array).has(i): return M
	if str(tb.phase) == "setup":
		var a: Array = tb.arr[i]
		for v in _feas(a): M.append({"id": "s:%d" % v, "parts": ["Cup %d gets %d" % [a.size() + 1, v]]})
	else:
		for k in NC:
			if not (tb.used[i] as Array).has(k):
				M.append({"id": "c:%d" % k, "parts": ["Cup %d  (%s)  %d" % [k + 1, SHADE[_shade(k)], int(tb.arr[i][k])]]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var play: Dictionary = {}
	for i in mv:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		if bool(tb.over): continue
		var id: String = str(mv[i])
		if str(tb.phase) == "setup":
			if id.begins_with("s:") and (tb.arr[i] as Array).size() < NC: (tb.arr[i] as Array).append(int(id.substr(2)))
		elif id.begins_with("c:"):
			play[i] = int(id.substr(2))
	for i in play:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		if str(tb.phase) == "lead" and int(tb.lead) == i:
			tb.lc = int(play[i])
			tb.phase = "follow"
		elif str(tb.phase) == "follow" and _other(tb, int(tb.lead)) == i:
			_resolve(st, tb, int(play[i]), L)
	for tb in st.tabs:
		if not bool(tb.over) and str(tb.phase) == "setup": _try_start(st, tb, L)
	var all := true
	for tb in st.tabs: all = all and bool(tb.over)
	st.over = all
	return L

static func _try_start(st: Dictionary, tb: Dictionary, L: Array) -> void:
	for s in tb.seats:
		if (tb.arr[s] as Array).size() < NC: return
	var o: Array = tb.ord
	_log(tb, L, "All cups are set. %s and %s play the first match." % [_nm(st, o[0]), _nm(st, o[1])])
	_match(st, tb, int(o[0]), int(o[1]), int(o[0]), L)

static func _match(st: Dictionary, tb: Dictionary, a: int, b: int, lead: int, L: Array) -> void:
	tb.ma = a
	tb.mb = b
	tb.sa = 0
	tb.sb = 0
	tb.rnd = 1
	tb.lead = lead
	tb.lc = -1
	tb.phase = "lead"
	tb.idle = -1
	for s in tb.seats:
		if s != a and s != b: tb.idle = s
		tb.used[s] = []
		tb.cur[s] = []
	_log(tb, L, "Match: %s against %s. %s leads." % [_nm(st, a), _nm(st, b), _nm(st, lead)])

static func _resolve(st: Dictionary, tb: Dictionary, fc: int, L: Array) -> void:
	var ld: int = int(tb.lead)
	var fl: int = _other(tb, ld)
	var lc: int = int(tb.lc)
	var lv: int = int(tb.arr[ld][lc])
	var fv: int = int(tb.arr[fl][fc])
	(tb.used[ld] as Array).append(lc)
	(tb.used[fl] as Array).append(fc)
	(tb.cur[ld] as Array).append([_shade(lc), lv])
	(tb.cur[fl] as Array).append([_shade(fc), fv])
	var win := -1
	if lv > fv: win = ld
	elif fv > lv: win = fl
	if win == int(tb.ma): tb.sa = int(tb.sa) + 1
	elif win == int(tb.mb): tb.sb = int(tb.sb) + 1
	if win >= 0: tb.rp[win] = int(tb.rp[win]) + 1
	_log(tb, L, "Round %d: %s %d (%s), %s %d (%s). %s" % [int(tb.rnd), _nm(st, ld), lv, SHADE[_shade(lc)], _nm(st, fl), fv, SHADE[_shade(fc)], ("%s scores." % _nm(st, win)) if win >= 0 else "Tie."])
	if win >= 0: tb.lead = win
	tb.lc = -1
	tb.phase = "lead"
	tb.rnd = int(tb.rnd) + 1
	if int(tb.rnd) > NC: _end_match(st, tb, L)

static func _end_match(st: Dictionary, tb: Dictionary, L: Array) -> void:
	var a: int = int(tb.ma)
	var b: int = int(tb.mb)
	for s in [a, b]: (tb.rev[s] as Array).append((tb.cur[s] as Array).duplicate(true))
	var w := -1
	if int(tb.sa) > int(tb.sb): w = a
	elif int(tb.sb) > int(tb.sa): w = b
	if w < 0:
		tb.re = int(tb.re) + 1
		var lo: int = a if TG.rot(st, a) < TG.rot(st, b) else b
		if int(tb.re) > MAXRE:
			w = lo
			_log(tb, L, "Still tied after %d rematches. %s takes the match by seat rotation." % [MAXRE, _nm(st, w)])
		else:
			_log(tb, L, "The match is tied %d to %d. Played again." % [int(tb.sa), int(tb.sb)])
			_match(st, tb, a, b, lo, L)
			return
	tb.re = 0
	tb.mw[w] = int(tb.mw[w]) + 1
	_log(tb, L, "%s wins the match %d to %d." % [_nm(st, w), maxi(int(tb.sa), int(tb.sb)), mini(int(tb.sa), int(tb.sb))])
	if int(tb.mw[w]) >= WINS or int(tb.idle) < 0:
		_finish(st, tb, w, L)
	else:
		_match(st, tb, w, int(tb.idle), w, L)

static func _ranked(st: Dictionary, tb: Dictionary) -> Array:
	var o: Array = (tb.seats as Array).duplicate()
	o.sort_custom(func(a, b):
		if int(tb.mw[a]) != int(tb.mw[b]): return int(tb.mw[a]) > int(tb.mw[b])
		if int(tb.rp[a]) != int(tb.rp[b]): return int(tb.rp[a]) > int(tb.rp[b])
		return TG.rot(st, a) < TG.rot(st, b))
	return o
static func _finish(st: Dictionary, tb: Dictionary, w: int, L: Array) -> void:
	tb.over = true
	tb.phase = "done"
	var o: Array = _ranked(st, tb)
	o.erase(w)
	o.push_front(w)
	tb.res = o
	for k in range(1, o.size()):
		st.players[o[k]].out = true
		_log(tb, L, "%s is eliminated." % _nm(st, int(o[k])))
	st.players[w].pieces = int(st.players[w].pieces) + 3
	_log(tb, L, "%s advances and earns 3 Pieces." % _nm(st, w))

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	sc.resize(int(st.n))
	for tb in st.tabs:
		var o: Array = tb.res if bool(tb.over) else _ranked(st, tb)
		for k in o.size(): sc[int(o[k])] = float(o.size() - k) * 100.0 + float(tb.mw[o[k]]) * 10.0 + float(tb.rp[o[k]])
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var t: int = int(p.t)
	var mw := 0
	if t >= 0: mw = int(st.tabs[t].mw[i])
	return "%s  table %d  %d match wins  %d Pieces" % [p.name, t + 1, mw, int(p.pieces)]
static func decision_sec(_st: Dictionary, i: int) -> float:
	return 60.0
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Bots: deduce from shades and revealed numbers only ----
static func _cons(st: Dictionary, tb: Dictionary, o: int) -> Array:
	var obs: Array = (tb.rev[o] as Array).duplicate()
	obs.append(tb.cur[o])
	var R: Array = []
	for sq in st.seqs:
		var ok := true
		for ob in obs:
			var pool: Array = []
			for p in NC: pool.append([_shade(p), sq[p]])
			for e in ob:
				var idx: int = pool.find(e)
				if idx < 0:
					ok = false
					break
				pool.remove_at(idx)
			if not ok: break
		if ok: R.append(sq)
	return R
## values the opponent has left in this match under arrangement sq, split by shade
static func _left(tb: Dictionary, o: int, sq: Array) -> Array:
	var pool: Array = []
	for p in NC: pool.append([_shade(p), sq[p]])
	for e in tb.cur[o]:
		var idx: int = pool.find(e)
		if idx >= 0: pool.remove_at(idx)
	return pool
static func _cheapest_above(vals: Array, x: int) -> int:
	var best := -1
	for v in vals:
		if int(v) > x and (best < 0 or int(v) < best): best = int(v)
	return best
static func _lowest(vals: Array) -> int:
	var b := 99
	for v in vals: b = mini(b, int(v))
	return b

static func _setup_bot(st: Dictionary, i: int, a: Array) -> String:
	var t: Array = TMPL[posmod(hash([int(st.seed), 382, i]), TMPL.size())]
	var want: int = int(t[a.size()])
	var F: Array = _feas(a)
	var best: int = int(F[0])
	for v in F:
		if absi(int(v) - want) < absi(best - want): best = int(v)
	return "s:%d" % best

static func bot(st: Dictionary, i: int) -> String:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	if str(tb.phase) == "setup": return _setup_bot(st, i, tb.arr[i])
	var mine: Array = tb.arr[i]
	var unused: Array = []
	for k in NC:
		if not (tb.used[i] as Array).has(k): unused.append(k)
	var o: int = _other(tb, i) if int(tb.ma) == i or int(tb.mb) == i else -1
	var C: Array = _cons(st, tb, o)
	if C.is_empty(): return "c:%d" % unused[0]
	if str(tb.phase) == "lead":
		var best: int = unused[0]
		var bs := -1.0
		for k in unused:
			var v: int = int(mine[k])
			var tot := 0.0
			for sq in C:
				var pool: Array = _left(tb, o, sq)
				var vals: Array = pool.map(func(e): return e[1])
				var hi := -1
				for p2 in range(NC):
					if int(tb.used[i].has(p2)) == 0 and _shade(p2) == _shade(k): hi = maxi(hi, int(mine[p2]))
				var r: int = _cheapest_above(vals, hi)
				if r < 0: r = _lowest(vals)
				tot += 1.0 if v > r else (0.3 if v == r else 0.0)
			var sc: float = tot / float(C.size()) - 0.002 * float(v)
			if sc > bs + 0.0001:
				bs = sc
				best = k
		return "c:%d" % best
	# follower: posterior of the led cup value from its shade
	var d: int = _shade(int(tb.lc))
	var pv: Array = []
	for sq in C:
		var rest: Array = _left(tb, o, sq).filter(func(e): return e[0] == d)
		for e in rest: pv.append(int(e[1]))
	if pv.is_empty(): return "c:%d" % unused[0]
	var pick: int = -1
	var bestp := -1.0
	var bestk: int = unused[0]
	for k in unused:
		var v: int = int(mine[k])
		var w := 0.0
		for x in pv: w += 1.0 if v > int(x) else (0.3 if v == int(x) else 0.0)
		w /= float(pv.size())
		if w >= 0.5 and (pick < 0 or v < int(mine[pick])): pick = k
		if w > bestp + 0.0001 or (absf(w - bestp) <= 0.0001 and v < int(mine[bestk])):
			bestp = w
			bestk = k
	if pick >= 0: return "c:%d" % pick
	if bestp >= 0.25: return "c:%d" % bestk
	var lo: int = unused[0]
	for k in unused:
		if int(mine[k]) < int(mine[lo]): lo = k
	return "c:%d" % lo

static func _cup(x: float, z: float, k: int, txt: String, down: bool, act: String, mine: bool, played: bool) -> Dictionary:
	var cols: Array = ["d8d8e0", "a4a4b0", "686872", "3a3a46"]
	var c: Dictionary = {"x": x, "z": z, "w": 0.15, "d": 0.22, "h": 0.02, "col": cols[_shade(k)], "txt": txt, "act": act, "sel": "", "mine": mine}
	if down:
		c.down = true
		c.txt = "?"
		c.col = ["6a5a82", "5a4a72", "4a3a62", "3a2a52"][_shade(k)]
	if played: c.col = "1c1c24"
	return c

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.07, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var ti: int = int(st.players[me].t) if me >= 0 and me < int(st.n) and int(st.players[me].t) >= 0 else 0
	var tb: Dictionary = st.tabs[ti]
	var act: Array = turn(st)
	var ph: String = str(tb.phase)
	var who := "Match over" if bool(tb.over) else "Hide your cubes in the cups"
	if ph == "lead": who = "%s leads" % _nm(st, int(tb.lead))
	elif ph == "follow": who = "%s answers the %s cup" % [_nm(st, _other(tb, int(tb.lead))), SHADE[_shade(int(tb.lc))]]
	var inmatch: bool = ph == "lead" or ph == "follow"
	C.append(_pill(0.0, -0.7, 1.5, "Gradation, table %d: %s%s" % [ti + 1, who, ("   round %d of %d" % [mini(int(tb.rnd), NC), NC]) if inmatch else ""], "3a2a0c"))
	# Rival on top, you at the bottom.
	var bot_s: int = me if me >= 0 and (tb.seats as Array).has(me) else int(tb.seats[0])
	if inmatch and me >= 0 and (tb.seats as Array).has(me) and me != int(tb.ma) and me != int(tb.mb): bot_s = int(tb.mb)
	var top_s: int = -1
	if inmatch: top_s = _other(tb, bot_s) if (bot_s == int(tb.ma) or bot_s == int(tb.mb)) else int(tb.ma)
	else:
		for s in tb.seats:
			if s != bot_s and top_s < 0: top_s = int(s)
	for r in 2:
		var s: int = top_s if r == 0 else bot_s
		if s < 0: continue
		var z0: float = -0.3 if r == 0 else 0.35
		var sc: String = ""
		if inmatch and (s == int(tb.ma) or s == int(tb.mb)): sc = "   %d point%s" % [(int(tb.sa) if s == int(tb.ma) else int(tb.sb)), "" if (int(tb.sa) if s == int(tb.ma) else int(tb.sb)) == 1 else "s"]
		var nm: String = _nm(st, s) + (" (you)" if s == me else "")
		C.append(_pill(0.0, z0 - 0.17, 0.7, "%s%s   %d match wins" % [nm, sc, int(tb.mw[s])], "8b1e1e" if s == me else "2a2a2a"))
		var a: Array = tb.arr[s] if tb.arr.has(s) else []
		for k in NC:
			var x: float = -0.51 + k * 0.17
			var used: bool = (tb.used[s] as Array).has(k)
			var shown: bool = k < a.size() and (s == me or used)
			var mv := ""
			if s == me and act.has(me) and ph != "setup" and not used: mv = "Cup %d  (%s)  %d" % [k + 1, SHADE[_shade(k)], int(a[k])]
			var cell: Dictionary
			if shown: cell = _cup(x, z0, k, str(int(a[k])), false, mv, s == me, used and s == me)
			elif s == me:
				cell = _cup(x, z0, k, "-", false, "", true, false)
			else: cell = _cup(x, z0, k, "", true, "", false, false)
			C.append(cell)
			C.append(_pill(x, z0 + 0.15, 0.15, "Cup %d%s" % [k + 1, " played" if used else ""], "2a2230"))
	# Middle: the last round, or the setup hints.
	var logs: Array = tb.log
	if inmatch and not logs.is_empty():
		C.append(_pill(0.0, 0.03, 1.7, str(logs[logs.size() - 1]), "1b3a28"))
	if me >= 0 and tb.arr.has(me) and act.has(me) and ph == "setup":
		var a2: Array = tb.arr[me]
		var tot := 0
		for v in a2: tot += int(v)
		C.append(_pill(0.0, 0.7, 1.5, "Cup %d of %d, total %d of %d. Numbers never go down along the row." % [a2.size() + 1, NC, tot, CAP], "3a2a0c"))
		for v in _feas(a2):
			C.append({"x": -0.45 + int(v) * 0.1, "z": 0.86, "w": 0.075, "d": 0.075, "h": 0.04, "col": "b8902f", "txt": str(v), "act": "Cup %d gets %d" % [a2.size() + 1, v], "sel": ""})
	elif ph == "setup":
		C.append(_pill(0.0, 0.72, 1.5, "Waiting for the other players to set their cups.", "3a2a0c"))
	info.append("Gradation  table %d  %s" % [ti + 1, who])
	for s in tb.seats: info.append("%s  %d match wins" % [_nm(st, s), int(tb.mw[s])])
	for e in logs.slice(maxi(0, logs.size() - 5)): info.append(str(e))
	return {"cells": C, "info": info}
