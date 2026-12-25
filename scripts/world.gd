extends Node3D
## The 3D world: the house (living room, stairs, bedrooms, Main Hall), plus the Choice Room, Exile Area, Cage and Vault.
## It follows the game state in G.S. Free roaming with WASD in the house, a scripted walk up the stairs, a top-down
## camera for placing pieces, and a camera that eases toward the screen whenever the host speaks.

signal interact(kind: String, data: String)
signal prompt(text: String)
signal room_changed(title: String)

const LIV := Vector3(0, 0, 0)
const PX := preload("res://scripts/pieces.gd")
const Looks := preload("res://scripts/looks.gd")
const T := Vector3(3.2, 3.2, -25.5)
const TY := 3.2 + 0.78
const CHR := Vector3(60, 0, 0)
const EXR := Vector3(120, 0, 0)
const KGR := Vector3(180, 0, 0)
const VAR := Vector3(240, 0, 0)
const CNF := Vector3(300, 0, 0)
const QRM := Vector3(360, 0, 0)
const SEAT_R := 1.62
const ROOM_TITLES := {"living": "The Living Room", "upstairs": "Upstairs", "hall": "The Main Hall", "choice": "The Choice Room", "exile": "The Exile Area", "cage": "The Cage", "vault": "The Vault", "final": "The Final", "booth": "The Confessional", "study": "The Study"}
const SYMC := [0xe8c25a, 0xa9c4e8, 0xf4ecd0, 0x4f8fd6, 0x6fae63, 0xe2683a]
const TOKC := [0xd6b25e, 0xb9bcc4, 0x5a8fd0, 0xa3202c, 0x5fae86]

## Bot-brain labels (archetype, hands, chips) are debug only: set env DPLAN_DEBUG=1 to see them.
var DBG_LABELS := OS.get_environment("DPLAN_DEBUG") != ""

var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var host
var guide
var guide_vp: SubViewport
var host_tex: ViewportTexture
var guide_tex: ViewportTexture
var screens: Array = []       # [{mi, where}]
var AV := {}
var player: CharacterBody3D
var roam := false
var rpos := {}   # online: player name -> {p: Vector3, yaw, t} for remote humans who stand up and walk
var pos_t := 0.0
var pos_sent_stood := false
var stood := false   # standing up from the match seat to walk the hall and talk (F)
var vault_mode := false
var room := ""
var cam_pos := Vector3(2, 4, 9)
var cam_look := Vector3(0, 1, 0)
var tgt_pos := Vector3(2, 4, 9)
var tgt_look := Vector3(0, 1, 0)
var cam_fov := 55.0
var cam_vel := Vector3.ZERO    # critically damped camera: position and look point carry velocity, so moves ease in and out
var look_vel := Vector3.ZERO
var xf_layer: CanvasLayer      # cross-fade between rooms: a still of the last frame fades over the new view
var xf_rect: TextureRect
var xf_tw: Tween
var slow_scale := 1.0
var last_ms := 0
var yaw := 0.0
var walk = null
var walk_cb: Callable
var focus_w := 0.0
var focus_cancel := ""
var t := 0.0
var last_stage := ""
var arrows: Node3D
var arrow_mat: StandardMaterial3D
var arrow_key := ""
var door_leaf: Node3D
var vault_ring: MeshInstance3D
var vault_light: OmniLight3D
var felt_mat: StandardMaterial3D
var lie_rack: MeshInstance3D
var interactables: Array = []
var cur_int = null
var greeted := {}
var bubble_t := {}
var topdown := false
## board view: a straight-down camera over the table in a v8 match (key B or the phone button), kept until switched off
var board_view := false
var match_key := ""
var sel_tile := -1
var quality_high := true
var fps_acc: Array = []
var fps_t := 0.0
var drag_r := false
# props
var cards: Array = []
var bed_pos := {}
var conf_mode := false
var study_who := ""
var study_back := {}
var conf_who := ""
var night_on := false
var night_tw: Tween
var gv_prize: Dictionary = {}
var gv_bids: Array = []
var gv_more: Array = []
var gv_seen := -1
var clue_pair: Node3D
var clue_lbs: Array = []
var my_tiles: Array = []
var lie_tokens: Array = []
var chips_center: Array = []
var lot_trays: Array = []
var credit_stacks: Array = []
var stones: Array = []
var pillars: Array = []
var exile_hist: Label3D
var doors := {}
var vault_dials: Array = []
var vault_chest: MeshInstance3D
var exile_keys: Array = []
var exile_n := -1
var vault_glow: OmniLight3D
var cage_info: Label3D
var hall_info: Label3D
var table_props: Node3D
var chairs: Array = []
var cr_cases: Array = []
var cr_supply: Array = []
var cr_stamp: Node3D
var cr_log: Array = []
var cr_key := ""
var gold_chip: StandardMaterial3D
var black_chip: StandardMaterial3D
var voice
var tac
var kick_off := Vector3.ZERO
var kick_vel := Vector3.ZERO
var talk_focus := ""
var speaker := ""
var mic_live := false   ## your microphone is picking up your voice (speaking indicator)
var speaker_t := 0.0
var cam_mode := "rig"
var pitch := 0.0
var look_off := Vector2.ZERO
var auto_off := Vector2.ZERO
var look_idle := 99.0
var fp_eye := Vector3.ZERO
var fp_look := Vector3.ZERO
var fp_follow = null
var speaker_focus = null
var bob_t := 0.0
var step_n := 0
var cine = null
var slow_until := 0
var shooting := false
var feed := false
var feed_ui: CanvasLayer
var feed_lb: Label
var moments := {}
var last_reveal := ""

func _ready() -> void:
	G.world_ref = self
	B.fonts()
	env = GX.make_env()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	GX.vignette(self)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.74)
	sun.light_energy = 0.45
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.rotation = Vector3(deg_to_rad(-62), deg_to_rad(28), 0)
	sun.shadow_bias = 0.03
	sun.light_angular_distance = 1.6
	sun.shadow_blur = 2.0
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 55
	cam.near = 0.05
	cam.far = 160
	cam.cull_mask = 1
	add_child(cam)
	cam.current = true
	tac = preload("res://scripts/tactile.gd").new()
	tac.w = self
	add_child(tac)
	host = preload("res://scripts/host_rig.gd").new()
	add_child(host)
	host_tex = host.texture()
	guide_vp = SubViewport.new()
	guide_vp.size = Vector2i(1024, 470)
	guide_vp.disable_3d = true
	guide_vp.transparent_bg = false
	guide_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(guide_vp)
	guide = preload("res://scripts/guide.gd").new()
	guide_vp.add_child(guide)
	guide.setup(guide_vp)
	guide_tex = guide_vp.get_texture()
	arrow_mat = B.umat(0xd6b25e, 0.4, 0.2, 1.6)
	_build_living()
	_build_upstairs()
	_build_booth()
	_build_study()
	_build_hall()
	_build_choice()
	_build_exile()
	_build_cage()
	_cage_show()
	_final_show()
	_lounge_show()
	_build_vault()
	_auto_colliders()
	_build_player()
	_build_probes()
	quality_mode = _load_quality()
	set_quality_mode(quality_mode)
	G.changed.connect(sync)
	G.host_line.connect(_on_host)
	sync()

# ======================= building =======================
func _screen(size: Vector2, pos: Vector3, roty: float, where: String) -> MeshInstance3D:
	var frame := B.box(self, Vector3(size.x + 0.16, size.y + 0.16, 0.08), pos, B.mat(0x151012, 0.4, 0.4))
	frame.rotation.y = roty
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = guide_tex
	var q := B.quad(self, size, pos, m)
	q.rotation.y = roty
	q.position += Vector3(sin(roty), 0, cos(roty)) * 0.045
	screens.append({"mi": q, "mat": m, "where": where, "fr": frame, "p0": pos, "r0": roty, "sz": size})
	return q

## in a v8 match the hall wall board floats straight in front of the viewer, beyond the table, so it is never tilted or cropped
func _place_wall_board() -> void:
	var on: bool = not G.S.is_empty() and G.S.stage == "v8" and cam != null
	for s in screens:
		if s.where != "hall":
			continue
		var q: MeshInstance3D = s.mi
		var fr: MeshInstance3D = s.fr
		var pos: Vector3 = s.p0
		var roty: float = s.r0
		var sc := 1.0
		if on:
			var f: Vector3 = T - cam.global_position
			f.y = 0.0
			if f.length() > 0.1:
				f = f.normalized()
				pos = T + f * 3.0 + Vector3(0, 1.45, 0)
				roty = atan2(-f.x, -f.z)
				sc = 0.5
		fr.position = pos
		fr.rotation.y = roty
		fr.scale = Vector3(sc, sc, sc)
		q.rotation.y = roty
		q.scale = Vector3(sc, sc, sc)
		q.position = pos + Vector3(sin(roty), 0, cos(roty)) * 0.045 * sc

func _build_living() -> void:
	var floor_m := GX.ph("herringbone_parquet", 0xd8c0a8, 1.0, 0.45)
	var wall_m := GX.ph("painted_plaster_wall", 0xb89a88, 1.0, 0.35)
	var trim := GX.pbr("brushed", 0xd6b25e, 0.32, 1.0, 1.0, 0.12)
	var dark := B.mat(0x231518, 0.6)
	B.box(self, Vector3(16, 0.2, 12), Vector3(0, -0.1, 0), floor_m, true, false)
	# walls: west (TV), east (vault door gap), north (stair gap), south kept invisible so the camera can see in
	B.wall(self, Vector3(0.3, 3.4, 12), Vector3(-8.15, 1.7, 0), wall_m)
	B.wall(self, Vector3(0.3, 3.4, 3.4), Vector3(8.15, 1.7, -4.3), wall_m)
	B.wall(self, Vector3(0.3, 3.4, 7.4), Vector3(8.15, 1.7, 2.3), wall_m)
	B.wall(self, Vector3(0.3, 1.0, 1.2), Vector3(8.15, 2.9, -2.0), wall_m)
	B.wall(self, Vector3(9.9, 3.4, 0.3), Vector3(-3.05, 1.7, -6.15), wall_m)
	B.wall(self, Vector3(3.5, 3.4, 0.3), Vector3(6.25, 1.7, -6.15), wall_m)
	B.wall(self, Vector3(16, 3.4, 0.3), Vector3(0, 1.7, 6.15), wall_m)
	B.box(self, Vector3(16, 0.14, 0.04), Vector3(0, 0.07, 5.99), dark)
	# ceiling with a gold cornice: first person looks up too
	var ceil_m := GX.pbr("plaster", 0xe8dccb, 0.95, 0.0, 2.0)
	B.box(self, Vector3(16.6, 0.2, 12.6), Vector3(0, 3.5, 0), ceil_m, false, false)
	for zc: float in [-5.96, 5.96]:
		B.box(self, Vector3(16, 0.1, 0.08), Vector3(0, 3.36, zc), trim, false, false)
	for xc: float in [-7.96, 7.96]:
		B.box(self, Vector3(0.08, 0.1, 12), Vector3(xc, 3.36, 0), trim, false, false)
	for z in [-5.95, ]:
		B.box(self, Vector3(9.9, 0.05, 0.04), Vector3(-3.05, 2.6, z), trim, false, false)
	B.box(self, Vector3(0.04, 0.05, 12), Vector3(-7.98, 2.6, 0), trim, false, false)
	# rug, couch facing the TV, coffee table, lamp
	_rug(Vector3(-4.0, 0.012, 0), Vector2(4.6, 6.2), 0)
	# Poly Haven furniture (CC0): two sofas facing the TV, a coffee table with a chess set and tea
	B.wall(self, Vector3(0.9, 0.8, 3.6), Vector3(-2.3, 0.4, 0), null, false)
	B.wall(self, Vector3(0.6, 0.4, 1.2), Vector3(-4.0, 0.2, 0), null, false)
	for zz: float in [-0.92, 0.92]:
		PH.add(self, "sofa_02", Vector3(-2.25, 0, zz), -PI / 2)
		PH.add(self, "throw_pillows_01", Vector3(-2.05, 0.68, zz + 0.45), -PI / 2, 0.8)
	PH.add(self, "modern_coffee_table_01", Vector3(-4.0, 0, 0), 0.0)
	PH.add(self, "chess_set", Vector3(-4.0, 0.39, -0.25), 0.3, 0.7)
	PH.add(self, "tea_set_01", Vector3(-3.95, 0.39, 0.35), 1.2)
	var chand := PH.add(self, "Chandelier_01", Vector3(-4.0, 2.95, 0), 0.0, 0.01, false)
	B.omni(self, Vector3(-4.0, 2.75, 0), Color(1.0, 0.85, 0.66), 0.8, 5.0)
	PH.add(self, "vintage_grandfather_clock_01", Vector3(-1.4, 0.115, -5.75), 0.0)
	var con := PH.add(self, "ClassicConsole_01", Vector3(2.4, 0, 5.72), PI)
	PH.add(self, "marble_bust_01", Vector3(2.0, 0.98, 5.72), PI)
	PH.add(self, "antique_ceramic_vase_01", Vector3(2.95, 0.95, 5.75), 0.0)
	PH.add(self, "book_encyclopedia_set_01", Vector3(2.55, 0.95, 5.8), PI / 2)
	PH.add(self, "pachira_aquatica_01", Vector3(-7.1, 0, 5.2), 0.4)
	PH.fit_h(PH.add(self, "pachira_aquatica_01", Vector3(0.6, 0, 5.5), 1.0), 1.5)
	PH.add(self, "fancy_picture_frame_01", Vector3(-1.0, 1.9, 5.98), PI)
	PH.add(self, "hanging_picture_frame_02", Vector3(5.2, 1.8, 5.98), PI)
	_decor_living()
	# TV on the west wall, the host appears here
	B.box(self, Vector3(0.4, 0.5, 2.6), Vector3(-7.7, 0.25, 0), B.mat(0x151012, 0.5), true)
	_screen(Vector2(2.9, 1.63), Vector3(-7.95, 1.75, 0), PI / 2, "tv")
	# bar with stools, the vault panel scratched underneath
	var wood := GX.pbr("wood", 0x4a2e1c, 0.45, 0.0, 1.2)
	B.box(self, Vector3(0.9, 1.05, 3.6), Vector3(6.2, 0.53, 3.0), wood, true)
	B.box(self, Vector3(1.1, 0.06, 3.8), Vector3(6.2, 1.08, 3.0), GX.pbr("marble", 0x1c1416, 0.12, 0.0, 2.0), false)
	B.box(self, Vector3(0.4, 1.6, 3.6), Vector3(7.85, 1.7, 3.0), B.mat(0x24161a, 0.4), false)
	for k in 5:
		B.box(self, Vector3(0.3, 0.3, 0.06), Vector3(7.6, 1.2 + (k % 2) * 0.5, 1.6 + k * 0.6), B.mat([0x2f6b3a, 0x7a2a1a, 0xd6b25e, 0x2a3a6b, 0x6b2a5a][k], 0.2, 0.1, 0.4), false)
	for z in [1.8, 3.0, 4.2]:
		B.cyl(self, 0.2, 0.2, 0.06, Vector3(5.4, 0.72, z), B.mat(0x5e1a20, 0.6))
		B.cyl(self, 0.03, 0.03, 0.7, Vector3(5.4, 0.36, z), B.mat(0x2a2224, 0.4, 0.6))
		B.cyl(self, 0.1, 0.16, 0.12, Vector3(6.2, 2.55, z), B.mat(0xf2dcb0, 0.8, 0.0, 1.2))
	B.omni(self, Vector3(6.0, 2.3, 3.0), Color(1.0, 0.82, 0.6), 1.3, 5.0)
	B.box(self, Vector3(0.04, 0.5, 0.8), Vector3(5.73, 0.55, 3.0), B.mat(0x3a2a14, 0.4, 0.6), false)
	# vault door on the east wall
	var vd := B.cyl(self, 0.95, 0.95, 0.16, Vector3(8.0, 1.2, -2.0), GX.pbr("brushed", 0x6a6a72, 0.3, 1.0, 1.0), 48)
	vd.rotation.z = PI / 2
	var hub := B.cyl(self, 0.22, 0.22, 0.12, Vector3(7.88, 1.2, -2.0), GX.pbr("brushed", 0xd6b25e, 0.3, 1.0, 1.0))
	hub.rotation.z = PI / 2
	vault_ring = B.torus(self, 0.93, 1.02, Vector3(7.95, 1.2, -2.0), B.umat(0xd6b25e, 0.3, 0.6, 0.2))
	vault_ring.rotation.z = PI / 2
	vault_light = B.omni(self, Vector3(7.2, 1.3, -2.0), Color(1.0, 0.8, 0.4), 0.0, 3.0)
	B.label3(self, "VAULT", Vector3(7.95, 2.5, -2.0), 40, Color("#d6b25e"), false, 0.006).rotation.y = -PI / 2
	# ceiling lights: warm, bright enough, never glaring
	for p in [Vector3(-4, 3.0, -2.5), Vector3(-4, 3.0, 2.5), Vector3(2.5, 3.0, 0), Vector3(2.0, 3.0, -4.2)]:
		B.omni(self, p, Color(1.0, 0.86, 0.7), 1.05, 7.5)
		B.cyl(self, 0.25, 0.25, 0.05, p + Vector3(0, 0.2, 0), B.mat(0xffe0b0, 0.8, 0.0, 1.5), 16)
	# stairs: 11 steps up to the first floor, with lit walls and gold nosing so the stairwell is never dark
	var step_m := GX.pbr("wood", 0x5a3a26, 0.5, 0.0, 1.0)
	for k in 11:
		var h := (k + 1) * 0.29
		B.box(self, Vector3(2.4, h, 0.4), Vector3(3.2, h / 2, -6.0 - (k + 0.5) * 0.4), step_m, false)
		B.box(self, Vector3(2.4, 0.02, 0.05), Vector3(3.2, h + 0.01, -6.0 - k * 0.4 - 0.02), B.mat(0xd6b25e, 0.3, 0.6, 0.9), false, false)
	var ramp := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 0.1, sqrt(4.4 * 4.4 + 3.2 * 3.2))
	cs.shape = bs
	ramp.add_child(cs)
	ramp.position = Vector3(3.2, 1.6 - 0.05, -8.2)
	ramp.rotation.x = atan2(3.2, 4.4)
	add_child(ramp)
	var sw := GX.pbr("plaster", 0x6a4c40, 0.9, 0.0, 1.0)
	B.wall(self, Vector3(0.12, 6.6, 4.6), Vector3(1.94, 3.3, -8.2), sw)
	B.wall(self, Vector3(0.12, 6.6, 4.6), Vector3(4.46, 3.3, -8.2), sw)
	for zz in [-7.0, -9.4]:
		var yy: float = 1.6 + (-6.0 - zz) / 4.4 * 3.2
		B.omni(self, Vector3(3.2, yy + 1.0, zz), Color(1.0, 0.85, 0.65), 1.1, 4.0)
		B.box(self, Vector3(0.06, 0.25, 0.18), Vector3(2.03, yy + 0.6, zz), B.mat(0xffe0b0, 0.8, 0.0, 2.0), false, false)
		B.box(self, Vector3(0.06, 0.25, 0.18), Vector3(4.37, yy + 0.6, zz), B.mat(0xffe0b0, 0.8, 0.0, 2.0), false, false)
	B.label3(self, "UP TO THE MAIN HALL", Vector3(3.2, 2.75, -5.9), 32, Color("#d6b25e"), false, 0.004)
	arrows = Node3D.new()
	add_child(arrows)
	# interactables in the house
	interactables.append({"kind": "tv", "pos": Vector3(-6.6, 0, 0), "r": 1.6, "text": "E  Watch the host"})
	interactables.append({"kind": "vault", "pos": Vector3(7.3, 0, -2.0), "r": 1.4, "text": "E  Open the vault door"})
	interactables.append({"kind": "bar", "pos": Vector3(5.2, 0, 3.0), "r": 1.0, "text": "E  Look under the bar"})

# ======================= living room decor =======================
static func _h(i: int) -> float:
	# small deterministic hash in 0..1 for decor variety (layout only, never game outcomes)
	var x := (i * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x % 10007) / 10007.0

func _rug(pos: Vector3, sz: Vector2, style: int) -> void:
	var w := 192
	var h := int(192 * sz.y / sz.x)
	var asp := sz.y / sz.x
	var crim := Color("#7a1a22") if style == 0 else Color("#1f2a44")
	var deep := Color("#3e0e14") if style == 0 else Color("#141a2c")
	var gold := Color("#c9a24a")
	var cream := Color("#e3d4b0")
	var navy := Color("#1d2440") if style == 0 else Color("#6a1820")
	var hgt := Image.create(w, h, false, Image.FORMAT_L8)
	var f := func(x: int, y: int) -> Color:
		var u := (x + 0.5) / w
		var v := (y + 0.5) / h
		var du := absf(u - 0.5)
		var dv := absf(v - 0.5) / asp
		var e := minf(minf(u, 1.0 - u), minf(v, 1.0 - v) / asp)
		var c: Color
		var pile := 1.0
		if e < 0.025: c = deep.darkened(0.4); pile = 0.6
		elif e < 0.05: c = gold
		elif e < 0.06: c = cream
		elif e < 0.12:
			var m := absf(fmod(u * 24.0 + v * 24.0 / asp, 2.0) - 1.0) + absf(fmod(u * 24.0 - v * 24.0 / asp + 40.0, 2.0) - 1.0)
			c = gold.darkened(0.15) if m < 0.55 else deep
			pile = 0.8 if m < 0.55 else 1.0
		elif e < 0.13: c = gold
		else:
			c = crim
			var md := du + dv * 0.85
			if md < 0.26:
				c = navy
				if absf(md - 0.2) < 0.012 or absf(md - 0.11) < 0.01: c = gold
				if md < 0.06: c = cream if md < 0.03 else gold
				var pet := absf(sin(atan2(v - 0.5, u - 0.5) * 8.0))
				if md > 0.12 and md < 0.19 and pet > 0.8: c = crim.lightened(0.15)
			else:
				# small repeating motifs on the field and quarter medallions in the corners
				var gx := fmod(u * 10.0, 1.0) - 0.5
				var gy := fmod(v * 10.0 / asp, 1.0) - 0.5
				if absf(gx) + absf(gy) < 0.12: c = crim.darkened(0.35)
				var cd := minf(minf(u, 1.0 - u), 1.0) + minf(v, 1.0 - v) / asp
				if cd < 0.36 and cd > 0.32: c = gold.darkened(0.1)
		var n := 0.92 + _h(x * 7919 + y * 104729) * 0.1
		hgt.set_pixel(x, y, Color(pile * n, pile * n, pile * n))
		return c * Color(n, n, n)
	var tex := GX.img_tex(w, h, f)
	hgt.bump_map_to_normal_map(6.0)
	hgt.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.96
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(hgt)
	m.normal_scale = 0.8
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.rim_enabled = true
	m.rim = 0.2
	var q := B.quad(self, sz, pos, m)
	q.rotation.x = -PI / 2

func _painting(pos: Vector3, roty: float, sz: Vector2, seed_i: int) -> void:
	var w := 160
	var h := int(160 * sz.y / sz.x)
	var a := Color.from_hsv(fmod(0.02 + _h(seed_i) * 0.12, 1.0), 0.55, 0.42)
	var b := Color.from_hsv(fmod(0.55 + _h(seed_i + 3) * 0.12, 1.0), 0.45, 0.18)
	var sunc := Color.from_hsv(0.1, 0.5, 0.95)
	var hz := 0.55 + _h(seed_i + 5) * 0.15
	var sx := 0.3 + _h(seed_i + 7) * 0.4
	var f := func(x: int, y: int) -> Color:
		var u := float(x) / w
		var v := float(y) / h
		var c := b.lerp(a, clampf(v / hz, 0.0, 1.0))
		var d := Vector2(u - sx, (v - hz * 0.55) * h / w).length()
		if d < 0.09: c = c.lerp(sunc, 0.85)
		elif d < 0.2: c = c.lerp(sunc, (0.2 - d) * 2.0)
		var hill := hz + sin(u * 7.0 + seed_i) * 0.05 + sin(u * 17.0 + seed_i * 2.0) * 0.02
		if v > hill: c = Color("#1a1210").lerp(a.darkened(0.6), clampf((v - hill) * 3.0, 0.0, 1.0))
		var n := 0.94 + _h(x * 31 + y * 977 + seed_i) * 0.08
		return c * Color(n, n, n)
	var m := StandardMaterial3D.new()
	m.albedo_texture = GX.img_tex(w, h, f)
	m.roughness = 0.7
	var fr := GX.pbr("brushed", 0xb8913e, 0.35, 1.0, 1.0)
	var frame := B.box(self, Vector3(sz.x + 0.14, sz.y + 0.14, 0.05), pos, fr, false)
	frame.rotation.y = roty
	var q := B.quad(self, sz, pos + Vector3(sin(roty), 0, cos(roty)) * 0.03, m)
	q.rotation.y = roty
	# a small picture light above, warm and dim
	var lp := pos + Vector3(sin(roty), 0, cos(roty)) * 0.25 + Vector3(0, sz.y / 2 + 0.15, 0)
	var sp := B.spot(self, lp, pos, Color(1.0, 0.85, 0.65), 1.2, 2.5, 40.0)
	sp.spot_attenuation = 1.2

func _bookshelf(pos: Vector3, width: float, roty: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = roty
	add_child(root)
	var wood := GX.pbr("wood", 0x3e2618, 0.45, 0.0, 1.5)
	var hgt := 2.25
	var dep := 0.36
	B.box(root, Vector3(width, hgt, 0.03), Vector3(0, hgt / 2, -dep / 2 + 0.015), wood, false)
	for sx: float in [-1.0, 1.0]:
		B.box(root, Vector3(0.04, hgt, dep), Vector3(sx * (width / 2 - 0.02), hgt / 2, 0), wood, true)
	var shelves := 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	var xf: Array = []
	var cols: Array = []
	var pal := [0x6a1820, 0x1f2a44, 0x2e4a2c, 0x7a5a2a, 0x3a2418, 0xc9b48a, 0x4a1c2c, 0x1a1a1a, 0x5a3a5a, 0x8a6a3a]
	for k in shelves:
		var y := 0.06 + k * (hgt - 0.1) / shelves
		B.box(root, Vector3(width - 0.06, 0.03, dep - 0.02), Vector3(0, y, 0), wood, false)
		var x := -width / 2 + 0.07
		var seed_i := int(pos.x * 100) + k * 97
		var j := 0
		while x < width / 2 - 0.12:
			var r := _h(seed_i + j)
			if k == shelves - 1 and r > 0.7: break
			var bw := 0.028 + _h(seed_i + j + 500) * 0.03
			var bh := 0.2 + _h(seed_i + j + 900) * 0.12
			var lean := 0.0
			if _h(seed_i + j + 1300) > 0.93:
				lean = 0.25
			if _h(seed_i + j + 1700) > 0.88:
				x += 0.12   # a gap, or an ornament later
				j += 1
				continue
			var t3 := Transform3D(Basis(Vector3(0, 0, 1), lean).scaled(Vector3(bw, bh, 0.2 + r * 0.06)), Vector3(x + bw / 2, y + 0.015 + bh / 2, 0.01))
			xf.append(t3)
			cols.append(B.hexc(pal[int(_h(seed_i + j + 77) * pal.size()) % pal.size()]).darkened(_h(seed_i + j + 33) * 0.3))
			x += bw + 0.004
			j += 1
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var bmat := StandardMaterial3D.new()
	bmat.vertex_color_use_as_albedo = true
	bmat.roughness = 0.75
	bmat.normal_enabled = true
	bmat.normal_texture = GX.textures("leather").nrm
	bmat.normal_scale = 0.4
	mmi.material_override = bmat
	root.add_child(mmi)
	# a few ornaments: a brass globe, a small vase
	B.sphere(root, 0.07, Vector3(width / 2 - 0.15, 0.06 + 3 * (hgt - 0.1) / shelves + 0.09, 0.02), GX.pbr("brushed", 0xc9a24a, 0.3, 1.0, 1.0), 16)
	B.cyl(root, 0.04, 0.06, 0.18, Vector3(-width / 2 + 0.16, 0.06 + 1 * (hgt - 0.1) / shelves + 0.105, 0.02), B.mat(0x1a3a4a, 0.15, 0.0), 16)

func _plant(pos: Vector3, scale_f: float, seed_i: int) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_f
	add_child(root)
	var pot := AvatarRig.lathe("pot", [Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.2, 0.3), Vector2(0.22, 0.42), Vector2(0.2, 0.44), Vector2(0.0, 0.43)], 20)
	var mi := MeshInstance3D.new()
	mi.mesh = pot
	mi.material_override = B.mat(0x1a1416, 0.25, 0.1)
	root.add_child(mi)
	B.cyl(root, 0.195, 0.195, 0.02, Vector3(0, 0.42, 0), B.mat(0x2a1a10, 1.0), 16)
	var leaf := GX.pbr("leather", 0x2e5a2a, 0.45, 0.0, 3.0)
	var leaf2 := GX.pbr("leather", 0x3e7034, 0.45, 0.0, 3.0)
	B.cyl(root, 0.018, 0.025, 1.0, Vector3(0, 0.9, 0), B.mat(0x3a2a1a, 0.8), 8)
	for k in 16:
		var a := k * 2.4 + seed_i
		var hy := 0.6 + k * 0.055
		var r := 0.12 + _h(seed_i * 31 + k) * 0.1
		var l := B.sphere(root, 0.1, Vector3(cos(a) * r, hy, sin(a) * r), leaf if k % 2 else leaf2, 10)
		l.scale = Vector3(0.75, 0.12, 1.25)
		l.rotation = Vector3(-0.5 + _h(k + seed_i) * 0.4, -a + PI / 2, 0.3)

