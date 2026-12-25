class_name Talk
## Conversations in first person. Walk up to anyone and pick from a small wheel: ask about their plan, propose a pact,
## ask what they think of someone, accuse them, bluff, or threaten. Answers come from the game state and from memory:
## every bot remembers what you told them (S.mem), whether your bluffs held up, and who threatened whom. Pacts made here
## are real pacts; threats and believed bluffs change who they pick for the cage and how they treat you in matches.
## Everything is deterministic: the same state and the same words always get the same answer.

static func mem(G, name: String) -> Dictionary:
	if not G.S.has("mem"): G.S["mem"] = {}
	if not G.S.mem.has(name):
		G.S.mem[name] = {"asked": {}, "threat": 0, "believes": "", "bel_d": 0, "accused": 0, "said": []}
	return G.S.mem[name]

## Mark's record as a liar, seen by everyone: lies he told in matches that came out, and bluffs that were exposed.
static func mark_lies(G) -> int:
	return int(G.S.get("mlies", 0))

static func note_lie(G, n: int = 1, who: String = "Mark") -> void:
	if not G.S.has("lies"): G.S["lies"] = {}
	G.S.lies[who] = int(G.S.lies.get(who, 0)) + n
	if not G.by_name(who).is_empty() and G.by_name(who).human: G.S["mlies"] = int(G.S.get("mlies", 0)) + n

static func topics(G, name: String) -> Array:
	var st: String = G.S.stage
	if st == "night":
		return [["secret", "Tell me something true"], ["plot", "Plot against..."], ["pact", "Propose a pact"], ["promise", "Promise to protect them"], ["about", "What do you make of..."], ["threat", "Threaten"]]
	var t := [["plan", "What is your plan?"], ["about", "What do you make of..."], ["pact", "Propose a pact"], ["accuse", "Accuse"], ["bluff", "Bluff"], ["threat", "Threaten"]]
	return t

static func plot_names(G, name: String) -> Array:
	var out: Array = []
	for p in G.alive():
		if p.name != name and not p.human: out.append(p.name)
	return out

static func about_names(G, name: String) -> Array:
	var out: Array = []
	for p in G.alive():
		if p.name != name and not p.human: out.append(p.name)
	return out

static func bluff_opts(G, name: String) -> Array:
	var out: Array = []
	for n in about_names(G, name):
		out.append(["pact:" + n, "I have a pact with %s." % n])
	out = out.slice(0, 3)
	out.append(["safe", "I am safe tonight. Do not waste your pick on me."])
	return out

static func _arc(G, p) -> String: return G.arc(p)

static func _pk(a: Array, k: int) -> String: return a[posmod(k, a.size())]

const BYE := {"honest": ["Take care, Mark.", "Later, then.", "Go on. I will be here."], "schemer": ["Run along, Mark.", "Until next time.", "Do come back. I enjoy these."],
	"aggressive": ["Fine. Go.", "Finally.", "Do not waste my time again."], "cautious": ["Bye, Mark. Be careful.", "All right. See you.", "Thanks for talking to me."]}
const UNK := {"honest": ["Sorry, Mark. Say that again?", "I did not follow that.", "Say it plainly, Mark."], "schemer": ["You will have to be clearer than that.", "Hmm? Again, slowly.", "Riddles, Mark? Try again."],
	"aggressive": ["What?", "Speak up.", "Make sense or move on."], "cautious": ["Sorry, I did not catch that.", "Could you say that again?", "I am not sure what you mean, Mark."]}

## a conversation is private in a bedroom at night, or when you took them aside to the study
static func is_private(G, name: String) -> bool:
	return G.S.get("stage", "") == "night" or str(G.S.get("priv", "")) == name

## Said out in the open, a pact offer, a plot, a threat or a bluff can be overheard by anyone standing close.
## Returns the names that heard it. Private talk is safe, except that a sharp ear at the wall can catch a night plot.
static func overhear(G, name: String, topic: String, arg: String) -> Array:
	var heard: Array = []
	if is_private(G, name):
		if G.S.get("stage", "") == "night" and topic in ["plot", "pact"]:
			for o in G.alive():
				if o.human or o.name == name or o.name == arg: continue
				var a2: String = G.arc(o)
				if (a2 == "cautious" or a2 == "aggressive") and (G.S.day * 5 + int(o.i) * 3 + int(G.S.base)) % 7 == 0:
					heard.append(o.name)
					G.adj(o, G.me(), -1)
					break
	else:
		for o in G.near_names(name, 6.0):
			var q: Dictionary = G.by_name(o)
			if q.is_empty() or q.human: continue
			heard.append(o)
			match topic:
				"bluff":
					if arg == "pact:" + o:
						note_lie(G)
						G.adj(q, G.me(), -2)
				"threat", "plot": G.adj(q, G.me(), -1)
				"pact": if G.arc(q) != "honest": G.adj(q, G.me(), -1)
	if not heard.is_empty():
		G.S["overheard"] = {"by": heard, "d": G.S.day, "t": topic}
	return heard

