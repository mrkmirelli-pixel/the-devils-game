## headless check of the v8 table games: bot-only matches, timing, seat fairness over rotations
extends SceneTree
const TG := preload("res://scripts/v8/tg.gd")
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var only := ""
	var reps := 3
	for a in args:
		if a.begins_with("--g="): only = a.substr(4)
		if a.begins_with("--n="): reps = int(a.substr(4))
	for kind in TG.ENG.keys():
		if only != "" and kind != only: continue
		var E = TG.E(kind)
		var wins := {}
		var t0 := Time.get_ticks_msec()
		var steps := 0
		for r in reps:
			for n in ([8, 5] if not args.has("--seat") else [5]):
				var names: Array = []
				for k in n: names.append("P%d" % k)
				var st: Dictionary = E.create(names, 1000 + r * 13 + n)
				var g := 0
				while not st.over and g < 5000:
					g += 1
					var mv := {}
					for i in E.turn(st): mv[i] = E.bot(st, i)
					E.apply(st, mv)
				steps += g
				var R: Array = E.ranking(st)
				var key := "%d:%d" % [n, int(R[0].i)]
				wins[key] = int(wins.get(key, 0)) + 1
				if r == 0: print(kind, " n=", n, " steps=", g, " over=", st.over, " top=", R.slice(0, 3).map(func(x): return "%s %.1f" % [x.name, float(x.score)]))
				E.board(st, 0, [])
				E.seat_info(st, 0)
		print("V8 ", kind, " ms=", Time.get_ticks_msec() - t0, " steps=", steps, " wins=", wins)
		if args.has("--seat"):
			# seat audit: 8 Genius players, many seeds; each seat's average normalised rank should be near 0.50
			var sum: Array = []; sum.resize(8); sum.fill(0.0)
			var firsts: Array = []; firsts.resize(8); firsts.fill(0)
			var ns := reps * 4
			for r in ns:
				var names: Array = []
				for k in 8: names.append("P%d" % k)
				var st: Dictionary = E.create(names, 5000 + r * 37)
				var g := 0
				while not st.over and g < 5000:
					g += 1
					var mv := {}
					for i in E.turn(st): mv[i] = E.bot(st, i)
					E.apply(st, mv)
				var R: Array = E.ranking(st)
				for k in R.size(): sum[int(R[k].i)] += float(k) / 7.0
				firsts[int(R[0].i)] += 1
			print("SEAT ", kind, " seeds=", ns, " avg_rank=", sum.map(func(x): return snappedf(x / ns, 0.01)), " firsts=", firsts)
	quit()
