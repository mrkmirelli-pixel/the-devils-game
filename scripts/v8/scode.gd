extends RefCounted
## S3 exile match 3: Secret Code. 26 lettered cards, find the four letters in alphabetical order that meet every condition.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Secret Code"
const INTRO := ["Secret Code.", "Twenty-six cards, A to Z, each with a number, a colour and a suit. Find the four letters, in alphabetical order, that meet every condition, then buzz and answer."]
const RULES := [
	"Up to four players. Twenty-six cards lie face up, one for each letter A to Z. Each card has a letter, a number, a colour and a suit. Every round lists its conditions: sums of the four numbers, how many colours or suits are used, differences and products of two numbers, and which suit or colour the lowest, second-lowest or highest card has compared with how often it appears among all 26 cards.",
	"Find the code: four letters in alphabetical order that satisfy all the conditions. The order of the numbers in the conditions follows the order of the letters in the code. Press the buzzer, then answer within ten seconds. A wrong answer locks you out of that round. A correct answer saves you and takes you out of the rest of the match.",
	"The match runs one round fewer than there are players, up to three rounds: the first has five conditions, the second six, the third five or more. Anyone who has not been saved when the rounds end is sent home.",
	"Stand-ins: the show gave no number range or code letter rule beyond the sample puzzles, so numbers are 1 to 26 each used once, colours are four, suits are four (circle, star, square, triangle), and each puzzle is built so its answer is unique. Real-time buzzing is replaced by a buzz line set by a hash each round, never by seat. Bots solve from the listed conditions and never answer wrongly. A human who runs out of time has the bot answer. The earliest saved player ranks first, and the round one winner earns 3 Pieces. 3 starting Pieces."]
const COLS := ["Red", "Blue", "Green", "Yellow"]
const CHEX := ["b04a4a", "4a6ab0", "4a9a5a", "b8a43a"]
const SUITS := ["circle", "star", "square", "triangle"]
const KINDS := ["sumle", "cols", "suits", "diff", "prodle", "maxmin", "srank", "crank", "odd", "gt", "sumge", "diff"]
const MINC := [5, 6, 5]
const ORD := ["first", "second", "third", "fourth"]
const LOWW := ["lowest", "second-lowest", "third-lowest", "highest"]
const FREQ := ["most", "second most", "third most", "least"]
const CCNT := [[9, 7, 6, 4], [8, 7, 6, 5], [10, 7, 5, 4], [9, 8, 5, 4]]
static var _ALL: Array = []
static var _MV: Array = []

static func _let(k: int) -> String: return char(65 + k)
static func _combos() -> Array:
	if _ALL.is_empty():
		for a in 26:
			for b in range(a + 1, 26):
				for c in range(b + 1, 26):
					for d in range(c + 1, 26): _ALL.append([a, b, c, d])
	return _ALL

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 39]), maxi(1, n)), "seed": seed_v, "tabs": []}
	for i in n: st.players.append({"name": names[i], "pieces": 3, "t": -1, "out": false, "won": 0})
	var T: Array = TG.tables(st, 4)
	for t in T.size():
		var tb := {"seats": T[t], "rounds": clampi((T[t] as Array).size() - 1, 0, 3), "rnd": 0, "surv": [], "lock": [], "q": [], "qi": 0,
			"cards": [], "conds": [], "sol": "", "log": [], "over": false, "res": [], "t": t}
		for s in T[t]: st.players[s].t = t
		if int(tb.rounds) == 0:
			tb.over = true
			tb.res = T[t]
		else:
			_round(st, tb, [])
		st.tabs.append(tb)
	_fin(st)
	return st

static func _nm(st: Dictionary, i: int) -> String: return str(st.players[i].name)
static func _log(tb: Dictionary, L: Array, s: String) -> void:
	L.append(s)
	(tb.log as Array).append(s)

static func _deal(sd: int) -> Array:
	var nums: Array = range(1, 27)
	nums.sort_custom(func(a, b): return hash([sd, 1, a]) < hash([sd, 1, b]))
	var tc: Array = CCNT[posmod(hash([sd, 2]), CCNT.size())]
	var ts: Array = CCNT[posmod(hash([sd, 3]), CCNT.size())]
	var cl: Array = []
	var sl: Array = []
	for k in 4:
		for _j in int(tc[posmod(k + hash([sd, 4]), 4)]): cl.append(k)
		for _j in int(ts[posmod(k + hash([sd, 5]), 4)]): sl.append(k)
	var idx: Array = range(26)
	idx.sort_custom(func(a, b): return hash([sd, 6, a]) < hash([sd, 6, b]))
	var idx2: Array = range(26)
	idx2.sort_custom(func(a, b): return hash([sd, 7, a]) < hash([sd, 7, b]))
	var cards: Array = []
	for i in 26: cards.append([int(nums[i]), int(cl[idx[i]]), int(sl[idx2[i]])])
	return cards

