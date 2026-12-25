extends SceneTree
const Seasons := preload("res://scripts/seasons.gd")
const TG := preload("res://scripts/v8/tg.gd")
func _init() -> void:
	var bad := 0
	for m in [1, 2]:
		for slot in ["main", "prison", "final"]:
			var p: Array = Seasons.pool(slot, TG.ENG.keys(), false, 2, m)
			var off := p.filter(func(k): return Seasons.season_of(k) != m)
			print("season ", m, " ", slot, " pool ", p.size(), " off-season ", off)
			if p.is_empty(): bad += 1
	print("bad=", bad)
	quit()
