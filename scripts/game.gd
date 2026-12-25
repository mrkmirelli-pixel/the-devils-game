extends Node
## The season state machine, ported from game4.js (v4). All state lives in S (plain data) so it saves with store_var.
## Bots draw from seeded generators, so the same choices always replay the same way. Nothing is left to chance at runtime.

signal changed
signal host_line(text: String)
signal intro_line(i: int, n: int)
signal sfx(kind: String)
signal toast(text: String)
signal dealer_act(kind: String)

const COL := [0xd6b25e, 0xc9474f, 0x6aa6d6, 0x7db37a, 0xb68ad6, 0xe08a4a, 0x5cc2b0, 0xe6dcc0]
const NAMES := [["Mark", ""], ["Theo", "analytical"], ["Amara", "deceptive"], ["Kang", "aggressive"], ["Ines", "cautious"], ["Jun", "erratic"], ["Callum", "cautious"], ["Priya", "analytical"]]
const LSTY := {"honest": "smart", "schemer": "bluffer", "aggressive": "hawk", "cautious": "smart"}
const XSTY := {"honest": "smart", "schemer": "trader", "aggressive": "sniper", "cautious": "smart"}
const CSTY := {"honest": "smart", "schemer": "bluffer", "aggressive": "hawk", "cautious": "honest"}
const DAYS := 7
const TG := preload("res://scripts/v8/tg.gd")
const Seasons := preload("res://scripts/seasons.gd")
const HostLines := preload("res://scripts/hostlines.gd")
const MATCHES := {"lowest": {"name": "Lowest Alone", "loc": "Main Hall", "v8": 1}, "breath": {"name": "Held Breath", "loc": "Main Hall", "v8": 1}, "fence": {"name": "Fence Line", "loc": "Main Hall", "v8": 1}, "morris": {"name": "Morris Duel", "loc": "Main Hall", "v8": 1},
	"tigers": {"name": "Tigers and Goats", "loc": "Main Hall", "v8": 1}, "hidden5": {"name": "Hidden Five", "loc": "Main Hall", "v8": 1}, "target20": {"name": "Target Twenty", "loc": "Main Hall", "v8": 1}, "squares": {"name": "Three Squares", "loc": "Main Hall", "v8": 1},
	"colours": {"name": "Colour Count", "loc": "Main Hall", "v8": 1}, "snipe": {"name": "Snipe Poker", "loc": "Main Hall", "v8": 1}, "hunt": {"name": "The Number Hunt", "loc": "Main Hall", "v8": 1}, "knight": {"name": "Knight Run", "loc": "Main Hall", "v8": 1}, "dice": {"name": "Three Dice Call", "loc": "Main Hall", "v8": 1}, "lowcol": {"name": "Low Colour Counts", "loc": "Main Hall", "v8": 1}, "outbreak": {"name": "The Outbreak", "loc": "Main Hall", "v8": 1}, "patrol": {"name": "Masked Patrol", "loc": "Main Hall", "v8": 1}, "paths": {"name": "Blind Paths", "loc": "Main Hall", "v8": 1}, "monster": {"name": "Monster Night", "loc": "Main Hall", "v8": 1}, "arrow": {"name": "Arrow Island", "loc": "Main Hall", "v8": 1}, "garden": {"name": "The Garden Grid", "loc": "Main Hall", "v8": 1}, "turf": {"name": "Turf Tiles", "loc": "Main Hall", "v8": 1}, "hrace": {"name": "House Rules Race", "loc": "Main Hall", "v8": 1}, "line4": {"name": "Line of Four", "loc": "Main Hall", "v8": 1}, "hexagon": {"name": "Hexagon", "loc": "Main Hall", "v8": 1}, "bigsmall": {"name": "Big or Small", "loc": "Main Hall", "v8": 1}, "qtruth": {"name": "Question and Truth", "loc": "Main Hall", "v8": 1}, "gem": {"name": "Gem Black Market", "loc": "Main Hall", "v8": 1}, "either": {"name": "Either Or", "loc": "Main Hall", "v8": 1}, "market": {"name": "Mystery Stock Market", "loc": "Main Hall", "v8": 1}, "bid": {"name": "Bid Bingo", "loc": "Main Hall", "v8": 1}, "hword": {"name": "Hidden Word", "loc": "Main Hall", "v8": 1}, "hitstay": {"name": "Hit or Stay", "loc": "Main Hall", "v8": 1}, "heavy13": {"name": "Heavy 13", "loc": "Main Hall", "v8": 1}, "roulette": {"name": "Russian Roulette", "loc": "Main Hall", "v8": 1}, "piggy": {"name": "Piggy Bank", "loc": "Main Hall", "v8": 1}, "wallgo": {"name": "Wall Go II", "loc": "Main Hall", "v8": 1}, "tower": {"name": "Tower of Equations", "loc": "Main Hall", "v8": 1},  "gradation": {"name": "Gradation", "loc": "Main Hall", "v8": 1},  "scode": {"name": "Secret Code", "loc": "Main Hall", "v8": 1}, "pgomoku": {"name": "Point Gomoku", "loc": "Main Hall", "v8": 1},
	"lie": {"name": "The Perfect Lie", "loc": "Main Hall"}, "exchange": {"name": "The Exchange", "loc": "Main Hall"}, "courier": {"name": "The Courier", "loc": "Main Hall"},
	"gavel": {"name": "The Gavel", "loc": "Main Hall"}, "inside": {"name": "The Inside Job", "loc": "Main Hall"}, "tally": {"name": "The Tally", "loc": "Main Hall"},
	"ledger": {"name": "The Ledger", "loc": "Main Hall"}, "recall": {"name": "The Recall", "loc": "Main Hall"}, "pairs": {"name": "The Pairs", "loc": "Main Hall"}}
const SCHED := ["lie", "gavel", "inside", "exchange", "courier", "tally", "lie"]
const SAVE_PATH := "user://devils_game_save_v2.dat"
const TITLE := "The Devil's Game"

var S: Dictionary = {}
var FAST := false
var AUTO := false          # autoplay test mode: no pacing
var auto_door := "red"
var SEASON := 0             # run season: 0 Mixed, 1 to 3 keeps every game to that season (set on the New Season screen)
var DIFF := 2               # 0 Normal, 1 Hard, 2 Genius: chosen on the main menu, kept in the save
var TUT := false            # tutorial day: coach cards through day 1
var NAIVE := false         # autoplay plays a plain, naive strategy for Mark (used to measure bot strength)

# timer
var TL := 0.0
var TD: Callable
var timer_key := ""
var paused := false        # an overlay is open
# host speech
var host_q: Array = []
var voice_dur: Callable      # set by the voice node: seconds of recorded audio for a line, or -1
var host_cur := ""
var host_t := 0.0
# turn reveals, shown one at a time
var reveals: Array = []
var reveal_cur = null
var reveal_t := 0.0
const REVEAL_SEC := 1.35
var cage_t := 0.0

# ---------------- basics ----------------
func match_of(d: int) -> String:
	var sc: Array = S.get("sched", SCHED) if not S.is_empty() else SCHED
	return sc[(d - 1) % sc.size()]

## The season's running order: day 1 is always The Perfect Lie; The Tally, The Ledger, The Recall and The Pairs are
## always in; two of the four older matches fill the rest. Seeded by the season.
var FORCE_SCHED: Array = []
func make_sched(base: int) -> Array:
	if not FORCE_SCHED.is_empty(): return FORCE_SCHED.duplicate()
	var R := XRng.new(base * 7 + 401)
	# v8: the recreated table games first; older matches fill the days still free until they are replaced
	# mixed run: every day is a main match slot, filled from built main games; Season 3 games only when unlocked
	var nv: Array = XRng.shuffle(Seasons.pool("main", TG.ENG.keys(), Seasons.unlocked(), 7, int(S.get("season", 0))), R)
	var fill: Array = XRng.shuffle(["lie", "tally", "ledger", "recall", "pairs", "gavel", "inside", "exchange", "courier"], R)
	var out: Array = nv.slice(0, 7)
	var k := 0
	while out.size() < 7: out.append(fill[k]); k += 1
	return out

func fresh(base: int = 20261109) -> void:
	var players: Array = []
	for i in NAMES.size():
		players.append({"name": NAMES[i][0], "p": NAMES[i][1], "human": NAMES[i][1] == "", "pieces": 4, "trust": {}, "col": COL[i], "i": i,
			"out": 0, "lastPay": 0, "spent": 0, "before": 4, "exiled": 0, "gone": 0, "returned": 0, "elimBy": ""})
	S = {"v": 2, "base": base, "day": 1, "stage": "lobby", "players": players, "pacts": [], "feed": [], "hist": {"betray": [], "elim": [], "last": {}},
		"seed": base, "m": null, "hd": null, "cg": null, "end": null, "used": {}, "exl": {}, "chq": [], "vault": null, "curse": null,
		"exileClosed": false, "ret": null, "ch": null, "xg": null, "finDone": false, "fin": null, "champ": "", "chat": {}, "diff": DIFF, "season": SEASON, "tut": TUT, "tut_seen": {}}
	players[0].pieces = [6, 5, 4][clampi(DIFF, 0, 2)]
	players[0].before = players[0].pieces
	S["sched"] = make_sched(base)
	Mind.make_twist(self)

## Lower difficulties make the bots slip now and then: a fixed, seeded share of their decisions falls back to the plain line.
func slip(i: int, salt: int) -> bool:
	var rate: float = [0.35, 0.15, 0.0][clampi(int(S.get("diff", 2)), 0, 2)]
	if rate <= 0.0: return false
	return XRng.new(int(S.base) * 13 + int(S.day) * 101 + salt * 7919 + i * 37).f() < rate

func rnd() -> XRng:
	S.seed += 1
	return XRng.new(S.seed)

func me() -> Dictionary: return S.players[0]
func by_name(n) -> Dictionary:
	for p in S.players:
		if p.name == n: return p
	return {}
func alive() -> Array: return S.players.filter(func(p): return not p.out)
func trust_of(p: Dictionary, n: String) -> int: return int(p.trust.get(n, 0))
func adj(p, q, d: int) -> void:
	if p == null or q == null or p.is_empty() or q.is_empty() or p.human: return
	p.trust[q.name] = clampi(trust_of(p, q.name) + d, -5, 5)
func pacted(a: String, b: String) -> bool:
	for x in S.pacts:
		if (x.a == a and x.b == b) or (x.a == b and x.b == a): return true
	return false
var AUDIT_ARC := ""
var audit_pay := {}   # bias audit: every seat plays the same temperament
func lies_of(n: String) -> int: return int(S.get("lies", {}).get(n, 0))
func betrayals_by(n: String) -> int: return _betrayals(n, "")
func arc(p) -> String:
	if AUDIT_ARC != "": return AUDIT_ARC
	if p == null or p.is_empty() or p.p == "": return "honest"
	return Lines.ARC.get(p.p, "honest")
func label(p: Dictionary) -> String: return "You" if p.human else Lines.AL[arc(p)]
func disp(p: Dictionary) -> String: return "Mark (you)" if p.human else p.name
func line(p: Dictionary, kind: String, t: String = "") -> String:
	var bank: Array = Lines.L.get(kind, {}).get(arc(p), [""])
	var k: String = p.name + kind
	var u := int(S.used.get(k, 0))
	S.used[k] = u + 1
	# the first line in the bank this bot has not said yet this season
	var used: Dictionary = S.get("said", {}).get(p.name, {})
	var off := _h(p.name) % maxi(1, bank.size())
	for j in bank.size():
		var c := String(bank[(u + off + j) % bank.size()]).replace("{t}", t)
		if not used.has(c): return c
	return String(bank[(u + off) % bank.size()]).replace("{t}", t)
signal spoke(who: String, text: String)
var harvest := {}        # voice pre-generation: every line any character says, collected by the harvest test
var harvesting := false
## Every bot has its own way of talking: a few openers in their voice (shared clips, played before the line) and their
## own silent reactions. No bot says the same line twice in a season; when a line is spent they react without words.
const STYLE := {
	"Theo": ["Let me be precise.", "I have run the numbers.", "Consider this.", "One observation.", "For the record.", "Logically, then."],
	"Amara": ["Darling.", "Between us.", "Oh, Mark.", "You will like this.", "Lean in.", "Just a thought."],
	"Kang": ["Listen.", "Here it is.", "No games.", "Straight up.", "Pay attention.", "Fine."],
	"Ines": ["Um.", "If that is all right.", "Sorry, just one thing.", "I hope this is okay.", "Well.", "Gently, then."],
	"Jun": ["Ha.", "Okay, okay.", "Wild day.", "Whatever.", "Plot twist.", "Get this."],
	"Callum": ["Right.", "Steady on.", "Fair enough.", "Mind you.", "Cards on the table.", "Look."],
	"Priya": ["Quick note.", "Data point.", "To be clear.", "Noted.", "Simple version.", "Here is my read."]}
const BEATS := {
	"Theo": ["adjusts his glasses and says nothing", "makes a small note in the margin", "studies you for a moment", "nods slowly, as if confirming a sum"],
	"Amara": ["smiles and lets the silence do the work", "touches your arm and says nothing", "tilts her head, amused", "lets out a soft laugh"],
	"Kang": ["grunts", "crosses his arms", "stares back without a word", "shrugs, done talking"],
	"Ines": ["gives a small, nervous nod", "looks at the floor", "smiles, a little unsure", "fidgets with her sleeve"],
	"Jun": ["laughs to himself", "drums his fingers on the table", "rolls his eyes, grinning", "shrugs extravagantly"],
	"Callum": ["raises an eyebrow", "gives a dry little nod", "sips his tea, unbothered", "looks away, thinking"],
	"Priya": ["taps the table twice", "checks something in her notebook", "nods once, crisply", "gives you an even look"]}
func _h(t: String) -> int: return absi(t.hash())
const PRON := {"Theo": "him", "Amara": "her", "Kang": "him", "Ines": "her", "Jun": "him", "Callum": "him", "Priya": "her"}
var n_posts := 0
var n_beats := 0
var rep_k := {}
func post(n: String, t: String) -> String:
	var pb := by_name(n)
	n_posts += 1
	if t != "" and not pb.is_empty() and not pb.human:
		if not S.has("said"): S["said"] = {}
		if not S.said.has(n): S.said[n] = {}
		var used: Dictionary = S.said[n]
		if used.has(t):
			rep_k[t] = int(rep_k.get(t, 0)) + 1
			# spent line: a silent beat instead, coloured by how the game is going for them
			var bt: Array = BEATS.get(n, ["nods"])
			var b: String = bt[(int(used.size()) + S.day) % bt.size()]
			var pc := int(pb.pieces)
			if pc <= 1 and (int(used.size()) % 2) == 0: b = "glances at the %d Piece%s in front of %s" % [pc, "" if pc == 1 else "s", PRON.get(n, "them")]
			t = "(%s %s.)" % [n, b]
			n_beats += 1
		else:
			used[t] = true
			var stl: Array = STYLE.get(n, [])
			if harvesting: harvest[n + "\t" + t] = 1
			if stl.size() and t.length() > 14 and _h(n + t) % 3 == 0:
				var op: String = stl[_h(t) % stl.size()]
				if harvesting: harvest[n + "\t" + op] = 1
				t = op + " " + t
	elif harvesting: harvest[n + "\t" + t] = 1
	if not FAST and not AUTO: spoke.emit(n, t)
	S.feed.push_front({"n": n, "t": t})
	if S.feed.size() > 30: S.feed.resize(30)
	return t
## a line said out loud in a group in the house: no repeat filter, always voiced, kept in the feed
func say_free(n: String, t: String) -> void:
	if harvesting: harvest[n + "\t" + t] = 1
	if not FAST and not AUTO: spoke.emit(n, t)
	S.feed.push_front({"n": n, "t": t})
	if S.feed.size() > 30: S.feed.resize(30)

func say(p: Dictionary, kind: String, t: String = "") -> void:
	if not p.is_empty() and not p.human: post(p.name, line(p, kind, t))
func snd(k: String) -> void:
	if not FAST and not AUTO: sfx.emit(k)

func _fill(t: String, o: Dictionary) -> String:
	for k in o.keys(): t = t.replace("{" + k + "}", str(o[k]))
	return t

func remark(p: Dictionary, k: int) -> String:
	_pk_who = p.name
	k += _h(p.name) % 5
	var d: int = S.day
	var H: Dictionary = S.hist
	var RM: Dictionary = Lines.RM
	var bd = null; var br = null
	for b in H.betray:
		if b.b == p.name: bd = b
		if b.a == p.name: br = b
	var last = H.last.get(p.name, null)
	var el = H.elim.back() if H.elim.size() else null
	if p.returned and p.elimBy != "" and d - p.returned <= 1: return _fill(_pk(RM.ret, k), {"x": p.elimBy, "d": d})
	if bd != null and d - bd.d <= 3: return _fill(_pk(RM.betrayed, k), {"x": bd.a, "d": bd.d})
	if br != null and d - br.d <= 2: return _fill(_pk(RM.betrayer, k), {"x": br.b, "d": br.d})
	if trust_of(p, "Mark") <= -2:
		var g = null
		for b in H.betray:
			if b.a == "Mark" and b.b == p.name: g = b; break
		return _fill(_pk(RM.grudge, k), {"d": g.d if g != null else d - 1})
	if pacted(p.name, "Mark"): return _pk(RM.ally, k)
	if last != null and last.rank == 1: return _fill(_pk(RM.won, k), {"m": last.m})
	if last != null and last.rank == last.n: return _fill(_pk(RM.lost, k), {"m": last.m})
	if el != null and el.d == d - 1 and el.name != p.name: return _fill(_pk(RM.elim, k), {"x": el.name})
	return _pk(RM.idle[arc(p)], k + d)

var _pk_who := ""
func _pk(a: Array, k: int) -> String:
	var used: Dictionary = S.get("said", {}).get(_pk_who, {})
	for j in a.size():
		var c: String = a[(k + j) % a.size()]
		if not used.has(c): return c
	return a[k % a.size()] if a.size() else ""

func opening_talk() -> void:
	var bots: Array = alive().filter(func(p): return not p.human)
	for k in mini(3, bots.size()):
		var p: Dictionary = bots[(S.day * 3 + k) % bots.size()]
		post(p.name, remark(p, S.day + k))

