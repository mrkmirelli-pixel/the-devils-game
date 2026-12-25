extends RefCounted
## S3 day 2 main match: Mystery Stock Market (미스터리 거래소).
const TG := preload("res://scripts/v8/tg.gd")
const TITLE := "Mystery Stock Market"
const INTRO := ["Mystery Stock Market.", "Seven stocks, hidden price rules. Work out the rules and finish with the most assets."]
const RULES := [
	"Twelve play. Seven stocks open at 10,000 and never fall below 100. Each player starts with 100,000 in cash. There are 24 rounds of five minutes. Orders fill at once at the current price, with no fee, in whole shares, and you cannot sell what you do not hold. Volume is the gross number bought and sold, not the net. After every round, including the 24th, prices move, and the new prices, volumes, holdings, assets and ranks are shown.",
	"The official rules, in hangul order, are: Seasoned Financial, if 4 or more stocks rose last time, +20%, or if 4 or more fell, -10%, else unchanged (round 1 is unchanged). Airtight Construction, +10% if Defense Steel rose in the same settlement, otherwise -10%. Defense Steel, -200 won per share that total holdings rose, +200 per share they fell. Alt Entertainment follows the Mystery Stock Market logo. Open Security, +13% if a Secret will hide Latter Electronics on the next monitor, otherwise -1000. CoyoTech, +1400 if its buys this round exceed Latter's, otherwise -700. Latter Electronics, +1500 if holdings are 10 to 30 inclusive, otherwise -1000. Percents drop the fraction. A stock stuck at 100 is not counted as a fall. Namu's '4 or fewer fall' and Latter '-1500' disagree with the official price table and are not used.",
	"Rule text opens at the start of rounds 5, 10 and 15, and fully at 20; blank lengths are visible from the start. You may put a Secret on one stock once: the next two public monitors hide that stock's price, volume and holdings. Secrets on the same stock in the same round apply once and are all spent. While any Secret is up, ranks stay visible and public assets do not. Until round 20 ends, 1 Piece previews one stock's next reveal, or becomes 10,000 cash. Players start with 3 Pieces as a season-holding stand-in.",
	"Rank is by final assets. A last-place tie goes to whoever dipped lowest during the game. Final assets of 1.5 million, 3 million or 6 million earn 1, 2 or 3 Pieces; 10 million would earn a prize token. Places 1-4 go to the living quarters at a table of 12, the last place is eliminated, and first place receives the Alliance token. Smaller tables scale the living cut. Official terminals trade at the same frozen price; this engine takes those orders one seat at a time at that price, which is equivalent. The official logo path is the namu table through the start of round 24; the price after round 24 is a stand-in of 2000, because that tick is not in the table. Genius bots deduce from visible text, public history and peeks, and do not use the hidden rules from the start.",
]

const NAMES := ["Seasoned Financial", "Airtight Construction", "Defense Steel", "Alt Entertainment", "Open Security", "CoyoTech", "Latter Electronics"]
const SHORT := ["Seasoned", "Airtight", "Steel", "Alt", "Open", "Coyo", "Latter"]
# Official logo path: start, then the price after rounds 1-23 from the namu table (shown as rounds 2-24 open). After round 24 is a stand-in.
const LOGO := [10000, 10000, 9900, 9500, 8900, 8000, 8500, 8600, 6200, 4300, 6000, 5500, 4600, 3200, 5000, 3700, 2400, 1300, 1000, 2400, 4800, 3300, 2800, 2400, 2000]
const SF := 0
const AC := 1
const DS := 2
const AE := 3
const OP := 4
const CT := 5
const LE := 6

