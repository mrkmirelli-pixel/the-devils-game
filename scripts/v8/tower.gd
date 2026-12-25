extends RefCounted
## S3 prison day 5: Tower of Equations. Declare the fewest moves to build a tower of blocks that reads as the target number.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Tower of Equations"
const INTRO := ["Tower of Equations.", "A target number appears. Declare how few moves you need to stack blocks into a tower that equals it, then build it in exactly that many."]
const RULES := [
	"Three players sit at a table of number blocks and operator blocks, kept in three stacks. Every block has two faces, so flipping it changes its value. A target number and a tower height of 5 blocks are shown each round. The tower is read from the top block to the bottom block as number, operator, number, operator, number, and the top block must be a number.",
	"A move takes one or more blocks from the top of a stack and places them on another stack in the same order, or flips the top blocks of a stack in place (the group turns over, so its order reverses and every face changes). Flipping a group is one move.",
	"Players have five minutes to buzz in and declare the fewest moves needed to reach the target. Stand-in: players are asked one by one in an order that changes every round, and each may declare or pass. If nobody declares the round is skipped and the stacks stay as they are.",
	"After the first declaration the clock stops and the others get two extra minutes to declare a strictly lower number. Each player may declare once. The lowest declarer then has two minutes to build the tower in exactly that many moves. The stacks stay as they are after the round.",
	"Success in the first five minutes earns 1 point and failure costs 1. Success after the extra two minutes earns 2 points and failure costs 2. The game ends when a player reaches 7 points. The lowest ranked player is eliminated and first place earns 3 Pieces, split among ties with any remainder dropped.",
	"Stand-ins: the block set (four number blocks and three operator blocks), the start stacks, left to right evaluation of the tower, the target chosen so that it can be built in 2 or 3 moves, a tie for last or first broken by the match seed instead of a tiebreaker game, and a 30 round limit. Tables of three; the rest are spread evenly. Players start with 3 Pieces, which have no use here."]
const H := 5
const NONE := -999999
const MAXD := 3
const WIN := 7
const MAXR := 30
const OPS := [["+", "-"], ["-", "*"], ["*", "+"]]
const NUMS := [[1, 6], [2, 5], [3, 8], [4, 9], [2, 7], [3, 6], [1, 8], [5, 9]]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 37]), maxi(1, n)), "seed": seed_v, "tabs": [], "blk": []}
	for i in n: st.players.append({"name": names[i], "pieces": 3, "pts": 0, "t": -1, "out": false})
	var pool: Array = NUMS.duplicate()
	pool.sort_custom(func(a, b): return hash([seed_v, 371, a]) < hash([seed_v, 371, b]))
	for k in 4: st.blk.append({"k": "n", "f": pool[k]})
	for k in 3: st.blk.append({"k": "o", "f": OPS[k]})
	var T: Array = TG.tables(st, 3)
	for t in T.size():
		var tb := {"seats": T[t], "ord": [], "qi": 0, "phase": "first", "tgt": 0, "m": 0, "plan": [], "stk": [], "cmin": 99, "cby": -1, "fby": -1,
			"dph": 1, "done": 0, "round": 0, "log": [], "over": false, "res": [], "able": {}, "ex": []}
		for s in T[t]: st.players[s].t = t
		_shuffle(st, tb, 0)
		_newround(st, tb, [])
		st.tabs.append(tb)
	return st

static func _nm(st: Dictionary, i: int) -> String: return str(st.players[i].name)
static func _log(tb: Dictionary, L: Array, s: String) -> void:
	L.append(s)
	(tb.log as Array).append(s)
static func _face(st: Dictionary, c: int):
	return st.blk[c / 2].f[c % 2]
static func _shuffle(st: Dictionary, tb: Dictionary, salt: int) -> void:
	var codes: Array = []
	for b in 7: codes.append(b * 2 + posmod(hash([int(st.seed), 372, b, salt, int(tb.round)]), 2))
	codes.sort_custom(func(a, b): return hash([int(st.seed), 373, a, salt, int(tb.round), int(tb.seats[0])]) < hash([int(st.seed), 373, b, salt, int(tb.round), int(tb.seats[0])]))
	tb.stk = [codes.slice(0, 3), codes.slice(3, 5), codes.slice(5, 7)]