func _floor_lamp(pos: Vector3) -> void:
	var brass := GX.pbr("brushed", 0xb8913e, 0.3, 1.0, 1.0)
	B.cyl(self, 0.17, 0.19, 0.03, pos + Vector3(0, 0.015, 0), brass, 24)
	B.cyl(self, 0.014, 0.014, 1.5, pos + Vector3(0, 0.78, 0), brass, 8)
	var shade := MeshInstance3D.new()
	shade.mesh = AvatarRig.lathe("shade", [Vector2(0.24, 0.0), Vector2(0.23, 0.02), Vector2(0.15, 0.32), Vector2(0.145, 0.34)], 24)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("#e8d6b0")
	sm.roughness = 0.9
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.emission_enabled = true
	sm.emission = Color("#ffcf8a")
	sm.emission_energy_multiplier = 0.9
	sm.backlight_enabled = true
	sm.backlight = Color(0.9, 0.7, 0.45)
	shade.material_override = sm
	shade.position = pos + Vector3(0, 1.42, 0)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	B.sphere(self, 0.05, pos + Vector3(0, 1.5, 0), B.mat(0xfff0d0, 0.5, 0.0, 4.0), 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := B.omni(self, pos + Vector3(0, 1.48, 0), Color(1.0, 0.78, 0.52), 0.9, 4.2)
	l.shadow_bias = 0.08
	shadow_lights.append(l)

func _side_table(pos: Vector3, lamp: bool) -> void:
	var wood := GX.pbr("wood", 0x4a2e1c, 0.4, 0.0, 2.0)
	B.cyl(self, 0.26, 0.26, 0.03, pos + Vector3(0, 0.56, 0), wood, 28)
	B.cyl(self, 0.03, 0.03, 0.55, pos + Vector3(0, 0.28, 0), GX.pbr("brushed", 0xb8913e, 0.3, 1.0, 1.0), 10)
	B.cyl(self, 0.16, 0.18, 0.02, pos + Vector3(0, 0.01, 0), wood, 20)
	if lamp:
		B.cyl(self, 0.05, 0.08, 0.22, pos + Vector3(0, 0.69, 0), B.mat(0x1f2a44, 0.15, 0.0), 16)
		var shade := MeshInstance3D.new()
		shade.mesh = AvatarRig.lathe("tshade", [Vector2(0.15, 0.0), Vector2(0.145, 0.015), Vector2(0.1, 0.2), Vector2(0.095, 0.21)], 20)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#efe0c0")
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.emission_enabled = true
		sm.emission = Color("#ffcf8a")
		sm.emission_energy_multiplier = 0.8
		shade.material_override = sm
		shade.position = pos + Vector3(0, 0.82, 0)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shade)
		var l := B.omni(self, pos + Vector3(0, 0.9, 0), Color(1.0, 0.78, 0.52), 0.7, 3.2)
		shadow_lights.append(l)

