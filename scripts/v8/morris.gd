## Morris Duel (the first season's final, game one): Nine Men's Morris, best of three per duel, played as a
## knockout so a whole table can take part. Place nine counters each in turn, then slide along the lines;
## with three left you may jump anywhere. Three in a line removes a rival counter, never one standing in a
## line of three (if all are, nothing is taken). Down to two counters, or no move, loses the game. Once a
## player is down to three, ten full turns with no capture end the game: fewer counters loses.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Morris Duel"
const INTRO := ["Morris Duel.", "Nine counters each. Three in a line takes one of theirs. Lose a duel and you are done."]
const RULES := ["Duels, one against one, in a knockout. An odd player out waits a round.", "Take turns placing your nine counters on the points of the board.",
	"Then take turns sliding a counter along a line to an empty neighbouring point. With only three counters left you may jump to any empty point.",
	"Three of your counters in a line remove one rival counter, but never one standing in a line of three. If every rival counter is in a line, nothing is taken.",
	"Down to two counters, or no move, loses the game. Once someone is down to three, ten full turns without a capture end it: fewer counters loses, equal is a draw.",
	"Each duel is best of three games; the opener alternates, and the player with more counters kept so far chooses for game three. 90 seconds a move.",
	"Ranking: the champion, then by the round you went out, then by counters left."]
const ADJ := [[1, 9], [0, 2, 4], [1, 14], [4, 10], [1, 3, 5, 7], [4, 13], [7, 11], [4, 6, 8], [7, 12], [0, 10, 21], [3, 9, 11, 18], [6, 10, 15],
	[8, 13, 17], [5, 12, 14, 20], [2, 13, 23], [11, 16], [15, 17, 19], [12, 16], [10, 19], [16, 18, 20, 22], [13, 19], [9, 22], [19, 21, 23], [14, 22]]
const MILLS := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [9, 10, 11], [12, 13, 14], [15, 16, 17], [18, 19, 20], [21, 22, 23],
	[0, 9, 21], [3, 10, 18], [6, 11, 15], [1, 4, 7], [16, 19, 22], [8, 12, 17], [5, 13, 20], [2, 14, 23]]
## board position of each point on a 7x7 lattice
const XY := [[0, 0], [3, 0], [6, 0], [1, 1], [3, 1], [5, 1], [2, 2], [3, 2], [4, 2], [0, 3], [1, 3], [2, 3], [4, 3], [5, 3], [6, 3], [2, 4], [3, 4], [4, 4], [1, 5], [3, 5], [5, 5], [0, 6], [3, 6], [6, 6]]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "out": 0, "left": 0, "duel": -1})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "rnd": 1, "duels": [], "alive": []}
	var order: Array = range(names.size())
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	st.alive = order
	_pair(st)
	return st

static func _pair(st: Dictionary) -> void:
	var A: Array = st.alive
	var D: Array = []
	var k := 0
	while k + 1 < A.size():
		var a: int = A[k]; var b: int = A[k + 1]
		# who opens alternates by round, never fixed by seat
		if int(st.rnd) % 2 == 0: var t := a; a = b; b = t
		var bd: Array = []
		bd.resize(24); bd.fill(-1)
		D.append({"p": [a, b], "b": bd, "hand": [9, 9], "on": [0, 0], "turn": 0, "rm": false, "done": false, "win": -1, "moves": 0, "quiet": 0,
			"w": [0, 0], "leg": 1, "kept": [0, 0], "opener": 0})
		st.players[a].duel = D.size() - 1; st.players[b].duel = D.size() - 1
		k += 2
	if k < A.size(): st.players[A[k]].duel = -1
	for p in st.players:
		if int(p.out) > 0: p.duel = -1
	st.duels = D

static func _side(d: Dictionary, i: int) -> int: return (d.p as Array).find(i)

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	var T: Array = []
	for d in st.duels:
		if not d.done: T.append(int(d.p[int(d.turn)]))
	return T

# ---- core rules on a raw position: b (24 ints: -1, 0, 1), hand [2], on [2], side to move, rm pending ----
static func _in_mill(b: Array, pt: int) -> bool:
	var s: int = b[pt]
	for m in MILLS:
		if (m as Array).has(pt) and b[m[0]] == s and b[m[1]] == s and b[m[2]] == s: return true
	return false
static func _gen(d: Dictionary) -> Array:
	var b: Array = d.b
	var s: int = int(d.turn)
	var M: Array = []
	if d.rm:
		for q in 24:
			if b[q] == 1 - s and not _in_mill(b, q): M.append("r%d" % q)
		if M.is_empty(): M.append("r-1")
		return M
	if int(d.hand[s]) > 0:
		for q in 24:
			if b[q] == -1: M.append("p%d" % q)
		return M
	var fly: bool = int(d.on[s]) == 3
	for q in 24:
		if b[q] != s: continue
		if fly:
			for t in 24:
				if b[t] == -1: M.append("m%d,%d" % [q, t])
		else:
			for t in ADJ[q]:
				if b[t] == -1: M.append("m%d,%d" % [q, t])
	return M
