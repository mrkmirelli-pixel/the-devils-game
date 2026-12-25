extends RefCounted
## S2 final game 3: Question and Truth (질문과 진실). Bid tokens to ask one of
## eleven fixed questions about the opponent's eight-card line, or to name it.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Question and Truth"
const INTRO := ["Question and Truth.", "Arrange eight cards. Bid tokens to ask a fixed question, or to name the opponent's ranks."]
const RULES := [
	"Each player has a 52-card deck (no jokers) and ten tokens, and chooses eight cards to lay left to right. Cards of the same suit must ascend from left to right (A is 1, J is 11, Q is 12, K is 13). They need not be adjacent, and cards of different suits may sit in any order. The line cannot change once laid.",
	"Each round both bid a number of tokens in 30 seconds, sealed. The bids are paid to the dealer, then each player receives two tokens. The higher bidder chooses Question or Truth. If the bids are equal the paid tokens stay with the dealer, the two tokens are still received, and both bid again. A warning light comes on at five tokens or fewer and goes off at six or more; the exact count stays hidden.",
	"Question: one of the eleven official forms, which may be repeated. The answer must be true. (1) sum of three chosen positions, (2) sum of a chosen suit, (3) sum of the picture cards (A, J, Q, K), (4) sum of the number cards (2-10), (5) count of picture cards, (6) count of number cards, (7) count of a given rank, (8) positions of a given suit, (9) positions of ranks that appear more than once, (10) positions of ranks that form a consecutive pair, (11) positions of the highest or the lowest rank.",
	"Truth: name the eight ranks from the left. Suits are not required. All eight must be right to win; any error is a miss and the next bid begins. The Piece benefit was not aired. As a table game, seats form tables of two; leftover seats sit out. The unique table winner takes 3 Pieces. Players start with 3 Pieces as a season-holding stand-in.",
	"Bots may stall if both keep bidding the same amount, which the official tie rule allows (a known stalemate when the counts stay equal after the +2). After eight consecutive ties a seeded coin-flip gives one player the action, and a table with no winner after 36 resolved bids is a draw. Both are stand-ins so a bot match can end.",
]
const SUITN := ["Spades", "Hearts", "Diamonds", "Clubs"]
const SUIT1 := ["S", "H", "D", "C"]
const RANKN := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

static func _c(s: int, r: int) -> int:
	return s * 13 + (r - 1)

static func _s(c: int) -> int:
	return int(c / 13)

static func _r(c: int) -> int:
	return (c % 13) + 1

static func _is_pic(r: int) -> bool:
	return r == 1 or r >= 11

static func _lab(c: int) -> String:
	return "%s%s" % [RANKN[_r(c)], SUIT1[_s(c)]]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({
			"name": names[i], "pieces": 3, "tokens": 10, "picked": [], "laid": [],
			"plan": [], "bid": -1, "guess": [], "notes": [], "light": false,
		})
	var st := {
		"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "tables": [], "out": [],
	}
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var k := 0
	var tid := 0
	while k + 2 <= n:
		var a: int = int(order[k])
		var b: int = int(order[k + 1])
		st.players[a].plan = _plan(st, a)
		st.players[b].plan = _plan(st, b)
		st.tables.append({
			"id": tid, "seats": [a, b], "phase": "lay", "actor": -1, "log": [],
			"ties": 0, "resolved": 0, "done": false, "winner": -1,
		})
		k += 2
		tid += 1
	for j in range(k, n):
		st.out.append(int(order[j]))
	if (st.tables as Array).is_empty():
		st.over = true
	return st

