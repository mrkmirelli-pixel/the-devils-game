extends RefCounted
## S3 day 3 main match: Gem Black Market (보석 암시장).
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Gem Black Market"
const INTRO := ["Gem Black Market.", "Swap your hidden card toward the gems the buyers want. Your final score is multiplied by a manitto you do not know."]
const RULES := [
	"Thirteen cards are used at a table of nine: diamond 5 and 6, gold 4 and 5, silver 2, 3 and 4, bronze 1, 1, 2 and 2, and bombs of -6 and -4. Three buyer slots and a bin take the four cards left after the deal. A table smaller than nine drops the lowest gems first, one per missing seat; both bombs, both diamonds and both golds always stay.",
	"A draw sets the base order. The first player of round 1 is decided by a sealed Piece auction; losers get their Pieces back, and tied top bids rebid. Later first players are whoever holds the -6 bomb, or the -4 if no one holds the -6, or the same first player if no bomb is held. Play order starts at the first player and follows the base order.",
	"Each of the three rounds, the dealer shuffles and deals one card face down from the first player, then fills the three buyer slots and the bin. You look at your card at the deal, and afterwards only on your own turn. There are two compulsory swap laps, first in order and then in reverse, with three minutes each. You must swap with another player's card, a buyer card or the bin. A bomb in your hand may only be swapped with another player. If another player takes your bomb on their turn, you score 3 at once.",
	"Once per game you may spend 1 Piece, on your swap turn, to look at one buyer card or the bin. After both laps every card is revealed. A gem whose kind sits in the buyer slots scores its number, times how many buyer cards are of that kind. Scoring with a diamond also earns 1 Piece. A bomb subtracts its number. Scores are shown after each round.",
	"Before the game a one-way manitto cycle is drawn. In the dealer room you learn whose manitto you are (whose score you will multiply), but not who your own manitto is. Your final score is your points times your manitto's points. Ties go to the higher score before multiplying, then to whoever swapped earlier in round 3's second lap. A final score of 1 or more earns 1 Piece, and 10 or more earns 2. Players start with 3 Pieces as a season-holding stand-in. After four tied auctions a seeded draw among the tied seats takes first place; the show did not print a cap.",
]

# Bronze, silver, gold, diamond, then bombs. Lowest gems are trimmed first at short tables.
const DECK := [101, 101, 102, 102, 202, 203, 204, 304, 305, 405, 406, 904, 906]

static func _kind(c: int) -> int:
	return int(c / 100)

static func _val(c: int) -> int:
	return int(c % 100)

static func _is_bomb(c: int) -> bool:
	return c >= 900

static func _lab(c: int) -> String:
	if c < 0:
		return "?"
	if _is_bomb(c):
		return "Bomb -%d" % _val(c)
	var kn := {1: "Bronze", 2: "Silver", 3: "Gold", 4: "Diamond"}
	return "%s %d" % [str(kn.get(_kind(c), "?")), _val(c)]

static func _pts(card: int, buyers: Array) -> int:
	if _is_bomb(card):
		return -_val(card)
	var k := 0
	for b in buyers:
		if int(b) >= 0 and _kind(int(b)) == _kind(card):
			k += 1
	return _val(card) * k

static func _deck_for(nplay: int) -> Array:
	var d: Array = DECK.duplicate()
	var drop: int = maxi(0, 9 - nplay)
	# Drop the lowest gems (front of DECK); never the last six (golds, diamonds, bombs).
	var i := 0
	while drop > 0 and i < d.size() - 6:
		d.remove_at(i)
		drop -= 1
	return d

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({
			"name": names[i], "pieces": 3, "score": 0, "final": 0,
			"card": -1, "mate": -1, "client": -1, "peeked": false,
			"seen": {}, "bid": -1, "in": false,
		})
	var st := {
		"n": n, "players": P, "over": false,
		"rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "clock": 0, "out": [],
		"play": [], "first": -1, "fwd": [],
		"round": 0, "lap": 0, "idx": 0,
		"phase": "auction", "pool": [], "ties": 0,
		"buyers": [-1, -1, -1], "bin": -1, "log": [],
		"r3_fwd": [],
	}
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var nplay: int = mini(n, 9)
	for j in nplay:
		var s: int = int(order[j])
		st.players[s].in = true
		st.play.append(s)
	for j in range(nplay, n):
		st.out.append(int(order[j]))
	# Base order is a seeded shuffle of the living seats, not raw index.
	var R := XRng.new(hash([seed_v, 23]))
	XRng.shuffle(st.play, R)
	# One-way manitto cycle on a second shuffle.
	var cyc: Array = st.play.duplicate()
	XRng.shuffle(cyc, XRng.new(hash([seed_v, 29])))
	var m: int = cyc.size()
	for k in m:
		var a: int = int(cyc[k])
		var b: int = int(cyc[(k + 1) % m])
		st.players[a].mate = b
		st.players[b].client = a
	st.pool = st.play.duplicate()
	return st

