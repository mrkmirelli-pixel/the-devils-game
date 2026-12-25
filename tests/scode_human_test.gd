extends SceneTree
const S := preload("res://scripts/v8/scode.gd")
func _init() -> void:
	var bad := 0
	var asked := 0
	var rounds := 0
	for sd in 30:
		var names := ["A","B","C","D","E","F","G","H"]
		var st: Dictionary = S.create(names, sd * 7 + 1)
		st["hum"] = 5
		var g := 0
		while not st.over and g < 200:
			g += 1
			var t: Array = S.turn(st)
			var mv := {}
			for i in t:
				if i == 5: asked += 1
				mv[i] = S.bot(st, i)
			if t.is_empty(): break
			S.apply(st, mv)
		if not st.over: bad += 1
	print("scode_human asked=%d bad=%d" % [asked, bad])
	quit()
