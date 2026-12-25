class_name AvatarRig
extends Node3D
## A smooth procedural humanoid: lathe-turned torso, limbs and head, hands with fingers, hair styles and clothes.
## Pivots for hips, knees, shoulders, elbows, wrists and neck drive the poses: idle breathing and sway, a walk cycle,
## a seated pose for the table, heads that turn toward whoever is speaking, a talking mouth and a few gestures.
## Every mesh is generated here. No outside models.

static var _mesh: Dictionary = {}

const SKIN := [0xe0b896, 0xc68e6a, 0x8d5a3e, 0xe8c4a2, 0xd2a07c, 0xb7825c, 0xf0d0b4, 0x9c6a48]
const HAIR := [0x1d1412, 0x2a1a10, 0x0b0909, 0x6a4a2a, 0x1a1214, 0x3a2414, 0xb08a54, 0x120c0c]
# per seat index: hair style, top style, build (shoulder scale), height scale
const LOOK := [
	["short", "suit", 1.0, 1.0],       # Mark
	["side", "suit", 1.0, 1.02],       # Theo
	["bob", "blazer", 0.9, 0.97],      # Priya
	["long", "turtle", 0.9, 0.98],     # Amara
	["buzz", "vest", 1.05, 1.01],      # Kang
	["swept", "turtle", 0.97, 0.99],   # Jun
	["bun", "blazer", 0.9, 0.96],      # Ines
	["short", "vest", 1.02, 1.03]]     # Callum

var body: Node3D
var hips: Node3D
var spine: Node3D
var chest: Node3D
var neck: Node3D
var head: Node3D
var jaw: Node3D
var mouth: MeshInstance3D
var legs: Array = []      # [{hip, knee, ankle}]
var arms: Array = []      # [{sh, el, wr}]
var lids: Array = []
var t := 0.0
var ph := 0.0
var moving := false
var sitting := false
var walk := 0.0
var look_target = null
var look_w := 0.0
var talk := 0.0
var gest := ""
var gest_t := 0.0
var gest_dur := 1.6
var blink_t := 2.0
var sit_w := 0.0
var cur_yaw := 0.0
var cur_pitch := 0.0
var hscale := 1.0

# ---------------------------------------------------------------- meshes
## Catmull-Rom subdivision of a lathe profile so curves stay smooth up close.
static func smooth_prof(prof: Array, sub: int = 3) -> Array:
	if prof.size() < 3:
		return prof
	var out: Array = []
	for i in range(prof.size() - 1):
		var p0: Vector2 = prof[maxi(0, i - 1)]
		var p1: Vector2 = prof[i]
		var p2: Vector2 = prof[i + 1]
		var p3: Vector2 = prof[mini(prof.size() - 1, i + 2)]
		for k in sub:
			var t := float(k) / sub
			var t2 := t * t
			var t3 := t2 * t
			var q := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			q.x = maxf(0.0, q.x)
			out.append(q)
	out.append(prof[prof.size() - 1])
	return out

