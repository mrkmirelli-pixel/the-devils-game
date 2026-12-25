class_name Person
extends Node3D
## A rigged, animated person built from the Quaternius base bodies (CC0) with the Universal Animation Library (CC0).
## Clothes are painted onto the body in a shader from bone-weight masks, so each contestant gets their own outfit.
## Body language: PoseFX (lean, shrug, head look, nods), two-bone IK arms that rest on the table and reach for things.
## Same control surface as the old AvatarRig: build(), sitting, moving, look_target, say(), gesture(), update(), head_top().

const HeadGen := preload("res://scripts/headgen.gd")
const BODY := {"m": "res://assets/chars/Superhero_Male_FullBody.gltf", "f": "res://assets/chars/Superhero_Female_FullBody.gltf"}
const SKIN_TEX := {"m": ["res://assets/chars/T_Superhero_Male_Light.png", "res://assets/chars/T_Superhero_Male_Dark.png"],
	"f": ["res://assets/chars/T_Superhero_Female_Light.png", "res://assets/chars/T_Superhero_Female_Dark_BaseColor.png"]}
const STOCK_TO_GEN := {"Hair_Buzzed": "cap", "Hair_Buns": "pony", "Hair_Long": "wave", "Hair_BuzzedFemale": "cap", "Hair_Beard": "cap"}
const HAIR_DIR := "res://assets/hair/"
const UAL := "res://assets/anim/UAL1_Standard.glb"
const LOOPS := ["Idle", "Idle_Talking", "Sitting_Idle", "Sitting_Talking", "Walk", "Walk_Formal", "Jog_Fwd", "Sprint", "Crouch_Idle", "Dance", "Driving", "Spell_Simple_Idle", "Idle_Torch", "Crouch_Fwd", "Push", "Swim_Idle", "Pistol_Idle"]
## g gender, s skin texture (0 light 1 dark), t tint, h hair, hc hair colour, b beard,
## sh shirt, jk jacket colour (null: no jacket), p trousers, sc shoes, ti tie colour (null: none), ls long sleeves, v v-neck
const LOOKS := [
	{"g": "m", "s": 0, "t": Color(1.0, 0.95, 0.9), "h": "P_sweep", "hc": Color("#4a3020"), "b": false, "sh": Color("#e8e4dc"), "jk": Color("#1b2233"), "p": Color("#20232b"), "sc": Color("#15100c"), "ti": null, "ls": true, "v": false, "eye": Color("#6b8fb0")},
	{"g": "m", "s": 0, "t": Color(1.0, 0.93, 0.86), "h": "Hair_Buzzed", "hc": Color("#2a1c14"), "b": true, "sh": Color("#d9dde4"), "jk": Color("#3b3f46"), "p": Color("#2b2d31"), "sc": Color("#1a1310"), "ti": Color("#273a5c"), "ls": true, "v": false, "gl": "round"},
	{"g": "f", "s": 1, "t": Color(1.0, 0.97, 0.95), "h": "Hair_Buns", "hc": Color("#1b120e"), "b": false, "sh": Color("#9c2733"), "jk": null, "p": Color("#1d1a1f"), "sc": Color("#0e0b0b"), "ti": null, "ls": false, "v": true, "ear": Color("#d6b25e"), "neck": Color("#d6b25e")},
	{"g": "m", "s": 0, "t": Color(0.98, 0.88, 0.76), "h": "P_slick", "hc": Color("#0d0b0b"), "b": false, "sh": Color("#1a1a1d"), "jk": Color("#5a1f24"), "p": Color("#141416"), "sc": Color("#0a0808"), "ti": null, "ls": true, "v": false},
	{"g": "f", "s": 0, "t": Color(1.0, 0.94, 0.9), "h": "Hair_Long", "hc": Color("#6b4a2c"), "b": false, "sh": Color("#e9e2d2"), "jk": Color("#2f4a3c"), "p": Color("#2a2622"), "sc": Color("#2a1a12"), "ti": null, "ls": true, "v": false, "gl": "round", "ear": Color("#c9ccd2"), "neck": Color("#c9ccd2")},
	{"g": "m", "s": 0, "t": Color(0.97, 0.86, 0.72), "h": "P_curly", "hc": Color("#121010"), "b": false, "sh": Color("#d6a23a"), "jk": null, "p": Color("#2c3340"), "sc": Color("#e8e4dc"), "ti": null, "ls": false, "v": false},
	{"g": "m", "s": 0, "t": Color(1.0, 0.92, 0.85), "h": "P_quiff", "hc": Color("#8a5a32"), "b": true, "sh": Color("#f0ece4"), "jk": Color("#463626"), "p": Color("#3a3128"), "sc": Color("#2a1a10"), "ti": Color("#7a2a22"), "ls": true, "v": false, "gl": "square"},
	{"g": "f", "s": 1, "t": Color(1.0, 0.9, 0.82), "h": "P_bob", "hc": Color("#140e0c"), "b": false, "sh": Color("#2c3e66"), "jk": null, "p": Color("#1c1d22"), "sc": Color("#111111"), "ti": null, "ls": true, "v": true, "neck": Color("#e9e2d2")},
]

var gen_hair_hat := false
static var lib: AnimationLibrary = null
static var masked := {}
static var shader: Shader = null
static var face_shader: Shader = null
static var fab_n: Texture2D = null
static var fab_a: Texture2D = null

var body: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer
var fx
var ik_l: TwoBoneIK3D
var ik_r: TwoBoneIK3D
var tgt_l: Marker3D
var tgt_r: Marker3D
var pole_l: Marker3D
var pole_r: Marker3D
var head: BoneAttachment3D
var hand_r: BoneAttachment3D
var hand_l: BoneAttachment3D
var mat: ShaderMaterial
var extra_meshes: Array = []
var hs := 1.0
var gender := "m"
var moving := false
var sitting := false
var jacket_skirt: MeshInstance3D = null  # shortened while seated so the hem does not hang beside the seat
var look_target = null
var talk := 0.0
var gest := ""
var gest_t := 0.0
var gest_dur := 1.6
var cur_anim := ""
var t := 0.0
var ph := 0.0
var table_h := 0.78        # table top height above this person's floor
var table_d := 0.4        # how far in front the hands rest
var hands_on_table := false
var arm_w := 0.0
var reach = null           # {side, pos (global), t, dur, cb, done}
var walk_speed := 1.0
var first_person := false
var held: Node3D = null
var shock_t := 0.0
var sit_w := 0.0
var eye_mat: ShaderMaterial
var brow_mat: ShaderMaterial
var head_bone := -1
var eye_rest := Vector3(0, 1.699, 0.07)
var mood_t := 0.0
var ex := {"smile": 0.0, "brow_up": 0.0, "brow_in": 0.0, "brow_tilt": 0.0}
var blink_at := 2.0
var blink_v := 0.0
var blink_next := 1.5
var blink_last := -9.0
var head_rest := Transform3D()
var jaw := 0.0            # 0..1 mouth open, driven by the voice envelope
var mood := ""            # facial expression: "", "smile", "frown", "surprise", "doubt"
var life_t := 3.0         # seconds to the next ambient behaviour (idle shift or speech beat)
var life_n := 0
var glasses: Node3D = null
var last_pos := Vector3.ZERO
var ground_v := 0.0       # smoothed ground speed, sets the stride rate so feet do not skate
var walk_w := 0.0          # 0 standing .. 1 walking, eases in and out so starts and stops never pop
var last_yaw := 0.0
var head_sc := Vector3.ONE
var turn_v := 0.0
var wide := 0.0            # 0 rounded lips .. 1 spread lips, a speech rhythm that follows the voice

