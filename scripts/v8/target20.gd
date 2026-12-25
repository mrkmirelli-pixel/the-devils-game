## Target Twenty: number cards 0-10 in four grades (gold, silver, bronze, black: 44 cards) plus 4 root and
## 4 times cards. Everyone holds plus, minus and divide. Ante 1, one hidden card (a symbol is returned until
## a number comes), two open cards: a root gives an extra number; a times card replaces plus, minus or the
## times itself and gives an extra number. Betting round, one more open card, final betting round. Then a
## sealed call: High (closest to 20), Low (closest to 1) or Swing (both, and you must win both). Each side's
## winner takes half the pot; the odd chip is lost. A failed swinger loses everything to whoever beat them.
## Ties: High goes to the biggest number card, Low to the smallest, then the grade. Out at no chips; play
## stops at three players left.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Target Twenty"
const MAXR := 30
const RAISES := [1, 2, 5]
const GRADES := ["black", "bronze", "silver", "gold"]
const INTRO := ["Target Twenty.", "Build a sum close to twenty or close to one, and bet that nobody builds closer."]
const RULES := ["Everyone holds plus, minus and divide. The deck has numbers 0 to 10 in four grades, gold above silver above bronze above black, plus four root and four times cards. 20 chips each.",
	"Ante 1. You get one hidden number card, then two open cards. An open root gives you an extra number; an open times card replaces your plus, your minus or itself, and gives an extra number.",
	"Betting round: check or bet, then call, raise or fold. Nobody may put in more than the poorest player holds.",
	"One more open card, then you arrange every card into one sum (a root covers one number) and the final betting round is played.",
	"Seal your call: High (closest to 20), Low (closest to 1) or Swing (both). The closest on each side takes half the pot. A swinger must win both sides, or whoever beat them takes the whole pot.",
	"Ties: on High the biggest number card wins, on Low the smallest, then the grade. With no chips you are out. The game ends at three players left."]

static func create(names: Array, seed_v: int) -> Dictionary:
	var P: Array = []
	for nm in names: P.append({"name": nm, "chips": 20, "hid": -1, "open": [], "nums": [], "ops": [], "roots": 0, "in": false, "put": 0, "acted": false, "call": {}, "out": 0, "opts": {}})
	var st := {"n": names.size(), "players": P, "over": false, "rot": posmod(seed_v * 7 + 3, names.size()), "seed": seed_v, "round": 0,
		"phase": "bet1", "turn": 0, "cur": 0, "pot": 0, "cap": 0, "outs": 0, "deck": [], "last": {}, "start": 0}
	_deal(st)
	return st

## card ids: 0..43 numbers (value = id % 11, grade = id / 11), 44..47 roots, 48..51 times
static func _val(c: int) -> int: return c % 11
static func _grade(c: int) -> int: return c / 11
static func _cname(c: int) -> String:
	if c >= 48: return "×"
	if c >= 44: return "√"
	return "%d %s" % [_val(c), GRADES[_grade(c)]]
static func _alive(st: Dictionary) -> Array: return range(int(st.n)).filter(func(i): return int(st.players[i].out) == 0)
static func _inhand(st: Dictionary) -> Array: return range(int(st.n)).filter(func(i): return st.players[i].in)

static func _draw(st: Dictionary) -> int: return int((st.deck as Array).pop_back())
static func _draw_num(st: Dictionary) -> int:
	var c := _draw(st)
	while c >= 44 and not (st.deck as Array).is_empty(): c = _draw(st)
	return c
## an open card: numbers go to the hand; a root or times card brings its extra number
static func _open(st: Dictionary, p: Dictionary) -> void:
	var c := _draw(st)
	(p.open as Array).append(c)
	if c < 44:
		(p.nums as Array).append(c); return
	if c >= 48:
		# times replaces plus or minus (the one that serves the player less: minus first), never divide
		var ops: Array = p.ops
		if ops.has("-"): ops.erase("-")
		elif ops.has("+"): ops.erase("+")
		else: return (p.nums as Array).append(_draw_num(st))
		ops.append("*")
	else:
		p.roots = int(p.roots) + 1
	(p.nums as Array).append(_draw_num(st))

