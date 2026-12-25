extends Node3D
## usage: godot ... res://tests/shoot_close.tscn -- --look=N --part=face|hip|feet|body [--cam_az=deg]
var p: Person
var cam: Camera3D
var fr := 0
var out := ""
func _ready() -> void:
	var a := {"look": "0", "part": "face", "az": "0"}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and s.contains("="):
			a[s.substr(2, s.find("=") - 2)] = s.substr(s.find("=") + 1)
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
	sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(20), 0)
	sun.light_energy = 1.3
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm
	add_child(fl)
	cam = Camera3D.new(); add_child(cam); cam.current = true
	p = Person.new()
	add_child(p)
	if a.has("dealer"):
		p.build(0, Color.WHITE, false, {"g": "m", "s": 0, "t": Color(1.0, 0.94, 0.88), "h": "P_sweep", "hc": Color("#15100e"), "b": false, "sh": Color("#f4f2ee"), "jk": Color("#141316"), "vest": true,
			"p": Color("#141316"), "sc": Color("#050404"), "ti": Color("#6a3aa8"), "ls": true, "v": false, "hgt": 1.0})
	else:
		p.build(int(a.look), Color.WHITE, false)
	p.look_target = Vector3(0, 1.65, 3)
	var tgt := Vector3(0, 1.66, 0); var dist := 0.9; var fov := 30.0
	match a.part:
		"hip": tgt = Vector3(0, 1.0, 0); dist = 1.6; fov = 35
		"feet": tgt = Vector3(0, 0.25, 0); dist = 1.4; fov = 35
		"body": tgt = Vector3(0, 1.0, 0); dist = 4.0; fov = 35
		"chest": tgt = Vector3(0, 1.3, 0); dist = 1.7; fov = 35
	if a.has("hide"):
		var cnt := [0]
		_walk(p, int(a.hide), cnt)
	var az := deg_to_rad(float(a.az))
	cam.fov = fov
	cam.position = tgt + Vector3(sin(az), 0.03, cos(az)) * dist
	cam.look_at(tgt)
	out = "res://shots_v9/close_%s%s_%s_%s.png" % ["d" if a.has("dealer") else "", a.look, a.part, a.az]
func _process(delta: float) -> void:
	p.update(delta)
	fr += 1
	if fr == 30:
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(out))
		print("SAVED ", out)
		get_tree().quit()

func _walk(n: Node, target: int, cnt: Array) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			print("HIDE ", cnt[0], " ", c.mesh, " ", c.position, " ", c.scale)
			if cnt[0] == target:
				print("HIDE ", c.get_path(), " ", c.mesh)
				c.visible = false
			cnt[0] += 1
		_walk(c, target, cnt)
