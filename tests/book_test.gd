extends SceneTree
# rulebook sorting: every engine gives an objective, steps and no empty pages
func _initialize() -> void:
	var TG = load("res://scripts/v8/tg.gd")
	var UI = load("res://scripts/ui.gd")
	var bad := 0
	for k in TG.ENG.keys():
		var E = TG.E(k)
		var s: Dictionary = UI._bk_sort(E.RULES)
		var tot: int = s.aim.size() + s.play.size() + s.score.size() + s.note.size()
		var ok: bool = s.aim.size() == 1 and tot >= E.RULES.size()
		if not ok: bad += 1
		print(k, " aim=", s.aim.size(), " play=", s.play.size(), " score=", s.score.size(), " note=", s.note.size(), " ", "ok" if ok else "BAD")
	print("BOOK bad=", bad)
	quit()
