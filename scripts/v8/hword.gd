extends RefCounted
## S3 day 5 main match: Hidden Word (히든 워드). Setters give clue nouns that an AI scores against their hidden noun.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Hidden Word"
const INTRO := ["Hidden Word.", "Give clues to your hidden noun. A machine scores every clue, and the others try to name the word."]
const RULES := [
	"Each player draws an envelope of five different nouns. A turn order is drawn. On your turn as setter you choose one noun from your envelope as the hidden word. In round two you choose from the four left.",
	"Clues must be nouns from the word list. Each clue is scored from 0 to 99 percent by the machine, which measures how close its meaning is to the hidden word. You see the score of each clue. You may give up to ten clues in a stage. A clue of 95 percent or more ends the stage at once. If none reaches 95, the highest scoring clue is revealed to the table. Revealing your best clue early is also allowed (a stand-in for the show's fifteen minute limit).",
	"After each stage the other players write their guesses in secret and show them together. A player may spend one Piece for one extra answer for each hidden word. A correct guess earns 1 point, and the setter's turn ends.",
	"If nobody is right, the setter earns 1 point after stage one, 2 in all after stage two and 3 in all after stage three, and the next stage begins. Each stage adds a new revealed clue to the old ones. After stage three the turn ends.",
	"Round one ends when everyone has been setter once. Round two is the same with all points doubled. Rank by points. The top third live, the last player is eliminated and the first player earns 4 Pieces.",
	"Stand-in: the show's machine scored Korean words and its scores could change. Here it is a fixed meaning table of 60 English nouns, so a score is always the same. Hidden words, clues and guesses all come from that list."]
const CATS := ["Animals", "Food", "Home", "Nature", "Transport and tools", "People"]
const LEX := [
	"dog|animal3 mammal2 pet2 land fur loyal bark", "cat|animal3 mammal2 pet2 land fur hunter", "horse|animal3 mammal2 farm2 land fur ride fast",
	"lion|animal3 mammal2 wild2 land fur hunter king", "eagle|animal3 bird3 wild sky hunter", "shark|animal3 fish3 sea2 wild hunter",
	"frog|animal3 water2 small green amphibian2", "bee|animal3 insect3 sky small sweet farm", "whale|animal3 mammal2 sea3 huge", "snake|animal3 reptile3 wild land poison long",
	"bread|food3 bake2 grain2 soft meal", "rice|food3 grain3 meal2 white", "apple|food3 fruit3 sweet red tree", "cheese|food3 dairy3 milk salty", "egg|food3 white farm meal bake",
	"honey|food3 sweet3 bee2 sticky", "soup|food3 hot2 liquid2 meal2", "cake|food3 sweet2 bake2 party2", "tea|food drink3 hot2 liquid leaf", "salt|food seasoning3 white salty3 sea",
	"sofa|furniture3 seat3 soft2 living2 cushion", "couch|furniture3 seat3 soft2 living2 relax", "bed|furniture3 sleep3 soft room2", "table|furniture3 flat meal wood", "lamp|light3 furniture electric room",
	"door|house3 wood entry3 lock", "key|lock3 metal small entry2", "clock|time3 round wall2 number", "mirror|glass3 face2 wall room", "window|glass3 house3 view2 light",
	"river|water3 flow3 land long", "mountain|land3 high3 rock2 snow", "forest|tree3 green2 land wild2", "ocean|water3 sea3 huge salt", "rain|water3 sky3 weather3 cloud",
	"snow|water white3 weather3 cold3 sky", "sun|sky3 light3 hot2 day2", "moon|sky3 light night3 round", "desert|land3 sand3 hot dry", "island|land sea3 small water",
	"car|vehicle3 road3 wheel2 engine2", "train|vehicle3 rail3 wheel2 long engine", "ship|vehicle3 sea3 water crew", "plane|vehicle3 sky3 wing2 engine fast", "bicycle|vehicle2 road2 wheel3 pedal",
	"hammer|tool3 metal wood nail3", "knife|tool3 metal sharp3 meal", "needle|tool metal sharp3 small thread2", "rope|tool long thread2 knot", "ladder|tool climb3 high wood",
	"doctor|person3 hospital3 medicine2 white", "teacher|person3 school3 book2", "king|person3 crown3 palace2 power", "soldier|person3 army3 weapon war", "thief|person3 steal3 night crime2",
	"farmer|person3 farm3 land grain", "sailor|person3 sea3 ship2 crew", "painter|person3 art3 colour2", "pilot|person3 plane3 sky2 fast", "judge|person3 law3 court2 power"]
