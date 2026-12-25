extends SceneTree
const TG := preload("res://scripts/v8/tg.gd")
const HL := preload("res://scripts/hostlines.gd")
func _init():
	var bad := 0
	for k in TG.ENG.keys():
		var E = TG.E(k)
		var w := 0
		for src in [E.INTRO, E.RULES]:
			for l in HL.clean(src):
				w += str(l).split(" ").size()
				for m in HL.NOTE + ["tand-in", "not printed", "natural reading", "not aired", "official diagram"]:
					if str(l).contains(m): print("BAD ", k, " | ", l); bad += 1
		var iw := 0
		var mx := 0
		for l in HL.intro(E):
			iw += HL.wc(str(l)); mx = max(mx, HL.wc(str(l)))
		print(k, " full ", w, " intro ", iw, " maxline ", mx)
		if iw > 260 or mx > 60: bad += 1
	print("bad=", bad)
	quit()
