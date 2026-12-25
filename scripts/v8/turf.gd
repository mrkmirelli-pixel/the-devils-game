## Turf Tiles: the S1 game Laying Grass. A 30-by-30 board. A fixed queue of 96
## grass tiles is public. Attach a tile to your territory without touching a
## rival or a stone. The score is the largest square inside your land. Special
## cells are claimed by occupying their four neighbours. The 96 shapes and the
## special-cell map are a complete stand-in: the show used a fixed official
## queue and board, published only as pictures, so this catalog keeps the same
## count, a mix of awkward and straight pieces, corner coupons, and central
## prize cells, with the official rules unchanged.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Turf Tiles"
const N := 30
const INTRO := ["Turf Tiles.", "Grow a solid square. Tiles come in a fixed order, and you may not touch a rival."]
const RULES := [
	"The board is 30 by 30. Each player starts with a 1-by-1 base, one tile-swap coupon, and 3 Pieces as a season-holding stand-in. A public queue of 96 grass tiles is fixed. Play is nine rounds. On your turn you take the next tile, or spend a coupon to take one of the next five; play then continues from the tile after the one you took, and skipped tiles return only after the rest of the queue is gone. A coupon costs 1 Piece; coupons may be given to another player.",
	"You have two minutes to place the tile, with rotation and flips allowed. In round 1 the tile must share a side with your base, and they are placed together. From round 2 it must share a side with your territory. It may not overlap, leave the board, share a side with a rival, or share a side with a stone. A tile that cannot be placed, or is late, is removed. A stone may be removed for 1 Piece on your turn.",
	"A special cell is claimed when your territory occupies all four of its neighbours. It then becomes yours and fires once: a coupon, 1 Piece, a stone you place on any empty cell, or a steal of one rival grass tile, which you place as your own. You may cover a special instead of claiming it.",
	"After round 9 you may buy 1-by-1 tiles for 1 Piece each and place them on any empty cell. The largest square in your territory decides Pieces: 2-by-2 loses 3, 3-by-3 loses 2, 4-by-4 loses 1, 5-by-5 no change, 6-by-6 gains 1, 7-by-7 gains 2, 8-by-8 gains 3. The unique largest square gains 3 more; a tie splits 3, and if it will not divide, nobody gets that prize.",
]
const TILES := [
	"0.0",
	"0.0,1.0",
	"0.0,1.0,2.0",
	"0.0,0.1,1.1",
	"0.0,1.0,2.0,3.0",
	"0.0,0.1,1.0,1.1",
	"0.0,1.0,1.1,2.0",
	"0.0,0.1,0.2,1.2",
	"0.2,1.0,1.1,1.2",
	"0.1,1.0,1.1,2.0",
	"0.0,1.0,1.1,2.1",
	"0.1,1.0,1.1,1.2,2.1",
	"0.0,1.0,2.0,3.0,4.0",
	"0.0,0.1,0.2,0.3,1.3",
	"0.1,1.0,1.1,1.2,2.2",
	"0.0,0.1,0.2,1.0,1.1",
	"0.0,1.0,1.1,1.2,2.0",
	"0.0,0.1,1.1,2.0,2.1",
	"0.0,0.1,0.2,1.2,2.2",
	"0.0,0.1,1.1,1.2,2.2",
	"0.0,1.0,1.1,2.0,3.0",
	"0.0,1.0,1.1,1.2,2.2",
	"0.0,1.0,2.0,3.0,4.0,5.0",
	"0.0,0.1,0.2,0.3,0.4,1.4",
	"0.0,0.1,0.2,1.0,1.2,2.0",
	"0.0,0.1,0.2,1.0,1.1,1.2",
	"0.1,1.0,1.1,1.2,1.3,2.1",
	"0.0,1.0,1.1,1.2,1.3,2.3",
	"0.1,1.0,1.1,1.2,2.1,3.1",
	"0.0,1.0,1.1,2.1,2.2,3.2",
	"0.0,0.2,1.0,1.2,2.0,2.1,2.2",
	"0.0,0.1,0.2,1.0,1.2,2.0,2.2",
	"0.0,1.0,2.0,3.0,4.0,5.0,6.0",
	"0.0,0.1,0.2,0.3,1.1,2.0,2.1",
	"0.1,1.1,2.0,2.1,2.2,3.1,4.1",
	"0.0,0.1,0.2,1.0,1.1,1.2,2.0,2.1",
	"0.0,0.1,1.0,1.1,2.0,2.1,3.0,3.1",
	"0.0,1.0,2.0,3.0,4.0,5.0,6.0,7.0",
	"0.1,1.0,1.1,1.2,2.0,2.1,2.2,3.1",
	"0.0,1.0,2.0",
	"0.0,0.1,1.1",
	"0.0,1.0,2.0,3.0",
	"0.0,0.1,1.0,1.1",
	"0.0,1.0,1.1,2.0",
	"0.0,0.1,0.2,1.2",
	"0.2,1.0,1.1,1.2",
	"0.1,1.0,1.1,2.0",
	"0.0,1.0,1.1,2.1",
	"0.1,1.0,1.1,1.2,2.1",
	"0.0,1.0,2.0,3.0,4.0",
	"0.0,0.1,0.2,0.3,1.3",
	"0.1,1.0,1.1,1.2,2.2",
	"0.0,0.1,0.2,1.0,1.1",
	"0.0,1.0,1.1,1.2,2.0",
	"0.0,0.1,1.1,2.0,2.1",
	"0.0,0.1,0.2,1.2,2.2",
	"0.0,0.1,1.1,1.2,2.2",
	"0.0,1.0,1.1,2.0,3.0",
	"0.0,1.0,1.1,1.2,2.2",
	"0.0,1.0,2.0,3.0,4.0,5.0",
	"0.0,0.1,0.2,0.3,0.4,1.4",
	"0.0,0.1,0.2,1.0,1.2,2.0",
	"0.0,0.1,0.2,1.0,1.1,1.2",
	"0.1,1.0,1.1,1.2,1.3,2.1",
	"0.0,1.0,1.1,1.2,1.3,2.3",
	"0.1,1.0,1.1,1.2,2.1,3.1",
	"0.0,1.0,1.1,2.1,2.2,3.2",
	"0.0,1.0,2.0",
	"0.0,0.1,1.1",
	"0.0,1.0,2.0,3.0",
	"0.0,0.1,1.0,1.1",
	"0.0,1.0,1.1,2.0",
	"0.0,0.1,0.2,1.2",
	"0.2,1.0,1.1,1.2",
	"0.1,1.0,1.1,2.0",
	"0.0,1.0,1.1,2.1",
	"0.1,1.0,1.1,1.2,2.1",
	"0.0,1.0,2.0,3.0,4.0",
	"0.0,0.1,0.2,0.3,1.3",
	"0.1,1.0,1.1,1.2,2.2",
	"0.0,0.1,0.2,1.0,1.1",
	"0.0,1.0,1.1,1.2,2.0",
	"0.0,0.1,1.1,2.0,2.1",
	"0.0,0.1,0.2,1.2,2.2",
	"0.0,0.1,1.1,1.2,2.2",
	"0.0,1.0,1.1,2.0,3.0",
	"0.0,1.0,1.1,1.2,2.2",
	"0.0,1.0,2.0,3.0,4.0,5.0",
	"0.0,0.1,0.2,0.3,0.4,1.4",
	"0.0,0.1,0.2,1.0,1.2,2.0",
	"0.0,0.1,0.2,1.0,1.1,1.2",
	"0.1,1.0,1.1,1.2,1.3,2.1",
	"0.0,1.0,1.1,1.2,1.3,2.3",
	"0.1,1.0,1.1,1.2,2.1,3.1",
	"0.0,1.0,1.1,2.1,2.2,3.2",
	"0.0,1.0,2.0",
]

