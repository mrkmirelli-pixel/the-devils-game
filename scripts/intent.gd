class_name Intent
## What did Mark just say? Spoken words (from the recogniser or the typed fallback) become one conversation move:
## a pact offer, a question about trust, a threat, a question about the vote or the game, a lie accusation, an
## information trade, small talk or goodbye. Keyword phrases with fuzzy matching, so near-misses from the recogniser
## ("lemonade" for "eliminate", "boat" for "vote") still land. Names are matched the same way.

const SOUNDS_LIKE := {"lemonade": "eliminate", "boat": "vote", "bowed": "vote", "line": "lie", "lion": "lying",
	"liar": "liar", "lyin": "lying", "pack": "pact", "packed": "pact", "packs": "pact", "allied": "ally", "alley": "ally",
	"rely": "ally", "trussed": "trust", "trusted": "trust", "threat": "threat", "bye": "bye", "by": "bye", "info": "information",
	"tray": "trade", "fighting": "voting", "building": "voting", "traded": "trade", "secrets": "secret", "plotting": "plot", "partners": "partner"}

## [phrase words, intent]; a phrase matches when all its words appear in order (fuzzy). Checked top to bottom.
const RULES := [
	[["good", "bye"], "bye"], [["goodbye"], "bye"], [["see", "you", "later"], "bye"], [["have", "to", "go"], "bye"], [["got", "to", "go"], "bye"], [["gotta", "go"], "bye"], [["bye"], "bye"], [["leave", "you"], "bye"], [["talk", "later"], "bye"],
	[["have", "pact", "with", "@"], "bluff_pact"], [["pact", "with", "@"], "bluff_pact"], [["allied", "with", "@"], "bluff_pact"], [["ally", "with", "@"], "bluff_pact"], [["@", "is", "with", "me"], "bluff_pact"], [["@", "and", "i", "are"], "bluff_pact"],
	[["i", "am", "safe"], "bluff_safe"], [["im", "safe"], "bluff_safe"], [["safe", "tonight"], "bluff_safe"], [["plenty", "of", "pieces"], "bluff_safe"],
	[["you", "lied"], "lie"], [["you", "lie"], "lie"], [["liar"], "lie"], [["lying"], "lie"], [["a", "lie"], "lie"], [["not", "true"], "lie"], [["you", "lied", "to", "me"], "lie"], [["lied", "to", "me"], "lie"], [["stop", "lie"], "lie"],
	[["watch", "your", "back"], "threat"], [["come", "after", "you"], "threat"], [["regret"], "threat"], [["take", "you", "down"], "threat"], [["or", "else"], "threat"], [["you", "better"], "threat"], [["destroy", "you"], "threat"], [["end", "you"], "threat"], [["threat"], "threat"], [["warning", "you"], "threat"],
	[["vote", "out", "@"], "plot"], [["go", "after", "@"], "plot"], [["get", "rid", "of", "@"], "plot"], [["eliminate", "@"], "plot"], [["take", "out", "@"], "plot"], [["against", "@"], "plot"], [["target", "@"], "plot"], [["pick", "@"], "plot"], [["cage", "@"], "plot"],
	[["protect", "you"], "promise"], [["i", "promise"], "promise"], [["wont", "pick", "you"], "promise"], [["never", "pick", "you"], "promise"], [["safe", "with", "me"], "promise"], [["keep", "you", "safe"], "promise"],
	[["trust", "@"], "about"], [["think", "of", "@"], "about"], [["think", "about", "@"], "about"], [["about", "@"], "about"], [["voting", "for", "@"], "about"], [["vote", "for", "@"], "about"], [["make", "of", "@"], "about"], [["make", "@"], "about"], [["think", "@"], "about"], [["opinion", "@"], "about"],
	[["trust", "others"], "trust_others"], [["trust", "anyone"], "trust_others"], [["who", "trust"], "trust_others"], [["trust", "anybody"], "trust_others"], [["trust", "most"], "trust_others"],
	[["trust", "you"], "trust"], [["trust", "me"], "trust"], [["honest", "with", "me"], "trust"], [["being", "honest"], "trust"], [["can", "trust"], "trust"], [["trust"], "trust"], [["count", "on", "you"], "trust"], [["on", "my", "side"], "trust"],
	[["ally"], "ally"], [["alliance"], "ally"], [["team", "up"], "ally"], [["work", "together"], "ally"], [["pact"], "ally"], [["partner"], "ally"], [["stick", "with", "me"], "ally"], [["together"], "ally"], [["deal"], "ally"], [["join", "me"], "ally"], [["side", "with", "me"], "ally"],
	[["information"], "info"], [["trade"], "info"], [["tell", "you", "what", "i", "know"], "info"], [["tell", "you", "i", "know"], "info"], [["if", "you", "tell", "me"], "info"], [["secret"], "info"], [["what", "did", "you", "hear"], "info"], [["what", "do", "you", "know"], "info"], [["know", "anything"], "info"], [["something", "true"], "info"], [["heard", "anything"], "info"], [["tell", "me", "something"], "info"], [["hear", "about"], "info"], [["intel"], "info"],
	[["who", "voting"], "vote"], [["voting"], "vote"], [["vote"], "vote"], [["eliminate"], "vote"], [["cage"], "vote"], [["sundown"], "vote"], [["who", "pick"], "vote"], [["go", "home"], "vote"], [["send", "home"], "vote"],
	[["plan"], "game"], [["game"], "game"], [["strategy"], "game"], [["match"], "game"], [["win"], "game"], [["tomorrow"], "game"], [["play"], "game"], [["next", "round"], "game"], [["round"], "game"],
	[["how", "are", "you"], "small"], [["holding", "up"], "small"], [["weather"], "small"], [["hello"], "small"], [["hi"], "small"], [["hey"], "small"], [["how", "is", "it", "going"], "small"], [["doing"], "small"], [["nice"], "small"], [["morning"], "small"], [["evening"], "small"], [["thanks"], "small"], [["thank", "you"], "small"]]

