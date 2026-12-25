extends SceneTree
const HG := preload("res://scripts/headgen.gd")
func _init():
	var out := {}
	for k in [0, 2, 3, 7]:
		var P: Dictionary = HG.params(k, k == 2 or k == 7)
		var m: ArrayMesh = HG.head_mesh(P)
		var a := m.surface_get_arrays(0)
		var d := {"v": [], "i": Array(a[Mesh.ARRAY_INDEX]), "P": P}
		for v in a[Mesh.ARRAY_VERTEX]: d.v.append([v.x, v.y, v.z])
		var hs := {}
		for st in ["sweep", "slick", "curly", "quiff", "bob", "pony", "afro", "wave"]:
			var h: Node3D = HG.hair(st, P, Color.WHITE)
			var ha := (h.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)
			var hv := []
			for v in ha[Mesh.ARRAY_VERTEX]: hv.append([v.x, v.y, v.z])
			hs[st] = {"v": hv, "i": Array(ha[Mesh.ARRAY_INDEX])}
		d["hair"] = hs
		out[str(k)] = d
	var f := FileAccess.open("/tmp/head.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	quit()
