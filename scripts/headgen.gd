
extends RefCounted
## Procedural head, ears, nose, lips and hair for Person. Everything is authored in the base rig's male rest space
## (y up, face toward +z, head bone origin at y 1.5998); Person scales y by its own hs and parents it to the Head bone.
## The face shape comes from a per-person parameter set, so every contestant has their own skull, jaw, nose and mouth.

const Y := [1.575, 1.592, 1.608, 1.625, 1.645, 1.665, 1.685, 1.705, 1.725, 1.745, 1.765, 1.785, 1.800, 1.808]
const A := [0.030, 0.046, 0.058, 0.066, 0.070, 0.072, 0.074, 0.0755, 0.0755, 0.0745, 0.071, 0.063, 0.047, 0.025]
const ZF := [0.055, 0.086, 0.092, 0.089, 0.085, 0.083, 0.082, 0.084, 0.086, 0.083, 0.074, 0.056, 0.036, 0.010]
const ZB := [0.030, 0.062, 0.085, 0.095, 0.100, 0.103, 0.104, 0.104, 0.102, 0.098, 0.090, 0.075, 0.055, 0.030]
const NPHI := 72
const NY := 64
const EXP := 0.85

# face parameters, all 1.0 (or 0.0 for offsets) at the neutral head
static func params(idx: int, female: bool) -> Dictionary:
	var h := absi(hash([idx, 977]))
	var f := func(k: int, lo: float, hi: float) -> float: return lo + float((h >> (k * 3)) % 17) / 16.0 * (hi - lo)
	var p := {
		"sw": f.call(0, 0.95, 1.06), "jw": f.call(1, 0.86, 1.12), "ch": f.call(2, -0.004, 0.009),
		"nz": f.call(3, 0.8, 1.25), "nw": f.call(4, 0.85, 1.2), "nl": f.call(5, -0.004, 0.004),
		"br": f.call(6, 0.6, 1.3), "ck": f.call(7, 0.7, 1.4), "lp": f.call(8, 0.85, 1.25), "er": f.call(9, 0.85, 1.2),
		"ft": f.call(10, 0.97, 1.04)}
	if female:
		p.jw = p.jw * 0.9; p.nz = p.nz * 0.85; p.br = p.br * 0.55; p.lp = p.lp * 1.2; p.ch = p.ch - 0.002; p.er = p.er * 0.9
	return p

static func prof(arr: Array, y: float) -> float:
	return (prof0(arr, y - 0.009) + 2.0 * prof0(arr, y) + prof0(arr, y + 0.009)) * 0.25

static func prof0(arr: Array, y: float) -> float:
	if y <= Y[0]: return arr[0]
	for i in range(1, Y.size()):
		if y <= Y[i]:
			return lerpf(arr[i - 1], arr[i], (y - Y[i - 1]) / (Y[i] - Y[i - 1]))
	return arr[Y.size() - 1]

static func half_w(P: Dictionary, y: float) -> float:
	var jf := lerpf(P.jw, 1.0, smoothstep(1.575, 1.67, y))
	return prof(A, y) * P.sw * jf

static func g(x: float, xc: float, sx: float, y: float, yc: float, sy: float) -> float:
	return exp(-(pow((x - xc) / sx, 2.0) + pow((y - yc) / sy, 2.0)))

## Extra face depth at (x, y): nose, brows, cheeks, chin, minus the eye sockets
static func face_dz(P: Dictionary, x: float, y: float) -> float:
	var ax := absf(x)
	var d := 0.0
	d += 0.019 * P.nz * g(ax, 0.0, 0.0105 * P.nw, y, 1.660 + P.nl, 0.0092)
	d += 0.011 * P.nz * g(ax, 0.0, 0.0072, y, 1.686, 0.019)
	d += 0.008 * P.nz * g(ax, 0.0150 * P.nw, 0.0075, y, 1.656 + P.nl, 0.0068)
	d += 0.009 * P.br * g(ax, 0.031, 0.02, y, 1.722, 0.0075) + 0.004 * g(ax, 0.0, 0.012, y, 1.714, 0.008)
	d += 0.006 * P.ck * g(ax, 0.052, 0.016, y, 1.655, 0.015)
	d -= 0.004 * g(ax, 0.05, 0.014, y, 1.627, 0.012)
	d += (0.008 + P.ch) * g(ax, 0.0, 0.015, y, 1.597, 0.009)
	d -= 0.003 * g(ax, 0.0, 0.012, y, 1.612, 0.003)
	d -= 0.026 * g(ax, 0.034, 0.0155, y, 1.699, 0.0125)
	return d