## "Can I trust you?" The answer depends on what they actually think of you and how you have treated them.
static func _trusty(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	if G.pacted(p.name, "Mark"):
		return {"honest": "We have a pact. I keep my word.", "schemer": "We are partners, Mark. Of course you can. Mostly.", "aggressive": "We have a deal. Do not make me break it.", "cautious": "Yes. We have a pact. I hope you can say the same."}[a]
	if int(M.threat) > 0 and G.S.day - int(M.threat) <= 2:
		return {"honest": "You threatened me. Trust goes both ways, Mark.", "schemer": "After your little threat? Trust is expensive now.", "aggressive": "You threatened me. No.", "cautious": "Not after what you said to me."}[a]
	if tm >= 2: return {"honest": "Yes. You have been straight with me.", "schemer": "More than most. Which is not saying much here.", "aggressive": "So far. Keep it that way.", "cautious": "I think so. You have been kind to me."}[a]
	if tm <= -2: return {"honest": "No, Mark. Not right now.", "schemer": "Trust you? I would sooner trust the host.", "aggressive": "Not a chance.", "cautious": "I am sorry. I do not, yet."}[a]
	return {"honest": "That depends on what you do next.", "schemer": "As much as you trust me, I imagine.", "aggressive": "Earn it.", "cautious": "Maybe. Give me a reason to."}[a]

## "Who are you voting for?" Their real cage pick if they trust you, a dodge if not.
static func _vote(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	var x: String = G.least_trusted(p)
	var truthful: bool = a == "honest" or tm >= 1 or is_private(G, p.name)
	if not G.danger_names().has(p.name):
		if truthful and x != "": return ("If I end up picking, it is you, Mark. Sorry." if x == "Mark" else "If it comes to me, %s. Do not spread it around." % x)
		return {"honest": "I am safe tonight. I hope I do not have to choose.", "schemer": "Whoever annoys me last. Do not be that person.", "aggressive": "Whoever is weakest.", "cautious": "I am trying not to think about it."}[a]
	if truthful and x != "": return ("I am near the bottom. If I go in, I am taking you, Mark." if x == "Mark" else "I am near the bottom. If I go in, I am taking %s." % x)
	return {"honest": "I am in danger. That is all I will say.", "schemer": "Ask me again after sundown.", "aggressive": "Whoever I pick will regret it.", "cautious": "Please do not make me think about the cage."}[a]

## The answer a bot gives, and its effect on the game. Returns the spoken line.
static func ask(G, name: String, topic: String, arg: String = "") -> String:
	var p: Dictionary = G.by_name(name)
	if p.is_empty() or p.out: return ""
	var M := mem(G, name)
	var a := _arc(G, p)
	var tm: int = G.trust_of(p, "Mark")
	var d: int = G.S.day
	var k := topic + arg
	var n_asked := int(M.asked.get(k + str(d), 0))
	M.asked[k + str(d)] = n_asked + 1
	var r := ""
	var cold := _cold(G, p, M, a, topic)
	if cold != "":
		topic = "cold"
		r = cold
	# secrets and plots only in private: a bedroom at night or the study
	if topic in ["secret", "plot"] and not is_private(G, name):
		r = {"honest": "Not here, Mark. Too many ears. Ask me somewhere private.", "schemer": "Here? With everyone listening? Take me somewhere quiet.", "aggressive": "Not in front of everyone. Somewhere private.", "cautious": "Please, not out here. Somewhere private."}[a]
		topic = "hush"
	match topic:
		"plan": r = _plan(G, p, M, a, tm, n_asked)
		"about": r = _about(G, p, M, a, tm, arg)
		"pact": r = _pact(G, p, M, a, tm)
		"accuse": r = _accuse(G, p, M, a, tm)
		"bluff": r = _bluff(G, p, M, a, tm, arg)
		"threat": r = _threat(G, p, M, a, tm)
		"secret": r = _secret(G, p, M, a, tm)
		"plot": r = _plot(G, p, M, a, tm, arg)
		"promise": r = _promise(G, p, M, a, tm)
		"greet": r = G.chat(name, "greet")
		"trusty": r = _trusty(G, p, M, a, tm)
		"trust_others": r = G.chat(name, "trust")
		"vote": r = _vote(G, p, M, a, tm)
		"small": r = G.chat(name, "how")
		"x": r = arg
		"bye": r = _pk(BYE[a], d + int(p.i) + n_asked)
		"unk": r = _pk(UNK[a], d + int(p.i) + n_asked)
	if topic in ["pact", "plot", "threat", "accuse", "bluff", "promise"]: overhear(G, name, topic, arg)
	M.said.append({"t": topic, "a": arg, "d": d})
	if M.said.size() > 12: M.said = M.said.slice(-12)
	# the long memory: what Mark claimed, checked against the facts and read for tells
	var res: Dictionary = Mind.hear(G, name, topic, arg, G.last_tone)
	var vl: String = Mind.verdict_line(G, name, res)
	G.last_tone = {}
	if vl != "":
		M["verdict"] = res.verdict
		r = vl if res.verdict == "lie" else (r + " " + vl if r != "" else vl)
	r = Chatx.fresh(G, p, M, a, r)
	if r != "": r = G.post(name, r)
	G._done()
	return r

## After Mark betrays someone (or is caught at their wall), they shut him out for two days: the straight ones refuse to talk,
## the schemers and the aggressive ones answer, but with a lie.
static func _cold(G, p: Dictionary, M: Dictionary, a: String, topic: String) -> String:
	if topic in ["greet", "threat"]: return ""
	var d: int = G.S.day
	var hurt := int(M.get("spied", -9)) == d
	for b in G.S.hist.betray:
		if b.a == "Mark" and b.b == p.name and d - int(b.get("d", d)) <= 1: hurt = true
	if not hurt: return ""
	if a == "honest" or a == "cautious":
		return {"honest": "No, Mark. Not after what you did. We have nothing to talk about.", "cautious": "I would rather not speak to you right now. Please leave me be."}[a]
	var others: Array = G.alive().filter(func(q): return not q.human and q.name != p.name)
	if others.is_empty(): return ""
	var x: String = others[(d * 3 + int(p.i)) % others.size()].name
	if topic in ["plan", "secret", "plot"]:
		return {"schemer": "Honestly? I am going after %s. You can trust me on that." % x, "aggressive": "My plan is %s. Tell them if you like." % x}[a]
	return {"schemer": "Of course, Mark. All forgiven.", "aggressive": "Fine. Whatever you want to hear."}[a]

static func _plan(G, p: Dictionary, M: Dictionary, a: String, tm: int, again: int) -> String:
	if again > 0:
		return {"honest": "Same as before, Mark. Nothing has changed.", "schemer": "Asking twice will not get you a different answer.", "aggressive": "I told you. Go away.", "cautious": "I already said, Mark. I am keeping my head down."}[a]
	if int(M.threat) > 0 and G.S.day - int(M.threat) <= 2:
		return {"honest": "After what you said on day %d, my plan has you in it." % M.threat, "schemer": "You threatened me on day %d. I am still thinking about that." % M.threat,
			"aggressive": "You threatened me. So my plan is you, Mark.", "cautious": "You scared me on day %d. I am staying away from you." % M.threat}[a]
	var st: String = G.S.stage
	var danger: Array = G.danger_names()
	var low: bool = danger.has(p.name)
	var best := ""
	var bv := -99
	for o in G.alive():
		if o.name == p.name or o.human: continue
		var t: int = G.trust_of(p, o.name)
		if t > bv: bv = t; best = o.name
	var truthful: bool = a == "honest" or (a == "cautious" and tm >= 0) or (a == "schemer" and tm >= 2) or (a == "aggressive" and tm >= 1)
	if st == "house":
		if low:
			if truthful: return "I am near the bottom. I need a pact before sundown, and I am asking %s first." % best
			return "I am fine. Plenty of Pieces. You should worry about yourself."
		if truthful: return "I am safe tonight. If I end up picking for the cage, it will be someone who crossed me."
		return {"schemer": "Me? I am just enjoying the evening.", "aggressive": "Win. Then watch the bottom of the table burn.", "honest": "Stay out of trouble.", "cautious": "Nothing special. Stay quiet."}[a]
	if st == "lobby": return "The host has not named the match yet, Mark. Ask me after the call."
	match G.match_of(G.S.day):
		"lie":
			if truthful: return "I tell the truth in my statement and listen hard for the lie. Tokens are for sure things only."
			return "I might lie this time. Or I might not. You will have to listen."
		"exchange":
			if truthful: return "I buy what nobody else wants. Rare tokens win this."
			return "I am buying everything. Bid high if you want anything."
		"courier":
			if truthful: return "Clean cases when the inspector is careful. A little contraband when they are lazy."
			return "My cases are always clean, Mark. Always."
	return "Ask me later, Mark."

static func _about(G, p: Dictionary, M: Dictionary, a: String, tm: int, x: String) -> String:
	var o: Dictionary = G.by_name(x)
	if o.is_empty(): return "Who?"
	var t: int = G.trust_of(p, x)
	var pact: bool = G.pacted(p.name, x)
	var betrayed_me := false
	for b in G.S.hist.betray:
		if b.a == x and b.b == p.name: betrayed_me = true
	var honest_ans: bool = a == "honest" or tm >= 1
	if betrayed_me: return "%s broke a pact with me. I will not forget it." % x
	if pact:
		if honest_ans: return "%s and I have an understanding. That is all I will say." % x
		return "%s? We barely speak." % x
	if t >= 2: return "%s has been straight with me. I trust %s more than most." % [x, x]
	if t <= -2: return "I do not trust %s. Watch your back around them." % x
	if a == "schemer" and tm < 1: return "%s told me something interesting about you, Mark. I will keep it to myself." % x
	return "%s? Hard to read. I have not made up my mind." % x

static func _pact(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	for b in G.S.hist.betray:
		if b.a == "Mark" and b.b == p.name:
			return "A pact with you? You broke the last one on day %d." % b.d
	if G.S.stage != "house" and G.S.stage != "night":
		return "Ask me in the House after the match. Then we will see."
	return G.propose_pact(p.name)

static func _accuse(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	# what Mark could have against them: a betrayal of Mark, picking Mark for the cage, or working against him
	var why := ""
	for b in G.S.hist.betray:
		if b.a == p.name and b.b == "Mark": why = "betray"
	if why == "" and tm <= -2: why = "grudge"
	M.accused = G.S.day
	if why != "":
		# a true accusation said where others can hear: the table trusts them less
		for o in G.alive():
			if o.name != p.name and not o.human: G.adj(o, p, -1)
		G.adj(p, G.me(), -1)
		if why == "betray":
			return {"honest": "Yes. I broke it. I would do it again if it kept me alive.", "schemer": "Keep your voice down. Fine. It was business, Mark.", "aggressive": "I broke it. What are you going to do about it.", "cautious": "I am sorry. I panicked. Please do not tell the others."}[a]
		return {"honest": "You are right that I am not on your side. I have my reasons.", "schemer": "Accusations are cheap, Mark. Proof is expensive.", "aggressive": "Say it louder. I am not hiding.", "cautious": "I do not want trouble with you."}[a]
	# false accusation: they are hurt, and you look paranoid
	G.adj(p, G.me(), -2)
	return {"honest": "That is not true, and you know it. I will remember this.", "schemer": "Interesting. Who told you that? Because they lied to you.", "aggressive": "Watch your mouth, Mark.", "cautious": "That is not fair. I have done nothing to you."}[a]

static func _bluff(G, p: Dictionary, M: Dictionary, a: String, tm: int, arg: String) -> String:
	var lies := mark_lies(G)
	var sharp: int = {"honest": 1, "schemer": 0, "aggressive": 2, "cautious": 2}[a]
	if arg.begins_with("pact:"):
		var x := arg.substr(5)
		var real: bool = G.pacted("Mark", x)
		var knows_false: bool = (not real) and (G.pacted(p.name, x) or G.has_deal(x))
		if real:
			M.believes = "pact:" + x; M.bel_d = G.S.day
			return "Good for you two. I will remember that tonight."
		if knows_false:
			note_lie(G)
			G.adj(p, G.me(), -1)
			return "%s has a pact with someone else, Mark. Nice try." % x
		if lies > sharp:
			G.adj(p, G.me(), -1)
			return "You have lied at this table %s. I do not believe you." % _times(lies)
		M.believes = "pact:" + x; M.bel_d = G.S.day
		return {"honest": "All right. I believe you.", "schemer": "Maybe. I will take that into account.", "aggressive": "Fine. Then I will find someone else.", "cautious": "Oh. Then I will leave you alone."}[a]
	# "safe": a bluff about Pieces and pacts
	var danger: Array = G.danger_names()
	if danger.has("Mark") and (a == "honest" or a == "aggressive"):
		note_lie(G)
		return "You are near the bottom, Mark. I can count."
	if lies > sharp:
		return "You have lied at this table %s. No." % _times(lies)
	M.believes = "safe"; M.bel_d = G.S.day
	return "If you say so."

static func _threat(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	M.threat = G.S.day
	G.adj(p, G.me(), -1)
	return {"honest": "Threats do not work on me, Mark. But I heard you.", "schemer": "Noted. I will be very careful around you.", "aggressive": "Try it. I would love that.", "cautious": "Please. I do not want any trouble."}[a]

static func _invited(G, p: Dictionary) -> bool:
	return G.S.get("nt") != null and G.S.nt.get("invite", "") == p.name

## in private, a bot tells one true thing if it trusts you, or if it asked you to come
static func _secret(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	if int(M.get("spied", 0)) == G.S.day:
		return "You were at the wall tonight. I have nothing to say to you."
	if tm < 0 and not _invited(G, p):
		return {"honest": "Not tonight, Mark. I do not know you well enough.", "schemer": "Secrets cost more than a knock on the door.", "aggressive": "Get out of my room.", "cautious": "I would rather not."}[a]
	var x: String = G.least_trusted(p)
	var y: String = G.most_trusted(p)
	M["secret_d"] = G.S.day
	if x == "Mark":
		return "Honestly? You. If I am picking tomorrow, it is you. I would rather you heard it from me."
	if (G.S.day + p.i) % 2 == 0 and y != "":
		return "Between us: I am closer to %s than anyone thinks. Keep that to yourself." % y
	return "Between us: if I end up picking tomorrow, it is %s." % x

## a plot: the two of you agree to go after someone together. It shifts who they pick and how they treat the target.
static func _plot(G, p: Dictionary, M: Dictionary, a: String, tm: int, x: String) -> String:
	if x == "": return ""
	var t: Dictionary = G.by_name(x)
	if t.is_empty(): return "Who?"
	if G.pacted(p.name, x):
		G.adj(t, G.me(), -2)
		return "%s is my partner, Mark. I will be telling them you asked." % x
	var ok: bool = (tm >= 1 or _invited(G, p)) and G.trust_of(p, x) <= 1
	if not ok:
		return {"honest": "I do not plot against people, Mark.", "schemer": "Against %s? Not yet. Ask me again when it is worth it." % x, "aggressive": "I pick my own targets.", "cautious": "That is too dangerous for me."}[a]
	if not G.S.has("plots"): G.S["plots"] = []
	G.S.plots.append({"a": p.name, "t": x, "d": G.S.day})
	G.adj(p, t, -1)
	G.adj(p, G.me(), 1)
	return {"honest": "Fine. %s, then. But we do it cleanly." % x, "schemer": "%s. I was hoping you would say that." % x, "aggressive": "%s. Good. I was going there anyway." % x, "cautious": "All right. %s. Please do not tell anyone this was my idea." % x}[a]

static func _promise(G, p: Dictionary, M: Dictionary, a: String, tm: int) -> String:
	if int(M.get("promise", 0)) == G.S.day: return "You already promised. Once is enough, if you mean it."
	M["promise"] = G.S.day
	G.adj(p, G.me(), 1)
	return {"honest": "Then I will hold you to it.", "schemer": "Promises are lovely. I will remember this one.", "aggressive": "Break it and you will regret it.", "cautious": "Thank you, Mark. Really."}[a]

## How a bot picking a cage opponent weighs Mark after a conversation: a believed pact or a threat to a careful
## player keeps Mark out of their pick; a threat to an aggressive one pulls him in. Returns a trust-like bias.
static func pick_bias(G, low: Dictionary, cand: String) -> float:
	# a plot made with Mark at night: the target is who they go after
	if cand != "Mark":
		for pl in G.S.get("plots", []):
			if pl.a == low.name and pl.t == cand and G.S.day - int(pl.d) <= 2: return -3.0
		return 0.0
	if not G.S.has("mem") or not G.S.mem.has(low.name): return 0.0
	var M: Dictionary = G.S.mem[low.name]
	var b := 0.0
	var a: String = G.arc(low)
	if int(M.threat) > 0 and G.S.day - int(M.threat) <= 2:
		b += -3.0 if a == "aggressive" else (2.0 if a == "cautious" else 0.5)
	if M.believes != "" and G.S.day - int(M.bel_d) <= 1:
		b += 2.0
	return b


static func _times(n: int) -> String:
	return {1: "once", 2: "twice", 3: "three times"}.get(n, "%d times" % n)
