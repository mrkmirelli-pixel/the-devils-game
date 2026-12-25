## per-game sweep: table sizes 2..8, a scripted human seat walks moves(), checks move lists, text and ranking
extends SceneTree
const TG := preload("res://scripts/v8/tg.gd")
var bad := 0
func _fail(kind: String, msg: String) -> void:
	bad += 1
	print("FAIL ", kind, " ", msg)
func _txt_ok(kind: String, s: String, what: String) -> void:
	if s.contains("!"): _fail(kind, what + " has exclamation: " + s.substr(0, 60))
	for k in s.length():
		if s.unicode_at(k) >= 0x1F000: _fail(kind, what + " has emoji"); return
func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g="): only = a.substr(4)
	for kind in TG.ENG.keys():
		if only != "" and kind != only: continue
		var E = TG.E(kind)
		var t0 := Time.get_ticks_msec()
		if not (E.INTRO is Array) or not (E.RULES is Array): _fail(kind, "INTRO or RULES not array")
		for s in E.INTRO: _txt_ok(kind, str(s), "intro")
		for s in E.RULES: _txt_ok(kind, str(s), "rules")
		_txt_ok(kind, str(E.TITLE), "title")
		var done := 0
		var total := 0
		var maxopt := 0
		for n in [2, 3, 4, 5, 6, 7, 8]:
			if kind == "patrol" and n < 3: done += 1; continue  # a main match, never played at two
			var names: Array = []
			for k in n: names.append("P%d" % k)
			var hs: int = (n % 3) if (n % 3) < n else 0
			var st: Dictionary = E.create(names, hash([kind, n]))
			var g := 0
			var hd := 0
			while not st.over and g < 6000:
				g += 1
				var mv := {}
				var tn: Array = E.turn(st)
				if tn.is_empty(): _fail(kind, "n=%d empty turn list while not over" % n); break
				for i in tn:
					var ml: Array = E.moves(st, i)
					if i == hs:
						if ml.is_empty(): _fail(kind, "n=%d step %d human has no moves" % [n, g]); mv[i] = E.bot(st, i); continue
						var seen := {}
						for m in ml:
							if not (m is Dictionary) or not m.has("id") or not m.has("parts") or m.parts.is_empty():
								_fail(kind, "bad move shape"); break
							for p in m.parts: _txt_ok(kind, str(p), "part")
							var key0 := str(m.id) + "|" + str(m.parts)   # the same id on two different paths is fine (Memory Poker pairs)
							if seen.has(key0): _fail(kind, "dup move " + key0); break
							seen[key0] = true
						# click-tree width per level
						var lv := {}
						for m in ml:
							for d in m.parts.size():
								var key := str(m.parts.slice(0, d + 1))
								lv[str(m.parts.slice(0, d))] = lv.get(str(m.parts.slice(0, d)), {})
								lv[str(m.parts.slice(0, d))][key] = true
						for k2 in lv: maxopt = maxi(maxopt, (lv[k2] as Dictionary).size())
						hd += 1
						mv[i] = ml[hash([kind, n, g]) % ml.size()].id if hd <= 60 else E.bot(st, i)  # after 60 random moves the human plays like a bot so open-ended games end
					else:
						var b = E.bot(st, i)
						if ml.size() > 0 and ml.size() < 400 and kind != "garden":  # garden humans pick from preset placements, bots search more
							var ok := false
							for m in ml:
								if str(m.id) == str(b): ok = true; break
							if not ok: _fail(kind, "n=%d bot move %s not in moves()" % [n, str(b)]); 
						mv[i] = b
				E.apply(st, mv)
				E.board(st, hs, [])
				var info = E.seat_info(st, hs)
				_txt_ok(kind, str(info), "seat_info")
			if not st.over: _fail(kind, "n=%d softlock after %d steps" % [n, g]); continue
			var R: Array = E.ranking(st)
			if R.size() != n: _fail(kind, "n=%d ranking size %d" % [n, R.size()])
			var ids := {}
			for r in R: ids[int(r.i)] = true
			if ids.size() != n: _fail(kind, "n=%d ranking has duplicate seats" % n)
			done += 1; total += g
		print("SWEEP ", kind, " sizes_ok=", done, "/7 steps=", total, " maxtop=", maxopt, " ms=", Time.get_ticks_msec() - t0)
	print("SWEEP_BAD ", bad)
	quit()