static func _seq(st: Dictionary) -> Array:
	var fwd: Array = st.fwd
	if int(st.lap) == 0:
		return fwd
	var rev: Array = fwd.duplicate()
	rev.reverse()
	return rev

static func _actor(st: Dictionary) -> int:
	var seq: Array = _seq(st)
	if seq.is_empty() or int(st.idx) < 0 or int(st.idx) >= seq.size():
		return -1
	return int(seq[int(st.idx)])

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	if str(st.phase) == "auction":
		var U: Array = []
		for s in st.pool:
			if int(st.players[int(s)].bid) < 0:
				U.append(int(s))
		return U
	if str(st.phase) == "swap":
		var a: int = _actor(st)
		return [a] if a >= 0 else []
	return []

static func _swap_moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var bomb := _is_bomb(int(st.players[i].card))
	if not bomb:
		for k in 3:
			M.append({"id": "s:b:%d" % k, "parts": ["Buyer %d" % (k + 1)]})
		M.append({"id": "s:bin", "parts": ["Bin"]})
	for s in st.play:
		if int(s) == i:
			continue
		M.append({"id": "s:p:%d" % int(s), "parts": [str(st.players[int(s)].name)]})
	return M

static func moves(st: Dictionary, i: int) -> Array:
	if st.over or not bool(st.players[i].in):
		return []
	var M: Array = []
	if str(st.phase) == "auction" and (st.pool as Array).has(i) and int(st.players[i].bid) < 0:
		for b in range(0, int(st.players[i].pieces) + 1):
			M.append({"id": "a:%d" % b, "parts": ["Bid %d" % b]})
		return M
	if str(st.phase) == "swap" and i == _actor(st):
		if not bool(st.players[i].peeked) and int(st.players[i].pieces) >= 1:
			for k in 3:
				M.append({"id": "k:b:%d" % k, "parts": ["Look at buyer %d" % (k + 1)]})
			M.append({"id": "k:bin", "parts": ["Look at the bin"]})
		M.append_array(_swap_moves(st, i))
		return M
	return M

static func _see(st: Dictionary, i: int, loc: String, card: int) -> void:
	var seen: Dictionary = st.players[i].seen
	seen[loc] = card
	st.players[i].seen = seen

static func _card_at(st: Dictionary, loc: String) -> int:
	if loc == "bin":
		return int(st.bin)
	if loc.begins_with("b:"):
		return int(st.buyers[int(loc.get_slice(":", 1))])
	if loc.begins_with("p:"):
		return int(st.players[int(loc.get_slice(":", 1))].card)
	return -1

static func _set_at(st: Dictionary, loc: String, card: int) -> void:
	if loc == "bin":
		st.bin = card
	elif loc.begins_with("b:"):
		st.buyers[int(loc.get_slice(":", 1))] = card
	elif loc.begins_with("p:"):
		st.players[int(loc.get_slice(":", 1))].card = card

static func _own_loc(i: int) -> String:
	return "p:%d" % i

static func _deal(st: Dictionary) -> void:
	st.clock = int(st.clock) + 1
	var nplay: int = (st.play as Array).size()
	var d: Array = _deck_for(nplay)
	XRng.shuffle(d, XRng.new(hash([int(st.seed), int(st.round), int(st.clock), 31])))
	var first: int = int(st.first)
	# Forward order starts at the first player and follows the fixed base circle.
	var base: Array = st.play
	var start := 0
	for j in base.size():
		if int(base[j]) == first:
			start = j
			break
	var fwd: Array = []
	for j in base.size():
		fwd.append(int(base[(start + j) % base.size()]))
	st.fwd = fwd
	for j in fwd.size():
		var s: int = int(fwd[j])
		st.players[s].card = int(d[j])
		st.players[s].seen = {}
		_see(st, s, _own_loc(s), int(d[j]))
	st.buyers = [int(d[nplay]), int(d[nplay + 1]), int(d[nplay + 2])]
	st.bin = int(d[nplay + 3])
	st.lap = 0
	st.idx = 0
	st.phase = "swap"
	if int(st.round) == 3:
		st.r3_fwd = fwd.duplicate()