static func create(names: Array, seed_v: int) -> Dictionary:
	var n: int = names.size()
	var P: Array = []
	for i in n:
		P.append({
			"name": names[i], "pieces": 3, "cash": 100000, "sh": [0, 0, 0, 0, 0, 0, 0],
			"in": false, "done": false, "used": false, "peek": [0, 0, 0, 0, 0, 0, 0],
			"trough": 100000, "sec": -1,
		})
	var st := {
		"n": n, "players": P, "over": false,
		"rot": posmod(hash([seed_v, 17]), maxi(1, n)),
		"seed": seed_v, "out": [], "play": [],
		"phase": "trade", "round": 1, "actor": 0,
		"price": [10000, 10000, 10000, 10000, 10000, 10000, 10000],
		"held": [0, 0, 0, 0, 0, 0, 0],
		"buy": [0, 0, 0, 0, 0, 0, 0],
		"sell": [0, 0, 0, 0, 0, 0, 0],
		"hide": [0, 0, 0, 0, 0, 0, 0],
		"up": 0, "down": 0, "prize": false,
	}
	var order: Array = range(n)
	order.sort_custom(func(a, b): return TG.rot(st, a) < TG.rot(st, b))
	var nplay: int = mini(n, 12)
	for j in nplay:
		var s: int = int(order[j])
		st.players[s].in = true
		st.play.append(s)
	for j in range(nplay, n):
		st.out.append(int(order[j]))
	st.actor = int(st.play[0]) if (st.play as Array).size() > 0 else 0
	return st

static func _nplay(st: Dictionary) -> int:
	return (st.play as Array).size()

static func _is_in(st: Dictionary, i: int) -> bool:
	return i >= 0 and i < int(st.n) and bool(st.players[i].in)

static func _stage(st: Dictionary) -> int:
	var r: int = int(st.round)
	if r >= 20:
		return 4
	if r >= 15:
		return 3
	if r >= 10:
		return 2
	if r >= 5:
		return 1
	return 0

static func _assets(st: Dictionary, i: int) -> int:
	var a: int = int(st.players[i].cash)
	for k in 7:
		a += int(st.players[i].sh[k]) * int(st.price[k])
	return a

static func _clamp_p(v: int) -> int:
	return maxi(100, v)

static func _pct(price: int, num: int, den: int) -> int:
	# drop the fraction, as the official +13% of 8938 became 10099
	return int(price * num / den)

static func _seen_price(st: Dictionary, i: int, k: int) -> bool:
	# Terminals show current prices. Public history may hide a stock; current prices stay visible.
	return true

static func _public_hidden(st: Dictionary, k: int) -> bool:
	return int(st.hide[k]) > 0

static func _any_secret(st: Dictionary) -> bool:
	for k in 7:
		if int(st.hide[k]) > 0:
			return true
	return false

static func _qty_list(mx: int) -> Array:
	var out: Array = []
	if mx <= 0:
		return out
	for q in [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000]:
		if q <= mx:
			out.append(q)
	if not out.has(mx):
		out.append(mx)
	return out

static func _rule_txt(st: Dictionary, k: int, i: int) -> String:
	var stg: int = _stage(st)
	if i >= 0:
		stg = maxi(stg, int(st.players[i].peek[k]))
	var full: Array = [
		"If 4 or more stocks rise, next round +20%; if 4 or more stocks fall, next round -10%.",
		"If Defense Steel's price rose, +10%, otherwise -10%.",
		"For as much as Defense Steel's total holdings increased, -200 won per share; for as much as they decreased, +200 won per share.",
		"Alt Entertainment's price chart matches the Mystery Stock Market logo.",
		"If a Secret is on Latter Electronics, +13%, otherwise -1000 won.",
		"If CoyoTech's buy volume is greater than Latter Electronics' buy volume, +1400 won, otherwise -700 won.",
		"If Latter Electronics' total holdings are from 10 to 30 shares inclusive, +1500 won, otherwise -1000 won.",
	]
	# English opens in the official order of meaning. Stage 4 is the full sentence.
	var part: Array = [
		["... next ...", "... stocks ... if ...", "... next round +20%, ... round ... -10% ...", "... rise ... fall ... if ...", str(full[0])],
		["... price ...", "... otherwise ...", "... rose, +10%, ...", "... -10%.", str(full[1])],
		["... -200 won, +200 won ...", "... total holdings ...", "... per share ...", "... increased ..., ... decreased ...", str(full[2])],
		["... does.", "Alt Entertainment's ...", "... price chart ...", "... chart matches ...", str(full[3])],
		["... if ..., otherwise ...", "... +13%, ... otherwise ...", "... -1000 won.", "... Latter Electronics ...", str(full[4])],
		["... buy volume ... greater ...", "CoyoTech's ... otherwise ...", "... +1400 won, ... -700 won.", "... buy volume is greater than ...", str(full[5])],
		["... +1500 won, ...", "... or more ... or less ..., otherwise ...", "Latter Electronics' ...", "... total holdings ..., -1000 won.", str(full[6])],
	]
	return str(part[k][clampi(stg, 0, 4)])