static func skull(P: Dictionary, y: float, phi: float) -> Vector3:
	var a := half_w(P, y)
	var zf: float = prof(ZF, y) * P.ft + (P.ch * smoothstep(1.62, 1.585, y))
	var zb: float = prof(ZB, y)
	var c := cos(phi)
	var s := sin(phi)
	var cp := signf(c) * pow(absf(c), EXP)
	var sp := signf(s) * pow(absf(s), EXP)
	var z: float = zf * cp if c > 0.0 else zb * cp
	return Vector3(a * sp, y, z)

## z of the face surface at (x, y), including features (for placing lips, nostrils, glasses)
static func front_z(P: Dictionary, x: float, y: float) -> float:
	var a := half_w(P, y)
	var s := clampf(absf(x) / a, 0.0, 1.0)
	var c := sqrt(1.0 - pow(s, 1.0 / EXP) * pow(s, 1.0 / EXP))
	return prof(ZF, y) * P.ft * pow(c, EXP) + face_dz(P, x, y)

static func head_mesh(P: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var y0: float = Y[0]
	var y1: float = Y[Y.size() - 1]
	for j in NY + 1:
		var y := lerpf(y0, y1, float(j) / NY)
		for i in NPHI:
			var phi := TAU * float(i) / NPHI
			var v := skull(P, y, phi)
			var c := cos(phi)
			if c > 0.0:
				v.z += face_dz(P, v.x, y) * smoothstep(0.05, 0.45, c)
			verts.push_back(v)
	var pole := verts.size()
	verts.push_back(Vector3(0.0, y1 + 0.004, -0.004))
	for j in NY:
		for i in NPHI:
			var a := j * NPHI + i
			var b := j * NPHI + (i + 1) % NPHI
			var c2 := (j + 1) * NPHI + (i + 1) % NPHI
			var d := (j + 1) * NPHI + i
			idx.append_array([a, c2, b, a, d, c2])
	for i in NPHI:
		idx.append_array([NY * NPHI + i, pole, NY * NPHI + (i + 1) % NPHI])
	return _mesh(verts, idx, null)

## smooth normals from the indexed triangles; optional uvs
static func _mesh(verts: PackedVector3Array, idx: PackedInt32Array, uvs) -> ArrayMesh:
	var nor := PackedVector3Array()
	nor.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var n := -(verts[idx[t + 1]] - verts[idx[t]]).cross(verts[idx[t + 2]] - verts[idx[t]])
		for k in 3:
			nor[idx[t + k]] += n
	for i in nor.size():
		nor[i] = nor[i].normalized() if nor[i].length() > 0.0 else Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	if uvs != null:
		arr[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _ell(parent: Node3D, pos: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 16
	s.rings = 8
	mi.mesh = s
	mi.scale = sz
	mi.position = pos
	mi.rotation = rot
	mi.material_override = m
	parent.add_child(mi)
	return mi

## Builds the whole face under `root` (nominal coordinates). Returns the parts Person animates.
static func build_face(root: Node3D, P: Dictionary, skin: Color, lip: Color, female: bool, blush: float, stubble: bool, hair_col: Color, eye_col: Color = Color(0.32, 0.20, 0.10)) -> Dictionary:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/head_skin.gdshader")
	sm.set_shader_parameter("skin", skin)
	sm.set_shader_parameter("blush", blush)
	sm.set_shader_parameter("stubble", 1.0 if stubble else 0.0)
	sm.set_shader_parameter("stubble_col", hair_col.darkened(0.3))
	var head := MeshInstance3D.new()
	head.mesh = head_mesh(P)
	head.material_override = sm
	root.add_child(head)
	# neck stub that closes the gap between the jaw and the body neck
	var nk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.037
	cm.bottom_radius = 0.039
	cm.height = 0.05
	cm.radial_segments = 20
	nk.mesh = cm
	nk.position = Vector3(0, 1.562, -0.024)
	nk.scale = Vector3(1.0, 1.0, 1.08)
	nk.material_override = sm
	root.add_child(nk)
	# ears
	var dark := sm.duplicate() as ShaderMaterial
	dark.set_shader_parameter("skin", (skin * 0.9).lerp(Color(skin.get_luminance(), skin.get_luminance(), skin.get_luminance()) * 0.9, 0.2))
	var ey: float = 1.690
	for sx in [-1.0, 1.0]:
		var ex: float = half_w(P, ey) + 0.001
		var e := _ell(root, Vector3(sx * ex, ey, -0.004), Vector3(0.0085, 0.027 * P.er, 0.02 * P.er), sm, Vector3(0, sx * -0.28, 0))
		_ell(root, Vector3(sx * (ex + 0.0045), ey - 0.002, 0.0), Vector3(0.0035, 0.017 * P.er, 0.011 * P.er), dark, Vector3(0, sx * -0.28, 0))
		# nostrils and mouth corners shading
		var nxx: float = 0.0075 * P.nw
		var ny: float = 1.649 + P.nl
		_ell(root, Vector3(sx * nxx, ny, front_z(P, nxx, ny) - 0.003), Vector3(0.0038, 0.0022, 0.0035), dark)
	# nose tip and wings so the nose reads as a nose from the side
	var nty: float = 1.660 + P.nl
	_ell(root, Vector3(0, nty, front_z(P, 0.0, nty) - 0.002), Vector3(0.0068 * P.nw, 0.0062, 0.0052 * P.nz), sm)
	for sx2 in [-1.0, 1.0]:
		_ell(root, Vector3(sx2 * 0.0115 * P.nw, nty - 0.003, front_z(P, 0.0115 * P.nw, nty) - 0.004), Vector3(0.0045, 0.0042, 0.004), sm)
	# lips
	lip = skin.lerp(lip, 0.72)
	var lipm := ShaderMaterial.new()
	lipm.shader = load("res://shaders/lip.gdshader")
	var lipl := lipm.duplicate() as ShaderMaterial
	var lf: float = P.lp * (1.2 if female else 1.0)
	lipm.set_shader_parameter("col", lip)
	lipm.set_shader_parameter("sz", Vector3(0.0175, 0.0038 * lf, 0.0058))
	lipm.set_shader_parameter("up", 1.0)
	lipl.set_shader_parameter("col", lip.lightened(0.04))
	lipl.set_shader_parameter("sz", Vector3(0.0165, 0.0044 * lf, 0.0062))
	lipl.set_shader_parameter("up", 0.0)
	var my := 1.630
	var mz: float = front_z(P, 0.0, my) - 0.0018
	var cav := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.028, 1.0, 0.002)
	cav.mesh = bm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.1, 0.02, 0.025)
	cmat.roughness = 0.9
	cav.material_override = cmat
	cav.position = Vector3(0, my, mz)
	root.add_child(cav)
	var teeth := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.027, 0.0034, 0.002)
	teeth.mesh = tb
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.92, 0.9, 0.84)
	tmat.roughness = 0.4
	teeth.material_override = tmat
	teeth.position = Vector3(0, my + 0.002, mz + 0.0006)
	root.add_child(teeth)
	var lu := _ell(root, Vector3(0, my + 0.0030, mz + 0.0068), Vector3.ONE, lipm)
	var ll := _ell(root, Vector3(0, my - 0.0034, mz + 0.0058), Vector3.ONE, lipl)
	lu.scale = Vector3.ONE
	ll.scale = Vector3.ONE
	var eyes := build_eyes(root, P, sm, eye_col, hair_col, female)
	return {"eyes": eyes, "head": head, "lip_u": lu, "lip_l": ll, "lipm_u": lipm, "lipm_l": lipl, "cav": cav, "teeth": teeth, "my": my, "mz": mz, "skin": sm}

