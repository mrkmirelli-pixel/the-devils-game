## Monster Night: the S2 game Halloween Monster. Three monster battlefields and
## a queue of thirteen monsters. Kill a monster with the last hit to take its
## victory points and loot. Alliances of up to three share points at the end.
## Attack order is high points first. Health and choices stay hidden; only the
## killer is named. A dagger deals 3 and comes back; special weapons are spent.
## The last two seats in the attack order are marked with the same double line
## as the monster fields (on the show, with 11 players, those seats were numbers
## 10 and 11). A player there can be attacked; their life is their points, and
## the killer takes their points, Pieces and special weapons. Genius bots know
## this. The Reaper's life and loot are revealed when it reaches the front of
## the queue; it is a 20-point monster with a time bomb and two Pieces, as in
## the broadcast. Each player starts with one Piece, standing in for a season
## holding, so the shop is open from the first round.
extends RefCounted
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Monster Night"
const MAXR := 24
const INTRO := ["Monster Night.", "Alliances, a queue of monsters, and last hits. Only a double-lined battlefield may be attacked."]
const RULES := ["Each player starts with 5 victory points, a reusable dagger (power 3), and one Piece. Before the first round, players may form alliances of at most three. An alliance cannot be broken. Anyone left out plays alone.",
	"Each round, allies may transfer points among themselves, keeping at least 1 each. Special weapons and shop items may be given to any player. Attack order is then high points first; a first-round tie is drawn, and from the second round a tied player who went earlier last time is placed later.",
	"Everyone must choose a battlefield and one weapon. Attacks then resolve in order. Remaining life, and who chose what, stay hidden. The player who lands the last hit is named and takes the monster's points and loot. Overkill is wasted. The leftmost monster in the queue fills the empty field, and later attacks on that field hit the newcomer.",
	"A dagger is returned after use. Poison deals 1 and then 1 after every later turn until the target dies. Ice deals 3 and stops all further damage to that target until the user's next turn. Twin swords deal 4 to one field, or 2 to each of two. A grenade deals 6. A time bomb deals 10 to that field on the user's next-round turn. Damage is applied in this order: ice expires, then the weapon, then a due time bomb, then poison.",
	"For 1 Piece, a scouter may be bought and used during the transfer to see the life of the monsters on the fields, or a change of order may be bought and used when submitting a weapon, to move to any seat in the order.",
	"The game ends when every monster that entered a field is dead. An alliance's points are added and divided by the number of living members, truncated to one tenth. The highest score receives 6 Pieces, split on a tie, with any remainder discarded. Rank is that prize plus Pieces gained or spent in the match."]
const MONS := [
	{"id": 0, "name": "Jack-o'-lantern", "hp": 5, "loot": ["poison"]},
	{"id": 1, "name": "Tree Monster", "hp": 9, "loot": ["grenade", "swords"]},
	{"id": 2, "name": "Witch", "hp": 15, "loot": ["bomb", "piece"]},
	{"id": 3, "name": "Dracula", "hp": 10, "loot": ["ice", "swords"]},
	{"id": 4, "name": "Werewolf", "hp": 5, "loot": ["grenade"]},
	{"id": 5, "name": "Mummy Ghost", "hp": 7, "loot": ["grenade", "poison"]},
	{"id": 6, "name": "Frankenstein", "hp": 9, "loot": ["bomb", "swords"]},
	{"id": 7, "name": "Zombie", "hp": 13, "loot": ["ice", "grenade"]},
	{"id": 8, "name": "Gargoyle", "hp": 9, "loot": ["bomb"]},
	{"id": 9, "name": "Pierrot", "hp": 12, "loot": ["grenade", "grenade"]},
	{"id": 10, "name": "Goblin", "hp": 18, "loot": ["grenade", "piece"]},
	{"id": 11, "name": "Medusa", "hp": 15, "loot": ["piece"]},
	{"id": 12, "name": "Reaper", "hp": 20, "loot": ["bomb", "piece", "piece"]},
]
const WPOW := {"dagger": 3, "poison": 1, "ice": 3, "swords": 4, "grenade": 6, "bomb": 0}
const WNAME := {"dagger": "Dagger", "poison": "Poison", "ice": "Ice", "swords": "Twin swords", "grenade": "Grenade", "bomb": "Time bomb"}
const INAME := {"scout": "Scouter", "swap": "Change of order"}
const WLIST := ["dagger", "poison", "ice", "swords", "grenade", "bomb"]

static func _mname(mid: int, revealed: bool) -> String:
	if mid < 0: return ""
	var m: Dictionary = MONS[mid]
	if mid == 12 and not revealed: return "Reaper"
	return str(m.name)
static func _mhp(mid: int, revealed: bool) -> int:
	if mid < 0: return 0
	if mid == 12 and not revealed: return 0
	return int(MONS[mid].hp)
static func _mloot(mid: int, revealed: bool) -> Array:
	if mid < 0: return []
	if mid == 12 and not revealed: return []
	return (MONS[mid].loot as Array).duplicate()
static func _alive(st: Dictionary) -> Array:
	return range(int(st.n)).filter(func(i): return bool(st.players[i].alive))
static func _allies(st: Dictionary, i: int) -> Array:
	var a: int = int(st.players[i].ally)
	if a < 0: return [i]
	return range(int(st.n)).filter(func(j): return int(st.players[j].ally) == a and st.players[j].alive)
static func _has_w(p: Dictionary, w: String) -> bool:
	if w == "dagger": return true
	return (p.bag as Array).has(w)
static func _take_w(p: Dictionary, w: String) -> void:
	if w == "dagger": return
	var i: int = (p.bag as Array).find(w)
	if i >= 0: (p.bag as Array).remove_at(i)
