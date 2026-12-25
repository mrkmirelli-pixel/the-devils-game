extends Node
## Plays a season on its own with the real presentation (host, reveals, walk, seated players) and saves screenshots
## to shots_v2/. 3D rendering is switched off between shots so the season moves quickly in software rendering, then
## switched on for a dozen frames before each capture so shadows, reflections and haze have settled.
## Scenario a: Mark plays the cage on day 2, the Courier on day 3, goes to 0 Pieces on day 4 (choice room), and the
## season plays to its end. Scenario b: an early exit on day 1-2 shows the exile games and the return.
var world
var ui
var wait := 0.0
var shots := {}
var dir := "res://shots_v5/"
var until := ""
var steps := 0
var forced := {}
var started := false
var t := 0.0
var max_time := 2400.0
var phase_t := 0.0
var last_key := ""
var in_shot := false
var scen := "a"
const B_SHOTS := ["18_choice_room", "19_exile_code_break", "20_return", "21_final", "22b_ending_out", "23_cage_mark_day1"]

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--scen-b"):
		scen = "b"
	if OS.get_cmdline_user_args().has("--scen-t"):
		scen = "t"
		dir = "res://shots_v6/"
	if OS.get_cmdline_user_args().has("--scen-v"):
		scen = "v"
		dir = "res://shots_v71/"
		G.AUTO_LIAR = true
		G.FORCE_SCHED = ["ledger", "recall", "pairs", "lie", "tally", "gavel", "inside"]
	if OS.get_cmdline_user_args().has("--scen-8"):
		scen = "8"
		dir = "res://shots_v8/"
		G.FORCE_SCHED = ["tigers", "hidden5", "target20", "squares", "colours", "snipe", "hunt"]
	if OS.get_cmdline_user_args().has("--one-t20"):
		G.FORCE_SCHED = ["target20"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--until="): until = a.substr(8)
		if a.begins_with("--one="):
			scen = "8"; dir = "res://shots_v8/"
			G.FORCE_SCHED = [a.substr(6)]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	G.auto_door = "red"
	RenderingServer.render_loop_enabled = true

const V_SHOTS := ["60_confrontation", "61_jury_vote", "62_spectator_hidden_pieces"]
const T_SHOTS := ["40_tally", "40b_tally_table", "41_tally_results", "42_voice_chat", "43_private_walk", "44_private_study", "33b_night", "36b_confessional", "45_tags_hall"]
func _wanted(name: String) -> bool:
	if scen == "t":
		return T_SHOTS.has(name)
	if scen == "v":
		return V_SHOTS.has(name)
	if scen == "8":
		return name.begins_with("7")
	if scen == "b":
		return B_SHOTS.has(name) or name == "01_title"
	return not B_SHOTS.has(name) or name == "21_final" or name == "18_choice_room"

func shot(name: String, host_too: bool = false) -> void:
	if shots.has(name):
		return
	shots[name] = true
	if scen == "b" and name == "22_ending": name = "22b_ending_out"
	if not _wanted(name):
		return
	in_shot = true
	RenderingServer.render_loop_enabled = true
	var t0 := Time.get_ticks_msec()
	var fr := 0
	while fr < 12 or Time.get_ticks_msec() - t0 < 1200:
		await RenderingServer.frame_post_draw
		fr += 1
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(dir + name + ".png"))
	if host_too:
		var himg: Image = world.host.vp.get_texture().get_image()
		himg.save_png(ProjectSettings.globalize_path(dir + name + "_closeup.png"))
	print("SHOT ", name, " stage=", G.S.get("stage", "title"), " frames=", fr, " ms=", Time.get_ticks_msec() - t0)
	RenderingServer.render_loop_enabled = false
	in_shot = false
	if until != "" and name == until:
		_finish()