# ---------------------------------------------------------------- hair
const STYLES := {
	"sweep": {"hf": 1.770, "hs": 1.694, "hb": 1.636, "th": 0.0065, "vol": 0.017, "quiff": 0.014, "part": 0.032},
	"cap": {"hf": 1.742, "hs": 1.688, "hb": 1.632, "th": 0.004, "vol": 0.004},
	"slick": {"hf": 1.768, "hs": 1.690, "hb": 1.630, "th": 0.0045, "vol": 0.007, "quiff": 0.004},
	"curly": {"hf": 1.752, "hs": 1.690, "hb": 1.640, "th": 0.012, "vol": 0.016, "noise": 0.0075},
	"quiff": {"hf": 1.766, "hs": 1.690, "hb": 1.634, "th": 0.0055, "vol": 0.012, "quiff": 0.034},
	"bob": {"hf": 1.734, "hs": 1.696, "hb": 1.660, "th": 0.008, "vol": 0.011, "len": 1.607, "part": 0.014},
	"pony": {"hf": 1.774, "hs": 1.710, "hb": 1.665, "th": 0.005, "vol": 0.006, "tail": true},
	"afro": {"hf": 1.760, "hs": 1.705, "hb": 1.650, "th": 0.020, "vol": 0.026, "noise": 0.008},
	"wave": {"hf": 1.756, "hs": 1.686, "hb": 1.640, "th": 0.007, "vol": 0.012, "len": 1.585, "noise": 0.003},
}

