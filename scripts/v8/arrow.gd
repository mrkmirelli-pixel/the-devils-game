## Arrow Island: the S2 game Treasure Island. A 9-by-9 board of land, water,
## fences and walls. Buy official arrow lots at auction, chain them from the
## start at C2, and open chests for points and clues. The brown chest at H7 is
## the treasure. Hidden placements (diagonal and three-dimensional) are in
## force from the start, but a route is only known once it has been learned:
## the six plain routes are visible, the hidden ones (purple, red, orange and
## the treasure) are unlocked by reading or opening the clue chests (see
## _known). Bots deduce from the same clues. Box coordinates and paths follow the
## namu reconstruction of the show board. The drawn terrain is a compact
## stand-in for the 3D model; reachability uses those official paths, not a
## fresh physics simulation.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Arrow Island"
const INTRO := ["Arrow Island.", "Auction for arrows, then search the island. The first to open the treasure ends the game."]
const RULES := [
	"The board is 9 by 9, with a start at C2. Ten chests sit on land. Nine hold clues and points; the brown chest at H7 is the treasure, drawn in the land colour on the players' map. Each player starts with 20 auction chips (kept in the booth, not transferable), one corner arrow, and 3 Pieces as a stand-in for a season holding.",
	"Rounds 1, 2, 3, 5 and 7 are sealed auctions of the official lots (11 to 13 arrows, some sold as pairs). A bid is at least one chip. Highest bid picks first; a tie goes to more Pieces, then a draw. After the first search, everyone is given a large arrow as the second basic arrow.",
	"Rounds 4, 6, 8 and 9 are searches. Entry is first come: players with no chips left may queue during the last auction, then the pick order. Each player may enter the dealer room once, for up to three minutes, and must start at C2. Arrows chain red-dot to red-dot and may only touch at their ends. An arrow that reaches a chest may open it or pass by. Arrows used to open a chest are withdrawn for the rest of that search and returned afterwards; leftover arrows may start again from C2. You may not reopen a chest you have already opened. One arrow may be borrowed by agreement each search.",
	"The first player to open a chest scores its colour value (sky and green 5, yellow, white and brown 8, pink and blue 12, red, orange and purple 15). Later openers score 5. For 1 Piece you may read a chest's clue without scoring it. The game ends when someone opens the treasure, or after round 9. The treasure opener, after the point bands are applied, takes 4 Pieces from the others, all from one player or split.",
	"Point bands, applied before the treasure take: 41 or more gains 2 Pieces, 31 to 40 gains 1, 11 to 20 loses 1, 10 or fewer loses 2. (The on-screen band that said 10 or more loses 2 contradicts the band above it; this follows the reading 10 or fewer.) Hidden placements allow a diagonal set and a three-dimensional path: over a fence, under water, or a large arrow placed as a straight run of 5. You may only try a route you know. The yellow clue teaches the purple route, the pink clue the red route and the blue clue the orange route; the treasure route is known once you hold the red and orange clues. Read a clue for 1 Piece or open its chest.",
]
const AUCTION := [1, 2, 3, 5, 7]
const SEARCH := [4, 6, 8, 9]
const ANAME := {"corner": "Corner", "light": "Lightning", "s": "S", "hook": "Hook", "u": "U", "snake": "Snake", "large": "Large"}
const LOTS := {
	1: [["corner"], ["corner"], ["light"], ["light"], ["light"], ["s"], ["u"], ["u"], ["snake"], ["light", "corner"]],
	2: [["corner"], ["corner"], ["light"], ["light"], ["light"], ["s"], ["hook"], ["snake"], ["corner", "corner"]],
	3: [["corner"], ["corner"], ["light"], ["light"], ["light"], ["hook"], ["large"], ["hook", "light"], ["s", "corner"], ["hook", "hook"]],
	5: [["corner"], ["corner"], ["light"], ["light"], ["hook"], ["hook"], ["snake"], ["large"], ["s", "corner"], ["hook", "light"]],
	7: [["corner"], ["corner"], ["light"], ["light"], ["hook"], ["hook"], ["snake"], ["large"], ["s", "corner"], ["hook", "light"]],
}
const BOXES := ["sky", "green", "yellow", "white", "pink", "blue", "orange", "red", "purple", "brown"]
const BPTS := {"sky": 5, "green": 5, "yellow": 8, "white": 8, "pink": 12, "blue": 12, "orange": 15, "red": 15, "purple": 15, "brown": 8}
const BNAME := {"sky": "Sky", "green": "Green", "yellow": "Yellow", "white": "White", "pink": "Pink", "blue": "Blue", "orange": "Orange", "red": "Red", "purple": "Purple", "brown": "Treasure"}
const BCOL := {"sky": "#7ec8e3", "green": "#3d7a4a", "yellow": "#d4ac0d", "white": "#e8e0d0", "pink": "#d989b0", "blue": "#2c5aa0", "orange": "#c87020", "red": "#b33b3b", "purple": "#6b4c9a", "brown": "#6a5340"}
# official coordinates: A=0, row 1=0. Start is C2.
const BPOS := {"sky": Vector2i(0, 1), "green": Vector2i(2, 5), "yellow": Vector2i(3, 7), "white": Vector2i(5, 7), "pink": Vector2i(6, 7), "blue": Vector2i(0, 0), "orange": Vector2i(8, 0), "red": Vector2i(6, 4), "purple": Vector2i(0, 7), "brown": Vector2i(7, 6)}
const START := Vector2i(2, 1)
const CLUE := {
	"sky": "There is no treasure in the red or orange chest. The way those two are reached will help you reach the treasure.",
	"green": "Find where each of the ten coloured chests sits on the board.",
	"white": "Reaching the red, orange and purple chests takes a creative use of the arrows. The pink, blue and yellow chests hold clues to those paths.",
	"yellow": "A clue to the path that reaches the purple chest: arrows need not sit parallel to the grid.",
	"pink": "A clue to the path that reaches the red chest: up and down, over a fence or under the water.",
	"blue": "A clue to the path that reaches the orange chest: the large arrow's 3, 4, 5 proportion, or a straight run of 5.",
	"purple": "The treasure cell touches two fences.",
	"red": "The second basic arrow, the large one, must be used to reach the treasure.",
	"orange": "The treasure cell can be reached with two identical arrows.",
	"brown": "The treasure.",
}
# documented paths from the show (namu play-by-play), including hidden placements
const REC := {
	"sky": [["corner"]],
	"green": [["snake"], ["corner", "light"], ["light", "corner"]],
	"yellow": [["snake", "hook"], ["corner", "light", "hook"], ["light", "corner", "hook"]],
	"white": [["light", "large"]],
	"pink": [["corner", "light", "light", "u"], ["corner", "light", "light", "hook"], ["light", "corner", "light", "u"], ["snake", "light", "u"], ["snake", "light", "hook"]],
	"blue": [["hook", "light", "corner", "corner"]],
	"orange": [["large", "corner"]],
	"red": [["corner", "hook", "snake"]],
	"purple": [["light", "light"]],
	"brown": [["large", "large"]],
}

