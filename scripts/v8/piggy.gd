extends RefCounted
## S3 prison day 3: Piggy Bank. Banks of black and white coins are passed; the receiver states a count and anyone may doubt it.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Piggy Bank"
const INTRO := ["Piggy Bank.", "Add coins to a bank and pass it on. The receiver states how many coins of one colour it holds. Doubt a wrong count to win a point."]
const RULES := [
	"Four players sit at a table, each with a numbered piggy bank holding one black and one white coin. The first player, drawn by lot, also holds bank 5 on the top shelf. Counting the coins you hold is forbidden. Banks hold at most 5 coins.",
	"On your turn you add coins to the bank on your bottom shelf, in any combination but at least one, say how many of each colour you added, and pass that bank to a player of your choice. Your top shelf bank drops to your bottom shelf; the bank you passed goes on the receiver's top shelf. What you say you added does not have to be true.",
	"The receiver has 20 seconds to state how many coins of one colour the received bank holds. The colour alternates every turn, black first. Stand-in: the alternation runs through the whole match.",
	"Anyone may then doubt the statement; only the first buzzer counts. Stand-in: players are asked one by one in a seeded order that is rotated by the match seed, and the first to doubt wins the buzz. The bank is opened at once. If the count differs, the doubter gains 1 point and the receiver loses 1. If the statement was right, the doubter loses 1 and the receiver neither gains nor loses. The opened bank leaves the game and the player who lost points is given a new numbered bank with one black and one white coin. Stand-in: after a failed doubt the new bank goes to the receiver, who continues the turn. After a successful doubt the receiver, who lost points, starts the next turn.",
	"If nobody doubts, the receiver adds coins to their own bottom bank and passes it on.",
	"Any player may request a reset. Three requests confirm it. Stand-in: requests are made while the doubt round is open and last until the next bank is opened. If exactly one player did not request it, that player may declare a challenge before the banks are redistributed and must state the black and white counts of every bank in play. A correct challenge earns 3 points and a wrong one costs 2. On a confirmed reset all banks are removed and banks 1 to 5 are redistributed, each with one black and one white coin, and the receiver starts the next turn. Tables of fewer than four players cannot challenge.",
	"When anyone reaches 5 points a ranking check is made at once. The lowest ranked player is eliminated and first place earns 3 Pieces, split equally among tied players with any remainder dropped. Ties are listed by the match seed.",
	"Stand-ins: tables of four, with any leftover players sitting out and ranked below the tables; a bank with 5 coins can only be passed with +0 added; counts are 0 to 5; the match ends after 60 statements at a table and is ranked on the points then. The aired game ended early when a player withdrew, and the host gave no other end condition. Players start with 3 Pieces, which have no use here."]
const CAP := 5
const TRUST := 0.7
const COLN := ["black", "white"]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 35]), maxi(1, n)), "seed": seed_v, "tabs": [], "bel": []}
	for i in n:
		st.players.append({"name": names[i], "pieces": 3, "pts": 0, "t": -1, "out": false})
		st.bel.append({})
	var m: int = mini(4, n)
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var nt: int = maxi(1, n / 4)
	for t in nt:
		var seats: Array = order.slice(t * m, t * m + m)
		var tb := {"seats": seats, "phase": "add", "cur": 0, "banks": {}, "bot": {}, "top": {}, "nid": 1, "turns": 0, "q": [], "reqs": [], "pend": {},
			"chs": [], "cg": [], "who": -1, "over": false, "log": [], "addc": {}, "last": {}, "res": []}
		for s in seats: st.players[s].t = t
		_deal(st, tb, seats[posmod(hash([seed_v, 351, t]), seats.size())])
		st.tabs.append(tb)
	return st

static func _ex(k: int) -> Array:
	var a: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	a[k] = 1.0
	return a
static func _norm(a: Array) -> Array:
	var s := 0.0
	for x in a: s += float(x)
	if s <= 0.0: return _ex(CAP)
	return a.map(func(x): return float(x) / s)
