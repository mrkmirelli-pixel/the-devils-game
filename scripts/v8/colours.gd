## Colour Count: a 60-card deck, ten each of red, yellow, green, blue and purple plus ten wild cards that
## count as any colour. Everyone fills their card slots face down. The first player claims "at least N cards
## of colour C" and stakes 1 (a chip, or a slot once chips run low). The next player either accepts, which
## hands the stake back and obliges them to make a higher claim, or doubts. A doubt starts a duel of bets:
## the doubter calls or raises, the claimer calls, raises or folds, until a call (cards shown) or a fold.
## The winner takes every staked unit. A lost slot means one card fewer from then on. From round 15, every
## fifth round everyone pays 1. Out of chips and spare slots means out. Play stops at three players left.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Colour Count"
const COLS := ["red", "yellow", "green", "blue", "purple"]
const HEX := ["#b03a2e", "#d4ac0d", "#239b56", "#2e86c1", "#7d3c98", "#f4efe6"]
const MAXR := 40
const INTRO := ["Colour Count.", "Wild cards count for everyone. Claim a colour, or doubt and bet against it."]
const RULES := ["Sixty cards: ten each of red, yellow, green, blue and purple, and ten wild cards that count as every colour. You start with 5 chips and 5 slots, and get one card per slot.",
	"The starting player claims at least so many cards of one colour across all slots, and stakes 1: a chip, or one of 4 spare slots.",
	"The next player either accepts and makes a strictly higher count claim (the earlier stake is returned), or doubts.",
	"A doubt is a duel. The doubter calls or raises by 1. The claimer calls, raises or folds. It goes on until a call shows the cards, or a fold.",
	"If the claim holds the claimer takes every staked unit, otherwise the doubter does. A fold gives them up unseen. A lost slot means one card fewer.",
	"The loser starts the next round. From round 15, every fifth round costs everyone 1. With no chips and no spare slots you are out. The game ends with three players left; chips plus slots rank them."]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "chips": 5, "slots": 5, "cards": [], "out": 0})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "seed": seed_v, "round": 0,
		"turn": 0, "phase": "claim", "claim": [], "claimer": -1, "stake": {}, "duel": {}, "outs": 0, "shown": {}}
	var first := 0
	for i in names.size():
		if TG.rot(st, i) == 0: first = i
	_deal(st, first)
	return st

static func _deal(st: Dictionary, starter: int) -> void:
	st.round = int(st.round) + 1
	var deck: Array = []
	for c in 6:
		for k in 10: deck.append(c)
	deck = XRng.shuffle(deck, XRng.new(hash([int(st.seed), int(st.round), 61])))
	var k := 0
	for p in st.players:
		var c: Array = []
		if int(p.out) == 0:
			for s in int(p.slots): c.append(deck[k]); k += 1
		c.sort()
		p.cards = c
	st.claim = []; st.claimer = -1; st.stake = {}; st.duel = {}; st.phase = "claim"
	st.turn = starter if int(st.players[starter].out) == 0 else _next(st, starter)

static func _next(st: Dictionary, i: int) -> int:
	var shift: int = (int(st.round) - 1) / 10   # the order turns every ten rounds
	for k in range(1, int(st.n) + 1):
		var j: int = posmod(i + k * (1 if shift % 2 == 0 else -1), int(st.n))
		if int(st.players[j].out) == 0: return j
	return i
static func _alive(st: Dictionary) -> Array: return range(int(st.n)).filter(func(i): return int(st.players[i].out) == 0)
static func _total(st: Dictionary) -> int:
	var t := 0
	for p in st.players: t += (p.cards as Array).size()
	return t