# ---------------------------------------------------------------- shared resources
static func _setup_shared() -> void:
	if lib != null:
		return
	var u: Node = load(UAL).instantiate()
	var p: AnimationPlayer = u.get_node("AnimationPlayer")
	lib = p.get_animation_library("")
	for n in lib.get_animation_list():
		var a: Animation = lib.get_animation(n)
		a.loop_mode = Animation.LOOP_LINEAR if LOOPS.has(String(n)) else Animation.LOOP_NONE
	u.free()
	shader = load("res://shaders/person.gdshader")
	face_shader = load("res://shaders/face_part.gdshader")
	fab_n = load("res://assets/tex/velour_velvet/nor.jpg")
	fab_a = load("res://assets/tex/velour_velvet/diff.jpg")

# the stock superhero body is far too muscular: narrow the shoulders and chest and thin the arms (rest pose, before skinning)
const SLIM_X := 0.6
const SLIM_Z := 0.78
const SLIM_ARM := 0.5
static func _slim(mi: MeshInstance3D, verts: PackedVector3Array, bones: PackedInt32Array, wts: PackedFloat32Array, names: Dictionary, per: int) -> PackedVector3Array:
	var sko: Skeleton3D = mi.get_node(mi.skeleton)
	var org := {}
	for i in sko.get_bone_count():
		org[sko.get_bone_name(i)] = sko.get_bone_global_rest(i).origin
	for v in verts.size():
		var tor := 0.0
		var up := 0.0
		var lo := 0.0
		var side := ""
		for j in per:
			var w := wts[v * per + j]
			if w <= 0.0:
				continue
			var nm: String = names.get(bones[v * per + j], "")
			if nm.begins_with("spine") or nm.begins_with("clavicle") or nm == "neck_01":
				tor += w
			elif nm.begins_with("upperarm"):
				up += w
				side = nm.substr(nm.length() - 1)
			elif nm.begins_with("lowerarm"):
				lo += w
				side = nm.substr(nm.length() - 1)
		var p := verts[v]
		if tor > 0.0:
			p.x *= lerpf(1.0, SLIM_X, tor)
			p.z *= lerpf(1.0, SLIM_Z, tor)
		if up + lo > 0.0 and side != "":
			var a: Vector3 = org["upperarm_" + side] if up >= lo else org["lowerarm_" + side]
			var b: Vector3 = org["lowerarm_" + side] if up >= lo else org["hand_" + side]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var c := a + ab * t
			var k := up + lo
			p = c + (p - c) * lerpf(1.0, SLIM_ARM, k)
			if up >= lo:
				p.x -= signf(p.x) * absf(org["upperarm_" + side].x) * (1.0 - SLIM_X) * (1.0 - t) * up
		verts[v] = p
	return verts

static func _masked_mesh(g: String, mi: MeshInstance3D) -> ArrayMesh:
	if masked.has(g):
		return masked[g]
	var src: Mesh = mi.mesh
	var arr := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var nv := verts.size()
	var per := bones.size() / nv
	var sk: Skin = mi.skin
	var names := {}
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "":
			var sko: Skeleton3D = mi.get_node(mi.skeleton)
			nm = sko.get_bone_name(sk.get_bind_bone(i))
		names[i] = nm
	var headw := PackedFloat32Array()
	headw.resize(nv)
	var cols := PackedColorArray()
	cols.resize(nv)
	var rest := PackedFloat32Array()
	rest.resize(nv * 3)
	verts = _slim(mi, verts, bones, wts, names, per)
	arr[Mesh.ARRAY_VERTEX] = verts
	for v in nv:
		var sh := 0.0
		var pa := 0.0
		var so := 0.0
		var fo := 0.0
		var hw := 0.0
		for j in per:
			var w := wts[v * per + j]
			if w <= 0.0:
				continue
			var nm: String = names.get(bones[v * per + j], "")
			if nm == "Head":
				hw += w
			if nm.begins_with("spine") or nm.begins_with("clavicle") or nm.begins_with("upperarm") or nm == "neck_01":
				sh += w
			elif nm == "pelvis" or nm.begins_with("thigh") or nm.begins_with("calf"):
				pa += w
			elif nm.begins_with("foot") or nm.begins_with("ball"):
				so += w
			elif nm.begins_with("lowerarm"):
				fo += w
		cols[v] = Color(sh, pa, so, fo)
		headw[v] = hw
		rest[v * 3] = verts[v].x
		rest[v * 3 + 1] = verts[v].y
		rest[v * 3 + 2] = verts[v].z
	# the base head is cut away: every contestant gets a modelled head (HeadGen) instead of the two stock heads
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for k in range(0, ix.size(), 3):
		if headw[ix[k]] > 0.5 and headw[ix[k + 1]] > 0.5 and headw[ix[k + 2]] > 0.5:
			continue
		keep.append_array([ix[k], ix[k + 1], ix[k + 2]])
	arr[Mesh.ARRAY_INDEX] = keep
	arr[Mesh.ARRAY_CUSTOM1] = null
	arr[Mesh.ARRAY_CUSTOM2] = null
	arr[Mesh.ARRAY_CUSTOM3] = null
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_CUSTOM0] = rest
	var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	masked[g] = m
	return m

