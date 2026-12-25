extends RefCounted
## S3 prison day 2: Russian Roulette. Sixteen credits buy checks, turns and tampering on a six chamber gun.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Russian Roulette"
const INTRO := ["Russian Roulette.", "Spend credits to check, turn or tamper with the gun. When three players have no credits left, the trigger is pulled."]
const RULES := [
	"The gun has one chamber for each player, shown as letters in seat order, and two bullets are loaded in six (fewer or more with other table sizes, about one third of the chambers). Every player starts with 16 credits. Remaining credits are hidden from everyone else.",
	"Turns go clockwise from the first player, and the first player moves one seat clockwise each round. On a turn a player with credits must take one action. A player with no credits passes automatically, and that is announced as a hidden action.",
	"Open check, 1 credit: name two neighbouring chambers. Whether each holds a bullet is told to everyone. Hidden check, 2 credits: the same, but only you see the answer.",
	"Turn one, 3 credits: the gun turns one chamber clockwise, so every bullet moves one seat on. Turn two, 4 credits: two chambers clockwise. Turns are seen by everyone.",
	"Tamper, 6 credits: secretly swap two neighbouring chambers. If exactly one holds a bullet, the bullet moves; otherwise nothing changes. The 6 credits may be paid in instalments of up to 3 a turn, and the swap happens on the turn the sixth credit is paid. Credits paid beyond 6 are lost. The instalments of a tamper look like any other hidden action.",
	"When half the players (three of six) have used all their credits, the trigger is pulled at once, even in the middle of a round. Each player whose chamber is loaded is eliminated. Every survivor earns 1 Piece.",
	"Stand-ins: the aired rules do not say how many players a table needs, so the bullet count and the credit trigger scale with the table. If a player starts a tamper and cannot pay all 6 before the trigger, the credits already paid are lost and the swap never happens (not aired). A player with credits cannot pass, the pair for a tamper is chosen when the first instalment is paid, and survivors tie, with seat order from the match seed used only to list them. Players start with 3 Pieces, which have no use here."]
const LET := ["A", "B", "C", "D", "E", "F", "G", "H"]

static func _nb(n: int) -> int: return maxi(1, int(round(float(n) / 3.0)))
static func _need(n: int) -> int: return maxi(1, int(ceil(float(n) / 2.0)))

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 34]), maxi(1, n)), "seed": seed_v, "round": 1,
		"first": posmod(hash([seed_v, 341]), maxi(1, n)), "cur": 0, "left": [], "pos": [], "cfg": [], "bel": [], "log": [], "pub": [], "dead": [], "sinceq": 0}
	for i in n: st.players.append({"name": names[i], "pieces": 3, "cr": 16, "tp": 0, "ta": -1, "know": [], "out": false})
	# the gun: bullets in the chambers with the smallest seeded hashes
	var idx: Array = range(n)
	idx.sort_custom(func(a, b): return hash([seed_v, 3411, a]) < hash([seed_v, 3411, b]))
	for i in n: st.pos.append(0)
	for k in _nb(n): st.pos[idx[k]] = 1
	for m in (1 << n):
		if _bits(m) == _nb(n): st.cfg.append(m)
	for i in n:
		var w: Array = []
		for c in st.cfg: w.append(1.0)
		st.bel.append(w)
	st.cur = int(st.first)
	st.left = range(n)
	return st

static func _bits(m: int) -> int:
	var c := 0
	while m > 0:
		c += m & 1
		m >>= 1
	return c
static func _rotm(m: int, n: int, r: int) -> int:
	var o := 0
	for k in n:
		if (m >> k) & 1: o |= 1 << ((k + r) % n)
	return o
static func _swapm(m: int, n: int, a: int) -> int:
	var b: int = (a + 1) % n
	var x: int = (m >> a) & 1
	var y: int = (m >> b) & 1
	if x == y: return m
	return m ^ (1 << a) ^ (1 << b)
static func _mask(st: Dictionary) -> int:
	var m := 0
	for k in int(st.n):
		if int(st.pos[k]) == 1: m |= 1 << k
	return m
