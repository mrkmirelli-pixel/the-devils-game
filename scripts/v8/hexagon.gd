extends RefCounted
## S1 final, game 2: Hexagon. Memorise 19 hexes, then name straight lines of three
## that sum to the target. The ten official broadcast boards are used for rounds 1-10.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Hexagon"
const INTRO := ["Hexagon.", "Memorise 19 numbers. After the board flips, name the lines of three that add up to the target."]
const RULES := [
	"The board is 19 regular hexagons in rows of 3, 4, 5, 4 and 3. The front of each tile is a number; the back is a letter from A to S. There are 27 straight lines of three: nine across, nine down-right and nine down-left. A bent triple is not a line. Letter order in a declaration does not matter.",
	"Each round the numbers are shown for 30 seconds. The board then flips to its letters and the target is revealed. Buzz and name a line by its letters within 10 seconds. A correct unused line is +1. A miss, a repeat, a declaration in numbers, a non-line, or a late declaration is -1. Found answers are not marked, and the number of answers is not announced.",
	"A round ends when every answer has been found, or when 90 seconds pass with no buzz. Each declaration restarts the 90 seconds. Ten rounds; the higher score wins. A tie is played off in extra rounds. The player with more Pieces starts with 1 point.",
	"Rounds 1 to 10 use the official broadcast boards and targets (35 answers in all; board 8 includes 10s and a target of 18). Extra rounds, if needed, use seeded boards of 1-9 with a target that 2 to 5 lines reach. As a table game, seats form tables of two; leftover seats sit out. A cap of ten extra rounds is a stand-in so a bot match can end; the show did not print a cap.",
]
const LETTERS := "ABCDEFGHIJKLMNOPQRS"
const LINES := [
	"ABC", "DEF", "EFG", "HIJ", "IJK", "JKL", "MNO", "NOP", "QRS",
	"AEJ", "BFK", "CGL", "DIN", "EJO", "FKP", "HMQ", "INR", "JOS",
	"ADH", "BEI", "CFJ", "EIM", "FJN", "GKO", "JNQ", "KOR", "LPS",
]
## Official broadcast boards, A-S, with the published target. Answers were checked against the 27 lines.
const SHOW := [
	{"t": 5, "n": [1, 6, 3, 2, 4, 5, 6, 2, 5, 2, 1, 3, 4, 5, 3, 5, 1, 1, 3]},
	{"t": 7, "n": [2, 3, 2, 6, 5, 4, 1, 4, 3, 7, 4, 4, 2, 1, 1, 5, 6, 2, 2]},
	{"t": 6, "n": [4, 3, 3, 1, 2, 1, 4, 5, 2, 3, 5, 1, 3, 5, 2, 2, 2, 3, 3]},
	{"t": 9, "n": [6, 1, 2, 3, 5, 6, 2, 3, 4, 3, 1, 5, 3, 2, 3, 4, 6, 4, 3]},
	{"t": 8, "n": [3, 1, 2, 6, 3, 7, 2, 4, 2, 2, 3, 6, 7, 3, 4, 1, 5, 6, 1]},
	{"t": 12, "n": [2, 3, 5, 4, 4, 5, 1, 2, 8, 3, 5, 4, 4, 5, 7, 2, 8, 1, 1]},
	{"t": 10, "n": [6, 5, 2, 4, 3, 4, 2, 2, 5, 5, 3, 6, 7, 5, 1, 4, 1, 1, 2]},
	{"t": 18, "n": [6, 7, 5, 5, 1, 10, 10, 4, 4, 6, 8, 6, 10, 9, 1, 1, 4, 2, 10]},
	{"t": 11, "n": [4, 7, 1, 4, 3, 3, 5, 6, 3, 2, 5, 2, 2, 6, 1, 1, 1, 2, 5]},
	{"t": 15, "n": [5, 6, 5, 7, 8, 1, 6, 4, 4, 2, 3, 3, 4, 6, 6, 7, 4, 1, 8]},
]
## Axial-ish display offsets for the 3-4-5-4-3 layout (x, z).
const XY := [
	Vector2(1, 0), Vector2(2, 0), Vector2(3, 0),
	Vector2(0.5, 1), Vector2(1.5, 1), Vector2(2.5, 1), Vector2(3.5, 1),
	Vector2(0, 2), Vector2(1, 2), Vector2(2, 2), Vector2(3, 2), Vector2(4, 2),
	Vector2(0.5, 3), Vector2(1.5, 3), Vector2(2.5, 3), Vector2(3.5, 3),
	Vector2(1, 4), Vector2(2, 4), Vector2(3, 4),
]
const RING := [4, 5, 8, 10, 13, 14] # E F I K N O (0-based)
const CENTER := 9 # J

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "pieces": 3, "vp": 0, "ready": false})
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
		var sc := {a: 0, b: 0}
		if int(st.players[a].pieces) != int(st.players[b].pieces):
			var more: int = a if int(st.players[a].pieces) > int(st.players[b].pieces) else b
			sc[more] = 1
		var T := {
			"id": tid, "seats": [a, b], "score": sc, "round": 0, "extra": 0,
			"phase": "mem", "board": [], "target": 0, "found": [], "done": false, "mem": {},
		}
		_deal(st, T)
		st.tables.append(T)
		k += 2
		tid += 1
	for j in range(k, n):
		st.out.append(int(order[j]))
		st.players[int(order[j])].vp = -99
	if (st.tables as Array).is_empty():
		st.over = true
	return st