static func _shift(a: Array, d: int) -> Array:
	var o: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for k in 6:
		if k + d <= CAP: o[k + d] += float(a[k])
	return _norm(o)
static func _mixs(a: Array, d: int) -> Array:
	var o: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var s1: Array = _shift(a, d)
	for e in 4:
		var s2: Array = _shift(a, e)
		for k in 6: o[k] += (1.0 - TRUST) * 0.25 * float(s2[k])
	for k in 6: o[k] += TRUST * float(s1[k])
	return _norm(o)

static func _newbank(st: Dictionary, tb: Dictionary) -> int:
	var id: int = int(tb.nid)
	tb.nid = id + 1
	tb.banks[id] = {"b": 1, "w": 1}
	tb.addc[id] = 0
	tb.last[id] = {}
	for s in tb.seats: st.bel[s][id] = {"b": _ex(1), "w": _ex(1)}
	return id
static func _deal(st: Dictionary, tb: Dictionary, mover: int) -> void:
	tb.banks = {}
	tb.nid = 1
	tb.addc = {}
	tb.last = {}
	for s in tb.seats: st.bel[s] = {}
	for s in tb.seats:
		tb.bot[s] = _newbank(st, tb)
		tb.top[s] = -1
	tb.top[mover] = _newbank(st, tb)
	tb.cur = mover
	tb.phase = "add"
	tb.reqs = []
	tb.q = []

static func _log(st: Dictionary, tb: Dictionary, L: Array, s: String) -> void:
	L.append(s)
	(tb.log as Array).append(s)
static func _col(tb: Dictionary) -> int: return int(tb.turns) % 2
static func _nm(st: Dictionary, i: int) -> String: return str(st.players[i].name)
static func _say(b: int, w: int) -> String:
	var p: Array = []
	if b > 0: p.append("%d black" % b)
	if w > 0: p.append("%d white" % w)
	return " and ".join(p) if not p.is_empty() else "nothing"

static func turn(st: Dictionary) -> Array:
	var A: Array = []
	if st.over: return A
	for tb in st.tabs:
		if not bool(tb.over): A.append(int(tb.cur))
	return A

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if st.over or int(st.players[i].t) < 0: return M
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	if bool(tb.over) or int(tb.cur) != i: return M
	match str(tb.phase):
		"add":
			var bk: Dictionary = tb.banks[int(tb.bot[i])]
			var room: int = CAP - int(bk.b) - int(bk.w)
			var adds: Array = []
			if room <= 0: adds.append([0, 0])
			else:
				for b in range(0, room + 1):
					for w in range(0, room + 1 - b):
						if b + w >= 1: adds.append([b, w])
			for a in adds:
				var al: String = "Add %s" % _say(a[0], a[1]) if int(a[0]) + int(a[1]) > 0 else "Add nothing"
				for ab in range(0, CAP + 1):
					for aw in range(0, CAP + 1 - ab):
						var same: bool = ab == int(a[0]) and aw == int(a[1])
						if not same and (ab + aw < 1 or int(a[0]) + int(a[1]) == 0): continue
						var sl: String = "Say the same" if same else "Say %s" % _say(ab, aw)
						for q in tb.seats:
							if q != i: M.append({"id": "a:%d:%d:%d:%d:%d" % [a[0], a[1], ab, aw, q], "parts": [al, sl, "Pass to %s" % _nm(st, q)]})
		"state":
			for k in range(0, CAP + 1): M.append({"id": "s:%d" % k, "parts": ["Say %d %s" % [k, COLN[_col(tb)]]]})
		"doubt":
			if i != int(tb.pend.r): M.append({"id": "d", "parts": ["Doubt"]})
			M.append({"id": "n", "parts": ["Let it stand"]})
			if not (tb.reqs as Array).has(i): M.append({"id": "r", "parts": ["Request reset"]})
		"chdec":
			M.append({"id": "cy", "parts": ["Challenge"]})
			M.append({"id": "cn", "parts": ["Decline"]})
		"chal":
			for b in range(0, CAP + 1):
				for w in range(0, CAP + 1):
					M.append({"id": "g:%d:%d" % [b, w], "parts": ["%d black" % b, "%d white" % w]})
	return M

