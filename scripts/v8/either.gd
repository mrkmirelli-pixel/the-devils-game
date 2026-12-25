extends RefCounted
## S3 day 1 main match: Either Or (양자택일).
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Either Or"
const INTRO := ["Either Or.", "Ten choices and four mini-games, each revealed only when its turn comes."]
const RULES := [
	"Sixteen play. You make ten sealed terminal choices and play four mini-games in a fixed order, none announced in advance. Running scores are shown whenever they change. Places 1-6 go to the living quarters, 7-14 to prison, and the last two are eliminated, unless choice 9 changes that. First place receives the Alliance token and may bring one prison-bound player into the living quarters. Players start with 3 Pieces as a season-holding stand-in. A table smaller than 16 scales the living cut, the public-interest and contribution thresholds, and the park size; leftover seats above 16 sit out.",
	"Choice 1: 1 Piece if you finish in the living quarters, or 2 Pieces if you finish in prison. An eliminated player receives neither. Mini-game 1, Count the Cubes: type the number of cubes in a stacked figure. A wrong answer locks you out for 20 seconds. It ends when all but one have answered correctly; that order is the priority ranking that breaks later ties. Official lockouts are real time; in this engine Genius bots answer correctly and a seeded solve-time sets the order, so seats stay fair.",
	"Choice 2, before Count the Rectangles: play as a team of three, or alone. Teams cannot change. A rectangle of whole cells whose numbers sum to the target counts, including a single cell; empty cells are 0. Buzz and answer within 10 seconds; a wrong answer shuts the whole team out of that problem. First to two correct answers wins and drops out. The mini-game ends when at least half the teams, solos included, have won. A cap of 20 problems is a stand-in. Official boards were printed only as pictures; each match uses seeded boards with a computed count.",
	"Choice 3, after the count: a team's representative is the member with the most correct answers, ties by priority. A winning team of three, by majority, shares 7 as Monopoly (5 for the representative, 1 each for the others) or Devotion (1 and 3, 3). A losing team's representative alone chooses Sacrifice (representative -3) or Rebuke (the other two -2 each). Each solo chooses Challenge (an extra problem: the first correct answer earns 3 Pieces, the others lose 3 points; a lone challenger wins the Pieces without a problem) or Safety (-1, even if they already won).",
	"Choice 4: Greater Good, if a majority choose it (9 of 16), adds a prize token and each player gains 1 Piece (the official prize mission); Personal Gain gives 5 points to each player who chose it. An 8-8 split fails. Choice 5, at the start of Lay the Grass: 5 points now, or a preview of choices 6-8. Choice 6: Aggressive doubles the tile's points if it is placed and costs 4 if it is not; Defensive lets you cut up to two adjacent squares when you place, not the numbered square, and not if that would split the tile or open a hole in its middle. Choice 7: Win-win, name a partner who also chose it (the pair must be mutual); touching sides score that many extra points, split by agreement. Containment: +5 if you place and the number who place is at most 9 (scaled at a smaller table). A disagreement on the split is divided evenly, remainder to the higher priority, a stand-in. Choice 8: Street Tree, place one tree (only a holed square may cover it); or Manhole, place one +1 and one -1 (covering them adds or subtracts 1). Manholes are placed first, then trees (not on a manhole), then tiles.",
	"Lay the Grass uses a 114-cell park at 16 players (7 times the seats plus 2 at a smaller table, a stand-in: the official diagram and the printed 114 did not match). Seven official tiles, numbers 3, 4, 6, 7, 9, 11 and 13, may be rotated but not flipped. Several players may pick the same type. Lowest score picks first, ties by priority; placement is from the lowest number, then priority. A placed tile scores its number. Choice 9: players may offer Pieces; if they hand in at least 8 (scaled) the last place alone is eliminated, otherwise two are. Offers are returned if the pot falls short. Choice 10: Nomination, if at least 8 choose it (scaled), lets a candidate challenge anyone above them, never the same player twice; a nominated player who wins gains 1 Piece. Ladder, if at least 9 choose it, challenges only the player directly above. Memory Poker: 16 of 52 cards are shown for 20 seconds, then three shared cards; each of the two players picks two of the 16 to make the best five-card hold'em hand with the shared cards. Suits are not compared as kickers. From here only rank decides the result, not points. The first of the last-place seats challenges first, then the next. A winning candidate moves up one; the loser swaps with the seat immediately below them. A losing candidate's run ends. Anyone newly pushed into the last places who has never been a candidate challenges next. Genius bots remember a seeded subset of the 16 cards, not the whole spread. A tied poker hand is a loss for the candidate, a stand-in so a climb must be strict.",
]

# Official tiles from the namu diagrams: 0 solid, 1 hole, 2 number.
const TSH := [
	[[0, 0, 0], [1, 0, 0], [2, 0, 0], [0, 1, 0], [1, 1, 2], [2, 1, 0], [0, 2, 0], [1, 2, 0], [2, 2, 0], [1, 3, 0]],
	[[0, 0, 0], [1, 0, 0], [0, 1, 1], [1, 1, 2], [0, 2, 0], [1, 2, 0], [2, 2, 1], [0, 3, 0], [1, 3, 0]],
	[[1, 0, 0], [2, 0, 1], [1, 1, 0], [2, 1, 2], [0, 2, 1], [1, 2, 0], [0, 3, 1], [1, 3, 0]],
	[[1, 0, 1], [1, 1, 0], [2, 1, 2], [0, 2, 1], [1, 2, 0], [2, 2, 1], [0, 3, 1]],
	[[1, 0, 1], [0, 1, 0], [1, 1, 2], [0, 2, 1], [1, 2, 1], [1, 3, 1], [1, 4, 1]],
	[[0, 0, 1], [1, 0, 1], [1, 1, 1], [2, 1, 2], [2, 2, 1], [3, 2, 1], [3, 3, 1]],
	[[0, 0, 1], [1, 0, 1], [2, 0, 2], [0, 1, 1], [1, 1, 1], [2, 1, 1], [0, 2, 1], [1, 2, 1], [2, 2, 1]],
]
const TNO := [3, 4, 6, 7, 9, 11, 13]
const SIM := ["ch1", "ch2", "ch4", "ch5", "ch6", "ch7", "ch8", "ch9", "ch10", "ch3w", "ch3l", "ch3s", "cubes", "rect", "ch3d"]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({
			"name": names[i], "pieces": 3, "pts": 0, "in": false,
			"ch": -1, "ch1": -1, "pay": 0, "info": false,
			"team": -1, "rep": false, "solo": true, "wins": 0, "buzz": 0,
			"ans": -9999, "outp": false,
			"tile": -1, "placed": false, "cells": [],
			"agg": false, "def": false, "ww": false, "con": false,
			"tree": false, "man": false, "partner": -1, "share": -1,
			"m1": -1, "tr": -1, "seen": [], "pick": [-1, -1], "used": [],
		})
	var st := {
		"n": n, "players": P, "over": false,
		"rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "clock": 0, "out": [], "play": [],
		"phase": "ch1", "prio": [], "stand": [],
		"cube": 0, "heights": [],
		"teams": [], "prob": 0, "target": 0, "grid": [], "gans": 0,
		"needw": 0, "elim": 2, "live": 0, "rescued": -1,
		"mode": "ladder", "cand": -1, "opp": -1, "queue": [], "ever": [],
		"board16": [], "shared": [], "duel": 0,
		"park": {}, "trees": {}, "mh": {},
	}
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var nplay: int = mini(n, 16)
	for j in nplay:
		var s: int = int(order[j])
		st.players[s].in = true
		st.play.append(s)
	for j in range(nplay, n):
		st.out.append(int(order[j]))
	st.prio = st.play.duplicate()
	st.stand = st.play.duplicate()
	st.live = _living_cut(nplay, 2)
	_make_cube(st)
	return st

static func _nplay(st: Dictionary) -> int:
	return (st.play as Array).size()

static func _living_cut(nplay: int, elim: int) -> int:
	var liv: int = maxi(1, int(round(6.0 * float(nplay) / 16.0)))
	if liv + elim > nplay:
		liv = maxi(1, nplay - elim)
	return liv

static func _thr(nplay: int, of16: int) -> int:
	return maxi(1, int(round(float(of16) * float(nplay) / 16.0)))

static func _is_in(st: Dictionary, i: int) -> bool:
	return i >= 0 and i < int(st.n) and bool(st.players[i].in)

static func _ix(arr: Array, v: int) -> int:
	for j in arr.size():
		if int(arr[j]) == v:
			return j
	return -1