static func _plan(st: Dictionary, i: int) -> Array:
	# A mixed eight-card line: four suits, one duplicated rank, suits interleaved.
	var R := XRng.new(hash([int(st.seed), TG.rot(st, i), 71]))
	var pair_r: int = R.pick_i(13) + 1
	var used := {}
	var by_s: Array = [[], [], [], []]
	# two cards of pair_r in two suits, then six more mixed cards
	var s0: int = R.pick_i(4)
	var s1: int = posmod(s0 + 1 + R.pick_i(3), 4)
	by_s[s0].append(_c(s0, pair_r))
	by_s[s1].append(_c(s1, pair_r))
	used[_c(s0, pair_r)] = true
	used[_c(s1, pair_r)] = true
	var guard := 0
	while (by_s[0].size() + by_s[1].size() + by_s[2].size() + by_s[3].size()) < 8 and guard < 80:
		guard += 1
		var s: int = R.pick_i(4)
		var r: int = R.pick_i(13) + 1
		var c: int = _c(s, r)
		if used.has(c):
			continue
		# keep suits fairly even (at most 3 of one)
		if by_s[s].size() >= 3:
			continue
		by_s[s].append(c)
		used[c] = true
	# fill if short
	for s2 in 4:
		for r2 in range(1, 14):
			if used.size() >= 8:
				break
			var c2: int = _c(s2, r2)
			if not used.has(c2) and by_s[s2].size() < 3:
				by_s[s2].append(c2)
				used[c2] = true
	for s3 in 4:
		by_s[s3].sort_custom(func(a, b): return _r(a) < _r(b))
	# Interleave into 8 slots: walk suits in a rot-shuffled order, placing the next card of each.
	var suits: Array = [0, 1, 2, 3]
	XRng.shuffle(suits, R)
	var idx := [0, 0, 0, 0]
	var line: Array = []
	while line.size() < 8:
		var placed := false
		for s4 in suits:
			if int(idx[s4]) < by_s[s4].size():
				line.append(int(by_s[s4][idx[s4]]))
				idx[s4] = int(idx[s4]) + 1
				placed = true
				if line.size() >= 8:
					break
		if not placed:
			break
	return line

static func _table_of(st: Dictionary, i: int) -> int:
	for t in (st.tables as Array).size():
		if (st.tables[t].seats as Array).has(i):
			return t
	return -1

static func _other(T: Dictionary, i: int) -> int:
	return int(T.seats[0]) if int(T.seats[1]) == i else int(T.seats[1])

static func _laid(p: Dictionary) -> bool:
	if (p.laid as Array).size() != 8:
		return false
	for c in p.laid:
		if int(c) < 0:
			return false
	return true

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	var U: Array = []
	for T in st.tables:
		if bool(T.done):
			continue
		var ph: String = str(T.phase)
		if ph == "lay":
			for s in T.seats:
				if not _laid(st.players[int(s)]):
					U.append(int(s))
		elif ph == "bid":
			for s in T.seats:
				if int(st.players[int(s)].bid) < 0:
					U.append(int(s))
		elif ph == "act" or ph == "qpick" or ph == "truth":
			U.append(int(T.actor))
	return U

static func moves(st: Dictionary, i: int) -> Array:
	var t: int = _table_of(st, i)
	if t < 0 or st.over:
		return []
	var T: Dictionary = st.tables[t]
	var p: Dictionary = st.players[i]
	var M: Array = []
	var ph: String = str(T.phase)
	if ph == "lay":
		if (p.picked as Array).size() < 8:
			var have := {}
			for c in p.picked:
				have[int(c)] = true
			for s in 4:
				for r in range(1, 14):
					var c: int = _c(s, r)
					if not have.has(c):
						M.append({"id": "p:%d:%d" % [s, r], "parts": ["Pick %s of %s" % [RANKN[r], SUITN[s]]]})
			return M
		# Place the next planned or remaining picked card into a legal empty slot.
		var nextc: int = _next_to_place(p)
		for slot in _legal_for(p, nextc):
			M.append({"id": "pl:%d" % slot, "parts": ["Place %s in slot %d" % [_lab(nextc), slot + 1]]})
		return M
	if ph == "bid":
		for k in range(0, int(p.tokens) + 1):
			M.append({"id": "b:%d" % k, "parts": ["Bid %d" % k]})
		return M
	if ph == "act" and int(T.actor) == i:
		M.append({"id": "Q", "parts": ["Question"]})
		M.append({"id": "T", "parts": ["Truth"]})
		return M
	if ph == "qpick" and int(T.actor) == i:
		return _q_moves()
	if ph == "truth" and int(T.actor) == i:
		var g: int = (p.guess as Array).size()
		for r in range(1, 14):
			M.append({"id": "t:%d" % r, "parts": ["Position %d: %s" % [g + 1, RANKN[r]]]})
		return M
	return M

static func _next_to_place(p: Dictionary) -> int:
	var used := {}
	for c in p.laid:
		if int(c) >= 0:
			used[int(c)] = true
	# Prefer the plan order; otherwise the first unplaced pick.
	for c in p.plan:
		if (p.picked as Array).has(int(c)) and not used.has(int(c)):
			return int(c)
	for c2 in p.picked:
		if not used.has(int(c2)):
			return int(c2)
	return int(p.picked[0])