static func _deal(st: Dictionary, T: Dictionary) -> void:
	var r: int = int(T.round)
	var nums: Array
	var target: int
	if r < 10:
		nums = (SHOW[r].n as Array).duplicate()
		target = int(SHOW[r].t)
	else:
		var pack: Dictionary = _gen(st, T, r)
		nums = pack.n
		target = int(pack.t)
	T.board = nums
	T.target = target
	T.found = []
	T.phase = "mem"
	T.mem = {}
	for s in T.seats:
		st.players[int(s)].ready = false
		T.mem[int(s)] = _memory(st, T, int(s))

static func _gen(st: Dictionary, T: Dictionary, r: int) -> Dictionary:
	for attempt in 40:
		var R := XRng.new(hash([int(st.seed), int(T.id), r, attempt, 61]))
		var nums: Array = []
		for _k in 19:
			nums.append(R.pick_i(9) + 1)
		var counts := {}
		for ln in LINES:
			var s: int = _sum(nums, ln)
			counts[s] = int(counts.get(s, 0)) + 1
		var opts: Array = []
		for t in counts.keys():
			var c: int = int(counts[t])
			if c >= 2 and c <= 5:
				opts.append(int(t))
		if opts.is_empty():
			continue
		opts.sort()
		return {"n": nums, "t": int(opts[R.pick_i(opts.size())])}
	return {"n": (SHOW[0].n as Array).duplicate(), "t": int(SHOW[0].t)}

static func _sum(nums: Array, ln: String) -> int:
	return int(nums[_ix(ln[0])]) + int(nums[_ix(ln[1])]) + int(nums[_ix(ln[2])])

static func _ix(ch: String) -> int:
	return LETTERS.find(ch)

static func _answers(nums: Array, target: int) -> Array:
	var out: Array = []
	for ln in LINES:
		if _sum(nums, ln) == target:
			out.append(ln)
	return out

static func _canon(id: String) -> String:
	var s := id.to_upper()
	s = s.replace("d:", "").replace("D:", "").replace(",", "").replace(" ", "")
	if s.length() != 3:
		return ""
	for ln in LINES:
		var ok := true
		for k in 3:
			if s.find(ln[k]) < 0:
				ok = false
				break
		if ok:
			return ln
	return ""

static func _memory(st: Dictionary, T: Dictionary, i: int) -> Dictionary:
	# Deterministic imperfect recall: always J, then the ring, then the edge.
	# Thresholds aim at about 13 cells, in line with what the finalists held.
	var held := {}
	held[CENTER] = true
	for c in 19:
		if c == CENTER:
			continue
		var R := XRng.new(hash([int(st.seed), int(T.id), int(T.round), TG.rot(st, i), c, 47]))
		var thr := 0.85 if RING.has(c) else 0.55
		if R.f() < thr:
			held[c] = true
	return held

static func _knows(T: Dictionary, i: int, ln: String) -> bool:
	var held: Dictionary = T.mem[i]
	for k in 3:
		if not held.has(_ix(ln[k])):
			return false
	return _sum(T.board, ln) == int(T.target)

static func _known_lines(T: Dictionary, i: int) -> Array:
	var out: Array = []
	for ln in LINES:
		if (T.found as Array).has(ln):
			continue
		if _knows(T, i, ln):
			out.append(ln)
	return out

