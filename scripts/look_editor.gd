extends Control
## Character editor: a live 3D preview of the player model that can be turned, and every look choice as buttons, swatches and
## sliders (no keyboard needed, so it works with a mouse, touch and the web build). Looks come from looks.gd; the model is a
## normal Person built with the same options the game uses, so what you see here is what the table sees.

const Looks := preload("res://scripts/looks.gd")
const TONE_SW := ["#f2d6c2", "#e8c4a8", "#d2a07c", "#b0805c", "#8d5a3e", "#5e3a28"]

var ui                       # the ui node: _lab, _btn, _sb and the colour constants
var look: Dictionary = {}
var done_cb: Callable
var person: Person = null
var pivot: Node3D
var cam: Camera3D
var yaw := 0.3
var yaw_t := 0.3
var close_up := false
var pv_vp: SubViewport
var dirty := -1.0
var boxes := {}              # key -> container whose buttons are rebuilt when the choice changes

## fills `v` (a VBoxContainer made by the ui shell or overlay) with the editor
func open(ui_node, v: VBoxContainer, w: float, h: float, done: Callable) -> void:
	ui = ui_node
	done_cb = done
	look = Looks.mine().duplicate(true)
	v.add_child(self)
	custom_minimum_size = Vector2(0, 0)
	ui._lab(v, "YOUR LOOK", 13, ui.GOLD, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var wide: bool = w >= 700
	var split: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	v.add_child(split)
	# ---- preview
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	split.add_child(left)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(300, 400) if wide else Vector2(0, maxf(160.0, h * 0.30))
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not wide else Control.SIZE_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.gui_input.connect(_drag)
	left.add_child(svc)
	_make_stage(svc)
	var tr_row := HBoxContainer.new()
	left.add_child(tr_row)
	for spec in [["< Turn", -0.8], ["Turn >", 0.8]]:
		var b: Button = ui._btn(tr_row, spec[0], func(): yaw_t += spec[1], "g")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fb: Button = ui._btn(tr_row, "Face", func(): pass, "g")
	fb.pressed.connect(func():
		close_up = not close_up
		fb.text = "Full" if close_up else "Face")
	fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._lab(left, "Drag the model to turn it.", 11, ui.MUT)
	# ---- options
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 200)
	split.add_child(sc)
	var o := VBoxContainer.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.add_theme_constant_override("separation", 6)
	sc.add_child(o)
	_sections(o)
	# ---- footer
	var f := HBoxContainer.new()
	v.add_child(f)
	for spec in [["Randomise", _random], ["Reset", _reset]]:
		var b: Button = ui._btn(f, spec[0], spec[1], "g")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c: Button = ui._btn(f, "Cancel", _cancel, "g")
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d: Button = ui._btn(f, "Save and close", _save, "p")
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rebuild()

func _make_stage(svc: SubViewportContainer) -> void:
	pv_vp = SubViewport.new()
	pv_vp.own_world_3d = true
	pv_vp.msaa_3d = Viewport.MSAA_2X
	pv_vp.size = Vector2i(300, 400)
	svc.add_child(pv_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.7)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	pv_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	sun.light_energy = 1.1
	pv_vp.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 1.8, -1.4)
	rim.light_color = Color(0.95, 0.5, 0.45)
	rim.light_energy = 1.2
	rim.omni_range = 5.0
	pv_vp.add_child(rim)
	pivot = Node3D.new()
	pv_vp.add_child(pivot)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.6
	cm.height = 0.05
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("#2a2023")
	dm.metallic = 0.4
	dm.roughness = 0.45
	disc.material_override = dm
	disc.position.y = -0.026
	pv_vp.add_child(disc)
	cam = Camera3D.new()
	cam.fov = 32
	pv_vp.add_child(cam)
	cam.position = Vector3(0, 1.0, 3.2)
	cam.look_at(Vector3(0, 0.95, 0))