static func _pairc(m: int, n: int, a: int) -> int:
	return ((m >> a) & 1) + ((m >> ((a + 1) % n)) & 1)

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return [int(st.cur)]

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if st.over or int(st.cur) != i: return M
	var p: Dictionary = st.players[i]
	var n: int = int(st.n)
	var cr: int = int(p.cr)
	if cr <= 0: return M
	if int(p.ta) >= 0:
		for a in range(1, mini(3, cr) + 1): M.append({"id": "tp:%d" % a, "parts": ["Finish tamper %s%s" % [LET[int(p.ta)], LET[(int(p.ta) + 1) % n]], "Pay %d" % a]})
	for a in n:
		var lb: String = "%s and %s" % [LET[a], LET[(a + 1) % n]]
		M.append({"id": "oi:%d" % a, "parts": ["Open check 1", lb]})
		if cr >= 2: M.append({"id": "hi:%d" % a, "parts": ["Hidden check 2", lb]})
		if int(p.ta) < 0:
			for q in range(1, mini(3, cr) + 1): M.append({"id": "tm:%d:%d" % [a, q], "parts": ["Tamper 6", lb, "Pay %d" % q]})
	if cr >= 3: M.append({"id": "r1", "parts": ["Turn one 3"]})
	if cr >= 4: M.append({"id": "r2", "parts": ["Turn two 4"]})
	return M

static func _blend(st: Dictionary, except: int) -> void:
	for j in int(st.n):
		if j == except: continue
		var b: Array = st.bel[j]
		var s := 0.0
		for w in b: s += float(w)
		var mean: float = s / float(b.size())
		for k in b.size(): b[k] = 0.96 * float(b[k]) + 0.04 * mean

static func _advance(st: Dictionary, L: Array) -> void:
	var n: int = int(st.n)
	var guard := 0
	while not st.over and guard < 4 * n + 4:
		guard += 1
		var ck := 0
		for p in st.players:
			if int(p.cr) <= 0: ck += 1
		if ck >= _need(n):
			_fire(st, L)
			return
		var c: int = (int(st.cur) + 1) % n
		st.cur = c
		st.sinceq = int(st.sinceq) + 1
		if int(st.sinceq) >= n:
			st.sinceq = 0
			st.round = int(st.round) + 1
			st.first = (int(st.first) + 1) % n
			st.cur = int(st.first)
			c = int(st.cur)
			L.append("Round %d. %s moves first." % [int(st.round), st.players[c].name])
		if int(st.players[c].cr) > 0: return
		L.append("%s has no credits and takes a hidden action." % st.players[c].name)
		_blend(st, -1)

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var n: int = int(st.n)
	var i: int = int(st.cur)
	var p: Dictionary = st.players[i]
	var id: String = str(mv[i])
	var pr: PackedStringArray = id.split(":")
	var m: int = _mask(st)
	match pr[0]:
		"oi", "hi":
			var a: int = int(pr[1])
			var c: int = _pairc(m, n, a)
			var lb: String = "%s and %s" % [LET[a], LET[(a + 1) % n]]
			var pub: bool = pr[0] == "oi"
			p.cr = int(p.cr) - (1 if pub else 2)
			if pub:
				L.append("%s opens a check on %s: %s." % [p.name, lb, _says(st, a)])
				(st.pub as Array).append("%s checked %s: %s" % [p.name, lb, _says(st, a)])
			else:
				L.append("%s takes a hidden action." % p.name)
				(p.know as Array).append("You checked %s: %s" % [lb, _says(st, a)])
			for j in n:
				if not (pub or j == i): continue
				_filter(st, j, a, c)
			if not pub: _blend(st, i)
		"r1", "r2":
			var r: int = 1 if pr[0] == "r1" else 2
			p.cr = int(p.cr) - (3 if r == 1 else 4)
			var np: Array = []
			np.resize(n)
			for k in n: np[(k + r) % n] = st.pos[k]
			st.pos = np
			for j in n:
				var b: Array = st.bel[j]
				var nb: Array = []
				nb.resize(b.size())
				var cf: Array = st.cfg
				for k in b.size(): nb[cf.find(_rotm(int(cf[k]), n, r))] = b[k]
				st.bel[j] = nb
			L.append("%s turns the gun %d clockwise." % [p.name, r])
			(st.pub as Array).append("%s turned the gun %d" % [p.name, r])
		"tm", "tp":
			var amt: int
			if pr[0] == "tm":
				p.ta = int(pr[1])
				p.tp = 0
				amt = int(pr[2])
			else: amt = int(pr[1])
			p.cr = int(p.cr) - amt
			p.tp = int(p.tp) + amt
			L.append("%s takes a hidden action." % p.name)
			if int(p.tp) >= 6:
				var a2: int = int(p.ta)
				var b2: int = (a2 + 1) % n
				var t: int = st.pos[a2]
				st.pos[a2] = st.pos[b2]
				st.pos[b2] = t
				var b: Array = st.bel[i]
				var nb: Array = []
				nb.resize(b.size())
				var cf: Array = st.cfg
				for k in b.size(): nb[cf.find(_swapm(int(cf[k]), n, a2))] = b[k]
				st.bel[i] = nb
				(p.know as Array).append("Your tamper on %s%s took effect." % [LET[a2], LET[b2]])
				p.ta = -1
				p.tp = 0
			_blend(st, i)
	_advance(st, L)
	return L