var dbg_t := 0.0
func _process(delta: float) -> void:
	t += delta
	if in_shot:
		return
	if t > max_time:
		print("DIRECTOR TIMEOUT")
		_finish()
		return
	if wait > 0:
		wait -= delta
		return
	if not started:
		if t < 1.5:
			return
		if not shots.has("01_title"):
			await shot("01_title")
			return
		started = true
		ui.menu_up = false
		ui.page_pref = false
		world.no_mouse = true
		G.paused = false
		G.new_game(20261124)
		if scen == "t":
			# jump straight to day 6, the Tally, so the new match, voice chat and private talk can be shown
			G.S.day = 6
			G.changed.emit()
		RenderingServer.render_loop_enabled = false
		wait = 0.3
		return
	var S: Dictionary = G.S
	var st: String = S.stage
	var key := "%d_%s_%s" % [S.day, st, _sub()]
	dbg_t += delta
	if dbg_t > 8.0:
		dbg_t = 0.0
		print("DBG ", key, " busy=", G.busy(), " walk=", world.walk != null, " host=", G.host_cur, " ph=", phase_t)
	if key != last_key:
		last_key = key
		phase_t = 0.0
	phase_t += delta
	if world.walk != null:
		world.skip_walk()
		return
	if G.host_cur != "":
		if st == "lobby" and S.day == 1 and not shots.has("02_host_tv") and phase_t > 1.0:
			world.player.global_position = Vector3(-5.2, 0.05, 2.0)
			world.yaw = 1.32
			world.pitch = 0.02
			world.cam_pos = world.player.global_position + Vector3(0, 1.62, 0)
			await shot("02_host_tv", true)
			return
		if phase_t < (1.2 if (st == "lobby" and S.day == 1) else 0.1):
			return
		G.skip_host()
		return
	if G.busy():
		if G.reveal_cur != null and st == "lie" and S.m.st.phase == "challenge" and not shots.has("06_reveal_statements"):
			await shot("06_reveal_statements"); return
		if G.reveal_cur != null and st == "courier" and S.m.st.phase == "settle" and str(G.reveal_cur.text).contains("opens") and not shots.has("25_courier_inspection_reveal"):
			await shot("25_courier_inspection_reveal"); return
		if G.reveal_cur != null and st == "courier" and S.m.st.phase != "pack" and str(G.reveal_cur.text).contains("declares") and not shots.has("24b_courier_declare"):
			await shot("24b_courier_declare"); return
		if G.reveal_cur != null and st == "sundown" and S.cg.rounds >= 1 and not shots.has("11_cage_reveal"):
			await shot("11_cage_reveal"); return
		if phase_t > 0.15:
			G.skip_reveals()
		return
	if phase_t < 0.1:
		return
	# scenario hooks
	if scen == "8" and st == "v8" and not S.m.st.over and (S.m.log as Array).size() >= 3 and not shots.has("7_" + str(S.m.kind)):
		await shot("7_" + str(S.m.kind)); return
	if scen == "8" and not G.me().out: G.me().pieces = maxi(int(G.me().pieces), 30)
	if scen == "8" and (S.stage == "ending" or ["tigers", "hidden5", "target20", "squares", "colours", "snipe", "hunt"].all(func(k): return shots.has("7_" + k))):
		print("DIRECTOR_DONE v8 day=", S.day); get_tree().quit(); return
	if scen == "v":
		var hv = await _hooks_v(S, st)
		if hv: return
	if scen == "t" and st == "tally" and not S.m.st.over and not shots.has("45_tags_hall") and phase_t > 1.0:
		await shot("45_tags_hall"); return
	if scen == "t" and st == "house" and S.day == 6:
		var bots: Array = G.alive().filter(func(q): return not q.human and not G.pacted(q.name, "Mark"))
		if bots.is_empty(): bots = G.alive().filter(func(q): return not q.human)
		var nm: String = bots[0].name
		if not shots.has("42_voice_chat"):
			in_shot = true
			var bp: Vector3 = world.AV[nm].root.global_position
			var fwd := Vector3(sin(world.AV[nm].root.rotation.y), 0, cos(world.AV[nm].root.rotation.y))
			world.player.global_position = bp + fwd * 1.3 + Vector3(0, 0.05, 0)
			ui.force_mic_ui = true
			ui.open_chat(nm)
			await get_tree().create_timer(0.6).timeout
			ui._chat_heard("can i trust you")
			await get_tree().create_timer(1.6).timeout
			ui._on_asr_state("listening")
			in_shot = false
			await shot("42_voice_chat")
			ui._on_asr_state("idle")
			return
		if not shots.has("43_private_walk"):
			in_shot = true
			ui._chat_private()
			await get_tree().create_timer(0.7).timeout
			in_shot = false
			await shot("43_private_walk")
			return
		if not shots.has("44_private_study"):
			in_shot = true
			await get_tree().create_timer(2.2).timeout
			ui._chat_heard("what do you know about the others")
			await get_tree().create_timer(1.8).timeout
			in_shot = false
			await shot("44_private_study")
			ui.close_ov()
			wait = 0.5
			return
	if scen == "t" and st == "night":
		if not shots.has("33b_night"):
			if phase_t > 1.0: await shot("33b_night")
			return
		if not shots.has("36b_confessional"):
			in_shot = true
			ui.open_confessional()
			await get_tree().create_timer(1.4).timeout
			in_shot = false
			await shot("36b_confessional")
			ui._conf_say(G.CONF_MARK[1]); return
		_finish(); return
	if scen == "b" and st == "house" and S.day == 1 and not forced.has("cage"):
		forced["cage"] = true
		S.pacts = S.pacts.filter(func(x): return x.a != "Mark" and x.b != "Mark")
		G.me().pieces = 1
		for p in G.alive():
			if not p.human: p.pieces = maxi(p.pieces, 3)
		S.hd.state = "done"
		G.changed.emit(); wait = 0.1; return
	if scen == "b" and st == "house" and S.day == 2 and not forced.has("zero") and not G.me().out:
		forced["zero"] = true
		S.pacts = S.pacts.filter(func(x): return x.a != "Mark" and x.b != "Mark")
		G.me().pieces = 0
		S.hd.state = "done"
		G.changed.emit(); wait = 0.1; return
	if scen == "b" and st == "sundown" and S.day == 1 and S.cg.first != "" and not S.cg.done and not shots.has("23_cage_mark_day1"):
		await shot("23_cage_mark_day1"); return
	if scen == "a" and st == "house" and S.day == 4 and not forced.has("cage"):
		forced["cage"] = true
		S.pacts = S.pacts.filter(func(x): return x.a != "Mark" and x.b != "Mark")
		for p in G.alive():
			if not p.human: p.pieces = maxi(p.pieces, 5)
		G.me().pieces = 1
		S.hd.state = "done"
		G.changed.emit(); wait = 0.1; return
	if scen == "a" and st == "house" and S.day >= 5 and not G.me().out and not forced.has("boost%d" % S.day):
		# keep Mark near the top so this run reaches the final (presentation only; the logic test measures real odds)
		forced["boost%d" % S.day] = true
		var top := 0
		for p in G.alive():
			if not p.human: top = maxi(top, p.pieces)
		G.me().pieces = maxi(G.me().pieces, top + 1)
		G.changed.emit(); wait = 0.1; return
	# screenshots at the moments that show each system
	if st == "lobby" and S.day == 1:
		if not shots.has("03_living_room"):
			world.focus_w = 0.0
			world.player.global_position = Vector3(5.6, 0.05, 0.6)
			world.yaw = 1.45
			world.pitch = -0.12
			world.cam_pos = world.player.global_position + Vector3(0, 1.62, 0)
			await shot("03_living_room"); return
		if not shots.has("03b_living_room_wide"):
			world.roam = false
			world.rig(Vector3(4.6, 2.4, 5.2), Vector3(-3.6, 0.9, -2.2), true, 62.0)
			await shot("03b_living_room_wide")
			world.roam = true
			return
		ui.enter_match(); wait = 0.1; return
	if st == "house" and S.day == 1:
		if not shots.has("09_house_free_time"):
			world.player.global_position = Vector3(-1.0, 0.05, 3.2)
			world.yaw = 0.3
			world.pitch = -0.1
			world.cam_pos = world.player.global_position + Vector3(0, 1.62, 0)
			await shot("09_house_free_time"); return
		if not shots.has("10_leaderboard"):
			ui._show_lb()
			await shot("10_leaderboard")
			ui.close_ov()
			return
		if not shots.has("39_pause_menu"):
			ui.open_pause()
			await shot("39_pause_menu")
			ui.close_ov()
			return
	if st == "sundown" and S.day == (4 if scen == "a" else 2):
		var C: Dictionary = S.cg
		if C.b == "" and not shots.has("13_cage_pick"):
			await shot("13_cage_pick"); return
		if C.first != "" and not C.done and not shots.has("14_cage_duel"):
			await shot("14_cage_duel"); return
	if st == "house" and S.day == 3:
		if not world.vault_mode and S.vault == null and not forced.has("vault_in"):
			forced["vault_in"] = true
			world.enter_vault(true); ui.refresh(); wait = 0.1; return
		if world.vault_mode:
			if S.vault == null:
				world.vault_dials_show(G.vault_code())
				ui.refresh()
				await shot("15_vault_room")
				G.vault_try(G.vault_code()); wait = 0.1; return
			if S.vault.state == "open":
				G.vault_take(true); wait = 0.1; return
			world.enter_vault(false); ui.refresh(); wait = 0.1; return
		if not shots.has("16_settings_quality"):
			ui.open_settings()
			await shot("16_settings_quality")
			ui.close_ov()
			return
	if st == "choice" and G.by_name(S.ch.name).human:
		if S.ch.door == "" and not shots.has("18_choice_room"):
			await shot("18_choice_room"); return
	if st == "exile":
		if S.xg.hist.size() >= 2 and not shots.has("19_exile_code_break"):
			await shot("19_exile_code_break"); return
		if not S.xg.done and S.xg.hist.size() >= 2:
			G.exile_guess(S.xg.code); wait = 0.1; return
	if st == "ret" and not shots.has("20_return"):
		await shot("20_return"); return
	if st == "final" and S.cg != null:
		var C2: Dictionary = S.cg
		if C2.first != "" and not C2.done and C2.rounds >= 1 and not shots.has("21_final"):
			await shot("21_final"); return
	if st == "night" and S.day <= 2:
		if not shots.has("33_night"):
			if phase_t < 1.5: return
			await shot("33_night"); return
		if not shots.has("34_whisper") and shots.has("33_night"):
			ui.night_listen(); wait = 1.5
			await shot("34_whisper"); return
		if not shots.has("35_private") and S.nt.met == "" :
			var inv: String = S.nt.invite if S.nt.invite != "" else G.most_trusted(G.me())
			if inv != "":
				in_shot = true
				ui.open_chat(inv); wait = 1.0
				await get_tree().create_timer(1.2).timeout
				ui._chat_heard("tell me a secret")
				await get_tree().create_timer(1.0).timeout
				in_shot = false
				await shot("35_private")
				ui.close_ov(); return
		if not shots.has("36_confessional"):
			in_shot = true
			ui.open_confessional()
			await get_tree().create_timer(1.4).timeout
			in_shot = false
			await shot("36_confessional")
			ui._conf_say(G.CONF_MARK[0]); return
	if st == "ending":
		if not shots.has("22_ending"):
			await shot("22_ending"); return
		if not shots.has("37_conf_reel") and not G.S.get("conf", []).is_empty():
			in_shot = true
			ui.play_confessionals()
			await get_tree().create_timer(2.0).timeout
			in_shot = false
			await shot("37_conf_reel"); return
		_finish()
		return
	var r := G.auto_step()
	steps += 1
	wait = 0.02

