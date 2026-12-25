extends SceneTree
const Seasons := preload("res://scripts/seasons.gd")
const TG := preload("res://scripts/v8/tg.gd")
func _init() -> void:
	var bad := 0
	for k in TG.ENG: if Seasons.season_of(k) == 0 or Seasons.slot_of(k) == "": bad += 1; print("no info ", k)
	for k in Seasons.INFO: if not TG.ENG.has(k): bad += 1; print("unknown ", k)
	for s3 in [false, true]:
		var p: Array = Seasons.pool("main", TG.ENG.keys(), s3, 7)
		var has3 := p.any(func(k): return Seasons.season_of(k) == 3)
		if p.size() < 7 or has3 == (not s3): bad += 1
		print("s3=", s3, " main pool ", p.size(), " has S3 ", has3)
		for sl in ["prison", "exile", "final", "hidden"]:
			var q: Array = Seasons.pool(sl, TG.ENG.keys(), s3, 2)
			if q.size() < 2 or (not s3 and q.any(func(k): return Seasons.season_of(k) == 3)): bad += 1
			print(" ", sl, " ", q.size())
	print("bad=", bad)
	quit()
