extends SceneTree
const Seasons := preload("res://scripts/seasons.gd")
# exile slot check with Season 3 unlocked: count live exile v8 tables and stuck runs, then restore the lock
func _initialize() -> void:
	var G = root.get_node("G")
	var was: bool = Seasons.unlocked()
	Seasons.set_unlocked(true)
	G.AUTO = true
	var live := 0; var stuck := 0; var kinds := {}; var scored := 0
	for sd in [11, 23, 37, 51, 77, 91, 5, 6]:
		G.new_game(sd)
		var g := 0
		var last_m = null
		while g < 20000 and G.S.get("end") == null:
			g += 1
			if G.S.stage == "v8" and G.S.m != null and G.S.m.get("exile", 0) and G.S.m != last_m:
				last_m = G.S.m; live += 1; kinds[G.S.m.kind] = 1
			G.auto_step()
		if G.S.get("end") == null: stuck += 1
		for k in G.S.exl: scored += int(G.S.exl[k].g)
	Seasons.set_unlocked(was)
	print("EXILE live=", live, " scored=", scored, " stuck=", stuck, " kinds=", kinds.keys())
	quit()
