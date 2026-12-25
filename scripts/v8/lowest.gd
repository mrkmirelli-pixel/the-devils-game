## Lowest Alone: hands 1-8. Each round everyone shows two cards, then secretly plays one of them.
## The lowest number nobody else played wins its value in points plus a token. The played card is spent;
## the shown card that was not played is locked for the next round. Hands reset after rounds 6 and 12.
## Every third round (while more than three are left) the top score, plus 1 per token, is safe and leaves;
## everyone else's points reset, tokens kept. The last three play to round 18.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Lowest Alone"
const ROUNDS := 18
const INTRO := ["Lowest Alone.", "Show two cards, play one. The lowest number nobody else played scores its value."]
const RULES := ["Everyone holds the cards 1 to 8. Eighteen rounds; hands are renewed after rounds 6 and 12.", "Each round, first show two of your cards to the table. Then secretly mark which of the two you play.",
	"Numbers played by more than one player cancel. The lowest number left wins: its owner scores that many points and a victory token.",
	"The played card is spent. The other shown card is locked for the next round only.",
	"After every third round, while more than three remain: points plus one per token are counted, the top player is safe and leaves the table, and everyone else's points go back to zero. Tokens stay. Ties go to more tokens, then the latest round winner.",
	"The last three play to round 18. They rank by points plus tokens."]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "hand": [1, 2, 3, 4, 5, 6, 7, 8], "show": [], "play": 0, "pts": 0, "wins": 0, "lock": 0, "safe": 0, "lastwin": 0})
	return {"n": names.size(), "players": P, "round": 1, "phase": "show", "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "last": {}, "seed": seed_v, "safe_n": 0}

static func _in(st: Dictionary) -> Array:
	return range(int(st.n)).filter(func(i): return int(st.players[i].safe) == 0)
static func _usable(p: Dictionary) -> Array:
	return (p.hand as Array).filter(func(c): return int(c) != int(p.lock))

## a fixed number in [0,1) from the match seed, round, phase and seat order: the same table always plays the same way
static func _u(st: Dictionary, i: int, salt: int) -> float:
	var h: int = hash([int(st.seed), int(st.round), salt, TG.rot(st, i)])
	return float(posmod(h, 100003)) / 100003.0

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return _in(st)

static func moves(st: Dictionary, i: int) -> Array:
	var p: Dictionary = st.players[i]
	var M: Array = []
	if st.phase == "show":
		var h: Array = _usable(p)
		for a in h.size():
			for b in range(a + 1, h.size()):
				M.append({"id": "%d,%d" % [h[a], h[b]], "parts": ["Show %d" % h[a], "and %d" % h[b]]})
	else:
		for c in p.show: M.append({"id": str(c), "parts": ["Play %d" % c]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "show":
		for i in mv:
			var s: PackedStringArray = str(mv[i]).split(",")
			st.players[i].show = [int(s[0]), int(s[1])]
		st.phase = "play"
		L.append("Round %d. The pairs are shown." % int(st.round))
		return L
	var cnt := {}
	for i in mv:
		var c: int = int(mv[i])
		st.players[i].play = c
		cnt[c] = int(cnt.get(c, 0)) + 1
	var win := -1
	var wc := 99
	for i in mv:
		var c: int = int(st.players[i].play)
		if int(cnt[c]) == 1 and c < wc: wc = c; win = i
	if win >= 0:
		st.players[win].pts += wc
		st.players[win].wins += 1
		st.players[win].lastwin = int(st.round)
		L.append("%s plays the only %d: %d points and a token." % [st.players[win].name, wc, wc])
	else:
		L.append("Every number was matched. Nobody scores.")
	var plays := {}
	for i in mv: plays[i] = int(st.players[i].play)
	st.last = {"win": win, "c": wc, "plays": plays}
	for i in mv:
		var p: Dictionary = st.players[i]
		(p.hand as Array).erase(int(p.play))
		var sh: Array = p.show
		p.lock = int(sh[0]) if int(sh[1]) == int(p.play) else int(sh[1])
		p.show = []
	var r: int = int(st.round)
	if r == 6 or r == 12:
		for i in _in(st):
			st.players[i].hand = [1, 2, 3, 4, 5, 6, 7, 8]; st.players[i].lock = 0
		L.append("Fresh hands.")
	var live := _in(st)
	if r % 3 == 0 and live.size() > 3 and r < ROUNDS:
		live.sort_custom(func(a, b): return _key(st, a) > _key(st, b))
		var s0: int = live[0]
		st.safe_n = int(st.safe_n) + 1
		st.players[s0].safe = int(st.safe_n)
		L.append("%s is safe with %d and leaves the table. Points reset." % [st.players[s0].name, int(st.players[s0].pts) + int(st.players[s0].wins)])
		for i in _in(st): st.players[i].pts = 0
	st.round = r + 1
	st.phase = "show"
	if int(st.round) > ROUNDS: st.over = true
	return L

## settlement order: points plus tokens, then tokens, then the latest round won
static func _key(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	return float(int(p.pts) + int(p.wins)) * 10000.0 + float(p.wins) * 100.0 + float(p.lastwin)

# ---------- the Genius player ----------
## P(seat i wins with card c) given the other players' play distributions q[j][card]
static func _win_p(st: Dictionary, i: int, c: int, q: Array) -> float:
	var p0 := 1.0
	for j in st.n:
		if j != i: p0 *= 1.0 - float(q[j].get(c, 0.0))
	var p := p0
	for v in range(1, c):
		# P(exactly one other plays v)
		var one := 0.0
		for j in st.n:
			if j == i: continue
			var t := float(q[j].get(v, 0.0))
			for k in st.n:
				if k != i and k != j: t *= 1.0 - float(q[k].get(v, 0.0))
			one += t
		p *= maxf(0.0, 1.0 - one)
	return p

static func _prior(st: Dictionary, j: int) -> Dictionary:
	if int(st.players[j].safe) > 0: return {}
	var h: Array = _usable(st.players[j])
	var d := {}
	# players lean low: weight 9-c
	var tot := 0.0
	for c in h: tot += 9.0 - float(c)
	for c in h: d[c] = (9.0 - float(c)) / tot
	return d

static func bot(st: Dictionary, i: int) -> String:
	var q: Array = []
	if st.phase == "show":
		for j in st.n: q.append(_prior(st, j))
		var h: Array = _usable(st.players[i])
		var ev := {}
		for c in h:
			# a spent card costs a little: high cards are the late-round fallback
			ev[c] = float(c) * _win_p(st, i, c, q) - 0.04 * float(c)
		# identical thinkers must not all show the same pair: mix over the good pairs (a quantal response)
		var ids: Array = []
		var w: Array = []
		var tot := 0.0
		for a in h.size():
			for b in range(a + 1, h.size()):
				var v: float = maxf(ev[h[a]], ev[h[b]]) + 0.25 * minf(ev[h[a]], ev[h[b]])
				ids.append("%d,%d" % [h[a], h[b]]); w.append(exp(v * 2.5)); tot += exp(v * 2.5)
		var u := _u(st, i, 1) * tot
		for k in ids.size():
			u -= float(w[k])
			if u <= 0.0: return ids[k]
		return ids[-1]
	# play: fictitious play over the shown pairs
	for j in st.n:
		var s: Array = st.players[j].show
		q.append({s[0]: 0.5, s[1]: 0.5} if s.size() == 2 else {})
	for it in 6:
		var nq: Array = []
		for j in st.n:
			var s: Array = st.players[j].show
			if s.size() != 2: nq.append({}); continue
			var ea: float = float(s[0]) * _win_p(st, j, int(s[0]), q)
			var eb: float = float(s[1]) * _win_p(st, j, int(s[1]), q)
			var pa: float = clampf(0.5 + 0.5 * tanh((ea - eb) * 1.5), 0.05, 0.95)
			nq.append({s[0]: lerpf(float(q[j][s[0]]), pa, 0.5), s[1]: lerpf(float(q[j][s[1]]), 1.0 - pa, 0.5)})
		q = nq
	# play our equilibrium mix, drawn from the fixed seat-neutral number
	var me: Array = st.players[i].show
	return str(me[0] if _u(st, i, 2) < float(q[i][me[0]]) else me[1])

static func score(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	if int(p.safe) > 0: return 1e9 - float(p.safe)
	return _key(st, i)
static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(score(st, i))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.safe) > 0: return "safe (%d)" % int(p.safe)
	var b := "%d pts, %d tokens" % [int(p.pts), int(p.wins)]
	if st.phase == "play" and (p.show as Array).size() == 2: b += "  |  shows %d %d" % [p.show[0], p.show[1]]
	return b

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var rnd: int = mini(int(st.round), ROUNDS)
	var info: Array = ["Round %d of %d" % [rnd, ROUNDS]]
	var mine_turn: bool = me >= 0 and not st.over and int(st.players[me].safe) == 0
	# round track: eighteen counters, a ring marks the rounds that end in a safe seat
	for r in ROUNDS:
		var k: int = r + 1
		var gs := "done" if k < int(st.round) or st.over else ("now" if k == int(st.round) else "next")
		C.append({"x": -0.5 + 0.0588 * float(r), "z": -0.55, "w": 0.045, "d": 0.045, "h": 0.01, "col": "d8b45a", "txt": str(k), "gl": "pip", "gs": gs,
			"gt": "safe" if k % 3 == 0 and k < ROUNDS else "", "act": "", "sel": "", "tip": "Round %d" % k})
	var phase := "Show two cards" if st.phase == "show" else "Play one of the two"
	var who := "Game over" if st.over else ("Your move" if mine_turn else "Watching")
	if me >= 0 and int(st.players[me].safe) > 0 and not st.over: who = "You are safe"
	C.append({"x": 0.0, "z": -0.44, "w": 0.7, "d": 0.07, "h": 0.01, "col": "3a2a0c" if mine_turn else "2a2230", "txt": "%s  |  %s" % [phase, who], "act": "", "sel": ""})
	# one pill per player: points, tokens, safe seat
	var cols: int = 1 if int(st.n) <= 4 else (2 if int(st.n) <= 8 else 3)
	var per: int = int(ceil(float(st.n) / float(cols)))
	var pw: float = 1.0 / float(cols) - 0.02
	for i in int(st.n):
		var p: Dictionary = st.players[i]
		var cx: int = i / per
		var cy: int = i % per
		var tx := "%s  %d pts  %d tok" % [p.name, int(p.pts), int(p.wins)]
		var col := "2a2230"
		if int(p.safe) > 0: tx = "%s  safe (%d)" % [p.name, int(p.safe)]; col = "14384a"
		elif st.phase == "play" and (p.show as Array).size() == 2: tx += "  [%d %d]" % [p.show[0], p.show[1]] if i == me else "  [shown]"
		C.append({"x": -0.5 + pw * 0.5 + (pw + 0.02) * float(cx) + 0.0, "z": -0.34 + 0.07 * float(cy), "w": pw, "d": 0.06, "h": 0.01, "col": col, "txt": tx, "act": "", "sel": "", "mine": i == me})
	# last round: every played card, the winner in gold
	var lst: Dictionary = st.last
	var zl: float = -0.34 + 0.07 * float(per) + 0.14
	if not lst.is_empty():
		var pl: Dictionary = lst.plays
		var ks: Array = pl.keys()
		var nk: int = ks.size()
		var cw: float = minf(0.11, 0.98 / maxf(1.0, float(nk)) - 0.01)
		for kk in nk:
			var k: int = int(ks[kk])
			var won: bool = int(lst.win) == k
			C.append({"x": (float(kk) - float(nk - 1) * 0.5) * (cw + 0.012), "z": zl, "w": cw, "d": cw * 1.35, "h": 0.004, "col": "efe6d2",
				"gl": "numcard", "gs": "win" if won else "play", "gt": str(pl[k]), "txt": str(st.players[k].name).substr(0, 6), "act": "", "sel": "", "mine": k == me})
		info.append("Last round: " + ("%s won with %d" % [st.players[int(lst.win)].name, int(lst.c)] if int(lst.win) >= 0 else "no winner"))
	# your hand
	if me >= 0:
		var p: Dictionary = st.players[me]
		for c in 8:
			var v: int = c + 1
			var inh: bool = (p.hand as Array).has(v)
			var locked: bool = inh and v == int(p.lock)
			var shown: bool = (p.show as Array).has(v)
			var picked: bool = sel.size() > 0 and str(sel[0]) == "Show %d" % v
			var act := ""
			if not st.over and st.phase == "play" and shown: act = str(v)
			var gs := "hand"
			if not inh: gs = "spent"
			elif locked: gs = "lock"
			elif shown or picked: gs = "pick"
			C.append({"x": -0.5 + 0.1428 * float(c) + 0.0, "z": 0.4 if gs != "pick" else 0.37, "w": 0.125, "d": 0.2, "h": 0.004, "col": "efe6d2",
				"gl": "numcard", "gs": gs, "gt": str(v), "txt": "", "act": act, "sel": "Show %d" % v, "tip": "Card %d" % v})
	return {"cells": C, "info": info}
