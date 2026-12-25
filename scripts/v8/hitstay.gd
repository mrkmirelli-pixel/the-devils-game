extends RefCounted
## S3 day 6 main match: Hit, Stay (our title Hit or Stay). Betting on card totals against a rolled limit.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Hit or Stay"
const INTRO := ["Hit or Stay.", "Bet on your cards, draw more or stop, and finish closest to the limit without going over."]
const RULES := [
	"Each player starts with 30 chips. The deck has 35 cards: one 7, two 6s, three 5s, four 4s, five 3s, six 2s, seven 1s and seven -1s. The first player is drawn. Play moves clockwise and each new hand is led by the next player.",
	"Every hand: each player antes the basic bet, 1 chip, which rises by 1 after every tenth hand. An eight-sided die numbered 5 to 12 gives the limit for the hand. Everyone gets three cards face down and shows one. A first round of betting follows: call, raise or fold. No bet may be larger than the chips of the player with the fewest chips.",
	"Then, from the first player, each remaining player hits (takes a card, shown to all) or stays. This goes around again and again until a whole round passes with everyone staying, or the deck is empty. A player who stayed may hit in a later round. A second round of betting follows, then the hands are shown.",
	"A total above the limit is the lowest result of the hand. Among totals within the limit, the closest wins the pot. A tie goes to the player with more cards. If total and card count both tie, or everyone is over, the pot is split evenly, and leftover chips go in turn order from the first player.",
	"A player who runs out of chips is eliminated, and the first to go finishes lowest. The last player left is first.",
	"Stand-ins: a Piece buys one chip, used only when you cannot cover the ante. A hit-or-stay round is a full orbit of the players still in; the hand ends when an orbit has no hit. A player who cannot cover the ante pays what is left. A table that is still full after 80 hands is ranked by chips."]
const DECK := [7, 6, 6, 5, 5, 5, 4, 4, 4, 4, 3, 3, 3, 3, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1]
const HAND_CAP := 80
const RAISES := [1, 2, 5, 10]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 32]), maxi(1, n)), "seed": seed_v, "hand": 0,
		"first": posmod(hash([seed_v, 321]), maxi(1, n)), "limit": 8, "deck": [], "pot": 0, "phase": "show", "bet": {}, "rnd": 1,
		"elim": 0, "queue": [], "last": [], "hq": [], "hithit": false}
	for i in n:
		st.players.append({"name": names[i], "chips": 30, "pieces": 3, "hand": [], "shown": [], "fold": false, "stay": false, "out": 0, "c0": 30, "res": ""})
	_start(st, [])
	return st

static func _live(st: Dictionary) -> Array:
	return range(int(st.n)).filter(func(i): return int(st.players[i].out) == 0)
static func _inhand(st: Dictionary) -> Array:
	return _live(st).filter(func(i): return not bool(st.players[i].fold))
## seats in clockwise order from the first player
static func _order(st: Dictionary, from: int) -> Array:
	var o: Array = []
	for k in int(st.n):
		var i: int = posmod(from + k, int(st.n))
		if int(st.players[i].out) == 0: o.append(i)
	return o
static func _total(p: Dictionary) -> int:
	var t: int = 0
	for c in p.hand: t += int(c)
	return t

