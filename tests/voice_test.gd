extends SceneTree
# two-process voice relay: client sends 1 s of a tone, host must receive it as frames from seat 1 (run via voice_test.sh)
func _initialize() -> void:
	var host: bool = "--role=host" in OS.get_cmdline_user_args()
	var n = load("res://scripts/net.gd").new()
	root.add_child(n)
	await process_frame
	var got := [0]
	n.voice_in.connect(func(seat, fr): got[0] += fr)
	if host: n.host_room("Hosty")
	else: n.join_room("127.0.0.1", "Guesty")
	var t := 0.0
	while t < 14.0:
		await create_timer(0.1).timeout
		t += 0.1
		if n.roster.size() == 2 and not host and t > 3.0 and t < 6.0:
			var pcm := PackedFloat32Array(); pcm.resize(1600)
			for k in 1600: pcm[k] = sin(k * 0.2) * 0.5
			n.send_voice(load("res://scripts/asr.gd").pcm_bytes(pcm))
		if n.roster.size() == 2 and host and t > 3.0 and t < 6.0:
			var pcm2 := PackedFloat32Array(); pcm2.resize(1600)
			n.send_voice(load("res://scripts/asr.gd").pcm_bytes(pcm2))
	print("VOICE ", "host" if host else "client", " frames=", got[0])
	quit()