static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

static func hair(style: String, P: Dictionary, col: Color, gloss: float = 0.4) -> Node3D:
	var S: Dictionary = STYLES[style]
	var root := Node3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hair_gen.gdshader")
	mat.set_shader_parameter("col", col)
	mat.set_shader_parameter("gloss", gloss)
	var nr := 10
	var nd: int = 6 if S.has("len") else 0
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var rows := nd + nr + 1
	var crown := 1.805
	for r in rows:
		for i in NPHI:
			var phi := TAU * float(i) / NPHI
			var c := cos(phi)
			var fr := maxf(c, 0.0)
			var bk := maxf(-c, 0.0)
			var hl: float = S.hs + (S.hf - S.hs) * pow(fr, 1.6) + (S.hb - S.hs) * pow(bk, 1.6) + S.get("part", 0.0) * sin(phi) * pow(fr, 1.2) + 0.022 * exp(-pow((absf(sin(phi)) - 0.72) / 0.22, 2.0)) * fr
			var v: Vector3
			var t := 0.0
			var th: float = S.th
			var u := 0.0
			if r >= nd:
				t = float(r - nd) / nr
				var y := lerpf(hl, crown, _ease(t))
				v = skull(P, y, phi)
				var out := Vector3(v.x, (v.y - 1.70) * 1.1, v.z).normalized()
				var bump: float = S.vol * (0.25 + 0.75 * sin(PI * 0.5 * minf(t * 1.1, 1.0)))
				bump += S.get("quiff", 0.0) * pow(fr, 2.0) * sin(PI * clampf(t, 0.0, 0.9)) * (1.0 if t > 0.2 else t * 5.0)
				bump += S.get("noise", 0.0) * (sin(phi * 9.0 + t * 11.0) * sin(phi * 5.0 - t * 7.0 + 1.0)) * smoothstep(0.1, 0.5, t)
				var tt: float = th * (0.4 + 0.6 * minf(t * 4.0, 1.0)) + bump
				v += out * tt
				u = t
			else:
				# hanging hair behind and beside the face (bob and wave): drops from the hairline, flaring a little
				var q := float(nd - r) / nd
				var w := 1.0 - smoothstep(0.25, 0.6, fr)
				var yy: float = lerpf(hl, S.len - 0.01 * bk, q) * w + hl * (1.0 - w)
				v = skull(P, maxf(yy, 1.69) if yy < 1.69 else yy, phi)
				if yy < 1.69:
					var s69 := skull(P, 1.69, phi)
					v = Vector3(s69.x * (1.0 + 0.04 * q), yy, s69.z * (1.0 + 0.03 * q))
				var out2 := Vector3(v.x, 0, v.z).normalized()
				v += out2 * (th + 0.012 * q * w + 0.003)
				u = -q * 0.3
			verts.push_back(v)
			uvs.push_back(Vector2(float(i) / NPHI, u))
	var pole := verts.size()
	verts.push_back(Vector3(0.0, 1.808 + float(S.th) + float(S.vol) * 0.7, -0.004))
	uvs.push_back(Vector2(0.5, 1.0))
	for r in rows - 1:
		for i in NPHI:
			var a := r * NPHI + i
			var b := r * NPHI + (i + 1) % NPHI
			var c2 := (r + 1) * NPHI + (i + 1) % NPHI
			var d := (r + 1) * NPHI + i
			idx.append_array([a, c2, b, a, d, c2])
	for i in NPHI:
		idx.append_array([(rows - 1) * NPHI + i, pole, (rows - 1) * NPHI + (i + 1) % NPHI])
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(verts, idx, uvs)
	mi.material_override = mat
	root.add_child(mi)
	if S.get("tail", false):
		# ponytail: a tie and three tapering locks swinging from the back of the crown
		var tie := _ell(root, Vector3(0, 1.752, -0.108), Vector3(0.012, 0.012, 0.012), mat)
		var seg := Node3D.new()
		seg.name = "tail"
		root.add_child(seg)
		for k in 3:
			var kk := float(k)
			_ell(seg, Vector3(0, 1.742 - kk * 0.030, -0.122 - kk * 0.014), Vector3(0.016 - kk * 0.003, 0.026, 0.014 - kk * 0.002), mat, Vector3(0.35, 0, 0))
		tie.visible = true
	return root

