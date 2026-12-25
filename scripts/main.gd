extends Node3D
## Boot: builds the world, the overlay and the sound, then shows the title. Optional test flags after "--":
##   --logic-test     headless season runs with invariant checks
##   --director       plays a whole season on its own and saves screenshots to shots/
var world
var ui
var sfx

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		G.quit_clean()

func _ready() -> void:
	get_tree().auto_accept_quit = false
	var args := OS.get_cmdline_user_args()
	if args.has("--tally-test"):
		add_child(load("res://tests/tally_test.gd").new())
		return
	if args.has("--asr-test"):
		add_child(load("res://tests/asr_test.gd").new())
		return
	if args.has("--logic-test"):
		var t = load("res://tests/logic_test.gd").new()
		add_child(t)
		return
	world = load("res://scripts/world.gd").new()
	add_child(world)
	ui = load("res://scripts/ui.gd").new()
	ui.world = world
	add_child(ui)
	sfx = load("res://scripts/sfx.gd").new()
	add_child(sfx)
	var voice = load("res://scripts/voice.gd").new()
	voice.world = world
	add_child(voice)
	world.voice = voice
	ui.voice = voice
	voice.subtitle.connect(ui.show_sub)
	var asr = load("res://scripts/asr.gd").new()
	add_child(asr)
	ui.asr = asr
	asr.state.connect(ui._on_asr_state)
	asr.heard.connect(ui._chat_heard)
	world.interact.connect(_on_interact)
	world.prompt.connect(ui.show_prompt)
	world.room_changed.connect(ui.show_banner)
	world.overheard.connect(ui.on_overheard)
	world.room_changed.connect(sfx.set_room)
	# a calm loading card while every room is drawn once; then it fades into the title
	if DisplayServer.get_name() != "headless" and not args.has("--director") and not args.has("--shoot-games") and not args.has("--shoot-seats"):
		var cl := CanvasLayer.new()
		cl.layer = 95
		add_child(cl)
		var cr := ColorRect.new()
		cr.color = Color(0.02, 0.015, 0.018)
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		cl.add_child(cr)
		var lb := Label.new()
		lb.text = "Setting the table"
		lb.set_anchors_preset(Control.PRESET_CENTER)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.grow_horizontal = Control.GROW_DIRECTION_BOTH
		lb.add_theme_color_override("font_color", Color("#cbbfa9"))
		lb.add_theme_font_size_override("font_size", 15)
		cr.add_child(lb)
		var bar := ColorRect.new()
		bar.color = Color("#d6b25e")
		bar.anchor_left = 0.5; bar.anchor_right = 0.5; bar.anchor_top = 0.5; bar.anchor_bottom = 0.5
		bar.offset_left = -90; bar.offset_right = -90; bar.offset_top = 22; bar.offset_bottom = 24
		cr.add_child(bar)
		var lt := create_tween().set_loops()
		lt.tween_property(lb, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE)
		lt.tween_property(lb, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
		create_tween().tween_property(bar, "offset_right", 90.0, 4.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await world.warmup()
		lt.kill()
		ui.show_title()
		var tw := create_tween()
		tw.tween_property(cr, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(cl.queue_free)
	else:
		ui.show_title()
	if args.has("--shoot-games"):
		var sg = load("res://tests/shoot_games.gd").new()
		sg.world = world
		sg.ui = ui
		add_child(sg)
	if args.has("--shoot-seats"):
		var ss = load("res://tests/shoot_seats.gd").new()
		ss.world = world
		ss.ui = ui
		add_child(ss)
	if args.has("--director"):
		var d = load("res://tests/director.gd").new()
		d.world = world
		d.ui = ui
		add_child(d)

func _on_interact(kind: String, data: String) -> void:
	var st: String = G.S.get("stage", "")
	match kind:
		"bot":
			ui.open_chat(data)
		"bot_priv":
			ui.open_chat(data, true)
		"door":
			if st == "lobby":
				G.host("The door opens when the host calls the match.")
			elif st == "house":
				G.sundown_start()
		"vault":
			world.enter_vault(true)
			ui.refresh()
		"bar":
			G.host(["Something is scratched under the bar."] + Array(G.VAULT_RIDDLE))
		"tv":
			if st == "lobby":
				G.host(["The host will call the main match soon.", "The door at the top of the stairs leads to the game room."])
			else:
				G.host(["Sundown comes when you are ready.", "A pact can shield you from the cage. Choose your friends with care."])
		"bed":
			if st == "night": G.night_sleep()
			else: ui.open_notes()
		"wall":
			ui.night_listen()
		"booth":
			ui.open_confessional()
