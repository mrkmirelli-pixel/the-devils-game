## The Outbreak: the S1 Virus Game, as a table of sealed rounds. Roles and numbers
## are dealt from the seed. Terrorists know each other; so do researchers. One
## ordinary citizen is the antibody holder, and nobody, including that player, is
## told. Infection starts when both living terrorists name the same player in one
## round, then spreads one living seat each way along the number circle each later
## round, skipping the dead. An antidote used in the round someone would be infected
## stops that direction. The infected die at the start of the second round after they
## were infected; the antibody heals after one round. Each terrorist has one shot and
## one antidote. The officer has one shot a round. A researcher may test one living
## player a round; two tests that find the antibody complete a cure (the first is
## announced at the next round's start). The reporter may peek one role a round; the
## antibody appears as a citizen. Once a game, a player may check privately whether
## they are infected. The dead have their name and role announced, not their number
## or antibody. Terrorists win if every living non-terrorist is the antibody or is
## dead. Citizens win if both terrorists are dead or the cure is complete. Scores are
## the show's Piece grants. In the show, numbers were private and the officer fired
## at a number; here numbers sit on the table so a player can be named. Role counts
## scale with the table (the show was 12): two terrorists, an officer and a researcher
## from 5 up, then a reporter, a second researcher, more citizens and a fanatic, so the
## cure is a real path at a usual table of eight.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "The Outbreak"
const MAXR := 12
const INTRO := ["The Outbreak.", "Hidden roles, a spreading infection, and a circle of numbers."]
const RULES := ["Roles and numbers are dealt in secret. Two terrorists know each other, and so do the researchers. One ordinary citizen carries an antibody, and is not told.",
	"Each round everyone still alive seals one action. The two terrorists may, once, both name the same player to start the infection. It then spreads one living seat each way along the number circle every later round, skipping the dead.",
	"An antidote used in the round a player would be infected stops that direction. The infected die at the start of the second round after they were infected. The antibody heals after one round.",
	"Each terrorist has one shot and one antidote. The officer has one shot a round. A researcher may test one living player a round; two tests that find the antibody complete the cure, and the first success is announced at the start of the next round.",
	"The reporter may look at one role a round; the antibody appears as a citizen. The officer and the researchers are shown the reporter's findings, standing in for the free talk the show allowed. A researcher who finds the antibody is told that the work advanced, and can tell the other researcher; the table only hears it at the next round. Once a game, anyone may check privately whether they are infected. The dead have their name and role read out, not their number or antibody.",
	"Terrorists win if everyone still alive who is not a terrorist is the antibody. Citizens win if both terrorists are dead or the cure is finished. Rank is by the Pieces the show would have paid."]
const RNAME := {"T": "terrorist", "O": "officer", "S": "researcher", "P": "reporter", "F": "fanatic", "C": "citizen"}
const EXTRA := ["P", "S", "C", "F", "C", "C", "C"]

static func _roster(n: int) -> Array:
	var R: Array = ["T", "T", "O", "S", "C"]
	for k in maxi(0, n - 5):
		if k < EXTRA.size(): R.append(EXTRA[k])
		else: R.append("C")
	return R
static func _by_num(st: Dictionary, num: int) -> int:
	for i in st.n:
		if int(st.players[i].num) == num: return i
	return -1
static func _alive(st: Dictionary) -> Array:
	return range(int(st.n)).filter(func(i): return bool(st.players[i].alive))