static func _bag_copy(a: Array) -> Array:
	return a.duplicate()
static func _count(bag: Array) -> Dictionary:
	var c := {}
	for w in bag:
		c[w] = int(c.get(w, 0)) + 1
	return c
static func _has_rec(bag: Array, rec: Array) -> bool:
	var c := _count(bag)
	for w in rec:
		if int(c.get(w, 0)) <= 0:
			return false
		c[w] = int(c[w]) - 1
	return true
static func _take_rec(bag: Array, rec: Array) -> void:
	for w in rec:
		var i: int = bag.find(w)
		if i >= 0:
			bag.remove_at(i)
static func _best_rec(bag: Array, box: String, save_large: bool) -> Array:
	var opts: Array = REC[box]
	var best: Array = []
	var best_k := 99
	for rec in opts:
		if not _has_rec(bag, rec):
			continue
		var k: int = rec.size() * 10
		var lc := 0
		for w in rec:
			if w == "large":
				lc += 1
				k += 8
			elif w == "snake":
				k += 2
			elif w == "hook" or w == "u" or w == "s":
				k += 1
		if save_large and lc > 0 and box != "brown":
			k += 40 * lc
		if k < best_k:
			best_k = k
			best = rec
	return best
const GATE := {"purple": "yellow", "red": "pink", "orange": "blue"}
static func _known(st: Dictionary, i: int, box: String) -> bool:
	var cl: Array = st.players[i].clues
	if GATE.has(box):
		return cl.has(GATE[box]) or cl.has(box)
	if box == "brown":
		return cl.has("red") and cl.has("orange")
	return true
static func _can(bag: Array, box: String) -> bool:
	return not _best_rec(bag, box, false).is_empty()
static func _allies(st: Dictionary, i: int) -> Array:
	var a: int = int(st.players[i].ally)
	return range(int(st.n)).filter(func(j): return int(st.players[j].ally) == a)
static func _lot_lab(lot: Array) -> String:
	var parts: Array = []
	for w in lot:
		parts.append(ANAME[w])
	return " + ".join(parts)
static func _band(vp: int) -> int:
	if vp >= 41:
		return 2
	if vp >= 31:
		return 1
	if vp <= 10:
		return -2
	if vp <= 20:
		return -1
	return 0

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var rot0: int = posmod(hash([seed_v, 17]), maxi(1, n))
	var P: Array = []
	for i in n:
		var bucket: int = int(posmod(i + rot0, n) / 3)
		P.append({
			"name": names[i], "chips": 20, "bag": ["corner"], "vp": 0, "pieces": 3,
			"opened": [], "clues": [], "ally": bucket, "bid": -1, "alive": true, "laid": {},
		})
	return {
		"n": n, "players": P, "over": false, "rot": rot0,
		"seed": seed_v, "round": 1, "phase": "bid", "lots": (LOTS[1] as Array).duplicate(true),
		"order": [], "cur": 0, "queue": [], "qcur": 0, "opened": {}, "first": {},
		"gave_large": false, "finder": -1, "steal_left": 0, "log": [],
	}