static func _deal(st: Dictionary) -> void:
	st.round = int(st.round) + 1
	for k in st.keys():
		if str(k).begins_with("sim"): st.erase(k)
	st.deck = XRng.shuffle(range(52), XRng.new(hash([int(st.seed), int(st.round), 20])))
	st.pot = 0
	for i in st.n:
		var p: Dictionary = st.players[i]
		p.open = []; p.nums = []; p.ops = ["+", "-", "/"]; p.roots = 0; p.put = 0; p.acted = false; p.call = {}; p.opts = {}
		p.in = int(p.out) == 0 and int(p.chips) > 0
		if not p.in: continue
		p.chips -= 1; st.pot = int(st.pot) + 1
		p.hid = _draw_num(st)
		(p.nums as Array).append(p.hid)
	for k in 2:
		for i in _inhand(st): _open(st, st.players[i])
	st.phase = "bet1"; st.cur = 0
	_set_cap(st)
	var live := _inhand(st)
	live.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	st.start = live[(int(st.round) - 1) % live.size()] if live.size() else 0
	st.turn = st.start
static func _set_cap(st: Dictionary) -> void:
	var c := 1 << 20
	for i in _inhand(st): c = mini(c, int(st.players[i].chips) + int(st.players[i].put))
	st.cap = c

# ---------- sums ----------
static func _perms(A: Array) -> Array:
	if A.size() <= 1: return [A.duplicate()]
	var R: Array = []
	var seen := {}
	for k in A.size():
		var rest := A.duplicate(); rest.remove_at(k)
		for q in _perms(rest):
			var r: Array = [A[k]] + q
			if not seen.has(str(r)): seen[str(r)] = true; R.append(r)
	return R
static func _calc(v: Array, o: Array):
	var vals: Array = [float(v[0])]
	var sg: Array = []
	for k in o.size():
		var x := float(v[k + 1])
		if o[k] == "*" or o[k] == "/":
			if o[k] == "/" and x == 0.0: return null
			vals[-1] = vals[-1] * x if o[k] == "*" else vals[-1] / x
		else:
			vals.append(x); sg.append(o[k])
	var r: float = vals[0]
	for k in sg.size(): r = r + vals[k + 1] if sg[k] == "+" else r - vals[k + 1]
	return r
## every value the hand can make using all its cards: value -> text
static func _sums(p: Dictionary) -> Dictionary:
	var out := {}
	var nums: Array = (p.nums as Array).map(func(c): return _val(c))
	var nr: int = int(p.roots)
	var ops: Array = p.ops
	# the binary signs needed: one fewer than the numbers; spare signs cannot be dropped, so pad by repeating none
	if ops.size() != nums.size() - 1: ops = ops.slice(0, nums.size() - 1) if ops.size() > nums.size() - 1 else ops
	for np in _perms(nums):
		# roots: choose which positions carry one (distinct positions)
		var masks: Array = []
		for m in (1 << np.size()):
			var b := 0
			for k in np.size(): b += (m >> k) & 1
			if b == nr: masks.append(m)
		if masks.is_empty(): masks = [0]
		for m in masks:
			var vv: Array = []
			var txt: Array = []
			for k in np.size():
				var r: bool = (int(m) >> k) & 1 == 1
				vv.append(sqrt(float(np[k])) if r else float(np[k])); txt.append(("√%d" % np[k]) if r else str(np[k]))
			for op in _perms(ops):
				if op.size() != vv.size() - 1: continue
				var val = _calc(vv, op)
				if val == null: continue
				var key: float = snappedf(float(val), 0.001)
				if not out.has(key):
					var t: String = txt[0]
					for k in op.size(): t += " %s %s" % [{"+": "+", "-": "-", "*": "×", "/": "÷"}[op[k]], txt[k + 1]]
					out[key] = t
	return out
static func _dist(p: Dictionary, side: String) -> float:
	var t := 20.0 if side == "H" else 1.0
	var b := 1e9
	for v in p.opts: b = minf(b, absf(float(v) - t))
	return b

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	if st.phase == "call": return _inhand(st)
	return [int(st.turn)]