var v_mark := ""
func _hooks_v(S: Dictionary, st: String) -> bool:
	if st == "ending" and not G.SPECT and G.spect_can():
		G.spect_start(); wait = 0.3; return true
	var cf = S.get("conf_now")
	if st == "house" and cf != null and int(cf.d) == S.day and not shots.has("60_confrontation") and phase_t > 0.3:
		in_shot = true
		RenderingServer.render_loop_enabled = true
		world.player.global_position = Vector3(0, 0.05, 2.2)
		world.yaw = 0.0; world.pitch = -0.05
		G.spoke.emit(cf.by, cf.line)
		await get_tree().create_timer(1.5).timeout
		in_shot = false
		await shot("60_confrontation"); return true
	if st == "house" and S.day == 2 and not shots.has("53_overhear_group"):
		in_shot = true
		RenderingServer.render_loop_enabled = true
		var w: String = world.listen_in()
		print("LISTEN ", w)
		await get_tree().create_timer(2.6).timeout
		in_shot = false
		await shot("53_overhear_group"); return true
	if st == "house" and S.day == 4 and not G.SPECT:
		G.eliminate(G.me(), "lost the cage", "Kang")
		S.end = {"kind": "out"}
		G.spect_start()
		wait = 0.3; return true
	if G.SPECT and st == "spect_house" and not shots.has("54_spectator_freecam"):
		in_shot = true
		RenderingServer.render_loop_enabled = true
		G.spect_cam("free"); world.set_freecam(true)
		world.listen_in()
		var fw := Vector3(-sin(world.yaw), 0, -cos(world.yaw))
		world.free_pos += -fw * 1.6 + Vector3(0, 0.7, 0)
		world.pitch = -0.36
		await get_tree().create_timer(2.4).timeout
		in_shot = false
		await shot("54_spectator_freecam")
		await shot("62_spectator_hidden_pieces")
		G.spect_cam("fp"); world.set_freecam(false)
		G.spect_speed(4)
		return true
	if G.SPECT and st == "final":
		if S.fin.phase == "vote" and not shots.has("55_jury_vote"):
			if phase_t > 1.5:
				await shot("55_jury_vote")
				shots.erase("61_jury_vote")
				await shot("61_jury_vote")
			return true
		if S.fin.phase == "vote" and shots.has("55_jury_vote"):
			G.spect_speed(1); _finish(); return true
		return false
	if G.SPECT and st != "final" and st != "ending":
		if G.busy(): G.skip_reveals()
		G.spect_skip()
		wait = 0.1; return true
	return false