static func _start_auction(st: Dictionary) -> void:
	var r: int = int(st.round)
	st.lots = (LOTS[r] as Array).duplicate(true)
	st.phase = "bid"
	st.order = []
	st.cur = 0
	for p in st.players:
		p.bid = -1
	if range(st.n).all(func(i): return int(st.players[i].chips) <= 0):
		_advance(st)

static func _bid_order(st: Dictionary) -> Array:
	var idx: Array = range(int(st.n)).filter(func(i): return int(st.players[i].bid) > 0)
	idx.sort_custom(func(a, b):
		var ba: int = int(st.players[a].bid)
		var bb: int = int(st.players[b].bid)
		if ba != bb:
			return ba > bb
		var pa: int = int(st.players[a].pieces)
		var pb: int = int(st.players[b].pieces)
		if pa != pb:
			return pa > pb
		var ha: int = hash([st.seed, st.round, 41, a])
		var hb: int = hash([st.seed, st.round, 41, b])
		if ha != hb:
			return ha < hb
		return TG.rot(st, a) < TG.rot(st, b)
	)
	return idx

static func _start_search(st: Dictionary) -> void:
	_grant_large(st)
	# 0-chip players first (they can queue during the last auction), then last pick order
	var zero: Array = range(int(st.n)).filter(func(i): return int(st.players[i].chips) <= 0)
	zero.sort_custom(func(a, b):
		var ha: int = hash([st.seed, st.round, 59, a])
		var hb: int = hash([st.seed, st.round, 59, b])
		return ha < hb or (ha == hb and TG.rot(st, a) < TG.rot(st, b))
	)
	var rest: Array = []
	if (st.order as Array).size() > 0:
		for i in st.order:
			if int(st.players[i].chips) > 0:
				rest.append(i)
	else:
		rest = range(int(st.n)).filter(func(i): return int(st.players[i].chips) > 0)
		rest.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	st.queue = zero + rest
	st.qcur = 0
	st.phase = "search"
	if (st.queue as Array).is_empty():
		_advance(st)

static func _grant_large(st: Dictionary) -> void:
	if bool(st.gave_large):
		return
	if int(st.round) < 5:
		return
	for p in st.players:
		(p.bag as Array).append("large")
	st.gave_large = true

static func _advance(st: Dictionary) -> void:
	if st.over:
		return
	st.round = int(st.round) + 1
	var r: int = int(st.round)
	if r > 9:
		_finish(st)
		return
	_grant_large(st)
	if AUCTION.has(r):
		_start_auction(st)
	else:
		_start_search(st)

static func _finish(st: Dictionary) -> void:
	for p in st.players:
		p.pieces = maxi(0, int(p.pieces) + _band(int(p.vp)))
	if int(st.finder) >= 0:
		st.phase = "steal"
		st.steal_left = 4
		var left := 0
		for j in st.n:
			if j != int(st.finder):
				left += int(st.players[j].pieces)
		if left <= 0:
			st.over = true
			st.phase = "over"
		return
	st.over = true
	st.phase = "over"

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	var ph: String = str(st.phase)
	if ph == "bid":
		return range(int(st.n)).filter(func(i): return int(st.players[i].bid) < 0 and int(st.players[i].chips) > 0)
	if ph == "pick":
		if st.cur >= (st.order as Array).size() or (st.lots as Array).is_empty():
			return []
		return [int(st.order[st.cur])]
	if ph == "search":
		if st.qcur >= (st.queue as Array).size():
			return []
		return [int(st.queue[st.qcur])]
	if ph == "steal":
		return [int(st.finder)]
	return []

static func _openable(st: Dictionary, i: int, bag: Array) -> Array:
	var out: Array = []
	var opened: Array = st.players[i].opened
	for b in BOXES:
		if opened.has(b) or not _known(st, i, b):
			continue
		if _can(bag, b):
			out.append(b)
	return out

static func _borrow_opts(st: Dictionary, i: int) -> Array:
	var opts: Array = []
	var seen := {}
	for j in _allies(st, i):
		if j == i:
			continue
		# only lend a duplicate, or if the ally has already searched this round
		var searched: bool = (st.queue as Array).has(j) and int(st.qcur) > (st.queue as Array).find(j)
		var c := _count(st.players[j].bag)
		for w in c.keys():
			if int(c[w]) <= 0:
				continue
			if int(c[w]) >= 2 or searched:
				var key := "%d:%s" % [j, w]
				if seen.has(key):
					continue
				seen[key] = true
				opts.append({"j": j, "w": w})
	return opts