## Modelled beard that follows the generated jaw: a shell from the chin up the cheeks to the sideburns (full) or a chin patch
## (goatee), plus a moustache above the lip. Returns a Node3D to put under the head root.
static func beard(P: Dictionary, col: Color, style: String = "full") -> Node3D:
	var root := Node3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hair_gen.gdshader")
	mat.set_shader_parameter("col", col)
	mat.set_shader_parameter("gloss", 0.25)
	mat.set_shader_parameter("soft_top", 1.0)
	var full := style == "full"
	var span: float = deg_to_rad(112.0) if full else deg_to_rad(38.0)
	var nc := 28
	var nr := 7
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in nr + 1:
		var t := float(j) / nr
		for i in nc + 1:
			var u := float(i) / nc
			var phi := lerpf(-span, span, u)
			var s := absf(sin(phi))
			var ytop: float = lerpf(1.611, 1.69, smoothstep(0.4, 0.97, s)) if full else lerpf(1.608, 1.60, s / sin(span))
			var y := lerpf(1.573, ytop, t)
			var v := skull(P, y, phi)
			var c := cos(phi)
			if c > 0.0:
				v.z += face_dz(P, v.x, y) * smoothstep(0.05, 0.45, c)
			var out := Vector3(v.x, 0.0, v.z).normalized()
			# thick at the jaw, fading to nothing at the upper edge so it blends into the skin
			var th := 0.0075 * (1.0 - pow(t, 2.2)) + 0.0012
			v += out * th
			if j == 0:
				v.y -= 0.010 * c * c
			verts.push_back(v)
			uvs.push_back(Vector2(u * 0.5, t))
	for j in nr:
		for i in nc:
			var a := j * (nc + 1) + i
			var b := a + 1
			var d := a + nc + 1
			var e := d + 1
			idx.append_array([a, e, b, a, d, e])
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(verts, idx, uvs)
	mi.material_override = mat
	root.add_child(mi)
	var mz: float = front_z(P, 0.0, 1.634)
	for sx in [-1.0, 1.0]:
		_ell(root, Vector3(sx * 0.0105, 1.6345, mz + 0.0025), Vector3(0.0125, 0.0036, 0.0068), mat, Vector3(0, sx * 0.30, sx * -0.16))
	return root

# ---------------------------------------------------------------- eyes and brows
const LID_REST := 0.3      # upper lid tilt when open (radians, toward the front)
const LID_SHUT := 0.74      # upper lid tilt when closed

