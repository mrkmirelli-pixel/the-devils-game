class_name Chatx
## Free-question layer over Talk. Adds what the topic menu could not answer (scores, pieces, rules of the running match,
## pacts, who betrayed whom, who they are) from the real game state, and makes sure no bot says the same line twice to
## the same person: a repeat is rebuilt with a fresh lead-in and a state fact. Deterministic, no randomness.
const TG := preload("res://scripts/v8/tg.gd")

const LEAD := {
	"honest": ["Again? All right.", "You asked that before, so I will add this.", "Let me put it another way.", "Fair question, asked twice.", "Same answer, more detail.", "I will be straight with you again.", "Since you are asking again.", "I do not mind repeating myself.", "Going over it once more.", "Think of it like this.", "Once more, then.", "To be clear this time."],
	"schemer": ["Back to that? Charming.", "Persistence. I like it.", "You collect answers, do you not?", "Fine, a second helping.", "Ask nicely and the story improves.", "Curious that you return to this.", "A different angle, since you insist.", "Repeating yourself is a tell, Mark.", "Let me dress it up for you.", "Third time lucky, perhaps.", "You circle like a gull.", "Allow me to rephrase."],
	"aggressive": ["Still on this?", "You never let go.", "Listen closely this time.", "I said it. Now hear it.", "Again. Fine.", "Do not make me repeat it a third time.", "Try to keep up.", "You are wasting my time.", "Short version.", "Last time I say it.", "Annoying. But fine.", "Pay attention."],
	"cautious": ["Oh, again. Sure.", "Sorry, I will say it differently.", "I hope this helps this time.", "Let me explain better.", "I think I already said, but here goes.", "If I repeated myself, I am sorry.", "Maybe I was unclear before.", "I will try to be clearer.", "I do not mind. Really.", "One more time, gently.", "I want to get this right.", "Here is a bit more."]}
const FACT := ["It is day %d.", "I have %d Pieces right now.", "There are %d of us left.", "The cage takes the bottom %d.", "My trust in you stands at %d."]

const NOWHERE := {"honest": ["I do not have more on that.", "That is all I know."], "schemer": ["You have drained that well.", "Nothing more to sell you there."], "aggressive": ["Nothing else.", "Done with that topic."], "cautious": ["I am sorry, that is everything.", "I really have nothing else."]}

static func _h(s: String) -> int: return absi(s.hash())

static func _lines(M: Dictionary) -> Array:
	if not M.has("lines"): M["lines"] = []
	return M.lines

## Make a reply fresh: if the bot has said this exact line to the player, rebuild it. Returns a string never said before.
static func fresh(G, p: Dictionary, M: Dictionary, a: String, r: String) -> String:
	if r == "": return r
	var ls := _lines(M)
	var out := r
	if ls.has(out):
		var pool: Array = LEAD[a]
		var f := [G.S.day, int(p.pieces), G.alive().size(), G.cage_line(), G.trust_of(p, "Mark")]
		var base := _h(p.name + r)
		var done := false
		for j in pool.size() * 2:
			var lead: String = pool[(base + j) % pool.size()]
			var fi: int = (base + j) % FACT.size()
			var fact: String = FACT[fi] % f[fi]
			var cand := ("%s %s %s" % [lead, r, fact]).strip_edges() if j >= pool.size() else "%s %s" % [lead, r]
			if not ls.has(cand):
				out = cand; done = true; break
		if not done: out = "%s (%d)" % [r, ls.size()]
	ls.append(out)
	if ls.size() > 80: M.lines = ls.slice(-80)
	return out

static func _lead(G) -> Dictionary:
	var best: Dictionary = {}
	for o in G.alive():
		if best.is_empty() or int(o.pieces) > int(best.pieces): best = o
	return best

