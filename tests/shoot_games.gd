extends Node
## Rendered shots of the board of each game: godot ... -- --shoot-games --games=all|kind,kind [--seed=7]
const Lang := preload("res://scripts/lang.gd")
var world
var ui
func _ready() -> void:
	var want: Array = []
	var seed_n := 7
	var all := false
	var phone := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="):
			var v: String = a.substr(8)
			if v == "all": all = true
			else: want = v.split(",")
		if a.begins_with("--seed="): seed_n = int(a.substr(7))
		if a == "--phone": phone = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots_v9/games/"))
	await get_tree().create_timer(1.0).timeout
	Lang.set_lang("en")
	ui.close_ov()
	if "--titleskip" in OS.get_cmdline_user_args():
		ui._title_card("Test")
		await get_tree().create_timer(5.0).timeout
		print("SAVED TITLESKIP after auto finish valid=", ui.title_skip.is_valid())
		var ev := InputEventKey.new()
		ev.keycode = KEY_SPACE
		ev.pressed = true
		ui._input(ev)
		ui._title_card("Test2")
		await get_tree().create_timer(0.3).timeout
		ui._input(ev)
		print("SAVED TITLESKIP manual valid=", ui.title_skip.is_valid())
		get_tree().quit()
		return
	if "--langfirst" in OS.get_cmdline_user_args():
		ui.open_lang(true)
		ui.show_title()
		await get_tree().create_timer(1.0).timeout
		for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/games/lang_first.png"))
		print("SAVED lang_first title_visible=", ui.title_layer.visible)
		get_tree().quit()
		return
	if "--settings" in OS.get_cmdline_user_args():
		G.new_game(seed_n)
		if ui.get("title_layer") != null: ui.title_layer.visible = false
		await get_tree().create_timer(1.0).timeout
		ui.open_settings()
		await get_tree().create_timer(1.0).timeout
		for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/games/settings.png"))
		print("SAVED settings")
		get_tree().quit()
		return
	if "--hall" in OS.get_cmdline_user_args():
		G.new_game(seed_n)
		if ui.get("title_layer") != null: ui.title_layer.visible = false
		await get_tree().create_timer(5.0).timeout
		for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/games/hall_between.png"))
		print("SAVED hall")
		get_tree().quit()
		return
	if all:
		want = G.TG.ENG.keys()
		want.sort()
	for k in want:
		if "--intro" in OS.get_cmdline_user_args(): await _intro(String(k), seed_n)
		elif phone: await _phone(String(k), seed_n)
		else: await _one(String(k), seed_n)
	print("SHOOT_DONE")
	get_tree().quit()

func _one(kind: String, seed_n: int) -> void:
	G.new_game(seed_n)
	G.v8_start(kind)
	if ui.get("title_layer") != null: ui.title_layer.visible = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4500 and not G.intro_on:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	if ui.title_skip.is_valid(): ui.title_skip.call()
	G.intro_end()
	G.prep_end()
	if "--seq" in OS.get_cmdline_user_args():
		# motion check: frames of the 2D board fading and popping in
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots_v9/seq/"))
		for f in 5:
			await get_tree().create_timer(0.16).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/seq/%s_%d.png" % [kind, f]))
		print("SAVED seq ", kind)
	var tag := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phase="):
			# play the human on bot moves until the engine reaches the wanted phase, then shoot it
			var want_ph: String = a.substr(8)
			tag = "_" + want_ph
			G.FAST = true
			var E = G.TG.E(kind)
			var g0 := 0
			while g0 < 400 and not G.S.m.st.over and str(G.S.m.st.phase) != want_ph:
				g0 += 1
				var mi: int = G._mi()
				if (E.turn(G.S.m.st) as Array).has(mi) and not G.S.m.pend.has(mi):
					G.v8_act(E.bot(G.S.m.st, mi))
				await get_tree().process_frame
			G.FAST = false
			print("PHASE reached ", G.S.m.st.phase, " after ", g0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--steps="):
			# play the human on bot moves for N moves, then stop on the human's own turn so the controls are lit
			var want_n: int = int(a.substr(8))
			tag = "_s%d" % want_n
			G.FAST = true
			var E2 = G.TG.E(kind)
			var n2 := 0
			G.demo_end()
			G.prep_end()
			var st2: Dictionary = G.S.m.st
			while n2 < want_n and not st2.over:
				var mi2: int = G._mi()
				if not (E2.turn(st2) as Array).has(mi2): break
				G.v8_act(E2.bot(st2, mi2))
				n2 += 1
			G.FAST = false
			print("STEPS played ", n2)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame
	for i in 6: await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://shots_v9/games/%s%s.png" % [kind, tag]))
	world.board_toggle()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame
	for i in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/games/%s_board.png" % kind))
	world.board_toggle()
	print("SAVED ", kind)

## phone UI: wait for the human decision card, then shoot the full page
func _phone(kind: String, seed_n: int) -> void:
	G.new_game(seed_n)
	G.v8_start(kind)
	if ui.get("title_layer") != null: ui.title_layer.visible = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4500 and not G.intro_on:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	if ui.title_skip.is_valid(): ui.title_skip.call()
	G.intro_end()
	G.prep_end()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000 and ui._page_key() == "":
		await get_tree().process_frame
	G.host_cur = ""; ui.menu_up = false; ui.refresh()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000 and not ui.page_full:
		await get_tree().process_frame
	await get_tree().create_timer(1.2).timeout
	print("PH host_cur=", G.host_cur, " busy=", G.busy(), " page_full=", ui.page_full, " ov=", ui.ov_kind, " right=", ui.right.visible, ui.right.position, ui.right.size, " key=", ui._page_key())
	for i in 6: await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots_v9/phone/"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/phone/%s.png" % kind))
	print("SAVED phone ", kind)

## intro panel: shoot it and print the title and first rule line, game after game in one session
func _intro(kind: String, seed_n: int) -> void:
	G.new_game(seed_n)
	G.v8_start(kind)
	if ui.get("title_layer") != null: ui.title_layer.visible = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4500 and not G.intro_on:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	if ui.title_skip.is_valid(): ui.title_skip.call()
	await get_tree().create_timer(2.0).timeout
	var ttl := (ui.intro_ov.find_child("ttl", true, false) as Label).text
	var l0 := (ui.intro_steps.get_node("s0") as Label).text
	print("INTRO ", kind, " lines=", G.intro_lines.size(), " ttl=", ttl, " s0=", l0.substr(0, 50))
	for i in 6: await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots_v9/intro/"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/intro/%s.png" % kind))
	G.intro_end()
	G.prep_end()