func _armchair(pos: Vector3, roty: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = roty
	add_child(root)
	var lea := GX.pbr("leather", 0x5a2a1c, 0.5, 0.0, 1.0)
	var lea2 := GX.pbr("leather", 0x6a3424, 0.55, 0.0, 1.0)
	B.box(root, Vector3(0.85, 0.38, 0.8), Vector3(0, 0.25, 0), lea, true)
	B.box(root, Vector3(0.66, 0.12, 0.66), Vector3(0, 0.48, 0.05), lea2)
	B.box(root, Vector3(0.85, 0.62, 0.18), Vector3(0, 0.66, -0.33), lea)
	for sx: float in [-1.0, 1.0]:
		var arm := B.box(root, Vector3(0.14, 0.26, 0.8), Vector3(sx * 0.37, 0.55, 0), lea)
		var cap := B.cyl(root, 0.075, 0.075, 0.8, Vector3(sx * 0.37, 0.68, 0), lea, 14)
		cap.rotation.x = PI / 2
	for k in 4:
		B.cyl(root, 0.025, 0.02, 0.06, Vector3((-0.36 if k % 2 == 0 else 0.36), 0.03, (-0.33 if k < 2 else 0.33)), GX.pbr("wood", 0x2a1a10, 0.4, 0.0, 1.0), 8)

func _window(pos: Vector3, w: float, h: float) -> void:
	var wood := GX.pbr("wood", 0x2a1a12, 0.45, 0.0, 1.0)
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color("#0c1424")
	pane.emission_enabled = true
	pane.emission = Color("#1c2a48")
	pane.emission_energy_multiplier = 0.6
	pane.roughness = 0.05
	pane.metallic_specular = 1.0
	B.quad(self, Vector2(w, h), pos + Vector3(0, 0, 0.01), pane)
	B.sphere(self, 0.09, pos + Vector3(w * 0.25, h * 0.28, -0.02), B.mat(0xe8e4d8, 0.5, 0.0, 2.2), 12).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx: float in [-1.0, 0.0, 1.0]:
		B.box(self, Vector3(0.05, h, 0.06), pos + Vector3(sx * w / 2, 0, 0.03), wood)
	for sy: float in [-1.0, 0.0, 1.0]:
		B.box(self, Vector3(w + 0.05, 0.05, 0.06), pos + Vector3(0, sy * h / 2, 0.03), wood)
	B.box(self, Vector3(w + 0.3, 0.05, 0.22), pos + Vector3(0, -h / 2 - 0.03, 0.1), wood)
	# heavy curtains, pleated, gathered at the sides
	var vel := GX.pbr("fabric", 0x5a0e16, 0.85, 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		for k in 5:
			var c := B.cyl(self, 0.055, 0.065, h + 0.7, pos + Vector3(side * (w / 2 + 0.05 + k * 0.075), -0.25, 0.14 + (k % 2) * 0.03), vel, 10)
			c.scale = Vector3(1.0, 1.0, 0.7)
	B.cyl(self, 0.02, 0.02, w + 1.2, pos + Vector3(0, h / 2 + 0.22, 0.16), GX.pbr("brushed", 0xb8913e, 0.3, 1.0, 1.0), 8).rotation.z = PI / 2

func _decor_living() -> void:
	# bookshelves and a curtained window on the north wall
	_bookshelf(Vector3(-6.4, 0, -5.78), 2.2, 0.0)
	_bookshelf(Vector3(-0.3, 0, -5.78), 1.8, 0.0)
	_window(Vector3(-3.3, 1.75, -5.99), 1.6, 1.4)
	# paintings: either side of the TV, one on the east wall
	_painting(Vector3(-7.96, 1.85, -3.2), PI / 2, Vector2(1.1, 0.8), 3)
	_painting(Vector3(-7.96, 1.85, 3.2), PI / 2, Vector2(1.1, 0.8), 11)
	_painting(Vector3(7.96, 1.7, -4.6), -PI / 2, Vector2(0.9, 1.2), 23)
	# armchairs across the coffee table, side tables with lamps by the couch, floor lamps in the corners
	PH.add(self, "modern_arm_chair_01", Vector3(-4.0, 0, -3.45), 0.0)
	PH.add(self, "modern_arm_chair_01", Vector3(-4.0, 0, 3.45), PI)
	B.wall(self, Vector3(0.8, 0.9, 0.8), Vector3(-4.0, 0.45, -3.55), null, false)
	B.wall(self, Vector3(0.8, 0.9, 0.8), Vector3(-4.0, 0.45, 3.55), null, false)
	_side_table(Vector3(-2.3, 0, -2.45), true)
	_side_table(Vector3(-2.3, 0, 2.45), true)
	_floor_lamp(Vector3(-7.45, 0, -4.9))
	_floor_lamp(Vector3(-7.45, 0, 4.9))
	_floor_lamp(Vector3(7.5, 0, -0.4))
	#_plant(Vector3(1.45, 0, -5.55), 1.1, 1)
	#_plant(Vector3(5.0, 0, -5.55), 1.0, 5)
	#_plant(Vector3(7.45, 0, 5.4), 1.15, 9)
	#_plant(Vector3(-7.4, 0, -2.3), 0.8, 13)
	# wall sconces along the west wall and above the bar
	for z: float in [-4.6, 4.6]:
		B.box(self, Vector3(0.04, 0.24, 0.12), Vector3(-7.97, 2.35, z), GX.pbr("brushed", 0xb8913e, 0.3, 1.0, 1.0))
		B.sphere(self, 0.06, Vector3(-7.88, 2.45, z), B.mat(0xffe6c0, 0.5, 0.0, 2.2), 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a low cabinet under the stairs side
	B.box(self, Vector3(1.6, 0.7, 0.45), Vector3(6.25, 0.35, -5.7), GX.pbr("wood", 0x3e2618, 0.4, 0.0, 1.5), true)
	B.box(self, Vector3(1.64, 0.03, 0.48), Vector3(6.25, 0.715, -5.7), GX.pbr("marble", 0x2c2426, 0.12, 0.0, 2.0))

func _build_upstairs() -> void:
	var y := 3.2
	var floor_m := GX.ph("dark_wooden_planks", 0xc8a888, 1.0, 0.4)
	var wall_m := GX.ph("plastered_wall_02", 0xa88c7c, 1.0, 0.35)
	B.box(self, Vector3(15.4, 0.2, 7.6), Vector3(3.2, y - 0.1, -14.2), floor_m, true, false)
	# corridor walls with bedroom doorways
	for x in [1.9, 4.5]:
		B.wall(self, Vector3(0.12, 3.0, 2.6), Vector3(x, y + 1.5, -11.7), wall_m)
		B.wall(self, Vector3(0.12, 3.0, 3.6), Vector3(x, y + 1.5, -16.2), wall_m)
		B.wall(self, Vector3(0.12, 0.6, 1.4), Vector3(x, y + 2.7, -13.7), wall_m)
	B.wall(self, Vector3(0.3, 3.0, 7.6), Vector3(-4.65, y + 1.5, -14.2), wall_m)
	B.wall(self, Vector3(0.3, 3.0, 7.6), Vector3(11.05, y + 1.5, -14.2), wall_m)
	B.wall(self, Vector3(6.4, 3.0, 0.3), Vector3(-1.3, y + 1.5, -10.4), wall_m)
	B.wall(self, Vector3(6.4, 3.0, 0.3), Vector3(7.7, y + 1.5, -10.4), wall_m)
	B.wall(self, Vector3(6.6, 3.0, 0.3), Vector3(-1.4, y + 1.5, -18.0), wall_m)
	B.wall(self, Vector3(6.6, 3.0, 0.3), Vector3(7.8, y + 1.5, -18.0), wall_m)
	B.wall(self, Vector3(0.7, 3.0, 0.3), Vector3(2.25, y + 1.5, -18.0), wall_m)
	B.wall(self, Vector3(0.7, 3.0, 0.3), Vector3(4.15, y + 1.5, -18.0), wall_m)
	B.wall(self, Vector3(1.2, 0.5, 0.3), Vector3(3.2, y + 2.75, -18.0), wall_m)
	# the mysterious door to the Main Hall
	var fr := B.mat(0xd6b25e, 0.3, 0.8, 0.6)
	B.box(self, Vector3(0.1, 2.5, 0.36), Vector3(2.62, y + 1.25, -18.0), fr)
	B.box(self, Vector3(0.1, 2.5, 0.36), Vector3(3.78, y + 1.25, -18.0), fr)
	B.box(self, Vector3(1.26, 0.1, 0.36), Vector3(3.2, y + 2.5, -18.0), fr)
	B.wall(self, Vector3(1.4, 3.0, 0.2), Vector3(3.2, y + 1.5, -19.6), null, false)
	door_leaf = Node3D.new()
	door_leaf.position = Vector3(2.67, y, -17.95)
	add_child(door_leaf)
	B.box(door_leaf, Vector3(1.06, 2.4, 0.08), Vector3(0.53, 1.2, 0), B.mat(0x5a0e16, 0.35, 0.2, 0.15))
	B.box(door_leaf, Vector3(0.7, 1.7, 0.02), Vector3(0.53, 1.25, 0.05), B.mat(0x7a1822, 0.3, 0.3, 0.25))
	B.sphere(door_leaf, 0.04, Vector3(0.92, 1.15, 0.07), B.mat(0xd6b25e, 0.3, 0.9), 10)
	B.omni(self, Vector3(3.2, y + 2.2, -17.3), Color(0.95, 0.25, 0.3), 1.6, 4.0)
	B.label3(self, "THE MAIN HALL", Vector3(3.2, y + 2.85, -17.82), 36, Color("#d6b25e"), false, 0.004)
	for z in [-12.0, -15.8]:
		B.omni(self, Vector3(3.2, y + 2.6, z), Color(1.0, 0.85, 0.65), 1.0, 4.5)
		B.cyl(self, 0.18, 0.18, 0.04, Vector3(3.2, y + 2.95, z), B.mat(0xffe0b0, 0.8, 0.0, 1.5), 12)
	# two bedrooms with four beds each, named for the players
	for side in [0, 1]:
		var cx := -1.35 if side == 0 else 7.75
		B.omni(self, Vector3(cx, y + 2.5, -14.2), Color(1.0, 0.84, 0.66), 1.0, 6.0)
		B.box(self, Vector3(5.6, 0.02, 4.0), Vector3(cx, y + 0.01, -14.2), GX.pbr("fabric", 0x4a1c24, 0.95, 0.0, 1.0), false, false)
		for k in 4:
			var pi: int = side * 4 + k
			var bz := -11.3 if k < 2 else -17.1
			var bx := cx - 1.4 + (k % 2) * 2.8
			var p: Dictionary = {"col": G.COL[pi], "name": G.NAMES[pi][0]}
			B.box(self, Vector3(1.0, 0.45, 2.0), Vector3(bx, y + 0.23, bz + (0.6 if k >= 2 else -0.6)), B.mat(0x2a1a14, 0.6), true)
			B.box(self, Vector3(0.95, 0.12, 1.5), Vector3(bx, y + 0.5, bz + (0.85 if k >= 2 else -0.85)), B.mat(B.hexc(p.col).darkened(0.35), 0.9), false)
			B.box(self, Vector3(0.7, 0.12, 0.35), Vector3(bx, y + 0.52, bz + (-0.15 if k >= 2 else 0.15)), B.mat(0xefe6d8, 0.9), false)
			var lb := B.label3(self, p.name, Vector3(bx, y + 1.5, bz + (-0.5 if k >= 2 else 0.5) * -1.0), 40, Color("#f2ebe0"), false, 0.004)
			lb.position.z = -10.58 if k < 2 else -17.82
			lb.rotation.y = 0 if k < 2 else 0
			if k < 2: lb.rotation.y = PI
			bed_pos[pi] = Vector3(bx, y, bz)
			if pi == 0:
				interactables.append({"kind": "bed", "pos": Vector3(bx, y, bz), "r": 1.4, "text": "E  Open your notebook"})
	interactables.append({"kind": "door", "pos": Vector3(3.2, y, -17.4), "r": 1.2, "text": "E  Enter the Main Hall"})
	# the confessional door off the landing, and two thin walls you can put an ear to at night
	B.box(self, Vector3(0.06, 2.2, 0.95), Vector3(4.43, y + 1.1, -11.7), B.mat(0x2a1014, 0.4, 0.1))
	B.label3(self, "CONFESSIONAL", Vector3(4.38, y + 2.35, -11.7), 26, Color("#d6b25e"), false, 0.004).rotation.y = -PI / 2
	B.omni(self, Vector3(4.0, y + 2.3, -11.7), Color(1.0, 0.3, 0.3), 0.5, 2.0)
	interactables.append({"kind": "booth", "pos": Vector3(4.0, y, -11.7), "r": 1.0, "text": "E  Enter the confessional"})
	interactables.append({"kind": "wall", "pos": Vector3(2.25, y, -15.6), "r": 0.9, "text": "E  Listen at the wall"})
	interactables.append({"kind": "wall", "pos": Vector3(4.15, y, -15.6), "r": 0.9, "text": "E  Listen at the wall"})

## the confessional: a small dark booth, one chair, a camera with a red light
func _build_booth() -> void:
	var wall_m := GX.ph("velour_velvet", 0x3a0c12, 1.0, 0.8)
	B.box(self, Vector3(4.0, 0.2, 4.0), CNF + Vector3(0, -0.1, 0), GX.ph("dark_wooden_planks", 0x6a4a3a, 1.0, 0.5), true, false)
	B.box(self, Vector3(4.0, 3.0, 0.2), CNF + Vector3(0, 1.5, -2.0), wall_m, true)
	B.box(self, Vector3(0.2, 3.0, 4.0), CNF + Vector3(-2.0, 1.5, 0), wall_m, true)
	B.box(self, Vector3(0.2, 3.0, 4.0), CNF + Vector3(2.0, 1.5, 0), wall_m, true)
	B.box(self, Vector3(4.0, 3.0, 0.2), CNF + Vector3(0, 1.5, 2.0), wall_m, true)
	B.box(self, Vector3(4.0, 0.2, 4.0), CNF + Vector3(0, 3.0, 0), wall_m, false)
	var ch := PH.add(self, "dining_chair_02", CNF + Vector3(0, 0, -1.1), 0.0)
	PH.fit_h(ch, 1.0)
	# camera on a tripod, facing the chair
	var cam_n := Node3D.new()
	add_child(cam_n)
	cam_n.position = CNF + Vector3(0, 0, 0.9)
	for k in 3:
		var a := k * TAU / 3.0
		var leg := B.cyl(cam_n, 0.012, 0.012, 1.3, Vector3(cos(a) * 0.18, 0.62, sin(a) * 0.18), B.mat(0x111111, 0.4, 0.6), 6)
		leg.rotation = Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25)
	B.box(cam_n, Vector3(0.22, 0.16, 0.3), Vector3(0, 1.36, 0), B.mat(0x1a1a1a, 0.4, 0.5))
	B.cyl(cam_n, 0.05, 0.05, 0.12, Vector3(0, 1.36, -0.2), B.mat(0x050505, 0.2, 0.8), 12).rotation.x = PI / 2
	B.sphere(cam_n, 0.012, Vector3(0.08, 1.46, -0.1), B.mat(0xff2020, 0.3, 0.0, 4.0), 8)
	B.spot(self, CNF + Vector3(0.9, 2.6, 0.6), CNF + Vector3(0, 1.2, -1.1), Color(1.0, 0.88, 0.75), 2.4, 6.0, 32.0)
	B.omni(self, CNF + Vector3(-1.2, 2.2, -1.6), Color(0.9, 0.3, 0.35), 0.6, 3.0)
	B.label3(self, "THE CONFESSIONAL", CNF + Vector3(0, 2.5, -1.88), 40, Color("#d6b25e"), false, 0.004)
	B.omni(self, CNF + Vector3(0, 1.8, 0.4), Color(1.0, 0.85, 0.7), 0.7, 3.5)

## the study: a small quiet room off the house with two armchairs, a low table and a lamp, for private words
func _build_study() -> void:
	var Q := QRM
	var wall_m := GX.ph("beige_wall_001", 0xc8b08c, 1.0, 0.6)
	B.box(self, Vector3(5.0, 0.2, 5.0), Q + Vector3(0, -0.1, 0), GX.ph("herringbone_parquet", 0x8a6a4a, 0.7, 0.5), true, false)
	B.box(self, Vector3(5.0, 3.0, 0.2), Q + Vector3(0, 1.5, -2.5), wall_m, true)
	B.box(self, Vector3(0.2, 3.0, 5.0), Q + Vector3(-2.5, 1.5, 0), wall_m, true)
	B.box(self, Vector3(0.2, 3.0, 5.0), Q + Vector3(2.5, 1.5, 0), wall_m, true)
	B.box(self, Vector3(5.0, 3.0, 0.2), Q + Vector3(0, 1.5, 2.5), wall_m, true)
	B.box(self, Vector3(5.0, 0.2, 5.0), Q + Vector3(0, 3.0, 0), B.mat(0x2a2018, 0.9), false)
	B.box(self, Vector3(2.6, 0.01, 1.8), Q + Vector3(0, 0.005, 0), GX.ph("quatrefoil_jacquard_fabric", 0x5a1a1e, 1.0, 0.8), false, false)
	PH.fit_h(PH.add(self, "modern_arm_chair_01", Q + Vector3(-0.95, 0, 0), PI / 2), 0.85)
	PH.fit_h(PH.add(self, "modern_arm_chair_01", Q + Vector3(0.95, 0, 0), -PI / 2), 0.85)
	PH.fit_h(PH.add(self, "modern_coffee_table_01", Q + Vector3(0, 0, 0.05), 0.0), 0.42)
	PH.add(self, "tea_set_01", Q + Vector3(0, 0.42, 0.05), 0.6)
	PH.fit_h(PH.add(self, "Shelf_01", Q + Vector3(0, 0, -2.25), 0.0), 2.0)
	PH.add(self, "book_encyclopedia_set_01", Q + Vector3(-0.3, 1.02, -2.25), 0.0)
	PH.fit_h(PH.add(self, "pachira_aquatica_01", Q + Vector3(2.0, 0, -2.0), 0.0), 1.5)
	PH.fit_h(PH.add(self, "vintage_grandfather_clock_01", Q + Vector3(-2.15, 0, -1.9), PI / 2), 2.0)
	PH.add(self, "fancy_picture_frame_01", Q + Vector3(0, 1.7, 2.38), PI)
	B.omni(self, Q + Vector3(0, 2.4, 0.2), Color(1.0, 0.86, 0.68), 2.2, 7.0, true)
	B.omni(self, Q + Vector3(-1.8, 1.6, 1.6), Color(1.0, 0.75, 0.5), 0.9, 4.5)
	B.spot(self, Q + Vector3(-0.2, 2.6, 0.9), Q + Vector3(0.95, 1.1, 0), Color(1.0, 0.9, 0.78), 3.0, 6.0, 30.0)
	B.label3(self, "THE STUDY", Q + Vector3(0, 2.55, -2.38), 36, Color("#d6b25e"), false, 0.004)

## you and the person you took aside, in the two armchairs; you look across at them
func _view_study(ch: bool) -> void:
	var p := G.by_name(study_who)
	if p.is_empty():
		return
	var a := place(p, QRM + Vector3(0.95, 0, 0), QRM + Vector3(-1, 0, 0))
	a.rig.sitting = true
	a.sub.text = "private"
	var m := G.me()
	var am := place(m, QRM + Vector3(-0.95, 0, 0), QRM + Vector3(1, 0, 0))
	am.rig.sitting = true
	am.rig.set_first_person(true)
	talk_focus = ""
	fp(QRM + Vector3(-0.85, 1.2, 0), QRM + Vector3(0.95, 1.12, 0), ch, 62.0, am.rig)
	G.S["priv"] = study_who

## "Talk privately": the two of you walk off together toward the hallway, then sit down in the study
func walk_private(name: String, cb: Callable) -> void:
	study_back = {"pos": player.global_position, "yaw": yaw, "pitch": pitch}
	if not AV.has(name) or G.AUTO or not roam:
		study_who = name
		crossfade(0.6)
		sync()
		cb.call()
		return
	var a: Dictionary = AV[name]
	var r: Person = a.rig
	var p0 := player.global_position
	var H := Vector3(3.2, p0.y, -4.6) if p0.y < 1.5 else Vector3(3.2, p0.y, -12.5)
	var dir := H - p0
	dir.y = 0
	if dir.length() < 0.5: dir = Vector3(0, 0, -1)
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP) * 0.45
	var bp0: Vector3 = a.root.global_position
	talk_focus = ""
	r.gesture("nod", 1.0)
	r.moving = true
	_face(a.root, bp0, bp0 + dir)
	yaw = atan2(-dir.x, -dir.z)
	pitch = -0.05
	var tw := create_tween().set_parallel(true)
	tw.tween_property(a.root, "global_position", p0 + side + dir * 3.1, 2.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(player, "global_position", p0 + dir * 2.2, 2.6).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func():
		r.moving = false
		study_who = name
		crossfade(0.7)
		sync()
		cb.call())

## back to the house where you were standing
func end_private() -> void:
	if study_who == "":
		return
	study_who = ""
	G.S["priv"] = ""
	crossfade(0.6)
	sync()
	if not study_back.is_empty() and roam:
		player.global_position = study_back.pos
		yaw = study_back.yaw
		pitch = study_back.pitch
		snap_cam()
	study_back = {}

func _view_booth(ch: bool) -> void:
	if conf_who != "" and conf_who != "Mark":
		var p := G.by_name(conf_who)
		if not p.is_empty():
			var a := place(p, CNF + Vector3(0, 0, -1.1), CNF + Vector3(0, 0, 2))
			a.rig.sitting = true
			a.lb.visible = false
			a.sub.text = ""
		rig(CNF + Vector3(0.05, 1.32, 0.75), CNF + Vector3(0, 1.22, -1.1), ch, 34.0)
		return
	# your own confessional: the view from the booth camera, so you see yourself on the chair under the key light
	var m := G.me()
	var am := place(m, CNF + Vector3(0, 0, -1.1), CNF + Vector3(0, 0, 2))
	am.rig.sitting = true
	am.lb.visible = false
	am.sub.text = ""
	am.rig.set_first_person(false)
	rig(CNF + Vector3(0.05, 1.32, 0.75), CNF + Vector3(0, 1.22, -1.1), ch, 34.0)

## walk the player to just outside someone's bedroom (used by the knock buttons)
func walk_near(n: String) -> void:
	if not AV.has(n) or not roam: return
	var bp: Vector3 = AV[n].root.global_position
	var to_p := bp + (Vector3(3.2, bp.y, -14.2) - bp).normalized() * 1.2
	player.global_position = to_p
	var dv := bp - to_p
	yaw = atan2(-dv.x, -dv.z)
	pitch = -0.05
	crossfade(0.5)
	snap_cam()

func set_night(on: bool) -> void:
	if on == night_on:
		return
	night_on = on
	if night_tw: night_tw.kill()
	env.adjustment_enabled = true
	night_tw = create_tween().set_parallel(true)
	var d := 0.05 if (G.AUTO and not shooting) else 2.2
	night_tw.tween_property(env, "adjustment_brightness", 0.8 if on else 1.0, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	night_tw.tween_property(env, "ambient_light_energy", 0.5 if on else 0.75, d).set_trans(Tween.TRANS_SINE)

func _build_hall() -> void:
	# Season 3 two-storey hall (SHOW_LOOK.md S3-1): dark purple-grey panel walls, thin vertical light strips, warm sconces,
	# a balcony ring, plain matte grey-purple floor, a violet table with a white edge. No red velvet, no gold, no marble.
	var y := 3.2
	var floor_m := GX.ph("carpet_floor", 0x4a4458, 0.95, 0.7)
	var wall_m := GX.ph("pad_wall", 0x6e6684, 0.9, 0.22)
	var seam := B.mat(0x1c1922, 0.85)
	var ledge := B.mat(0x25222c, 0.7, 0.2)
	var strip := B.mat(0xdfe8ff, 0.3, 0.0, 2.4, 0xcfe0ff)
	var warm := B.mat(0xffd9a0, 0.3, 0.0, 2.4, 0xffc27a)
	B.box(self, Vector3(14.4, 0.2, 14), Vector3(3.2, y - 0.1, -25), floor_m, true, false)
	B.box(self, Vector3(14.4, 7, 0.3), Vector3(3.2, y + 3.5, -32.1), wall_m, true)
	B.box(self, Vector3(0.3, 7, 14), Vector3(-4.1, y + 3.5, -25), wall_m, true)
	B.box(self, Vector3(0.3, 7, 14), Vector3(10.5, y + 3.5, -25), wall_m, true)
	# panel seams: vertical posts and two horizontal bands on the three walls
	for k in 12:
		var z := -31.3 + k * 1.2
		for x in [-3.93, 10.33]:
			B.box(self, Vector3(0.06, 6.8, 0.08), Vector3(x, y + 3.4, z), seam, false, false)
	for k in 12:
		var x2 := -3.4 + k * 1.2
		B.box(self, Vector3(0.08, 6.8, 0.06), Vector3(x2, y + 3.4, -31.93), seam, false, false)
	for hh in [1.7, 3.5, 5.3]:
		B.box(self, Vector3(0.07, 0.1, 14), Vector3(-3.93, y + hh, -25), seam, false, false)
		B.box(self, Vector3(0.07, 0.1, 14), Vector3(10.33, y + hh, -25), seam, false, false)
		B.box(self, Vector3(14.4, 0.1, 0.07), Vector3(3.2, y + hh, -31.93), seam, false, false)
	# thin vertical light strips between panels, upper storey and lower
	for k in 6:
		var zs := -30.7 + k * 2.4
		for x in [-3.9, 10.3]:
			B.box(self, Vector3(0.03, 2.6, 0.035), Vector3(x, y + 2.6, zs), strip, false, false)
			B.box(self, Vector3(0.03, 1.2, 0.035), Vector3(x, y + 5.6, zs), strip, false, false)
	# balcony ring on the two side walls: a dark ledge with a thin rail, seen from the hall floor
	for x in [-3.45, 9.85]:
		var sgn := 1.0 if x < 0 else -1.0
		# the west ledge starts where the staircase tops out (z -24), the east one runs the full wall
		var zlen := 7.8 if x < 0 else 13.6
		var zmid := -27.9 if x < 0 else -25.0
		B.box(self, Vector3(1.0, 0.18, zlen), Vector3(x, y + 3.55, zmid), ledge, true, false)
		B.box(self, Vector3(0.06, 1.1, zlen), Vector3(x + sgn * 0.48, y + 4.2, zmid), seam, true, false).visible = false
		B.box(self, Vector3(0.04, 0.04, zlen), Vector3(x + sgn * 0.48, y + 4.6, zmid), seam, false, false)
		for k in 14:
			var zp := -31.5 + k * 1.0
			if x < 0 and zp > -24.2: continue
			B.box(self, Vector3(0.03, 1.0, 0.03), Vector3(x + sgn * 0.48, y + 4.1, zp), seam, false, false)
	# black metal staircase up to the west balcony, with a thin rail, and a tall door under the big screen
	var metal := GX.ph("metal_plate", 0x2a2a30, 0.45, 0.6, 0.85)
	var rail_m := B.mat(0x15151a, 0.35, 0.8)
	for k in 18:
		var sy := 0.2 * (k + 1)
		B.box(self, Vector3(0.95, 0.05, 0.24), Vector3(-3.0, y + sy - 0.025, -20.0 - 0.22 * k), metal, false, true)
		B.box(self, Vector3(0.95, 0.2, 0.02), Vector3(-3.0, y + sy - 0.12, -20.11 - 0.22 * k), rail_m, false, true)
	# invisible ramp along the tread nosings: a capsule cannot step up 0.2 m, so the climb collides with a slope
	var ramp := B.box(self, Vector3(0.95, 0.1, 6.55), Vector3(-3.0, y + 1.48, -21.2), rail_m, true, false)
	ramp.rotation.x = atan2(3.6, 3.96)
	ramp.visible = false
	for sx in [-3.5, -2.52]:
		B.box(self, Vector3(0.05, 0.3, 4.3), Vector3(sx, y + 1.8, -22.0), rail_m, false, true).rotation.x = atan2(3.4, 4.0)
		for k in range(0, 18, 3):
			B.box(self, Vector3(0.03, 0.95, 0.03), Vector3(sx, y + 0.2 * (k + 1) + 0.5, -20.0 - 0.22 * k), rail_m, false, false)
	B.box(self, Vector3(1.5, 2.75, 0.12), Vector3(3.2, y + 1.37, -31.9), B.mat(0xd9d4e2, 0.4, 0.1), false, false)
	B.box(self, Vector3(1.3, 2.6, 0.14), Vector3(3.2, y + 1.3, -31.88), GX.ph("metal_plate", 0x1c1b22, 0.4, 0.6, 0.85), false, false)
	B.box(self, Vector3(0.05, 0.5, 0.05), Vector3(3.75, y + 1.2, -31.78), B.mat(0xc8c8d0, 0.25, 0.9), false, false)
	# warm wall sconces along the lower band
	for k in 7:
		var zc := -30.8 + k * 1.95
		for x in [-3.88, 10.28]:
			B.box(self, Vector3(0.04, 0.7, 0.06), Vector3(x, y + 1.2, zc), warm, false, false)
		B.box(self, Vector3(0.06, 0.7, 0.04), Vector3(-2.8 + k * 1.95, y + 1.2, -31.88), warm, false, false)
	B.omni(self, Vector3(-3.4, y + 1.2, -25.0), Color(1.0, 0.8, 0.6), 0.5, 5.0)
	B.omni(self, Vector3(9.8, y + 1.2, -25.0), Color(1.0, 0.8, 0.6), 0.5, 5.0)
	# the table: a white pedestal base and a violet top with a pale edge
	B.cyl(self, 0.35, 0.55, 0.72, T + Vector3(0, 0.36, 0), GX.pbr("fabric", 0xe6e2ee, 0.25, 0.0, 1.0), 32)
	B.cyl(self, 0.95, 1.05, 0.08, T + Vector3(0, 0.04, 0), GX.pbr("fabric", 0xe6e2ee, 0.22, 0.1, 1.0), 48)
	B.cyl(self, 1.45, 1.45, 0.06, Vector3(T.x, TY - 0.03, T.z), GX.pbr("fabric", 0xe9e5f0, 0.35, 0.0, 1.0), 64)
	# S3 capsule look: a deep white apron under the top and a wide flared plinth, so the table reads as one solid white body
	var wm := B.umat(0xe9e5f0, 0.28, 0.05)
	B.cyl(self, 1.38, 1.42, 0.2, Vector3(T.x, TY - 0.16, T.z), wm, 64)
	B.cyl(self, 0.9, 1.3, 0.14, T + Vector3(0, 0.15, 0), wm, 64)
	B.cyl(self, 1.3, 1.34, 0.05, T + Vector3(0, 0.025, 0), wm, 64)
	felt_mat = B.umat(0x4b3d6e, 0.42, 0.0)
	B.cyl(self, 1.40, 1.40, 0.012, Vector3(T.x, TY + 0.002, T.z), felt_mat, 64)
	var rim := B.torus(self, 1.40, 1.46, Vector3(T.x, TY + 0.004, T.z), GX.pbr("fabric", 0xe9e5f0, 0.35, 0.0, 1.0))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	B.spot(self, T + Vector3(0, 6.2, 0.4), T + Vector3(0, 0.8, 0), Color(0.92, 0.92, 1.0), 3.0, 12.0, 38.0)
	for p in [Vector3(-2.5, 5.5, -20.0), Vector3(8.9, 5.5, -20.0), Vector3(-2.5, 5.5, -30.0), Vector3(8.9, 5.5, -30.0)]:
		B.omni(self, Vector3(p.x, p.y + y - 3.2, p.z), Color(0.8, 0.8, 1.0), 0.7, 9.0)
	_screen(Vector2(6.4, 2.94), Vector3(3.2, y + 4.4, -31.9), 0.0, "hall")
	# eight chairs; the hall view moves them to the seats in use
	for k in 8:
		var c := Node3D.new()
		add_child(c)
		var m := PH.add(c, "dining_chair_02", Vector3(0, 0, -0.19), PI)
		PH.fit_h(m, 1.0)
		var chm := B.mat(0x2b2833, 0.7, 0.0)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = chm
		c.visible = false
		chairs.append(c)
	hall_info = B.label3(self, "", T + Vector3(0, 2.6, -0.2), 44, Color("#f1d48a"), true, 0.0045)
	table_props = Node3D.new()
	add_child(table_props)
	# Perfect Lie pieces: six hidden cards in a row, your six symbol tiles in front of your seat, accusation tokens
	for k in 6:
		var c := Node3D.new()
		table_props.add_child(c)
		c.position = Vector3(T.x - 0.525 + k * 0.21, TY + 0.1, T.z - 0.12)
		c.rotation.x = deg_to_rad(55)
		B.box(c, Vector3(0.17, 0.008, 0.24), Vector3.ZERO, B.mat(0x5a0e16, 0.5, 0.1))
		B.box(c, Vector3(0.15, 0.009, 0.22), Vector3(0, 0.0005, 0), B.mat(0x2a0a0f, 0.5, 0.1))
		var face := B.box(c, Vector3(0.164, 0.009, 0.234), Vector3(0, 0.001, 0), B.mat(0xf2ebe0, 0.7))
		face.visible = false
		var lb := B.label3(c, "?", Vector3(0, 0.0065, 0.0), 150, Color("#d6b25e"), false, 0.0007)
		lb.rotation.x = -PI / 2
		lb.outline_size = 0
		var num := B.label3(c, str(k + 1), Vector3(0, 0.006, 0.15), 70, Color("#cbbfa9"), false, 0.0007)
		num.rotation.x = -PI / 2
		num.outline_size = 0
		cards.append({"n": c, "face": face, "lb": lb})
	# The Gavel: the prize card on its easel in the middle, and a bid card in front of each seat
	gv_prize = _gv_card(1.3)
	for k in 8: gv_bids.append(_gv_card(0.95))
	for k in 8: gv_more.append(_gv_card(0.95))
	# your two private clue cards, face down at your place until you look at them
	clue_pair = Node3D.new()
	table_props.add_child(clue_pair)
	clue_pair.position = Vector3(T.x - 0.33, TY + 0.006, T.z + 0.72)
	for k in 2:
		var cc := Node3D.new()
		clue_pair.add_child(cc)
		cc.position = Vector3(-0.07 + k * 0.14, 0.004 * k, 0)
		cc.rotation.y = 0.08 - 0.16 * k
		B.box(cc, Vector3(0.13, 0.004, 0.19), Vector3.ZERO, B.mat(0xf2ebe0, 0.7))
		B.box(cc, Vector3(0.12, 0.004, 0.18), Vector3(0, -0.0005, 0), B.mat(0x5a0e16, 0.5, 0.1))
		var cl := B.label3(cc, "", Vector3(0, 0.0026, 0), 40, Color("#2a1418"), false, 0.0006)
		cl.rotation.x = -PI / 2
		cl.outline_size = 0
		cl.width = 180.0
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clue_lbs.append(cl)
	var rack := B.box(table_props, Vector3(1.32, 0.03, 0.08), Vector3(T.x, TY + 0.015, T.z - 0.03), GX.pbr("wood", 0x3a2216, 0.4, 0.0, 2.0))
	rack.set_meta("lie", true)
	lie_rack = rack
	for k in 6:
		var tnode := Node3D.new()
		table_props.add_child(tnode)
		tnode.position = Vector3(T.x - 0.375 + k * 0.15, TY + 0.004, T.z + 0.92)
		var base := B.box(tnode, Vector3(0.11, 0.018, 0.11), Vector3(0, 0.009, 0), B.mat(0xefe6d6, 0.55))
		var disc := B.cyl(tnode, 0.026, 0.026, 0.004, Vector3(0, 0.02, -0.015), B.umat(0xe8c25a, 0.4, 0.3, 0.3), 16)
		var lb2 := B.label3(tnode, "", Vector3(0, 0.0195, 0.028), 56, Color("#3a1418"), false, 0.0006)
		lb2.rotation.x = -PI / 2
		lb2.outline_size = 0
		var halo := B.torus(tnode, 0.075, 0.085, Vector3(0, 0.003, 0), B.mat(0xf1d48a, 0.3, 0.5, 2.0))
		halo.visible = false
		my_tiles.append({"n": tnode, "disc": disc, "lb": lb2, "halo": halo, "base": base})
	for k in 4:
		var coin := B.cyl(table_props, 0.026, 0.026, 0.006, Vector3(T.x + 0.62 + k * 0.065, TY + 0.005, T.z + 0.78), B.mat(0xd6b25e, 0.3, 0.85), 20)
		lie_tokens.append(coin)
	# Exchange pieces: value columns of chips, three lot trays, credit stacks at each seat
	for k in 5:
		var col := Node3D.new()
		table_props.add_child(col)
		col.position = Vector3(T.x - 0.5 + k * 0.25, TY + 0.003, T.z - 0.35)
		var chips: Array = []
		for j in 12:
			var ch := B.cyl(col, 0.032, 0.032, 0.008, Vector3(0, 0.004 + j * 0.0085, 0), B.mat(TOKC[k], 0.35, 0.4), 18)
			chips.append(ch)
		var lb3 := B.label3(col, "", Vector3(0, 0.003, 0.075), 64, Color("#f2ebe0"), false, 0.0007)
		lb3.rotation.x = -PI / 2
		var lb4 := B.label3(col, "", Vector3(0, 0.003, 0.12), 56, Color("#f1d48a"), false, 0.0007)
		lb4.rotation.x = -PI / 2
		chips_center.append({"n": col, "chips": chips, "lb": lb4})
	for l in 3:
		var tray := Node3D.new()
		table_props.add_child(tray)
		tray.position = Vector3(T.x - 0.5 + l * 0.5, TY + 0.003, T.z + 0.38)
		B.box(tray, Vector3(0.36, 0.012, 0.2), Vector3(0, 0.006, 0), B.mat(0x2a1a14, 0.5, 0.2))
		var sel := B.box(tray, Vector3(0.39, 0.004, 0.23), Vector3(0, 0.001, 0), B.mat(0xf1d48a, 0.3, 0.5, 1.8))
		sel.visible = false
		var tch: Array = []
		for j in 4:
			var ch2 := B.cyl(tray, 0.03, 0.03, 0.008, Vector3(-0.12 + j * 0.08, 0.016, 0), B.umat(0xd6b25e, 0.35, 0.4), 18)
			tch.append(ch2)
		var lb5 := B.label3(tray, "Lot %d" % (l + 1), Vector3(0, 0.035, 0.125), 56, Color("#f2ebe0"), false, 0.0009)
		lb5.rotation.x = -PI / 2 + 0.75
		lot_trays.append({"n": tray, "sel": sel, "chips": tch})
	for i in 8:
		var stk := Node3D.new()
		table_props.add_child(stk)
		var cs: Array = []
		for j in 12:
			cs.append(B.cyl(stk, 0.025, 0.025, 0.007, Vector3((j / 6) * 0.055, 0.0035 + (j % 6) * 0.0075, 0), B.mat(0x151012, 0.3, 0.5), 14))
		credit_stacks.append({"n": stk, "chips": cs})
	_build_courier_props()
	_hall_show()

## show-style dressing for the main hall: a hung light ring over the table, gold floor inlay with a mark for each of the eight seats,
## ceiling beams, two lit side doorways to the prep rooms and a Pieces vitrine. Static, so it adds no per-game state.
func _hall_show() -> void:
	var y := 3.2
	var dark := B.mat(0x16131b, 0.6, 0.3)
	var glow := B.mat(0xdfe8ff, 0.3, 0.0, 2.0, 0xcfe0ff)
	# hung light ring over the table (cool white), on four thin rods
	var ring := B.torus(self, 2.55, 2.6, T + Vector3(0, 5.4, 0), glow)
	ring.position.y = y + 5.4
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4.0
		B.cyl(self, 0.012, 0.012, 1.6, Vector3(T.x + cos(a) * 2.58, y + 6.2, T.z + sin(a) * 2.58), dark, 6)
	for k in 5:
		B.box(self, Vector3(14.4, 0.25, 0.3), Vector3(3.2, y + 6.85, -31.0 + k * 3.0), dark, false, false)
	# side doorways, dark with a cold light line over them
	for x in [-3.95, 10.35]:
		var dz := -25.0
		B.box(self, Vector3(0.12, 3.0, 2.0), Vector3(x, y + 1.5, dz), dark, false, false)
		B.box(self, Vector3(0.14, 2.8, 1.7), Vector3(x + (0.01 if x < 0 else -0.01), y + 1.4, dz), B.mat(0x201c28, 0.7), false, false)
		B.box(self, Vector3(0.16, 0.06, 2.1), Vector3(x + (0.02 if x < 0 else -0.02), y + 3.05, dz), glow, false, false)
	# pools of light: a warm spot over the table, cool low back lights behind the far players for a soft rim
	var pool := SpotLight3D.new()
	pool.position = Vector3(T.x, y + 5.0, T.z)
	pool.rotation.x = -PI / 2
	pool.spot_range = 9.0
	pool.spot_angle = 34.0
	pool.spot_angle_attenuation = 0.6
	pool.light_color = Color(1.0, 0.86, 0.66)
	pool.light_energy = 3.5
	pool.shadow_enabled = true
	pool.shadow_bias = 0.05
	add_child(pool)
	shadow_lights.append(pool)
	for k in 3:
		var a2 := PI * 0.5 + (k - 1) * 0.9
		var rl := SpotLight3D.new()
		rl.position = Vector3(T.x + cos(a2) * 4.6, y + 2.6, T.z + sin(a2) * 4.6)
		rl.look_at_from_position(rl.position, Vector3(T.x, y + 1.3, T.z), Vector3.UP)
		rl.spot_range = 9.0
		rl.spot_angle = 30.0
		rl.light_color = Color(0.62, 0.7, 1.0)
		rl.light_energy = 1.6
		add_child(rl)
	_hall_counter()

## in-hall Piece counter: a wall board on the back wall with one column per player, a stack of gold coins and the count under it. Refreshed from sync().
var ctr_cols: Array = []
var ctr_root: Node3D
func _hall_counter() -> void:
	# Season 3: a big wall screen in the place of the host screen (shown during play only): black slate face, gold frame lines,
	# the five prize tokens and a gold title across the top, then one gold-figure column per player.
	var y := 3.2
	var cx := 3.2
	var bz := -31.82
	var cy := y + 3.3
	ctr_root = Node3D.new()
	add_child(ctr_root)
	var gold := GX.pbr("brushed", 0xe8c26a, 0.3, 1.0, 1.0, 0.35)
	B.box(ctr_root, Vector3(6.6, 2.0, 0.1), Vector3(cx, cy, bz), B.mat(0x0e0d14, 0.5, 0.1, 0.6, 0x14121c), false, false)
	B.box(ctr_root, Vector3(6.6, 0.04, 0.12), Vector3(cx, cy + 1.0, bz), gold, false, false)
	B.box(ctr_root, Vector3(6.6, 0.04, 0.12), Vector3(cx, cy - 1.0, bz), gold, false, false)
	B.box(ctr_root, Vector3(6.2, 0.02, 0.12), Vector3(cx, cy + 0.5, bz + 0.01), gold, false, false)
	B.label3(ctr_root, tr("PIECES"), Vector3(cx + 1.2, cy + 0.74, bz + 0.07), 130, Color("#f2d48a"), false, 0.0032)
	var coin := GX.pbr("brushed", 0xe8c26a, 0.25, 1.0, 1.0, 0.3)
	for t in 5:
		var tk := PX.token(0.34)
		ctr_root.add_child(tk)
		tk.position = Vector3(cx - 2.75 + t * 0.46, cy + 0.74, bz + 0.18)
	for k in 8:
		var x := cx - 2.75 + k * 0.785
		var col := {"x": x, "coins": [], "lab": null, "n": null, "prev": -1}
		# embossed numeral: an extruded gold text mesh with a bevel-like depth, not a flat label
		var tm := TextMesh.new()
		tm.font = ThemeDB.fallback_font
		tm.font_size = 96
		tm.pixel_size = 0.0036
		tm.depth = 0.035
		tm.curve_step = 0.3
		tm.text = ""
		var nm := MeshInstance3D.new()
		nm.mesh = tm
		nm.material_override = gold
		nm.position = Vector3(x, cy - 0.5, bz + 0.09)
		ctr_root.add_child(nm)
		col.n = tm
		col.lab = B.label3(ctr_root, "", Vector3(x, cy - 0.78, bz + 0.07), 60, Color("#e8e4f0"), false, 0.0031)
		for j in 12:
			var c := PX.piece(0.44, 0.07, coin)
			ctr_root.add_child(c)
			c.position = Vector3(x, cy - 0.28 + j * 0.057, bz + 0.1 + j * 0.006)
			c.rotation.x = PI / 2
			c.visible = false
			col.coins.append(c)
		ctr_cols.append(col)

func _counter_update() -> void:
	if ctr_cols.is_empty() or G.S.is_empty(): return
	var ps: Array = G.S.players
	for k in ctr_cols.size():
		var col: Dictionary = ctr_cols[k]
		var on: bool = k < ps.size() and not ps[k].out
		col.lab.text = G.disp(ps[k]).left(5) if k < ps.size() else ""
		col.n.text = str(int(ps[k].pieces)) if on else ""
		var n: int = int(ps[k].pieces) if on else 0
		var gone: bool = k < ps.size() and not on
		col.lab.modulate = Color(0.45, 0.45, 0.45) if gone else Color(1, 1, 1)
		if gone: col.n.text = tr("OUT")
		var prev: int = int(col.prev)
		for j in col.coins.size():
			var cn: Node3D = col.coins[j]
			cn.visible = j < mini(n, col.coins.size())
			# a gained coin drops in from above and lands with a short settle
			if cn.visible and prev >= 0 and j >= prev and is_inside_tree():
				var rest: float = cn.position.y
				cn.position.y = rest + 0.9
				var tw := create_tween()
				tw.tween_interval(0.12 * float(j - prev))
				tw.tween_property(cn, "position:y", rest, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		col.prev = n

## show-style prison: a row of numbered cells along the back wall, a guard desk with a lamp, hung bare bulbs and a red floor stripe.
func _cage_show() -> void:
	var K := KGR
	var bar := GX.pbr("brushed", 0x4a3030, 0.35, 1.0, 1.0)
	var dark := B.mat(0x120a0b, 0.7)
	var warm := B.mat(0xffc890, 0.3, 0.0, 2.0)
	for k in 5:
		var cx := -6.4 + k * 3.2
		B.box(self, Vector3(2.4, 0.06, 0.06), K + Vector3(cx, 2.6, -5.9), bar, false, false)
		B.box(self, Vector3(2.4, 0.06, 0.06), K + Vector3(cx, 0.05, -5.9), bar, false, false)
		for j in 7:
			B.cyl(self, 0.018, 0.018, 2.6, K + Vector3(cx - 1.1 + j * 0.367, 1.3, -5.9), bar, 6)
		B.box(self, Vector3(2.3, 0.1, 0.5), K + Vector3(cx, 0.5, -6.1), B.mat(0x2a2022, 0.8), false, false)
		B.label3(self, str(k + 1), K + Vector3(cx, 2.95, -5.88), 64, Color("#d98a8a"), false, 0.004)
	B.box(self, Vector3(14, 0.01, 0.12), K + Vector3(0, 0.005, 4.2), B.mat(0xa3202c, 0.5, 0.0, 0.6), false, false)
	B.box(self, Vector3(1.6, 0.8, 0.7), K + Vector3(6.2, 0.4, 3.0), dark)
	B.cyl(self, 0.08, 0.1, 0.04, K + Vector3(6.2, 0.82, 3.0), B.mat(0x2a2a30, 0.4, 0.8), 12)
	B.omni(self, K + Vector3(6.2, 1.3, 3.0), Color(1.0, 0.8, 0.55), 0.7, 3.0)
	for x in [-3.0, 0.0, 3.0]:
		B.cyl(self, 0.006, 0.006, 1.6, K + Vector3(x, 6.0, 3.6), dark, 4)
		B.cyl(self, 0.06, 0.06, 0.1, K + Vector3(x, 5.15, 3.6), warm, 10)

## final stage (the cage stage is also the final room): a lit trophy plinth opposite the guard desk, a gold band and three gold banners on the back wall. Static, off the play area.
func _final_show() -> void:
	var K := KGR
	var gold := GX.pbr("brushed", 0xd6b25e, 0.3, 1.0, 1.0, 0.12)
	var glow := B.mat(0xffd98a, 0.3, 0.0, 2.2)
	var marble := GX.pbr("marble", 0x2a1418, 0.25, 0.0, 1.0)
	B.box(self, Vector3(1.0, 1.0, 1.0), K + Vector3(-6.2, 0.5, 3.0), marble)
	B.box(self, Vector3(1.1, 0.06, 1.1), K + Vector3(-6.2, 1.03, 3.0), gold, false, false)
	B.cyl(self, 0.05, 0.12, 0.3, K + Vector3(-6.2, 1.2, 3.0), gold, 12)
	B.cyl(self, 0.2, 0.06, 0.24, K + Vector3(-6.2, 1.47, 3.0), gold, 16)
	B.omni(self, K + Vector3(-6.2, 2.0, 3.0), Color(1.0, 0.86, 0.55), 0.8, 3.0)
	B.box(self, Vector3(15, 0.08, 0.04), K + Vector3(0, 4.2, -6.2), gold, false, false)
	for x in [-4.8, 0.0, 4.8]:
		B.box(self, Vector3(1.2, 1.6, 0.03), K + Vector3(x, 5.2, -6.22), B.mat(0x4a0f18, 0.7), false, false)
		B.box(self, Vector3(1.0, 0.04, 0.035), K + Vector3(x, 5.9, -6.2), glow, false, false)
		B.box(self, Vector3(1.0, 0.04, 0.035), K + Vector3(x, 4.5, -6.2), glow, false, false)

## show-style lounge: a row of hung pendant lamps down the middle and a thin gold floor border, nothing at table height.
func _lounge_show() -> void:
	var gold := GX.pbr("brushed", 0xd6b25e, 0.3, 1.0, 1.0, 0.12)
	var warm := B.mat(0xffe2b0, 0.3, 0.0, 2.0)
	var dark := B.mat(0x231518, 0.6)
	for k in 5:
		var x := -6.0 + k * 3.0
		B.cyl(self, 0.006, 0.006, 0.6, Vector3(x, 3.2, -1.0), dark, 4)
		B.cyl(self, 0.16, 0.22, 0.14, Vector3(x, 2.85, -1.0), dark, 16)
		B.cyl(self, 0.12, 0.12, 0.02, Vector3(x, 2.77, -1.0), warm, 16)
	for zc: float in [-5.6, 5.6]:
		B.box(self, Vector3(15, 0.012, 0.05), Vector3(0, 0.006, zc), gold, false, false)

func _build_courier_props() -> void:
	var lea := GX.pbr("leather", 0x3a0c12, 0.45, 0.0, 6.0)
	var gold := GX.pbr("brushed", 0xd6b25e, 0.3, 1.0, 6.0)
	var legal_m := GX.pbr("wood", 0xc89a62, 0.6, 0.0, 8.0)
	var contra_m := GX.pbr("wood", 0x3a1e16, 0.5, 0.0, 8.0)
	var band := B.mat(0xa3202c, 0.4, 0.0, 0.6)
	var coin := GX.pbr("brushed", 0xe0bc62, 0.25, 1.0, 10.0)
	for i in 8:
		var n := Node3D.new()
		table_props.add_child(n)
		B.box(n, Vector3(0.27, 0.075, 0.16), Vector3(0, 0.0375, 0), lea)
		B.box(n, Vector3(0.24, 0.004, 0.13), Vector3(0, 0.074, 0), B.mat(0x120607, 0.9))
		var lid := Node3D.new()
		lid.position = Vector3(0, 0.077, -0.08)
		n.add_child(lid)
		B.box(lid, Vector3(0.27, 0.022, 0.16), Vector3(0, 0.011, 0.08), lea)
		B.box(lid, Vector3(0.05, 0.026, 0.012), Vector3(0, 0.0, 0.162), gold)
		var stamp := B.cyl(lid, 0.035, 0.035, 0.004, Vector3(0, 0.024, 0.08), B.mat(0xd6b25e, 0.3, 0.6, 0.8), 20)
		stamp.visible = false
		var crates: Array = []
		for k in 3:
			var cn := Node3D.new()
			cn.position = Vector3(-0.08 + k * 0.08, 0.05, 0)
			n.add_child(cn)
			var lg := B.box(cn, Vector3(0.062, 0.062, 0.062), Vector3.ZERO, legal_m)
			var ct := B.box(cn, Vector3(0.062, 0.062, 0.062), Vector3.ZERO, contra_m)
			var bd := B.box(ct, Vector3(0.066, 0.014, 0.066), Vector3.ZERO, band, false, false)
			crates.append({"n": cn, "legal": lg, "contra": ct})
		var bribes: Array = []
		for k in 3:
			var bp := PX.piece(0.05, 0.007, coin)
			bp.position = Vector3(0.2, 0.004 + k * 0.0075, 0.02)
			n.add_child(bp)
			bribes.append(bp)
		var tag := B.label3(n, "", Vector3(0, 0.003, 0.12), 54, Color("#f2ebe0"), false, 0.0008)
		tag.rotation.x = -PI / 2
		n.visible = false
		cr_cases.append({"n": n, "lid": lid, "stamp": stamp, "crates": crates, "bribes": bribes, "tag": tag})
	for k in 10:
		var kind := "legal" if k < 6 else "contra"
		var sn := Node3D.new()
		table_props.add_child(sn)
		var m := B.box(sn, Vector3(0.062, 0.062, 0.062), Vector3(0, 0.031, 0), legal_m if kind == "legal" else contra_m)
		if kind == "contra":
			B.box(m, Vector3(0.066, 0.014, 0.066), Vector3.ZERO, band, false, false)
		sn.visible = false
		cr_supply.append({"n": sn, "kind": kind})
	cr_stamp = Node3D.new()
	table_props.add_child(cr_stamp)
	B.cyl(cr_stamp, 0.05, 0.055, 0.025, Vector3(0, 0.0125, 0), gold, 24)
	B.cyl(cr_stamp, 0.016, 0.02, 0.09, Vector3(0, 0.07, 0), GX.pbr("wood", 0x2a1a10, 0.4, 0.0, 8.0), 12)
	B.sphere(cr_stamp, 0.03, Vector3(0, 0.125, 0), GX.pbr("wood", 0x2a1a10, 0.4, 0.0, 8.0), 12)
	cr_stamp.visible = false
	gold_chip = coin
	black_chip = B.mat(0x151012, 0.3, 0.5)

func _build_choice() -> void:
	var C := CHR
	B.box(self, Vector3(20, 0.2, 16), C + Vector3(0, -0.1, 0), GX.ph("marble_tiles", 0x8a8a96, 0.5, 0.3), false, false)
	B.box(self, Vector3(20, 9, 0.3), C + Vector3(0, 4.5, -6.2), B.mat(0x09090c, 0.6), false)
	for d in [["blue", 0x2f7bff, -2.6], ["red", 0xff2a3a, 2.6]]:
		var c: int = d[1]
		var x: float = d[2]
		B.box(self, Vector3(2.3, 3.8, 0.35), C + Vector3(x, 1.9, -5.95), B.mat(0x111116, 0.3, 0.6))
		var pane_m := B.umat(c, 0.4, 0.0, 0.6)
		pane_m.albedo_color = B.hexc(c).darkened(0.45)
		var pane := B.quad(self, Vector2(1.7, 3.2), C + Vector3(x, 1.75, -5.76), pane_m)
		var arch := B.torus(self, 0.86, 0.96, C + Vector3(x, 3.4, -5.74), B.mat(c, 0.4, 0.0, 0.7))
		arch.rotation.x = PI / 2
		var l := B.omni(self, C + Vector3(x, 2.0, -4.6), B.hexc(c), 2.0, 7.0)
		var lb := B.label3(self, "BLUE DOOR" if d[0] == "blue" else "RED DOOR", C + Vector3(x, 4.85, -5.7), 60, Color("#7fd0ff") if d[0] == "blue" else Color("#ff6b75"), false, 0.006)
		var sub := B.label3(self, "Leave the game" if d[0] == "blue" else "The Exile Area", C + Vector3(x, 4.5, -5.7), 36, Color("#cbbfa9"), false, 0.005)
		doors[d[0]] = {"pane": pane_m, "light": l, "sub": sub, "x": x}
	B.omni(self, C + Vector3(0, 3.5, 2.0), Color(0.8, 0.78, 0.85), 0.6, 9.0)

func _build_exile() -> void:
	var E := EXR
	B.box(self, Vector3(18, 0.2, 14), E + Vector3(0, -0.1, 0), GX.ph("concrete_floor_02", 0x7a8494, 1.0, 0.3), false, false)
	B.box(self, Vector3(18, 8, 0.3), E + Vector3(0, 4, -6.2), B.mat(0x0a0e18, 0.6), false)
	for k in range(-3, 4):
		B.box(self, Vector3(0.06, 6.5, 0.06), E + Vector3(k * 2.4, 3.4, -6.0), B.mat(0x2f7bff, 0.4, 0.0, 1.0), false, false)
	B.box(self, Vector3(16, 0.05, 0.05), E + Vector3(0, 0.05, -1.0), B.mat(0x2f7bff, 0.4, 0.0, 0.6), false, false)
	for k in 4:
		var pm := B.umat(0x10182a, 0.3, 0.5, 0.0)
		pm.emission_enabled = true
		pm.emission = Color("#2f7bff")
		pm.emission_energy_multiplier = 0.25
		var p := B.box(self, Vector3(0.9, 1.9, 0.9), E + Vector3(-1.8 + k * 1.2, 0.95, -2.5), pm)
		var lb := B.label3(self, "?", E + Vector3(-1.8 + k * 1.2, 1.25, -2.03), 160, Color("#cfe4ff"), false, 0.003)
		pillars.append({"m": pm, "lb": lb})
	exile_hist = B.label3(self, "", E + Vector3(0, 4.15, -6.0), 64, Color("#cfe4ff"), false, 0.0045)
	B.label3(self, "CODE BREAK", E + Vector3(0, 5.6, -6.0), 64, Color("#7fd0ff"), false, 0.006)
	for x in [-4.0, 0.0, 4.0]:
		PH.fit_h(PH.add(self, "hanging_industrial_lamp", E + Vector3(x, 5.2, 0.5), 0.0, 1.0, false), 0.9)
		B.omni(self, E + Vector3(x, 4.4, 0.5), Color(0.85, 0.9, 1.0), 0.7, 5.0)
	PH.fit_h(PH.add(self, "wooden_crate_02", E + Vector3(-6.0, 0, -3.5), 0.4), 0.7)
	PH.fit_h(PH.add(self, "wooden_crate_02", E + Vector3(-5.3, 0, -4.2), -0.3), 0.6)
	PH.fit_h(PH.add(self, "vintage_suitcase", E + Vector3(5.6, 0, -3.8), 0.9), 0.5)
	# a steel lectern with the six symbol keys, in reach of the player
	B.box(self, Vector3(0.7, 1.0, 0.45), E + Vector3(0, 0.5, 1.45), GX.pbr("brushed", 0x5a6070, 0.3, 1.0, 1.0))
	var kp := B.box(self, Vector3(0.78, 0.04, 0.52), E + Vector3(0, 1.03, 1.47), B.mat(0x10141e, 0.3, 0.5))
	kp.rotation.x = 0.35
	for k in 7:
		var key := B.box(self, Vector3(0.08, 0.03, 0.08), E + Vector3(-0.3 + k * 0.1, 1.06, 1.47), B.mat(0x2f7bff, 0.3, 0.2, 0.6), false, false)
		key.rotation.x = 0.35
		exile_keys.append(key)
	B.omni(self, E + Vector3(0, 4.5, 1.0), Color(0.4, 0.62, 1.0), 2.0, 12.0)
	B.omni(self, E + Vector3(0, 2.0, 4.0), Color(0.8, 0.85, 1.0), 0.8, 8.0)

func _build_cage() -> void:
	var K := KGR
	B.box(self, Vector3(18, 0.2, 14), K + Vector3(0, -0.1, 0), GX.ph("brushed_concrete", 0x8a6a6a, 1.0, 0.3), false, false)
	B.box(self, Vector3(18, 9, 0.3), K + Vector3(0, 4.5, -6.4), B.mat(0x0e0809, 0.7), false)
	B.cyl(self, 3.6, 3.75, 0.25, K + Vector3(0, 0.125, 0), GX.pbr("marble", 0x2a1418, 0.25, 0.0, 1.0), 64)
	var ring := B.torus(self, 3.62, 3.72, K + Vector3(0, 0.26, 0), B.mat(0xa3202c, 0.4, 0.0, 0.5))
	ring.position.y = 0.26
	var bar_m := GX.pbr("brushed", 0x5a3a36, 0.32, 1.0, 1.0)
	for k in 32:
		var a := k / 32.0 * TAU
		if sin(a) > 0.55:
			continue
		B.cyl(self, 0.03, 0.03, 4.6, K + Vector3(cos(a) * 3.7, 2.55, sin(a) * 3.7), bar_m, 6)
	var top := B.torus(self, 3.66, 3.74, K + Vector3(0, 4.85, 0), bar_m)
	top.position.y = 4.85
	B.cyl(self, 0.55, 0.65, 1.0, K + Vector3(0, 0.75, 0), B.mat(0x2a1416, 0.4, 0.3), 24)
	B.cyl(self, 0.62, 0.62, 0.03, K + Vector3(0, 1.265, 0), B.mat(0xd6b25e, 0.3, 0.8), 32)
	for k in 32:
		var s := B.cyl(self, 0.045, 0.05, 0.035, Vector3.ZERO, B.mat(0xd6b25e, 0.3, 0.75), 14)
		stones.append(s)
	B.spot(self, K + Vector3(0, 7.5, 1.0), K + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.8), 5.5, 12.0, 38.0)
	B.omni(self, K + Vector3(0, 3.0, 4.5), Color(0.95, 0.8, 0.75), 1.5, 10.0)
	B.omni(self, K + Vector3(0, 3.2, -2.5), Color(1.0, 0.85, 0.75), 1.0, 8.0)
	for x in [-5.5, 5.5]:
		PH.fit_h(PH.add(self, "hanging_industrial_lamp", K + Vector3(x, 5.6, -2.0), 0.0, 1.0, false), 0.9)
		B.omni(self, K + Vector3(x, 4.8, -2.0), Color(1.0, 0.7, 0.6), 0.8, 5.0)
	for x in [-6.5, 6.5]:
		PH.fit_h(PH.add(self, "brass_candleholders", K + Vector3(x, 0, -5.6), 0.0), 1.2)
	B.omni(self, K + Vector3(0, 4.5, -3.5), Color(0.9, 0.2, 0.25), 1.2, 8.0)
	_screen(Vector2(4.8, 2.2), K + Vector3(0, 4.2, -6.2), 0.0, "cage")
	cage_info = B.label3(self, "", K + Vector3(0, 2.0, 0), 46, Color("#f1d48a"), true, 0.0045)

func _build_vault() -> void:
	var V := VAR
	var steel := GX.pbr("brushed", 0x6a6a74, 0.3, 1.0, 1.0)
	B.box(self, Vector3(9, 0.2, 9), V + Vector3(0, -0.1, 0), GX.ph("marble_01", 0x9a948c, 0.6, 0.4), false, false)
	B.box(self, Vector3(9, 5, 0.3), V + Vector3(0, 2.5, -4.2), GX.ph("metal_plate", 0x8a8a92, 0.8, 0.5, 0.6), false)
	B.box(self, Vector3(0.3, 5, 9), V + Vector3(-4.5, 2.5, 0), GX.ph("metal_plate", 0x8a8a92, 0.8, 0.5, 0.6), false)
	B.box(self, Vector3(0.3, 5, 9), V + Vector3(4.5, 2.5, 0), GX.ph("metal_plate", 0x8a8a92, 0.8, 0.5, 0.6), false)
	var door := B.cyl(self, 1.35, 1.35, 0.25, V + Vector3(0, 1.6, -3.95), steel, 48)
	door.rotation.x = PI / 2
	B.torus(self, 1.3, 1.42, V + Vector3(0, 1.6, -3.8), B.mat(0xd6b25e, 0.3, 0.85, 0.3)).rotation.x = PI / 2
	for k in 4:
		var dial := B.cyl(self, 0.19, 0.19, 0.1, V + Vector3(-0.72 + k * 0.48, 1.6, -3.78), B.mat(0x1a1a1e, 0.3, 0.7), 24)
		dial.rotation.x = PI / 2
		var lb := B.label3(self, "0", V + Vector3(-0.72 + k * 0.48, 1.6, -3.71), 100, Color("#f1d48a"), false, 0.002)
		vault_dials.append(lb)
	var riddle := "\n".join(G.VAULT_RIDDLE)
	var rl := B.label3(self, riddle, V + Vector3(0, 3.8, -4.02), 72, Color("#e3cd94"), false, 0.004)
	rl.font = B.font_italic
	vault_chest = B.box(self, Vector3(0.9, 0.55, 0.55), V + Vector3(2.6, 0.28, -2.8), B.umat(0x5a3a14, 0.4, 0.6, 0.0))
	vault_glow = B.omni(self, V + Vector3(2.6, 1.2, -2.4), Color(1.0, 0.8, 0.4), 0.0, 4.0)
	vault_chest.visible = false
	var chest := PH.fit_h(PH.add(self, "treasure_chest", V + Vector3(2.6, 0.0, -2.8), -0.35), 0.62)
	vault_chest.position = chest.position + Vector3(0, 0.3, 0)
	vault_chest.scale = Vector3(0.6, 0.6, 0.6)
	PH.fit_h(PH.add(self, "Shelf_01", V + Vector3(-4.1, 0, -1.6), PI / 2), 2.1)
	PH.fit_h(PH.add(self, "Shelf_01", V + Vector3(-4.1, 0, 0.6), PI / 2), 2.1)
	PH.fit_h(PH.add(self, "brass_goblets", V + Vector3(-4.05, 1.06, -1.7), 0.4), 0.2)
	PH.fit_h(PH.add(self, "brass_candleholders", V + Vector3(-4.05, 1.5, 0.5), 0.0), 0.32)
	PH.fit_h(PH.add(self, "horse_statue_01", V + Vector3(-4.05, 0.62, 0.7), PI / 2), 0.32)
	PH.fit_h(PH.add(self, "antique_ceramic_vase_01", V + Vector3(-4.05, 1.5, -1.4), 0.0), 0.34)
	PH.fit_h(PH.add(self, "wooden_crate_02", V + Vector3(3.6, 0, 0.4), 0.3), 0.6)
	PH.fit_h(PH.add(self, "wooden_crate_02", V + Vector3(3.7, 0.6, 0.45), 1.1), 0.5)
	PH.fit_h(PH.add(self, "wooden_crate_02", V + Vector3(3.4, 0, 1.4), -0.2), 0.55)
	PH.fit_h(PH.add(self, "vintage_suitcase", V + Vector3(3.6, 0, -1.2), PI / 2), 0.45)
	PH.fit_h(PH.add(self, "marble_bust_01", V + Vector3(1.6, 0, -3.7), 0.2), 0.7)
	PH.fit_h(PH.add(self, "brass_goblets", V + Vector3(2.3, 0.62, -2.6), 0.4), 0.18)
	for x in [-2.4, 2.4]:
		PH.fit_h(PH.add(self, "industrial_wall_lamp", V + Vector3(x, 2.6, -4.0), 0.0), 0.4)
		B.omni(self, V + Vector3(x, 2.5, -3.6), Color(1.0, 0.82, 0.6), 0.9, 4.0)
	PH.fit_h(PH.add(self, "hanging_industrial_lamp", V + Vector3(0, 4.2, 0.0), 0.0), 0.8)
	B.omni(self, V + Vector3(0, 3.8, 0.5), Color(0.95, 0.92, 0.88), 1.4, 9.0)
	B.omni(self, V + Vector3(0, 2.0, -2.5), Color(1.0, 0.85, 0.6), 0.8, 4.0)

## Furniture and props in the house get simple box colliders from their bounds, so you cannot walk through them.
func _auto_colliders() -> void:
	var skip := {}
	for n in door_leaf.find_children("*", "MeshInstance3D", true, false): skip[n] = true
	var made := 0
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if skip.has(mi) or mi.mesh == null: continue
		var has_body := false
		for c in mi.get_children():
			if c is StaticBody3D: has_body = true
		if has_body: continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		var c := bb.get_center()
		if c.x < -8.4 or c.x > 11.2 or c.z < -18.2 or c.z > 6.2: continue   # the house only
		var fl := 3.2 if c.z < -10.3 else 0.0
		if c.z < -6.0 and c.z > -10.4 and c.x > 1.9 and c.x < 4.5: continue  # stairwell
		var bot := bb.position.y - fl
		var top := bb.end.y - fl
		if bb.size.y < 0.3 or bot > 1.0 or top < 0.35: continue          # rugs, trims, wall art, ceilings
		if bb.size.x > 4.5 or bb.size.z > 4.5: continue                  # floors and walls have their own
		if bb.size.x < 0.06 and bb.size.z < 0.06: continue
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(maxf(bb.size.x * 0.85, 0.2), minf(top, 1.8) - maxf(bot, 0.0), maxf(bb.size.z * 0.85, 0.2))
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
		sb.global_position = Vector3(c.x, fl + (maxf(bot, 0.0) + minf(top, 1.8)) / 2.0, c.z)
		made += 1
	print("COLLIDERS ", made)

func _build_player() -> void:
	player = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.86, 0)
	player.add_child(cs)
	player.floor_snap_length = 0.45
	player.floor_max_angle = deg_to_rad(46)
	add_child(player)
	player.position = Vector3(0, 0.05, 2)

# ======================= avatars =======================
const SKIN := [0xe0b896, 0xc68e6a, 0x8d5a3e, 0xe8c4a2, 0xd2a07c, 0xb7825c, 0xf0d0b4, 0x9c6a48]
const HAIR := [0x1d1412, 0x3a2414, 0x0b0909, 0x6a4a2a, 0x1a1214, 0x2a1a10, 0xb08a54, 0x120c0c]

func avatar(p: Dictionary) -> Dictionary:
	if AV.has(p.name):
		return AV[p.name]
	var rig_n := Person.new()
	if p.human:
		player.add_child(rig_n)
	else:
		add_child(rig_n)
	var look_o := {}
	if str(p.name).begins_with("Dealer"):
		# the dealer has a look of their own: black waistcoat, white shirt and sleeves, purple tie (Season 3)
		look_o = {"g": "m", "s": 0, "t": Color(1.0, 0.94, 0.88), "h": "P_sweep", "hc": Color("#15100e"), "b": false, "sh": Color("#f4f2ee"), "jk": Color("#141316"), "vest": true,
			"p": Color("#141316"), "sc": Color("#050404"), "ti": Color("#6a3aa8"), "ls": true, "v": false, "hgt": 1.0}
	elif int(p.i) < G.NAMES.size() and str(p.name) == str(G.NAMES[int(p.i)][0]):
		# the human, and any remote human seat online, wear the look from the character editor; bots keep their own
		look_o = Looks.opts_for(int(p.i), bool(p.human))
	rig_n.build(int(p.i), B.hexc(p.col), bool(p.human), look_o)
	var root: Node3D = rig_n
	var ring := B.torus(root, 0.36, 0.42, Vector3(0, 0.03, 0), B.umat(0xd6b25e, 0.3, 0.6, 0.9))
	ring.visible = false
	# name, status and speech are drawn as 2D tags by the UI (see tags.gd); these labels only hold the text
	var lb := B.label3(root, "Mark (you)" if p.human else p.name, Vector3(0, 2.06, 0), 36, Color("#f1d48a") if p.human else Color("#f2ebe0"), true, 0.003)
	var sub := B.label3(root, "", Vector3(0, 1.95, 0), 26, Color("#cbbfa9"), true, 0.0026)
	var bub := B.label3(root, "", Vector3(0, 2.35, 0), 34, Color("#ffffff"), true, 0.0032)
	for l in [lb, sub, bub]:
		l.layers = 0
	bub.visible = false
	root.visible = false
	var bcs: CollisionShape3D = null
	if not p.human:
		# people are solid: you walk around them, not through them
		var bb := AnimatableBody3D.new()
		bb.sync_to_physics = false
		bcs = CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.26
		cap.height = 1.6
		bcs.shape = cap
		bcs.position = Vector3(0, 0.82, 0)
		bcs.disabled = true
		bb.add_child(bcs)
		root.add_child(bb)
	var a := {"root": root, "rig": rig_n, "ring": ring, "lb": lb, "sub": sub, "bub": bub, "walk": 0.0, "moving": false, "name": p.name, "col": bcs}
	AV[p.name] = a
	return a

## the editor or the lobby changed a look: drop the avatars that wear it so they are built again with the new one
func refresh_looks() -> void:
	var names := [str(G.NAMES[0][0])]
	for s in Looks.seat_looks:
		if int(s) < G.NAMES.size(): names.append(str(G.NAMES[int(s)][0]))
	for n in names:
		if AV.has(n):
			var a: Dictionary = AV[n]
			(a.root as Node3D).queue_free()
			AV.erase(n)

func place(p: Dictionary, pos: Vector3, face: Vector3) -> Dictionary:
	var a := avatar(p)
	var r: Node3D = a.root
	if p.human:
		player.global_position = pos
		r.position = Vector3.ZERO
		_face(r, pos, face)
	else:
		r.global_position = pos
		_face(r, pos, face)
	r.visible = true
	a.lb.modulate = Color("#f1d48a") if p.human else Color("#f2ebe0")
	return a

func _face(r: Node3D, pos: Vector3, face: Vector3) -> void:
	var d := face - pos
	d.y = 0
	if d.length() > 0.01:
		r.global_rotation.y = atan2(d.x, d.z)

func hide_all() -> void:
	for c in chairs: c.visible = false
	for k in AV:
		AV[k].root.visible = false
		AV[k].rig.sitting = false
		AV[k].rig.hands_on_table = false
		AV[k].rig.set_rim(0.0)
		AV[k].rig.set_first_person(false)
		AV[k].rig.look_target = null
		AV[k].ring.visible = false
		AV[k].sub.text = ""
		AV[k].bub.visible = false

func say_bubble(name: String, text: String, sec: float = 3.5) -> void:
	# no chat bubbles any more: the person says it out loud (with a small subtitle)
	if voice:
		voice.say(name, text)
		return
	if not AV.has(name):
		return
	AV[name].bub.text = text
	AV[name].bub.visible = true
	bubble_t[name] = sec
	AV[name].rig.say(minf(sec, 0.6 + text.length() * 0.055))
	speaker = name
	speaker_t = sec

## The UI draws these as 2D name tags (with overlap resolution) projected from each visible avatar's head.
func tags() -> Array:
	var out: Array = []
	var vs := get_viewport().get_visible_rect().size
	var centre := vs * Vector2(0.5, 0.45)
	var fpv := cam_mode == "fp" or roam or topdown
	# in first person a name only shows on the person you are looking at, or whoever holds the turn
	var looked := ""
	var bestd := vs.x * 0.11
	if fpv:
		for k in AV:
			var a0: Dictionary = AV[k]
			if k == "Mark" or not a0.root.is_visible_in_tree():
				continue
			var hp0: Vector3 = a0.rig.head.global_position
			if cam.is_position_behind(hp0):
				continue
			var d0 := cam.unproject_position(hp0).distance_to(centre)
			if d0 < bestd:
				bestd = d0
				looked = k
	for k in AV:
		var a: Dictionary = AV[k]
		if not a.root.is_visible_in_tree():
			continue
		if fpv and k == "Mark":
			continue
		var hp: Vector3 = a.rig.head_top()
		if cam.is_position_behind(hp):
			continue
		var sp := cam.unproject_position(hp)
		var show: bool = (not fpv) or k == looked or a.ring.visible
		# the dealers stand in the middle of the view: their tag shows only while one speaks, never just from looking
		if fpv and str(k).begins_with("Dealer") and not (voice != null and voice.speaking(k)):
			show = false
		out.append({"name": k, "text": (a.lb.text if a.lb.visible else "") if show else "", "sub": (a.sub.text if a.sub.visible else "") if (show and k == looked or not fpv) else "", "bub": "",
			"col": a.lb.modulate, "active": a.ring.visible, "speak": (mic_live if k == "Mark" else (voice != null and voice.speaking(k))), "pos": sp, "dist": cam.global_position.distance_to(hp)})
	return out


# ======================= camera =======================
func rig(pos: Vector3, look: Vector3, snap: bool = false, fov: float = 55.0) -> void:
	cam_mode = "rig"
	tgt_pos = pos
	tgt_look = look
	cam_fov = fov
	if snap:
		cam_pos = pos
		cam_look = look

func set_room(r: String) -> bool:
	if r == room:
		return false
	room = r
	room_changed.emit(ROOM_TITLES.get(r, ""))
	return true

# ======================= the view follows the state =======================
func room_for_stage(st: String) -> String:
	match st:
		"lie", "exchange", "courier", "gavel", "inside", "tally", "ledger", "recall", "pairs", "v8", "ending": return "hall"
		"sundown": return "cage"
		"final": return "hall" if (G.S.get("fin") != null and G.S.fin.phase in ["speech", "vote"]) else "final"
		"choice": return "choice"
		"exile", "ret": return "exile"
	return "vault" if vault_mode else "living"

func sync() -> void:
	if not G.S.is_empty():
		set_night(G.S.stage == "night")
	if G.S.is_empty():
		_title_view()
		return
	_counter_update()
	var st: String = G.S.stage
	if st != "house":
		vault_mode = false
	var entering := st != last_stage
	# a new match always starts at the seat view: board view (B) and cinematic pushes never carry over
	var mkey := "%s|%s|%s" % [st, str(G.S.get("m", {}).get("kind", "")) if G.S.get("m") is Dictionary else "", str(G.S.get("day", ""))]
	if mkey != match_key:
		match_key = mkey
		board_view = false
		cine = null
		cam.fov = 55.0
	var rr0 := "booth" if conf_mode else ("study" if study_who != "" else room_for_stage(st))
	var jump: bool = rr0 != room and walk == null and room != "" and not (rr0 in ["living", "upstairs"] and room in ["living", "upstairs"])
	if jump:
		crossfade()
	hide_all()
	_hide_props()
	roam = false
	topdown = false
	feed = false
	var rr := "booth" if conf_mode else ("study" if study_who != "" else room_for_stage(st))
	var ch := set_room(rr)
	match rr:
		"living": _view_living(st, entering or ch)
		"vault": _view_vault(ch)
		"hall": _view_hall(st, ch)
		"cage", "final": _view_cage(ch)
		"choice": _view_choice(ch)
		"exile": _view_exile(st, ch)
		"booth": _view_booth(ch)
		"study": _view_study(ch)
	if AV.has("Mark"):
		AV["Mark"].lb.visible = rr != "hall" and rr != "vault"
		AV["Mark"].sub.visible = rr != "hall" and rr != "vault"
	if stood and st == "v8" and rr == "hall" and not G.intro_on and G._mi() >= 0:
		roam = true
		avatar(G.me()).root.visible = false
	else:
		stood = false
	_update_screens()
	_feed_label()
	if jump:
		snap_cam()
	last_stage = st

func board_toggle() -> void:
	board_view = not board_view
	sync()

## Stand up from the match seat to walk around the hall and talk (E near a player), or sit back down.
func stand_toggle() -> void:
	if G.S.is_empty() or G.S.get("stage", "") != "v8" or walk != null or G.paused or G.intro_on: return
	var mi: int = G._mi()
	if mi < 0: return
	crossfade(0.5)
	if stood:
		stood = false
		sync()
		snap_cam()
		return
	var n: int = G.MPL().size()
	var sp := seat_pos(mi, n)
	var out := Vector3(sp.x - T.x, 0, sp.z - T.z).normalized()
	player.global_position = sp + out * 0.7 + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	var dc := T - player.global_position
	yaw = atan2(-dc.x, -dc.z)
	pitch = -0.12
	stood = true
	sync()
	cam_pos = player.global_position + Vector3(0, 1.62, 0)
	cam_look = cam_pos + Vector3(-sin(yaw), 0, -cos(yaw))

func _title_view() -> void:
	hide_all()
	_hide_props()
	set_room("living")
	var i := 0
	for p in G.NAMES:
		pass
	rig(Vector3(5.6, 2.3, 5.2), Vector3(-4.0, 1.0, -1.2), true, 60.0)
	_update_screens()

func _hide_props() -> void:
	table_props.visible = false
	for s in stones: s.visible = false
	hall_info.text = ""
	cage_info.text = ""

const GROUP_SPOTS := [Vector3(-3.4, 0, 2.2), Vector3(4.6, 0, 3.0), Vector3(-5.6, 0, -2.4), Vector3(1.2, 0, -3.6), Vector3(5.6, 0, -3.4)]
const SPOTS := [Vector3(-3.1, 0, 1.9), Vector3(4.9, 0, 1.6), Vector3(4.9, 0, 4.4), Vector3(-6.2, 0, -2.6), Vector3(1.0, 0, -4.2), Vector3(-1.1, 0, -2.0), Vector3(6.2, 0, -4.2), Vector3(-6.0, 0, 2.6)]
const SPOT_FACE := [Vector3(-4, 0, 0), Vector3(4.9, 0, 3.0), Vector3(4.9, 0, 3.0), Vector3(-4, 0, 0), Vector3(-1.1, 0, -2.0), Vector3(1.0, 0, -4.2), Vector3(0, 0, 0), Vector3(-4, 0, 0)]

func _view_living(st: String, entering: bool) -> void:
	var k := 0
	var night: bool = st == "night"
	var placed := {}
	var cf = G.S.get("conf_now")
	if st == "house" and cf != null and int(cf.d) == G.S.day and not G.by_name(cf.by).is_empty() and not G.by_name(cf.by).out:
		# the one who caught Mark out is waiting for him at the door
		var ac := place(G.by_name(cf.by), Vector3(0.0, 0, 1.0), Vector3(0, 0, 2.2))
		ac.sub.text = "confronts you"
		placed[cf.by] = true
	if st == "house" or st == "spect_house":
		# free time: they stand in their groups, facing each other
		var gs: Array = Mind.groups(G)
		for gi in gs.size():
			var c: Vector3 = GROUP_SPOTS[gi % GROUP_SPOTS.size()]
			var m: Array = gs[gi].m
			for j in m.size():
				var p0 := G.by_name(m[j])
				if p0.is_empty() or p0.out or placed.has(m[j]): continue
				var ang := TAU * j / m.size() + gi
				var pos := c + Vector3(cos(ang), 0, sin(ang)) * 0.62
				var a0 := place(p0, pos, c)
				a0.sub.text = G.label(p0) if DBG_LABELS else ""
				placed[m[j]] = true
	for p in G.S.players:
		if p.out or p.human or placed.has(p.name):
			continue
		var spot: Vector3 = SPOTS[(k + G.S.day) % SPOTS.size()]
		var fc: Vector3 = SPOT_FACE[(k + G.S.day) % SPOTS.size()]
		if night and bed_pos.has(int(p.i)):
			# at night everyone is in their bedroom, standing by their bed
			var bp: Vector3 = bed_pos[int(p.i)]
			spot = bp + Vector3(0.75, 0, 0)
			fc = Vector3(bp.x, bp.y, -14.2)
		var a := place(p, spot, fc)
		a.sub.text = (G.label(p) if DBG_LABELS else "") if not night else ("invited you" if G.S.nt != null and G.S.nt.invite == p.name else "")
		k += 1
	var m := G.me()
	if G.SPECT and entering:
		player.global_position = Vector3(0, 0.05, 2.2)
	if not m.out:
		var a2 := avatar(m)
		a2.root.visible = true
		if entering and night and bed_pos.has(0):
			player.global_position = bed_pos[0] + Vector3(0.9, 0.05, 0.9)
			var dc: Vector3 = Vector3(3.2, 0, -14.2) - player.global_position
			yaw = atan2(-dc.x, -dc.z)
			pitch = -0.08
		elif entering:
			player.global_position = Vector3(0, 0.05, 2.2)
			a2.root.rotation.y = PI
			yaw = 0.0
	roam = (not m.out or G.SPECT) and (st == "lobby" or st == "house" or st == "night" or st == "spect_house") and not freecam
	if st == "title":
		roam = false
	_update_arrows(st)
	var vo := G.vault_available()
	vault_light.light_energy = 1.4 if vo else 0.0
	vault_ring.material_override.emission_energy_multiplier = 1.6 if vo else 0.2
	if not m.out:
		avatar(m).root.visible = not roam
	if entering:
		pitch = -0.05
		cam_pos = player.global_position + Vector3(0, 1.62, 0)
		cam_look = cam_pos + Vector3(-sin(yaw), 0, -cos(yaw))

func _update_arrows(st: String) -> void:
	var key := ""
	var path: Array = []
	if st == "lobby":
		key = "door"
		path = [Vector3(0.5, 0, 1.4), Vector3(3.2, 0, -4.2), Vector3(3.2, 0, -6.0), Vector3(3.2, 3.2, -10.4), Vector3(3.2, 3.2, -17.2)]
	elif st == "house":
		if G.vault_available():
			key = "vault"
			path = [Vector3(0.5, 0, 1.4), Vector3(5.6, 0, -0.6), Vector3(7.2, 0, -2.0)]
		else:
			key = "door2"
			path = [Vector3(0.5, 0, 1.4), Vector3(3.2, 0, -4.2), Vector3(3.2, 0, -6.0), Vector3(3.2, 3.2, -10.4), Vector3(3.2, 3.2, -17.2)]
	arrows.visible = key != ""
	if key == arrow_key:
		return
	arrow_key = key
	for c in arrows.get_children():
		c.queue_free()
	var mesh := _chevron()
	for i in range(path.size() - 1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var d := a.distance_to(b)
		var n := int(d / 0.9)
		for j in n:
			var p := a.lerp(b, (j + 0.5) / n)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = arrow_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arrows.add_child(mi)
			var dir := (b - a)
			mi.position = p + Vector3(0, 0.03 + (0.06 if absf(dir.y) > 0.1 else 0.0), 0)
			mi.rotation.y = atan2(dir.x, dir.z)
			if absf(dir.y) > 0.1:
				mi.rotation.x = -atan2(dir.y, Vector2(dir.x, dir.z).length())

func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(-0.22, 0, -0.12), Vector3(0, 0, 0.16), Vector3(0.22, 0, -0.12), Vector3(0.22, 0, -0.02), Vector3(0, 0, 0.26), Vector3(-0.22, 0, -0.02)]
	var tris := [[0, 1, 5], [5, 1, 4], [1, 2, 4], [4, 2, 3]]
	for tr_ in tris:
		for idx in [tr_[0], tr_[2], tr_[1]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[idx])
	return st.commit()

func _view_vault(ch: bool) -> void:
	var V := VAR
	var m := G.me()
	var am := place(m, V + Vector3(0.0, 0, 1.8), V + Vector3(0, 0, -4))
	am.root.visible = false
	var VS = G.S.vault
	var open: bool = VS != null and (VS.state == "open" or VS.state == "taken")
	vault_glow.light_energy = 2.5 if open else 0.0
	vault_chest.material_override.emission_enabled = open
	vault_chest.material_override.emission = Color("#d6b25e")
	vault_chest.material_override.emission_energy_multiplier = 0.8
	fp(V + Vector3(0.0, 1.62, 1.8), V + Vector3(0.0, 1.75, -4.0), ch, 70.0)

func vault_dials_show(code: Array) -> void:
	for k in mini(4, code.size()):
		vault_dials[k].text = str(code[k])

func enter_vault(on: bool) -> void:
	vault_mode = on
	G.snd("door")
	if not on:
		player.global_position = Vector3(7.0, 0.05, -2.0)
	sync()
	if not on:
		yaw = -PI / 2
		cam_pos = player.global_position + Vector3(0, 1.62, 0)

func _gv_card(sz: float) -> Dictionary:
	var c := Node3D.new()
	table_props.add_child(c)
	B.box(c, Vector3(0.17, 0.008, 0.24) * Vector3(sz, 1, sz), Vector3.ZERO, B.mat(0x14202a, 0.5, 0.1))
	B.box(c, Vector3(0.15, 0.009, 0.22) * Vector3(sz, 1, sz), Vector3(0, 0.0005, 0), B.mat(0x2b3f52, 0.5, 0.2))
	var face := B.box(c, Vector3(0.164, 0.009, 0.234) * Vector3(sz, 1, sz), Vector3(0, 0.001, 0), B.mat(0xf2ebe0, 0.7))
	face.visible = false
	var lb := B.label3(c, "", Vector3(0, 0.0065, 0.0), int(110 * sz), Color("#d6b25e"), false, 0.0007)
	lb.rotation.x = -PI / 2
	lb.outline_size = 0
	var halo := B.torus(c, 0.13 * sz, 0.14 * sz, Vector3(0, 0.002, 0), B.mat(0xf1d48a, 0.3, 0.5, 2.0))
	halo.visible = false
	c.visible = false
	return {"n": c, "face": face, "lb": lb, "halo": halo}

func _gv_face(c: Dictionary, txt: String, col: Color, up: bool) -> void:
	c.face.visible = up
	c.lb.text = txt if up else ""
	c.lb.modulate = col

## The Tally: the target placard on its easel, three shared cards in the middle, your two private cards at your
## place, a stack of chips in front of every seat and the pot in the middle. A bet is carried to the pot by hand.
var tl_chip: StandardMaterial3D
var tl_logn := {}
var ex_paid := {}
var tl_top := false
func seat_pos(i: int, n: int) -> Vector3:
	var ang := PI / 2 + i * TAU / n
	return Vector3(T.x + cos(ang) * SEAT_R, T.y, T.z + sin(ang) * SEAT_R)

func active_name() -> String:
	if G.reveal_cur != null:
		return G.reveal_cur.who
	var st: String = G.S.stage
	if st == "v8" and G.S.m != null and not G.S.m.st.over and not G.v8_who.is_empty():
		return str(G.v8_who[0])
	if (st == "recall" or st == "pairs") and G.S.m != null and not G.S.m.st.over:
		return "Mark"
	if st == "lie" or st == "exchange" or st == "gavel":
		if G.S.m != null and not G.S.m.st.over:
			return "Mark"
	if (st == "sundown" or st == "final") and G.S.cg != null:
		var C: Dictionary = G.S.cg
		if C.done: return C.winner
		if C.turn != "": return C.turn
		if C.b == "": return C.a
	return ""

func _view_hall(st: String, ch: bool) -> void:
	if st == "final" and G.S.get("fin") != null:
		return _view_jury(ch)
	var act := active_name()
	if st == "ending":
		var E: Dictionary = G.ending_text()
		var W: Dictionary = G.winner() if E.fin else G.me()
		if not W.is_empty():
			# the champion (or you, when your season ends) stands in front of the table, facing the room
			var a := place(W, Vector3(T.x, T.y + 0.01, T.z + 2.35), T + Vector3(0, 0, 8))
			a.rig.sitting = false
			a.ring.visible = true
			a.sub.text = "Champion" if E.fin else ""
		var others: Array = G.S.players.filter(func(p): return p.name != W.get("name", ""))
		for i in others.size():
			var pp: Dictionary = others[i]
			var a2 := place(pp, seat_pos(i + 1, others.size() + 1), T)
			a2.sub.text = ("Out day %d" % pp.out) if pp.out else "Final"
			a2.rig.sitting = true
			var chn2: Node3D = chairs[i]
			chn2.visible = true
			chn2.global_position = seat_pos(i + 1, others.size() + 1)
			_face(chn2, chn2.global_position, T)
		rig(T + Vector3(0, 2.8, 6.2), T + Vector3(0, 1.6, 0), ch, 50.0)
		return
	var M: Dictionary = G.S.m
	var P := G.MPL()
	var n := P.size()
	for i in n:
		var p: Dictionary = P[i]
		var a3 := place(p, seat_pos(i, n), Vector3(T.x, T.y, T.z))
		a3.rig.sitting = false  # S3 show: players stand at the table, no chairs
		a3.rig.hands_on_table = not p.human and not (board_view and G.TG.has(M.kind))  # own hands stay out of the first-person view (no blob at the bottom)  # board view: keep hands out of the overhead shot
		a3.rig.table_h = TY - T.y
		a3.rig.table_d = 0.33
		if not board_view and n > 2:
			var hi := -1
			for j in n:
				if P[j].human: hi = j
			if hi >= 0 and not p.human and (i - hi + n) % n in [1, n - 1]:
				a3.rig.table_d = 0.25  # neighbours' hands stay near them, out of the corners of the seat view
		var chn: Node3D = chairs[i]
		chn.visible = false  # S3 show: players stand, no chair arms
		chn.global_position = seat_pos(i, n)
		_face(chn, seat_pos(i, n), Vector3(T.x, T.y, T.z))
		a3.ring.visible = p.name == act or (M.kind == "inside" and not M.st.over and (M.st.team as Array).has(i))
		a3.lb.modulate = Color("#f1d48a") if (p.name == act or p.human) else Color("#f2ebe0")
		a3.sub.text = _seat_info(p, i) if DBG_LABELS else ("You" if p.human else "")
		if G.reveal_cur != null and G.reveal_cur.who == p.name:
			a3.bub.text = G.reveal_cur.text
			a3.bub.visible = true
	if G.TG.has(M.kind):
		_dealer_place(n)
	table_props.visible = true
	# Season 3: every hall table top is the same violet (SHOW_LOOK.md S3-2), no green felt
	felt_mat.albedo_color = B.hexc(0x4b3d6e)
	for c in cards: c.n.visible = M.kind == "lie"
	clue_pair.visible = clue_pair.visible and M.kind == "lie"
	lie_rack.visible = M.kind == "lie"
	for c in my_tiles: c.n.visible = false
	for c in lie_tokens: c.visible = false
	for c in chips_center:
		c.n.visible = M.kind == "exchange" or M.kind == "tally"
		for ch0 in (c.n as Node3D).get_children():
			if ch0 is Label3D: ch0.visible = M.kind == "exchange"
	for c in lot_trays: c.n.visible = M.kind == "exchange" and not M.st.over
	for c in credit_stacks:
		c.n.visible = false
		for chp in c.chips: chp.material_override = black_chip
	for c in cr_cases: c.n.visible = false
	for c in cr_supply: c.n.visible = false
	gv_prize.n.visible = false
	for c in gv_bids: c.n.visible = false
	for c in gv_more: c.n.visible = false
	cr_stamp.visible = false
	for vb in v8_nodes:
		vb.n.visible = false; vb.lb.visible = false; vb.deco.visible = false
	if G.TG.has(M.kind):
		_v8_props(M, n)
	if G.reveal_cur != null:
		hall_info.text = ""
	if topdown and M.kind == "courier":
		rig(Vector3(T.x, TY + 1.55, T.z + 1.95), Vector3(T.x, TY, T.z + 0.98), ch, 56.0)
	elif board_view and G.TG.has(M.kind):
		# the board view fits the camera height to the drawn cells (small boards zoom in, wide ones stay whole)
		var ex := 0.0
		var ez := 0.0
		for vb in v8_nodes:
			if vb.n.visible:
				ex = maxf(ex, absf(vb.n.global_position.x - T.x) + vb.n.scale.x * 0.5)
				ez = maxf(ez, absf(vb.n.global_position.z - T.z) + vb.n.scale.z * 0.5)
		# the top bar and the bottom subtitle strip eat screen height, so fit to 0.42 per unit of height and shift the view down a little
		var bh := clampf(maxf((ez + 0.2) / 0.42, (ex + 0.3) / 0.8), 1.15, 4.2)
		var sz := 0.03 * bh
		rig(Vector3(T.x, TY + bh, T.z + 0.1 + sz), Vector3(T.x, TY, T.z + sz), ch, 55.0)
	elif topdown:
		rig(Vector3(T.x, TY + 1.0, T.z + 1.42), Vector3(T.x, TY, T.z + 0.5), ch, 62.0)
	else:
		var mi := -1
		for i in n:
			if P[i].human: mi = i
		if mi >= 0:
			var ma: Dictionary = AV["Mark"]
			ma.rig.set_first_person(true)
			if M.kind == "arrow":
				# booth view: eyes a little lower and nearer, tilted down so bids, lots and island are all in frame
				var se := seat_pos(mi, n)
				var inw := Vector3(T.x - se.x, 0, T.z - se.z).normalized()
				fp(se + inw * 0.2 + Vector3(0, 1.4, 0), Vector3(T.x, TY, T.z + 0.02), ch, 66.0, ma.rig)
			else:
				fp(seat_pos(mi, n) + Vector3(0, 1.25, 0), Vector3(T.x, TY + 0.2, T.z), ch, 74.0, ma.rig)
		else:
			rig(T + Vector3(0, 4.1, 4.3), T + Vector3(0, 0.55, 0.15), ch, 52.0)

func _seat_info(p: Dictionary, i: int) -> String:
	var M: Dictionary = G.S.m
	var st: Dictionary = M.st
	var q: Dictionary = st.players[i]
	var b: Array = [G.label(p)]
	if G.TG.has(M.kind):
		b.append(G.TG.E(M.kind).seat_info(st, i))
		return "  |  ".join(b)
	b.append("%d cr" % q.cr)
	var tk := 0
	for v in q.tok: tk += v
	b.append("%d tokens" % tk)
	if st.over: b.append("%.1f" % q.score)
	return "  |  ".join(b)

func _view_cage(ch: bool) -> void:
	var C = G.S.cg
	if C == null:
		return
	var K := KGR
	var act := active_name()
	var names := [C.a, C.b]
	for k in 2:
		var nm: String = names[k]
		if nm == "":
			continue
		var p := G.by_name(nm)
		var a := place(p, K + Vector3(-1.4 if k == 0 else 1.4, 0.25, 0.2), K + Vector3(0, 0.25, 0.2))
		a.ring.visible = nm == act
		var role := ""
		if C.done:
			role = "survives" if nm == C.winner else ("eliminated" if not C.final else "runner up")
			if C.final and nm == C.winner: role = "champion"
		elif C.first != "":
			role = "takes" if C.turn == nm else "blocks"
		else:
			role = ("%s  |  %d Pieces" % [G.label(p), p.pieces]) if DBG_LABELS else "%d Pieces" % p.pieces
		a.sub.text = role
		if G.reveal_cur != null and G.reveal_cur.who == nm:
			a.bub.text = G.reveal_cur.text
			a.bub.visible = true
	if C.zero.size():
		for k in C.zero.size():
			var pz := G.by_name(C.zero[k])
			var az := place(pz, K + Vector3(-1.0 + k * 2.0, 0.25, 0.4), K + Vector3(0, 0, 6))
			az.sub.text = "0 Pieces"
	var n: int = 0 if C.zero.size() else (C.stones if C.b != "" else G.stones_for(G.S.day))
	if C.final and C.b != "": n = C.stones
	for k in stones.size():
		var s: MeshInstance3D = stones[k]
		s.visible = k < n
		var ring_i := k % 12
		var layer := k / 12
		var rr := 0.18 + (ring_i % 2) * 0.17
		var ang := ring_i * TAU / 12.0 + layer * 0.26
		s.position = K + Vector3(cos(ang) * rr * (1.0 + layer * 0.35), 1.3 + 0.0, sin(ang) * rr * (1.0 + layer * 0.35))
	if C.last != null and not C.done:
		cage_info.text = ("%s went for %d. Blocked." % [C.last.taker, C.last.take]) if C.last.blocked else ("%s took %d. Block was %d." % [C.last.taker, C.last.take, C.last.block])
	elif C.done and C.winner != "":
		cage_info.text = "%s wins the season" % C.winner if C.final else "%s survives" % C.winner
	var inside: bool = C.a == "Mark" or C.b == "Mark"
	cage_info.pixel_size = 0.0022 if inside else 0.0045
	cage_info.position = KGR + Vector3(0, 2.75 if inside else 2.0, 0)
	var mk := G.me()
	if (C.a == "Mark" or C.b == "Mark") and AV.has("Mark"):
		var mx := -1.4 if C.a == "Mark" else 1.4
		AV["Mark"].rig.set_first_person(true)
		var opp: String = C.b if C.a == "Mark" else C.a
		var lk := K + Vector3(-mx, 1.55, 0.2)
		if opp != "" and AV.has(opp):
			lk = K.lerp(AV[opp].rig.head.global_position, 0.8) + Vector3(0, -0.1, 0)
		fp(K + Vector3(mx, 0.25 + 1.62, 0.2), lk, ch, 72.0)
	elif not mk.out:
		fp(K + Vector3(0.6, 1.62, 5.3), K + Vector3(0, 1.2, 0), ch, 62.0)
	else:
		feed = true
		rig(K + Vector3(0, 3.0, 6.4), K + Vector3(0, 1.1, 0), ch, 50.0)
	_cage_moment(C)

func _view_choice(ch: bool) -> void:
	var CHd = G.S.ch
	if CHd == null:
		return
	var C := CHR
	var p := G.by_name(CHd.name)
	var d: String = CHd.door
	var target := C + Vector3(0, 0, 2.2)
	if d == "blue": target = C + Vector3(-2.6, 0, -4.6)
	elif d == "red": target = C + Vector3(2.6, 0, -4.6)
	var a := place(p, C + Vector3(0, 0, 2.2) if ch else _cur_pos(p), C + Vector3(0, 0, -6))
	a.ring.visible = d == ""
	a["walk_to"] = target
	var open := G.exile_open()
	doors.blue.light.light_energy = 0.6 if d == "red" else (4.0 if d == "blue" else 2.0)
	doors.red.light.light_energy = 0.3 if not open else (0.6 if d == "blue" else (4.0 if d == "red" else 2.0))
	doors.red.pane.emission_energy_multiplier = 0.08 if not open else (0.15 if d == "blue" else 0.6)
	doors.blue.pane.emission_energy_multiplier = 0.15 if d == "red" else 0.6
	doors.red.sub.text = "The Exile Area" if open else "Closed"
	if p.human:
		a.root.visible = false
		fp(_cur_pos(p) + Vector3(0, 1.62, 0), (target if d != "" else C + Vector3(0, 0, -5.9)) + Vector3(0, 1.8, 0), ch, 70.0)
	else:
		feed = true
		rig(C + Vector3(0, 2.0, 8.0), C + Vector3(0, 1.8, -5.0), ch, 55.0)

## Physical reactions to what just happened at the table: hands reach for cards, chips, cases and stones, heads turn,
## and the big turns (a liar caught, a case opened on contraband, a bribe taken and the case opened anyway) get a
## camera push, a light shift and a sound sting.
func _react(who: String, txt: String) -> void:
	var low := txt.to_lower()
	var r: Person = AV[who].rig if AV.has(who) else null
	var ctr := Vector3(T.x, TY, T.z)
	var head := (r.head.global_position if r else ctr + Vector3(0, 0.6, 0))
	var toward := func(rr: Person, k: float) -> Vector3:
		var p := rr.global_position
		return ctr.lerp(Vector3(p.x, TY, p.z), k)
	if room == "hall":
		if low.contains("was lying"):
			cine_push(head, 2.4, 36.0, 0.22, 0.9)
			flash(Color(1.0, 0.35, 0.3), 1.2)
			G.snd("betray")
			if r: r.gesture("shock", 2.2)
			for k in AV:
				if k != who and AV[k].rig.sitting and k != "Mark":
					AV[k].rig.look_target = head
					AV[k].rig.gesture("point" if txt.contains(k) else "lean", 1.8)
		elif low.contains(" accuses "):
			var parts := txt.split(" accuses ")
			var tgt := parts[1].trim_suffix(".") if parts.size() > 1 else ""
			if AV.has(tgt):
				if r: r.look_target = AV[tgt].rig.head.global_position
				AV[tgt].rig.gesture("shock", 1.6)
			G.snd("reveal")
		elif low.contains("told the truth"):
			if r: r.gesture("nod", 1.6)
			G.snd("good")
		elif low.contains("bank clue"):
			if r: r.reach_to(toward.call(r, 0.25), "r", 1.0, func(): G.snd("card"))
		elif low.contains("swapped clues") or low.contains("made a swap"):
			if r: r.reach_to(toward.call(r, 0.45), "r", 1.0, func(): G.snd("card_slide"))
		elif low.contains("accusation token"):
			if r: r.reach_to(lie_tokens[0].global_position if lie_tokens.size() else ctr, "r", 1.0, func(): G.snd("coin"))
		elif low.contains("sealed"):
			if r: r.reach_to(toward.call(r, 0.55), "r", 0.8, func(): G.snd("chip"))
		elif low.begins_with("lot") and low.contains("won by"):
			if r:
				r.gesture("push", 1.4)
				cine_push(head, 1.5, 52.0, 0.08)
			G.snd("chips")
		elif low.contains("made a trade"):
			if r: r.reach_to(toward.call(r, 0.4), "r", 1.0, func(): G.snd("chips"))
		elif low.contains("declare"):
			var ci := _case_of(who)
			if r and ci >= 0: r.reach_to(cr_cases[ci].n.global_position, "l", 0.9, func(): G.snd("crate"))
			if low.contains("bribe"): G.snd("coin")
		elif low.contains("opens") or low.contains("takes") and low.contains("bribe"):
			var tgt2 := ""
			for k in AV:
				if k != who and (txt.contains(k + "'s") or txt.contains(k + " ")): tgt2 = k
			var ci2 := _case_of(tgt2)
			if r and ci2 >= 0: r.reach_to(cr_cases[ci2].n.global_position + Vector3(0, 0.08, 0), "r", 1.0, func(): G.snd("latch"))
			if low.contains("anyway"):
				cine_push(head, 2.6, 34.0, 0.24, 1.0)
				flash(Color(0.85, 0.1, 0.12), 1.6)
				G.snd("betray")
				if AV.has(tgt2): AV[tgt2].rig.gesture("shock", 2.0)
			elif low.contains("contraband"):
				if AV.has(tgt2) and tgt2 == "Mark":
					cine_push(head, 2.0, 40.0, 0.18, 0.6)
				elif AV.has(tgt2):
					cine_push(AV[tgt2].rig.head.global_position, 2.0, 40.0, 0.18, 0.6)
					AV[tgt2].rig.gesture("lose", 2.0)
				flash(Color(1.0, 0.45, 0.3), 1.0)
				G.snd("stamp")
			elif low.contains("all legal"):
				if AV.has(tgt2): AV[tgt2].rig.gesture("shrug", 1.6)
				G.snd("coin")
			elif low.contains("passes"):
				G.snd("coin")
		elif low.contains("lets") and low.contains("pass"):
			G.snd("stamp")
		elif low.contains("perfect lie"):
			cine_push(head, 1.8, 44.0, 0.12)
			G.snd("sting_win")
		elif low.contains("symbols correctly"):
			G.snd("tick")
	elif room == "cage" or room == "final":
		if low.contains(" took ") or low.contains("went for"):
			if r:
				var rp2 := r.global_position
				var taken := 0
				var m := RegEx.create_from_string(" took (\\d+)\\.").search(txt)
				if m: taken = int(m.get_string(1))
				var C2 = G.S.get("cg")
				if taken > 0 and C2 != null:
					# the taker scoops the stones out of the bowl and sets them down on their side
					var items: Array = []
					for k in range(int(C2.stones), mini(stones.size(), int(C2.stones) + taken)): items.append(stones[k])
					var side := signf(rp2.x - KGR.x)
					tac.grab_carry(r, items, KGR + Vector3(side * 0.62, 1.29, 0.25), 3.0)
				else:
					r.reach_to(KGR + Vector3(signf(rp2.x - KGR.x) * 0.42, 1.3, 0.15), "r", 0.9, func(): G.snd("stone"))
			if low.contains("nothing taken"):
				G.snd("bad")
		elif low.contains("into the cage"):
			cine_push(head, 1.8, 44.0, 0.15)
			G.snd("door_close")

func _case_of(name: String) -> int:
	if G.S.get("m") == null or name == "":
		return -1
	var P := G.MPL()
	for i in P.size():
		if P[i].name == name and i < cr_cases.size():
			return i
	return -1

func _feed_label() -> void:
	if feed_ui == null:
		feed_ui = CanvasLayer.new()
		feed_ui.layer = 1
		add_child(feed_ui)
		feed_lb = Label.new()
		feed_lb.text = "LIVE FEED"
		feed_lb.position = Vector2(330, 74)
		feed_lb.add_theme_color_override("font_color", Color("#ff6b6b"))
		feed_lb.add_theme_font_size_override("font_size", 15)
		if B.font_ui: feed_lb.add_theme_font_override("font", B.font_ui)
		feed_ui.add_child(feed_lb)
	feed_lb.visible = feed
	feed_lb.text = "LIVE FEED  |  %s" % ROOM_TITLES.get(room, "").to_upper()

## Big moments in the cage: the loser sinks, the survivor rises, the camera leans in and time slows for a beat.
func _cage_moment(C: Dictionary) -> void:
	if not C.done or C.winner == "":
		return
	var key := "cage%d%s%s" % [G.S.day, C.a, C.b]
	if moments.has(key):
		return
	moments[key] = true
	var loser: String = C.b if C.winner == C.a else C.a
	if AV.has(loser):
		AV[loser].rig.gesture("lose", 4.0)
		if loser != "Mark":
			cine_push(AV[loser].rig.head.global_position, 2.6, 34.0, 0.2, 1.1)
	if AV.has(C.winner) and C.winner != "Mark":
		AV[C.winner].rig.gesture("win" if C.final else "nod", 2.5)
	G.snd("sting_elim" if not C.final else "sting_win")
	flash(Color(0.9, 0.2, 0.2) if not C.final else Color(1.0, 0.85, 0.5), 1.4)

## A light shift for reveals: the key light warms or chills for a moment.
func flash(col: Color, sec: float) -> void:
	if env == null:
		return
	var tw := create_tween()
	var base: float = env.adjustment_saturation if env.adjustment_enabled else 1.0
	env.adjustment_enabled = true
	tw.tween_property(env, "adjustment_saturation", 0.35, 0.18)
	tw.tween_property(env, "adjustment_saturation", base, sec)
	if sun:
		var bc := sun.light_color
		var tw2 := create_tween()
		tw2.tween_property(sun, "light_color", col, 0.15)
		tw2.tween_property(sun, "light_color", bc, sec)

## Mark's hand presses the four digit keys on the lectern in turn, then the pillars answer with a light shift.
func _press_keys(r: Person, g: Array, f: Array) -> void:
	var seq: Array = g.duplicate()
	var step := func(self_ref: Callable) -> void:
		if seq.is_empty():
			if f[0] == G.CLEN:
				flash(Color(0.5, 0.8, 1.0), 1.0)
				G.snd("sting_win")
				cine_push(EXR + Vector3(0, 1.3, -2.5), 1.6, 50.0, 0.2)
			else:
				G.snd("reveal")
			return
		var d: int = int(seq.pop_front()) - 1
		var key: Node3D = exile_keys[clampi(d, 0, exile_keys.size() - 1)]
		r.reach_to(key.global_position + Vector3(0, 0.03, 0), "r", 0.45, func():
			G.snd("click")
			var tw := create_tween()
			tw.tween_property(key, "position:y", key.position.y - 0.012, 0.06)
			tw.tween_property(key, "position:y", key.position.y, 0.12)
			self_ref.call(self_ref))
	step.call(step)

func _cur_pos(p: Dictionary) -> Vector3:
	var a := avatar(p)
	return player.global_position if p.human else a.root.global_position

func _view_exile(st: String, ch: bool) -> void:
	var E := EXR
	if st == "exile":
		var X: Dictionary = G.S.xg
		var me := place(G.me(), E + Vector3(0, 0, 2.0), E + Vector3(0, 0, -2.5))
		me.rig.set_first_person(true)
		if X.hist.size() > exile_n and exile_n >= 0:
			_press_keys(me.rig, X.hist[X.hist.size() - 1].g, X.hist[X.hist.size() - 1].f)
		exile_n = X.hist.size()
		for k in pillars.size():
			var pl: Dictionary = pillars[k]
			pl.lb.text = str(X.code[k]) if X.done else "?"
			pl.m.emission_energy_multiplier = 1.1 if X.done else 0.25
		var lines: Array = []
		for i in X.hist.size():
			var h: Dictionary = X.hist[i]
			lines.append("%d.   %d %d %d %d    %d placed  %d misplaced" % [i + 1, h.g[0], h.g[1], h.g[2], h.g[3], h.f[0], h.f[1]])
		exile_hist.text = "\n".join(lines) if lines.size() else "No guesses yet."
		var k2 := 0
		for p in G.exile_pool():
			if p.human: continue
			var a := place(p, E + Vector3(-4.6 + k2 * 1.0, 0, 0.2 - k2 * 0.3), E + Vector3(0, 0, -2))
			var ex: Dictionary = G.S.exl[p.name]
			a.sub.text = "avg %.1f" % G.ex_avg(ex)
			k2 += 1
	else:
		exile_n = -1
		var R = G.S.ret
		if R != null:
			var p2 := G.by_name(R.name)
			var a2 := place(p2, E + Vector3(0, 0, 0.8), E + Vector3(0, 0, 6))
			a2.ring.visible = true
			a2.sub.text = "returns"
			if p2.human:
				a2.root.visible = false
		for pl in pillars:
			pl.lb.text = ""
			pl.m.emission_energy_multiplier = 0.6
		exile_hist.text = "The Exile Area closes."
	if st == "exile":
		fp(E + Vector3(0, 1.62, 2.0), E + Vector3(0, 0.95, -2.5), ch, 72.0)
	elif G.S.ret != null and G.S.ret.name == "Mark":
		fp(E + Vector3(0, 1.62, 2.4), E + Vector3(0, 1.9, -3.0), ch, 68.0)
	else:
		feed = true
		rig(E + Vector3(0, 3.1, 8.6), E + Vector3(0, 2.5, -3.0), ch, 58.0)

func _update_screens() -> void:
	var gk := "lobby"
	if not G.S.is_empty():
		var st: String = G.S.stage
		match st:
			"lie": gk = "lie"
			"exchange": gk = "exchange"
			"gavel": gk = "gavel"
			"inside": gk = "inside"
			"tally": gk = "tally"
			"ledger", "recall", "pairs": gk = st
			"v8": gk = "v8"
			"courier": gk = "courier"
			"house": gk = "vault" if vault_mode else "house"
			"final" when G.S.cg == null: gk = "jury"
			"spect_house": gk = "house"
			"sundown", "final": gk = "cage"
			"exile", "ret": gk = "exile"
			"choice": gk = "choice"
	guide.set_kind(gk)
	var speaking := G.host_cur != ""
	# in a v8 match the hall wall screen would sit behind the seated players, so it stays off during play
	var play: bool = not G.S.is_empty() and G.S.stage == "v8" and not G.intro_on
	if ctr_root != null: ctr_root.visible = play
	for s in screens:
		if s.where == "hall":
			s.mi.visible = not play
			s.fr.visible = not play
		var tex: Texture2D = host_tex if (speaking or s.where == "tv") else guide_tex
		if s.where == "tv" and not speaking and gk != "lobby" and gk != "house":
			tex = host_tex
		if s.mat.albedo_texture != tex:
			s.mat.albedo_texture = tex

var moment_on := false
func _on_host(_text: String) -> void:
	focus_cancel = ""
	_update_screens()
	# the moment of the day: the host's line plays over that player's face, then back to the house
	var mw: String = str(G.S.get("nt", {}).get("mw", "")) if G.S.get("stage", "") == "night" and G.S.get("nt") != null else ""
	if _text.begins_with("The moment of the day") and mw != "" and AV.has(mw):
		moment_on = true
		conf_mode = true
		conf_who = mw
		crossfade(0.6)
		sync()
	elif moment_on:
		moment_on = false
		conf_mode = false
		conf_who = ""
		crossfade(0.6)
		sync()

# ======================= walking up to the Main Hall =======================
func walk_to_hall(cb: Callable) -> void:
	if G.AUTO:
		cb.call()
		return
	var p := player.global_position
	var pts: Array = []
	var eye := 1.62
	if p.y < 1.5:
		pts = [p + Vector3(0, eye, 0), Vector3(3.2, eye, -4.6), Vector3(3.2, eye, -6.1), Vector3(3.2, 3.2 + eye, -10.6), Vector3(3.2, 3.2 + eye, -16.8), Vector3(3.2, 3.2 + eye, -18.6), Vector3(3.2, 3.2 + eye, -21.0)]
	else:
		pts = [p + Vector3(0, eye, 0), Vector3(3.2, 3.2 + eye, -15.0), Vector3(3.2, 3.2 + eye, -18.6), Vector3(3.2, 3.2 + eye, -21.0)]
	pts.append(seat_pos(0, maxi(2, G.MPL().size() if G.S.get("m") != null else 8)) + Vector3(0, 1.25, 0))
	var dist := 0.0
	for i in range(pts.size() - 1):
		dist += pts[i].distance_to(pts[i + 1])
	walk = {"pts": pts, "t": 0.0, "dur": clampf(dist / 2.6, 3.5, 8.0)}
	walk_cb = cb
	roam = false
	avatar(G.me()).root.visible = false
	cam_pos = pts[0]
	cam_look = pts[1]

func _crom(P: Array, i: int, u: float) -> Vector3:
	var p0: Vector3 = P[maxi(0, i - 1)]
	var p1: Vector3 = P[i]
	var p2: Vector3 = P[mini(P.size() - 1, i + 1)]
	var p3: Vector3 = P[mini(P.size() - 1, i + 2)]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)