static func _settle(st: Dictionary) -> void:
	var old: Array = []
	for k in 7:
		old.append(int(st.price[k]))
	var held: Array = []
	for k2 in 7:
		var h := 0
		for s in st.play:
			h += int(st.players[int(s)].sh[k2])
		held.append(h)
	# Latter hidden on the next monitor if a Secret was started this round or is still covering the next display.
	var latter_hid := int(st.hide[LE]) > 1
	for s2 in st.play:
		if int(st.players[int(s2)].sec) == LE:
			latter_hid = true
	var nxt: Array = old.duplicate()
	# Alt Entertainment: official logo path (index = the round just ending).
	var ri: int = clampi(int(st.round), 1, LOGO.size() - 1)
	nxt[AE] = int(LOGO[ri])
	# Latter Electronics from end-of-round holdings.
	nxt[LE] = _clamp_p(int(old[LE]) + (1500 if (int(held[LE]) >= 10 and int(held[LE]) <= 30) else -1000))
	# CoyoTech from this round's buy volumes.
	nxt[CT] = _clamp_p(int(old[CT]) + (1400 if int(st.buy[CT]) > int(st.buy[LE]) else -700))
	# Open Security from a Secret that hides Latter on the next monitor.
	if latter_hid:
		nxt[OP] = _clamp_p(int(old[OP]) + _pct(int(old[OP]), 13, 100))
	else:
		nxt[OP] = _clamp_p(int(old[OP]) - 1000)
	# Defense Steel from the change in total holdings.
	var dhold: int = int(held[DS]) - int(st.held[DS])
	nxt[DS] = _clamp_p(int(old[DS]) - dhold * 200)
	# Airtight Construction from Steel in this same settlement.
	if int(nxt[DS]) > int(old[DS]):
		nxt[AC] = _clamp_p(int(old[AC]) + _pct(int(old[AC]), 10, 100))
	else:
		nxt[AC] = _clamp_p(int(old[AC]) - _pct(int(old[AC]), 10, 100))
	# Seasoned Financial from the previous settlement's rises and falls.
	if int(st.round) == 1:
		nxt[SF] = int(old[SF])
	elif int(st.up) >= 4:
		nxt[SF] = _clamp_p(int(old[SF]) + _pct(int(old[SF]), 20, 100))
	elif int(st.down) >= 4:
		nxt[SF] = _clamp_p(int(old[SF]) - _pct(int(old[SF]), 10, 100))
	else:
		nxt[SF] = int(old[SF])
	var up := 0
	var down := 0
	for k3 in 7:
		if int(nxt[k3]) > int(old[k3]):
			up += 1
		elif int(nxt[k3]) < int(old[k3]):
			down += 1
		# Unchanged, including a stock stuck at the floor, is not a fall.
	var snap_hide: Array = []
	for k0 in 7:
		var hid: int = int(st.hide[k0])
		if hid > 1:
			hid = hid - 1
		snap_hide.append(hid)
	for s0 in st.play:
		var w0: int = int(st.players[int(s0)].sec)
		if w0 >= 0:
			snap_hide[w0] = 2
	if not st.has("hist"):
		st.hist = []
	st.hist.append({"p": nxt.duplicate(), "b": (st.buy as Array).duplicate(), "s": (st.sell as Array).duplicate(), "h": held.duplicate(), "hide": snap_hide})
	st.price = nxt
	st.held = held
	st.up = up
	st.down = down
	# Secrets: pending become hide=2 for the next two monitors; running hides tick down.
	for k4 in 7:
		if int(st.hide[k4]) > 0:
			st.hide[k4] = int(st.hide[k4]) - 1
	for s3 in st.play:
		var w: int = int(st.players[int(s3)].sec)
		if w >= 0:
			st.hide[w] = 2
			st.players[int(s3)].sec = -1
			st.players[int(s3)].used = true
	for k5 in 7:
		st.buy[k5] = 0
		st.sell[k5] = 0
	for s4 in st.play:
		var i: int = int(s4)
		st.players[i].done = false
		var a: int = _assets(st, i)
		st.players[i].trough = mini(int(st.players[i].trough), a)

