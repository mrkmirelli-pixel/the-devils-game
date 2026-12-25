## The Number Hunt (recreates the first season's Secret Number). Everyone is dealt a different number from
## 1 to 100 that nobody sees, not even its owner. Two players meet in one of two contact rooms and each hand
## in a ticket; both see both answers. Tickets (one set each, more for 1 point a set):
##   Plus: the sum (a sum of 20 or less reads "3-20", 180 or more reads "180-199").
##   Times: the last digit of the product.   Divide: larger over smaller, remainder dropped.
##   Zero: how many multiples of ten lie strictly between the two numbers.
## Players may also show each other their notes. After twelve rounds everyone fills an answer sheet:
## own number right +5, wrong -5; anyone else right +1, wrong -1; blanks cost nothing; every number right
## +5 more; each rival who writes your number correctly costs you 1.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "The Number Hunt"
const ROUNDS := 12
const ROOMS := 2
const TOP := 100
const TK := ["+", "x", "/", "0"]
const TKN := {"+": "Plus", "x": "Times", "/": "Divide", "0": "Zero"}
const INTRO := ["The Number Hunt.", "Nobody knows their own number. Meet, trade tickets, and work it out before anyone works out yours."]
const RULES := ["Everyone holds a different number from 1 to 100 that nobody can see, not even its owner.",
	"Meet another player in one of two rooms. Each hands in a ticket and both of you see both answers: Plus (the sum, blurred below 21 and above 179), Times (last digit of the product), Divide (larger over smaller, no remainder), Zero (multiples of ten strictly between).",
	"One ticket set each. Another set costs 1 point. You may also show a player your notes.",
	"After twelve rounds write the numbers you are sure of. Your own: +5 right, -5 wrong. Others: +1 right, -1 wrong. Blank is free. All right: +5. Each rival who writes yours correctly: -1."]

static var _tab := {}
static func _res(t: String, x: int, y: int) -> int:
	match t:
		"+":
			var s := x + y
			return -1 if s <= 20 else (-2 if s >= 180 else s)
		"x": return (x * y) % 10
		"/": return maxi(x, y) / mini(x, y)
	var lo := mini(x, y); var hi := maxi(x, y)
	return maxi(0, (hi - 1) / 10 - lo / 10)
static func _T(t: String) -> PackedInt32Array:
	if not _tab.has(t):
		var a := PackedInt32Array(); a.resize(101 * 101)
		for x in range(1, 101):
			for y in range(1, 101): a[x * 101 + y] = _res(t, x, y)
		_tab[t] = a
	return _tab[t]
static func _say(t: String, r: int) -> String:
	if r == -1: return "3-20"
	if r == -2: return "180-199"
	return str(r)