func skip_walk() -> void:
	if walk != null and walk.t < 0.95:
		crossfade(0.6)
		walk.t = 1.0

func _step_walk(delta: float) -> void:
	walk.t += delta / walk.dur
	var k := minf(1.0, walk.t)
	# eased progress along a Catmull-Rom path, sampled by arc length: no corners, no speed jumps
	var e := k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	if not walk.has("samp"):
		var sp: Array = []
		var acc: Array = [0.0]
		var P: Array = walk.pts
		for i in range(P.size() - 1):
			for j in 12:
				sp.append(_crom(P, i, j / 12.0))
		sp.append(P[P.size() - 1])
		for i in range(1, sp.size()):
			acc.append(acc[i - 1] + (sp[i] as Vector3).distance_to(sp[i - 1]))
		walk["samp"] = sp
		walk["acc"] = acc
	var S: Array = walk.samp
	var A: Array = walk.acc
	var want: float = e * A[A.size() - 1]
	var lo := 0
	while lo < A.size() - 2 and A[lo + 1] < want:
		lo += 1
	var seg: float = maxf(0.0001, A[lo + 1] - A[lo])
	cam_pos = (S[lo] as Vector3).lerp(S[lo + 1], clampf((want - A[lo]) / seg, 0.0, 1.0))
	cam_pos.y += sin(walk.t * walk.dur * 7.5) * 0.008 * sin(k * PI)
	var ahead_i := mini(S.size() - 1, lo + 10)
	var ahead: Vector3 = S[ahead_i]
	if k > 0.85:
		ahead = ahead.lerp(T + Vector3(0, 0.6, 0), (k - 0.85) / 0.15)
	var r2 := _sd(cam_look, ahead + Vector3(0, -0.1, 0), look_vel, 0.45, delta)
	cam_look = r2[0]; look_vel = r2[1]
	cam_vel = Vector3.ZERO
	var dz := cam_pos.z
	if dz < -15.5 and not walk.get("door", false):
		walk["door"] = true
		G.snd("door")
	door_leaf.rotation.y = clampf((-15.5 - dz) / 2.0, 0.0, 1.0) * -1.6 if dz < -15.5 else 0.0
	if cam_pos.z < -18.2 and room != "hall":
		set_room("hall")
	if k >= 1.0:
		walk = null
		door_leaf.rotation.y = 0
		var cb := walk_cb
		walk_cb = Callable()
		if cb.is_valid():
			cb.call()
		sync()

