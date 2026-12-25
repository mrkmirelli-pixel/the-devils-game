extends RefCounted
## S3 day 4 main match: Auction Bingo (옥션 빙고), our title Bid Bingo.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Bid Bingo"
const INTRO := ["Bid Bingo.", "Name a shape in the open, bid for it in secret, and learn only at the end what you won for your card."]
const RULES := [
	"Each player has a card of nine squares marked triangle, circle or star, seven name tickets and 30 won in fixed coins: three 1, three 2, two 3, one 5 and one 10. Coins cannot be broken. There are seven rounds, each with two stages.",
	"Stage one: choose a shape and place your ticket in its box. When everyone has chosen, every choice is shown. Stage two: enter the dealer room and bid at least 1 won on that shape. You may exchange a Piece for a 1 won coin while bidding. If you fail to bid at least 1 won you are ranked last at once. Coins bid are spent whatever the outcome.",
	"The highest bid on a shape wins it and receives as many of that shape as there were bidders on it. If the top bid is tied, that number is divided among the winners and rounded down. Winners are not revealed, not even to themselves. Only the winning bid for each shape is shown, and the shape whose winning bid is the highest of the round stays secret until the end.",
	"After round seven the totals are revealed, extra shapes are discarded and your shapes are placed on your card in the best way to make bingos. A bingo is a full row, column or diagonal. Rank by bingos, then filled squares, then unused coins. A full card earns 4 Pieces and the top player takes the Alliance token. About two sevenths of the table reach the living quarters, the last player is eliminated, and the rest go to prison.",
]
const SH := ["Triangle", "Circle", "Star"]
const COINS := [1, 2, 3, 5, 10]
const COUNTS := [3, 3, 2, 1, 1]
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
const ROUNDS := 7

static func _card(seed_v: int, rp: int) -> Array:
	var base: Array = [0, 0, 0, 1, 1, 1, 2, 2, 2]
	var idx: Array = range(9)
	idx.sort_custom(func(a, b): return hash([seed_v, rp, a, 41]) < hash([seed_v, rp, b, 41]))
	var out: Array = []
	for j in 9: out.append(base[int(idx[j])])
	return out

## every distinct (needs of each shape) with its best value, for one card
static func _table(card: Array) -> Array:
	var d: Dictionary = {}
	for m in 512:
		var req: Array = [0, 0, 0]
		for c in 9:
			if (m >> c) & 1: req[int(card[c])] += 1
		var b: int = 0
		for L in LINES:
			if (m >> int(L[0])) & 1 and (m >> int(L[1])) & 1 and (m >> int(L[2])) & 1: b += 1
		var f: int = req[0] + req[1] + req[2]
		var key: int = int(req[0]) * 100 + int(req[1]) * 10 + int(req[2])
		var v: int = b * 100 + f * 10
		if not d.has(key) or int(d[key][3]) < v: d[key] = [req[0], req[1], req[2], v]
	return d.values()

static func _u(tab: Array, h: Array) -> int:
	var best: int = 0
	for e in tab:
		if int(e[0]) <= int(h[0]) and int(e[1]) <= int(h[1]) and int(e[2]) <= int(h[2]) and int(e[3]) > best: best = int(e[3])
	return best

## final placement: [bingos, filled]
static func _place(card: Array, won: Array) -> Array:
	var bb: int = 0
	var bf: int = 0
	for m in 512:
		var req: Array = [0, 0, 0]
		for c in 9:
			if (m >> c) & 1: req[int(card[c])] += 1
		if req[0] > int(won[0]) or req[1] > int(won[1]) or req[2] > int(won[2]): continue
		var b: int = 0
		for L in LINES:
			if (m >> int(L[0])) & 1 and (m >> int(L[1])) & 1 and (m >> int(L[2])) & 1: b += 1
		var f: int = req[0] + req[1] + req[2]
		if b > bb or (b == bb and f > bf):
			bb = b
			bf = f
	return [bb, bf]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 30]), maxi(1, n)),
		"seed": seed_v, "round": 1, "phase": "pick", "hist": [], "fcount": 0, "choice": []}
	for i in n:
		var rp: int = posmod(i + int(st.rot), maxi(1, n))
		var card: Array = _card(seed_v, rp)
		st.players.append({"name": names[i], "pieces": 3, "coins": COUNTS.duplicate(), "card": card, "tab": _table(card),
			"won": [0, 0, 0], "act": true, "fseq": 0, "sh": -1, "done": false, "bid": 0, "log": [], "style": hash([seed_v, rp, 77]) % 4})
		st.choice.append(-1)
	_begin_round(st, [])
	return st

