## Snipe Poker: four suitless decks of 1-10 (forty cards). 60 chips each, a 1-chip ante, two private
## cards, two shared cards, a betting round, two more shared cards, a second betting round. Bets in a round
## must be matched; no bet may exceed what the poorest player in the hand holds. Before the showdown every
## player still in names one exact hand to snipe (type and top card, like "straight to 8"); any hand that
## matches a snipe drops to the bottom. Best hand left takes the pot. Reaching 75 chips makes you safe: you
## hand back 75 and give any extra to the poorest players. Play goes on until one player is left.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Snipe Poker"
const TYPES := ["high card", "pair", "two pair", "three of a kind", "straight", "full house", "four of a kind"]
const SAFE := 75
const MAXH := 40
const RAISES := [1, 2, 5, 10]
const INTRO := ["Snipe Poker.", "Two cards each, four on the table. Name the exact hand you want thrown out."]
const RULES := ["Forty cards: four of each number 1 to 10, no suits. Everyone starts with 60 chips and antes 1 each hand.",
	"You get two private cards. Two shared cards are turned up and a betting round follows. Then two more shared cards and a second betting round.",
	"In a betting round you check or bet, then call, raise or fold. Bets must be matched before the round ends. Nobody may put in more than the poorest player in the hand holds.",
	"Hands, best first: four of a kind, full house, straight, three of a kind, two pair, pair, high card. Your hand is the best five of your two cards and the four shared.",
	"Before the showdown everyone still in seals one snipe: a hand type and its top card, for example straight to 8 or pair of 7s. Any hand matching a snipe drops to the bottom.",
	"Best hand left takes the pot. Equal hands go to the higher private card, then the higher sum of private cards, else the pot is split.",
	"At 75 chips you are safe: you return 75 and give any extra to the players with the fewest. The last player not safe ranks bottom."]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "chips": 60, "hole": [], "put": 0, "in": false, "safe": 0, "snipe": "", "acted": false})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "seed": seed_v, "hand": 0,
		"board": [], "phase": "bet1", "turn": 0, "cur": 0, "pot": 0, "cap": 0, "safe_n": 0, "last": {}, "start": 0}
	_deal(st)
	return st

static func _live(st: Dictionary) -> Array: return range(int(st.n)).filter(func(i): return int(st.players[i].safe) == 0)
static func _inhand(st: Dictionary) -> Array: return range(int(st.n)).filter(func(i): return st.players[i].in)

static func _deal(st: Dictionary) -> void:
	st.hand = int(st.hand) + 1
	var deck: Array = []
	for v in range(1, 11):
		for k in 4: deck.append(v)
	deck = XRng.shuffle(deck, XRng.new(hash([int(st.seed), int(st.hand), 7])))
	var k := 0
	st.pot = 0
	for i in st.n:
		var p: Dictionary = st.players[i]
		p.hole = []; p.put = 0; p.snipe = ""; p.acted = false
		p.in = int(p.safe) == 0 and int(p.chips) > 0
		if p.in:
			p.hole = [deck[k], deck[k + 1]]; k += 2
			p.chips -= 1; st.pot = int(st.pot) + 1
	st.board = deck.slice(k, k + 4)
	st.phase = "bet1"
	st.cur = 0
	_set_cap(st)
	# the opener turns with the hand number, in the seat-neutral order
	var live := _inhand(st)
	live.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	st.start = live[(int(st.hand) - 1) % live.size()] if live.size() else 0
	st.turn = st.start
static func _set_cap(st: Dictionary) -> void:
	var c := 1 << 20
	for i in _inhand(st): c = mini(c, int(st.players[i].chips) + int(st.players[i].put))
	st.cap = c

static func _shown(st: Dictionary) -> Array:
	return (st.board as Array).slice(0, 2 if st.phase == "bet1" else 4)

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	if st.phase == "snipe": return _inhand(st)
	return [int(st.turn)]

static func _snipes() -> Array:
	var S: Array = []
	for t in TYPES.size():
		for v in range(1, 11):
			if t == 4 and v < 5: continue
			S.append("%d:%d" % [t, v])
	return S
