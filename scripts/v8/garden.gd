## The Garden Grid: the S1 game Zoo. A 5-by-5 board where tiles drop from the
## top and stack from the bottom. Each player is dealt three animal cards and
## one condition, sets the order of the three, and reveals one. Five rounds
## auction four tiles from group A against four from group B; the group that
## attracted fewer credits is sold to its highest bidder and placed as they
## chose. The winner stays hidden; only the credit totals and the placement
## are announced. Rules checked against namu / thewiki and puzzlthink.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "The Garden Grid"
const INTRO := ["The Garden Grid.", "Bid on the quieter group and line up your three animals."]
const RULES := [
	"Each player is dealt three face-down animal cards from a deck of 30 (snake, parrot, elephant, lion, monkey, six of each) and one of ten condition cards. You set the order of your three cards and reveal one of them. The rest of the order, the other cards, and the condition stay secret. Conditions are board-count comparisons; the ten official cards are snake>elephant, elephant>snake, lion>monkey, monkey>lion, snake>monkey, monkey>snake, elephant>parrot, parrot>elephant, parrot>lion and lion>snake.",
	"There are five rounds. Each group, A and B, holds 20 tiles, four of each animal. Each round four tiles are drawn from each group. Players start with 30 credits, held by the dealer, unseen and not transferable. One at a time they bid at least one credit on A or B and name a placement. Bids are sealed (the winner is never named). Credits are spent even if the bid loses. Bid order alternates forward and back from a drawn seat-neutral order.",
	"The group with the lower credit total is sold, to its highest bidder, and its four tiles drop from the top into the columns they named, stacking from the bottom. Equal group totals, or a tie for the top bid in the winning group, refund the credits and rerun the same tiles. Unsold tiles leave the game.",
	"At the end, each time your three animals appear in order, or in reverse, in three consecutive cells of a row, column or diagonal, you score 1. Meeting your condition (more of the first animal than the second on the board) doubles that score. Two or more points gain 1 Piece, 1 point changes nothing, 0 points lose 1. A sole first place gains 3 more.",
]
const ANIM := ["S", "P", "E", "L", "M"]
const ANAME := {"S": "Snake", "P": "Parrot", "E": "Elephant", "L": "Lion", "M": "Monkey"}
const AHEX := {"S": "#3d7a4a", "P": "#2c5aa0", "E": "#7a7a9a", "L": "#c9a227", "M": "#8a3a3a", "": "#c4b89a"}
# official ten: first must outnumber second on the finished board
const CONDS := [
	["S", "E"], ["E", "S"], ["L", "M"], ["M", "L"], ["S", "M"], ["M", "S"],
	["E", "P"], ["P", "E"], ["P", "L"], ["L", "S"],
]
const COLS := ["A", "B", "C", "D", "E"]

static func _grid(st: Dictionary) -> Array:
	var g: Array = []
	for x in 5:
		var col: Array = ["", "", "", "", ""]
		var stack: Array = st.board[x]
		for y in stack.size():
			col[y] = str(stack[y])
		g.append(col)
	return g
static func _drop(board: Array, x: int, a: String) -> bool:
	if x < 0 or x > 4:
		return false
	if (board[x] as Array).size() >= 5:
		return false
	(board[x] as Array).append(a)
	return true
static func _copy_board(board: Array) -> Array:
	var o: Array = []
	for x in 5:
		o.append((board[x] as Array).duplicate())
	return o
static func _legal_place(board: Array, tiles: Array, cols: Array) -> bool:
	if tiles.size() != 4 or cols.size() != 4:
		return false
	var b: Array = _copy_board(board)
	for k in 4:
		if not _drop(b, int(cols[k]), str(tiles[k])):
			return false
	return true
static func _apply_place(board: Array, tiles: Array, cols: Array) -> void:
	for k in 4:
		_drop(board, int(cols[k]), str(tiles[k]))
static func _count_a(g: Array, a: String) -> int:
	var n := 0
	for x in 5:
		for y in 5:
			if str(g[x][y]) == a:
				n += 1
	return n
