extends Node
## Headless season runner: plays default moves through whole seasons, checks invariants and measures how often
## Mark wins with a naive strategy against the bots. Run: godot --headless --path . -- --logic-test [--n=40]
var bang := 0
var hv_out := ""

func _ready() -> void:
	G.AUTO = true
	var t0 := Time.get_ticks_msec()
	var n := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="): n = int(a.substr(4))
		if a.begins_with("--diff="): G.DIFF = int(a.substr(7))
		if a.begins_with("--audit-base="): audit_base = int(a.substr(13))
		if a.begins_with("--harvest="): G.harvesting = true; hv_out = a.substr(10)
	if OS.get_cmdline_user_args().has("--audit"):
		_audit(n, "honest")
		var ks: Array = G.audit_pay.keys(); ks.sort()
		for kk in ks:
			print("POS ", kk, " n=", G.audit_pay[kk][0], " avg_rank=%.2f" % (G.audit_pay[kk][1] / G.audit_pay[kk][0]))
		get_tree().quit(); return
	# 1) scripted scenarios
	for sc in ["normal", "zero3", "cage", "exile_return"]:
		var r := _season(sc, 7, false)
		print("[%s] %s" % [sc, r.line])
		print("   elim: ", r.elim)
		print("   matches: ", r.matches, " betray=", r.betray, " courier_rounds=", r.cr_rounds)
	# 2) win rate with a naive strategy, then with the strong line, over many seeds
	for mode in [true, false]:
		var wins := 0
		var fin := 0
		var places := {}
		var errs := 0
		for k in n:
			var r2 := _season("normal", 1000 + k * 37, mode)
			for e in G.S.hist.elim:
				if e.name == "Mark": deaths[str(mode) + ":" + String(e.why).split(" ")[0] + String(e.why).split(" ")[1]] = int(deaths.get(str(mode) + ":" + String(e.why).split(" ")[0] + String(e.why).split(" ")[1], 0)) + 1
			if r2.err != "": errs += 1; print("   ERR seed ", 1000 + k * 37, ": ", r2.err)
			if r2.champ == "Mark": wins += 1
			if r2.final_mark: fin += 1
			places[r2.endkind] = int(places.get(r2.endkind, 0)) + 1
		var rk: Array = G.rep_k.keys(); rk.sort_custom(func(a, b): return G.rep_k[a] > G.rep_k[b])
		for q in rk.slice(0, 25): print("  REP ", G.rep_k[q], " ", q)
		print("LINES posts=%d silent_beats=%d (%.1f%%)" % [G.n_posts, G.n_beats, 100.0 * G.n_beats / maxf(1.0, G.n_posts)])
		print("WINRATE %s: Mark won %d of %d seasons (%.0f%%). Reached the final %d. Endings %s. Errors %d" % ["naive" if mode else "strong", wins, n, 100.0 * wins / n, fin, str(places), errs])
	print("MARK_ELIM ", deaths)
	print("V7_STATS ", v7)
	for jr in juries: print("JURY ", jr)
	# 3) the lying test player: strong play, but two bots get different stories every day and a fake pact every other day
	G.AUTO_LIAR = true
	var lw := 0
	var lf := 0
	var lfw := 0
	var lclaims := 0
	var lcaught := 0
	var lnight := 0
	var lconf := 0
	var lconf_ex := ""
	for k in n:
		var r3 := _season("normal", 1000 + k * 37, false)
		if r3.champ == "Mark": lw += 1
		lclaims += G.S.get("claims", []).size()
		for cg in G.S.get("caught", []):
			lcaught += 1
			if cg.get("where", "") == "night": lnight += 1
		lconf += G.S.hist.get("confront", []).size()
		if lconf_ex == "" and not G.S.hist.get("confront", []).is_empty(): lconf_ex = "%s: %s" % [G.S.hist.confront[0].by, G.S.hist.confront[0].line]
		if G.S.get("fin") != null and G.finalists().has("Mark"):
			lf += 1
			if G.S.fin.winner == "Mark": lfw += 1
	G.AUTO_LIAR = false
	print("LIAR claims=%d caught=%d (night %d) confrontations=%d | Mark won %d of %d, finals %d won %d" % [lclaims, lcaught, lnight, lconf, lw, n, lf, lfw])
	print("LIAR example: ", lconf_ex)
	# spectator: a season where Mark goes out early, watched to the end
	G.NAIVE = true
	var g := 0
	# the first season (from 4242 on) where Mark goes out early enough to watch the rest
	for sd in range(4242, 4250):
		G.new_game(sd)
		g = 0
		while G.S.stage != "ending" and g < 4000:
			g += 1
			G.auto_step()
		if G.spect_can(): break
	var sp_ok := false
	print("SPECT_PRE stage=", G.S.stage, " end=", G.S.end, " day=", G.S.day, " steps=", g)
	if G.spect_can():
		G.spect_start()
		var g2 := 0
		while G.S.stage != "ending" and g2 < 400:
			g2 += 1
			G.reveals.clear(); G.reveal_cur = null
			if G.S.stage == "final":
				G.auto_step()
			elif G.S.stage == "sundown" and G.S.cg != null and not G.S.cg.done:
				G.cage_round(G.bot_take_c(G.S.cg, G.by_name(G.S.cg.turn)), G.bot_block_c(G.S.cg, G.by_name(G.other(G.S.cg, G.S.cg.turn))))
			else:
				G.spect_next()
		sp_ok = G.S.stage == "ending"
		print("SPECTATOR watched to day %d, stage %s, champ %s, jury votes %s" % [G.S.day, G.S.stage, G.S.champ, str(G.S.fin.votes if G.S.fin != null else {})])
	G.SPECT = false
	print("SPECTATOR_OK ", sp_ok)
	print("MARK_RANKS ", ranks)

	print("EXCLAMATION_MARKS_IN_TEXT ", bang)
	if G.harvesting:
		# v7 pools that are only spoken outside the fast sims: per bot, by temperament
		G.new_game(1)
		for p in G.S.players:
			if p.human: continue
			var a: String = G.arc(p)
			var pools: Array = [Mind.READ[a], Mind.CALM[a], Mind.CAUGHT.values(), G.CASE_SAY.values()]
			for grp in [Mind.G_NOTES.values(), [Mind.G_LEAD], Mind.G_ARGUE.values(), [Mind.G_SAB], [Mind.G_SMALL]]:
				for pool in grp:
					for pair in pool: pools.append(pair)
			for pool in pools:
				for t in pool:
					if t is String: G.harvest[p.name + "\t" + t] = 1
		var f := FileAccess.open(hv_out, FileAccess.WRITE)
		for k in G.harvest.keys(): f.store_line(k)
		f.close()
		print("HARVEST lines=", G.harvest.size())
	print("LOGIC_TEST_DONE ms=", Time.get_ticks_msec() - t0)
	get_tree().quit()