static func _resolve_auction(st: Dictionary, lines: Array) -> void:
	var pool: Array = st.pool
	var top := -1
	for s in pool:
		top = maxi(top, int(st.players[int(s)].bid))
	var tied: Array = []
	for s in pool:
		if int(st.players[int(s)].bid) == top:
			tied.append(int(s))
	if tied.size() == 1 or int(st.ties) >= 4:
		var who: int = int(tied[0])
		if tied.size() > 1:
			tied.sort_custom(func(a, b): return hash([int(st.seed), TG.rot(st, a), 41]) < hash([int(st.seed), TG.rot(st, b), 41]))
			who = int(tied[0])
			lines.append("The auction was tied four times. A seeded draw gives the first seat to %s." % st.players[who].name)
		else:
			lines.append("%s wins the auction with %d." % [st.players[who].name, top])
		if top > 0 and tied.size() == 1:
			st.players[who].pieces = int(st.players[who].pieces) - top
		st.first = who
		st.round = 1
		st.ties = 0
		st.pool = []
		for s in st.play:
			st.players[int(s)].bid = -1
		_deal(st)
		return
	st.ties = int(st.ties) + 1
	st.pool = tied
	for s in st.play:
		st.players[int(s)].bid = -1
	lines.append("Tied auction at %d. The tied seats rebid." % top)

static func _advance(st: Dictionary, lines: Array) -> void:
	st.idx = int(st.idx) + 1
	var seq: Array = _seq(st)
	if int(st.idx) < seq.size():
		return
	if int(st.lap) == 0:
		st.lap = 1
		st.idx = 0
		lines.append("Reverse swap lap.")
		return
	_score_round(st, lines)
	if int(st.round) >= 3:
		_finish(st, lines)
		return
	st.round = int(st.round) + 1
	_deal(st)
	lines.append("Round %d. %s goes first." % [int(st.round), st.players[int(st.first)].name])

static func _score_round(st: Dictionary, lines: Array) -> void:
	var buyers: Array = st.buyers
	var hold_m6 := -1
	var hold_m4 := -1
	for s in st.play:
		var i: int = int(s)
		var c: int = int(st.players[i].card)
		var got: int = _pts(c, buyers)
		st.players[i].score = int(st.players[i].score) + got
		if not _is_bomb(c) and _kind(c) == 4 and got > 0:
			st.players[i].pieces = int(st.players[i].pieces) + 1
			lines.append("%s scores %d with %s and gains 1 Piece." % [st.players[i].name, got, _lab(c)])
		else:
			lines.append("%s scores %d with %s." % [st.players[i].name, got, _lab(c)])
		# Everyone now sees every card.
		_see(st, i, _own_loc(i), c)
		for k in 3:
			_see(st, i, "b:%d" % k, int(buyers[k]))
		_see(st, i, "bin", int(st.bin))
		for t in st.play:
			_see(st, i, _own_loc(int(t)), int(st.players[int(t)].card))
		if c == 906:
			hold_m6 = i
		elif c == 904:
			hold_m4 = i
	if hold_m6 >= 0:
		st.first = hold_m6
	elif hold_m4 >= 0:
		st.first = hold_m4

static func _finish(st: Dictionary, lines: Array) -> void:
	for s in st.play:
		var i: int = int(s)
		var mate: int = int(st.players[i].mate)
		var raw: int = int(st.players[i].score)
		var prod: int = raw * int(st.players[mate].score)
		st.players[i].final = prod
		var prize := 0
		if prod >= 10:
			prize = 2
		elif prod >= 1:
			prize = 1
		st.players[i].pieces = int(st.players[i].pieces) + prize
		lines.append("%s finishes at %d times %d, final %d." % [st.players[i].name, raw, int(st.players[mate].score), prod])
	st.over = true
	st.phase = "done"

