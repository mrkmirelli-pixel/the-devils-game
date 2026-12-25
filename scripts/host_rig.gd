extends Node3D
## The host lives only on screens: a man in a black suit with a gold half mask over the top of his face, filmed in a
## small studio far below the house. A SubViewport camera films him with a shallow depth of field; its texture is
## shown on every TV and big screen. His jaw and lips follow the words he is saying (vowels open, m, b and p close,
## o and u round), and his hands move with the sentence.

const LAYER := 2
const MASK_POS := Vector3(0, -0.035, 0.012)
const MASK_SC := Vector3(1.0, 1.0, 1.0)
var vp: SubViewport
var cam: Camera3D
var rig: Person
var shot := 0
var shot_t := 0.0
const SHOTS := [
	[Vector3(0.1, 1.68, 1.25), Vector3(0, 1.6, 0), 24.0],
	[Vector3(-0.55, 1.62, 0.95), Vector3(0, 1.62, 0), 18.0],
	[Vector3(0.35, 1.25, 2.6), Vector3(0, 1.35, 0), 30.0],
	[Vector3(0.0, 1.05, 1.1), Vector3(0, 1.62, 0), 30.0],
	[Vector3(0.6, 1.75, 1.6), Vector3(0, 1.55, 0), 22.0],
]
var cp := Vector3.ZERO
var cl := Vector3.ZERO
var cv := Vector3.ZERO
var lv := Vector3.ZERO
var fov_w := 24.0
var cam_init := false
var mask: MeshInstance3D
var speaking := false
var t := 0.0
var _idle_frames := 0
var line := ""
var line_t := 0.0
var open_v := 0.0
var wide_v := 0.5
var seg := -1
var upper_lip: MeshInstance3D
var lower_lip: MeshInstance3D
var teeth: MeshInstance3D

func _ready() -> void:
	position = Vector3(0, -80, 0)
	# studio: a curved crimson velvet backdrop, a gold ring behind his head
	var vel := GX.pbr("fabric", 0x3a0a10, 0.9, 0.0, 1.0)
	for k in 9:
		var a := (k - 4) * 0.22
		var panel := B.box(self, Vector3(0.8, 4.5, 0.05), Vector3(sin(a) * 3.2, 1.6, -1.5 - (1.0 - cos(a)) * 3.2 + 0.0), vel)
		panel.rotation.y = -a
	for k in 14:
		var c := B.cyl(self, 0.06, 0.06, 4.5, Vector3(-2.6 + k * 0.4, 1.6, -1.42 + absf(k - 6.5) * 0.02), vel, 10)
		c.scale = Vector3(1, 1, 0.5)
	rig = Person.new()
	add_child(rig)
	rig.build(0, Color("#d6b25e"), false, {"g": "m", "s": 0, "t": Color(1.0, 0.93, 0.86), "h": "Hair_SimpleParted", "hc": Color("#0a0a12"), "lip": Color("#5a2a28"), "bl": 0.1, "eye": Color("#4a5a6a"),
		"b": false, "sh": Color("#14161c"), "jk": Color("#0b0d12"), "p": Color("#0d0b0c"), "sc": Color("#050404"), "ti": null, "ls": true, "v": false, "hgt": 1.02})
	rig.rotation.y = 0.0
	_face()
	# lights only for the studio layer
	var key := B.spot(self, Vector3(-1.0, 2.5, 1.7), Vector3(0, 1.7, 0), Color(1.0, 0.92, 0.82), 9.0, 7.0, 32.0)
	key.light_cull_mask = 1 << (LAYER - 1)
	key.shadow_enabled = false
	var rim := B.omni(self, Vector3(0.7, 2.1, -0.7), Color(0.95, 0.35, 0.35), 1.4, 3.0)
	rim.light_cull_mask = 1 << (LAYER - 1)
	var rim2 := B.omni(self, Vector3(-0.8, 2.0, -0.6), Color(1.0, 0.82, 0.6), 0.9, 2.6)
	rim2.light_cull_mask = 1 << (LAYER - 1)
	var fill := B.omni(self, Vector3(0.9, 1.6, 1.5), Color(0.95, 0.93, 0.9), 2.2, 4.5)
	fill.light_cull_mask = 1 << (LAYER - 1)
	var back := B.omni(self, Vector3(0, 1.4, -1.0), Color(0.7, 0.15, 0.2), 0.7, 3.0)
	back.light_cull_mask = 1 << (LAYER - 1)
	_layer(self)
	vp = SubViewport.new()
	vp.size = Vector2i(800, 450)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)
	cam = Camera3D.new()
	cam.fov = 27
	cam.cull_mask = 1 << (LAYER - 1)
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = false
	ca.dof_blur_far_distance = 1.9
	ca.dof_blur_far_transition = 1.0
	ca.dof_blur_amount = 0.06
	cam.attributes = ca
	vp.add_child(cam)
	cam.global_position = global_position + Vector3(0.1, 1.72, 1.3)
	cam.look_at(global_position + Vector3(0, 1.62, 0))
	_cut()