## Bias audit: Mark's seat is played by the same bot policy as everyone else. Each seat should win about 1 in 8.
var audit_base := 5000
func _audit(n: int, arc: String) -> void:
	G.AUDIT_ARC = arc
	var wins := {}
	var fins := {}
	var surv := {}
	var cl := {}
	for k in n:
		G.new_game(audit_base + k * 31)
		G.me().human = false
		G.sim_main_day()
		G.S["p1"] = {}
		for p in G.S.players: G.S.p1[p.name] = int(p.pieces)
		for c in G.S.chq: G.choose_door(G.by_name(c), G.bot_door(G.by_name(c)))
		G.S.chq = []
		G.sim_rest()
		var ch: String = G.S.champ
		wins[ch] = int(wins.get(ch, 0)) + 1
		if G.S.get("fin") != null:
			for f in G.S.fin.fins: fins[f] = int(fins.get(f, 0)) + 1
		for p in G.S.players:
			surv[p.name] = float(surv.get(p.name, 0.0)) + (float(p.out) if p.out else 8.0) / n
		for x in G.S.get("cage_log", []):
			cl[x.a + ":low"] = int(cl.get(x.a + ":low", 0)) + 1
			cl[x.b + ":picked"] = int(cl.get(x.b + ":picked", 0)) + 1
		for e in G.S.hist.elim:
			var w: String = String(e.why).split(" ")[0] + String(e.why).split(" ")[1]
			cl[e.name + ":" + w] = int(cl.get(e.name + ":" + w, 0)) + 1
		var d1: Array = G.S.get("pay1", [])
		for p in G.S.players:
			cl[p.name + ":pieces_d1"] = int(cl.get(p.name + ":pieces_d1", 0)) + int(G.S.get("p1", {}).get(p.name, 0))
	G.AUDIT_ARC = ""
	var rows: Array = []
	for nm in G.NAMES.map(func(x): return x[0]):
		rows.append("%s %d (%.1f%%) finals %d avg-exit-day %.2f" % [nm, int(wins.get(nm, 0)), 100.0 * int(wins.get(nm, 0)) / n, int(fins.get(nm, 0)), float(surv.get(nm, 0.0))])
	var ck: Array = cl.keys(); ck.sort()
	print("CAGE ", ", ".join(ck.map(func(k): return "%s=%d" % [k, cl[k]])))
	print("AUDIT arc=%s n=%d | %s" % [arc if arc != "" else "own-temperaments", n, " | ".join(rows)])