static func _do_swap(st: Dictionary, i: int, loc: String, lines: Array) -> void:
	var mine: int = int(st.players[i].card)
	var theirs: int = _card_at(st, loc)
	var my_loc: String = _own_loc(i)
	_set_at(st, my_loc, theirs)
	_set_at(st, loc, mine)
	_see(st, i, my_loc, theirs)
	_see(st, i, loc, mine)
	if loc.begins_with("p:"):
		var j: int = int(loc.get_slice(":", 1))
		_see(st, j, _own_loc(j), mine)
		_see(st, j, my_loc, theirs)
		# Another player took this seat's bomb on their turn.
		if _is_bomb(theirs):
			st.players[j].score = int(st.players[j].score) + 3
			lines.append("%s takes %s's bomb. %s scores 3." % [st.players[i].name, st.players[j].name, st.players[j].name])
		lines.append("%s swaps with %s." % [st.players[i].name, st.players[j].name])
	elif loc == "bin":
		lines.append("%s swaps with the bin." % st.players[i].name)
	else:
		lines.append("%s swaps with buyer %s." % [st.players[i].name, loc.get_slice(":", 1)])

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if st.over:
		return lines
	if str(st.phase) == "auction":
		for i in mv.keys():
			var id: String = str(mv[i])
			if not id.begins_with("a:"):
				continue
			if not (st.pool as Array).has(int(i)):
				continue
			if int(st.players[int(i)].bid) >= 0:
				continue
			var b: int = int(id.get_slice(":", 1))
			b = clampi(b, 0, int(st.players[int(i)].pieces))
			st.players[int(i)].bid = b
		var waiting := false
		for s in st.pool:
			if int(st.players[int(s)].bid) < 0:
				waiting = true
				break
		if not waiting:
			_resolve_auction(st, lines)
		return lines
	# Swap (or peek) for the current actor only.
	var i: int = _actor(st)
	if i < 0 or not mv.has(i):
		return lines
	var id2: String = str(mv[i])
	if id2.begins_with("k:") and not bool(st.players[i].peeked) and int(st.players[i].pieces) >= 1:
		var loc: String = id2.substr(2)
		if loc == "bin" or loc.begins_with("b:"):
			st.players[i].pieces = int(st.players[i].pieces) - 1
			st.players[i].peeked = true
			_see(st, i, loc, _card_at(st, loc))
			lines.append("%s spends 1 Piece to look at a board card." % st.players[i].name)
			return lines
	if id2.begins_with("s:"):
		var loc2: String = id2.substr(2)
		var legal := false
		for m in _swap_moves(st, i):
			if str(m.id) == id2:
				legal = true
				break
		if legal:
			_do_swap(st, i, loc2, lines)
			_advance(st, lines)
	return lines

static func _known(st: Dictionary, i: int, loc: String) -> int:
	var seen: Dictionary = st.players[i].seen
	if seen.has(loc):
		return int(seen[loc])
	return -1

static func _later(st: Dictionary, i: int) -> Array:
	# Seats who still swap after i in the rest of this round (this lap and, if any, the reverse lap).
	var out: Array = []
	var seq: Array = _seq(st)
	for k in range(int(st.idx) + 1, seq.size()):
		out.append(int(seq[k]))
	if int(st.lap) == 0:
		var rev: Array = (st.fwd as Array).duplicate()
		rev.reverse()
		for s in rev:
			if int(s) != i and not out.has(int(s)):
				out.append(int(s))
		# i themselves will also act again in the reverse lap, but that is not "someone else".
	return out

static func _eval_hold(st: Dictionary, i: int, card: int, buyers: Array) -> int:
	# Integer estimate of points for holding `card` against the (maybe partly known) buyers.
	var k := 0
	var unk := 0
	for b in buyers:
		if int(b) < 0:
			unk += 1
		elif _kind(int(b)) == _kind(card) and not _is_bomb(card):
			k += 1
	if _is_bomb(card):
		var pen: int = -_val(card) * 10
		if (_later(st, i) as Array).is_empty() and int(st.lap) == 1:
			pen -= 40
		return pen
	return _val(card) * k * 10 + _val(card) * unk * 3

static func _buyers_after(st: Dictionary, i: int, loc: String) -> Array:
	var buyers: Array = []
	for k in 3:
		buyers.append(_known(st, i, "b:%d" % k))
	if loc.begins_with("b:"):
		# I put my card into that slot; I know it.
		buyers[int(loc.get_slice(":", 1))] = int(st.players[i].card)
	return buyers