static func _plans(st: Dictionary, i: int, bag0: Array) -> Array:
	var plans: Array = []
	var seen := {}
	# greedy by first-open value, then band, treasure last
	var bag: Array = _bag_copy(bag0)
	var chain: Array = []
	while true:
		var opened: Array = (st.players[i].opened as Array) + chain
		var best := ""
		var best_v := -999
		for b in BOXES:
			if b == "brown" or opened.has(b) or not _known(st, i, b):
				continue
			var rec: Array = _best_rec(bag, b, _has_rec(bag, ["large", "large"]))
			if rec.is_empty():
				continue
			var first: bool = not (st.opened as Dictionary).has(b)
			var v: int = (int(BPTS[b]) if first else 5) * 10 - rec.size()
			if v > best_v:
				best_v = v
				best = b
		if best == "":
			break
		var rec2: Array = _best_rec(bag, best, _has_rec(bag, ["large", "large"]))
		_take_rec(bag, rec2)
		chain.append(best)
	if _known(st, i, "brown") and _can(bag, "brown") and not (st.players[i].opened as Array).has("brown"):
		chain.append("brown")
	if not chain.is_empty():
		plans.append(chain)
		seen[",".join(chain)] = true
	# treasure only, if possible from the original bag
	if _known(st, i, "brown") and _can(bag0, "brown") and not (st.players[i].opened as Array).has("brown"):
		var t: Array = ["brown"]
		if not seen.has("brown"):
			plans.append(t)
			seen["brown"] = true
	# each single box
	for b in _openable(st, i, bag0):
		if not seen.has(b):
			plans.append([b])
			seen[b] = true
	# empty pass
	plans.append([])
	return plans

static func _plan_id(chain: Array, brw: Dictionary = {}) -> String:
	var s := "search:" + ",".join(chain)
	if not brw.is_empty():
		s += "|borrow:%d,%s" % [int(brw.j), str(brw.w)]
	return s

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var ph: String = str(st.phase)
	if ph == "bid":
		var ch: int = int(st.players[i].chips)
		var opts: Array = []
		for v in [1, 2, 3, 5, 8, 12, 16, 20]:
			if v <= ch and not opts.has(v):
				opts.append(v)
		if ch > 0 and not opts.has(ch):
			opts.append(ch)
		for v in opts:
			M.append({"id": "bid:%d" % v, "parts": ["Bid %d" % v]})
		return M
	if ph == "pick":
		for k in (st.lots as Array).size():
			var lab: String = _lot_lab(st.lots[k])
			M.append({"id": "pick:%d" % k, "parts": [lab]})
		return M
	if ph == "search":
		var bags: Array = [{"bag": _bag_copy(st.players[i].bag), "brw": {}}]
		for o in _borrow_opts(st, i):
			var b2: Array = _bag_copy(st.players[i].bag)
			b2.append(o.w)
			bags.append({"bag": b2, "brw": o})
		var seen := {}
		for pack in bags:
			for chain in _plans(st, i, pack.bag):
				var id: String = _plan_id(chain, pack.brw)
				if seen.has(id):
					continue
				seen[id] = true
				var lab := "Pass"
				if not (chain as Array).is_empty():
					lab = "Open " + ", ".join((chain as Array).map(func(b): return BNAME[b]))
				if not (pack.brw as Dictionary).is_empty():
					lab += " (borrow %s)" % ANAME[pack.brw.w]
				M.append({"id": id, "parts": [lab]})
		# pay 1 Piece to read a clue, no points
		if int(st.players[i].pieces) > 0:
			for b in BOXES:
				if b == "brown":
					continue
				if (st.players[i].clues as Array).has(b):
					continue
				M.append({"id": "peek:%s" % b, "parts": ["Read %s clue for 1 Piece" % BNAME[b]]})
		return M
	if ph == "steal":
		for j in st.n:
			if j == i:
				continue
			if int(st.players[j].pieces) <= 0:
				continue
			M.append({"id": "steal:%d" % j, "parts": ["Take from %s" % st.players[j].name]})
		if M.is_empty():
			M.append({"id": "steal:-1", "parts": ["Done"]})
		return M
	return M