static func _better(st: Dictionary, a: int, b: int) -> bool:
	var pa: int = int(st.players[a].pts)
	var pb: int = int(st.players[b].pts)
	if pa != pb:
		return pa > pb
	return _ix(st.prio, a) < _ix(st.prio, b)

static func _stand_pts(st: Dictionary) -> Array:
	var a: Array = st.play.duplicate()
	a.sort_custom(func(x, y): return _better(st, int(x), int(y)))
	return a

static func _make_cube(st: Dictionary) -> void:
	var R := XRng.new(hash([int(st.seed), 31]))
	var w: int = 5 + R.pick_i(4)
	var d: int = 5 + R.pick_i(4)
	var H: Array = []
	var left: int = 3 + R.pick_i(4)
	for y in d:
		var row: Array = []
		var h: int = left
		for x in w:
			h = maxi(1, h - R.pick_i(2))
			row.append(h)
		H.append(row)
		left = maxi(1, left - R.pick_i(2))
	var tot := 0
	for row2 in H:
		for v in row2:
			tot += int(v)
	st.heights = H
	st.cube = tot

static func _rect_sum(grid: Array, r1: int, c1: int, r2: int, c2: int) -> int:
	var s := 0
	for r in range(r1, r2 + 1):
		for c in range(c1, c2 + 1):
			s += int(grid[r][c])
	return s

static func _rect_count(grid: Array, target: int) -> int:
	var h: int = grid.size()
	var w: int = (grid[0] as Array).size() if h > 0 else 0
	var n := 0
	for r1 in h:
		for r2 in range(r1, h):
			for c1 in w:
				for c2 in range(c1, w):
					if _rect_sum(grid, r1, c1, r2, c2) == target:
						n += 1
	return n

static func _new_problem(st: Dictionary) -> void:
	st.clock = int(st.clock) + 1
	var R := XRng.new(hash([int(st.seed), int(st.prob), int(st.clock), 43]))
	var grid: Array = []
	var tgt := 0
	var ans := 0
	var ok := false
	for _try in 40:
		var h: int = 3 + R.pick_i(3)
		var w: int = 3 + R.pick_i(3)
		grid = []
		for r in h:
			var row: Array = []
			for c in w:
				if R.f() < 0.25:
					row.append(0)
				else:
					var v: int = 1 + R.pick_i(8)
					if R.f() < 0.2:
						v = -v
					row.append(v)
			grid.append(row)
		tgt = -4 + R.pick_i(13)
		ans = _rect_count(grid, tgt)
		if ans >= 1 and ans <= 20:
			ok = true
			break
	if not ok:
		grid = [[1, 0], [0, 1]]
		tgt = 1
		ans = _rect_count(grid, tgt)
	st.grid = grid
	st.target = tgt
	st.gans = ans
	st.prob = int(st.prob) + 1
	for s in st.play:
		st.players[int(s)].ans = -9999
		st.players[int(s)].outp = false

static func _rot_cells(cells: Array, k: int) -> Array:
	var out: Array = []
	for c in cells:
		out.append([int(c[0]), int(c[1]), int(c[2])])
	for _i in k:
		var nxt: Array = []
		for c2 in out:
			nxt.append([int(c2[1]), -int(c2[0]), int(c2[2])])
		out = nxt
	var mx := 99
	var my := 99
	for c3 in out:
		mx = mini(mx, int(c3[0]))
		my = mini(my, int(c3[1]))
	for c4 in out:
		c4[0] = int(c4[0]) - mx
		c4[1] = int(c4[1]) - my
	return out

static func _all_orients(idx: int) -> Array:
	var seen := {}
	var out: Array = []
	for k in 4:
		var c: Array = _rot_cells(TSH[idx], k)
		var key := str(c)
		if not seen.has(key):
			seen[key] = true
			out.append(c)
	return out

static func _make_park(st: Dictionary) -> void:
	var nplay: int = _nplay(st)
	var need: int = 7 * nplay + 2
	var best: Dictionary = {}
	var best_fit := -1
	for attempt in 60:
		var R := XRng.new(hash([int(st.seed), attempt, 47]))
		var w: int = 8 + int(need / 8)
		var h: int = 6 + int(need / 12)
		var park: Dictionary = {}
		var cells: Array = [[int(w / 2), int(h / 2)]]
		park["%d,%d" % [int(w / 2), int(h / 2)]] = 1
		var guard := 0
		while cells.size() < need and guard < 4000:
			guard += 1
			var src: Array = cells[R.pick_i(cells.size())]
			var d: Array = [[1, 0], [-1, 0], [0, 1], [0, -1]][R.pick_i(4)]
			var nx: int = int(src[0]) + int(d[0])
			var ny: int = int(src[1]) + int(d[1])
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var k: String = "%d,%d" % [nx, ny]
			if park.has(k):
				continue
			park[k] = 1
			cells.append([nx, ny])
		if cells.size() < need:
			continue
		var fit := 0
		for ti in 7:
			if not _search_places(park, {}, {}, _all_orients(ti), 1).is_empty():
				fit += 1
		if fit > best_fit:
			best_fit = fit
			best = park
			if fit == 7:
				break
	st.park = best
	st.trees = {}
	st.mh = {}

static func _search_places(park: Dictionary, trees: Dictionary, occ: Dictionary, oris: Array, cap: int) -> Array:
	var out: Array = []
	var seen := {}
	for k in park.keys():
		var p: PackedStringArray = str(k).split(",")
		var ox: int = int(p[0])
		var oy: int = int(p[1])
		for ori in oris:
			var placed: Array = []
			var good := true
			for c in ori:
				var x: int = ox + int(c[0])
				var y: int = oy + int(c[1])
				var key: String = "%d,%d" % [x, y]
				if not park.has(key) or occ.has(key):
					good = false
					break
				if trees.has(key) and int(c[2]) != 1:
					good = false
					break
				placed.append([x, y, int(c[2])])
			if not good:
				continue
			var sig: String = str(placed)
			if seen.has(sig):
				continue
			seen[sig] = true
			out.append(placed)
			if out.size() >= cap:
				return out
	return out

static func _occupancy(st: Dictionary) -> Dictionary:
	var occ: Dictionary = {}
	for s in st.play:
		for c in st.players[int(s)].cells:
			occ["%d,%d" % [int(c[0]), int(c[1])]] = int(s)
	return occ

static func _cells_tok(placed: Array) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for c in placed:
		bits.append("%d,%d,%d" % [int(c[0]), int(c[1]), int(c[2])])
	return "|".join(bits)

static func _tok_cells(tok: String) -> Array:
	var out: Array = []
	if tok == "" or tok == "pass":
		return out
	for part in tok.split("|"):
		var a: PackedStringArray = part.split(",")
		if a.size() >= 3:
			out.append([int(a[0]), int(a[1]), int(a[2])])
	return out

static func _cut_ok(cells: Array) -> bool:
	if cells.is_empty():
		return false
	var body := {}
	for c in cells:
		body["%d,%d" % [int(c[0]), int(c[1])]] = true
	var start: String = str(body.keys()[0])
	var q: Array = [start]
	var seen := {start: true}
	while not q.is_empty():
		var cur: String = str(q.pop_back())
		var p: PackedStringArray = cur.split(",")
		var x: int = int(p[0])
		var y: int = int(p[1])
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var k: String = "%d,%d" % [x + int(d[0]), y + int(d[1])]
			if body.has(k) and not seen.has(k):
				seen[k] = true
				q.append(k)
	return seen.size() == body.size()

static func _cut_shapes(base: Array) -> Array:
	var out: Array = [base]
	var idxs: Array = []
	for i in base.size():
		if int(base[i][2]) != 2:
			idxs.append(i)
	for i in idxs:
		var sh: Array = []
		for j in base.size():
			if j != i:
				sh.append(base[j])
		if _cut_ok(sh):
			out.append(sh)
	for a in idxs.size():
		for b in range(a + 1, idxs.size()):
			var ia: int = int(idxs[a])
			var ib: int = int(idxs[b])
			var ca: Array = base[ia]
			var cb: Array = base[ib]
			if absi(int(ca[0]) - int(cb[0])) + absi(int(ca[1]) - int(cb[1])) != 1:
				continue
			var sh2: Array = []
			for j2 in base.size():
				if j2 != ia and j2 != ib:
					sh2.append(base[j2])
			if _cut_ok(sh2):
				out.append(sh2)
	return out