static func moves(st: Dictionary, i: int) -> Array:
	var p: Dictionary = st.players[i]
	var M: Array = []
	if st.phase == "call":
		if (p.opts as Dictionary).is_empty(): p.opts = _sums(p)
		var vals: Array = (p.opts as Dictionary).keys()
		for side in ["H", "L"]:
			var t := 20.0 if side == "H" else 1.0
			vals.sort_custom(func(a, b): return absf(float(a) - t) < absf(float(b) - t))
			for v in vals.slice(0, 4):
				M.append({"id": "%s|%s" % [side, str(v)], "parts": ["High" if side == "H" else "Low", "%s = %s" % [p.opts[v], _fmt(float(v))]]})
		var bh = null; var bl = null
		for v in p.opts:
			if bh == null or absf(float(v) - 20.0) < absf(float(bh) - 20.0): bh = v
			if bl == null or absf(float(v) - 1.0) < absf(float(bl) - 1.0): bl = v
		M.append({"id": "S|%s|%s" % [str(bh), str(bl)], "parts": ["Swing", "%s and %s" % [_fmt(float(bh)), _fmt(float(bl))]]})
		return M
	var need: int = int(st.cur) - int(p.put)
	if need == 0: M.append({"id": "check", "parts": ["Check"]})
	else: M.append({"id": "call", "parts": ["Call %d" % need]})
	for r in RAISES:
		if int(st.cur) + r <= int(st.cap) and int(st.cur) + r - int(p.put) <= int(p.chips):
			M.append({"id": "r%d" % r, "parts": [("Bet %d" if int(st.cur) == 0 else "Raise %d") % r]})
	if need > 0: M.append({"id": "fold", "parts": ["Fold"]})
	return M
static func _fmt(v: float) -> String: return str(int(round(v))) if absf(v - round(v)) < 0.0005 else "%.2f" % v

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.phase == "call": return _showdown(st, mv, L)
	var i: int = int(st.turn)
	var p: Dictionary = st.players[i]
	var m: String = mv[i]
	if m == "fold":
		p.in = false; L.append("%s folds." % p.name)
	elif m == "check" or m == "call":
		var need: int = int(st.cur) - int(p.put)
		p.chips -= need; p.put = int(p.put) + need; st.pot = int(st.pot) + need
		if need > 0: L.append("%s calls." % p.name)
	else:
		var to: int = int(st.cur) + int(m.substr(1))
		var pay: int = to - int(p.put)
		p.chips -= pay; p.put = to; st.pot = int(st.pot) + pay; st.cur = to
		for j in _inhand(st): st.players[j].acted = false
		L.append("%s %s to %d." % [p.name, "bets" if to == int(m.substr(1)) else "raises", to])
	p.acted = true
	var live := _inhand(st)
	if live.size() == 1:
		st.players[live[0]].chips += int(st.pot)
		L.append("%s takes %d uncontested." % [st.players[live[0]].name, int(st.pot)])
		return _after(st, L)
	var done := true
	for j in live:
		if not st.players[j].acted or int(st.players[j].put) != int(st.cur): done = false
	if not done:
		for k in range(1, int(st.n) + 1):
			var j: int = (i + k) % int(st.n)
			if st.players[j].in: st.turn = j; break
		return L
	for j in live: st.players[j].put = 0; st.players[j].acted = false
	st.cur = 0
	if st.phase == "bet1":
		for j in live: _open(st, st.players[j])
		st.phase = "bet2"; _set_cap(st)
		st.turn = st.start if st.players[int(st.start)].in else live[0]
		L.append("The last open cards are dealt. Build your sums.")
	else:
		st.phase = "call"
		L.append("Hands closed. High, Low or Swing.")
	return L

## the tie order on a side: big number card for High, small for Low, then grade
static func _tie_key(p: Dictionary, side: String) -> float:
	var best: int = -1
	for c in p.nums:
		if best < 0: best = int(c); continue
		var v := _val(int(c)); var bv := _val(best)
		if side == "H":
			if v > bv or (v == bv and _grade(int(c)) > _grade(best)): best = int(c)
		else:
			if v < bv or (v == bv and _grade(int(c)) < _grade(best)): best = int(c)
	return float(_val(best)) * 10.0 + float(_grade(best)) if side == "H" else -(float(_val(best)) * 10.0 - float(_grade(best)))
static func _side_win(st: Dictionary, cands: Array, side: String) -> int:
	var best := -1
	for i in cands:
		var c: Dictionary = st.players[i].call
		var v: float = float(c.h) if side == "H" else float(c.l)
		var d: float = absf(v - (20.0 if side == "H" else 1.0))
		if best < 0: best = i; continue
		var bc: Dictionary = st.players[best].call
		var bd: float = absf((float(bc.h) if side == "H" else float(bc.l)) - (20.0 if side == "H" else 1.0))
		if d < bd - 1e-6 or (absf(d - bd) < 1e-6 and _tie_key(st.players[i], side) > _tie_key(st.players[best], side)): best = i
	return best