const NW := 60
const STAGE_MAX := 3
const CLUE_MAX := 10

static var _W: Array = []
static var _S: Array = []

static func _lex() -> void:
	if _W.size() > 0: return
	var vecs: Array = []
	for e in LEX:
		var pr: PackedStringArray = str(e).split("|")
		_W.append(pr[0])
		var d := {}
		for t in pr[1].split(" "):
			var w: int = 1
			var nm: String = t
			if t.substr(t.length() - 1).is_valid_int():
				w = int(t.substr(t.length() - 1))
				nm = t.substr(0, t.length() - 1)
			d[nm] = w
		var key: int = 20 if pr[0] == "couch" else _W.size() - 1
		for k in 16: d["~%d" % k] = posmod(hash([key, k, 61]), 3)
		vecs.append(d)
	for a in NW:
		var row: Array = []
		for b in NW:
			if a == b: row.append(100); continue
			var dot := 0.0
			var na := 0.0
			var nb := 0.0
			for k in vecs[a]:
				na += float(vecs[a][k]) * float(vecs[a][k])
				if vecs[b].has(k): dot += float(vecs[a][k]) * float(vecs[b][k])
			for k in vecs[b]: nb += float(vecs[b][k]) * float(vecs[b][k])
			row.append(mini(99, int(round(100.0 * dot / sqrt(na * nb)))))
		_S.append(row)

static func sim(a: int, b: int) -> int:
	_lex()
	return int(_S[a][b])
static func word(k: int) -> String:
	_lex()
	return str(_W[k])
static func _title(k: int) -> String:
	return word(k).capitalize()
static func _wid(nm: String) -> int:
	_lex()
	return _W.find(nm)

static func create(names: Array, seed_v: int) -> Dictionary:
	_lex()
	var n: int = mini(names.size(), 12)
	var st := {"n": n, "players": [], "over": false, "rot": posmod(hash([seed_v, 31]), maxi(1, n)), "seed": seed_v, "round": 1, "k": 0,
		"phase": "pick", "order": [], "used": [], "cur": {}, "log": []}
	var pool: Array = range(NW)
	pool.sort_custom(func(a, b): return hash([seed_v, a, 311]) < hash([seed_v, b, 311]))
	for i in n:
		var rp: int = TG.rot(st, i)
		var env: Array = []
		for j in 5: env.append(pool[rp * 5 + j])
		st.players.append({"name": names[i], "pieces": 3, "score": 0, "env": env, "spent": []})
	var ord: Array = range(n)
	ord.sort_custom(func(a, b): return hash([seed_v, a, 312]) < hash([seed_v, b, 312]))
	st.order = ord
	_new_turn(st)
	return st

static func _new_turn(st: Dictionary) -> void:
	st.phase = "pick"
	st.cur = {"setter": int(st.order[int(st.k)]), "word": -1, "stage": 1, "clues": [], "rev": [], "cl_used": [], "g": {}, "done": {}, "buy": {}, "xused": {}}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	var c: Dictionary = st.cur
	if st.phase == "guess":
		var r: Array = []
		for i in int(st.n):
			if i != int(c.setter) and not c.done.has(i): r.append(i)
		return r
	return [int(c.setter)]

static func _cat_of(k: int) -> int:
	return k / 10