static func _give_w(p: Dictionary, w: String) -> void:
	if w == "dagger" or w == "piece": return
	if w == "scout" or w == "swap":
		(p.items as Array).append(w)
	else:
		(p.bag as Array).append(w)

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "vp": 5, "pieces": 1, "bag": [], "items": [], "ally": -1, "alive": true, "last": 99, "score": 0.0, "hp": 0, "spent": 0, "loot_p": 0})
	var fields: Array = []
	var q: Array = []
	for k in 13:
		if k < 3: fields.append({"mid": k, "hp": int(MONS[k].hp), "ice": -1, "poison": [], "bomb": []})
		else: q.append(k)
	return {"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)), "seed": seed_v, "round": 1, "turns": 0, "phase": "ally", "prop": {}, "order": [], "fields": fields, "queue": q, "reaper": false, "scout": {}, "log": [], "pts": [], "winner": -1}

static func turn(st: Dictionary) -> Array:
	if st.over: return []
	return _alive(st)

static func _nfields(st: Dictionary) -> int:
	return 3 + mini(2, _alive(st).size())
static func _seat_of(st: Dictionary, f: int) -> int:
	# fields 0-2 are monsters; 3 and 4 are the last two attack-order seats, locked for the round once announced
	if f < 3 or f > 4: return -1
	if st.has("pseat") and (st.pseat as Dictionary).has(f):
		return int(st.pseat[f])
	var ord: Array = st.order
	if ord.is_empty(): return -1
	var k: int = ord.size() - (5 - f)
	if k < 0 or k >= ord.size(): return -1
	return int(ord[k])
static func _flab(st: Dictionary, f: int) -> String:
	if f < 3: return "Field %d" % (f + 1)
	var j: int = _seat_of(st, f)
	if j < 0: return "Empty seat"
	return "Order %s" % st.players[j].name

static func moves(st: Dictionary, i: int) -> Array:
	if st.over or not st.players[i].alive: return []
	var p: Dictionary = st.players[i]
	var M: Array = []
	var ph: String = str(st.phase)
	if ph == "ally":
		M.append({"id": "alone", "parts": ["Play alone"]})
		var others: Array = range(int(st.n)).filter(func(j): return j != i)
		for a in others:
			M.append({"id": "with,%d" % a, "parts": ["Ally with %s" % st.players[a].name]})
			for b in others:
				if int(b) <= int(a): continue
				M.append({"id": "with,%d,%d" % [a, b], "parts": ["Ally with %s" % st.players[a].name, "and %s" % st.players[b].name]})
		return M
	if ph == "xfer":
		M.append({"id": "pass", "parts": ["Done"]})
		for j in _allies(st, i):
			if j == i: continue
			for k in range(1, int(p.vp)):
				M.append({"id": "give,%d,%d" % [j, k], "parts": ["Give VP to %s" % st.players[j].name, "%d" % k]})
		if int(p.pieces) > 0:
			M.append({"id": "buy,scout", "parts": ["Buy a scouter"]})
			M.append({"id": "buy,swap", "parts": ["Buy a change of order"]})
		if (p.items as Array).has("scout"):
			M.append({"id": "use,scout", "parts": ["Use the scouter"]})
		var gifts: Array = []
		for w0 in (p.bag as Array) + (p.items as Array):
			if not gifts.has(w0): gifts.append(w0)
		for w in gifts:
			for j in _alive(st):
				if j == i: continue
				var lab: String = str(WNAME.get(w, INAME.get(w, w)))
				M.append({"id": "gift,%d,%s" % [j, w], "parts": ["Give %s to %s" % [lab, st.players[j].name]]})
		return M
	# pick
	var weps: Array = ["dagger"]
	for w in p.bag:
		if not weps.has(w): weps.append(w)
	var nf: int = _nfields(st)
	var base_n: int = M.size()
	for f in nf:
		if f >= 3 and _seat_of(st, f) == i: continue
		for w in weps:
			if w == "swords":
				M.append({"id": "hit,%d,%s" % [f, w], "parts": [_flab(st, f), WNAME[w]]})
				for g in nf:
					if g <= f: continue
					M.append({"id": "hit,%d,%d,%s" % [f, g, w], "parts": [_flab(st, f), "and %s, twin swords" % _flab(st, g)]})
			else:
				M.append({"id": "hit,%d,%s" % [f, w], "parts": [_flab(st, f), WNAME[w]]})
	if (p.items as Array).has("swap") or int(p.pieces) > 0:
		# a seat change is made together with the hit: "Move to seat k", then the field and weapon
		var hits: Array = M.slice(base_n)
		for s in range(1, _alive(st).size() + 1):
			for h in hits:
				M.append({"id": "seat,%d|%s" % [s, h.id], "parts": ["Move to seat %d" % s] + (h.parts as Array)})
	return M

static func _form(st: Dictionary) -> void:
	var n: int = int(st.n)
	var want := {}
	for i in n:
		var pr: Array = st.prop.get(i, [])
		var S := {i: true}
		for x in pr:
			if int(x) >= 0 and int(x) < n: S[int(x)] = true
		want[i] = S
	var used := {}
	var next_id := 0
	for i in n:
		if used.has(i): continue
		var S: Dictionary = want[i]
		if S.size() < 2 or S.size() > 3: continue
		var ok := true
		for j in S:
			if want[int(j)].size() != S.size(): ok = false
			for k in S:
				if not want[int(j)].has(int(k)): ok = false
		if not ok: continue
		for j in S:
			st.players[int(j)].ally = next_id
			used[int(j)] = true
		next_id += 1
	# leftover mutual pairs already handled; singles stay -1
static func _set_order(st: Dictionary) -> void:
	var A: Array = _alive(st)
	var r1: bool = int(st.round) <= 1
	A.sort_custom(func(a, b):
		var pa: int = int(st.players[a].vp)
		var pb: int = int(st.players[b].vp)
		if pa != pb: return pa > pb
		if not r1:
			var la: int = int(st.players[a].last)
			var lb: int = int(st.players[b].last)
			if la != lb: return la > lb  # earlier last time (lower last) goes later
		var ha: int = posmod(hash([int(st.seed), 41, int(st.round), int(a)]), 997)
		var hb: int = posmod(hash([int(st.seed), 41, int(st.round), int(b)]), 997)
		return ha < hb)
	st.order = A
	for k in A.size():
		var i: int = int(A[k])
		st.players[i].last = k
		# life on a player field is their current points
		st.players[i].hp = int(st.players[i].vp)
static func _fill(st: Dictionary, f: int, L: Array) -> void:
	if f >= 3: return
	var q: Array = st.queue
	if q.is_empty():
		st.fields[f] = {"mid": -1, "hp": 0, "ice": -1, "poison": [], "bomb": []}
		return
	var mid: int = int(q.pop_front())
	if mid == 12: st.reaper = true
	# if Reaper is now at the front of what remains, also reveal (already entering a field)
	st.fields[f] = {"mid": mid, "hp": int(MONS[mid].hp), "ice": -1, "poison": [], "bomb": []}
	L.append("%s enters field %d." % [_mname(mid, true), f + 1])
	if not (st.queue as Array).is_empty() and int(st.queue[0]) == 12:
		st.reaper = true
static func _dead_monsters(st: Dictionary) -> bool:
	for f in 3:
		if int(st.fields[f].mid) >= 0: return false
	return (st.queue as Array).is_empty()
static func _blow(st: Dictionary) -> bool:
	st.blows = int(st.get("blows", 0)) + 1
	return int(st.blows) > 80
static func _kill_mon(st: Dictionary, f: int, i: int, L: Array) -> void:
	var slot: Dictionary = st.fields[f]
	var mid: int = int(slot.mid)
	if mid < 0: return
	if _blow(st):
		st.fields[f] = {"mid": -1, "hp": 0, "ice": -1, "poison": [], "bomb": []}
		return
	var m: Dictionary = MONS[mid]
	var vp: int = int(m.hp)
	st.players[i].vp = int(st.players[i].vp) + vp
	var got: Array = []
	for w in _mloot(mid, true):
		if str(w) == "piece":
			st.players[i].pieces = int(st.players[i].pieces) + 1
			st.players[i].loot_p = int(st.players[i].loot_p) + 1
			got.append("a Piece")
		else:
			_give_w(st.players[i], str(w))
			got.append(str(WNAME.get(w, w)))
	L.append("%s kills %s and takes %d points%s." % [st.players[i].name, _mname(mid, true), vp, ("" if got.is_empty() else " and " + ", ".join(got))])
	_fill(st, f, L)
static func _kill_pl(st: Dictionary, j: int, i: int, L: Array) -> void:
	if not st.players[j].alive: return
	var bag: Array = (st.players[j].bag as Array).duplicate()
	var items: Array = (st.players[j].items as Array).duplicate()
	var v: int = int(st.players[j].vp)
	var pcs: int = int(st.players[j].pieces)
	st.players[j].bag = []
	st.players[j].items = []
	st.players[j].vp = 0
	st.players[j].pieces = 0
	st.players[j].hp = 0
	st.players[j].alive = false
	st.order = (st.order as Array).filter(func(x): return int(x) != j)
	if st.has("pseat"):
		for f in (st.pseat as Dictionary).keys():
			if int(st.pseat[f]) == j: st.pseat[f] = -1
	if i == j or i < 0 or not st.players[i].alive:
		L.append("%s is defeated." % st.players[j].name)
		return
	st.players[i].vp = int(st.players[i].vp) + v
	st.players[i].pieces = int(st.players[i].pieces) + pcs
	st.players[i].loot_p = int(st.players[i].loot_p) + pcs
	for w in bag: _give_w(st.players[i], str(w))
	for it in items: _give_w(st.players[i], str(it))
	L.append("%s is defeated. %s takes their points, Pieces and weapons." % [st.players[j].name, st.players[i].name])
static func _ice_on(slot: Dictionary) -> bool:
	return int(slot.ice) >= 0
static func _hurt_field(st: Dictionary, f: int, dmg: int, src: int, L: Array) -> void:
	if dmg <= 0: return
	if f < 3:
		var slot: Dictionary = st.fields[f]
		if int(slot.mid) < 0: return
		if _ice_on(slot): return
		slot.hp = maxi(0, int(slot.hp) - dmg)
		if int(slot.hp) <= 0:
			_kill_mon(st, f, src, L)
	else:
		var j: int = _seat_of(st, f)
		if j < 0 or not st.players[j].alive: return
		if j == src: return
		if int(st.players[j].get("iced", -1)) >= 0: return
		st.players[j].hp = maxi(0, int(st.players[j].hp) - dmg)
		if int(st.players[j].hp) <= 0:
			_kill_pl(st, j, src, L)
static func _expire_ice(st: Dictionary, i: int) -> void:
	for f in 3:
		if int(st.fields[f].ice) == i: st.fields[f].ice = -1
	for j in st.n:
		if int(st.players[j].get("iced", -1)) == i:
			st.players[j].iced = -1
static func _apply_weapon(st: Dictionary, i: int, tars: Array, w: String, L: Array) -> void:
	var split: bool = w == "swords" and tars.size() >= 2
	var dmg: int = 2 if split else int(WPOW.get(w, 0))
	# bomb arms, no immediate damage
	if w == "bomb":
		for f in tars:
			if int(f) < 3:
				(st.fields[int(f)].bomb as Array).append({"i": i, "r": int(st.round) + 1})
			else:
				# arm on the player seat index, stored on the player
				var j: int = _seat_of(st, int(f))
				if j >= 0:
					if not st.players[j].has("bomb"): st.players[j].bomb = []
					(st.players[j].bomb as Array).append({"i": i, "r": int(st.round) + 1, "f": int(f)})
		L.append("A time bomb is set.")
		return
	for f in tars:
		_hurt_field(st, int(f), dmg, i, L)
		if w == "poison":
			if int(f) < 3 and int(st.fields[int(f)].mid) >= 0:
				(st.fields[int(f)].poison as Array).append(i)
			else:
				var j: int = _seat_of(st, int(f))
				if j >= 0:
					if not st.players[j].has("psn"): st.players[j].psn = []
					(st.players[j].psn as Array).append(i)
		if w == "ice":
			if int(f) < 3 and int(st.fields[int(f)].mid) >= 0:
				st.fields[int(f)].ice = i
			else:
				var j2: int = _seat_of(st, int(f))
				if j2 >= 0: st.players[j2].iced = i
static func _due_bombs(st: Dictionary, i: int, L: Array) -> void:
	for f in 3:
		var mid0: int = int(st.fields[f].mid)
		var due: Array = []
		var keep: Array = []
		for b in (st.fields[f].bomb as Array).duplicate():
			if int(b.i) == i and int(b.r) <= int(st.round):
				due.append(b)
			else:
				keep.append(b)
		st.fields[f].bomb = keep
		for b in due:
			if int(st.fields[f].mid) != mid0 and mid0 >= 0:
				break
			_hurt_field(st, f, 10, i, L)
	for j in st.n:
		if not st.players[j].has("bomb"): continue
		var keep2: Array = []
		for b in st.players[j].bomb:
			if int(b.i) == i and int(b.r) <= int(st.round):
				# still try the original field if it still maps to this player, else the player themselves
				var f: int = int(b.get("f", -1))
				if _seat_of(st, f) == j:
					_hurt_field(st, f, 10, i, L)
				elif st.players[j].alive:
					# the seat moved; the bomb was on that battlefield number (order seat). If the seat is now someone else, hit that seat.
					_hurt_field(st, f, 10, i, L)
			else:
				keep2.append(b)
		st.players[j].bomb = keep2
static func _tick_poison(st: Dictionary, L: Array) -> void:
	for f in 3:
		var slot: Dictionary = st.fields[f]
		var mid0: int = int(slot.mid)
		if mid0 < 0: continue
		if _ice_on(slot): continue
		var srcs: Array = (slot.poison as Array).duplicate()
		for src in srcs:
			if int(st.fields[f].mid) != mid0: break
			if _ice_on(st.fields[f]): break
			_hurt_field(st, f, 1, int(src), L)
	for j in _alive(st):
		if int(st.players[j].get("iced", -1)) >= 0: continue
		var ps: Array = st.players[j].get("psn", [])
		for src in ps:
			if not st.players[j].alive: break
			if int(st.players[j].get("iced", -1)) >= 0: break
			# find current field of this player
			var f := -1
			for k in [3, 4]:
				if _seat_of(st, k) == j: f = k
			if f >= 0: _hurt_field(st, f, 1, int(src), L)
			else:
				st.players[j].hp = maxi(0, int(st.players[j].hp) - 1)
				if int(st.players[j].hp) <= 0: _kill_pl(st, j, int(src), L)
static func _resolve(st: Dictionary, hits: Dictionary, swaps: Dictionary, L: Array) -> void:
	st.blows = 0
	# apply change-of-order in the announced sequence
	var ord: Array = (st.order as Array).duplicate()
	for i in ord:
		if not swaps.has(int(i)): continue
		var dest: int = clampi(int(swaps[int(i)]) - 1, 0, ord.size() - 1)
		ord.erase(int(i))
		ord.insert(dest, int(i))
	st.order = ord
	for k in ord.size():
		st.players[int(ord[k])].last = k
		st.players[int(ord[k])].hp = int(st.players[int(ord[k])].vp)
	# lock the two player fields to the seats announced after any change of order
	var pseat := {}
	if ord.size() >= 1: pseat[4] = int(ord[ord.size() - 1])
	if ord.size() >= 2: pseat[3] = int(ord[ord.size() - 2])
	st.pseat = pseat
	# each attacker
	for i in (st.order as Array).duplicate():
		if st.over: return
		if not st.players[int(i)].alive: continue
		_expire_ice(st, int(i))
		var h: Dictionary = hits.get(int(i), {})
		var w: String = str(h.get("w", "dagger"))
		var tars: Array = h.get("t", [0])
		if not _has_w(st.players[int(i)], w): w = "dagger"
		if w != "dagger": _take_w(st.players[int(i)], w)
		_apply_weapon(st, int(i), tars, w, L)
		_due_bombs(st, int(i), L)
		_tick_poison(st, L)
		if _dead_monsters(st):
			_finish(st, L)
			return
	st.pseat = {}
	if _dead_monsters(st):
		_finish(st, L)
static func _score_of(st: Dictionary, i: int) -> float:
	var mem: Array = _allies(st, i)
	# include living members only
	var s := 0
	for j in mem: s += int(st.players[j].vp)
	var k: int = maxi(1, mem.size())
	# truncate to one tenth
	return float(int((float(s) * 10.0) / float(k))) / 10.0
static func _finish(st: Dictionary, L: Array) -> void:
	st.over = true
	st.phase = "over"
	var n: int = int(st.n)
	var sc: Array = []
	for i in n:
		var v: float = _score_of(st, i) if st.players[i].alive else 0.0
		st.players[i].score = v
		sc.append(v)
	var best: float = -1.0
	for i in n:
		if st.players[i].alive and sc[i] > best: best = sc[i]
	var tops: Array = []
	for i in n:
		if st.players[i].alive and is_equal_approx(sc[i], best): tops.append(i)
	var prize: Array = []
	for i in n: prize.append(0)
	if not tops.is_empty() and best >= 0.0:
		var share: int = int(6 / tops.size())
		for i in tops: prize[i] = share
		if tops.size() == 1: st.winner = int(tops[0])
		L.append("The highest score is %.1f." % best)
	var pts: Array = []
	for i in n:
		var d: int = int(st.players[i].loot_p) - int(st.players[i].spent) + int(prize[i])
		if not st.players[i].alive: d = int(prize[i])  # eliminated: loot already taken; no further prize usually
		pts.append(d)
		st.players[i].score_pts = d
	st.pts = pts
	L.append("The match is over.")
static func _do_xfer(st: Dictionary, i: int, a: String, L: Array) -> void:
	var p: Dictionary = st.players[i]
	if a.begins_with("give,"):
		var bits: PackedStringArray = a.split(",")
		var j: int = int(bits[1])
		var k: int = int(bits[2]) if bits.size() > 2 else 0
		if not _allies(st, i).has(j): return
		if k < 1 or k >= int(p.vp): return
		p.vp = int(p.vp) - k
		st.players[j].vp = int(st.players[j].vp) + k
		L.append("%s gives %d points to %s." % [p.name, k, st.players[j].name])
	elif a == "buy,scout" or a == "buy,swap":
		if int(p.pieces) <= 0: return
		p.pieces = int(p.pieces) - 1
		p.spent = int(p.spent) + 1
		_give_w(p, a.substr(4))
		L.append("%s buys a %s." % [p.name, str(INAME.get(a.substr(4), a))])
	elif a == "use,scout":
		if not (p.items as Array).has("scout"): return
		(p.items as Array).erase("scout")
		st.scout[i] = true
		L.append("%s uses a scouter." % p.name)
	elif a.begins_with("gift,"):
		var bits: PackedStringArray = a.split(",")
		var j: int = int(bits[1])
		var w: String = str(bits[2]) if bits.size() > 2 else ""
		if j == i or j < 0 or j >= int(st.n) or not st.players[j].alive: return
		if (p.bag as Array).has(w):
			(p.bag as Array).erase(w)
			_give_w(st.players[j], w)
			L.append("%s gives a %s to %s." % [p.name, str(WNAME.get(w, w)), st.players[j].name])
		elif (p.items as Array).has(w):
			(p.items as Array).erase(w)
			_give_w(st.players[j], w)
			L.append("%s gives a %s to %s." % [p.name, str(INAME.get(w, w)), st.players[j].name])

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var L: Array = []
	if st.over: return L
	var ph: String = str(st.phase)
	if ph == "ally":
		for i in turn(st):
			var a: String = str(mv.get(i, "alone"))
			var pr: Array = []
			if a.begins_with("with,"):
				var bits: PackedStringArray = a.split(",")
				for k in range(1, bits.size()):
					var j: int = int(bits[k])
					if j != int(i) and j >= 0 and j < int(st.n): pr.append(j)
			st.prop[int(i)] = pr
		_form(st)
		for i in st.n:
			var mem: Array = _allies(st, i).filter(func(j): return j != i)
			if not mem.is_empty() and int(i) == mem.min() if false else int(st.players[i].ally) >= 0:
				pass
		# announce each alliance once
		var seen := {}
		for i in st.n:
			var a: int = int(st.players[i].ally)
			if a < 0 or seen.has(a): continue
			seen[a] = true
			var names: Array = _allies(st, i).map(func(j): return st.players[j].name)
			L.append("An alliance: %s." % ", ".join(names))
		st.phase = "xfer"
		st.turns = int(st.turns) + 1
		return L
	if ph == "xfer":
		for i in turn(st):
			_do_xfer(st, int(i), str(mv.get(i, "pass")), L)
		_set_order(st)
		# reveal Reaper if it is at the front of the queue
		if not (st.queue as Array).is_empty() and int(st.queue[0]) == 12:
			st.reaper = true
		st.phase = "pick"
		var bits: Array = []
		for k in st.order.size():
			bits.append("%s (%d)" % [st.players[int(st.order[k])].name, k + 1])
		L.append("Attack order: %s." % ", ".join(bits))
		st.turns = int(st.turns) + 1
		return L
	if ph == "pick":
		# optional seat moves first (from players who chose "seat,k" this turn - they also need a hit.
		# If a player only sent seat,k, treat weapon as dagger on field 1 after the move.
		# To allow both, bot and human send a combined id, or we accept seat as a pending then...
		# Combined: if mv is "seat,k|hit,..." we split. Also accept hit only.
		var hits := {}
		var swaps := {}
		for i in turn(st):
			var a: String = str(mv.get(i, "hit,0,dagger"))
			var seat := 0
			if a.begins_with("seat,"):
				var parts: PackedStringArray = a.split("|")
				seat = int(parts[0].substr(5))
				a = parts[1] if parts.size() > 1 else "hit,0,dagger"
				# pay for swap if needed
				var p: Dictionary = st.players[int(i)]
				if (p.items as Array).has("swap"):
					(p.items as Array).erase("swap")
				elif int(p.pieces) > 0:
					p.pieces = int(p.pieces) - 1
					p.spent = int(p.spent) + 1
				else:
					seat = 0
				if seat > 0: swaps[int(i)] = seat
			if a.begins_with("hit,"):
				var bits: PackedStringArray = a.split(",")
				var tars: Array = []
				var w := "dagger"
				for k in range(1, bits.size()):
					if WPOW.has(bits[k]) or bits[k] == "swords" or bits[k] == "dagger" or bits[k] == "poison" or bits[k] == "ice" or bits[k] == "grenade" or bits[k] == "bomb":
						w = str(bits[k])
					else:
						tars.append(int(bits[k]))
				if tars.is_empty(): tars = [0]
				hits[int(i)] = {"w": w, "t": tars}
			else:
				hits[int(i)] = {"w": "dagger", "t": [0]}
		_resolve(st, hits, swaps, L)
		if not st.over:
			st.round = int(st.round) + 1
			if int(st.round) > MAXR:
				L.append("Twenty-four rounds have passed.")
				_finish(st, L)
			else:
				st.phase = "xfer"
				st.scout = {}
		st.turns = int(st.turns) + 1
		return L
	return L

# ----- bot -----
static func _bucket(st: Dictionary, i: int) -> Array:
	# seeded groups of three, used as the bot's preferred alliance
	var idx: Array = range(int(st.n))
	idx.sort_custom(func(a, b): return posmod(hash([int(st.seed), 23, int(a)]), 997) < posmod(hash([int(st.seed), 23, int(b)]), 997))
	var my := -1
	for k in idx.size():
		if int(idx[k]) == i: my = k
	var base: int = int(my / 3) * 3
	var g: Array = []
	for k in range(base, mini(base + 3, idx.size())):
		g.append(int(idx[k]))
	# if the last group has 1, leave it solo; if 2, they pair
	if g.size() == 1: return []
	g.sort()
	return g
static func _bot_ally(st: Dictionary, i: int) -> String:
	var g: Array = _bucket(st, i).filter(func(j): return j != i)
	if g.is_empty(): return "alone"
	if g.size() == 1: return "with,%d" % int(g[0])
	g.sort()
	return "with,%d,%d" % [int(g[0]), int(g[1])]
static func _danger(st: Dictionary) -> Array:
	var ord: Array = st.order
	if ord.size() < 2: return []
	return [int(ord[ord.size() - 2]), int(ord[ord.size() - 1])]
static func _bot_xfer(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var mem: Array = _allies(st, i)
	# use a scouter if we have one and have not used it
	if (p.items as Array).has("scout") and not (st.scout as Dictionary).has(i):
		return "use,scout"
	# buy a change of order if we are likely to sit in a danger seat with low points
	# (order is not set yet this round; estimate by current points)
	if mem.size() <= 1:
		if int(p.pieces) > 0 and not (p.items as Array).has("swap"):
			# solo: a swap can save a last seat; buy if we are among the two lowest
			var lows: Array = _alive(st).duplicate()
			lows.sort_custom(func(a, b): return int(st.players[a].vp) < int(st.players[b].vp) or (int(st.players[a].vp) == int(st.players[b].vp) and TG.rot(st, a) < TG.rot(st, b)))
			if lows.size() >= 2 and (int(lows[0]) == i or int(lows[1]) == i) and int(p.vp) <= 6:
				return "buy,swap"
		return "pass"
	# alliance transfer: give so that one member is high, others sit above the danger zone
	# only the lowest-rot member in the alliance actually gives, to avoid tug-of-war
	var lead: int = int(mem[0])
	for j in mem:
		if TG.rot(st, j) < TG.rot(st, lead): lead = int(j)
	if i != lead: return "pass"
	var tot := 0
	for j in mem: tot += int(st.players[j].vp)
	# targets: one gets tot - (k-1), wait keep at least 1 each, rest 2 or 3 so they are not the global lowest
	var k: int = mem.size()
	var high: int = tot - (k - 1)
	# give from whoever has extra to the chosen high (the current lead, or the member who already has the most)
	var rich: int = lead
	for j in mem:
		if int(st.players[j].vp) > int(st.players[rich].vp): rich = int(j)
	# move points to `rich` so they go first; leave others at 1 if the table is large enough that two non-allies can fill the danger seats
	var living: int = _alive(st).size()
	var leave: int = 1
	if living <= k + 1:
		# not enough outsiders to fill both danger seats; keep allies off the floor
		leave = maxi(1, int((tot - high + (k - 1) * 2) / maxi(1, k - 1)))
		leave = clampi(leave, 1, 4)
	if int(p.vp) > leave and rich != i:
		var give: int = int(p.vp) - leave
		if give >= 1: return "give,%d,%d" % [rich, give]
	# if I am rich and an ally has less than `leave`, I cannot pull; they would have to give to me already. pass.
	# gift a spare special to the member who will go last among us (best last-hitter)
	if not (p.bag as Array).is_empty():
		var late: int = i
		for j in mem:
			if j != rich and (late == rich or int(st.players[j].vp) < int(st.players[late].vp)): late = int(j)
		if late != i:
			return "gift,%d,%s" % [late, str(p.bag[0])]
	return "pass"
static func _est(st: Dictionary, f: int, i: int) -> int:
	if f < 3:
		var mid: int = int(st.fields[f].mid)
		if mid < 0: return 0
		if (st.scout as Dictionary).has(i): return int(st.fields[f].hp)
		# public max, minus nothing we can be sure of except that a kill would have been announced
		return int(st.fields[f].hp) if (st.scout as Dictionary).has(i) else int(MONS[mid].hp)
	var j: int = _seat_of(st, f)
	if j < 0: return 0
	return int(st.players[j].vp)
static func _bot_pick(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var ord: Array = st.order
	var pos: int = ord.find(i)
	if pos < 0: pos = 0
	var n: int = ord.size()
	var dang: Array = _danger(st)
	var mem: Array = _allies(st, i)
	# swap out of a danger seat if we can
	var prefix := ""
	if dang.has(i) and ((p.items as Array).has("swap") or int(p.pieces) > 0):
		var safe: int = maxi(1, n - 2)
		prefix = "seat,%d|" % safe
	# ice a low-point ally in danger
	if _has_w(p, "ice"):
		for f in [3, 4]:
			var j: int = _seat_of(st, f)
			if j >= 0 and mem.has(j) and j != i and int(st.players[j].vp) <= 6:
				return prefix + "hit,%d,ice" % f
	# snipe a rival in a danger seat if their life is at most our best sure hit
	var best_w := "dagger"
	for w in p.bag:
		if int(WPOW.get(w, 0)) > int(WPOW.get(best_w, 0)): best_w = str(w)
	for f in [3, 4]:
		var j: int = _seat_of(st, f)
		if j < 0 or j == i or mem.has(j) or not st.players[j].alive: continue
		if int(st.players[j].vp) <= int(WPOW.get(best_w, 3)) and int(st.players[j].vp) >= 1:
			# only when the steal is worth it, or the monster queue is empty
			if int(st.players[j].vp) >= 8 or int(st.players[j].pieces) >= 2:
				return prefix + "hit,%d,%s" % [f, best_w]
	# monster fields: prefer a last hit
	var nf := 3
	var options: Array = []
	for f in nf:
		if int(st.fields[f].mid) < 0: continue
		var est: int = _est(st, f, i)
		# later seats can assume some earlier dagger damage, split across 3 fields
		if pos > 0 and not (st.scout as Dictionary).has(i):
			est = maxi(1, est - int((pos * 3) / 3))
		for w in (["dagger"] + (p.bag as Array)):
			var pw: int = int(WPOW.get(w, 0))
			if w == "bomb": pw = 0  # delayed; treat separately
			if w == "poison": pw = 1
			var over: int = pw - est
			var v: float = 0.0
			var mid: int = int(st.fields[f].mid)
			var worth: int = int(MONS[mid].hp)
			if pw > 0 and pw >= est:
				v = 40.0 + float(worth) - 0.4 * float(over)  # last-hit, less overkill better
				if w != "dagger": v += 1.0  # spend a special to secure it
			elif w == "poison":
				v = 8.0 + 0.2 * float(worth)
			elif w == "bomb":
				v = 6.0 + 0.15 * float(worth)
			else:
				v = 2.0 + 0.2 * float(worth) - 0.05 * float(est)  # chip
			# prefer the later-seat player not wasting a special on a chip
			if pos < n - 3 and w != "dagger" and pw < est: v -= 8.0
			v += 0.0001 * float(posmod(hash([int(st.seed), i, int(st.round), f, w]), 97))
			options.append({"id": "hit,%d,%s" % [f, w], "v": v})
		# twin swords 2+2 if two fields look finishable with 2
		if _has_w(p, "swords"):
			for g in range(f + 1, nf):
				if int(st.fields[g].mid) < 0: continue
				var e1: int = _est(st, f, i)
				var e2: int = _est(st, g, i)
				if e1 <= 2 and e2 <= 2:
					var worth2: int = int(MONS[int(st.fields[f].mid)].hp) + int(MONS[int(st.fields[g].mid)].hp)
					options.append({"id": "hit,%d,%d,swords" % [f, g], "v": 50.0 + float(worth2)})
	if options.is_empty():
		return prefix + "hit,0,dagger"
	options.sort_custom(func(a, b): return float(a.v) > float(b.v))
	return prefix + str(options[0].id)
static func _score_leader(st: Dictionary) -> int:
	var b := 0
	for j in _alive(st):
		if int(st.players[j].vp) > b: b = int(st.players[j].vp)
	return b
static func bot(st: Dictionary, i: int) -> String:
	if not st.players[i].alive: return "pass"
	match str(st.phase):
		"ally": return _bot_ally(st, i)
		"xfer": return _bot_xfer(st, i)
		"pick": return _bot_pick(st, i)
	return "pass"

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	if (st.pts as Array).is_empty():
		for i in st.n: sc.append(_score_of(st, i) if st.players[i].alive else 0.0)
	else:
		for v in st.pts: sc.append(float(v))
	return TG.rank_rows(st, sc)
static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var bits: Array = []
	if not p.alive: bits.append("out")
	else:
		bits.append("%.1f pts" % _score_of(st, i) if st.over else "%d vp" % int(p.vp))
		bits.append("%d Piece%s" % [int(p.pieces), "s" if int(p.pieces) != 1 else ""])
		if int(p.ally) >= 0: bits.append("allied")
	if st.over: bits.append("%d pay" % int(p.get("score_pts", 0)))
	return "  |  ".join(bits)

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.055, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var C: Array = []
	var info: Array = []
	var ph: String = str(st.phase)
	var mine_turn: bool = me >= 0 and not st.over and turn(st).has(me)
	var step := "All monsters are dead" if st.over else "Form an alliance of at most three, or play alone" if ph == "ally" else ("Transfer points, trade items or shop" if ph == "xfer" else "Choose a battlefield and a weapon")
	var who := "Game over" if st.over else ("Your move" if mine_turn else "Watching")
	C.append(_pill(0.0, -0.53, 1.0, "Round %d  |  %s  |  %s" % [mini(int(st.round), MAXR), step, who], "3a2a0c" if mine_turn else "2a2230"))
	info.append("Monster Night  round %d" % int(st.round))
	# click-tree options at the current depth
	var s: int = sel.size()
	var opts: Array = []
	if mine_turn:
		for m in moves(st, me):
			var pr: Array = m.parts
			if pr.size() <= s: continue
			var ok := true
			for q in s:
				if str(pr[q]) != str(sel[q]): ok = false
			if ok and not opts.has(str(pr[s])): opts.append(str(pr[s]))
	# queue of waiting monsters, small cards
	var q: Array = st.queue
	var nq: int = mini(6, q.size())
	for k in nq:
		var mid: int = int(q[k])
		var rev: bool = mid != 12 or bool(st.reaper) or k == 0
		C.append({"x": (float(k) - float(nq - 1) * 0.5) * 0.12, "z": -0.38, "w": 0.108, "d": 0.2, "h": 0.01, "col": "1d1a24", "gl": "monster", "gs": "boss" if mid == 12 else "queue",
			"txt": _mname(mid, rev), "gt": str(int(MONS[mid].hp)) if rev else "?", "act": "", "sel": "", "tip": "Waiting: %s" % _mname(mid, rev)})
	if q.size() > nq: C.append(_pill(0.44, -0.38, 0.1, "+%d more" % (q.size() - nq), "2a2230"))
	# three battlefields
	var scouted: bool = me >= 0 and (st.scout as Dictionary).has(me)
	for f in 3:
		var slot: Dictionary = st.fields[f]
		var mid: int = int(slot.mid)
		var lab: String = _flab(st, f)
		var lit: bool = opts.has(lab)
		var cell := {"x": (float(f) - 1.0) * 0.3, "z": -0.05, "w": 0.27, "d": 0.38, "h": 0.01, "col": "1d1a24", "gl": "monster", "gs": "empty", "txt": "", "gt": "",
			"act": lab if lit else "", "sel": "", "mine": s >= 1 and str(sel[0]) == lab, "tip": "Battlefield %d" % (f + 1)}
		if mid >= 0:
			var rev: bool = mid != 12 or bool(st.reaper)
			cell.gs = "boss" if mid == 12 else "field"
			cell.txt = _mname(mid, rev)
			cell.gt = (str(int(slot.hp)) if scouted else str(int(MONS[mid].hp))) if rev else "?"
			var lt: Array = _mloot(mid, rev)
			cell.ex = ", ".join(lt.map(func(w): return {"swords": "Swords", "bomb": "Bomb", "grenade": "Grenade", "poison": "Poison", "ice": "Ice", "piece": "Piece"}.get(w, str(w)))) if not lt.is_empty() else ""
			cell.tip = "%s on battlefield %d" % [cell.txt, f + 1]
		C.append(cell)
		C.append(_pill(cell.x, 0.19, 0.27, "Field %d" % (f + 1), "2a2230"))
	# attack order, high points first; the last two seats are open to attack
	var ord: Array = st.order
	var n: int = ord.size()
	var per_row: int = maxi(1, mini(n, 8))
	var ow: float = minf(0.118, 0.98 / maxf(1.0, float(per_row)) - 0.008)
	for k in n:
		var j: int = int(ord[k])
		var danger: bool = k >= n - 2 and n > 2
		var col := "5a3a28" if danger else "3e3528"
		if j == me: col = "6b5416"
		if not st.players[j].alive: col = "2a2420"
		var lab: String = "Order %s" % st.players[j].name
		var lit: bool = opts.has(lab)
		var row: int = k / per_row
		var cx: int = k % per_row
		var cnt: int = mini(per_row, n - row * per_row)
		C.append({"x": (float(cx) - float(cnt - 1) * 0.5) * (ow + 0.008), "z": 0.255 + 0.062 * float(row), "w": ow, "d": 0.056, "h": 0.012, "col": col,
			"txt": "%d %s" % [k + 1, str(st.players[j].name).substr(0, 7)], "act": lab if lit else "", "sel": "", "mine": j == me,
			"tip": "%s: %d points%s" % [st.players[j].name, int(st.players[j].vp), "  (can be attacked)" if danger else ""]})
	# the choice row: whatever the next click offers that is not already a card above
	var zb: float = 0.255 + 0.062 * float(ceil(float(n) / float(per_row))) + 0.02
	var rest: Array = opts.filter(func(o): return not (str(o).begins_with("Field ") or str(o).begins_with("Order ")))
	var wcol := {"Dagger": "6a6a72", "Poison": "3f8a54", "Ice": "3a6aa8", "Twin swords": "8a6a2a", "Grenade": "a8423a", "Time bomb": "6a3a7a"}
	var per: int = 4 if rest.size() <= 8 else 6
	var bw: float = 0.235 if per == 4 else 0.158
	if rest.size() > 18:
		info.append("%d more choices: use the move list." % (rest.size() - 18))
		rest = rest.slice(0, 18)
	for k in rest.size():
		var lab2: String = str(rest[k])
		var row2: int = k / per
		var cnt2: int = mini(per, rest.size() - row2 * per)
		var c2: String = str(wcol.get(lab2, "6b5a3a"))
		C.append({"x": (float(k % per) - float(cnt2 - 1) * 0.5) * (bw + 0.01), "z": zb + 0.066 * float(row2), "w": bw, "d": 0.06, "h": 0.012, "col": c2, "txt": lab2, "act": lab2, "sel": ""})
	if mine_turn:
		if s == 0 and ph == "pick": info.append("Click a battlefield or an open seat, then a weapon.")
		elif s >= 1 and ph == "pick": info.append("Now pick a weapon for %s." % str(sel[0]))
	if me >= 0 and not st.over:
		var p: Dictionary = st.players[me]
		var bag: Array = ["Dagger"]
		for w in p.bag: bag.append(str(WNAME.get(w, w)))
		for it in p.items: bag.append(str(INAME.get(it, it)))
		var zp: float = 0.55
		C.append(_pill(-0.33, zp, 0.32, "%d points  |  %d Piece%s" % [int(p.vp), int(p.pieces), "s" if int(p.pieces) != 1 else ""], "5a4420"))
		C.append(_pill(0.17, zp, 0.66, "Weapons: " + ", ".join(bag), "2a2230"))
		var mem: Array = _allies(st, me).filter(func(j): return j != me)
		if not mem.is_empty(): info.append("Allied with %s" % ", ".join(mem.map(func(j): return st.players[j].name)))
		if scouted:
			var bits: Array = []
			for f in 3:
				if int(st.fields[f].mid) >= 0: bits.append("field %d: %d" % [f + 1, int(st.fields[f].hp)])
			if not bits.is_empty(): info.append("Scouter: %s" % ", ".join(bits))
	info.append("Queue: %d waiting" % q.size())
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, _i: int) -> float:
	if str(st.phase) == "xfer": return 60.0
	if str(st.phase) == "ally": return 60.0
	return 90.0
