## Low Colour Counts: Balance Mancala as played on S2 day 5 (namu / thewiki rulebook
## transcript). 14 dishes in a ring: Devil at the top, Angel at the bottom, and twelve
## colour dishes alternating red, blue, green clockwise from the Devil's right (01-12).
## Each player has four counters (three if eight play, so the 2-per-dish placement cap
## still fits). A drawn seat-neutral order places one counter at a time, at most two
## per dish, then the same order sows. On a turn pick a dish holding one of your
## counters, take every counter there, and drop them clockwise one per dish, starting
## on the next dish. The owner of the last counter dropped scores the number of
## counters now on that dish, in that dish's colour. Angel adds that many to the
## owner's lowest colour; Devil to the highest. If those colours are tied, the mover
## chooses. The game ends as soon as anyone has 30 in one colour. Final score is
## lowest minus (highest minus lowest). Show Piece stakes (half if 15 or under; first
## takes 5 from last) are not applied; payout is the usual table prize.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Low Colour Counts"
const PITS := 14
const CAP := 2
const LIMIT := 30
const COLS := ["D", "R", "B", "G", "R", "B", "G", "A", "R", "B", "G", "R", "B", "G"]
const HEX := {"R": "#a3202c", "B": "#2e4a7a", "G": "#2d6a4f", "A": "#f2ebe0", "D": "#1a1214"}
const PCOL := ["#c0392b", "#2e86c1", "#d4ac0d", "#27ae60", "#8e44ad", "#e67e22", "#1abc9c", "#ecf0f1"]
const INTRO := ["Low Colour Counts.", "Sow the counters. Your score is how even your three colours are, not how high they are."]
const RULES := ["Fourteen dishes in a ring: a black Devil at the top, a white Angel at the bottom, and twelve colour dishes alternating red, blue and green.",
	"Each player has four counters, or three if eight play so the placement still fits. A drawn order places one counter at a time. A dish may hold at most two during placement; later sowing may stack more.",
	"On a turn choose a dish that holds one of your counters, pick up every counter there, and drop them clockwise, one per dish, starting on the next dish.",
	"The owner of the last counter dropped scores the number of counters now on that dish, in that dish's colour, including the last counter.",
	"If the last counter lands on the Angel, that many points go to the owner's lowest colour. On the Devil they go to the owner's highest colour. If those colours are tied, the mover chooses the colour.",
	"The game ends as soon as anyone has 30 or more in one colour. Final score is the lowest colour minus the gap between the highest and the lowest. A player with 13, 11 and 20 scores 2."]

static func _np(n: int) -> int: return 3 if n >= 8 else 4
static func _lab(k: int) -> String:
	if k == 0: return "Devil"
	if k == 7: return "Angel"
	return "%02d" % k
static func _ci(c: String) -> int: return {"R": 0, "B": 1, "G": 2}.get(c, -1)
static func _cname(c: int) -> String: return ["red", "blue", "green"][c]
static func _final(rgb: Array) -> int:
	var lo: int = mini(int(rgb[0]), mini(int(rgb[1]), int(rgb[2])))
	var hi: int = maxi(int(rgb[0]), maxi(int(rgb[1]), int(rgb[2])))
	return lo * 2 - hi
static func _hit30(rgb: Array) -> bool:
	return int(rgb[0]) >= LIMIT or int(rgb[1]) >= LIMIT or int(rgb[2]) >= LIMIT

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "rgb": [0, 0, 0], "left": 0})
	var n: int = names.size()
	var pcs: int = _np(n)
	for i in n: P[i].left = pcs
	var pits: Array = []
	for k in PITS: pits.append([])
	var rot: int = posmod(hash([seed_v, 17]), maxi(1, n))
	var st := {"n": n, "players": P, "over": false, "rot": rot, "seed": seed_v, "pits": pits, "phase": "place", "order": [], "oi": 0, "turns": 0, "pcs": pcs}
	var order: Array = range(n)
	order.sort_custom(func(a, b):
		var ha: int = hash([seed_v, TG.rot(st, a), 11])
		var hb: int = hash([seed_v, TG.rot(st, b), 11])
		if ha != hb: return ha < hb
		return TG.rot(st, a) < TG.rot(st, b))
	st.order = order
	return st

static func _cur(st: Dictionary) -> int:
	return int(st.order[int(st.oi) % (st.order as Array).size()])
static func _sow_from(pits: Array, fr: int) -> Dictionary:
	var stack: Array = (pits[fr] as Array).duplicate()
	pits[fr] = []
	var i: int = fr
	var last := -1
	for p in stack:
		i = (i + 1) % PITS
		(pits[i] as Array).append(int(p))
		last = int(p)
	return {"last": last, "dest": i}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return [_cur(st)]

static func _tied(rgb: Array, low: bool) -> Array:
	var t: int = mini(int(rgb[0]), mini(int(rgb[1]), int(rgb[2]))) if low else maxi(int(rgb[0]), maxi(int(rgb[1]), int(rgb[2])))
	var A: Array = []
	for c in 3:
		if int(rgb[c]) == t: A.append(c)
	return A
