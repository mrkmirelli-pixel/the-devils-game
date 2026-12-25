class_name Mind
## The bots' long memory and their politics. Everything here is deterministic: the same season state gives the same
## outcome. What it covers:
##  - claims: every promise, plan, pact offer or bluff Mark makes to a bot by voice or text, with how he said it
##    (hesitation and pace from the microphone) and the day. Facts: what Mark actually did in the games.
##  - checks: a claim that the facts contradict is a lie, and the bot says so. A claim that cannot be checked is a
##    bluff; sharp bots judge it by the delivery. When two bots talk in the house they compare what Mark told each
##    of them, and a different story to each is caught.
##  - politics: on Genius the table ganging up on a runaway leader, strategic pact breaks, and visible arguments.
##  - the season twist: a secret Saboteur with a target, or a player with a private goal.
##  - house groups: who stands with whom in free time and what they say, which Mark can walk up to and overhear.

static func leader(G) -> String:
	var r: Array = G.ranked()
	return r[0].name if r.size() else ""

static func lead_gap(G) -> int:
	var r: Array = G.ranked()
	if r.size() < 2: return 0
	return int(r[0].pieces) - int(r[1].pieces)

static func genius(G) -> bool: return int(G.S.get("diff", 2)) >= 2

static func _claims(G) -> Array:
	if not G.S.has("claims"): G.S["claims"] = []
	return G.S.claims

static func _facts(G) -> Array:
	if not G.S.has("facts"): G.S["facts"] = []
	return G.S.facts

static func claim_fact(G, kind: String, arg: String) -> void:
	_facts(G).append({"d": G.S.day, "k": kind, "a": arg})
	if _facts(G).size() > 60: G.S.facts = _facts(G).slice(-60)

static func mark_betrayals(G) -> int:
	var n := 0
	for b in G.S.hist.betray:
		if b.a == "Mark": n += 1
	return n

static func promised(G, bot: String, what: String) -> bool:
	for c in _claims(G):
		if c.to == bot and c.k == "promise" and (what == "" or c.a == what or c.a == ""): return true
	return false

## how nervous the delivery sounded, 0 calm to 1 shaky. Typed words carry no tone.
static func nerves(tone: Dictionary) -> float:
	if tone.is_empty() or tone.get("typed", true): return -1.0
	var n := 0.0
	var hes: float = float(tone.get("hes", 0.0))
	var rate: float = float(tone.get("rate", 2.5))
	if hes > 0.9: n += 0.35
	if hes > 1.6: n += 0.2
	if rate > 3.6: n += 0.3
	if rate < 1.3: n += 0.25
	if float(tone.get("wob", 0.0)) > 0.55: n += 0.15
	return clampf(n, 0.0, 1.0)

## Record what Mark just told a bot and judge it. Returns {"verdict": "true"|"lie"|"bluff_held"|"bluff_read"|"", "why": text}
static func hear(G, bot: String, topic: String, arg: String, tone: Dictionary) -> Dictionary:
	var kind := ""
	match topic:
		"pact": kind = "pact"
		"plot": kind = "plot"
		"promise": kind = "promise"
		"bluff": kind = "bluff"
		"threat": kind = "threat"
		"trusty": kind = "trust_me"
	if kind == "": return {"verdict": "", "why": ""}
	G.S["claim_n"] = int(G.S.get("claim_n", 0)) + 1
	var c := {"d": G.S.day, "to": bot, "k": kind, "a": arg, "tone": tone.duplicate(), "v": "", "id": int(G.S.claim_n)}
	var res := judge(G, c)
	c.v = res.verdict
	_claims(G).append(c)
	if _claims(G).size() > 80: G.S.claims = _claims(G).slice(-80)
	return res

