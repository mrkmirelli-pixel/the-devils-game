extends SceneTree
func _init():
	for g in ["m","f"]:
		var b: Node = load(Person.BODY[g]).instantiate()
		root.add_child(b)
		var sk: Skeleton3D = b.find_child("Skeleton3D", true, false)
		var hi := sk.find_bone("Head")
		print(g, " head rest ", sk.get_bone_global_rest(hi), " neck ", sk.get_bone_global_rest(sk.find_bone("neck_01")).origin)
		for c in sk.get_children():
			if c is MeshInstance3D:
				var a := (c as MeshInstance3D).get_aabb()
				print(g, " ", c.name, " aabb ", a.position, a.size, " tf ", c.transform.origin)
				if String(c.name).to_lower().begins_with("superhero"):
					var arr = c.mesh.surface_get_arrays(0)
					var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var B: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
					var per := B.size()/V.size()
					var sknn: Skin = c.skin
					var hb := -1
					for i in sknn.get_bind_count():
						var nm := String(sknn.get_bind_name(i))
						if nm == "": nm = sk.get_bone_name(sknn.get_bind_bone(i))
						if nm == "Head": hb = i
					var mn := Vector3(9,9,9); var mx := Vector3(-9,-9,-9); var n := 0
					for v in V.size():
						var w := 0.0
						for j in per:
							if B[v*per+j]==hb: w += W[v*per+j]
						if w > 0.5:
							n += 1; mn = mn.min(V[v]); mx = mx.max(V[v])
					var sl := {}
					for v in V.size():
						var w2 := 0.0
						for j in per:
							if B[v*per+j]==hb: w2 += W[v*per+j]
						if w2 > 0.5:
							var k := int(round(V[v].y*50.0))
							var e: Vector4 = sl.get(k, Vector4(9,-9,9,-9))
							sl[k] = Vector4(minf(e.x,V[v].z), maxf(e.y,V[v].z), minf(e.z,V[v].x), maxf(e.w,V[v].x))
					var ks := sl.keys(); ks.sort()
					for k in ks: print(g, " y ", k/50.0, " zmin/zmax ", snappedf(sl[k].x,0.001), " ", snappedf(sl[k].y,0.001), " xmin/xmax ", snappedf(sl[k].z,0.001), " ", snappedf(sl[k].w,0.001))
					print(g, " headverts ", n, " of ", V.size(), " min ", mn, " max ", mx, " per ", per, " hb ", hb)
		b.queue_free()
	quit()