# ---------------------------------------------------------------- build
func build(idx: int, accent: Color, human: bool, opts: Dictionary = {}) -> void:
	_setup_shared()
	var L: Dictionary = LOOKS[idx % LOOKS.size()].duplicate()
	for k in opts: L[k] = opts[k]
	gender = L.g
	ph = idx * 1.37
	body = load(BODY[gender]).instantiate()
	add_child(body)
	# each person has their own build: a deterministic height spread of about plus or minus 4 percent (the human stays 1.0)
	var hgt: float = float(L.get("hgt", 1.0 if human else 1.0 + (float(hash([idx, 7]) % 9) - 4.0) * 0.01))
	# build variety: width and depth vary from slim to stocky (0.94 to 1.10), the human keeps 1.0 unless the look sets `wid`
	var wid: float = float(L.get("wid", 1.0 if human else 0.94 + float(hash([idx, 11]) % 9) * 0.02))
	body.scale = Vector3(hgt * wid, hgt, hgt * wid)
	life_t = 2.0 + fmod(idx * 1.93, 5.0)
	skel = body.find_child("Skeleton3D", true, false)
	var bm: MeshInstance3D = null
	for c in skel.get_children():
		if c is MeshInstance3D and String(c.name).to_lower().begins_with("superhero"):
			bm = c
	hs = skel.get_bone_global_rest(skel.find_bone("Head")).origin.y / 1.5998
	var old_mat: StandardMaterial3D = bm.get_active_material(0) as StandardMaterial3D
	bm.mesh = _masked_mesh(gender, bm)
	mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("skin_tex", load(SKIN_TEX[gender][int(L.s)]))
	if old_mat:
		mat.set_shader_parameter("skin_nor", old_mat.normal_texture)
		mat.set_shader_parameter("skin_rough", old_mat.roughness_texture)
	mat.set_shader_parameter("fab_nor", fab_n)
	mat.set_shader_parameter("fab_alb", fab_a)
	mat.set_shader_parameter("skin_tint", _mute(L.t, 0.8))
	mat.set_shader_parameter("shirt_col", _mute(L.sh, 0.75))
	mat.set_shader_parameter("pants_col", _mute(L.p, 0.75))
	mat.set_shader_parameter("shoe_col", L.sc)
	mat.set_shader_parameter("long_sleeve", 1.0 if (L.ls or L.jk != null) else 0.0)
	mat.set_shader_parameter("jacket", 1.0 if L.jk != null else 0.0)
	if L.jk != null: mat.set_shader_parameter("jacket_col", _mute(L.jk, 0.75))
	mat.set_shader_parameter("vest", 1.0 if L.get("vest", false) else 0.0)
	mat.set_shader_parameter("tie", 1.0 if L.ti != null else 0.0)
	if L.ti != null: mat.set_shader_parameter("tie_col", L.ti)
	mat.set_shader_parameter("vneck", 1.0 if L.v else 0.0)
	mat.set_shader_parameter("hs", hs)
	bm.material_override = mat
	mat.set_shader_parameter("mouth_y", 1.626 if gender == "m" else 1.634)
	# face variation: lips, cheeks and head shape differ per person (hash of the look index, never random)
	var fh := absi(hash([idx, 31]))
	var lipc: Color = L.get("lip", Color(0.62, 0.30, 0.28) if gender == "m" else Color(0.66, 0.24, 0.27))
	mat.set_shader_parameter("lip_col", lipc)
	mat.set_shader_parameter("lip_amt", 0.3 if gender == "m" else 0.55)
	mat.set_shader_parameter("blush", float(L.get("bl", 0.25 + float(fh % 5) * 0.1)))
	head_sc = Vector3(1.0 + (float(fh / 7 % 9) - 4.0) * 0.012, 1.0 + (float(fh / 61 % 7) - 3.0) * 0.01, 1.0)
	if L.has("hsz"):
		head_sc = Vector3.ONE * float(L.hsz)      # a chosen look fixes the head size, so every machine builds the same head
	for c in skel.get_children():
		if c is MeshInstance3D and c != bm:
			var nm := String(c.name).to_lower()
			if nm.contains("brow") or nm.contains("eye"):
				c.visible = false      # replaced by the modelled eyes and brows in headgen
				continue
			extra_meshes.append(c)
			var em := (c.get_active_material(0) as StandardMaterial3D)
			if nm.contains("brow") or nm.contains("eye"):
				var fm := ShaderMaterial.new()
				fm.shader = face_shader
				var eye := nm.contains("eye") and not nm.contains("brow")
				fm.set_shader_parameter("is_eye", 1.0 if eye else 0.0)
				fm.set_shader_parameter("hs", hs)
				if em and em.albedo_texture:
					fm.set_shader_parameter("tex", em.albedo_texture)
				fm.set_shader_parameter("albedo", ((em.albedo_color if em else Color.WHITE).lerp(L.get("eye", Color.WHITE), 0.35)) if eye else (L.hc as Color).lightened(0.15))
				fm.set_shader_parameter("rough", 0.25 if eye else 0.8)
				c.material_override = fm
				if eye: eye_mat = fm
				else: brow_mat = fm
	_add_head(L, idx)
	if String(L.h).begins_with("P_"):
		_add_gen_hair(String(L.h).substr(2), L.hc)
	elif STOCK_TO_GEN.has(String(L.h)):
		# stock hair meshes do not fit the generated head (dark blob beside the skull): use the matching procedural style
		_add_gen_hair(STOCK_TO_GEN[String(L.h)], L.hc)
	else:
		# stock hair meshes stop at the crown: a thin procedural scalp cap under them covers the back of the head
		_add_gen_hair("cap", (L.hc as Color).darkened(0.05))
		var stock: Node3D = gen_hair
		_add_hair(L.h, L.hc)
		gen_hair = stock
	if L.get("gl", "") != "":
		_add_glasses(String(L.gl))
	if L.get("ear") != null:
		_add_earrings(L.ear)
	if L.get("bow") != null:
		_add_bow(L.bow)
	if L.get("pin") != null:
		_add_pin(L.pin)
	if L.get("neck") != null:
		_add_necklace(L.neck)
	_add_collar(L)
	_add_clothes(L)
	if not L.get("skirt", false):
		_add_trousers(L.p, 0.8 if L.jk != null else 0.95)
	if String(L.get("hat", "")) != "":
		_add_hat(String(L.hat), L.get("hatc", Color("#3b3f46")))
	if L.get("skirt", false) or L.get("boot", false):
		_add_bottoms(L)
	if L.b and String(L.get("bs", "")) != "stubble":
		var bs: String = String(L.bs) if L.has("bs") else ("goatee" if absi(hash([idx, 313])) % 3 == 0 else "full")
		head_root.add_child(HeadGen.beard(fp, (L.hc as Color).lightened(0.08), bs))
	for c in skel.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# animation
	ap = AnimationPlayer.new()
	body.add_child(ap)
	ap.add_animation_library("", lib)
	ap.playback_default_blend_time = 0.3
	_play("Idle")
	ap.seek(fmod(idx * 0.37, 1.5), true)
	# attachments
	head = BoneAttachment3D.new()
	head.bone_name = "Head"
	skel.add_child(head)
	hand_r = BoneAttachment3D.new()
	hand_r.bone_name = "hand_r"
	skel.add_child(hand_r)
	hand_l = BoneAttachment3D.new()
	hand_l.bone_name = "hand_l"
	skel.add_child(hand_l)
	# modifiers: body language first, then the arms
	fx = preload("res://scripts/posefx.gd").new()
	skel.add_child(fx)
	fx.setup(skel)
	fx.head_scale = head_sc
	tgt_l = Marker3D.new(); add_child(tgt_l)
	tgt_r = Marker3D.new(); add_child(tgt_r)
	pole_l = Marker3D.new(); add_child(pole_l)
	pole_r = Marker3D.new(); add_child(pole_r)
	pole_l.position = Vector3(0.42, 0.5, -0.5)
	pole_r.position = Vector3(-0.42, 0.5, -0.5)
	ik_l = _ik("l", tgt_l, pole_l)
	ik_r = _ik("r", tgt_r, pole_r)
	_rest_targets(0.0)

func _ik(s: String, tg: Node3D, pole: Node3D) -> TwoBoneIK3D:
	var ik := TwoBoneIK3D.new()
	skel.add_child(ik)
	ik.set_setting_count(1)
	ik.set_root_bone_name(0, "upperarm_" + s)
	ik.set_middle_bone_name(0, "lowerarm_" + s)
	ik.set_end_bone_name(0, "hand_" + s)
	ik.set_target_node(0, ik.get_path_to(tg))
	ik.set_pole_node(0, ik.get_path_to(pole))
	ik.influence = 0.0
	return ik

static var skin_avg := {}
## Average forehead colour of a body skin texture (the head is modelled, so it takes its colour from the same atlas)
## Pull a colour toward its own grey so skin and clothes read less saturated and less costume-like
static func _mute(c: Color, k: float) -> Color:
	var g := c.get_luminance()
	return Color(lerpf(g, c.r, k), lerpf(g, c.g, k), lerpf(g, c.b, k), c.a)

