extends RefCounted
## S3 prison day 1: Heavy 13. Rock cubes on three porter stands that must not pass 13.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Heavy 13"
const INTRO := ["Heavy 13.", "Place rock cubes on three stands. Whoever pushes a stand past 13 takes every cube on it as penalty points."]
const RULES := [
	"Each player holds seven rock cards numbered 0 to 6 and seven colour chips: two red, two green, two blue and one rainbow. Three porter stands stand on the table, red, green and blue, and each may hold at most 13 in total.",
	"Every round all players secretly submit one rock card and one chip. The chip names the stand and the card is the weight of the rock. A rainbow chip may be placed on any stand. Cards are then shown.",
	"The player who submitted a rainbow chip places first. If nobody did, the highest card places first. Ties go to the holder of the first player marker, then clockwise. After the first placer, the other players place clockwise.",
	"Each player may pass once per round. A passer places after everyone else, and several passers place in the reverse order in which they passed.",
	"If a stand is above 13 after a rock is placed, every rock on it is cleared and the placer takes penalty points equal to the number of rocks cleared. The rock just placed counts in the penalty, then stays on the stand as its base. Rocks that do not tip a stand stay there for the next round.",
	"The player who most recently took penalty points holds the first player marker next round. After round seven everyone gets a fresh set of cards and chips. The match ends after round fourteen.",
	"The player with the most penalty points ranks lowest; a tie is broken against the player who took penalty points most recently. First place earns 4 Pieces. The bottom two of seven are eliminated, scaled to the table.",
	"Stand-ins: the first marker is drawn from the match seed; if several players submit a rainbow chip, the highest card among them places first; a player may only pass while someone else still has to place; the penalty counts every rock on the stand including the tipping one, which then remains as the base. Players start with 3 Pieces, which have no use in this match. Seven players are not required, the cut scales with the table."]
const COL := ["Red", "Green", "Blue"]
const CODE := ["r", "g", "b", "w"]
const LIMIT := 13

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 33]), maxi(1, n)), "seed": seed_v, "round": 1,
		"marker": posmod(hash([seed_v, 331]), maxi(1, n)), "phase": "submit", "stands": [], "queue": [], "pass": [], "late": false,
		"seq": 0, "log": [], "plc": [], "rd": []}
	for i in n: st.players.append({"name": names[i], "pieces": 3, "pen": 0, "lp": 0, "cards": [], "chips": [], "sub": [], "passed": false, "out": false})
	for s in 3: st.stands.append({"tot": 0, "cubes": 0})
	_fresh(st)
	return st

static func _fresh(st: Dictionary) -> void:
	for p in st.players:
		p.cards = [0, 1, 2, 3, 4, 5, 6]
		p.chips = [2, 2, 2, 1]

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	if st.phase == "submit": return range(int(st.n)).filter(func(i): return (st.players[i].sub as Array).is_empty())
	return [int(st.queue[0])] if (st.queue as Array).size() > 0 else []

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if st.over: return M
	var p: Dictionary = st.players[i]
	if st.phase == "submit":
		if not (p.sub as Array).is_empty(): return M
		for c in p.cards:
			for k in 4:
				if int(p.chips[k]) > 0:
					M.append({"id": "%d,%s" % [c, CODE[k]], "parts": ["Card %d" % c, "Rainbow" if k == 3 else COL[k]]})
	else:
		if (st.queue as Array).is_empty() or int(st.queue[0]) != i: return M
		var chip: String = str(p.sub[1])
		if chip == "w":
			for s in 3: M.append({"id": "place:%d" % s, "parts": ["Place on %s" % COL[s]]})
		else: M.append({"id": "place:%d" % CODE.find(chip), "parts": ["Place on %s" % COL[CODE.find(chip)]]})
		if _can_pass(st, i): M.append({"id": "pass", "parts": ["Pass"]})
	return M

static func _can_pass(st: Dictionary, i: int) -> bool:
	return not bool(st.late) and not bool(st.players[i].passed) and (st.queue as Array).size() > 1

