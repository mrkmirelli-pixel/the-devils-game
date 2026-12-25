## Three Dice Call: four rounds. Each player has nine open white dice and two hidden
## dice, one red and one blue. After the roll, everyone seals a prediction of their
## round total: Zero (0), Minimum (1-6), More (7-10) or Maximum (11 or more). Each
## round has three turns. On a turn, in order, each player sets three remaining dice;
## hidden dice go down as a coloured marker and are turned over once everyone has set.
## Hands rank Triple, then Straight (1 and 6 do not meet), then Double, then Single.
## 1st scores 6, 2nd 3, 3rd 1, 4th and below 0. A higher top die breaks a tie of the
## same type; if still tied, the highest die left in that player's unused pool; a
## true match splits the combined points of the places they occupy. The winner of a
## turn starts the next. After the third turn a correct non-zero prediction doubles
## the round total, and a correct Zero scores 40. Two unused dice are discarded.
## Sources: Dexerto match recap, Yoshiki O's Day 4 analysis, Scripted Murder rules
## (prediction is made after the roll). For more than four players the same place
## points are used and anyone below 4th scores 0.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Three Dice Call"
const ROUNDS := 4
const PLACE := [6.0, 3.0, 1.0, 0.0]
const INTRO := ["Three Dice Call.", "Build three-dice hands and predict your round total."]
const RULES := ["Four rounds. You have nine white dice, which everyone can see, and one hidden red die and one hidden blue die.",
	"After the roll, seal a prediction of your round total: Zero (exactly 0), Minimum (1 to 6), More (7 to 10) or Maximum (11 or more).",
	"Each round has three turns. On a turn, in a turning order, each player sets any three dice that they still have. A hidden die is set as a coloured marker and is turned over only when everyone has set.",
	"Hands rank Triple, then Straight (three in a row; 1 and 6 do not meet), then Double, then Single.",
	"1st scores 6, 2nd 3, 3rd 1, 4th and below 0. If two hands have the same type, the one with the higher top die wins. If those also match, the higher die still in that player's unused pool wins. A true match splits the points of the places they occupy.",
	"The winner of a turn starts the next one. After the third turn a correct prediction other than Zero doubles that round's points, and a correct Zero is worth 40. The two unused dice are discarded."]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "pts": 0.0, "rpts": 0.0, "pred": "", "w": [], "r": 0, "b": 0, "uw": [], "ur": false, "ub": false})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, names.size())), "seed": seed_v, "round": 1, "turn": 1, "phase": "pred", "order": [], "oi": 0, "subs": {}, "turns": 0}
	_deal(st)
	return st

static func _roll(st: Dictionary, i: int, salt: int) -> int:
	return 1 + posmod(hash([int(st.seed), int(st.round), i, salt, 29]), 6)
static func _deal(st: Dictionary) -> void:
	st.turn = 1
	st.phase = "pred"
	st.subs = {}
	st.oi = 0
	for i in st.n:
		var p: Dictionary = st.players[i]
		var w: Array = []
		for k in 9: w.append(_roll(st, i, k + 1))
		p.w = w
		p.r = _roll(st, i, 21)
		p.b = _roll(st, i, 22)
		p.uw = [false, false, false, false, false, false, false, false, false]
		p.ur = false
		p.ub = false
		p.pred = ""
		p.rpts = 0.0
	var order: Array = range(int(st.n))
	order.sort_custom(func(a, b):
		var ha: int = hash([int(st.seed), int(st.round), TG.rot(st, a), 11])
		var hb: int = hash([int(st.seed), int(st.round), TG.rot(st, b), 11])
		if ha != hb: return ha < hb
		return TG.rot(st, a) < TG.rot(st, b))
	st.order = order

static func _remain(p: Dictionary) -> Array:
	var R: Array = []
	for k in 9:
		if not bool(p.uw[k]): R.append({"id": "w%d" % k, "v": int(p.w[k]), "k": "w"})
	if not p.ur: R.append({"id": "r", "v": int(p.r), "k": "r"})
	if not p.ub: R.append({"id": "b", "v": int(p.b), "k": "b"})
	return R
static func _lab(d: Dictionary, show: bool) -> String:
	if d.k == "r": return "Red %d" % int(d.v) if show else "Red"
	if d.k == "b": return "Blue %d" % int(d.v) if show else "Blue"
	return "W%d: %d" % [int(str(d.id).substr(1)) + 1, int(d.v)]