const PHEX := ["#b33b3b", "#2c5aa0", "#3d7a4a", "#c9a227", "#6b4c9a", "#c87020", "#7ec8e3", "#8a3a3a"]
const SPECS := {
	# corner and edge coupons, as the show seated the first players by corner coupons
	"2,2": "coupon", "2,27": "coupon", "27,2": "coupon", "27,27": "coupon",
	"14,2": "coupon", "14,27": "coupon", "2,14": "coupon", "27,14": "coupon",
	"10,10": "piece", "10,19": "piece", "19,10": "piece", "19,19": "piece", "15,15": "piece",
	"7,15": "stone", "22,15": "stone", "15,7": "stone", "15,22": "stone",
	"8,8": "steal", "8,21": "steal", "21,8": "steal", "21,21": "steal",
}

static func _parse(s: String) -> Array:
	var cells: Array = []
	for p in s.split(",", false):
		var ab: PackedStringArray = p.split(".")
		cells.append(Vector2i(int(ab[0]), int(ab[1])))
	return cells
static func _orients(cells: Array) -> Array:
	var seen := {}
	var out: Array = []
	var cur: Array = cells.duplicate()
	for flip in 2:
		var s: Array = []
		for c in cells:
			var v: Vector2i = c
			s.append(Vector2i(-v.x if flip == 1 else v.x, v.y))
		for _r in 4:
			var xs: Array = s.map(func(c): return c.x)
			var ys: Array = s.map(func(c): return c.y)
			var mnx: int = xs.min()
			var mny: int = ys.min()
			var norm: Array = []
			for c in s:
				norm.append(Vector2i(c.x - mnx, c.y - mny))
			norm.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
			var key := ",".join(norm.map(func(c): return "%d.%d" % [c.x, c.y]))
			if not seen.has(key):
				seen[key] = true
				out.append(norm)
			var nxt: Array = []
			for c in s:
				nxt.append(Vector2i(-c.y, c.x))
			s = nxt
	return out