static func _tile_orients(st: Dictionary, i: int) -> Array:
	var tid: int = int(st.players[i].tile)
	if tid < 0:
		return []
	if not bool(st.players[i].def):
		return _all_orients(tid)
	var out: Array = []
	var seen := {}
	for sh in _cut_shapes(TSH[tid]):
		for k in 4:
			var c: Array = _rot_cells(sh, k)
			var key := str(c)
			if not seen.has(key):
				seen[key] = true
				out.append(c)
	return out

static func _free_cells(st: Dictionary, avoid_mh: bool) -> Array:
	var out: Array = []
	for k in st.park.keys():
		if (st.trees as Dictionary).has(k):
			continue
		if (st.mh as Dictionary).has(k):
			continue
		out.append(str(k))
	out.sort()
	return out

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	var ph: String = str(st.phase)
	var U: Array = []
	if ph in SIM:
		for s in st.play:
			var p: Dictionary = st.players[int(s)]
			if ph == "rect" or ph == "ch3d":
				if bool(p.outp) or int(p.ans) != -9999:
					continue
				if int(p.wins) >= 2 and ph == "rect":
					continue
				if ph == "ch3d" and not (st.queue as Array).has(int(s)):
					continue
				U.append(int(s))
			elif ph == "ch3w":
				if int(p.team) >= 0:
					var t: Dictionary = st.teams[int(p.team)]
					if int(t.n) == 3 and bool(t.win) and int(p.ch) < 0:
						U.append(int(s))
			elif ph == "ch3l":
				if bool(p.rep) and int(p.ch) < 0:
					var t2: Dictionary = st.teams[int(p.team)]
					if int(t2.n) == 3 and not bool(t2.win):
						U.append(int(s))
			elif ph == "ch3s":
				if bool(p.solo) and int(p.ch) < 0:
					U.append(int(s))
			elif ph == "cubes":
				if int(p.ans) == -9999:
					U.append(int(s))
			elif int(p.ch) < 0:
				U.append(int(s))
		return U
	if ph == "ch7p":
		for s in st.play:
			if bool(st.players[int(s)].ww) and int(st.players[int(s)].partner) < 0:
				U.append(int(s))
		return U
	if ph == "gpick":
		var wait: Array = []
		for s in st.play:
			if int(st.players[int(s)].tile) < 0:
				wait.append(int(s))
		if wait.is_empty():
			return []
		wait.sort_custom(func(a, b): return _low_first(st, int(a), int(b)))
		return [int(wait[0])]
	if ph == "manhole":
		return _place_turn(st, "man")
	if ph == "tree":
		return _place_turn(st, "tree")
	if ph == "gplace":
		return _place_turn(st, "tile")
	if ph == "split":
		for s in st.play:
			var p2: Dictionary = st.players[int(s)]
			if bool(p2.ww) and int(p2.partner) >= 0 and int(st.players[int(p2.partner)].partner) == int(s) and int(p2.share) < 0:
				U.append(int(s))
		return U
	if ph == "nom":
		return [int(st.cand)] if int(st.cand) >= 0 else []
	if ph == "poker":
		for s2 in [int(st.cand), int(st.opp)]:
			if s2 >= 0 and int(st.players[s2].pick[0]) < 0:
				U.append(s2)
		return U
	if ph == "ally":
		if (st.stand as Array).size() > 0:
			return [int(st.stand[0])]
	return []

static func _low_first(st: Dictionary, a: int, b: int) -> bool:
	if _better(st, a, b):
		return false
	if _better(st, b, a):
		return true
	return _ix(st.prio, a) < _ix(st.prio, b)

static func _place_turn(st: Dictionary, kind: String) -> Array:
	var wait: Array = []
	for s in st.play:
		var p: Dictionary = st.players[int(s)]
		if kind == "man" and bool(p.man) and int(p.m1) < 0:
			wait.append(int(s))
		elif kind == "tree" and bool(p.tree) and int(p.tr) < 0:
			wait.append(int(s))
		elif kind == "tile" and not bool(p.placed) and int(p.tile) >= 0:
			wait.append(int(s))
	if wait.is_empty():
		return []
	if kind == "tile":
		wait.sort_custom(func(a, b):
			var na: int = TNO[int(st.players[int(a)].tile)]
			var nb: int = TNO[int(st.players[int(b)].tile)]
			if na != nb:
				return na < nb
			return _ix(st.prio, int(a)) < _ix(st.prio, int(b)))
	else:
		wait.sort_custom(func(a, b): return _low_first(st, int(a), int(b)))
	return [int(wait[0])]


static func _count_moves(lo: int, hi: int) -> Array:
	var M: Array = []
	if hi < lo:
		return M
	if hi - lo + 1 <= 40:
		for n in range(lo, hi + 1):
			M.append({"id": "c:%d" % n, "parts": ["%d" % n]})
		return M
	var a: int = lo
	while a <= hi:
		var b: int = mini(hi, a + 19)
		var bucket := "%d to %d" % [a, b]
		for n in range(a, b + 1):
			M.append({"id": "c:%d" % n, "parts": [bucket, "%d" % n]})
		a = b + 1
	return M

static func _cell_parts(prefix: String, key: String, many: int) -> Array:
	if many > 40:
		var p: PackedStringArray = key.split(",")
		return [prefix, "column %s" % str(p[0]), key]
	return [prefix, key]

static func _place_shape(placed: Array) -> String:
	if placed.is_empty():
		return "shape"
	var ox: int = int(placed[0][0])
	var oy: int = int(placed[0][1])
	var bits: PackedStringArray = PackedStringArray()
	for c in placed:
		bits.append("%+d,%+d" % [int(c[0]) - ox, int(c[1]) - oy])
	return " ".join(bits)