static func _rank_of(cards: Array, f: int, key: int) -> int:
	var cnt: Array = [0, 0, 0, 0]
	for c in cards: cnt[int(c[f])] += 1
	var r := 0
	for k in 4:
		if int(cnt[k]) > int(cnt[key]): r += 1
	return r
static func _by_rank(cards: Array, f: int, m: int) -> int:
	for k in 4:
		if _rank_of(cards, f, k) == m: return k
	return -1

static func _ok(cards: Array, c: Dictionary, code: Array) -> bool:
	var nm: Array = []
	var cs := {}
	var ss := {}
	var sum := 0
	for x in code:
		var cd: Array = cards[x]
		nm.append(int(cd[0]))
		cs[int(cd[1])] = 1
		ss[int(cd[2])] = 1
		sum += int(cd[0])
	var k: String = c.k
	match k:
		"sum": return sum == int(c.v)
		"sumle": return sum <= int(c.v)
		"sumge": return sum >= int(c.v)
		"cols": return cs.size() == int(c.v)
		"suits": return ss.size() == int(c.v)
		"diff": return absi(int(nm[c.p]) - int(nm[c.q])) == int(c.v)
		"prodle": return int(nm[c.p]) * int(nm[c.q]) <= int(c.v)
		"maxmin": return int(nm.max()) + int(nm.min()) >= int(c.v)
		"gt": return int(nm[c.p]) > int(nm[c.q])
		"odd":
			var o := 0
			for v in nm: o += int(v) % 2
			return o == int(c.v)
		"srank", "crank":
			var s2: Array = nm.duplicate()
			s2.sort()
			var pos: int = nm.find(s2[c.r])
			var f: int = 2 if k == "srank" else 1
			return int(cards[code[pos]][f]) == _by_rank(cards, f, int(c.m))
	return false

static func _txt(c: Dictionary) -> String:
	var k: String = c.k
	match k:
		"sum": return "The four numbers add up to %d." % int(c.v)
		"sumle": return "The four numbers add up to at most %d." % int(c.v)
		"sumge": return "The four numbers add up to at least %d." % int(c.v)
		"cols": return "%d colours are used." % int(c.v)
		"suits": return "%d suits are used." % int(c.v)
		"diff": return "The %s and %s numbers differ by %d." % [ORD[c.p], ORD[c.q], int(c.v)]
		"prodle": return "The %s and %s numbers multiply to at most %d." % [ORD[c.p], ORD[c.q], int(c.v)]
		"maxmin": return "The largest and smallest numbers add up to at least %d." % int(c.v)
		"gt": return "The %s number is larger than the %s number." % [ORD[c.p], ORD[c.q]]
		"odd": return "%d of the numbers are odd." % int(c.v)
		"srank": return "The suit of the %s card is the one that appears %s often among A to Z." % [LOWW[c.r], FREQ[c.m]]
	return "The colour of the %s card is the one that appears %s often among A to Z." % [LOWW[c.r], FREQ[c.m]]

static func _mk(cards: Array, code: Array, kind: String, h: int) -> Dictionary:
	var nm: Array = []
	var cs := {}
	var ss := {}
	var sum := 0
	for x in code:
		nm.append(int(cards[x][0]))
		cs[int(cards[x][1])] = 1
		ss[int(cards[x][2])] = 1
		sum += int(cards[x][0])
	var p: int = posmod(h, 4)
	var q: int = posmod(p + 1 + posmod(h / 7, 3), 4)
	var c := {"k": kind}
	match kind:
		"sum": c.v = sum
		"sumle": c.v = sum + posmod(h / 5, 4)
		"sumge": c.v = sum - posmod(h / 5, 4)
		"cols": c.v = cs.size()
		"suits": c.v = ss.size()
		"diff":
			c.p = mini(p, q)
			c.q = maxi(p, q)
			c.v = absi(nm[p] - nm[q])
		"prodle":
			c.p = mini(p, q)
			c.q = maxi(p, q)
			c.v = int(ceil(float(nm[p] * nm[q]) / 10.0)) * 10
		"maxmin": c.v = int(nm.max()) + int(nm.min()) - posmod(h / 5, 3)
		"gt":
			c.p = p if nm[p] > nm[q] else q
			c.q = q if nm[p] > nm[q] else p
		"odd":
			var o := 0
			for v in nm: o += v % 2
			c.v = o
		_:
			var s2: Array = nm.duplicate()
			s2.sort()
			var r: int = posmod(h / 3, 4)
			var f: int = 2 if kind == "srank" else 1
			var pos: int = nm.find(s2[r])
			c.r = r
			c.m = _rank_of(cards, f, int(cards[code[pos]][f]))
	c.t = _txt(c)
	return c