static func _combo_n(g: Array, combo: Array) -> int:
	if combo.size() < 3:
		return 0
	var a: String = str(combo[0])
	var b: String = str(combo[1])
	var c: String = str(combo[2])
	var n := 0
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		for x in 5:
			for y in 5:
				var x1: int = x + d.x
				var y1: int = y + d.y
				var x2: int = x + d.x * 2
				var y2: int = y + d.y * 2
				if x2 < 0 or x2 > 4 or y2 < 0 or y2 > 4:
					continue
				var p: String = str(g[x][y])
				var q: String = str(g[x1][y1])
				var r: String = str(g[x2][y2])
				if p == "" or q == "" or r == "":
					continue
				if (p == a and q == b and r == c) or (p == c and q == b and r == a):
					n += 1
	return n
static func _cond_ok(g: Array, cond: Array) -> bool:
	if cond.size() < 2:
		return false
	return _count_a(g, str(cond[0])) > _count_a(g, str(cond[1]))
static func _score_of(g: Array, combo: Array, cond: Array) -> int:
	var n: int = _combo_n(g, combo)
	if _cond_ok(g, cond):
		return n * 2
	return n
static func _eval_board(g: Array, combo: Array, cond: Array) -> int:
	var n: int = _combo_n(g, combo)
	var v: int = n * 40
	if _cond_ok(g, cond):
		v += 18 + n * 20
	for a in combo:
		v += _count_a(g, str(a)) * 2
	return v
static func _perms(arr: Array) -> Array:
	var out: Array = []
	_perm_r(arr, 0, out)
	return out
static func _perm_r(arr: Array, i: int, out: Array) -> void:
	if i >= arr.size():
		out.append(arr.duplicate())
		return
	var seen := {}
	for j in range(i, arr.size()):
		var key: String = str(arr[j])
		if seen.has(key):
			continue
		seen[key] = true
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t
		_perm_r(arr, i + 1, out)
		t = arr[i]
		arr[i] = arr[j]
		arr[j] = t
static func _best_place(board: Array, tiles: Array, combo: Array, cond: Array) -> Dictionary:
	var box := {"v": -99999, "t": tiles.duplicate(), "c": [0, 1, 2, 3]}
	if tiles.size() != 4:
		return {"tiles": box.t, "cols": box.c, "v": -99999}
	_place_scan(board, tiles, combo, cond, box)
	return {"tiles": box.t, "cols": box.c, "v": box.v}
static func _consider(board: Array, perm: Array, cols: Array, combo: Array, cond: Array, box: Dictionary) -> void:
	if not _legal_place(board, perm, cols):
		return
	var b: Array = _copy_board(board)
	_apply_place(b, perm, cols)
	var v: int = _eval_board(_as_grid(b), combo, cond)
	if v > int(box.v):
		box.v = v
		box.t = perm.duplicate()
		box.c = cols.duplicate()

static func _place_scan(board: Array, tiles: Array, combo: Array, cond: Array, box: Dictionary) -> void:
	# full 4! x 5^4 is too slow in GDScript; try same-column, a few spreads, and a greedy fill
	var patterns: Array = [
		[0, 1, 2, 3], [1, 2, 3, 4], [0, 2, 3, 4], [0, 1, 3, 4], [0, 1, 2, 4],
		[0, 0, 1, 2], [1, 1, 2, 3], [2, 2, 3, 4], [3, 3, 4, 4], [0, 0, 0, 1],
		[4, 4, 4, 3], [2, 2, 2, 2], [1, 1, 1, 1], [3, 3, 3, 3], [0, 4, 0, 4],
	]
	for perm in _perms(tiles):
		for x in 5:
			_consider(board, perm, [x, x, x, x], combo, cond, box)
		for pat in patterns:
			_consider(board, perm, pat, combo, cond, box)
		# greedy: each tile takes the column that raises the eval most
		var b: Array = _copy_board(board)
		var cols: Array = []
		var ok := true
		for k in 4:
			var best_x := 0
			var best_v := -99999
			var found := false
			for x in 5:
				if (b[x] as Array).size() >= 5:
					continue
				var b2: Array = _copy_board(b)
				_drop(b2, x, str(perm[k]))
				var v: int = _eval_board(_as_grid(b2), combo, cond)
				if not found or v > best_v:
					found = true
					best_v = v
					best_x = x
			if not found:
				ok = false
				break
			_drop(b, best_x, str(perm[k]))
			cols.append(best_x)
		if ok:
			_consider(board, perm, cols, combo, cond, box)