static func _parse(p: Dictionary, id: String) -> Array:
	var out: Array = []
	var have := {}
	for t in id.split(","):
		for d in _remain(p):
			if d.id == t and not have.has(t): out.append(d); have[t] = true
	return out
static func _type(vals: Array) -> int:
	var s: Array = vals.duplicate(); s.sort()
	if int(s[0]) == int(s[1]) and int(s[1]) == int(s[2]): return 3
	if int(s[0]) + 1 == int(s[1]) and int(s[1]) + 1 == int(s[2]): return 2
	if int(s[0]) == int(s[1]) or int(s[1]) == int(s[2]) or int(s[0]) == int(s[2]): return 1
	return 0
static func _tmax(vals: Array) -> int:
	return maxi(int(vals[0]), maxi(int(vals[1]), int(vals[2])))
static func _unused_max(p: Dictionary, take: Array) -> int:
	var ids := {}
	for d in take: ids[d.id] = true
	var mx := 0
	for d in _remain(p):
		if not ids.has(d.id): mx = maxi(mx, int(d.v))
	return mx
static func _key(p: Dictionary, take: Array) -> Array:
	var vals: Array = take.map(func(d): return int(d.v))
	return [_type(vals), _tmax(vals), _unused_max(p, take)]
static func _better(a: Array, b: Array) -> bool:
	for k in 3:
		if int(a[k]) != int(b[k]): return int(a[k]) > int(b[k])
	return false
static func _tname(t: int) -> String: return ["Single", "Double", "Straight", "Triple"][t]

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	if st.phase == "pred": return range(int(st.n))
	return [int(st.order[int(st.oi)])]

static func moves(st: Dictionary, i: int) -> Array:
	if st.over: return []
	if st.phase == "pred":
		return [{"id": "zero", "parts": ["Zero"]}, {"id": "min", "parts": ["Minimum"]}, {"id": "more", "parts": ["More"]}, {"id": "max", "parts": ["Maximum"]}]
	var p: Dictionary = st.players[i]
	var R: Array = _remain(p)
	var M: Array = []
	for a in R.size():
		for b in range(a + 1, R.size()):
			for c in range(b + 1, R.size()):
				var take: Array = [R[a], R[b], R[c]]
				var id := ",".join(take.map(func(d): return d.id))
				var parts: Array = take.map(func(d): return _lab(d, true))
				M.append({"id": id, "parts": parts})
	return M

static func _spend(p: Dictionary, take: Array) -> void:
	for d in take:
		if d.k == "r": p.ur = true
		elif d.k == "b": p.ub = true
		else: p.uw[int(str(d.id).substr(1))] = true

static func _award(st: Dictionary) -> Dictionary:
	# returns {i: points} for this turn, and the first-place seats
	var keys := {}
	for i in st.subs:
		var take: Array = st.subs[i].take
		keys[i] = _key(st.players[i], take)
	var seats: Array = st.subs.keys()
	seats.sort_custom(func(a, b):
		if _better(keys[a], keys[b]): return true
		if _better(keys[b], keys[a]): return false
		return TG.rot(st, a) < TG.rot(st, b))
	# group true ties (keys equal), ignoring rot, and split those places
	var pts := {}
	var k0 := 0
	while k0 < seats.size():
		var k1 := k0 + 1
		while k1 < seats.size() and not _better(keys[seats[k0]], keys[seats[k1]]) and not _better(keys[seats[k1]], keys[seats[k0]]):
			k1 += 1
		var share := 0.0
		for p in range(k0, k1):
			share += (PLACE[p] if p < PLACE.size() else 0.0)
		share /= float(k1 - k0)
		for p in range(k0, k1): pts[seats[p]] = share
		k0 = k1
	var first: Array = []
	var top = keys[seats[0]]
	for i in seats:
		if not _better(top, keys[i]) and not _better(keys[i], top): first.append(i)
	return {"pts": pts, "first": first, "order": seats, "keys": keys}

static func _score_turn(st: Dictionary) -> Array:
	var L: Array = []
	var A: Dictionary = _award(st)
	for i in A.order:
		var take: Array = st.subs[i].take
		var vals: Array = take.map(func(d): return int(d.v))
		var got: float = float(A.pts[i])
		st.players[i].rpts = float(st.players[i].rpts) + got
		var hid := take.any(func(d): return d.k != "w")
		L.append("%s shows %s (%s). %+.1f." % [st.players[i].name, ", ".join(vals.map(func(v): return str(v))), _tname(int(A.keys[i][0])), got])
	return L
