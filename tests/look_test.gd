extends SceneTree
## builds all 8 looks plus the dealer look, drives jaw and first person; prints LOOK OK
func _init():
	for i in 8:
		var p := Person.new()
		root.add_child(p)
		p.build(i, Color.WHITE, false)
		p.jaw = 0.7
		p.set_viseme(Person.viseme_of("a")[0], Person.viseme_of("a")[1])
		p.update(0.1)
		p.update(0.1)
		assert(not p.face.is_empty() and p.mo > 0.1)
		assert(p.face.eyes.lids.size() == 2 and p.face.eyes.brows.size() == 2)
		assert(p.skel.get_child_count() > 10)
		var nb := 0
		for c in p.skel.get_children():
			if c is BoneAttachment3D and String(c.bone_name) in ["pelvis", "calf_l", "calf_r"]: nb += 1
		assert(nb >= 3)
		p.express("angry", 1.0)
		p.update(0.5)
		assert(absf(p.face.eyes.brows[0].rotation.z) > 0.01)
		p.set_first_person(true)
		assert(not p.head_ba.visible)
		p.set_first_person(false)
	for st in ["full", "goatee"]:
		var bd: Node3D = load("res://scripts/headgen.gd").beard(load("res://scripts/headgen.gd").params(3, false), Color("#3a2a1c"), st)
		var bm: ArrayMesh = (bd.get_child(0) as MeshInstance3D).mesh
		var bv: PackedVector3Array = bm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert(bv.size() > 100 and bd.get_child_count() == 3)
		for q in bv: assert(q.is_finite() and q.y > 1.55 and q.y < 1.71)
		bd.free()
	var d := Person.new()
	root.add_child(d)
	d.build(5, Color.WHITE, false, {"g":"f","s":1,"t":Color.WHITE,"h":"P_pony","hc":Color("#3a0f14"),"b":false,"sh":Color.WHITE,"jk":Color("#161214"),"p":Color.BLACK,"sc":Color.BLACK,"ti":null,"ls":true,"v":false,"bow":Color.RED,"ear":Color.GOLD})
	d.jaw = 0.8
	d.update(0.1)
	d.set_first_person(true)
	print("LOOK OK")
	quit()
