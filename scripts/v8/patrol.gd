## Masked Patrol: the S2 day 1 Corrupt Police / Crooked Cops game, on a compact
## 15-station map of three crossing lines (the show used 176 Seoul Metro stations
## and 28 hidden Pieces). Ten Pieces are hidden; the thieves win by collecting six,
## or the cops win by catching every thief, or fifteen rounds end the hunt and a
## vote is taken. Everyone knows who the thieves are. Two corrupt officers (one if
## the table is small) sit in different teams and are known to each other and to
## the thieves. Cops place first, visibly; thieves then place in secret and may not
## start on a Piece. Thieves move up to two stations, collecting a Piece they pass
## or stop on; a caught thief loses their haul. Each cop, on their team's turn, has
## two actions: investigate or arrest, at their station or one step away. An
## investigation's true result is private; honest Genius bots share the truth with
## their team, and corrupt ones may lie. A corrupt officer's arrest always fails.
## After rounds 5 and 10 the haul is announced. Each team then names a corrupt
## officer or nobody. Scoring follows the show's Piece split. Role counts scale
## with the table (the show was 14: two thieves and three teams of four).
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Masked Patrol"
const NSTAT := 15
const NPCS := 10
const TARGET := 6
const MAXR := 15
const INTRO := ["Masked Patrol.", "Thieves take hidden Pieces from the lines. Two of the officers are with them."]
const RULES := ["Three lines meet at three interchanges, fifteen stations in all. Ten Pieces are hidden. The thieves win by taking six, the officers win by catching every thief, and a vote is held if fifteen rounds pass.",
	"Everyone knows who the thieves are. The corrupt officers know each other, and the thieves know them. They sit in different teams, so one team may be clean.",
	"Officers place first, in the open. Thieves then place in secret and may not start on a Piece. Thieves move up to two stations a round and take a Piece they pass or stop on. A caught thief loses what they are carrying.",
	"Each officer, on their team's turn, has two actions: look or arrest, at their station or one step away. Only the officer who looks sees the true clue, which is whether a thief has ever passed that station. A corrupt officer's arrest always fails.",
	"The haul is announced after rounds 5 and 10. Each team then names a corrupt officer, or nobody. Honest officers score for a catch and for a correct name, but a wrongly named honest officer loses the catch reward. If both corrupt officers are named, the thieves keep the haul; otherwise they hand half to the unnamed corrupt officers."]
# three lines: red 0-1-2-3-4-5, blue 6-7-2-8-9-10, green 11-12-8-13-4-14
const ADJ := {
	0: [1], 1: [0, 2], 2: [1, 3, 7, 8], 3: [2, 4], 4: [3, 5, 13, 14], 5: [4],
	6: [7], 7: [6, 2], 8: [2, 9, 12, 13], 9: [8, 10], 10: [9],
	11: [12], 12: [11, 8], 13: [8, 4], 14: [4]
}
const TEAMN := ["Red", "Blue", "Green"]
const TEAMC := ["#a3202c", "#2e4a7a", "#2d6a4f"]
const POS := [
	[-0.7, -0.45], [-0.42, -0.45], [-0.14, -0.45], [0.14, -0.45], [0.42, -0.45], [0.7, -0.45],
	[-0.7, 0.0], [-0.42, 0.0], [0.14, 0.0], [0.42, 0.0], [0.7, 0.0],
	[-0.7, 0.45], [-0.42, 0.45], [0.42, 0.45], [0.7, 0.45]
]

