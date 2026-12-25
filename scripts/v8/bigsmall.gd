extends RefCounted
## S2 final game 1: Big Small (빅 스몰). One player duels a dealer card; the other
## bets whether the played card will be bigger or smaller.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Big or Small"
const INTRO := ["Big or Small.", "One of you duels the dealer's card. The other bets whether that card will be bigger or smaller."]
const RULES := [
	"Each player holds cards 0 to 10 and ten chips. The dealer holds a set of 1 to 9 for each player. Each round one player is the duellist and the other the bettor. The dealer shuffles the duellist's remaining dealer cards and turns one up. The duellist then plays one card face down. The bettor, without seeing it, bets a stake on Big (the duellist's card is higher) or Small (it is lower).",
	"If the duellist is higher, they take chips from the opponent equal to the difference. A correct bet doubles the stake (the bettor takes that many chips from the opponent). A wrong bet loses the stake. A tie with the dealer returns the stake and pays nothing on the duel. Used cards are discarded.",
	"Roles alternate. The player with more Pieces chooses who duels in round 1; a tie uses the seed rotation. The game ends after 18 rounds, or as soon as one player has no chips. More chips wins. The dealer has only 1-9, so a 0 always loses the duel and a 10 always wins it.",
	"As a table game, seats form tables of two; leftover seats sit out. The unique table winner takes 3 Pieces. Players start with 3 Pieces as a season-holding stand-in. How roles change was not printed; we alternate, which is the natural reading.",
]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "pieces": 3, "chips": 0, "hand": [], "dealer": []})
	var st := {
		"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "tables": [], "out": [], "clock": 0,
	}
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var k := 0
	var tid := 0
	while k + 2 <= n:
		var a: int = int(order[k])
		var b: int = int(order[k + 1])
		for s in [a, b]:
			st.players[s].chips = 10
			st.players[s].hand = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
			st.players[s].dealer = [1, 2, 3, 4, 5, 6, 7, 8, 9]
		var first: int = a
		if int(st.players[a].pieces) != int(st.players[b].pieces):
			first = a if int(st.players[a].pieces) > int(st.players[b].pieces) else b
		# Tied Pieces: the lower rotation is treated as having chosen to duel first.
		var T := {
			"id": tid, "seats": [a, b], "round": 0, "duel": first, "up": -1,
			"play": {a: -1, b: -1}, "bet": {a: "", b: ""}, "stake": {a: -1, b: -1},
			"phase": "play", "done": false,
		}
		_turn_up(st, T)
		st.tables.append(T)
		k += 2
		tid += 1
	for j in range(k, n):
		st.out.append(int(order[j]))
	if (st.tables as Array).is_empty():
		st.over = true
	return st

static func _table_of(st: Dictionary, i: int) -> int:
	for t in (st.tables as Array).size():
		if (st.tables[t].seats as Array).has(i):
			return t
	return -1

static func _other(T: Dictionary, i: int) -> int:
	return int(T.seats[0]) if int(T.seats[1]) == i else int(T.seats[1])

static func _turn_up(st: Dictionary, T: Dictionary) -> void:
	var d: int = int(T.duel)
	var deck: Array = st.players[d].dealer
	st.clock = int(st.clock) + 1
	var R := XRng.new(hash([int(st.seed), int(T.id), int(T.round), int(st.clock), 13]))
	var idx: int = R.pick_i(deck.size())
	T.up = int(deck[idx])
	deck.remove_at(idx)
	T.play[d] = -1
	var b: int = _other(T, d)
	T.bet[b] = ""
	T.stake[b] = -1
	T.phase = "play"

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	var U: Array = []
	for T in st.tables:
		if bool(T.done):
			continue
		var d: int = int(T.duel)
		var b: int = _other(T, d)
		if int(T.play[d]) < 0:
			U.append(d)
		if str(T.bet[b]) == "":
			U.append(b)
	return U