static func _says(st: Dictionary, a: int) -> String:
	var n: int = int(st.n)
	var x: int = int(st.pos[a])
	var y: int = int(st.pos[(a + 1) % n])
	return "%s %s, %s %s" % [LET[a], "loaded" if x == 1 else "empty", LET[(a + 1) % n], "loaded" if y == 1 else "empty"]

static func _filter(st: Dictionary, j: int, a: int, c: int) -> void:
	var n: int = int(st.n)
	var b: Array = st.bel[j]
	var cf: Array = st.cfg
	var real: int = _mask(st)
	var x: int = (real >> a) & 1
	var y: int = (real >> ((a + 1) % n)) & 1
	for k in b.size():
		var mk: int = int(cf[k])
		if ((mk >> a) & 1) != x or ((mk >> ((a + 1) % n)) & 1) != y: b[k] = 0.0

static func _fire(st: Dictionary, L: Array) -> void:
	st.over = true
	var n: int = int(st.n)
	L.append("Three players are out of credits. The trigger is pulled." if n == 6 else "Enough players are out of credits. The trigger is pulled.")
	for k in n:
		var p: Dictionary = st.players[k]
		if int(st.pos[k]) == 1:
			p.out = true
			(st.dead as Array).append(k)
			L.append("Chamber %s was loaded. %s is eliminated." % [LET[k], p.name])
		else:
			p.pieces = int(p.pieces) + 1
			L.append("Chamber %s was empty. %s survives and earns 1 Piece." % [LET[k], p.name])

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n): sc.append(0.0 if bool(st.players[i].out) else 1.0)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	return "%s  chamber %s  %d Pieces" % [p.name, LET[i], int(p.pieces)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 120.0
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Genius bots: they keep a weighted list of possible gun layouts from what was shown ----
static func _danger(st: Dictionary, b: Array, i: int, tr: Array) -> float:
	var s := 0.0
	var d := 0.0
	var cf: Array = st.cfg
	for k in b.size():
		var w: float = float(b[k])
		if w <= 0.0: continue
		var m: int = int(cf[k])
		for t in tr: m = _t(m, int(st.n), t)
		s += w
		if (m >> i) & 1: d += w
	return d / maxf(s, 0.0001)
static func _t(m: int, n: int, t: int) -> int:
	if t >= 100: return _swapm(m, n, t - 100)
	return _rotm(m, n, t)
static func _ent(st: Dictionary, b: Array, a: int) -> float:
	var n: int = int(st.n)
	var pc: Array = [0.0, 0.0, 0.0]
	var s := 0.0
	for k in b.size():
		var w: float = float(b[k])
		pc[_pairc(int(st.cfg[k]), n, a)] += w
		s += w
	var h := 0.0
	for q in pc:
		if q > 0.0:
			var pq: float = float(q) / maxf(s, 0.0001)
			h -= pq * log(pq) / log(2.0)
	return h

static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var n: int = int(st.n)
	var cr: int = int(p.cr)
	var b: Array = st.bel[i]
	var d0: float = _danger(st, b, i, [])
	var best := ""
	var bv := -1.0e9
	var pend: bool = int(p.ta) >= 0
	var cands: Array = []
	var pa: Array = [i, (i + n - 1) % n]
	for a in pa:
		var h: float = _ent(st, b, a)
		cands.append(["oi:%d" % a, 0.06 * h - 0.01])
		if cr >= 2: cands.append(["hi:%d" % a, 0.10 * h - 0.02])
	for r in [1, 2]:
		if cr >= 2 + r:
			var gain: float = d0 - _danger(st, b, i, [r])
			cands.append(["r%d" % r, (gain - 0.01 * (2 + r)) if gain > 0.1 else -1.0])
	if pend:
		var a2: int = int(p.ta)
		var need: int = 6 - int(p.tp)
		var gain2: float = d0 - _danger(st, b, i, [100 + a2])
		if cr >= need or gain2 > 0.1: cands.append(["tp:%d" % mini(mini(3, cr), need), 0.9 * gain2 + 0.05])
		else: cands.append(["tp:%d" % mini(3, cr), -0.5])
	elif cr >= 6:
		for a in pa:
			var g3: float = d0 - _danger(st, b, i, [100 + a])
			cands.append(["tm:%d:3" % a, 0.9 * g3 - 0.06 if g3 > 0.15 else -1.0])
	for c in cands:
		var v: float = float(c[1]) + 0.0001 * float(posmod(hash([int(st.seed), i, int(st.round), c[0]]), 100))
		if v > bv:
			bv = v
			best = str(c[0])
	if best == "" or not _legal(st, i, best): return "oi:%d" % i
	return best
static func _legal(st: Dictionary, i: int, id: String) -> bool:
	for m in moves(st, i):
		if m.id == id: return true
	return false

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var n: int = int(st.n)
	info.append("Russian Roulette  round %d  %s" % [int(st.round), "finished" if st.over else "%s to move" % st.players[int(st.cur)].name])
	for k in n:
		var ang: float = TAU * float(k) / float(n)
		var txt: String = "%s\n%s" % [LET[k], st.players[k].name]
		var col := "4a4a52"
		if st.over:
			txt += "\n%s" % ("loaded" if int(st.pos[k]) == 1 else "empty")
			col = "8a4a44" if int(st.pos[k]) == 1 else "4a7a54"
		cells.append({"x": 1.8 * sin(ang), "z": -0.4 - 1.5 * cos(ang), "w": 1.1, "d": 0.9, "h": 0.12, "col": col, "txt": txt, "act": ""})
	for e in (st.pub as Array).slice(maxi(0, (st.pub as Array).size() - 6)): info.append(str(e))
	if me >= 0 and me < n and not st.over:
		var mp: Dictionary = st.players[me]
		info.append("Your chamber %s  credits %d" % [LET[me], int(mp.cr)])
		for e in (mp.know as Array).slice(maxi(0, (mp.know as Array).size() - 4)): info.append(str(e))
		if int(mp.ta) >= 0: info.append("Tamper on %s%s  paid %d of 6" % [LET[int(mp.ta)], LET[(int(mp.ta) + 1) % n], int(mp.tp)])
		if (turn(st) as Array).has(me):
			var firsts: Array = []
			for m in moves(st, me):
				if not firsts.has(str(m.parts[0])): firsts.append(str(m.parts[0]))
			for a in firsts.size():
				cells.append({"x": -3.2 + 1.0 * a, "z": 2.4, "w": 0.95, "d": 0.7, "h": 0.1, "col": "6a5a44", "txt": str(firsts[a]), "act": str(firsts[a])})
	return {"cells": cells, "info": info}