static func judge(G, c: Dictionary) -> Dictionary:
	var p: Dictionary = G.by_name(c.to)
	if p.is_empty(): return {"verdict": "", "why": ""}
	var a: String = G.arc(p)
	var sharp: bool = genius(G) and (a == "honest" or a == "cautious" or (G.S.day + int(p.i)) % 2 == 0)
	# facts first
	if c.k == "bluff":
		var arg: String = c.a
		if arg.begins_with("pact:"):
			var x := arg.substr(5)
			if not G.pacted("Mark", x):
				# told to the one person who knows for sure, or someone close to them
				if x == c.to or G.trust_of(p, x) >= 2 or G.pacted(c.to, x):
					return {"verdict": "lie", "why": "pact"}
		elif arg == "safe" and G.danger_names().has("Mark") and sharp:
			return {"verdict": "lie", "why": "safe"}
	# a different plan told to the same bot on the same day
	if c.k == "plot":
		for o in _claims(G):
			if o.to == c.to and o.k == "plot" and int(o.d) == int(c.d) and o.a != c.a and o.a != "":
				return {"verdict": "lie", "why": "plot_twice"}
	# promises to a bot Mark has already betrayed this season
	if c.k in ["promise", "pact", "trust_me"]:
		for b in G.S.hist.betray:
			if b.a == "Mark" and b.b == c.to:
				return {"verdict": "lie", "why": "betrayed_before"}
	# no fact to check: a bluff, and a sharp bot reads the delivery
	if c.k in ["bluff", "promise", "trust_me", "pact"]:
		var nv := nerves(c.tone)
		if sharp and nv >= 0.5: return {"verdict": "bluff_read", "why": "tone"}
		if nv >= 0.0 and nv < 0.25: return {"verdict": "bluff_held", "why": "calm"}
	return {"verdict": "", "why": ""}

const READ := {"honest": ["You hesitated before you said that, Mark. I noticed.", "You said that too quickly to mean it."], "schemer": ["Darling, your voice gave you away.", "That pause was louder than the words."],
	"aggressive": ["You stumbled. Liars stumble.", "Say it like you mean it next time."], "cautious": ["You did not sound sure, Mark.", "Something in your voice worries me."]}
const CALM := {"honest": ["You sound sure. All right.", "I believe you. You said it straight."], "schemer": ["Smooth. Either true or very good.", "Steady voice. I will take it, for now."],
	"aggressive": ["You did not flinch. Fine.", "Steady. Good."], "cautious": ["You sound certain. That helps.", "All right. You sound like you mean it."]}
const CAUGHT := {"pact": "I know you have no such pact, Mark. That is a lie.", "safe": "You are near the bottom, Mark. I can count. That is a lie.",
	"plot_twice": "This morning it was someone else. Which one is the lie, Mark.", "betrayed_before": "You said that before, and then you turned on me."}

## the line a bot adds after judging a claim, or "" when nothing stood out
static func verdict_line(G, bot: String, res: Dictionary) -> String:
	var p: Dictionary = G.by_name(bot)
	if p.is_empty(): return ""
	var a: String = G.arc(p)
	var k: int = G.S.day + int(p.i)
	match res.verdict:
		"lie":
			Talk.note_lie(G)
			G.adj(p, G.me(), -2)
			return CAUGHT.get(res.why, "That is not true, Mark.")
		"bluff_read":
			G.adj(p, G.me(), -1)
			return READ[a][k % 2]
		"bluff_held":
			return CALM[a][k % 2]
	return ""

## Two bots compare what Mark told each of them. Returns a contradiction, or {}. Claims already exposed are not counted twice.
static func compare(G, a: String, b: String) -> Dictionary:
	var ca: Array = _claims(G).filter(func(c): return c.to == a and G.S.day - int(c.d) <= 3 and not c.get("caught", false))
	var cb: Array = _claims(G).filter(func(c): return c.to == b and G.S.day - int(c.d) <= 3 and not c.get("caught", false))
	for x in ca:
		for y in cb:
			var r := {}
			if x.k == "plot" and y.k == "plot" and x.a != y.a and absi(int(x.d) - int(y.d)) <= 1: r = {"why": "plot", "x": x.a, "y": y.a}
			elif x.k == "plot" and x.a == b and y.k in ["pact", "promise", "trust_me"]: r = {"why": "both_sides", "x": b, "y": ""}
			elif y.k == "plot" and y.a == a and x.k in ["pact", "promise", "trust_me"]: r = {"why": "both_sides", "x": a, "y": ""}
			elif x.k == "bluff" and String(x.a) == "pact:" + b and not G.pacted("Mark", b): r = {"why": "fake_pact", "x": b, "y": ""}
			elif y.k == "bluff" and String(y.a) == "pact:" + a and not G.pacted("Mark", a): r = {"why": "fake_pact", "x": a, "y": ""}
			elif x.k == "promise" and y.k == "promise" and x.a != "" and y.a != "" and x.a != y.a and G.alive().size() <= 4: r = {"why": "both_sides", "x": "", "y": ""}
			if not r.is_empty():
				r["cx"] = int(x.get("id", -1)); r["cy"] = int(y.get("id", -1))
				return r
	return {}