static func _avail_words(st: Dictionary, p: Dictionary) -> Array:
	return (p.env as Array).filter(func(w): return not (p.spent as Array).has(w))

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	var c: Dictionary = st.cur
	if st.over: return M
	if st.phase == "pick":
		for w in _avail_words(st, st.players[i]): M.append({"id": "h:%d" % w, "parts": [_title(int(w))]})
	elif st.phase == "clue":
		if (c.clues as Array).size() > 0: M.append({"id": "stop", "parts": ["Reveal best clue now"]})
		for k in NW:
			if k == int(c.word) or (c.cl_used as Array).has(k): continue
			M.append({"id": "c:%d" % k, "parts": [CATS[_cat_of(k)], _title(k)]})
	else:
		M.append({"id": "pass", "parts": ["Pass"]})
		var bought: bool = c.buy.has(i)
		if not bought and int(st.players[i].pieces) > 0 and not c.xused.has(i): M.append({"id": "buy", "parts": ["Buy a second answer"]})
		for a in NW:
			if not bought: M.append({"id": "g:%d" % a, "parts": [CATS[_cat_of(a)], _title(a)]})
			else:
				for b in range(a + 1, NW):
					M.append({"id": "g:%d:%d" % [a, b], "parts": [CATS[_cat_of(a)], _title(a), CATS[_cat_of(b)], _title(b)]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	var c: Dictionary = st.cur
	var sp: int = int(c.setter)
	var P: Dictionary = st.players[sp]
	if st.phase == "pick":
		var w: int = int(str(mv[sp]).substr(2))
		c.word = w
		(P.spent as Array).append(w)
		st.phase = "clue"
		L.append("%s seals a hidden word. Round %d, stage 1." % [P.name, int(st.round)])
		return L
	if st.phase == "clue":
		var id: String = str(mv[sp])
		if id.begins_with("c:"):
			var k: int = int(id.substr(2))
			var s: int = sim(k, int(c.word))
			(c.clues as Array).append([k, s])
			(c.cl_used as Array).append(k)
			if s >= 95 or (c.clues as Array).size() >= CLUE_MAX or false:
				_end_clues(st, L)
		else:
			_end_clues(st, L)
		return L
	var guessing: bool = false
	for i in mv:
		var id: String = str(mv[i])
		if id == "buy":
			c.buy[i] = true
			st.players[i].pieces = int(st.players[i].pieces) - 1
			c.xused[i] = true
			continue
		var gs: Array = []
		if id.begins_with("g:"):
			for t in id.substr(2).split(":"): gs.append(int(t))
		c.g[i] = gs
		c.done[i] = true
		guessing = true
	if (turn(st) as Array).size() == 0: _resolve_guess(st, L)
	return L

static func _end_clues(st: Dictionary, L: Array) -> void:
	var c: Dictionary = st.cur
	var best: Array = (c.clues as Array)[0]
	for e in c.clues:
		if int(e[1]) > int(best[1]): best = e
	(c.rev as Array).append(best)
	c.clues = []
	st.phase = "guess"
	c.g = {}; c.done = {}; c.buy = {}
	var P: Dictionary = st.players[int(c.setter)]
	L.append("%s's clue is revealed: %s, %d percent." % [P.name, _title(int(best[0])), int(best[1])])

static func _resolve_guess(st: Dictionary, L: Array) -> void:
	var c: Dictionary = st.cur
	var sp: int = int(c.setter)
	var mult: int = 2 if int(st.round) == 2 else 1
	var hit: Array = []
	for i in c.g:
		if (c.g[i] as Array).has(int(c.word)): hit.append(i)
	hit.sort()
	var gl: PackedStringArray = PackedStringArray()
	for i in range(int(st.n)):
		if i == sp: continue
		var t: PackedStringArray = PackedStringArray()
		for w in c.g.get(i, []): t.append(_title(int(w)))
		gl.append("%s %s" % [st.players[i].name, "/".join(t) if t.size() > 0 else "passes"])
	L.append("Guesses: " + ", ".join(gl) + ".")
	if hit.size() > 0:
		for i in hit: st.players[i].score = int(st.players[i].score) + mult
		var hn: PackedStringArray = PackedStringArray()
		for i in hit: hn.append(str(st.players[i].name))
		L.append("The word was %s. %s earn%s %d point%s. The turn ends." % [_title(int(c.word)), " and ".join(hn), "" if hit.size() > 1 else "s", mult, "" if mult == 1 else "s"])
		_end_turn(st, L)
		return
	st.players[sp].score = int(st.players[sp].score) + mult
	L.append("Nobody is right. %s earns %d point%s." % [st.players[sp].name, mult, "" if mult == 1 else "s"])
	if int(c.stage) >= STAGE_MAX:
		L.append("The word was %s. The turn ends." % _title(int(c.word)))
		_end_turn(st, L)
		return
	c.stage = int(c.stage) + 1
	c.g = {}; c.done = {}; c.buy = {}
	st.phase = "clue"
	L.append("Stage %d begins." % int(c.stage))

static func _end_turn(st: Dictionary, L: Array) -> void:
	st.log.append({"setter": int(st.cur.setter), "word": int(st.cur.word), "round": int(st.round)})
	st.k = int(st.k) + 1
	if int(st.k) >= int(st.n):
		if int(st.round) >= 2:
			_finish(st, L)
			return
		st.round = 2
		st.k = 0
		L.append("Round two begins. All points are doubled.")
	_new_turn(st)

static func _live(st: Dictionary) -> int:
	return maxi(1, int(round(float(st.n) / 3.0)))

static func _finish(st: Dictionary, L: Array) -> void:
	st.over = true
	st.phase = "over"
	var R: Array = ranking(st)
	var n: int = int(st.n)
	for j in n:
		var p: Dictionary = st.players[int(R[j].i)]
		if j == 0:
			p.pieces = int(p.pieces) + 4
			L.append("%s finishes first with %d points and earns 4 Pieces." % [p.name, int(p.score)])
		elif j < _live(st): L.append("%s reaches the living quarters with %d points." % [p.name, int(p.score)])
		elif j < n - 1: L.append("%s goes to prison with %d points." % [p.name, int(p.score)])
		else: L.append("%s finishes last with %d points and is eliminated." % [p.name, int(p.score)])

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n): sc.append(float(st.players[i].score))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	return "%s  %d points  %d Pieces" % [p.name, int(p.score), int(p.pieces)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 300
static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

# ---- Genius bots ---------------------------------------------------------
## each bot's own blurry sense of meaning: a fixed offset of at most 3 per seat, clue and word
static func _noisy(st: Dictionary, i: int, c: int, w: int) -> int:
	return sim(c, w) + posmod(hash([int(st.seed), TG.rot(st, i), c, w, 5]), 7) - 3

## words that still fit every revealed clue, as the table sees it
static func _cands(st: Dictionary, rev: Array, drop: Array) -> Array:
	var out: Array = []
	for w in NW:
		if drop.has(w): continue
		var ok: bool = true
		for e in rev:
			if w == int(e[0]) or absi(sim(int(e[0]), w) - int(e[1])) > 4: ok = false; break
		if ok: out.append(w)
	return out

static func _amb(c: int, s: int, cands: Array) -> int:
	var k: int = 0
	for w in cands:
		if w != c and absi(sim(c, int(w)) - s) <= 4: k += 1
	return k

static func _best_clue(st: Dictionary, h: int, rev: Array, used: Array, i: int) -> Array:
	var drop: Array = (st.used as Array).duplicate()
	for u in used: drop.append(u)
	var cands: Array = _cands(st, rev, drop)
	var bk: int = -1
	var bv: int = -1
	for k in NW:
		if k == h or used.has(k): continue
		var s: int = sim(k, h)
		var v: int = _amb(k, s, cands) * 100 - (500 if s >= 95 else 0) + posmod(hash([int(st.seed), i, k, 9]), 7)
		if v > bv: bv = v; bk = k
	return [bk, bv]

static func bot(st: Dictionary, i: int) -> String:
	var c: Dictionary = st.cur
	if st.phase == "pick":
		var p: Dictionary = st.players[i]
		var bw: int = -1
		var bv: int = -1000000
		for w in _avail_words(st, p):
			var v: int = int(_best_clue(st, int(w), [], [], i)[1])
			if v > bv: bv = v; bw = int(w)
		return "h:%d" % bw
	if st.phase == "clue":
		if (c.clues as Array).size() > 0: return "stop"
		var rev: Array = c.rev
		var r: Array = _best_clue(st, int(c.word), rev, c.cl_used, i)
		return "c:%d" % int(r[0])
	var drop: Array = (st.used as Array).duplicate()
	for e in c.rev: drop.append(int(e[0]))
	for e in st.players[i].env: drop.append(e)
	for e in st.log: drop.append(int(e.word))
	var fits: Array = []
	for w in NW:
		if drop.has(w): continue
		var f: int = 0
		for e in c.rev: f += absi(_noisy(st, i, int(e[0]), w) - int(e[1]))
		fits.append([f * 10 + posmod(hash([int(st.seed), TG.rot(st, i), w, 3]), 10), w])
	fits.sort_custom(func(a, b): return a[0] < b[0])
	if fits.is_empty(): return "pass"
	var two: bool = c.buy.has(i)
	if not two and int(st.players[i].pieces) >= 2 and fits.size() > 1 and not c.xused.has(i) and int(fits[1][0]) - int(fits[0][0]) <= 40:
		return "buy"
	if two:
		var a: int = mini(int(fits[0][1]), int(fits[1][1]))
		var b: int = maxi(int(fits[0][1]), int(fits[1][1]))
		return "g:%d:%d" % [a, b]
	return "g:%d" % int(fits[0][1])

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.09, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

const CATCOL := ["8a5a2a", "a8423a", "3a6aa8", "3f8a54", "6a5a8a", "8a3a6a"]

static func _pctcol(p: int) -> String:
	if p >= 80: return "3f8a54"
	if p >= 50: return "8a8a2a"
	if p >= 25: return "a8742a"
	return "a8423a"

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	var c: Dictionary = st.cur
	var sname: String = str(st.players[int(c.setter)].name)
	var banner: String = "Game over" if st.over else "Round %d of 2, %s sets, stage %d" % [mini(int(st.round), 2), sname, int(c.stage)]
	cells.append(_pill(0.0, -1.15, 2.4, banner, "3a2a0c"))
	var rv: Array = c.get("rev", [])
	# revealed clues as scored word tiles, colour by closeness
	for k in rv.size():
		var pc: int = int(rv[k][1])
		cells.append({"x": (float(k) - float(rv.size() - 1) * 0.5) * 0.62, "z": -0.8, "w": 0.58, "d": 0.3, "h": 0.12, "col": _pctcol(pc), "txt": "%s\n%d%%" % [_title(int(rv[k][0])), pc], "act": "", "sel": ""})
		info.append("Revealed clue: %s  %d percent" % [_title(int(rv[k][0])), pc])
	if rv.is_empty() and not st.over:
		cells.append(_pill(0.0, -0.8, 1.6, "No clue revealed yet", "2a2230"))
	if not st.over:
		cells.append({"x": 0.0, "z": -0.3, "w": 0.7, "d": 0.34, "h": 0.01, "col": "30283a", "txt": "Hidden word\n" + sname, "down": true, "act": "", "sel": "", "mine": me == int(c.setter)})
	for e in st.log: info.append("Round %d: %s was %s" % [int(e.round), st.players[int(e.setter)].name, _title(int(e.word))])
	if st.over:
		for e in st.log:
			cells.append(_pill(0.0, -0.2 + 0.12 * float(st.log.find(e)), 1.8, "Round %d: %s's word was %s" % [int(e.round), st.players[int(e.setter)].name, _title(int(e.word))], "2a2230"))
		return {"cells": cells, "info": info}
	if me < 0 or me >= int(st.n): return {"cells": cells, "info": info}
	var p: Dictionary = st.players[me]
	if me == int(c.setter) and int(c.word) >= 0:
		cells.append(_pill(0.0, 0.0, 1.6, "Your hidden word: " + _title(int(c.word)), "7a5a14"))
	cells.append(_pill(0.0, 0.14, 1.6, "Pieces %d" % int(p.pieces), "2a2230"))
	if not (turn(st) as Array).has(me):
		cells.append(_pill(0.0, 0.45, 2.0, "Waiting for the others", "2a2230"))
		return {"cells": cells, "info": info}
	# generic click-tree: the next part of every move that matches what is picked
	var s: int = sel.size()
	var opts: Array = []
	for m in moves(st, me):
		var pr: Array = m.parts
		if pr.size() <= s: continue
		var ok := true
		for q in s:
			if str(pr[q]) != str(sel[q]): ok = false
		if ok and not opts.has(str(pr[s])): opts.append(str(pr[s]))
	var is_cat: bool = false
	for o in opts:
		if CATS.has(o): is_cat = true
	var cols: int = 6 if is_cat else 5
	var w: float = 0.38 if is_cat else 0.44
	var gap: float = w + 0.04
	for a in opts.size():
		var rr: int = a / cols
		var inr: int = mini(cols, opts.size() - rr * cols)
		var o: String = str(opts[a])
		var ci: int = CATS.find(o)
		cells.append({"x": (float(a % cols) - float(inr - 1) * 0.5) * gap, "z": 0.5 + float(rr) * 0.26, "w": w, "d": 0.22, "h": 0.05,
			"col": CATCOL[ci] if ci >= 0 else ("c9a24a" if not (o == "Pass" or o.begins_with("Reveal") or o.begins_with("Buy")) else "6a5a44"), "txt": o, "act": o})
	return {"cells": cells, "info": info}