static func _pred_ok(tag: String, s: float) -> bool:
	match tag:
		"zero": return absf(s) < 0.001
		"min": return s >= 1.0 - 0.001 and s <= 6.0 + 0.001
		"more": return s >= 7.0 - 0.001 and s <= 10.0 + 0.001
		"max": return s >= 11.0 - 0.001
	return false
static func _score_round(st: Dictionary) -> Array:
	var L: Array = []
	for i in st.n:
		var p: Dictionary = st.players[i]
		var raw: float = float(p.rpts)
		var add: float = raw
		if _pred_ok(str(p.pred), raw):
			if p.pred == "zero": add = 40.0
			else: add = raw * 2.0
			L.append("%s predicted correctly (%s). %.1f becomes %.1f." % [p.name, str(p.pred), raw, add])
		else:
			L.append("%s predicted %s, scored %.1f." % [p.name, str(p.pred), raw])
		p.pts = float(p.pts) + add
	return L
static func _rotate(st: Dictionary, first: Array) -> void:
	first.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var w: int = int(first[0])
	var o: Array = st.order
	var k: int = o.find(w)
	if k < 0: return
	st.order = o.slice(k) + o.slice(0, k)

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "pred":
		for i in mv: st.players[i].pred = str(mv[i])
		st.phase = "play"
		st.oi = 0
		st.subs = {}
		L.append("Round %d. Predictions are sealed." % int(st.round))
		st.turns = int(st.turns) + 1
		return L
	var i: int = int(st.order[int(st.oi)])
	if not mv.has(i): return L
	var p: Dictionary = st.players[i]
	var take: Array = _parse(p, str(mv[i]))
	if take.size() != 3: return L
	_spend(p, take)
	st.subs[i] = {"take": take}
	var pub: Array = take.filter(func(d): return d.k == "w").map(func(d): return str(int(d.v)))
	var hid: Array = take.filter(func(d): return d.k != "w").map(func(d): return "red" if d.k == "r" else "blue")
	if hid.is_empty(): L.append("%s sets %s." % [p.name, ", ".join(pub)])
	else: L.append("%s sets %s and a hidden %s." % [p.name, ", ".join(pub) if not pub.is_empty() else "nothing open", ", ".join(hid)])
	st.oi = int(st.oi) + 1
	if int(st.oi) >= int(st.n):
		L.append_array(_score_turn(st))
		var A: Dictionary = _award(st)
		if int(st.turn) >= 3:
			L.append_array(_score_round(st))
			if int(st.round) >= ROUNDS:
				st.over = true
				L.append("Four rounds are complete.")
			else:
				st.round = int(st.round) + 1
				_deal(st)
		else:
			st.turn = int(st.turn) + 1
			_rotate(st, A.first)
			st.oi = 0
			st.subs = {}
	st.turns = int(st.turns) + 1
	return L

## ---------- Genius bot ----------
static func _combos(p: Dictionary) -> Array:
	var R: Array = _remain(p)
	var C: Array = []
	for a in R.size():
		for b in range(a + 1, R.size()):
			for c in range(b + 1, R.size()):
				C.append([R[a], R[b], R[c]])
	return C
static func _greedy(p: Dictionary) -> Array:
	var best: Array = []
	var bk: Array = [-1, -1, -1]
	for take in _combos(p):
		var k := _key(p, take)
		if _better(k, bk): bk = k; best = take
	return best
static func _band(s: float) -> String:
	if absf(s) < 0.001: return "zero"
	if s <= 6.0: return "min"
	if s <= 10.0: return "more"
	return "max"
static func bot(st: Dictionary, i: int) -> String:
	if st.phase == "pred": return _bot_pred(st, i)
	return _bot_hand(st, i)
