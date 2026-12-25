extends Node
## Seat shots: godot ... -- --shoot-seats [--games=kind] ; side view of seats 0 to 3 and a table overview
const Lang := preload("res://scripts/lang.gd")
var world
var ui
var _solo := true
var room := ""
func _ready() -> void:
	var kind := "bigsmall"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="): kind = a.substr(8)
		if a.begins_with("--room="): room = a.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots_v9/seats/"))
	await get_tree().create_timer(1.0).timeout
	Lang.set_lang("en")
	ui.close_ov()
	G.new_game(7)
	G.v8_start(kind)
	if ui.get("title_layer") != null: ui.title_layer.visible = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4500 and not G.intro_on:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	G.intro_end()
	G.prep_end()
	await _wait(3500)
	if room != "":
		await _room_shots()
		return
	var n: int = G.MPL().size()
	var T: Vector3 = world.T
	for i in [0, 1, 2, 3, 5]:
		if i >= n: continue
		var sp: Vector3 = world.seat_pos(i, n)
		var P: Array = G.MPL()
		for nm in world.AV.keys():
			world.AV[nm].root.visible = (nm == str(P[i].name))
			world.AV[nm].rig.set_first_person(false)
		world.AV[str(P[i].name)].lb.visible = false
		if i == 0:
			var r0 = world.AV[str(P[i].name)].rig
			for m in r0.find_children("*", "MeshInstance3D", true, false):
				var ab0: AABB = m.global_transform * m.get_aabb()
				print("PM ", m.name, " ", m.visible, " ", ab0.position - sp, " ", ab0.size)
		if i == 1:
			var r = world.AV[str(P[i].name)].rig
			for b in ["pelvis","spine_03","thigh_l","calf_l","foot_l","Head","hand_l","upperarm_l"]:
				var bi: int = r.skel.find_bone(b)
				print("BONE ", b, " ", r.skel.global_transform * r.skel.get_bone_global_pose(bi).origin - sp)
			var ch: Node3D = world.chairs[i]
			var mi: Array = ch.find_children("*", "MeshInstance3D", true, false)
			for m in mi:
				var ab: AABB = m.global_transform * m.get_aabb()
				print("CHAIRMESH ", m.name, " ", ab.position - sp, " ", ab.size)
		var inward := (T - sp); inward.y = 0; inward = inward.normalized()
		var side := inward.cross(Vector3.UP)
		world.rig(sp + side * 2.2 + Vector3(0, 1.0, 0), sp + Vector3(0, 0.85, 0) + inward * 0.2, true, 38.0)
		await _wait(800)
		_save("side_%d" % i)
		world.rig(sp - inward * 1.6 + Vector3(0, 1.5, 0), sp + inward * 0.4 + Vector3(0, 0.9, 0), true, 50.0)
		await _wait(800)
		_save("back_%d" % i)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hide="):
			for nm in world.AV.keys():
				for m in world.AV[nm].rig.find_children("*", "MeshInstance3D", true, false):
					if a.substr(7).split(",").has(m.name): m.visible = false
	world.rig(T + Vector3(0, 4.2, 4.5), T + Vector3(0, 0.8, 0), true, 55.0)
	await _wait(800)
	_save("over")
	print("SHOOT_DONE")
	get_tree().quit()
func _wait(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await get_tree().process_frame
	for i in 4: await RenderingServer.frame_post_draw
func _save(nm: String) -> void:
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots_v9/seats/%s.png" % nm))
	print("SAVED ", nm)

func _room_shots() -> void:
	var P: Array = G.MPL()
	var nm := str(P[1].name)
	if room == "study":
		world.study_who = nm
	else:
		world.conf_mode = true
		world.conf_who = nm
	world.sync()
	await _wait(1500)
	var base: Vector3 = world.QRM if room == "study" else world.CNF
	for k in world.AV.keys():
		if k != nm and k != str(G.me().name):
			world.AV[k].root.visible = false
	if room == "study":
		world.rig(base + Vector3(0.95, 1.1, 2.6), base + Vector3(0.95, 0.8, 0), true, 40.0)
		await _wait(800)
		_save("room_study_side")
		world.rig(base + Vector3(2.0, 1.0, 0.3), base + Vector3(0.95, 0.75, 0), true, 40.0)
		await _wait(800)
		_save("room_study_back")
	else:
		world.rig(base + Vector3(1.8, 1.1, -1.1), base + Vector3(0, 0.8, -1.1), true, 40.0)
		await _wait(800)
		_save("room_booth_side")
		world.rig(base + Vector3(0, 1.5, 1.0), base + Vector3(0, 0.8, -1.1), true, 40.0)
		await _wait(800)
		_save("room_booth_front")
	print("SHOOT_DONE")
	get_tree().quit()