static func _skin_colour(path: String) -> Color:
	if skin_avg.has(path):
		return skin_avg[path]
	var c := Color(0.8, 0.6, 0.5)
	var tex := load(path) as Texture2D
	if tex != null:
		var img := tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var r := Color(0, 0, 0)
			var n := 0
			for yy in range(80, 140, 6):
				for xx in range(100, 270, 8):
					r += img.get_pixel(xx, yy)
					n += 1
			c = Color(r.r / n, r.g / n, r.b / n)
	skin_avg[path] = c
	return c

var head_root: Node3D = null
var face := {}
var fp := {}
var vis_open := 0.0
var vis_wide := 0.5
var vis_t := 0.0
var mo := 0.0
var mw := 0.5
var gen_hair: Node3D = null
var head_ba: Node3D = null

## Modelled head: skull, jaw, nose, brows, cheeks, ears, nostrils and lips from a per-person parameter set
func _add_head(L: Dictionary, idx: int) -> void:
	var f := gender == "f"
	fp = HeadGen.params(idx, f)
	var fo: Dictionary = L.get("face", {})
	for k in fo:
		fp[k] = fo[k]
	var skin := _skin_colour(SKIN_TEX[gender][int(L.s)]) * _mute(L.t as Color, 0.8)
	skin.a = 1.0
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	skel.add_child(ba)
	head_root = Node3D.new()
	var hi := skel.find_bone("Head")
	head_root.transform = skel.get_bone_global_rest(hi).affine_inverse() * Transform3D(Basis.from_scale(Vector3(1, hs, 1)), Vector3.ZERO)
	ba.add_child(head_root)
	var lip: Color = L.get("lip", Color(0.62, 0.30, 0.28) if not f else Color(0.66, 0.24, 0.27))
	var ecol: Color = L.get("eye", Color.from_hsv(0.07 + float(absi(hash([idx, 55])) % 5) * 0.02, 0.6, 0.28 + float(idx % 3) * 0.06))
	face = HeadGen.build_face(head_root, fp, skin, lip, f, float(L.get("bl", 0.3)), bool(L.b), L.hc, ecol)
	extra_meshes.append(ba)
	head_ba = ba

func _add_gen_hair(style: String, col: Color) -> void:
	gen_hair = HeadGen.hair(style, fp, col.lightened(0.12), 0.45 if gender == "f" else 0.3)
	head_root.add_child(gen_hair)

## Mouth shape from the words: open and spread (0..1), held for a short moment; the loudness still sets how far
func set_viseme(o: float, w: float, sec: float = 0.15) -> void:
	vis_open = o
	vis_wide = w
	vis_t = sec

static func viseme_of(ch: String) -> Array:
	match ch:
		"a": return [1.0, 0.65]
		"e": return [0.55, 1.0]
		"i", "y": return [0.4, 1.0]
		"o": return [0.8, 0.05]
		"u", "w": return [0.45, 0.0]
		"m", "b", "p": return [0.0, 0.5]
		"f", "v": return [0.15, 0.7]
		"l", "t", "d", "n", "s", "z", "c", "k", "g", "j", "r", "h", "q", "x": return [0.3, 0.6]
		" ", ",", "-", ".", "?", ":", ";": return [0.0, 0.5]
	return [0.3, 0.55]

func _mouth(delta: float) -> void:
	if face.is_empty():
		return
	vis_t = maxf(0.0, vis_t - delta)
	var amp := clampf(jaw * 1.6, 0.0, 1.0)
	var to: float
	var tw: float
	if vis_t > 0.0:
		to = vis_open * clampf(amp * 1.3, 0.0, 1.0)
		tw = vis_wide
	else:
		to = jaw
		tw = 0.5 + sin(t * (9.0 + fmod(ph, 3.0)) + ph) * 0.5 * clampf(jaw * 2.0, 0.0, 1.0)
	var k := 1.0 - pow(0.0002, delta)
	mo = lerpf(mo, to, k)
	mw = lerpf(mw, tw, k)
	var pk := clampf((0.45 - mw) * 2.2, 0.0, 1.0) * (0.25 + mo)
	var sm: float = ex.smile * (1.0 - mo * 0.5)
	for key in ["lipm_u", "lipm_l"]:
		var m: ShaderMaterial = face[key]
		m.set_shader_parameter("wide", mw)
		m.set_shader_parameter("pucker", pk)
		m.set_shader_parameter("smile", sm)
	var my: float = face.my
	var mz: float = face.mz
	var lu: Node3D = face.lip_u
	var ll: Node3D = face.lip_l
	lu.position.y = my + 0.0034 + mo * 0.0015
	ll.position.y = my - 0.0036 - mo * 0.012
	ll.position.z = mz + 0.0050 - mo * 0.0035
	var cav: Node3D = face.cav
	cav.scale = Vector3(lerpf(0.8, 1.1, mw) * (1.0 - pk * 0.3), 0.0016 + mo * 0.0105, 1.0)
	cav.position.y = my - 0.0001 - mo * 0.0052
	var te: Node3D = face.teeth
	te.visible = mo > 0.22
	te.position.y = my + 0.0012 + mo * 0.0013
	# ponytail sways with the head turn and the walk
	if gen_hair != null and gen_hair.has_node("tail"):
		(gen_hair.get_node("tail") as Node3D).rotation.x = sin(t * 1.7 + ph) * 0.04 + walk_w * sin(t * 6.0) * 0.08

func _add_hair(name: String, col: Color) -> void:
	var p := HAIR_DIR + name + ".gltf"
	if not ResourceLoader.exists(p):
		return
	var h: Node = load(p).instantiate()
	var mis: Array = h.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in mis:
		var m := mi.get_active_material(0)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		if m is StandardMaterial3D:
			var hm: StandardMaterial3D = m.duplicate()
			hm.albedo_color = col * 1.6
			hm.roughness = 0.5
			hm.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = hm
		extra_meshes.append(mi)
	h.free()

## Thin metal glasses on the head bone: two lens rims, a bridge and two temples (hidden in first person)
func _add_glasses(kind: String) -> void:
	var ba := Node3D.new()
	head_root.add_child(ba)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#16161a") if kind == "square" else Color("#b8924a")
	m.metallic = 0.8
	m.roughness = 0.3
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color(0.8, 0.9, 1.0, 0.12)
	lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens.roughness = 0.05
	# head_root is in model rest space: the lenses sit in front of the generated eyes (x 0.034, y 1.699)
	var y := 1.699
	var fz: float = HeadGen.front_z(fp, 0.034, y)
	var z: float = fz + 0.03
	for sx in [-1.0, 1.0]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.0185
		tm.outer_radius = 0.0205
		tm.rings = 24
		tm.ring_segments = 8
		ring.mesh = tm
		ring.material_override = m
		ring.rotation.x = PI / 2
		if kind == "square":
			ring.scale = Vector3(1.15, 1.0, 0.8)
		ring.position = Vector3(sx * 0.034, y, z)
		ba.add_child(ring)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.019
		cm.bottom_radius = 0.019
		cm.height = 0.001
		disc.mesh = cm
		disc.material_override = lens
		disc.rotation.x = PI / 2
		disc.position = ring.position
		ba.add_child(disc)
		var temple := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.003, 0.003, 0.09)
		temple.mesh = bx
		temple.material_override = m
		temple.position = Vector3(sx * 0.0545, y, z - 0.045)
		ba.add_child(temple)
	var br := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.016, 0.003, 0.003)
	br.mesh = bb
	br.material_override = m
	br.position = Vector3(0, y + 0.006, z)
	ba.add_child(br)
	extra_meshes.append(ba)
	glasses = ba