## The half mask: a sculpted gold shell over brow, eyes, cheekbones and nose bridge, with eye holes. Generated here.
func _mask_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hprof := [Vector2(0.0, 0.0), Vector2(0.035, 0.008), Vector2(0.066, 0.035), Vector2(0.083, 0.075), Vector2(0.09, 0.12), Vector2(0.09, 0.16), Vector2(0.078, 0.205), Vector2(0.045, 0.238), Vector2(0.0, 0.248)]
	var rad := func(y: float) -> float:
		for i in range(hprof.size() - 1):
			var a: Vector2 = hprof[i]
			var b: Vector2 = hprof[i + 1]
			if y >= a.y and y <= b.y:
				return lerpf(a.x, b.x, (y - a.y) / maxf(0.0001, b.y - a.y))
		return 0.0
	var NT := 132
	var NY := 64
	var th0 := -1.95
	var th1 := 1.95
	var pts: Array = []
	var keep: Array = []
	for j in NY + 1:
		var row: Array = []
		var krow: Array = []
		for i in NT + 1:
			var th := lerpf(th0, th1, float(i) / NT)
			# lower edge dips at the nose and rises at the sides; upper edge peaks in the middle of the forehead
			var ylo := 0.088 + absf(th) * 0.012 + (0.0 if absf(th) > 0.25 else -0.012 * (1.0 - absf(th) / 0.25))
			var yhi := 0.178 + 0.018 * exp(-pow(th / 0.35, 2)) - absf(th) * 0.012
			var y := lerpf(ylo, yhi, float(j) / NY)
			var r: float = rad.call(y) + 0.006
			# nose bridge, brow ridge and cheekbones push out of the shell
			r += 0.024 * exp(-pow(th / 0.11, 2)) * clampf((0.15 - y) / 0.06, 0.0, 1.0)
			r += 0.006 * exp(-pow((y - 0.152) / 0.012, 2)) * (1.0 - exp(-pow(th / 0.1, 2)) * 0.5)
			r += 0.005 * exp(-pow((absf(th) - 0.7) / 0.25, 2)) * exp(-pow((y - 0.105) / 0.02, 2))
			var p := Vector3(sin(th) * r * 0.94, y, cos(th) * r * 1.08)
			row.append(p)
			var eye := false
			for sx in [-1.0, 1.0]:
				var ec := Vector2(0.37 * sx, 0.128)
				var dd := Vector2((th - ec.x) / 0.16, (y - ec.y) / 0.018)
				if dd.length() < 1.0: eye = true
			krow.append(not eye)
		pts.append(row)
		keep.append(krow)
	for j in NY:
		for i in NT:
			if not (keep[j][i] and keep[j][i + 1] and keep[j + 1][i] and keep[j + 1][i + 1]):
				continue
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i + 1]
			var d: Vector3 = pts[j + 1][i]
			for q in [a, b, c, a, c, d]:
				st.set_uv(Vector2(float(i) / NT, float(j) / NY))
				st.add_vertex(q)
	st.index()
	st.generate_normals()
	return st.commit()

func _face() -> void:
	var gold := GX.pbr("brushed", 0xd8b25a, 0.24, 1.0, 1.0).duplicate()
	gold.uv1_world_triplanar = false
	gold.uv1_scale = Vector3(4, 60, 60)
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold.emission_enabled = true
	gold.emission = Color("#5a3a10")
	gold.emission_energy_multiplier = 0.25
	# Season 3 host: black hood over the whole head with a glowing white grin and slanted eyes (s3_host_devil_mask_red.jpg)
	var hood := StandardMaterial3D.new()
	hood.albedo_color = Color("#0a0a12")
	hood.roughness = 0.9
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color.WHITE
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled = true
	glow.emission = Color(0.9, 0.95, 1.0)
	glow.emission_energy_multiplier = 2.5
	mask = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 40
	sm.rings = 24
	mask.mesh = sm
	mask.material_override = hood
	mask.scale = Vector3(0.108, 0.158, 0.13)
	mask.position = Vector3(0, 1.695, -0.014)
	rig.head_root.add_child(mask)
	var grin := Node3D.new()
	grin.position = Vector3(0, 1.636, 0.0)
	rig.head_root.add_child(grin)
	var n := 23
	for k in n:
		var u := (float(k) / (n - 1)) * 2.0 - 1.0
		var th := u * 0.95
		var seg := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.011, 0.004 if k % 2 == 0 else 0.018, 0.003)
		seg.mesh = bx
		seg.material_override = glow
		seg.position = Vector3(sin(th) * 0.108, -0.01 + (1.0 - cos(th)) * 0.035 - (0.006 if k % 2 == 1 else 0.0), cos(th) * 0.112 - 0.012 + 0.002)
		seg.rotation.y = th
		grin.add_child(seg)
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.05, 0.026, 0.003)
		eye.mesh = pm
		eye.material_override = glow
		eye.position = Vector3(sx * 0.04, 1.69, 0.105)
		eye.rotation = Vector3(0, sx * 0.35, PI + sx * 0.45)
		rig.head_root.add_child(eye)