static func _start(st: Dictionary, L: Array) -> void:
	st.hand = int(st.hand) + 1
	var ante: int = 1 + (int(st.hand) - 1) / 10
	var lv: Array = _live(st)
	for i in lv:
		var p: Dictionary = st.players[i]
		while int(p.chips) < ante and int(p.pieces) > 0:
			p.pieces = int(p.pieces) - 1
			p.chips = int(p.chips) + 1
	if int(st.hand) > 1:
		var gone: Array = lv.filter(func(i): return int(st.players[i].chips) <= 0)
		gone.sort_custom(func(a, b):
			if int(st.players[a].c0) != int(st.players[b].c0): return int(st.players[a].c0) < int(st.players[b].c0)
			return TG.rot(st, a) < TG.rot(st, b))
		for i in gone: _eliminate(st, i, L)
	lv = _live(st)
	if lv.size() <= 1 or int(st.hand) > HAND_CAP:
		st.over = true
		st.phase = "over"
		if lv.size() == 1: L.append("%s is the last player left." % st.players[lv[0]].name)
		return
	if int(st.players[int(st.first)].out) != 0: st.first = _order(st, int(st.first))[0]
	st.pot = 0
	for i in lv:
		var p: Dictionary = st.players[i]
		var a: int = mini(ante, int(p.chips))
		p.chips = int(p.chips) - a
		st.pot = int(st.pot) + a
		p.hand = []; p.shown = []; p.fold = false; p.stay = false; p.c0 = int(p.chips) + a; p.res = ""
	st.limit = 5 + posmod(hash([int(st.seed), int(st.hand), 5]), 8)
	var dk: Array = DECK.duplicate()
	var idx: Array = range(dk.size())
	idx.sort_custom(func(a, b): return hash([int(st.seed), int(st.hand), a, 17]) < hash([int(st.seed), int(st.hand), b, 17]))
	st.deck = []
	for k in idx: st.deck.append(dk[int(k)])
	for r in 3:
		for i in _order(st, int(st.first)): st.players[i].hand.append(st.deck.pop_back())
	st.phase = "show"
	st.rnd = 1
	L.append("Hand %d. Ante %d chip%s, pot %d. The limit is %d." % [int(st.hand), ante, "" if ante == 1 else "s", int(st.pot), int(st.limit)])

static func _eliminate(st: Dictionary, i: int, L: Array) -> void:
	var p: Dictionary = st.players[i]
	if int(p.out) != 0: return
	st.elim = int(st.elim) + 1
	p.out = int(st.elim)
	L.append("%s is out of chips and is eliminated." % p.name)

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	if st.phase == "show":
		return _live(st).filter(func(i): return (st.players[i].shown as Array).is_empty())
	return [int(st.queue[0])] if (st.queue as Array).size() > 0 else []