static func create(names: Array, seed_v: int) -> Dictionary:
	var n := names.size()
	var P: Array = []
	var R := XRng.new(hash([seed_v, 29, "hunt"]))
	var pool: Array = XRng.shuffle(range(1, TOP + 1), R)
	for k in n:
		var dom: Array = []
		for j in n: dom.append(range(1, TOP + 1))
		P.append({"name": names[k], "num": int(pool[k]), "tk": {"+": 1, "x": 1, "/": 1, "0": 1}, "obs": [], "dom": dom, "bought": 0, "pts": 0, "sheet": {}, "shared": {}})
	return {"n": n, "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, n), "seed": seed_v, "r": 1, "phase": "meet", "ask": 0, "log": []}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return range(int(st.n))

static func _tick(p: Dictionary) -> int:
	var c := 0
	for t in TK: c += int(p.tk[t])
	return c

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var me: Dictionary = st.players[i]
	if st.phase == "answer":
		var k: int = st.ask
		var nm: String = "your own" if k == i else st.players[k].name + "'s"
		var d: Array = me.dom[k]
		M.append({"id": "g0", "parts": ["Leave %s number blank" % nm]})
		if d.size() <= 16:
			for v in d: M.append({"id": "g%d" % v, "parts": ["Write %d for %s number" % [v, nm]]})
		return M
	for j in st.n:
		if j == i: continue
		var nm2: String = st.players[j].name
		for t in TK:
			if int(me.tk[t]) > 0: M.append({"id": "c%d%s" % [j, t], "parts": [nm2, "Meet, hand in %s" % TKN[t]]})
		M.append({"id": "s%d" % j, "parts": [nm2, "Show notes"]})
	M.append({"id": "b", "parts": ["Buy a ticket set (1 point)"]})
	M.append({"id": "w", "parts": ["Wait this round"]})
	return M

## arc consistency over one player's notes, plus "all numbers differ"
static func _solve(st: Dictionary, p: Dictionary) -> void:
	var n: int = st.n
	var D: Array = []
	for j in n: D.append(range(1, TOP + 1))
	var ch := true
	var guard := 0
	while ch and guard < 30:
		ch = false; guard += 1
		for o in p.obs:
			var a: int = o[0]; var b: int = o[1]; var tb := _T(o[2]); var r: int = o[3]
			for pass_k in 2:
				var u: int = a if pass_k == 0 else b
				var v: int = b if pass_k == 0 else a
				var keep: Array = []
				for x in D[u]:
					var ok := false
					for y in D[v]:
						if y != x and tb[x * 101 + y] == r: ok = true; break
					if ok: keep.append(x)
				if keep.size() < (D[u] as Array).size(): D[u] = keep; ch = true
		for j in n:
			if (D[j] as Array).size() == 1:
				var v1: int = D[j][0]
				for k in n:
					if k != j and (D[k] as Array).has(v1): (D[k] as Array).erase(v1); ch = true
	p.dom = D

static func _pri(st: Dictionary, a: int, b: int) -> int:
	return mini(posmod(TG.rot(st, a) - int(st.r), int(st.n)), posmod(TG.rot(st, b) - int(st.r), int(st.n)))

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var P: Array = st.players
	var n: int = st.n
	if st.phase == "answer":
		var k: int = st.ask
		for i in n:
			var g := int(str(mv[i]).substr(1))
			if g > 0: P[i].sheet[k] = g
		st.ask = k + 1
		if int(st.ask) >= n: _score(st, L)
		else: L.append("Answer sheets: %s's number next." % P[st.ask].name)
		return L
	var dirty := {}
	var busy := {}
	# purchases
	for i in n:
		if mv[i] == "b":
			for t in TK: P[i].tk[t] = int(P[i].tk[t]) + 1
			P[i].bought = int(P[i].bought) + 1
			L.append("%s buys a ticket set." % P[i].name)
	# notes shown both ways when both agree
	for i in n:
		var m: String = mv[i]
		if m[0] != "s": continue
		var j := int(m.substr(1))
		if j > i and mv[j] == "s%d" % i:
			var all: Array = (P[i].obs as Array).duplicate()
			for o in P[j].obs:
				if not all.has(o): all.append(o)
			P[i].obs = all.duplicate(); P[j].obs = all.duplicate()
			dirty[i] = true; dirty[j] = true
			L.append("%s and %s compare notes." % [P[i].name, P[j].name])
	# contact requests: mutual pairs first, then one-sided requests a free player accepts
	var pairs: Array = []
	for i in n:
		var m: String = mv[i]
		if m[0] != "c": continue
		var j := int(m.substr(1, m.length() - 2))
		var mj: String = mv[j]
		if j > i and mj[0] == "c" and int(mj.substr(1, mj.length() - 2)) == i:
			pairs.append([i, j, m[m.length() - 1], mj[mj.length() - 1]])
	pairs.sort_custom(func(x, y): return _pri(st, x[0], x[1]) < _pri(st, y[0], y[1]))
	var used := 0
	for pr in pairs:
		if used >= ROOMS: L.append("%s and %s find both rooms taken." % [P[pr[0]].name, P[pr[1]].name]); continue
		used += 1; busy[pr[0]] = true; busy[pr[1]] = true
		_meet(st, pr[0], pr[1], pr[2], pr[3], L, dirty)
	if used < ROOMS:
		var asks: Array = []
		for i in n:
			var m: String = mv[i]
			if m[0] != "c" or busy.has(i): continue
			var j := int(m.substr(1, m.length() - 2))
			if busy.has(j) or not (mv[j] == "w" or str(mv[j])[0] == "c"): continue
			asks.append([i, j, m[m.length() - 1]])
		asks.sort_custom(func(x, y): return _pri(st, x[0], x[1]) < _pri(st, y[0], y[1]))
		for a in asks:
			if used >= ROOMS: break
			if busy.has(a[0]) or busy.has(a[1]): continue
			var tj := _accept(st, a[1], a[0])
			if tj == "": continue
			used += 1; busy[a[0]] = true; busy[a[1]] = true
			_meet(st, a[0], a[1], a[2], tj, L, dirty)
	for i in dirty: _solve(st, P[i])
	if L.is_empty(): L.append("Round %d: the rooms stay empty." % int(st.r))
	st.r = int(st.r) + 1
	if int(st.r) > ROUNDS:
		st.phase = "answer"; st.ask = 0
		L.append("Time. Answer sheets, starting with %s's number." % P[0].name)
	return L

static func _meet(st: Dictionary, a: int, b: int, ta: String, tb: String, L: Array, dirty: Dictionary) -> void:
	var P: Array = st.players
	var na: int = P[a].num; var nb: int = P[b].num
	for t in [ta, tb]:
		var o := [a, b, t, _res(t, na, nb)]
		for s in [a, b]:
			if not (P[s].obs as Array).has(o): P[s].obs.append(o)
	P[a].tk[ta] = int(P[a].tk[ta]) - 1
	P[b].tk[tb] = int(P[b].tk[tb]) - 1
	dirty[a] = true; dirty[b] = true
	L.append("%s and %s meet in a contact room." % [P[a].name, P[b].name])

## a free player asked into a room: the Genius player accepts when a ticket still teaches it something
static func _accept(st: Dictionary, me: int, other: int) -> String:
	var p: Dictionary = st.players[me]
	if _tick(p) == 0: return ""
	var pick := _best_ticket(st, me, other)
	return pick

## the ticket whose answer splits my own candidates most evenly (expected candidates left, lowest wins)
static func _best_ticket(st: Dictionary, me: int, other: int) -> String:
	var p: Dictionary = st.players[me]
	var Dm: Array = p.dom[me]; var Do: Array = p.dom[other]
	var best := ""; var bv := INF
	for t in TK:
		if int(p.tk[t]) <= 0: continue
		var tb := _T(t)
		var cnt := {}
		var tot := 0
		var stepm: int = maxi(1, Dm.size() / 40); var stepo: int = maxi(1, Do.size() / 40)
		for xi in range(0, Dm.size(), stepm):
			var x: int = Dm[xi]
			var seen := {}
			for yi in range(0, Do.size(), stepo):
				var y: int = Do[yi]
				if y == x: continue
				var r: int = tb[x * 101 + y]
				if seen.has(r): continue
				seen[r] = true
				cnt[r] = int(cnt.get(r, 0)) + 1; tot += 1
		if tot == 0: continue
		var e := 0.0
		for r in cnt: e += float(cnt[r]) * float(cnt[r])
		e /= float(tot)
		if e < bv - 0.001: bv = e; best = t
	return best

## partner schedule: the circle method over the seat-neutral order, a fresh pairing each round
static func _partner(st: Dictionary, i: int) -> int:
	var n: int = st.n
	var m: int = n if n % 2 == 0 else n + 1
	var pos: int = TG.rot(st, i)
	var r: int = (int(st.r) - 1) % (m - 1)
	var q := -1
	if pos == m - 1: q = r
	elif pos == r: q = m - 1
	else: q = posmod(2 * r - pos, m - 1)
	if q >= n: return -1
	for j in n:
		if TG.rot(st, j) == q: return j
	return -1

static func _ally(st: Dictionary, a: int, b: int) -> bool:
	return TG.rot(st, a) / 3 == TG.rot(st, b) / 3

## The Genius player: meets its scheduled partner, trades notes with its alliance of three, buys a set when
## its own number is still open, and only writes numbers its notes prove.
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.phase == "answer":
		var d: Array = p.dom[st.ask]
		return "g%d" % int(d[0]) if d.size() == 1 else "g0"
	var j := _partner(st, i)
	var open_me: bool = (p.dom[i] as Array).size() > 1
	if j < 0: return "w"
	if _ally(st, i, j) and int(st.r) % 2 == 0 and int(p.shared.get(j, -1)) != (p.obs as Array).size():
		p.shared[j] = (p.obs as Array).size()
		return "s%d" % j
	if _tick(p) == 0:
		return "b" if open_me and int(st.r) <= ROUNDS - 2 and int(p.bought) < 2 else "w"
	var t := _best_ticket(st, i, j)
	if t == "": return "w"
	return "c%d%s" % [j, t]

static func _score(st: Dictionary, L: Array) -> void:
	var P: Array = st.players
	var n: int = st.n
	for i in n:
		var s := -int(P[i].bought)
		var allok := true
		for k in n:
			var g: int = int(P[i].sheet.get(k, 0))
			var ok: bool = g == int(P[k].num)
			if not ok: allok = false
			if g == 0: continue
			if k == i: s += 5 if ok else -5
			else: s += 1 if ok else -1
		if allok: s += 5
		for k in n:
			if k != i and int(P[k].sheet.get(i, 0)) == int(P[i].num): s -= 1
		P[i].pts = s
	for i in n: L.append("%s held %d: %d points." % [P[i].name, int(P[i].num), int(P[i].pts)])
	st.over = true

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(st.players[i].pts))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	if st.over: return "%d pts" % int(st.players[i].pts)
	return "%d tickets" % _tick(st.players[i])