func set_quality(lvl: int) -> void:
	if vp == null: return
	vp.size = Vector2i(960, 540) if lvl >= 2 else Vector2i(800, 450)
	vp.msaa_3d = Viewport.MSAA_4X if lvl >= 2 else (Viewport.MSAA_2X if lvl == 1 else Viewport.MSAA_DISABLED)

func _layer(n: Node) -> void:
	for c in n.get_children():
		if c is VisualInstance3D:
			c.layers = 1 << (LAYER - 1)
		_layer(c)

func texture() -> ViewportTexture:
	return vp.get_texture()

## Mouth shape for one character of the line: [open, wide].
func _viseme(ch: String) -> Array:
	match ch:
		"a": return [1.0, 0.65]
		"e": return [0.55, 1.0]
		"i", "y": return [0.4, 1.0]
		"o": return [0.8, 0.1]
		"u", "w": return [0.45, 0.0]
		"m", "b", "p": return [0.0, 0.5]
		"f", "v": return [0.15, 0.7]
		" ", ",", "-": return [0.08, 0.5]
		".", "?", ":": return [0.0, 0.5]
	return [0.3, 0.55]

func _process(delta: float) -> void:
	t += delta
	var cur: String = G.host_cur
	speaking = cur != ""
	if cur != line:
		line = cur
		line_t = 0.0
		seg = -1
	if speaking:
		line_t += delta
		_idle_frames = 0
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var dur := maxf(0.6, line.length() * 0.045)
		var idx := int(line_t / dur * line.length())
		var tgt: Array = [0.0, 0.5]
		if idx < line.length():
			tgt = _viseme(line[idx].to_lower())
		var shape: Array = tgt.duplicate()
		rig.jaw = 0.7
		# with a recorded voice, the jaw follows the actual loudness of the audio; the text only shapes the lips
		var V = G.get_meta("voice") if G.has_meta("voice") else null
		if V != null and V.host_cur != null:
			var lv: float = V.level("host")
			var pos: float = V.p2.get_playback_position() / maxf(0.1, float(V.host_cur.dur))
			idx = int(pos * line.length())
			tgt = _viseme(line[clampi(idx, 0, line.length() - 1)].to_lower()) if idx < line.length() else [0.0, 0.5]
			shape = tgt.duplicate()
			rig.jaw = clampf(lv * 1.15, 0.0, 1.0)
			tgt[0] = clampf(lv * 1.15, 0.0, 1.0) * (0.35 if tgt[0] < 0.05 else 1.0)
		var k := 1.0 - pow(0.0001, delta)
		open_v = lerpf(open_v, tgt[0], k)
		wide_v = lerpf(wide_v, tgt[1], k)
		rig.set_viseme(shape[0], shape[1], 0.2)
		# a gesture for each part of the sentence, chosen from the words themselves
		var s2 := idx / 70
		if s2 != seg and idx < line.length():
			seg = s2
			var g: String = ["open", "nod", "think", "open"][(line.length() + s2 * 7 + line.unicode_at(0)) % 4]
			rig.gesture(g, 2.2)
		rig.look_target = cam.global_position
	else:
		open_v = lerpf(open_v, 0.0, 0.25)
		wide_v = lerpf(wide_v, 0.5, 0.25)
		rig.jaw = 0.0
		rig.look_target = cam.global_position
		_idle_frames += 1
		# idle: refresh slowly to save power
		if _idle_frames % 20 == 0:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		elif _idle_frames > 2:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rig.update(delta)
	if speaking:
		rig.say(0.3)
	# the camera glides between a close-up, a profile, a wide, a low angle and a high three-quarter: a slow,
	# continuous dolly with eased starts and stops instead of hard cuts
	shot_t += delta
	if speaking and shot_t > 5.5:
		shot_t = 0.0
		shot = (shot + 1 + (line.length() % 2)) % SHOTS.size()
		_cut()
	var sh: Array = SHOTS[shot]
	var want_p: Vector3 = global_position + (sh[0] as Vector3) + Vector3(sin(t * 0.23) * 0.015, 0, 0)
	var want_l: Vector3 = global_position + (sh[1] as Vector3)
	if not cam_init:
		cam_init = true
		cp = want_p
		cl = want_l
	var r1 := _sd(cp, want_p, cv, 1.4, delta)
	cp = r1[0]; cv = r1[1]
	var r2 := _sd(cl, want_l, lv, 1.1, delta)
	cl = r2[0]; lv = r2[1]
	cam.global_position = cp
	cam.look_at(cl)
	cam.fov = lerpf(cam.fov, fov_w, 1.0 - pow(0.25, delta))

func _sd(cur: Vector3, tgt: Vector3, vel: Vector3, st: float, dt: float) -> Array:
	var om := 2.0 / st
	var x := om * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var ch := cur - tgt
	var tmp := (vel + ch * om) * dt
	return [tgt + (ch + tmp) * e, (vel - tmp * om) * e]

func _cut() -> void:
	var sh: Array = SHOTS[shot]
	fov_w = sh[2]
	var ca := cam.attributes as CameraAttributesPractical
	if ca:
		ca.dof_blur_far_distance = (sh[0] as Vector3).distance_to(sh[1]) + 0.9