static func _wealth(p: Dictionary) -> int: return int(p.chips) + maxi(0, int(p.slots) - 1)
## pay one unit: a chip first, then a spare slot
static func _pay(p: Dictionary) -> String:
	if int(p.chips) > 0: p.chips -= 1; return "chip"
	if int(p.slots) > 1: p.slots -= 1; return "slot"
	return ""

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return [int(st.turn)]

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var tot := _total(st)
	if st.phase == "duel":
		var d: Dictionary = st.duel
		M.append({"id": "call", "parts": ["Call"]})
		if _wealth(st.players[i]) > 0: M.append({"id": "raise", "parts": ["Raise 1"]})
		if i == int(st.claimer): M.append({"id": "fold", "parts": ["Fold"]})
		return M
	if not (st.claim as Array).is_empty(): M.append({"id": "doubt", "parts": ["Doubt"]})
	var q0: int = 1 if (st.claim as Array).is_empty() else int(st.claim[0]) + 1
	if _wealth(st.players[i]) > 0:
		for q in range(q0, tot + 1):
			for c in 5: M.append({"id": "%d,%d" % [q, c], "parts": ["At least %d" % q, COLS[c]]})
	if M.is_empty(): M.append({"id": "doubt", "parts": ["Doubt"]})
	return M

static func _count(st: Dictionary, c: int) -> int:
	var n := 0
	for p in st.players:
		for x in p.cards:
			if int(x) == c or int(x) == 5: n += 1
	return n

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var i: int = int(st.turn)
	var m: String = mv[i]
	var p: Dictionary = st.players[i]
	if st.phase == "claim":
		if m != "doubt":
			# accepting hands the last claimer's stake back
			var pc: int = int(st.claimer)
			if pc >= 0:
				var sk: Dictionary = st.stake
				if sk.get("kind", "") == "chip": st.players[pc].chips += 1
				elif sk.get("kind", "") == "slot": st.players[pc].slots += 1
			var a: PackedStringArray = m.split(",")
			st.claim = [int(a[0]), int(a[1])]; st.claimer = i
			st.stake = {"kind": _pay(p)}
			L.append("%s: at least %d %s." % [p.name, int(a[0]), COLS[int(a[1])]])
			st.turn = _next(st, i)
			return L
		st.phase = "duel"
		st.duel = {"d": i, "c": int(st.claimer), "pot": 1, "owe": {}, "last": "doubt"}
		# the doubter matches the claimer's stake to open the duel
		if _pay(p) != "": st.duel.pot = 2
		L.append("%s doubts %s." % [p.name, st.players[int(st.claimer)].name])
		st.turn = int(st.claimer)
		return L
	var d: Dictionary = st.duel
	var other: int = int(d.d) if i == int(d.c) else int(d.c)
	if m == "raise" and _pay(p) != "":
		d.pot = int(d.pot) + 2
		# the other side must match the raise to stay in
		if _pay(st.players[other]) == "": d.pot = int(d.pot) - 1
		L.append("%s raises. The pot is %d." % [p.name, int(d.pot)])
		st.turn = other
		return L
	var winner := -1
	if m == "fold":
		winner = int(d.d)
		L.append("%s folds. %s takes %d unseen." % [p.name, st.players[winner].name, int(d.pot)])
	else:
		var c: int = int(st.claim[1])
		var cnt := _count(st, c)
		winner = int(d.c) if cnt >= int(st.claim[0]) else int(d.d)
		st.shown = {"claim": (st.claim as Array).duplicate(), "cnt": cnt}
		L.append("Called. There are %d %s with wilds. %s takes %d." % [cnt, COLS[c], st.players[winner].name, int(d.pot)])
	st.players[winner].chips += int(d.pot)
	var loser: int = int(d.c) if winner == int(d.d) else int(d.d)
	# round tax from round 15, every fifth round
	if int(st.round) >= 15 and int(st.round) % 5 == 0:
		for j in _alive(st): _pay(st.players[j])
		L.append("Round tax: everyone pays 1.")
	for j in _alive(st):
		if _wealth(st.players[j]) <= 0:
			st.outs = int(st.outs) + 1
			st.players[j].out = int(st.outs)
			L.append("%s is out." % st.players[j].name)
	var al := _alive(st)
	if (al.size() <= 3 and int(st.n) > 3) or al.size() <= 1 or int(st.round) >= MAXR:
		st.over = true
		return L
	_deal(st, loser)
	return L

# ---------- the Genius player ----------
## Every unseen card is drawn from what is left of the deck: P(a card counts for colour c) =
## (cards of c + wilds left) / cards left. Exact binomial odds on that.
static func _pc(st: Dictionary, i: int, c: int) -> float:
	var mine: Array = st.players[i].cards
	var seen := 0
	for x in mine:
		if int(x) == c or int(x) == 5: seen += 1
	return float(20 - seen) / float(maxi(1, 60 - mine.size()))