## Returns {"topic": , "r": } when the words ask something the topic menu has no answer for, else {}.
static func extra(G, p: Dictionary, words: String) -> Dictionary:
	var w := " " + words + " "
	var a: String = G.arc(p)
	var me: Dictionary = G.me()
	var has := func(ks: Array) -> bool:
		for k in ks:
			if w.contains(" " + k + " "): return true
		return false
	if has.call(["who", "what"]) and has.call(["you", "your"]) and has.call(["name", "are you", "yourself", "about you", "like"]) and not has.call(["plan", "trust"]):
		return {"topic": "who", "r": {"honest": "I am %s. I play straight and I keep my word.", "schemer": "I am %s. I like to know things before others do.", "aggressive": "I am %s. I do not lose twice.", "cautious": "I am %s. I try to stay out of trouble."}[a] % p.name}
	if has.call(["pieces", "piece", "score", "points", "rank", "ranking", "leading", "leader", "winning", "behind", "ahead", "standing", "standings", "leaderboard", "top"]):
		var L := _lead(G)
		var mine := int(p.pieces)
		var s := "I have %d Pieces." % mine
		if L.name == p.name: s += " I lead the table right now."
		elif L.human: s += " You lead with %d." % int(L.pieces)
		else: s += " %s leads with %d, and you have %d." % [L.name, int(L.pieces), int(me.pieces)]
		if G.danger_names().has(p.name): s += " I am inside the cage line."
		elif G.danger_names().has("Mark"): s += " You are inside the cage line, Mark."
		return {"topic": "score", "r": s}
	if has.call(["rules", "rule", "explain", "mechanic", "mechanics", "instructions"]) or (has.call(["how"]) and has.call(["does", "do", "works", "work"]) and has.call(["game", "match", "this", "it"])):
		var st: String = G.S.get("stage", "")
		if st == "v8" and G.S.get("m") != null:
			var VE = TG.E(G.S.m.kind)
			var rl: Array = VE.RULES
			var k := int(M_ask(G, p, "rules"))
			return {"topic": "rules", "r": "%s" % String(rl[mini(k, rl.size() - 1)]).get_slice(".", 0) + "."}
		if st == "lobby": return {"topic": "rules", "r": "The host has not named the match yet, Mark. Ask me after the call."}
		return {"topic": "rules", "r": "No match is running. The host explains each match before it starts."}
	if has.call(["pact", "pacts", "alliance", "alliances", "allies"]) and has.call(["who", "which", "any", "list"]):
		var ps: Array = []
		for x in G.S.pacts:
			if x.a == p.name: ps.append(x.b)
			elif x.b == p.name: ps.append(x.a)
		if ps.is_empty(): return {"topic": "pacts", "r": "I have no pacts at the moment, Mark."}
		return {"topic": "pacts", "r": "My pacts are with %s." % " and ".join(ps)}
	if has.call(["betray", "betrayed", "betrayal", "backstab", "broke"]):
		var hb: Array = G.S.hist.betray
		if hb.is_empty(): return {"topic": "betray", "r": "Nobody has broken a pact so far, as far as I know."}
		var b: Dictionary = hb[hb.size() - 1]
		return {"topic": "betray", "r": "The last betrayal I know of is %s against %s, on day %d." % [b.a, b.b, int(b.get("d", 0))]}
	if has.call(["why"]):
		var M: Dictionary = Talk.mem(G, p.name)
		var sd: Array = M.said
		if sd.is_empty(): return {"topic": "why", "r": "Why what, Mark? We have only just started."}
		var l: Dictionary = sd[sd.size() - 1]
		return {"topic": "why", "r": "I said that because of how things stand: %d Pieces for me, trust %d toward you, day %d." % [int(p.pieces), G.trust_of(p, "Mark"), G.S.day]}
	if has.call(["thanks", "thank"]) and not has.call(["pact"]):
		return {"topic": "thanks", "r": {"honest": "You are welcome.", "schemer": "Do not thank me yet.", "aggressive": "Fine.", "cautious": "Oh. Thank you too."}[a]}
	return {}

static func M_ask(G, p: Dictionary, key: String) -> int:
	var M: Dictionary = Talk.mem(G, p.name)
	var k := "x_" + key
	var n := int(M.asked.get(k, 0))
	M.asked[k] = n + 1
	return n