static func _lab(k: int) -> String: return "%02d" % (k + 1)
static func _near(a: int, b: int) -> bool:
	return a == b or (ADJ.has(a) and (ADJ[a] as Array).has(b))

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var n_th: int = 1 if n <= 5 else 2
	var n_cp: int = n - n_th
	var n_tm: int = 3 if n_cp >= 6 else 2
	var n_cr: int = 2 if n_cp >= 6 else 1
	var R := XRng.new(hash([seed_v, 31]))
	var idx: Array = range(n)
	XRng.shuffle(idx, R)
	var thieves: Array = idx.slice(0, n_th)
	var cops: Array = idx.slice(n_th)
	var teams: Array = []
	for t in n_tm: teams.append([])
	for k in cops.size(): teams[k % n_tm].append(cops[k])
	var corrupt: Array = []
	# one corrupt in each of the first n_cr teams, so one team can stay clean
	for t in n_cr:
		if (teams[t] as Array).is_empty(): continue
		var pick: int = int(teams[t][posmod(hash([seed_v, 41, t]), (teams[t] as Array).size())])
		corrupt.append(pick)
	var P: Array = []
	for i in n:
		var tm := -1
		for t in n_tm:
			if (teams[t] as Array).has(i): tm = t
		P.append({"name": names[i], "th": thieves.has(i), "cr": corrupt.has(i), "tm": tm, "at": -1, "bag": 0, "caught": false, "vote": -2})
	var pcs: Array = range(NSTAT)
	XRng.shuffle(pcs, XRng.new(hash([seed_v, 47])))
	pcs = pcs.slice(0, NPCS)
	var piece := {}
	for s in pcs: piece[int(s)] = true
	var order: Array = range(n_tm)
	return {"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)), "seed": seed_v,
		"thieves": thieves, "teams": teams, "corrupt": corrupt, "piece": piece, "trace": {}, "round": 1,
		"phase": "pc", "oi": 0, "ti": 0, "ci": 0, "an": 0, "order": order, "intel": [{}, {}, {}], "named": {},
		"turns": 0, "pts": []}

static func _cops_order(st: Dictionary) -> Array:
	var A: Array = []
	for t in st.teams:
		for i in t: A.append(i)
	A.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	return A
static func _th_order(st: Dictionary) -> Array:
	var A: Array = (st.thieves as Array).duplicate()
	A.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	return A
static func _alive_th(st: Dictionary) -> Array:
	return (st.thieves as Array).filter(func(i): return not bool(st.players[i].caught))
static func _cur_cop(st: Dictionary) -> int:
	var t: int = int(st.order[int(st.ti)])
	var mem: Array = st.teams[t]
	if mem.is_empty(): return -1
	return int(mem[int(st.ci) % mem.size()])

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	match str(st.phase):
		"pc":
			var o: Array = _cops_order(st).filter(func(i): return int(st.players[i].at) < 0)
			return [o[0]] if not o.is_empty() else []
		"pt":
			var o2: Array = _th_order(st).filter(func(i): return int(st.players[i].at) < 0)
			return [o2[0]] if not o2.is_empty() else []
		"tm": return _alive_th(st)
		"ca": return [_cur_cop(st)] if _cur_cop(st) >= 0 else []
		"vote": return range(int(st.n)).filter(func(i): return int(st.players[i].tm) >= 0)
	return []

static func _paths(st: Dictionary, fr: int, steps: int) -> Array:
	# all stations reachable in 0..steps moves, as end cells with a representative path length
	var seen := {fr: 0}
	var q: Array = [fr]
	var h := 0
	while h < q.size():
		var u: int = int(q[h]); h += 1
		if int(seen[u]) >= steps: continue
		for v in ADJ[u]:
			if not seen.has(v): seen[v] = int(seen[u]) + 1; q.append(v)
	return seen.keys()
static func moves(st: Dictionary, i: int) -> Array:
	if st.over: return []
	var M: Array = []
	if st.phase == "pc" or st.phase == "pt":
		for k in NSTAT:
			if st.phase == "pt" and (st.piece as Dictionary).has(k): continue
			M.append({"id": "p%d" % k, "parts": ["Place at %s" % _lab(k)]})
		return M
	if st.phase == "tm":
		for k in _paths(st, int(st.players[i].at), 2):
			M.append({"id": "m%d" % k, "parts": ["Move to %s" % _lab(k)]})
		return M
	if st.phase == "ca":
		var at: int = int(st.players[i].at)
		for k in NSTAT:
			if not _near(at, k): continue
			M.append({"id": "i%d" % k, "parts": ["Look at %s" % _lab(k)]})
			M.append({"id": "a%d" % k, "parts": ["Arrest at %s" % _lab(k)]})
		return M
	if st.phase == "vote":
		var t: int = int(st.players[i].tm)
		M.append({"id": "v-1", "parts": ["Name nobody"]})
		for j in st.teams[t]:
			M.append({"id": "v%d" % j, "parts": ["Name %s" % st.players[j].name]})
		return M
	return M