static func moves(st: Dictionary, i: int) -> Array:
	var t: int = _table_of(st, i)
	if t < 0 or st.over:
		return []
	var T: Dictionary = st.tables[t]
	var M: Array = []
	if i == int(T.duel) and int(T.play[i]) < 0:
		var hand: Array = st.players[i].hand.duplicate()
		hand.sort()
		for c in hand:
			M.append({"id": "c:%d" % int(c), "parts": ["Play %d" % int(c)]})
		return M
	if i != int(T.duel) and str(T.bet[i]) == "":
		var chips: int = int(st.players[i].chips)
		if chips <= 0:
			M.append({"id": "b:B:0", "parts": ["No chips to bet"]})
			return M
		for side in ["B", "S"]:
			var lab := "Big" if side == "B" else "Small"
			for k in range(1, chips + 1):
				M.append({"id": "b:%s:%d" % [side, k], "parts": [lab, str(k)]})
		return M
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if st.over:
		return lines
	for k in mv.keys():
		var i := int(k)
		var t: int = _table_of(st, i)
		if t < 0:
			continue
		var T: Dictionary = st.tables[t]
		if bool(T.done):
			continue
		var id: String = str(mv[k])
		if id.begins_with("c:") and i == int(T.duel) and int(T.play[i]) < 0:
			var c := int(id.substr(2))
			if (st.players[i].hand as Array).has(c):
				T.play[i] = c
		elif id.begins_with("b:") and i != int(T.duel) and str(T.bet[i]) == "":
			var p: PackedStringArray = id.split(":")
			if p.size() >= 3:
				T.bet[i] = str(p[1])
				T.stake[i] = int(p[2])
	for T2 in st.tables:
		if bool(T2.done):
			continue
		var d: int = int(T2.duel)
		var b: int = _other(T2, d)
		if int(T2.play[d]) >= 0 and str(T2.bet[b]) != "":
			_resolve(st, T2, lines)
	var all_done := true
	for T3 in st.tables:
		if not bool(T3.done):
			all_done = false
			break
	if all_done:
		st.over = true
	return lines

static func _pay(st: Dictionary, src: int, dst: int, n: int) -> int:
	var give: int = mini(n, int(st.players[src].chips))
	if give <= 0:
		return 0
	st.players[src].chips = int(st.players[src].chips) - give
	st.players[dst].chips = int(st.players[dst].chips) + give
	return give

static func _resolve(st: Dictionary, T: Dictionary, lines: Array) -> void:
	var d: int = int(T.duel)
	var b: int = _other(T, d)
	var card: int = int(T.play[d])
	var up: int = int(T.up)
	var stake: int = int(T.stake[b])
	var side: String = str(T.bet[b])
	(st.players[d].hand as Array).erase(card)
	var cmp := 0
	if card > up:
		cmp = 1
	elif card < up:
		cmp = -1
	var dpay := 0
	if cmp > 0:
		dpay = _pay(st, b, d, card - up)
	var btxt := "Big" if side == "B" else "Small"
	var bpay := 0
	var bres := "returned"
	if cmp == 0:
		bres = "returned (tie)"
	elif (side == "B" and cmp > 0) or (side == "S" and cmp < 0):
		bpay = _pay(st, d, b, stake)
		bres = "correct, takes %d" % bpay
	else:
		bpay = _pay(st, b, d, stake)
		bres = "wrong, pays %d" % bpay
	lines.append("Table %d, round %d: dealer %d, %s plays %d. %s bets %s %d, %s. Chips %s %d, %s %d." % [
		int(T.id) + 1, int(T.round) + 1, up, st.players[d].name, card, st.players[b].name, btxt, stake, bres,
		st.players[d].name, int(st.players[d].chips), st.players[b].name, int(st.players[b].chips),
	])
	if dpay > 0:
		lines.append("%s takes %d for the duel." % [st.players[d].name, dpay])
	T["last"] = "Last: dealer %d, %s %d. Bet %s %d, %s." % [up, st.players[d].name, card, btxt, stake, bres]
	if int(st.players[d].chips) <= 0 or int(st.players[b].chips) <= 0 or int(T.round) + 1 >= 18:
		_finish(st, T, lines)
		return
	T.round = int(T.round) + 1
	T.duel = b
	_turn_up(st, T)

static func _finish(st: Dictionary, T: Dictionary, lines: Array) -> void:
	var a: int = int(T.seats[0])
	var b: int = int(T.seats[1])
	var ca: int = int(st.players[a].chips)
	var cb: int = int(st.players[b].chips)
	if ca > cb:
		st.players[a].pieces = int(st.players[a].pieces) + 3
		lines.append("%s wins the table, %d chips to %d, and takes 3 Pieces." % [st.players[a].name, ca, cb])
	elif cb > ca:
		st.players[b].pieces = int(st.players[b].pieces) + 3
		lines.append("%s wins the table, %d chips to %d, and takes 3 Pieces." % [st.players[b].name, cb, ca])
	else:
		lines.append("Table %d is drawn, %d chips apiece." % [int(T.id) + 1, ca])
	T.done = true
	T.phase = "over"