static func _landing(st: Dictionary, fr: int) -> Dictionary:
	var pits: Array = []
	for k in PITS: pits.append((st.pits[k] as Array).duplicate())
	return _sow_from(pits, fr)

static func moves(st: Dictionary, i: int) -> Array:
	if st.over or i != _cur(st): return []
	var M: Array = []
	if st.phase == "place":
		for k in PITS:
			if (st.pits[k] as Array).size() < CAP:
				M.append({"id": "p%d" % k, "parts": ["Place on %s" % _lab(k)]})
		return M
	for k in PITS:
		if not (st.pits[k] as Array).has(i): continue
		if (st.pits[k] as Array).is_empty(): continue
		var ld: Dictionary = _landing(st, k)
		var kind: String = COLS[int(ld.dest)]
		if kind == "A" or kind == "D":
			var ts: Array = _tied(st.players[int(ld.last)].rgb, kind == "A")
			if ts.size() > 1:
				for c in ts:
					M.append({"id": "s%d,%d" % [k, c], "parts": ["Sow from %s" % _lab(k), "as %s" % _cname(c)]})
				continue
		M.append({"id": "s%d" % k, "parts": ["Sow from %s" % _lab(k)]})
	return M

static func _add(st: Dictionary, who: int, col: int, n: int) -> void:
	st.players[who].rgb[col] = int(st.players[who].rgb[col]) + n
static func _score_land(st: Dictionary, dest: int, last: int, mover: int, pick) -> int:
	var kind: String = COLS[dest]
	var n: int = (st.pits[dest] as Array).size()
	var col := -1
	if kind == "A" or kind == "D":
		var ts: Array = _tied(st.players[last].rgb, kind == "A")
		if ts.size() == 1: col = int(ts[0])
		elif pick != null: col = int(pick)
		else: col = int(ts[0])
	else:
		col = _ci(kind)
	_add(st, last, col, n)
	return col

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var i: int = _cur(st)
	if not mv.has(i): return L
	var id: String = str(mv[i])
	if st.phase == "place":
		var k: int = int(id.substr(1))
		if k < 0 or k >= PITS or (st.pits[k] as Array).size() >= CAP: return L
		(st.pits[k] as Array).append(i)
		st.players[i].left = int(st.players[i].left) - 1
		L.append("%s places on %s." % [st.players[i].name, _lab(k)])
		st.oi = int(st.oi) + 1
		var left := 0
		for p in st.players: left += int(p.left)
		if left <= 0:
			st.phase = "sow"
			st.oi = 0
			L.append("Every counter is down. Sowing begins.")
		st.turns = int(st.turns) + 1
		return L
	var parts: PackedStringArray = id.substr(1).split(",")
	var fr: int = int(parts[0])
	var pick = int(parts[1]) if parts.size() > 1 else null
	if fr < 0 or fr >= PITS or not (st.pits[fr] as Array).has(i): return L
	var ld: Dictionary = _sow_from(st.pits, fr)
	var last: int = int(ld.last)
	var dest: int = int(ld.dest)
	var col: int = _score_land(st, dest, last, i, pick)
	var n: int = (st.pits[dest] as Array).size()
	L.append("%s sows from %s. %s scores %d %s on %s." % [st.players[i].name, _lab(fr), st.players[last].name, n, _cname(col), _lab(dest)])
	for p in st.players:
		if _hit30(p.rgb):
			st.over = true
			L.append("%s reaches 30. The game ends." % p.name)
			break
	if not st.over:
		st.oi = int(st.oi) + 1
		if int(st.turns) > 400: st.over = true; L.append("The board is stopped after many turns.")
	st.turns = int(st.turns) + 1
	return L

static func _eval(st: Dictionary, me: int) -> float:
	var mine: float = float(_final(st.players[me].rgb))
	var best := -999.0
	for j in st.n:
		if j == me: continue
		best = maxf(best, float(_final(st.players[j].rgb)))
	var rgb: Array = st.players[me].rgb
	var lo: int = mini(int(rgb[0]), mini(int(rgb[1]), int(rgb[2])))
	var hi: int = maxi(int(rgb[0]), maxi(int(rgb[1]), int(rgb[2])))
	var v: float = mine * 8.0 - best * 5.0 + float(lo) * 2.0 - float(hi - lo) * 2.5
	# more pits holding my counters means more choices later
	var pits := 0
	for k in PITS:
		if (st.pits[k] as Array).has(me): pits += 1
	v += float(pits) * 0.35
	if st.over:
		# a forced end is judged only by the final scores
		v = mine * 20.0 - best * 12.0
	else:
		# ending a rival who is already lopsided, by pushing them to 30, is an attack
		for j in st.n:
			if j == me: continue
			if _hit30(st.players[j].rgb) and _final(st.players[j].rgb) < mine: v += 18.0
			elif _hit30(st.players[j].rgb): v -= 8.0
		if _hit30(st.players[me].rgb) and mine < best: v -= 25.0
	return v