# ---------------- host speech: Space skips ----------------
func host(lines) -> void:
	if lines is String: lines = [lines]
	if harvesting:
		for l in lines: harvest["host\t" + str(l)] = 1
	if FAST or AUTO: return
	host_q.append_array(lines)
	if host_cur == "": _next_host()
func _next_host() -> void:
	if host_q.is_empty():
		host_cur = ""; host_line.emit(""); return
	host_cur = host_q.pop_front()
	host_t = maxf(2.5, 1.8 + host_cur.length() * 0.06)
	if voice_dur.is_valid():
		var vd: float = voice_dur.call("host", host_cur)
		if vd > 0.0: host_t = maxf(2.5, vd + 1.0)
	host_line.emit(host_cur)
func skip_host() -> void:
	host_q.clear(); host_cur = ""; host_line.emit("")

# ---------------- reveal queue: one turn at a time ----------------
func reveal(who: String, text: String) -> void:
	if FAST or (AUTO and not SPECT): return
	var e := {"who": who, "text": text}
	# watching: each line carries the table as it was, so the props follow the narration
	if SPECT and S.m != null: e["m"] = S.m.duplicate(true)
	reveals.append(e)
func skip_reveals() -> void:
	reveals.clear(); reveal_cur = null; changed.emit()
func busy() -> bool: return reveal_cur != null or not reveals.is_empty()

# ---------------- timer: at zero the default move is played for you ----------------
func arm() -> void:
	var d := decision()
	if d.is_empty():
		timer_key = ""; TL = 0.0; TD = Callable(); return
	if d.key != timer_key:
		timer_key = d.key; TL = d.sec; TD = d.fn
func fmt_time() -> String:
	if timer_key == "" or TL <= 0: return "--:--"
	var s := int(ceil(TL))
	return "%02d:%02d" % [s / 60, s % 60]

func decision() -> Dictionary:
	var st: String = S.get("stage", "")
	if st == "v8":
		return v8_decision()
	elif st == "final" and S.get("fin") != null and S.fin.phase == "speech":
		return {"key": "fin_speech", "sec": 120.0, "fn": after_final}
	elif (st == "sundown" or st == "final") and S.cg != null:
		var C: Dictionary = S.cg
		if C.zero.size() or C.done: return {}
		var k3 := "cg%s%d%d" % [st, S.day, C.rounds]
		if C.b == "": return {"key": k3 + "pick", "sec": 45.0, "fn": func(): cage_pick(C.cands[0])}
		if C.v8 != "": return {}
		if C.first == "":
			if (by_name(C.a).human and st == "sundown") or (st == "final" and by_name(C.a).human):
				return {"key": k3 + "ord", "sec": 45.0, "fn": func(): cage_order("me")}
			return {}
		var tk := by_name(C.turn)
		if tk.human: return {"key": k3 + "take", "sec": 30.0, "fn": func(): cage_me(takes_ok(C)[0])}
		if by_name(other(C, C.turn)).human: return {"key": k3 + "block", "sec": 30.0, "fn": func(): cage_me(blocks_ok(C, "Mark")[0])}
	return {}

func _process(delta: float) -> void:
	if S.is_empty(): return
	# knight time bank uses wall-clock ticks: push its start forward while an overlay is open
	if paused and S.has("m") and S.m is Dictionary and S.m.get("kind", "") == "knight" and S.m.has("st") and int(S.m.st.get("clock", 0)) > 0:
		S.m.st.clock = int(S.m.st.clock) + int(delta * 1000.0)
	if host_cur != "":
		host_t -= delta
		if host_t <= 0: _next_host()
	elif intro_on and not net_client():
		intro_gap -= delta
		if intro_gap <= 0.0: intro_move(1)
	if demo_on:
		demo_t -= delta
		if demo_t <= 0.0: demo_step()
	if reveal_cur != null:
		reveal_t -= delta
		if reveal_t <= 0:
			reveal_cur = null
			changed.emit()
	if reveal_cur == null and not reveals.is_empty():
		reveal_cur = reveals.pop_front()
		if reveal_cur.has("m"): S.m = reveal_cur.m
		reveal_t = REVEAL_SEC
		snd("stone")
		changed.emit()
	if busy() or paused: return
	if cd_kind != "" and not intro_on: _cd_tick(delta)
	if timer_key != "" and TL > 0:
		TL -= delta
		if TL <= 0:
			var f := TD
			timer_key = ""; TD = Callable()
			if f.is_valid(): f.call()
	# bots duel on their own in the cage
	var st: String = S.stage
	if (st == "sundown" or st == "final") and S.cg != null:
		var C: Dictionary = S.cg
		if not C.done and C.turn != "" and not by_name(C.turn).human and not by_name(other(C, C.turn)).human:
			cage_t += delta
			if cage_t >= (0.02 if AUTO else 0.9):
				cage_t = 0
				cage_round(bot_take_c(C, by_name(C.turn)), bot_block_c(C, by_name(other(C, C.turn))))
				_done()

func _done() -> void:
	arm()
	if not AUTO: save()
	changed.emit()

# ---------------- save ----------------
func save() -> void:
	if S.is_empty(): return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_var(S)
func load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH): return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null: return {}
	var v = f.get_var()
	if v is Dictionary and v.get("v", 0) == 2: return v
	return {}
func slot_path(k: int) -> String: return SAVE_PATH if k <= 0 else "user://devils_game_slot_%d.dat" % k
func save_slot(k: int) -> void:
	if S.is_empty(): return
	var f := FileAccess.open(slot_path(k), FileAccess.WRITE)
	if f: f.store_var(S)
func slot_info(k: int) -> Dictionary:
	var p := slot_path(k)
	if not FileAccess.file_exists(p): return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null: return {}
	var v = f.get_var()
	if v is Dictionary and v.get("v", 0) == 2: return v
	return {}
func load_slot(k: int) -> void:
	var v := slot_info(k)
	if v.is_empty(): return
	S = v
	reveals.clear(); reveal_cur = null; host_q.clear(); host_cur = ""
	_done()
## Quit without leaking: free the render targets first, then leave.
func quit_clean() -> void:
	if not S.is_empty(): save()
	world_ref = null
	for n in get_tree().root.get_children():
		if n != self and not (n.get_script() != null and n.name in ["PL", "CR", "EX", "GV", "IJ", "TA", "Lines"]): n.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	B.release()
	GX.release()
	PH.cache.clear()
	await get_tree().process_frame
	get_tree().quit()
func cont_game() -> void:
	S = load_save()
	if S.get("stage", "") == "lobby" and S.get("gate", "") != "" and not (AUTO or FAST): cd_start("gate", GATE_MIN)
	reveals.clear(); reveal_cur = null
	_done()
func new_game(base: int = -1) -> void:
	if base < 0: base = int(Time.get_unix_time_from_system()) % 1000000007
	fresh(base); reveals.clear(); reveal_cur = null; host_q.clear(); host_cur = ""
	lobby()

# ---------------- lobby ----------------
func lobby() -> void:
	S.stage = "lobby"
	var hl: Array = ["Welcome to day %d." % S.day, "The main match begins in %d minutes. Make your way to the game room." % LOBBY_MIN]
	if S.day == 1 and Mind.twist_intro(self) != "": hl.append(Mind.twist_intro(self))
	host(hl)
	if not (AUTO or FAST): cd_start("lobby", LOBBY_MIN)
	_done()

# ---- host countdowns: one in-game clock runs 20x real time. Lobby: free in the house, then everyone is moved to the game
# room. Prep: after the host's rules, time to talk and make deals before play. Skippable in local play ----
const CD_SCALE := 20.0
const LOBBY_MIN := 10
const PREP_MIN := 30
var cd_kind := ""
var cd_t := 0.0
var cd_left_said := {}
func cd_start(kind: String, minutes: int) -> void:
	cd_kind = kind
	cd_t = minutes * 60.0
	cd_left_said = {}
	cd_sync = 0.0
	if kind != "prep": net_flow("cd_" + kind, int(cd_t))
	changed.emit()