static func moves(st: Dictionary, i: int) -> Array:
	if st.over or not _is_in(st, i):
		return []
	var ph: String = str(st.phase)
	var M: Array = []
	if ph == "ch1":
		M.append({"id": "c:0", "parts": ["1 Piece if you finish in the living quarters"]})
		M.append({"id": "c:1", "parts": ["2 Pieces if you finish in prison"]})
	elif ph == "cubes":
		return _count_moves(1, maxi(20, int(st.cube) + 15))
	elif ph == "ch2":
		M.append({"id": "c:0", "parts": ["Team of three"]})
		M.append({"id": "c:1", "parts": ["Solo"]})
	elif ph == "rect" or ph == "ch3d":
		return _count_moves(0, maxi(int(st.gans) + 8, 16) - 1)
	elif ph == "ch3w":
		M.append({"id": "c:0", "parts": ["Monopoly: representative 5, others 1"]})
		M.append({"id": "c:1", "parts": ["Devotion: representative 1, others 3"]})
	elif ph == "ch3l":
		M.append({"id": "c:0", "parts": ["Sacrifice: representative -3"]})
		M.append({"id": "c:1", "parts": ["Rebuke: the other two -2 each"]})
	elif ph == "ch3s":
		M.append({"id": "c:0", "parts": ["Challenge: 3 Pieces or -3 points"]})
		M.append({"id": "c:1", "parts": ["Safety: -1 point"]})
	elif ph == "ch4":
		M.append({"id": "c:0", "parts": ["Greater Good: a prize token if a majority choose it"]})
		M.append({"id": "c:1", "parts": ["Personal Gain: 5 points"]})
	elif ph == "ch5":
		M.append({"id": "c:0", "parts": ["5 points now"]})
		M.append({"id": "c:1", "parts": ["Preview of choices 6 to 8"]})
	elif ph == "ch6":
		M.append({"id": "c:0", "parts": ["Aggressive: double points, or -4"]})
		M.append({"id": "c:1", "parts": ["Defensive: cut up to two squares"]})
	elif ph == "ch7":
		M.append({"id": "c:0", "parts": ["Win-win: extra points for touching sides"]})
		M.append({"id": "c:1", "parts": ["Containment: +5 if few tiles are placed"]})
	elif ph == "ch7p":
		for s in st.play:
			if int(s) != i and bool(st.players[int(s)].ww):
				M.append({"id": "c:%d" % int(s), "parts": [str(st.players[int(s)].name)]})
		if M.is_empty():
			M.append({"id": "c:%d" % i, "parts": ["No partner"]})
	elif ph == "ch8":
		M.append({"id": "c:0", "parts": ["Street Tree"]})
		M.append({"id": "c:1", "parts": ["Manhole +1 and -1"]})
	elif ph == "ch9":
		for k in range(0, int(st.players[i].pieces) + 1):
			M.append({"id": "c:%d" % k, "parts": ["Offer %d Pieces" % k]})
	elif ph == "ch10":
		M.append({"id": "c:0", "parts": ["Nomination"]})
		M.append({"id": "c:1", "parts": ["Ladder"]})
	elif ph == "gpick":
		for t in 7:
			M.append({"id": "c:%d" % t, "parts": ["Tile %d" % TNO[t]]})
	elif ph == "manhole":
		var free: Array = _free_cells(st, false)
		var many: int = free.size()
		for a in many:
			for b in many:
				if a != b:
					var parts: Array = _cell_parts("+1", str(free[a]), many)
					parts.append_array(_cell_parts("-1", str(free[b]), many))
					M.append({"id": "c:%s:%s" % [str(free[a]), str(free[b])], "parts": parts})
	elif ph == "tree":
		var free: Array = _free_cells(st, true)
		var many: int = free.size()
		for k in free:
			M.append({"id": "c:%s" % str(k), "parts": _cell_parts("Tree", str(k), many)})
	elif ph == "gplace":
		var spots: Array = _search_places(st.park, st.trees, _occupancy(st), _tile_orients(st, i), 200)
		var many: int = spots.size()
		for placed in spots:
			var at := "at %d,%d" % [int(placed[0][0]), int(placed[0][1])]
			var parts: Array = ["Place"]
			if many > 40:
				parts.append("column %d" % int(placed[0][0]))
			parts.append(at)
			parts.append(_place_shape(placed))
			M.append({"id": "c:" + _cells_tok(placed), "parts": parts})
		M.append({"id": "c:pass", "parts": ["Cannot place"]})
	elif ph == "split":
		var bonus: int = _contact(st, i, int(st.players[i].partner))
		for k2 in range(0, bonus + 1):
			M.append({"id": "c:%d" % k2, "parts": ["Take %d" % k2]})
	elif ph == "nom":
		var my: int = _ix(st.stand, i)
		for j in my:
			M.append({"id": "c:%d" % int(st.stand[j]), "parts": [str(st.players[int(st.stand[j])].name)]})
	elif ph == "poker":
		for a2 in 16:
			for b2 in 16:
				if a2 == b2:
					continue
				var lo: int = mini(a2, b2)
				var hi: int = maxi(a2, b2)
				M.append({"id": "c:%d:%d" % [lo, hi], "parts": ["First card %d" % (a2 + 1), "Second card %d" % (b2 + 1)]})
	elif ph == "ally":
		M.append({"id": "c:-1", "parts": ["Do not use the token"]})
		var liv: int = int(st.live)
		var elim: int = int(st.elim)
		for j2 in range(liv, _nplay(st) - elim):
			M.append({"id": "c:%d" % int(st.stand[j2]), "parts": [str(st.players[int(st.stand[j2])].name)]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if st.over:
		return lines
	var ph: String = str(st.phase)
	if ph in SIM:
		for i in mv.keys():
			if not _is_in(st, int(i)):
				continue
			var id: String = str(mv[i])
			if not id.begins_with("c:"):
				continue
			var rest: String = id.substr(2)
			if ph == "ch9":
				st.players[int(i)].pay = clampi(int(rest), 0, int(st.players[int(i)].pieces))
				st.players[int(i)].ch = 1 if int(st.players[int(i)].pay) > 0 else 0
			elif ph == "cubes" or ph == "rect" or ph == "ch3d":
				if int(st.players[int(i)].ans) == -9999:
					st.players[int(i)].ans = int(rest)
			elif int(st.players[int(i)].ch) < 0:
				st.players[int(i)].ch = int(rest)
		if turn(st).is_empty():
			_resolve(st, lines)
		return lines
	if ph == "poker":
		for s in [int(st.cand), int(st.opp)]:
			if not mv.has(s):
				continue
			var idp: String = str(mv[s])
			if idp.begins_with("c:"):
				var bits: PackedStringArray = idp.substr(2).split(":")
				if bits.size() >= 2:
					st.players[s].pick = [int(bits[0]), int(bits[1])]
		if int(st.cand) >= 0 and int(st.opp) >= 0 and int(st.players[int(st.cand)].pick[0]) >= 0 and int(st.players[int(st.opp)].pick[0]) >= 0:
			_resolve_poker(st, lines)
		return lines
	for s2 in turn(st):
		if mv.has(int(s2)):
			_apply_one(st, int(s2), str(mv[int(s2)]), lines)
	if str(st.phase) == ph and turn(st).is_empty():
		_resolve(st, lines)
	return lines

static func _apply_one(st: Dictionary, i: int, id: String, lines: Array) -> void:
	var ph: String = str(st.phase)
	if not id.begins_with("c:"):
		return
	var rest: String = id.substr(2)
	if ph == "ch7p":
		st.players[i].partner = int(rest)
	elif ph == "gpick":
		st.players[i].tile = clampi(int(rest), 0, 6)
		lines.append("%s picks tile %d." % [st.players[i].name, TNO[int(st.players[i].tile)]])
	elif ph == "manhole":
		var ab: PackedStringArray = rest.split(":")
		if ab.size() >= 2:
			var a: String = str(ab[0])
			var b: String = str(ab[1])
			if a != b and (st.park as Dictionary).has(a) and (st.park as Dictionary).has(b):
				if not (st.mh as Dictionary).has(a) and not (st.mh as Dictionary).has(b):
					st.mh[a] = 1
					st.mh[b] = -1
					st.players[i].m1 = 1
					lines.append("%s places manholes." % st.players[i].name)
	elif ph == "tree":
		if (st.park as Dictionary).has(rest) and not (st.trees as Dictionary).has(rest) and not (st.mh as Dictionary).has(rest):
			st.trees[rest] = i
			st.players[i].tr = 1
			lines.append("%s places a street tree." % st.players[i].name)
	elif ph == "gplace":
		if rest == "pass":
			st.players[i].placed = true
			st.players[i].cells = []
			lines.append("%s cannot place a tile." % st.players[i].name)
		else:
			var cells: Array = _tok_cells(rest)
			if _legal_place(st, cells):
				st.players[i].cells = cells
				st.players[i].placed = true
				lines.append("%s places tile %d." % [st.players[i].name, TNO[int(st.players[i].tile)]])
	elif ph == "split":
		st.players[i].share = maxi(0, int(rest))
	elif ph == "nom":
		var t: int = int(rest)
		if _ix(st.stand, i) > _ix(st.stand, t) and not (st.players[i].used as Array).has(t):
			st.opp = t
			st.players[i].used.append(t)
			_deal_poker(st)
			st.phase = "poker"
	elif ph == "ally":
		st.rescued = int(rest)
		_finish(st, lines)

static func _legal_place(st: Dictionary, cells: Array) -> bool:
	if cells.is_empty():
		return false
	var occ: Dictionary = _occupancy(st)
	for c in cells:
		var k: String = "%d,%d" % [int(c[0]), int(c[1])]
		if not (st.park as Dictionary).has(k) or occ.has(k):
			return false
		if (st.trees as Dictionary).has(k) and int(c[2]) != 1:
			return false
	return true

static func _clear_ch(st: Dictionary) -> void:
	for s in st.play:
		st.players[int(s)].ch = -1
		st.players[int(s)].ans = -9999

static func _resolve(st: Dictionary, lines: Array) -> void:
	var ph: String = str(st.phase)
	if ph == "ch1":
		for s in st.play:
			st.players[int(s)].ch1 = int(st.players[int(s)].ch)
		_clear_ch(st)
		st.phase = "cubes"
		lines.append("Count the Cubes. How many cubes are in the figure?")
	elif ph == "cubes":
		_resolve_cubes(st, lines)
	elif ph == "ch2":
		_form_teams(st, lines)
	elif ph == "rect":
		_resolve_rect(st, lines)
	elif ph == "ch3w" or ph == "ch3l" or ph == "ch3s":
		_resolve_ch3(st, lines)
	elif ph == "ch3d":
		_resolve_duel(st, lines)
	elif ph == "ch4":
		_resolve_ch4(st, lines)
	elif ph == "ch5":
		for s in st.play:
			if int(st.players[int(s)].ch) == 0:
				st.players[int(s)].pts = int(st.players[int(s)].pts) + 5
				lines.append("%s takes 5 points." % st.players[int(s)].name)
			else:
				st.players[int(s)].info = true
				lines.append("%s takes the preview of choices 6 to 8." % st.players[int(s)].name)
		_clear_ch(st)
		st.phase = "ch6"
	elif ph == "ch6":
		for s in st.play:
			st.players[int(s)].agg = int(st.players[int(s)].ch) == 0
			st.players[int(s)].def = int(st.players[int(s)].ch) == 1
		_clear_ch(st)
		st.phase = "ch7"
	elif ph == "ch7":
		var anyw := false
		for s in st.play:
			st.players[int(s)].ww = int(st.players[int(s)].ch) == 0
			st.players[int(s)].con = int(st.players[int(s)].ch) == 1
			st.players[int(s)].partner = -1
			if bool(st.players[int(s)].ww):
				anyw = true
		_clear_ch(st)
		st.phase = "ch7p" if anyw else "ch8"
	elif ph == "ch7p":
		for s in st.play:
			var j: int = int(st.players[int(s)].partner)
			if j < 0 or int(st.players[j].partner) != int(s) or int(j) == int(s) or not bool(st.players[j].ww):
				st.players[int(s)].partner = -1
		# Second pass after unmatching (avoid half-cleared pairs).
		for s2 in st.play:
			var j2: int = int(st.players[int(s2)].partner)
			if j2 >= 0 and int(st.players[j2].partner) != int(s2):
				st.players[int(s2)].partner = -1
		st.phase = "ch8"
		_clear_ch(st)
	elif ph == "ch8":
		for s in st.play:
			st.players[int(s)].tree = int(st.players[int(s)].ch) == 0
			st.players[int(s)].man = int(st.players[int(s)].ch) == 1
		_clear_ch(st)
		st.phase = "gpick"
	elif ph == "gpick":
		st.phase = "manhole"
		if turn(st).is_empty():
			st.phase = "tree"
			if turn(st).is_empty():
				st.phase = "gplace"
	elif ph == "manhole":
		st.phase = "tree"
		if turn(st).is_empty():
			st.phase = "gplace"
	elif ph == "tree":
		st.phase = "gplace"
	elif ph == "gplace":
		_score_grass(st, lines)
	elif ph == "split":
		_resolve_split(st, lines)
	elif ph == "ch9":
		_resolve_ch9(st, lines)
	elif ph == "ch10":
		_resolve_ch10(st, lines)
	elif ph == "ally":
		_finish(st, lines)

static func _resolve_cubes(st: Dictionary, lines: Array) -> void:
	var rec: Array = []
	for s in st.play:
		var ok: bool = int(st.players[int(s)].ans) == int(st.cube)
		var t: int = posmod(hash([int(st.seed), TG.rot(st, int(s)), 61]), 10000)
		if not ok:
			t += 20000
		rec.append([t, int(s), ok])
	rec.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	var prio: Array = []
	var need: int = maxi(1, _nplay(st) - 1)
	for row in rec:
		if bool(row[2]) and prio.size() < need:
			prio.append(int(row[1]))
	for row2 in rec:
		if not prio.has(int(row2[1])):
			prio.append(int(row2[1]))
	st.prio = prio
	lines.append("Priority is set by the order of correct answers.")
	_clear_ch(st)
	st.phase = "ch2"

static func _form_teams(st: Dictionary, lines: Array) -> void:
	var want: Array = []
	for s in st.play:
		if int(st.players[int(s)].ch) == 0:
			want.append(int(s))
		st.players[int(s)].solo = true
		st.players[int(s)].team = -1
		st.players[int(s)].wins = 0
		st.players[int(s)].buzz = 0
		st.players[int(s)].rep = false
	want.sort_custom(func(a, b): return _ix(st.prio, int(a)) < _ix(st.prio, int(b)))
	st.teams = []
	var tid := 0
	var k := 0
	while k + 3 <= want.size():
		var seats: Array = [int(want[k]), int(want[k + 1]), int(want[k + 2])]
		for s2 in seats:
			st.players[int(s2)].solo = false
			st.players[int(s2)].team = tid
		st.teams.append({"id": tid, "seats": seats, "n": 3, "win": false, "rep": -1, "wins": 0})
		tid += 1
		k += 3
	for s3 in st.play:
		if bool(st.players[int(s3)].solo):
			st.players[int(s3)].team = tid
			st.teams.append({"id": tid, "seats": [int(s3)], "n": 1, "win": false, "rep": int(s3), "wins": 0})
			tid += 1
	st.needw = maxi(1, int(ceili(float((st.teams as Array).size()) / 2.0)))
	_clear_ch(st)
	_new_problem(st)
	st.phase = "rect"
	lines.append("Count the Rectangles. Target %d." % int(st.target))

static func _resolve_rect(st: Dictionary, lines: Array) -> void:
	var rec: Array = []
	var locked := {}
	for s in st.play:
		var p: Dictionary = st.players[int(s)]
		if bool(p.outp) or int(p.wins) >= 2:
			continue
		if int(p.ans) != int(st.gans):
			locked[int(p.team)] = true
			lines.append("%s is wrong. That team is out of this problem." % p.name)
		else:
			var t: int = posmod(hash([int(st.seed), int(st.prob), TG.rot(st, int(s)), 67]), 10000)
			rec.append([t, int(s)])
	for tid in locked.keys():
		for m in st.teams[int(tid)].seats:
			st.players[int(m)].outp = true
	rec.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	if not rec.is_empty():
		var w: int = int(rec[0][1])
		if not bool(st.players[w].outp):
			var tid2: int = int(st.players[w].team)
			st.players[w].buzz = int(st.players[w].buzz) + 1
			st.teams[tid2].wins = int(st.teams[tid2].wins) + 1
			for m2 in st.teams[tid2].seats:
				st.players[int(m2)].wins = int(st.teams[tid2].wins)
			lines.append("%s is correct. That team has %d." % [st.players[w].name, int(st.teams[tid2].wins)])
			if int(st.teams[tid2].wins) >= 2:
				st.teams[tid2].win = true
	var won := 0
	for t2 in st.teams:
		if bool(t2.win):
			won += 1
	if won >= int(st.needw) or int(st.prob) >= 20:
		_end_rect(st, lines)
		return
	_new_problem(st)
	lines.append("Target %d." % int(st.target))

static func _end_rect(st: Dictionary, lines: Array) -> void:
	for t in st.teams:
		if int(t.n) != 3:
			continue
		var best: int = int(t.seats[0])
		for s in t.seats:
			var a: int = int(s)
			if int(st.players[a].buzz) > int(st.players[best].buzz):
				best = a
			elif int(st.players[a].buzz) == int(st.players[best].buzz) and _ix(st.prio, a) < _ix(st.prio, best):
				best = a
		t.rep = best
		st.players[best].rep = true
	_clear_ch(st)
	var anyw := false
	for t2 in st.teams:
		if int(t2.n) == 3 and bool(t2.win):
			anyw = true
	st.phase = "ch3w" if anyw else ("ch3l" if _has_lose(st) else "ch3s")
	lines.append("Count the Rectangles is over.")

static func _has_lose(st: Dictionary) -> bool:
	for t in st.teams:
		if int(t.n) == 3 and not bool(t.win):
			return true
	return false

static func _resolve_ch3(st: Dictionary, lines: Array) -> void:
	var ph: String = str(st.phase)
	if ph == "ch3w":
		for t in st.teams:
			if int(t.n) != 3 or not bool(t.win):
				continue
			var mon := 0
			for s in t.seats:
				if int(st.players[int(s)].ch) == 0:
					mon += 1
			var rep: int = int(t.rep)
			if mon >= 2:
				st.players[rep].pts = int(st.players[rep].pts) + 5
				for s2 in t.seats:
					if int(s2) != rep:
						st.players[int(s2)].pts = int(st.players[int(s2)].pts) + 1
				lines.append("Team of %s takes Monopoly." % st.players[rep].name)
			else:
				st.players[rep].pts = int(st.players[rep].pts) + 1
				for s3 in t.seats:
					if int(s3) != rep:
						st.players[int(s3)].pts = int(st.players[int(s3)].pts) + 3
				lines.append("Team of %s takes Devotion." % st.players[rep].name)
		_clear_ch(st)
		st.phase = "ch3l" if _has_lose(st) else "ch3s"
		return
	if ph == "ch3l":
		for t in st.teams:
			if int(t.n) != 3 or bool(t.win):
				continue
			var rep: int = int(t.rep)
			if int(st.players[rep].ch) == 0:
				st.players[rep].pts = int(st.players[rep].pts) - 3
				lines.append("%s takes Sacrifice." % st.players[rep].name)
			else:
				for s in t.seats:
					if int(s) != rep:
						st.players[int(s)].pts = int(st.players[int(s)].pts) - 2
				lines.append("%s takes Rebuke." % st.players[rep].name)
		_clear_ch(st)
		st.phase = "ch3s"
		return
	var chal: Array = []
	for s in st.play:
		if not bool(st.players[int(s)].solo):
			continue
		if int(st.players[int(s)].ch) == 1:
			st.players[int(s)].pts = int(st.players[int(s)].pts) - 1
			lines.append("%s takes Safety." % st.players[int(s)].name)
		else:
			chal.append(int(s))
	_clear_ch(st)
	if chal.is_empty():
		_start_ch4(st, lines)
	elif chal.size() == 1:
		st.players[int(chal[0])].pieces = int(st.players[int(chal[0])].pieces) + 3
		lines.append("%s is the only challenger and gains 3 Pieces." % st.players[int(chal[0])].name)
		_start_ch4(st, lines)
	else:
		st.queue = chal
		_new_problem(st)
		st.phase = "ch3d"
		lines.append("The challengers face one more problem. Target %d." % int(st.target))

static func _resolve_duel(st: Dictionary, lines: Array) -> void:
	var rec: Array = []
	for s in st.queue:
		if int(st.players[int(s)].ans) == int(st.gans):
			var t: int = posmod(hash([int(st.seed), 90, TG.rot(st, int(s))]), 10000)
			rec.append([t, int(s)])
	rec.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	if rec.is_empty():
		lines.append("No challenger was correct.")
	else:
		var w: int = int(rec[0][1])
		st.players[w].pieces = int(st.players[w].pieces) + 3
		lines.append("%s wins the extra problem and gains 3 Pieces." % st.players[w].name)
		for s2 in st.queue:
			if int(s2) != w:
				st.players[int(s2)].pts = int(st.players[int(s2)].pts) - 3
	_start_ch4(st, lines)

static func _start_ch4(st: Dictionary, lines: Array) -> void:
	_clear_ch(st)
	st.phase = "ch4"
	lines.append("Choice 4. Greater Good or Personal Gain.")

static func _resolve_ch4(st: Dictionary, lines: Array) -> void:
	var nplay: int = _nplay(st)
	var good := 0
	for s in st.play:
		if int(st.players[int(s)].ch) == 0:
			good += 1
	var need: int = _thr(nplay, 9)
	if good >= need:
		for s2 in st.play:
			st.players[int(s2)].pieces = int(st.players[int(s2)].pieces) + 1
		lines.append("Greater Good reaches %d. A prize token is added, and each player gains 1 Piece." % good)
	else:
		lines.append("Greater Good has %d, short of %d." % [good, need])
	for s3 in st.play:
		if int(st.players[int(s3)].ch) == 1:
			st.players[int(s3)].pts = int(st.players[int(s3)].pts) + 5
			lines.append("%s takes 5 points." % st.players[int(s3)].name)
	_clear_ch(st)
	st.phase = "ch5"
	_make_park(st)

static func _contact(st: Dictionary, a: int, b: int) -> int:
	if a < 0 or b < 0:
		return 0
	var A: Dictionary = {}
	for c in st.players[a].cells:
		A["%d,%d" % [int(c[0]), int(c[1])]] = true
	var n := 0
	for c2 in st.players[b].cells:
		var x: int = int(c2[0])
		var y: int = int(c2[1])
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			if A.has("%d,%d" % [x + int(d[0]), y + int(d[1])]):
				n += 1
	return n

static func _score_grass(st: Dictionary, lines: Array) -> void:
	var placed := 0
	for s in st.play:
		if bool(st.players[int(s)].placed) and (st.players[int(s)].cells as Array).size() > 0:
			placed += 1
	var cap: int = _thr(_nplay(st), 9)
	for s2 in st.play:
		var p: Dictionary = st.players[int(s2)]
		var ok: bool = bool(p.placed) and (p.cells as Array).size() > 0
		var got := 0
		if ok:
			got = TNO[int(p.tile)]
			if bool(p.agg):
				got *= 2
			for c in p.cells:
				var k: String = "%d,%d" % [int(c[0]), int(c[1])]
				if (st.mh as Dictionary).has(k):
					got += int(st.mh[k])
			if bool(p.con) and placed <= cap:
				got += 5
		elif bool(p.agg):
			got = -4
		p.pts = int(p.pts) + got
		lines.append("%s scores %d from Lay the Grass." % [p.name, got])
	var any := false
	for s3 in st.play:
		var j: int = int(st.players[int(s3)].partner)
		if j > int(s3) and int(st.players[j].partner) == int(s3) and _contact(st, int(s3), j) > 0:
			any = true
	if any:
		for s4 in st.play:
			st.players[int(s4)].share = -1
		st.phase = "split"
	else:
		st.phase = "ch9"
		_clear_ch(st)

static func _resolve_split(st: Dictionary, lines: Array) -> void:
	var seen := {}
	for s in st.play:
		var i: int = int(s)
		var j: int = int(st.players[i].partner)
		if j <= i or int(st.players[j].partner) != i or seen.has(i):
			continue
		seen[i] = true
		var bonus: int = _contact(st, i, j)
		var sa: int = int(st.players[i].share)
		var sb: int = int(st.players[j].share)
		if sa < 0:
			sa = int(bonus / 2)
		if sb < 0:
			sb = bonus - sa
		if sa + sb != bonus:
			if _ix(st.prio, i) < _ix(st.prio, j):
				sa = bonus - int(bonus / 2)
				sb = int(bonus / 2)
			else:
				sb = bonus - int(bonus / 2)
				sa = int(bonus / 2)
		st.players[i].pts = int(st.players[i].pts) + sa
		st.players[j].pts = int(st.players[j].pts) + sb
		lines.append("%s and %s split %d contact points." % [st.players[i].name, st.players[j].name, bonus])
	st.phase = "ch9"
	_clear_ch(st)

static func _resolve_ch9(st: Dictionary, lines: Array) -> void:
	var pot := 0
	for s in st.play:
		pot += int(st.players[int(s)].pay)
	var need: int = _thr(_nplay(st), 8)
	if pot >= need:
		st.elim = 1
		for s2 in st.play:
			st.players[int(s2)].pieces = int(st.players[int(s2)].pieces) - int(st.players[int(s2)].pay)
		lines.append("The table hands in %d Pieces. Only the last place is eliminated." % pot)
	else:
		st.elim = 2 if _nplay(st) >= 2 else 1
		lines.append("The pot of %d is short of %d. Two are eliminated." % [pot, need])
	st.live = _living_cut(_nplay(st), int(st.elim))
	_clear_ch(st)
	st.phase = "ch10"

static func _resolve_ch10(st: Dictionary, lines: Array) -> void:
	var nplay: int = _nplay(st)
	var nom := 0
	for s in st.play:
		if int(st.players[int(s)].ch) == 0:
			nom += 1
	var lad: int = nplay - nom
	var tnom: int = _thr(nplay, 8)
	var tlad: int = _thr(nplay, 9)
	if nom >= tnom and (lad < tlad or nom >= lad):
		st.mode = "nom"
		lines.append("Nomination is chosen.")
	else:
		st.mode = "ladder"
		lines.append("Ladder is chosen.")
	st.stand = _stand_pts(st)
	st.ever = []
	for _i in int(st.n):
		st.ever.append(false)
	var q: Array = []
	for k in range(maxi(0, nplay - int(st.elim)), nplay):
		q.append(int(st.stand[k]))
		st.ever[int(st.stand[k])] = true
	st.queue = q
	_clear_ch(st)
	_next_cand(st, lines)

static func _next_cand(st: Dictionary, lines: Array) -> void:
	while (st.queue as Array).is_empty():
		var nplay: int = _nplay(st)
		var added := false
		for k in range(maxi(0, nplay - int(st.elim)), nplay):
			var s: int = int(st.stand[k])
			if not bool(st.ever[s]):
				st.queue.append(s)
				st.ever[s] = true
				added = true
		if not added:
			st.phase = "ally"
			lines.append("Memory Poker ends.")
			return
	st.cand = int((st.queue as Array).pop_front())
	st.players[int(st.cand)].used = []
	st.players[int(st.cand)].pick = [-1, -1]
	if str(st.mode) == "ladder":
		var my: int = _ix(st.stand, int(st.cand))
		if my <= 0:
			_next_cand(st, lines)
			return
		st.opp = int(st.stand[my - 1])
		_deal_poker(st)
		st.phase = "poker"
	else:
		st.opp = -1
		st.phase = "nom"

static func _deal_poker(st: Dictionary) -> void:
	st.duel = int(st.duel) + 1
	var deck: Array = []
	for r in range(2, 15):
		for s in 4:
			deck.append(r * 4 + s)
	XRng.shuffle(deck, XRng.new(hash([int(st.seed), int(st.duel), 73])))
	st.board16 = deck.slice(0, 16)
	st.shared = deck.slice(16, 19)
	for s2 in st.play:
		st.players[int(s2)].pick = [-1, -1]
		var mem: Array = []
		for k in 16:
			if posmod(hash([int(st.seed), TG.rot(st, int(s2)), int(st.duel), k, 77]), 100) < 62:
				mem.append(k)
		if mem.size() < 2:
			mem = [0, 1]
		st.players[int(s2)].seen = mem

static func _card_r(c: int) -> int:
	return int(c / 4)

static func _card_s(c: int) -> int:
	return int(c % 4)

static func _hand5(cards: Array) -> Array:
	var rs: Array = []
	var ss: Array = []
	for c in cards:
		rs.append(_card_r(int(c)))
		ss.append(_card_s(int(c)))
	rs.sort()
	rs.reverse()
	var flush := true
	for i in range(1, 5):
		if int(ss[i]) != int(ss[0]):
			flush = false
	var u: Array = []
	for r in rs:
		if u.is_empty() or int(u[u.size() - 1]) != int(r):
			u.append(int(r))
	var straight := false
	var high := 0
	if u.size() == 5:
		if int(u[0]) - int(u[4]) == 4:
			straight = true
			high = int(u[0])
		elif int(u[0]) == 14 and int(u[1]) == 5 and int(u[2]) == 4 and int(u[3]) == 3 and int(u[4]) == 2:
			straight = true
			high = 5
	var cnt := {}
	for r2 in rs:
		cnt[int(r2)] = int(cnt.get(int(r2), 0)) + 1
	var groups: Array = []
	for r3 in cnt.keys():
		groups.append([int(cnt[r3]), int(r3)])
	groups.sort_custom(func(a, b):
		if int(a[0]) != int(b[0]):
			return int(a[0]) > int(b[0])
		return int(a[1]) > int(b[1]))
	if straight and flush:
		return [8, high]
	if int(groups[0][0]) == 4:
		return [7, int(groups[0][1]), int(groups[1][1])]
	if int(groups[0][0]) == 3 and groups.size() > 1 and int(groups[1][0]) == 2:
		return [6, int(groups[0][1]), int(groups[1][1])]
	if flush:
		var key: Array = [5]
		key.append_array(rs)
		return key
	if straight:
		return [4, high]
	if int(groups[0][0]) == 3:
		var k3: Array = [3, int(groups[0][1])]
		for g in groups:
			if int(g[1]) != int(groups[0][1]):
				k3.append(int(g[1]))
		return k3
	if int(groups[0][0]) == 2 and groups.size() > 1 and int(groups[1][0]) == 2:
		var k2: Array = [2, int(groups[0][1]), int(groups[1][1])]
		for g2 in groups:
			if int(g2[0]) == 1:
				k2.append(int(g2[1]))
		return k2
	if int(groups[0][0]) == 2:
		var k1: Array = [1, int(groups[0][1])]
		for g3 in groups:
			if int(g3[0]) == 1:
				k1.append(int(g3[1]))
		return k1
	var kh: Array = [0]
	kh.append_array(rs)
	return kh

static func _cmp_hand(a: Array, b: Array) -> int:
	var n: int = mini(a.size(), b.size())
	for i in n:
		if int(a[i]) != int(b[i]):
			return 1 if int(a[i]) > int(b[i]) else -1
	return 0

static func _hole_hand(st: Dictionary, i: int) -> Array:
	var p0: int = clampi(int(st.players[i].pick[0]), 0, 15)
	var p1: int = clampi(int(st.players[i].pick[1]), 0, 15)
	if p0 == p1:
		p1 = (p0 + 1) % 16
	return _hand5([int(st.board16[p0]), int(st.board16[p1]), int(st.shared[0]), int(st.shared[1]), int(st.shared[2])])

static func _resolve_poker(st: Dictionary, lines: Array) -> void:
	var a: int = int(st.cand)
	var b: int = int(st.opp)
	var c: int = _cmp_hand(_hole_hand(st, a), _hole_hand(st, b))
	if c <= 0:
		if c < 0 and str(st.mode) == "nom":
			st.players[b].pieces = int(st.players[b].pieces) + 1
			lines.append("%s wins the duel and gains 1 Piece." % st.players[b].name)
		else:
			lines.append("%s holds the seat." % st.players[b].name)
		_next_cand(st, lines)
		return
	var sa: Array = st.stand
	var ia: int = _ix(sa, a)
	if ia > 0:
		var tmp = sa[ia]
		sa[ia] = sa[ia - 1]
		sa[ia - 1] = tmp
	var ib: int = _ix(sa, b)
	var below: int = ib + 1
	if below < sa.size() and int(sa[below]) != a:
		var tmp2 = sa[ib]
		sa[ib] = sa[below]
		sa[below] = tmp2
	st.stand = sa
	lines.append("%s wins and moves up." % st.players[a].name)
	st.players[a].pick = [-1, -1]
	st.players[b].pick = [-1, -1]
	if str(st.mode) == "ladder":
		var my: int = _ix(st.stand, a)
		if my <= 0:
			_next_cand(st, lines)
			return
		st.opp = int(st.stand[my - 1])
		_deal_poker(st)
		st.phase = "poker"
	else:
		var my2: int = _ix(st.stand, a)
		var remain := false
		for j in my2:
			if not (st.players[a].used as Array).has(int(st.stand[j])):
				remain = true
		if not remain or my2 <= 0:
			_next_cand(st, lines)
		else:
			st.phase = "nom"
			st.opp = -1

static func _finish(st: Dictionary, lines: Array) -> void:
	if (st.stand as Array).is_empty():
		st.stand = _stand_pts(st)
	var nplay: int = _nplay(st)
	var liv: int = int(st.live)
	var elim: int = int(st.elim)
	var rescued: int = int(st.rescued)
	for j in nplay:
		var i: int = int(st.stand[j])
		var zone := 2
		if rescued >= 0 and i == rescued:
			zone = 0
		elif j < liv:
			zone = 0
		elif j < nplay - elim:
			zone = 1
		var pick: int = int(st.players[i].ch1)
		if pick == 0 and zone == 0:
			st.players[i].pieces = int(st.players[i].pieces) + 1
			lines.append("%s finishes in the living quarters and gains 1 Piece." % st.players[i].name)
		elif pick == 1 and zone == 1:
			st.players[i].pieces = int(st.players[i].pieces) + 2
			lines.append("%s finishes in prison and gains 2 Pieces." % st.players[i].name)
	st.over = true
	st.phase = "done"

static func bot(st: Dictionary, i: int) -> String:
	if st.over or not _is_in(st, i):
		return "c:0"
	var ph: String = str(st.phase)
	var rnk: int = _ix(_stand_pts(st), i)
	var nplay: int = _nplay(st)
	var h: int = posmod(hash([int(st.seed), TG.rot(st, i), ph, int(st.prob), 81]), 4)
	if ph == "ch1":
		return "c:0" if h <= 2 else "c:1"
	if ph == "cubes":
		return "c:%d" % int(st.cube)
	if ph == "ch2":
		return "c:1" if h <= 1 else "c:0"
	if ph == "rect" or ph == "ch3d":
		return "c:%d" % int(st.gans)
	if ph == "ch3w":
		return "c:0" if bool(st.players[i].rep) and h == 0 else "c:1"
	if ph == "ch3l":
		return "c:0"
	if ph == "ch3s":
		return "c:0" if rnk <= 1 and h == 0 else "c:1"
	if ph == "ch4":
		return "c:1" if rnk >= int(nplay / 2) else ("c:0" if h <= 1 else "c:1")
	if ph == "ch5":
		return "c:0" if rnk >= int(nplay / 2) else "c:1"
	if ph == "ch6":
		return "c:1" if rnk >= int(nplay / 3) else "c:0"
	if ph == "ch7":
		return "c:0" if h <= 1 else "c:1"
	if ph == "ch7p":
		for s in st.play:
			if int(s) != i and bool(st.players[int(s)].ww):
				return "c:%d" % int(s)
		return "c:%d" % i
	if ph == "ch8":
		return "c:1" if h <= 2 else "c:0"
	if ph == "ch9":
		return "c:0"
	if ph == "ch10":
		return "c:0" if rnk >= nplay - 3 else "c:1"
	if ph == "gpick":
		if rnk >= nplay - 2:
			return "c:0"
		if rnk <= 1:
			return "c:3" if h <= 1 else "c:2"
		return "c:4" if h == 0 else "c:3"
	if ph == "manhole":
		var free: Array = _free_cells(st, false)
		if free.size() >= 2:
			return "c:%s:%s" % [str(free[0]), str(free[free.size() - 1])]
		return "c:0"
	if ph == "tree":
		var free2: Array = _free_cells(st, true)
		if not free2.is_empty():
			return "c:%s" % str(free2[int(free2.size() / 2)])
		return "c:0"
	if ph == "gplace":
		var opts: Array = _search_places(st.park, st.trees, _occupancy(st), _tile_orients(st, i), 40)
		if opts.is_empty():
			return "c:pass"
		var best: String = "c:" + _cells_tok(opts[0])
		var best_sc := -99999
		for cells in opts:
			var sc: int = 0
			for c in cells:
				var k: String = "%d,%d" % [int(c[0]), int(c[1])]
				if (st.mh as Dictionary).has(k):
					sc += int(st.mh[k]) * 20
			var j: int = int(st.players[i].partner)
			if j >= 0:
				var A := {}
				for c2 in st.players[j].cells:
					A["%d,%d" % [int(c2[0]), int(c2[1])]] = true
				for c3 in cells:
					for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
						if A.has("%d,%d" % [int(c3[0]) + int(d[0]), int(c3[1]) + int(d[1])]):
							sc += 12
			sc += posmod(hash([int(st.seed), TG.rot(st, i), _cells_tok(cells), 85]), 3)
			if sc > best_sc:
				best_sc = sc
				best = "c:" + _cells_tok(cells)
		return best
	if ph == "split":
		return "c:%d" % int(_contact(st, i, int(st.players[i].partner)) / 2)
	if ph == "nom":
		var my: int = _ix(st.stand, i)
		for j2 in my:
			var t: int = int(st.stand[j2])
			if not (st.players[i].used as Array).has(t):
				return "c:%d" % t
		return "c:%d" % int(st.stand[0])
	if ph == "poker":
		return _bot_poker(st, i)
	if ph == "ally":
		var liv: int = int(st.live)
		var elim: int = int(st.elim)
		if liv < nplay - elim:
			return "c:%d" % int(st.stand[liv])
		return "c:-1"
	return "c:0"

static func _bot_poker(st: Dictionary, i: int) -> String:
	var mem: Array = st.players[i].seen
	var best: Array = [-1]
	var ba := 0
	var bb := 1
	var opts: Array = mem if mem.size() >= 2 else range(16)
	for a in opts.size():
		for b in range(int(a) + 1, opts.size()):
			var ia: int = int(opts[a])
			var ib: int = int(opts[b])
			var h: Array = _hand5([int(st.board16[ia]), int(st.board16[ib]), int(st.shared[0]), int(st.shared[1]), int(st.shared[2])])
			if _cmp_hand(h, best) > 0:
				best = h
				ba = ia
				bb = ib
	if ba > bb:
		var t := ba
		ba = bb
		bb = t
	return "c:%d:%d" % [ba, bb]

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	var nplay: int = _nplay(st)
	for i in int(st.n):
		if not bool(st.players[i].in):
			sc.append(-100000.0)
			continue
		var place: int = _ix(st.stand, i)
		if place < 0:
			place = nplay
		sc.append(float(nplay - place) * 1000.0 + float(st.players[i].pts))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if not bool(p.in):
		return "%s  sits out.  %d Pieces" % [p.name, int(p.pieces)]
	var place: int = _ix(st.stand, i) + 1
	return "%s  #%d  %d pts  %d Pieces" % [p.name, place, int(p.pts), int(p.pieces)]

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var ph: String = str(st.phase)
	var mine_turn: bool = me >= 0 and me < int(st.n) and not st.over and (turn(st) as Array).has(me)
	if (st.heights as Array).size() > 0 and ph == "cubes":
		var H: Array = st.heights
		var hw: float = 0.12
		for y in H.size():
			for x in (H[y] as Array).size():
				var hv: int = int(H[y][x])
				C.append({"x": float(x) * hw, "z": float(y) * hw, "w": hw - 0.012, "d": hw - 0.012, "h": 0.01, "col": "2f4a38", "txt": "", "gl": "stack", "gt": str(hv), "act": "", "sel": ""})
		C.append({"x": float(H[0].size() - 1) * hw * 0.5, "z": -0.1, "w": 0.9, "d": 0.07, "h": 0.01, "col": "1f1236", "txt": "Cube towers: each tower is as tall as the cubes on its square", "act": "", "sel": ""})
	if ph == "rect" or ph == "ch3d":
		var G: Array = st.grid
		var gw: float = 0.16
		for r in G.size():
			for c in (G[r] as Array).size():
				C.append({"x": float(c) * gw, "z": -float(r) * gw, "w": gw - 0.015, "d": gw - 0.015, "h": 0.03, "col": "3a4a6a", "txt": str(int(G[r][c])), "act": "", "sel": ""})
		var cw: float = float((G[0] as Array).size() - 1) * gw * 0.5 if G.size() > 0 else 0.0
		C.append({"x": cw, "z": gw, "w": 0.8, "d": 0.08, "h": 0.01, "col": "6b4a14", "txt": "Target %d: cut rectangles that add up to it" % int(st.target), "act": "", "sel": ""})
		info.append("Target %d." % int(st.target))
	if (st.park as Dictionary).size() > 0 and ph in ["gpick", "manhole", "tree", "gplace", "split", "ch6", "ch7", "ch8"]:
		var pw: float = 0.085
		for k in st.park.keys():
			var p: PackedStringArray = str(k).split(",")
			var gl := ""
			var gt := ""
			if (st.trees as Dictionary).has(k):
				gl = "tree"
			if (st.mh as Dictionary).has(k):
				gl = "man"
				gt = "+1" if int(st.mh[k]) > 0 else "-1"
			var act := ""
			if ph == "manhole" or ph == "tree":
				act = str(k)
			elif ph == "gplace":
				act = "at %s" % str(k)
			var cell := {"x": float(int(p[0])) * pw, "z": -float(int(p[1])) * pw, "w": pw - 0.008, "d": pw - 0.008, "h": 0.01, "col": "2d6a3a" if (int(p[0]) + int(p[1])) % 2 == 0 else "27603a", "txt": "", "act": act, "sel": ""}
			if gl != "":
				cell["gl"] = gl
				cell["gt"] = gt
			C.append(cell)
	if ph == "poker" and (st.board16 as Array).size() == 16:
		var step := "First card"
		if (_sel as Array).size() > 0 and str(_sel[0]).begins_with("First card"):
			step = "Second card"
		for c2 in 16:
			var cx := float(c2 % 4) * 0.26 - 0.39
			var cz := -float(int(c2 / 4)) * 0.36
			C.append({"x": cx, "z": cz, "w": 0.2, "d": 0.3, "h": 0.01, "col": "5a2a6a", "txt": "", "down": true, "gt": str(c2 + 1), "act": "%s %d" % [step, c2 + 1], "sel": ""})
		C.append({"x": -0.065, "z": 0.3, "w": 1.0, "d": 0.07, "h": 0.01, "col": "1f1236", "txt": "Memory Poker: turn two cards, remember where each lies", "act": "", "sel": ""})
	if C.is_empty() and mine_turn:
		# choice phases have no board: lay each option out as a big labelled tile in two rows
		var firsts: Array = []
		for m in moves(st, me):
			if not firsts.has(str(m.parts[0])): firsts.append(str(m.parts[0]))
		var cnt: int = mini(firsts.size(), 8)
		var per: int = 4 if cnt > 3 else cnt
		for a in cnt:
			var rx: float = (float(a % per) - float(per - 1) * 0.5) * 0.46
			var rz: float = -float(int(a / per)) * 0.24
			C.append({"x": rx, "z": rz, "w": 0.43, "d": 0.2, "h": 0.01, "col": "6a5a44", "txt": str(firsts[a]), "act": str(firsts[a]), "sel": ""})
		C.append({"x": 0.0, "z": 0.2, "w": 1.0, "d": 0.07, "h": 0.01, "col": "1f1236", "txt": "Either Or: choose one", "act": "", "sel": ""})
	info.append("Phase %s." % ph)
	if st.over:
		info.append("Over")
	for i in int(st.n):
		info.append(seat_info(st, i))
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, _i: int) -> float:
	var ph: String = str(st.phase)
	if ph == "rect" or ph == "ch3d":
		return 300.0
	if ph == "gplace" or ph == "manhole" or ph == "tree":
		return 180.0
	if ph == "poker" or ph == "cubes":
		return 60.0
	return 30.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)