# ======================= per-frame =======================
var warming := false
## Shader and pipeline warm-up behind the loading card: the camera visits every room once with the match props
## out, so the first real visit to a room never stalls on compiling materials.
func warmup() -> void:
	warming = true
	var tp_vis := table_props.visible
	table_props.visible = true
	for c in cards: c.face.visible = true
	for s2 in stones: s2.visible = true
	var spots := [[LIV + Vector3(0, 1.6, 5), LIV], [T + Vector3(0, 0.8, 2.6), T], [T + Vector3(0, 1.4, -3), T + Vector3(0, 0, 3)],
		[CHR + Vector3(0, 1.6, 5), CHR], [EXR + Vector3(0, 1.6, 4), EXR], [KGR + Vector3(0, 2.2, 4), KGR], [VAR + Vector3(0, 1.6, 4), VAR]]
	for sp in spots:
		cam.global_position = sp[0]
		cam.look_at(sp[1] + Vector3(0, 1.0, 0))
		for f in 3: await get_tree().process_frame
	for c in cards: c.face.visible = false
	for s2 in stones: s2.visible = false
	table_props.visible = tp_vis
	warming = false

func _process(delta: float) -> void:
	t += delta
	_place_wall_board()
	if warming:
		return
	_quality(delta)
	for k in bubble_t.keys():
		bubble_t[k] -= delta
		if bubble_t[k] <= 0:
			bubble_t.erase(k)
			if AV.has(k): AV[k].bub.visible = false
	_slowmo_tick()
	look_idle += delta
	# mouse look is always on: walking captures the cursor (hold Alt or press Esc to free it); seated, the view follows the cursor
	var alt := Input.is_key_pressed(KEY_ALT)
	var cap_ok: bool = (roam or freecam) and not G.paused and walk == null and not cursor_free and not alt and not cursor_need and not shooting and not no_mouse and DisplayServer.get_name() != "headless"
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not cap_ok:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif cap_ok and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_window().has_focus():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var want_m := Vector2.ZERO
	if cam_mode == "fp" and not roam and not G.paused and not shooting and not no_mouse and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and get_viewport().gui_get_hovered_control() == null:
		var vs := get_viewport().get_visible_rect().size
		var mp := get_viewport().get_mouse_position()
		if Rect2(Vector2.ZERO, vs).has_point(mp):
			var o := (mp / vs - Vector2(0.5, 0.5)) * 2.0
			o = o.sign() * (o.abs() - Vector2(0.18, 0.22)).max(Vector2.ZERO) / Vector2(0.82, 0.78)
			want_m = Vector2(-o.x * 0.5, -o.y * 0.28) * sens
			if mp.distance_to(last_mp) > 3.0 and want_m.length() > 0.01: look_idle = 0.0
			last_mp = mp
	mouse_off = mouse_off.lerp(want_m, 1.0 - pow(0.02, delta))
	if cam_mode == "fp" and not roam and not G.paused and not _typing():
		var kx := 0.0
		var ky := 0.0
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_Q): kx += 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_E): kx -= 1.0
		if Input.is_key_pressed(KEY_UP): ky += 1.0
		if Input.is_key_pressed(KEY_DOWN): ky -= 1.0
		if kx != 0.0 or ky != 0.0:
			look_off.x += kx * delta * 1.4
			look_off.y = clampf(look_off.y + ky * delta * 1.0, -1.0, 1.0)
			look_idle = 0.0
	if freecam:
		_free_cam(delta)
	elif walk != null:
		_step_walk(delta)
	elif roam:
		_roam_cam(delta)
	elif cam_mode == "fp":
		_fp_cam(delta)
	else:
		var r1 := _sd(cam_pos, tgt_pos, cam_vel, 0.75, delta)
		cam_pos = r1[0]; cam_vel = r1[1]
		var r2 := _sd(cam_look, tgt_look, look_vel, 0.6, delta)
		cam_look = r2[0]; look_vel = r2[1]
	# during a v8 match the seat camera never gets pushed in on a head or the table (the player must always see the board)
	if cine != null and G.S.get("stage", "") == "v8" and not G.intro_on:
		cine = null
	var fov_w := cam_fov if not roam else 74.0
	var cp := cam_pos
	var cl := cam_look
	if cine != null:
		cine.t += delta / maxf(0.05, Engine.time_scale)
		var ck: float = clampf(cine.t / cine.dur, 0.0, 1.0)
		var e := sin(ck * PI)
		e = e * e * (3.0 - 2.0 * e)
		var tp: Vector3 = cine.target
		cl = cl.lerp(tp, minf(1.0, e * 1.6))
		cp = cp.lerp(tp, e * cine.push)
		fov_w = lerpf(fov_w, cine.fov, e)
		if ck >= 1.0:
			cine = null
	cam.fov = lerpf(cam.fov, fov_w, 1.0 - pow(0.02, delta))
	# a small physical nudge when something heavy lands: damped spring, never a jolt
	var rdt := minf(delta / maxf(0.05, Engine.time_scale), 0.05)
	kick_vel += (-kick_off * 260.0 - kick_vel * 22.0) * rdt
	kick_off += kick_vel * rdt
	cp += kick_off
	cl += kick_off * 0.5
	cam.global_position = cp
	if not cp.is_equal_approx(cl):
		cam.look_at(cl)
	# pulse rings, arrows, glows
	for k in AV:
		var a: Dictionary = AV[k]
		if a.ring.visible:
			var sc := 1.0 + 0.1 * sin(t * 4.0)
			a.ring.scale = Vector3(sc, 1, sc)
		_anim_legs(a, delta)
	if not G.S.is_empty():
		_looks(delta)
	if arrows.visible:
		arrow_mat.emission_energy_multiplier = 1.0 + 0.8 * maxf(0.0, sin(t * 3.0))
	if vault_light.light_energy > 0:
		vault_ring.material_override.emission_energy_multiplier = 1.2 + 0.6 * sin(t * 2.5)
	# choice room walk to the chosen door
	if room == "choice" and G.S.get("ch") != null:
		var p := G.by_name(G.S.ch.name)
		var a2 := avatar(p)
		if a2.has("walk_to"):
			var node: Node3D = player if p.human else a2.root
			var dst: Vector3 = a2.walk_to
			var d := dst - node.global_position
			d.y = 0
			if d.length() > 0.05:
				node.global_position += d.normalized() * minf(d.length(), delta * 1.6)
				a2.moving = true
				_face(a2.root, node.global_position, dst)
				if p.human:
					bob_t += delta * 1.6 * 2.1
			else:
				a2.moving = false
			if p.human and cam_mode == "fp":
				fp_eye = node.global_position + Vector3(0, 1.62 + absf(cos(bob_t)) * 0.01, 0)
				fp_look = dst + Vector3(0, 1.8, -1.5)
	_overhear_tick(delta)
	if roam:
		_roam_interact()
		_host_focus(delta)
	elif cur_int != null:
		cur_int = null
		prompt.emit("")