static func _sname(s: String) -> String:
	var a: PackedStringArray = s.split(":")
	var t := int(a[0]); var v := int(a[1])
	match t:
		0: return "high card %d" % v
		1: return "pair of %ds" % v
		2: return "two pair, %ds high" % v
		3: return "three %ds" % v
		4: return "straight to %d" % v
		5: return "full house, %ds full" % v
	return "four %ds" % v

static func moves(st: Dictionary, i: int) -> Array:
	var p: Dictionary = st.players[i]
	var M: Array = []
	if st.phase == "snipe":
		for s in _snipes(): M.append({"id": "s" + s, "parts": ["Snipe " + TYPES[int(s.split(":")[0])], _sname(s)]})
		return M
	var need: int = int(st.cur) - int(p.put)
	if need == 0: M.append({"id": "check", "parts": ["Check"]})
	else: M.append({"id": "call", "parts": ["Call %d" % need]})
	for r in RAISES:
		if int(st.cur) + r <= int(st.cap) and int(st.cur) + r - int(p.put) <= int(p.chips):
			M.append({"id": "r%d" % r, "parts": [("Bet %d" if int(st.cur) == 0 else "Raise %d") % r]})
	if need > 0: M.append({"id": "fold", "parts": ["Fold"]})
	return M

## the made hand from six cards: [type, top, kickers...]
static func _eval(cards: Array) -> Array:
	var cnt := {}
	for c in cards: cnt[int(c)] = int(cnt.get(int(c), 0)) + 1
	var vals: Array = cnt.keys(); vals.sort(); vals.reverse()
	var by: Array = vals.duplicate()
	by.sort_custom(func(a, b): return int(cnt[a]) > int(cnt[b]) or (int(cnt[a]) == int(cnt[b]) and int(a) > int(b)))
	var g0: int = int(cnt[by[0]])
	var g1: int = int(cnt[by[1]]) if by.size() > 1 else 0
	if g0 == 4: return [6, by[0], vals.filter(func(x): return x != by[0])[0] if vals.size() > 1 else 0]
	if g0 == 3 and g1 >= 2: return [5, by[0], by[1]]
	if g0 == 3 and by.size() > 1 and int(cnt[by[1]]) == 3: return [5, by[0], by[1]]
	for top in range(10, 4, -1):
		var ok := true
		for d in 5:
			if not cnt.has(top - d): ok = false; break
		if ok: return [4, top]
	if g0 == 3: return [3, by[0]] + vals.filter(func(x): return x != by[0]).slice(0, 2)
	if g0 == 2 and g1 == 2:
		var pairs: Array = by.filter(func(x): return int(cnt[x]) >= 2).slice(0, 2)
		var rest: Array = vals.filter(func(x): return x != pairs[0] and x != pairs[1])
		return [2, pairs[0], pairs[1], rest[0] if rest.size() > 0 else 0]
	if g0 == 2: return [1, by[0]] + vals.filter(func(x): return x != by[0]).slice(0, 3)
	return [0] + vals.slice(0, 5)