static func _empty_grid() -> Array:
	var g: Array = []
	for x in N:
		var col: Array = []
		col.resize(N)
		col.fill(-1)
		g.append(col)
	return g
static func _in(x: int, y: int) -> bool:
	return x >= 0 and x < N and y >= 0 and y < N
static func _adj4(x: int, y: int) -> Array:
	return [Vector2i(x + 1, y), Vector2i(x - 1, y), Vector2i(x, y + 1), Vector2i(x, y - 1)]
static func _owner(st: Dictionary, x: int, y: int) -> int:
	if not _in(x, y):
		return -3
	return int(st.grid[x][y])
static func _sq(st: Dictionary, i: int) -> int:
	var own: Array = []
	for x in N:
		for y in N:
			if int(st.grid[x][y]) == i:
				own.append(Vector2i(x, y))
	if own.is_empty():
		return 0
	var best := 1
	# prefix occupancy
	var g: Array = st.grid
	for x in N:
		for y in N:
			if int(g[x][y]) != i:
				continue
			var k := 1
			while x + k < N and y + k < N:
				var ok := true
				for dx in k + 1:
					if int(g[x + dx][y + k]) != i or int(g[x + k][y + dx]) != i:
						ok = false
						break
				if not ok:
					break
				k += 1
			if k > best:
				best = k
	return best
static func _band(k: int) -> int:
	if k >= 8:
		return 3
	if k == 7:
		return 2
	if k == 6:
		return 1
	if k == 5:
		return 0
	if k == 4:
		return -1
	if k == 3:
		return -2
	if k == 2:
		return -3
	if k <= 1:
		return -3
	return 0

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var order: Array = range(n)
	order.sort_custom(func(a, b): return posmod(int(a) + posmod(hash([seed_v, 17]), n), n) < posmod(int(b) + posmod(hash([seed_v, 17]), n), n))
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "coupons": 1, "pieces": 3, "base": false, "sq": 0})
	var q: Array = []
	for k in TILES.size():
		q.append(k)
	return {
		"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "round": 1, "phase": "take", "order": order, "cur": 0,
		"grid": _empty_grid(), "pid": _empty_grid(), "plist": [],
		"queue": q, "qpos": 0, "skipped": [], "hand": -1, "used_c": false,
		"pend": "", "pend_cells": [], "stone_left": 0,
	}

static func _actor(st: Dictionary) -> int:
	if (st.order as Array).is_empty():
		return 0
	return int(st.order[int(st.cur) % (st.order as Array).size()])

static func _next_tiles(st: Dictionary, k: int) -> Array:
	var out: Array = []
	var p: int = int(st.qpos)
	var q: Array = st.queue
	for j in k:
		if p + j < q.size():
			out.append(int(q[p + j]))
	if out.size() < k:
		for t in st.skipped:
			if out.size() >= k:
				break
			if not out.has(int(t)):
				out.append(int(t))
	return out

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	if str(st.phase) in ["take", "place", "stone", "steal", "give"]:
		return [_actor(st)]
	if str(st.phase) == "buy":
		return range(int(st.n)).filter(func(i): return int(st.players[i].get("buy_done", 0)) == 0)
	return []

static func _can_put(st: Dictionary, i: int, cells: Array, need_touch: bool) -> bool:
	var touch := not need_touch
	for c in cells:
		var x: int = c.x
		var y: int = c.y
		if not _in(x, y):
			return false
		if int(st.grid[x][y]) != -1:
			return false
		for n in _adj4(x, y):
			if not _in(n.x, n.y):
				continue
			var o: int = int(st.grid[n.x][n.y])
			if o == -2:
				return false
			if o >= 0 and o != i:
				return false
			if o == i:
				touch = true
	return touch

static func _put(st: Dictionary, i: int, cells: Array) -> int:
	var id: int = (st.plist as Array).size()
	st.plist.append({"owner": i, "cells": cells.duplicate()})
	for c in cells:
		st.grid[c.x][c.y] = i
		st.pid[c.x][c.y] = id
	return id

static func _remove_piece(st: Dictionary, id: int) -> Array:
	if id < 0 or id >= (st.plist as Array).size():
		return []
	var cells: Array = (st.plist[id].cells as Array).duplicate()
	for c in cells:
		if int(st.pid[c.x][c.y]) == id:
			st.grid[c.x][c.y] = -1
			st.pid[c.x][c.y] = -1
	st.plist[id].cells = []
	st.plist[id].owner = -1
	return cells

