extends SceneTree
# stand up, walk to the foot of the hall staircase and climb it by physics; expect to end on the balcony ledge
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
	w.stand_toggle(); await create_timer(0.3).timeout
	w.player.global_position = Vector3(-3.0, 3.25, -19.0)
	w.player.velocity = Vector3.ZERO
	w.yaw = 0.0
	for i in 200:
		var pp: Vector3 = w.player.global_position
		var v: Vector3 = w.player.velocity
		w.player.velocity = Vector3(0, v.y - 0.2, -2.6)
		w.player.move_and_slide()
		if i % 25 == 0: print("S ", w.player.global_position, " floor=", w.player.is_on_floor(), " cols=", w.player.get_slide_collision_count())
		await physics_frame
	var e: Vector3 = w.player.global_position
	print("STAIRS end=", e, " ok=", e.y > 6.5 and e.z < -21.0)
	quit()