## returns {cards, conds, sol}
static func _puzzle(sd: int, rnd: int) -> Dictionary:
	var all: Array = _combos()
	for at in 30:
		var s2: int = hash([sd, rnd, at])
		var cards: Array = _deal(s2)
		var code: Array = all[posmod(hash([s2, 8]), all.size())]
		var cand: Array = all
		var conds: Array = []
		var seen := {}
		var mn: int = MINC[mini(rnd, 2)]
		for step in 40:
			var kind: String = "sum" if step == 0 else KINDS[posmod(hash([s2, 9, step]), KINDS.size())]
			var c: Dictionary = _mk(cards, code, kind, hash([s2, 10, step]))
			if seen.has(c.t): continue
			var nc: Array = cand.filter(func(x): return _ok(cards, c, x))
			if nc.size() == cand.size() and not (cand.size() == 1 and conds.size() < mn): continue
			seen[c.t] = 1
			cand = nc
			conds.append(c)
			if cand.size() == 1 and conds.size() >= mn: break
			if conds.size() >= 9: break
		if cand.size() == 1 and conds.size() >= mn:
			var sol := ""
			for x in cand[0]: sol += _let(x)
			return {"cards": cards, "conds": conds, "sol": sol}
	return {"cards": _deal(sd), "conds": [], "sol": "ABCD"}

static func _round(st: Dictionary, tb: Dictionary, L: Array) -> void:
	tb.rnd = int(tb.rnd) + 1
	var pz: Dictionary = _puzzle(hash([int(st.seed), int(tb.t), 39]), int(tb.rnd) - 1)
	tb.cards = pz.cards
	tb.conds = pz.conds
	tb.sol = pz.sol
	tb.lock = []
	var q: Array = []
	for s in tb.seats:
		if not (tb.surv as Array).has(s): q.append(s)
	var sd: int = int(st.seed)
	q.sort_custom(func(a, b): return hash([sd, int(tb.t), int(tb.rnd), a, 11]) < hash([sd, int(tb.t), int(tb.rnd), b, 11]))
	tb.q = q
	tb.qi = 0
	_log(tb, L, "Round %d: %d conditions. Buzz line: %s." % [int(tb.rnd), (tb.conds as Array).size(), ", ".join(q.map(func(s): return _nm(st, s)))])

static func _fin(st: Dictionary) -> void:
	var all := true
	for tb in st.tabs: all = all and bool(tb.over)
	st.over = all

## A12: a human seat (st.hum, set by game.gd) always buzzes first in a round, so a perfect-solving bot can never finish a round before the human is asked
static func _front(st: Dictionary, tb: Dictionary) -> void:
	var h: int = int(st.get("hum", -1))
	if h < 0 or int(tb.qi) != 0: return
	var q: Array = tb.q
	var k: int = q.find(h)
	if k > 0:
		q.remove_at(k)
		q.push_front(h)

static func turn(st: Dictionary) -> Array:
	var A: Array = []
	if st.over: return A
	for tb in st.tabs:
		if not bool(tb.over): _front(st, tb)
		if not bool(tb.over) and int(tb.qi) < (tb.q as Array).size(): A.append(int(tb.q[int(tb.qi)]))
	return A