var hv_done := {}
var v7 := {"caught": 0, "lies": 0, "takes": 0, "pact_breaks": 0, "gang_days": 0, "sab_exposed": 0, "sab_paid": 0, "goal_paid": 0, "jury_seasons": 0, "jury_mark_final": 0, "jury_mark_won": 0}
var deaths := {}
var juries: Array = []
var ranks := {}
## Voice pre-generation: ask every bot every question on a copy of the state, keep only the words.
func _harvest_talk() -> void:
	var keep: Dictionary = G.S.duplicate(true)
	for p in G.alive():
		if p.human: continue
		var jobs: Array = [["greet", ""], ["plan", ""], ["plan", ""], ["pact", ""], ["accuse", ""], ["threat", ""],
			["trusty", ""], ["trust_others", ""], ["vote", ""], ["small", ""], ["small", ""], ["bye", ""], ["bye", ""], ["bye", ""], ["unk", ""], ["unk", ""], ["unk", ""], ["secret", ""], ["plot", "Theo"]]
		for n in Talk.about_names(G, p.name): jobs.append(["about", n])
		for b in Talk.bluff_opts(G, p.name): jobs.append(["bluff", b[0]])
		if G.S.stage == "night":
			jobs.append(["secret", ""]); jobs.append(["promise", ""])
			for n in Talk.plot_names(G, p.name): jobs.append(["plot", n])
		for j in jobs:
			G.S = keep.duplicate(true)
			Talk.ask(G, p.name, j[0], j[1])
		if G.S.stage == "night":
			# private answers when they invited Mark, and when he trusts them more
			G.S = keep.duplicate(true)
			G.S.nt.invite = p.name
			Talk.ask(G, p.name, "secret")
			for n in Talk.plot_names(G, p.name):
				G.S = keep.duplicate(true)
				G.S.nt.invite = p.name
				Talk.ask(G, p.name, "plot", n)
			G.S = keep.duplicate(true)
			G.S.mem = G.S.get("mem", {})
			Talk.mem(G, p.name)["spied"] = G.S.day
			Talk.ask(G, p.name, "secret")
		# the cold shoulder after a betrayal
		G.S = keep.duplicate(true)
		G.S.hist.betray.append({"a": "Mark", "b": p.name, "d": G.S.day})
		for tp in ["plan", "secret", "pact", "about", "trusty", "vote"]: Talk.ask(G, p.name, tp, "")
		# in the study: private answers in daylight
		G.S = keep.duplicate(true)
		G.S["priv"] = p.name
		for tp in ["secret", "vote", "trusty"]: Talk.ask(G, p.name, tp, "")
		for n in Talk.plot_names(G, p.name):
			G.S = keep.duplicate(true)
			G.S["priv"] = p.name
			Talk.ask(G, p.name, "plot", n)
		# the same questions after a threat and a few exposed lies, so those answers exist too
		G.S = keep.duplicate(true)
		Talk.ask(G, p.name, "threat")
		Talk.ask(G, p.name, "plan")
		Talk.ask(G, p.name, "trusty")
		G.S["mlies"] = 3
		for b in Talk.bluff_opts(G, p.name): Talk.ask(G, p.name, "bluff", b[0])
	G.S = keep

