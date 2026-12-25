extends RefCounted
## S1 day 2 Rules Race (규칙 레이스). Official track, dice, jail, offices and group rules.
## Personal rules are a fixed menu of legal official-block sentences, not free typing.
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "House Rules Race"
const INTRO := ["House Rules Race.", "A twenty-space circuit. Each player registers one personal rule from a menu of legal official-block sentences. The shortest rule starts."]
const RULES := [
	"The official board is a loop of start, spaces 1 to 19, and finish back at the start square. Offices stand at 4, 8, 11 and 17. Jail sits in the centre.",
	"The ordinary die shows 1, 2, 2, 3, jail and escape. The special die shows 1, 2, 2, 3, 3, 3. Rolling jail marks your cell and sends you to jail. You leave by rolling escape or spending a ticket, then you roll at once to move.",
	"An office benefit is only for a dice arrival, not a rule move. You may take a ticket, roll again, or register or edit the single group rule (one yellow phrase, one blue, one green).",
	"Personal rules stay hidden except for the effect when they fire. Several may fire in one turn, in the original start order. A finished player's rule stops and their tickets are collected. Lead and last mean a unique first or last only. You cannot return to start once you have left, except by going to jail from start.",
	"Places pay +3, +2 and +1 for first, second and third. The last three places pay -1, -3 and -5, the official 12-player table (11th is -3) mapped onto the last three seats at a smaller table. Mid places are unchanged.",
	"The menu uses official block grammar and letter counts to set the start order. Coloured cells (red, blue, purple, yellow, green) follow a documented stand-in map: the official colour layout was printed on the board and was not listed by cell number.",
]

const OFFICES := [4, 8, 11, 17]
## Stand-in colours for spaces 1-19. Offices are uncoloured. Three cells of each colour, spaced around the circuit.
const COL := {1: "r", 2: "b", 3: "p", 5: "y", 6: "g", 7: "r", 9: "b", 10: "p", 12: "y", 13: "g", 14: "r", 15: "b", 16: "p", 18: "y", 19: "g"}
const XY := {0: Vector2(0, 0), 1: Vector2(0, 1), 2: Vector2(0, 2), 3: Vector2(0, 3), 4: Vector2(0, 4), 5: Vector2(0, 5), 6: Vector2(1, 5), 7: Vector2(2, 5), 8: Vector2(3, 5), 9: Vector2(4, 5), 10: Vector2(5, 5), 11: Vector2(5, 4), 12: Vector2(5, 3), 13: Vector2(5, 2), 14: Vector2(5, 1), 15: Vector2(5, 0), 16: Vector2(4, 0), 17: Vector2(3, 0), 18: Vector2(2, 0), 19: Vector2(1, 0)}
const FACE_N := ["1", "2", "2", "3", "jail", "esc"]
const FACE_S := ["1", "2", "2", "3", "3", "3"]
const YELLOW := [
	"All players, on their turn",
	"Players in jail, at any time",
	"Lead players, on their turn",
]
const BLUE := [
	"If the die shows jail, do not go to jail, then",
	"If the die shows 1, advance one, then",
	"If the die shows 2, advance two, then",
	"If the die shows 3, advance three, then",
	"Whenever another player goes to jail",
	"Pay one Piece, and",
	"Go back two spaces, and",
	"Discard an escape ticket, and",
	"Give up this roll, and",
]
const GREEN := [
	"you may advance one space",
	"you may take an escape ticket",
	"you may give a ticket to another player",
	"you may reroll",
	"you may move to the square of the player just ahead",
	"you may go back one space",
	"you may roll the special die",
	"you may send another player back one space",
]
const CHEX := {"r": "c45c5c", "b": "4a7ab5", "p": "6b5b95", "y": "c9a227", "g": "4a8f5c"}