func _anim_legs(a: Dictionary, delta: float) -> void:
	var r: Person = a.rig
	if voice:
		var lv: float = voice.level(a.get("name", ""))
		r.jaw = lerpf(r.jaw, lv, 1.0 - pow(0.0005, delta))
		if lv > 0.02:
			var mshape: Array = voice.mouth(a.get("name", ""))
			if not mshape.is_empty():
				r.set_viseme(mshape[0], mshape[1], 0.18)
	r.moving = a.moving
	r.update(delta)

## Heads turn toward whoever is speaking: the revealed turn's player, a talking bot, or the table centre.
func _looks(delta: float) -> void:
	speaker_t -= delta
	var who := ""
	if not G.S.is_empty() and G.reveal_cur != null:
		who = str(G.reveal_cur.who)
		var key := who + str(G.reveal_cur.text)
		if key != last_reveal and not AV.has(who):
			last_reveal = key
			_react(who, str(G.reveal_cur.text))
		if key != last_reveal and AV.has(who):
			last_reveal = key
			var txt: String = G.reveal_cur.text
			_react(who, txt)
			AV[who].rig.say(clampf(txt.length() * 0.05, 1.0, 3.0))
			var g := "open"
			if txt.contains("opens") or txt.contains("accuse") or txt.contains("caught") or txt.contains("challenge"): g = "point"
			elif txt.contains("pass") or txt.contains("nothing"): g = "shrug"
			elif txt.contains("bribe"): g = "open"
			elif txt.contains("declares") or txt.contains("says"): g = ["open", "nod", "fold"][txt.length() % 3]
			AV[who].rig.gesture(g, 1.8)
	elif speaker_t > 0.0:
		who = speaker
	var focus = null
	if who != "" and AV.has(who) and AV[who].root.is_visible_in_tree():
		focus = AV[who].rig.head.global_position
	speaker_focus = focus if who != "Mark" else null
	for k in AV:
		var a: Dictionary = AV[k]
		if not a.root.is_visible_in_tree():
			continue
		var r: Person = a.rig
		if focus != null and k != who:
			r.look_target = focus
		elif k == who and room == "hall":
			r.look_target = Vector3(T.x, TY + 0.1, T.z)
		elif roam and k != "Mark" and player.global_position.distance_to(a.root.global_position) < 3.2:
			# eye contact, not a stare: a few seconds on you, then a natural glance away
			var ph: float = fmod(t + float(k.hash() % 97) * 0.13, 5.2)
			if ph < 3.6 or talk_focus == k:
				r.look_target = player.global_position + Vector3(0, 1.6, 0)
			else:
				var aw: Vector3 = a.root.global_position + a.root.global_transform.basis.z * -2.0
				r.look_target = aw + Vector3(sin(float(k.hash() % 13)) * 1.2, 1.3, 0)
		elif room == "hall" and r.sitting:
			r.look_target = Vector3(T.x, TY + 0.05, T.z)
		elif room == "cage" or room == "final":
			r.look_target = KGR + Vector3(0, 1.3, 0)
		else:
			r.look_target = null

func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit or f is SpinBox

func _net_pos_tick(delta: float) -> void:
	var n := get_tree().root.get_node_or_null("Net")
	if n == null or not n.up: return
	if not n.pos_in.is_connected(_on_pos_in): n.pos_in.connect(_on_pos_in)
	pos_t -= delta
	var st_now: bool = stood and roam
	if (st_now and pos_t <= 0.0) or st_now != pos_sent_stood:
		pos_t = 0.1
		pos_sent_stood = st_now
		n.send_pos(player.global_position.x, player.global_position.y, player.global_position.z, yaw, st_now)
	# remote standing humans: glide their avatar to the last received spot
	for k in rpos.keys():
		var e: Dictionary = rpos[k]
		if not AV.has(k): continue
		var a: Dictionary = AV[k]
		if float(Time.get_ticks_msec()) / 1000.0 - float(e.t) > 2.0:
			rpos.erase(k); a.moving = false; continue
		var cur: Vector3 = a.root.global_position
		var d: Vector3 = (e.p as Vector3) - cur
		var mv: bool = d.length() > 0.05
		a.root.global_position = cur + d * minf(1.0, delta * 8.0)
		a.root.rotation.y = lerp_angle(a.root.rotation.y, float(e.yaw) + PI, minf(1.0, delta * 8.0))
		a.moving = mv
		a.root.visible = true

func _on_pos_in(seat: int, x: float, y: float, z: float, yaw_v: float, stand: bool) -> void:
	if seat < 0 or seat >= G.S.players.size() or seat == get_tree().root.get_node("Net").my_seat(): return
	var nm: String = G.S.players[seat].name
	if not stand:
		rpos.erase(nm)
		if AV.has(nm): AV[nm].moving = false
		sync()
		return
	rpos[nm] = {"p": Vector3(x, y, z), "yaw": yaw_v, "t": float(Time.get_ticks_msec()) / 1000.0}

func _physics_process(delta: float) -> void:
	_net_pos_tick(delta)
	if not roam or walk != null:
		return
	for k in AV:
		var cc = AV[k].get("col")
		if cc != null:
			var off: bool = not AV[k].root.is_visible_in_tree()
			if cc.disabled != off: cc.disabled = off
	var a := avatar(G.me())
	var inp := Vector2.ZERO
	if not G.paused and not _typing():
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): inp.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): inp.y += 1
		if Input.is_key_pressed(KEY_A): inp.x -= 1
		if Input.is_key_pressed(KEY_D): inp.x += 1
		if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT): yaw += delta * 1.8
		if Input.is_key_pressed(KEY_RIGHT): yaw -= delta * 1.8
	var speed := 4.6 if Input.is_key_pressed(KEY_SHIFT) else 2.6
	var dir := Vector3.ZERO
	if inp.length() > 0 or not stood or G.paused:
		has_goal = false
	if has_goal:
		var gd := Vector3(walk_goal.x - player.global_position.x, 0, walk_goal.z - player.global_position.z)
		if gd.length() < 0.25 or (player.get_slide_collision_count() > 0 and player.velocity.length() < 0.2 and gd.length() < 1.0):
			has_goal = false
		else:
			dir = gd.normalized()
			var want := atan2(-dir.x, -dir.z)
			yaw = lerp_angle(yaw, want, 1.0 - pow(0.004, delta))
			focus_cancel = G.host_cur
	if inp.length() > 0:
		inp = inp.normalized()
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		dir = fwd * -inp.y + right * inp.x
		focus_cancel = G.host_cur
	var v := player.velocity
	v.x = dir.x * speed
	v.z = dir.z * speed
	if not player.is_on_floor():
		v.y -= 14.0 * delta
	else:
		v.y = -0.5
	player.velocity = v
	pp_prev = player.global_position
	player.move_and_slide()
	pp_cur = player.global_position
	# the hall door swings open as you come up to it and closes behind you
	var dd := Vector2(pp_cur.x - 3.2, pp_cur.z + 18.0).length()
	var dwant := -1.45 if (dd < 2.0 and pp_cur.y > 2.5) else 0.0
	door_leaf.rotation.y = lerpf(door_leaf.rotation.y, dwant, 1.0 - pow(0.02, delta))
	a.moving = dir.length() > 0.01
	a.root.rotation.y = yaw + PI
	if a.moving and player.is_on_floor():
		var hv := Vector2(player.velocity.x, player.velocity.z).length()
		bob_t += delta * hv * 2.1
		var ph_n := int(floor(bob_t / PI))
		if ph_n != step_n:
			step_n = ph_n
			G.snd("step_wood" if player.global_position.y < 2.0 or player.global_position.y > 3.0 else "step_wood")
	else:
		bob_t = lerpf(bob_t, round(bob_t / PI) * PI, 1.0 - pow(0.001, delta))
	if player.global_position.y < -3:
		player.global_position = Vector3(0, 0.1, 2)
	var r := "upstairs" if player.global_position.y > 2.2 else "living"
	if r != room and room in ["living", "upstairs"]:
		set_room(r)

## bots standing within r metres of you, seen from the same floor (the person you are talking to is left out)
func names_near(r: float, except: String) -> Array:
	var out: Array = []
	if not roam or player == null: return out
	var p := player.global_position
	for k in AV:
		if k == except or k == "Mark" or not AV[k].root.visible: continue
		var bp: Vector3 = AV[k].root.global_position
		if absf(bp.y - p.y) < 1.5 and Vector2(bp.x - p.x, bp.z - p.z).length() < r: out.append(k)
	return out

## Face the person you are talking to: your view turns to their eyes, they turn to you.
func talk_to(name: String) -> void:
	talk_focus = name

func talk_react(name: String, topic: String, reply: String) -> void:
	if not AV.has(name):
		return
	var r: Person = AV[name].rig
	var a: String = G.arc(G.by_name(name))
	var m := ""
	var g := ""
	match topic:
		"accuse":
			m = "angry" if a in ["aggressive", "honest"] else ("worry" if a == "cautious" else "smug")
			g = "shake" if a != "aggressive" else "point"
		"threat":
			m = "angry" if a == "aggressive" else ("worry" if a == "cautious" else "doubt")
			g = "lean" if a == "aggressive" else "shake"
		"bluff":
			m = "smug" if (reply.contains("try") or reply.contains("not believe") or reply.contains("No.") or reply.contains("count")) else "doubt"
		"pact":
			m = "smile" if (reply.contains("Deal") or reply.contains("deal") or G.pacted(name, "Mark")) else "doubt"
			g = "nod" if G.pacted(name, "Mark") else "shake"
		"about":
			m = "doubt"
		"plan":
			m = "smug" if a == "schemer" else ""
	if reply.begins_with("No, Mark. Not after") or reply.begins_with("I would rather not speak"):
		m = "angry" if a == "honest" else "worry"
		g = "shake"
	elif reply.contains("All forgiven") or reply.contains("Tell them if you like") or reply.contains("You can trust me on that"):
		m = "smug"
	if m != "": r.express(m, 3.5)
	if g != "": r.gesture(g, 1.6)

func _talk_face(delta: float) -> void:
	if talk_focus == "" or not AV.has(talk_focus):
		return
	var a: Dictionary = AV[talk_focus]
	var hp: Vector3 = a.rig.head.global_position + Vector3(0, 0.02, 0)
	var eye := player.global_position + Vector3(0, 1.62, 0)
	var d := hp - eye
	var want_yaw := atan2(-d.x, -d.z)
	var want_pitch := atan2(d.y, Vector2(d.x, d.z).length())
	var k := 1.0 - pow(0.03, delta)
	yaw = yaw + wrapf(want_yaw - yaw, -PI, PI) * k
	pitch = lerpf(pitch, want_pitch, k)
	# they turn their body to you as well
	var to: Vector3 = player.global_position - (a.root as Node3D).global_position
	var ry := atan2(to.x, to.z)
	a.root.rotation.y = a.root.rotation.y + wrapf(ry - a.root.rotation.y, -PI, PI) * (1.0 - pow(0.1, delta))
	a.rig.look_target = eye

var cursor_free := false
var no_mouse := false
var cursor_need := false
var mouse_off := Vector2.ZERO
var last_mp := Vector2.ZERO
var pp_prev := Vector3.ZERO
var pp_cur := Vector3.ZERO
## The body moves on physics ticks; the eye is interpolated between ticks so walking never judders.
func smooth_pos() -> Vector3:
	if pp_cur.distance_to(player.global_position) > 0.01 or pp_prev.distance_to(pp_cur) > 1.0:
		pp_prev = player.global_position; pp_cur = pp_prev
	return pp_prev.lerp(pp_cur, Engine.get_physics_interpolation_fraction())

func _roam_cam(delta: float) -> void:
	_talk_face(delta)
	var sp := smooth_pos()
	var me_a = AV.get("Mark")
	if me_a != null: me_a.root.position = sp - player.global_position
	var eye := sp + Vector3(0, 1.62, 0)
	var sway := sin(bob_t) * 0.006
	var bob := absf(cos(bob_t)) * 0.014 - 0.007
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var want := eye + Vector3(0, bob, 0) + right * sway
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var s := 1.0 - pow(0.0001, delta)
	cam_pos = cam_pos.lerp(want, s)
	cam_vel = Vector3.ZERO
	look_vel = Vector3.ZERO
	cam_look = cam_pos + dir * 4.0

## First person anchored at an eye position (seated, standing in a room). Right-drag or arrow keys look around,
## and after a few idle seconds the view drifts toward whoever is speaking, the way your eyes would.
func fp(eye: Vector3, look: Vector3, snap: bool = false, fov: float = 72.0, follow = null) -> void:
	cam_mode = "fp"
	fp_eye = eye
	fp_look = look
	fp_follow = follow
	cam_fov = fov
	if snap:
		look_off = Vector2.ZERO
		cam_pos = eye
		cam_look = look

## Critically damped follow (smooth start, smooth stop, no overshoot). Returns [position, velocity].
func _sd(cur: Vector3, tgt: Vector3, vel: Vector3, st: float, dt: float) -> Array:
	var om := 2.0 / maxf(0.0001, st)
	var x := om * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var ch := cur - tgt
	var tmp := (vel + ch * om) * dt
	return [tgt + (ch + tmp) * e, (vel - tmp * om) * e]

## Freeze the current frame and fade it out over the new one: every jump between places is a soft dissolve.
func cam_kick(amount: float) -> void:
	kick_vel += Vector3(0, -amount * 30.0, 0)

