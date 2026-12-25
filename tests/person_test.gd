extends Node3D
var ps: Array = []
var cam: Camera3D
var fr := 0
var mode := "stand"
func _ready() -> void:
	mode = "sit" if OS.get_cmdline_user_args().has("--sit") else "stand"
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.18, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.48, 0.45)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm
	add_child(fl)
	cam = Camera3D.new(); add_child(cam); cam.current = true
	for i in 8:
		var p := Person.new()
		add_child(p)
		p.build(i, Color.WHITE, i == 0)
		ps.append(p)
		if mode == "stand":
			p.position = Vector3(-3.5 + i * 1.0, 0, 0)
		else:
			var ang := PI / 2 + i * TAU / 8
			p.position = Vector3(cos(ang) * 1.8, 0, sin(ang) * 1.8)
			p.rotation.y = atan2(-p.position.x, -p.position.z)
			p.sitting = true
			p.hands_on_table = true
			p.look_target = Vector3(0, 1.0, 0)
	if OS.get_cmdline_user_args().has("--face"):
		mode = "face"
		var moods := ["", "smile", "angry", "surprise", "doubt", "frown", "smug", "worry"]
		for i in 8:
			ps[i].position = Vector3(-1.4 + (i % 4) * 0.4 + (0.0 if i < 4 else 2.0), 0, 0)
			ps[i].express(moods[i], 99)
			ps[i].look_target = Vector3(ps[i].position.x, 1.6, 3)
		cam.fov = 20
		cam.position = Vector3(-0.8, 1.62, 3.4)
		cam.look_at(Vector3(-0.8, 1.62, 0))
	elif mode == "stand":
		cam.position = Vector3(0, 1.5, 4.2)
		cam.look_at(Vector3(0, 1.0, 0))
		if OS.get_cmdline_user_args().has("--close"):
			cam.position = Vector3(-2.0, 1.45, 1.5)
			cam.look_at(Vector3(-2.0, 1.3, 0))
			mode = "close" 
		ps[1].gesture("point", 5); ps[2].say(5); ps[3].gesture("shock", 5); ps[5].moving = true
	else:
		var tb := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 1.4; cm.bottom_radius = 1.4; cm.height = 0.05; tb.mesh = cm
		tb.position = Vector3(0, 0.76, 0); add_child(tb)
		cam.fov = 72
		ps[0].set_first_person(true)
		ps[4].gesture("think", 5); ps[3].gesture("point", 5); ps[5].gesture("shrug", 5); ps[6].say(5)

func _process(delta: float) -> void:
	for p in ps: p.update(delta)
	if mode == "face":
		for i in ps.size(): ps[i].jaw = 0.0 if i % 2 == 0 else 0.8
		if fr == 59: cam.position.x = -0.8 if fr < 0 else cam.position.x
	fr += 1
	if mode == "sit" and fr > 3:
		cam.global_position = ps[0].eye_pos()
		cam.look_at(ps[0].eye_pos() + Vector3(0, -0.55, -1.0))
	if fr == 40 and mode == "sit":
		var sk2: Skeleton3D = ps[1].skel
		print("SIT pelvis ", sk2.get_bone_global_pose(sk2.find_bone("pelvis")).origin, " eye ", ps[0].eye_pos(), " hand ", ps[0].hand_r.global_position)
	if fr == 5:
		var sk: Skeleton3D = ps[1].skel
		print("pelvis ", sk.get_bone_global_pose(sk.find_bone("pelvis")).origin, " head ", sk.get_bone_global_pose(sk.find_bone("Head")).origin, " hs ", ps[2].hs)
	if fr == 60:
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/person_%s.png" % mode))
		print("SAVED")
		get_tree().quit()