var cd_sync := 0.0
func cd_text() -> String:
	var s := int(ceil(maxf(cd_t, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]
func cd_skip() -> void:
	if cd_kind != "": cd_t = 0.0
func _cd_tick(delta: float) -> void:
	cd_t -= delta * CD_SCALE
	# host re-sends the clock every 5 real seconds so clients do not drift
	cd_sync += delta
	if cd_sync >= 5.0 and cd_t > 0.0:
		cd_sync = 0.0
		net_flow("cd_" + cd_kind, int(cd_t))
	var mins := int(cd_t / 60.0)
	if cd_kind == "lobby" and mins < 5 and cd_t > 0.0 and not cd_left_said.has(5):
		cd_left_said[5] = 1
		host("Five minutes remain. The game room opens soon.")
	if cd_t > 0.0: return
	var k := cd_kind
	cd_kind = ""
	cd_t = 0.0
	if k == "lobby":
		host("Time is up. Everyone, to the game room.")
		cd_enter_room()
	elif k == "gate":
		host("Time is up. Everyone, to the room.")
		gate_go()
	elif k == "prep":
		host("Preparation is over. Take your seats.")
		prep_end()
	changed.emit()
## every player is moved to the game room at once; the human walks up, the bots simply arrive
func cd_enter_room() -> void:
	if S.get("stage", "") != "lobby": return
	if S.get("gate", "") != "": return gate_go()
	var w = world_ref
	if w != null and w.has_method("walk_to_hall"): w.walk_to_hall(func(): start_match())
	else: start_match()
## Host call before prison, exile and final matches: a shorter clock in the house, then an automatic move. Not in tests.
const GATE_MIN := 5
func gate_call(k: String, lines: Array) -> bool:
	if AUTO or FAST or S.get("gate", "") == "go" or me().out: return false
	S["gate"] = k
	S.stage = "lobby"
	host(lines)
	cd_start("gate", GATE_MIN)
	_done()
	return true
func gate_go() -> void:
	var k: String = S.get("gate", "")
	S["gate"] = "go"
	cd_kind = ""
	match k:
		"sundown": sundown_start()
		"exile": exile_start()
		"final": final_start()
		_: lobby()
	S["gate"] = ""
var prep_on := false
func prep_start() -> void:
	prep_on = true
	cd_start("prep", PREP_MIN)
	net_flow("prep", int(cd_t))
	host("You have %d minutes. Use them to talk, to make deals and alliances." % PREP_MIN)
	bots_prep()
func prep_end() -> void:
	if not prep_on: return
	prep_on = false
	net_flow("prep_end")
	cd_kind = ""
	if S.m != null and S.stage == "v8": _v8_run()
	_done()
## the bots use the time too: each seeks out one other player and a small trust shift is recorded from hash
func bots_prep() -> void:
	var mp: Array = S.m.mp
	for k in mp.size():
		var a: Dictionary = S.players[mp[k]]
		if a.human: continue
		# no filler chat: bot lines must be about the current game state
		var _unused: Dictionary = a

func start_match() -> void:
	for p in alive():
		p.before = p.pieces; p.lastPay = 0; p.spent = 0
	S.feed = []
	opening_talk()
	v8_start(match_of(S.day))

func MPL() -> Array:
	var a: Array = []
	for i in S.m.mp: a.append(S.players[i])
	return a
func LP(i: int) -> Dictionary: return S.players[S.m.mp[i]]

func pay_match(P: Dictionary, mname: String) -> void:
	var n: int = P.rows.size()
	var x := 2 if S.day >= 6 else 1
	for k in n:
		var r: Dictionary = P.rows[k]
		var p: Dictionary = S.players[S.m.mp[r.i]]
		var d: int = P.delta[r.i] * x
		p.lastPay = d
		p.pieces = maxi(0, p.pieces + d)
		S.hist.last[p.name] = {"rank": k + 1, "n": n, "m": mname}
		if AUDIT_ARC != "":
			var kk := "%s|%d" % [mname, int(p.i)]
			if not audit_pay.has(kk): audit_pay[kk] = [0, 0.0]
			audit_pay[kk][0] += 1; audit_pay[kk][1] += float(k) / float(n - 1)
		if k == 0 and d >= 2: _pact_split(p)
		if k == 0:
			if not S.hist.has("wins"): S.hist["wins"] = {}
			S.hist.wins[p.name] = int(S.hist.wins.get(p.name, 0)) + 1

func _pact_split(p: Dictionary) -> void:
	for x in S.pacts:
		if x.kind != "deal" or (x.a != p.name and x.b != p.name): continue
		var o := by_name(x.b if x.a == p.name else x.a)
		if o.is_empty() or o.out: continue
		p.pieces = int(p.pieces) - 1; p.lastPay = int(p.lastPay) - 1
		o.pieces = int(o.pieces) + 1
		if not FAST: post("House", "Pact split: %s passes 1 Piece of first place to %s." % [p.name, o.name])
		return

# ================= THE NIGHT =================
## After sundown the house goes dark. Mark can visit one bedroom for a private word (secrets, plots, promises),
## put his ear to a wall and hear two players whisper (and maybe get caught), record a confessional, then sleep.
const CONF_MARK := ["I came here to win, not to make friends.", "Tonight was closer than it looked.", "Nobody at that table knows what I am planning.", "I trust exactly one person in this house, and it changes every day.",
	"If I end up in the cage, I know who I am taking with me.", "I told a lie today. It worked.", "I am tired. But they are more tired.", "Tomorrow I stop being polite."]
const CONF_BOT := {"honest": ["I keep my word. It is the only thing in here that is mine.", "{x} has been straight with me. For now.", "I am worried about {y}. They smile too much."],
	"schemer": ["Everyone thinks {x} is my friend. Good.", "I could take {y} out tomorrow, and they would thank me for it.", "The trick is to never be the most interesting person in the room."],
	"aggressive": ["{y} is next. They just do not know it yet.", "I do not need friends. I need {y} in the cage.", "Soft players go home. Simple."],
	"cautious": ["I nearly cried in the cage tonight. Nobody saw.", "{x} is the only one I feel safe with.", "I do not trust {y}. I do not trust anyone, really."]}

func night_start() -> void:
	S.stage = "night"
	Mind.night_notes(self)
	S.nt = {"d": S.day, "met": "", "spied": 0, "heard": "", "caught": false, "invite": _night_invite(), "conf": false}
	var ds := day_summary()
	S.nt["mw"] = ds.who if ds.who != "Mark" else ""
	host(["Night falls on day %d." % S.day, "The moment of the day. " + String(ds.line), "Doors close upstairs. Some of them open again."])
	if S.nt.invite != "":
		var ia := arc(by_name(S.nt.invite))
		var IV := {"honest": ["Mark. Come by my room tonight. We should talk.", "Knock on my door later, Mark. Just the two of us.", "My room, after lights out. I have something to tell you."],
			"schemer": ["Mark. My room, when the others are asleep.", "Come and see me tonight, Mark. Come alone.", "Later. My door will be open. Do not be seen."],
			"aggressive": ["My room. Tonight. Do not keep me waiting.", "Tonight, Mark. My room. We settle some things.", "Come by later. I have names for you."],
			"cautious": ["Could you come to my room tonight, Mark? Please.", "Mark, would you knock later? I need someone to talk to.", "Tonight, if you can. I do not want to be alone with this."]}
		var ivs: Array = IV[ia]
		post(S.nt.invite, ivs[(S.day + _h(S.nt.invite)) % ivs.size()])
	bot_confess()
	_done()

func _night_invite() -> String:
	var best := ""
	var bv := 0
	for p in alive():
		if p.human: continue
		var t: int = trust_of(p, "Mark") + (2 if pacted(p.name, "Mark") else 0)
		if t > bv or (t == bv and best != "" and p.name < best): bv = t; best = p.name
	return best

## who stands close enough to Mark to hear him (the person he is talking to is left out)
var world_ref = null
func near_names(name: String, r: float) -> Array:
	if world_ref != null and world_ref.has_method("names_near"): return world_ref.names_near(r, name)
	var out: Array = []
	if S.get("stage", "") != "house": return out
	for o in alive():
		if not o.human and o.name != name and (S.day + int(o.i) * 3 + _h(name)) % 5 == 0: out.append(o.name)
	return out

func least_trusted(p: Dictionary) -> String:
	var w := ""
	var wv := 99
	for o in alive():
		if o.name == p.name: continue
		var t: int = trust_of(p, o.name) + (3 if pacted(p.name, o.name) else 0)
		if t < wv or (t == wv and o.name < w): wv = t; w = o.name
	return w

func most_trusted(p: Dictionary) -> String:
	var w := ""
	var wv := -99
	for o in alive():
		if o.name == p.name or o.human: continue
		var t: int = trust_of(p, o.name) + (3 if pacted(p.name, o.name) else 0)
		if t > wv or (t == wv and o.name < w): wv = t; w = o.name
	return w

func night_pair() -> Array:
	var bots: Array = alive().filter(func(p): return not p.human)
	if bots.size() < 2: return []
	var best: Array = []
	var bv := -99
	for i in bots.size():
		for j in range(i + 1, bots.size()):
			var a: Dictionary = bots[i]
			var b: Dictionary = bots[j]
			var v: int = trust_of(a, b.name) + trust_of(b, a.name) + (4 if pacted(a.name, b.name) else 0) + ((int(S.day) * 7 + i * 3 + j) % 3)
			if v > bv: bv = v; best = [a, b]
	return best

## listen at the wall: two players whisper their real plan; sharp ears may catch you
func night_listen() -> String:
	if S.nt == null or int(S.nt.spied): return ""
	S.nt.spied = 1
	var pr := night_pair()
	if pr.is_empty(): return ""
	var a: Dictionary = pr[0]
	var b: Dictionary = pr[1]
	var ta := least_trusted(a)
	var tb := least_trusted(b)
	var A1 := ["If I end up picking tomorrow, it is %s.", "If I land in the cage, I am taking %s with me.", "%s is the one I want gone.", "Tomorrow I go after %s. Quietly."]
	var B1 := ["Same. %s has it coming.", "Agreed. %s, then.", "Good. I never trusted %s anyway.", "Fine by me. %s it is."]
	var B2 := ["No. %s first. Then %s.", "I would rather see %s go before %s.", "Not yet. %s is the bigger problem, then %s."]
	var w: int = (S.day + _h(a.name)) % 4
	var l1: String = A1[w] % ta
	var l2: String = (B1[(w + 1) % 4] % ta) if ta == tb else (B2[w % 3] % [tb, ta])
	post(a.name, l1)
	post(b.name, l2)
	var heard := "%s and %s, through the wall: %s %s" % [a.name, b.name, l1, l2]
	S.nt.heard = heard
	if not S.has("intel"): S["intel"] = []
	S.intel.append({"d": S.day, "t": heard})
	var sharp := 0
	for q in pr: sharp += int(arc(q) == "cautious" or arc(q) == "aggressive")
	var caught: bool = sharp > 0 and (S.day * 7 + int(S.base)) % 3 == 0
	S.nt.caught = caught
	if caught:
		for q in pr:
			adj(q, me(), -2)
			Talk.mem(self, q.name)["spied"] = S.day
		post(a.name, "Who is there. Mark? Were you listening at the wall?")
	_done()
	return heard

func night_sleep() -> void:
	if S.stage != "night": return
	S.nt = null
	day_next()

## every bot records one confessional a night, from what it actually thinks
func bot_confess() -> void:
	if not S.has("conf"): S["conf"] = []
	for p in alive():
		if p.human: continue
		var bank: Array = CONF_BOT[arc(p)]
		var t: String = bank[(S.day + p.i) % bank.size()]
		t = t.replace("{x}", most_trusted(p)).replace("{y}", least_trusted(p))
		if t.contains("{") or t.contains("Mark Mark"): continue
		S.conf.append({"who": p.name, "d": S.day, "t": t})
		if harvesting: harvest[p.name + "\t" + t] = 1

func mark_confess(t: String) -> void:
	if not S.has("conf"): S["conf"] = []
	S.conf.append({"who": "Mark", "d": S.day, "t": t, "typed": not CONF_MARK.has(t)})
	if S.nt != null: S.nt.conf = true

# ================= THE HOUSE =================
const CAGE_RULES := ["At sundown anyone on 0 Pieces is eliminated.",
	"Otherwise the lowest player enters the cage, unless a pact partner spends the pact to shield them. The one who enters picks an opponent from the next two lowest, never a pact partner.",
	"The Last Stone: players alternate as taker. The taker seals a take, the other player secretly seals a block. If they match, nothing is taken. You cannot block the same number twice in a row.",
	"Each day has a twist: days 1-2 take up to 3, days 3-4 up to 4, days 5-7 whoever takes the last stone loses.",
	"Every eliminated player chooses a door in the Choice Room."]

func cage_line() -> int:
	var n := alive().size()
	return 0 if n <= 2 else mini(3, n - 1)
func trust_sum(p: Dictionary) -> int:
	var s := 0
	for o in alive(): s += trust_of(o, p.name)
	return s
func ranked() -> Array:
	var a := alive()
	var ts := {}
	for p in a: ts[p.name] = trust_sum(p)
	a.sort_custom(func(x, y):
		if x.pieces != y.pieces: return x.pieces > y.pieces
		if ts[x.name] != ts[y.name]: return ts[x.name] > ts[y.name]
		return seat_order(x) < seat_order(y))
	return a
## seat-neutral tie-break: a per-season rotation, so no seat (Mark's included) wins ties by its number
func seat_order(p: Dictionary) -> int: return (int(p.i) + int(S.base)) % S.players.size()
func danger_names() -> Array:
	var al := ranked()
	var out: Array = []
	for p in al.slice(al.size() - cage_line()): out.append(p.name)
	return out

func house() -> void:
	S.stage = "house"
	var al := ranked()
	var danger := danger_names()
	var my_r := al.find(me())
	if S.hd == null or S.hd.day != S.day:
		var c: Array = al.filter(func(p): return not p.human and not pacted(p.name, "Mark"))
		var bonus := {"schemer": 1.0, "honest": 0.5, "cautious": 0.7, "aggressive": 0.0}
		var sc := func(p): return trust_of(p, "Mark") + bonus[arc(p)] - absi(al.find(p) - my_r) * 0.3 + (1.0 if danger.has(p.name) else 0.0)
		c.sort_custom(func(x, y):
			if sc.call(x) != sc.call(y): return sc.call(x) > sc.call(y)
			return x.i < y.i)
		var from := ""
		if c.size() and trust_of(c[0], "Mark") > -3: from = c[0].name
		S.hd = {"day": S.day, "from": from, "state": "open", "msg": "", "asked": ""}
	# overnight and this morning the bots compare notes; a catch means a face-to-face confrontation
	for g in Mind.groups(self):
		if g.topic == "notes": Mind.group_effect(self, g)
	var cf := Mind.confront(self)
	host("Welcome to the House. Free time until sundown.")
	if not cf.is_empty():
		S["conf_now"] = {"d": S.day, "by": cf.by, "line": cf.line}
		if S.hd.from == cf.by: S.hd.from = ""
		post(cf.by, cf.line)
		post("House", "%s compared notes with someone you lied to, and confronts you. Trust in you drops." % cf.by)
	if AUTO_LIAR: auto_tell_stories()
	_done()

## Test player only: Mark tells two bots different stories each day, and fakes a pact now and then
var AUTO_LIAR := false
func auto_tell_stories() -> void:
	var bots: Array = alive().filter(func(p): return not p.human)
	if bots.size() < 3: return
	var k: int = S.day
	var a: Dictionary = bots[k % bots.size()]
	var b: Dictionary = bots[(k + 1) % bots.size()]
	var c: Dictionary = bots[(k + 2) % bots.size()]
	var t1: String = c.name
	var t2: String = a.name
	# each plot is whispered in the study, one to one
	var pv = S.get("priv")
	S["priv"] = a.name
	Talk.ask(self, a.name, "plot", t1)
	S["priv"] = b.name
	Talk.ask(self, b.name, "plot", t2)
	S["priv"] = pv
	if k % 2 == 0: Talk.ask(self, c.name, "bluff", "pact:" + b.name)

func house_deal(k: String) -> void:
	var HD: Dictionary = S.hd
	var pr := by_name(HD.from)
	var m := me()
	if HD.state != "open" or pr.is_empty(): return
	if k == "accept":
		pact_add("Mark", pr.name, "deal"); adj(pr, m, 1)
		HD.msg = "Pact made. It holds at sundown and in the next match."; say(pr, "yes", "Mark")
	elif k == "decline":
		adj(pr, m, -1); HD.msg = "You declined."; say(pr, "no", "Mark")
	else:
		var ok: bool = pr.pieces >= 1 and (trust_of(pr, "Mark") >= 1 or arc(pr) == "schemer" or ranked().find(pr) >= alive().size() - cage_line())
		if ok:
			pr.pieces -= 1; m.pieces += 1
			pact_add("Mark", pr.name, "deal")
			HD.msg = "%s paid 1 Piece. Pact made." % pr.name; say(pr, "cyes", "Mark")
		else:
			HD.msg = "%s refused your terms. No pact." % pr.name; say(pr, "cno", "Mark")
	HD.state = "done"
	_done()

## PIECES PANEL (Mark, Dec 9): the human gives, asks for or pays Pieces to another player.
## kind: "give" (a gift, builds trust), "ask" (a bot grants it only when it trusts you or is pacted), "buy" (pay n for a pact).
## Returns the reply line. Bots decide from trust and need only, never at random.
signal piece_flow(from_name: String, to_name: String, n: int)
func piece_trade(to: String, kind: String, n: int) -> String:
	if net_client(): return "Online, the host runs Piece trades."
	var pr := by_name(to)
	var m := me()
	if pr.is_empty() or pr.out or pr.human or n < 1: return "No one to trade with."
	var res := ""
	if kind == "give":
		if int(m.pieces) < n: return "You only have %d Pieces." % int(m.pieces)
		m.pieces = int(m.pieces) - n; pr.pieces = int(pr.pieces) + n
		adj(pr, m, mini(n, 2)); say(pr, "yes", "Mark")
		res = "You gave %s %d Piece%s." % [to, n, "" if n == 1 else "s"]
		_pc_emit("Mark", to, n)
	elif kind == "ask":
		var ok: bool = int(pr.pieces) > n and (trust_of(pr, "Mark") >= n + 1 or (pacted("Mark", to) and trust_of(pr, "Mark") >= 0 and n <= 1))
		if ok:
			pr.pieces = int(pr.pieces) - n; m.pieces = int(m.pieces) + n
			say(pr, "cyes", "Mark")
			res = "%s handed you %d Piece%s." % [to, n, "" if n == 1 else "s"]
			_pc_emit(to, "Mark", n)
		else:
			adj(pr, m, -1); say(pr, "cno", "Mark")
			res = "%s refused." % to
	elif kind == "buy":
		if int(m.pieces) < n: return "You only have %d Pieces." % int(m.pieces)
		if pacted("Mark", to): return "You already have a pact with %s." % to
		var ok2: bool = trust_of(pr, "Mark") + n >= 1 and (n >= 2 or trust_of(pr, "Mark") >= 0)
		if ok2:
			m.pieces = int(m.pieces) - n; pr.pieces = int(pr.pieces) + n
			pact_add("Mark", to, "deal"); adj(pr, m, 1); say(pr, "yes", "Mark")
			res = "%s took %d Piece%s and agreed to a pact." % [to, n, "" if n == 1 else "s"]
			_pc_emit("Mark", to, n)
		else:
			say(pr, "no", "Mark")
			res = "%s will not be bought for that." % to
	if not FAST: post("House", res)
	changed.emit()
	return res

## Bot-initiated offers (deterministic, from trust and need). Returns [{from, kind, n, text}], at most 3.
## kinds: "gift" (bot gives you n), "loan" (bot asks you for n and promises trust), "pact" (bot sells a pact for n).
func piece_offers() -> Array:
	var out: Array = []
	if net_client(): return out
	var m := me()
	for p in alive():
		if p.human or out.size() >= 3: continue
		var t := trust_of(p, "Mark")
		if t >= 2 and int(p.pieces) >= 6 and int(m.pieces) <= 2:
			out.append({"from": p.name, "kind": "gift", "n": 1, "text": "%s offers you 1 Piece to stay in the game." % p.name})
		elif t >= 1 and int(p.pieces) <= 1 and int(m.pieces) >= 3:
			out.append({"from": p.name, "kind": "loan", "n": 1, "text": "%s asks you for 1 Piece and will remember it." % p.name})
		elif t >= 0 and not pacted("Mark", p.name) and int(m.pieces) >= 2 and int(p.pieces) >= 2 and (hash([p.name, S.day]) % 3) == 0:
			out.append({"from": p.name, "kind": "pact", "n": 1, "text": "%s offers a pact if you pay 1 Piece." % p.name})
	return out

func piece_answer(o: Dictionary, accept: bool) -> String:
	if net_client(): return "Online, the host runs Piece trades."
	var pr := by_name(o.from)
	var m := me()
	if pr.is_empty(): return ""
	if not accept:
		adj(pr, m, -1 if o.kind != "gift" else 0)
		return "You declined %s." % pr.name
	var n := int(o.n)
	if o.kind == "gift":
		if int(pr.pieces) < n: return "%s no longer has it." % pr.name
		pr.pieces = int(pr.pieces) - n; m.pieces = int(m.pieces) + n; adj(pr, m, 1)
		_pc_emit(pr.name, "Mark", n)
		changed.emit(); return "%s gave you %d Piece." % [pr.name, n]
	if int(m.pieces) < n: return "You only have %d Pieces." % int(m.pieces)
	m.pieces = int(m.pieces) - n; pr.pieces = int(pr.pieces) + n; adj(pr, m, 2)
	if o.kind == "pact": pact_add("Mark", pr.name, "deal")
	_pc_emit("Mark", pr.name, n)
	changed.emit()
	return "%s took %d Piece%s." % [pr.name, n, "" if n == 1 else "s"]

## MATCH WAGER (Mark, Dec 10): during a match the human can bet n Pieces with one bot that he finishes ahead of them.
## Nothing is held aside; the loser pays min(n, what they hold) when the table result is booked. A tie or a sit out voids it.
func wager_offer(to: String, n: int) -> String:
	if net_client(): return "Online, the host runs Piece trades."
	if S.m == null or int(S.m.paid) != 0 or S.m.get("cage", 0) or S.m.get("exile", 0): return "There is no table result to bet on right now."
	var pr := by_name(to); var m := me()
	if pr.is_empty() or pr.out or pr.human or n < 1: return "No one to bet with."
	if not (S.m.mp as Array).has(int(pr.i)) or not (S.m.mp as Array).has(int(m.i)): return "%s is not at your table." % to
	if int(m.pieces) < n: return "You only have %d Pieces." % int(m.pieces)
	if not S.m.has("wagers"): S.m["wagers"] = []
	for w in S.m.wagers:
		if w.to == to: return "You already have a bet with %s." % to
	var ok: bool = int(pr.pieces) >= n and (n == 1 or int(pr.pieces) > int(m.pieces)) and trust_of(pr, "Mark") < 3
	if not ok:
		say(pr, "no", "Mark"); return "%s will not take that bet." % to
	S.m.wagers.append({"to": to, "n": n})
	say(pr, "yes", "Mark")
	var res := "%s bets %d Piece%s that you finish behind them in %s." % [to, n, "" if n == 1 else "s", TG.E(S.m.kind).TITLE]
	if not FAST: post("House", res)
	changed.emit()
	return res

func wager_settle(P: Dictionary) -> void:
	if S.m == null or not S.m.has("wagers"): return
	var mn: String = me().name
	for w in S.m.wagers:
		var a := -1; var b := -1
		for k in P.rows.size():
			if P.rows[k].name == mn: a = k
			if P.rows[k].name == w.to: b = k
		if a < 0 or b < 0 or a == b: continue
		var win: String = mn if a < b else w.to
		var lose: String = w.to if a < b else mn
		var pl := by_name(lose); var pw := by_name(win)
		var n: int = mini(int(w.n), int(pl.pieces))
		if n < 1: continue
		pl.pieces = int(pl.pieces) - n; pw.pieces = int(pw.pieces) + n
		_pc_emit(lose, win, n)
		if not FAST: post("House", "%s wins a bet of %d from %s." % [win, n, lose])
	S.m.wagers = []

## A house pact has a price. Each side puts 1 Piece in as a bond (if they can spare it). While it holds, a first
## place in a match passes 1 Piece of the prize to the partner. Break it and the bond goes to the one you broke it on.
## When the pact runs out (two days), both bonds come back.

## host: every Piece transfer is also sent to the clients (from index, to index, amount) so all screens book the same chips
func _pc_emit(f: String, t: String, n: int) -> void:
	piece_flow.emit(f, t, n)
	var pf := by_name(f); var pt := by_name(t)
	if not pf.is_empty() and not pt.is_empty() and n >= 1 and n < 16:
		net_flow("pc", (int(pf.i) * 16 + int(pt.i)) * 16 + n)
## client: book a transfer the host made
func _net_pc_in(a: int) -> void:
	var n: int = a % 16; var ti: int = (a / 16) % 16; var fi: int = a / 256
	if fi >= S.players.size() or ti >= S.players.size(): return
	var pf: Dictionary = S.players[fi]; var pt: Dictionary = S.players[ti]
	pf.pieces = maxi(0, int(pf.pieces) - n); pt.pieces = int(pt.pieces) + n
	piece_flow.emit(pf.name, pt.name, n)
	changed.emit()

func pact_add(a: String, b: String, kind: String) -> Dictionary:
	var x := {"a": a, "b": b, "kind": kind, "d": S.day, "bond": {}}
	if kind == "deal":
		for n in [a, b]:
			var p := by_name(n)
			if int(p.pieces) >= 2:
				p.pieces = int(p.pieces) - 1
				x.bond[n] = 1
	S.pacts.append(x)
	return x

func _pact_of(a: String, b: String) -> Dictionary:
	for x in S.pacts:
		if (x.a == a and x.b == b) or (x.a == b and x.b == a): return x
	return {}

func pact_break(by: String, victim: String, msg: String) -> void:
	var x := _pact_of(by, victim)
	if x.is_empty(): return
	S.pacts.erase(x)
	var v := by_name(victim)
	var bonds := 0
	for n in x.get("bond", {}): bonds += int(x.bond[n])
	if not v.is_empty() and not v.out: v.pieces = int(v.pieces) + bonds
	S.hist.betray.append({"a": by, "b": victim, "d": S.day, "kind": "pact"})
	adj(v, by_name(by), -3)
	if msg != "" and not FAST: post("House", msg + (" The bond of %d goes to %s." % [bonds, victim] if bonds > 0 else ""))

func pact_expire() -> void:
	for x in S.pacts.duplicate():
		if x.kind == "deal" and S.day - int(x.d) > 2:
			for n in x.get("bond", {}):
				var p := by_name(n)
				if not p.is_empty() and not p.out: p.pieces = int(p.pieces) + int(x.bond[n])
			S.pacts.erase(x)

func has_deal(n: String) -> bool:
	for x in S.pacts:
		if x.kind == "deal" and (x.a == n or x.b == n): return true
	return false

## Mark walks up to a bot in the house and proposes a pact himself. One ask per night.
func propose_pact(name: String) -> String:
	var p := by_name(name)
	if S.stage != "house" or p.is_empty() or p.out: return "Not now."
	if pacted(name, "Mark"): return "We already have a pact, Mark."
	if S.hd != null and S.hd.asked != "": return "You already asked someone tonight."
	S.hd.asked = name
	var danger := danger_names()
	var ok := trust_of(p, "Mark") >= 1 or (trust_of(p, "Mark") >= 0 and (danger.has(name) or arc(p) == "cautious" or arc(p) == "schemer"))
	if has_deal(name): ok = false
	if ok:
		pact_add("Mark", name, "deal"); adj(p, me(), 1)
		var t := line(p, "yes", "Mark"); post(name, t); _done(); return t
	adj(p, me(), 0)
	var t2 := line(p, "no", "Mark"); post(name, t2); _done(); return t2

func bot_house() -> void:
	var bots: Array = alive().filter(func(p): return not p.human)
	var danger := danger_names()
	for a in bots:
		for b in bots:
			if a.i >= b.i or pacted(a.name, b.name) or has_deal(a.name) or has_deal(b.name): continue
			var mutual := trust_of(a, b.name) >= 1 and trust_of(b, a.name) >= 1
			var scared: bool = danger.has(a.name) != danger.has(b.name) and arc(a) != "aggressive" and arc(b) != "aggressive" and trust_of(a, b.name) >= 0 and trust_of(b, a.name) >= 0
			if mutual or scared:
				pact_add(a.name, b.name, "deal")
				if not FAST: post("House", "%s and %s shook hands in the corridor." % [a.name, b.name])

# ================= THE HIDDEN VAULT (its own room) =================
func vault_open_day(d: int) -> bool: return d == 3 or d == 4
const VAULT_RIDDLE := ["Four digits. Two tries.", "The first: chairs left empty at this table.", "The second: where you finished in your last match.", "The third: the last digit of the stones waiting in tonight's cage.", "The fourth: the last digit of the first three added together."]
## Four digits from memory and arithmetic: empty chairs, your own last finish, tonight's stones, a checksum.
func vault_code() -> Array:
	var empty: int = NAMES.size() - alive().size()
	var last = S.hist.last.get("Mark", null)
	var r: int = int(last.rank) % 10 if last != null else 0
	var st: int = stones_for(S.day) % 10
	return [empty, r, st, (empty + r + st) % 10]
func vault_available() -> bool:
	var V = S.vault
	if V != null and (V.state == "taken" or V.state == "left" or V.state == "open"): return V.state == "open"
	return S.stage == "house" and vault_open_day(S.day) and not me().out
func vault_try(code: Array) -> String:
	if S.vault == null: S.vault = {"tries": 0, "state": "", "msg": ""}
	var V: Dictionary = S.vault
	if V.state != "": return V.msg
	var c := vault_code()
	V.tries += 1
	if code == c:
		V.state = "open"; V.msg = "The lock turns. The vault opens."; snd("good")
	else:
		if V.tries >= 2:
			V.state = "left"; V.msg = "The lock seizes. The vault stays shut."
		else:
			V.msg = "The lock does not move. %d try left." % (2 - V.tries)
		snd("bad")
	_done()
	return V.msg
func vault_take(y: bool) -> void:
	var V: Dictionary = S.vault
	if y:
		V.state = "taken"; me().pieces += 4; S.curse = {"d": 6, "done": false, "res": ""}
		post("House", "Someone opened the vault tonight.")
	else:
		V.state = "left"
	_done()
func curse_check() -> void:
	var C = S.curse
	var m := me()
	if C == null or C.done or S.day != C.d or m.out: return
	C.done = true
	var al := ranked()
	var k := al.find(m)
	if k < int(ceil(al.size() / 2.0)):
		C.res = "lifted"; post("House", "The vault curse passes over Mark.")
	else:
		m.pieces = maxi(0, m.pieces - 5); C.res = "struck"; post("House", "The vault curse strikes Mark. 5 Pieces gone.")

# ================= SUNDOWN: zero Pieces, pact shield, then the cage =================
func stones_for(d: int) -> int: return 15 + d * 2
func twist(d: int) -> Dictionary:
	if d <= 2: return {"max": 3, "mis": false, "txt": "Take 1 to 3. Whoever takes the last stone survives."}
	if d <= 4: return {"max": 4, "mis": false, "txt": "Take 1 to 4. Whoever takes the last stone survives."}
	return {"max": 3, "mis": true, "txt": "Take 1 to 3. Whoever is forced to take the last stone is eliminated."}

func cage_setup() -> Dictionary:
	var al := ranked()
	var n := al.size()
	var shield = null
	var low_i := n - 1
	if n > 3:
		var low: Dictionary = al[n - 1]
		var P = null
		for x in S.pacts:
			if x.kind == "deal" and (x.a == low.name or x.b == low.name): P = x; break
		if P != null:
			var by: String = P.b if P.a == low.name else P.a
			var Bq := by_name(by)
			if not Bq.human and arc(Bq) == "schemer" and (danger_names().has(by) or trust_of(Bq, low.name) <= 1) and (S.day + Bq.i) % 3 != 0:
				pact_break(by, low.name, "%s keeps the pact in a pocket and does not shield %s." % [by, low.name])
				reveal(by, "%s refuses to spend the pact for %s." % [by, low.name])
				say(low, "betrayed", by)
				P = null
		if P != null:
			var by: String = P.b if P.a == low.name else P.a
			S.pacts.erase(P)
			shield = {"low": low.name, "by": by}
			low_i = n - 2
			post("House", "%s spends the pact to shield %s." % [by, low.name])
			reveal(by, "%s spends the pact to shield %s." % [by, low.name])
	var lowp: Dictionary = al[low_i]
	var cands: Array = []
	if n == 2:
		cands = [al[0].name]
	else:
		var pool: Array = []
		for k in n:
			if k != low_i and not (shield != null and al[k].name == shield.low): pool.append(al[k])
		pool.reverse()
		var c: Array = pool.slice(0, 2).filter(func(p): return not pacted(p.name, lowp.name))
		if c.is_empty(): c = pool.filter(func(p): return not pacted(p.name, lowp.name)).slice(0, 1)
		if c.is_empty(): c = [pool[0]]
		for p in c: cands.append(p.name)
	return {"low": lowp, "cands": cands, "shield": shield}

func new_cage(final_: bool) -> Dictionary:
	return {"final": final_, "day": S.day, "zero": [], "a": "", "b": "", "cands": [], "stones": 0, "turn": "", "log": [], "first": "", "done": false,
		"tw": twist(S.day), "lb": {}, "takes": {}, "blocks": {}, "last": null, "rounds": 0, "shield": null, "winner": "", "v8": ""}

## the house talks it over: the table turns on a runaway leader, bots compare what Mark told them, and on day 4 the
## house names a Saboteur suspect
func day_politics() -> void:
	Mind.politics(self)
	for g in Mind.groups(self):
		if g.topic == "notes": Mind.group_effect(self, g)
	if S.day == 4:
		var r := Mind.reckoning(self, String(S.get("reck_vote", "")))
		if not r.is_empty() and not FAST:
			post("House", "The house names %s as the Saboteur, with %d votes. %s" % ["you" if r.top == "Mark" else r.top, int(r.n), "Correct. They lose 3 Pieces." if r.hit else "Not enough, or not right. The Saboteur stays hidden."])

func sundown_start() -> void:
	if gate_call("sundown", ["Sundown is near.", "The prison match begins in %d minutes. Make your way to the cage." % GATE_MIN]): return
	_sundown_go()
func _sundown_go() -> void:
	bot_house()
	day_politics()
	pact_expire()
	curse_check()
	S.chq = []
	var al := ranked()
	var zero: Array = al.filter(func(p): return p.pieces <= 0)
	if zero.size() >= al.size(): zero = zero.slice(1)
	S.cg = new_cage(false)
	for p in zero: S.cg.zero.append(p.name)
	S.stage = "sundown"
	if zero.size():
		for p in zero: eliminate(p, "reached 0 Pieces", "")
		S.cg.done = true
	else:
		var Q := cage_setup()
		S.cg.a = Q.low.name; S.cg.cands = Q.cands; S.cg.shield = Q.shield
		if not Q.low.human:
			cage_pick(_bot_pick(Q.low, Q.cands), true)
	host(["Sundown.", "The cage is waiting."])
	snd("phase")
	_done()

func _bot_pick(low: Dictionary, cands: Array) -> String:
	var c: Array = []
	for n in cands: c.append(by_name(n))
	c.sort_custom(func(x, y):
		var tx := trust_of(low, x.name) + Talk.pick_bias(self, low, x.name) + Mind.pick_bias(self, low, x.name)
		var ty := trust_of(low, y.name) + Talk.pick_bias(self, low, y.name) + Mind.pick_bias(self, low, y.name)
		if tx != ty: return tx < ty
		if x.pieces != y.pieces: return x.pieces < y.pieces
		return seat_order(x) < seat_order(y))
	return c[0].name

func eliminate(p: Dictionary, why: String, by: String) -> void:
	p.out = S.day; p.elimBy = by
	net_flow("elim", S.players.find(p))
	S.hist.elim.append({"name": p.name, "d": S.day, "why": why})
	for x in S.pacts:
		if x.a == p.name or x.b == p.name:
			var o := by_name(x.b if x.a == p.name else x.a)
			if not o.is_empty() and x.get("bond", {}).has(o.name): o.pieces = int(o.pieces) + int(x.bond[o.name])
	S.pacts = S.pacts.filter(func(x): return x.a != p.name and x.b != p.name)
	post("House", "%s %s." % [p.name, why])
	snd("elim")
	if FAST and not p.human: choose_door(p, bot_door(p))
	else: S.chq.append(p.name)

func cage_pick(name: String, quiet: bool = false) -> void:
	var C: Dictionary = S.cg
	# a promise made in a bedroom, broken in the cage
	if C.a == "Mark" and S.has("mem") and S.mem.has(name) and int(S.mem[name].get("promise", 0)) > 0 and S.day - int(S.mem[name].promise) <= 2:
		S.hist.betray.append({"a": "Mark", "b": name, "d": S.day})
		for o in alive():
			if not o.human and o.name != name: adj(o, me(), -1)
		post(name, "You promised me, Mark. Last night. You promised.")
	C.b = name; C.stones = stones_for(S.day)
	if not S.has("cage_log"): S["cage_log"] = []
	S.cage_log.append({"a": C.a, "b": name, "d": S.day})
	var A := by_name(C.a); var B := by_name(C.b)
	post("House", "%s takes %s into the cage." % [C.a, C.b])
	reveal(C.a, "%s takes %s into the cage." % [C.a, C.b])
	if not B.human and not A.human and not FAST: say(B, "caught", C.a)
	var vk := cage_kind() if not C.final else ""
	if vk != "":
		# the duel is a prison game of the run, played at a table of two
		C.v8 = vk
		if (A.human or B.human or is_remote(A) or is_remote(B)) and not SPECT and not FAST: cage_v8_live()
		else: cage_v8_sim()
	elif not A.human: cage_order("me" if bot_first(A, C) else "them", true)
	if not quiet: _done()

## The prison duel: a prison-slot game of the run (Season 3 only when unlocked) at a table of two. The first in its ranking
## stays, the other is eliminated. The final cage keeps the Last Stone duel until the final slot is wired.
func cage_kind(slot: String = "prison", salt: String = "cage") -> String:
	var pool: Array = Seasons.pool(slot, TG.ENG.keys(), Seasons.unlocked(), 2, int(S.get("season", 0)))
	if pool.is_empty(): return ""
	return pool[hash([int(S.base), int(S.day), salt]) % pool.size()]
## seat order of a table of two is decided by a hash, so the cage leader has no standing first-seat edge
func _cage_seats(C: Dictionary) -> Array:
	var p: Array = [by_name(C.a).i, by_name(C.b).i]
	if hash([int(S.base), int(S.day), "seats", str(C.get("round", "")), C.a]) % 2 == 1: p.reverse()
	return p
func cage_v8_resolve(rows: Array) -> void:
	var C: Dictionary = S.cg
	var W := by_name(str(rows[0].name))
	var Lr := by_name(str(rows[1].name))
	C.winner = W.name; C.done = true; C.turn = ""
	if C.final and S.get("fin") != null:
		C.log.push_front("%s wins %s." % [W.name, MATCHES[C.v8].name])
		_fin_cage_done(W, Lr)
		return
	C.log.push_front("%s wins %s. %s is eliminated." % [W.name, MATCHES[C.v8].name, Lr.name])
	eliminate(Lr, "lost the cage to %s" % W.name, W.name)
	reveal(W.name, "%s survives. %s is eliminated." % [W.name, Lr.name])
	if not FAST: say(W, "survive")
func cage_v8_sim() -> void:
	var C: Dictionary = S.cg
	var E = TG.E(C.v8)
	var st: Dictionary = E.create(_cage_seats(C).map(func(i): return S.players[i].name), hash([int(S.base), int(S.day), "cage-seed", str(C.get("round", ""))]))
	var g := 0
	while not st.over and g < 4000:
		g += 1
		var mv := {}
		for i in E.turn(st): mv[i] = E.bot(st, i)
		E.apply(st, mv)
	cage_v8_resolve(E.ranking(st))
func cage_v8_live() -> void:
	var C: Dictionary = S.cg
	v8_start(C.v8, _cage_seats(C))
	S.m["cage"] = 1
## after a live prison or final duel: back to the cage view with the result, then the usual Continue
func cage_leave() -> void:
	S.stage = "final" if S.cg.final else "sundown"
	S.m = null
	_done()

func other(C: Dictionary, n: String) -> String: return C.b if n == C.a else C.a
func best(n: int, tw: Dictionary) -> int:
	var m: int = tw.max + 1
	var t: int = ((n - 1) % m) if tw.mis else (n % m)
	return t if (t >= 1 and t <= mini(tw.max, n)) else 0
## Bots choose to move first when the solved game says the first taker is favoured from here.
func bot_first(p: Dictionary, C: Dictionary) -> bool:
	var e := _eq(C, 0, 0)
	if e.is_empty(): return best(C.stones, C.tw) > 0
	return float(e[0]) >= 0.5
func cage_order(w: String, quiet: bool = false) -> void:
	var C: Dictionary = S.cg
	C.first = C.a if w == "me" else C.b
	C.turn = C.first
	C.log.push_front("%s moves first." % C.first)
	reveal(C.first, "%s moves first." % C.first)
	if not quiet: _done()

# ---------------- Last Stone AI ----------------
# The take-and-block duel is a simultaneous game, solved offline (data/cage_eq.json: Shapley value iteration with an LP
# per state) for every twist. Bots play the equilibrium mix from a seeded stream, and read their opponent: every take
# and block anyone makes is remembered across the whole season (S.hab), and once a habit is clear (for example always
# taking the textbook move) the bot plays the best answer to it, looking one step ahead through the solved values.
var CAGE_EQ := {}
func _eq_tab() -> Dictionary:
	if CAGE_EQ.is_empty():
		var f := FileAccess.open("res://data/cage_eq.json", FileAccess.READ)
		if f: CAGE_EQ = JSON.parse_string(f.get_as_text())
	return CAGE_EQ
func _twk(C: Dictionary) -> String: return "%d%s" % [C.tw.max, "m" if C.tw.mis else "n"]
## [value for the taker, take probabilities 1..k, block probabilities over allowed blocks]
func _eq(C: Dictionary, lt: int, lb: int, n: int = -1) -> Array:
	var T: Dictionary = _eq_tab().get(_twk(C), {})
	var nn: int = C.stones if n < 0 else n
	return T.get("%d,%d,%d" % [nn, lt, lb], [])
func _val(C: Dictionary, n: int, lt: int, lb: int) -> float:
	if n <= 0: return 0.0
	var e := _eq(C, lt, lb, n)
	return float(e[0]) if e.size() else 0.5
func _hab(name: String) -> Dictionary:
	if not S.has("hab"): S["hab"] = {}
	if not S.hab.has(name): S.hab[name] = {"t_n": 0, "t_best": 0, "t_freq": {}, "b_n": 0, "b_best": 0, "b_rep": 0}
	return S.hab[name]
func _cage_rng(C: Dictionary, p: Dictionary, salt: int) -> XRng:
	return XRng.new(int(S.base) * 31 + S.day * 977 + int(C.rounds) * 131 + int(p.i) * 7919 + salt)
func _sample(pr: Array, opts: Array, R: XRng) -> int:
	var x := R.f()
	var acc := 0.0
	for k in pr.size():
		acc += float(pr[k])
		if x <= acc: return opts[k]
	return opts[opts.size() - 1]
## What the opponent will probably take: [move, confidence]
func _predict_take(C: Dictionary, opp: String) -> Array:
	var H := _hab(opp)
	var bm := best(C.stones, C.tw)
	if H.t_n >= 2 and bm > 0 and float(H.t_best) / H.t_n >= 0.66: return [bm, float(H.t_best) / H.t_n]
	if H.t_n >= 4:
		var top := 0; var tc := 0
		for k in H.t_freq: if int(H.t_freq[k]) > tc: tc = int(H.t_freq[k]); top = int(k)
		if float(tc) / H.t_n >= 0.55 and top <= mini(C.tw.max, C.stones): return [top, float(tc) / H.t_n]
	return [0, 0.0]
## What the opponent will probably block: [move, confidence]
func _predict_block(C: Dictionary, opp: String, my_best: int) -> Array:
	var H := _hab(opp)
	if H.b_n >= 2 and my_best > 0 and float(H.b_best) / H.b_n >= 0.66 and int(C.lb.get(opp, 0)) != my_best: return [my_best, float(H.b_best) / H.b_n]
	return [0, 0.0]
func bot_take_c(C: Dictionary, p: Dictionary) -> int:
	var opp := other(C, p.name)
	var can := takes_ok(C)
	if by_name(opp).get("human", false) and slip(int(p.i), 900 + int(C.stones)): return can[0]
	var lt := int(C.lb.get(p.name, 0))
	var lb := int(C.lb.get(opp, 0))
	var e := _eq(C, lt, lb)
	var pb := _predict_block(C, opp, best(C.stones, C.tw))
	if pb[0] > 0 or e.is_empty():
		# one step of lookahead against the block we expect
		var bk: int = pb[0]
		var bestv := -1.0; var bt: int = can[0]
		for a in can:
			var v := 0.0
			if a == bk: v = 1.0 - _val(C, C.stones, bk, lt)
			elif C.stones - a <= 0: v = 0.0 if C.tw.mis else 1.0
			else: v = 1.0 - _val(C, C.stones - a, bk if bk > 0 else 1, lt)
			if v > bestv + 0.0001: bestv = v; bt = a
		return bt
	return _sample(e[1], can, _cage_rng(C, p, 1))
func bot_block_c(C: Dictionary, p: Dictionary) -> int:
	var opp := other(C, p.name)
	var ok := blocks_ok(C, p.name)
	var pt := _predict_take(C, opp)
	if pt[0] > 0 and ok.has(pt[0]): return pt[0]
	var e := _eq(C, int(C.lb.get(opp, 0)), int(C.lb.get(p.name, 0)))
	if e.is_empty() or (e[2] as Array).size() != ok.size(): return ok[0]
	return _sample(e[2], ok, _cage_rng(C, p, 2))
## Remember what each player did this round (called before the round resolves).
func _cage_learn(C: Dictionary, tk: String, take: int, bl: String, block: int) -> void:
	var bm := best(C.stones, C.tw)
	var H := _hab(tk)
	H.t_n += 1
	if bm > 0 and take == bm: H.t_best += 1
	H.t_freq[str(take)] = int(H.t_freq.get(str(take), 0)) + 1
	var Hb := _hab(bl)
	Hb.b_n += 1
	if bm > 0 and block == bm: Hb.b_best += 1
func takes_ok(C: Dictionary) -> Array:
	var a: Array = []
	for k in mini(C.tw.max, C.stones): a.append(k + 1)
	return a
func blocks_ok(C: Dictionary, n: String) -> Array:
	var a: Array = []
	for k in C.tw.max:
		if k + 1 != int(C.lb.get(n, 0)): a.append(k + 1)
	return a
func cage_round(take: int, block: int) -> void:
	var C: Dictionary = S.cg
	var tk: String = C.turn
	var bl := other(C, tk)
	_cage_learn(C, tk, take, bl, block)
	C.rounds += 1
	if not C.takes.has(tk): C.takes[tk] = []
	C.takes[tk].append(take)
	if not C.blocks.has(bl): C.blocks[bl] = []
	C.blocks[bl].append(block)
	C.lb[bl] = block
	if take == block and C.rounds < 80:
		C.last = {"taker": tk, "take": take, "block": block, "blocked": true}
		C.log.push_front("%s went for %d. %s blocked %d. Nothing taken." % [tk, take, bl, block])
		reveal(tk, "%s went for %d. %s blocked %d. Nothing taken." % [tk, take, bl, block])
		snd("bad")
	else:
		C.stones -= take
		C.last = {"taker": tk, "take": take, "block": block, "blocked": false}
		C.log.push_front("%s took %d. %s had blocked %d. %d left." % [tk, take, bl, block, C.stones])
		reveal(tk, "%s took %d. %s had blocked %d. %d left." % [tk, take, bl, block, C.stones])
		snd("stone")
	if C.stones <= 0:
		var W := by_name(bl if C.tw.mis else tk)
		var Lr := by_name(bl if W.name == tk else tk)
		C.winner = W.name; C.done = true; C.turn = ""
		if C.final and S.get("fin") != null:
			_fin_cage_done(W, Lr)
		elif C.final:
			Lr.out = S.day; Lr.elimBy = W.name; Lr.gone = 1
			S.hist.elim.append({"name": Lr.name, "d": S.day, "why": "lost the final to %s" % W.name})
			S.champ = W.name
			post("House", "%s wins the final." % W.name)
			reveal(W.name, "%s takes the last stone and wins the season." % W.name)
		else:
			eliminate(Lr, "lost the cage to %s" % W.name, W.name)
			reveal(W.name, "%s survives. %s is eliminated." % [W.name, Lr.name])
		if not FAST: say(W, "survive")
	else:
		C.turn = bl

func cage_me(k: int) -> void:
	var C: Dictionary = S.cg
	if C.done or C.turn == "": return
	var mine: bool = by_name(C.turn).human
	if mine:
		if not takes_ok(C).has(k): return
		cage_round(k, bot_block_c(C, by_name(other(C, C.turn))))
	else:
		if not blocks_ok(C, "Mark").has(k): return
		cage_round(bot_take_c(C, by_name(C.turn)), k)
	_done()

# ================= CHOICE ROOM =================
func exile_open() -> bool: return S.day < 5 and not S.exileClosed
func bot_door(p: Dictionary) -> String:
	if not exile_open(): return "blue"
	return "blue" if (arc(p) == "cautious" and S.day >= 3) else "red"
func choose_door(p: Dictionary, door: String) -> void:
	net_flow("door", S.players.find(p) * 2 + (1 if door == "red" and exile_open() else 0))
	if door == "red" and exile_open():
		p.exiled = S.day
		if not S.exl.has(p.name): S.exl[p.name] = {"t": 0, "g": 0, "best": 0}
		if not FAST:
			post(p.name, {"honest": "I am not finished. Red.", "schemer": "Red, of course. I have unfinished business.", "aggressive": "Red. I will be back.", "cautious": "Red. One more chance."}.get(arc(p), "Red."))
	else:
		p.gone = 1
		if not FAST and not p.human: post(p.name, "Blue. It was an honour.")
func choice_start() -> void:
	S.stage = "choice"
	S.ch = {"name": S.chq[0], "door": ""}
	var p := by_name(S.ch.name)
	if not p.human:
		S.ch.door = bot_door(p); choose_door(p, S.ch.door)
	host("%s, you have been eliminated. Choose a door." % ("Mark" if p.human else p.name))
	_done()
func pick_door(d: String) -> void:
	snd("door")
	var p := me()
	if S.ch.door != "": return
	S.ch.door = d
	choose_door(p, d)
	snd("phase" if d == "red" else "elim")
	_done()
func choice_next() -> void:
	S.chq.pop_front()
	if S.chq.size(): return choice_start()
	finish_day()

# ================= EXILE AREA: Code Break =================
var CODES: Array = []
const CLEN := 4      # digits in a code
const DMAX := 7      # digits run 1..DMAX
const GMAX := 7      # guesses allowed
func _ready() -> void:
	_need_codes()
func _need_codes() -> void:
	if not CODES.is_empty(): return
	for a in range(1, DMAX + 1):
		for b in range(1, DMAX + 1):
			for c in range(1, DMAX + 1):
				for d in range(1, DMAX + 1):
					if a != b and a != c and a != d and b != c and b != d and c != d: CODES.append([a, b, c, d])
const XRULES2 := ["A hidden code of four different digits, 1 to 7. That is 840 possible codes.", "Each guess shows how many digits are in the right place, and how many are in the code but in the wrong place.",
	"Solved in n guesses scores 10 minus n. Seven guesses at most, and an unsolved code scores nothing.", "Exiles are ranked by average score. On day 5 the leader returns to the main game."]
func fb(g: Array, c: Array) -> Array:
	var ex := 0
	var nr := 0
	for k in CLEN:
		if c[k] == g[k]: ex += 1
		elif c.has(g[k]): nr += 1
	return [ex, nr]
func ex_code(name: String, d: int) -> Array:
	_need_codes()
	var h := d * 131
	for ch in name: h = (h * 31 + ch.unicode_at(0)) & 0xFFFFFFFF
	return CODES[h % CODES.size()]
func consistent(hist: Array, order: String, exact_only: bool) -> Array:
	_need_codes()
	var L: Array = CODES
	if order == "rev":
		L = CODES.duplicate(); L.reverse()
	elif order == "mid":
		L = CODES.slice(420) + CODES.slice(0, 420)
	for c in L:
		var ok := true
		for h in hist:
			var f := fb(h.g, c)
			if (exact_only and f[0] != h.f[0]) or (not exact_only and (f[0] != h.f[0] or f[1] != h.f[1])):
				ok = false; break
		if ok: return c
	return L[0]
func split_guess(hist: Array) -> Array:
	_need_codes()
	var C: Array = []
	for c in CODES:
		var ok := true
		for h in hist:
			var f := fb(h.g, c)
			if f[0] != h.f[0] or f[1] != h.f[1]: ok = false; break
		if ok: C.append(c)
	if C.size() <= 2: return C[0] if C.size() else CODES[0]
	var best_g: Array = C[0]
	var best_w := 99999
	# minimax over the remaining codes plus a fixed sample of probes (keeps it quick)
	var probes: Array = C.slice(0, 120)
	for k in range(0, CODES.size(), 9): probes.append(CODES[k])
	for g in probes:
		var bins := {}
		for c in C:
			var f := fb(g, c)
			var k: int = f[0] * 8 + f[1]
			bins[k] = int(bins.get(k, 0)) + 1
		var w := 0
		for v in bins.values(): w = maxi(w, v)
		if w < best_w or (w == best_w and C.has(g) and not C.has(best_g)):
			best_w = w; best_g = g
	return best_g
func bot_solve(p: Dictionary, code: Array) -> int:
	var a := arc(p)
	var hist: Array = []
	for n in range(1, GMAX + 1):
		var g: Array
		if n == 1: g = [[1, 2, 3, 4], [4, 5, 6, 7], [2, 4, 6, 1], [7, 1, 3, 5]][(p.i + S.day) % 4]
		elif a == "aggressive" and n == 2: g = consistent(hist, "rev", false)
		else: g = split_guess(hist)
		var f := fb(g, code)
		hist.append({"g": g, "f": f})
		if f[0] == CLEN: return n
	return GMAX + 1
func ex_pts(n: int) -> int: return 10 - n if n <= GMAX else 0
func exile_pool() -> Array: return S.players.filter(func(p): return p.exiled and not p.gone and p.out)
## Exile slot: with Season 3 unlocked, the day's exile game can be an exile-slot v8 game (Secret Code, Point Gomoku) played by every
## exile who entered before today at one table. Points are by rank, 10 for first down to 0 for last. Otherwise Code Break stays.
func exile_kind() -> String:
	if not Seasons.unlocked(): return ""
	var sm: int = int(S.get("season", 0))
	if sm in [1, 2]: return ""
	var pool: Array = Seasons.pool("exile", TG.ENG.keys(), true, 0, sm)
	if pool.is_empty(): return ""
	return pool[hash([int(S.base), int(S.day), "exile"]) % pool.size()]
func exile_elig(humans: bool) -> Array:
	return exile_pool().filter(func(p): return p.exiled < S.day and (humans or not p.human))
func exile_v8_score(rows: Array) -> void:
	var n := rows.size()
	for r in n:
		var E: Dictionary = S.exl[str(rows[r].name)]
		var pt := roundi(10.0 * (n - 1 - r) / float(n - 1))
		E.t += pt; E.g += 1; E.best = maxi(E.best, pt)
	S["xday"] = S.day
func exile_v8_sim(kind: String, el: Array) -> void:
	var E = TG.E(kind)
	var st: Dictionary = E.create(el.map(func(p): return p.name), hash([int(S.base), int(S.day), "exile-seed"]))
	var g := 0
	while not st.over and g < 4000:
		g += 1
		var mv := {}
		for i in E.turn(st): mv[i] = E.bot(st, i)
		E.apply(st, mv)
	exile_v8_score(E.ranking(st))
func exile_leave() -> void:
	S.stage = "exile"; S.m = null
	S.xg.done = true
	_done()
func exile_bots_play() -> void:
	var xk := exile_kind()
	if xk != "":
		if int(S.get("xday", 0)) == S.day: return
		var el := exile_elig(false)
		if el.size() >= 2 and exile_elig(true).size() == el.size():
			exile_v8_sim(xk, el); return
	for p in exile_pool():
		if p.human or p.exiled >= S.day: continue
		var n := bot_solve(p, ex_code(p.name, S.day))
		var E: Dictionary = S.exl[p.name]
		E.t += ex_pts(n); E.g += 1; E.best = maxi(E.best, ex_pts(n))
func ex_avg(E: Dictionary) -> float: return float(E.t) / E.g if E.g else 0.0
func exile_rows() -> Array:
	var R := exile_pool()
	R.sort_custom(func(a, b):
		var ea: Dictionary = S.exl[a.name]; var eb: Dictionary = S.exl[b.name]
		if not is_equal_approx(ex_avg(ea), ex_avg(eb)): return ex_avg(ea) > ex_avg(eb)
		if ea.g != eb.g: return ea.g > eb.g
		return seat_order(a) < seat_order(b))
	return R
func exile_start() -> void:
	if gate_call("exile", ["The Exile Area opens in %d minutes." % GATE_MIN, "Make your way to the exile room."]): return
	_exile_go()
func _exile_go() -> void:
	S.stage = "exile"
	S.xg = {"code": ex_code("Mark", S.day), "hist": [], "sel": [1, 2, 3, 4], "done": false, "pts": 0, "v8": ""}
	host(["The Exile Area.", "Patience. Then genius."])
	var xk := exile_kind()
	var el := exile_elig(true)
	if xk != "" and el.size() >= 2 and int(S.get("xday", 0)) != S.day and not SPECT and not FAST:
		S.xg.v8 = xk
		v8_start(xk, el.map(func(p): return p.i))
		S.m["exile"] = 1
		return
	_done()
func exile_guess(g: Array) -> void:
	var X: Dictionary = S.xg
	if X.done: return
	var seen := {}
	for d in g: seen[d] = 1
	if seen.size() != CLEN: return
	var f := fb(g, X.code)
	X.hist.append({"g": g.duplicate(), "f": f})
	if f[0] == CLEN or X.hist.size() >= GMAX:
		X.done = true
		X.pts = ex_pts(X.hist.size()) if f[0] == CLEN else 0
		var E: Dictionary = S.exl.Mark
		E.t += X.pts; E.g += 1; E.best = maxi(E.best, X.pts)
		snd("good" if X.pts else "bad")
	_done()
func exile_end() -> void:
	exile_bots_play(); sim_main_day(); day_tail()

# ================= DAY FLOW =================
func after_sundown() -> void:
	if S.chq.size(): return choice_start()
	finish_day()
func finish_day() -> void:
	exile_bots_play(); day_tail()
## One line per day for the season recap, and the day's biggest moment, which the host replays at night.
func day_summary() -> Dictionary:
	if not S.hist.has("days"): S.hist["days"] = []
	if not S.hist.days.is_empty() and int(S.hist.days[-1].d) == S.day: return S.hist.days[-1]
	var top := {}
	for p in S.players:
		if p.out and int(p.out) < S.day: continue
		if top.is_empty() or int(p.lastPay) > int(top.lastPay): top = p
	var mname: String = MATCHES[match_of(S.day)].name
	var line := ""
	var who := ""
	var lk := ""
	var la: Array = []
	for b in S.hist.betray:
		if int(b.d) == S.day: line = "%s broke a pact with %s." % [b.a, b.b]; who = b.a; lk = "pact"; la = [b.a, b.b]
	for e in S.hist.elim:
		if int(e.d) == S.day: line = "%s left the game: %s." % [e.name, e.why]; who = e.name; lk = "left"; la = [e.name, e.why]
	if line == "" and not top.is_empty():
		line = "%s took %+d in %s." % [top.name, int(top.lastPay), mname]; who = top.name; lk = "took"; la = [top.name, int(top.lastPay), mname]
	var row := {"d": S.day, "match": mname, "top": top.get("name", ""), "topPay": int(top.get("lastPay", 0)), "mark": int(me().lastPay), "line": line, "who": who, "lk": lk, "la": la}
	S.hist.days.append(row)
	return row

func day_tail() -> void:
	S.cg = null; S.hd = null; S.xg = null
	Mind.twist_tick(self)
	day_summary()
	var m := me()
	if m.gone and S.champ == "":
		var why := "left"
		for e in S.hist.elim:
			if e.name == "Mark": why = e.why
		S.end = {"kind": "out", "day": m.out, "why": why}
		return ending()
	if alive().size() <= 1 or S.day >= DAYS:
		if alive().size() >= 2 and not S.finDone:
			if m.out:
				sim_final(); S.end = {"kind": "spectated"}; return ending()
			return final_start()
		S.end = {"kind": "spectated" if m.out else "season"}
		return ending()
	# the night: Mark walks the bedrooms before the next day starts
	if not m.out and int(S.get("night_d", 0)) != S.day:
		S["night_d"] = S.day
		return night_start()
	day_next()

func day_next() -> void:
	var m := me()
	S.day += 1
	if S.day == 5 and not S.exileClosed:
		do_return()
		if S.ret != null:
			S.stage = "ret"
			host(["The Exile Area closes.", "%s returns." % S.ret.name])
			return _done()
	if m.exiled and m.out: return exile_start()
	lobby()

func do_return() -> void:
	S.exileClosed = true
	var R := exile_rows()
	S.ret = null
	if R.is_empty(): return
	var L: Dictionary = R[0]
	var others: Array = []
	for p in R.slice(1): others.append(p.name)
	S.ret = {"name": L.name, "avg": ex_avg(S.exl[L.name]), "others": others, "by": L.elimBy}
	L.out = 0; L.exiled = 0; L.returned = S.day
	L.pieces = maxi(3, roundi(ex_avg(S.exl[L.name])))
	if L.elimBy != "":
		var B := by_name(L.elimBy)
		if not B.is_empty(): adj(L, B, -3)
	for p in R.slice(1): p.gone = 1
	post("House", "%s returns from the Exile Area." % L.name)
	if not L.human and L.elimBy != "":
		var dd := 0
		for e in S.hist.elim:
			if e.name == L.name: dd = e.d
		post(L.name, "I came back for you, %s. You should have finished the job on day %d." % [L.elimBy, dd])

func ret_continue() -> void:
	var p := by_name(S.ret.name)
	S.ret = null
	if p.human: return lobby()
	if me().out and me().exiled:
		S.end = {"kind": "exile"}; return ending()
	if me().out: return sim_rest()
	lobby()

var last_tone: Dictionary = {}     # how Mark's last words sounded (set by the voice chat), read by Mind
func sim_main_day() -> void:
	var f := FAST
	FAST = true
	S.chq = []
	for p in alive():
		p.lastPay = 0; p.spent = 0
	if alive().size() >= 2:
		sim_v8(match_of(S.day))
		bot_house()
		day_politics()
		pact_expire()
		var al := ranked()
		var zero: Array = al.filter(func(p): return p.pieces <= 0)
		if zero.size() >= al.size(): zero = zero.slice(1)
		if zero.size():
			for p in zero: eliminate(p, "reached 0 Pieces", "")
		else:
			var Q := cage_setup()
			S.cg = new_cage(false)
			S.cg.a = Q.low.name; S.cg.b = _bot_pick(Q.low, Q.cands); S.cg.stones = stones_for(S.day)
			if not S.has("cage_log"): S["cage_log"] = []
			S.cage_log.append({"a": S.cg.a, "b": S.cg.b, "d": S.day})
			var vk := cage_kind()
			if vk != "":
				S.cg.v8 = vk
				cage_v8_sim()
			else:
				S.cg.first = Q.low.name if bot_first(Q.low, S.cg) else S.cg.b
				S.cg.turn = S.cg.first
				while not S.cg.done:
					cage_round(bot_take_c(S.cg, by_name(S.cg.turn)), bot_block_c(S.cg, by_name(other(S.cg, S.cg.turn))))
	Mind.twist_tick(self)
	FAST = f

func sim_rest() -> void:
	FAST = true
	var guard := 0
	var cur: bool = S.end != null and S.end.kind == "exile"
	for n in S.chq.slice(1): choose_door(by_name(n), bot_door(by_name(n)))
	S.chq = []
	if not cur: exile_bots_play()
	while alive().size() > 1 and (cur or S.day < DAYS) and guard < 20:
		guard += 1
		if not cur: S.day += 1
		cur = false
		if S.day == 5 and not S.exileClosed: do_return()
		exile_bots_play()
		sim_main_day()
	sim_final()
	FAST = false
	S.end = {"kind": "spectated"}
	ending()

# ================= THE FINALE: semi-final, duel, jury =================
## Day 7 ends with the top three. Round 1, the semi-final: second against third in the cage (15 stones), the loser
## joins the jury. Round 2, the duel: the last two play 21 stones for the edge, one jury vote. Round 3: both make
## their case to the jury of everyone eliminated this season (Mark by voice), and the jury votes on the season:
## who eliminated them, who betrayed them, who they trust, who won matches, and whether the speech was true.
const FINAL_TW := {"max": 3, "mis": false, "txt": "Take 1 to 3. Whoever takes the last stone wins the round."}
const FSTEPS := ["Semi-final", "Duel", "Your case", "Jury"]
func final_pair() -> Array:
	var al := ranked()
	return [al[0], al[1]]

func final_start() -> void:
	if gate_call("final", ["Seven days are over.", "The final match begins in %d minutes. Make your way to the game room." % GATE_MIN]): return
	_final_go()
func _final_go() -> void:
	var al := ranked()
	var fins: Array = al.slice(0, mini(3, al.size())).map(func(p): return p.name)
	S.stage = "final"
	S.fin = {"phase": "semi" if fins.size() >= 3 else "duel", "fins": fins, "edge": "", "semi_out": "", "speech": {}, "votes": {}, "winner": "", "shown": 0}
	host(["Seven days are over.", "Three rounds decide the season: a semi-final, a duel, and the jury."] if fins.size() >= 3 else ["Seven days are over.", "Two rounds decide the season: a duel, and the jury."])
	_fin_round()
	_done()

func _fin_round() -> void:
	var F: Dictionary = S.fin
	S.cg = new_cage(true)
	S.cg.tw = FINAL_TW
	if F.phase == "semi":
		S.cg.a = F.fins[1]; S.cg.b = F.fins[2]; S.cg.stones = 15
		S.cg["round"] = "semi"
		post("House", "The semi-final: %s against %s. The loser joins the jury." % [F.fins[1], F.fins[2]])
	else:
		var two: Array = (F.fins as Array).filter(func(n): return n != F.semi_out)
		S.cg.a = two[0]; S.cg.b = two[1]; S.cg.stones = 21
		S.cg["round"] = "duel"
		post("House", "The duel: %s against %s. The winner takes the edge, one jury vote." % [two[0], two[1]])
	var A := by_name(S.cg.a)
	var vk := cage_kind("final", "fin-" + str(S.cg.get("round", "")))
	if vk != "":
		# the round is a final-slot game of the run at a table of two
		S.cg.v8 = vk
		if (A.human or by_name(S.cg.b).human or is_remote(A) or is_remote(by_name(S.cg.b))) and not SPECT and not FAST: cage_v8_live()
		else: cage_v8_sim()
		return
	reveal(A.name, "%s leads on Pieces and chooses who moves first." % A.name)
	if not A.human:
		cage_order("me" if bot_first(A, S.cg) else "them", true)

## the cage calls this when a final round ends
func _fin_cage_done(W: Dictionary, Lr: Dictionary) -> void:
	var F: Dictionary = S.fin
	if S.cg.get("round", "") == "semi":
		F.semi_out = Lr.name
		Lr.out = S.day; Lr.elimBy = W.name
		S.hist.elim.append({"name": Lr.name, "d": S.day, "why": "lost the semi-final to %s" % W.name})
		post("House", "%s wins the semi-final. %s joins the jury." % [W.name, Lr.name])
		reveal(W.name, "%s takes the last stone. %s joins the jury." % [W.name, Lr.name])
	else:
		F.edge = W.name
		post("House", "%s wins the duel and takes the edge." % W.name)
		reveal(W.name, "%s takes the last stone and the edge: one jury vote." % W.name)

func after_final() -> void:
	var F = S.get("fin")
	if F == null:
		S.finDone = true; S.cg = null; S.end = {"kind": "season"}; return ending()
	if F.phase == "semi":
		F.phase = "duel"
		_fin_round()
		host("Round 2. The duel.")
		return _done()
	if F.phase == "duel":
		S.cg = null
		F.phase = "speech"
		host(["Round 3. The jury.", "Each finalist makes their case. The jury remembers everything."])
		_fin_bot_speeches()
		var mark_juror: bool = SPECT and jury().any(func(p): return p.human)
		if not finalists().has("Mark") and not mark_juror:
			F.phase = "vote"
			_fin_votes()
		return _done()
	if F.phase == "speech":
		F.phase = "vote"
		_fin_votes()
		return _done()
	S.finDone = true
	S.cg = null
	S.end = {"kind": "season"}
	ending()

func finalists() -> Array:
	var F: Dictionary = S.fin
	return (F.fins as Array).filter(func(n): return n != F.semi_out)

func jury() -> Array:
	var fl := finalists()
	return S.players.filter(func(p): return int(p.out) > 0 and not fl.has(p.name))

func match_wins(n: String) -> int: return int(S.hist.get("wins", {}).get(n, 0))
func _betrayals(a: String, b: String) -> int:
	var k := 0
	for x in S.hist.betray:
		if x.a == a and (b == "" or x.b == b): k += 1
	return k
func _caged(n: String) -> int:
	var k := 0
	for x in S.get("cage_log", []):
		if x.a == n or x.b == n: k += 1
	return k

## what a finalist can truthfully claim, from the season's record
func case_facts(n: String) -> Dictionary:
	var opp: String = ""
	for f in finalists():
		if f != n: opp = f
	return {"wins": match_wins(n) >= 2, "loyal": _betrayals(n, "") == 0, "honest": lies_of(n) == 0 and _betrayals(n, "") == 0 and (caught_lies() == 0 or not by_name(n).human),
		"survivor": _caged(n) >= 1, "underdog": _caged(n) >= 1 or int(S.hist.get("low", {}).get(n, 0)) > 0, "strategy": true, "attack": _betrayals(opp, "") > 0, "duel": S.fin.edge == n}

const CASE_WORDS := {"wins": ["won", "win", "wins", "winning", "first place", "matches", "best player", "beat"], "loyal": ["loyal", "my word", "kept", "never betrayed", "never broke", "promise", "promises", "pact"],
	"honest": ["honest", "truth", "never lied", "straight", "fair"], "survivor": ["survived", "cage", "survive", "still here"], "underdog": ["bottom", "behind", "underdog", "nothing", "came back", "against the odds"],
	"strategy": ["strategy", "outplayed", "planned", "smart", "smarter", "read", "plan"], "attack": ["betrayed", "backstab", "stabbed", "lied to you", "cannot trust", "broke"], "duel": ["duel", "edge", "last stone"]}
const CASE_SAY := {"wins": "I won more matches than anyone at that table.", "loyal": "I kept my word. Every pact, every promise.", "honest": "I never lied to any of you.",
	"survivor": "I went into the cage and walked out.", "underdog": "I came from the bottom of the table.", "strategy": "I played the smartest game here.", "attack": "My opponent broke their word. You saw it.", "duel": "I won the duel. The edge is mine."}

## Mark (or a bot) speaks to the jury: find the points, check each against the record
func fin_speak(n: String, text: String) -> Array:
	var F: Dictionary = S.fin
	var t := " " + text.to_lower().replace(",", " ").replace(".", " ") + " "
	if not F.speech.has(n): F.speech[n] = {"pts": [], "text": ""}
	var sp: Dictionary = F.speech[n]
	sp.text = (String(sp.text) + " " + text).strip_edges()
	var facts := case_facts(n)
	var found: Array = []
	for k in CASE_WORDS:
		for w in CASE_WORDS[k]:
			if t.contains(" " + w + " ") or t.contains(" " + w):
				if not (sp.pts as Array).any(func(x): return x.k == k):
					var pt := {"k": k, "ok": bool(facts[k])}
					sp.pts.append(pt); found.append(pt)
				break
	# naming a juror: "Kang, I protected you" counts if Kang has reason to agree
	var words := Intent.norm(text)
	for p in jury():
		if p.human: continue
		var hit := Intent.find_name(words, [p.name])
		if hit != "" and not (sp.pts as Array).any(func(x): return x.k == "appeal:" + p.name):
			var pt2 := {"k": "appeal:" + p.name, "ok": trust_of(p, n) >= 1 and _betrayals(n, p.name) == 0}
			sp.pts.append(pt2); found.append(pt2)
	changed.emit()
	return found

const JW := {"honest": {"loyal": 1.5, "honest": 1.6, "wins": 0.8}, "schemer": {"strategy": 1.5, "attack": 1.2, "wins": 0.9}, "aggressive": {"wins": 1.6, "strategy": 1.2, "duel": 1.3}, "cautious": {"loyal": 1.4, "survivor": 1.3, "underdog": 1.3}}
## A juror weighs the whole season: what this finalist did to them, how they played everyone else, then the speech.
## History weighs most. A claim the record contradicts costs more than a true one earns.
func _pact_breaks(n: String) -> int:
	var k := 0
	for x in S.hist.betray:
		if x.a == n and x.get("kind", "") == "pact": k += 1
	return k
func _caged_by(n: String, j: String) -> int:
	var k := 0
	for x in S.get("cage_log", []):
		if x.a == n and x.b == j: k += 1
	return k
func _threats(n: String, j: String) -> int:
	if not by_name(n).human: return 0
	var k := 0
	for c in S.get("claims", []):
		if c.k == "threat" and (j == "" or c.to == j): k += 1
	return k
func caught_lies() -> int: return S.get("caught", []).size()
func juror_parts(J: Dictionary, n: String) -> Dictionary:
	var hist: float = clampf(trust_of(J, n), -5.0, 5.0) * 0.45
	if J.elimBy == n: hist -= 2.5
	hist -= 2.5 * _betrayals(n, J.name)
	hist -= 0.7 * _betrayals(n, "")
	hist -= 0.6 * _pact_breaks(n)
	hist -= 1.2 * _caged_by(n, J.name)
	hist -= 1.2 * _threats(n, J.name) + 0.3 * _threats(n, "")
	hist -= 0.25 * mini(6, lies_of(n))
	if by_name(n).human: hist -= 1.3 * caught_lies()
	var play: float = 0.3 * match_wins(n) + (0.4 if S.fin.edge == n else 0.0)
	var speech := 0.0
	var sp = S.fin.speech.get(n)
	if sp != null:
		var a: String = arc(J) if not J.human else "honest"
		var good: Array = []
		for pt in sp.pts:
			var k: String = pt.k
			if k.begins_with("appeal:"):
				if k.substr(7) == J.name: speech += 0.8 if pt.ok else -2.0
				continue
			var w: float = JW[a].get(k, 0.7)
			if pt.ok: good.append(w)
			else: speech -= 1.8 * w
		good.sort()
		good.reverse()
		for i in good.size(): speech += good[i] * (0.55 if i < 2 else 0.1)
	return {"hist": hist, "play": play, "speech": speech, "total": hist + play + speech}
func juror_score(J: Dictionary, n: String) -> float:
	return float(juror_parts(J, n).total)

func _fin_bot_speeches() -> void:
	for n in finalists():
		var p := by_name(n)
		if p.human: continue
		var facts := case_facts(n)
		var said: Array = []
		for k in ["wins", "loyal", "survivor", "duel", "attack", "underdog", "strategy", "honest"]:
			if facts[k] and said.size() < 3: said.append(CASE_SAY[k])
		var txt := " ".join(said)
		fin_speak(n, txt)
		if not FAST:
			for l in said: post(n, l)

func _fin_votes() -> void:
	var F: Dictionary = S.fin
	var fl := finalists()
	var tally := {}
	for n in fl: tally[n] = 0
	for J in jury():
		var v := ""
		if J.human:
			v = String(S.get("mark_jury", ""))
			if not fl.has(v): v = ""
		if v == "":
			var best := -1e9
			for n in fl:
				if n == J.name: continue
				var sc := juror_score(J, n)
				if sc > best + 0.0001 or (absf(sc - best) <= 0.0001 and n == F.edge): best = sc; v = n
		F.votes[J.name] = v
		tally[v] = int(tally.get(v, 0)) + 1
	if F.edge != "": tally[F.edge] = int(tally.get(F.edge, 0)) + 1
	var w := ""
	var wv := -1
	for n in fl:
		if int(tally[n]) > wv or (int(tally[n]) == wv and n == F.edge): wv = tally[n]; w = n
	F["tally"] = tally
	F.winner = w
	S.champ = w
	for n in fl:
		if n != w:
			var Lr := by_name(n)
			Lr.out = S.day; Lr.elimBy = w; Lr.gone = 1
			S.hist.elim.append({"name": n, "d": S.day, "why": "lost the jury vote to %s" % w})
	for J in jury():
		var v2: String = F.votes[J.name]
		if not FAST: reveal(J.name, ("You vote for %s." % ("yourself" if v2 == "Mark" else v2)) if J.human else "%s votes for %s." % [J.name, "you" if v2 == "Mark" else v2])
	if not FAST:
		post("House", "The jury has voted. %s wins, %s." % [w, ", ".join(fl.map(func(n): return "%s %d" % [n, int(tally[n])]))])

func sim_final() -> void:
	if S.finDone or alive().size() < 2: return
	var f := FAST
	FAST = true
	final_start()
	var g := 0
	while S.fin.phase != "vote" and g < 10:
		g += 1
		if S.cg != null and not S.cg.done and S.cg.v8 != "": cage_v8_sim()
		if S.cg != null and not S.cg.done:
			if S.cg.first == "":
				S.cg.first = S.cg.a if bot_first(by_name(S.cg.a), S.cg) else S.cg.b
				S.cg.turn = S.cg.first
			while not S.cg.done:
				cage_round(bot_take_c(S.cg, by_name(S.cg.turn)), bot_block_c(S.cg, by_name(other(S.cg, S.cg.turn))))
		if S.fin.phase == "speech" and finalists().has("Mark"):
			S.fin.phase = "vote"; _fin_votes(); break
		after_final()
	FAST = f
	S.finDone = true
	S.cg = null


# ================= SPECTATOR MODE =================
## After Mark is out he can keep watching the season to its end: free time in the house (walk about in first person
## or fly a free camera and listen in on the groups), each match narrated move by move with the table updating as
## it goes, the cage duels played out live, and the finale with Mark on the jury. Fast-forward runs the clock at 2x
## or 4x; Skip jumps to the next match.
var SPECT := false
func spect_can() -> bool:
	return S.get("end") != null and S.end.kind in ["out", "exile"] and alive().size() >= 2 and not S.finDone

func spect_start() -> void:
	SPECT = true
	var m := me()
	m.gone = 1; m.exiled = 0
	S["spect"] = {"cam": "fp", "speed": 1}
	S.end = null
	for n in S.chq: if not by_name(n).human: choose_door(by_name(n), bot_door(by_name(n)))
	S.chq = []
	_spect_after_day()

func spect_speed(x: int) -> void:
	S.spect.speed = x
	Engine.time_scale = float(x)
	changed.emit()

func spect_cam(c: String) -> void:
	S.spect.cam = c
	changed.emit()

func spect_house() -> void:
	S.stage = "spect_house"
	Mind.groups(self)
	host(["Day %d. Free time in the house." % S.day])
	_done()

## the day's match, narrated: every bot move becomes a line on the table with the props as they were at that moment
func spect_match() -> void:
	S.chq = []
	for p in alive():
		p.lastPay = 0; p.spent = 0; p.before = p.pieces
	var k := match_of(S.day)
	reveals.clear(); reveal_cur = null
	var f := FAST
	FAST = false
	sim_v8(k)
	FAST = f
	S.stage = "v8" if TG.has(k) else k
	var r: Array = ranked()
	var top: Array = alive().duplicate()
	top.sort_custom(func(a, b): return int(a.lastPay) > int(b.lastPay))
	reveal("", "%s is over. %s." % [MATCHES[k].name, ", ".join(top.slice(0, 4).map(func(p): return "%s %+d" % [p.name, int(p.lastPay)]))])
	host(MATCHES[k].name + ".")
	S.spect["phase"] = "match"
	_done()

func spect_sundown() -> void:
	reveals.clear(); reveal_cur = null
	bot_house()
	day_politics()
	pact_expire()
	var al := ranked()
	var zero: Array = al.filter(func(p): return p.pieces <= 0)
	if zero.size() >= al.size(): zero = zero.slice(1)
	S.cg = new_cage(false)
	S.stage = "sundown"
	S.spect["phase"] = "cage"
	if zero.size():
		for p in zero: eliminate(p, "reached 0 Pieces", "")
		S.cg.done = true
	else:
		var Q := cage_setup()
		S.cg.a = Q.low.name; S.cg.cands = Q.cands
		cage_pick(_bot_pick(Q.low, Q.cands), true)
		if S.cg.v8 == "":
			S.cg.first = Q.low.name if bot_first(Q.low, S.cg) else S.cg.b
			S.cg.turn = S.cg.first
	for n in S.chq: choose_door(by_name(n), bot_door(by_name(n)))
	S.chq = []
	host(["Sundown.", "The cage is waiting."])
	_done()

func _spect_after_day() -> void:
	exile_bots_play()
	Mind.twist_tick(self)
	day_summary()
	if alive().size() <= 1 or S.day >= DAYS:
		if alive().size() >= 2 and not S.finDone: return final_start()
		S.end = {"kind": "spectated"}
		return ending()
	S.day += 1
	if S.day == 5 and not S.exileClosed: do_return()
	spect_house()

## Continue: house -> match -> cage -> next day
func spect_next() -> void:
	var st: String = S.stage
	if st == "spect_house": return spect_match()
	if MATCHES.has(st) or st == "v8": return spect_sundown()
	if st == "sundown":
		if S.cg != null:
			if S.cg.v8 != "" and not S.cg.done and S.cg.b != "": cage_v8_sim()
			while not S.cg.done:
				cage_round(bot_take_c(S.cg, by_name(S.cg.turn)), bot_block_c(S.cg, by_name(other(S.cg, S.cg.turn))))
			for n in S.chq: choose_door(by_name(n), bot_door(by_name(n)))
			S.chq = []
		S.cg = null
		return _spect_after_day()

## Skip to the next match: whatever is playing finishes at once and the next match begins
func spect_skip() -> void:
	reveals.clear(); reveal_cur = null
	skip_host()
	var st: String = S.stage
	if st == "spect_house": return spect_match()
	var d0: int = S.day
	var g := 0
	while S.stage != "spect_house" and S.stage != "final" and S.stage != "ending" and g < 6:
		g += 1
		spect_next()
		reveals.clear(); reveal_cur = null
	if S.stage == "spect_house" and S.day != d0: spect_match()

func spect_stop() -> void:
	SPECT = false
	Engine.time_scale = 1.0

# ================= ENDINGS =================
func winner() -> Dictionary:
	if S.champ != "": return by_name(S.champ)
	var r := ranked()
	return r[0] if r.size() else {}
func ending() -> void:
	S.stage = "ending"
	if SPECT: spect_stop()
	var W := winner()
	var fin: bool = S.end.kind == "season" or S.end.kind == "spectated"
	if fin and not W.is_empty():
		host(["The season is over.", "%s wins %s." % [("Mark, you" if W.human else W.name), TITLE]])
	else:
		host("The door closes.")
	_done()

func ending_text() -> Dictionary:
	var E: Dictionary = S.end
	var W := winner()
	var fin: bool = E.kind == "season" or E.kind == "spectated"
	var win: bool = fin and not W.is_empty() and W.human
	var head := ""
	var sub := ""
	if E.kind == "out":
		head = "You walked through the blue door"
		sub = "Eliminated on day %d: you %s. %d players remain." % [E.day, E.why, alive().size()]
	elif E.kind == "exile":
		head = "The Exile Area closes"
		sub = "Another exile returned instead of you. %d players remain." % alive().size()
	elif win:
		head = "You win %s" % TITLE
		sub = "Champion after %d days with %d Pieces." % [mini(S.day, DAYS), W.pieces]
	else:
		head = "%s wins %s" % [W.name, TITLE]
		sub = "%s outlasted everyone with %d Pieces." % [W.name, W.pieces]
	return {"head": head, "sub": sub, "fin": fin, "win": win}

# ================= in-house conversation =================
const GREET := {"honest": ["Morning, Mark.", "Mark. Good to see you still here.", "Hello, Mark. Sleep well?", "Mark. Got a minute?", "Hey. What is on your mind?", "Mark. Let us talk plainly."],
	"schemer": ["Mark. Just the person I wanted to see.", "Ah, Mark. Shall we talk?", "Mark. You look like someone with a plan.", "There you are. I was hoping you would come by.", "Mark. Keep your voice down.", "Well, well. Mark."],
	"aggressive": ["Mark.", "What do you want, Mark.", "Make it quick, Mark.", "You again.", "Talk. I am busy.", "Say it, Mark."],
	"cautious": ["Oh, hi Mark.", "Hello Mark. Is everything all right?", "Mark. Quiet day, I hope.", "Oh. Mark. You startled me.", "Hi. Is it safe to talk here?", "Mark. I was just thinking about you."]}
func chat(name: String, topic: String) -> String:
	var p := by_name(name)
	if p.is_empty(): return ""
	var k := int(S.chat.get(name + topic, 0))
	S.chat[name + topic] = k + 1
	match topic:
		"greet":
			var a0 := arc(p)
			var mp := int(me().pieces)
			var top := true
			for o in alive():
				if not o.human and int(o.pieces) > mp: top = false
			var pool: Array = []
			if trust_of(p, "Mark") <= -2: pool.append({"honest": "Mark. I have not forgotten.", "schemer": "Mark. I remember everything, you know.", "aggressive": "You have some nerve, Mark.", "cautious": "Mark. I am still upset with you."}[a0])
			if pacted(name, "Mark"): pool.append({"honest": "Partner. Still with me?", "schemer": "My favourite partner.", "aggressive": "Partner. Do not make me regret it.", "cautious": "Good to see you, partner."}[a0])
			if top and S.day >= 2: pool.append({"honest": "You are leading, Mark. People notice.", "schemer": "Top of the board. That makes you a target, Mark.", "aggressive": "Enjoy the top spot while it lasts.", "cautious": "You are doing well. Please be careful."}[a0])
			if mp <= 2: pool.append({"honest": "You look worried, Mark. %d Pieces is not nothing." % mp, "schemer": "Only %d Pieces? I could help with that, for a price." % mp, "aggressive": "%d Pieces. You will be in the cage soon." % mp, "cautious": "Oh, Mark. %d Pieces. I am sorry." % mp}[a0])
			if S.day >= 3: pool.append({"honest": "Day %d. Fewer of us every morning." % S.day, "schemer": "Day %d, and you are still here. Interesting." % S.day, "aggressive": "Day %d. Still in my way." % S.day, "cautious": "Day %d already. I barely slept." % S.day}[a0])
			var g: Array = GREET[a0]
			for j in g.size(): pool.append(g[(k + S.day + _h(name) + j) % g.size()])
			var said_n: Dictionary = S.get("said", {}).get(name, {})
			for c in pool:
				if not said_n.has(c): return c
			return pool[0]
		"how":
			return remark(p, k + 1)
		"trust":
			var best_n := ""; var worst_n := ""; var bv := -99; var wv := 99
			for o in alive():
				if o.name == name: continue
				var t := trust_of(p, o.name)
				if t > bv: bv = t; best_n = o.name
				if t < wv: wv = t; worst_n = o.name
			var tm := trust_of(p, "Mark")
			var a := "You, if I am honest." if tm >= 2 else ("%s, more than most." % best_n if bv > 0 else "Nobody yet. It is early.")
			var b := (" I would keep an eye on %s." % worst_n) if wv < 0 else ""
			if tm <= -2: a = "Not you, Mark."
			return a + b
		"match":
			var lst = S.hist.last.get(name, null)
			if lst == null: return "Ask me after a match."
			return "I finished %d of %d in %s." % [lst.rank, lst.n, lst.m]
	return ""

# ---------- test hook: plays your default move for the current step ----------
## With NAIVE on, Mark plays plainly: accepts every pact, never accuses, always takes 2 in the cage, bids a flat share,
## packs only legal goods and waves every case through. With NAIVE off he plays the strong line (used for screenshots).
func auto_step() -> String:
	var st: String = S.stage
	if st == "lobby": start_match(); return "match"
	if st == "house":
		if vault_open_day(S.day) and S.vault == null and not me().out:
			vault_try(vault_code()); return "vault"
		if S.vault != null and S.vault.state == "open":
			vault_take(true); return "vault-take"
		if S.hd != null and S.hd.state == "open" and S.hd.from != "":
			house_deal("accept"); return "deal"
		sundown_start(); return "sundown"
	if st == "v8":
		var vs: Dictionary = S.m.st
		if vs.over:
			if S.m.get("cage", 0): cage_leave(); return "cage-leave"
			if S.m.get("exile", 0): exile_leave(); return "exile-leave"
			house(); return "house"
		var VE = TG.E(S.m.kind)
		var vm: Array = VE.moves(vs, _mi())
		# the naive player takes a middling legal move without looking ahead
		v8_act(str(vm[vm.size() / 2].id) if NAIVE else VE.bot(vs, _mi()))
		return "v8"
	if st == "final" and S.get("fin") != null and S.fin.phase in ["speech", "vote"]:
		if S.fin.phase == "speech":
			if NAIVE: fin_speak("Mark", "I deserve this.")
			else:
				var f := case_facts("Mark")
				var said: Array = []
				for k in f:
					if f[k] and k != "attack": said.append(CASE_SAY[k])
				for p in jury():
					if trust_of(p, "Mark") >= 1 and _betrayals("Mark", p.name) == 0: said.append("%s, I always had your back." % p.name); break
				if f.attack: said.append(CASE_SAY.attack)
				fin_speak("Mark", " ".join(said))
		after_final(); return "jury"
	if st == "sundown" or st == "final":
		var C: Dictionary = S.cg
		if C.zero.size() or C.done:
			if st == "final": after_final()
			else: after_sundown()
			return "after"
		if C.b == "": cage_pick(C.cands[0]); return "pick"
		if C.first == "" and C.v8 == "": cage_order("me" if (NAIVE or best(C.stones, C.tw)) else "them"); return "order"
		if by_name(C.turn).human:
			var t := best(C.stones, C.tw)
			if NAIVE and C.stones > 8: t = 2
			if t == 0: t = 1
			cage_me(t if takes_ok(C).has(t) else takes_ok(C)[0]); return "take"
		if by_name(other(C, C.turn)).human:
			var b := blocks_ok(C, "Mark")
			var bb := best(C.stones, C.tw)
			if NAIVE:
				var tk: Array = C.takes.get(C.turn, [])
				bb = tk.back() if tk.size() else 2
			cage_me(bb if b.has(bb) else b[0]); return "block"
		cage_round(bot_take_c(C, by_name(C.turn)), bot_block_c(C, by_name(other(C, C.turn)))); _done(); return "bots"
	if st == "choice":
		var p := by_name(S.ch.name)
		if p.human and S.ch.door == "": pick_door(auto_door); return "door"
		choice_next(); return "next"
	if st == "exile":
		if S.xg.done: exile_end(); return "exile-end"
		exile_guess(consistent(S.xg.hist, "fwd", false)); return "guess"
	if st == "ret": ret_continue(); return "ret"
	if st == "night":
		var nt: Dictionary = S.nt
		if not NAIVE and not int(nt.spied): night_listen(); return "listen"
		if not NAIVE and nt.met == "" and nt.invite != "":
			nt.met = nt.invite
			Talk.ask(self, nt.invite, "secret"); return "secret"
		if not nt.conf: mark_confess(CONF_MARK[S.day % CONF_MARK.size()]); return "conf"
		night_sleep(); return "sleep"
	return "idle"

# ================= online matches: the host runs the engine, remote humans send move ids, clients mirror the state =================
func _net() -> Node: return get_tree().root.get_node_or_null("Net") if is_inside_tree() else null
## host: is this player a remote human on another machine (so a prison or final duel must be played live, not simulated)
func is_remote(p: Dictionary) -> bool:
	if p.is_empty() or not net_host(): return false
	for peer in _net().roster:
		if int(peer) != 1 and _net().seat_of(int(peer)) == int(p.i): return true
	return false
func net_client() -> bool:
	var n := _net()
	return n != null and n.up and not n.is_host
func net_host() -> bool:
	var n := _net()
	return n != null and n.up and n.is_host and n.roster.size() > 1
## the UI calls this once when it creates the Net node
func net_hook(n: Node) -> void:
	n.match_in.connect(func(kind, mp, st):
		var m := {"kind": kind, "mp": mp, "st": st, "paid": 0, "log": [], "pend": {}, "sel": []}
		S.m = m
		S.stage = "v8"
		v8_feed = []; v8_who = []; v8_busy = false
		st["hum"] = _mi()
		snd("phase")
		changed.emit()
		_done())
	n.state_in.connect(func(st, lg):
		if S.m == null: return
		var hum: int = _mi()
		S.m.st = st
		st["hum"] = hum
		S.m.log = lg
		S.m.pend = {}
		S.m.sel = []
		if lg.size() > 0: v8_feed = lg.slice(-6).map(func(x): return str(x))
		snd(_v8_sound(" ".join(lg.slice(-2).map(func(x): return str(x)))) if lg.size() > 0 else "stone")
		changed.emit()
		_done())
	n.res_in.connect(_net_res_in)
	n.move_in.connect(net_move)
	n.flow_in.connect(_net_flow_in)

## client: book the payout the host sent, so pieces, reactions and the host line match on every screen
func _net_res_in(P: Dictionary) -> void:
	if S.m == null or S.m.paid: return
	S.m.paid = 1
	var E = TG.E(S.m.kind)
	if P.get("cage", 0):
		# prison or final duel: the host settles the season, the client shows the end of the table
		v8_end.emit(P.rows[0].name, P.rows.slice(1).map(func(r): return r.name))
		dealer_cue("end")
		snd("phase")
		host("%s is over. %s takes the round." % [E.TITLE, P.rows[0].name])
		changed.emit()
		return
	S.m["res"] = P
	pay_match(P, E.TITLE)
	var hm: int = S.m.mp[int(S.m.st.get("hum", -1))] if int(S.m.st.get("hum", -1)) >= 0 else -1
	var mine := -1
	for k in P.rows.size():
		if hm >= 0 and S.players[hm].name == P.rows[k].name: mine = k
	v8_end.emit(P.rows[0].name, P.rows.slice(1).map(func(r): return r.name))
	dealer_cue("end")
	snd("sting_win" if mine == 0 else ("sting_elim" if mine > 0 else "phase"))
	host("%s is over. %s wins the table." % [E.TITLE, P.rows[0].name])
	changed.emit()

## host: tell every client about a rules line or prep clock change so all see and hear the same moment
func net_flow(ev: String, a: int = 0) -> void:
	var n := _net()
	if n != null and n.is_host: n.push_flow(ev, a)
## client: mirror the host moment (the host drives the pacing, the client only shows it)
func _net_flow_in(ev: String, a: int) -> void:
	if ev == "pc":
		_net_pc_in(a)
		return
	if ev == "cd_lobby" or ev == "cd_gate":
		var k := ev.substr(3)
		if cd_kind == "" or cd_kind == k:
			if cd_kind == "": cd_left_said = {}
			cd_kind = k; cd_t = float(a)
			changed.emit()
		return
	if ev == "elim":
		# the host decides eliminations: a client that has not reached this one yet books it now
		if a >= 0 and a < S.players.size() and not S.players[a].out:
			eliminate(S.players[a], "is eliminated", "the host")
		return
	if ev == "door":
		# the host decides each exile or blue door: a client that has not booked it yet does so now
		var dp: int = a / 2
		if dp >= 0 and dp < S.players.size():
			var q: Dictionary = S.players[dp]
			if not q.exiled and not q.gone:
				choose_door(q, "red" if a % 2 == 1 else "blue")
		return
	if S.m == null: return
	match ev:
		"intro":
			var E = TG.E(S.m.kind)
			intro_lines = []
			intro_lines.append_array(HostLines.intro(E))
			intro_on = true
			intro_i = clampi(a, 0, intro_lines.size() - 1)
			skip_host(); host_q.clear()
			host(str(intro_lines[intro_i]))
			intro_line.emit(intro_i, intro_lines.size())
		"intro_end":
			intro_on = false
			skip_host()
			intro_line.emit(-1, 0)
		"prep":
			prep_on = true
			cd_kind = "prep"; cd_t = float(a); cd_left_said = {}
			host("You have %d minutes. Use them to talk, to make deals and alliances." % int(a / 60))
		"prep_end":
			prep_on = false
			cd_kind = ""
			host("Preparation is over. Take your seats.")
	changed.emit()

## host: a remote human chose a move id; accept it only if it is legal for that seat right now
func net_move(peer: int, id: String) -> void:
	var M = S.m
	if M == null or S.stage != "v8" or M.st.over: return
	var pi: int = _net().seat_of(peer)
	var k: int = (M.mp as Array).find(pi)
	if k < 0 or not (M.get("rem", []) as Array).has(k): return
	var E = TG.E(M.kind)
	if not E.turn(M.st).has(k) or M.pend.has(k): return
	var ok := false
	for m in E.moves(M.st, k):
		if m.id == id: ok = true; break
	if not ok: return
	M.pend[k] = id
	net_wait_tok += 1
	_v8_run()
var net_wait_tok := 0
## a remote human who does not answer in time is played by the bot, so the table never stalls
func net_deadline(M, E, st: Dictionary, wait: Array) -> void:
	net_wait_tok += 1
	var tok := net_wait_tok
	var sec := 90.0
	for k in wait:
		if E.has_method("decision_sec"):
			var d := float(E.decision_sec(st, k))
			if d > 0.0: sec = minf(sec, d)
	await get_tree().create_timer(sec + 3.0).timeout
	if tok != net_wait_tok or S.m != M or st.over: return
	for k in wait:
		if not M.pend.has(k): M.pend[k] = E.on_timeout(st, k) if E.has_method("on_timeout") else E.bot(st, k)
	_v8_run()

# ================= v8 TABLE GAMES (recreated matches, see scripts/v8) =================
func _mi() -> int:
	if S.m == null: return -1
	if net_client():
		var me: int = _net().my_seat()
		for k in (S.m.mp as Array).size():
			if int(S.m.mp[k]) == me: return k
		return -1
	for k in (S.m.mp as Array).size():
		if S.players[S.m.mp[k]].human: return k
	return -1

func _mp_names() -> Array:
	var mp: Array = []
	for p in alive(): mp.append(p.i)
	return mp

func v8_seed() -> int: return int(S.base) * 41 + S.day * 29
func v8_new(kind: String, mp_in: Array = []) -> Dictionary:
	var mp: Array = mp_in if not mp_in.is_empty() else _mp_names()
	var E = TG.E(kind)
	var st: Dictionary = E.create(mp.map(func(i): return S.players[i].name), v8_seed())
	var m := {"kind": kind, "mp": mp, "st": st, "paid": 0, "log": [], "pend": {}, "sel": []}
	for k in mp.size():
		if S.players[mp[k]].human and not S.players[mp[k]].out: st["hum"] = k
	return m
func v8_start(kind: String, mp_in: Array = []) -> void:
	S.m = v8_new(kind, mp_in)
	if net_host():
		var rem: Array = []
		for peer in _net().roster:
			var pk: int = (S.m.mp as Array).find(_net().seat_of(int(peer)))
			if int(peer) != 1 and pk >= 0: rem.append(pk)
		S.m["rem"] = rem
		_net().push_match(kind, S.m.mp, S.m.st)
	S.stage = "v8"
	v8_feed = []
	v8_who = []
	v8_busy = false
	snd("phase")
	if AUTO or FAST:
		host(TG.E(kind).INTRO)
		_v8_run()
	else:
		intro_start(kind)
		dealer_cue("open")
	_done()

# ---- rules intro: the host is shown close up and explains the game line by line; Next, Back, Replay and Skip ----
var intro_on := false
var intro_i := 0
var intro_lines: Array = []
var intro_gap := 0.0
func intro_start(kind: String) -> void:
	var E = TG.E(kind)
	intro_lines = []
	intro_lines.append_array(HostLines.intro(E))
	intro_on = true
	intro_i = 0
	_intro_say()
func _intro_say() -> void:
	skip_host()
	host_q.clear()
	host(str(intro_lines[intro_i]))
	intro_gap = 2.2
	intro_line.emit(intro_i, intro_lines.size())
	net_flow("intro", intro_i)
func intro_move(d: int) -> void:
	if not intro_on or net_client(): return
	intro_i += d
	if intro_i >= intro_lines.size(): intro_end(); return
	intro_i = maxi(0, intro_i)
	_intro_say()
func intro_end() -> void:
	if not intro_on or net_client(): return
	intro_on = false
	net_flow("intro_end")
	skip_host()
	intro_line.emit(-1, 0)
	if S.m != null and S.stage == "v8":
		if AUTO or FAST: _v8_run()
		else: demo_start()
	_done()

# ---- dealer demonstration: after the host, the camera is on the table and the dealer shows the flow before the prep clock ----
signal demo_line(i: int, n: int)
var demo_on := false
var demo_i := 0
var demo_t := 0.0
const DEMO := [["Now watch the table. I will show you how a round goes.", "tap", 4.5],
	["First I set out the pieces and the board in front of you.", "card", 5.0],
	["Each player then makes a move in turn. Your options appear on your phone.", "chip", 5.5],
	["When everyone has moved, I reveal the result.", "reveal", 5.0],
	["Ask me anything. Click me and speak, and I will explain in simple words.", "tap", 5.5]]
func _unhandled_key_input(ev: InputEvent) -> void:
	if demo_on and ev.is_pressed() and (ev.keycode == KEY_SPACE or ev.keycode == KEY_ENTER): demo_end()
func demo_start() -> void:
	demo_on = true
	demo_i = -1
	demo_step()
func demo_step() -> void:
	demo_i += 1
	if demo_i >= DEMO.size(): demo_end(); return
	var d: Array = DEMO[demo_i]
	dealer_act.emit(str(d[1]))
	spoke.emit("Dealer", str(d[0]))
	demo_t = float(d[2])
	demo_line.emit(demo_i, DEMO.size())
func demo_end() -> void:
	if not demo_on: return
	demo_on = false
	demo_line.emit(-1, 0)
	prep_start()
	_done()

## play every bot turn until the human must choose or the match ends. Tests (AUTO, FAST) run it at once; live play is paced
func _v8_run() -> void:
	if net_client(): return
	if AUTO or FAST: _v8_loop()
	else: _v8_step()

func _v8_loop() -> void:
	var E = TG.E(S.m.kind)
	var st: Dictionary = S.m.st
	var mi := _mi()
	var guard := 0
	while not st.over and guard < 4000:
		guard += 1
		var who: Array = E.turn(st)
		var mv := {}
		var wait := false
		for i in who:
			if i == mi and not SPECT:
				if S.m.pend.has(i): mv[i] = S.m.pend[i]
				else: wait = true
			else: mv[i] = E.bot(st, i)
		if wait: break
		S.m.pend = {}
		var ev: Array = E.apply(st, mv)
		if not ev.is_empty():
			var sk := _v8_sound(" ".join(ev.map(func(x): return str(x))))
			snd(sk)
			dealer_cue(sk)
		for l in ev: S.m.log.append(l)
		if (S.m.log as Array).size() > 10: S.m.log = (S.m.log as Array).slice(-10)
	if st.over: v8_results()

## human pacing: who is choosing now (names), whether a bot is still thinking, and the move feed
signal v8_move(who: String, text: String)
signal v8_think(who: Array, sec: float)
signal v8_end(winner: String, losers: Array)
var v8_who: Array = []
var v8_busy := false
var v8_feed: Array = []

## seconds a bot thinks: grows with the number of options, varies by personality and now and then hesitates (never random)
func _v8_think(E, st: Dictionary, i: int, nm: String, round_no: int) -> float:
	var n := 2
	var mv: Array = E.moves(st, i)
	n = maxi(2, mv.size())
	var base := 1.3 + 0.55 * log(float(n)) / log(2.0)
	base = minf(base, 5.5)
	var pers := 0.8 + float(hash([nm, "pace"]) % 50) / 100.0
	var pk := _v8_pers(nm)
	if pk == 0: pers *= 1.25
	elif pk == 1: pers *= 0.85
	var hes := 2.2 if hash([nm, round_no, "hes"]) % 7 == 0 else 0.0
	return clampf(base * pers + hes, 1.0, 3.0)

## personality from the name: 0 cautious (slower), 1 bold (quicker, sometimes slips), 2 chatty
func _v8_pers(nm: String) -> int:
	return hash([nm, "pers"]) % 3
const V8_CHAT := ["Interesting.", "Let us see.", "I thought so.", "Hm. Not what I expected.", "Fair enough.", "That will do."]
## live play only: a bold bot now and then plays a legal but plain move instead of its best (hash decides, never random)
func _v8_slip(E, st: Dictionary, i: int, nm: String, turn_no: int, steps: int) -> String:
	var best: String = E.bot(st, i)
	if _v8_pers(nm) != 1 or steps < 4 or hash([nm, turn_no, steps, "slip"]) % 25 != 0: return best
	var mv: Array = E.moves(st, i)
	if mv.size() < 4: return best
	return str(mv[hash([nm, steps, "pick"]) % mv.size()].id)

func _v8_step() -> void:
	var M = S.m
	if M == null or S.stage != "v8" or v8_busy or intro_on: return
	var E = TG.E(M.kind)
	var st: Dictionary = M.st
	if st.over:
		v8_who = []
		v8_results()
		return
	var mi := _mi()
	var who: Array = E.turn(st)
	var bots: Array = []
	var human_wait := false
	var rem: Array = M.get("rem", [])
	var rem_wait: Array = []
	for i in who:
		if i == mi and not SPECT:
			if not M.pend.has(i): human_wait = true
		elif rem.has(i):
			if not M.pend.has(i): rem_wait.append(i)
		else: bots.append(i)
	v8_who = who.map(func(i): return S.players[M.mp[i]].name)
	if human_wait or not rem_wait.is_empty():
		M["bot_run"] = 0
		changed.emit()
		if not rem_wait.is_empty(): net_deadline(M, E, st, rem_wait)
		return
	# bots think; with several at once the slowest one sets the pace
	var sec := 0.0
	var turn_no: int = int(st.get("turns", st.get("round", 0)))
	for i in bots: sec = maxf(sec, _v8_think(E, st, i, S.players[M.mp[i]].name, turn_no))
	# long matches speed up so a human is never waiting an hour: full pace for the first 40 steps, then shorter
	M["steps"] = int(M.get("steps", 0)) + 1
	var f := clampf(40.0 / float(maxi(40, int(M.steps))), 0.7, 1.0)
	# A10: several bot turns in a row speed up (full pace for the first two, then quick), so the wait between human turns stays short
	var run: int = int(M.get("bot_run", 0))
	M["bot_run"] = run + 1
	var rf := 1.0 if run < 2 else (0.5 if run < 5 else 0.25)
	sec = clampf(sec * f * rf, 0.5, 3.0)
	if bots.is_empty(): sec = 0.8
	v8_busy = true
	if not bots.is_empty() and sec >= 1.5: v8_think.emit(bots.map(func(i): return S.players[M.mp[i]].name), sec)
	changed.emit()
	await get_tree().create_timer(sec).timeout
	v8_busy = false
	if S.m != M or S.stage != "v8" or st.over: return
	var mv := {}
	for i in who:
		if (i == mi and not SPECT) or rem.has(i):
			if M.pend.has(i): mv[i] = M.pend[i]
		else: mv[i] = _v8_slip(E, st, i, S.players[M.mp[i]].name, turn_no, int(M.get("steps", 0)))
	if mv.size() < who.size():
		_v8_step()
		return
	M.pend = {}
	var ev: Array = E.apply(st, mv)
	if net_host(): _net().push_state(st, M.log + ev)
	var actors: Array = who.map(func(i): return S.players[M.mp[i]].name)
	if not ev.is_empty():
		var txt := " ".join(ev.map(func(x): return str(x)))
		var sk := _v8_sound(txt)
		snd(sk)
		dealer_cue(sk)
		for l in ev: M.log.append(l)
		for l in ev: v8_feed.append(str(l))
		if v8_feed.size() > 6: v8_feed = v8_feed.slice(-6)
		v8_move.emit(", ".join(actors) if actors.size() <= 2 else "", txt)
		if (M.log as Array).size() > 10: M.log = (M.log as Array).slice(-10)
	else:
		v8_move.emit(", ".join(actors) if actors.size() <= 2 else "", "")
	for nm in actors:
		if _v8_pers(nm) == 2 and not ev.is_empty() and hash([nm, int(M.get("steps", 0)), "chat"]) % 4 == 0:
			say_free(nm, tr(V8_CHAT[hash([nm, int(M.get("steps", 0)), "line"]) % V8_CHAT.size()]))
	changed.emit()
	# a short beat so the result of one move can be read before the next player acts
	await get_tree().create_timer(1.0 if run < 2 else 0.35).timeout
	if S.m != M or S.stage != "v8": return
	_v8_step()

## the dealer at the table: a gesture for every event and a short line now and then (never in tests)
const DEALER_LINES := {"open": ["Take your seats. The table is set.", "Hands on the table. We begin."], "card": ["Cards are out.", "Cards are dealt."], "chip": ["Bids are in.", "All bets are placed."], "coin": ["The count is updated."], "reveal": ["Reveal.", "Show them."], "stone": ["Next move.", "Your turn."], "end": ["That is the match. Thank you."]}
var dealer_t := 0
var dealer_n := 0
## ---- ask the dealer (voice): simple answers from the live match's rules and state ----
func dealer_answer(text: String) -> String:
	if S.m == null: return ""
	var E = TG.E(S.m.kind)
	var st: Dictionary = S.m.st
	var t := text.to_lower()
	var mi := _mi()
	var R: Array = HostLines.clean(E.RULES)
	var has := func(ws: Array) -> bool:
		for w in ws:
			if t.contains(w): return true
		return false
	if has.call(["now", "can i", "my move", "my turn", "what do i do", "should i", "next"]):
		if st.over: return "The game is over. Wait for the results."
		var who: Array = E.turn(st)
		if mi >= 0 and who.has(mi):
			var ms: Array = E.moves(st, mi)
			var firsts: Array = []
			for m in ms:
				var f := str(m.parts[0]) if (m.parts as Array).size() > 0 else str(m.id)
				if not firsts.has(f): firsts.append(f)
				if firsts.size() >= 4: break
			return "It is your move. Use the buttons on your phone. You can choose: %s." % ", ".join(firsts)
		return "It is not your move yet. Watch the table, and your buttons will light up when it is your turn. Meanwhile ask me about the rules, or press P to trade Pieces."
	if has.call(["score", "rank", "winning", "leading", "ahead", "how am i"]):
		var rk: Array = E.ranking(st)
		if rk.size() > 0 and mi >= 0:
			var pos := rk.find(mi)
			if pos < 0: pos = rk.find(str(mi))
			if pos >= 0: return "Right now you are number %d of %d. %s" % [pos + 1, rk.size(), E.seat_info(st, mi)]
		return "I cannot rank the table yet. Keep playing."
	if has.call(["goal", "win", "objective", "aim", "point of"]):
		return str((E.INTRO as Array)[(E.INTRO as Array).size() - 1])
	if has.call(["pieces", "prize"]):
		return "The winner of a table gets Pieces. You can also trade Pieces with other players. Press P."
	var best := 0
	var bi := 0
	var qw := t.split(" ", false)
	for i in R.size():
		var sc := 0
		var pl := str(R[i]).to_lower()
		for w in qw:
			if w.length() > 3 and pl.contains(w): sc += 1
		if sc > best:
			best = sc
			bi = i
	if has.call(["how do i play", "how to play", "explain", "rules", "how does", "repeat", "again"]) or best == 0:
		var intro: Array = E.INTRO
		return "%s %s" % [str(intro[intro.size() - 1]), _sentences(str(R[0]), 160)]
	return _sentences(str(R[bi]), 260)

## whole sentences up to a length, so the dealer never stops mid word
func _sentences(s: String, n: int) -> String:
	var out := ""
	for part in s.split(". ", false):
		var piece: String = part if part.ends_with(".") else part + "."
		if out != "" and out.length() + piece.length() > n: break
		out += ("" if out == "" else " ") + piece
	return out

func dealer_ask(text: String) -> void:
	var a := dealer_answer(text)
	if a == "": return
	dealer_act.emit("tap")
	spoke.emit("Dealer", a)

func dealer_cue(kind: String) -> void:
	if FAST or AUTO: return
	dealer_act.emit(kind)
	var now := Time.get_ticks_msec()
	if kind != "end" and kind != "open" and now - dealer_t < 7000: return
	dealer_t = now
	dealer_n += 1
	var L: Array = DEALER_LINES[kind]
	spoke.emit("Dealer", L[hash([kind, dealer_n]) % L.size()])

## which recorded one-shot fits a line of the match log (cards, chips and coins, a revealed result, else a stone click)
func _v8_sound(t: String) -> String:
	var l := t.to_lower()
	for w in ["bust", "eliminat", "shot", "bang", "wrong", "lost"]:
		if l.contains(w): return "reveal"
	for w in ["card", "deal", "draw", "flip", "hand", "deck"]:
		if l.contains(w): return "card"
	for w in ["bid", "bet", "chip", "pay", "stock", "buy", "sell", "stake"]:
		if l.contains(w): return "chip"
	for w in ["coin", "gem", "piece", "bank", "won"]:
		if l.contains(w): return "coin"
	return "stone"

func v8_results() -> void:
	if S.m.paid: return
	S.m.paid = 1
	var E = TG.E(S.m.kind)
	if S.m.get("exile", 0):
		exile_v8_score(E.ranking(S.m.st))
		dealer_cue("end")
		snd("phase")
		host("%s is over. The exile standings are updated." % E.TITLE)
		return
	if S.m.get("cage", 0):
		var nc := _net()
		if nc != null and nc.is_host: nc.push_res({"cage": 1, "rows": E.ranking(S.m.st)})
		cage_v8_resolve(E.ranking(S.m.st))
		dealer_cue("end")
		snd("phase")
		host("%s is over. %s %s." % [E.TITLE, S.cg.winner, "takes the round" if S.cg.final else "stays"])
		return
	var P: Dictionary = TG.payout_rows(E.ranking(S.m.st), int(S.m.st.n))
	S.m["res"] = P
	pay_match(P, E.TITLE)
	wager_settle(P)
	var nn := _net()
	if nn != null and nn.is_host: nn.push_res(P)
	var mine := -1
	var hm: int = S.m.mp[int(S.m.st.get("hum", -1))] if int(S.m.st.get("hum", -1)) >= 0 else -1
	for k in P.rows.size():
		if hm >= 0 and S.players[hm].name == P.rows[k].name: mine = k
	v8_end.emit(P.rows[0].name, P.rows.slice(1).map(func(r): return r.name))
	dealer_cue("end")
	snd("sting_win" if mine == 0 else ("sting_elim" if mine > 0 else "phase"))
	host("%s is over. %s wins the table." % [E.TITLE, P.rows[0].name])

## the human's choice: either a full move id, or one more step down the click-tree (piece, then square, then wall)
func v8_pick(tok: String) -> void:
	if S.m == null or S.m.st.over: return
	var E = TG.E(S.m.kind)
	var mi := _mi()
	if mi < 0 or not E.turn(S.m.st).has(mi) or v8_busy or S.m.pend.has(mi): return
	var M: Array = E.moves(S.m.st, mi)
	var sel: Array = S.m.sel
	for m in M:
		if m.id == tok: return v8_act(tok)
	var nxt: Array = sel + [tok]
	var hits: Array = M.filter(func(m): return (m.parts as Array).size() >= nxt.size() and (m.parts as Array).slice(0, nxt.size()) == nxt)
	if hits.is_empty():
		# a click on a different first step restarts the choice
		hits = M.filter(func(m): return m.parts[0] == tok)
		nxt = [tok]
		if hits.is_empty(): return
	if hits.size() == 1 and (hits[0].parts as Array).size() == nxt.size(): return v8_act(hits[0].id)
	S.m.sel = nxt
	snd("card")
	changed.emit()
func v8_back() -> void:
	if S.m != null and not (S.m.sel as Array).is_empty(): S.m.sel = (S.m.sel as Array).slice(0, -1); changed.emit()
func v8_act(id: String) -> void:
	var mi := _mi()
	if v8_busy or S.m.pend.has(mi): return
	if net_client():
		S.m.pend[mi] = id
		S.m.sel = []
		_net().send_move(id)
		snd("stone")
		changed.emit()
		return
	S.m.pend[mi] = id
	S.m.sel = []
	snd("stone")
	_v8_run()
	_done()

## spectator / bot-only day: the whole match, narrated move by move with the table as it stood
func sim_v8(kind: String) -> void:
	S.m = v8_new(kind)
	var E = TG.E(kind)
	var st: Dictionary = S.m.st
	st.erase("hum")
	var ev_all: Array = []
	var guard := 0
	while not st.over and guard < 4000:
		guard += 1
		var mv := {}
		for i in E.turn(st): mv[i] = E.bot(st, i)
		var ev: Array = E.apply(st, mv)
		if SPECT and not ev.is_empty(): ev_all.append({"t": " ".join(ev), "m": S.m.duplicate(true)})
	if SPECT:
		var step: float = maxf(1.0, float(ev_all.size()) / 30.0)
		var k := 0.0
		while int(k) < ev_all.size():
			var e: Dictionary = ev_all[int(k)]
			reveals.append({"who": "", "text": e.t, "m": e.m})
			k += step
	var P: Dictionary = TG.payout_rows(E.ranking(st), int(st.n))
	S.m.paid = 1
	S.m["res"] = P
	pay_match(P, E.TITLE)

func v8_decision() -> Dictionary:
	var st: Dictionary = S.m.st
	var mi := _mi()
	var E = TG.E(S.m.kind)
	if st.over or mi < 0 or not E.turn(st).has(mi): return {}
	var sec := 90.0
	var fn := func(): v8_act(E.bot(st, mi))
	if E.has_method("decision_sec"):
		sec = float(E.decision_sec(st, mi))
		if sec <= 0.0: return {}
	if E.has_method("on_timeout"):
		fn = func(): v8_act(E.on_timeout(st, mi))
	return {"key": "v8_%d_%d" % [S.day, hash(str(E.moves(st, mi).size()) + str(st.get("round", 0)) + str(st.get("turns", 0)))], "sec": sec, "fn": fn}