func crossfade(dur: float = 0.85) -> void:
	if DisplayServer.get_name() == "headless" or (G.AUTO and not shooting):
		return
	if xf_layer == null:
		xf_layer = CanvasLayer.new()
		xf_layer.layer = 90
		add_child(xf_layer)
		xf_rect = TextureRect.new()
		xf_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		xf_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		xf_rect.stretch_mode = TextureRect.STRETCH_SCALE
		xf_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		xf_layer.add_child(xf_rect)
	if xf_rect.visible and xf_rect.modulate.a > 0.2:
		return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	xf_rect.texture = ImageTexture.create_from_image(img)
	xf_rect.modulate.a = 1.0
	xf_rect.visible = true
	if xf_tw: xf_tw.kill()
	xf_tw = create_tween().set_ignore_time_scale(true)
	xf_tw.tween_interval(0.06)
	xf_tw.tween_property(xf_rect, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	xf_tw.tween_callback(func(): xf_rect.visible = false; xf_rect.texture = null)

## Put the camera straight onto its current target (used under a cross-fade).
func snap_cam() -> void:
	if cam_mode == "fp":
		var eye := fp_eye
		if fp_follow != null and is_instance_valid(fp_follow) and fp_follow.is_visible_in_tree():
			eye = fp_follow.eye_pos()
		cam_pos = eye
		cam_look = fp_look
		look_off = Vector2.ZERO
		auto_off = Vector2.ZERO
	else:
		cam_pos = tgt_pos
		cam_look = tgt_look
	cam_vel = Vector3.ZERO
	look_vel = Vector3.ZERO
	if cam:
		cam.fov = cam_fov

func rig_cam(pos: Vector3, look: Vector3, snap: bool = false, fov: float = 55.0) -> void:
	cam_mode = "rig"
	rig(pos, look, snap, fov)

func _fp_cam(delta: float) -> void:
	var eye := fp_eye
	if fp_follow != null and is_instance_valid(fp_follow) and fp_follow.is_visible_in_tree():
		eye = fp_follow.eye_pos()
	var base := (fp_look - eye)
	if base.length() < 0.01:
		base = Vector3(0, 0, -1)
	base = base.normalized()
	var by := atan2(-base.x, -base.z)
	var bp := asin(clampf(base.y, -1.0, 1.0))
	var ay := 0.0
	var apt := 0.0
	if look_idle > 2.5 and speaker_focus != null:
		var d: Vector3 = (speaker_focus as Vector3) - eye
		var sy := atan2(-d.x, -d.z)
		var spt := asin(clampf(d.normalized().y, -1.0, 1.0))
		ay = wrapf(sy - by, -PI, PI) * 0.55
		apt = (spt - bp) * 0.35
		look_off = look_off.lerp(Vector2.ZERO, 1.0 - pow(0.3, delta))
	auto_off = auto_off.lerp(Vector2(ay, apt), 1.0 - pow(0.08, delta))
	var yy := by + look_off.x + auto_off.x + mouse_off.x
	var pp := clampf(bp + look_off.y + auto_off.y + mouse_off.y, -0.85, 0.6)
	var dir := Vector3(-sin(yy) * cos(pp), sin(pp), -cos(yy) * cos(pp))
	var r1 := _sd(cam_pos, eye, cam_vel, 0.55, delta)
	cam_pos = r1[0]; cam_vel = r1[1]
	var r2 := _sd(cam_look, cam_pos + dir * 3.0, look_vel, 0.32, delta)
	cam_look = r2[0]; look_vel = r2[1]

## A short cinematic push toward a face or an object: the camera leans in, the lens tightens, time can slow.
func cine_push(target: Vector3, dur: float = 1.8, fov: float = 42.0, push: float = 0.25, slow: float = 0.0) -> void:
	if G.AUTO and not shooting:
		return
	if cam and target.distance_to(cam.global_position) < 0.8:
		return
	cine = {"target": target, "t": 0.0, "dur": dur, "fov": fov, "push": push}
	if slow > 0.0:
		slowmo(slow)

func slowmo(sec: float, scale: float = 0.35) -> void:
	if G.AUTO and not shooting:
		return
	slow_scale = scale
	slow_until = Time.get_ticks_msec() + int(sec * 1000.0)

func _slowmo_tick() -> void:
	var now := Time.get_ticks_msec()
	var rdt := clampf((now - last_ms) / 1000.0, 0.0, 0.1) if last_ms > 0 else 0.016
	last_ms = now
	if slow_until > 0 and now >= slow_until:
		slow_until = 0
		slow_scale = 1.0
	var want := slow_scale if slow_until > 0 else 1.0
	if absf(Engine.time_scale - want) > 0.001:
		Engine.time_scale = move_toward(Engine.time_scale, want, rdt * 2.6)

func _host_focus(delta: float) -> void:
	var speaking := G.host_cur != "" and focus_cancel != G.host_cur and player.global_position.y < 1.5 and not vault_mode
	var target := 1.0 if speaking else 0.0
	focus_w = move_toward(focus_w, target, delta * 1.2)

func _roam_interact() -> void:
	var p := player.global_position
	var best = null
	var bd := 99.0
	var st: String = G.S.stage
	for it in interactables:
		var d := Vector2(p.x - it.pos.x, p.z - it.pos.z).length()
		if absf(p.y - it.pos.y) > 1.5:
			continue
		if it.kind == "vault" and not G.vault_available():
			continue
		if it.kind == "bar" and not (st == "house" and G.vault_open_day(G.S.day)):
			continue
		if it.kind == "wall" and not (st == "night" and G.S.nt != null and not int(G.S.nt.spied)):
			continue
		if it.kind == "booth" and not (st == "house" or st == "night"):
			continue
		if d < it.r and d < bd:
			bd = d
			best = it.duplicate()
			if it.kind == "door":
				best.text = "The door opens at the host call" if st == "lobby" else "E  Go to sundown"
				if st == "night": best = null; bd = 99.0
			elif it.kind == "bed" and st == "night":
				best.text = "E  Go to sleep"
	for k in AV:
		var pp := G.by_name(k)
		if pp.is_empty() or pp.human or not AV[k].root.visible:
			continue
		var bp: Vector3 = AV[k].root.global_position
		var d2 := Vector2(p.x - bp.x, p.z - bp.z).length()
		if d2 < 3.0 and absf(p.y - bp.y) < 1.5 and not greeted.has(k + str(G.S.day) + st):
			greeted[k + str(G.S.day) + st] = true
			say_bubble(k, G.chat(k, "greet"))
			_face(AV[k].root, bp, p)
		if d2 < 1.6 and d2 < bd:
			bd = d2
			best = {"kind": "bot", "name": k, "text": ("E  Talk to %s      T  Talk privately" % k) if st in ["house", "lobby"] else "E  Talk to %s" % k}
	var txt: String = best.text if best != null else ""
	if (cur_int == null) != (best == null) or (best != null and cur_int != null and best.text != cur_int.text):
		prompt.emit(txt)
	cur_int = best

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_F and not _typing() and G.S.get("stage", "") == "v8":
			stand_toggle()
			get_viewport().set_input_as_handled()
		elif ev.keycode == KEY_B and not _typing() and G.S.get("stage", "") == "v8":
			board_toggle()
			get_viewport().set_input_as_handled()
		elif ev.keycode == KEY_E and roam and cur_int != null and not G.paused:
			interact.emit(cur_int.kind, cur_int.get("name", ""))
			get_viewport().set_input_as_handled()
		elif ev.keycode == KEY_T and roam and cur_int != null and cur_int.kind == "bot" and not G.paused and G.S.get("stage", "") in ["house", "lobby"]:
			interact.emit("bot_priv", cur_int.get("name", ""))
			get_viewport().set_input_as_handled()
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		cursor_free = true
		get_viewport().set_input_as_handled()
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			drag_r = ev.pressed
			if ev.pressed and held_on: G.v8_back()
		elif ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			_v8_release(ev.position)
		elif ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			if (roam or freecam) and walk == null and not G.paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Input.is_key_pressed(KEY_ALT) and not (stood and OS.has_feature("web")):
				cursor_free = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				get_viewport().set_input_as_handled()
				return
			_click(ev.position)
	if ev is InputEventMouseMotion:
		_v8_hover(ev.position)
		var rel: Vector2 = ev.relative
		if (roam or freecam) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			yaw -= rel.x * 0.0028 * sens
			pitch = clampf(pitch - rel.y * 0.0028 * sens, -1.2, 1.2)
		elif drag_r and roam:
			yaw -= rel.x * 0.005
			pitch = clampf(pitch - rel.y * 0.005, -1.2, 1.2)
		elif drag_r and cam_mode == "fp":
			look_off.x -= rel.x * 0.005
			look_off.y = clampf(look_off.y - rel.y * 0.005, -1.0, 1.0)
			look_idle = 0.0

## Click-to-move while standing in the hall (web: plain click, desktop: Alt+click). Sets a floor target the walker steps toward.
var walk_goal := Vector3.ZERO
var has_goal := false
func _click_to_move(from: Vector3, dir: Vector3) -> void:
	var fy: float = player.global_position.y
	if dir.y > -0.01: return
	var t := (fy - from.y) / dir.y
	if t < 0 or t > 40.0: return
	var h := from + dir * t
	if Vector2(h.x - player.global_position.x, h.z - player.global_position.z).length() < 0.3: return
	walk_goal = h
	has_goal = true

func _click(pos: Vector2) -> void:
	if G.S.is_empty() or G.busy():
		return
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if absf(dir.y) < 0.001:
		return
	if G.S.stage == "v8" and _dealer_clicked(from, dir):
		G.dealer_ask("what can i do now")
		return
	var tt := (TY + 0.01 - from.y) / dir.y
	if tt < 0:
		return
	var hit := from + dir * tt
	var st: String = G.S.stage
	if st == "v8" and G.S.m != null and not G.S.m.st.over:
		var best: Dictionary = {}
		var bd := 0.12
		for c in v8_cells:
			var tok: String = c.get("act", "") if str(c.get("act", "")) != "" else str(c.get("sel", ""))
			if tok == "": continue
			var dd := Vector2(hit.x - (T.x + float(c.x)), hit.z - (T.z + float(c.z))).length()
			if absf(hit.x - (T.x + float(c.x))) <= float(c.w) * 0.5 and absf(hit.z - (T.z + float(c.z))) <= float(c.d) * 0.5: dd = minf(dd, 0.05)
			if dd < bd: bd = dd; best = c
		if not best.is_empty():
			var was_held := held_on
			held_src = best.duplicate() if str(best.get("act", "")) == "" and str(best.get("sel", "")) != "" else {}
			held_px = pos; held_moved = false; held_press = not held_src.is_empty() and not was_held
			G.v8_pick(str(best.act) if str(best.get("act", "")) != "" else str(best.sel))
		elif stood and roam:
			_click_to_move(from, dir)
		return

# ======================= performance =======================
## mode: -1 auto, 0 low, 1 medium, 2 high. Auto picks from the GPU and steps down if the frame rate stays low.
var quality_mode := -1
var sens := 1.0
func set_sens(x: float) -> void:
	sens = x
	var cf := ConfigFile.new()
	cf.load(QFILE)
	cf.set_value("input", "sens", x)
	cf.save(QFILE)
var quality_level := 1
var shadow_lights: Array = []
const QFILE := "user://devils_game_settings.cfg"

func _load_quality() -> int:
	var cf := ConfigFile.new()
	if cf.load(QFILE) == OK:
		sens = float(cf.get_value("input", "sens", 1.0))
		return int(cf.get_value("gfx", "quality", -1))
	return -1

func set_quality_mode(m: int) -> void:
	quality_mode = m
	var lvl := GX.auto_level() if m < 0 else m
	if OS.has_feature("force_high") or OS.get_cmdline_user_args().has("--high"):
		lvl = GX.HIGH
	_apply_level(lvl)
	var cf := ConfigFile.new()
	cf.load(QFILE)
	cf.set_value("gfx", "quality", m)
	cf.save(QFILE)

func _apply_level(lvl: int) -> void:
	quality_level = lvl
	quality_high = lvl >= GX.MED
	GX.apply(lvl, env, get_viewport(), sun, shadow_lights)
	if host and host.has_method("set_quality"):
		host.set_quality(lvl)

func set_quality(high: bool) -> void:
	set_quality_mode(GX.HIGH if high else GX.LOW)

func quality_text() -> String:
	return ("Auto (%s)" % GX.NAMES[quality_level]) if quality_mode < 0 else GX.NAMES[quality_level]

func _quality(delta: float) -> void:
	fps_t += delta
	fps_acc.append(delta)
	if fps_acc.size() > 120:
		fps_acc.pop_front()
	if fps_t > 4.0 and fps_acc.size() >= 90:
		fps_t = 0.0
		var avg := 0.0
		for d in fps_acc: avg += d
		avg /= fps_acc.size()
		# only auto mode steps down by itself, one level at a time
		if avg > 1.0 / 40.0 and quality_mode < 0 and quality_level > GX.LOW and not G.AUTO and not OS.get_cmdline_user_args().has("--high"):
			_apply_level(quality_level - 1)
			fps_acc.clear()

func _build_probes() -> void:
	GX.probe(self, Vector3(0, 1.7, 0), Vector3(16.4, 3.6, 12.4), Color(0.35, 0.28, 0.24))
	GX.probe(self, Vector3(3.2, 6.7, -25.0), Vector3(14.6, 7.2, 14.2), Color(0.25, 0.2, 0.2))
	GX.probe(self, VAR + Vector3(0, 2.5, 0), Vector3(9.2, 5.2, 9.2), Color(0.3, 0.3, 0.32))
	GX.probe(self, KGR + Vector3(0, 3.0, 0), Vector3(18, 7, 14), Color(0.25, 0.15, 0.15))

## a card from the pool at a spot, face up or down, flipping when it changes
func _card_at(c: Dictionary, p: Vector3, r: float, txt: String, col: Color, up: bool, key: int, fs: int = 0, delay: float = 0.2) -> void:
	c.n.visible = true
	c.halo.visible = false
	if not c.get("busy", false):
		c.n.position = p
		c.n.rotation = Vector3(0, r, 0)
		c["rest_p"] = p
		c["rest_r"] = c.n.rotation
	var setf := func(u: bool) -> void:
		_gv_face(c, txt, col, u)
		if fs > 0: c.lb.font_size = fs
	if not tac.card_up.has(key): setf.call(false)
	tac.flip_card(key, c, up, setf, delay)

## the dealer stands between seat 0 and seat 1, just outside the ring of chairs, facing the table
const DEALER := {"name": "Dealer", "i": 5, "human": false, "col": 0xd6b25e}
var dealer_pos := Vector3.INF
func _dealer_clicked(from: Vector3, dir: Vector3) -> bool:
	if dealer_pos == Vector3.INF: return false
	var c := dealer_pos + Vector3(0, 1.2, 0)
	var t := (c - from).dot(dir)
	if t < 0.3 or t > 14.0: return false
	return (from + dir * t).distance_to(c) < 0.5
func _dealer_place(n: int) -> void:
	# stand in the gap a quarter turn from the human seat: visible at the edge of the seat view, never behind another player
	var mi := 0
	var pl := G.MPL()
	for i in mini(n, pl.size()):
		if pl[i].human: mi = i
	var gap := float(mi) + (floorf(n / 2.0) if n >= 4 else maxf(1.0, floorf(n / 4.0))) + 0.5
	var ang := PI / 2 + gap * TAU / n
	var pos := Vector3(T.x + cos(ang) * (SEAT_R + 2.0), T.y + 0.01, T.z + sin(ang) * (SEAT_R + 2.0))
	var a := place(DEALER, pos, T)
	dealer_pos = pos
	a.rig.sitting = false
	a.sub.text = "Dealer"
	# three dealers stand in a row like the show: two more flank the first, a little further back
	var tang := Vector3(-sin(ang), 0, cos(ang))
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var q := place({"name": "Dealer %d" % (k + 2), "i": 5 + k, "human": false, "col": 0xd6b25e}, pos + tang * 0.95 * side + (pos - T).normalized() * 0.25, T)
		q.rig.sitting = false
		q.sub.text = ""
	if not G.dealer_act.is_connected(_on_dealer):
		G.dealer_act.connect(_on_dealer)
	if not G.v8_move.is_connected(_on_v8_move):
		G.v8_move.connect(_on_v8_move)
		G.piece_flow.connect(_on_piece_flow)
	if not G.v8_think.is_connected(_on_v8_think):
		G.v8_think.connect(_on_v8_think)
	if not G.v8_end.is_connected(_on_v8_end):
		G.v8_end.connect(_on_v8_end)
## the player who just moved reaches to the table and a name tag pops over their head with what they did
## gold chips fly from the giver to the receiver when Pieces change hands
func _on_piece_flow(a: String, b: String, n: int) -> void:
	if not AV.has(a) or not AV.has(b) or not AV[a].root.visible or not AV[b].root.visible: return
	var p0: Vector3 = AV[a].root.global_position + Vector3(0, 1.2, 0)
	var p1: Vector3 = AV[b].root.global_position + Vector3(0, 1.2, 0)
	for j in mini(n, 5):
		var c: Node3D = PX.piece(0.14)
		add_child(c)
		c.global_position = p0
		var tw := create_tween()
		tw.tween_interval(0.18 * j)
		tw.tween_property(c, "global_position", (p0 + p1) * 0.5 + Vector3(0, 0.6, 0), 0.4).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "global_position", p1, 0.4).set_ease(Tween.EASE_IN)
		tw.tween_callback(c.queue_free)

func _on_v8_move(who: String, text: String) -> void:
	for nm in who.split(", "):
		if nm == "" or not AV.has(nm) or not AV[nm].root.visible: continue
		var a: Dictionary = AV[nm]
		a.rig.reach_to(Vector3(T.x, TY + 0.02, T.z), "r", 0.9)
		for o in AV.keys():
			if o != nm and not str(o).begins_with("Dealer") and AV[o].root.visible:
				AV[o].rig.look_target = a.rig.head.global_position
				if hash([o, nm, text]) % 5 == 0 and o != "Mark":
					AV[o].rig.express("doubt" if hash([nm, o]) % 2 == 0 else "surprise", 1.4)
		a.bub.text = text.substr(0, 60) if text != "" else tr("%s passes") % nm
		a.bub.visible = true
		var tw := get_tree().create_timer(2.6)
		tw.timeout.connect(func(): if AV.has(nm): AV[nm].bub.visible = false)
## a bot that is weighing a hard decision looks thoughtful: head tilt, hand to chin, a doubtful brow
func _on_v8_think(who: Array, sec: float) -> void:
	for nm in who:
		if not AV.has(nm) or not AV[nm].root.visible or nm == "Mark": continue
		var r: Person = AV[nm].rig
		r.gesture("think", minf(sec, 3.0))
		r.express("doubt", minf(sec, 3.0))
## match over: the winner celebrates, the rest react in turn (last place is the most downcast), the dealer nods
func _on_v8_end(winner: String, losers: Array) -> void:
	if AV.has(winner) and AV[winner].root.visible:
		AV[winner].rig.gesture("win", 3.0)
		AV[winner].rig.express("smile", 4.0)
	for k in losers.size():
		var nm: String = losers[k]
		if not AV.has(nm) or not AV[nm].root.visible: continue
		var last: bool = k == losers.size() - 1
		AV[nm].rig.gesture("lose" if last else "shrug", 2.5)
		AV[nm].rig.express("frown" if last else ("doubt" if k > 0 else "smile"), 3.5)
	if AV.has("Dealer") and AV["Dealer"].root.visible:
		AV["Dealer"].rig.express("smug", 3.0)
func _on_dealer(kind: String) -> void:
	if not AV.has("Dealer") or not AV["Dealer"].root.visible: return
	var r: Person = AV["Dealer"].rig
	match kind:
		"card", "chip", "coin":
			r.reach_to(Vector3(T.x, TY + 0.02, T.z), "r", 0.9)
		"reveal":
			r.gesture("open", 1.6)
			r.express("surprise", 1.2)
		"end":
			r.gesture("nod", 1.6)
			r.express("smile", 2.5)
		_: r.gesture("tap", 1.2)

func _seat_front(i: int, n: int, d: float, side: float) -> Array:
	var sp := seat_pos(i, n)
	var to0 := (Vector3(T.x, sp.y, T.z) - sp).normalized()
	var sd := to0.cross(Vector3.UP)
	return [Vector3(sp.x, TY + 0.006, sp.z) + to0 * d + sd * side, atan2(-to0.x, -to0.z)]

## v8 table games: the engine describes the table as plain boxes (cards, squares, counters, walls); we draw them
var v8_nodes: Array = []
var v8_cells: Array = []
func _v8_box() -> Dictionary:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3.ONE
	mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.roughness = 0.6
	mi.material_override = mat
	var lb := Label3D.new()
	lb.pixel_size = 0.0012; lb.font_size = 48; lb.outline_size = 0
	lb.modulate = Color("#1a1012")
	lb.rotation_degrees = Vector3(-90, 0, 0)
	table_props.add_child(mi)
	table_props.add_child(lb)
	# own-piece outline: a slightly larger flat slab under the cell that shows as a border
	var rim := MeshInstance3D.new()
	var rm := BoxMesh.new(); rm.size = Vector3.ONE
	rim.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#3fd0c0"); rmat.emission_enabled = true; rmat.emission = Color("#3fd0c0"); rmat.emission_energy_multiplier = 0.8
	rim.material_override = rmat
	rim.visible = false
	table_props.add_child(rim)
	# board clarity: a cell that sits beyond the table edge (score panels) gets a slim stand to the floor instead of floating
	var leg := MeshInstance3D.new()
	var lgm := BoxMesh.new(); lgm.size = Vector3.ONE
	leg.mesh = lgm
	var lmat := StandardMaterial3D.new(); lmat.albedo_color = Color("#2a2226"); lmat.metallic = 0.6; lmat.roughness = 0.4
	leg.material_override = lmat
	leg.visible = false
	table_props.add_child(leg)
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.5; cyl.bottom_radius = 0.5; cyl.height = 1.0; cyl.radial_segments = 28; cyl.rings = 1
	# piece detail: an off-white border slab under a card, and an edge stripe band around a chip
	var frame := MeshInstance3D.new()
	var fbm := BoxMesh.new(); fbm.size = Vector3.ONE
	frame.mesh = fbm
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color("#efe6d2"); fmat.roughness = 0.5
	frame.material_override = fmat
	frame.visible = false
	table_props.add_child(frame)
	var ring := MeshInstance3D.new()
	ring.mesh = cyl
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color("#f4efe2"); gmat.roughness = 0.35
	ring.material_override = gmat
	ring.visible = false
	table_props.add_child(ring)
	# engraved field: a thin darker panel inset on the top of a card or tile, so faces read as printed or carved
	var pan := MeshInstance3D.new()
	var pbm := BoxMesh.new(); pbm.size = Vector3.ONE
	pan.mesh = pbm
	var pmat := StandardMaterial3D.new(); pmat.roughness = 0.45
	pan.material_override = pmat
	pan.visible = false
	table_props.add_child(pan)
	# card back: a diamond lattice slab turned 45 degrees on the inset panel of a face-down card
	var dia := MeshInstance3D.new()
	var dbm := BoxMesh.new(); dbm.size = Vector3.ONE
	dia.mesh = dbm
	var dmat := StandardMaterial3D.new(); dmat.roughness = 0.4; dmat.metallic = 0.2
	dia.material_override = dmat
	dia.rotation_degrees = Vector3(0, 45, 0)
	dia.visible = false
	table_props.add_child(dia)
	var deco := Node3D.new()
	table_props.add_child(deco)
	var d := {"deco": deco, "dsig": "", "dia": dia, "pan": pan, "frame": frame, "ring": ring, "n": mi, "mat": mat, "lb": lb, "rim": rim, "leg": leg, "box": bm, "cyl": cyl, "round": false}
	v8_nodes.append(d)
	return d
## board clarity: a stage-sized board (cells spread beyond the felt) is centred and scaled down to sit on the table
func _v8_fit(cells: Array) -> Array:
	if cells.is_empty(): return cells
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for c in cells:
		x0 = minf(x0, float(c.x) - float(c.w) * 0.5); x1 = maxf(x1, float(c.x) + float(c.w) * 0.5)
		z0 = minf(z0, float(c.z) - float(c.d) * 0.5); z1 = maxf(z1, float(c.z) + float(c.d) * 0.5)
	var hx := (x1 - x0) * 0.5; var hz := (z1 - z0) * 0.5
	var r := Vector2(hx, hz).length()
	if r <= 1.3 and hx <= 1.1 and maxf(absf(x0 + hx), absf(z0 + hz)) < 0.2: return cells
	# wide boards: keep the half-width inside the rails (about 1.1 m) as well as the radius
	var s := minf(minf(1.0, 1.3 / maxf(r, 0.01)), 1.1 / maxf(hx, 0.01))
	var cx := x0 + hx; var cz := z0 + hz
	var out: Array = []
	for c in cells:
		var d: Dictionary = (c as Dictionary).duplicate()
		d.x = (float(c.x) - cx) * s; d.z = (float(c.z) - cz) * s
		d.w = float(c.w) * s; d.d = float(c.d) * s
		out.append(d)
	return out

## PER-GAME BOARDS (priority item 2): each engine kind gets its own plate surface (felt, wood or marble), colour and brass inlay edge
const V8_LOOK := {
	"bigsmall": ["felt", 0x14502e], "gem": ["felt", 0x3a1450], "bid": ["felt", 0x5a1420], "market": ["felt", 0x14384a],
	"either": ["felt", 0x2a3a14], "hitstay": ["felt", 0x14502e], "roulette": ["felt", 0x4a1010], "piggy": ["felt", 0x5a3a14],
	"heavy13": ["wood", 0x4a2a14], "qtruth": ["felt", 0x1a2a50], "colours": ["felt", 0x3a1450], "lowcol": ["felt", 0x14384a],
	"morris": ["wood", 0x5a3a1c], "tigers": ["wood", 0x4a2c16], "line4": ["wood", 0x3a2216], "pgomoku": ["wood", 0x6a4a22],
	"wallgo": ["wood", 0x5a3a1c], "turf": ["wood", 0x3a2a1c], "knight": ["wood", 0x4a2c16], "hexagon": ["marble", 0x2a2a30],
	"garden": ["marble", 0x24342a], "squares": ["marble", 0x2a2a30], "fence": ["wood", 0x4a3018], "tower": ["marble", 0x30282a],
	"gradation": ["marble", 0x2a3040], "scode": ["marble", 0x242830], "hword": ["marble", 0x30283a], "target20": ["marble", 0x2a2a30],
	"lowest": ["felt", 0x2a1a4a], "breath": ["felt", 0x143a4a], "hidden5": ["wood", 0x3a2a1c], "snipe": ["felt", 0x2a3a2a],
	"hunt": ["wood", 0x2a3a1c], "arrow": ["marble", 0x1c3040], "hrace": ["wood", 0x4a3018], "night": ["felt", 0x1a1a3a],
	"outbreak": ["felt", 0x3a1a1a], "paths": ["marble", 0x30282a], "patrol": ["wood", 0x2a2a2a], "dice": ["felt", 0x14502e],
}
## per-game accent: chip edge stripe and card border colours, so each game's pieces read as their own set
const V8_ACC := {
	"bigsmall": [0xf4efe2, 0xefe6d2], "gem": [0xd9a8f0, 0xe8d8f4], "bid": [0xe8c04a, 0xf0dcc0], "market": [0x7ad0e8, 0xdcecf0],
	"hitstay": [0xd8d8d8, 0xf4efe2], "roulette": [0xe8c04a, 0xe8d0c0], "piggy": [0xf0a0b8, 0xf4e0c8], "heavy13": [0xe8c04a, 0xefe6d2],
	"colours": [0xf0e060, 0xe8e0f0], "lowcol": [0x7ad0e8, 0xe0ecf0], "lowest": [0xb8a0f0, 0xe8e0f4], "breath": [0x7ad0e8, 0xe0f0f4],
	"night": [0x9aa8f0, 0xd8dcf0], "outbreak": [0xe85a5a, 0xf0d8d8], "qtruth": [0x8aa8f0, 0xe0e8f4], "either": [0xb8e060, 0xe8f0d8],
	"morris": [0xe8d8b0, 0xefe6d2], "tigers": [0xe89a3a, 0xf0e0c0], "line4": [0xe8c04a, 0xf0e8d0], "pgomoku": [0xe8d8b0, 0xefe6d2],
	"wallgo": [0xd8c8a0, 0xefe6d2], "turf": [0x9ad06a, 0xe8f0d8], "knight": [0xd8d8d8, 0xefe6d2], "hexagon": [0x7ad0e8, 0xe0ecf0],
	"garden": [0x9ad06a, 0xe0f0d8], "squares": [0xd8d8d8, 0xefe6d2], "fence": [0xd8a868, 0xf0e0c0], "tower": [0xe8c04a, 0xf0e8d0],
	"gradation": [0x8aa8f0, 0xe0e8f4], "scode": [0x7ad0e8, 0xe0ecf0], "hword": [0xd9a8f0, 0xe8d8f4], "target20": [0xe85a5a, 0xf0d8d8],
	"snipe": [0xe85a5a, 0xe8f0e0], "hidden5": [0xe8c04a, 0xf0e8d0], "hunt": [0x9ad06a, 0xe0f0d8], "arrow": [0x7ad0e8, 0xe0ecf0],
	"hrace": [0xe8c04a, 0xf0e8d0], "paths": [0xe8c04a, 0xf0e8d0], "patrol": [0xe8a03a, 0xf0e8d0], "dice": [0xf4efe2, 0xefe6d2],
}
var v8_plate: Array = []
var v8_grid: Array = []
## inlaid grid: thin brass lines in the gaps between the columns and rows of a wood or marble board
func _v8_inlay(look: Array, cells: Array, cx: float, cz: float, sx: float, sz: float, on: bool) -> void:
	while v8_grid.size() < 24:
		var g := MeshInstance3D.new(); var gm := BoxMesh.new(); gm.size = Vector3.ONE; g.mesh = gm
		g.material_override = GX.pbr("brushed", 0xc9a24a, 0.3, 0.9)
		table_props.add_child(g); v8_grid.append(g)
	var xs: Array = []; var zs: Array = []
	if on and str(look[0]) != "felt":
		for c in cells:
			if Vector2(float(c.x), float(c.z)).length() > 1.5 or float(c.w) > 0.2 or float(c.d) > 0.2: continue
			var rx := snappedf(float(c.x), 0.001); var rz := snappedf(float(c.z), 0.001)
			if not xs.has(rx): xs.append(rx)
			if not zs.has(rz): zs.append(rz)
		xs.sort(); zs.sort()
	var lines: Array = []
	if xs.size() >= 3 and zs.size() >= 3 and xs.size() + zs.size() <= 24:
		for i in xs.size() - 1: lines.append([(float(xs[i]) + float(xs[i + 1])) * 0.5, 0.0, 0.003, sz - 0.1])
		for i in zs.size() - 1: lines.append([0.0, (float(zs[i]) + float(zs[i + 1])) * 0.5, sx - 0.1, 0.003])
	for i in v8_grid.size():
		var g: MeshInstance3D = v8_grid[i]
		g.visible = i < lines.size()
		if g.visible:
			var ln: Array = lines[i]
			g.scale = Vector3(float(ln[2]), 0.0015, float(ln[3]))
			g.global_position = Vector3(T.x + float(ln[0]), TY + 0.0108, T.z + float(ln[1]))
func _v8_plate(kind: String, cells: Array) -> void:
	if v8_plate.is_empty():
		var slab := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3.ONE; slab.mesh = sm
		table_props.add_child(slab); v8_plate.append(slab)
		for q in 4:
			var e := MeshInstance3D.new(); var em := BoxMesh.new(); em.size = Vector3.ONE; e.mesh = em
			e.material_override = GX.pbr("brushed", 0xc9a24a, 0.3, 0.9)
			table_props.add_child(e); v8_plate.append(e)
		# raised frame rim (4 bars, darker wood of the plate) and 4 brass corner studs
		for q in 4:
			var fr := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3.ONE; fr.mesh = fm
			fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # thin white bars show shadow acne hatching otherwise
			fr.material_override = B.mat(0xe9e5f0, 0.35, 0.0)
			table_props.add_child(fr); v8_plate.append(fr)
		for q in 4:
			var st := MeshInstance3D.new(); var sm2 := SphereMesh.new(); sm2.radius = 0.03; sm2.height = 0.03
			st.mesh = sm2; st.material_override = GX.pbr("brushed", 0xc9a24a, 0.25, 0.95)
			table_props.add_child(st); v8_plate.append(st)
		# engraved edge: small dark notches along the top of the frame (one MultiMesh)
		var tk := MultiMeshInstance3D.new(); var tmm := MultiMesh.new()
		tmm.transform_format = MultiMesh.TRANSFORM_3D
		var tbm := BoxMesh.new(); tbm.size = Vector3.ONE; tmm.mesh = tbm
		tmm.instance_count = 160; tmm.visible_instance_count = 0
		tk.multimesh = tmm; tk.material_override = GX.pbr("wood", 0x0e0804, 0.7, 0.0)
		table_props.add_child(tk); v8_plate.append(tk)
		# outer ledge (4 bars, material set per game) and the engraved game title on the near bar
		for q in 4:
			var lg := MeshInstance3D.new(); var lgm := BoxMesh.new(); lgm.size = Vector3.ONE; lg.mesh = lgm
			lg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			table_props.add_child(lg); v8_plate.append(lg)
		var tl := Label3D.new(); tl.pixel_size = 0.0009; tl.font_size = 40; tl.outline_size = 0
		tl.modulate = Color("#0e0804"); tl.rotation_degrees = Vector3(-90, 0, 0)
		table_props.add_child(tl); v8_plate.append(tl)
		# plinth under the whole frame: a stepped base so the board sits on the table instead of lying on it
		var pl := MeshInstance3D.new(); var plm := BoxMesh.new(); plm.size = Vector3.ONE; pl.mesh = plm
		pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		table_props.add_child(pl); v8_plate.append(pl)
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9; var cnt := 0
	for c in cells:
		if Vector2(float(c.x), float(c.z)).length() > 1.5: continue
		cnt += 1
		x0 = minf(x0, float(c.x) - float(c.w) * 0.5); x1 = maxf(x1, float(c.x) + float(c.w) * 0.5)
		z0 = minf(z0, float(c.z) - float(c.d) * 0.5); z1 = maxf(z1, float(c.z) + float(c.d) * 0.5)
	var look: Array = V8_LOOK.get(kind, ["felt", 0x1c2a2e])
	for nd in v8_plate: nd.visible = cnt > 1 and x1 - x0 < 2.6 and z1 - z0 < 2.0
	_v8_inlay(look, cells, T.x + (x0 + x1) * 0.5, T.z + (z0 + z1) * 0.5, x1 - x0 + 0.14, z1 - z0 + 0.14, v8_plate[0].visible)
	if not v8_plate[0].visible: return
	# per-game accent: the inlay edge line and corner studs take the game's own accent colour
	var acc_c: int = int(V8_ACC.get(kind, [0xc9a24a])[0])
	if (v8_plate[1] as MeshInstance3D).get_meta("acc", -1) != acc_c:
		var am: Material = GX.pbr("brushed", acc_c, 0.3, 0.9)
		for q in 4: (v8_plate[q + 1] as MeshInstance3D).material_override = am
		for q in 4: (v8_plate[q + 9] as MeshInstance3D).material_override = am
		(v8_plate[1] as MeshInstance3D).set_meta("acc", acc_c)
	var m0 := 0.07
	var sx := x1 - x0 + m0 * 2.0; var sz := z1 - z0 + m0 * 2.0
	var cx := T.x + (x0 + x1) * 0.5; var cz := T.z + (z0 + z1) * 0.5
	var slab: MeshInstance3D = v8_plate[0]
	slab.scale = Vector3(sx, 0.03, sz); slab.global_position = Vector3(cx, TY - 0.005, cz)
	slab.material_override = GX.pbr("felt", Color.hex((int(look[1]) << 8) | 0xff).lightened(0.0), 0.92, 0.0, 1.0) if look[0] == "felt" else GX.pbr(str(look[0]), int(look[1]), 0.75, 0.0, 1.0)
	var ins := 0.03; var w := 0.006
	var spec := [[0.0, -sz * 0.5 + ins, sx - ins * 2.0, w], [0.0, sz * 0.5 - ins, sx - ins * 2.0, w], [-sx * 0.5 + ins, 0.0, w, sz - ins * 2.0], [sx * 0.5 - ins, 0.0, w, sz - ins * 2.0]]
	for q in 4:
		var e: MeshInstance3D = v8_plate[q + 1]
		e.scale = Vector3(spec[q][2], 0.002, spec[q][3]) if q < 2 else Vector3(spec[q][2], 0.002, spec[q][3])
		e.global_position = Vector3(cx + spec[q][0], TY + 0.0108, cz + spec[q][1])
	var fw := 0.05
	var fsp := [[0.0, -sz * 0.5 - fw * 0.5, sx + fw * 2.0, fw], [0.0, sz * 0.5 + fw * 0.5, sx + fw * 2.0, fw], [-sx * 0.5 - fw * 0.5, 0.0, fw, sz], [sx * 0.5 + fw * 0.5, 0.0, fw, sz]]
	for q in 4:
		var fr: MeshInstance3D = v8_plate[q + 5]
		fr.scale = Vector3(fsp[q][2], 0.03, fsp[q][3])
		fr.global_position = Vector3(cx + fsp[q][0], TY + 0.004, cz + fsp[q][1])
	for q in 4:
		var st: MeshInstance3D = v8_plate[q + 9]
		st.global_position = Vector3(cx + (sx * 0.5 + fw * 0.5) * (1.0 if q % 2 == 0 else -1.0), TY + 0.022, cz + (sz * 0.5 + fw * 0.5) * (1.0 if q < 2 else -1.0))
		# frame silhouette by material: felt gets round brass bumpers, wood square corner blocks, marble low pillars
		var mat := str(look[0]); var vr: int = absi(kind.hash()) % 3
		var sk := mat + str(vr)
		if st.get_meta("sk", "") != sk:
			st.set_meta("sk", sk)
			if mat == "wood":
				if vr == 0:
					var bm := BoxMesh.new(); bm.size = Vector3(0.07, 0.05, 0.07); st.mesh = bm
				elif vr == 1:
					var bm2 := BoxMesh.new(); bm2.size = Vector3(0.05, 0.08, 0.05); st.mesh = bm2
				else:
					var pm := CylinderMesh.new(); pm.top_radius = 0.03; pm.bottom_radius = 0.035; pm.height = 0.06; pm.radial_segments = 12; st.mesh = pm
			elif mat == "marble":
				var cm := CylinderMesh.new(); cm.bottom_radius = 0.05; cm.radial_segments = 8
				cm.top_radius = [0.04, 0.04, 0.012][vr]; cm.height = [0.07, 0.1, 0.08][vr]
				if vr == 1: cm.radial_segments = 6
				st.mesh = cm
			else:
				if vr == 1:
					var dm := CylinderMesh.new(); dm.top_radius = 0.045; dm.bottom_radius = 0.045; dm.height = 0.03; dm.radial_segments = 16; st.mesh = dm
				else:
					var sp := SphereMesh.new(); sp.radius = 0.03 if vr == 0 else 0.038; sp.height = sp.radius * 2.0; st.mesh = sp
	for q in 4: (v8_plate[q + 9] as MeshInstance3D).visible = false  # S3 tables: no brass studs
	var tmm2: MultiMesh = (v8_plate[13] as MultiMeshInstance3D).multimesh
	var ti := 0
	for q in 4:
		var horiz: bool = q < 2
		var ln: float = (sx + fw * 2.0) if horiz else sz
		var cnt2 := int(ln / 0.1)
		for k in cnt2:
			if ti >= tmm2.instance_count: break
			var off: float = -ln * 0.5 + (float(k) + 0.5) * (ln / float(cnt2))
			var tl: float = 0.03 if k % 5 == 0 else 0.018
			var bs: Vector3 = Vector3(0.004, 0.002, tl) if horiz else Vector3(tl, 0.002, 0.004)
			var pos := Vector3(cx + float(fsp[q][0]) + (off if horiz else 0.0), TY + 0.0195, cz + float(fsp[q][1]) + (0.0 if horiz else off))
			tmm2.set_instance_transform(ti, Transform3D(Basis.from_scale(bs), pos)); ti += 1
	tmm2.visible_instance_count = ti
	# ledge: felt gets a padded leather rail, marble a pale stone step, wood a thin dark inner bead
	var lw := 0.04; var lk := str(look[0])
	var lcol := 0xe9e5f0
	var lh := 0.045 if lk == "felt" else (0.024 if lk == "marble" else 0.02)
	var osx := sx + fw * 2.0 + lw; var osz := sz + fw * 2.0 + lw
	var lsp := [[0.0, -osz * 0.5 - lw * 0.5, osx + lw * 2.0, lw], [0.0, osz * 0.5 + lw * 0.5, osx + lw * 2.0, lw], [-osx * 0.5 - lw * 0.5, 0.0, lw, osz], [osx * 0.5 + lw * 0.5, 0.0, lw, osz]]
	for q in 4:
		var lg: MeshInstance3D = v8_plate[q + 14]
		lg.material_override = B.mat(lcol, 0.35, 0.0)
		lg.scale = Vector3(lsp[q][2], lh, lsp[q][3])
		lg.global_position = Vector3(cx + lsp[q][0], TY - 0.004 + lh * 0.5, cz + lsp[q][1])
	var ttl: Label3D = v8_plate[18]
	var eng = G.TG.E(kind) if G.TG.ENG.has(kind) else null
	ttl.text = str(eng.TITLE).to_upper() if eng != null else ""
	ttl.visible = ttl.text != ""
	ttl.global_position = Vector3(cx, TY + 0.0215, cz + sz * 0.5 + fw * 0.5)
	var plx: MeshInstance3D = v8_plate[19]
	plx.material_override = B.mat(0xcfc9da, 0.45, 0.0)
	plx.scale = Vector3(osx + lw * 2.0 + 0.05, 0.006, osz + lw * 2.0 + 0.05)
	plx.global_position = Vector3(cx, TY - 0.012, cz)