static func bot(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "wait"
	var T: Dictionary = st.tables[t]
	if i == int(T.duel) and int(T.play[i]) < 0:
		return _bot_play(st, T, i)
	return _bot_bet(st, T, i)

static func _bot_play(st: Dictionary, T: Dictionary, i: int) -> String:
	var up: int = int(T.up)
	var opp: int = _other(T, i)
	var och: int = int(st.players[opp].chips)
	var hand: Array = st.players[i].hand.duplicate()
	hand.sort()
	# Smallest card that still wins, and that can bust the opponent if possible.
	var win: Array = []
	for c in hand:
		if int(c) > up:
			win.append(int(c))
	if not win.is_empty():
		var pick: int = int(win[0])
		for c in win:
			if int(c) - up >= och:
				pick = int(c)
				break
		return "c:%d" % pick
	# Cannot win: dump the lowest (0 if held).
	return "c:%d" % int(hand[0])

static func _bot_bet(st: Dictionary, T: Dictionary, i: int) -> String:
	var d: int = int(T.duel)
	var up: int = int(T.up)
	var hand: Array = st.players[d].hand
	var can := false
	for c in hand:
		if int(c) > up:
			can = true
			break
	# A Genius duellist wins whenever they can, so the bet follows that.
	var side := "B" if can else "S"
	var chips: int = int(st.players[i].chips)
	var och: int = int(st.players[d].chips)
	# Stake a modest amount; press when the read is forced (no winning card, or only big cards left).
	var stake: int = clampi(maxi(1, int(floor(float(chips) * 0.3))), 1, chips)
	if not can or _forced_win(hand, up):
		stake = clampi(maxi(stake, int(ceil(float(chips) * 0.5))), 1, mini(chips, maxi(1, och)))
	else:
		stake = mini(stake, chips)
	if stake < 1:
		stake = 1 if chips >= 1 else 0
	return "b:%s:%d" % [side, stake]

static func _forced_win(hand: Array, up: int) -> bool:
	# Every remaining card wins, or every remaining card loses: the bet is certain.
	var w := 0
	var l := 0
	for c in hand:
		if int(c) > up:
			w += 1
		elif int(c) < up:
			l += 1
	return (w == 0 and l == hand.size()) or (l == 0 and w == hand.size())

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		var sit: float = -10.0 if (st.out as Array).has(i) else 0.0
		sc.append(float(st.players[i].pieces) + float(st.players[i].chips) * 0.01 + sit)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "%s  sits out.  %d Pieces" % [st.players[i].name, int(st.players[i].pieces)]
	var T: Dictionary = st.tables[t]
	var role := "duellist" if i == int(T.duel) else "bettor"
	return "%s  %s  dealer %s  %d chips  hand %s  %d Pieces" % [
		st.players[i].name, role, (str(int(T.up)) if int(T.up) >= 0 else "-"),
		int(st.players[i].chips), _hand_lab(st.players[i].hand), int(st.players[i].pieces),
	]

static func _hand_lab(h: Array) -> String:
	var a: Array = h.duplicate()
	a.sort()
	return ",".join(a.map(func(x): return str(int(x))))

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	# Flat duel table: opponent on top, dealer card in the middle, you at the bottom with your hand and chips.
	var C: Array = []
	var info: Array = []
	var ti: int = _shown(st, me)
	for tj in (st.tables as Array).size():
		var Tj: Dictionary = st.tables[tj]
		var lab := "Table %d, round %d. Dealer %d." % [tj + 1, int(Tj.round) + 1, int(Tj.up)]
		if bool(Tj.done):
			lab = "Table %d over" % (tj + 1)
		info.append(lab)
	if not (st.tables as Array).is_empty():
		var T: Dictionary = st.tables[ti]
		var s_me: int = me if (me >= 0 and (T.seats as Array).has(me)) else int(T.seats[0])
		var s_op: int = _other(T, s_me)
		var duel: int = int(T.duel)
		var reveal: bool = bool(T.done)
		# round banner and last result
		C.append({"x": 0.55, "z": -0.66, "w": 0.7, "d": 0.12, "h": 0.01, "col": "3a2a0c", "txt": "Round %d of 18" % (int(T.round) + 1), "act": "", "sel": ""})
		C.append({"x": 0.68, "z": -0.12, "w": 0.42, "d": 0.3, "h": 0.01, "col": "1b3a28", "txt": str(T.get("last", "First round")), "act": "", "sel": ""})
		# dealer card, face up, with a label
		C.append({"x": -0.15, "z": -0.36, "w": 0.2, "d": 0.07, "h": 0.01, "col": "5a4a22", "txt": "DEALER", "act": "", "sel": ""})
		C.append({"x": -0.15, "z": -0.12, "w": 0.19, "d": 0.27, "h": 0.02, "col": "c4a574", "txt": str(int(T.up)), "act": "", "sel": "", "tip": "Dealer card %d" % int(T.up)})
		# both sides: name plate, chip rows, played card
		for q in 2:
			var s: int = s_op if q == 0 else s_me
			var top: bool = q == 0
			var pz: float = -0.66 if top else 0.3
			var ch: int = int(st.players[s].chips)
			var role := "duellist" if s == duel else "bettor"
			C.append({"x": -0.5, "z": pz, "w": 0.6, "d": 0.12, "h": 0.01, "col": "8b1e1e" if s == s_me else "2a2a2a", "txt": "%s, %s, %d chips" % [st.players[s].name, role, ch], "act": "", "sel": "", "mine": s == s_me})
			for k in mini(ch, 20):
				C.append({"x": -0.8 + (k % 10) * 0.066, "z": pz + 0.1 + int(k / 10) * 0.062, "w": 0.055, "d": 0.055, "h": 0.04, "col": "b8902f", "txt": "", "act": "", "sel": ""})
			var pc: int = int(T.play[s])
			var cx: float = -0.55 if top else 0.25
			if pc >= 0:
				var up_ok: bool = s == me or reveal
				C.append({"x": cx, "z": -0.12, "w": 0.17, "d": 0.25, "h": 0.02, "col": "f0ece0", "txt": str(pc) if up_ok else "?", "down": not up_ok, "act": "", "sel": "", "mine": s == me})
			elif s == duel and not reveal:
				C.append({"x": cx, "z": -0.12, "w": 0.17, "d": 0.25, "h": 0.01, "col": "1b3a28", "txt": "Choosing", "act": "", "sel": ""})
		# bet already placed
		var bt: int = s_op if s_op != duel else s_me
		if str(T.bet[bt]) != "":
			var who_me: bool = bt == me
			var btxt: String = ("%s %d" % ["BIG" if str(T.bet[bt]) == "B" else "SMALL", int(T.stake[bt])]) if who_me else "Bet placed"
			C.append({"x": 0.68, "z": 0.12, "w": 0.42, "d": 0.1, "h": 0.01, "col": "3a2a0c", "txt": btxt, "act": "", "sel": ""})
		# your controls
		if me >= 0 and (T.seats as Array).has(me) and not st.over and not reveal:
			if me != duel and str(T.bet[me]) == "" and int(st.players[me].chips) > 0:
				if sel.is_empty():
					C.append({"x": 0.35, "z": 0.34, "w": 0.3, "d": 0.14, "h": 0.01, "col": "8b1e1e", "txt": "BIG", "act": "Big"})
					C.append({"x": 0.7, "z": 0.34, "w": 0.3, "d": 0.14, "h": 0.01, "col": "1c4a7a", "txt": "SMALL", "act": "Small"})
				else:
					C.append({"x": 0.55, "z": 0.2, "w": 0.7, "d": 0.07, "h": 0.01, "col": "3a2a0c", "txt": "Stake on %s" % str(sel[0]), "act": "", "sel": ""})
					for k in int(st.players[me].chips):
						C.append({"x": -0.02 + (k % 10) * 0.095, "z": 0.3 + int(k / 10) * 0.095, "w": 0.085, "d": 0.085, "h": 0.04, "col": "b8902f", "txt": str(k + 1), "act": str(k + 1)})
		# your hand, face up
		if me >= 0 and (T.seats as Array).has(me):
			var hand: Array = st.players[me].hand.duplicate()
			hand.sort()
			var can: bool = me == duel and int(T.play[me]) < 0 and not st.over and not reveal
			for k in hand.size():
				var c := {"x": (float(k) - float(hand.size() - 1) * 0.5) * 0.17, "z": 0.67, "w": 0.15, "d": 0.21, "h": 0.02, "col": "f4efe2", "txt": str(int(hand[k])), "act": "", "sel": ""}
				if can:
					c.act = "c:%d" % int(hand[k])
				C.append(c)
	if st.over:
		info.append("Over")
	for i in st.n:
		if i == me or st.over:
			info.append(seat_info(st, i))
		else:
			var t: int = _table_of(st, i)
			if t < 0:
				info.append("%s  sits out" % st.players[i].name)
			else:
				info.append("%s  %d chips" % [st.players[i].name, int(st.players[i].chips)])
	return {"cells": C, "info": info}

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 30.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

## board clarity: the table drawn in front of you (yours, else the first)
static func _shown(st: Dictionary, me: int) -> int:
	return maxi(0, _table_of(st, me)) if me >= 0 else 0