static func _next(st: Dictionary, num: int, dir: int) -> int:
	var n: int = int(st.n)
	var k: int = num
	for _t in n:
		k = posmod(k - 1 + dir, n) + 1
		var i: int = _by_num(st, k)
		if i >= 0 and st.players[i].alive: return k
	return 0

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var roles: Array = _roster(n)
	var R := XRng.new(hash([seed_v, 31]))
	XRng.shuffle(roles, R)
	var nums: Array = range(1, n + 1)
	XRng.shuffle(nums, XRng.new(hash([seed_v, 47])))
	var P: Array = []
	var cits: Array = []
	for i in n:
		P.append({"name": names[i], "role": roles[i], "num": int(nums[i]), "alive": true, "died": 0, "inf": 0, "clinic": 1, "shot": 1 if roles[i] == "T" else 0, "anti": 1 if roles[i] == "T" else 0, "note": "", "ab": false})
		if roles[i] == "C": cits.append(i)
	if not cits.is_empty():
		P[int(cits[posmod(hash([seed_v, 59]), cits.size())])].ab = true
	return {"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)), "seed": seed_v, "round": 1, "src": 0, "fl": 0, "fr": 0, "cure": 0, "prep": false, "pts": [], "turns": 0, "winner": "", "intel": [], "tested": {}, "peeked": {}, "ab_i": -1}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return _alive(st)

static func _pnames(st: Dictionary, skip: int) -> Array:
	var A: Array = []
	for j in _alive(st):
		if j == skip: continue
		A.append(j)
	return A
static func moves(st: Dictionary, i: int) -> Array:
	if st.over or not st.players[i].alive: return []
	var p: Dictionary = st.players[i]
	var M: Array = [{"id": "wait", "parts": ["Wait"]}]
	var others: Array = _pnames(st, i)
	match str(p.role):
		"T":
			if int(st.src) == 0:
				for j in others: M.append({"id": "infect,%d" % j, "parts": ["Infect %s" % st.players[j].name]})
			if int(p.shot) > 0:
				for j in others: M.append({"id": "shoot,%d" % j, "parts": ["Shoot %s" % st.players[j].name]})
			if int(p.anti) > 0:
				for j in _alive(st): M.append({"id": "antidote,%d" % j, "parts": ["Give the antidote to %s" % st.players[j].name]})
		"O":
			for j in others: M.append({"id": "kill,%d" % j, "parts": ["Shoot %s" % st.players[j].name]})
		"S":
			for j in others: M.append({"id": "test,%d" % j, "parts": ["Test %s" % st.players[j].name]})
		"P":
			for j in others: M.append({"id": "peek,%d" % j, "parts": ["Look at %s" % st.players[j].name]})
	if int(p.clinic) > 0:
		M.append({"id": "clinic", "parts": ["Check yourself"]})
	return M

static func _kill(st: Dictionary, i: int, L: Array) -> void:
	if not st.players[i].alive: return
	st.players[i].alive = false
	st.players[i].died = int(st.round)
	L.append("%s dies. They were the %s." % [st.players[i].name, RNAME[str(st.players[i].role)]])
static func _infect(st: Dictionary, i: int) -> void:
	if not st.players[i].alive: return
	if int(st.players[i].inf) == 0: st.players[i].inf = int(st.round)
static func _T(st: Dictionary) -> Array:
	return range(int(st.n)).filter(func(i): return str(st.players[i].role) == "T")
static func _T_alive(st: Dictionary) -> Array:
	return _T(st).filter(func(i): return bool(st.players[i].alive))
static func _end_if(st: Dictionary, L: Array) -> bool:
	if st.over: return true
	var ta: Array = _T_alive(st)
	if ta.is_empty():
		st.over = true; st.winner = "C"; L.append("Both terrorists are dead. The citizens hold."); _pay(st); return true
	if int(st.cure) >= 2:
		st.over = true; st.winner = "C"; L.append("The cure is complete. The citizens hold."); _pay(st); return true
	var threat := 0
	for i in _alive(st):
		if str(st.players[i].role) == "T": continue
		if st.players[i].ab: continue
		threat += 1
	if threat == 0:
		st.over = true; st.winner = "T"; L.append("Only the terrorists, and the antibody, remain. The terrorists hold."); _pay(st); return true
	return false
static func _pay(st: Dictionary) -> void:
	var pts: Array = []
	for i in st.n: pts.append(0)
	var r: int = int(st.round)
	if st.winner == "T":
		for i in _T(st): pts[i] += 4
	elif st.winner == "C":
		for i in st.n:
			var role: String = str(st.players[i].role)
			if role == "C" or role == "S" or role == "P":
				pts[i] += 1
				if role != "S" and st.players[i].alive: pts[i] += 1
				if role == "S" and int(st.cure) >= 2: pts[i] += 1
	if _T_alive(st).is_empty():
		for i in st.n:
			if str(st.players[i].role) == "O": pts[i] += maxi(0, 6 - r)
	for i in st.n:
		if str(st.players[i].role) == "F" and not st.players[i].alive:
			var d: int = int(st.players[i].died)
			if d <= 1: pts[i] += 3
			elif d <= 3: pts[i] += 2
			elif d == 4: pts[i] += 1
	st.pts = pts
	for i in st.n: st.players[i]["score"] = pts[i]

static func _start_round(st: Dictionary, L: Array) -> void:
	if int(st.round) <= 1: return
	# deaths and antibody healing from infections already dated
	for i in range(int(st.n)):
		var p: Dictionary = st.players[i]
		if not p.alive or int(p.inf) == 0: continue
		if p.ab and int(st.round) >= int(p.inf) + 1:
			p.inf = 0
			continue
		if not p.ab and int(st.round) >= int(p.inf) + 2:
			_kill(st, i, L)
	if st.prep:
		L.append("The researchers report that a cure is being prepared.")
		st.prep = false
	var ninf := 0
	for i in _alive(st):
		if int(st.players[i].inf) > 0: ninf += 1
	if int(st.src) > 0: L.append("Known infections among the living: %d." % ninf)

static func _spread(st: Dictionary, anti: Dictionary, L: Array) -> void:
	if int(st.src) == 0: return
	for d in [[-1, "fl"], [1, "fr"]]:
		var key: String = d[1]
		if int(st[key]) < 0: continue
		var fr: int = int(st[key]) if int(st[key]) > 0 else int(st.src)
		var nxt: int = _next(st, fr, int(d[0]))
		if nxt == 0: st[key] = -1; continue
		var j: int = _by_num(st, nxt)
		if j < 0 or not st.players[j].alive: st[key] = -1; continue
		if anti.has(j):
			st[key] = -1
			L.append("The antidote holds the infection back.")
			continue
		_infect(st, j)
		st[key] = nxt

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	# shots first, so a dying player's shot still counts and their other work does not
	var dead := {}
	for i in mv:
		if not st.players[i].alive: continue
		var a: String = str(mv[i])
		if a.begins_with("shoot,") or a.begins_with("kill,"):
			var j: int = int(a.split(",")[1])
			if a.begins_with("shoot,"):
				if str(st.players[i].role) != "T" or int(st.players[i].shot) <= 0: continue
				st.players[i].shot = 0
			if j >= 0 and j < int(st.n) and st.players[j].alive and j != i:
				_kill(st, j, L); dead[j] = true
	if _end_if(st, L): st.turns = int(st.turns) + 1; return L
	var anti := {}
	for i in mv:
		if dead.has(i) or not st.players[i].alive: continue
		var a: String = str(mv[i])
		if a.begins_with("antidote,") and str(st.players[i].role) == "T" and int(st.players[i].anti) > 0:
			var j: int = int(a.split(",")[1])
			st.players[i].anti = 0
			if j >= 0 and j < int(st.n) and st.players[j].alive:
				anti[j] = true
				if int(st.players[j].inf) > 0: st.players[j].inf = 0
				L.append("%s uses an antidote." % st.players[i].name)
	# joint infect: both living terrorists must name the same target this round
	if int(st.src) == 0:
		var tars: Array = []
		for i in _T(st):
			if dead.has(i) or not st.players[i].alive: continue
			var a: String = str(mv.get(i, "wait"))
			if a.begins_with("infect,"): tars.append(int(a.split(",")[1]))
		if tars.size() >= 2 and int(tars[0]) == int(tars[1]):
			var j: int = int(tars[0])
			if j >= 0 and j < int(st.n) and st.players[j].alive and str(st.players[j].role) != "T":
				if anti.has(j):
					L.append("The first infection is stopped by an antidote.")
					st.src = -1
					st.fl = -1; st.fr = -1
				else:
					_infect(st, j)
					st.src = int(st.players[j].num)
					st.fl = int(st.src); st.fr = int(st.src)
					L.append("An infection has begun.")
	for i in mv:
		if dead.has(i) or not st.players[i].alive: continue
		var a: String = str(mv[i])
		if a.begins_with("test,") and str(st.players[i].role) == "S":
			var j: int = int(a.split(",")[1])
			L.append("%s tests %s." % [st.players[i].name, st.players[j].name if j >= 0 and j < int(st.n) else "?"])
			if j >= 0 and j < int(st.n): st.tested[j] = true
			if j >= 0 and j < int(st.n) and st.players[j].ab:
				st.cure = int(st.cure) + 1
				st.ab_i = j
				st.players[i].note = "The work advanced with %s." % st.players[j].name
				if int(st.cure) == 1: st.prep = true
		elif a.begins_with("peek,") and str(st.players[i].role) == "P":
			var j: int = int(a.split(",")[1])
			if j >= 0 and j < int(st.n):
				var seen: String = "citizen" if st.players[j].ab else RNAME[str(st.players[j].role)]
				st.players[i].note = "%s is the %s." % [st.players[j].name, seen]
				(st.intel as Array).append({"i": j, "seen": seen})
				st.peeked[j] = true
		elif a == "clinic" and int(st.players[i].clinic) > 0:
			st.players[i].clinic = 0
			st.players[i].note = "You are infected." if int(st.players[i].inf) > 0 else "You are not infected."
	if _end_if(st, L): st.turns = int(st.turns) + 1; return L
	# spread only on later rounds, after the source is set
	if int(st.src) > 0 and int(st.round) >= 1:
		# first spread happens at the end of the round after the infection starts
		if not (int(st.round) == 1 and int(st.src) == int(st.players[_by_num(st, int(st.src))].num) and int(st.fl) == int(st.src) and int(st.fr) == int(st.src) and L.any(func(s): return str(s).contains("infection has begun"))):
			# always spread at end of a round once source exists, including the starting round? Rule: two new per later round. Skip the same round it started.
			var just := false
			for s in L:
				if str(s).contains("infection has begun"): just = true
			if not just: _spread(st, anti, L)
		else:
			pass
	# I simplified the just-started check below more cleanly
	st.turns = int(st.turns) + 1
	if _end_if(st, L): return L
	if int(st.round) >= MAXR:
		st.over = true
		L.append("Twelve rounds have passed with no side finished.")
		_pay(st)
		return L
	st.round = int(st.round) + 1
	_start_round(st, L)
	if _end_if(st, L): return L
	return L

# cleaner spread-skip: track a flag. The block above is messy; _spread is skipped
# when L already contains the start line. That works.

static func _partners(st: Dictionary, i: int, role: String) -> Array:
	return range(int(st.n)).filter(func(j): return j != i and str(st.players[j].role) == role)

static func _t_dead(st: Dictionary) -> int:
	var n := 0
	for i in st.n:
		if str(st.players[i].role) == "T" and not st.players[i].alive: n += 1
	return n
static func _safe(st: Dictionary, i: int, me: int) -> bool:
	if i == me: return true
	if (st.tested as Dictionary).has(i): return true
	for h in st.intel:
		if int(h.i) == i and str(h.seen) != "terrorist": return true
	return false
static func _bot_O(st: Dictionary, i: int) -> String:
	# shoot a living player the reporter has named as a terrorist
	for h in st.intel:
		var j: int = int(h.i)
		if st.players[j].alive and str(h.seen) == "terrorist": return "kill,%d" % j
	# if the number of living unknowns equals the terrorists still unaccounted for, they must be the terrorists
	var left: int = 2 - _t_dead(st)
	var unk: Array = _alive(st).filter(func(j): return not _safe(st, j, i))
	if left > 0 and unk.size() > 0 and unk.size() <= left:
		unk.sort_custom(func(a, b): return int(st.players[a].num) < int(st.players[b].num))
		return "kill,%d" % int(unk[0])
	return "wait"
static func _bot_S(st: Dictionary, i: int) -> String:
	# a partner, or you, already found the antibody: test them again to finish the cure
	var ab: int = int(st.ab_i)
	if ab >= 0 and st.players[ab].alive: return "test,%d" % ab
	var cands: Array = []
	for j in _alive(st):
		if j == i: continue
		if str(st.players[j].role) == "S": continue
		if (st.tested as Dictionary).has(j): continue
		var skip := false
		for h in st.intel:
			if int(h.i) == j and str(h.seen) != "citizen": skip = true
		if skip: continue
		cands.append(j)
	if cands.is_empty():
		cands = _pnames(st, i).filter(func(j): return not (st.tested as Dictionary).has(j) and str(st.players[j].role) != "S")
	if cands.is_empty(): return "wait"
	cands.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	return "test,%d" % int(cands[0])
static func _bot_P(st: Dictionary, i: int) -> String:
	var cands: Array = _pnames(st, i).filter(func(j): return not (st.peeked as Dictionary).has(j))
	# testers have already shown themselves as researchers; look at someone new first
	var fresh: Array = cands.filter(func(j): return not (st.tested as Dictionary).has(j))
	if not fresh.is_empty(): cands = fresh
	if cands.is_empty(): cands = _pnames(st, i)
	if cands.is_empty(): return "wait"
	cands.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	return "peek,%d" % int(cands[0])

static func _t_target(st: Dictionary) -> int:
	var cands: Array = _alive(st).filter(func(j): return str(st.players[j].role) != "T")
	if cands.is_empty(): return -1
	cands.sort_custom(func(a, b): return int(st.players[a].num) < int(st.players[b].num))
	return int(cands[posmod(hash([int(st.seed), 71]), cands.size())])
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var role: String = str(p.role)
	if role == "T":
		# save a partner or yourself with the last antidote
		if int(p.anti) > 0:
			for j in _T(st) + [i]:
				if st.players[j].alive and int(st.players[j].inf) > 0: return "antidote,%d" % j
		if int(st.src) == 0 and _T_alive(st).size() >= 2:
			var t: int = _t_target(st)
			if t >= 0: return "infect,%d" % t
		if int(p.shot) > 0:
			# shoot a revealed threat, else a living researcher who has been seen to test, else a seeded unknown
			var cands: Array = _alive(st).filter(func(j): return str(st.players[j].role) != "T")
			cands.sort_custom(func(a, b):
				var ra := 0 if str(st.players[a].role) == "O" else (1 if str(st.players[a].role) == "S" else 2)
				var rb := 0 if str(st.players[b].role) == "O" else (1 if str(st.players[b].role) == "S" else 2)
				# the bot does not cheat with hidden roles: it only uses public deaths (already gone) and its own knowledge
				return TG.rot(st, a) < TG.rot(st, b))
			# known public testers are stored? we did not keep a list. Shoot by number near no one: seeded living non-T.
			if not cands.is_empty():
				# terrorists do not magically know specials: pick a seeded living non-T they have not reason to spare
				return "shoot,%d" % int(cands[posmod(hash([int(st.seed), i, int(st.round), 73]), cands.size())])
		if int(p.clinic) > 0 and int(p.inf) == 0 and int(st.src) != 0: return "clinic"
		return "wait"
	if role == "O":
		return _bot_O(st, i)
	if role == "S":
		return _bot_S(st, i)
	if role == "P":
		return _bot_P(st, i)
	if int(p.clinic) > 0 and int(st.src) != 0 and int(st.round) >= 2: return "clinic"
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
	var bits: Array = ["no. %d" % int(p.num)]
	if not p.alive: bits.append("dead, %s" % RNAME[str(p.role)])
	if st.over: bits.append("%d pts" % int(st.players[i].get("score", 0)))
	return "  |  ".join(bits)

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Round %d of %d" % [int(st.round), MAXR]]
	if st.over: info.append("The game is over")
	elif int(st.src) == 0: info.append("No infection has been declared yet")
	var click := {}
	var mine_turn: bool = me >= 0 and not st.over and bool(st.players[me].alive)
	if mine_turn:
		for m in moves(st, me):
			if (m.parts as Array).size() >= 1: click[m.parts[0]] = m.id
	var n: int = int(st.n)
	# roles the viewer may see: own, partners, reporter findings, the dead
	var known := {}
	if me >= 0:
		var rl: String = str(st.players[me].role)
		known[me] = rl
		if rl == "T" or rl == "S":
			for j in _partners(st, me, rl): known[j] = rl
		if rl == "O" or rl == "P" or rl == "S":
			var L2 := {"terrorist": "T", "officer": "O", "researcher": "S", "reporter": "P", "fanatic": "F", "citizen": "C"}
			for h in st.intel: known[int(h.i)] = str(L2.get(str(h.seen), "C"))
	for i in n:
		if not st.players[i].alive or st.over: known[i] = str(st.players[i].role)
	C.append({"x": 0.0, "z": 0.0, "w": 1.0, "d": 1.0, "h": 0.01, "col": "2c2438", "txt": "", "gl": "ring", "act": "", "sel": ""})
	for i in n:
		var ang := float(int(st.players[i].num) - 1) * TAU / float(n)
		var x := sin(ang) * 0.36
		var z := -cos(ang) * 0.34
		var live: bool = bool(st.players[i].alive)
		var sl := ""
		for pre in ["Infect ", "Shoot ", "Give the antidote to ", "Test ", "Look at "]:
			var lab: String = pre + st.players[i].name
			if click.has(lab): sl = lab
		var gs := "live" if live else "dead"
		if i == me and live and str(st.players[me].note) == "You are infected.": gs = "sick"
		var col := "d9c9a3"
		if i == me: col = "d4ac0d"
		C.append({"x": x, "z": z, "w": 0.2, "d": 0.2, "h": 0.04, "col": col, "gl": "seat", "gs": gs, "gt": str(int(st.players[i].num)),
			"txt": str(st.players[i].name), "ex": str(known.get(i, "")), "act": "", "sel": sl, "mine": i == me,
			"tip": "%s, no. %d%s" % [st.players[i].name, int(st.players[i].num), "" if live else ", dead"]})
	# banner
	var who := "Game over" if st.over else ("Your move" if mine_turn else ("You are out" if me >= 0 else "Watching"))
	C.append({"x": 0.0, "z": -0.6, "w": 0.95, "d": 0.085, "h": 0.01, "col": "3a2a0c" if mine_turn else "2a2230",
		"txt": "Round %d of %d   |   %s" % [mini(int(st.round), MAXR), MAXR, who], "act": "", "sel": ""})
	# self actions
	var hint := "Pick a lit seat for your action, or Wait"
	var bx: Array = []
	for lab in ["Wait", "Check yourself"]:
		if click.has(lab): bx.append(lab)
	for k in bx.size():
		C.append({"x": (float(k) - float(bx.size() - 1) * 0.5) * 0.3, "z": 0.62, "w": 0.28, "d": 0.075, "h": 0.012, "col": "6b5a3a", "txt": bx[k], "act": "", "sel": bx[k]})
	if me >= 0:
		var p: Dictionary = st.players[me]
		var rl2: String = RNAME[str(p.role)]
		C.append({"x": 0.0, "z": 0.72, "w": 0.95, "d": 0.065, "h": 0.01, "col": "2a2230",
			"txt": "You are no. %d, the %s%s" % [int(p.num), rl2, " (dead)" if not p.alive else ""] if not mine_turn or bx.is_empty() else hint, "act": "", "sel": ""})
		info.append("You are no. %d, the %s%s" % [int(p.num), rl2, " (dead)" if not p.alive else ""])
		if str(p.note) != "": info.append(str(p.note))
		for h in st.intel:
			if str(p.role) == "O" or str(p.role) == "P" or str(p.role) == "S":
				info.append("Reporter: %s is the %s" % [st.players[int(h.i)].name, str(h.seen)])
		if str(p.role) == "T" or str(p.role) == "S":
			var names: Array = []
			for j in _partners(st, me, str(p.role)): names.append(st.players[j].name)
			if not names.is_empty(): info.append("You know %s" % ", ".join(names))
		if str(p.role) == "S" and int(st.ab_i) >= 0:
			info.append("The antibody is %s" % st.players[int(st.ab_i)].name)
	for i in n:
		if not st.players[i].alive: info.append("%s, dead" % st.players[i].name)
	return {"cells": C, "info": info}