static func _showdown(st: Dictionary, mv: Dictionary, L: Array) -> Array:
	for i in mv:
		var a: PackedStringArray = str(mv[i]).split("|")
		var c := {"side": a[0]}
		if a[0] == "H": c["h"] = float(a[1])
		elif a[0] == "L": c["l"] = float(a[1])
		else: c["h"] = float(a[1]); c["l"] = float(a[2])
		st.players[i].call = c
	var hi: Array = mv.keys().filter(func(i): return st.players[i].call.has("h"))
	var lo: Array = mv.keys().filter(func(i): return st.players[i].call.has("l"))
	var wh := _side_win(st, hi, "H")
	var wl := _side_win(st, lo, "L")
	var pot: int = int(st.pot)
	var failed: Array = mv.keys().filter(func(i): return st.players[i].call.side == "S" and not (wh == i and wl == i))
	if not failed.is_empty():
		# whoever beat a failed swinger takes the lot
		var beat: Array = []
		for f in failed:
			if wh >= 0 and wh != f and not beat.has(wh): beat.append(wh)
			if wl >= 0 and wl != f and not beat.has(wl): beat.append(wl)
		beat = beat.filter(func(b): return not failed.has(b))
		if beat.is_empty(): beat = mv.keys().filter(func(b): return not failed.has(b))
		if beat.is_empty(): beat = failed
		for b in beat: st.players[b].chips += pot / beat.size()
		L.append("A swing fails. %s take the pot." % " and ".join(beat.map(func(b): return st.players[b].name)))
	else:
		var sides: Array = []
		if wh >= 0: sides.append(wh)
		if wl >= 0: sides.append(wl)
		if sides.size() == 2 and wh == wl: sides = [wh]
		if hi.is_empty() or lo.is_empty(): sides = [wh if wh >= 0 else wl]
		var share: int = pot / sides.size()
		for s in sides: st.players[s].chips += share
		L.append("%s." % ", ".join(sides.map(func(s): return "%s takes %d on %s" % [st.players[s].name, share, "High" if s == wh else "Low"])))
	st.last = {"calls": mv.keys().map(func(i): return [i, st.players[i].call])}
	return _after(st, L)

static func _after(st: Dictionary, L: Array) -> Array:
	for i in _alive(st):
		if int(st.players[i].chips) <= 0:
			st.outs = int(st.outs) + 1
			st.players[i].out = int(st.outs)
			L.append("%s is out of chips." % st.players[i].name)
	var al := _alive(st)
	if (al.size() <= 3 and int(st.n) > 3) or al.size() <= 1 or int(st.round) >= MAXR:
		st.over = true
		return L
	_deal(st)
	return L

# ---------- the Genius player ----------
## Unseen cards (rivals' hidden cards, the cards still to come) are dealt from a fixed seeded sample; the
## rivals' open cards are used as they lie. Win chances per side set the bets and the call.
static func _sim(st: Dictionary, i: int) -> Array:
	# one estimate per player per betting stage: the cards do not change between bets
	var ck := "sim%d_%s_%d" % [int(st.round), st.phase, i]
	if st.has(ck): return st[ck]
	var r := _sim_run(st, i)
	st[ck] = r
	return r