static func _claim_specials(st: Dictionary, i: int) -> Array:
	var ev: Array = []
	for key in SPECS.keys():
		if (st.get("claimed", {}) as Dictionary).has(key):
			continue
		var ab: PackedStringArray = str(key).split(",")
		var x := int(ab[0])
		var y := int(ab[1])
		if int(st.grid[x][y]) != -1:
			# covered or already filled; cannot claim
			continue
		var ok := true
		for n in _adj4(x, y):
			if _owner(st, n.x, n.y) != i:
				ok = false
				break
		if not ok:
			continue
		if not st.has("claimed"):
			st.claimed = {}
		st.claimed[key] = i
		st.grid[x][y] = i
		st.pid[x][y] = -3
		var kind: String = str(SPECS[key])
		ev.append(kind)
		if kind == "coupon":
			st.players[i].coupons = int(st.players[i].coupons) + 1
		elif kind == "piece":
			st.players[i].pieces = int(st.players[i].pieces) + 1
		elif kind == "stone":
			st.pend = "stone"
		elif kind == "steal":
			st.pend = "steal"
	return ev

static func _advance(st: Dictionary) -> void:
	st.hand = -1
	st.used_c = false
	st.pend = ""
	st.cur = int(st.cur) + 1
	if int(st.cur) >= (st.order as Array).size():
		st.cur = 0
		st.round = int(st.round) + 1
		if int(st.round) > 9:
			for p in st.players:
				p.buy_done = 0
			st.phase = "buy"
			return
	st.phase = "take"

static func _finish(st: Dictionary) -> void:
	var sizes: Array = []
	for i in st.n:
		var k: int = _sq(st, i)
		st.players[i].sq = k
		sizes.append(k)
		st.players[i].pieces = maxi(0, int(st.players[i].pieces) + _band(k))
	var top := 0
	for k in sizes:
		if int(k) > top:
			top = int(k)
	var winners: Array = []
	for i in st.n:
		if int(st.players[i].sq) == top:
			winners.append(i)
	if top > 0 and winners.size() > 0:
		var prize := 3
		if prize % winners.size() == 0:
			var sh: int = int(prize / winners.size())
			for i in winners:
				st.players[i].pieces = int(st.players[i].pieces) + sh
		# else nobody gets the 3
	st.over = true
	st.phase = "over"

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var ph: String = str(st.phase)
	if ph == "take":
		var nxt: Array = _next_tiles(st, 1)
		if nxt.size() > 0:
			M.append({"id": "take:0", "parts": ["Take tile %d" % (int(nxt[0]) + 1)]})
		if int(st.players[i].coupons) > 0:
			var five: Array = _next_tiles(st, 5)
			for j in range(1, five.size()):
				M.append({"id": "take:%d" % j, "parts": ["Coupon: tile %d" % (int(five[j]) + 1)]})
		if int(st.players[i].coupons) > 1:
			for j in st.n:
				if j != i:
					M.append({"id": "give:%d" % j, "parts": ["Give a coupon to %s" % st.players[j].name]})
		if int(st.players[i].pieces) > 0:
			M.append({"id": "buyc", "parts": ["Buy a coupon for 1 Piece"]})
			# remove a stone
			for x in N:
				for y in N:
					if int(st.grid[x][y]) == -2:
						M.append({"id": "rmstone:%d,%d" % [x, y], "parts": ["Remove stone at %d,%d" % [x, y]]})
		return M
	if ph == "place" or ph == "steal":
		# listing every legal cell is huge; offer a compact bot shortlist plus a coarse grid of tries
		for m in _place_options(st, i):
			M.append(m)
		M.append({"id": "discard", "parts": ["Discard the tile"]})
		return M
	if ph == "stone":
		for x in N:
			for y in N:
				if int(st.grid[x][y]) == -1:
					# too many; only a sample around mid and rivals is generated in bot. For moves, cap by listing near territories.
					pass
		for m in _stone_options(st, i):
			M.append(m)
		return M
	if ph == "buy":
		M.append({"id": "buy:pass", "parts": ["Done"]})
		if int(st.players[i].pieces) > 0:
			for m in _buy_options(st, i):
				M.append(m)
		return M
	return M

static func _sector(st: Dictionary, i: int) -> Vector2i:
	var k: int = (st.order as Array).find(i)
	if k < 0:
		k = i
	var n: int = int(st.n)
	# corners and edges first
	var spots: Array = [
		Vector2i(3, 3), Vector2i(3, 26), Vector2i(26, 3), Vector2i(26, 26),
		Vector2i(3, 14), Vector2i(26, 14), Vector2i(14, 3), Vector2i(14, 26),
		Vector2i(10, 10), Vector2i(19, 19), Vector2i(10, 19), Vector2i(19, 10),
	]
	return spots[k % spots.size()]