static func _collect(st: Dictionary, i: int, path_end: int, from: int) -> int:
	# collect pieces on a shortest path from-from to path_end (including the end, and the start if staying)
	var got := 0
	var cells: Array = [path_end]
	if from != path_end:
		# walk a shortest path so passed stations count
		var prev := {from: -1}
		var q: Array = [from]
		var h := 0
		while h < q.size() and not prev.has(path_end):
			var u: int = int(q[h]); h += 1
			for v in ADJ[u]:
				if not prev.has(v): prev[v] = u; q.append(v)
		var cur: int = path_end
		cells = []
		while cur != -1 and cur != from:
			cells.append(cur)
			cur = int(prev.get(cur, -1))
		cells.append(from)
		cells.reverse()
	for s in cells:
		st.trace[int(s)] = true
		if (st.piece as Dictionary).has(int(s)):
			st.piece.erase(int(s))
			st.players[i].bag = int(st.players[i].bag) + 1
			got += 1
	return got
static func _haul(st: Dictionary) -> int:
	var h := 0
	for i in st.thieves:
		if not st.players[i].caught: h += int(st.players[i].bag)
	return h
static func _pay(st: Dictionary, L: Array) -> void:
	var pts: Array = []
	for i in st.n: pts.append(0.0)
	var caught := 0
	for i in st.thieves:
		if st.players[i].caught: caught += 1
	# team names
	for t in (st.teams as Array).size():
		var named: int = int((st.named as Dictionary).get(t, -1))
		var has_cr := false
		var cr_i := -1
		for j in st.teams[t]:
			if st.players[j].cr: has_cr = true; cr_i = j
		var correct: bool = (named == cr_i) if has_cr else (named < 0 and not has_cr)
		# "nobody" is correct for a clean team only if they actually named nobody; puzzlthink: no bonus even if clean when nobody is named? "If nobody wins, nobody is named, and there is no bonus even if the team truly had no corrupt officer."
		if not has_cr and named < 0: correct = false
		for j in st.teams[t]:
			if st.players[j].cr: continue
			var mid: bool = named >= 0 and not st.players[named].cr and named != j
			# wrongly named honest officer (the one named) gets no arrest reward
			var self_wrong: bool = named == j
			if not self_wrong:
				pts[j] += float(caught)
			if correct: pts[j] += 1.0
	var named_cr := 0
	var unnamed_cr: Array = []
	for i in st.corrupt:
		var t: int = int(st.players[i].tm)
		if int((st.named as Dictionary).get(t, -1)) == i: named_cr += 1
		else: unnamed_cr.append(i)
	var bag := _haul(st)
	var both_named: bool = (st.corrupt as Array).size() > 0 and named_cr == (st.corrupt as Array).size()
	if both_named:
		var live: Array = _alive_th(st)
		if not live.is_empty():
			var share: float = float(bag) / float(live.size())
			for i in live: pts[i] += share
	else:
		var half: float = float(bag) * 0.5
		if not unnamed_cr.is_empty():
			var cs: float = half / float(unnamed_cr.size())
			for i in unnamed_cr: pts[i] += cs
		var live2: Array = _alive_th(st)
		if not live2.is_empty():
			var share2: float = (float(bag) - half) / float(live2.size())
			for i in live2: pts[i] += share2
	st.pts = pts
	for i in st.n: st.players[i]["score"] = pts[i]
	st.over = true
	L.append("The hunt is over. Haul %d, thieves caught %d." % [bag, caught])