## Night meetings: after dark the bots pair off with whoever they trust most and swap what Mark told them
static func night_notes(G) -> void:
	var bots: Array = G.alive().filter(func(p): return not p.human)
	var pairs: Array = []
	for a in bots:
		for b in bots:
			if a.i < b.i: pairs.append([a, b, G.trust_of(a, b.name) + G.trust_of(b, a.name)])
	pairs.sort_custom(func(x, y):
		if x[2] != y[2]: return x[2] > y[2]
		return x[0].i * 10 + x[1].i < y[0].i * 10 + y[1].i)
	var used := {}
	for pr in pairs:
		var a: Dictionary = pr[0]
		var b: Dictionary = pr[1]
		if used.has(a.name) or used.has(b.name): continue
		used[a.name] = 1; used[b.name] = 1
		var c := compare(G, a.name, b.name)
		if c.is_empty(): continue
		group_effect(G, {"m": [a.name, b.name], "topic": "notes", "catch": c, "where": "night"})

# ---------------- politics ----------------
## once per day in the house: the table reacts to the leader, pacts get weighed, grudges come out
static func politics(G) -> void:
	if int(G.S.get("pol_d", 0)) == G.S.day: return
	G.S["pol_d"] = G.S.day
	if not G.S.has("argue"): G.S["argue"] = []
	var L := leader(G)
	var gap := lead_gap(G)
	var bots: Array = G.alive().filter(func(p): return not p.human)
	if genius(G) and gap >= 2 and G.alive().size() > 3:
		G.S["gang"] = {"d": G.S.day, "on": L}
		for p in bots:
			if p.name == L: continue
			if not G.pacted(p.name, L) or G.arc(p) != "honest": G.adj(p, G.by_name(L), -1)
		# a pact with a runaway leader is a liability: the sharp ones break it
		for x in G.S.pacts.duplicate():
			if x.kind != "deal": continue
			var other := ""
			if x.a == L: other = x.b
			elif x.b == L: other = x.a
			if other == "" or G.by_name(other).human: continue
			var q: Dictionary = G.by_name(other)
			if G.arc(q) != "honest" and gap >= 3:
				G.pact_break(other, L, "%s walks away from the pact with %s. Too far ahead to protect." % [other, L])
	# grudges: pairs who hurt each other recently, or trust each other least
	for b in G.S.hist.betray:
		if G.S.day - int(b.d) <= 1 and not G.by_name(b.a).is_empty() and not G.by_name(b.b).is_empty():
			if not G.by_name(b.a).out and not G.by_name(b.b).out and not G.by_name(b.a).human and not G.by_name(b.b).human:
				G.S.argue.append({"d": G.S.day, "a": b.b, "b": b.a, "why": "betray"})
	for p in bots:
		for q in bots:
			if p.i >= q.i: continue
			if G.trust_of(p, q.name) <= -3 and G.trust_of(q, p.name) <= -2:
				G.S.argue.append({"d": G.S.day, "a": p.name, "b": q.name, "why": "grudge"})
				G.adj(p, q, -1)
	G.S.argue = G.S.argue.filter(func(x): return G.S.day - int(x.d) <= 1)