static func lathe(key: String, prof_in: Array, segs: int = 18) -> ArrayMesh:
	if _mesh.has(key):
		return _mesh[key]
	var prof := smooth_prof(prof_in, 3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for p in prof:
		var ring: Array = []
		for s in segs + 1:
			var a := float(s) / segs * TAU
			ring.append(Vector3(sin(a) * p.x, p.y, cos(a) * p.x))
		rings.append(ring)
	for r in range(prof.size() - 1):
		for s in segs:
			var a: Vector3 = rings[r][s]
			var b: Vector3 = rings[r][s + 1]
			var c: Vector3 = rings[r + 1][s + 1]
			var d: Vector3 = rings[r + 1][s]
			var u0 := float(s) / segs
			var u1 := float(s + 1) / segs
			var v0 := float(r) / (prof.size() - 1)
			var v1 := float(r + 1) / (prof.size() - 1)
			for q in [[a, u0, v0], [c, u1, v1], [b, u1, v0], [a, u0, v0], [d, u0, v1], [c, u1, v1]]:
				st.set_uv(Vector2(q[1], q[2]))
				st.add_vertex(q[0])
	st.index()
	st.generate_normals()
	var m := st.commit()
	_mesh[key] = m
	return m

static func sphere_mesh(r: float, segs: int = 16) -> SphereMesh:
	var k := "sph%.3f_%d" % [r, segs]
	if _mesh.has(k): return _mesh[k]
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2; s.radial_segments = segs; s.rings = segs / 2
	_mesh[k] = s
	return s

static func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var k := "cap%.3f_%.3f" % [r, h]
	if _mesh.has(k): return _mesh[k]
	var c := CapsuleMesh.new()
	c.radius = r; c.height = h; c.radial_segments = 10; c.rings = 3
	_mesh[k] = c
	return c

func _mi(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _piv(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

static func cloth(c: Color, rough: float = 0.82, kind: String = "fabric") -> StandardMaterial3D:
	var k := "cl_%s_%s_%.2f" % [kind, c.to_html(), rough]
	if _mesh.has(k): return _mesh[k]
	var m := GX.pbr(kind, c, rough, 0.0, 1.0).duplicate()
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * (9.0 if kind == "fabric" else 5.0)
	m.normal_scale = 0.5
	_mesh[k] = m
	return m

static func skin_mat(c: Color) -> StandardMaterial3D:
	var k := "sk_" + c.to_html()
	if _mesh.has(k): return _mesh[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.8
	m.metallic_specular = 0.35
	if not GX.compat():
		m.subsurf_scatter_enabled = true
		m.subsurf_scatter_strength = 0.25
		m.subsurf_scatter_skin_mode = true
	_mesh[k] = m
	return m

static func plain(c, rough: float = 0.5, metal: float = 0.0) -> StandardMaterial3D:
	return B.mat(c, rough, metal)

# ---------------------------------------------------------------- build
func build(idx: int, accent: Color, human: bool, opts: Dictionary = {}) -> void:
	var L: Array = LOOK[idx % LOOK.size()]
	var hair_style: String = opts.get("hair", L[0])
	var top: String = opts.get("top", L[1])
	var shw: float = L[2]
	hscale = L[3]
	ph = idx * 1.37
	blink_t = 1.0 + idx * 0.4
	var skin := skin_mat(B.hexc(SKIN[idx % 8]))
	var hair_m := StandardMaterial3D.new()
	hair_m.albedo_color = B.hexc(HAIR[idx % 8])
	hair_m.roughness = 0.42
	hair_m.metallic_specular = 0.6
	hair_m.anisotropy_enabled = not GX.compat()
	hair_m.anisotropy = 0.6
	var jacket := cloth(opts.get("jacket", accent.darkened(0.55) if top != "turtle" else Color("#18141a")), 0.78, "fabric")
	var jacket2 := cloth(opts.get("lapel", accent.darkened(0.45)), 0.8 if not opts.has("lapel") else 0.35)
	var shirt := cloth(Color("#efe9e0") if top != "turtle" else accent.darkened(0.25), 0.85)
	var trousers := cloth(Color("#1b1719"), 0.8)
	var shoe := plain(0x0d0a0a, 0.28, 0.1)
	var tie := cloth(opts.get("tie", accent.darkened(0.1) if not human else Color("#c9a24a")), 0.4, "brushed" if human else "fabric")
	body = _piv(self, Vector3.ZERO)
	body.scale = Vector3.ONE * hscale
	# hips and legs
	hips = _piv(body, Vector3(0, 0.93, 0))
	_mi(hips, lathe("pelvis", [Vector2(0.0, -0.1), Vector2(0.11, -0.09), Vector2(0.155, -0.04), Vector2(0.16, 0.02), Vector2(0.145, 0.08), Vector2(0.0, 0.09)]), trousers, Vector3.ZERO, Vector3(1.0 * shw, 1.0, 0.72))
	for sx: float in [-1.0, 1.0]:
		var hp := _piv(hips, Vector3(0.088 * sx, -0.02, 0))
		_mi(hp, lathe("thigh", [Vector2(0.0, 0.02), Vector2(0.085, 0.0), Vector2(0.088, -0.12), Vector2(0.07, -0.33), Vector2(0.056, -0.44), Vector2(0.0, -0.46)]), trousers)
		var kn := _piv(hp, Vector3(0, -0.44, 0))
		_mi(kn, lathe("shin", [Vector2(0.0, 0.02), Vector2(0.055, 0.0), Vector2(0.06, -0.12), Vector2(0.045, -0.34), Vector2(0.04, -0.42), Vector2(0.0, -0.43)]), trousers)
		var an := _piv(kn, Vector3(0, -0.42, 0))
		_mi(an, sphere_mesh(0.06, 14), shoe, Vector3(0, -0.035, 0.05), Vector3(0.75, 0.55, 1.95))
		legs.append({"hip": hp, "knee": kn, "ankle": an})
	# torso
	spine = _piv(body, Vector3(0, 0.98, 0))
	chest = _piv(spine, Vector3.ZERO)
	var tprof := [Vector2(0.0, -0.02), Vector2(0.14, 0.0), Vector2(0.132, 0.1), Vector2(0.15, 0.24), Vector2(0.172, 0.34), Vector2(0.18, 0.42), Vector2(0.12, 0.49), Vector2(0.0, 0.52)]
	_mi(chest, lathe("torso", tprof, 28), jacket, Vector3.ZERO, Vector3(1.05 * shw, 1.0, 0.64))
	match top:
		"suit", "blazer":
			# shirt front in the V, lapels, a tie for suits, two buttons
			var v := _mi(chest, lathe("vfront", [Vector2(0.0, 0.18), Vector2(0.035, 0.26), Vector2(0.06, 0.38), Vector2(0.07, 0.46), Vector2(0.0, 0.47)], 10), shirt, Vector3(0, 0, 0.083), Vector3(1.0, 1.0, 0.25))
			v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for sx: float in [-1.0, 1.0]:
				var lp := _mi(chest, BoxMesh.new(), jacket2, Vector3(0.055 * sx, 0.36, 0.105), Vector3(0.045, 0.2, 0.012), Vector3(-0.15, 0, 0.42 * sx))
				lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if top == "suit":
				_mi(chest, lathe("tie", [Vector2(0.0, 0.0), Vector2(0.022, 0.03), Vector2(0.016, 0.2), Vector2(0.012, 0.24), Vector2(0.0, 0.25)], 6), tie, Vector3(0, 0.2, 0.108), Vector3(1.0, 1.0, 0.3))
			for by: float in [0.13, 0.21]:
				_mi(chest, sphere_mesh(0.009, 8), plain(0x111111, 0.3, 0.3), Vector3(0.0 if top == "suit" else 0.02, by, 0.093), Vector3.ONE, Vector3.ZERO, false)
		"vest":
			var v2 := _mi(chest, lathe("vfront", [Vector2(0.0, 0.18), Vector2(0.035, 0.26), Vector2(0.06, 0.38), Vector2(0.07, 0.46), Vector2(0.0, 0.47)], 10), shirt, Vector3(0, 0, 0.083), Vector3(1.0, 1.0, 0.25))
			v2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mi(chest, lathe("tie", [Vector2(0.0, 0.0), Vector2(0.022, 0.03), Vector2(0.016, 0.2), Vector2(0.012, 0.24), Vector2(0.0, 0.25)], 6), tie, Vector3(0, 0.2, 0.108), Vector3(1.0, 1.0, 0.3))
		"turtle":
			_mi(chest, lathe("collar", [Vector2(0.0, 0.46), Vector2(0.062, 0.47), Vector2(0.06, 0.57), Vector2(0.0, 0.575)], 14), jacket, Vector3.ZERO, Vector3(1.0, 1.0, 0.95))
	if top != "turtle":
		_mi(chest, lathe("shirtcollar", [Vector2(0.0, 0.455), Vector2(0.066, 0.46), Vector2(0.06, 0.535), Vector2(0.054, 0.54), Vector2(0.0, 0.5)], 16), shirt, Vector3(0, 0, 0.004), Vector3(1.0, 1.0, 0.95))
	# arms
	var sleeve := jacket if top != "vest" else shirt
	for sx: float in [-1.0, 1.0]:
		var sh := _piv(chest, Vector3(0.185 * sx * shw, 0.42, 0))
		_mi(sh, sphere_mesh(0.056, 14), sleeve, Vector3(-0.012 * sx, -0.012, 0), Vector3(1.05, 0.85, 0.85))
		_mi(sh, lathe("uarm", [Vector2(0.0, 0.01), Vector2(0.054, 0.0), Vector2(0.05, -0.12), Vector2(0.043, -0.28), Vector2(0.0, -0.3)], 12), sleeve)
		var el := _piv(sh, Vector3(0, -0.29, 0))
		_mi(el, lathe("farm", [Vector2(0.0, 0.01), Vector2(0.043, 0.0), Vector2(0.04, -0.1), Vector2(0.032, -0.24), Vector2(0.0, -0.25)], 12), sleeve)
		_mi(el, lathe("cuff", [Vector2(0.0, -0.215), Vector2(0.034, -0.22), Vector2(0.034, -0.245), Vector2(0.0, -0.25)], 10), shirt, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, false)
		var wr := _piv(el, Vector3(0, -0.25, 0))
		_mi(wr, sphere_mesh(0.03, 10), skin, Vector3(0, -0.045, 0.004), Vector3(1.25, 1.55, 0.6))
		for f in 4:
			var fx := (-0.018 + f * 0.012) * sx
			_mi(wr, capsule_mesh(0.0075, 0.06 - absf(f - 1.5) * 0.006), skin, Vector3(fx, -0.1, 0.008), Vector3.ONE, Vector3(-0.25, 0, 0), false)
		_mi(wr, capsule_mesh(0.009, 0.05), skin, Vector3(0.028 * -sx, -0.06, 0.018), Vector3.ONE, Vector3(-0.3, 0, 0.6 * sx), false)
		arms.append({"sh": sh, "el": el, "wr": wr})
	# neck and head
	neck = _piv(chest, Vector3(0, 0.5, 0))
	_mi(neck, lathe("neck", [Vector2(0.0, -0.02), Vector2(0.05, -0.01), Vector2(0.046, 0.08), Vector2(0.0, 0.09)], 12), skin)
	head = _piv(neck, Vector3(0, 0.08, 0.005))
	var hprof := [Vector2(0.0, 0.0), Vector2(0.035, 0.008), Vector2(0.066, 0.035), Vector2(0.083, 0.075), Vector2(0.09, 0.12), Vector2(0.09, 0.16), Vector2(0.078, 0.205), Vector2(0.045, 0.238), Vector2(0.0, 0.248)]
	_mi(head, lathe("head", hprof, 28), skin, Vector3.ZERO, Vector3(0.94, 1.0, 1.08))
	# face: nose, eyes with lids, brows, ears, mouth on a small jaw pivot
	_mi(head, lathe("nose", [Vector2(0.0, 0.0), Vector2(0.016, 0.01), Vector2(0.012, 0.045), Vector2(0.0, 0.05)], 8), skin, Vector3(0, 0.085, 0.088), Vector3(1.0, 1.0, 0.9), Vector3(0.35, 0, 0), false)
	var white := plain(0xf2eee8, 0.25)
	var iris := plain(0x2a1a12 if idx % 3 else 0x3a4a5a, 0.15)
	for sx: float in [-1.0, 1.0]:
		_mi(head, sphere_mesh(0.014, 10), white, Vector3(0.031 * sx, 0.128, 0.079), Vector3(1.15, 0.85, 0.7), Vector3.ZERO, false)
		_mi(head, sphere_mesh(0.0075, 8), iris, Vector3(0.031 * sx, 0.128, 0.0885), Vector3(1, 1, 0.5), Vector3.ZERO, false)
		var lid := _mi(head, sphere_mesh(0.0155, 10), skin, Vector3(0.031 * sx, 0.137, 0.078), Vector3(1.15, 0.0, 0.75), Vector3.ZERO, false)
		lids.append(lid)
		var brow := _mi(head, BoxMesh.new(), hair_m, Vector3(0.033 * sx, 0.152, 0.083), Vector3(0.03, 0.005, 0.008), Vector3(0, 0, -0.12 * sx), false)
		brow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mi(head, sphere_mesh(0.02, 8), skin, Vector3(0.088 * sx, 0.115, -0.005), Vector3(0.45, 1.0, 0.75), Vector3.ZERO, false)
	jaw = _piv(head, Vector3(0, 0.06, 0.07))
	mouth = _mi(jaw, sphere_mesh(0.016, 10), plain(0x5a1c1e, 0.5), Vector3(0, 0, 0.012), Vector3(1.3, 0.22, 0.4), Vector3.ZERO, false)
	_hair(hair_style, hair_m)

func _hair(style: String, m: Material) -> void:
	var cap := [Vector2(0.094, 0.115), Vector2(0.099, 0.15), Vector2(0.092, 0.2), Vector2(0.06, 0.24), Vector2(0.0, 0.256)]
	match style:
		"buzz":
			_mi(head, lathe("hair_buzz", [Vector2(0.092, 0.13), Vector2(0.094, 0.16), Vector2(0.083, 0.205), Vector2(0.048, 0.24), Vector2(0.0, 0.25)]), m, Vector3(0, 0, -0.004), Vector3(0.95, 1.0, 1.1))
		"short", "side", "swept":
			_mi(head, lathe("hair_cap", cap), m, Vector3(0, 0, -0.008), Vector3(0.96, 1.0, 1.12))
			_mi(head, sphere_mesh(0.085, 14), m, Vector3(0, 0.13, -0.035), Vector3(1.05, 1.0, 0.9))
			if style == "side":
				_mi(head, sphere_mesh(0.05, 12), m, Vector3(-0.04, 0.215, 0.05), Vector3(1.4, 0.45, 1.0), Vector3(0, 0, 0.2))
			if style == "swept":
				_mi(head, sphere_mesh(0.06, 12), m, Vector3(0.0, 0.225, 0.045), Vector3(1.35, 0.5, 1.1), Vector3(-0.3, 0, 0))
		"bob", "long", "bun":
			_mi(head, lathe("hair_cap", cap), m, Vector3(0, 0, -0.008), Vector3(0.98, 1.0, 1.14))
			_mi(head, sphere_mesh(0.09, 14), m, Vector3(0, 0.12, -0.035), Vector3(1.08, 1.05, 0.95))
			if style == "bob":
				for sx: float in [-1.0, 1.0]:
					_mi(head, capsule_mesh(0.035, 0.16), m, Vector3(0.075 * sx, 0.1, -0.01), Vector3(0.8, 1.0, 1.4))
				_mi(head, capsule_mesh(0.06, 0.15), m, Vector3(0, 0.09, -0.06), Vector3(1.4, 1.0, 0.8))
			elif style == "long":
				for sx: float in [-1.0, 1.0]:
					_mi(head, capsule_mesh(0.032, 0.26), m, Vector3(0.078 * sx, 0.04, -0.015), Vector3(0.8, 1.0, 1.3))
				_mi(head, capsule_mesh(0.07, 0.34), m, Vector3(0, 0.0, -0.065), Vector3(1.3, 1.0, 0.6))
			else:
				_mi(head, sphere_mesh(0.048, 12), m, Vector3(0, 0.2, -0.085))

# ---------------------------------------------------------------- control
func head_top() -> Vector3:
	return head.global_position + Vector3(0, 0.3 * hscale, 0)

func say(sec: float) -> void:
	talk = maxf(talk, sec)

func gesture(kind: String, dur: float = 1.6) -> void:
	gest = kind
	gest_t = 0.0
	gest_dur = dur

func _ang(n: Node3D, x: float, z: float, k: float) -> void:
	n.rotation.x = lerp_angle(n.rotation.x, x, k)
	n.rotation.z = lerp_angle(n.rotation.z, z, k)

func update(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	var k := 1.0 - pow(0.0005, delta)
	sit_w = move_toward(sit_w, 1.0 if sitting else 0.0, delta * 3.0)
	var br := sin(t * 1.65 + ph)
	chest.scale = Vector3(1.0 + 0.006 * br, 1.0 + 0.01 * br, 1.0 + 0.014 * br)
	# body height: seated lowers the pelvis to the chair
	body.position.y = lerpf(0.0, -0.4 * hscale, sit_w)
	body.position.z = lerpf(0.0, -0.05, sit_w)
	var hipx := [0.0, 0.0]
	var knee := [0.0, 0.0]
	var shx := [0.12, 0.12]
	var shz := [-0.08, 0.08]
	var elx := [-0.18, -0.18]
	var bob := 0.0
	if sitting:
		hipx = [-1.5, -1.5]
		knee = [1.42, 1.42]
		shx = [-0.62, -0.62]
		shz = [-0.1, 0.1]
		elx = [-0.88, -0.88]
		spine.rotation.x = lerp_angle(spine.rotation.x, 0.06, k)
	elif moving:
		walk += delta * 8.5
		var s := sin(walk)
		hipx = [s * 0.48, -s * 0.48]
		knee = [maxf(0.0, sin(walk + 1.2)) * 0.75 + 0.05, maxf(0.0, sin(walk + 1.2 + PI)) * 0.75 + 0.05]
		shx = [-s * 0.38, s * 0.38]
		elx = [-0.35 - maxf(0.0, -s) * 0.25, -0.35 - maxf(0.0, s) * 0.25]
		bob = absf(cos(walk)) * 0.025
		spine.rotation.x = lerp_angle(spine.rotation.x, 0.05, k)
	else:
		var sw := sin(t * 0.55 + ph)
		hips.rotation.z = lerp_angle(hips.rotation.z, sw * 0.03, k)
		knee = [0.04 + maxf(0.0, sw) * 0.08, 0.04 + maxf(0.0, -sw) * 0.08]
		hipx = [-knee[0] * 0.5, -knee[1] * 0.5]
		spine.rotation.x = lerp_angle(spine.rotation.x, 0.0, k)
		spine.rotation.z = lerp_angle(spine.rotation.z, -sw * 0.025, k)
	if sitting or moving:
		hips.rotation.z = lerp_angle(hips.rotation.z, 0.0, k)
		spine.rotation.z = lerp_angle(spine.rotation.z, 0.0, k)
	hips.position.y = 0.93 + bob
	spine.position.y = 0.98 + bob
	# gestures override the arms for a moment
	var gw := 0.0
	if gest != "":
		gest_t += delta
		var u := gest_t / gest_dur
		if u >= 1.0:
			gest = ""
		else:
			gw = sin(PI * clampf(u, 0.0, 1.0))
			gw = minf(1.0, gw * 1.6)
			match gest:
				"point":
					shx[1] = lerpf(shx[1], -1.35, gw); elx[1] = lerpf(elx[1], -0.12, gw); shz[1] = lerpf(shz[1], 0.1, gw)
				"open":
					for i in 2:
						shx[i] = lerpf(shx[i], -0.55, gw); elx[i] = lerpf(elx[i], -1.1, gw); shz[i] = lerpf(shz[i], 0.35 * (1 if i == 0 else -1) * -1.0, gw)
				"shrug":
					for i in 2:
						shx[i] = lerpf(shx[i], -0.2, gw); elx[i] = lerpf(elx[i], -1.5, gw); shz[i] = lerpf(shz[i], (-0.5 if i == 0 else 0.5), gw)
				"steeple":
					for i in 2:
						shx[i] = lerpf(shx[i], -0.42, gw); elx[i] = lerpf(elx[i], -1.75, gw); shz[i] = lerpf(shz[i], (0.3 if i == 0 else -0.3), gw)
				"palm":
					shx[1] = lerpf(shx[1], -0.35, gw); elx[1] = lerpf(elx[1], -1.45, gw); shz[1] = lerpf(shz[1], 0.25, gw)
				"fold":
					for i in 2:
						shx[i] = lerpf(shx[i], -0.55, gw); elx[i] = lerpf(elx[i], -1.95, gw); shz[i] = lerpf(shz[i], (0.42 if i == 0 else -0.42), gw)
				"wave":
					shx[1] = lerpf(shx[1], -0.4, gw); shz[1] = lerpf(shz[1], 2.3, gw); elx[1] = lerpf(elx[1], -0.6 + sin(gest_t * 12.0) * 0.35, gw)
	for i in 2:
		_ang(legs[i].hip, hipx[i], 0.0, k)
		_ang(legs[i].knee, knee[i], 0.0, k)
		legs[i].ankle.rotation.x = lerp_angle(legs[i].ankle.rotation.x, -(hipx[i] + knee[i]) * (0.0 if sitting else 0.6) + (0.08 if sitting else 0.0), k)
		_ang(arms[i].sh, shx[i], shz[i], k)
		_ang(arms[i].el, elx[i], 0.0, k)
		arms[i].sh.position.y = 0.42 + (0.03 * gw if gest == "shrug" else 0.0)
	# head turns toward the target (the speaker), with a little of the twist taken by the chest
	var yaw := 0.0
	var pitch := 0.0
	if look_target != null:
		var lp: Vector3 = global_transform.affine_inverse() * (look_target as Vector3)
		var hp: Vector3 = global_transform.affine_inverse() * head.global_position
		var d := lp - hp
		yaw = clampf(atan2(d.x, d.z), -1.15, 1.15)
		pitch = clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.45, 0.5)
	else:
		yaw = sin(t * 0.31 + ph) * 0.12
		pitch = 0.03 + sin(t * 0.47 + ph) * 0.03
	if gest == "nod":
		pitch += sin(gest_t * 9.0) * 0.12 * gw
	var hk := 1.0 - pow(0.02, delta)
	cur_yaw = lerp_angle(cur_yaw, yaw, hk)
	cur_pitch = lerp_angle(cur_pitch, pitch, hk)
	head.rotation = Vector3(cur_pitch * 0.75, cur_yaw * 0.7, 0)
	neck.rotation = Vector3(cur_pitch * 0.25, cur_yaw * 0.1, 0)
	chest.rotation.y = cur_yaw * 0.2
	# blinking and the mouth while talking
	blink_t -= delta
	var bl := 0.0
	if blink_t < 0.0:
		bl = 1.0
		if blink_t < -0.12:
			blink_t = 2.5 + fmod(ph * 7.3 + t, 2.5)
	for l in lids:
		l.scale.y = lerpf(0.0, 0.9, bl)
	if talk > 0.0:
		talk -= delta
		var o := absf(sin(t * 13.0 + ph)) * 0.6 + absf(sin(t * 7.1 + 0.5)) * 0.4
		mouth.scale = Vector3(1.3 - o * 0.25, 0.22 + o * 0.75, 0.4)
		jaw.rotation.x = o * 0.08
	else:
		mouth.scale = mouth.scale.lerp(Vector3(1.3, 0.22, 0.4), 0.3)
		jaw.rotation.x = lerpf(jaw.rotation.x, 0.0, 0.3)
