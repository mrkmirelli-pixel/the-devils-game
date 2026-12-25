extends SceneTree
# stand up, click-to-move toward a floor point, check the walker gets closer
func _initialize() -> void:
	var G = root.get_node("G")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.5).timeout
	G.new_game(7)
	G.v8_start("market"); await create_timer(0.5).timeout; G.intro_end()
	await create_timer(0.5).timeout
	var w = m.world
	G.paused = false
	w.stand_toggle(); await create_timer(0.5).timeout
	var p0: Vector3 = w.player.global_position
	var tgt := p0 + Vector3(2.0, 0, 0)
	w.walk_goal = tgt; w.has_goal = true
	for i in 30: await create_timer(0.1).timeout
	var d0 := Vector2(tgt.x - p0.x, tgt.z - p0.z).length()
	var d1 := Vector2(tgt.x - w.player.global_position.x, tgt.z - w.player.global_position.z).length()
	print("CLICKMOVE d0=", d0, " d1=", d1, " ok=", d1 < d0 - 0.5)
	quit()