static func _p_at_least(need: int, unknown: int, q: float) -> float:
	if need <= 0: return 1.0
	if need > unknown: return 0.0
	var p := 0.0
	var co := 1.0
	for k in range(0, unknown + 1):
		if k > 0: co = co * float(unknown - k + 1) / float(k)
		if k >= need: p += co * pow(q, k) * pow(1.0 - q, unknown - k)
	return p
static func _ptrue(st: Dictionary, i: int, q: int, c: int) -> float:
	var mine: Array = st.players[i].cards
	var own := 0
	for x in mine:
		if int(x) == c or int(x) == 5: own += 1
	return _p_at_least(q - own, _total(st) - mine.size(), _pc(st, i, c))
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.phase == "duel":
		var pt := _ptrue(st, i, int(st.claim[0]), int(st.claim[1]))
		var mine: float = pt if i == int(st.claimer) else 1.0 - pt
		var pot: int = int(st.duel.pot)
		if mine > 0.75 and _wealth(p) > 1 and pot < 8: return "raise"
		if i == int(st.claimer) and mine < 0.3: return "fold"
		return "call"
	var b: Array = st.claim
	var tot := _total(st)
	var best := ""
	var bp := -1.0
	var q0: int = 1 if b.is_empty() else int(b[0]) + 1
	if _wealth(p) > 0:
		for q in range(q0, mini(tot, q0 + 2) + 1):
			for c in 5:
				var pr := _ptrue(st, i, q, c)
				if pr > bp + 1e-9: bp = pr; best = "%d,%d" % [q, c]
	if b.is_empty(): return best
	var pt2 := _ptrue(st, i, int(b[0]), int(b[1]))
	# doubt when the claim is unlikely and our best raise is no safer
	if best == "" or (pt2 < 0.45 and bp < 0.55) or pt2 < 0.3: return "doubt"
	return best

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		var p: Dictionary = st.players[i]
		sc.append(float(p.out) if int(p.out) > 0 else 1000.0 + float(int(p.chips) + int(p.slots)))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.out) > 0: return "out"
	return "%d chips, %d slots" % [int(p.chips), int(p.slots)] + ("  |  claimed" if int(st.claimer) == i else "")

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Round %d" % int(st.round)]
	var b: Array = st.claim
	info.append("Claim: " + ("none yet" if b.is_empty() else "at least %d %s, by %s" % [int(b[0]), COLS[int(b[1])], st.players[int(st.claimer)].name]))
	if st.phase == "duel": info.append("Duel: %s doubts %s, pot %d" % [st.players[int(st.duel.d)].name, st.players[int(st.duel.c)].name, int(st.duel.pot)])
	info.append("Cards on the table: %d" % _total(st))
	var mc: Array = []
	if me >= 0:
		mc = st.players[me].cards
		var cnt: Dictionary = {}
		for c in mc: cnt[int(c)] = int(cnt.get(int(c), 0)) + 1
		var parts: Array = []
		for c in 6:
			if cnt.has(c): parts.append("%d %s" % [cnt[c], "wild" if c == 5 else COLS[c]])
		info.insert(1, "Your cards (only you see them): " + (", ".join(parts) if not parts.is_empty() else "none"))
	# opponents: a plate with name, chips and slots, and one face-down card per slot
	var oi: int = 0
	var turn_i: int = int(st.turn)
	for j in st.players.size():
		if j == me: continue
		var p: Dictionary = st.players[j]
		var x: float = -0.84 + 0.28 * oi
		var out: bool = int(p.out) != 0
		var col := "3a1d5c" if not out else "241a2e"
		if j == turn_i and not st.over: col = "6b4a14"
		C.append({"x": x, "z": -0.56, "w": 0.26, "d": 0.1, "h": 0.01, "col": col, "txt": "%s  %dc" % [p.name, int(p.chips)] if not out else "%s  out" % p.name, "act": "", "sel": ""})
		if not out:
			for k in int(p.slots):
				C.append({"x": x - 0.104 + 0.052 * k, "z": -0.44, "w": 0.05, "d": 0.075, "h": 0.004, "col": "f0ece0", "txt": "?", "down": true, "act": "", "sel": ""})
		oi += 1
	# the claim on the table: a coloured card with the count, and the words beside it
	if not b.is_empty():
		C.append({"x": -0.62, "z": -0.2, "w": 0.13, "d": 0.18, "h": 0.02, "col": HEX[int(b[1])], "txt": str(int(b[0])), "act": "", "sel": ""})
		C.append({"x": 0.05, "z": -0.2, "w": 0.95, "d": 0.12, "h": 0.01, "col": "2a1646", "txt": "%s claims at least %d %s" % [st.players[int(st.claimer)].name, int(b[0]), COLS[int(b[1])]], "act": "", "sel": ""})
	else:
		C.append({"x": 0.0, "z": -0.2, "w": 1.2, "d": 0.12, "h": 0.01, "col": "2a1646", "txt": "No claim yet. %s opens." % st.players[turn_i].name, "act": "", "sel": ""})
	var line := ""
	if st.phase == "duel":
		line = "Duel: %s doubts %s, pot %d" % [st.players[int(st.duel.d)].name, st.players[int(st.duel.c)].name, int(st.duel.pot)]
	elif not (st.shown as Dictionary).is_empty():
		var sh: Dictionary = st.shown
		line = "Last call: %d %s claimed, %d there" % [int(sh.claim[0]), COLS[int(sh.claim[1])], int(sh.cnt)]
	else:
		line = "%d cards on the table" % _total(st)
	C.append({"x": 0.0, "z": -0.06, "w": 1.2, "d": 0.08, "h": 0.01, "col": "1f1236", "txt": line, "act": "", "sel": ""})
	# your controls
	if me >= 0 and not st.over and turn_i == me:
		if st.phase == "duel":
			C.append({"x": -0.3, "z": 0.1, "w": 0.26, "d": 0.11, "h": 0.01, "col": "239b56", "txt": "Call", "act": "Call"})
			if _wealth(st.players[me]) > 0:
				C.append({"x": 0.0, "z": 0.1, "w": 0.26, "d": 0.11, "h": 0.01, "col": "d4ac0d", "txt": "Raise 1", "act": "Raise 1"})
			if me == int(st.claimer):
				C.append({"x": 0.3, "z": 0.1, "w": 0.26, "d": 0.11, "h": 0.01, "col": "b03a2e", "txt": "Fold", "act": "Fold"})
		elif sel.size() == 1:
			for c in 5:
				C.append({"x": -0.5 + 0.25 * c, "z": 0.12, "w": 0.22, "d": 0.12, "h": 0.012, "col": HEX[c], "txt": COLS[c], "act": "", "sel": COLS[c]})
		else:
			if not b.is_empty():
				C.append({"x": -0.78, "z": 0.1, "w": 0.2, "d": 0.11, "h": 0.01, "col": "b03a2e", "txt": "Doubt", "act": "Doubt"})
			var q0: int = 1 if b.is_empty() else int(b[0]) + 1
			var k := 0
			for q in range(q0, _total(st) + 1):
				C.append({"x": -0.5 + 0.072 * (k % 14), "z": 0.06 + 0.1 * int(k / 14), "w": 0.062, "d": 0.085, "h": 0.012, "col": "5a3a8c", "txt": str(q), "act": "At least %d" % q})
				k += 1
	# your hand, face up, big
	if me >= 0:
		C.append({"x": -0.72, "z": 0.5, "w": 0.3, "d": 0.1, "h": 0.01, "col": "1b3a28", "txt": "You  %dc  %ds" % [int(st.players[me].chips), int(st.players[me].slots)], "act": "", "sel": ""})
		for k in mc.size():
			C.append({"x": -0.3 + 0.17 * k, "z": 0.58, "w": 0.14, "d": 0.2, "h": 0.004, "col": HEX[int(mc[k])], "txt": "W" if int(mc[k]) == 5 else str(COLS[int(mc[k])]).substr(0, 1).to_upper(), "act": ""})
	return {"cells": C, "info": info}