static func _pts_for(st: Dictionary, box: String) -> int:
	if (st.opened as Dictionary).has(box):
		return 5
	return int(BPTS[box])

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	var ph: String = str(st.phase)
	if ph == "bid":
		for i in mv.keys():
			var id := str(mv[i])
			var v: int = int(id.get_slice(":", 1)) if id.begins_with("bid:") else 1
			v = clampi(v, 1, int(st.players[i].chips))
			st.players[i].bid = v
			st.players[i].chips = int(st.players[i].chips) - v
		if turn(st).is_empty():
			for i in st.n:
				if int(st.players[i].bid) < 0:
					st.players[i].bid = 0
			st.order = _bid_order(st)
			st.cur = 0
			st.phase = "pick"
			if (st.order as Array).is_empty() or (st.lots as Array).is_empty():
				_start_search(st)
				lines.append("No bids. The search begins.")
			else:
				lines.append("Bids are in. Pick order is set.")
		return lines
	if ph == "pick":
		var i: int = int(st.order[st.cur])
		var id := str(mv.get(i, "pick:0"))
		var k: int = int(id.get_slice(":", 1)) if id.begins_with("pick:") else 0
		k = clampi(k, 0, (st.lots as Array).size() - 1)
		var lot: Array = st.lots[k]
		for w in lot:
			(st.players[i].bag as Array).append(w)
		lines.append("%s takes %s." % [st.players[i].name, _lot_lab(lot)])
		(st.lots as Array).remove_at(k)
		st.cur = int(st.cur) + 1
		if st.cur >= (st.order as Array).size() or (st.lots as Array).is_empty():
			# leftover lots go unclaimed
			_advance(st)
			if str(st.phase) == "bid":
				lines.append("Round %d auction." % int(st.round))
			elif str(st.phase) == "search":
				lines.append("Search, round %d." % int(st.round))
		return lines
	if ph == "search":
		var i: int = int(st.queue[st.qcur])
		var id := str(mv.get(i, "search:"))
		if id.begins_with("peek:"):
			var box := id.get_slice(":", 1)
			if int(st.players[i].pieces) > 0 and not (st.players[i].clues as Array).has(box) and BOXES.has(box):
				st.players[i].pieces = int(st.players[i].pieces) - 1
				(st.players[i].clues as Array).append(box)
				lines.append("%s pays 1 Piece and reads the %s clue." % [st.players[i].name, BNAME[box]])
			# peek does not consume the search; stay on this player
			return lines
		var brw_j := -1
		var brw_w := ""
		var plan := id
		if plan.begins_with("search:"):
			plan = plan.substr(7)
		if "|borrow:" in plan:
			var parts: PackedStringArray = plan.split("|borrow:")
			plan = parts[0]
			var bp: PackedStringArray = parts[1].split(",")
			brw_j = int(bp[0])
			brw_w = str(bp[1])
		var bag: Array = _bag_copy(st.players[i].bag)
		if brw_j >= 0 and brw_w != "":
			var bi: int = (st.players[brw_j].bag as Array).find(brw_w)
			if bi >= 0:
				(st.players[brw_j].bag as Array).remove_at(bi)
				bag.append(brw_w)
				lines.append("%s borrows a %s from %s." % [st.players[i].name, ANAME[brw_w], st.players[brw_j].name])
		var opened_any := false
		if plan != "":
			for box in plan.split(",", false):
				if not BOXES.has(box):
					continue
				if (st.players[i].opened as Array).has(box) or not _known(st, i, box):
					continue
				var rec: Array = _best_rec(bag, box, false)
				if rec.is_empty():
					continue
				_take_rec(bag, rec)
				(st.players[i].laid as Dictionary)[box] = rec.duplicate()
				var pts: int = _pts_for(st, box)
				st.players[i].vp = int(st.players[i].vp) + pts
				(st.players[i].opened as Array).append(box)
				if not (st.players[i].clues as Array).has(box):
					(st.players[i].clues as Array).append(box)
				if not (st.opened as Dictionary).has(box):
					st.opened[box] = i
					st.first[box] = i
				opened_any = true
				lines.append("%s opens %s for %d." % [st.players[i].name, BNAME[box], pts])
				# spent arrows stay with the owner after the search (they are only withheld for this visit)
				if box == "brown":
					st.finder = i
					lines.append("%s has found the treasure." % st.players[i].name)
					# return borrowed unused; spent borrowed arrow also returns next search, so restore all
					_restore_borrow(st, i, bag, brw_j, brw_w)
					_finish(st)
					return lines
		_restore_borrow(st, i, bag, brw_j, brw_w)
		if not opened_any:
			lines.append("%s opens nothing." % st.players[i].name)
		st.qcur = int(st.qcur) + 1
		if st.qcur >= (st.queue as Array).size():
			_advance(st)
			if st.over:
				lines.append("Nine rounds are over.")
			elif str(st.phase) == "bid":
				lines.append("Round %d auction." % int(st.round))
		return lines
	if ph == "steal":
		var i: int = int(st.finder)
		var id := str(mv.get(i, "steal:-1"))
		var j: int = int(id.get_slice(":", 1)) if id.begins_with("steal:") else -1
		if j >= 0 and j < int(st.n) and j != i and int(st.players[j].pieces) > 0:
			st.players[j].pieces = int(st.players[j].pieces) - 1
			st.players[i].pieces = int(st.players[i].pieces) + 1
			st.steal_left = int(st.steal_left) - 1
			lines.append("%s takes 1 Piece from %s." % [st.players[i].name, st.players[j].name])
		else:
			st.steal_left = 0
		var left := 0
		for k in st.n:
			if k != i:
				left += int(st.players[k].pieces)
		if int(st.steal_left) <= 0 or left <= 0:
			st.over = true
			st.phase = "over"
			lines.append("The treasure take is done.")
		return lines
	return lines

static func _restore_borrow(st: Dictionary, i: int, bag: Array, brw_j: int, brw_w: String) -> void:
	# arrows return at the end of the search; a borrowed arrow returns to its owner
	if brw_j >= 0 and brw_w != "":
		var bi: int = bag.find(brw_w)
		if bi >= 0:
			bag.remove_at(bi)
		(st.players[brw_j].bag as Array).append(brw_w)
	st.players[i].bag = bag

