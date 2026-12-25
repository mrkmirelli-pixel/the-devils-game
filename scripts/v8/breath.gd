## Held Breath: a hidden 600.0-second bank each, 19 rounds, time kept in tenths. Each round everyone holds
## a button through a five-second count; letting go during it sits the round out at no cost. After the
## count, the time held is paid from the bank and the longest hold takes a token. A tie to the tenth gives no
## token. Only the winner is announced: nobody is told anyone's hold or bank. Most tokens wins, ties go
## to more time left.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Held Breath"
const ROUNDS := 19
const BANK := 6000   # tenths of a second
## the press pad: holds in tenths (0 sits out). Fine steps low down, coarser higher up
const STEPS := [0, 5, 10, 15, 20, 25, 30, 40, 50, 60, 70, 80, 90, 100, 120, 150, 180, 210, 250, 300, 350, 400, 500, 600, 750, 900, 1200]
const INTRO := ["Held Breath.", "Six hundred seconds each. Hold the longest and take the round. Everyone pays what they held."]
const RULES := ["Everyone starts with a hidden bank of 600.0 seconds. There are 19 rounds and time counts in tenths.",
	"Each round everyone holds a button through a five-second count. Let go during the count to sit the round out for free.",
	"Keep holding after the count and your time drains from your bank until you let go. The longest hold wins a token; a tie to the tenth wins nothing.",
	"Only the winner is announced. Nobody sees anyone's bank, not even their own, so keep count.",
	"Most tokens wins. A tie goes to more time left. Fewest tokens ranks last."]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "bank": BANK, "wins": 0, "hold": 0, "spent_seen": 0})
	return {"n": names.size(), "players": P, "round": 1, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "seed": seed_v, "last": {}, "hist": []}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return range(int(st.n))