func _drag(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		yaw += ev.relative.x * 0.012
		yaw_t = yaw

func _process(delta: float) -> void:
	if pivot == null:
		return
	yaw = lerp_angle(yaw, yaw_t, 1.0 - pow(0.001, delta))
	pivot.rotation.y = yaw
	var tp := Vector3(0, 1.58, 1.15) if close_up else Vector3(0, 1.0, 3.2)
	var tl := Vector3(0, 1.62, 0) if close_up else Vector3(0, 0.95, 0)
	var k := 1.0 - pow(0.003, delta)
	cam.position = cam.position.lerp(tp, k)
	cam.look_at(tl)
	cam.fov = lerpf(cam.fov, 22.0 if close_up else 32.0, k)
	if person != null and is_instance_valid(person):
		person.update(delta)
	if dirty >= 0.0:
		dirty -= delta
		if dirty < 0.0:
			dirty = -1.0
			_rebuild()

func _rebuild() -> void:
	if person != null and is_instance_valid(person):
		person.queue_free()
	person = Person.new()
	pivot.add_child(person)
	person.build(0, Color.WHITE, false, Looks.to_opts(look))

func _later() -> void:
	dirty = 0.12

# ---------------------------------------------------------------- option widgets
func _pickv(key: String, val) -> void:
	look[key] = val
	_later()
	if boxes.has(key):
		_refill.call_deferred(key)

var fills := {}
func _refill(key: String) -> void:
	var b: Control = boxes[key]
	for c in b.get_children():
		c.queue_free()
	fills[key].call(b)

## a labelled group of text buttons for one look key; `opts` is [[value, label], ...]
func _chips(o: VBoxContainer, title: String, key: String, opts: Array) -> void:
	ui._lab(o, title, 13, ui.INK, false)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	o.add_child(flow)
	boxes[key] = flow
	fills[key] = func(b: Control):
		for p in opts:
			var val = p[0]
			ui._btn(b, p[1], func(): _pickv(key, val), "sel" if look[key] == val else "g")
	fills[key].call(flow)

## colour swatches for one key; `none` adds an Off button
func _swatches(o: VBoxContainer, title: String, key: String, cols: Array, none := false, shown: Array = []) -> void:
	ui._lab(o, title, 13, ui.INK, false)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	o.add_child(flow)
	boxes[key] = flow
	fills[key] = func(b: Control):
		if none:
			ui._btn(b, "None", func(): _pickv(key, "none"), "sel" if look[key] == "none" else "g")
		for i in cols.size():
			var val = cols[i] if not (key == "tone") else i
			var disp: String = shown[i] if not shown.is_empty() else cols[i]
			var sw := Button.new()
			sw.focus_mode = Control.FOCUS_NONE
			sw.custom_minimum_size = Vector2(34, 28)
			var on: bool = look[key] == val
			sw.add_theme_stylebox_override("normal", ui._sb(Color(disp), ui.GOLD2 if on else Color(0, 0, 0, 0.5), 3 if on else 1, 6, 0))
			sw.add_theme_stylebox_override("hover", ui._sb(Color(disp).lightened(0.15), ui.GOLD2, 2, 6, 0))
			sw.add_theme_stylebox_override("pressed", ui._sb(Color(disp), ui.GOLD2, 3, 6, 0))
			sw.pressed.connect(func(): _pickv(key, val))
			b.add_child(sw)
	fills[key].call(flow)

func _sections(o: VBoxContainer) -> void:
	_chips(o, "Body", "g", [["m", "Male build"], ["f", "Female build"]])
	_swatches(o, "Skin tone", "tone", range(Looks.TONES.size()), false, TONE_SW)
	ui._lab(o, "Face shape", 13, ui.INK, false)
	for k in Looks.FACE_ORDER:
		var spec: Array = Looks.FACE[k]
		var r := HBoxContainer.new()
		o.add_child(r)
		var l: Label = ui._lab(r, spec[2], 12, ui.MUT, false)
		l.custom_minimum_size = Vector2(96, 0)
		var s := HSlider.new()
		s.min_value = spec[0]; s.max_value = spec[1]; s.step = (spec[1] - spec[0]) / 40.0
		s.value = look.face[k]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(120, 22)
		s.value_changed.connect(func(x): look.face[k] = x; _later())
		r.add_child(s)
		boxes["face_" + k] = s
	var bo := []
	for i in Looks.BROWS.size(): bo.append([i, Looks.BROWS[i]])
	_chips(o, "Brow shape", "brow", bo)
	_swatches(o, "Eye colour", "eye", Looks.EYE_COLS)
	var ho := []
	for i in Looks.HAIRS.size(): ho.append([Looks.HAIRS[i], Looks.HAIR_NAMES[i]])
	_chips(o, "Hair style", "hair", ho)
	_swatches(o, "Hair colour", "hc", Looks.HAIR_COLS)
	_chips(o, "Facial hair", "beard", [["none", "None"], ["stubble", "Stubble"], ["goatee", "Goatee"], ["full", "Full beard"]])
	var to := []
	for i in Looks.TOPS.size(): to.append([Looks.TOPS[i], Looks.TOP_NAMES[i]])
	_chips(o, "Top", "top", to)
	_swatches(o, "Top colour", "sh", Looks.SHIRT_COLS)
	_swatches(o, "Tie (shirt only)", "tie", Looks.TIE_COLS, true)
	_swatches(o, "Jacket", "jk", Looks.JACKET_COLS, true)
	_swatches(o, "Trousers or skirt colour", "p", Looks.PANTS_COLS)
	_chips(o, "Bottom", "bt", [["trousers", "Trousers"], ["skirt", "Skirt"]])
	_swatches(o, "Shoes", "sc", Looks.SHOE_COLS)
	_chips(o, "Shoe style", "shoe", [["shoe", "Shoes"], ["boot", "Boots"]])
	_chips(o, "Hat", "hat", [["none", "None"], ["cap", "Cap"], ["beanie", "Beanie"], ["brim", "Brimmed hat"]])
	_swatches(o, "Hat colour", "hatc", Looks.JACKET_COLS)
	_chips(o, "Glasses", "gl", [["none", "None"], ["round", "Round"], ["square", "Square"]])
	_chips(o, "Earrings", "ear", [["none", "None"], ["gold", "Gold"], ["silver", "Silver"]])
	_chips(o, "Necklace", "neck", [["none", "None"], ["gold", "Gold"], ["silver", "Silver"]])

# ---------------------------------------------------------------- actions
func _sync_widgets() -> void:
	for k in boxes:
		if boxes[k] is HSlider:
			(boxes[k] as HSlider).set_value_no_signal(look.face[String(k).substr(5)])
		else:
			_refill(k)

func _random() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	look = Looks.randomise(rng)
	_sync_widgets()
	_rebuild()

func _reset() -> void:
	look = Looks.default_look()
	_sync_widgets()
	_rebuild()

func _cancel() -> void:
	if person != null and is_instance_valid(person):
		person.queue_free()
	done_cb.call()

func _save() -> void:
	Looks.set_mine(look)
	if person != null and is_instance_valid(person):
		person.queue_free()
	done_cb.call()