## extra weight when a bot picks someone for the cage: the saboteur's target, the leader on Genius, a known liar
static func pick_bias(G, low: Dictionary, cand: String) -> float:
	var b := 0.0
	var tw = G.S.get("twist")
	if tw != null and tw.kind == "saboteur" and tw.who == low.name and cand == tw.target: b -= 4.0
	var gang = G.S.get("gang")
	if gang != null and int(gang.d) >= G.S.day - 1 and gang.on == cand: b -= 2.0
	b -= minf(3.0, G.lies_of(cand) * 0.5 + G.betrayals_by(cand) * 0.7)
	return b

# ---------------- season twist ----------------
const GOALS := [["top2", "Finish first or second in two matches."], ["nocage", "Never be taken into the cage."], ["final", "Be one of the finalists."]]
static func make_twist(G) -> void:
	var R := XRng.new(int(G.S.base) * 59 + 17)
	var kind: String = ["saboteur", "goal"][R.pick_i(2)]
	var n: int = G.S.players.size()
	var who: int = R.pick_i(n)   # any seat, Mark's included, equally likely
	var tgt: int = (who + 1 + R.pick_i(n - 1)) % n
	if tgt == who: tgt = (who + 1) % n
	var g: Array = GOALS[R.pick_i(GOALS.size())]
	G.S["twist"] = {"kind": kind, "who": G.S.players[who].name, "target": G.S.players[tgt].name, "goal": g[0], "goal_txt": g[1],
		"done": false, "paid": false, "exposed": false, "votes": {}, "reck": false, "top2": 0, "caged": false}

static func twist_intro(G) -> String:
	var tw = G.S.get("twist")
	if tw == null: return ""
	if tw.kind == "saboteur":
		return "This season, one of you is the Saboteur, with one secret target. If the target leaves before the final, the Saboteur takes 4 Pieces. On day 4 the house names a suspect."
	return "This season, one of you has a private goal. Reach it and take 3 Pieces. Nobody else knows what it is."

static func twist_mine(G) -> String:
	var tw = G.S.get("twist")
	if tw == null or tw.who != "Mark": return ""
	if tw.kind == "saboteur": return "You are the Saboteur. Your target: %s. Get them out before the final." % tw.target
	return "Your private goal: %s" % tw.goal_txt

## after every day: progress on the twist, payouts when it lands
static func twist_tick(G) -> void:
	var tw = G.S.get("twist")
	if tw == null or tw.paid: return
	var who: Dictionary = G.by_name(tw.who)
	if who.is_empty() or who.out: return
	if tw.kind == "saboteur":
		var t: Dictionary = G.by_name(tw.target)
		if not t.is_empty() and t.out and not tw.exposed:
			tw.paid = true; tw.done = true
			who.pieces = int(who.pieces) + 4
			G.post("House", "A target has fallen. The Saboteur collects 4 Pieces. They know who they are.")
	else:
		var last = G.S.hist.last.get(tw.who)
		if tw.goal == "top2" and last != null and int(last.rank) <= 2 and int(G.S.get("top2_d", 0)) != G.S.day:
			G.S["top2_d"] = G.S.day
			tw.top2 = int(tw.top2) + 1
			if int(tw.top2) >= 2:
				tw.paid = true; tw.done = true; who.pieces = int(who.pieces) + 3
				G.post("House", "Someone has reached their private goal and takes 3 Pieces.")

## the day-4 reckoning: everyone names who they think the Saboteur is, from what they saw
static func evidence(G, sus: String) -> float:
	var tw = G.S.get("twist")
	if tw == null: return 0.0
	var e := 0.0
	for x in G.S.get("cage_log", []):
		if x.a == sus and x.b == tw.target: e += 2.0
	for x in G.S.get("vote_log", []):
		if x.a == sus and x.b == tw.target: e += 1.0
	if G.trust_of(G.by_name(tw.target), sus) <= -2: e += 0.5
	return e