## One entry for the chat box and the tests. Returns {"topic", "reply"}; game effects are applied through Talk.ask.
static func reply(G, name: String, text: String) -> Dictionary:
	var others: Array = []
	for q in G.alive():
		if not q.human and q.name != name: others.append(q.name)
	var P: Dictionary = Intent.parse(text, others)
	var p: Dictionary = G.by_name(name)
	var topic: String = P.topic
	var arg: String = P.arg
	if p.is_empty(): return {"topic": topic, "reply": ""}
	var skip := ["bye", "threat", "plot", "bluff_pact", "bluff_safe", "promise", "lie", "about", "trust_others", "trust", "vote"]
	if not (P.intent in skip) and (P.intent != "ally" or P.words.contains("who") or P.words.contains("which") or P.words.contains("any")):
		var x := extra(G, p, P.words)
		if not x.is_empty():
			topic = "x"; arg = x.r
			var r0: String = Talk.ask(G, name, "x", arg)
			return {"topic": x.topic, "reply": r0}
	return {"topic": topic, "reply": Talk.ask(G, name, topic, arg)}

## Optional wording through an OpenAI-compatible endpoint. Config lives in user://llm.cfg (url, key, model); nothing is
## shipped. The offline reply still decides the game effect, the model only rephrases it in character.
static func llm_cfg() -> Dictionary:
	var c := ConfigFile.new()
	if c.load("user://llm.cfg") != OK: return {}
	var d := {"url": str(c.get_value("llm", "url", "")), "key": str(c.get_value("llm", "key", "")), "model": str(c.get_value("llm", "model", ""))}
	return d if d.url != "" and d.model != "" else {}

static func llm_save(url: String, key: String, model: String) -> void:
	var c := ConfigFile.new()
	c.set_value("llm", "url", url.strip_edges()); c.set_value("llm", "key", key.strip_edges()); c.set_value("llm", "model", model.strip_edges())
	c.save("user://llm.cfg")

static func llm_prompt(G, name: String, text: String, offline: String) -> Array:
	var p: Dictionary = G.by_name(name)
	var facts := "Day %d. Stage %s. %s has %d Pieces. Player Mark has %d. Trust in Mark %d. Pact with Mark: %s. Leader: %s. Cage line: %s." % [G.S.day, G.S.stage, name, int(p.pieces), int(G.me().pieces), G.trust_of(p, "Mark"), str(G.pacted(name, "Mark")), _lead(G).name, ", ".join(G.danger_names())]
	var sys := "You are %s, a %s contestant in a game of alliances and betrayal. Answer in one or two short spoken sentences, in character, no emojis, no exclamation marks. Never reveal hidden information beyond these facts. The scripted reply to keep in spirit: %s. Facts: %s" % [name, G.arc(p), offline, facts]
	return [{"role": "system", "content": sys}, {"role": "user", "content": text}]

## Await from the UI. Returns "" on any failure so the offline reply is used.
static func llm_ask(host: Node, G, name: String, text: String, offline: String) -> String:
	var cfg := llm_cfg()
	if cfg.is_empty() or host == null: return ""
	var h := HTTPRequest.new(); h.timeout = 8.0
	host.add_child(h)
	var hd := PackedStringArray(["Content-Type: application/json"])
	if cfg.key != "": hd.append("Authorization: Bearer " + cfg.key)
	var body := JSON.stringify({"model": cfg.model, "messages": llm_prompt(G, name, text, offline), "max_tokens": 90, "temperature": 0.7})
	if h.request(cfg.url, hd, HTTPClient.METHOD_POST, body) != OK:
		h.queue_free(); return ""
	var res: Array = await h.request_completed
	h.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200: return ""
	var j = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if typeof(j) != TYPE_DICTIONARY: return ""
	var ch: Array = j.get("choices", [])
	if ch.is_empty(): return ""
	var out: String = str(ch[0].get("message", {}).get("content", "")).strip_edges().replace("!", ".")
	return out if out.length() > 1 and out.length() < 400 else ""