static func _norm_ok(st: Dictionary) -> void:
	for tb in st.tabs:
		if not bool(tb.over): return
	st.over = true

static func _order(st: Dictionary, tb: Dictionary) -> Array:
	var q: Array = (tb.seats as Array).duplicate()
	var t: int = int(tb.turns)
	q.sort_custom(func(a, b): return hash([int(st.seed), t, TG.rot(st, a)]) < hash([int(st.seed), t, TG.rot(st, b)]))
	return q

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	for i in mv:
		var tb: Dictionary = st.tabs[int(st.players[i].t)]
		if bool(tb.over) or int(tb.cur) != int(i): continue
		var pr: PackedStringArray = str(mv[i]).split(":")
		match str(tb.phase):
			"add": _do_add(st, tb, int(i), pr, L)
			"state": _do_state(st, tb, int(i), int(pr[1]), L)
			"doubt": _do_doubt(st, tb, int(i), pr[0], L)
			"chdec":
				if pr[0] == "cy":
					tb.phase = "chal"
					tb.chs = (tb.banks as Dictionary).keys()
					(tb.chs as Array).sort()
					tb.cg = []
					_log(st, tb, L, "%s declares a challenge." % _nm(st, int(i)))
				else:
					_log(st, tb, L, "%s declines to challenge." % _nm(st, int(i)))
					_reset(st, tb, L)
			"chal":
				(tb.cg as Array).append([int(pr[1]), int(pr[2])])
				if (tb.cg as Array).size() >= (tb.chs as Array).size(): _chal_end(st, tb, int(i), L)
	_norm_ok(st)
	return L

static func _do_add(st: Dictionary, tb: Dictionary, p: int, pr: PackedStringArray, L: Array) -> void:
	var rb: int = int(pr[1])
	var rw: int = int(pr[2])
	var ab: int = int(pr[3])
	var aw: int = int(pr[4])
	var q: int = int(pr[5])
	var id: int = int(tb.bot[p])
	var bk: Dictionary = tb.banks[id]
	bk.b = int(bk.b) + rb
	bk.w = int(bk.w) + rw
	tb.addc[id] = int(tb.addc[id]) + 1
	tb.last[id][p] = int(tb.addc[id])
	for j in tb.seats:
		var bl: Dictionary = st.bel[j][id]
		if j == p:
			bl.b = _shift(bl.b, rb)
			bl.w = _shift(bl.w, rw)
		else:
			bl.b = _mixs(bl.b, ab)
			bl.w = _mixs(bl.w, aw)
	_log(st, tb, L, "%s adds coins to bank %d, says %s, and passes it to %s." % [_nm(st, p), id, _say(ab, aw), _nm(st, q)])
	tb.bot[p] = int(tb.top[p])
	tb.top[p] = -1
	tb.top[q] = id
	tb.last[id][q] = int(tb.addc[id])
	tb.pend = {"p": p, "r": q, "bank": id, "col": _col(tb), "N": -1}
	tb.phase = "state"
	tb.cur = q

static func _do_state(st: Dictionary, tb: Dictionary, r: int, k: int, L: Array) -> void:
	var pd: Dictionary = tb.pend
	pd.N = k
	_log(st, tb, L, "%s states %d %s in bank %d." % [_nm(st, r), k, COLN[int(pd.col)], int(pd.bank)])
	var key: String = "b" if int(pd.col) == 0 else "w"
	for j in tb.seats:
		if j == r: continue
		var d: Array = st.bel[j][int(pd.bank)][key]
		for x in 6: if x != k: d[x] = 0.5 * float(d[x])
		st.bel[j][int(pd.bank)][key] = _norm(d)
	tb.q = _order(st, tb)
	tb.phase = "doubt"
	tb.cur = int(tb.q[0])