static func reckoning(G, mark_vote: String) -> Dictionary:
	var tw = G.S.get("twist")
	if tw == null or tw.kind != "saboteur" or tw.reck: return {}
	tw.reck = true
	var votes := {}
	for p in G.alive():
		var v := ""
		if p.human:
			v = mark_vote
		else:
			var best := -1.0
			for q in G.alive():
				if q.name == p.name: continue
				var e: float = evidence(G, q.name) - G.trust_of(p, q.name) * 0.15 + (0.3 if q.name == leader(G) and genius(G) else 0.0)
				if q.name == tw.who and G.arc(p) == "honest" and genius(G): e += 0.4
				if p.name == tw.who and q.name == tw.target: e -= 9.0
				if e > best or (absf(e - best) < 0.001 and q.name < v): best = e; v = q.name
		if v != "": votes[v] = int(votes.get(v, 0)) + 1
		tw.votes[p.name] = v
	var top := ""
	var tv := 0
	for k in votes:
		if int(votes[k]) > tv or (int(votes[k]) == tv and k < top): tv = votes[k]; top = k
	var hit: bool = top == tw.who and tv * 2 > G.alive().size()
	if hit:
		tw.exposed = true
		var w: Dictionary = G.by_name(tw.who)
		w.pieces = maxi(0, int(w.pieces) - 3)
	return {"top": top, "n": tv, "hit": hit}

# ---------------- house groups ----------------
const G_NOTES := {"plot": [["That is not what he told me.", "Then one of us is being lied to."], ["He gave me a different name.", "Of course he did."]],
	"both_sides": [["He is promising both of us the same thing.", "And plotting against one of us."], ["He told me he was with me.", "He told me the same. Word for word."]],
	"fake_pact": [["He says he has a pact with you.", "He does not. I would know."], ["Did you make a deal with Mark?", "Never. Is that what he is saying."]]}
const G_LEAD := [["Whoever is on top is too far ahead.", "Then we stop them together. Tonight."], ["The leader will not lose a match on their own.", "So nobody helps them. Not one Piece."], ["If the leader reaches the final, it is over.", "Agreed. We pick them for the cage."]]
const G_ARGUE := {"betray": [["You broke our pact.", "I did what I had to do."], ["I trusted you.", "That was your mistake, not mine."], ["After everything, you turned on me.", "Grow up. It is a game."]],
	"grudge": [["Stay out of my way.", "Or what, exactly."], ["You have been working against me all week.", "Prove it."], ["I know what you said about me.", "Good. Then I do not have to say it again."]]}
const G_SAB := [["Someone has been chasing the same person every night.", "The Saboteur. It has to be."], ["Watch who keeps picking the same target.", "I have been."]]
const G_SMALL := [["Did you sleep at all.", "Not really. The walls are thin."], ["That match was brutal.", "I nearly lost my nerve."], ["How many Pieces do you have.", "Enough. For now."], ["The food here is terrible.", "It is the least of our problems."]]

## who stands with whom today and what they talk about. Each group: {"m": [names], "lines": [[who, text]], "topic": k}
static func groups(G) -> Array:
	var key := "%d_%d" % [G.S.day, G.alive().size()]
	if G.S.get("groups_k", "") == key: return G.S.groups
	politics(G)
	var bots: Array = G.alive().filter(func(p): return not p.human)
	var used := {}
	var out: Array = []
	var k: int = G.S.day
	# comparing notes about Mark
	for a in bots:
		for b in bots:
			if a.i >= b.i or used.has(a.name) or used.has(b.name): continue
			var c := compare(G, a.name, b.name)
			if c.is_empty(): continue
			var pool2: Array = G_NOTES[c.why]
			var L2: Array = pool2[(k + int(a.i)) % pool2.size()]
			out.append({"m": [a.name, b.name], "topic": "notes", "lines": [[a.name, L2[0]], [b.name, L2[1]]], "catch": c})
			used[a.name] = 1; used[b.name] = 1
	# arguments first: these two will not stand apart
	for ar in G.S.get("argue", []):
		if used.has(ar.a) or used.has(ar.b) or G.by_name(ar.a).out or G.by_name(ar.b).out: continue
		var pool: Array = G_ARGUE[ar.why]
		var L: Array = pool[(k + ar.a.length()) % pool.size()]
		out.append({"m": [ar.a, ar.b], "topic": "argue", "lines": [[ar.a, L[0]], [ar.b, L[1]]]})
		used[ar.a] = 1; used[ar.b] = 1
	# the gang on the leader
	var gang = G.S.get("gang")
	if gang != null and int(gang.d) == G.S.day:
		var g: Array = bots.filter(func(p): return not used.has(p.name) and p.name != gang.on).slice(0, 3)
		if g.size() >= 2:
			var L3: Array = G_LEAD[k % G_LEAD.size()]
			out.append({"m": g.map(func(p): return p.name), "topic": "leader", "lines": [[g[0].name, L3[0]], [g[1].name, L3[1]]]})
			for p in g: used[p.name] = 1
	var tw = G.S.get("twist")
	var rest: Array = bots.filter(func(p): return not used.has(p.name))
	if tw != null and tw.kind == "saboteur" and not tw.exposed and G.S.day >= 2 and rest.size() >= 2:
		var L4: Array = G_SAB[k % G_SAB.size()]
		out.append({"m": [rest[0].name, rest[1].name], "topic": "sab", "lines": [[rest[0].name, L4[0]], [rest[1].name, L4[1]]]})
		used[rest[0].name] = 1; used[rest[1].name] = 1
		rest = rest.slice(2)
	while rest.size() >= 2:
		var L5: Array = G_SMALL[(k + int(rest[0].i)) % G_SMALL.size()]
		out.append({"m": [rest[0].name, rest[1].name], "topic": "small", "lines": [[rest[0].name, L5[0]], [rest[1].name, L5[1]]]})
		rest = rest.slice(2)
	G.S["groups"] = out
	G.S["groups_k"] = key
	return out