## value of a stack read top to bottom, or NONE
static func _val(st: Dictionary, s: Array) -> int:
	if s.size() != H: return NONE
	var v := 0
	var op := ""
	for k in H:
		var c: int = int(s[H - 1 - k])
		var isn: bool = st.blk[c / 2].k == "n"
		if isn != (k % 2 == 0): return NONE
		var f = _face(st, c)
		if isn:
			if k == 0: v = int(f)
			elif op == "+": v += int(f)
			elif op == "-": v -= int(f)
			else: v *= int(f)
		else: op = str(f)
	return v
static func _tval(st: Dictionary, stk: Array) -> int:
	for s in stk:
		var v: int = _val(st, s)
		if v != NONE: return v
	return NONE
static func _key(stk: Array) -> String:
	return "|".join(stk.map(func(s): return ",".join(s.map(func(c): return str(c)))))

## successors: [{id, stk}]
static func _succ(stk: Array) -> Array:
	var R: Array = []
	for a in 3:
		var sa: Array = stk[a]
		for k in range(1, sa.size() + 1):
			var grp: Array = sa.slice(sa.size() - k)
			for b in 3:
				if b == a: continue
				var ns: Array = [stk[0].duplicate(), stk[1].duplicate(), stk[2].duplicate()]
				ns[a] = sa.slice(0, sa.size() - k)
				ns[b] = stk[b] + grp
				R.append({"id": "m:%d:%d:%d" % [a, k, b], "stk": ns})
			var fl: Array = []
			for j in range(k - 1, -1, -1): fl.append(int(grp[j]) ^ 1)
			var ns2: Array = [stk[0].duplicate(), stk[1].duplicate(), stk[2].duplicate()]
			ns2[a] = sa.slice(0, sa.size() - k) + fl
			R.append({"id": "f:%d:%d" % [a, k], "stk": ns2})
	return R

static func _plain(tb: Dictionary) -> Array:
	return tb.stk
static func _newround(st: Dictionary, tb: Dictionary, L: Array) -> void:
	tb.round = int(tb.round) + 1
	for attempt in 12:
		var d: int = 2 + posmod(hash([int(st.seed), 374, int(tb.round), int(tb.seats[0]), attempt]), MAXD - 1)
		var par: Dictionary = {}
		var start: String = _key(tb.stk)
		par[start] = ["", ""]
		var front: Array = [[start, tb.stk]]
		var best: Dictionary = {}
		var v0: int = _tval(st, tb.stk)
		for lv in range(1, d + 1):
			var nf: Array = []
			for e in front:
				for sc in _succ(e[1]):
					var k: String = _key(sc.stk)
					if par.has(k): continue
					par[k] = [e[0], sc.id]
					nf.append([k, sc.stk])
					var v: int = _tval(st, sc.stk)
					if v != NONE and v != v0 and not best.has(v): best[v] = [lv, k]
			front = nf
		var lvl := 0
		for v in best: lvl = maxi(lvl, int(best[v][0]))
		if lvl < 1:
			_shuffle(st, tb, attempt + 1)
			continue
		var cand: Array = []
		for v in best:
			if int(best[v][0]) == lvl: cand.append(v)
		cand.sort()
		var tg: int = cand[posmod(hash([int(st.seed), 375, int(tb.round), int(tb.seats[0])]), cand.size())]
		var path: Array = []
		var k2: String = best[tg][1]
		while par[k2][0] != "":
			path.push_front(par[k2][1])
			k2 = par[k2][0]
		tb.tgt = tg
		tb.m = lvl
		tb.plan = path
		break
	var o: Array = (tb.seats as Array).duplicate()
	o.sort_custom(func(a, b): return hash([int(st.seed), 376, int(tb.round), a]) < hash([int(st.seed), 376, int(tb.round), b]))
	tb.ord = o
	tb.able = {}
	var any := false
	for s in o:
		var ok: bool = posmod(hash([int(st.seed), 377, int(tb.round), s]), 3) != 0
		tb.able[s] = ok
		any = any or ok
	if not any: tb.able[o[0]] = true
	tb.qi = 0
	tb.phase = "first"
	tb.cmin = 99
	tb.cby = -1
	tb.fby = -1
	tb.done = 0
	tb.ex = []
	_log(tb, L, "Round %d. Target %d with a tower of %d blocks." % [int(tb.round), int(tb.tgt), H])

static func turn(st: Dictionary) -> Array:
	var A: Array = []
	if st.over: return A
	for tb in st.tabs:
		if bool(tb.over): continue
		A.append(_actor(tb))
	return A
static func _actor(tb: Dictionary) -> int:
	match str(tb.phase):
		"build": return int(tb.cby)
		"extra": return int(tb.ex[int(tb.qi)])
	return int(tb.ord[int(tb.qi)])