static func _as_grid(board: Array) -> Array:
	var g: Array = []
	for x in 5:
		var col: Array = ["", "", "", "", ""]
		var stack: Array = board[x]
		for y in stack.size():
			col[y] = str(stack[y])
		g.append(col)
	return g
static func _enc_place(tiles: Array, cols: Array) -> String:
	return ",".join(tiles) + ";" + ",".join(cols.map(func(c): return str(int(c))))
static func _dec_place(s: String) -> Dictionary:
	var p: PackedStringArray = s.split(";")
	var tiles: Array = []
	var cols: Array = []
	if p.size() >= 1 and p[0] != "":
		for t in p[0].split(",", false):
			tiles.append(str(t))
	if p.size() >= 2 and p[1] != "":
		for c in p[1].split(",", false):
			cols.append(int(c))
	return {"tiles": tiles, "cols": cols}

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var R := XRng.new(hash([seed_v, 31]))
	var deck: Array = []
	for a in ANIM:
		for _k in 6:
			deck.append(a)
	XRng.shuffle(deck, R)
	var conds: Array = CONDS.duplicate(true)
	XRng.shuffle(conds, XRng.new(hash([seed_v, 47])))
	var order: Array = range(n)
	order.sort_custom(func(a, b): return posmod(int(a) + posmod(hash([seed_v, 17]), n), n) < posmod(int(b) + posmod(hash([seed_v, 17]), n), n))
	var P: Array = []
	for i in n:
		var cards: Array = [str(deck.pop_back()), str(deck.pop_back()), str(deck.pop_back())]
		P.append({
			"name": names[i], "cards": cards, "combo": [], "show": "", "cond": conds[i].duplicate(),
			"credits": 30, "pieces": 3, "vp": 0, "bid_g": "", "bid_n": -1, "bid_pl": "",
		})
	var bag_a: Array = []
	var bag_b: Array = []
	for a in ANIM:
		for _k in 4:
			bag_a.append(a)
			bag_b.append(a)
	XRng.shuffle(bag_a, XRng.new(hash([seed_v, 59])))
	XRng.shuffle(bag_b, XRng.new(hash([seed_v, 67])))
	var st := {
		"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "round": 0, "phase": "order", "order": order,
		"board": [[], [], [], [], []], "bag_a": bag_a, "bag_b": bag_b,
		"offer_a": [], "offer_b": [], "voids": 0, "last_tot": {"A": 0, "B": 0},
		"last_win": -1, "fwd": false,
	}
	return st

static func _deal_round(st: Dictionary) -> void:
	st.offer_a = []
	st.offer_b = []
	for _k in 4:
		if (st.bag_a as Array).size() > 0:
			st.offer_a.append((st.bag_a as Array).pop_back())
		if (st.bag_b as Array).size() > 0:
			st.offer_b.append((st.bag_b as Array).pop_back())
	st.voids = 0
	st.fwd = not bool(st.fwd)
	_clear_bids(st)

static func _clear_bids(st: Dictionary) -> void:
	for p in st.players:
		p.bid_g = ""
		p.bid_n = -1
		p.bid_pl = ""

static func _start_bid(st: Dictionary) -> void:
	st.round = int(st.round) + 1
	if int(st.round) > 5:
		_finish(st)
		return
	_deal_round(st)
	st.phase = "bid"
	if (st.offer_a as Array).size() < 4 and (st.offer_b as Array).size() < 4:
		_finish(st)