static func bot(st: Dictionary, i: int) -> String:
	var M: Array = moves(st, i)
	if M.is_empty(): return "s0"
	var off: int = TG.rot(st, i) * 3
	var best: String = M[0].id
	var bv := -1e9
	for t in M.size():
		var m: Dictionary = M[(t + off) % M.size()]
		var sv := _snap(st)
		apply(st, {i: m.id})
		var v := _eval(st, i)
		_restore(st, sv)
		if v > bv + 1e-6: bv = v; best = m.id
	return best
static func _snap(st: Dictionary) -> Dictionary:
	var pits: Array = []
	for k in PITS: pits.append((st.pits[k] as Array).duplicate())
	var rgb: Array = []
	var left: Array = []
	for p in st.players:
		rgb.append((p.rgb as Array).duplicate())
		left.append(int(p.left))
	return {"pits": pits, "rgb": rgb, "left": left, "phase": st.phase, "oi": int(st.oi), "turns": int(st.turns), "over": st.over}
static func _restore(st: Dictionary, sv: Dictionary) -> void:
	st.pits = sv.pits
	for j in st.n:
		st.players[j].rgb = sv.rgb[j]
		st.players[j].left = sv.left[j]
	st.phase = sv.phase
	st.oi = sv.oi
	st.turns = sv.turns
	st.over = sv.over

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(_final(st.players[i].rgb)))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	return "R%d B%d G%d  |  %d" % [int(p.rgb[0]), int(p.rgb[1]), int(p.rgb[2]), _final(p.rgb)]

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Placement" if st.phase == "place" else "Sowing"]
	var click := {}
	var mine_turn: bool = me == _cur(st) and not st.over
	if mine_turn:
		var lvl: int = sel.size()
		for m in moves(st, me):
			var ok := true
			for k in lvl:
				if m.parts[k] != sel[k]: ok = false
			if ok and lvl < (m.parts as Array).size(): click[m.parts[lvl]] = true
	for k in PITS:
		var ang := float(k) * TAU / float(PITS)
		var x := sin(ang) * 0.6
		var z := -cos(ang) * 0.6
		var kind: String = COLS[k]
		var sl := ""
		for pre in ["Place on ", "Sow from "]:
			if click.has(pre + _lab(k)): sl = pre + _lab(k)
		var stack: Array = st.pits[k]
		var cols: PackedStringArray = PackedStringArray()
		var mk := ""
		for q in stack:
			cols.append(PCOL[int(q) % 8])
			mk += "1" if int(q) == me else "0"
		var tip := "%s dish, %d counters" % [_lab(k), stack.size()]
		C.append({"x": x, "z": z, "w": 0.2, "d": 0.2, "h": 0.02, "col": HEX[kind], "txt": _lab(k), "gt": ",".join(cols), "gm": mk, "gl": "dish", "act": "", "sel": sl, "tip": tip})
	# colour choice buttons, when a sow needs one
	if sel.size() == 1:
		for c in 3:
			var lab := "as %s" % _cname(c)
			if click.has(lab):
				C.append({"x": -0.2 + 0.2 * c, "z": 0.0, "w": 0.18, "d": 0.08, "h": 0.012, "col": [HEX["R"], HEX["B"], HEX["G"]][c], "txt": _cname(c), "act": "", "sel": lab})
	# centre: phase banner, then one pill per player with colour scores
	var who := "Game over" if st.over else ("Your move" if mine_turn else "%s to move" % st.players[_cur(st)].name)
	var ph := "Placing" if st.phase == "place" else "Sowing"
	C.append({"x": 0.0, "z": -0.31, "w": 0.62, "d": 0.07, "h": 0.01, "col": "3a2a0c" if mine_turn else "2a2230", "txt": "%s  |  %s" % [ph, who], "act": "", "sel": ""})
	var rows: int = int(st.n)
	var zr: float = 0.065
	var z0: float = -0.2
	for i in rows:
		var p: Dictionary = st.players[i]
		var tag := ""
		if st.phase == "place": tag = "  (%d to place)" % int(p.left)
		C.append({"x": 0.0, "z": z0 + zr * float(i), "w": 0.62, "d": 0.058, "h": 0.01, "col": PCOL[i % 8], "txt": "%s  R%d B%d G%d  =  %d%s" % [p.name, int(p.rgb[0]), int(p.rgb[1]), int(p.rgb[2]), _final(p.rgb), tag], "act": "", "sel": "", "mine": i == me})
	if mine_turn and sel.size() == 1:
		C.append({"x": 0.0, "z": 0.32, "w": 0.62, "d": 0.06, "h": 0.01, "col": "2a2230", "txt": "Pick a colour (Back to change)", "act": "", "sel": ""})
	for i in st.n:
		info.append("%s  %s" % [st.players[i].name, seat_info(st, i)])
	return {"cells": C, "info": info}