# legal slots for a card that still leave every other picked card a place (no dead ends)
static func _legal_for(p: Dictionary, card: int) -> Array:
	var occ: Array = []
	occ.resize(8)
	occ.fill(-1)
	for j in (p.laid as Array).size():
		if j < 8:
			occ[j] = int(p.laid[j])
	var rest: Array = []
	for c in p.picked:
		if int(c) != card and not occ.has(int(c)):
			rest.append(int(c))
	var out: Array = []
	for slot in _legal_slots(p.laid, card):
		var o2: Array = occ.duplicate()
		o2[slot] = card
		if _fits(o2, rest):
			out.append(slot)
	return out

static func _fits(occ: Array, rest: Array) -> bool:
	if rest.is_empty():
		return true
	var c: int = int(rest[0])
	var tail: Array = rest.slice(1)
	for slot in 8:
		if int(occ[slot]) < 0 and _ok_place(occ, slot, c):
			var o2: Array = occ.duplicate()
			o2[slot] = c
			if _fits(o2, tail):
				return true
	return false

static func _legal_slots(laid: Array, card: int) -> Array:
	var occ: Array = []
	occ.resize(8)
	occ.fill(-1)
	for j in laid.size():
		if j < 8:
			occ[j] = int(laid[j])
	var out: Array = []
	for slot in 8:
		if int(occ[slot]) >= 0:
			continue
		if _ok_place(occ, slot, card):
			out.append(slot)
	return out

static func _ok_place(occ: Array, slot: int, card: int) -> bool:
	var su: int = _s(card)
	var rk: int = _r(card)
	for j in 8:
		if int(occ[j]) < 0 or j == slot:
			continue
		if _s(int(occ[j])) != su:
			continue
		var rj: int = _r(int(occ[j]))
		if j < slot and rj >= rk:
			return false
		if j > slot and rj <= rk:
			return false
	return true

static func _q_moves() -> Array:
	var M: Array = []
	for a in 8:
		for b in range(a + 1, 8):
			for c in range(b + 1, 8):
				M.append({"id": "q:1:%d,%d,%d" % [a, b, c], "parts": ["Sum of three positions", "First is %d" % (a + 1), "Positions %d, %d, %d" % [a + 1, b + 1, c + 1]]})
	for s in 4:
		M.append({"id": "q:2:%d" % s, "parts": ["Sum of %s" % SUITN[s]]})
	M.append({"id": "q:3", "parts": ["Sum of picture cards"]})
	M.append({"id": "q:4", "parts": ["Sum of number cards"]})
	M.append({"id": "q:5", "parts": ["Count of picture cards"]})
	M.append({"id": "q:6", "parts": ["Count of number cards"]})
	for r in range(1, 14):
		M.append({"id": "q:7:%d" % r, "parts": ["Count of %s" % RANKN[r]]})
	for s2 in 4:
		M.append({"id": "q:8:%d" % s2, "parts": ["Positions of %s" % SUITN[s2]]})
	M.append({"id": "q:9", "parts": ["Positions of duplicated ranks"]})
	M.append({"id": "q:10", "parts": ["Positions of consecutive ranks"]})
	M.append({"id": "q:11:max", "parts": ["Positions of the highest rank"]})
	M.append({"id": "q:11:min", "parts": ["Positions of the lowest rank"]})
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
		_apply_one(st, st.tables[t], i, str(mv[k]), lines)
	var all_done := true
	for T2 in st.tables:
		if not bool(T2.done):
			all_done = false
			break
	if all_done:
		st.over = true
	return lines