static func _label(id: String) -> Array:
	var p: PackedStringArray = id.split(":")
	if p[0] == "f": return ["Flip %d on stack %d" % [int(p[2]), int(p[1]) + 1]]
	return ["Take %d from stack %d" % [int(p[2]), int(p[1]) + 1], "Place on stack %d" % [int(p[3]) + 1]]

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if st.over or int(st.players[i].t) < 0: return M
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	if bool(tb.over) or _actor(tb) != i: return M
	match str(tb.phase):
		"first", "extra":
			var top: int = 7 if str(tb.phase) == "first" else int(tb.cmin)
			for k in range(1, mini(top, 8)):
				M.append({"id": "d:%d" % k, "parts": ["Declare %d" % k]})
			M.append({"id": "p", "parts": ["Pass"]})
		"build":
			for sc in _succ(tb.stk):
				M.append({"id": sc.id, "parts": _label(sc.id)})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		if bool(tb.over): continue
		var id: String = str(mv[i])
		match str(tb.phase):
			"first", "extra": _declare(st, tb, int(i), id, L)
			"build": _build(st, tb, int(i), id, L)
	var all := true
	for tb in st.tabs: all = all and bool(tb.over)
	st.over = all
	return L

static func _declare(st: Dictionary, tb: Dictionary, i: int, id: String, L: Array) -> void:
	var first: bool = str(tb.phase) == "first"
	var n: int = int(id.substr(2)) if id.begins_with("d:") else 99
	if n < int(tb.cmin):
		tb.cmin = n
		tb.cby = i
		_log(tb, L, "%s declares %d moves." % [_nm(st, i), n])
		if first:
			tb.fby = i
			tb.phase = "extra"
			tb.ex = (tb.ord as Array).filter(func(s): return s != i)
			tb.qi = 0
			return
	else:
		_log(tb, L, "%s passes." % _nm(st, i))
	tb.qi = int(tb.qi) + 1
	if first:
		if int(tb.qi) >= (tb.ord as Array).size():
			_log(tb, L, "Nobody declares. The round is skipped.")
			_next(st, tb, L)
	elif int(tb.qi) >= (tb.ex as Array).size():
		tb.phase = "build"
		tb.dph = 1 if int(tb.cby) == int(tb.fby) else 2
		tb.done = 0
		if int(tb.cmin) != int(tb.m): tb.plan = []
		_log(tb, L, "%s builds in exactly %d moves." % [_nm(st, int(tb.cby)), int(tb.cmin)])

static func _build(st: Dictionary, tb: Dictionary, i: int, id: String, L: Array) -> void:
	for sc in _succ(tb.stk):
		if sc.id == id:
			tb.stk = sc.stk
			break
	tb.done = int(tb.done) + 1
	if not (tb.plan as Array).is_empty(): (tb.plan as Array).remove_at(0)
	if int(tb.done) < int(tb.cmin): return
	var ok: bool = _tval(st, tb.stk) == int(tb.tgt)
	var pts: int = int(tb.dph)
	st.players[i].pts = int(st.players[i].pts) + (pts if ok else -pts)
	_log(tb, L, "%s %s the tower. %+d." % [_nm(st, i), "builds" if ok else "fails to build", pts if ok else -pts])
	_next(st, tb, L)

static func _next(st: Dictionary, tb: Dictionary, L: Array) -> void:
	for s in tb.seats:
		if int(st.players[s].pts) >= WIN:
			_log(tb, L, "%s reaches %d points. The game ends." % [_nm(st, s), WIN])
			_finish(st, tb, L)
			return
	if int(tb.round) >= MAXR:
		_log(tb, L, "Round limit reached. The table ends here.")
		_finish(st, tb, L)
		return
	_newround(st, tb, L)

static func _ranked(st: Dictionary, tb: Dictionary) -> Array:
	var o: Array = (tb.seats as Array).duplicate()
	o.sort_custom(func(a, b):
		if int(st.players[a].pts) != int(st.players[b].pts): return int(st.players[a].pts) > int(st.players[b].pts)
		return TG.rot(st, a) < TG.rot(st, b))
	return o
