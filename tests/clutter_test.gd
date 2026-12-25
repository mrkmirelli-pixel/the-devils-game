## board clutter audit: samples boards during bot games, counts partial overlaps, off-table cells, labels wider than their cell, label count
extends SceneTree
const TG := preload("res://scripts/v8/tg.gd")
const CHAR_W := 0.0012 * 48.0 * 0.55   # metres per character of a board label
func _init() -> void:
	var only := ""
	var verbose := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g="): only = a.substr(4)
		if a == "--v": verbose = true
	var tot := 0
	for kind in TG.ENG.keys():
		if only != "" and kind != only: continue
		var E = TG.E(kind)
		var ov := 0; var oob := 0; var wide := 0; var maxlab := 0; var ext := 0.0; var ncell := 0; var samples := 0
		var ex := ""
		for n in [4, 8]:
			var names: Array = []
			for k in n: names.append("P%d" % k)
			var st: Dictionary = E.create(names, hash([kind, n, "clu"]))
			var g := 0
			while not st.over and g < 250:
				g += 1
				var mv := {}
				for i in E.turn(st): mv[i] = E.bot(st, i)
				E.apply(st, mv)
				if g % 4 != 1: continue
				var bd: Dictionary = E.board(st, 0, [])
				var cs: Array = bd.cells
				samples += 1
				ncell = maxi(ncell, cs.size())
				var lab := 0
				for c9 in cs: ext = maxf(ext, maxf(absf(float(c9.x)) + float(c9.w) * 0.5, absf(float(c9.z)) + float(c9.d) * 0.5))
				for a in cs.size():
					var c: Dictionary = cs[a]
					var cx := float(c.x); var cz := float(c.z); var w := float(c.w); var d := float(c.d)
					if Vector2(absf(cx) + w * 0.5, absf(cz) + d * 0.5).length() > 1.5 and Vector2(cx, cz).length() > 1.45: oob += 1; if ex == "": ex = "oob %s" % str(c)
					var t := str(c.get("txt", "")).strip_edges()
					if t != "":
						lab += 1
						var longest := 0
						for ln in t.split("\n"): longest = maxi(longest, ln.length())
						if longest > 3 and longest * CHAR_W * 0.45 > w * 1.05: wide += 1; if ex == "": ex = "wide '%s' w=%.2f" % [t, w]
					for b in range(a + 1, cs.size()):
						var o: Dictionary = cs[b]
						var ox := minf(cx + w * 0.5, float(o.x) + float(o.w) * 0.5) - maxf(cx - w * 0.5, float(o.x) - float(o.w) * 0.5)
						var oz := minf(cz + d * 0.5, float(o.z) + float(o.d) * 0.5) - maxf(cz - d * 0.5, float(o.z) - float(o.d) * 0.5)
						if ox > 0.01 and oz > 0.01 and minf(minf(w, d), minf(float(o.w), float(o.d))) > 0.02:
							# containment (one inside the other) is a piece on a square, fine
							var inside: bool = (ox >= minf(w, float(o.w)) - 0.01 and oz >= minf(d, float(o.d)) - 0.01)
							if not inside: ov += 1; if ex == "": ex = "overlap %s | %s" % [str(c), str(o)]
				maxlab = maxi(maxlab, lab)
		tot += ov + oob + wide
		print("%-10s samples=%d cells<=%d labels<=%d partial_overlap=%d off_table=%d wide_label=%d ext=%.2f %s" % [kind, samples, ncell, maxlab, ov, oob, wide, ext, ex])
		if verbose and ex != "": print("    e.g. ", ex.substr(0, 220))
	print("clutter total ", tot)
	quit()