static func _value(p: Dictionary) -> int:
	var v: int = 0
	for k in 5: v += int(p.coins[k]) * int(COINS[k])
	return v

static func _forfeit(st: Dictionary, i: int, ev: Array, why: String) -> void:
	var p: Dictionary = st.players[i]
	p.act = false
	st.fcount = int(st.fcount) + 1
	p.fseq = int(st.fcount)
	ev.append("%s %s and is ranked last." % [p.name, why])

static func _begin_round(st: Dictionary, ev: Array) -> void:
	st.phase = "pick"
	var order: Array = range(int(st.n))
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	for i in order:
		var p: Dictionary = st.players[int(i)]
		if bool(p.act) and _value(p) == 0 and int(p.pieces) == 0:
			_forfeit(st, int(i), ev, "has nothing left to bid")
		p.sh = -1
		p.done = false
		p.bid = 0
		st.choice[int(i)] = -1
	var live: int = 0
	for p in st.players:
		if bool(p.act): live += 1
	if live == 0: _finish(st, ev)

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	var out: Array = []
	for i in int(st.n):
		var p: Dictionary = st.players[i]
		if not bool(p.act): continue
		if st.phase == "pick" and int(p.sh) < 0: out.append(i)
		elif st.phase == "bid" and not bool(p.done): out.append(i)
	return out

static func _combos(p: Dictionary) -> Array:
	var out: Array = []
	for a in range(int(p.coins[0]) + 1):
		for b in range(int(p.coins[1]) + 1):
			for c in range(int(p.coins[2]) + 1):
				for d in range(int(p.coins[3]) + 1):
					for e in range(int(p.coins[4]) + 1):
						var t: int = a + 2 * b + 3 * c + 5 * d + 10 * e
						if t > 0: out.append({"c": [a, b, c, d, e], "t": t, "k": a + b + c + d + e})
	return out