static func _advance_cop(st: Dictionary) -> void:
	var t: int = int(st.order[int(st.ti)])
	var mem: Array = st.teams[t]
	st.an = int(st.an) + 1
	if int(st.an) >= 2:
		st.an = 0
		st.ci = int(st.ci) + 1
		if int(st.ci) >= mem.size():
			st.ci = 0
			st.ti = int(st.ti) + 1
			if int(st.ti) >= (st.order as Array).size():
				# next round or vote
				if _alive_th(st).is_empty() or _haul(st) >= TARGET or int(st.round) >= MAXR:
					st.phase = "vote"
					# auto-nobody if somehow no cops
					if turn(st).is_empty():
						st.named = {}
				else:
					if int(st.round) == 5 or int(st.round) == 10:
						pass  # announcement is in apply
					st.round = int(st.round) + 1
					# rotate team order
					var o: Array = st.order
					st.order = o.slice(1) + o.slice(0, 1)
					st.ti = 0
					st.phase = "tm"

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "pc" or st.phase == "pt":
		for i in mv:
			var k: int = int(str(mv[i]).substr(1))
			st.players[i].at = k
			if st.phase == "pc": L.append("%s places at %s." % [st.players[i].name, _lab(k)])
			else: L.append("%s places in secret." % st.players[i].name)
		if st.phase == "pc" and _cops_order(st).all(func(i): return int(st.players[i].at) >= 0):
			st.phase = "pt"
		elif st.phase == "pt" and _th_order(st).all(func(i): return int(st.players[i].at) >= 0):
			st.phase = "tm"
		st.turns = int(st.turns) + 1
		return L
	if st.phase == "tm":
		for i in mv:
			if st.players[i].caught: continue
			var k: int = int(str(mv[i]).substr(1))
			var fr: int = int(st.players[i].at)
			var got: int = _collect(st, i, k, fr)
			st.players[i].at = k
			if got > 0: L.append("A thief takes %d Piece%s." % [got, "" if got == 1 else "s"])
		if _haul(st) >= TARGET:
			L.append("The thieves have taken %d Pieces." % _haul(st))
			st.phase = "vote"
			st.turns = int(st.turns) + 1
			return L
		st.phase = "ca"
		st.ti = 0; st.ci = 0; st.an = 0
		st.turns = int(st.turns) + 1
		return L
	if st.phase == "ca":
		var i: int = _cur_cop(st)
		if not mv.has(i): return L
		var id: String = str(mv[i])
		var k: int = int(id.substr(1))
		st.players[i].at = k
		if id[0] == "i":
			var clue: bool = (st.trace as Dictionary).has(k)
			var report: bool = clue
			if st.players[i].cr: report = false if clue else report
			st.intel[int(st.players[i].tm)][k] = report
			if not st.players[i].cr or int(st.get("hum", -1)) == i:
				st.players[i]["seen"] = "A thief has passed %s." % _lab(k) if clue else "No trace at %s." % _lab(k)
			if not st.players[i].cr: L.append("%s looks at %s." % [st.players[i].name, _lab(k)])
			else: L.append("%s looks at %s." % [st.players[i].name, _lab(k)])
		else:
			# arrest
			var hit: Array = _alive_th(st).filter(func(j): return int(st.players[j].at) == k)
			if hit.is_empty() or st.players[i].cr:
				L.append("%s arrests at %s. Nobody is taken." % [st.players[i].name, _lab(k)])
			else:
				for j in hit:
					st.players[j].caught = true
					st.players[j].bag = 0
					L.append("%s is caught at %s and loses their haul." % [st.players[j].name, _lab(k)])
		if _alive_th(st).is_empty():
			L.append("Every thief has been caught.")
			st.phase = "vote"
			st.turns = int(st.turns) + 1
			return L
		_advance_cop(st)
		if st.phase == "vote":
			L.append("Fifteen rounds are over, or the hunt has a result. Each team names a corrupt officer, or nobody.")
		elif int(st.round) == 6 or int(st.round) == 11:
			# just advanced past 5 or 10
			if int(st.turns) > 0: L.append("After round %d the haul is %d." % [int(st.round) - 1, _haul(st)])
		st.turns = int(st.turns) + 1
		return L
	if st.phase == "vote":
		for i in mv:
			st.players[i].vote = int(str(mv[i]).substr(1))
		# tally if all cops have voted
		var waiting: bool = false
		for i in st.n:
			if int(st.players[i].tm) >= 0 and int(st.players[i].vote) == -2: waiting = true
		if waiting: st.turns = int(st.turns) + 1; return L
		for t in (st.teams as Array).size():
			var cnt := {}
			for j in st.teams[t]:
				var v: int = int(st.players[j].vote)
				cnt[v] = int(cnt.get(v, 0)) + 1
			var best := -1
			var bv := 0
			var tie := false
			for v in cnt:
				if int(cnt[v]) > bv: bv = int(cnt[v]); best = int(v); tie = false
				elif int(cnt[v]) == bv: tie = true
			st.named[t] = -1 if tie or best < 0 else best
			var nm: String = "nobody" if int(st.named[t]) < 0 else str(st.players[int(st.named[t])].name)
			L.append("%s team names %s." % [TEAMN[t], nm])
		_pay(st, L)
		st.turns = int(st.turns) + 1
		return L
	return L