static func _eval_swap(st: Dictionary, i: int, loc: String) -> int:
	var mine: int = int(st.players[i].card)
	var getc: int = _known(st, i, loc)
	var buyers: Array = _buyers_after(st, i, loc)
	var sc: int = 0
	if getc < 0:
		# Unknown take: slight curiosity bonus, plus a modest expected hold.
		sc += 8
		sc += 6 if loc.begins_with("b:") or loc == "bin" else 3
	else:
		sc += _eval_hold(st, i, getc, buyers)
	# What we give away matters for the client, and for a bomb penalty they may not be able to pass.
	var client: int = int(st.players[i].client)
	if loc == _own_loc(client):
		if _is_bomb(mine):
			if not (_later(st, i) as Array).has(client) and int(st.lap) == 1:
				sc -= 50
			else:
				sc -= 8
		else:
			sc += _eval_hold(st, i, mine, buyers) / 3
	# Prefer passing a bomb to someone who can still move, and who is not the client.
	if _is_bomb(mine) and loc.begins_with("p:"):
		var j: int = int(loc.get_slice(":", 1))
		if (_later(st, i) as Array).has(j):
			sc += 20
		if j == client:
			sc -= 12
		sc += clampi(int(st.players[j].score), -8, 16)
	# Last lap: do not take a known bomb if a safer loc exists (handled by comparing scores).
	return sc

static func bot(st: Dictionary, i: int) -> String:
	if st.over or not bool(st.players[i].in):
		return "a:0"
	if str(st.phase) == "auction":
		var tok: int = int(st.players[i].pieces)
		if tok <= 0:
			return "a:0"
		# Seeded 0 or 1; first seat is useful (last swap of the reverse lap).
		var h: int = posmod(hash([int(st.seed), TG.rot(st, i), int(st.ties), 55]), 4)
		var want := 1 if h == 0 and tok >= 2 else 0
		if int(st.ties) >= 2 and h <= 1 and tok >= 1:
			want = 1
		return "a:%d" % want
	# Peek once if a board card is still unknown and we can afford it.
	if not bool(st.players[i].peeked) and int(st.players[i].pieces) >= 1:
		for loc in ["b:0", "b:1", "b:2", "bin"]:
			if _known(st, i, loc) < 0:
				return "k:%s" % loc
	var M: Array = _swap_moves(st, i)
	if M.is_empty():
		return "s:bin"
	var best: String = str(M[0].id)
	var best_sc := -99999
	for m in M:
		var loc: String = str(m.id).substr(2)
		var sc: int = _eval_swap(st, i, loc)
		# Tiny seeded jitter so two equal seats do not always pick the same target.
		sc += posmod(hash([int(st.seed), TG.rot(st, i), int(st.round), int(st.lap), loc, 71]), 3)
		if sc > best_sc:
			best_sc = sc
			best = str(m.id)
	return best

static func _r3_prio(st: Dictionary, i: int) -> int:
	# Earlier in round 3's reverse lap ranks higher. Missing seats (sit-outs) get 0.
	var fwd: Array = st.r3_fwd
	if fwd.is_empty():
		return 0
	var n: int = fwd.size()
	for j in n:
		if int(fwd[j]) == i:
			# Forward index j is farther from the first player as j grows; they go earlier in reverse.
			return j + 1
	return 0

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n):
		if not bool(st.players[i].in):
			sc.append(-100000.0)
			continue
		var fin := 0
		if st.over:
			fin = int(st.players[i].final)
		else:
			var mate: int = int(st.players[i].mate)
			fin = int(st.players[i].score) * int(st.players[mate].score)
		# Official order: final, then raw score, then earlier reverse-lap seat in round 3.
		sc.append(float(fin) * 1000.0 + float(st.players[i].score) * 10.0 + float(_r3_prio(st, i)))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if not bool(p.in):
		return "%s  sits out.  %d Pieces" % [p.name, int(p.pieces)]
	var client: int = int(p.client)
	var who: String = st.players[client].name if client >= 0 else "?"
	var fin := ""
	if st.over:
		fin = "  final %d" % int(p.final)
	return "%s  %d pts  %d Pieces  manitto of %s%s" % [p.name, int(p.score), int(p.pieces), who, fin]