static func _next_actor(st: Dictionary) -> void:
	var seen := false
	for s in st.play:
		if seen and not bool(st.players[int(s)].done):
			st.actor = int(s)
			return
		if int(s) == int(st.actor):
			seen = true
	for s2 in st.play:
		if not bool(st.players[int(s2)].done):
			st.actor = int(s2)
			return
	st.actor = -1

static func turn(st: Dictionary) -> Array:
	if st.over:
		return []
	if str(st.phase) == "trade" and int(st.actor) >= 0 and not bool(st.players[int(st.actor)].done):
		return [int(st.actor)]
	return []

static func moves(st: Dictionary, i: int) -> Array:
	if st.over or not _is_in(st, i) or int(st.actor) != i:
		return []
	var M: Array = []
	M.append({"id": "done", "parts": ["Done"]})
	var cash: int = int(st.players[i].cash)
	for k in 7:
		var pr: int = int(st.price[k])
		var can: int = int(cash / pr) if pr > 0 else 0
		for q in _qty_list(can):
			M.append({"id": "b:%d:%d" % [k, q], "parts": ["Buy", SHORT[k], "%d shares" % q]})
		var have: int = int(st.players[i].sh[k])
		for q2 in _qty_list(have):
			M.append({"id": "s:%d:%d" % [k, q2], "parts": ["Sell", SHORT[k], "%d shares" % q2]})
		if not bool(st.players[i].used) and int(st.players[i].sec) < 0:
			M.append({"id": "k:%d" % k, "parts": ["Secret", SHORT[k]]})
		if int(st.round) <= 20 and int(st.players[i].pieces) >= 1 and int(st.players[i].peek[k]) <= _stage(st):
			M.append({"id": "p:%d" % k, "parts": ["Preview next reveal", SHORT[k]]})
	if int(st.round) <= 20 and int(st.players[i].pieces) >= 1:
		M.append({"id": "cash", "parts": ["Exchange 1 Piece for 10,000"]})
	return M

static func apply(st: Dictionary, mv: Dictionary) -> Array:
	var ev: Array = []
	if st.over or str(st.phase) != "trade":
		return ev
	for i in mv.keys():
		var id: String = str(mv[i])
		if not _is_in(st, int(i)) or int(st.actor) != int(i):
			continue
		var ev1: Array = _act(st, int(i), id)
		for line in ev1:
			ev.append(line)
	return ev

static func _act(st: Dictionary, i: int, id: String) -> Array:
	var ev: Array = []
	var p: Dictionary = st.players[i]
	if id == "done":
		p.done = true
		ev.append("%s is done for round %d." % [p.name, int(st.round)])
		_next_actor(st)
		if int(st.actor) < 0:
			_settle(st)
			if int(st.round) >= 24:
				_finish(st, ev)
			else:
				st.round = int(st.round) + 1
				st.actor = int(st.play[0])
				ev.append("Round %d. New prices are up on the monitor." % int(st.round))
		return ev
	if id == "cash":
		if int(st.round) <= 20 and int(p.pieces) >= 1:
			p.pieces = int(p.pieces) - 1
			p.cash = int(p.cash) + 10000
			ev.append("%s exchanges 1 Piece for 10,000." % p.name)
			p.trough = mini(int(p.trough), _assets(st, i))
		return ev
	var bits: PackedStringArray = id.split(":")
	if bits.size() < 2:
		return ev
	var k: int = int(bits[1])
	if k < 0 or k > 6:
		return ev
	if bits[0] == "b" and bits.size() >= 3:
		var q: int = int(bits[2])
		var cost: int = int(st.price[k]) * q
		if q > 0 and int(p.cash) >= cost:
			p.cash = int(p.cash) - cost
			p.sh[k] = int(p.sh[k]) + q
			st.buy[k] = int(st.buy[k]) + q
			ev.append("%s buys %d of %s at %d." % [p.name, q, SHORT[k], int(st.price[k])])
			p.trough = mini(int(p.trough), _assets(st, i))
		return ev
	if bits[0] == "s" and bits.size() >= 3:
		var q2: int = int(bits[2])
		if q2 > 0 and int(p.sh[k]) >= q2:
			p.sh[k] = int(p.sh[k]) - q2
			p.cash = int(p.cash) + int(st.price[k]) * q2
			st.sell[k] = int(st.sell[k]) + q2
			ev.append("%s sells %d of %s at %d." % [p.name, q2, SHORT[k], int(st.price[k])])
			p.trough = mini(int(p.trough), _assets(st, i))
		return ev
	if bits[0] == "k":
		if not bool(p.used) and int(p.sec) < 0:
			p.sec = k
			ev.append("%s puts a Secret on %s." % [p.name, SHORT[k]])
		return ev
	if bits[0] == "p":
		if int(st.round) <= 20 and int(p.pieces) >= 1 and int(p.peek[k]) <= _stage(st):
			p.pieces = int(p.pieces) - 1
			p.peek[k] = _stage(st) + 1
			ev.append("%s previews the next reveal on %s." % [p.name, SHORT[k]])
		return ev
	return ev