static func _apply_one(st: Dictionary, T: Dictionary, i: int, id: String, lines: Array) -> void:
	if bool(T.done):
		return
	var p: Dictionary = st.players[i]
	var ph: String = str(T.phase)
	if ph == "lay":
		if id.begins_with("p:") and (p.picked as Array).size() < 8:
			var pr: PackedStringArray = id.split(":")
			var c: int = _c(int(pr[1]), int(pr[2]))
			if not (p.picked as Array).has(c):
				p.picked.append(c)
		elif id.begins_with("pl:") and (p.picked as Array).size() == 8 and not _laid(p):
			var slot := int(id.substr(3))
			var nextc: int = _next_to_place(p)
			if _legal_for(p, nextc).has(slot):
				# laid is a dense 8-slot array grown as we go; use a full 8 with -1 empties
				if (p.laid as Array).size() != 8 or (p.laid as Array).has(-1) == false and (p.laid as Array).size() < 8:
					pass
				p.laid = _laid_with(p.laid, slot, nextc)
		if _laid(st.players[int(T.seats[0])]) and _laid(st.players[int(T.seats[1])]):
			T.phase = "bid"
			st.players[int(T.seats[0])].bid = -1
			st.players[int(T.seats[1])].bid = -1
			lines.append("Table %d: both lines are set. Bid." % [int(T.id) + 1])
		return
	if ph == "bid" and id.begins_with("b:") and int(p.bid) < 0:
		var b := int(id.substr(2))
		p.bid = clampi(b, 0, int(p.tokens))
		if int(st.players[int(T.seats[0])].bid) >= 0 and int(st.players[int(T.seats[1])].bid) >= 0:
			_resolve_bid(st, T, lines)
		return
	if ph == "act" and int(T.actor) == i:
		if id == "T":
			p.guess = []
			T.phase = "truth"
		elif id == "Q":
			T.phase = "qpick"
		return
	if ph == "qpick" and int(T.actor) == i and id.begins_with("q:"):
		_do_question(st, T, i, id, lines)
		return
	if ph == "truth" and int(T.actor) == i and id.begins_with("t:"):
		p.guess.append(int(id.substr(2)))
		if (p.guess as Array).size() >= 8:
			_do_truth(st, T, i, lines)

static func _laid_with(laid: Array, slot: int, card: int) -> Array:
	var occ: Array = []
	occ.resize(8)
	occ.fill(-1)
	# Support both a growing list of placed cards (old) and a full 8-slot array.
	if laid.size() == 8:
		for j in 8:
			occ[j] = int(laid[j])
	else:
		# growing: not used; we always keep 8 slots once first placed
		for j in laid.size():
			if int(laid[j]) >= 0:
				occ[j] = int(laid[j])
	occ[slot] = card
	# Return a compact list of filled slots only if not all filled? Keep 8 slots always after first place.
	return occ

static func _resolve_bid(st: Dictionary, T: Dictionary, lines: Array) -> void:
	var a: int = int(T.seats[0])
	var b: int = int(T.seats[1])
	var ba: int = int(st.players[a].bid)
	var bb: int = int(st.players[b].bid)
	st.players[a].tokens = int(st.players[a].tokens) - ba + 2
	st.players[b].tokens = int(st.players[b].tokens) - bb + 2
	_refresh_light(st, a)
	_refresh_light(st, b)
	st.players[a].bid = -1
	st.players[b].bid = -1
	if ba == bb:
		T.ties = int(T.ties) + 1
		lines.append("Table %d: equal bids of %d. The tokens are taken and both receive 2." % [int(T.id) + 1, ba])
		if int(T.ties) >= 8:
			var who: int = a if posmod(hash([st.seed, int(T.id), int(T.resolved), 91]), 2) == 0 else b
			T.actor = who
			T.phase = "act"
			T.ties = 0
			T.resolved = int(T.resolved) + 1
			lines.append("Eight ties. %s is given the action." % st.players[who].name)
			if int(T.resolved) >= 36:
				_finish(st, T, -1, lines)
		else:
			T.phase = "bid"
		return
	T.ties = 0
	T.resolved = int(T.resolved) + 1
	var who2: int = a if ba > bb else b
	T.actor = who2
	T.phase = "act"
	if int(T.resolved) >= 36:
		_finish(st, T, -1, lines)
		return
	lines.append("%s wins the bid and may question or declare." % st.players[who2].name)

static func _refresh_light(st: Dictionary, i: int) -> void:
	st.players[i].light = int(st.players[i].tokens) <= 5

static func _do_question(st: Dictionary, T: Dictionary, i: int, id: String, lines: Array) -> void:
	var opp: int = _other(T, i)
	var ans: Dictionary = _answer(st.players[opp].laid, id)
	(st.players[i].notes as Array).append({"q": id, "a": ans})
	(T.log as Array).append("%s asks: %s  Answer: %s" % [st.players[i].name, str(ans.lab), str(ans.txt)])
	lines.append("%s asks: %s  Answer: %s." % [st.players[i].name, str(ans.lab), str(ans.txt)])
	_next_bid(st, T, lines)