static func _eval_chain(st: Dictionary, i: int, chain: Array) -> int:
	var vp: int = int(st.players[i].vp)
	var v := 0
	var opened: Dictionary = (st.opened as Dictionary).duplicate()
	for b in chain:
		var first: bool = not opened.has(b)
		var pts: int = int(BPTS[b]) if first else 5
		vp += pts
		opened[b] = i
		v += pts * 8
		if first and int(BPTS[b]) >= 12:
			v += 20
		if b == "brown":
			v += 420
	v += _band(vp) * 110
	# slight leftover: prefer reaching a band
	if _band(vp) > _band(int(st.players[i].vp)):
		v += 30
	return v

static func bot(st: Dictionary, i: int) -> String:
	var ph: String = str(st.phase)
	if ph == "bid":
		return _bot_bid(st, i)
	if ph == "pick":
		return _bot_pick(st, i)
	if ph == "search":
		var best_id := "search:"
		var best_v := -99999
		var pk := _bot_peek(st, i)
		if pk != "":
			return pk
		for m in moves(st, i):
			var id: String = str(m.id)
			if id.begins_with("peek:"):
				continue
			var plan := id
			if plan.begins_with("search:"):
				plan = plan.substr(7)
			if "|borrow:" in plan:
				plan = plan.split("|borrow:")[0]
			var chain: Array = []
			if plan != "":
				for b in plan.split(",", false):
					chain.append(b)
			var v: int = _eval_chain(st, i, chain)
			if id.find("borrow:") >= 0:
				v -= 2
			if v > best_v:
				best_v = v
				best_id = id
		return best_id
	if ph == "steal":
		return _bot_steal(st, i)
	return "search:"

static func _bot_peek(st: Dictionary, i: int) -> String:
	# pay 1 Piece for a gate clue only when its chest cannot be opened with the arrows in hand
	var p: Dictionary = st.players[i]
	if int(p.pieces) < 3:
		return ""
	# the treasure route needs the red and orange clues (red says the large arrow, orange two alike)
	for g in ["red", "orange"]:
		if not (p.clues as Array).has(g):
			return "peek:" + g
	if int(p.pieces) < 4:
		return ""
	var bag: Array = p.bag
	for g in ["pink", "blue", "yellow"]:
		if (p.clues as Array).has(g) or _can(bag, g):
			continue
		return "peek:" + g
	return ""

static func _want(st: Dictionary, i: int) -> Dictionary:
	# arrows still useful to this player
	var bag: Array = st.players[i].bag
	var w := {}
	for b in BOXES:
		if (st.players[i].opened as Array).has(b) or not _known(st, i, b):
			continue
		for rec in REC[b]:
			if _has_rec(bag, rec):
				continue
			var c := _count(bag)
			for t in rec:
				if int(c.get(t, 0)) > 0:
					c[t] = int(c[t]) - 1
				else:
					var wt := 3
					if b == "brown" and t == "large":
						wt = 12
					elif int(BPTS[b]) >= 15:
						wt = 8
					elif int(BPTS[b]) >= 12:
						wt = 5
					w[t] = maxi(int(w.get(t, 0)), wt)
	# routes not yet known: a plain reserve interest in the big and odd arrows
	for t in ["large", "hook", "light"]:
		w[t] = maxi(int(w.get(t, 0)), 3)
	return w

static func _bot_bid(st: Dictionary, i: int) -> String:
	var ch: int = int(st.players[i].chips)
	if ch <= 0:
		return "bid:1"
	var r: int = int(st.round)
	var left_auc := 0
	for a in AUCTION:
		if a >= r:
			left_auc += 1
	var want: Dictionary = _want(st, i)
	var heat := 0
	var lots: Array = LOTS[r]
	for lot in lots:
		for t in lot:
			heat = maxi(heat, int(want.get(t, 0)))
	# keep at least one chip for each later auction so official later lots can still sell
	var reserve: int = maxi(0, left_auc - 1)
	var budget: int = maxi(1, ch - reserve)
	var share := 1
	if r <= 2:
		share = 3 if heat >= 8 else (2 if heat >= 5 else 1)
	elif heat >= 12:
		share = maxi(3, int(round(float(budget) * 0.6)))
	elif heat >= 8:
		share = maxi(2, int(round(float(budget) * 0.4)))
	elif heat >= 5:
		share = maxi(2, int(round(float(budget) * 0.25)))
	else:
		share = 1
	var j: int = posmod(hash([st.seed, r, 71, i]), 2)
	share = clampi(share + j, 1, budget)
	for v in [1, 2, 3, 5, 8, 12, 16, 20, budget, ch]:
		if v >= share and v <= budget:
			return "bid:%d" % v
	return "bid:%d" % budget

static func _bot_pick(st: Dictionary, i: int) -> String:
	var want: Dictionary = _want(st, i)
	var best_k := 0
	var best_v := -999
	for k in (st.lots as Array).size():
		var lot: Array = st.lots[k]
		var v := 0
		var seen := {}
		for t in lot:
			v += int(want.get(t, 1))
			if t == "large":
				v += 6
			if seen.has(t):
				v += 2
			seen[t] = true
		v += lot.size()
		if v > best_v:
			best_v = v
			best_k = k
	return "pick:%d" % best_k