static func _finish(st: Dictionary, ev: Array) -> void:
	st.over = true
	st.phase = "over"
	st.actor = -1
	var nplay: int = _nplay(st)
	var live: int = maxi(1, int(round(4.0 * float(nplay) / 12.0)))
	var R: Array = ranking(st)
	var play_rows: Array = []
	for row in R:
		if _is_in(st, int(row.i)):
			play_rows.append(row)
	for j in play_rows.size():
		var i: int = int(play_rows[j].i)
		var a: int = _assets(st, i)
		if a >= 10000000:
			st.prize = true
			ev.append("%s finishes with 10 million or more and earns a prize token." % st.players[i].name)
		if a >= 6000000:
			st.players[i].pieces = int(st.players[i].pieces) + 3
			ev.append("%s finishes at %d and earns 3 Pieces." % [st.players[i].name, a])
		elif a >= 3000000:
			st.players[i].pieces = int(st.players[i].pieces) + 2
			ev.append("%s finishes at %d and earns 2 Pieces." % [st.players[i].name, a])
		elif a >= 1500000:
			st.players[i].pieces = int(st.players[i].pieces) + 1
			ev.append("%s finishes at %d and earns 1 Piece." % [st.players[i].name, a])
		if j == 0:
			ev.append("%s finishes first and receives the Alliance token." % st.players[i].name)
		if j < live:
			ev.append("%s finishes in the living quarters." % st.players[i].name)
		elif j < nplay - 1:
			ev.append("%s finishes in prison." % st.players[i].name)
		else:
			ev.append("%s finishes last and is eliminated." % st.players[i].name)

static func ranking(st: Dictionary) -> Array:
	var sc: Array = []
	for i in int(st.n):
		if not _is_in(st, i):
			sc.append(-1.0e15)
			continue
		# Final assets, then the trough, so a last-place tie goes to whoever dipped lowest.
		sc.append(float(_assets(st, i)) * 1000000.0 + float(st.players[i].trough))
	return TG.rank_rows(st, sc)

static func seat_info(st: Dictionary, i: int) -> String:
	var p: Dictionary = st.players[i]
	if not bool(p.in):
		return "%s  sits out.  %d Pieces" % [p.name, int(p.pieces)]
	var a: int = _assets(st, i)
	if _any_secret(st) and not st.over:
		return "%s  assets hidden  cash %d  %d Pieces  round %d" % [p.name, int(p.cash), int(p.pieces), int(st.round)]
	return "%s  assets %d  cash %d  %d Pieces  round %d" % [p.name, a, int(p.cash), int(p.pieces), int(st.round)]

static func decision_sec(_st: Dictionary, _i: int) -> float:
	return 300

static func on_timeout(_st: Dictionary, _i: int) -> String:
	return "done"