func _add_earrings(col: Color) -> void:
	var ba := Node3D.new()
	head_root.add_child(ba)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 1.0
	m.roughness = 0.25
	# head_root is in model rest space like the generated ears (y 1.69): hang the ring from the lobe
	for sx in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.007
		tm.outer_radius = 0.010
		e.mesh = tm
		e.material_override = m
		e.position = Vector3(sx * (HeadGen.half_w(fp, 1.69) + 0.006), 1.666, -0.004)
		e.rotation.z = PI / 2
		ba.add_child(e)
	extra_meshes.append(ba)

## A thin chain around the neck with a small pendant on the chest (look key `neck`)
func _add_necklace(col: Color) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "neck_01"
	skel.add_child(ba)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 1.0
	m.roughness = 0.25
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.058 * hs
	tm.outer_radius = 0.062 * hs
	ring.mesh = tm
	ring.material_override = m
	ring.position = Vector3(0, -0.01 * hs, 0.01 * hs)
	ba.add_child(ring)
	var pd := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.011 * hs
	sm.height = 0.022 * hs
	pd.mesh = sm
	pd.material_override = m
	pd.position = Vector3(0, -0.075 * hs, 0.075 * hs)
	ba.add_child(pd)
	extra_meshes.append(ba)

## Real collar geometry round the neck: a shirt band with two pointed wings, and a heavier jacket collar over it
func _add_collar(L: Dictionary) -> void:
	if L.get("v", false) or (not L.ls and L.jk == null):
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = "neck_01"
	skel.add_child(ba)
	var root := Node3D.new()
	root.transform = skel.get_bone_global_rest(skel.find_bone("neck_01")).affine_inverse() * Transform3D(Basis.from_scale(Vector3(1, hs, 1)), Vector3.ZERO)
	ba.add_child(root)
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = L.sh
	shirt.roughness = 0.85
	shirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var band := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0515
	cm.bottom_radius = 0.0535
	cm.height = 0.024
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 24
	band.mesh = cm
	band.position = Vector3(0, 1.534, -0.037)
	band.scale = Vector3(1.0, 1.0, 1.08)
	band.material_override = shirt
	root.add_child(band)
	for sx in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.034, 0.002, 0.04)
		wing.mesh = bx
		wing.material_override = shirt
		wing.position = Vector3(sx * 0.03, 1.512, 0.004)
		wing.rotation = Vector3(0.75, sx * -0.55, sx * 0.25)
		root.add_child(wing)
		extra_meshes.append(wing)
		if L.jk != null and not L.get("vest", false):
			var jm := StandardMaterial3D.new()
			jm.albedo_color = (L.jk as Color).lightened(0.1)
			jm.roughness = 0.8
			jm.albedo_texture = fab_a
			jm.cull_mode = BaseMaterial3D.CULL_DISABLED
			var rev := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(0.03, 0.17, 0.004)
			rev.mesh = rb
			rev.material_override = jm
			rev.position = Vector3(sx * 0.05, 1.41, 0.06)
			rev.rotation = Vector3(-0.1, 0, sx * -0.17)
			root.add_child(rev)
	extra_meshes.append(ba)

