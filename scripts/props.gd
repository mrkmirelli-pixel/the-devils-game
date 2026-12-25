class_name PH
extends RefCounted
## Poly Haven models (CC0) placed in the rooms. Models are real-world scale in metres.
static var cache := {}

static func scene(name: String) -> PackedScene:
	if not cache.has(name):
		var p := "res://assets/models/%s/%s.gltf" % [name, name]
		cache[name] = load(p) if ResourceLoader.exists(p) else null
	return cache[name]

static func add(parent: Node, name: String, pos: Vector3, rot_y: float = 0.0, sc: float = 1.0, shadows: bool = true) -> Node3D:
	var ps := scene(name)
	var n: Node3D
	if ps == null:
		n = Node3D.new()
	else:
		n = ps.instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * sc
	if not shadows:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## Scale a placed model so its height is h metres.
static func fit_h(n: Node3D, h: float) -> Node3D:
	var bb := aabb(n)
	if bb.size.y > 0.001:
		n.scale *= h / bb.size.y
	return n

static func aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b := m.mesh.get_aabb()
		var x := n.global_transform.affine_inverse() * m.global_transform
		b = x * b
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out

static func tint(n: Node3D, c: Color) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat is StandardMaterial3D:
				var d: StandardMaterial3D = mat.duplicate()
				d.albedo_color = c
				m.set_surface_override_material(s, d)
