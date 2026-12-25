extends SceneTree
# 50 varied questions to every bot: no exact repeat, never empty, and state questions answered from state
const Q := ["hello", "what is your plan", "how many pieces do you have", "who is leading", "do you trust me", "let us make a pact", "what do you think of THEO", "who are you", "who has pacts with you", "has anyone betrayed anyone", "why", "how does this game work", "who will you vote for", "tell me a secret", "thanks", "how are you", "what is the score", "who do you trust", "I am safe tonight", "I will protect you"]
func _initialize() -> void:
	var G = root.get_node("G")
	G.AUTO = true
	G.new_game(11)
	G.S.stage = "house"
	G.S.hd = {"asked": ""}
	var bad := 0
	var total := 0
	for p in G.alive():
		if p.human: continue
		var seen := {}
		for i in 50:
			var q: String = Q[i % Q.size()]
			if q.contains("THEO"): q = q.replace("THEO", "Amara" if p.name == "Theo" else "Theo")
			var R: Dictionary = Chatx.reply(G, p.name, q)
			var r: String = R.reply
			total += 1
			if p.name == "Kang" and i < 24: print(q, " -> ", r)
			if r == "" or seen.has(r):
				bad += 1
				print("BAD ", p.name, " | ", q, " | ", r)
			seen[r] = true
			if q.contains("pieces") and not r.contains("Pieces"): bad += 1; print("IRRELEVANT ", q, " | ", r)
			if q.begins_with("what do you think of") and not r.contains(q.get_slice(" of ", 1)): bad += 1; print("IRRELEVANT ", q, " | ", r)
	print("CHAT total=", total, " bad=", bad)
	quit()