static func moves(st: Dictionary, i: int) -> Array:
	if not (turn(st) as Array).has(i): return []
	if _MV.is_empty():
		for c in _combos():
			var ls: Array = c.map(func(x): return _let(x))
			_MV.append({"id": "".join(ls), "parts": ls})
	return _MV

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		if bool(tb.over) or int(tb.qi) >= (tb.q as Array).size() or int(tb.q[int(tb.qi)]) != i: continue
		var id: String = str(mv[i])
		if id == str(tb.sol):
			(tb.surv as Array).append(i)
			st.players[i].won = int(tb.rnd)
			_log(tb, L, "%s buzzes and answers %s. Correct. %s is safe." % [_nm(st, i), id, _nm(st, i)])
			if (tb.surv as Array).size() == 1 and (tb.seats as Array).size() > 1:
				st.players[i].pieces = int(st.players[i].pieces) + 3
				_log(tb, L, "%s earns 3 Pieces." % _nm(st, i))
			_next(st, tb, L)
		else:
			(tb.lock as Array).append(i)
			tb.qi = int(tb.qi) + 1
			_log(tb, L, "%s buzzes and answers %s. Wrong. %s is locked out of this round." % [_nm(st, i), id, _nm(st, i)])
			if int(tb.qi) >= (tb.q as Array).size():
				_log(tb, L, "Nobody found the code. It was %s." % str(tb.sol))
				_next(st, tb, L)
	_fin(st)
	return L

static func _next(st: Dictionary, tb: Dictionary, L: Array) -> void:
	if int(tb.rnd) >= int(tb.rounds) or (tb.surv as Array).size() >= (tb.seats as Array).size() - 1:
		tb.over = true
		tb.q = []
		var res: Array = (tb.surv as Array).duplicate()
		for s in tb.seats:
			if not res.has(s):
				res.append(s)
				st.players[s].out = true
				_log(tb, L, "%s is sent home." % _nm(st, s))
		tb.res = res
	else:
		_round(st, tb, L)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	sc.resize(int(st.n))
	for i in int(st.n):
		var w: int = int(st.players[i].won)
		sc[i] = float(10 - w) if w > 0 else 0.0
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var w: int = int(p.won)
	return "%s  table %d  %s  %d Pieces" % [p.name, int(p.t) + 1, ("safe in round %d" % w) if w > 0 else ("sent home" if bool(p.out) else "in play"), int(p.pieces)]
static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 90.0
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

## the bot reads only the cards and the listed conditions and searches all 14950 codes
static func bot(st: Dictionary, i: int) -> String:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	var cards: Array = tb.cards
	# A12: bots miss about one time in three (deterministic): they leave out the last condition and answer the first code that fits the rest
	var skip: int = -1
	if (tb.conds as Array).size() > 1 and hash([int(st.seed), int(tb.t), int(tb.rnd), i, 77]) % 3 == 0: skip = (tb.conds as Array).size() - 1
	for x in _combos():
		var ok := true
		for ci in (tb.conds as Array).size():
			if ci == skip: continue
			var c: Dictionary = tb.conds[ci]
			if not _ok(cards, c, x):
				ok = false
				break
		if ok:
			var s := ""
			for k in x: s += _let(k)
			return s
	return str(tb.sol)

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var ti: int = int(st.players[me].t) if me >= 0 and me < int(st.n) and int(st.players[me].t) >= 0 else 0
	var tb: Dictionary = st.tabs[ti]
	var act: Array = turn(st)
	var mine: bool = act.has(me)
	info.append("Secret Code  table %d  round %d of %d" % [ti + 1, mini(int(tb.rnd), int(tb.rounds)), int(tb.rounds)])
	if not bool(tb.over) and int(tb.qi) < (tb.q as Array).size(): info.append("%s is at the buzzer." % _nm(st, int(tb.q[int(tb.qi)])))
	for c in tb.conds: info.append(str(c.t))
	var cards: Array = tb.cards
	for k in cards.size():
		var cd: Array = cards[k]
		var l: String = _let(k)
		cells.append({"x": -4.0 + (k % 9) * 1.0, "z": 0.3 + (k / 9) * 0.95, "w": 0.9, "d": 0.85, "h": 0.12, "col": CHEX[cd[1]] if not sel.has(l) else "e8e8f0",
			"txt": "%s  %d\n%s\n%s" % [l, int(cd[0]), COLS[cd[1]], SUITS[cd[2]]], "act": l if mine else ""})
	for s in tb.seats:
		var tag := "in play"
		if (tb.surv as Array).has(s): tag = "safe"
		elif bool(tb.over): tag = "sent home"
		elif (tb.lock as Array).has(s): tag = "locked out"
		info.append("%s  %s" % [_nm(st, s), tag])
	for e in (tb.log as Array).slice(maxi(0, (tb.log as Array).size() - 4)): info.append(str(e))
	return {"cells": cells, "info": info}