static func _finish(st: Dictionary) -> void:
	var g: Array = _grid(st)
	var sc: Array = []
	for i in st.n:
		var p: Dictionary = st.players[i]
		p.vp = _score_of(g, p.combo, p.cond)
		sc.append(int(p.vp))
	var top := -1
	var topn := 0
	for i in st.n:
		if int(st.players[i].vp) > top:
			top = int(st.players[i].vp)
			topn = 1
		elif int(st.players[i].vp) == top:
			topn += 1
	for i in st.n:
		var vp: int = int(st.players[i].vp)
		var d := 0
		if vp >= 2:
			d = 1
		elif vp <= 0:
			d = -1
		if topn == 1 and vp == top:
			d += 3
		st.players[i].pieces = maxi(0, int(st.players[i].pieces) + d)
	st.over = true
	st.phase = "over"

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	if str(st.phase) == "order":
		return range(int(st.n)).filter(func(i): return (st.players[i].combo as Array).is_empty())
	if str(st.phase) == "bid":
		return range(int(st.n)).filter(func(i): return int(st.players[i].bid_n) < 0 and int(st.players[i].credits) > 0)
	return []

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if str(st.phase) == "order":
		var cards: Array = st.players[i].cards
		for perm in _perms(cards):
			for r in 3:
				M.append({"id": "order:%s:%d" % [",".join(perm), r], "parts": ["First: " + ANAME[perm[0]], "Second: " + ANAME[perm[1]], "Show: " + ANAME[perm[r]]]})
		return M
	if str(st.phase) == "bid":
		var ch: int = int(st.players[i].credits)
		if ch <= 0:
			return M
		for gname in ["A", "B"]:
			var tiles: Array = st.offer_a if gname == "A" else st.offer_b
			if tiles.size() < 4:
				continue
			# placements: the best fit, or the tiles in the order shown dropped into columns
			var opts: Array = []
			var seen := {}
			var pl: Dictionary = _best_place(st.board, tiles, st.players[i].combo, st.players[i].cond)
			var enc0: String = _enc_place(pl.tiles, pl.cols)
			opts.append({"enc": enc0, "lab": "Best fit"})
			seen[enc0] = true
			var pats: Array = [[0, 0, 0, 0], [1, 1, 1, 1], [2, 2, 2, 2], [3, 3, 3, 3], [4, 4, 4, 4], [0, 1, 2, 3], [1, 2, 3, 4], [3, 2, 1, 0], [4, 3, 2, 1], [0, 2, 4, 2], [0, 0, 1, 1], [3, 3, 4, 4], [1, 1, 2, 2], [0, 1, 3, 4]]
			for pat in pats:
				if not _legal_place(st.board, tiles, pat):
					continue
				var enc1: String = _enc_place(tiles, pat)
				if seen.has(enc1):
					continue
				seen[enc1] = true
				opts.append({"enc": enc1, "lab": "Drop in columns " + "".join(pat.map(func(c): return COLS[int(c)]))})
			for v in range(1, ch + 1):
				for o in opts:
					M.append({"id": "bid:%s:%d:%s" % [gname, v, o.enc], "parts": ["Group %s" % gname, "%d credits" % v, o.lab]})
		return M
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if str(st.phase) == "order":
		for i in mv.keys():
			var id := str(mv[i])
			if not id.begins_with("order:"):
				continue
			var rest := id.substr(6)
			var parts: PackedStringArray = rest.split(":")
			var combo: Array = []
			for a in parts[0].split(",", false):
				combo.append(str(a))
			var r: int = int(parts[1]) if parts.size() > 1 else 0
			r = clampi(r, 0, 2)
			if combo.size() == 3:
				st.players[i].combo = combo
				st.players[i].show = str(combo[r])
		if turn(st).is_empty():
			var shown: Array = []
			for i in st.n:
				shown.append("%s shows %s" % [st.players[i].name, ANAME[st.players[i].show]])
			lines.append("Shown animals: " + ", ".join(shown) + ".")
			_start_bid(st)
			lines.append("Round 1. A: %s. B: %s." % [_tiles_lab(st.offer_a), _tiles_lab(st.offer_b)])
		return lines
	if str(st.phase) == "bid":
		for i in mv.keys():
			var id := str(mv[i])
			_take_bid(st, int(i), id)
		if turn(st).is_empty():
			lines.append_array(_resolve(st))
		return lines
	return lines