static func _need(st: Dictionary, i: int) -> int:
	return int(st.bet.level) - int(st.bet.c.get(i, 0))

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if st.over: return M
	var p: Dictionary = st.players[i]
	if st.phase == "show":
		for k in (p.hand as Array).size(): M.append({"id": "s:%d" % k, "parts": ["Show card %d (%d)" % [k + 1, int(p.hand[k])]]})
	elif st.phase == "bet":
		var nd: int = _need(st, i)
		M.append({"id": "fold", "parts": ["Fold"]})
		M.append({"id": "call", "parts": ["Check" if nd == 0 else "Call %d" % nd]})
		var room: int = int(st.bet.cap) - int(st.bet.level)
		if room > 0 and int(st.bet.raises) < 3:
			for r in RAISES:
				if r < room: M.append({"id": "r:%d" % r, "parts": ["Raise", "+%d" % r]})
			M.append({"id": "r:%d" % room, "parts": ["Raise", "Max +%d" % room]})
	else:
		M.append({"id": "hit", "parts": ["Hit"]})
		M.append({"id": "stay", "parts": ["Stay"]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "show":
		for i in mv:
			var k: int = int(str(mv[i]).substr(2))
			var p: Dictionary = st.players[i]
			p.shown = [k]
			L.append("%s shows a %d." % [p.name, int(p.hand[k])])
		if (turn(st) as Array).is_empty(): _begin_bet(st, 1, L)
		return L
	var i: int = int(st.queue[0])
	var p: Dictionary = st.players[i]
	var id: String = str(mv[i])
	if st.phase == "bet":
		var b: Dictionary = st.bet
		if id == "fold":
			p.fold = true
			(st.queue as Array).pop_front()
			L.append("%s folds." % p.name)
		elif id == "call":
			var nd: int = _need(st, i)
			p.chips = int(p.chips) - nd
			st.pot = int(st.pot) + nd
			b.c[i] = int(b.level)
			(st.queue as Array).pop_front()
			L.append("%s %s." % [p.name, "checks" if nd == 0 else "calls %d" % nd])
		else:
			var r: int = int(id.substr(2))
			b.level = int(b.level) + r
			var pay: int = int(b.level) - int(b.c.get(i, 0))
			p.chips = int(p.chips) - pay
			st.pot = int(st.pot) + pay
			b.c[i] = int(b.level)
			b.raises = int(b.raises) + 1
			var q: Array = []
			for j in _order(st, i):
				if j != i and not bool(st.players[j].fold): q.append(j)
			st.queue = q
			L.append("%s raises by %d to %d." % [p.name, r, int(b.level)])
		if _inhand(st).size() == 1:
			_showdown(st, L)
		elif (st.queue as Array).is_empty():
			if int(st.rnd) == 1: _begin_hit(st, L)
			else: _showdown(st, L)
		return L
	# hit or stay
	if id == "hit" and (st.deck as Array).size() > 0:
		var c: int = int(st.deck.pop_back())
		p.hand.append(c)
		p.stay = false
		st.hithit = true
		(p.shown as Array).append((p.hand as Array).size() - 1)
		L.append("%s hits and shows a %d." % [p.name, c])
	else:
		p.stay = true
		L.append("%s stays." % p.name)
	_next_hit(st, i, L)
	return L

static func _next_hit(st: Dictionary, _after: int, L: Array) -> void:
	if (st.deck as Array).is_empty():
		st.queue = []
	elif not (st.hq as Array).is_empty():
		st.queue = [(st.hq as Array).pop_front()]
	elif bool(st.hithit):
		st.hq = _hit_orbit(st)
		st.hithit = false
		st.queue = [(st.hq as Array).pop_front()]
	else:
		st.queue = []
	if (st.queue as Array).is_empty(): _begin_bet(st, 2, L)

static func _hit_orbit(st: Dictionary) -> Array:
	var q: Array = _inhand(st)
	return _order(st, int(st.first)).filter(func(j): return q.has(j))

static func _begin_hit(st: Dictionary, L: Array) -> void:
	st.phase = "hit"
	var o: Array = _hit_orbit(st)
	if (st.deck as Array).is_empty() or o.is_empty():
		_begin_bet(st, 2, L)
		return
	st.hithit = false
	st.queue = [o.pop_front()]
	st.hq = o
	L.append("Hit or stay, from %s." % st.players[int(st.queue[0])].name)

static func _begin_bet(st: Dictionary, rnd: int, L: Array) -> void:
	st.rnd = rnd
	var act: Array = _inhand(st)
	var cap: int = 1000000
	for j in act: cap = mini(cap, int(st.players[j].chips))
	var o: Array = _order(st, int(st.first)).filter(func(j): return act.has(j))
	st.bet = {"level": 0, "c": {}, "raises": 0, "cap": cap}
	if cap <= 0 or act.size() <= 1:
		if rnd == 1: _begin_hit(st, L)
		else: _showdown(st, L)
		return
	st.phase = "bet"
	st.queue = o
	L.append("Betting round %d. No bet may pass %d." % [rnd, cap])

static func _showdown(st: Dictionary, L: Array) -> void:
	var act: Array = _inhand(st)
	var win: Array = []
	if act.size() == 1: win = act
	else:
		var best: int = -1000
		var bc: int = -1
		for j in act:
			var t: int = _total(st.players[j])
			if t > int(st.limit): continue
			var nc: int = (st.players[j].hand as Array).size()
			if t > best or (t == best and nc > bc): best = t; bc = nc
		for j in act:
			var t2: int = _total(st.players[j])
			if best > -1000 and t2 == best and (st.players[j].hand as Array).size() == bc: win.append(j)
		if win.is_empty(): win = act
		var tt: PackedStringArray = PackedStringArray()
		for j in act: tt.append("%s %d" % [st.players[j].name, _total(st.players[j])])
		L.append("Hands (limit %d): %s." % [int(st.limit), ", ".join(tt)])
	var share: int = int(st.pot) / win.size()
	var rem: int = int(st.pot) - share * win.size()
	var o: Array = _order(st, int(st.first)).filter(func(j): return win.has(j))
	var names: PackedStringArray = PackedStringArray()
	for j in o:
		var extra: int = 1 if rem > 0 else 0
		rem -= extra
		st.players[j].chips = int(st.players[j].chips) + share + extra
		names.append(str(st.players[j].name))
	L.append("%s take%s the pot of %d." % [" and ".join(names), "" if names.size() > 1 else "s", int(st.pot)])
	st.last = [int(st.hand), win.duplicate()]
	st.first = _order(st, posmod(int(st.first) + 1, int(st.n)))[0]
	# chips are checked for elimination when the next hand starts, after any Piece is used
	_start(st, L)

static func _score(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	if int(p.out) > 0: return float(int(p.out))
	return 1000.0 + float(p.chips) + float(p.pieces) * 0.01

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n): sc.append(_score(st, i))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.out) > 0: return "%s  out  place %d" % [p.name, int(st.n) - int(p.out) + 1]
	return "%s  %d chips  %d Pieces" % [p.name, int(p.chips), int(p.pieces)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 120
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Genius bots ---------------------------------------------------------
static func _cdf(z: float) -> float:
	return 0.5 * (1.0 + tanh(0.7978845608 * (z + 0.044715 * z * z * z)))

## cards this seat cannot see: the whole deck minus its own cards and every shown card
static func _unseen(st: Dictionary, me: int) -> Array:
	var cnt := {}
	for v in DECK: cnt[v] = int(cnt.get(v, 0)) + 1
	for j in int(st.n):
		if int(st.players[j].out) != 0: continue
		var p: Dictionary = st.players[j]
		for k in (p.hand as Array).size():
			if j == me or (p.shown as Array).has(k): cnt[int(p.hand[k])] = int(cnt[int(p.hand[k])]) - 1
	var out: Array = []
	for v in cnt:
		for _k in maxi(0, int(cnt[v])): out.append(int(v))
	return out

static func _wp(st: Dictionary, me: int, t: int, un: Array) -> float:
	var m: float = 0.0
	var s2: float = 0.0
	for v in un: m += float(v)
	m /= maxf(1.0, float(un.size()))
	for v in un: s2 += (float(v) - m) * (float(v) - m)
	s2 /= maxf(1.0, float(un.size()))
	var lim: float = float(st.limit)
	var act: Array = _inhand(st).filter(func(j): return j != me)
	var wp: float = 1.0
	for j in act:
		var p: Dictionary = st.players[j]
		var vis: float = 0.0
		var hid: int = 0
		for k in (p.hand as Array).size():
			if (p.shown as Array).has(k): vis += float(p.hand[k])
			else: hid += 1
		var mu: float = vis + float(hid) * m
		var va: float = float(hid) * s2 + 1.0
		if not bool(p.stay) and st.phase != "bet2": mu += 0.5 * maxf(0.0, lim - 1.0 - mu); va += 2.0
		var sd: float = sqrt(va)
		var p_bust: float = 1.0 - _cdf((lim + 0.5 - mu) / sd)
		if t <= int(lim):
			var beat: float = _cdf((lim + 0.5 - mu) / sd) - _cdf((float(t) + 0.5 - mu) / sd)
			wp *= 1.0 - clampf(beat, 0.0, 1.0)
		else:
			wp *= p_bust
	if t > int(lim): wp /= float(act.size() + 1)
	return wp

static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.phase == "show":
		# show the card that says least: the one closest to the average of the hand, ties by value
		var bk: int = 0
		var bv: float = 1.0e9
		for k in (p.hand as Array).size():
			var v: float = absf(float(p.hand[k]) - 1.5) + float(posmod(hash([int(st.seed), int(st.hand), TG.rot(st, i), k]), 5)) * 0.1
			if v < bv: bv = v; bk = k
		return "s:%d" % bk
	var un: Array = _unseen(st, i)
	var t: int = _total(p)
	var jit: float = float(posmod(hash([int(st.seed), TG.rot(st, i), 71]), 9) - 4) * 0.01
	if st.phase == "hit":
		var stay: float = _wp(st, i, t, un)
		var hit: float = 0.0
		for v in un: hit += _wp(st, i, t + int(v), un)
		hit /= maxf(1.0, float(un.size()))
		return "hit" if (hit > stay + 0.02 + jit and (st.deck as Array).size() > 0) else "stay"
	var wp: float = _wp(st, i, t, un)
	var k: int = _inhand(st).size()
	var nd: int = _need(st, i)
	var pot: float = float(st.pot)
	if nd > 0 and wp * (pot + float(nd)) < float(nd) * (1.0 + jit): return "fold"
	var room: int = int(st.bet.cap) - int(st.bet.level)
	if room > 0 and int(st.bet.raises) < 3 and wp > 1.6 / float(k) + 0.05 + jit and wp > 0.5:
		var r: int = 1
		if wp > 0.9: r = room
		elif wp > 0.8: r = 5
		elif wp > 0.7: r = 2
		return "r:%d" % mini(r, room)
	return "call"

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.08, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var n: int = int(st.n)
	info.append("Hit or Stay  hand %d  limit %d  pot %d  %s" % [int(st.hand), int(st.limit), int(st.pot), "finished" if st.over else st.phase])
	if st.over: return {"cells": cells, "info": info}
	var lv: Array = _live(st)
	var mine_turn: bool = me >= 0 and me < n and (turn(st) as Array).has(me)
	var q: int = int(st.queue[0]) if (st.queue as Array).size() > 0 else -1
	var ph: String = str(st.phase)
	var what: String = "Show one card" if ph == "show" else ("Betting round %d" % int(st.rnd) if ph == "bet" else "Hit or stay")
	var banner: String = "Hand %d: %s" % [int(st.hand), what]
	if mine_turn: banner = "Your move.  " + banner
	elif q >= 0: banner += "   (%s)" % st.players[q].name
	cells.append(_pill(0.0, -1.12, 2.4, banner, "3a2a0c"))
	# every other player in a column across the top: name, chips, status, cards (hidden ones face down)
	var others: Array = lv.filter(func(j): return j != me)
	var sw: float = 0.34
	for a in others.size():
		var j: int = others[a]
		var p: Dictionary = st.players[j]
		var x: float = (float(a) - float(others.size() - 1) * 0.5) * sw
		var tag: String = "folded" if bool(p.fold) else ("stays" if bool(p.stay) else ("to move" if j == q else ("shown" if not (p.shown as Array).is_empty() else "thinking")))
		cells.append(_pill(x, -0.96, 0.3, str(p.name), "7a5a14" if j == q else "2a2a2a"))
		cells.append(_pill(x, -0.87, 0.3, "%d chips" % int(p.chips), "2a2230"))
		cells.append(_pill(x, -0.78, 0.3, tag, "3a3a3a" if bool(p.fold) else "2a2230"))
		var hk: int = (p.hand as Array).size()
		for k in hk:
			var up: bool = (p.shown as Array).has(k)
			var row: int = k / 3
			var inrow: int = mini(3, hk - row * 3)
			cells.append({"x": x + (float(k % 3) - float(inrow - 1) * 0.5) * 0.105, "z": -0.6 + float(row) * 0.15, "w": 0.095, "d": 0.135, "h": 0.02,
				"col": "8a8a80" if bool(p.fold) else ("f0ece0" if up else "4a3a62"), "txt": str(int(p.hand[k])) if up else "?", "down": not up, "act": "", "sel": ""})
	# middle: the pot and the limit as two gold chips
	cells.append({"x": -0.2, "z": 0.12, "w": 0.2, "d": 0.2, "h": 0.05, "col": "c9a24a", "txt": str(int(st.pot)), "act": "", "sel": "", "tip": "Pot %d" % int(st.pot)})
	cells.append(_pill(-0.2, 0.27, 0.3, "pot", "2a2230"))
	cells.append({"x": 0.2, "z": 0.12, "w": 0.2, "d": 0.2, "h": 0.05, "col": "a8423a", "txt": str(int(st.limit)), "act": "", "sel": "", "tip": "Limit %d: go over and you lose the hand" % int(st.limit)})
	cells.append(_pill(0.2, 0.27, 0.3, "limit", "2a2230"))
	if me >= 0 and me < n and int(st.players[me].out) == 0:
		var mp: Dictionary = st.players[me]
		var hk2: int = (mp.hand as Array).size()
		var acts: Dictionary = {}
		var sec: String = str(sel[0]) if not sel.is_empty() else ""
		if mine_turn:
			for m in moves(st, me):
				var pts: Array = m.parts
				if ph == "show": acts[str(pts[0])] = true
				elif sec == "" and pts.size() >= 1: acts[str(pts[0])] = true
				elif sec != "" and pts.size() > 1 and str(pts[0]) == sec: acts[str(pts[1])] = true
		var perrow: int = 5
		for k in hk2:
			var row2: int = k / perrow
			var inrow2: int = mini(perrow, hk2 - row2 * perrow)
			var lab: String = "Show card %d (%d)" % [k + 1, int(mp.hand[k])]
			var shown: bool = (mp.shown as Array).has(k)
			cells.append({"x": (float(k % perrow) - float(inrow2 - 1) * 0.5) * 0.22, "z": 0.62 + float(row2) * 0.3, "w": 0.18, "d": 0.26, "h": 0.02,
				"col": "f0ece0" if bool(mp.fold) == false else "8a8a80", "txt": str(int(mp.hand[k])), "act": lab if (ph == "show" and acts.has(lab)) else "", "sel": "",
				"mine": not shown, "tip": "Shown to all" if shown else "Only you see this card"})
		var rows2: int = maxi(1, (hk2 + perrow - 1) / perrow)
		var by: float = 0.62 + float(rows2) * 0.3 + 0.12
		var names: Array = acts.keys() if ph != "show" else []
		for a in names.size():
			var nm: String = str(names[a])
			cells.append({"x": (float(a) - float(names.size() - 1) * 0.5) * 0.4, "z": by, "w": 0.36, "d": 0.2, "h": 0.04,
				"col": "a8423a" if nm == "Fold" else ("3f8a54" if nm == "Hit" else ("6a5a44" if not nm.begins_with("+") else "c9a24a")), "txt": nm, "act": nm})
		var hint: String = "Waiting for the others"
		if mine_turn:
			if ph == "show": hint = "Click one card to show to everyone"
			elif ph == "bet": hint = "Pick how much to raise" if sec != "" else "Fold, call or raise"
			else: hint = "Hit to take a card, or stay"
		elif bool(mp.fold): hint = "You folded this hand"
		cells.append(_pill(0.0, 0.43, 1.7, "%s   total %d   %d chips" % [hint, _total(mp), int(mp.chips)], "3a2a0c"))
		info.append("Your cards  %s  total %d  chips %d  Pieces %d" % [" ".join((mp.hand as Array).map(func(c): return str(int(c)))), _total(mp), int(mp.chips), int(mp.pieces)])
	return {"cells": cells, "info": info}