static func _honest(st: Dictionary, i: int) -> bool:
	return int(st.players[i].tm) >= 0 and not st.players[i].cr
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.phase == "pc":
		# cops spread out, prefer empty stations, hashed offset
		var used := {}
		for j in st.n:
			if int(st.players[j].at) >= 0: used[int(st.players[j].at)] = true
		var best := 0
		var bv := -1e9
		var off: int = TG.rot(st, i)
		for t in NSTAT:
			var k: int = (t + off) % NSTAT
			var v: float = 0.0 if used.has(k) else 3.0
			v += 0.01 * float((k + off) % NSTAT)
			if v > bv: bv = v; best = k
		return "p%d" % best
	if st.phase == "pt":
		# thieves start next to a piece, not on one, away from cops
		var best := 0
		var bv := -1e9
		for k in NSTAT:
			if (st.piece as Dictionary).has(k): continue
			var v := 0.0
			for s in ADJ[k]:
				if (st.piece as Dictionary).has(int(s)): v += 4.0
			for j in st.n:
				if int(st.players[j].tm) >= 0 and not st.players[j].cr and int(st.players[j].at) == k: v -= 5.0
				elif int(st.players[j].tm) >= 0 and int(st.players[j].at) >= 0 and _near(int(st.players[j].at), k) and not st.players[j].cr: v -= 2.0
			v += 0.01 * float(posmod(hash([int(st.seed), k, i]), 10))
			if v > bv: bv = v; best = k
		return "p%d" % best
	if st.phase == "tm":
		var at: int = int(p.at)
		var best: int = at
		var bv := -1e9
		for k in _paths(st, at, 2):
			var v := 0.0
			# simulate collect
			if (st.piece as Dictionary).has(k): v += 8.0
			for s in ADJ.get(k, []):
				if (st.piece as Dictionary).has(int(s)): v += 2.5
			for j in st.n:
				if int(st.players[j].tm) < 0 or st.players[j].cr: continue
				if int(st.players[j].at) == k: v -= 12.0
				elif _near(int(st.players[j].at), k): v -= 4.0
			v -= float(int(_paths(st, at, 2).find(k))) * 0.001
			if v > bv: bv = v; best = k
		return "m%d" % best
	if st.phase == "ca":
		var at: int = int(p.at)
		# corrupt: look away from thieves, never arrest on a thief
		if p.cr:
			for k in NSTAT:
				if not _near(at, k): continue
				var on: bool = _alive_th(st).any(func(j): return int(st.players[j].at) == k)
				if not on: return "i%d" % k
			return "i%d" % at
		# honest: arrest if a thief would be... they do not see thieves. Use team intel: arrest a cell with a clue if they already looked there, else look at an unused neighbour, prefer clue-adjacent
		var intel: Dictionary = st.intel[int(p.tm)]
		for k in NSTAT:
			if not _near(at, k): continue
			if bool(intel.get(k, false)) and int(st.an) == 1: return "a%d" % k
		for k in NSTAT:
			if not _near(at, k): continue
			if not intel.has(k): return "i%d" % k
		for k in NSTAT:
			if _near(at, k) and bool(intel.get(k, false)): return "a%d" % k
		return "i%d" % at
	if st.phase == "vote":
		if p.cr:
			# name an honest teammate, or nobody
			for j in st.teams[int(p.tm)]:
				if j != i and not st.players[j].cr: return "v%d" % j
			return "v-1"
		# honest: if a teammate's stored team report ever... we only have the last report per cell. Name nobody unless this team has a known liar we cannot see. Default nobody on a 3-team table when unsure.
		return "v-1"
	return "wait"