static func _bot_pred(st: Dictionary, i: int) -> String:
	# one seeded sample of rival hidden dice, everyone plays a greedy line; pick the band that holds the result
	# if the total sits on a boundary, compare the payout of both neighbouring bands from a second salt
	var raw := _sample_raw(st, i, 0)
	var tag := _band(raw)
	if absf(raw - 0.0) < 0.8 or absf(raw - 6.0) < 0.8 or absf(raw - 10.0) < 0.8 or absf(raw - 11.0) < 0.8:
		var raw2 := _sample_raw(st, i, 1)
		var ev := {}
		for t2 in ["zero", "min", "more", "max"]:
			var add: float = 0.0
			for r in [raw, raw2]:
				if _pred_ok(t2, r): add += 40.0 if t2 == "zero" else r * 2.0
				else: add += r
			ev[t2] = add
		var best := tag
		var bv := -1.0
		var tags: Array = ["zero", "min", "more", "max"]
		var off: int = TG.rot(st, i)
		for k in 4:
			var t3: String = tags[(k + off) % 4]
			if float(ev[t3]) > bv + 1e-6: bv = float(ev[t3]); best = t3
		return best
	return tag
static func _clone_p(p: Dictionary) -> Dictionary:
	return {"w": p.w, "r": p.r, "b": p.b, "uw": (p.uw as Array).duplicate(), "ur": p.ur, "ub": p.ub, "name": p.name}
static func _sample_raw(st: Dictionary, me: int, salt: int) -> float:
	# copy remaining, fill rival hidden from a seeded roll, play out the rest of this round greedily
	var P: Array = []
	for i in st.n:
		var q := _clone_p(st.players[i])
		if i != me:
			q.r = 1 + posmod(hash([int(st.seed), int(st.round), i, salt, 41]), 6)
			q.b = 1 + posmod(hash([int(st.seed), int(st.round), i, salt, 42]), 6)
		P.append(q)
	var order: Array = (st.order as Array).duplicate()
	var turn: int = int(st.turn)
	var raw := 0.0
	# if we are mid-turn, already-submitted hands stand
	var start_oi: int = int(st.oi) if st.phase == "play" else 0
	while turn <= 3:
		var subs := {}
		if turn == int(st.turn) and st.phase == "play":
			for i in st.subs: subs[i] = st.subs[i].take
		for j in range(start_oi if turn == int(st.turn) and st.phase == "play" else 0, order.size()):
			var i: int = int(order[j])
			if subs.has(i): continue
			var take: Array = _greedy(P[i])
			if take.is_empty(): continue
			_spend(P[i], take)
			subs[i] = take
		# award
		var keys := {}
		for i in subs: keys[i] = _key(P[i], subs[i])
		var seats: Array = subs.keys()
		seats.sort_custom(func(a, b):
			if _better(keys[a], keys[b]): return true
			if _better(keys[b], keys[a]): return false
			return TG.rot(st, a) < TG.rot(st, b))
		var k0 := 0
		while k0 < seats.size():
			var k1 := k0 + 1
			while k1 < seats.size() and not _better(keys[seats[k0]], keys[seats[k1]]) and not _better(keys[seats[k1]], keys[seats[k0]]):
				k1 += 1
			var share := 0.0
			for p in range(k0, k1): share += (PLACE[p] if p < PLACE.size() else 0.0)
			share /= float(k1 - k0)
			if int(seats[k0]) == me or seats.has(me) and range(k0, k1).any(func(z): return int(seats[z]) == me):
				# add if me is in this group
				pass
			for p in range(k0, k1):
				if int(seats[p]) == me: raw += share
			k0 = k1
		if turn < 3:
			# rotate to winner
			var first: Array = []
			var top = keys[seats[0]]
			for i in seats:
				if not _better(top, keys[i]) and not _better(keys[i], top): first.append(i)
			first.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
			var w: int = int(first[0])
			var k: int = order.find(w)
			if k >= 0: order = order.slice(k) + order.slice(0, k)
		turn += 1
		start_oi = 0
	return raw