func _season(sc: String, seed_v: int, naive: bool) -> Dictionary:
	G.NAIVE = naive
	G.new_game(seed_v)
	var steps := 0
	var forced := false
	var matches := {}
	var cr_rounds := 0
	var err := ""
	var final_mark := false
	while G.S.stage != "ending" and steps < 6000:
		steps += 1
		var st: String = G.S.stage
		if st == "house" and G.S.hist.last.has("Mark") and not hv_done.has("r" + str(seed_v) + str(G.S.day) + str(naive)):
			hv_done["r" + str(seed_v) + str(G.S.day) + str(naive)] = 1
			var L: Dictionary = G.S.hist.last.Mark
			var kk := ("naive " if naive else "strong ") + String(L.m)
			if not ranks.has(kk): ranks[kk] = [0, 0.0]
			ranks[kk][0] += 1
			ranks[kk][1] += float(L.rank) / float(L.n)
		if st == "lobby": matches[G.match_of(G.S.day)] = int(matches.get(G.match_of(G.S.day), 0)) + 1
		if st == "final" and G.S.cg != null and (G.S.cg.a == "Mark" or G.S.cg.b == "Mark"): final_mark = true
		if sc == "zero3" and G.S.day == 3 and st == "house" and not forced and G.S.vault != null and G.S.vault.state != "open":
			G.me().pieces = 0; forced = true
			G.S.pacts = G.S.pacts.filter(func(x): return x.a != "Mark" and x.b != "Mark")
		if sc == "cage" and st == "house" and G.S.day == 2 and not forced:
			for p in G.alive(): p.pieces = 6
			G.me().pieces = 1; forced = true
			G.S.pacts = G.S.pacts.filter(func(x): return x.a != "Mark" and x.b != "Mark")
			if G.S.hd != null: G.S.hd.state = "done"
		if sc == "exile_return" and st == "house" and G.S.day == 2 and not forced:
			G.me().pieces = 0; forced = true
			G.S.pacts = G.S.pacts.filter(func(x): return x.a != "Mark" and x.b != "Mark")
			if G.S.hd != null: G.S.hd.state = "done"
		if sc == "exile_return" and st == "exile" and G.S.exl.has("Mark"):
			if not G.S.xg.done and G.S.xg.hist.size() >= 1:
				G.exile_guess(G.S.xg.code); continue
		if G.harvesting and st in ["house", "lobby", "lie", "exchange", "courier", "gavel", "inside", "tally", "ledger", "recall", "pairs", "night"] and not hv_done.has(str(seed_v) + st + str(G.S.day)):
			hv_done[str(seed_v) + st + str(G.S.day)] = 1
			_harvest_talk()
		var r := G.auto_step()
		if r == "idle":
			err = "idle at %s" % st; break
	for f in G.S.feed:
		if String(f.t).contains("!"): bang += 1
	v7.caught += G.S.get("caught", []).size()
	v7.lies += int(G.S.get("mlies", 0))
	for b in G.S.hist.betray:
		if b.get("kind", "") == "take": v7.takes += 1
		if b.get("kind", "") == "pact": v7.pact_breaks += 1
	if G.S.get("gang") != null: v7.gang_days += 1
	var tw = G.S.get("twist")
	if tw != null:
		if tw.exposed: v7.sab_exposed += 1
		if tw.paid and tw.kind == "saboteur": v7.sab_paid += 1
		if tw.paid and tw.kind == "goal": v7.goal_paid += 1
	if G.S.get("fin") != null and G.S.fin.winner != "" and not G.AUTO_LIAR:
		var tl: Dictionary = G.S.fin.get("tally", {})
		juries.append("%s fins=%s winner=%s tally=%s edge=%s mark_final=%s" % ["naive" if naive else "strong", str(G.finalists()), G.S.fin.winner, str(tl), G.S.fin.edge, str(G.finalists().has("Mark"))])
		v7.jury_seasons += 1
		if G.finalists().has("Mark"): v7.jury_mark_final += 1
		if G.S.fin.winner == "Mark": v7.jury_mark_won += 1
	var el: Array = []
	for e in G.S.hist.elim: el.append("d%d %s (%s)" % [e.d, e.name, e.why])
	var W := G.winner()
	var line := "seed=%d steps=%d day=%d stage=%s end=%s champ=%s winner=%s" % [seed_v, steps, G.S.day, G.S.stage, str(G.S.end), G.S.champ, W.get("name", "-")]
	if G.S.stage != "ending" and err == "": err = "did not finish"
	return {"line": line, "elim": "; ".join(el), "matches": matches, "betray": G.S.hist.betray.size(), "cr_rounds": cr_rounds,
		"champ": G.S.champ if G.S.champ != "" else W.get("name", ""), "err": err, "final_mark": final_mark, "endkind": String(G.S.end.kind) if G.S.end != null else "none"}