static func _do_truth(st: Dictionary, T: Dictionary, i: int, lines: Array) -> void:
	var opp: int = _other(T, i)
	var want: Array = []
	for c in st.players[opp].laid:
		want.append(_r(int(c)))
	var got: Array = st.players[i].guess
	var ok := got.size() == 8
	if ok:
		for j in 8:
			if int(got[j]) != int(want[j]):
				ok = false
				break
	var gtxt := " ".join(got.map(func(x): return RANKN[int(x)]))
	if ok:
		lines.append("%s declares %s. That is the line. %s wins." % [st.players[i].name, gtxt, st.players[i].name])
		_finish(st, T, i, lines)
	else:
		lines.append("%s declares %s. A miss." % [st.players[i].name, gtxt])
		st.players[i].guess = []
		_next_bid(st, T, lines)

static func _next_bid(st: Dictionary, T: Dictionary, lines: Array) -> void:
	if bool(T.done):
		return
	if int(T.resolved) >= 36:
		_finish(st, T, -1, lines)
		return
	T.phase = "bid"
	T.actor = -1
	st.players[int(T.seats[0])].bid = -1
	st.players[int(T.seats[1])].bid = -1
	st.players[int(T.seats[0])].guess = []
	st.players[int(T.seats[1])].guess = []

static func _finish(st: Dictionary, T: Dictionary, win: int, lines: Array) -> void:
	T.done = true
	T.phase = "over"
	T.winner = win
	if win >= 0:
		st.players[win].pieces = int(st.players[win].pieces) + 3
		lines.append("%s wins the table and takes 3 Pieces." % st.players[win].name)
	else:
		lines.append("Table %d is drawn." % [int(T.id) + 1])

static func _answer(laid: Array, id: String) -> Dictionary:
	var ranks: Array = []
	var suits: Array = []
	for c in laid:
		ranks.append(_r(int(c)))
		suits.append(_s(int(c)))
	var parts: PackedStringArray = id.split(":")
	var q: int = int(parts[1]) if parts.size() >= 2 else 0
	if q == 1:
		var ps: PackedStringArray = str(parts[2]).split(",")
		var sm := 0
		var labs: Array = []
		for t in ps:
			var j := int(t)
			sm += int(ranks[j])
			labs.append(str(j + 1))
		return {"lab": "sum of positions %s" % ", ".join(labs), "txt": str(sm), "kind": "sum3", "pos": [int(ps[0]), int(ps[1]), int(ps[2])], "val": sm}
	if q == 2:
		var su := int(parts[2])
		var sm2 := 0
		for j in 8:
			if int(suits[j]) == su:
				sm2 += int(ranks[j])
		return {"lab": "sum of %s" % SUITN[su], "txt": str(sm2), "kind": "suitsum", "suit": su, "val": sm2}
	if q == 3 or q == 4:
		var pic := q == 3
		var sm3 := 0
		for r in ranks:
			if _is_pic(int(r)) == pic:
				sm3 += int(r)
		var lab3 := "sum of picture cards" if pic else "sum of number cards"
		return {"lab": lab3, "txt": str(sm3), "kind": "picsum" if pic else "numsum", "val": sm3}
	if q == 5 or q == 6:
		var pic2 := q == 5
		var n := 0
		for r2 in ranks:
			if _is_pic(int(r2)) == pic2:
				n += 1
		var lab5 := "count of picture cards" if pic2 else "count of number cards"
		return {"lab": lab5, "txt": str(n), "kind": "picn" if pic2 else "numn", "val": n}
	if q == 7:
		var rk := int(parts[2])
		var n2 := 0
		for r3 in ranks:
			if int(r3) == rk:
				n2 += 1
		return {"lab": "count of %s" % RANKN[rk], "txt": str(n2), "kind": "rankn", "rank": rk, "val": n2}
	if q == 8:
		var su2 := int(parts[2])
		var pos: Array = []
		for j2 in 8:
			if int(suits[j2]) == su2:
				pos.append(j2)
		return {"lab": "positions of %s" % SUITN[su2], "txt": _pos_txt(pos), "kind": "suitpos", "suit": su2, "pos": pos}
	if q == 9:
		var cnt := {}
		for r4 in ranks:
			cnt[int(r4)] = int(cnt.get(int(r4), 0)) + 1
		var pos2: Array = []
		for j3 in 8:
			if int(cnt[int(ranks[j3])]) >= 2:
				pos2.append(j3)
		return {"lab": "positions of duplicated ranks", "txt": _pos_txt(pos2), "kind": "dups", "pos": pos2}
	if q == 10:
		var pos3: Array = []
		for j4 in 8:
			for k4 in 8:
				if k4 != j4 and absi(int(ranks[j4]) - int(ranks[k4])) == 1:
					pos3.append(j4)
					break
		return {"lab": "positions of consecutive ranks", "txt": _pos_txt(pos3), "kind": "cons", "pos": pos3}
	if q == 11:
		var mx := str(parts[2]) == "max" if parts.size() >= 3 else true
		var ext: int = int(ranks[0])
		for r5 in ranks:
			if mx:
				ext = maxi(ext, int(r5))
			else:
				ext = mini(ext, int(r5))
		var pos4: Array = []
		for j5 in 8:
			if int(ranks[j5]) == ext:
				pos4.append(j5)
		var lab11 := "positions of the highest rank" if mx else "positions of the lowest rank"
		return {"lab": lab11, "txt": _pos_txt(pos4), "kind": "ext", "max": mx, "pos": pos4}
	return {"lab": "unknown", "txt": "-", "kind": "", "val": 0}