static func _tiles_lab(tiles: Array) -> String:
	var p: Array = []
	for a in tiles:
		p.append(ANAME[str(a)].substr(0, 1))
	return " ".join(p)

static func _take_bid(st: Dictionary, i: int, id: String) -> void:
	var p: Dictionary = st.players[i]
	if int(p.credits) <= 0:
		p.bid_g = ""
		p.bid_n = 0
		return
	var gname := "A"
	var n: int = 1
	var enc := ""
	if id.begins_with("bid:"):
		var rest := id.substr(4)
		var p1: int = rest.find(":")
		gname = rest.substr(0, p1)
		var rest2 := rest.substr(p1 + 1)
		var p2: int = rest2.find(":")
		n = int(rest2.substr(0, p2)) if p2 >= 0 else int(rest2)
		enc = rest2.substr(p2 + 1) if p2 >= 0 else ""
	if gname != "A" and gname != "B":
		gname = "A"
	n = clampi(n, 1, int(p.credits))
	var tiles: Array = st.offer_a if gname == "A" else st.offer_b
	var pl: Dictionary = _dec_place(enc)
	if pl.tiles.size() != 4 or not _legal_place(st.board, pl.tiles, pl.cols):
		pl = _best_place(st.board, tiles, p.combo, p.cond)
		enc = _enc_place(pl.tiles, pl.cols)
	p.bid_g = gname
	p.bid_n = n
	p.bid_pl = enc
	p.credits = int(p.credits) - n

static func _resolve(st: Dictionary) -> Array:
	var lines: Array = []
	var sum_a := 0
	var sum_b := 0
	var max_a := 0
	var max_b := 0
	var n_a := 0
	var n_b := 0
	var who_a := -1
	var who_b := -1
	for i in st.n:
		var p: Dictionary = st.players[i]
		var n: int = int(p.bid_n)
		if n <= 0:
			continue
		if str(p.bid_g) == "A":
			sum_a += n
			if n > max_a or (n == max_a and who_a >= 0 and TG.rot(st, i) < TG.rot(st, who_a)):
				# ties on max are a void, but track count
				pass
			if n > max_a:
				max_a = n
				n_a = 1
				who_a = i
			elif n == max_a:
				n_a += 1
		else:
			sum_b += n
			if n > max_b:
				max_b = n
				n_b = 1
				who_b = i
			elif n == max_b:
				n_b += 1
	st.last_tot = {"A": sum_a, "B": sum_b}
	var is_void := false
	var win_g := ""
	var winner := -1
	if sum_a == 0 and sum_b == 0:
		is_void = true
	elif sum_a == sum_b:
		is_void = true
	elif sum_a < sum_b:
		win_g = "A"
		winner = who_a
		if n_a != 1:
			is_void = true
	else:
		win_g = "B"
		winner = who_b
		if n_b != 1:
			is_void = true
	if is_void:
		# refund and rerun, same tiles
		for p in st.players:
			if int(p.bid_n) > 0:
				p.credits = int(p.credits) + int(p.bid_n)
		_clear_bids(st)
		st.voids = int(st.voids) + 1
		if int(st.voids) >= 8:
			lines.append("The auction is void eight times. Both groups leave the game.")
			_start_bid(st)
			if not st.over:
				lines.append("Round %d. A: %s. B: %s." % [int(st.round), _tiles_lab(st.offer_a), _tiles_lab(st.offer_b)])
		else:
			st.phase = "bid"
			lines.append("The auction is void. Credits are returned. A %d, B %d." % [sum_a, sum_b])
		return lines
	# place
	var tiles: Array = st.offer_a if win_g == "A" else st.offer_b
	var pl: Dictionary = _dec_place(st.players[winner].bid_pl)
	if pl.tiles.size() != 4 or not _legal_place(st.board, pl.tiles, pl.cols):
		pl = _best_place(st.board, tiles, st.players[winner].combo, st.players[winner].cond)
	_apply_place(st.board, pl.tiles, pl.cols)
	st.last_win = winner
	var places: Array = []
	for k in 4:
		var x: int = int(pl.cols[k])
		# after drop, height is the row (1-indexed)
		# reconstruct labels from current stacks is messy; use intended cols
		places.append("%s%s" % [COLS[x], ANAME[str(pl.tiles[k])].substr(0, 1)])
	lines.append("Credits: A %d, B %d. Group %s is placed: %s." % [sum_a, sum_b, win_g, ", ".join(places)])
	_start_bid(st)
	if st.over:
		var tops: Array = []
		for i in st.n:
			tops.append("%s %d" % [st.players[i].name, int(st.players[i].vp)])
		lines.append("Final scores: " + ", ".join(tops) + ".")
	else:
		lines.append("Round %d. A: %s. B: %s." % [int(st.round), _tiles_lab(st.offer_a), _tiles_lab(st.offer_b)])
	return lines

