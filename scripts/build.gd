class_name B
extends RefCounted
## Small procedural builders: materials, boxes with collision, labels, lights. Everything is generated, no outside art.

static var _mats: Dictionary = {}

static func mat(c, rough: float = 0.8, metal: float = 0.05, emit: float = 0.0, ecol = null) -> StandardMaterial3D:
	var col: Color = c if c is Color else Color.hex((int(c) << 8) | 0xff)
	var k := "%s_%.2f_%.2f_%.2f_%s" % [col.to_html(), rough, metal, emit, str(ecol)]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	# no flat plastic shine: non-metal surfaces keep a matte floor
	m.roughness = rough if metal > 0.3 else maxf(rough, 0.5)
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		var ec: Color = col if ecol == null else (ecol if ecol is Color else Color.hex((int(ecol) << 8) | 0xff))
		m.emission = ec
		m.emission_energy_multiplier = emit
	_mats[k] = m
	return m

static func umat(c, rough: float = 0.8, metal: float = 0.05, emit: float = 0.0) -> StandardMaterial3D:
	var m := mat(c, rough, metal, emit).duplicate()
	return m

static func hexc(c: int) -> Color:
	return Color.hex((c << 8) | 0xff)

static func box(parent: Node, size: Vector3, pos: Vector3, m: Material, collide: bool = false, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

static func wall(parent: Node, size: Vector3, pos: Vector3, m: Material, visible: bool = true) -> Node3D:
	if visible:
		return box(parent, size, pos, m, true)
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	parent.add_child(sb)
	return sb

static func cyl(parent: Node, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, segs: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func sphere(parent: Node, r: float, pos: Vector3, m: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2
	sm.radial_segments = segs
	sm.rings = maxi(6, segs / 2)
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func capsule(parent: Node, r: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func torus(parent: Node, inner: float, outer: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 48
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func quad(parent: Node, size: Vector2, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## drop the cached fonts and materials before the engine shuts down, so nothing is left for it to report as leaked
static func release() -> void:
	font_ui = null
	font_serif = null
	font_italic = null
	_mats.clear()

static var font_ui: Font = null
static var font_serif: Font = null
static var font_italic: Font = null
static func fonts() -> void:
	if font_ui != null:
		return
	font_ui = load("res://fonts/Inter.woff2")
	font_serif = load("res://fonts/Cormorant.woff2")
	font_italic = load("res://fonts/CormorantItalic.woff2")
	# Japanese, Korean and Chinese glyphs, and Georgian, come from fallback fonts (Noto Sans covers Cyrillic)
	var fb: Array[Font] = [load("res://fonts/NotoSans.ttf"), load("res://fonts/DroidSansFallback.ttf"), load("res://fonts/NotoSansGeorgian-Regular.ttf")]
	for f in [font_ui, font_serif, font_italic]: f.fallbacks = fb

static func label3(parent: Node, text: String, pos: Vector3, size: int = 48, col: Color = Color(0.95, 0.92, 0.88), billboard: bool = true, px: float = 0.004) -> Label3D:
	fonts()
	var l := Label3D.new()
	l.text = text
	l.font = font_ui
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0.03, 0.02, 0.02, 0.85)
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	l.double_sided = true
	l.no_depth_test = false
	parent.add_child(l)
	return l

static func omni(parent: Node, pos: Vector3, col: Color, energy: float, rng: float, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.2
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l

static func spot(parent: Node, pos: Vector3, target: Vector3, col: Color, energy: float, rng: float, angle: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	parent.add_child(l)
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.spot_range = rng
	l.spot_angle = angle
	l.spot_attenuation = 0.8
	if not pos.is_equal_approx(target):
		var up := Vector3.UP if absf((target - pos).normalized().dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
		l.look_at_from_position(pos, target, up)
	return l