static func _pos_txt(pos: Array) -> String:
	if pos.is_empty():
		return "none"
	return ", ".join(pos.map(func(x): return str(int(x) + 1)))

static func bot(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "b:0"
	var T: Dictionary = st.tables[t]
	var p: Dictionary = st.players[i]
	var ph: String = str(T.phase)
	if ph == "lay":
		if (p.picked as Array).size() < 8:
			var c: int = int(p.plan[(p.picked as Array).size()])
			return "p:%d:%d" % [_s(c), _r(c)]
		# Place the next plan card into its planned slot.
		var nextc: int = _next_to_place(p)
		for slot in 8:
			if slot < (p.plan as Array).size() and int(p.plan[slot]) == nextc:
				if _legal_for(p, nextc).has(slot):
					return "pl:%d" % slot
		var legal: Array = _legal_for(p, nextc)
		return "pl:%d" % int(legal[0])
	if ph == "bid":
		return "b:%d" % _bot_bid(st, T, i)
	if ph == "act":
		var cands: Array = _candidates(st, T, i)
		if cands.size() == 1:
			return "T"
		return "Q"
	if ph == "qpick":
		return _bot_question(st, T, i)
	if ph == "truth":
		var cands2: Array = _candidates(st, T, i)
		var ranks: Array = cands2[0] if cands2.size() >= 1 else [1, 1, 1, 1, 1, 1, 1, 1]
		var g: int = (p.guess as Array).size()
		return "t:%d" % int(ranks[g])
	return "b:0"

static func _bot_bid(st: Dictionary, T: Dictionary, i: int) -> int:
	var p: Dictionary = st.players[i]
	var tok: int = int(p.tokens)
	var cands: Array = _candidates(st, T, i)
	var unique := cands.size() == 1
	var opp: int = _other(T, i)
	var light: bool = bool(st.players[opp].light)
	var want := 2
	if unique:
		want = maxi(3, tok - 2) # keep a little, but try to take the action
		if light:
			want = maxi(want, 6) if tok >= 6 else tok
	else:
		# Seeded jitter so seats do not systematically over- or under-bid.
		want = 2 + posmod(hash([st.seed, TG.rot(st, i), int(T.resolved), 55]), 3)
		if (p.notes as Array).size() < 3:
			want = 1 + posmod(hash([st.seed, TG.rot(st, i), int(T.resolved), 57]), 2)
		if light and tok >= 6:
			want = maxi(want, 6)
	return clampi(want, 0, tok)

static func _bot_question(st: Dictionary, T: Dictionary, i: int) -> String:
	var cands: Array = _candidates(st, T, i)
	# Ask a covering triple sum that is not yet known; it splits the remaining set.
	var asked := {}
	for n in st.players[i].notes:
		if str(n.a.kind) == "sum3":
			var key: Array = (n.a.pos as Array).duplicate()
			key.sort()
			asked[",".join(key.map(func(x): return str(int(x))))] = true
	var triples: Array = []
	for a in 8:
		for b in range(a + 1, 8):
			for c in range(b + 1, 8):
				var k := "%d,%d,%d" % [a, b, c]
				if not asked.has(k):
					triples.append([a, b, c])
	# Prefer a sliding window first (0,1,2), (1,2,3), ... which is enough to solve the line.
	var prefer: Array = [[0, 1, 2], [1, 2, 3], [2, 3, 4], [3, 4, 5], [4, 5, 6], [5, 6, 7], [0, 6, 7], [0, 1, 7]]
	for tr in prefer:
		var k2 := "%d,%d,%d" % [tr[0], tr[1], tr[2]]
		if not asked.has(k2):
			return "q:1:%s" % k2
	if not triples.is_empty():
		# If every window is used, pick the triple that most splits the remaining candidates.
		if cands.size() > 1 and cands.size() <= 400:
			var best := str("q:1:%d,%d,%d" % [triples[0][0], triples[0][1], triples[0][2]])
			var best_n := -1
			for tr2 in triples:
				var buckets := {}
				for row in cands:
					var sm: int = int(row[tr2[0]]) + int(row[tr2[1]]) + int(row[tr2[2]])
					buckets[sm] = int(buckets.get(sm, 0)) + 1
				var mx := 0
				for v in buckets.values():
					mx = maxi(mx, int(v))
				var score: int = cands.size() - mx
				if score > best_n:
					best_n = score
					best = "q:1:%d,%d,%d" % [tr2[0], tr2[1], tr2[2]]
			return best
		return "q:1:%d,%d,%d" % [triples[0][0], triples[0][1], triples[0][2]]
	if not _note_has(st.players[i].notes, "picn"):
		return "q:5"
	if not _note_has(st.players[i].notes, "picsum"):
		return "q:3"
	return "q:9"

static func _note_has(notes: Array, kind: String) -> bool:
	for n in notes:
		if str(n.a.kind) == kind:
			return true
	return false

static func _candidates(st: Dictionary, T: Dictionary, i: int) -> Array:
	# Integer rank-lines consistent with every recorded answer. Capped backtrack.
	var notes: Array = st.players[i].notes
	if notes.is_empty():
		return [[0], [1]] # two dummies: nothing is known yet, so the line is not unique
	var out: Array = []
	var cur: Array = []
	cur.resize(8)
	cur.fill(0)
	var cnt: Array = []
	cnt.resize(14)
	cnt.fill(0)
	_bt(notes, cur, 0, cnt, out)
	return out

static func _bt(notes: Array, cur: Array, pos: int, cnt: Array, out: Array) -> void:
	if out.size() >= 500:
		return
	if pos == 8:
		if _ok_full(notes, cur):
			out.append(cur.duplicate())
		return
	for r in range(1, 14):
		if int(cnt[r]) >= 4:
			continue
		cur[pos] = r
		cnt[r] = int(cnt[r]) + 1
		if _ok_prefix(notes, cur, pos):
			_bt(notes, cur, pos + 1, cnt, out)
		cnt[r] = int(cnt[r]) - 1
	cur[pos] = 0

static func _ok_prefix(notes: Array, cur: Array, pos: int) -> bool:
	# Only prune with a triple whose three positions are already filled.
	for n in notes:
		if str(n.a.kind) != "sum3":
			continue
		var ps: Array = n.a.pos
		if int(ps[0]) <= pos and int(ps[1]) <= pos and int(ps[2]) <= pos:
			var sm: int = int(cur[ps[0]]) + int(cur[ps[1]]) + int(cur[ps[2]])
			if sm != int(n.a.val):
				return false
	return true

static func _ok_full(notes: Array, cur: Array) -> bool:
	for n in notes:
		var kind := str(n.a.kind)
		if kind == "sum3":
			var ps: Array = n.a.pos
			if int(cur[ps[0]]) + int(cur[ps[1]]) + int(cur[ps[2]]) != int(n.a.val):
				return false
		elif kind == "picsum" or kind == "numsum":
			var pic := kind == "picsum"
			var sm := 0
			for r in cur:
				if _is_pic(int(r)) == pic:
					sm += int(r)
			if sm != int(n.a.val):
				return false
		elif kind == "picn" or kind == "numn":
			var pic2 := kind == "picn"
			var c := 0
			for r2 in cur:
				if _is_pic(int(r2)) == pic2:
					c += 1
			if c != int(n.a.val):
				return false
		elif kind == "rankn":
			var c2 := 0
			for r3 in cur:
				if int(r3) == int(n.a.rank):
					c2 += 1
			if c2 != int(n.a.val):
				return false
		elif kind == "dups":
			if _dup_pos(cur) != _norm_pos(n.a.pos):
				return false
		elif kind == "cons":
			if _cons_pos(cur) != _norm_pos(n.a.pos):
				return false
		elif kind == "ext":
			var mx: bool = bool(n.a.get("max", true))
			if _ext_pos(cur, mx) != _norm_pos(n.a.pos):
				return false
		elif kind == "suitsum" or kind == "suitpos":
			# Rank-only model cannot force a suit; ignore for uniqueness of ranks.
			pass
	return true

static func _norm_pos(pos: Array) -> Array:
	var a: Array = pos.duplicate()
	a.sort()
	return a

static func _dup_pos(cur: Array) -> Array:
	var cnt := {}
	for r in cur:
		cnt[int(r)] = int(cnt.get(int(r), 0)) + 1
	var pos: Array = []
	for j in 8:
		if int(cnt[int(cur[j])]) >= 2:
			pos.append(j)
	pos.sort()
	return pos

static func _cons_pos(cur: Array) -> Array:
	var pos: Array = []
	for j in 8:
		for k in 8:
			if k != j and absi(int(cur[j]) - int(cur[k])) == 1:
				pos.append(j)
				break
	pos.sort()
	return pos

static func _ext_pos(cur: Array, mx: bool) -> Array:
	var ext: int = int(cur[0])
	for r in cur:
		ext = maxi(ext, int(r)) if mx else mini(ext, int(r))
	var pos: Array = []
	for j in 8:
		if int(cur[j]) == ext:
			pos.append(j)
	pos.sort()
	return pos

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		var sit: float = -10.0 if (st.out as Array).has(i) else 0.0
		var win: float = 0.0
		for T in st.tables:
			if int(T.winner) == i:
				win = 1.0
		sc.append(float(st.players[i].pieces) + win * 0.1 + float(st.players[i].tokens) * 0.001 + sit)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "%s  sits out.  %d Pieces" % [st.players[i].name, int(st.players[i].pieces)]
	var p: Dictionary = st.players[i]
	var light := "  light on" if bool(p.light) else ""
	var line := ""
	if _laid(p):
		line = "  line " + " ".join((p.laid as Array).map(func(c): return _lab(int(c))))
	return "%s  %d tokens%s%s  %d Pieces" % [p.name, int(p.tokens), light, line, int(p.pieces)]

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var s := 0.13
	for ti in (st.tables as Array).size():
		var T: Dictionary = st.tables[ti]
		var ox: float = 0.0 if ti == _shown(st, me) else 999.0
		for k in 2:
			var i: int = int(T.seats[k])
			var z0: float = 0.15 if k == 0 else -0.35
			var p: Dictionary = st.players[i]
			for slot in 8:
				var col := "c4b89a"
				var txt := str(slot + 1)
				if _laid(p) and (i == me or bool(T.done) or st.over):
					txt = _lab(int(p.laid[slot]))
					col = ["2a2a2a", "8b1e1e", "2c5aa0", "4a8f5c"][_s(int(p.laid[slot]))]
				elif (p.laid as Array).size() == 8 and int(p.laid[slot]) >= 0 and i != me:
					txt = "?"
					col = "9a9488"
				C.append({"x": ox + (slot - 3.5) * s, "z": z0, "w": 0.11, "d": 0.16, "h": 0.03, "col": col, "txt": txt, "down": txt == "?", "act": "", "sel": ""})
		var lab := "Table %d  %s" % [ti + 1, str(T.phase)]
		if bool(T.done):
			lab = "Table %d over" % (ti + 1)
		info.append(lab)
		for row in T.log:
			info.append(str(row))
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
				var light := "  light on" if bool(st.players[i].light) else "  light off"
				info.append("%s%s" % [st.players[i].name, light])
	C = C.filter(func(c): return absf(float(c.x)) < 50.0)   # board clarity: only your own table is drawn, centred
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, i: int) -> float:
	var t: int = _table_of(st, i)
	if t < 0:
		return 30.0
	var ph := str(st.tables[t].phase)
	return 30.0 if ph == "bid" else 60.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

## board clarity: the table drawn in front of you (yours, else the first)
static func _shown(st: Dictionary, me: int) -> int:
	return maxi(0, _table_of(st, me)) if me >= 0 else 0