## spherical cap around +y, `ang` radians wide, radius r; explicit outward normals (draw it double sided)
static func _cap(r: float, ang: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	var segs := 20
	var rings := 8
	for j in rings + 1:
		var th := ang * float(j) / rings
		for i in segs:
			var ph := TAU * float(i) / segs
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			verts.push_back(n * r)
			nor.push_back(n)
	for j in rings:
		for i in segs:
			var a := j * segs + i
			var b := j * segs + (i + 1) % segs
			var c := (j + 1) * segs + (i + 1) % segs
			var d := (j + 1) * segs + i
			idx.append_array([a, b, c, a, c, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## one brow as a tapered, arched, half round ribbon laid on the brow ridge; pivot-relative, inner end toward the nose
static func _brow_mesh(P: Dictionary, sx: float, piv: Vector3, female: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	var n := 12
	var thick: float = (0.0050 if not female else 0.0032) * clampf(P.br, 0.7, 1.3)
	var arch := (0.0042 if female else 0.0024) * float(P.get("ba", 1.0))
	for i in n + 1:
		var u := float(i) / n
		var x: float = sx * lerpf(0.011, 0.058, u)
		var y: float = 1.7215 + arch * sin(PI * pow(u, 0.8)) - 0.0035 * u * u + (0.0012 if female else 0.0) * (1.0 - u)
		var w: float = thick * (1.0 - 0.62 * pow(u, 1.5)) * (0.75 + 0.25 * sin(PI * minf(u * 3.0, 1.0) * 0.5))
		var z := front_z(P, x, y) + 0.0012
		for k in 3:
			var o := (float(k) - 1.0) * w
			var lift := (1.0 - absf(float(k) - 1.0)) * w * 0.35
			verts.push_back(Vector3(x, y + o, z + lift) - piv)
			nor.push_back(Vector3(0, float(k) - 1.0, 1.0 + (1.0 - absf(float(k) - 1.0))).normalized())
	for i in n:
		for k in 2:
			var a := i * 3 + k
			if sx < 0.0:
				idx.append_array([a, a + 4, a + 1, a, a + 3, a + 4])
			else:
				idx.append_array([a, a + 1, a + 4, a, a + 4, a + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Modelled eyes (sclera, iris, pupil, glint, skin eyelid that closes) and arched brows. Replaces the stock eye and brow meshes.
static func build_eyes(root: Node3D, P: Dictionary, skin_m: ShaderMaterial, eye_col: Color, hair_col: Color, female: bool) -> Dictionary:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.80, 0.77, 0.73)
	white.roughness = 0.45
	var iris := StandardMaterial3D.new()
	iris.albedo_color = eye_col.lerp(Color(0.4, 0.4, 0.4), 0.3).darkened(0.3)
	iris.roughness = 0.15
	var pupil := StandardMaterial3D.new()
	pupil.albedo_color = Color(0.015, 0.012, 0.012)
	pupil.roughness = 0.1
	var glint := StandardMaterial3D.new()
	glint.albedo_color = Color.WHITE
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lidm := skin_m.duplicate() as ShaderMaterial
	var bm := StandardMaterial3D.new()
	bm.albedo_color = hair_col.lightened(0.04)
	bm.roughness = 0.85
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.05, 0.04, 0.04)
	var r := 0.0118
	var out := {"lids": [], "brows": [], "brow_rest": [], "eyes": []}
	var cap := _cap(r * 1.14, 1.22)
	var lash := _cap(r * 1.145, 1.22)
	for sx in [-1.0, 1.0]:
		var ex: float = 0.034 * sx
		var ey := 1.699
		var zs := front_z(P, ex, ey)
		var c := Vector3(ex, ey, zs + 0.0055)
		var ball := Node3D.new()
		ball.position = c
		root.add_child(ball)
		var sc := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = r
		sp.height = r * 2.0
		sp.radial_segments = 20
		sp.rings = 10
		sc.mesh = sp
		sc.material_override = white
		ball.add_child(sc)
		# iris and pupil are flat discs sitting on the front of the ball
		var ir := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r * 0.56
		cm.bottom_radius = r * 0.56
		cm.height = 0.0014
		cm.radial_segments = 20
		ir.mesh = cm
		ir.rotation = Vector3(PI * 0.5, 0, 0)
		ir.position = Vector3(0, 0, r * 0.93)
		ir.material_override = iris
		ball.add_child(ir)
		var pu := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = r * 0.27
		pm.bottom_radius = r * 0.27
		pm.height = 0.0016
		pm.radial_segments = 14
		pu.mesh = pm
		pu.rotation = Vector3(PI * 0.5, 0, 0)
		pu.position = Vector3(0, 0, r * 0.975)
		pu.material_override = pupil
		ball.add_child(pu)
		var gl := MeshInstance3D.new()
		var gs := SphereMesh.new()
		gs.radius = r * 0.07
		gs.height = r * 0.14
		gs.radial_segments = 8
		gs.rings = 4
		gl.mesh = gs
		gl.position = Vector3(-sx * r * 0.14, r * 0.2, r * 1.0)
		gl.material_override = glint
		ball.add_child(gl)
		# upper lid (skin) with a dark lash line, hinged at the eyeball centre
		var lid := Node3D.new()
		lid.position = c
		lid.rotation.x = LID_REST
		root.add_child(lid)
		var lm1 := MeshInstance3D.new()
		lm1.mesh = cap
		lm1.material_override = lidm
		lid.add_child(lm1)
		var lm2 := MeshInstance3D.new()
		lm2.mesh = lash
		lm2.scale = Vector3(1.0, 1.0, 1.0)
		lm2.material_override = lm
		lm2.visible = false
		lid.add_child(lm2)
		out.lids.append(lid)
		out.eyes.append(ball)
		# brow
		var piv := Vector3(sx * 0.031, 1.7215, front_z(P, sx * 0.031, 1.7215))
		var bp := Node3D.new()
		bp.position = piv
		root.add_child(bp)
		var bmi := MeshInstance3D.new()
		bmi.mesh = _brow_mesh(P, sx, piv, female)
		bmi.material_override = bm
		bp.add_child(bmi)
		out.brows.append(bp)
		out.brow_rest.append(piv)
	return out

## drives lids and brows each frame: blink 0..1, smile squint, and the brow pose from the expression
static func animate_eyes(eyes: Dictionary, smile: float, brow_up: float, brow_in: float, brow_tilt: float, blink: float) -> void:
	var lids: Array = eyes.lids
	var brows: Array = eyes.brows
	for i in lids.size():
		var sx := -1.0 if i == 0 else 1.0
		var open := LID_REST - clampf(brow_up, 0.0, 1.0) * 0.1 + clampf(smile, 0.0, 1.0) * 0.1 + clampf(brow_in, 0.0, 1.0) * 0.08
		(lids[i] as Node3D).rotation.x = lerpf(open, LID_SHUT, blink)
		var rest: Vector3 = eyes.brow_rest[i]
		var b: Node3D = brows[i]
		var lift := brow_up * 0.0055 + (brow_tilt * 0.006 if sx > 0.0 else -brow_tilt * 0.0015) - brow_in * 0.002
		b.position = rest + Vector3(0, lift, 0)
		b.rotation.z = sx * brow_in * 0.32

## Eyes follow a world point (null looks ahead with a slow personal drift). Yaw and pitch are limited like real eyes and eased.
static func gaze(eyes: Dictionary, head_root: Node3D, target, drift: float, delta: float) -> void:
	var balls: Array = eyes.eyes
	for b in balls:
		var ball: Node3D = b
		# small eye darts: a new rest offset every 1.5 to 3 s, eased by the lerp below
		var step := floorf(drift / 1.9)
		var hs := float(absi(hash([int(step), int(ball.get_instance_id() % 7)])) % 100) / 100.0
		var hs2 := float(absi(hash([int(step) + 91, 3])) % 100) / 100.0
		var yaw := (hs - 0.5) * 0.16
		var pit := (hs2 - 0.5) * 0.08
		if target != null:
			var d: Vector3 = head_root.to_local(target as Vector3) - ball.position
			if d.length() > 0.05 and d.z > -0.2 * d.length():
				d = d.normalized()
				yaw = clampf(atan2(d.x, maxf(d.z, 0.05)), -0.5, 0.5)
				pit = clampf(-asin(clampf(d.y, -1.0, 1.0)), -0.3, 0.3)
		var k := 1.0 - pow(0.0005, delta)
		ball.rotation = Vector3(lerpf(ball.rotation.x, pit, k), lerpf(ball.rotation.y, yaw, k), 0.0)