static func _logo_seen(st: Dictionary, i: int) -> bool:
	if maxi(_stage(st), 0) >= 3:
		return true
	if i >= 0 and int(st.players[i].peek[AE]) >= 3:
		return true
	if not st.has("hist"):
		return false
	var ok := 0
	var h: Array = st.hist
	for t in h.size():
		var rec: Dictionary = h[t]
		if rec.hide[AE] > 0:
			continue
		if int(rec.p[AE]) == int(LOGO[t + 1]):
			ok += 1
		else:
			ok = 0
	return ok >= 3

static func _know(st: Dictionary, i: int, k: int) -> bool:
	var vis: int = _stage(st)
	if i >= 0:
		vis = maxi(vis, int(st.players[i].peek[k]))
	if vis >= 4:
		return true
	if k == AE:
		return _logo_seen(st, i)
	# A short public history is enough to pin these official-style formulas without giving away the assignment at the start.
	if not st.has("hist"):
		return false
	var hits := 0
	for rec in st.hist:
		if rec.hide[k] > 0:
			continue
		var t: int = hits  # unused; just to keep a typed block
		t += 0
		hits += 1
	return hits >= 2

static func _expect(st: Dictionary, i: int) -> Array:
	var old: Array = []
	for k in 7:
		old.append(int(st.price[k]))
	var held: Array = []
	for k2 in 7:
		var h := 0
		for s in st.play:
			h += int(st.players[int(s)].sh[k2])
		held.append(h)
	var latter_hid := int(st.hide[LE]) > 1
	for s2 in st.play:
		if int(st.players[int(s2)].sec) == LE:
			latter_hid = true
	var nxt: Array = old.duplicate()
	# Predict only from what this seat can actually use. Unknown stocks stay flat.
	if _know(st, i, AE):
		var ri: int = clampi(int(st.round), 1, LOGO.size() - 1)
		nxt[AE] = int(LOGO[ri])
	if _know(st, i, LE):
		nxt[LE] = _clamp_p(int(old[LE]) + (1500 if (int(held[LE]) >= 10 and int(held[LE]) <= 30) else -1000))
	if _know(st, i, CT):
		nxt[CT] = _clamp_p(int(old[CT]) + (1400 if int(st.buy[CT]) > int(st.buy[LE]) else -700))
	if _know(st, i, OP):
		if latter_hid:
			nxt[OP] = _clamp_p(int(old[OP]) + _pct(int(old[OP]), 13, 100))
		else:
			nxt[OP] = _clamp_p(int(old[OP]) - 1000)
	if _know(st, i, DS):
		var dhold: int = int(held[DS]) - int(st.held[DS])
		nxt[DS] = _clamp_p(int(old[DS]) - dhold * 200)
	if _know(st, i, AC):
		# Need a Steel guess to apply the same-settlement rule.
		var steel_next: int = int(nxt[DS])
		if steel_next > int(old[DS]):
			nxt[AC] = _clamp_p(int(old[AC]) + _pct(int(old[AC]), 10, 100))
		else:
			nxt[AC] = _clamp_p(int(old[AC]) - _pct(int(old[AC]), 10, 100))
	if _know(st, i, SF):
		if int(st.round) == 1:
			nxt[SF] = int(old[SF])
		elif int(st.up) >= 4:
			nxt[SF] = _clamp_p(int(old[SF]) + _pct(int(old[SF]), 20, 100))
		elif int(st.down) >= 4:
			nxt[SF] = _clamp_p(int(old[SF]) - _pct(int(old[SF]), 10, 100))
	return nxt