## who places first: a rainbow chip, else the highest card; ties clockwise from the marker
static func _first(st: Dictionary) -> int:
	var best: int = -1
	for i in int(st.n):
		if best < 0: best = i; continue
		var ra: int = 1 if str(st.players[i].sub[1]) == "w" else 0
		var rb: int = 1 if str(st.players[best].sub[1]) == "w" else 0
		var ca: int = int(st.players[i].sub[0])
		var cb: int = int(st.players[best].sub[0])
		if ra != rb:
			if ra > rb: best = i
		elif ca != cb:
			if ca > cb: best = i
		elif posmod(i - int(st.marker), int(st.n)) < posmod(best - int(st.marker), int(st.n)): best = i
	return best

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "submit":
		for i in mv:
			var pr: PackedStringArray = str(mv[i]).split(",")
			var p: Dictionary = st.players[int(i)]
			var c: int = int(pr[0])
			var k: int = CODE.find(pr[1])
			p.sub = [c, pr[1]]
			(p.cards as Array).erase(c)
			p.chips[k] = int(p.chips[k]) - 1
		if (turn(st) as Array).is_empty():
			st.phase = "place"
			var f: int = _first(st)
			var q: Array = []
			for j in int(st.n): q.append(posmod(f + j, int(st.n)))
			st.queue = q
			st.pass = []
			st.plc = []
			st.late = false
			st.rd = []
			for j in int(st.n): st.rd.append(int(st.players[j].sub[0]))
			for p in st.players: p.passed = false
			L.append("All rocks are submitted. %s places first." % st.players[f].name)
		return L
	var i: int = int(st.queue[0])
	var p: Dictionary = st.players[i]
	var id: String = str(mv[i])
	if id == "pass":
		p.passed = true
		(st.queue as Array).pop_front()
		(st.pass as Array).append(i)
		L.append("%s passes." % p.name)
		return L
	var s: int = int(id.substr(6))
	var w: int = int(p.sub[0])
	var S: Dictionary = st.stands[s]
	(st.queue as Array).pop_front()
	if int(S.tot) + w > LIMIT:
		var cl: int = int(S.cubes) + 1
		p.pen = int(p.pen) + cl
		st.seq = int(st.seq) + 1
		p.lp = int(st.seq)
		L.append("%s places a %d on %s (total %d). Over 13: %d rocks are cleared and %s takes %d penalty points. The new rock stays as a base." % [p.name, w, COL[s], int(S.tot) + w, cl, p.name, cl])
		S.tot = w
		S.cubes = 1
	else:
		S.tot = int(S.tot) + w
		S.cubes = int(S.cubes) + 1
		L.append("%s places a %d on %s (total %d)." % [p.name, w, COL[s], int(S.tot)])
	(st.plc as Array).append([i, w, s])
	if (st.queue as Array).is_empty() and (st.pass as Array).size() > 0:
		var q2: Array = (st.pass as Array).duplicate()
		q2.reverse()
		st.queue = q2
		st.pass = []
		st.late = true
	if (st.queue as Array).is_empty(): _end_round(st, L)
	return L

static func _end_round(st: Dictionary, L: Array) -> void:
	for p in st.players: p.sub = []
	st.round = int(st.round) + 1
	st.phase = "submit"
	st.late = false
	var mk: int = int(st.marker)
	var bl: int = 0
	for i in int(st.n):
		if int(st.players[i].lp) > bl:
			bl = int(st.players[i].lp)
			mk = i
	st.marker = mk
	if int(st.round) > 14:
		_finish(st, L)
		return
	L.append("Round %d. %s holds the marker." % [int(st.round), st.players[mk].name])
	if int(st.round) == 8:
		_fresh(st)
		L.append("Fresh cards and chips are dealt.")

static func _score(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	return -float(p.pen) * 1000.0 - float(p.lp)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n): sc.append(_score(st, i))
	return TG.rank_rows(st, sc)