static func _sim_run(st: Dictionary, i: int) -> Array:
	var me: Dictionary = st.players[i]
	var known := {}
	for j in st.n:
		for c in st.players[j].open: known[int(c)] = true
	known[int(me.hid)] = true
	var rest: Array = range(52).filter(func(c): return not known.has(c) and c < 44)
	var mo: Dictionary = me.opts if not (me.opts as Dictionary).is_empty() else _sums(me)
	var dh_me := 1e9; var dl_me := 1e9
	for v in mo: dh_me = minf(dh_me, absf(float(v) - 20.0)); dl_me = minf(dl_me, absf(float(v) - 1.0))
	var wh := 0.0; var wl := 0.0
	var N := 10
	var rivals: Array = _inhand(st).filter(func(j): return j != i)
	for k in N:
		var d: Array = XRng.shuffle(rest.duplicate(), XRng.new(hash([int(st.seed), int(st.round), i, k, st.phase])))
		var bh := true; var bl := true
		var q := 0
		for j in rivals:
			var rp: Dictionary = st.players[j]
			var nums: Array = (rp.nums as Array).filter(func(c): return c != int(rp.hid))
			nums.append(d[q]); q += 1
			if st.phase == "bet1": nums.append(d[q]); q += 1
			var fake := {"nums": nums, "ops": rp.ops, "roots": rp.roots}
			var o := _sums(fake)
			for v in o:
				if absf(float(v) - 20.0) < dh_me: bh = false
				if absf(float(v) - 1.0) < dl_me: bl = false
		if bh: wh += 1.0
		if bl: wl += 1.0
	return [wh / N, wl / N]
static func bot(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if st.phase == "call":
		if (p.opts as Dictionary).is_empty(): p.opts = _sums(p)
		var w := _sim(st, i)
		var bh = null; var bl = null
		for v in p.opts:
			if bh == null or absf(float(v) - 20.0) < absf(float(bh) - 20.0): bh = v
			if bl == null or absf(float(v) - 1.0) < absf(float(bl) - 1.0): bl = v
		if float(w[0]) > 0.85 and float(w[1]) > 0.85: return "S|%s|%s" % [str(bh), str(bl)]
		if float(w[0]) > float(w[1]) or (absf(float(w[0]) - float(w[1])) < 1e-6 and TG.rot(st, i) % 2 == 0): return "H|%s" % str(bh)
		return "L|%s" % str(bl)
	var w2 := _sim(st, i)
	var e: float = maxf(float(w2[0]), float(w2[1]))
	var need: int = int(st.cur) - int(p.put)
	var Mv: Array = moves(st, i).map(func(m): return str(m.id))
	if e > 0.75 and Mv.has("r2"): return "r2"
	if e > 0.55 and Mv.has("r1") and int(st.cur) == 0: return "r1"
	if need == 0: return "check"
	# half the pot is the usual prize: call when that beats the price
	if e * 0.5 * float(int(st.pot) + need) >= float(need) * 0.8: return "call"
	return "fold"

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		var p: Dictionary = st.players[i]
		sc.append(float(p.out) if int(p.out) > 0 else 1000.0 + float(p.chips))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if int(p.out) > 0: return "out"
	var o: String = " ".join((p.open as Array).map(func(c): return _cname(int(c))))
	return "%d chips  |  open: %s" % [int(p.chips), o] + ("" if p.in else "  |  folded")

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = ["Round %d  |  pot %d  |  to match %d  |  cap %d" % [int(st.round), int(st.pot), int(st.cur), int(st.cap)]]
	if me >= 0:
		var p: Dictionary = st.players[me]
		var cards: Array = []
		cards.append(_cname(int(p.hid)) + " (hidden)")
		for c in p.open: cards.append(_cname(int(c)))
		for o in p.ops: cards.append({"+": "+", "-": "-", "/": "÷", "*": "×"}[o])
		var gc := {"gold": "#d4ac0d", "silver": "#c0c0c0", "bronze": "#b07040", "black": "#2a2226"}
		for k in cards.size():
			var t: String = cards[k]
			var col := "#d8c08a"
			for g in gc:
				if t.contains(g): col = gc[g]
			C.append({"x": -0.5 + 0.13 * k, "z": 0.58, "w": 0.1, "d": 0.14, "h": 0.004, "col": col, "txt": t.split(" ")[0], "act": ""})
		info.append("Your cards: " + ", ".join(cards))
		if st.phase == "call" and sel.is_empty():
			C.append({"x": -0.25, "z": 0.3, "w": 0.2, "d": 0.11, "h": 0.01, "col": "#a3202c", "txt": "20", "act": "", "sel": "High"})
			C.append({"x": 0.0, "z": 0.3, "w": 0.2, "d": 0.11, "h": 0.01, "col": "#6b5a3a", "txt": "20/1", "act": "", "sel": "Swing"})
			C.append({"x": 0.25, "z": 0.3, "w": 0.2, "d": 0.11, "h": 0.01, "col": "#2e4a7a", "txt": "1", "act": "", "sel": "Low"})
	return {"cells": C, "info": info}