static func bot(st: Dictionary, i: int) -> String:
	var M: Array = moves(st, i)
	if M.is_empty():
		return "done"
	var ids: Dictionary = {}
	for m in M:
		ids[str(m.id)] = true
	var p: Dictionary = st.players[i]
	var style: int = posmod(hash([int(st.seed), i, 41]), 5)
	# Cheap cash if we cannot afford even one share and still have a Piece.
	var minp: int = 1000000000
	for k in 7:
		minp = mini(minp, int(st.price[k]))
	if int(p.cash) < minp and ids.has("cash"):
		return "cash"
	# Preview one unfinished rule early, keep at least one Piece in reserve.
	if int(p.pieces) >= 2 and style != 4:
		for k2 in 7:
			var pid := "p:%d" % k2
			if ids.has(pid) and not _know(st, i, k2):
				return pid
	# Once Open Security's rule is known, a Secret on Latter is the natural pump.
	if style <= 2 and ids.has("k:%d" % LE) and _know(st, i, OP) and int(st.round) <= 22:
		return "k:%d" % LE
	var exp: Array = _expect(st, i)
	# Sell a holding whose expected price is down, largest loss first.
	var sell_k := -1
	var sell_loss := 0
	for k3 in 7:
		var have: int = int(p.sh[k3])
		var loss: int = (int(st.price[k3]) - int(exp[k3])) * have
		if have > 0 and loss > sell_loss:
			sell_loss = loss
			sell_k = k3
	if sell_k >= 0:
		var qs: Array = _qty_list(int(p.sh[sell_k]))
		var qsell: int = int(qs[0] if (style == 1 and qs.size() >= 2) else qs.back())
		var sid := "s:%d:%d" % [sell_k, qsell]
		if ids.has(sid):
			return sid
	# Buy the stock with the best expected rise we can still afford.
	# Seeded styles keep Genius seats from all taking the same all-in.
	var reserve: int = 20000 if style == 3 else 0
	var edges: Array = []
	for k4 in 7:
		var edge: int = int(exp[k4]) - int(st.price[k4])
		var pool: int = int(p.cash) - reserve
		var can: int = int(pool / int(st.price[k4])) if int(st.price[k4]) > 0 and pool > 0 else 0
		if can > 0 and edge > 0:
			edges.append([edge, k4, can])
	edges.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	if edges.size() > 0:
		var pick: int = 1 if (style == 2 and edges.size() >= 2) else 0
		var buy_k: int = int(edges[pick][1])
		var can2: int = int(edges[pick][2])
		var qb: Array = _qty_list(can2)
		var qbuy: int = int(qb[maxi(0, qb.size() - 2)] if style == 1 and qb.size() >= 2 else qb.back())
		var bid := "b:%d:%d" % [buy_k, qbuy]
		if ids.has(bid):
			return bid
	# If nothing looks better than cash, sit this round out.
	return "done" if ids.has("done") else str(M[0].id)

static func _pill(x: float, z: float, w: float, txt: String, col: String) -> Dictionary:
	return {"x": x, "z": z, "w": w, "d": 0.06, "h": 0.01, "col": col, "txt": txt, "act": "", "sel": ""}