## Mark overheard a group (or bots compared notes without him): consequences land once per group per day
static func group_effect(G, grp: Dictionary) -> void:
	if not G.S.has("geff"): G.S["geff"] = {}
	var key := "%d_%s" % [G.S.day, ",".join(grp.m)]
	if G.S.geff.has(key): return
	G.S.geff[key] = 1
	if grp.topic == "notes":
		var c: Dictionary = grp.catch
		for cl in _claims(G):
			if int(cl.get("id", -2)) == int(c.get("cx", -1)) or int(cl.get("id", -2)) == int(c.get("cy", -1)): cl["caught"] = true
		Talk.note_lie(G)
		for n in grp.m:
			var p: Dictionary = G.by_name(n)
			if not p.is_empty(): G.adj(p, G.me(), -2)
		if not G.S.has("caught"): G.S["caught"] = []
		G.S.caught.append({"d": G.S.day, "by": grp.m, "why": c.why, "where": grp.get("where", "house"), "conf": false})

## The morning after a catch, one of them walks up to Mark and says it to his face
const CONFRONT := {"plot": ["We compared notes, Mark. You gave us different names. Which one was the lie.", "You told each of us a different target. We talked. We know."],
	"both_sides": ["You promised me your protection and plotted against me in the same breath.", "We talked, Mark. You are playing both sides, and now we both know it."],
	"fake_pact": ["You told them we had a pact. We never did. Do not use my name again.", "There is no pact between us, Mark. Stop telling people there is."]}
static func confront(G) -> Dictionary:
	if G.me().out: return {}
	for cg in G.S.get("caught", []):
		if cg.get("conf", true): continue
		cg.conf = true
		var by: Array = (cg.by as Array).filter(func(n): return not G.by_name(n).is_empty() and not G.by_name(n).out)
		if by.is_empty(): continue
		by.sort_custom(func(x, y): return G.trust_of(G.by_name(x), "Mark") < G.trust_of(G.by_name(y), "Mark") or (G.trust_of(G.by_name(x), "Mark") == G.trust_of(G.by_name(y), "Mark") and x < y))
		var who: String = by[0]
		var pool: Array = CONFRONT.get(cg.why, CONFRONT.plot)
		var line: String = pool[(G.S.day + int(G.by_name(who).i)) % pool.size()]
		if not G.S.hist.has("confront"): G.S.hist["confront"] = []
		G.S.hist.confront.append({"d": G.S.day, "by": who, "why": cg.why, "line": line})
		for rest in G.S.get("caught", []): rest.conf = true
		return {"by": who, "line": line}
	return {}