static func ranking(st: Dictionary) -> Array:
	if (st.pts as Array).is_empty():
		var z: Array = []
		for i in st.n: z.append(0.0)
		return TG.rank_rows(st, z)
	var sc: Array = []
	for v in st.pts: sc.append(float(v))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if p.th:
		if p.caught: return "thief, caught"
		return "thief" if st.over else "on the hunt"
	if st.over:
		return "%s team, %.1f pts" % [TEAMN[int(p.tm)] if int(p.tm) >= 0 else "?", float(p.get("score", 0))]
	return "%s team" % TEAMN[int(p.tm)] if int(p.tm) >= 0 else ""

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Round %d of %d" % [int(st.round), MAXR]]
	if st.phase == "pc": info.append("Officers place")
	elif st.phase == "pt": info.append("Thieves place")
	elif st.phase == "tm": info.append("Thieves move")
	elif st.phase == "ca": info.append("%s team acts" % TEAMN[int(st.order[int(st.ti)])])
	elif st.phase == "vote": info.append("Each team names a corrupt officer")
	if st.over or int(st.round) > 5: info.append("Haul %d / %d" % [_haul(st), TARGET])
	var see_th: bool = me >= 0 and (st.players[me].th or st.players[me].cr or st.over)
	var see_pc: bool = me >= 0 and (st.players[me].th or st.players[me].cr)
	var click := {}
	if me >= 0 and not st.over and turn(st).has(me):
		for m in moves(st, me):
			if (m.parts as Array).size() >= 1: click[m.parts[0]] = true
	for k in NSTAT:
		var x: float = float(POS[k][0])
		var z: float = float(POS[k][1])
		var sl := ""
		for pre in ["Place at ", "Move to ", "Look at ", "Arrest at "]:
			if click.has(pre + _lab(k)): sl = pre + _lab(k)
		var col := "#d9c9a3"
		if k == 2 or k == 4 or k == 8: col = "#cfc6b0"
		C.append({"x": x, "z": z, "w": 0.14, "d": 0.1, "h": 0.02, "col": col, "txt": _lab(k), "act": "", "sel": sl})
		if see_pc and (st.piece as Dictionary).has(k):
			C.append({"x": x - 0.045, "z": z, "w": 0.04, "d": 0.04, "h": 0.04, "col": "#d4ac0d", "txt": "", "act": "", "sel": sl})
		# pawns
		var nhere := 0
		for i in st.n:
			if int(st.players[i].at) != k: continue
			if st.players[i].th and not see_th and not st.players[i].caught: continue
			var ox := -0.01 + 0.03 * float(nhere % 3)
			var oz := -0.02 + 0.04 * float(int(nhere / 3) % 2)
			var pc := "#333333"
			if int(st.players[i].tm) >= 0: pc = TEAMC[int(st.players[i].tm)]
			if st.players[i].th: pc = "#111111"
			C.append({"x": x + ox, "z": z + oz, "w": 0.028, "d": 0.028, "h": 0.05, "col": pc, "txt": "", "act": "", "sel": sl})
			nhere += 1
	if me >= 0:
		var p: Dictionary = st.players[me]
		if p.th: info.append("You are a thief. Carrying %d." % int(p.bag))
		elif p.cr: info.append("You are a corrupt officer on the %s team." % TEAMN[int(p.tm)])
		elif int(p.tm) >= 0: info.append("You are an officer on the %s team." % TEAMN[int(p.tm)])
		if p.get("seen", "") != "": info.append(str(p.seen))
		if p.cr or p.th:
			var names: Array = []
			for j in st.corrupt: names.append(st.players[j].name)
			info.append("Corrupt officers: %s" % ", ".join(names))
			for j in _alive_th(st): info.append("%s is at %s, carrying %d" % [st.players[j].name, _lab(int(st.players[j].at)), int(st.players[j].bag)])
		if int(p.tm) >= 0:
			var intel: Dictionary = st.intel[int(p.tm)]
			for s in intel:
				if bool(intel[s]): info.append("Team note: a thief has passed %s" % _lab(int(s)))
		if st.phase == "vote" and int(p.tm) >= 0:
			if click.has("Name nobody"): C.append({"x": 0.0, "z": 0.72, "w": 0.28, "d": 0.1, "h": 0.012, "col": "#6b5a3a", "txt": "Nobody", "act": "", "sel": "Name nobody"})
	return {"cells": C, "info": info}