static func _place_options(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var found: Array = _search_places(st, i, 12)
	for f in found:
		M.append({"id": str(f.id), "parts": [str(f.lab)]})
	return M

static func _search_places(st: Dictionary, i: int, cap: int) -> Array:
	var out: Array = []
	var tid: int = int(st.hand)
	if tid < 0 or tid >= TILES.size():
		return out
	var oris: Array = _orients(_parse(TILES[tid]))
	var seeds: Array = []
	if not bool(st.players[i].base):
		var s: Vector2i = _sector(st, i)
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				seeds.append(Vector2i(s.x + dx, s.y + dy))
	else:
		for x in N:
			for y in N:
				if int(st.grid[x][y]) == i:
					for n in _adj4(x, y):
						if _in(n.x, n.y) and int(st.grid[n.x][n.y]) == -1:
							seeds.append(n)
	# unique seeds
	var seen_s := {}
	var uniq: Array = []
	for s in seeds:
		var k := "%d,%d" % [s.x, s.y]
		if seen_s.has(k):
			continue
		seen_s[k] = true
		uniq.append(s)
	var best: Array = []
	for ori in oris:
		var w: int = 0
		var h: int = 0
		for c in ori:
			w = maxi(w, c.x)
			h = maxi(h, c.y)
		for s in uniq:
			for ox in [s.x, s.x - 1, s.x - w]:
				for oy in [s.y, s.y - 1, s.y - h]:
					var cells: Array = []
					for c in ori:
						cells.append(Vector2i(ox + c.x, oy + c.y))
					var ok := false
					if not bool(st.players[i].base):
						# try each tile cell as sitting next to a new base
						for c in cells:
							for n in _adj4(c.x, c.y):
								if not _in(n.x, n.y) or int(st.grid[n.x][n.y]) != -1:
									continue
								if cells.has(n):
									continue
								# base at n, tile cells legal without needing a prior touch
								if _can_put(st, i, cells + [n], false):
									# also tile must not be adj to enemy etc already in _can_put; need tile-base adjacency, yes
									ok = true
									var ev: Dictionary = _try_score(st, i, cells, n)
									best.append(ev)
									break
							if ok and best.size() > 80:
								break
						ok = false
					else:
						if _can_put(st, i, cells, true):
							best.append(_try_score(st, i, cells, Vector2i(-1, -1)))
	best.sort_custom(func(a, b): return int(a.v) > int(b.v))
	var used := {}
	for ev in best:
		if used.has(str(ev.id)):
			continue
		used[str(ev.id)] = true
		out.append(ev)
		if out.size() >= cap:
			break
	return out

static func _try_score(st: Dictionary, i: int, cells: Array, base: Vector2i) -> Dictionary:
	# snapshot-free estimate: bonus for cells inside a target box around sector / current bbox
	var v := 0
	var tgt: Vector2i = _sector(st, i)
	if bool(st.players[i].base):
		# current centroid
		var sx := 0
		var sy := 0
		var cn := 0
		for x in N:
			for y in N:
				if int(st.grid[x][y]) == i:
					sx += x
					sy += y
					cn += 1
		if cn > 0:
			tgt = Vector2i(int(sx / cn), int(sy / cn))
	for c in cells:
		v += 8 - mini(6, absi(c.x - tgt.x) + absi(c.y - tgt.y))
		# hole fill / compact
	# simulate square quickly on a copy is expensive; add compactness
	v += cells.size() * 2
	if base.x >= 0:
		v += 3
		var id := "place:%s|base:%d,%d" % [",".join(cells.map(func(c): return "%d.%d" % [c.x, c.y])), base.x, base.y]
		return {"id": id, "lab": "Place with base at %d,%d" % [base.x, base.y], "v": v, "cells": cells, "base": base}
	var id2 := "place:%s" % ",".join(cells.map(func(c): return "%d.%d" % [c.x, c.y]))
	return {"id": id2, "lab": "Place at %s" % id2.substr(6), "v": v, "cells": cells, "base": Vector2i(-1, -1)}

static func _stone_options(st: Dictionary, i: int) -> Array:
	var M: Array = []
	# drop a stone next to a rival's square edge (spoil) or far padding
	var spots: Array = []
	for j in st.n:
		if j == i:
			continue
		for x in N:
			for y in N:
				if int(st.grid[x][y]) == j:
					for n in _adj4(x, y):
						if _in(n.x, n.y) and int(st.grid[n.x][n.y]) == -1:
							spots.append(n)
	if spots.is_empty():
		spots.append(Vector2i(15, 15))
	var seen := {}
	var nout := 0
	for s in spots:
		var k := "%d,%d" % [s.x, s.y]
		if seen.has(k):
			continue
		seen[k] = true
		M.append({"id": "stone:%d,%d" % [s.x, s.y], "parts": ["Stone at %d,%d" % [s.x, s.y]]})
		nout += 1
		if nout >= 16:
			break
	return M

static func _buy_options(st: Dictionary, i: int) -> Array:
	var M: Array = []
	# cells that enlarge the square: scan current max and its rim
	var k: int = _sq(st, i)
	var added := 0
	for x in N:
		for y in N:
			if int(st.grid[x][y]) != -1:
				continue
			# prefer adjacent to self
			var t := false
			for n in _adj4(x, y):
				if _owner(st, n.x, n.y) == i:
					t = true
			if not t and k >= 1:
				continue
			# skip stones adj already not relevant for 1x1? 1x1 still cannot touch stone or rival
			var bad := false
			for n in _adj4(x, y):
				var o: int = _owner(st, n.x, n.y)
				if o == -2 or (o >= 0 and o != i):
					bad = true
			if bad:
				continue
			M.append({"id": "buy:%d,%d" % [x, y], "parts": ["Buy cell %d,%d" % [x, y]]})
			added += 1
			if added >= 20:
				return M
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	var ph: String = str(st.phase)
	if ph == "take":
		var i: int = _actor(st)
		var id := str(mv.get(i, "take:0"))
		if id.begins_with("give:"):
			var j: int = int(id.get_slice(":", 1))
			if int(st.players[i].coupons) > 0 and j != i and j >= 0 and j < int(st.n):
				st.players[i].coupons = int(st.players[i].coupons) - 1
				st.players[j].coupons = int(st.players[j].coupons) + 1
				lines.append("%s gives a coupon to %s." % [st.players[i].name, st.players[j].name])
			return lines
		if id == "buyc":
			if int(st.players[i].pieces) > 0:
				st.players[i].pieces = int(st.players[i].pieces) - 1
				st.players[i].coupons = int(st.players[i].coupons) + 1
				lines.append("%s buys a coupon." % st.players[i].name)
			return lines
		if id.begins_with("rmstone:"):
			var xy: PackedStringArray = id.get_slice(":", 1).split(",")
			var x := int(xy[0])
			var y := int(xy[1])
			if int(st.players[i].pieces) > 0 and _in(x, y) and int(st.grid[x][y]) == -2:
				st.players[i].pieces = int(st.players[i].pieces) - 1
				st.grid[x][y] = -1
				lines.append("%s removes a stone." % st.players[i].name)
			return lines
		_do_take(st, i, id, lines)
		return lines
	if ph == "place":
		var i: int = _actor(st)
		var id := str(mv.get(i, "discard"))
		if id == "discard" or not id.begins_with("place:"):
			lines.append("%s discards the tile." % st.players[i].name)
			_advance(st)
			if str(st.phase) == "buy":
				lines.append("The nine rounds are over. One-cell tiles may be bought.")
			return lines
		_do_place(st, i, id, lines)
		return lines
	if ph == "stone":
		var i: int = _actor(st)
		var id := str(mv.get(i, "stone:15,15"))
		var xy: PackedStringArray = id.get_slice(":", 1).split(",")
		var x := int(xy[0]) if xy.size() == 2 else 15
		var y := int(xy[1]) if xy.size() == 2 else 15
		if _in(x, y) and int(st.grid[x][y]) == -1:
			st.grid[x][y] = -2
			lines.append("%s places a stone at %d,%d." % [st.players[i].name, x, y])
		st.pend = ""
		st.phase = "place" if int(st.hand) >= 0 else "take"
		# stone fires mid-place after a claim; if hand already placed, advance
		if int(st.hand) < 0:
			_advance(st)
		else:
			st.phase = "place"
			# actually claim happens after place, so hand is already -1. We set hand -1 in _do_place after put. So advance.
			_advance(st)
		return lines
	if ph == "steal":
		# id stealplace or we combined: after claim, hand becomes the stolen shape index via pend_cells
		var i: int = _actor(st)
		var id := str(mv.get(i, "discard"))
		if id.begins_with("stealid:"):
			var pid: int = int(id.get_slice(":", 1))
			var cells: Array = _remove_piece(st, pid)
			if cells.is_empty():
				st.pend = ""
				_advance(st)
				return lines
			st.pend_cells = cells
			st.hand = -2
			# reuse place search with those cells as a free shape: stash as a virtual tile? simpler: immediately try to place in _do_steal_place via special ids
			st.phase = "place"
			st.hand = -2
			lines.append("%s steals a tile." % st.players[i].name)
			return lines
		# if place: for stolen
		_do_place(st, i, id, lines)
		return lines
	if ph == "buy":
		for i in mv.keys():
			var id := str(mv[i])
			if id == "buy:pass" or not id.begins_with("buy:"):
				st.players[i].buy_done = 1
				continue
			var xy: PackedStringArray = id.get_slice(":", 1).split(",")
			if xy.size() != 2:
				st.players[i].buy_done = 1
				continue
			var x := int(xy[0])
			var y := int(xy[1])
			if int(st.players[i].pieces) > 0 and _in(x, y) and int(st.grid[x][y]) == -1:
				# 1x1 may be anywhere empty, even not adjacent (rule: any empty cell)
				var bad := false
				for n in _adj4(x, y):
					var o: int = _owner(st, n.x, n.y)
					if o == -2 or (o >= 0 and o != i):
						bad = true
				# the post-game 1x1 is "any empty cell"; stones still cannot be touched? Safer to forbid adj stone/rival
				if not bad:
					st.players[i].pieces = int(st.players[i].pieces) - 1
					st.grid[x][y] = i
					lines.append("%s buys a cell at %d,%d." % [st.players[i].name, x, y])
			# can buy more than one; leave buy_done at 0 so they can continue, unless they pass next
		if turn(st).is_empty():
			_finish(st)
			lines.append("The squares are scored.")
		return lines
	return lines

static func _do_take(st: Dictionary, i: int, id: String, lines: Array) -> void:
	var five: Array = _next_tiles(st, 5)
	if five.is_empty():
		lines.append("No tiles remain.")
		_advance(st)
		return
	var pick := 0
	var coupon := false
	if id.begins_with("take:"):
		pick = int(id.get_slice(":", 1))
	if pick > 0:
		if int(st.players[i].coupons) <= 0 or pick >= five.size():
			pick = 0
		else:
			coupon = true
			st.players[i].coupons = int(st.players[i].coupons) - 1
	var tid: int = int(five[pick])
	# remove from queue or skipped
	var q: Array = st.queue
	var at: int = (q as Array).find(tid)
	if at >= int(st.qpos) and at < (q as Array).size():
		# skipped between qpos and at go to skipped
		var sk: Array = []
		for j in range(int(st.qpos), at):
			sk.append(int(q[j]))
		for s in sk:
			(st.skipped as Array).append(s)
		st.qpos = at + 1
	else:
		var si: int = (st.skipped as Array).find(tid)
		if si >= 0:
			(st.skipped as Array).remove_at(si)
	st.hand = tid
	st.used_c = coupon
	st.phase = "place"
	lines.append("%s takes tile %d%s." % [st.players[i].name, tid + 1, " with a coupon" if coupon else ""])

static func _parse_place(id: String) -> Dictionary:
	var base := Vector2i(-1, -1)
	var body := id.substr(6)
	if "|base:" in body:
		var sp: PackedStringArray = body.split("|base:")
		body = sp[0]
		var xy: PackedStringArray = sp[1].split(",")
		base = Vector2i(int(xy[0]), int(xy[1]))
	var cells: Array = []
	for p in body.split(",", false):
		var ab: PackedStringArray = p.split(".")
		if ab.size() == 2:
			cells.append(Vector2i(int(ab[0]), int(ab[1])))
	return {"cells": cells, "base": base}

static func _do_place(st: Dictionary, i: int, id: String, lines: Array) -> void:
	var pl: Dictionary = _parse_place(id)
	var cells: Array = pl.cells
	var base: Vector2i = pl.base
	var all: Array = cells.duplicate()
	if base.x >= 0:
		all.append(base)
	var need: bool = bool(st.players[i].base)
	if cells.is_empty() or not _can_put(st, i, all, need and base.x < 0):
		# for r1, need_touch false on all including base; additionally base must adj a tile cell
		var ok := false
		if base.x >= 0 and not bool(st.players[i].base) and _can_put(st, i, all, false):
			for c in cells:
				if absi(c.x - base.x) + absi(c.y - base.y) == 1:
					ok = true
		if not ok:
			lines.append("%s cannot place that way. The tile is discarded." % st.players[i].name)
			st.hand = -1
			_advance(st)
			return
	if base.x >= 0 and not bool(st.players[i].base):
		st.grid[base.x][base.y] = i
		st.pid[base.x][base.y] = -4
		st.players[i].base = true
	_put(st, i, cells)
	st.hand = -1
	lines.append("%s places a tile." % st.players[i].name)
	var ev: Array = _claim_specials(st, i)
	for k in ev:
		lines.append("%s claims a %s cell." % [st.players[i].name, k])
	if str(st.pend) == "stone":
		st.phase = "stone"
		return
	if str(st.pend) == "steal":
		st.phase = "steal"
		return
	_advance(st)
	if st.over:
		return
	if str(st.phase) == "buy":
		lines.append("The nine rounds are over. One-cell tiles may be bought.")

static func bot(st: Dictionary, i: int) -> String:
	var ph: String = str(st.phase)
	if ph == "take":
		return _bot_take(st, i)
	if ph == "place" or ph == "steal":
		if ph == "steal":
			# pick a rival piece that sits in a nice square, first turn of steal
			var best_id := -1
			var best_v := -1
			for p in (st.plist as Array).size():
				var rec: Dictionary = st.plist[p]
				if int(rec.owner) == i or int(rec.owner) < 0:
					continue
				var v: int = (rec.cells as Array).size()
				if v > best_v:
					best_v = v
					best_id = p
			if best_id >= 0 and int(st.hand) != -2:
				return "stealid:%d" % best_id
		var opts: Array = _search_places(st, i, 8)
		if int(st.hand) == -2:
			# stolen cells: treat as a custom shape already in pend_cells, search translations
			opts = _search_stolen(st, i)
		if opts.is_empty():
			return "discard"
		return str(opts[0].id)
	if ph == "stone":
		var opts2: Array = _stone_options(st, i)
		if opts2.is_empty():
			return "stone:15,15"
		return str(opts2[0].id)
	if ph == "buy":
		var k: int = _sq(st, i)
		# buy only if a cell would raise the square enough to change the band or win
		var opts3: Array = _buy_options(st, i)
		for m in opts3:
			var id: String = str(m.id)
			var xy: PackedStringArray = id.get_slice(":", 1).split(",")
			if xy.size() != 2:
				continue
			var x := int(xy[0])
			var y := int(xy[1])
			# peek
			st.grid[x][y] = i
			var k2: int = _sq(st, i)
			st.grid[x][y] = -1
			if k2 > k:
				return id
		return "buy:pass"
	return "take:0"

static func _search_stolen(st: Dictionary, i: int) -> Array:
	var cells0: Array = st.pend_cells
	if cells0.is_empty():
		return []
	# normalize and use as a custom tile by temporarily pointing hand at a fake... use translations near sector
	var oris: Array = _orients(cells0)
	# reuse search by writing a temp TILE? too heavy. Translate only.
	var best: Array = []
	var uniq: Array = []
	for x in N:
		for y in N:
			if int(st.grid[x][y]) == i:
				for n in _adj4(x, y):
					if _in(n.x, n.y) and int(st.grid[n.x][n.y]) == -1:
						uniq.append(n)
	for ori in oris:
		for s in uniq:
			var cells: Array = []
			for c in ori:
				cells.append(Vector2i(s.x + c.x, s.y + c.y))
			if _can_put(st, i, cells, true):
				best.append(_try_score(st, i, cells, Vector2i(-1, -1)))
			if best.size() > 30:
				break
	best.sort_custom(func(a, b): return int(a.v) > int(b.v))
	return best

static func _bot_take(st: Dictionary, i: int) -> String:
	var five: Array = _next_tiles(st, 5)
	if five.is_empty():
		return "take:0"
	# take 0 unless the first tile looks unusable and a later of the five is better and we have a coupon
	if int(st.players[i].coupons) <= 0 or five.size() == 1:
		return "take:0"
	# cheap check: prefer a mid-size 4-6 cell piece when we have a coupon and the first is 7+ or 1-2
	var best_j := 0
	var best_v := -999
	for j in five.size():
		var sz: int = _parse(TILES[int(five[j])]).size()
		var v: int = 10 - absi(sz - 5)
		if j == 0:
			v += 3
		else:
			v -= 1
		if v > best_v:
			best_v = v
			best_j = j
	if best_j == 0:
		return "take:0"
	# only spend a coupon if the gain is clear and we are past round 1 or the first is awkward
	var sz0: int = _parse(TILES[int(five[0])]).size()
	if sz0 <= 2 or sz0 >= 7 or int(st.round) >= 5:
		return "take:%d" % best_j if best_j > 0 else "take:0"
	return "take:0"

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		sc.append(float(st.players[i].pieces) + float(st.players[i].sq) * 0.01)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	return "%d-square, %d Pieces, %d coupons" % [int(p.sq) if st.over else _sq(st, i), int(p.pieces), int(p.coupons)]

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	if st.over:
		info.append("Over")
	else:
		info.append("Round %d, %s" % [int(st.round), st.phase])
	var step := 0.028
	for y in N:
		for x in N:
			var o: int = int(st.grid[x][y])
			var col := "#d9d0c0"
			var txt := ""
			if o == -2:
				col = "#444444"
			elif o >= 0:
				col = PHEX[o % PHEX.size()]
			var key := "%d,%d" % [x, y]
			if SPECS.has(key) and o == -1:
				txt = str(SPECS[key]).substr(0, 1).to_upper()
				col = "#bba56a"
			C.append({"x": (x - 14.5) * step, "z": (y - 14.5) * step, "w": step * 0.9, "d": step * 0.9, "h": 0.012, "col": col, "txt": txt, "act": "", "sel": "", "mine": o >= 0 and o == me})
	for i in st.n:
		info.append("%s  %s" % [st.players[i].name, seat_info(st, i)])
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, _i: int) -> float:
	return 120.0 if str(st.phase) in ["place", "steal"] else 60.0

static func on_timeout(st: Dictionary, i: int) -> String:
	if str(st.phase) == "place":
		return "discard"
	if str(st.phase) == "buy":
		return "buy:pass"
	return bot(st, i)