static func _bot_steal(st: Dictionary, i: int) -> String:
	var allies: Array = _allies(st, i)
	var best := -1
	var best_v := -1
	for j in st.n:
		if j == i or int(st.players[j].pieces) <= 0:
			continue
		var v: int = int(st.players[j].pieces) * 10
		if not allies.has(j):
			v += 40
		v -= TG.rot(st, j)
		if v > best_v:
			best_v = v
			best = j
	if best < 0:
		return "steal:-1"
	return "steal:%d" % best

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		sc.append(float(st.players[i].pieces) + float(st.players[i].vp) * 0.001)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var bag: Array = []
	var c := _count(p.bag)
	for w in ANAME.keys():
		if int(c.get(w, 0)) > 0:
			bag.append("%s x%d" % [ANAME[w], int(c[w])])
	return "%d vp, %d Pieces, %d chips, %s" % [int(p.vp), int(p.pieces), int(p.chips), (", ".join(bag) if not bag.is_empty() else "no arrows")]

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var ph: String = str(st.phase)
	if st.over:
		info.append("Over")
	elif ph == "bid":
		info.append("Auction, round %d: sealed bid" % int(st.round))
	elif ph == "pick":
		info.append("Auction, round %d: picking" % int(st.round))
	elif ph == "search":
		info.append("Search, round %d" % int(st.round))
	elif ph == "steal":
		info.append("Treasure take: %d left" % int(st.steal_left))
	# compact 9x9, land in sand, water, fence, wall
	for z in 9:
		for x in 9:
			var col := "#c4b89a"
			# a compact stand-in: water along a mid band and the far corner, fences by H7 and a decoy
			if (z == 3 and x >= 4 and x <= 6) or (x == 4 and z >= 2 and z <= 4) or (z == 6 and x <= 2):
				col = "#3a6e88"
			if (x == 6 and z == 5) or (x == 7 and z == 5) or (x == 6 and z == 6) or (x == 1 and z == 6) or (x == 1 and z == 7):
				col = "#7a6a4a"
			if (x == 8 and z == 3) or (x == 5 and z == 3):
				col = "#4a4a4a"
			if x == START.x and z == START.y:
				col = "#8a8680"
			var txt := ""
			if x == START.x and z == START.y:
				txt = "S"
			var px := (x - 4) * 0.11
			var pz := (z - 4) * 0.11
			C.append({"x": px, "z": pz, "w": 0.1, "d": 0.1, "h": 0.02, "col": col, "txt": txt, "act": "", "sel": ""})
	# arrows you have already laid: raised coloured cells from the start to the chest, one colour per arrow
	var my_turn: bool = turn(st).has(me) and str(st.phase) == "search"
	var mvs: Array = moves(st, me) if my_turn else []
	var ids: Array = mvs.map(func(m): return str(m.id))
	for b in (st.players[me].laid as Dictionary).keys():
		var rec: Array = st.players[me].laid[b]
		var tgt: Vector2i = BPOS[b]
		var path: Array = []
		var cx: int = START.x
		var cz: int = START.y
		while cx != tgt.x:
			cx += 1 if tgt.x > cx else -1
			path.append(Vector2i(cx, cz))
		while cz != tgt.y:
			cz += 1 if tgt.y > cz else -1
			path.append(Vector2i(cx, cz))
		if not path.is_empty():
			path.pop_back()
		for k in path.size():
			var w: String = str(rec[mini(rec.size() - 1, int(float(k) * rec.size() / maxf(1.0, path.size())))])
			C.append({"x": (path[k].x - 4) * 0.11, "z": (path[k].y - 4) * 0.11, "w": 0.09, "d": 0.09, "h": 0.045, "col": ACOL[w], "txt": "", "act": "", "sel": ""})
	for b in BOXES:
		var p: Vector2i = BPOS[b]
		var show: bool = b != "brown" or (st.opened as Dictionary).has("brown") or (st.players[me].clues as Array).has("green") or (st.opened as Dictionary).has("green")
		if not show:
			continue
		var px2 := (p.x - 4) * 0.11
		var pz2 := (p.y - 4) * 0.11
		var lab: String = "T" if b == "brown" else BNAME[b].substr(0, 1)
		var act: String = ("search:" + b) if ids.has("search:" + b) else ""
		var done: bool = (st.players[me].opened as Array).has(b)
		C.append({"x": px2, "z": pz2, "w": 0.075, "d": 0.075, "h": 0.06 if not done else 0.03, "col": BCOL[b], "txt": lab, "act": act, "sel": ""})
	var tr_known: bool = (st.opened as Dictionary).has("brown") or (st.players[me].clues as Array).has("green") or (st.opened as Dictionary).has("green")
	info.append("Start C2. Chests: Blue A1, Sky A2, Orange I1, Red G5, Green C6, Purple A8, Yellow D8, White F8, Pink G8%s." % (", Treasure H7" if tr_known else ""))
	var kn: Array = BOXES.filter(func(b): return _known(st, me, b))
	info.append("Routes you know: %s." % ", ".join(kn.map(func(b): return BNAME[b])))
	if int(st.finder) >= 0:
		info.append("Treasure opened by %s." % st.players[int(st.finder)].name)
	_booth(st, me, C, info)
	for i in st.n:
		info.append("%s  %s" % [st.players[i].name, seat_info(st, i)])
	var known: Array = st.players[me].clues
	for b in known:
		info.append("%s clue: %s" % [BNAME[b], CLUE[b]])
	return {"cells": C, "info": info}