static func _bot_order(st: Dictionary, i: int) -> String:
	var cards: Array = st.players[i].cards
	var cond: Array = st.players[i].cond
	var best: Array = cards.duplicate()
	var best_r := 0
	var best_v := -1
	for perm in _perms(cards):
		var v := 10
		# unique middle helps P-L-P style; mixed is easier than three of a kind
		if str(perm[0]) == str(perm[2]) and str(perm[0]) != str(perm[1]):
			v += 8
		if str(perm[0]) != str(perm[1]) and str(perm[1]) != str(perm[2]):
			v += 4
		var r := 1
		for k in 3:
			if str(perm[k]) != str(cond[0]) and str(perm[k]) != str(cond[1]):
				r = k
				break
		v += posmod(hash([st.seed, 71, i, ",".join(perm)]), 3)
		if v > best_v:
			best_v = v
			best = perm
			best_r = r
	return "order:%s:%d" % [",".join(best), best_r]

static func _bot_bid(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var ch: int = int(p.credits)
	if ch <= 0:
		return "bid:A:1:"
	var left: int = 6 - int(st.round)
	var va := -99999
	var vb := -99999
	var pla: Dictionary = {"tiles": [], "cols": []}
	var plb: Dictionary = {"tiles": [], "cols": []}
	if (st.offer_a as Array).size() == 4:
		pla = _best_place(st.board, st.offer_a, p.combo, p.cond)
		va = int(pla.v)
	if (st.offer_b as Array).size() == 4:
		plb = _best_place(st.board, st.offer_b, p.combo, p.cond)
		vb = int(plb.v)
	var base: int = _eval_board(_grid(st), p.combo, p.cond)
	var da: int = va - base
	var db: int = vb - base
	var want := "A"
	var pl: Dictionary = pla
	var d: int = da
	if db > da or (db == da and posmod(hash([st.seed, st.round, i, 3]), 2) == 1):
		want = "B"
		pl = plb
		d = db
	# if the other group is only slightly worse, sometimes bid 1 there to inflate it
	var inflate := false
	if abs(da - db) <= 6 and ch >= 4 and left >= 2 and posmod(hash([st.seed, st.round, i, 11]), 5) == 0:
		inflate = true
		want = "B" if want == "A" else "A"
		pl = pla if want == "A" else plb
		d = 0
	var reserve: int = maxi(0, left - 1)
	var budget: int = maxi(1, ch - reserve)
	var share := 1
	if inflate:
		share = 1
	elif d >= 40:
		share = maxi(3, int(round(float(budget) * 0.55)))
	elif d >= 20:
		share = maxi(2, int(round(float(budget) * 0.35)))
	elif d >= 8:
		share = maxi(2, int(round(float(budget) * 0.2)))
	else:
		share = 1
	share = clampi(share + posmod(hash([st.seed, st.round, int(st.voids), 79, i]), 3), 1, budget)
	if (pl.get("tiles", []) as Array).size() != 4:
		pl = _best_place(st.board, st.offer_a if want == "A" else st.offer_b, p.combo, p.cond)
	var enc: String = _enc_place(pl.tiles, pl.cols)
	for v in [1, 2, 3, 5, 8, 12, budget, ch]:
		if v >= share and v <= budget:
			return "bid:%s:%d:%s" % [want, v, enc]
	return "bid:%s:%d:%s" % [want, budget, enc]

static func bot(st: Dictionary, i: int) -> String:
	if str(st.phase) == "order":
		return _bot_order(st, i)
	return _bot_bid(st, i)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		sc.append(float(st.players[i].pieces) + float(st.players[i].vp) * 0.001)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var combo := "?"
	if (p.combo as Array).size() == 3:
		combo = "-".join((p.combo as Array).map(func(a): return ANAME[a].substr(0, 1)))
	var cond := "%s>%s" % [ANAME[p.cond[0]].substr(0, 1), ANAME[p.cond[1]].substr(0, 1)]
	return "%s  %s  %d vp, %d Pieces, %d credits" % [combo, cond, int(p.vp), int(p.pieces), int(p.credits)]

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	# Flat garden: the 5x5 grid on the left, the two offers, choices and your cards on the right, rivals' cards along the top.
	var C: Array = []
	var info: Array = []
	var ordering: bool = str(st.phase) == "order"
	var lvl: int = sel.size()
	var opts: Array = []
	if me >= 0 and not st.over and (turn(st) as Array).has(me):
		for m in moves(st, me):
			var ok := true
			for k in lvl:
				if k >= (m.parts as Array).size() or m.parts[k] != sel[k]: ok = false
			if ok and lvl < (m.parts as Array).size() and not opts.has(m.parts[lvl]): opts.append(m.parts[lvl])
	if st.over:
		info.append("Over")
	elif ordering:
		info.append("Set your three animals and reveal one.")
	else:
		info.append("Round %d: A %s  /  B %s" % [int(st.round), _tiles_lab(st.offer_a), _tiles_lab(st.offer_b)])
		info.append("Last totals  A %d  B %d" % [int(st.last_tot.A), int(st.last_tot.B)])
	var g: Array = _grid(st)
	var G := 0.15
	var gx := -0.4
	var gz := 0.05
	for y in 5:
		for x in 5:
			var a: String = str(g[x][4 - y])
			var col: String = AHEX[a] if a != "" else "#2f3a2c"
			C.append({"x": gx + (x - 2) * G, "z": gz + (y - 2) * G, "w": 0.138, "d": 0.138, "h": 0.01, "col": col, "txt": "", "gt": a, "act": "", "sel": "", "tip": ANAME[a] if a != "" else "Empty"}.merged({"gl": "animal"} if a != "" else {}))
	for x in 5:
		C.append({"x": gx + (x - 2) * G, "z": gz + 2 * G + 0.1, "w": 0.1, "d": 0.045, "h": 0.01, "col": "#4a3a18", "txt": COLS[x], "act": ""})
	# the two offers
	for q in 2:
		var gn: String = "A" if q == 0 else "B"
		var tiles: Array = st.offer_a if q == 0 else st.offer_b
		var z := -0.3 + 0.16 * q
		var token := "Group " + gn
		var clk: String = token if opts.has(token) else ""
		C.append({"x": 0.1, "z": z, "w": 0.17, "d": 0.12, "h": 0.01, "col": "#5a4a22", "txt": "GROUP " + gn, "act": "", "sel": clk})
		for k in 4:
			var an: String = str(tiles[k]) if (not st.over and not ordering and k < tiles.size()) else ""
			C.append({"x": 0.27 + 0.115 * k, "z": z, "w": 0.105, "d": 0.105, "h": 0.01, "col": AHEX[an] if an != "" else "#2f3a2c", "txt": "", "gt": an, "act": "", "sel": clk, "tip": "Group " + gn}.merged({"gl": "animal"} if an != "" else {}))
	# the choice strip for the current step of your move
	if lvl >= 0 and not opts.is_empty() and not (lvl == 0 and not ordering):
		var heads: Array = ["Animal first", "Animal second", "Show one"] if ordering else ["Pick a group", "Credits to bid", "Where the tiles drop"]
		C.append({"x": 0.38, "z": -0.02, "w": 0.6, "d": 0.05, "h": 0.01, "col": "#3a2a0c", "txt": str(heads[mini(lvl, 2)]).to_upper(), "act": ""})
		var per: int = opts.size() if opts.size() <= 5 else (5 if str(opts[0]).length() > 4 else 10)
		var w: float = 0.6 / float(per) - 0.008
		for k in opts.size():
			var o: String = str(opts[k])
			var shown: String = o.trim_prefix("Drop in columns ").replace(" credits", "").trim_prefix("First: ").trim_prefix("Second: ").trim_prefix("Show: ")
			var gt := ""
			for an in ANIM:
				if ordering and ANAME[an] == shown: gt = an
			C.append({"x": 0.38 - 0.3 + w * 0.5 + (w + 0.008) * (k % per), "z": 0.06 + 0.075 * (k / per), "w": w, "d": 0.068, "h": 0.01, "col": AHEX[gt] if gt != "" else "#7a5a1c", "txt": shown if gt == "" else "", "gl": "animal" if gt != "" else "", "gt": gt, "act": "", "sel": o})
	# card hands: yours big, face up; the rest small and face down except the revealed animal
	var others: Array = []
	for j in st.n:
		if j != me: others.append(j)
	for oi in others.size():
		var j: int = others[oi]
		var pj: Dictionary = st.players[j]
		var hand: Array = (pj.combo as Array) if (pj.combo as Array).size() == 3 else (pj.cards as Array)
		var sidx: int = hand.find(str(pj.show)) if str(pj.show) != "" else -1
		var cx: float = (float(oi) - float(others.size() - 1) * 0.5) * 0.21
		C.append({"x": cx, "z": -0.61, "w": 0.2, "d": 0.045, "h": 0.01, "col": "#3a2a0c", "txt": str(pj.name), "act": ""})
		for k in hand.size():
			var an: String = str(hand[k])
			var up: bool = st.over or (not ordering and k == sidx)
			C.append({"x": cx + (float(k) - 1.0) * 0.062, "z": -0.53, "w": 0.056, "d": 0.08, "h": 0.02, "col": AHEX[an] if up else "#2c1f4a", "txt": "", "down": not up, "gl": "animal" if up else "", "gt": an if up else "", "act": ""})
	if me >= 0:
		var pm: Dictionary = st.players[me]
		var mh: Array = (pm.combo as Array) if (pm.combo as Array).size() == 3 else (pm.cards as Array)
		var ords: Array = ["1st", "2nd", "3rd"]
		for k in mh.size():
			var an: String = str(mh[k])
			C.append({"x": 0.2 + 0.15 * k, "z": 0.43, "w": 0.13, "d": 0.19, "h": 0.02, "col": AHEX[an], "txt": ("%s  %s" % [ords[k], ANAME[an]]) if (pm.combo as Array).size() == 3 else ANAME[an], "gl": "animal", "gt": an, "act": "", "mine": str(pm.show) == an and not ordering})
		C.append({"x": 0.38, "z": 0.61, "w": 0.62, "d": 0.06, "h": 0.01, "col": "#3a2a0c", "txt": "Condition: %s more than %s   %d credits   %d vp" % [ANAME[pm.cond[0]], ANAME[pm.cond[1]], int(pm.credits), int(pm.vp)], "act": ""})
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, _i: int) -> float:
	return 90.0 if str(st.phase) == "bid" else 60.0

static func on_timeout(st: Dictionary, i: int) -> String:
	if str(st.phase) == "order":
		var c: Array = st.players[i].cards
		return "order:%s:0" % ",".join(c)
	return _bot_bid(st, i)