static func _finish(st: Dictionary, L: Array) -> void:
	st.over = true
	st.phase = "over"
	var R: Array = ranking(st)
	var n: int = int(st.n)
	var cut: int = clampi(int(round(2.0 * float(n) / 7.0)), 1, maxi(1, n - 1))
	for j in n:
		var p: Dictionary = st.players[int(R[j].i)]
		if j == 0:
			p.pieces = int(p.pieces) + 4
			L.append("%s finishes first with %d penalty points and earns 4 Pieces." % [p.name, int(p.pen)])
		elif j >= n - cut:
			p.out = true
			L.append("%s ranks %d with %d penalty points and is eliminated." % [p.name, j + 1, int(p.pen)])
		else: L.append("%s ranks %d with %d penalty points." % [p.name, j + 1, int(p.pen)])

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	return "%s  %d penalty  %d Pieces" % [p.name, int(p.pen), int(p.pieces)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 180.0
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Genius bots ---------------------------------------------------------
static func _cdf(z: float) -> float:
	return 0.5 * (1.0 + tanh(0.7978845608 * (z + 0.044715 * z * z * z)))

## cost of putting weight w on stand s, given the rocks that may land before it
static func _risk(st: Dictionary, s: int, w: int, before: float) -> float:
	var S: Dictionary = st.stands[s]
	var room: float = float(LIMIT - int(S.tot) - w)
	var m: float = before * 0.31
	var mu: float = m * 3.0
	var sd: float = sqrt(m * 4.0) + 0.5
	var pb: float = 1.0 - _cdf((room + 0.5 - mu) / sd)
	if room < 0.0: pb = 1.0
	return pb * (float(S.cubes) + 1.0 + m)

static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var n: int = int(st.n)
	if st.phase == "place":
		var chip: String = str(p.sub[1])
		var w: int = int(p.sub[0])
		var best: int = -1
		var bv: float = -1.0e9
		for s in (range(3) if chip == "w" else [CODE.find(chip)]):
			var S: Dictionary = st.stands[s]
			var v: float
			if int(S.tot) + w <= LIMIT: v = 100.0 + float(int(S.tot) + w)
			else: v = -float(int(S.cubes) + 1)
			if v > bv:
				bv = v
				best = s
		if bv < 0.0 and _can_pass(st, i): return "pass"
		return "place:%d" % best
	var left: int = 8 - int(st.round) if int(st.round) <= 7 else 15 - int(st.round)
	var bid: String = ""
	var bv2: float = -1.0e9
	for c in p.cards:
		var ahead: float = float(n - 1) * float(6 - int(c)) / 7.0
		for k in 4:
			if int(p.chips[k]) <= 0: continue
			var v2: float
			if k == 3:
				var bb: float = -1.0e9
				for s in 3:
					var room: int = LIMIT - int(st.stands[s].tot) - int(c)
					var cst: float = 0.0 if room >= 0 else float(int(st.stands[s].cubes) + 1)
					bb = maxf(bb, -cst + (0.4 if room >= 0 and room <= 2 else 0.0))
				v2 = bb - (0.7 if left > 1 else 0.0)
			else:
				v2 = -_risk(st, k, int(c), ahead) + 0.03 * float(c)
			v2 += 0.001 * float(posmod(hash([int(st.seed), i, int(st.round), c, k]), 50))
			if v2 > bv2:
				bv2 = v2
				bid = "%d,%s" % [c, CODE[k]]
	return bid

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.08, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var n: int = int(st.n)
	var chipc: Array = ["a8423a", "3f8a54", "3f6f9a", "c9a24a"]
	var cols: Array = ["8a3a34", "3a7a4c", "3a5f8a"]
	var rnd: int = mini(int(st.round), 14)
	var mine_turn: bool = me >= 0 and me < n and (turn(st) as Array).has(me)
	var placing: bool = str(st.phase) == "place"
	var banner: String
	if st.over: banner = "Heavy 13: match over"
	elif placing: banner = "Round %d of 14: %s places" % [rnd, st.players[int(st.queue[0])].name] if (st.queue as Array).size() > 0 else "Round %d of 14" % rnd
	else: banner = "Round %d of 14: choose a rock card and a chip" % rnd
	if mine_turn and not st.over: banner = "Your move.  " + banner
	if not st.over: banner += "   (gold name holds the marker)"
	cells.append(_pill(0.0, -1.0, 2.2, banner, "3a2a0c"))
	# everyone's rock for this round, in a row on top
	var w0: float = 0.21
	for j in n:
		var x: float = (float(j) - float(n - 1) * 0.5) * w0
		var pj: Dictionary = st.players[j]
		var has: bool = not (pj.sub as Array).is_empty()
		var card: Dictionary = {"x": x, "z": -0.74, "w": 0.15, "d": 0.22, "h": 0.02, "col": "2a2230", "txt": "", "act": "", "sel": ""}
		var tag := ""
		if placing and has:
			card.txt = str(int(pj.sub[0]))
			card.col = chipc[CODE.find(str(pj.sub[1]))]
			var done := ""
			for e in (st.plc as Array):
				if int(e[0]) == j: done = "on %s" % COL[int(e[2])]
			if done != "": tag = done
			elif (st.queue as Array).size() > 0 and int(st.queue[0]) == j: tag = "placing"
			elif bool(pj.passed): tag = "passed"
			else: tag = "waits"
		elif has:
			card.txt = "?"; card.down = true; card.col = "4a3a62"
			tag = "ready"
		else:
			card.txt = ""; card.col = "2a2230"
			tag = "choosing"
		if card.txt == "" : card.txt = "-"
		if j == me: card.mine = true
		cells.append(card)
		cells.append(_pill(x, -0.54, 0.2, str(pj.name), "8b1e1e" if j == me else ("7a5a14" if j == int(st.marker) else "2a2a2a")))
		cells.append(_pill(x, -0.46, 0.2, tag, "2a2230"))
	# the three stands
	var can_place: Array = []
	if mine_turn and placing:
		for m in moves(st, me):
			if str(m.id).begins_with("place:"): can_place.append(int(str(m.id).substr(6)))
	for s in 3:
		var S: Dictionary = st.stands[s]
		cells.append({"x": -0.66 + 0.66 * s, "z": 0.0, "w": 0.58, "d": 0.8, "h": 0.12, "col": cols[s], "gl": "stand",
			"gt": "%d:%d:%d" % [int(S.tot), int(S.cubes), LIMIT], "txt": "%s  %d of %d" % [COL[s], int(S.tot), LIMIT],
			"act": ("Place on %s" % COL[s]) if can_place.has(s) else "", "sel": "", "tip": "%s stand: %d of %d, %d rocks" % [COL[s], int(S.tot), LIMIT, int(S.cubes)]})
	# your hand: rock cards, then chips, then pass
	if me >= 0 and me < n and not st.over:
		var mp: Dictionary = st.players[me]
		var picking: bool = mine_turn and not placing
		var chosen := ""
		if not sel.is_empty(): chosen = str(sel[0])
		var cs: Array = mp.cards
		for k in cs.size():
			var cv: int = int(cs[k])
			var lab: String = "Card %d" % cv
			cells.append({"x": (float(k) - float(cs.size() - 1) * 0.5) * 0.19, "z": 0.62, "w": 0.15, "d": 0.22, "h": 0.02, "col": "d8d0c0", "txt": str(cv),
				"act": lab if (picking and chosen == "") else "", "sel": "", "mine": chosen == lab, "tip": "Rock %d" % cv})
		for k in 4:
			var cnt: int = int(mp.chips[k])
			if cnt <= 0: continue
			var nm: String = "Rainbow" if k == 3 else COL[k]
			var xx: float = -0.36 + 0.24 * k
			cells.append({"x": xx, "z": 0.92, "w": 0.15, "d": 0.15, "h": 0.05, "col": chipc[k], "txt": "x%d" % cnt,
				"act": nm if (picking and chosen != "") else "", "sel": "", "tip": "%s chip" % nm})
			cells.append(_pill(xx, 1.04, 0.2, nm, "2a2230"))
		if mine_turn and placing and moves(st, me).any(func(m): return str(m.id) == "pass"):
			cells.append({"x": 0.8, "z": 0.92, "w": 0.3, "d": 0.14, "h": 0.1, "col": "6a5a44", "txt": "Pass", "act": "Pass", "sel": ""})
		var hint := "Your cards and chips"
		if picking: hint = "Pick a rock card, then a chip colour" if chosen == "" else "%s: now pick a chip colour" % chosen
		elif mine_turn and placing: hint = "Click a stand to place your rock, or Pass"
		elif not (mp.sub as Array).is_empty(): hint = "Rock %d submitted, waiting for the others" % int(mp.sub[0])
		cells.append(_pill(0.0, 0.45, 1.6, hint, "3a2a0c"))
	info.append("Heavy 13  round %d of 14  %s" % [rnd, "finished" if st.over else st.phase])
	for i in n:
		var p: Dictionary = st.players[i]
		info.append("%s  %d penalty points%s" % [p.name, int(p.pen), "  marker" if i == int(st.marker) else ""])
	if placing:
		var qs: PackedStringArray = PackedStringArray()
		for j in (st.queue as Array): qs.append("%s (%d)" % [st.players[int(j)].name, int(st.rd[int(j)])])
		info.append("Still to place  " + ", ".join(qs))
	return {"cells": cells, "info": info}