## play one move on a duel record; returns true if it formed a mill (a removal is now pending)
static func _do(d: Dictionary, mv: String) -> void:
	var b: Array = d.b
	var s: int = int(d.turn)
	var k := mv[0]
	var a: PackedStringArray = mv.substr(1).split(",")
	var to := -1
	if k == "r":
		if int(a[0]) >= 0:
			b[int(a[0])] = -1
			d.on[1 - s] = int(d.on[1 - s]) - 1
			d.quiet = 0
		d.rm = false
	elif k == "p":
		to = int(a[0]); b[to] = s; d.hand[s] = int(d.hand[s]) - 1; d.on[s] = int(d.on[s]) + 1
	else:
		b[int(a[0])] = -1; to = int(a[1]); b[to] = s
	if to >= 0 and _in_mill(b, to):
		d.rm = true
		return
	d.turn = 1 - s
	d.moves = int(d.moves) + 1
	if int(d.hand[0]) + int(d.hand[1]) == 0 and mini(int(d.on[0]), int(d.on[1])) <= 3: d.quiet = int(d.get("quiet", 0)) + 1
static func _lost(d: Dictionary, s: int) -> bool:
	if int(d.hand[s]) == 0 and int(d.on[s]) < 3: return true
	if int(d.turn) == s and not d.rm and _gen(d).is_empty(): return true
	return false

static func _lbl(mv: String) -> Array:
	var a: PackedStringArray = mv.substr(1).split(",")
	match mv[0]:
		"r": return ["Remove at %s" % _pn(int(a[0]))] if int(a[0]) >= 0 else ["Every counter of theirs is in a line: take nothing"]
		"p": return ["Place at %s" % _pn(int(a[0]))]
	return ["Counter at %s" % _pn(int(a[0])), "to %s" % _pn(int(a[1]))]
static func _pn(q: int) -> String: return "%s%d" % [char(65 + int(XY[q][0])), int(XY[q][1]) + 1]

static func moves(st: Dictionary, i: int) -> Array:
	var di: int = int(st.players[i].duel)
	if di < 0 or di >= (st.duels as Array).size(): return []
	var d: Dictionary = st.duels[di]
	if d.done or int(d.p[int(d.turn)]) != i: return []
	return _gen(d).map(func(m): return {"id": m, "parts": _lbl(m)})

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		var d: Dictionary = st.duels[int(st.players[i].duel)]
		var s := _side(d, i)
		var was_rm: bool = d.rm
		_do(d, str(mv[i]))
		if d.rm and not was_rm: L.append("%s makes a line of three." % st.players[i].name)
		var o: int = 1 - s
		var g := -2
		if _lost(d, o): g = s
		elif not d.rm and (int(d.quiet) >= 20 or int(d.moves) >= 300):
			var c0: int = int(d.on[0]) + int(d.hand[0]); var c1: int = int(d.on[1]) + int(d.hand[1])
			g = 0 if c0 > c1 else (1 if c1 > c0 else -1)
			L.append("Ten turns without a capture.")
		if g == -2: continue
		for k in 2: d.kept[k] = int(d.kept[k]) + int(d.on[k]) + int(d.hand[k])
		if g >= 0:
			d.w[g] = int(d.w[g]) + 1
			L.append("%s takes game %d." % [st.players[int(d.p[g])].name, int(d.leg)])
		else: L.append("Game %d is drawn." % int(d.leg))
		var fin := -1
		if int(d.w[0]) >= 2 or int(d.w[1]) >= 2 or int(d.leg) >= 5:
			if int(d.w[0]) != int(d.w[1]): fin = 0 if int(d.w[0]) > int(d.w[1]) else 1
			elif int(d.kept[0]) != int(d.kept[1]): fin = 0 if int(d.kept[0]) > int(d.kept[1]) else 1
			else: fin = 0 if TG.rot(st, d.p[0]) < TG.rot(st, d.p[1]) else 1
		if fin < 0:
			# next game: fresh board; the opener alternates, and game three goes to whoever kept more counters
			d.leg = int(d.leg) + 1
			var op: int = 1 - int(d.opener)
			if int(d.leg) == 3 and int(d.kept[0]) != int(d.kept[1]): op = 0 if int(d.kept[0]) > int(d.kept[1]) else 1
			d.opener = op
			var nb: Array = []; nb.resize(24); nb.fill(-1)
			d.b = nb; d.hand = [9, 9]; d.on = [0, 0]; d.turn = op; d.rm = false; d.moves = 0; d.quiet = 0
			continue
		if fin >= 0:
			d.done = true; d.win = int(d.p[fin])
			var lo: int = int(d.p[1 - fin])
			st.players[lo].out = int(st.rnd)
			st.players[lo].left = int(d.w[1 - fin]) * 20 + int(d.kept[1 - fin])
			L.append("%s wins the duel against %s." % [st.players[d.win].name, st.players[lo].name])
	var all := true
	for d in st.duels:
		if not d.done: all = false
	if all:
		var A: Array = (st.alive as Array).filter(func(x): return int(st.players[x].out) == 0)
		if A.size() <= 1:
			st.over = true
			if A.size() == 1: st.players[A[0]].out = 99
		else:
			st.rnd = int(st.rnd) + 1
			# the waiting player rotates to the front so byes do not repeat
			st.alive = A
			if A.size() % 2 == 1:
				var last: int = A.pop_back(); A.push_front(last)
			_pair(st)
			L.append("Round %d of the duels." % int(st.rnd))
	return L