static func moves(st: Dictionary, i: int) -> Array:
	var b: int = int(st.players[i].bank)
	var M: Array = []
	for s in STEPS:
		if s <= b: M.append({"id": str(s), "parts": ["Hold %.1f s" % (s / 10.0) if s > 0 else "Sit out"]})
	# any other tenth: pick hundreds, tens, ones and tenths of seconds in turn (never more than ten buttons a level)
	for v in range(1, b + 1):
		if STEPS.has(v): continue
		var sec: int = v / 10
		M.append({"id": str(v), "parts": ["Exact: %d00 s" % (sec / 100), "%d0 s" % ((sec / 10) % 10), "%d s" % (sec % 10), "and .%d s" % (v % 10)]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var hi := 0
	var who: Array = []
	for i in st.n:
		var h: int = clampi(int(mv[i]), 0, int(st.players[i].bank))
		st.players[i].hold = h
		st.players[i].bank -= h
		if h > hi: hi = h; who = [i]
		elif h == hi and h > 0: who.append(i)
	var L: Array = []
	var win := -1
	if who.size() == 1:
		win = who[0]
		st.players[win].wins += 1
		L.append("Round %d: %s holds longest." % [int(st.round), st.players[win].name])
	else:
		L.append("Round %d: no token this round." % int(st.round))
	st.last = {"win": win, "holds": range(int(st.n)).map(func(k): return int(st.players[k].hold))}
	(st.hist as Array).append(st.last)
	st.round = int(st.round) + 1
	if int(st.round) > ROUNDS: st.over = true
	return L

# ---------- the Genius player ----------
## Plan: the target is enough wins to beat the field. Price the next win from what rivals can afford,
## then bid just over the likely top rival bid, shading by a seat-neutral offset so equal thinkers rarely collide.
## The Genius player sees only what the table sees: who won each round, never holds or banks. It models each
## rival's bank as 600 s minus an even share of spend, with past winners charged more (a win costs about
## the price of that round). It targets just enough tokens to beat the leader, prices the next token at
## what a rival can afford per remaining round, and shades by a seat-neutral offset so twins do not tie.
static func bot(st: Dictionary, i: int) -> String:
	var me: Dictionary = st.players[i]
	var left: int = ROUNDS - int(st.round) + 1
	var b: int = int(me.bank)
	if b <= 0: return "0"
	var played: int = int(st.round) - 1
	var top := 0.0
	var lead := 0
	for j in st.n:
		if j == i: continue
		lead = maxi(lead, int(st.players[j].wins))
		# public estimate of j's bank
		var est: float = float(BANK) - float(played) * 180.0 - float(st.players[j].wins) * 250.0
		est = clampf(est, 0.0, float(BANK))
		top = maxf(top, est / float(maxi(1, left)) * 1.5)
	var need: int = maxi(1, lead + 1 - int(me.wins))
	var can: float = float(b) / float(maxi(1, mini(left, need + 1)))
	var h: int = posmod(hash([int(st.seed), int(st.round), TG.rot(st, i)]), 37)
	var want: float = top + 5.0 + float(h)
	var bid := 0
	if want <= can * 1.15: bid = int(round(want))
	elif left <= need: bid = int(round(can))
	else: bid = 0 if h % 3 != 0 else int(round(minf(can, 40.0 + float(h))))
	return str(clampi(bid, 0, b))

static func score(st: Dictionary, i: int) -> float:
	return float(st.players[i].wins) + 0.0001 * float(st.players[i].bank)
static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n: sc.append(score(st, i))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	return "%d tokens" % int(st.players[i].wins) + (("  |  %.1f s left" % (float(st.players[i].bank) / 10.0)) if st.over else "")

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Round %d of %d" % [mini(int(st.round), ROUNDS), ROUNDS]]
	if me >= 0 and not st.over:
		var hs: Array = (st.hist as Array).map(func(h): return "%.1f" % (float(h.holds[me]) / 10.0))
		info.append("Your holds so far: %s" % (", ".join(hs) if hs.size() else "none"))
	# one lane per player: a name tile on top and a stack of gold token chips rising from the bottom
	# (the timer banks stay hidden until the end, when the lane shows what is left as a bar)
	var lw_: float = minf(0.14, 1.2 / float(st.n) - 0.015)
	for k in st.n:
		var x: float = -0.6 + 1.2 * float(k) / maxf(1.0, float(st.n - 1))
		var won: bool = not (st.last as Dictionary).is_empty() and int(st.last.win) == k
		var lane: String = "#2a5a66" if k != me else "#2f6f86"
		if won: lane = "#7a6a2c"
		C.append({"x": x, "z": -0.17, "w": lw_, "d": 0.56, "h": 0.01, "col": lane, "txt": "", "act": ""})
		C.append({"x": x, "z": -0.39, "w": lw_ * 0.92, "d": 0.07, "h": 0.02, "col": "#d8b45a" if won else ("#7fb3d5" if k == me else "#b8ad98"), "txt": str(st.players[k].name), "act": ""})
		if st.over:
			var fr: float = float(st.players[k].bank) / float(BANK)
			C.append({"x": x, "z": 0.07 - 0.2 * fr, "w": lw_ * 0.5, "d": 0.4 * fr + 0.01, "h": 0.01, "col": "#6fa86a", "txt": "", "act": ""})
		var nw: int = int(st.players[k].wins)
		for t in nw:
			C.append({"x": x + (-0.5 if t % 2 == 0 else 0.5) * lw_ * 0.42, "z": 0.1 - 0.047 * float(t / 2), "w": 0.052, "d": 0.052, "h": 0.04, "col": "#e1b94c", "txt": "", "act": ""})
	if me >= 0 and not st.over:
		# the press pad: tap to choose a hold
		var M: Array = moves(st, me).filter(func(m): return STEPS.has(int(m.id)))   # the table pad has the preset holds only, exact tenths stay on the phone
		C.append({"x": 0.0, "z": 0.37, "w": 1.3, "d": 0.4, "h": 0.01, "col": "#1d3d47", "txt": "", "act": ""})
		for j in M.size():
			C.append({"x": -0.55 + 0.11 * float(j % 11), "z": 0.25 + 0.11 * float(j / 11), "w": 0.1, "d": 0.1, "h": 0.04, "col": "#a3202c", "txt": "%.1f" % (float(M[j].id) / 10.0) if int(M[j].id) > 0 else "out", "act": str(M[j].id)})
	return {"cells": C, "info": info}