static func _gcell(c: int) -> Dictionary:
	# glyph fields for a known card, empty for unknown
	if c < 0:
		return {}
	return {"gl": "gem", "gt": "%d:%d" % [9 if _is_bomb(c) else _kind(c), _val(c)]}

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var auction: bool = str(st.phase) == "auction"
	var my_turn: bool = me >= 0 and not (moves(st, me) as Array).is_empty()
	# Top row: three buyer cards and the bin, gems shown once you know them.
	C.append({"x": -0.5, "z": -0.74, "w": 0.5, "d": 0.08, "h": 0.01, "col": "3a2a0c", "txt": "BUYERS", "act": "", "sel": ""})
	var slots: Array = ["b:0", "b:1", "b:2", "bin"]
	for k in 4:
		var loc: String = slots[k]
		var known: int = _known(st, me, loc) if me >= 0 else -1
		if st.over:
			known = int(st.bin) if k == 3 else int(st.buyers[k])
		var cell: Dictionary = {"x": -0.75 + float(k) * 0.25 + (0.1 if k == 3 else 0.0), "z": -0.5, "w": 0.2, "d": 0.28, "h": 0.02, "col": "3a4a3a" if k < 3 else "3a3a3a", "txt": "Buyer %d" % (k + 1) if k < 3 else "Bin", "act": ("s:%s" % loc) if not auction else "", "sel": ""}
		if known >= 0:
			cell.merge(_gcell(known))
			cell.col = "efe6d2"
		else:
			cell.down = true
			cell.txt = "?"
		C.append(cell)
		if my_turn and not auction and not bool(st.players[me].peeked) and int(st.players[me].pieces) >= 1 and known < 0 and not st.over:
			C.append({"x": -0.75 + float(k) * 0.25 + (0.1 if k == 3 else 0.0), "z": -0.27, "w": 0.2, "d": 0.07, "h": 0.01, "col": "5a4a22", "txt": "Look 1P", "act": "k:%s" % loc, "sel": ""})
	# Status banner.
	var bn: String = "Sealed auction for the first seat" if auction else "Round %d of 3, %s lap" % [int(st.round), "forward" if int(st.lap) == 0 else "reverse"]
	C.append({"x": 0.55, "z": -0.74, "w": 0.7, "d": 0.08, "h": 0.01, "col": "3a2a0c", "txt": bn, "act": "", "sel": ""})
	# Players in a row with name pills; your own card is face up.
	var nplay: int = (st.play as Array).size()
	var per: int = mini(nplay, 9)
	var sx: float = minf(0.215, 1.9 / float(maxi(per, 1)))
	var x0: float = -float(per - 1) * sx * 0.5 + 0.1
	for j in nplay:
		var s: int = int(st.play[j])
		var known2: int = _known(st, me, _own_loc(s)) if me >= 0 else -1
		if st.over or s == me:
			known2 = int(st.players[s].card)
		var px: float = x0 + float(j) * sx
		var cc: Dictionary = {"x": px, "z": 0.06, "w": minf(0.19, sx - 0.02), "d": 0.27, "h": 0.02, "col": "efe6d2", "txt": "?", "act": "s:p:%d" % s if not auction else "", "sel": "", "mine": s == me}
		if known2 >= 0:
			cc.merge(_gcell(known2))
			cc.txt = _lab(known2).get_slice(" ", 0) if not _is_bomb(known2) else "Bomb"
		else:
			cc.down = true
			cc.col = "4a3a62"
		C.append(cc)
		var pc: Array = ["8b1e1e" if s == me else "2a2a2a"]
		C.append({"x": px, "z": 0.27, "w": minf(0.19, sx - 0.02), "d": 0.07, "h": 0.01, "col": pc[0], "txt": str(st.players[s].name), "act": "", "sel": ""})
		C.append({"x": px, "z": 0.35, "w": minf(0.19, sx - 0.02), "d": 0.06, "h": 0.01, "col": "1b3a28", "txt": "%d pts, %dP" % [int(st.players[s].score), int(st.players[s].pieces)], "act": "", "sel": ""})
	# Auction bid coins, one per amount you can afford.
	if auction and me >= 0 and (st.pool as Array).has(me) and int(st.players[me].bid) < 0:
		var mp: int = int(st.players[me].pieces)
		C.append({"x": -0.55, "z": 0.58, "w": 0.5, "d": 0.07, "h": 0.01, "col": "3a2a0c", "txt": "Your sealed bid in Pieces", "act": "", "sel": ""})
		for b in range(0, mp + 1):
			C.append({"x": -0.2 + float(b) * 0.1, "z": 0.58, "w": 0.075, "d": 0.075, "h": 0.04, "col": "b8902f", "txt": str(b), "act": "a:%d" % b, "sel": ""})
	if auction:
		info.append("Sealed auction for the first seat.")
	else:
		info.append("Round %d, %s lap." % [int(st.round), "forward" if int(st.lap) == 0 else "reverse"])
	if st.over:
		info.append("Over")
	for i in int(st.n):
		info.append(seat_info(st, i))
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, _i: int) -> float:
	return 30.0 if str(st.phase) == "auction" else 180.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)