static func _do_doubt(st: Dictionary, tb: Dictionary, i: int, c: String, L: Array) -> void:
	var pd: Dictionary = tb.pend
	var r: int = int(pd.r)
	if c == "r":
		(tb.reqs as Array).append(i)
		_log(st, tb, L, "%s requests a reset." % _nm(st, i))
		var m: int = (tb.seats as Array).size()
		if (tb.reqs as Array).size() >= 3 or (m < 3 and (tb.reqs as Array).size() >= m):
			var rest: Array = (tb.seats as Array).filter(func(s): return not (tb.reqs as Array).has(s))
			if rest.size() == 1 and m == 4:
				tb.phase = "chdec"
				tb.cur = int(rest[0])
				tb.who = int(rest[0])
				_log(st, tb, L, "The reset is confirmed. %s did not request it and may challenge." % _nm(st, int(rest[0])))
			else:
				_log(st, tb, L, "The reset is confirmed.")
				_reset(st, tb, L)
		return
	if c == "n":
		(tb.q as Array).pop_front()
		if (tb.q as Array).is_empty():
			tb.turns = int(tb.turns) + 1
			_log(st, tb, L, "Nobody doubts. %s continues." % _nm(st, r))
			if not _cap(st, tb, L):
				tb.phase = "add"
				tb.cur = r
		else: tb.cur = int(tb.q[0])
		return
	# a doubt: the bank is opened
	var id: int = int(pd.bank)
	var bk: Dictionary = tb.banks[id]
	var real: int = int(bk.b) if int(pd.col) == 0 else int(bk.w)
	var ok: bool = real != int(pd.N)
	_log(st, tb, L, "%s doubts. Bank %d is opened: %s." % [_nm(st, i), id, _say(int(bk.b), int(bk.w))])
	if ok:
		st.players[i].pts = int(st.players[i].pts) + 1
		st.players[r].pts = int(st.players[r].pts) - 1
		_log(st, tb, L, "The count was wrong. %s gains 1 point and %s loses 1." % [_nm(st, i), _nm(st, r)])
	else:
		st.players[i].pts = int(st.players[i].pts) - 1
		_log(st, tb, L, "The count was right. %s loses 1 point." % _nm(st, i))
	tb.banks.erase(id)
	for s in tb.seats: (st.bel[s] as Dictionary).erase(id)
	tb.turns = int(tb.turns) + 1
	tb.reqs = []
	tb.top[r] = _newbank(st, tb)
	tb.q = []
	if _check(st, tb, L): return
	tb.phase = "add"
	tb.cur = r

static func _cap(st: Dictionary, tb: Dictionary, L: Array) -> bool:
	if int(tb.turns) >= 60:
		_log(st, tb, L, "Sixty statements have been made. The table ends here.")
		_finish(st, tb, L)
		return true
	return false
static func _check(st: Dictionary, tb: Dictionary, L: Array) -> bool:
	for s in tb.seats:
		if int(st.players[s].pts) >= 5:
			_log(st, tb, L, "%s reaches 5 points. The ranking check is made." % _nm(st, s))
			_finish(st, tb, L)
			return true
	return _cap(st, tb, L)

static func _chal_end(st: Dictionary, tb: Dictionary, c: int, L: Array) -> void:
	var good := true
	for k in (tb.chs as Array).size():
		var bk: Dictionary = tb.banks[int(tb.chs[k])]
		if int(bk.b) != int(tb.cg[k][0]) or int(bk.w) != int(tb.cg[k][1]): good = false
	if good:
		st.players[c].pts = int(st.players[c].pts) + 3
		_log(st, tb, L, "%s names every bank correctly and gains 3 points." % _nm(st, c))
	else:
		st.players[c].pts = int(st.players[c].pts) - 2
		_log(st, tb, L, "%s is wrong on at least one bank and loses 2 points." % _nm(st, c))
	if _check(st, tb, L): return
	_reset(st, tb, L)