static func _skey(e: Array) -> String: return "%d:%d" % [int(e[0]), int(e[1])]
static func _cmp(a: Array, b: Array) -> int:
	for k in mini(a.size(), b.size()):
		if int(a[k]) != int(b[k]): return 1 if int(a[k]) > int(b[k]) else -1
	return 0

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "snipe":
		for i in mv: st.players[i].snipe = str(mv[i]).substr(1)
		return _showdown(st, L)
	var i: int = int(st.turn)
	var p: Dictionary = st.players[i]
	var m: String = mv[i]
	if m == "fold":
		p.in = false
		L.append("%s folds." % p.name)
	elif m == "check" or m == "call":
		var need: int = int(st.cur) - int(p.put)
		p.chips -= need; p.put = int(p.put) + need; st.pot = int(st.pot) + need
		if need > 0: L.append("%s calls." % p.name)
	else:
		var r := int(m.substr(1))
		var to: int = int(st.cur) + r
		var pay: int = to - int(p.put)
		p.chips -= pay; p.put = to; st.pot = int(st.pot) + pay
		st.cur = to
		for j in _inhand(st): st.players[j].acted = false
		L.append("%s %s to %d." % [p.name, "bets" if to == r else "raises", to])
	p.acted = true
	var live := _inhand(st)
	if live.size() == 1:
		var w: int = live[0]
		st.players[w].chips += int(st.pot)
		L.append("%s takes %d uncontested." % [st.players[w].name, int(st.pot)])
		st.last = {"win": [w], "why": "folds"}
		return _after(st, L)
	var done := true
	for j in live:
		if not st.players[j].acted or int(st.players[j].put) != int(st.cur): done = false
	if not done:
		# next player in the hand, clockwise
		for k in range(1, int(st.n) + 1):
			var j: int = (i + k) % int(st.n)
			if st.players[j].in: st.turn = j; break
		return L
	for j in live: st.players[j].put = 0; st.players[j].acted = false
	st.cur = 0
	if st.phase == "bet1":
		st.phase = "bet2"
		_set_cap(st)
		st.turn = st.start if st.players[int(st.start)].in else live[0]
		L.append("Two more shared cards: %d and %d." % [int(st.board[2]), int(st.board[3])])
	else:
		st.phase = "snipe"
		L.append("Seal your snipes.")
	return L

static func _showdown(st: Dictionary, L: Array) -> Array:
	var sn := {}
	for i in _inhand(st): sn[st.players[i].snipe] = true
	var best: Array = []
	var bk: Array = []
	var res := {}
	for i in _inhand(st):
		var p: Dictionary = st.players[i]
		var e := _eval((p.hole as Array) + (st.board as Array))
		var hole: Array = (p.hole as Array).duplicate(); hole.sort(); hole.reverse()
		var key: Array = e + [int(hole[0]), int(hole[0]) + int(hole[1])]
		res[i] = _skey(e)
		if sn.has(_skey(e)): continue
		var c := 1 if bk.is_empty() else _cmp(key, bk)
		if c > 0: bk = key; best = [i]
		elif c == 0: best.append(i)
	if best.is_empty():
		best = _inhand(st)   # all sniped: a draw, split
		L.append("Every hand is sniped. The pot is split.")
	var order: Array = range(1, int(st.n) + 1).map(func(k): return (int(st.start) + k - 1) % int(st.n))
	best.sort_custom(func(a, b): return order.find(a) < order.find(b))
	var sh: int = int(st.pot) / best.size()
	var extra: int = int(st.pot) - sh * best.size()
	for k in best.size(): st.players[best[k]].chips += sh + (1 if k < extra else 0)
	if not bk.is_empty(): L.append("%s takes %d with %s." % [" and ".join(best.map(func(b): return st.players[b].name)), int(st.pot), _sname(_skey(bk))])
	st.last = {"win": best, "res": res, "sn": sn.keys()}
	return _after(st, L)

static func _after(st: Dictionary, L: Array) -> Array:
	# safety at 75: return 75, the extra goes one by one to the poorest
	for i in _live(st):
		var p: Dictionary = st.players[i]
		if int(p.chips) >= SAFE and _live(st).size() > 1:
			var extra: int = int(p.chips) - SAFE
			p.chips = 0
			st.safe_n = int(st.safe_n) + 1
			p.safe = int(st.safe_n)
			L.append("%s reaches 75 and is safe." % p.name)
			while extra > 0:
				var rest := _live(st)
				if rest.is_empty(): break
				rest.sort_custom(func(a, b): return int(st.players[a].chips) < int(st.players[b].chips) or (int(st.players[a].chips) == int(st.players[b].chips) and TG.rot(st, a) < TG.rot(st, b)))
				st.players[rest[0]].chips += 1; extra -= 1
	# a player with nothing gets a chip from the richest so play can go on
	for i in _live(st):
		if int(st.players[i].chips) <= 0:
			var rich := _live(st)
			rich.sort_custom(func(a, b): return int(st.players[a].chips) > int(st.players[b].chips))
			if int(st.players[rich[0]].chips) > 1: st.players[rich[0]].chips -= 1; st.players[i].chips += 1
	if _live(st).size() <= 1 or int(st.hand) >= MAXH:
		st.over = true
		return L
	_deal(st)
	return L