static func _table_of(st: Dictionary, i: int) -> int:
	for t in (st.tables as Array).size():
		if (st.tables[t].seats as Array).has(i):
			return t
	return -1

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	var U: Array = []
	for T in st.tables:
		if bool(T.done):
			continue
		if str(T.phase) == "mem":
			for s in T.seats:
				if not bool(st.players[int(s)].ready):
					U.append(int(s))
		elif str(T.phase) == "seek":
			U.append_array(T.seats)
	return U

static func moves(st: Dictionary, i: int) -> Array:
	var t: int = _table_of(st, i)
	if t < 0 or st.over:
		return []
	var T: Dictionary = st.tables[t]
	var M: Array = []
	if str(T.phase) == "mem":
		M.append({"id": "ready", "parts": ["Ready"]})
		return M
	if str(T.phase) != "seek":
		return M
	M.append({"id": "wait", "parts": ["Wait"]})
	# a line is picked one hex at a time, in any order (every order of the three letters is a move)
	for ln in LINES:
		for pm in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
			var a := "%s%s%s" % [ln[pm[0]], ln[pm[1]], ln[pm[2]]]
			M.append({"id": "d:%s" % a, "parts": [a[0], a[1], a[2]]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if st.over:
		return lines
	# Memorise first, per table, then seek buzzes.
	var by_t := {}
	for k in mv.keys():
		var i := int(k)
		var t: int = _table_of(st, i)
		if t < 0:
			continue
		if not by_t.has(t):
			by_t[t] = {}
		by_t[t][i] = str(mv[k])
	for t in by_t.keys():
		var T: Dictionary = st.tables[int(t)]
		if bool(T.done):
			continue
		if str(T.phase) == "mem":
			for i in by_t[t].keys():
				if str(by_t[t][i]) == "ready":
					st.players[int(i)].ready = true
			if int(T.seats[0]) >= 0 and bool(st.players[int(T.seats[0])].ready) and bool(st.players[int(T.seats[1])].ready):
				T.phase = "seek"
				lines.append("Table %d, round %d: the board flips. Target %d." % [int(T.id) + 1, int(T.round) + 1, int(T.target)])
		elif str(T.phase) == "seek":
			_seek(st, T, by_t[t], lines)
	var all_done := true
	for T2 in st.tables:
		if not bool(T2.done):
			all_done = false
			break
	if all_done:
		st.over = true
	return lines

static func _seek(st: Dictionary, T: Dictionary, mv: Dictionary, lines: Array) -> void:
	# One buzz this step: the highest-confidence legal declaration. Others must wait.
	var best_i := -1
	var best_ln := ""
	var best_sc := -1.0
	for i in mv.keys():
		var id: String = str(mv[i])
		if id == "wait" or id == "ready":
			continue
		var ln: String = _canon(id)
		var sc: float = 0.0
		if ln == "":
			sc = 0.1 # a non-line still seizes the buzzer, then scores a miss
		elif (T.found as Array).has(ln):
			sc = 0.2
		elif _knows(T, int(i), ln):
			sc = 3.0
		else:
			sc = 0.4 # a guessed line
		sc += 0.001 * (8.0 - float(TG.rot(st, int(i))))
		if sc > best_sc:
			best_sc = sc
			best_i = int(i)
			best_ln = ln
	if best_i < 0:
		# 90 seconds of silence
		_end_round(st, T, lines)
		return
	_declare(st, T, best_i, best_ln, lines)
	var left: Array = _answers(T.board, int(T.target))
	var remain := 0
	for ln2 in left:
		if not (T.found as Array).has(ln2):
			remain += 1
	if remain == 0:
		_end_round(st, T, lines)

static func _declare(st: Dictionary, T: Dictionary, i: int, ln: String, lines: Array) -> void:
	var ok := ln != "" and not (T.found as Array).has(ln) and _answers(T.board, int(T.target)).has(ln)
	if ok:
		(T.found as Array).append(ln)
		T.score[i] = int(T.score[i]) + 1
		st.players[i].vp = int(st.players[i].vp) + 1
		lines.append("%s declares %s. Correct.  Score %s." % [st.players[i].name, ln, _score_lab(st, T)])
	else:
		T.score[i] = int(T.score[i]) - 1
		st.players[i].vp = int(st.players[i].vp) - 1
		var why := "a miss"
		if ln == "":
			why = "a non-line"
		elif (T.found as Array).has(ln):
			why = "a repeat"
		lines.append("%s declares %s. %s.  Score %s." % [st.players[i].name, (ln if ln != "" else "nothing valid"), why, _score_lab(st, T)])

static func _score_lab(st: Dictionary, T: Dictionary) -> String:
	var a: int = int(T.seats[0])
	var b: int = int(T.seats[1])
	return "%s %d, %s %d" % [st.players[a].name, int(T.score[a]), st.players[b].name, int(T.score[b])]

static func _end_round(st: Dictionary, T: Dictionary, lines: Array) -> void:
	var left: Array = []
	for ln in _answers(T.board, int(T.target)):
		if not (T.found as Array).has(ln):
			left.append(ln)
	if left.is_empty():
		lines.append("Table %d, round %d is complete." % [int(T.id) + 1, int(T.round) + 1])
	else:
		lines.append("Table %d, round %d ends with %s unfound." % [int(T.id) + 1, int(T.round) + 1, ", ".join(left)])
	T.round = int(T.round) + 1
	if int(T.round) >= 10:
		var a: int = int(T.seats[0])
		var b: int = int(T.seats[1])
		if int(T.score[a]) == int(T.score[b]):
			if int(T.extra) >= 10:
				_finish_table(st, T, lines)
				return
			T.extra = int(T.extra) + 1
			lines.append("Table %d is tied. Extra round %d." % [int(T.id) + 1, int(T.extra)])
			_deal(st, T)
			return
		_finish_table(st, T, lines)
		return
	_deal(st, T)

static func _finish_table(st: Dictionary, T: Dictionary, lines: Array) -> void:
	var a: int = int(T.seats[0])
	var b: int = int(T.seats[1])
	var sa: int = int(T.score[a])
	var sb: int = int(T.score[b])
	if sa > sb:
		st.players[a].pieces = int(st.players[a].pieces) + 3
		lines.append("%s wins the table, %d to %d, and takes 3 Pieces." % [st.players[a].name, sa, sb])
	elif sb > sa:
		st.players[b].pieces = int(st.players[b].pieces) + 3
		lines.append("%s wins the table, %d to %d, and takes 3 Pieces." % [st.players[b].name, sb, sa])
	else:
		lines.append("Table %d is drawn, %d apiece." % [int(T.id) + 1, sa])
	T.done = true
	T.phase = "over"

static func bot(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "wait"
	var T: Dictionary = st.tables[t]
	if str(T.phase) == "mem":
		return "ready"
	var known: Array = _known_lines(T, i)
	if known.is_empty():
		return "wait"
	# Prefer a line the opponent does not also know, then by letter order (stable).
	var opp: int = int(T.seats[0]) if int(T.seats[1]) == i else int(T.seats[1])
	var unique: Array = []
	for ln in known:
		if not _knows(T, opp, ln):
			unique.append(ln)
	var pick: Array = unique if not unique.is_empty() else known
	pick.sort()
	return "d:%s" % str(pick[0])

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		sc.append(float(st.players[i].pieces) + float(st.players[i].vp) * 0.01)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t < 0:
		return "%s  sits out.  %d Pieces" % [st.players[i].name, int(st.players[i].pieces)]
	var T: Dictionary = st.tables[t]
	var sc: int = int(T.score[i])
	var ph := "memorise" if str(T.phase) == "mem" else "target %d" % int(T.target)
	return "%s  %d pts  %s  round %d  %d Pieces" % [st.players[i].name, sc, ph, int(T.round) + 1, int(st.players[i].pieces)]

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.08, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var myt: int = _table_of(st, me)
	var ti: int = _shown(st, me)
	var T: Dictionary = st.tables[ti] if not (st.tables as Array).is_empty() else {}
	if T.is_empty():
		return {"cells": [{"x": 0.0, "z": 0.0, "w": 0.5, "d": 0.08, "h": 0.01, "col": "3a2a0c", "txt": "No table", "act": "", "sel": ""}], "info": ["Hexagon"]}
	var sx := 0.17
	var sz := 0.145
	var ph := str(T.phase)
	var flip: bool = ph != "mem"
	var show_ans: bool = bool(T.done) or ph == "over"
	var mine_turn: bool = me >= 0 and myt == ti and not st.over and not show_ans and (turn(st) as Array).has(me)
	var picked: String = "".join(PackedStringArray(sel))
	# letters that can still finish a line with the hexes already picked
	var open_l := {}
	if mine_turn and flip:
		for ln in LINES:
			var ok := true
			for ch in picked:
				if ln.find(ch) < 0: ok = false
			if ok:
				for ch in ln:
					if picked.find(ch) < 0: open_l[ch] = true
	for c in 19:
		var v: Vector2 = XY[c]
		var L: String = LETTERS[c]
		var col := "7a5ea8"
		var txt := L
		var gt := ""
		if not flip:
			col = "6a4c9c"
			txt = str(int(T.board[c]))
			gt = L
		else:
			col = "3d3466"
		if show_ans:
			txt = str(int(T.board[c]))
			gt = L
			col = "3d3466"
			for ln in T.found:
				if str(ln).find(L) >= 0: col = "3f8a54"
		var cell := {"x": (v.x - 2.0) * sx, "z": (v.y - 2.0) * sz, "w": 0.16, "d": 0.14, "h": 0.05, "col": col, "txt": txt, "gl": "hex", "gt": gt,
			"act": L if open_l.has(L) else "", "sel": "", "tip": "Hex %s" % L}
		if picked.find(L) >= 0:
			cell.mine = true
			cell.col = "5a46a0"
		C.append(cell)
	# banner
	var tgt: String = ""
	if ph == "mem": tgt = "Memorise the numbers, then press Ready"
	elif ph == "seek": tgt = "Name a line of three that adds up to %d" % int(T.target)
	else: tgt = "Table over"
	var banner := "Table %d, round %d of 10" % [ti + 1, int(T.round) + 1]
	if int(T.round) >= 10: banner = "Table %d, extra round %d" % [ti + 1, int(T.extra)]
	C.append(_pill(0.0, -0.48, 1.5, banner + ".  " + tgt, "3a2a0c"))
	# the target as a gold coin on the right while seeking
	if flip:
		C.append({"x": 0.98, "z": -0.1, "w": 0.2, "d": 0.2, "h": 0.05, "col": "d8b25a", "txt": str(int(T.target)), "act": "", "sel": ""})
		C.append(_pill(0.98, 0.06, 0.26, "TARGET", "2a2230"))
	# the two players and their scores, left and right
	var seats: Array = T.seats
	for k in 2:
		var pi: int = int(seats[k])
		if pi < 0: continue
		var x: float = -0.98 if k == 0 else 0.98
		var zz: float = 0.3 if flip else -0.1
		if flip and k == 1: zz = 0.3
		C.append(_pill(x, zz, 0.3, str(st.players[pi].name), "8b1e1e" if pi == me else "2a2a2a"))
		C.append({"x": x, "z": zz + 0.12, "w": 0.15, "d": 0.15, "h": 0.05, "col": "c9a24a", "txt": str(int(T.score[pi])), "act": "", "sel": ""})
		C.append(_pill(x, zz + 0.25, 0.3, "points", "2a2230"))
	# controls and a hint line
	var hint := ""
	if mine_turn and ph == "mem":
		C.append({"x": 0.0, "z": 0.64, "w": 0.4, "d": 0.12, "h": 0.1, "col": "3f8a54", "txt": "Ready", "act": "ready", "sel": ""})
		hint = "Study the numbers; the board flips when both are ready"
	elif mine_turn and flip:
		C.append({"x": 0.0, "z": 0.64, "w": 0.3, "d": 0.12, "h": 0.1, "col": "6a5a44", "txt": "Wait", "act": "wait", "sel": ""})
		hint = "Click three hexes in a straight line" if picked == "" else "Picked %s: click %s more" % [picked, "two" if picked.length() == 1 else "one"]
	elif ph == "mem": hint = "Waiting for the other player"
	elif not st.over and not show_ans: hint = "Round in progress"
	if hint != "": C.append(_pill(0.0, 0.48, 1.5, hint, "2a2230"))
	var lab2 := "Table %d, round %d" % [ti + 1, int(T.round) + 1]
	if ph == "mem": lab2 += ". Memorise."
	elif ph == "seek": lab2 += ". Target %d." % int(T.target)
	else: lab2 = "Table %d over" % (ti + 1)
	info.append(lab2)
	if st.over:
		info.append("Over")
	for i in st.n:
		info.append(seat_info(st, i))
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, i: int) -> float:
	var t: int = _table_of(st, i)
	if t < 0:
		return 30.0
	return 30.0 if str(st.tables[t].phase) == "mem" else 90.0

static func on_timeout(st: Dictionary, i: int) -> String:
	var t: int = _table_of(st, i)
	if t >= 0 and str(st.tables[t].phase) == "mem":
		return "ready"
	return "wait"

## board clarity: the table drawn in front of you (yours, else the first)
static func _shown(st: Dictionary, me: int) -> int:
	return maxi(0, _table_of(st, me)) if me >= 0 else 0