static func _reset(st: Dictionary, tb: Dictionary, L: Array) -> void:
	_deal(st, tb, int(tb.pend.r))
	_log(st, tb, L, "All banks are removed and redistributed. %s starts." % _nm(st, int(tb.pend.r)))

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
		_log(st, tb, L, "%s is ranked last and is eliminated." % _nm(st, low))
	var top: int = int(st.players[o[0]].pts)
	var firsts: Array = o.filter(func(s): return int(st.players[s].pts) == top and not bool(st.players[s].out))
	if not firsts.is_empty():
		var each: int = 3 / firsts.size()
		for s in firsts: st.players[s].pieces = int(st.players[s].pieces) + each
		if each > 0: _log(st, tb, L, "First place earns %d Pieces." % each)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	sc.resize(int(st.n))
	sc.fill(-1000.0)
	for tb in st.tabs:
		var o: Array = tb.res if bool(tb.over) else _ranked(st, tb)
		for k in o.size(): sc[int(o[k])] = float(o.size() - k) * 100.0 + float(st.players[int(o[k])].pts)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.t) < 0: return "%s  sits out  %d Pieces" % [p.name, int(p.pieces)]
	return "%s  table %d  %d points  %d Pieces" % [p.name, int(p.t) + 1, int(p.pts), int(p.pieces)]
static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 120.0
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Genius bots: a belief over each bank's black and white counts, from public announcements and statements ----
static func _arg(a: Array, i: int, salt) -> int:
	var best := 0
	var bv := -1.0
	for k in a.size():
		var v: float = float(a[k]) + 0.0001 * float(posmod(hash([i, k, salt]), 10))
		if v > bv:
			bv = v
			best = k
	return best
static func _style(st: Dictionary, i: int) -> int:
	return posmod(hash([int(st.seed), TG.rot(st, i), 352]), 3)
static func _stale(tb: Dictionary, id: int, q: int) -> int:
	return int(tb.addc[id]) - int((tb.last[id] as Dictionary).get(q, -99))

static func bot(st: Dictionary, i: int) -> String:
	var tb: Dictionary = st.tabs[int(st.players[i].t)]
	var pd: Dictionary = tb.pend
	match str(tb.phase):
		"add": return _bot_add(st, tb, i)
		"state":
			var key: String = "b" if int(pd.col) == 0 else "w"
			return "s:%d" % _arg(st.bel[i][int(pd.bank)][key], i, int(tb.turns))
		"doubt":
			if i != int(pd.r):
				var key2: String = "b" if int(pd.col) == 0 else "w"
				var d: Array = st.bel[i][int(pd.bank)][key2]
				var pw: float = 1.0 - float(d[int(pd.N)])
				var lead: int = int(st.players[i].pts)
				if pw > (0.45 if lead >= 4 else 0.58): return "d"
			if not (tb.reqs as Array).has(i):
				var key3: String = "b" if int(pd.col) == 0 else "w"
				var mx := 0.0
				for x in st.bel[i][int(pd.bank)][key3]: mx = maxf(mx, float(x))
				var avg := 0.0
				for s in tb.seats: avg += float(st.players[s].pts)
				avg /= float((tb.seats as Array).size())
				if mx < 0.35 and float(st.players[i].pts) <= avg: return "r"
			return "n"
		"chdec":
			return "cy" if _joint(st, tb, i) >= 0.45 else "cn"
		"chal":
			var k: int = (tb.cg as Array).size()
			var bl: Dictionary = st.bel[i][int(tb.chs[k])]
			return "g:%d:%d" % [_arg(bl.b, i, k), _arg(bl.w, i, k + 7)]
	return ""

static func _joint(st: Dictionary, tb: Dictionary, i: int) -> float:
	var pr := 1.0
	for id in tb.banks.keys():
		var bl: Dictionary = st.bel[i][id]
		pr *= float(bl.b[_arg(bl.b, i, 1)]) * float(bl.w[_arg(bl.w, i, 2)])
	return pr