# ---------- the Genius player ----------
## Equity by dealing the unseen cards from a fixed seeded sample. Bets track equity against pot odds.
## The snipe is the exact hand that beats ours most often in the sample (never our own).
static func _sample(st: Dictionary, i: int, k: int) -> Array:
	var p: Dictionary = st.players[i]
	var seen: Array = (p.hole as Array) + _shown(st)
	var pool: Array = []
	for v in range(1, 11):
		var c := 4
		for x in seen:
			if int(x) == v: c -= 1
		for j in c: pool.append(v)
	var R := XRng.new(hash([int(st.seed), int(st.hand), i, st.phase, k]))
	return XRng.shuffle(pool, R)
static func _equity(st: Dictionary, i: int) -> Array:
	var p: Dictionary = st.players[i]
	var opp: int = _inhand(st).size() - 1
	var shown := _shown(st)
	var wins := 0.0
	var beat := {}
	var N := 30
	for k in N:
		var d := _sample(st, i, k)
		var board: Array = shown + d.slice(0, 4 - shown.size())
		var q: int = 4 - shown.size()
		var mine := _eval((p.hole as Array) + board)
		var ok := true
		for o in opp:
			var e := _eval([d[q + 2 * o], d[q + 2 * o + 1]] + board)
			if _cmp(e, mine) > 0:
				ok = false
				var sk := _skey(e)
				beat[sk] = int(beat.get(sk, 0)) + 1
		if ok: wins += 1.0
	return [wins / float(N), beat]
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var eq := _equity(st, i)
	if st.phase == "snipe":
		var mine := _skey(_eval((p.hole as Array) + (st.board as Array)))
		var best := ""
		var bc := -1
		var bt: Dictionary = eq[1]
		var ks: Array = bt.keys(); ks.sort()
		for k in ks:
			if k != mine and int(bt[k]) > bc: bc = int(bt[k]); best = k
		if best == "": best = "1:10" if mine != "1:10" else "1:9"
		return "s" + best
	var e: float = float(eq[0])
	var need: int = int(st.cur) - int(p.put)
	var pot: int = int(st.pot)
	var M: Array = moves(st, i).map(func(m): return str(m.id))
	if e > 0.7 and M.has("r5"): return "r5"
	if e > 0.5 and M.has("r2"): return "r2"
	if need == 0: return "check"
	# call when equity beats the price
	if e >= float(need) / float(pot + need) * 0.9: return "call"
	return "fold"

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		var p: Dictionary = st.players[i]
		sc.append(10000.0 - float(p.safe) if int(p.safe) > 0 else float(p.chips))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.safe) > 0: return "safe"
	return "%d chips" % int(p.chips) + ("" if p.in else "  |  out of the hand")

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var b: Array = st.board
	var sh: int = 2 if st.phase == "bet1" else 4
	for k in 4:
		C.append({"x": -0.27 + 0.18 * k, "z": -0.05, "w": 0.12, "d": 0.17, "h": 0.004, "col": "#f4efe6" if k < sh else "#5a1a22", "txt": str(b[k]) if k < sh else "?", "down": k >= sh, "act": ""})
	var info: Array = ["Hand %d  |  pot %d  |  bet to match %d  |  cap %d" % [int(st.hand), int(st.pot), int(st.cur), int(st.cap)]]
	if me >= 0:
		var h: Array = st.players[me].hole
		for k in h.size():
			C.append({"x": -0.09 + 0.18 * k, "z": 0.55, "w": 0.12, "d": 0.17, "h": 0.004, "col": "#f4efe6", "txt": str(h[k]), "act": ""})
		if h.size(): info.append("You hold %s" % _sname(_skey(_eval(h + b.slice(0, sh)))))
	return {"cells": C, "info": info}