# ---------- the Genius player: alpha-beta ----------
static func _ev(d: Dictionary, s: int) -> float:
	var b: Array = d.b
	var o := 1 - s
	var v := 10.0 * float(int(d.on[s]) + int(d.hand[s]) - int(d.on[o]) - int(d.hand[o]))
	# open twos and mobility
	for m in MILLS:
		var cs := 0; var co := 0; var ce := 0
		for q in m:
			if b[q] == s: cs += 1
			elif b[q] == o: co += 1
			else: ce += 1
		if cs == 2 and ce == 1: v += 1.5
		if co == 2 and ce == 1: v -= 1.5
	if int(d.hand[s]) == 0 and int(d.hand[o]) == 0:
		var t := int(d.turn)
		d.turn = s; var ms := _gen(d).size(); d.turn = o; var mo := _gen(d).size(); d.turn = t
		v += 0.2 * float(ms - mo)
		if mo == 0 and int(d.on[o]) > 3: v += 50.0
	if int(d.hand[o]) == 0 and int(d.on[o]) < 3: v += 100.0
	if int(d.hand[s]) == 0 and int(d.on[s]) < 3: v -= 100.0
	return v
static func _cp(d: Dictionary) -> Dictionary:
	return {"b": (d.b as Array).duplicate(), "hand": (d.hand as Array).duplicate(), "on": (d.on as Array).duplicate(), "turn": d.turn, "rm": d.rm, "moves": d.moves}
static func _ab(d: Dictionary, dep: int, a: float, bt: float, me: int) -> float:
	var s: int = int(d.turn)
	if dep <= 0 or (int(d.hand[s]) == 0 and int(d.on[s]) < 3): return _ev(d, me)
	var M := _gen(d)
	if M.is_empty(): return _ev(d, me) + (-60.0 if s == me else 60.0)
	if M.size() > 30: M = M.slice(0, 30)
	var maxi_: bool = s == me
	var best := -1e9 if maxi_ else 1e9
	for m in M:
		var c := _cp(d)
		_do(c, m)
		# a removal is the same player's follow-up, not a new ply
		var v := _ab(c, dep - (0 if c.rm else 1), a, bt, me)
		if maxi_:
			best = maxf(best, v); a = maxf(a, v)
		else:
			best = minf(best, v); bt = minf(bt, v)
		if bt <= a: break
	return best

static func bot(st: Dictionary, i: int) -> String:
	var d: Dictionary = st.duels[int(st.players[i].duel)]
	var M := _gen(d)
	var s := _side(d, i)
	# full depth against the human; a lighter search for duels nobody is watching
	var dep: int = 3 if int(d.p[1 - s]) == int(st.get("hum", -1)) else 2
	var best: String = M[0]
	var bv := -1e9
	var off: int = posmod(TG.rot(st, i) + int(d.moves), M.size())
	for jj in M.size():
		var m: String = M[(jj + off) % M.size()]
		var c := _cp(d)
		_do(c, m)
		var v := _ab(c, dep - (0 if c.rm else 1), -1e9, 1e9, s)
		if v > bv + 1e-6: bv = v; best = m
	return best

static func score(st: Dictionary, i: int) -> float:
	return float(st.players[i].out) * 100.0 + float(st.players[i].left)