static func _bot_add(st: Dictionary, tb: Dictionary, i: int) -> String:
	var id: int = int(tb.bot[i])
	var bk: Dictionary = tb.banks[id]
	var room: int = CAP - int(bk.b) - int(bk.w)
	var best := -1
	var bv := -1.0e9
	for q in tb.seats:
		if q == i: continue
		var v: float = float(_stale(tb, id, q)) + 0.01 * float(posmod(hash([int(st.seed), i, int(tb.turns), q]), 50))
		if v > bv:
			bv = v
			best = q
	if room <= 0: return "a:0:0:0:0:%d" % best
	var h: int = posmod(hash([int(st.seed), i, int(tb.turns), 353]), 6)
	var k: int = mini(room, 1 + (1 if h < 2 else 0))
	var col: int = _col(tb)
	var rb := 0
	var rw := 0
	var ab := 0
	var aw := 0
	if _style(st, i) != 0:
		# add to the colour the receiver will state, and say it was the other colour
		if col == 0:
			rb = k
			aw = k
		else:
			rw = k
			ab = k
	else:
		if h % 2 == 0: rb = k
		else: rw = k
		ab = rb
		aw = rw
	return "a:%d:%d:%d:%d:%d" % [rb, rw, ab, aw, best]

static func _mode(d: Array) -> int:
	var bk := 0
	for k in 6:
		if float(d[k]) > float(d[bk]): bk = k
	return bk

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var ti: int = int(st.players[me].t) if me >= 0 and me < int(st.n) and int(st.players[me].t) >= 0 else 0
	var tb: Dictionary = st.tabs[ti]
	var m: int = (tb.seats as Array).size()
	info.append("Piggy Bank  table %d  statement %d of 60  %s" % [ti + 1, mini(int(tb.turns) + 1, 60), "finished" if bool(tb.over) else "%s to act" % _nm(st, int(tb.cur))])
	for k in m:
		var s: int = int(tb.seats[k])
		var ang: float = TAU * float(k) / float(m)
		var txt: String = "%s\n%d points" % [_nm(st, s), int(st.players[s].pts)]
		if int(tb.bot[s]) >= 0 and (tb.banks as Dictionary).has(int(tb.bot[s])): txt += "\nbank %d low" % int(tb.bot[s])
		if int(tb.top[s]) >= 0: txt += "\nbank %d high" % int(tb.top[s])
		var col := "4a4a52"
		if s == int(tb.cur) and not bool(tb.over): col = "6a5a44"
		cells.append({"x": 1.6 * sin(ang), "z": -0.4 - 1.3 * cos(ang), "w": 1.3, "d": 1.0, "h": 0.12, "col": col, "txt": txt, "act": ""})
	for e in (tb.log as Array).slice(maxi(0, (tb.log as Array).size() - 6)): info.append(str(e))
	if me >= 0 and me < int(st.n) and (tb.seats as Array).has(me) and not bool(tb.over):
		var ids: Array = (tb.banks as Dictionary).keys()
		ids.sort()
		var parts: PackedStringArray = []
		for id in ids:
			var bl: Dictionary = st.bel[me].get(id, {})
			if bl.is_empty(): continue
			parts.append("bank %d: about %d black, %d white" % [int(id), _mode(bl.b), _mode(bl.w)])
		if parts.size() > 0: info.append("Your estimate (from what you added and heard): " + "; ".join(parts))
	if str(tb.phase) == "state" and not bool(tb.over): info.append("Colour to state: %s" % COLN[_col(tb)])
	if str(tb.phase) == "chal": info.append("Challenge: name bank %d" % int(tb.chs[(tb.cg as Array).size()]))
	if me >= 0 and me < int(st.n) and not st.over and not bool(tb.over):
		if (tb.reqs as Array).size() > 0: info.append("Reset requests: %d of 3" % (tb.reqs as Array).size())
		if (turn(st) as Array).has(me):
			var firsts: Array = []
			for mv in moves(st, me):
				if not firsts.has(str(mv.parts[0])): firsts.append(str(mv.parts[0]))
			for a in mini(firsts.size(), 12):
				cells.append({"x": -3.2 + 0.95 * (a % 7), "z": 2.4 + 0.75 * (a / 7), "w": 0.9, "d": 0.65, "h": 0.1, "col": "6a5a44", "txt": str(firsts[a]), "act": str(firsts[a])})
	return {"cells": cells, "info": info}