## Each menu row: text, official letter count, condition, effect.
## Letters are the published Korean block counts for the blocks used.
static func menu() -> Array:
	return [
		{"t": "If the last player rolls a 2, I advance one space", "L": 26, "cw": "last", "all": 0, "obj": "roll", "face": "2", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the last player rolls a 1, I advance one space", "L": 26, "cw": "last", "all": 0, "obj": "roll", "face": "1", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the last player rolls a 3, I advance one space", "L": 26, "cw": "last", "all": 0, "obj": "roll", "face": "3", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the last player rolls jail, I move to the nearest office", "L": 36, "cw": "last", "all": 0, "obj": "roll", "face": "jail", "verb": "out", "ew": "me", "qty": 0, "dest": "office", "act": "move"},
		{"t": "If the lead player rolls a 2, I advance one space", "L": 26, "cw": "lead", "all": 0, "obj": "roll", "face": "2", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the lead player rolls jail, I advance one space", "L": 27, "cw": "lead", "all": 0, "obj": "roll", "face": "jail", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the next player in order rolls a 2, I advance one space", "L": 29, "cw": "next", "all": 0, "obj": "roll", "face": "2", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the next player in order rolls jail, I take an escape ticket", "L": 34, "cw": "next", "all": 0, "obj": "roll", "face": "jail", "verb": "out", "ew": "me", "qty": 0, "dest": "ticket", "act": "get"},
		{"t": "If a player in jail uses an escape ticket, I advance one space", "L": 30, "cw": "jail", "all": 0, "obj": "ticket", "face": "", "verb": "use", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If a player in jail escapes, I move to the nearest office", "L": 33, "cw": "jail", "all": 0, "obj": "", "face": "", "verb": "free", "ew": "me", "qty": 0, "dest": "office", "act": "move"},
		{"t": "If a player on my space rolls a 3, I advance one space", "L": 32, "cw": "same", "all": 0, "obj": "roll", "face": "3", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the last player is moved by a group rule, I play the special die on my next turn", "L": 39, "cw": "last", "all": 0, "obj": "group", "face": "", "verb": "moved", "ew": "me", "qty": 0, "dest": "", "act": "special"},
		{"t": "If the lead player is moved by a personal rule, I advance one space", "L": 27, "cw": "lead", "all": 0, "obj": "personal", "face": "", "verb": "moved", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the last player is trapped in jail, I take an escape ticket", "L": 25, "cw": "last", "all": 0, "obj": "", "face": "jail", "verb": "trap", "ew": "me", "qty": 0, "dest": "ticket", "act": "get"},
		{"t": "If the next player in order discards an escape ticket, the last player retreats ten spaces", "L": 30, "cw": "next", "all": 0, "obj": "ticket", "face": "", "verb": "discard", "ew": "last", "qty": 10, "dest": "step", "act": "back"},
		{"t": "If a player on my space uses an escape ticket, I move to the nearest red space", "L": 42, "cw": "same", "all": 0, "obj": "ticket", "face": "", "verb": "use", "ew": "me", "qty": 0, "dest": "r", "act": "move"},
		{"t": "If the lead player rolls escape, I advance one space", "L": 27, "cw": "lead", "all": 0, "obj": "roll", "face": "esc", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If any player rolls jail, I advance one space", "L": 22, "cw": "", "all": 1, "obj": "roll", "face": "jail", "verb": "out", "ew": "me", "qty": 1, "dest": "step", "act": "fwd"},
		{"t": "If the last player rolls a 2, I take an escape ticket", "L": 30, "cw": "last", "all": 0, "obj": "roll", "face": "2", "verb": "out", "ew": "me", "qty": 0, "dest": "ticket", "act": "get"},
		{"t": "If the lead player rolls a 3, I move to the nearest office", "L": 36, "cw": "lead", "all": 0, "obj": "roll", "face": "3", "verb": "out", "ew": "me", "qty": 0, "dest": "office", "act": "move"},
	]

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({"name": names[i], "pos": 0, "jail": false, "mark": 0, "tickets": 0, "left": false, "done": false, "rule": -1, "special": false, "pieces": 3})
	return {
		"n": n, "players": P, "over": false, "rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "phase": "pick", "wait": "pick", "cur": 0, "order": range(n),
		"fin": [], "group": [], "clock": 0, "gy": -1, "gb": -1, "office": false, "gpend": "",
		"gtgt": "", "must_roll": false, "skip_roll": false, "landed_office": false,
	}

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	if str(st.phase) == "pick":
		return range(int(st.n)).filter(func(i): return int(st.players[i].rule) < 0)
	if str(st.phase) == "play":
		return [int(st.cur)]
	return []

static func moves(st: Dictionary, i: int) -> Array:
	var M: Array = []
	if str(st.phase) == "pick":
		var rows: Array = menu()
		for k in rows.size():
			M.append({"id": "p:%d" % k, "parts": ["%s (%d)" % [rows[k].t, int(rows[k].L)]]})
		return M
	if i != int(st.cur) or st.over:
		return M
	var p: Dictionary = st.players[i]
	var w: String = str(st.wait)
	if w == "act":
		if bool(p.jail) and int(p.tickets) > 0 and not bool(st.must_roll):
			M.append({"id": "ticket", "parts": ["Spend an escape ticket"]})
		if not bool(st.skip_roll):
			M.append({"id": "roll", "parts": ["Roll"]})
		if _can_cost_group(st, i) and not bool(st.must_roll):
			M.append({"id": "guse", "parts": [_cost_lab(st)]})
		return M
	if w == "office":
		M.append({"id": "oticket", "parts": ["Take an escape ticket"]})
		M.append({"id": "oroll", "parts": ["Roll again"]})
		M.append({"id": "ogroup", "parts": ["Register or edit the group rule"]})
		return M
	if w == "gy":
		for k in YELLOW.size():
			M.append({"id": "gy:%d" % k, "parts": [YELLOW[k]]})
		return M
	if w == "gb":
		for k in BLUE.size():
			M.append({"id": "gb:%d" % k, "parts": [BLUE[k]]})
		return M
	if w == "gg":
		for k in GREEN.size():
			M.append({"id": "gg:%d" % k, "parts": [GREEN[k]]})
		return M
	if w == "gopt":
		M.append({"id": "gno", "parts": ["Decline the group benefit"]})
		var g: int = int((st.group as Array)[2]) if (st.group as Array).size() == 3 else 0
		if g == 2 or g == 7:
			for j in st.n:
				if j != i and not bool(st.players[j].done):
					var lab := "Give a ticket to %s" if g == 2 else "Send %s back one"
					M.append({"id": "gyes:%d" % j, "parts": [lab % st.players[j].name]})
		else:
			M.append({"id": "gyes", "parts": ["Take the group benefit"]})
		return M
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var lines: Array = []
	if str(st.phase) == "pick":
		for k in mv.keys():
			var i := int(k)
			var id := str(mv[k])
			if int(st.players[i].rule) >= 0:
				continue
			if id.begins_with("p:"):
				st.players[i].rule = int(id.substr(2))
		if range(int(st.n)).all(func(i): return int(st.players[i].rule) >= 0):
			_start_race(st, lines)
		return lines
	if st.over:
		return lines
	var i: int = int(st.cur)
	var id := str(mv[i] if mv.has(i) else (mv.values()[0] if not mv.is_empty() else ""))
	var w: String = str(st.wait)
	if w == "act":
		if id == "ticket":
			_use_ticket(st, i, lines)
		elif id == "guse":
			_use_cost_group(st, i, lines)
		else:
			_do_roll(st, i, lines)
	elif w == "office":
		if id == "oticket":
			st.players[i].tickets = int(st.players[i].tickets) + 1
			lines.append("%s takes an escape ticket." % st.players[i].name)
			_after_choice(st, lines)
		elif id == "oroll":
			st.must_roll = true
			st.landed_office = false
			st.wait = "act"
			lines.append("%s will roll again." % st.players[i].name)
		elif id == "ogroup":
			st.wait = "gy"
			st.gy = -1
			st.gb = -1
	elif w == "gy":
		if id.begins_with("gy:"):
			st.gy = int(id.substr(3))
			st.wait = "gb"
	elif w == "gb":
		if id.begins_with("gb:"):
			st.gb = int(id.substr(3))
			st.wait = "gg"
	elif w == "gg":
		if id.begins_with("gg:"):
			st.group = [int(st.gy), int(st.gb), int(id.substr(3))]
			lines.append("Group rule: %s %s %s." % [YELLOW[int(st.gy)], BLUE[int(st.gb)], GREEN[int((st.group as Array)[2])]])
			_after_choice(st, lines)
	elif w == "gopt":
		var why := str(st.gpend)
		if id == "gno":
			st.gpend = ""
			_resume_after_gopt(st, i, why, lines)
		elif id.begins_with("gyes"):
			var tgt := int(id.substr(5)) if id.find(":") >= 0 else -1
			_take_green(st, i, tgt, lines)
			st.gpend = ""
			_resume_after_gopt(st, i, why, lines)
	_check_end(st, lines)
	return lines

static func bot(st: Dictionary, i: int) -> String:
	var M: Array = moves(st, i)
	if M.is_empty():
		return "roll"
	if str(st.phase) == "pick":
		var prefs: Array = [17, 13, 0, 4, 5, 8, 18, 3, 7, 11, 1, 6]
		XRng.shuffle(prefs, XRng.new(hash([int(st.seed), 41])))
		return "p:%d" % int(prefs[TG.rot(st, i) % prefs.size()])
	var w: String = str(st.wait)
	var p: Dictionary = st.players[i]
	if w == "act":
		if bool(p.jail) and int(p.tickets) > 0 and not bool(st.must_roll):
			return "ticket"
		if _can_cost_group(st, i) and not bool(st.must_roll):
			var b: int = int((st.group as Array)[1])
			# Give up a roll only when already close to the finish or uniquely last and the benefit is strong.
			if b == 8:
				if int(p.pos) >= 17 or _unique(st, "last") == i:
					return "guse"
			elif b == 5 and int(p.pieces) > 1:
				return "guse"
			elif b == 6:
				pass
			elif b == 7 and int(p.tickets) > 1:
				return "guse"
		return "roll"
	if w == "office":
		if int(p.tickets) == 0 and int(p.pos) < 17:
			return "oticket"
		if (st.group as Array).is_empty() or _unique(st, "lead") == i:
			return "ogroup"
		return "oroll"
	if w == "gy":
		if _unique(st, "lead") == i or int(p.pos) >= 12:
			return "gy:2"
		return "gy:0"
	if w == "gb":
		return "gb:0"
	if w == "gg":
		if _unique(st, "lead") == i:
			return "gg:6"
		return "gg:0"
	if w == "gopt":
		var g: int = int((st.group as Array)[2]) if (st.group as Array).size() == 3 else 0
		if bool(st.landed_office) and g in [0, 4, 5]:
			return "gno"
		if g == 5:
			return "gno"
		if g == 2 or g == 7:
			var tgt := _unique(st, "lead")
			if tgt == i or tgt < 0:
				tgt = _ahead(st, i)
			if tgt < 0 or tgt == i:
				# give a ticket to the unique last when giving; otherwise skip
				if g == 2:
					tgt = _unique(st, "last")
					if tgt >= 0 and tgt != i and not bool(st.players[tgt].done):
						return "gyes:%d" % tgt
				return "gno"
			if bool(st.players[tgt].done):
				return "gno"
			return "gyes:%d" % tgt
		return "gyes"
	return str(M[0].id)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in st.n:
		var e: float = _eff(st, i)
		sc.append(float(st.players[i].pieces) * 10.0 + e)
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	var where := _where(p)
	var rule := ""
	if int(p.rule) >= 0:
		rule = menu()[int(p.rule)].t
	return "%s  %s  %d ticket(s)  %d Pieces%s" % [p.name, where, int(p.tickets), int(p.pieces), (".  " + rule) if rule != "" else ""]

const PCOL := ["c45c5c", "4a7ab5", "e0c24a", "4a8f5c", "9a6bc0", "e08a3a", "3fb8b0", "d86a9a"]

static func _hp(x: float, z: float, w: float, d: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": d, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, _sel: Array = []) -> Dictionary:
	var C: Array = []
	var s := 0.19
	var tw := 0.165
	for cell in 20:
		var v: Vector2 = XY[cell]
		var col := "d8d2c4" if cell == 0 else ("c4a574" if OFFICES.has(cell) else "9a9488")
		if COL.has(cell):
			col = CHEX[COL[cell]]
		var lab := "S" if cell == 0 else str(cell)
		if OFFICES.has(cell):
			lab = "%d  office" % cell
		C.append({"x": (v.x - 2.5) * s, "z": (v.y - 2.5) * s, "w": tw, "d": tw, "h": 0.03, "col": col, "txt": lab, "act": "", "sel": ""})
	# jail cage in the middle: dark block with the jailed pawns inside
	C.append({"x": 0.0, "z": 0.1, "w": 0.34, "d": 0.2, "h": 0.03, "col": "3a2e2e", "txt": "JAIL", "act": "", "sel": "", "tip": "Jail: roll escape or spend a ticket to leave"})
	# group rule, last roll and the turn banner in the middle
	var cur: int = int(st.cur)
	var mine_turn: bool = me >= 0 and not bool(st.over) and str(st.phase) != "pick" and cur == me
	var banner := "Register a personal rule" if str(st.phase) == "pick" else ("Your turn" if mine_turn else "%s to play" % st.players[cur].name)
	if bool(st.over):
		banner = "Race over"
	C.append(_hp(0.0, -0.32, 0.6, 0.07, banner, "7a5a14" if mine_turn else "2a2230"))
	var lr: Variant = st.get("last", null)
	if lr != null and str(st.phase) != "pick":
		var f: String = str(lr.face)
		C.append({"x": -0.2, "z": -0.14, "w": 0.1, "d": 0.1, "h": 0.01, "col": "3a8ad0" if bool(lr.sp) else "f4efe2", "txt": f, "gl": "die", "gt": f, "act": "", "sel": "", "tip": "Last roll by %s" % st.players[int(lr.who)].name})
		C.append(_hp(-0.04, -0.14, 0.2, 0.06, str(st.players[int(lr.who)].name), "2a2230"))
	var gtxt := "No group rule yet"
	if (st.group as Array).size() == 3:
		gtxt = "Group: %s %s %s" % [YELLOW[int(st.group[0])], BLUE[int(st.group[1])], GREEN[int(st.group[2])]]
	C.append(_hp(0.0, -0.245, 0.7, 0.07, gtxt, "1c2a24"))
	# pawns: one gold chip per player, grouped on their square along the lower edge
	var at: Dictionary = {}
	for i in int(st.n):
		var p: Dictionary = st.players[i]
		var key := -1 if bool(p.jail) else (0 if bool(p.done) else int(p.pos))
		if not at.has(key):
			at[key] = []
		(at[key] as Array).append(i)
	for key in at.keys():
		var grp: Array = at[key]
		var cnt: int = grp.size()
		var pw := 0.062 if cnt <= 2 else 0.044
		for q in cnt:
			var i2: int = grp[q]
			var px: float
			var pz: float
			if int(key) == -1:
				px = (float(q) - float(cnt - 1) * 0.5) * 0.06
				pz = 0.13
			else:
				var vv: Vector2 = XY[int(key)]
				var perrow: int = mini(cnt, 4)
				var row: int = q / 4
				px = (vv.x - 2.5) * s + (float(q % 4) - float(perrow - 1) * 0.5) * (pw + 0.004)
				pz = (vv.y - 2.5) * s + 0.045 - float(row) * (pw + 0.004)
			var pl: Dictionary = st.players[i2]
			C.append({"x": px, "z": pz, "w": pw, "d": pw, "h": 0.06, "col": PCOL[i2 % PCOL.size()], "txt": str(pl.name).substr(0, 1), "tip": "%s  %s  %d ticket(s)" % [pl.name, _where(pl), int(pl.tickets)], "mine": i2 == me, "act": "", "sel": ""})
	# tickets for you
	if me >= 0 and me < int(st.n):
		var mp: Dictionary = st.players[me]
		C.append(_hp(0.0, 0.26, 0.6, 0.05, "You: %s   %d ticket(s)" % [_where(mp), int(mp.tickets)], "2a2230"))
		if int(mp.rule) >= 0:
			C.append(_hp(0.0, 0.325, 0.74, 0.06, "Your rule: %s" % menu()[int(mp.rule)].t, "3a2a0c"))
	var info: Array = []
	if st.over:
		info.append("Over")
	elif str(st.phase) == "pick":
		info.append("Register a personal rule. Shorter letter counts start first.")
	else:
		info.append("Turn: %s.  %s" % [st.players[int(st.cur)].name, _wait_lab(st)])
		if (st.group as Array).size() == 3:
			info.append("Group: %s %s %s." % [YELLOW[int(st.group[0])], BLUE[int(st.group[1])], GREEN[int(st.group[2])]])
		else:
			info.append("No group rule yet.")
	for i in st.n:
		var shown := seat_info(st, i) if i == me else "%s  %s  %d ticket(s)" % [st.players[i].name, _where(st.players[i]), int(st.players[i].tickets)]
		info.append(shown)
	if me >= 0 and me < int(st.n) and int(st.players[me].rule) >= 0 and str(st.phase) != "pick":
		info.append("Your rule: %s" % menu()[int(st.players[me].rule)].t)
	return {"cells": C, "info": info}

static func decision_sec(st: Dictionary, _i: int) -> float:
	return 90.0 if str(st.wait) in ["office", "gy", "gb", "gg", "gopt", "pick"] or str(st.phase) == "pick" else 60.0

static func on_timeout(st: Dictionary, i: int) -> String:
	return bot(st, i)

static func _start_race(st: Dictionary, lines: Array) -> void:
	var rows: Array = menu()
	var order: Array = range(int(st.n))
	order.sort_custom(func(a, b):
		var la: int = int(rows[int(st.players[a].rule)].L)
		var lb: int = int(rows[int(st.players[b].rule)].L)
		if la != lb:
			return la < lb
		return TG.rot(st, a) < TG.rot(st, b)
	)
	st.order = order
	st.phase = "play"
	st.cur = int(order[0])
	st.wait = "act"
	st.must_roll = false
	st.skip_roll = false
	var names: Array = []
	for i in order:
		names.append("%s (%d)" % [st.players[i].name, int(rows[int(st.players[i].rule)].L)])
	lines.append("Start order: %s." % ", ".join(names))

static func _where(p: Dictionary) -> String:
	if bool(p.done):
		return "finished"
	if bool(p.jail):
		return "jail (mark %d)" % int(p.mark)
	if int(p.pos) == 0:
		return "start"
	return "space %d" % int(p.pos)

static func _wait_lab(st: Dictionary) -> String:
	var w := str(st.wait)
	if w == "act":
		return "roll or leave jail"
	if w == "office":
		return "office benefit"
	if w == "gy" or w == "gb" or w == "gg":
		return "editing the group rule"
	if w == "gopt":
		return "group benefit"
	return w

static func _eff(st: Dictionary, i: int) -> float:
	var p: Dictionary = st.players[i]
	if bool(p.done):
		var k: int = (st.fin as Array).find(i)
		return 100.0 - float(k if k >= 0 else 99)
	if bool(p.jail):
		return -1.0
	return float(p.pos)

static func _unique(st: Dictionary, mode: String) -> int:
	var best_i := -1
	var best := 0.0
	var nfound := 0
	for i in st.n:
		if mode == "last" and bool(st.players[i].done):
			continue
		var e: float = _eff(st, i)
		if best_i < 0 or (mode == "lead" and e > best) or (mode == "last" and e < best):
			best = e
			best_i = i
			nfound = 1
		elif is_equal_approx(e, best):
			nfound += 1
	return best_i if nfound == 1 else -1

static func _next_of(st: Dictionary, i: int) -> int:
	var order: Array = st.order
	var n: int = order.size()
	var at: int = order.find(i)
	for k in n - 1:
		var j: int = int(order[posmod(at + 1 + k, n)])
		if not bool(st.players[j].done):
			return j
	return -1

static func _ahead(st: Dictionary, i: int) -> int:
	# player ranked immediately ahead of i, among the unfinished plus finishers
	var idx: Array = range(int(st.n))
	idx.sort_custom(func(a, b): return _eff(st, a) > _eff(st, b))
	for k in idx.size():
		if int(idx[k]) == i:
			return int(idx[k - 1]) if k > 0 else -1
	return -1

static func _subjects(st: Dictionary, owner: int, who: String, all_flag: int) -> Array:
	if all_flag == 1 and who == "":
		var evy: Array = []
		for i in st.n:
			if not bool(st.players[i].done):
				evy.append(i)
		return evy
	if who == "me":
		return [owner]
	if who == "lead":
		var L: int = _unique(st, "lead")
		return [L] if L >= 0 else []
	if who == "last":
		var T: int = _unique(st, "last")
		return [T] if T >= 0 else []
	if who == "next":
		var N: int = _next_of(st, owner)
		return [N] if N >= 0 else []
	if who == "same":
		var out: Array = []
		var op: Dictionary = st.players[owner]
		for j in st.n:
			if j == owner or bool(st.players[j].done):
				continue
			if bool(op.jail) and bool(st.players[j].jail):
				out.append(j)
			elif not bool(op.jail) and not bool(st.players[j].jail) and int(op.pos) == int(st.players[j].pos):
				out.append(j)
		return out
	if who == "jail":
		var js: Array = []
		for j in st.n:
			if bool(st.players[j].jail):
				js.append(j)
		return js
	return []

static func _match(st: Dictionary, r: Dictionary, ev: Dictionary, owner: int) -> bool:
	var sub: Array = _subjects(st, owner, str(r.cw), int(r.all))
	if not sub.has(int(ev.who)):
		return false
	var verb := str(r.verb)
	var obj := str(r.obj)
	var face := str(r.face)
	var t := str(ev.t)
	if verb == "out":
		if t != "roll":
			return false
		if obj == "special":
			return bool(ev.special)
		if obj == "roll" or obj == "":
			return face == "" or str(ev.face) == face
		return false
	if verb == "trap":
		return t == "trap"
	if verb == "free":
		return t == "free"
	if verb == "use":
		return t == "use"
	if verb == "discard":
		return t == "discard"
	if verb == "moved":
		return t == "moved" and str(ev.by) == obj
	return false

static func _fire(st: Dictionary, ev: Dictionary, lines: Array) -> void:
	var q: Array = [ev]
	var guard := 0
	while not q.is_empty() and guard < 16:
		guard += 1
		var e: Dictionary = q.pop_front()
		for owner in st.order:
			if bool(st.players[owner].done):
				continue
			var ri: int = int(st.players[owner].rule)
			if ri < 0:
				continue
			var r: Dictionary = menu()[ri]
			if _match(st, r, e, owner):
				for nx in _effect(st, r, owner, lines):
					q.append(nx)

static func _effect(st: Dictionary, r: Dictionary, owner: int, lines: Array) -> Array:
	var out: Array = []
	var targets: Array = _subjects(st, owner, str(r.ew), 0)
	var act := str(r.act)
	var dest := str(r.dest)
	var qty: int = int(r.qty)
	for t in targets:
		if bool(st.players[t].done):
			continue
		if act == "special":
			st.players[t].special = true
			lines.append("%s will play the special die next." % st.players[t].name)
			continue
		if act == "get" and dest == "ticket":
			st.players[t].tickets = int(st.players[t].tickets) + 1
			lines.append("%s gains an escape ticket." % st.players[t].name)
			continue
		if act == "discard" and dest == "ticket":
			if int(st.players[t].tickets) > 0:
				st.players[t].tickets = int(st.players[t].tickets) - 1
				lines.append("%s discards an escape ticket." % st.players[t].name)
				out.append({"t": "discard", "who": t, "face": "", "special": false, "by": ""})
			continue
		if act == "fwd" or act == "back" or act == "move":
			var ev2 := _relocate(st, t, act, dest, qty, "personal")
			if not ev2.is_empty():
				out.append(ev2)
				lines.append("%s is moved by a personal rule to %s." % [st.players[t].name, _where(st.players[t])])
	return out

static func _relocate(st: Dictionary, i: int, act: String, dest: String, qty: int, by: String) -> Dictionary:
	var p: Dictionary = st.players[i]
	if bool(p.done):
		return {}
	# A rule move lifts a token out of jail rather than returning it to the marker first.
	if bool(p.jail):
		p.jail = false
		p.pos = int(p.mark)
		if int(p.pos) > 0:
			p.left = true
	var from: int = int(p.pos)
	if act == "fwd":
		_walk(st, i, qty, by)
	elif act == "back":
		_walk(st, i, -qty, by)
	elif act == "move":
		var to: int = _nearest(from, dest)
		p.pos = to
		if to > 0:
			p.left = true
		if to >= 20:
			_finish_player(st, i)
	if bool(p.done) or int(p.pos) != from or by != "":
		return {"t": "moved", "who": i, "face": "", "special": false, "by": by}
	return {}

static func _walk(st: Dictionary, i: int, steps: int, _by: String) -> void:
	var p: Dictionary = st.players[i]
	if bool(p.done) or bool(p.jail):
		return
	var pos: int = int(p.pos)
	if steps > 0:
		var nxt: int = pos + steps
		if nxt >= 20:
			_finish_player(st, i)
		else:
			p.pos = nxt
			if nxt > 0:
				p.left = true
	else:
		var nxt2: int = pos + steps
		if nxt2 <= 0:
			p.pos = 0 if not bool(p.left) else 1
		else:
			p.pos = nxt2

static func _finish_player(st: Dictionary, i: int) -> void:
	var p: Dictionary = st.players[i]
	if bool(p.done):
		return
	p.done = true
	p.jail = false
	p.pos = 20
	p.tickets = 0
	(st.fin as Array).append(i)

static func _nearest(pos: int, kind: String) -> int:
	if kind == "step" or kind == "":
		return pos
	var best := pos
	var best_d := 99
	var found := false
	for t in range(1, 20):
		var ok := (kind == "office" and OFFICES.has(t)) or (COL.has(t) and str(COL[t]) == kind)
		if not ok:
			continue
		var d: int = absi(t - pos)
		var fwd: bool = t >= pos
		if not found or d < best_d or (d == best_d and fwd):
			best_d = d
			best = t
			found = true
	return best if found else pos

static func _roll_face(st: Dictionary, special: bool) -> String:
	st.clock = int(st.clock) + 1
	var R := XRng.new(hash([int(st.seed), int(st.clock), 13]))
	var faces: Array = FACE_S if special else FACE_N
	return str(faces[R.pick_i(faces.size())])

static func _use_ticket(st: Dictionary, i: int, lines: Array) -> void:
	var p: Dictionary = st.players[i]
	if int(p.tickets) <= 0 or not bool(p.jail):
		return
	p.tickets = int(p.tickets) - 1
	p.jail = false
	p.pos = int(p.mark)
	if int(p.pos) > 0:
		p.left = true
	lines.append("%s spends a ticket and leaves jail at space %d." % [p.name, int(p.pos)])
	_fire(st, {"t": "use", "who": i, "face": "", "special": false, "by": ""}, lines)
	_fire(st, {"t": "free", "who": i, "face": "", "special": false, "by": ""}, lines)
	st.must_roll = true
	st.wait = "act"

static func _do_roll(st: Dictionary, i: int, lines: Array) -> void:
	var p: Dictionary = st.players[i]
	var special: bool = bool(p.special) and not bool(p.jail)
	if special:
		p.special = false
	var face: String = _roll_face(st, special)
	st["last"] = {"who": i, "face": face, "sp": special}
	var die := "special die" if special else "die"
	lines.append("%s rolls %s on the %s." % [p.name, _face_lab(face), die])
	st.landed_office = false
	if bool(p.jail):
		_fire(st, {"t": "roll", "who": i, "face": face, "special": special, "by": ""}, lines)
		if face == "esc":
			p.jail = false
			p.pos = int(p.mark)
			if int(p.pos) > 0:
				p.left = true
			lines.append("%s escapes to space %d." % [p.name, int(p.pos)])
			_fire(st, {"t": "free", "who": i, "face": "", "special": false, "by": ""}, lines)
			st.must_roll = true
			st.wait = "act"
			return
		lines.append("%s stays in jail." % p.name)
		_after_choice(st, lines)
		return
	if face == "esc":
		_fire(st, {"t": "roll", "who": i, "face": face, "special": special, "by": ""}, lines)
		_maybe_group_after_roll(st, i, face, lines)
		if str(st.wait) == "gopt":
			return
		_after_choice(st, lines)
		return
	if face == "jail":
		if _group_blocks_jail(st, i):
			lines.append("The group rule keeps %s out of jail." % p.name)
			_fire(st, {"t": "roll", "who": i, "face": face, "special": special, "by": ""}, lines)
			_offer_green(st, i, "after_roll")
			if str(st.wait) == "gopt":
				return
			_after_choice(st, lines)
			return
		p.mark = int(p.pos)
		p.jail = true
		lines.append("%s is sent to jail from space %d." % [p.name, int(p.mark)])
		_fire(st, {"t": "roll", "who": i, "face": face, "special": special, "by": ""}, lines)
		_fire(st, {"t": "trap", "who": i, "face": "jail", "special": false, "by": ""}, lines)
		_notify_jail_group(st, i, lines)
		if str(st.wait) == "gopt":
			return
		_after_choice(st, lines)
		return
	var steps: int = int(face)
	_walk(st, i, steps, "dice")
	if not bool(p.done) and not bool(p.jail) and OFFICES.has(int(p.pos)):
		st.landed_office = true
	_fire(st, {"t": "roll", "who": i, "face": face, "special": special, "by": ""}, lines)
	_fire(st, {"t": "moved", "who": i, "face": "", "special": false, "by": "dice"}, lines)
	_maybe_group_after_roll(st, i, face, lines)
	if str(st.wait) == "gopt":
		return
	_maybe_office(st, i, lines)

static func _face_lab(face: String) -> String:
	if face == "esc":
		return "escape"
	if face == "jail":
		return "jail"
	return face

static func _group_on_turn(st: Dictionary, i: int) -> bool:
	if (st.group as Array).size() != 3:
		return false
	var y: int = int(st.group[0])
	if y == 0:
		return true
	if y == 1:
		return bool(st.players[i].jail)
	if y == 2:
		# (들) allows tied leads for the group rule
		var e: float = _eff(st, i)
		for j in st.n:
			if j != i and _eff(st, j) > e + 0.001:
				return false
		return true
	return false

static func _group_blocks_jail(st: Dictionary, i: int) -> bool:
	return (st.group as Array).size() == 3 and int(st.group[1]) == 0 and _group_on_turn(st, i)

static func _maybe_group_after_roll(st: Dictionary, i: int, face: String, _lines: Array) -> void:
	if (st.group as Array).size() != 3 or not _group_on_turn(st, i):
		return
	var b: int = int(st.group[1])
	if b >= 1 and b <= 3 and face == str(b):
		# The blue phrase restates the die move, then the green benefit may be taken.
		_offer_green(st, i, "after_roll")

static func _notify_jail_group(st: Dictionary, jailed: int, _lines: Array) -> void:
	if (st.group as Array).size() != 3 or int(st.group[1]) != 4:
		return
	# Offer the benefit to the current player if they qualify, otherwise skip off-turn offers (they act on their own turn).
	var i: int = int(st.cur)
	if i == jailed:
		return
	if _group_on_turn(st, i) or (int(st.group[0]) == 1 and bool(st.players[i].jail)):
		_offer_green(st, i, "jail_other")

static func _can_cost_group(st: Dictionary, i: int) -> bool:
	if (st.group as Array).size() != 3:
		return false
	var b: int = int(st.group[1])
	if b < 5 or b > 8:
		return false
	if not _group_on_turn(st, i):
		return false
	if b == 5 and int(st.players[i].pieces) <= 0:
		return false
	if b == 7 and int(st.players[i].tickets) <= 0:
		return false
	return true

static func _cost_lab(st: Dictionary) -> String:
	var b: int = int(st.group[1])
	return "Use the group rule: %s %s" % [BLUE[b], GREEN[int(st.group[2])]]

static func _use_cost_group(st: Dictionary, i: int, lines: Array) -> void:
	var b: int = int(st.group[1])
	var p: Dictionary = st.players[i]
	if b == 5:
		p.pieces = int(p.pieces) - 1
		lines.append("%s pays one Piece." % p.name)
	elif b == 6:
		var ev := _relocate(st, i, "back", "step", 2, "group")
		lines.append("%s goes back two spaces under the group rule." % p.name)
		if not ev.is_empty():
			_fire(st, ev, lines)
	elif b == 7:
		p.tickets = int(p.tickets) - 1
		lines.append("%s discards an escape ticket." % p.name)
		_fire(st, {"t": "discard", "who": i, "face": "", "special": false, "by": ""}, lines)
	elif b == 8:
		st.skip_roll = true
		lines.append("%s gives up this roll." % p.name)
	_offer_green(st, i, "cost")
	if str(st.wait) != "gopt":
		if bool(st.skip_roll):
			_after_choice(st, lines)
		# else they still need to roll, wait stays act

static func _offer_green(st: Dictionary, i: int, why: String) -> void:
	st.gpend = why
	st.wait = "gopt"

static func _take_green(st: Dictionary, i: int, tgt: int, lines: Array) -> void:
	var g: int = int(st.group[2])
	var p: Dictionary = st.players[i]
	if g == 0:
		var ev := _relocate(st, i, "fwd", "step", 1, "group")
		lines.append("%s advances one space under the group rule." % p.name)
		if not ev.is_empty():
			_fire(st, ev, lines)
	elif g == 1:
		p.tickets = int(p.tickets) + 1
		lines.append("%s takes an escape ticket under the group rule." % p.name)
	elif g == 2 and tgt >= 0 and tgt != i and not bool(st.players[tgt].done):
		if int(p.tickets) > 0:
			p.tickets = int(p.tickets) - 1
			st.players[tgt].tickets = int(st.players[tgt].tickets) + 1
			lines.append("%s gives a ticket to %s." % [p.name, st.players[tgt].name])
			_fire(st, {"t": "discard", "who": i, "face": "", "special": false, "by": ""}, lines)
	elif g == 3:
		st.must_roll = true
		lines.append("%s will reroll." % p.name)
	elif g == 4:
		var a: int = _ahead(st, i)
		if a >= 0:
			# move to that player's current cell; if they are in jail, go to their marker
			var dest: int = int(st.players[a].mark) if bool(st.players[a].jail) else int(st.players[a].pos)
			if bool(p.jail):
				p.jail = false
			p.pos = dest
			if dest > 0:
				p.left = true
			if dest >= 20:
				_finish_player(st, i)
			lines.append("%s moves to %s's space." % [p.name, st.players[a].name])
			_fire(st, {"t": "moved", "who": i, "face": "", "special": false, "by": "group"}, lines)
	elif g == 5:
		var ev2 := _relocate(st, i, "back", "step", 1, "group")
		lines.append("%s goes back one space under the group rule." % p.name)
		if not ev2.is_empty():
			_fire(st, ev2, lines)
	elif g == 6:
		p.special = true
		if str(st.gpend) == "after_roll" or str(st.gpend) == "cost":
			# use it on a following roll this turn if one is still to come; otherwise next turn
			pass
		lines.append("%s will use the special die." % p.name)
	elif g == 7 and tgt >= 0 and tgt != i and not bool(st.players[tgt].done):
		var ev3 := _relocate(st, tgt, "back", "step", 1, "group")
		lines.append("%s sends %s back one space." % [p.name, st.players[tgt].name])
		if not ev3.is_empty():
			_fire(st, ev3, lines)

static func _resume_after_gopt(st: Dictionary, i: int, why: String, lines: Array) -> void:
	if bool(st.must_roll) and not bool(st.players[i].done):
		st.wait = "act"
		return
	if bool(st.skip_roll):
		_after_choice(st, lines)
		return
	if why == "cost":
		st.wait = "act"
		return
	_maybe_office(st, i, lines)

static func _maybe_office(st: Dictionary, i: int, lines: Array) -> void:
	var p: Dictionary = st.players[i]
	if bool(p.done) or bool(p.jail):
		_after_choice(st, lines)
		return
	if bool(st.landed_office) and OFFICES.has(int(p.pos)):
		st.wait = "office"
		lines.append("%s arrives at the office on space %d." % [p.name, int(p.pos)])
		return
	_after_choice(st, lines)

static func _after_choice(st: Dictionary, lines: Array) -> void:
	if bool(st.players[int(st.cur)].done):
		lines.append("%s finishes in place %d." % [st.players[int(st.cur)].name, (st.fin as Array).size()])
	_check_end(st, lines)
	if st.over:
		return
	if bool(st.must_roll) and not bool(st.players[int(st.cur)].done):
		st.skip_roll = false
		st.wait = "act"
		return
	st.must_roll = false
	st.skip_roll = false
	st.gpend = ""
	st.landed_office = false
	_advance(st)

static func _advance(st: Dictionary) -> void:
	var order: Array = st.order
	var n: int = order.size()
	var at: int = order.find(int(st.cur))
	for k in n:
		var j: int = int(order[posmod(at + 1 + k, n)])
		if not bool(st.players[j].done):
			st.cur = j
			st.wait = "act"
			st.must_roll = false
			st.skip_roll = false
			return

static func _prize(n: int, place: int) -> int:
	if place == 1:
		return 3
	if place == 2:
		return 2
	if place == 3:
		return 1
	if place == n:
		return -5
	if n >= 5 and place == n - 1:
		return -3 if n >= 6 else -1
	if n >= 6 and place == n - 2:
		return -1
	return 0

static func _check_end(st: Dictionary, lines: Array) -> void:
	if st.over:
		return
	if (st.fin as Array).size() < int(st.n):
		return
	for i in st.n:
		var place: int = (st.fin as Array).find(i) + 1
		var d: int = _prize(int(st.n), place)
		st.players[i].pieces = maxi(0, int(st.players[i].pieces) + d)
		if d != 0:
			lines.append("%s finishes %d and takes %+d Pieces." % [st.players[i].name, place, d])
	st.over = true
	st.phase = "over"
	st.wait = "over"