static func _bot_hand(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var C: Array = _combos(p)
	if C.is_empty(): return ""
	var best: Array = C[0]
	var bv := -1e9
	var off: int = TG.rot(st, i)
	# already-set public hands this turn
	var known: Array = []
	for j in st.subs:
		known.append(_key(st.players[j], st.subs[j].take))
	for t in C.size():
		var take: Array = C[(t + off) % C.size()]
		var k := _key(p, take)
		# expected place points vs already-set hands, later seats treated as a greedy public-or-sampled reply
		var beats := 0
		var ties := 0
		for kk in known:
			if _better(k, kk): beats += 1
			elif not _better(kk, k): ties += 1
		var later: int = int(st.n) - int(st.oi) - 1
		# leftover: a cheap count of remaining ranks, so a sure first is not paid for with a triple
		var ids := {}
		for d in take: ids[d.id] = true
		var cnt := [0, 0, 0, 0, 0, 0, 0]
		for d in _remain(p):
			if not ids.has(d.id): cnt[int(d.v)] = int(cnt[int(d.v)]) + 1
		var left_t := 0
		for v0 in range(1, 7):
			if int(cnt[v0]) >= 3: left_t = 3
			elif int(cnt[v0]) >= 2: left_t = maxi(left_t, 1)
		if left_t < 2:
			for v0 in range(1, 5):
				if int(cnt[v0]) and int(cnt[v0 + 1]) and int(cnt[v0 + 2]): left_t = maxi(left_t, 2)
		var sure: float = 1.0 if beats == known.size() and ties == 0 and later == 0 else 0.0
		var v: float = float(k[0]) * 3.0 + float(k[1]) * 0.15 + float(k[2]) * 0.02 + sure * 2.0 + float(left_t) * (0.8 if sure > 0.5 else 0.15)
		var place: int = known.size() - beats
		var exp: float = (PLACE[place] if place < PLACE.size() else 0.0)
		if later > 0 and int(k[0]) < 2: exp *= 0.7
		v += exp * 2.0
		if v > bv + 1e-6: bv = v; best = take
	return ",".join(best.map(func(d): return d.id))

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(float(st.players[i].pts))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.over: return "%.1f points" % float(p.pts)
	return "%.1f pts  |  this round %.1f  |  turn %d" % [float(p.pts), float(p.rpts), int(st.turn)]

static func _die(x: float, z: float, w: float, k: String, v: String, tip: String, sel: String = "", mine: bool = false) -> Dictionary:
	var col := "ece6d6"
	if k == "r": col = "a3202c"
	elif k == "b": col = "2e4a7a"
	return {"x": x, "z": z, "w": w, "d": w, "h": 0.012, "col": col, "gl": "die", "gt": v, "txt": tip, "act": "", "sel": sel, "mine": mine}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Round %d of 4  |  turn %d of 3" % [int(st.round), int(st.turn)]]
	var n: int = int(st.n)
	var tn: Array = turn(st)
	var mine_turn: bool = me >= 0 and not st.over and tn.has(me)
	if st.phase == "pred": info.append("Seal a prediction of your round total")
	if me >= 0 and not st.over:
		var pm: Dictionary = st.players[me]
		info.append("Your hidden: red %d, blue %d" % [int(pm.r) if not pm.ur else 0, int(pm.b) if not pm.ub else 0])
	# rivals along the top: plate with name and points, their hidden dice still in hand, and white dice left
	var opp: Array = []
	for i in n:
		if i != me: opp.append(i)
	var pw: float = minf(0.25, 1.8 / float(maxi(opp.size(), 1)))
	for q in opp.size():
		var i: int = opp[q]
		var p: Dictionary = st.players[i]
		var x: float = (float(q) - float(opp.size() - 1) * 0.5) * pw
		var on: bool = tn.has(i) and (st.phase != "pred")
		var wl := 0
		for t in 9:
			if not bool(p.uw[t]): wl += 1
		C.append({"x": x, "z": -0.5, "w": pw - 0.015, "d": 0.095, "h": 0.01, "col": "6b4a14" if on else "3a1d5c", "txt": "%s  %s" % [p.name, ("%.1f" % float(p.pts)).trim_suffix(".0")], "act": "", "sel": ""})
		var dw: float = minf(0.052, pw * 0.22)
		if not p.ur: C.append(_die(x - pw * 0.4, -0.4, dw, "r", "?", "%s holds a hidden red die" % p.name))
		if not p.ub: C.append(_die(x - pw * 0.4 + dw * 1.25, -0.4, dw, "b", "?", "%s holds a hidden blue die" % p.name))
		C.append({"x": x + pw * 0.27, "z": -0.4, "w": pw * 0.38, "d": 0.05, "h": 0.01, "col": "241a2e", "txt": "%d white" % wl, "act": "", "sel": ""})
	# the middle: prediction buttons, or the sets laid this turn
	if st.phase == "pred":
		var labs := [["Zero", "exactly 0", "5b2430"], ["Minimum", "1 to 6", "2f4a63"], ["More", "7 to 10", "3d5a3a"], ["Maximum", "11 or more", "6b4a14"]]
		var mp: String = "" if me < 0 else str(st.players[me].pred)
		for q in 4:
			var row: Array = labs[q]
			var mk := mine_turn and mp == ""
			C.append({"x": -0.63 + 0.42 * q, "z": -0.05, "w": 0.4, "d": 0.2, "h": 0.012, "col": row[2], "txt": "%s\n%s" % [row[0], row[1]], "act": "", "sel": row[0] if mk else ""})
		C.append({"x": 0.0, "z": -0.23, "w": 1.5, "d": 0.07, "h": 0.01, "col": "1f1236", "txt": "Prediction sealed. Waiting for the others." if (me >= 0 and mp != "") else "Predict your round total, sealed until the end of the round", "act": "", "sel": ""})
	else:
		var keys: Array = st.subs.keys()
		var gw := 0.235
		for q in keys.size():
			var i: int = int(keys[q])
			var x0: float = (float(q) - float(keys.size() - 1) * 0.5) * gw
			C.append({"x": x0, "z": -0.15, "w": gw - 0.02, "d": 0.06, "h": 0.01, "col": "1f1236", "txt": str(st.players[i].name), "act": "", "sel": ""})
			var take: Array = st.subs[i].take
			for t in take.size():
				var d: Dictionary = take[t]
				var shown: bool = d.k == "w" or i == me
				C.append(_die(x0 + (t - 1) * 0.074, -0.04, 0.066, str(d.k), str(int(d.v)) if shown else "?", "%s set a %s die" % [st.players[i].name, "white" if d.k == "w" else ("red" if d.k == "r" else "blue")]))
		if keys.is_empty():
			C.append({"x": 0.0, "z": -0.06, "w": 1.5, "d": 0.08, "h": 0.01, "col": "1f1236", "txt": "Turn %d. Each player sets three dice, then hidden dice are turned over." % int(st.turn), "act": "", "sel": ""})
	# your own pool, big, along the bottom
	if me >= 0:
		var p2: Dictionary = st.players[me]
		var R: Array = _remain(p2)
		var labels: Array = R.map(func(d): return _lab(d, true))
		var last := -1
		for s in sel:
			last = maxi(last, labels.find(str(s)))
		var cap: int = 3 - sel.size()
		var slot := 0
		for t in 11:
			var d2: Dictionary = {}
			var did := "w%d" % t if t < 9 else ("r" if t == 9 else "b")
			for d in R:
				if d.id == did: d2 = d
			var x: float = (float(t) - 5.0) * 0.158
			if d2.is_empty():
				C.append({"x": x, "z": 0.34, "w": 0.13, "d": 0.13, "h": 0.01, "col": "1a1228", "txt": "", "act": "", "sel": ""})
				continue
			var lab: String = str(labels[R.find(d2)])
			var ri: int = R.find(d2)
			var picked: bool = sel.has(lab)
			var ok: bool = mine_turn and st.phase != "pred" and not picked and ri > last and (R.size() - ri) >= cap and cap > 0
			C.append(_die(x, 0.34, 0.13, str(d2.k), str(int(d2.v)), "Your %s die: %d" % ["white" if d2.k == "w" else ("red" if d2.k == "r" else "blue"), int(d2.v)], lab if ok else "", picked))
		var hint := "Pick three dice, from left to right" if (mine_turn and st.phase != "pred") else ("Your dice. Red and blue are hidden from the others." if st.phase == "pred" else "Waiting for your turn to set dice")
		if st.over: hint = "Match finished"
		C.append({"x": -0.42, "z": 0.5, "w": 0.7, "d": 0.07, "h": 0.01, "col": "1b3a28", "txt": "You  %s pts  |  this round %s" % [("%.1f" % float(p2.pts)).trim_suffix(".0"), ("%.1f" % float(p2.rpts)).trim_suffix(".0")], "act": "", "sel": ""})
		C.append({"x": 0.42, "z": 0.5, "w": 0.8, "d": 0.07, "h": 0.01, "col": "1f1236", "txt": hint, "act": "", "sel": ""})
	for i in n: info.append("%s %.1f" % [st.players[i].name, float(st.players[i].pts)])
	return {"cells": C, "info": info}