## A node that sits in model rest space under a bone, so parts can be placed with rest-pose coordinates
func _rest_root(bone: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var root := Node3D.new()
	root.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse() * Transform3D(Basis.from_scale(Vector3(1, hs, 1)), Vector3.ZERO)
	ba.add_child(root)
	extra_meshes.append(ba)
	return root

func _band(root: Node3D, pos: Vector3, rx: float, rz: float, h: float, col: Color, rough: float = 0.8, metal: float = 0.0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if metal == 0.0: m.albedo_texture = fab_a
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = h
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 28
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = Vector3(rx, 1.0, rz)
	root.add_child(mi)
	return mi

## Tailoring geometry on top of the painted clothes: belt and buckle, trouser hems, shirt and jacket cuffs, a jacket hem with buttons
func _add_clothes(L: Dictionary) -> void:
	var pc: Color = L.p
	var hip := _rest_root("pelvis")
	var bc: Color = pc.darkened(0.55) if pc.get_luminance() > 0.15 else Color(0.07, 0.05, 0.04)
	# the belt rides on the first spine bone so it follows the waist when seated, not the tilted pelvis
	var wst := _rest_root("spine_01")
	var belt := _band(wst, Vector3(0, 1.06, -0.012), 0.168, 0.118, 0.04, bc, 0.5)
	var bk := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.04, 0.032, 0.008)
	bk.mesh = bb
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#b8924a")
	gm.metallic = 1.0
	gm.roughness = 0.3
	bk.material_override = gm
	bk.position = Vector3(0, 1.06, 0.108)
	wst.add_child(bk)
	if L.jk != null:
		belt.visible = false
		bk.visible = false  # the jacket hides the belt; a bare ring above the skirt looked jagged
		var jc: Color = L.jk
		# a jacket that hangs loose: a flared skirt from the waist to well below the hip, wider than the body
		var jsk := _band(hip, Vector3(0, 0.98, -0.01), 0.2, 0.15, 0.25, jc, 0.8)
		(jsk.material_override as StandardMaterial3D).albedo_texture = null
		(jsk.mesh as CylinderMesh).top_radius = 0.5
		(jsk.mesh as CylinderMesh).bottom_radius = 0.74
		jacket_skirt = jsk
		if L.get("vest", false):
			jsk.visible = false
			jacket_skirt = null
		jsk.scale = Vector3(jsk.scale.x * 1.08, jsk.scale.y, jsk.scale.z * 1.2)
		var bt := _rest_root("spine_02")
		var btm := StandardMaterial3D.new()
		btm.albedo_color = jc.darkened(0.45)
		btm.roughness = 0.35
		for y in [1.04, 1.14]:
			var b := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.008
			sp.height = 0.012
			b.mesh = sp
			b.material_override = btm
			b.position = Vector3(0, y, 0.108)
			bt.add_child(b)
	for sd in ["l", "r"]:
		var sg := -1.0 if sd == "r" else 1.0
		if L.ls or L.jk != null:
			var la := _rest_root("lowerarm_" + sd)
			var sleeve: Color = L.jk if (L.jk != null and not L.get("vest", false)) else L.sh
			_band(la, Vector3(sg * 0.665, 1.4555, -0.07), 0.034, 0.034, 0.05, sleeve.darkened(0.12), 0.8, 0.0, Vector3(0, 0, PI / 2))
			if L.jk != null:
				_band(la, Vector3(sg * 0.688, 1.4555, -0.07), 0.031, 0.031, 0.018, L.sh, 0.85, 0.0, Vector3(0, 0, PI / 2))
		var cf := _rest_root("calf_" + sd)
		_band(cf, Vector3(0.111 if sd == "l" else -0.111, 0.135, -0.07), 0.052, 0.054, 0.04, pc.darkened(0.2), 0.85)

## Hat on the generated head: cap (dome and front peak), beanie (snug dome and folded band) or brimmed (dome, band and wide brim)
func _add_hat(kind: String, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	m.albedo_texture = fab_a
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dark := StandardMaterial3D.new()
	dark.albedo_color = col.darkened(0.35)
	dark.roughness = 0.7
	var tall := 0.11 if kind != "beanie" else 0.125
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.0
	sm.is_hemisphere = true
	sm.radial_segments = 32
	sm.rings = 12
	dome.mesh = sm
	dome.material_override = m
	dome.scale = Vector3(0.097, tall, 0.118)
	dome.position = Vector3(0, 1.70 if kind != "brim" else 1.71, -0.012)
	head_root.add_child(dome)
	if kind == "cap" or kind == "brim":
		var band := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.016
		cm.cap_top = false
		cm.cap_bottom = false
		band.mesh = cm
		band.material_override = dark
		band.scale = Vector3(0.0985, 1.0, 0.1195)
		band.position = Vector3(0, 1.708 if kind == "brim" else 1.702, -0.012)
		head_root.add_child(band)
	if kind == "beanie":
		var cuff := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 1.0
		tm.bottom_radius = 1.0
		tm.height = 0.032
		tm.cap_top = false
		tm.cap_bottom = false
		cuff.mesh = tm
		cuff.material_override = dark
		cuff.scale = Vector3(0.1, 1.0, 0.121)
		cuff.position = Vector3(0, 1.706, -0.012)
		head_root.add_child(cuff)
	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.0
	bm.bottom_radius = 1.0
	bm.height = 0.006
	bm.radial_segments = 36
	brim.mesh = bm
	brim.material_override = m
	if kind == "brim":
		brim.scale = Vector3(0.17, 1.0, 0.185)
		brim.position = Vector3(0, 1.707, -0.006)
		head_root.add_child(brim)
	elif kind == "cap":
		# a short peak over the brow: a half disc pushed forward and tilted a little
		brim.scale = Vector3(0.07, 1.0, 0.07)
		brim.position = Vector3(0, 1.704, 0.1)
		brim.rotation.x = -0.12
		head_root.add_child(brim)
	else:
		brim.queue_free()
	gen_hair_hat = true

## Skirt (a flared cone from the belt, the legs under it keep the trouser colour) and boots (a tall shaft over the calf)
func _add_bottoms(L: Dictionary) -> void:
	if L.get("skirt", false):
		var hip := _rest_root("pelvis")
		var pc: Color = L.p
		var cone := _band(hip, Vector3(0, 0.80, -0.028), 0.2, 0.17, 0.4, pc, 0.85)
		(cone.mesh as CylinderMesh).top_radius = 0.8
		(cone.mesh as CylinderMesh).bottom_radius = 1.0
		(cone.mesh as CylinderMesh).cap_bottom = false
		_band(hip, Vector3(0, 0.605, -0.028), 0.2, 0.17, 0.016, pc.darkened(0.25), 0.8)
	if L.get("boot", false):
		var sc: Color = L.sc
		for sd in ["l", "r"]:
			var cf := _rest_root("calf_" + sd)
			_band(cf, Vector3(0.111 if sd == "l" else -0.111, 0.19, -0.066), 0.062, 0.064, 0.17, sc, 0.45)
			_band(cf, Vector3(0.111 if sd == "l" else -0.111, 0.275, -0.062), 0.066, 0.068, 0.016, sc.lightened(0.12), 0.4)

## Trouser legs: one skinned tube per leg from hip to ankle, weighted to the thigh bone above the knee and the calf bone below with a blend across the knee, so there is no seam or ring when the leg bends
func _add_trousers(col: Color, top: float = 0.95) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bm: MeshInstance3D = null
	for c in skel.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).skin != null and String(c.name).to_lower().begins_with("superhero"):
			bm = c
	if bm == null:
		return
	var sk: Skin = bm.skin
	var bind := {}
	for i in sk.get_bind_count():
		var nm := String(sk.get_bind_name(i))
		if nm == "":
			nm = skel.get_bone_name(sk.get_bind_bone(i))
		bind[nm] = i
	var prof := [[top, 0.128], [0.72, 0.114], [0.60, 0.104], [0.545, 0.102], [0.49, 0.101], [0.35, 0.094], [0.115, 0.082]]
	var seg := 28
	for sd in ["l", "r"]:
		if not bind.has("thigh_" + sd) or not bind.has("calf_" + sd):
			continue
		var sg := 1.0 if sd == "l" else -1.0
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		var bs := PackedInt32Array()
		var ws := PackedFloat32Array()
		var idx := PackedInt32Array()
		for ring in prof.size():
			var y: float = prof[ring][0]
			var r: float = prof[ring][1]
			var kw := clampf((0.60 - y) / 0.11, 0.0, 1.0)
			kw = kw * kw * (3.0 - 2.0 * kw)
			for k in seg:
				var an := TAU * float(k) / seg
				var dx := cos(an)
				var dz := sin(an)
				vs.append(Vector3(0.1143 * sg + dx * r, y * hs, -0.04 + dz * r * 1.3))
				ns.append(Vector3(dx, 0, dz / 1.3).normalized())
				bs.append_array([bind["thigh_" + sd], bind["calf_" + sd], 0, 0])
				ws.append_array([1.0 - kw, kw, 0.0, 0.0])
		for ring in prof.size() - 1:
			for k in seg:
				var a0 := ring * seg + k
				var a1 := ring * seg + (k + 1) % seg
				var b0 := (ring + 1) * seg + k
				var b1 := (ring + 1) * seg + (k + 1) % seg
				idx.append_array([a0, b0, a1, a1, b0, b1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_BONES] = bs
		arr[Mesh.ARRAY_WEIGHTS] = ws
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.skin = sk
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.material_override = m
		extra_meshes.append(mi)

## A lapel pin and a folded pocket square on the chest (host)
func _add_pin(col: Color) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "spine_03" if skel.find_bone("spine_03") >= 0 else "spine_02"
	skel.add_child(ba)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = col
	gm.metallic = 1.0
	gm.roughness = 0.25
	var pin := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.01 * hs
	sm.height = 0.02 * hs
	pin.mesh = sm
	pin.material_override = gm
	pin.position = Vector3(-0.09 * hs, 0.02 * hs, 0.11 * hs)
	ba.add_child(pin)
	var sq := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.04, 0.03, 0.008) * hs
	sq.mesh = pm
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color("#f2efe8")
	qm.roughness = 0.9
	sq.material_override = qm
	sq.position = Vector3(0.09 * hs, 0.0, 0.11 * hs)
	ba.add_child(sq)
	extra_meshes.append(ba)

## A bow tie at the collar (dealer): two wedges and a knot on the neck bone
func _add_bow(col: Color) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "neck_01"
	skel.add_child(ba)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.55
	for sx in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.05, 0.035, 0.012) * hs
		w.mesh = pm
		w.material_override = m
		w.rotation.z = -sx * PI / 2
		w.position = Vector3(sx * 0.03 * hs, 0.0, 0.07 * hs)
		ba.add_child(w)
	var k := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.012 * hs
	sm.height = 0.024 * hs
	k.mesh = sm
	k.material_override = m
	k.position = Vector3(0, 0, 0.07 * hs)
	ba.add_child(k)
	extra_meshes.append(ba)