const TO_TOPIC := {"ally": "pact", "trust": "trusty", "trust_others": "trust_others", "threat": "threat", "vote": "vote", "game": "plan",
	"lie": "accuse", "info": "secret", "small": "small", "bye": "bye", "about": "about", "plot": "plot", "promise": "promise",
	"bluff_pact": "bluff", "bluff_safe": "bluff", "": "unk"}

static func norm(text: String) -> PackedStringArray:
	var t := text.to_lower().replace("'", "").replace("’", "")
	for tail in [" a nice", " the nice", " a niece", " in us"]:
		if t.ends_with(tail): t = t.substr(0, t.length() - tail.length()) + " ines"
	var clean := ""
	for ch in t:
		clean += ch if ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")) else " "
	var out := PackedStringArray()
	for w in clean.split(" ", false):
		var ww: String = SOUNDS_LIKE.get(w, w)
		if ww == "im": out.append("im")
		elif w == "i" or w == "am": out.append(w)
		else: out.append(ww)
	return out

static func lev(a: String, b: String) -> int:
	if a == b: return 0
	var n := a.length(); var m := b.length()
	if n == 0: return m
	if m == 0: return n
	var prev := PackedInt32Array(); prev.resize(m + 1)
	for j in m + 1: prev[j] = j
	for i in range(1, n + 1):
		var cur := PackedInt32Array(); cur.resize(m + 1); cur[0] = i
		for j in range(1, m + 1):
			cur[j] = mini(mini(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + (0 if a[i - 1] == b[j - 1] else 1))
		prev = cur
	return prev[m]

static func near(w: String, k: String) -> bool:
	if w == k: return true
	if k.length() <= 3 or w.length() <= 3: return false
	var d := lev(w, k)
	return d <= (1 if k.length() < 7 else 2)

const NAME_ALIKE := {"king": "Kang", "kane": "Kang", "kong": "Kang", "cang": "Kang", "prayer": "Priya", "pria": "Priya", "maria": "Priya", "prior": "Priya",
	"amora": "Amara", "mara": "Amara", "tamara": "Amara", "omara": "Amara", "amar": "Amara", "bummer": "Amara", "inez": "Ines", "agnes": "Ines", "ine": "Ines", "enes": "Ines",
	"column": "Callum", "colum": "Callum", "coun": "Callum", "calm": "Callum", "callam": "Callum", "teo": "Theo", "tio": "Theo", "leo": "Theo", "came": "Kang", "june": "Jun", "joon": "Jun", "john": "Jun"}

## names in the house the words could mean (fuzzy, so "theo" heard as "teo" still counts)
static func find_name(words: PackedStringArray, names: Array) -> String:
	for w in words:
		if NAME_ALIKE.has(w) and names.has(NAME_ALIKE[w]): return NAME_ALIKE[w]
		for n in names:
			var ln: String = String(n).to_lower()
			if w == ln or (ln.length() >= 4 and w.length() >= 4 and w[0] == ln[0] and lev(w, ln) <= 1) or (ln.length() == 3 and w.length() == 3 and lev(w, ln) <= 1 and w[0] == ln[0]):
				return n
	return ""

static func _match(words: PackedStringArray, ph: Array, name_ok: bool) -> bool:
	var j := 0
	for w in words:
		if j >= ph.size(): break
		var k: String = ph[j]
		if k == "@":
			if name_ok: j += 1
			else: return false
			continue
		if near(w, k): j += 1
	if j < ph.size() and ph[j] == "@" and name_ok: j += 1
	return j >= ph.size()

## returns {"intent": , "topic": , "arg": , "words": }
static func parse(text: String, others: Array) -> Dictionary:
	var words := norm(text)
	var nm := find_name(words, others)
	var it := ""
	if words.size() > 0:
		for r in RULES:
			var ph: Array = r[0]
			if ph.has("@") and nm == "": continue
			if _match(words, ph, nm != ""):
				it = r[1]
				break
	var arg := ""
	match it:
		"bluff_pact": arg = "pact:" + nm
		"bluff_safe": arg = "safe"
		"about", "plot": arg = nm
	return {"intent": it if it != "" else "unknown", "topic": TO_TOPIC.get(it, "unk"), "arg": arg, "words": " ".join(words)}