static func _span(d: Array) -> String:
	if d.size() == 1: return str(d[0])
	if d.size() <= 4: return ", ".join(d.map(func(v): return str(v)))
	return "%d left" % d.size()

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.08, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

const TKCOL := {"+": "3f8a54", "x": "3a6aa8", "/": "8a5aa8", "0": "a8423a"}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var n: int = int(st.n)
	var ans: bool = str(st.phase) == "answer"
	var banner: String = "Game over" if st.over else ("Answer sheet: %s number" % ("your own" if int(st.ask) == me else str(st.players[int(st.ask)].name) + "'s") if ans else "Round %d of %d, %d rooms" % [int(st.r), ROUNDS, ROOMS])
	C.append(_pill(0.0, -1.12, 2.0, banner, "3a2a0c"))
	if me < 0 or me >= n:
		return {"cells": C, "info": info}
	var p: Dictionary = st.players[me]
	var sec: String = str(sel[0]) if not sel.is_empty() else ""
	# note cards, one per player: the card narrows as the candidates do
	var cols: int = mini(n, 8)
	var cw: float = minf(0.26, 2.2 / float(maxi(1, cols)) - 0.03)
	var k := 0
	for j in n:
		var d: Array = p.dom[j]
		var nm: String = "you" if j == me else str(st.players[j].name)
		var meet_ok: bool = not st.over and not ans and j != me and sec == ""
		var row: int = k / cols
		var x: float = (float(k % cols) - float(mini(cols, n - row * cols) - 1) * 0.5) * (cw + 0.03)
		var is_ask: bool = ans and int(st.ask) == j
		C.append({"x": x, "z": -0.86 + float(row) * 0.34, "w": cw, "d": 0.28, "h": 0.01, "col": "f0e6c8" if j != me else "d8c9a3",
			"txt": nm.substr(0, 8) + "\n" + _span(d).replace(" left", ""), "act": nm if meet_ok else "", "sel": "",
			"mine": j == me or is_ask, "tip": "Meet %s" % nm if meet_ok else ("Your own note" if j == me else "Notes on " + nm)})
		k += 1
	var rows: int = (n + cols - 1) / cols
	var y0: float = -0.86 + float(rows) * 0.34 + 0.04
	var hint: String = ""
	if st.over:
		for q in st.players: info.append("%s held %d" % [q.name, int(q.num)])
		for a in n:
			C.append(_pill(0.0, y0 + 0.1 + 0.1 * float(a), 1.4, "%s held %d" % [st.players[a].name, int(st.players[a].num)], "7a5a14" if a == me else "2a2230"))
		return {"cells": C, "info": info}
	var ms: Array = moves(st, me)
	if ans:
		var cands: Array = []
		var blank: String = ""
		for m in ms:
			if str(m.id) == "g0": blank = str(m.parts[0])
			else: cands.append({"v": int(str(m.id).substr(1)), "act": str(m.parts[0])})
		hint = "Pick the number or leave it blank" if cands.size() > 0 else "Too many left to list: leave blank"
		var per: int = 8
		for a in cands.size():
			var rr: int = a / per
			var inr: int = mini(per, cands.size() - rr * per)
			C.append({"x": (float(a % per) - float(inr - 1) * 0.5) * 0.25, "z": 0.62 + float(rr) * 0.24, "w": 0.21, "d": 0.2, "h": 0.05,
				"col": "c9a24a", "txt": str(int(cands[a].v)), "act": cands[a].act})
		C.append({"x": 0.0, "z": 1.07, "w": 0.7, "d": 0.18, "h": 0.04, "col": "6a5a44", "txt": "Leave blank", "act": blank})
	else:
		if sec == "":
			hint = "Click a player to meet, or buy a set, or wait"
			C.append({"x": -0.4, "z": 0.95, "w": 0.7, "d": 0.18, "h": 0.04, "col": "c9a24a", "txt": "Buy a set (1 point)", "act": "Buy a ticket set (1 point)"})
			C.append({"x": 0.4, "z": 0.95, "w": 0.7, "d": 0.18, "h": 0.04, "col": "6a5a44", "txt": "Wait this round", "act": "Wait this round"})
		else:
			hint = "Meeting %s: hand in a ticket or show notes" % sec
			var opts: Array = []
			for m in ms:
				if (m.parts as Array).size() > 1 and str(m.parts[0]) == sec: opts.append(str(m.parts[1]))
			for a in opts.size():
				var o: String = opts[a]
				var tk: String = ""
				for t in TK:
					if o.ends_with(TKN[t]): tk = t
				C.append({"x": (float(a) - float(opts.size() - 1) * 0.5) * 0.5, "z": 0.62, "w": 0.46, "d": 0.3, "h": 0.05,
					"col": TKCOL.get(tk, "6a5a44"), "txt": o.replace("Meet, hand in ", ""), "act": o})
		# ticket stock as chips
		for a in (TK.size() if sec == "" else 0):
			var t2: String = TK[a]
			C.append({"x": (float(a) - 1.5) * 0.36, "z": 0.62, "w": 0.3, "d": 0.14, "h": 0.03, "col": TKCOL[t2], "txt": "%s x%d" % [TKN[t2], int(p.tk[t2])], "act": ""})
	C.append(_pill(0.0, 0.36, 1.9, hint, "3a2a0c"))
	var lastn: Array = (p.obs as Array).slice(maxi(0, (p.obs as Array).size() - 3))
	for a in lastn.size():
		var o2: Array = lastn[a]
		C.append(_pill(0.0, 0.1 + float(a - lastn.size() + 1) * 0.1, 1.9, "%s + %s, %s: %s" % [st.players[o2[0]].name, st.players[o2[1]].name, TKN[o2[2]], _say(o2[2], o2[3])], "2a2230"))
	info.append("Tickets: " + ", ".join(TK.map(func(t): return "%s %d" % [TKN[t], int(p.tk[t])])))
	info.append("Your number: " + _span(p.dom[me]))
	return {"cells": C, "info": info}