func _v8_props(M: Dictionary, n: int) -> void:
	for c in _pool(): c.n.visible = false
	gv_prize.n.visible = false
	for stk in credit_stacks: stk.n.visible = false
	var bd: Dictionary = G.TG.E(M.kind).board(M.st, G._mi(), M.get("sel", []))
	v8_cells = _v8_fit(bd.cells)
	_v8_plate(str(M.kind), v8_cells)
	v8_hov = -1
	if v8_tip != null: v8_tip.visible = false
	# board clarity: only on your own move do clickable cells glow, and then everything else steps back
	var mi0: int = G._mi()
	var my_turn: bool = mi0 >= 0 and not M.st.over and G.TG.E(M.kind).turn(M.st).has(mi0)
	var any_lit := false
	if my_turn:
		for c0 in v8_cells:
			if str(c0.get("act", "")) != "" or str(c0.get("sel", "")) != "": any_lit = true; break
	var k := 0
	for c in v8_cells:
		var b: Dictionary = v8_nodes[k] if k < v8_nodes.size() else _v8_box()
		k += 1
		var h: float = float(c.get("h", 0.01))
		b.n.visible = true
		# modelled pieces: a small near-square cell that stands tall is a stone or chip (round, glossy, weighted); the rest is satin board
		var stone: bool = float(c.w) <= 0.2 and absf(float(c.w) - float(c.d)) < 0.01 and h >= 0.035
		if stone != bool(b.round):
			b.round = stone
			b.n.mesh = b.cyl if stone else b.box
			b.mat.roughness = 0.22 if stone else 0.62
			b.mat.metallic = 0.12 if stone else 0.0
			b.mat.clearcoat_enabled = stone
			b.mat.clearcoat = 0.6
		# engraved tiles and satin cells: tiles that carry text get a marble face, large plain cells take the board's surface
		var look: Array = V8_LOOK.get(str(M.kind), ["felt", 0x1c2a2e])
		var tile: bool = not stone and h >= 0.02 and float(c.w) <= 0.2 and float(c.d) <= 0.2 and str(c.get("txt", "")) != ""
		var want := "marble" if tile else ("" if stone else ("wood" if look[0] == "wood" else ""))
		if want != str(b.get("tex", "")):
			b["tex"] = want
			if want == "":
				b.mat.albedo_texture = null
			else:
				var pm: StandardMaterial3D = GX.pbr(want, 0xffffff, 0.4, 0.0, 1.0)
				b.mat.albedo_texture = pm.albedo_texture; b.mat.uv1_triplanar = true; b.mat.uv1_world_triplanar = true
				b.mat.uv1_scale = pm.uv1_scale
		b.n.scale = Vector3(float(c.w) * (0.92 if stone else 1.0), h, float(c.d) * (0.92 if stone else 1.0))
		b.n.global_position = Vector3(T.x + float(c.x), TY + 0.004 + h * 0.5, T.z + float(c.z))
		var lit: bool = my_turn and (str(c.get("act", "")) != "" or str(c.get("sel", "")) != "")
		var base := Color(str(c.col))
		if any_lit and not lit: base = base.darkened(0.25)
		b.mat.albedo_color = base
		b.mat.emission_enabled = lit
		b.lb.modulate = Color("#f4efe6") if base.get_luminance() < 0.2 else Color("#1a1012")
		if lit: b.mat.emission = Color("#7a6414"); b.mat.emission_energy_multiplier = 0.9
		var t: String = str(c.get("txt", ""))
		b.lb.visible = t != ""
		b.lb.text = t
		# board clarity: shrink the label so it stays inside its cell (never below 45 percent), the full text stays in the hover tip
		var longest := 0
		var lines := 1
		# long single-line text wraps at words so the label can stay readable
		if t.length() > 12 and not t.contains("\n") and float(c.d) >= 0.12:
			var per := maxi(6, int(float(c.w) * 1.05 / (0.0317 * 0.6)))
			var wrapped := ""
			var cur := ""
			for wd in t.split(" "):
				if cur != "" and cur.length() + 1 + wd.length() > per:
					wrapped += cur + "\n"; cur = wd
				else:
					cur = wd if cur == "" else cur + " " + wd
			t = wrapped + cur
			b.lb.text = t
		for ln in t.split("\n"): longest = maxi(longest, ln.length())
		lines = t.count("\n") + 1
		var fit := 1.0
		if longest > 1: fit = minf(fit, float(c.w) * 1.05 / (longest * 0.0317))
		fit = minf(fit, float(c.d) * 1.05 / (lines * 0.0634))
		fit = clampf(fit, 0.3, 1.0)
		b.lb.pixel_size = 0.0012 * fit
		b.lb.visible = t != "" and (fit > 0.3 or longest <= 3 or float(c.w) >= 0.06)
		b.lb.global_position = Vector3(T.x + float(c.x), TY + 0.006 + h, T.z + float(c.z))
		# "mine": the cell holds the viewer's own piece, so outline it
		var leg: MeshInstance3D = b.leg
		var far: bool = Vector2(float(c.x), float(c.z)).length() > 1.5 and h >= 0.05
		leg.visible = far
		if far:
			var top := TY + 0.004
			var fl := T.y
			leg.scale = Vector3(0.07, top - fl, 0.07)
			leg.global_position = Vector3(T.x + float(c.x), fl + (top - fl) * 0.5, T.z + float(c.z))
		# modelled detail: card cells (flat, card-shaped) get a bordered face, chips get an edge stripe band
		var ctxt: String = str(c.get("txt", "")).strip_edges()
		var facedown: bool = not stone and h <= 0.03 and float(c.w) >= 0.05 and float(c.w) <= 0.2 and float(c.d) >= 0.05 and float(c.d) <= 0.3 and (bool(c.get("down", false)) or ctxt == "?" or ctxt == "??" or ctxt == "#")
		var card: bool = facedown or (not stone and h <= 0.03 and float(c.w) >= 0.05 and float(c.w) <= 0.2 and float(c.d) >= 0.05 and float(c.d) <= 0.3 and ctxt != "")
		b.frame.visible = card
		var acc: Array = V8_ACC.get(str(M.kind), [0xf4efe2, 0xefe6d2])
		(b.frame.material_override as StandardMaterial3D).albedo_color = Color.hex((int(acc[1]) << 8) | 0xff)
		var chip_col := Color.hex((int(acc[0]) << 8) | 0xff)
		# denomination chips: a whole number on a chip sets its edge colour by value, so stacks read at a glance
		if stone and ctxt.is_valid_int():
			var cv := absi(int(ctxt))
			chip_col = Color("#f4efe2") if cv <= 1 else (Color("#b8322c") if cv <= 2 else (Color("#2f8a4a") if cv <= 5 else (Color("#2a55a8") if cv <= 10 else Color("#1c1a1e"))))
		(b.ring.material_override as StandardMaterial3D).albedo_color = chip_col
		if card:
			b.frame.scale = Vector3(float(c.w) + 0.012, h * 0.7, float(c.d) + 0.012)
			b.frame.global_position = Vector3(T.x + float(c.x), TY + 0.0035 + h * 0.35, T.z + float(c.z))
		var pn: MeshInstance3D = b.pan
		pn.visible = card or tile
		if pn.visible:
			pn.scale = Vector3(float(c.w) * 0.8, 0.0008, float(c.d) * 0.8)
			pn.global_position = Vector3(T.x + float(c.x), TY + 0.0044 + h, T.z + float(c.z))
			(pn.material_override as StandardMaterial3D).albedo_color = base.darkened(0.14 if card else 0.22)
		var dia: MeshInstance3D = b.dia
		dia.visible = facedown
		if facedown:
			var ds := minf(float(c.w), float(c.d)) * 0.5
			dia.scale = Vector3(ds, 0.0008, ds)
			dia.global_position = Vector3(T.x + float(c.x), TY + 0.0052 + h, T.z + float(c.z))
			(dia.material_override as StandardMaterial3D).albedo_color = Color.hex((int(acc[0]) << 8) | 0xff).darkened(0.35)
		b.ring.visible = stone
		if stone:
			b.ring.scale = Vector3(float(c.w) * 0.96, h * 0.3, float(c.d) * 0.96)
			b.ring.global_position = Vector3(T.x + float(c.x), TY + 0.004 + h * 0.5, T.z + float(c.z))
		# modelled pieces: rounded bevelled cards, engraved tiles and printed chips replace the flat boxes (pieces.gd)
		var deco: Node3D = b.deco
		var dkind := ""
		if c.has("ar") and not facedown: dkind = "ar"
		elif facedown: dkind = "cd"
		elif card: dkind = "cf"
		elif tile: dkind = "t"
		elif stone and ctxt.is_valid_int(): dkind = "c"
		deco.visible = dkind != ""
		if dkind != "":
			deco.global_position = Vector3(T.x + float(c.x), TY + 0.004, T.z + float(c.z))
			var sig := "%s|%s|%d|%d|%d|%s|%s|%s" % [dkind, ctxt, roundi(float(c.w) * 1000.0), roundi(float(c.d) * 1000.0), roundi(h * 1000.0), base.to_html(), chip_col.to_html(), str(M.kind)]
			if sig != str(b.dsig):
				b.dsig = sig
				for ch0 in deco.get_children(): ch0.queue_free()
				var parts: Array = []
				if dkind == "ar": parts = PX.arrow(float(c.w), float(c.d), h, b.mat, float(c.ar[0]), float(c.ar[1]))
				elif dkind == "c": parts = PX.chip(float(c.w) * 0.46, h, chip_col, base, ctxt)
				elif dkind == "t": parts = PX.tile(float(c.w), float(c.d), h, b.mat, ctxt, fit)
				else: parts = PX.card(float(c.w), float(c.d), h, b.mat, Color.hex((int(acc[1]) << 8) | 0xff), Color.hex((int(acc[0]) << 8) | 0xff), ctxt if dkind == "cf" else "", dkind == "cd", fit)
				for p0 in parts: deco.add_child(p0)
			if dkind != "c":
				b.n.visible = false; b.frame.visible = false; b.pan.visible = false; b.dia.visible = false
			b.lb.visible = false
		var rim: MeshInstance3D = b.rim
		rim.visible = bool(c.get("mine", false))
		if rim.visible:
			rim.scale = Vector3(float(c.w) + 0.02, h * 0.6, float(c.d) + 0.02)
			rim.global_position = Vector3(T.x + float(c.x), TY + 0.003 + h * 0.3, T.z + float(c.z))
	for j in range(k, v8_nodes.size()):
		v8_nodes[j].n.visible = false; v8_nodes[j].lb.visible = false; v8_nodes[j].rim.visible = false; v8_nodes[j].leg.visible = false; v8_nodes[j].frame.visible = false; v8_nodes[j].ring.visible = false; v8_nodes[j].pan.visible = false; v8_nodes[j].dia.visible = false; v8_nodes[j].deco.visible = false
	_v8_held_sync(M)

## MOVE PIECES BY HAND: picking a piece lifts a copy that follows the cursor with a soft shadow; drop on a lit spot to move,
## drop anywhere else and it snaps back with a short reason. Tap-tap and the phone list still work the same way.
var held_on := false
var held_src: Dictionary = {}
var held_px := Vector2.ZERO
var held_moved := false
var held_press := false
var held_mesh: MeshInstance3D
var held_shadow: MeshInstance3D
var held_note: Label3D
func _v8_held_make() -> void:
	if held_mesh != null: return
	held_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.5; cm.bottom_radius = 0.5; cm.height = 1.0
	held_mesh.mesh = cm
	var mt := StandardMaterial3D.new(); mt.roughness = 0.35; mt.metallic = 0.15
	mt.emission_enabled = true; mt.emission = Color("#7a6414"); mt.emission_energy_multiplier = 0.5
	held_mesh.material_override = mt
	held_shadow = MeshInstance3D.new()
	var sm := CylinderMesh.new(); sm.top_radius = 0.5; sm.bottom_radius = 0.5; sm.height = 0.002
	held_shadow.mesh = sm
	var shm := StandardMaterial3D.new(); shm.albedo_color = Color(0, 0, 0, 0.35); shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	held_shadow.material_override = shm
	held_note = Label3D.new()
	held_note.pixel_size = 0.0016; held_note.font_size = 44; held_note.outline_size = 10
	held_note.billboard = BaseMaterial3D.BILLBOARD_ENABLED; held_note.no_depth_test = true
	held_note.modulate = Color("#f1d48a")
	for n in [held_mesh, held_shadow, held_note]:
		table_props.add_child(n); n.visible = false
func _v8_held_sync(M: Dictionary) -> void:
	var holding: bool = not (M.get("sel", []) as Array).is_empty() and not held_src.is_empty() and not M.st.over
	if holding and not held_on:
		_v8_held_make()
		var r := minf(float(held_src.w), float(held_src.d)) * 0.42
		held_mesh.scale = Vector3(r * 2.0, 0.04, r * 2.0)
		held_shadow.scale = Vector3(r * 2.3, 1, r * 2.3)
		(held_mesh.material_override as StandardMaterial3D).albedo_color = Color(str(held_src.col))
		held_mesh.global_position = Vector3(T.x + float(held_src.x), TY + 0.09, T.z + float(held_src.z))
		held_shadow.global_position = Vector3(T.x + float(held_src.x), TY + 0.006, T.z + float(held_src.z))
		held_mesh.visible = true; held_shadow.visible = true; held_note.visible = false
	elif not holding and held_on:
		# drop: settle onto the table, then hide
		var tw := create_tween()
		tw.tween_property(held_mesh, "global_position:y", TY + 0.02, 0.12)
		tw.tween_callback(func(): held_mesh.visible = false; held_shadow.visible = false)
		held_src = {}
	held_on = holding
func _v8_held_move(pos: Vector2) -> void:
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if absf(dir.y) < 0.001: return
	var tt := (TY + 0.01 - from.y) / dir.y
	if tt < 0: return
	var hit := from + dir * tt
	held_mesh.global_position = Vector3(hit.x, TY + 0.09, hit.z)
	held_shadow.global_position = Vector3(hit.x + 0.02, TY + 0.006, hit.z + 0.02)
	held_note.global_position = Vector3(hit.x, TY + 0.25, hit.z)
func _v8_release(pos: Vector2) -> void:
	if not held_on or not held_moved or G.S.is_empty() or cam == null: return
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if absf(dir.y) < 0.001: return
	var tt := (TY + 0.01 - from.y) / dir.y
	if tt < 0: return
	var hit := from + dir * tt
	var best: Dictionary = {}
	var bd := 0.12
	for c in v8_cells:
		var tok: String = c.get("act", "") if str(c.get("act", "")) != "" else str(c.get("sel", ""))
		if tok == "": continue
		var dd := Vector2(hit.x - (T.x + float(c.x)), hit.z - (T.z + float(c.z))).length()
		if absf(hit.x - (T.x + float(c.x))) <= float(c.w) * 0.5 and absf(hit.z - (T.z + float(c.z))) <= float(c.d) * 0.5: dd = minf(dd, 0.05)
		if dd < bd: bd = dd; best = c
	var src_x := float(held_src.x); var src_z := float(held_src.z)
	if not best.is_empty() and not (is_equal_approx(float(best.x), src_x) and is_equal_approx(float(best.z), src_z)):
		G.v8_pick(str(best.act) if str(best.get("act", "")) != "" else str(best.sel))
		return
	# illegal or same spot: snap back with a short reason, the piece returns to where it came from
	var back := Vector3(T.x + src_x, TY + 0.09, T.z + src_z)
	held_note.text = tr("Not a legal spot. Drop on a lit square.") if best.is_empty() else tr("Put it on a different square.")
	held_note.visible = true
	G.snd("betray")
	var tw := create_tween()
	tw.tween_property(held_mesh, "global_position", back, 0.18)
	tw.tween_callback(func(): held_note.visible = false; held_moved = false; G.v8_back())

## Board clarity: hovering a cell outlines it and names it (the cell's tip, else its own text)
var v8_tip: Label3D
var v8_hov := -1
func _v8_hover(pos: Vector2) -> void:
	if held_on:
		if pos.distance_to(held_px) > 12.0: held_moved = true
		_v8_held_move(pos)
	if G.S.is_empty() or G.S.get("stage", "") != "v8" or G.S.m == null or cam == null:
		_v8_hover_off(); return
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if absf(dir.y) < 0.001: _v8_hover_off(); return
	var tt := (TY + 0.01 - from.y) / dir.y
	if tt < 0: _v8_hover_off(); return
	var hit := from + dir * tt
	var found := -1
	for k in v8_cells.size():
		var c: Dictionary = v8_cells[k]
		if absf(hit.x - (T.x + float(c.x))) <= float(c.w) * 0.5 and absf(hit.z - (T.z + float(c.z))) <= float(c.d) * 0.5:
			found = k
	if found == v8_hov: return
	_v8_hover_off()
	if found < 0: return
	var c2: Dictionary = v8_cells[found]
	var txt: String = str(c2.get("tip", c2.get("txt", ""))).strip_edges()
	if txt == "" or found >= v8_nodes.size(): return
	v8_hov = found
	var m: StandardMaterial3D = v8_nodes[found].mat
	m.emission_enabled = true; m.emission = Color("#c8c8c8"); m.emission_energy_multiplier = 0.35
	if v8_tip == null:
		v8_tip = Label3D.new()
		v8_tip.pixel_size = 0.0016; v8_tip.font_size = 44; v8_tip.outline_size = 10
		v8_tip.billboard = BaseMaterial3D.BILLBOARD_ENABLED; v8_tip.no_depth_test = true
		table_props.add_child(v8_tip)
	v8_tip.text = txt
	v8_tip.global_position = Vector3(T.x + float(c2.x), TY + 0.12 + float(c2.get("h", 0.01)), T.z + float(c2.z))
	v8_tip.visible = true
func _v8_hover_off() -> void:
	if v8_hov >= 0 and v8_hov < v8_cells.size() and v8_hov < v8_nodes.size():
		var c: Dictionary = v8_cells[v8_hov]
		var m: StandardMaterial3D = v8_nodes[v8_hov].mat
		var lit: bool = str(c.get("act", "")) != "" or str(c.get("sel", "")) != ""
		m.emission_enabled = lit
		if lit: m.emission = Color("#7a6414"); m.emission_energy_multiplier = 0.9
	v8_hov = -1
	if v8_tip != null: v8_tip.visible = false

func _pool() -> Array:
	return gv_bids + gv_more

## The jury: the finalists stand before the table, the jurors sit around it
func _view_jury(ch: bool) -> void:
	var F: Dictionary = G.S.fin
	var fl: Array = G.finalists()
	var jr: Array = G.jury()
	_hide_props()
	table_props.visible = true
	for c in _pool(): c.n.visible = false
	gv_prize.n.visible = false
	for k in fl.size():
		var p := G.by_name(fl[k])
		var a := place(p, Vector3(T.x - 0.9 + 1.8 * k, T.y + 0.01, T.z + 2.35), T)
		a.rig.sitting = false
		a.ring.visible = F.winner == p.name
		a.sub.text = ("Edge" if F.edge == p.name else "Finalist") + ((" | %d votes" % int(F.tally.get(p.name, 0))) if F.has("tally") else "")
	for i in jr.size():
		var q: Dictionary = jr[i]
		var a2 := place(q, seat_pos(i, maxi(jr.size(), 3) + 1), T)
		a2.rig.sitting = true
		a2.sub.text = ("votes %s" % F.votes[q.name]) if F.votes.has(q.name) else "Juror"
		var chn: Node3D = chairs[i]
		chn.visible = true
		chn.global_position = seat_pos(i, maxi(jr.size(), 3) + 1)
		_face(chn, chn.global_position, T)
		if G.reveal_cur != null and G.reveal_cur.who == q.name:
			a2.bub.text = G.reveal_cur.text
			a2.bub.visible = true
	if fl.has("Mark") and AV.has("Mark"):
		var k2: int = fl.find("Mark")
		var eye := Vector3(T.x - 0.9 + 1.8 * k2, T.y + 1.62, T.z + 2.35)
		AV["Mark"].rig.set_first_person(true)
		fp(eye, Vector3(T.x, TY + 0.5, T.z - 0.6), ch, 70.0, AV["Mark"].rig)
	else:
		rig(T + Vector3(0, 2.6, 5.2), T + Vector3(0, 1.0, 0.6), ch, 52.0)

# ---------------- free camera (spectator) ----------------
var freecam := false
var free_pos := Vector3(0, 2.2, 5.0)
## WASD flies, mouse looks, E up, Q down, Shift faster. The camera stops at walls and furniture: a ray from where it is
## to where it would go must be clear.
func set_freecam(on: bool) -> void:
	if on == freecam: return
	freecam = on
	if on:
		free_pos = cam.global_position
		var f := -cam.global_transform.basis.z
		yaw = atan2(-f.x, -f.z)
		pitch = asin(clampf(f.y, -1.0, 1.0))
	sync()

func _free_cam(delta: float) -> void:
	var inp := Vector3.ZERO
	if not G.paused and not _typing():
		if Input.is_key_pressed(KEY_W): inp.z -= 1
		if Input.is_key_pressed(KEY_S): inp.z += 1
		if Input.is_key_pressed(KEY_A): inp.x -= 1
		if Input.is_key_pressed(KEY_D): inp.x += 1
		if Input.is_key_pressed(KEY_E): inp.y += 1
		if Input.is_key_pressed(KEY_Q): inp.y -= 1
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var mv := (dir * -inp.z + right * inp.x + Vector3.UP * inp.y)
	if mv.length() > 0.001:
		var sp := (6.0 if Input.is_key_pressed(KEY_SHIFT) else 2.8) * delta / maxf(0.25, Engine.time_scale)
		var to := free_pos + mv.normalized() * sp
		var q := PhysicsRayQueryParameters3D.create(free_pos, to + mv.normalized() * 0.25)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty(): free_pos = to
	cam_pos = free_pos
	cam_look = free_pos + dir * 4.0

# ---------------- overhearing the house groups ----------------
var oh_q: Array = []
var oh_t := 0.0
var oh_key := ""
signal overheard(names: String)
func _listener() -> Vector3:
	if freecam: return free_pos
	return player.global_position if player else Vector3.ZERO

func _overhear_tick(delta: float) -> void:
	if G.S.is_empty(): return
	var st: String = G.S.get("stage", "")
	if st != "house" and st != "spect_house":
		oh_q.clear(); return
	if not oh_q.is_empty():
		oh_t -= delta
		if oh_t <= 0.0:
			var ln: Array = oh_q.pop_front()
			G.say_free(ln[0], ln[1])
			say_bubble(ln[0], ln[1], 3.2)
			var vd := -1.0
			if G.voice_dur.is_valid(): vd = float(G.voice_dur.call(ln[0], ln[1]))
			oh_t = (vd + 0.5) if vd > 0.0 else 2.6
		return
	if not (roam or freecam): return
	var lp := _listener()
	var gs: Array = Mind.groups(G)
	for gi in gs.size():
		var c: Vector3 = GROUP_SPOTS[gi % GROUP_SPOTS.size()]
		if Vector2(lp.x - c.x, lp.z - c.z).length() > 2.6 or absf(lp.y - c.y) > 2.5: continue
		var key := "%d_%d" % [G.S.day, gi]
		if not G.S.has("heard"): G.S["heard"] = {}
		if G.S.heard.has(key): continue
		G.S.heard[key] = 1
		oh_q = (gs[gi].lines as Array).duplicate()
		oh_t = 0.2
		overheard.emit(" and ".join(gs[gi].m))
		return

## Listen in: move next to the nearest group you have not heard yet
func listen_in() -> String:
	var gs: Array = Mind.groups(G)
	var lp := _listener()
	var best := -1
	var bd := 1e9
	for gi in gs.size():
		var key := "%d_%d" % [G.S.day, gi]
		if G.S.get("heard", {}).has(key): continue
		var c: Vector3 = GROUP_SPOTS[gi % GROUP_SPOTS.size()]
		var d := lp.distance_to(c)
		if d < bd: bd = d; best = gi
	if best < 0: return ""
	var c2: Vector3 = GROUP_SPOTS[best % GROUP_SPOTS.size()]
	# stand on the open side of the group: towards the middle of the room, with a clear line to them
	var mid := Vector3.ZERO
	for g in GROUP_SPOTS: mid += g
	mid /= float(GROUP_SPOTS.size())
	var away := Vector3(mid.x - c2.x, 0, mid.z - c2.z).normalized()
	var cands: Array = []
	for k in 12:
		var a := TAU * k / 12.0
		cands.append(Vector3(sin(a), 0, cos(a)))
	cands.sort_custom(func(x, y): return x.dot(away) > y.dot(away))
	var spot: Vector3 = c2 + cands[0] * 1.7
	var ss := get_world_3d().direct_space_state
	for dv in cands:
		var sp: Vector3 = c2 + dv * 1.7
		var q := PhysicsRayQueryParameters3D.create(sp + Vector3(0, 1.5, 0), c2 + dv * 0.7 + Vector3(0, 1.4, 0))
		var q2 := PhysicsRayQueryParameters3D.create(c2 + dv * 0.7 + Vector3(0, 0.5, 0), sp + dv * 0.3 + Vector3(0, 0.5, 0))
		if ss.intersect_ray(q).is_empty() and ss.intersect_ray(q2).is_empty():
			spot = sp
			break
	var f: Vector3 = (c2 - spot).normalized()
	if freecam:
		free_pos = spot + Vector3(0, 1.6, 0) - f * 0.4
		yaw = atan2(-f.x, -f.z); pitch = -0.3
	else:
		player.global_position = spot + Vector3(0, 0.05, 0)
		yaw = atan2(-f.x, -f.z); pitch = -0.1
	return " and ".join(gs[best].m)