func set_first_person(on: bool) -> void:
	first_person = on
	mat.set_shader_parameter("hide_head", 1.0 if on else 0.0)
	for m in extra_meshes:
		m.visible = not on
		if m is MeshInstance3D: (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var bm := mat
	for c in skel.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == bm:
			c.layers = 1

func set_rim(v: float) -> void:
	mat.set_shader_parameter("rim", v)

# ---------------------------------------------------------------- control
func head_top() -> Vector3:
	return head.global_position + Vector3(0, 0.24, 0)

func eye_pos() -> Vector3:
	return head.global_transform * Vector3(0, 0.09, 0.06) if head else global_position + Vector3(0, 1.6, 0)

## A facial expression held for a while, then the face eases back to neutral.
## smile, frown, surprise, doubt, angry, worry, smug
func express(m: String, sec: float = 2.5) -> void:
	mood = m
	mood_t = sec

const MOODS := {"": [0.0, 0.0, 0.0, 0.0], "smile": [0.8, 0.25, 0.0, 0.0], "smug": [0.45, 0.0, 0.0, 0.5], "frown": [-0.7, -0.2, 0.6, 0.0],
	"surprise": [0.0, 1.0, 0.0, 0.0], "doubt": [-0.2, 0.0, 0.2, 0.9], "angry": [-0.5, -0.4, 1.0, 0.0], "worry": [-0.4, 0.5, -0.6, 0.0]}

func _face(delta: float) -> void:
	if eye_mat == null and brow_mat == null and face.is_empty():
		return
	mood_t = maxf(0.0, mood_t - delta)
	if mood_t <= 0.0:
		mood = ""
	var m: Array = MOODS.get(mood, MOODS[""])
	var k := 1.0 - pow(0.02, delta)
	ex.smile = lerpf(ex.smile, m[0], k)
	ex.brow_up = lerpf(ex.brow_up, m[1] + jaw * 0.15, k)
	ex.brow_in = lerpf(ex.brow_in, m[2], k)
	ex.brow_tilt = lerpf(ex.brow_tilt, m[3], k)
	# blinks on a steady personal rhythm (no randomness): quick close, slightly slower open
	blink_v = 0.0
	if t >= blink_next:
		blink_last = t
		blink_next = t + 3.2 + fmod(ph * 5.1 + floor(t) * 0.61, 2.8)
	var u := t - blink_last
	if u < 0.07: blink_v = u / 0.07
	elif u < 0.2: blink_v = 1.0 - (u - 0.07) / 0.13
	if head_bone < 0:
		head_bone = skel.find_bone("Head")
		head_rest = skel.get_bone_global_rest(head_bone)
	var hp := skel.get_bone_global_pose(head_bone)
	var rot := hp.basis.orthonormalized() * head_rest.basis.orthonormalized().inverse()
	var up := (rot * Vector3.UP).normalized()
	var ec := hp * (head_rest.affine_inverse() * (eye_rest * Vector3(1, hs, 1)))
	mat.set_shader_parameter("jaw", 0.0 if not face.is_empty() else clampf(jaw, 0.0, 1.0))
	mat.set_shader_parameter("smile", 0.0 if not face.is_empty() else ex.smile)
	# players have no text per word: the lips alternate round and spread at a personal syllable rate while the voice is loud
	var wt := 0.5 + sin(t * (9.0 + fmod(ph, 3.0)) + ph) * 0.5 * clampf(jaw * 2.0, 0.0, 1.0)
	wide = lerpf(wide, wt, 1.0 - pow(0.001, delta))
	mat.set_shader_parameter("wide", wide)
	mat.set_shader_parameter("head_up", up)
	for fm in [eye_mat, brow_mat]:
		if fm == null: continue
		fm.set_shader_parameter("head_up", up)
		fm.set_shader_parameter("eye_c", ec)
	if brow_mat:
		brow_mat.set_shader_parameter("brow_up", ex.brow_up)
		brow_mat.set_shader_parameter("brow_in", ex.brow_in)
		brow_mat.set_shader_parameter("brow_tilt", ex.brow_tilt)
	if eye_mat:
		eye_mat.set_shader_parameter("blink", blink_v)
	if not face.is_empty() and face.has("eyes"):
		HeadGen.animate_eyes(face.eyes, ex.smile, ex.brow_up, ex.brow_in, ex.brow_tilt, blink_v)
		HeadGen.gaze(face.eyes, head_root, look_target, t + ph, delta)
		# slow head micro-sway so nobody is frozen (kept tiny, eased by sines)
		if head_root and not first_person:
			var w := t + ph
			if not head_root.has_meta("base_xf"):
				head_root.set_meta("base_xf", head_root.transform)
			var bx: Transform3D = head_root.get_meta("base_xf")
			head_root.transform = bx * Transform3D(Basis.from_euler(Vector3(sin(w * 0.37) * 0.018, sin(w * 0.23 + 1.3) * 0.04, sin(w * 0.29 + 0.4) * 0.012)), Vector3.ZERO)

## Ambient life, all deterministic per person: while speaking a beat gesture lands every couple of seconds;
## while quiet a small weight shift, shrug, folded hands or short expression comes every 6 to 13 seconds.
func _life(delta: float) -> void:
	if first_person or moving or reach != null or held != null or gest != "":
		return
	life_t -= delta
	if life_t > 0.0:
		return
	life_n += 1
	var h := absi(hash([int(ph * 100.0), life_n]))
	var f := float(h % 100) / 100.0
	if talk > 0.0 or jaw > 0.25:
		life_t = 1.5 + f * 1.4
		gesture(["open", "nod", "open", "shrug", "lean", "open"][h % 6], 1.3)
		if h % 5 == 0:
			express("doubt" if h % 2 == 0 else "smile", 1.4)
	else:
		life_t = 6.0 + f * 7.0
		match h % 7:
			0, 1: gesture("lean", 2.4)
			2: gesture("shrug", 1.6)
			3: gesture("fold", 2.2)
			4: express("smile", 1.6)
			5: express("doubt", 1.4)
			6: gesture("nod", 1.0)

func say(sec: float) -> void:
	talk = maxf(talk, sec)

func gesture(kind: String, dur: float = 1.6) -> void:
	if first_person and kind not in ["tap", "push", "fold"]:
		return
	gest = kind
	gest_t = 0.0
	gest_dur = dur

## Reach with one hand to a point in the world, call cb at the touch, then come back.
func reach_to(pos: Vector3, side: String = "r", dur: float = 0.9, cb: Callable = Callable()) -> void:
	var from = null
	if reach != null and reach.side == side and tgt_r != null:
		from = (tgt_r if side == "r" else tgt_l).global_position
	reach = {"side": side, "pos": pos, "t": 0.0, "dur": dur, "cb": cb, "done": false, "from": from}

func hold(n: Node3D) -> void:
	drop()
	held = n
	if n.get_parent():
		n.get_parent().remove_child(n)
	hand_r.add_child(n)
	n.position = Vector3(0, 0.09, 0.02)

func drop() -> Node3D:
	var n := held
	if n and n.get_parent() == hand_r:
		hand_r.remove_child(n)
	held = null
	return n

func _play(n: String) -> void:
	if cur_anim == n:
		return
	cur_anim = n
	# always blend between clips: sitting down, standing up, starting to walk never pop
	ap.play(n, 0.45)

func _rest_targets(lift: float) -> void:
	var h := table_h
	tgt_l.position = Vector3(0.17, h + 0.018 + lift, table_d)
	tgt_r.position = Vector3(-0.17, h + 0.018 + lift, table_d)

func update(delta: float) -> void:
	if not is_visible_in_tree() or skel == null:
		return
	t += delta
	talk = maxf(0.0, talk - delta)
	shock_t = maxf(0.0, shock_t - delta)
	_life(delta)
	# walking eases in and out and leans into turns
	walk_w = move_toward(walk_w, 1.0 if moving else 0.0, delta * 3.0)
	var pos_now := global_position if is_inside_tree() else last_pos
	var gv := Vector2(pos_now.x - last_pos.x, pos_now.z - last_pos.z).length() / maxf(delta, 0.001)
	last_pos = pos_now
	ground_v = lerpf(ground_v, minf(gv, 4.0), 1.0 - pow(0.02, delta))
	walk_speed = clampf(ground_v / 1.5, 0.75, 1.35) if ground_v > 0.15 else 1.0
	var yaw_now := global_transform.basis.get_euler().y if is_inside_tree() else last_yaw
	var dy := wrapf(yaw_now - last_yaw, -PI, PI)
	last_yaw = yaw_now
	turn_v = lerpf(turn_v, clampf(dy / maxf(delta, 0.001), -2.0, 2.0), 1.0 - pow(0.05, delta))
	var standing_gest := ""
	if gest != "":
		gest_t += delta
		if gest_t > gest_dur:
			gest = ""
	# base animation
	var anim := "Idle"
	if moving:
		anim = "Walk"
	elif sitting:
		anim = "Sitting_Talking" if talk > 0.0 else "Sitting_Idle"
	else:
		anim = "Idle_Talking" if talk > 0.0 else "Idle"
		match gest:
			"point": standing_gest = "Interact"
			"shock": standing_gest = "Hit_Chest"
			"lose": standing_gest = "Crouch_Idle"
			"win": standing_gest = "Dance"
			"open", "shrug": standing_gest = "Idle_Talking"
		if standing_gest != "":
			anim = standing_gest
	_play(anim)
	sit_w = move_toward(sit_w, 1.0 if sitting else 0.0, delta * 2.2)
	if jacket_skirt != null:
		var ks := lerpf(1.0, 0.3, sit_w)
		jacket_skirt.scale.y = ks
		jacket_skirt.position.y = 0.98 + 0.125 * (1.0 - ks)
		jacket_skirt.visible = sit_w < 0.35  # seated, the jacket rides on the body mesh; a loose hem ring floated beside the hip
	body.position.z = 0.31 * (sit_w * sit_w * (3.0 - 2.0 * sit_w))
	# idle clips play slower so nobody fidgets; talking and walking at normal speed
	ap.speed_scale = walk_speed * (0.6 + 0.4 * walk_w) if moving else (1.0 if talk > 0.0 or gest != "" else 0.55)
	# body language
	var u := clampf(gest_t / maxf(0.01, gest_dur), 0.0, 1.0)
	var env := sin(u * PI)
	var lean := 0.0
	var shrug := 0.0
	var nod := 0.0
	var shake := 0.0
	var lift_l := 0.0
	var lift_r := 0.0
	var off_l := Vector3.ZERO
	var off_r := Vector3.ZERO
	var arms_on := hands_on_table
	if talk > 0.0:
		nod += (sin(t * 3.1 + ph) * 0.6 + sin(t * 1.7 + ph * 2.0) * 0.4) * 0.018 + jaw * 0.05
	match gest:
		"nod": nod += sin(u * TAU * 2.0) * 0.16 * env
		"shake": shake += sin(u * TAU * 2.5) * 0.22 * env
		"lean": lean += 0.2 * env
		"shock": lean -= 0.22 * env; off_l = Vector3(0.03, 0.14, -0.06) * env; off_r = Vector3(-0.03, 0.14, -0.06) * env
		"lose": lean += 0.32 * env; nod += 0.35 * env; arms_on = arms_on and u < 0.15
		"win": off_l = Vector3(0.05, 0.62, -0.25) * env; off_r = Vector3(-0.05, 0.62, -0.25) * env
		"point": lean += 0.1 * env; off_r = Vector3(0.12, 0.28, 0.32) * env
		"open": off_l = Vector3(0.06, 0.1, 0.06) * env; off_r = Vector3(-0.06, 0.1, 0.06) * env; shrug += 0.04 * env
		"shrug": shrug += 0.12 * env; off_l = Vector3(0.08, 0.1, -0.04) * env; off_r = Vector3(-0.08, 0.1, -0.04) * env; nod -= 0.06 * env
		"fold": off_l = Vector3(-0.14, 0.0, -0.04) * env; off_r = Vector3(0.14, 0.0, -0.04) * env
		"tap": off_r = Vector3(0.0, absf(sin(u * TAU * 3.0)) * 0.06, 0.04) * env
		"push": off_r = Vector3(0.1, 0.0, 0.3) * env; lean += 0.12 * env
		"think": off_r = Vector3(0.17, 0.42, -0.18) * env; nod += 0.08 * env; lean += 0.06 * env
	lean += 0.05 * walk_w * (1.0 - sit_w) - 0.07 * sit_w
	shrug -= 0.08 * sit_w   # relaxed, dropped shoulders when seated
	fx.side_lean = -turn_v * 0.06 * walk_w
	# gait: shoulders counter-twist against the hips on the walk cycle, head stays level
	fx.gait_w = walk_w * (1.0 - sit_w) if cur_anim == "Walk" else 0.0
	if ap.current_animation == "Walk" and ap.current_animation_length > 0.0:
		fx.gait_ph = ap.current_animation_position / ap.current_animation_length * TAU
	fx.lean = lean
	fx.shrug = shrug
	fx.nod = nod
	fx.splay.z = 0.4 * sit_w
	fx.finger_curl.x = 0.28 + 0.2 * sit_w
	fx.shake = shake
	fx.look = look_target
	# arms
	var want_w := 1.0 if (arms_on or reach != null) else 0.0
	if first_person and (sitting or hands_on_table):
		want_w = 1.0
	arm_w = move_toward(arm_w, want_w, delta * 3.0)
	_rest_targets(0.0)
	tgt_l.position += off_l
	tgt_r.position += off_r
	var rw_r := arm_w
	var rw_l := arm_w
	if reach != null:
		reach.t += delta
		var rk: float = clampf(reach.t / reach.dur, 0.0, 1.0)
		var go := sin(rk * PI)
		go = go * go * (3.0 - 2.0 * go)
		var tg: Marker3D = tgt_r if reach.side == "r" else tgt_l
		var base := tg.global_position
		var dest: Vector3 = reach.pos + Vector3(0, 0.035 + 0.05 * sin(rk * PI), 0)
		var inf := clampf(sin(rk * PI) * 2.5, 0.0, 1.0)
		if reach.from != null and rk < 0.5:
			var k2 := rk * 2.0
			k2 = k2 * k2 * (3.0 - 2.0 * k2)
			tg.global_position = (reach.from as Vector3).lerp(dest, k2)
			inf = 1.0
		else:
			tg.global_position = base.lerp(dest, go)
		if reach.side == "r": rw_r = maxf(rw_r, inf)
		else: rw_l = maxf(rw_l, inf)
		if rk >= 0.5 and not reach.done:
			reach.done = true
			if reach.cb.is_valid():
				reach.cb.call()
		if rk >= 1.0:
			reach = null
	ik_l.influence = rw_l
	ik_r.influence = rw_r
	_face(delta)
	_mouth(delta)