static func _desc(c: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for k in [4, 3, 2, 1, 0]:
		for _j in int(c[k]): parts.append(str(COINS[k]))
	return " + ".join(parts)

static func moves(st: Dictionary, i: int) -> Array:
	var p: Dictionary = st.players[i]
	var out: Array = []
	if st.over or not bool(p.act): return out
	if st.phase == "pick":
		if int(p.sh) < 0:
			for k in 3: out.append({"id": "s%d" % k, "parts": [SH[k]]})
		return out
	if bool(p.done): return out
	if int(p.pieces) > 0: out.append({"id": "ex", "parts": ["Exchange 1 Piece"]})
	var cs: Array = _combos(p)
	var per: Dictionary = {}
	for e in cs: per[int(e.t)] = int(per.get(int(e.t), 0)) + 1
	for e in cs:
		var c: Array = e.c
		var id: String = "b:%d,%d,%d,%d,%d" % [c[0], c[1], c[2], c[3], c[4]]
		var lab: String = "%d won" % int(e.t)
		if int(per[int(e.t)]) > 1: out.append({"id": id, "parts": [lab, _desc(c)]})
		else: out.append({"id": id, "parts": [lab]})
	out.sort_custom(func(a, b): return int(str(a.parts[0]).to_int()) < int(str(b.parts[0]).to_int()))
	out.append({"id": "pass", "parts": ["Do not bid"]})
	return out

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var ev: Array = []
	if st.over: return ev
	var seats: Array = mv.keys()
	seats.sort_custom(func(a, b): return TG.rot(st, int(a)) < TG.rot(st, int(b)))
	for s in seats:
		var i: int = int(s)
		var id: String = str(mv[s])
		var p: Dictionary = st.players[i]
		if not bool(p.act): continue
		if st.phase == "pick":
			if id.begins_with("s") and int(p.sh) < 0:
				p.sh = int(id.substr(1))
				st.choice[i] = int(p.sh)
		elif not bool(p.done):
			if id == "ex":
				if int(p.pieces) > 0:
					p.pieces = int(p.pieces) - 1
					p.coins[0] = int(p.coins[0]) + 1
					ev.append("%s exchanges a Piece for a 1 won coin." % p.name)
			elif id == "pass":
				p.done = true
				p.bid = 0
				_forfeit(st, i, ev, "does not bid")
			elif id.begins_with("b:"):
				var q: PackedStringArray = id.substr(2).split(",")
				var ok: bool = q.size() == 5
				var tot: int = 0
				if ok:
					for k in 5:
						var u: int = int(q[k])
						if u < 0 or u > int(p.coins[k]): ok = false
						tot += u * int(COINS[k])
				if ok and tot > 0:
					for k in 5: p.coins[k] = int(p.coins[k]) - int(q[k])
					p.bid = tot
					p.done = true
	if st.phase == "pick":
		var all: bool = true
		for i in int(st.n):
			if bool(st.players[i].act) and int(st.players[i].sh) < 0: all = false
		if all:
			st.phase = "bid"
			for k in 3:
				var who: PackedStringArray = PackedStringArray()
				for i in int(st.n):
					if bool(st.players[i].act) and int(st.players[i].sh) == k: who.append(str(st.players[i].name))
				if who.size() > 0: ev.append("%s: %s." % [SH[k], ", ".join(who)])
	elif st.phase == "bid":
		var all2: bool = true
		for i in int(st.n):
			if bool(st.players[i].act) and not bool(st.players[i].done): all2 = false
		if all2: _resolve(st, ev)
	return ev

static func _resolve(st: Dictionary, ev: Array) -> void:
	var wb: Array = [0, 0, 0]
	var nb: Array = [0, 0, 0]
	var awards: Array = []
	for k in 3:
		var bidders: Array = []
		for i in int(st.n):
			var p: Dictionary = st.players[i]
			if int(p.sh) == k: nb[k] = int(nb[k]) + 1
			if int(p.sh) == k and int(p.bid) > 0: bidders.append(i)
		var top: int = 0
		for i in bidders: top = maxi(top, int(st.players[int(i)].bid))
		wb[k] = top
		var winners: Array = []
		for i in bidders:
			if int(st.players[int(i)].bid) == top: winners.append(i)
		if winners.size() > 0:
			var each: int = int(bidders.size() / winners.size())
			for i in winners: st.players[int(i)].won[k] = int(st.players[int(i)].won[k]) + each
	var mx: int = maxi(int(wb[0]), maxi(int(wb[1]), int(wb[2])))
	var sec: Array = [false, false, false]
	var parts: PackedStringArray = PackedStringArray()
	for k in 3:
		if mx > 0 and int(wb[k]) == mx:
			sec[k] = true
			parts.append("%s secret" % SH[k])
		else: parts.append("%s %d" % [SH[k], int(wb[k])])
	for i in int(st.n):
		var p2: Dictionary = st.players[i]
		if int(p2.sh) >= 0 and int(p2.bid) > 0:
			p2.log.append({"r": int(st.round), "s": int(p2.sh), "b": int(p2.bid)})
	st.hist.append({"r": int(st.round), "wb": wb, "sec": sec, "nb": nb, "ch": st.choice.duplicate()})
	ev.append("Round %d winning bids: %s." % [int(st.round), ", ".join(parts)])
	if int(st.round) >= ROUNDS:
		_finish(st, ev)
	else:
		st.round = int(st.round) + 1
		_begin_round(st, ev)

static func _score(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	if not bool(p.act):
		return -1.0e12 + float(int(p.fseq)) * -1.0e6 + 0.0
	var r: Array = _place(p.card, p.won)
	return float(r[0]) * 1.0e6 + float(r[1]) * 1.0e4 + float(_value(p))

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n): sc.append(_score(st, i))
	return TG.rank_rows(st, sc)

static func _finish(st: Dictionary, ev: Array) -> void:
	if st.over: return
	st.over = true
	st.phase = "over"
	var R: Array = ranking(st)
	var n: int = int(st.n)
	var live: int = maxi(1, int(round(2.0 * float(n) / 7.0)))
	ev.append("All rounds are done. The hidden winning bids are revealed.")
	for h in st.hist:
		var ps: PackedStringArray = PackedStringArray()
		for k in 3: ps.append("%s %d" % [SH[k], int(h.wb[k])])
		ev.append("Round %d: %s." % [int(h.r), ", ".join(ps)])
	for j in n:
		var i: int = int(R[j].i)
		var p: Dictionary = st.players[i]
		if bool(p.act):
			var r: Array = _place(p.card, p.won)
			ev.append("%s won %d triangles, %d circles and %d stars: %d bingos, %d squares, %d won unused." % [p.name, p.won[0], p.won[1], p.won[2], r[0], r[1], _value(p)])
			if int(r[1]) == 9:
				p.pieces = int(p.pieces) + 4
				ev.append("%s fills the whole card and earns 4 Pieces." % p.name)
		if j == 0: ev.append("%s finishes first and receives the Alliance token." % p.name)
		if j < live: ev.append("%s reaches the living quarters." % p.name)
		elif j < n - 1: ev.append("%s goes to prison." % p.name)
		else: ev.append("%s finishes last and is eliminated." % p.name)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if not bool(p.act) and not st.over: return "%s  ranked last  %d Pieces" % [p.name, int(p.pieces)]
	return "%s  coins %d won  %d Pieces  round %d" % [p.name, _value(p), int(p.pieces), int(st.round)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 300

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- bot -----------------------------------------------------------------

static func _est(st: Dictionary, h: Dictionary, s: int, b: int) -> float:
	var nb: int = int(h.nb[s])
	if nb <= 1: return 1.0
	if not bool(h.sec[s]):
		if b < int(h.wb[s]): return 0.0
		return float(nb) * 0.6
	var m: int = 0
	for k in 3:
		if k != s and not bool(h.sec[k]): m = maxi(m, int(h.wb[k]))
	if b < m: return 0.0
	return float(nb) * 0.45

static func _held(st: Dictionary, i: int) -> Array:
	var f: Array = [0.0, 0.0, 0.0]
	var p: Dictionary = st.players[i]
	for e in p.log:
		var h: Dictionary = st.hist[int(e.r) - 1]
		f[int(e.s)] += _est(st, h, int(e.s), int(e.b))
	return [int(round(f[0])), int(round(f[1])), int(round(f[2]))]

static func _add(h: Array, s: int, k: int) -> Array:
	var o: Array = h.duplicate()
	o[s] = int(o[s]) + k
	return o

static func _rate(st: Dictionary, i: int, s: int) -> float:
	var cnt: int = 0
	var tot: int = 0
	for h in st.hist:
		for j in int(st.n):
			if j != i and int(h.ch[j]) >= 0:
				tot += 1
				if int(h.ch[j]) == s: cnt += 1
	return float(cnt + 1) / float(tot + 3)

static func _live(st: Dictionary) -> int:
	var c: int = 0
	for p in st.players:
		if bool(p.act): c += 1
	return c

static func _pick(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var h: Array = _held(st, i)
	var u0: int = _u(p.tab, h)
	var best: int = 0
	var bs: float = -1.0e9
	for s in 3:
		var ke: float = 1.0 + float(_live(st) - 1) * _rate(st, i, s)
		var k: int = maxi(1, int(round(ke)))
		var g: float = float(_u(p.tab, _add(h, s, k)) - u0)
		var sc: float = g / (1.0 + (ke - 1.0) * 0.7)
		sc += float(hash([int(st.seed), TG.rot(st, i), int(st.round), s]) % 100) / 400.0
		if sc > bs:
			bs = sc
			best = s
	return "s%d" % best

static func _combo_for(p: Dictionary, target: int) -> Array:
	var best: Array = []
	var bt: int = 1000000
	var bk: int = 1000
	var mxs: Array = []
	var mt: int = 0
	for e in _combos(p):
		var t: int = int(e.t)
		if t > mt:
			mt = t
			mxs = e.c
		if t >= target and (t < bt or (t == bt and int(e.k) < bk)):
			bt = t
			bk = int(e.k)
			best = e.c
	if best.is_empty(): best = mxs
	return best

static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.phase == "pick": return _pick(st, i)
	var v: int = _value(p)
	if v == 0 and int(p.pieces) > 0: return "ex"
	var s: int = int(p.sh)
	var rl: int = ROUNDS - int(st.round) + 1
	var k: int = 0
	for j in int(st.n):
		if bool(st.players[j].act) and int(st.players[j].sh) == s: k += 1
	if k <= 1 or v <= 1:
		var c1: Array = _combo_for(p, 1)
		return "b:%d,%d,%d,%d,%d" % [c1[0], c1[1], c1[2], c1[3], c1[4]]
	var h: Array = _held(st, i)
	var u0: int = _u(p.tab, h)
	var g: float = float(_u(p.tab, _add(h, s, k)) - u0)
	var fut: int = int(ceil(float(rl) * 0.8))
	var pr: float = float(_u(p.tab, [int(h[0]) + fut, int(h[1]) + fut, int(h[2]) + fut]) - u0)
	var lam: float = float(v) / maxf(10.0, pr)
	var sty: Array = [0.9, 1.0, 1.15, 1.3]
	var maxpay: int = int(floor(g * lam * float(sty[int(p.style)])))
	if rl == 1 and g > 0.0: maxpay = v
	else: maxpay = mini(maxpay, v - (rl - 1))
	var sum: float = 0.0
	var cnt: int = 0
	for hh in st.hist:
		for q in 3:
			if not bool(hh.sec[q]) and int(hh.nb[q]) > 1:
				sum += float(hh.wb[q])
				cnt += 1
	var est: float = 2.0 if cnt == 0 else sum / float(cnt)
	var tgt: int = 1
	if g > 0.0 and float(maxpay) >= est:
		tgt = mini(maxpay, int(ceil(est)) + 1 + (int(p.style) % 2))
	elif g > 0.0 and maxpay >= 1:
		tgt = 1 if float(maxpay) < est / 1.5 else maxpay
	tgt = clampi(tgt, 1, v)
	var c: Array = _combo_for(p, tgt)
	return "b:%d,%d,%d,%d,%d" % [c[0], c[1], c[2], c[3], c[4]]

# ---- board ---------------------------------------------------------------

const GL: Array = ["tri", "circle", "star"]

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	info.append("Bid Bingo  round %d of %d  %s" % [mini(int(st.round), ROUNDS), ROUNDS, "bidding" if st.phase == "bid" else ("choosing shapes" if st.phase == "pick" else "finished")])
	var cols: Array = ["8a5a44", "4a6f8a", "b39a45"]
	for k in 3:
		var who: PackedStringArray = PackedStringArray()
		if st.phase != "pick":
			for i in int(st.n):
				if int(st.players[i].sh) == k and (bool(st.players[i].act) or st.phase == "bid"): who.append(str(st.players[i].name))
		var t: String = SH[k]
		if st.phase == "bid": t += "\n%d bidders" % who.size()
		cells.append({"x": -1.6 + k * 2.0, "z": -0.8, "w": 1.8, "d": 1.8, "h": 0.14, "col": cols[k], "txt": t, "act": SH[k], "gl": GL[k]})
	if me >= 0 and me < int(st.n):
		var p: Dictionary = st.players[me]
		for c in 9:
			var s: int = int(p.card[c])
			cells.append({"x": -5.4 + (c % 3) * 1.0, "z": -1.2 + int(c / 3) * 1.0, "w": 0.92, "d": 0.92, "h": 0.1, "col": cols[s], "txt": "", "act": "", "gl": GL[s], "tip": SH[s]})
		var cn: PackedStringArray = PackedStringArray()
		for k in 5:
			for _j in int(p.coins[k]): cn.append(str(COINS[k]))
		var cx: int = 0
		for k in 5:
			for _j in int(p.coins[k]):
				cells.append({"x": -2.3 + cx * 0.62, "z": 1.0, "w": 0.56, "d": 0.56, "h": 0.1, "col": "b39a45", "txt": "", "act": "", "gl": "coin", "gt": str(COINS[k]), "tip": "%d won coin" % COINS[k]})
				cx += 1
		info.append("Your coins  " + " ".join(cn) + "  (" + str(_value(p)) + " won)  Pieces " + str(int(p.pieces)))
		info.append("Your card is on the left. Shapes you win stay hidden until the end.")
		var mine: PackedStringArray = PackedStringArray()
		for e in p.log: mine.append("R%d %s bid %d" % [int(e.r), SH[int(e.s)], int(e.b)])
		if mine.size() > 0: info.append("Your bids  " + "  /  ".join(mine))
		if int(p.pieces) > 0 and st.phase == "bid" and bool(p.act):
			cells.append({"x": 4.5, "z": -0.8, "w": 1.6, "d": 0.8, "h": 0.14, "col": "385138", "txt": "Exchange 1 Piece", "act": "Exchange 1 Piece"})
	for h in st.hist:
		var ps: PackedStringArray = PackedStringArray()
		for k in 3:
			ps.append("%s %s" % [SH[k], "secret" if bool(h.sec[k]) else str(int(h.wb[k]))])
		info.append("Round %d winning bids  %s  (choosers %d, %d, %d)" % [int(h.r), "  ".join(ps), h.nb[0], h.nb[1], h.nb[2]])
	if st.over:
		for row in ranking(st):
			var q: Dictionary = st.players[int(row.i)]
			var r: Array = _place(q.card, q.won)
			info.append("%s  %d bingos  %d squares  %d won unused" % [q.name, r[0], r[1], _value(q)])
	return {"cells": cells, "info": info}