const ACOL := {"corner": "#e0a030", "light": "#e8e050", "s": "#58c070", "hook": "#e06060", "u": "#a070e0", "snake": "#40b8d8", "large": "#f08030"}
# stand-in shape drawings (cell offsets), enough to tell the arrows apart
const SHAPE := {
	"corner": [[0, 0], [0, 1], [1, 1]], "light": [[0, 0], [1, 0], [1, 1], [2, 1]], "s": [[0, 0], [1, 0], [1, 1], [1, 2], [2, 2]],
	"hook": [[0, 0], [1, 0], [2, 0], [2, 1]], "u": [[0, 0], [0, 1], [1, 1], [2, 1], [2, 0]],
	"snake": [[0, 0], [1, 0], [1, 1], [2, 1], [2, 2], [3, 2]], "large": [[0, 0], [0, 1], [0, 2], [1, 2], [2, 2], [3, 2]],
}
static func _shape_cells(C: Array, w: String, ox: float, oz: float, act: String) -> void:
	var sh: Array = SHAPE[w]
	var pdir := [1.0, 0.0]
	for k in sh.size():
		var o: Array = sh[k]
		if k + 1 < sh.size():
			pdir = [signf(float(sh[k + 1][0]) - float(o[0])), signf(float(sh[k + 1][1]) - float(o[1]))]
		C.append({"x": ox + float(o[0]) * 0.045, "z": oz + float(o[1]) * 0.045, "w": 0.044, "d": 0.044, "h": 0.03, "col": ACOL[w], "txt": "", "act": act, "sel": "", "ar": pdir})

# the auction hall and the booth: public bids on one row, lots as shapes below the island (auction) or your own arrows (search)
static func _booth(st: Dictionary, me: int, C: Array, info: Array) -> void:
	var ph: String = str(st.phase)
	var n: int = int(st.n)
	for i in n:
		var b: int = int(st.players[i].bid)
		var lab: String = str(st.players[i].name).substr(0, 5)
		if ph == "bid":
			lab += (" ?" if b < 0 else " in")
			if i == me and b > 0:
				lab += " %d" % b
		elif ph == "pick":
			lab += " %d" % b
		var col := "#4a5a6a"
		if ph == "pick" and (st.order as Array).size() > int(st.cur) and int(st.order[st.cur]) == i:
			col = "#e0c050"
		C.append({"x": (i - (n - 1) * 0.5) * 0.2, "z": -0.64, "w": 0.19, "d": 0.09, "h": 0.03, "col": col, "txt": lab, "act": "", "sel": ""})
	if ph == "bid" or ph == "pick":
		var my_pick: bool = ph == "pick" and turn(st).has(me)
		for k in (st.lots as Array).size():
			var lot: Array = st.lots[k]
			var cx: float = (float(k % 5) - 2.0) * 0.24
			var cz: float = 0.6 + float(int(k / 5)) * 0.27
			var act: String = ("pick:%d" % k) if my_pick else ""
			var ox := cx - 0.05
			for w in lot:
				_shape_cells(C, w, ox, cz, act)
				ox += 0.2 if lot.size() == 1 else 0.12
			C.append({"x": cx, "z": cz + 0.2, "w": 0.22, "d": 0.04, "h": 0.01, "col": "#2a2e3a", "txt": _lot_lab(lot), "act": act, "sel": ""})
		info.append("Lots on the table: %d. Highest sealed bid picks first." % (st.lots as Array).size() if ph == "bid" else "Click a lot to take it.")
	elif ph == "search":
		var c := _count(st.players[me].bag)
		var k := 0
		for w in ANAME.keys():
			var cnt: int = int(c.get(w, 0))
			if cnt <= 0:
				continue
			var cx2: float = (float(k) - 3.0) * 0.2
			_shape_cells(C, w, cx2 - 0.05, 0.6, "")
			C.append({"x": cx2, "z": 0.8, "w": 0.18, "d": 0.04, "h": 0.01, "col": "#2a2e3a", "txt": "%s x%d" % [ANAME[w], cnt], "act": "", "sel": ""})
			k += 1
		info.append("Your arrows are in front of you. Click a chest to lay arrows from the start and open it.")

static func decision_sec(st: Dictionary, _i: int) -> float:
	var ph: String = str(st.phase)
	if ph == "search":
		return 90.0
	if ph == "bid":
		return 60.0
	return 45.0

static func on_timeout(st: Dictionary, i: int) -> String:
	var ph: String = str(st.phase)
	if ph == "bid":
		return "bid:1"
	if ph == "pick":
		return "pick:0"
	if ph == "steal":
		return _bot_steal(st, i)
	return "search:"