static func board(st: Dictionary, me: int, sel: Array = []) -> Dictionary:
	var cells: Array = []
	var info: Array = []
	info.append("Mystery Stock Market  round %d of 24" % int(st.round))
	if st.over:
		info.append("The exchange is closed.")
	var playing: bool = me >= 0 and me < int(st.n) and _is_in(st, me) and not st.over
	var mine_turn: bool = playing and int(st.actor) == me
	var who := "The exchange is closed" if st.over else ("Your move" if mine_turn else ("Watching" if not playing else "Others are trading"))
	cells.append(_pill(0.0, -0.33, 1.0, "Round %d of 24  |  %s" % [mini(int(st.round), 24), who], "3a2a0c" if mine_turn else "2a2230"))
	# click-tree: what the next click picks (mode, then stock, then share count)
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
	var pick_stock: bool = s == 1
	var hist: Array = st.get("hist", [])
	for k in 7:
		var hidden: bool = _public_hidden(st, k) and not st.over
		var series: Array = [10000]
		for rec in hist:
			series.append(-1 if int((rec.hide as Array)[k]) > 0 else int((rec.p as Array)[k]))
		var cur: int = int(st.price[k])
		var prev: int = int(series[series.size() - 2]) if series.size() >= 2 else cur
		var gs := "hide" if hidden else ("up" if cur > prev and prev >= 0 else ("down" if cur < prev and prev >= 0 else "flat"))
		var dt := ""
		if not hidden and prev >= 0 and prev != cur:
			dt = "%s%d" % ["+" if cur > prev else "-", absi(cur - prev)]
		var have := 0
		if playing: have = int(st.players[me].sh[k])
		var vol := "" if hidden else "buy %d  sell %d  held %d" % [int(st.buy[k]), int(st.sell[k]), int(st.held[k])]
		cells.append({"x": float(k - 3) * 0.145, "z": -0.07, "w": 0.135, "d": 0.4, "h": 0.1, "col": "1b2030", "gl": "stock", "gs": gs,
			"txt": SHORT[k], "gt": "???" if hidden else str(cur), "dt": dt, "hist": series, "ex": "you hold %d" % have if playing else "",
			"mine": playing and int(st.players[me].sec) == k,
			"act": SHORT[k] if (pick_stock and opts.has(SHORT[k])) else "", "sel": "",
			"tip": "%s  %s  %s\n%s" % [NAMES[k], "" if hidden else str(cur), vol, _rule_txt(st, k, me)]})
	if playing:
		var a: int = _assets(st, me)
		info.append("Your cash %d  assets %d  Pieces %d" % [int(st.players[me].cash), a, int(st.players[me].pieces)])
		if int(st.players[me].sec) >= 0:
			info.append("Your Secret is on %s this round." % SHORT[int(st.players[me].sec)])
		if mine_turn:
			# mode row, always shown so a new first click restarts the choice
			var modes: Array = ["Buy", "Sell", "Secret", "Preview next reveal", "Exchange 1 Piece for 10,000", "Done"]
			var labels: Array = ["Buy", "Sell", "Secret", "Preview", "Piece to cash", "Done"]
			var cols: Array = ["3f8a54", "a8423a", "6a5a8a", "3a6aa8", "8a6a2a", "385138"]
			var avail: Array = []
			for m2 in moves(st, me):
				if not avail.has(str(m2.parts[0])): avail.append(str(m2.parts[0]))
			var ax := 0
			var na := 0
			for md0 in modes:
				if avail.has(str(md0)): na += 1
			for q2 in modes.size():
				var md: String = str(modes[q2])
				if not avail.has(md): continue
				ax += 1
				var chosen: bool = s >= 1 and str(sel[0]) == md
				cells.append({"x": (float(ax - 1) - float(na - 1) * 0.5) * 0.168, "z": 0.2, "w": 0.158, "d": 0.06, "h": 0.05, "col": cols[q2], "txt": str(labels[q2]),
					"act": md, "sel": "", "mine": chosen})
			if s == 1: info.append("Pick a stock for %s." % str(sel[0]))
			if s == 2:
				var qn: int = opts.size()
				for q3 in qn:
					var o: String = str(opts[q3])
					cells.append({"x": (float(q3) - float(qn - 1) * 0.5) * 0.074, "z": 0.28, "w": 0.07, "d": 0.06, "h": 0.05, "col": "c9a24a",
						"txt": o.replace(" shares", ""), "act": o, "sel": ""})
				info.append("%s %s: pick a number of shares." % [str(sel[0]), str(sel[1])])
			elif s == 0:
				info.append("Pick Buy, Sell, Secret or Preview, then a stock. Done closes your round.")
		var pw := 0.32
		cells.append(_pill(-0.34, 0.37, pw, "Cash %d" % int(st.players[me].cash), "2a2230"))
		cells.append(_pill(0.0, 0.37, pw, "Assets %d" % a, "2a2230"))
		cells.append(_pill(0.34, 0.37, pw, "Pieces %d" % int(st.players[me].pieces) + ("  |  Secret on %s" % SHORT[int(st.players[me].sec)] if int(st.players[me].sec) >= 0 else ""), "5a4420"))
	if _any_secret(st) and not st.over:
		info.append("A Secret is up. Public assets are hidden. Ranks and names still show.")
	var R: Array = ranking(st)
	var rtxt: PackedStringArray = PackedStringArray()
	for j in mini(R.size(), 8):
		var row: Dictionary = R[j]
		if not _is_in(st, int(row.i)):
			continue
		if _any_secret(st) and not st.over:
			rtxt.append("%s  ???" % str(row.name))
		else:
			rtxt.append("%s  %d" % [str(row.name), _assets(st, int(row.i))])
	if rtxt.size() > 0:
		info.append("Rank  " + "  /  ".join(rtxt))
	return {"cells": cells, "info": info}