static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(score(st, i) if int(st.players[i].out) > 0 else 9999.0)
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.out) == 99: return "champion"
	if int(p.out) > 0: return "out in round %d" % int(p.out)
	if int(p.duel) < 0 or int(p.duel) >= (st.duels as Array).size(): return "waiting"
	var d: Dictionary = st.duels[int(p.duel)]
	var s := _side(d, i)
	return "vs %s  |  games %d-%d  |  %d in hand, %d on board" % [st.players[int(d.p[1 - s])].name, int(d.w[s]), int(d.w[1 - s]), int(d.hand[s]), int(d.on[s])]

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var di: int = int(st.players[me].duel) if me >= 0 else -1
	if di >= (st.duels as Array).size(): di = -1
	if di < 0:
		for k in (st.duels as Array).size():
			if not st.duels[k].done: di = k; break
		if di < 0 and (st.duels as Array).size() > 0: di = 0
	var C: Array = []
	var info: Array = ["Round %d of the duels" % int(st.rnd)]
	if di < 0: return {"cells": C, "info": info}
	var d: Dictionary = st.duels[di]
	var S := 0.15
	var o := -S * 3.0
	var M: Array = moves(st, me) if me >= 0 else []
	var lvl := sel.size()
	var click := {}
	for m in M:
		var ok := true
		for k in lvl:
			if k >= (m.parts as Array).size() or m.parts[k] != sel[k]: ok = false
		if ok and lvl < (m.parts as Array).size(): click[m.parts[lvl]] = true
	# the engraved board, then the 24 points
	C.append({"x": 0.0, "z": 0.0, "w": 1.06, "d": 1.06, "h": 0.01, "col": "7a6648", "txt": "", "gl": "morris", "act": "", "sel": ""})
	var mine_turn: bool = me >= 0 and not d.done and int(d.p[int(d.turn)]) == me
	for q in 24:
		var nm := _pn(q)
		var sl := ""
		for pre in ["Place at ", "Counter at ", "to ", "Remove at "]:
			if click.has(pre + nm): sl = pre + nm
		var v: int = d.b[q]
		var px: float = o + S * float(XY[q][0]); var pz: float = o + S * float(XY[q][1])
		var tip := "%s: empty" % nm if v < 0 else "%s: %s" % [nm, "light" if v == 0 else "dark"]
		if v < 0:
			C.append({"x": px, "z": pz, "w": 0.11, "d": 0.11, "h": 0.012, "col": "a08a60", "txt": "", "gl": "mpoint", "gt2": "hint" if (sl != "" and lvl > 0) else "", "act": "", "sel": sl, "tip": tip})
		else:
			C.append({"x": px, "z": pz, "w": 0.1, "d": 0.1, "h": 0.04, "col": "efe6d2" if v == 0 else "2a2226", "txt": "", "act": "", "sel": sl, "tip": tip, "mine": me >= 0 and int(d.p[v]) == me})
	# banner and the two sides
	var who: String = "Your move" if mine_turn else ("%s to move" % st.players[int(d.p[int(d.turn)])].name)
	if d.done: who = "Duel finished"
	var what := "place a counter"
	if d.rm: what = "three in a line: remove a counter"
	elif int(d.hand[int(d.turn)]) == 0: what = "slide a counter" if int(d.on[int(d.turn)]) > 3 else "jump to any point"
	C.append({"x": 0.0, "z": -0.6, "w": 0.95, "d": 0.085, "h": 0.01, "col": "3a2a0c" if mine_turn else "2a2230", "txt": "Round %d   |   %s: %s" % [int(st.rnd), who, what] if not d.done else "Round %d   |   %s" % [int(st.rnd), who], "act": "", "sel": ""})
	for k in 2:
		var pi: int = d.p[k]
		C.append({"x": -0.25 + 0.5 * float(k), "z": 0.6, "w": 0.46, "d": 0.085, "h": 0.01, "col": "efe6d2" if k == 0 else "2a2226",
			"txt": "%s  hand %d  board %d  won %d" % [st.players[pi].name, int(d.hand[k]), int(d.on[k]), int(d.w[k])], "act": "", "sel": "", "mine": pi == me})
	var hint := "Game %d of 3" % int(d.leg)
	if lvl > 0 and mine_turn: hint = "%s: now pick a lit point (Back to change)" % str(sel[0])
	elif int(d.quiet) > 0: hint += "   |   turns without a capture: %d of 10" % (int(d.quiet) / 2)
	C.append({"x": 0.0, "z": 0.7, "w": 0.95, "d": 0.07, "h": 0.01, "col": "2a2230", "txt": hint, "act": "", "sel": ""})
	info.append("%s (light) vs %s (dark)" % [st.players[int(d.p[0])].name, st.players[int(d.p[1])].name])
	info.append("Game %d, best of three: %d-%d" % [int(d.leg), int(d.w[0]), int(d.w[1])])
	info.append("In hand: %d and %d" % [int(d.hand[0]), int(d.hand[1])])
	if int(d.quiet) > 0: info.append("Turns without a capture: %d of 10" % (int(d.quiet) / 2))
	return {"cells": C, "info": info}