func _sub() -> String:
	var S: Dictionary = G.S
	match S.stage:
		"lie": return S.m.st.phase
		"exchange": return "%s%d" % [S.m.st.phase, S.m.st.round]
		"gavel": return str(S.m.st.round)
		"inside": return "%s%d" % [S.m.st.phase, S.m.st.heist]
		"courier": return "%s%d" % [S.m.st.phase, S.m.st.round]
		"final" when S.cg == null: return str(S.fin.phase) if S.get("fin") != null else ""
		"sundown", "final": return "%s%s%d" % [S.cg.b, S.cg.first, S.cg.rounds]
		"exile": return str(S.xg.hist.size())
		"choice": return S.ch.name + S.ch.door
		"ledger": return str(S.m.st.log.size())
		"recall": return "%s%d" % [S.m.st.phase, S.m.st.round]
		"pairs": return "%s%d" % [S.m.st.phase, S.m.st.round]
	return ""

func _finish() -> void:
	var el: Array = []
	var hist: Variant = G.S.get("hist", {})
	for e in (hist.get("elim", []) if typeof(hist) == TYPE_DICTIONARY else []):
		el.append("d%d %s (%s)" % [e.d, e.name, e.why])
	print("DIRECTOR_DONE steps=", steps, " stage=", G.S.get("stage", "title"), " champ=", G.S.get("champ", ""), " end=", str(G.S.get("end", {})))
	print("ELIM ", "; ".join(el))
	print("SHOTS ", shots.keys())
	RenderingServer.render_loop_enabled = true
	G.quit_clean()
