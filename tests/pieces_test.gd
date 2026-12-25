extends SceneTree
func _norm_ok(m: ArrayMesh) -> int:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bad := 0
	for i in v.size():
		var out := Vector3(v[i].x, 0, v[i].z)
		if nn[i].y < -0.01: bad += 1
		elif absf(nn[i].y) < 0.3 and out.length() > 0.01 and nn[i].dot(out.normalized()) < 0.0: bad += 1
	return bad
func _init():
	var PX = load("res://scripts/pieces.gd")
	var s: ArrayMesh = PX.slab(0.1, 0.14, 0.01, 0.01, 0.003)
	var bad := _norm_ok(s)
	var l: ArrayMesh = PX.lattice(0.08, 0.12, 0.02, 0.002)
	var lbad := 0
	var la := l.surface_get_arrays(0)
	for n in (la[Mesh.ARRAY_NORMAL] as PackedVector3Array): if n.y < 0: lbad += 1
	var body := StandardMaterial3D.new()
	var parts: Array = PX.card(0.1, 0.14, 0.01, body, Color.WHITE, Color.GOLD, "7", false, 1.0)
	parts += PX.card(0.1, 0.14, 0.01, body, Color.WHITE, Color.GOLD, "", true, 1.0)
	parts += PX.tile(0.12, 0.12, 0.02, body, "A", 1.0)
	parts += PX.chip(0.05, 0.02, Color.RED, Color("#202020"), "10")
	var g = PX.glyph("12", 0.03, 0.002, Color.BLACK)
	root.add_child(g)
	var box: AABB = g.get_aabb()
	print("PIECES slab_bad=", bad, " lat_bad=", lbad, " parts=", parts.size(), " glyph_aabb=", box.size, " tris=", s.get_faces().size() / 3)
	for p in parts: p.free()
	quit()