static func _finish(st: Dictionary, tb: Dictionary, L: Array) -> void:
	tb.over = true
	var o: Array = _ranked(st, tb)
	tb.res = o
	var low: int = int(o[o.size() - 1])
	if o.size() > 1:
		st.players[low].out = true
		_log(tb, L, "%s is ranked last and is eliminated." % _nm(st, low))
	var top: int = int(st.players[o[0]].pts)
	var firsts: Array = o.filter(func(s): return int(st.players[s].pts) == top and not bool(st.players[s].out))
	if not firsts.is_empty():
		var each: int = 3 / firsts.size()
		for s in firsts: st.players[s].pieces = int(st.players[s].pieces) + each
		if each > 0: _log(tb, L, "First place earns %d Pieces." % each)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	sc.resize(int(st.n))
	for tb in st.tabs:
		var o: Array = tb.res if bool(tb.over) else _ranked(st, tb)
		for k in o.size(): sc[int(o[k])] = float(o.size() - k) * 100.0 + float(st.players[int(o[k])].pts)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	return "%s  table %d  %d points  %d Pieces" % [p.name, int(p.t) + 1, int(p.pts), int(p.pieces)]
static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 120.0
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Genius bots: they search the blocks for the shortest build; a hashed share of rounds they miss it ----
static func _dfs(st: Dictionary, stk: Array, r: int, tgt: int) -> Array:
	if r == 0: return [] if _tval(st, stk) == tgt else [null]
	for sc in _succ(stk):
		var p: Array = _dfs(st, sc.stk, r - 1, tgt)
		if p.is_empty() or p[0] != null:
			return [sc.id] + p
	return [null]

static func bot(st: Dictionary, i: int) -> String:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	match str(tb.phase):
		"first":
			return "d:%d" % int(tb.m) if bool(tb.able.get(i, false)) else "p"
		"extra":
			return "d:%d" % int(tb.m) if bool(tb.able.get(i, false)) and int(tb.m) < int(tb.cmin) else "p"
		"build":
			var legal: Array = _succ(tb.stk)
			if not (tb.plan as Array).is_empty():
				for sc in legal:
					if sc.id == str(tb.plan[0]): return sc.id
			var r: int = int(tb.cmin) - int(tb.done)
			if r <= 4:
				var p: Array = _dfs(st, tb.stk, r, int(tb.tgt))
				if p.is_empty() or p[0] != null: return str(p[0]) if not p.is_empty() else legal[0].id
			return legal[0].id
	return ""

static func _txt(st: Dictionary, c: int) -> String:
	return "%s (%s)" % [str(_face(st, c)), str(_face(st, c ^ 1))]
static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var ti: int = int(st.players[me].t) if me >= 0 and me < int(st.n) and int(st.players[me].t) >= 0 else 0
	var tb: Dictionary = st.tabs[ti]
	var who := "finished" if bool(tb.over) else "%s to act" % _nm(st, _actor(tb))
	info.append("Tower of Equations  table %d  round %d  %s" % [ti + 1, int(tb.round), who])
	info.append("Target %d in a tower of %d blocks, read top to bottom. Faces show as value (back)." % [int(tb.tgt), H])
	if str(tb.phase) == "build" and not bool(tb.over): info.append("%s must build in exactly %d moves, %d made." % [_nm(st, int(tb.cby)), int(tb.cmin), int(tb.done)])
	elif int(tb.cmin) < 99 and not bool(tb.over): info.append("Lowest declaration: %d moves by %s" % [int(tb.cmin), _nm(st, int(tb.cby))])
	for s in tb.seats: info.append("%s  %d points" % [_nm(st, s), int(st.players[s].pts)])
	for k in 3:
		var sk: Array = tb.stk[k]
		var lines: Array = ["Stack %d" % (k + 1)]
		for j in range(sk.size() - 1, -1, -1): lines.append(_txt(st, int(sk[j])))
		cells.append({"x": -1.6 + 1.6 * k, "z": -0.4, "w": 1.3, "d": 1.6, "h": 0.12, "col": "4a4a52", "txt": "\n".join(lines), "act": ""})
	for e in (tb.log as Array).slice(maxi(0, (tb.log as Array).size() - 5)): info.append(str(e))
	if me >= 0 and me < int(st.n) and not st.over and not bool(tb.over) and (turn(st) as Array).has(me):
		var firsts: Array = []
		for mv in moves(st, me):
			if not firsts.has(str(mv.parts[0])): firsts.append(str(mv.parts[0]))
		for a in mini(firsts.size(), 14):
			cells.append({"x": -3.2 + 0.95 * (a % 7), "z": 2.4 + 0.75 * (a / 7), "w": 0.9, "d": 0.65, "h": 0.1, "col": "6a5a44", "txt": str(firsts[a]), "act": str(firsts[a])})
	return {"cells": cells, "info": info}
