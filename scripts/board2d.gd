extends Control
## Shared 2D play board (Mark, 16 Dec): while a game is being played, every engine's board() cells are drawn flat and clean on
## screen. One renderer for all 40 games: plate (felt, wood or marble with a brass frame), gold-rimmed chips, bordered cards,
## engraved tiles, arrows, lit spots that pulse on your move, hover tips, drag or tap to move, a standings strip with the active
## player glowing, pop-in and slide animations, flashes and gold particles. The 3D set stays for intros, host, dealer and results.

const GOLD := Color("#d6b25e")
const GOLD2 := Color("#f1d48a")
const INK := Color("#f2ebe0")
const MUT := Color("#9d9186")
const TEAL := Color("#3fd0c0")

var world
var area := Rect2(20, 54, 920, 578)
var strip_y := 640.0
var kind := ""
var cells: Array = []
var title := ""
var head := ""
var prev: Dictionary = {}
var born: Dictionary = {}      # key -> {t0, from}
var flash: Dictionary = {}     # key -> t0
var tnow := 0.0
var first := true
var mykey := ""
var shown := false
var hov := -1
var held := -1
var held_pos := Vector2.ZERO
var drag_src := {}
var dragging := false
var press_pos := Vector2.ZERO
var lit_any := false
var my_turn := false
var players: Array = []         # {name, info, on, me}
var over := false
var over_t := 0.0
var parts: CPUParticles2D
var rain: CPUParticles2D
var boxes := {}
var layout := {}                # px per metre, origin
var tip_txt := ""
var _acc := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	parts = CPUParticles2D.new()
	parts.emitting = false; parts.one_shot = true; parts.explosiveness = 1.0
	parts.amount = 16; parts.lifetime = 0.7
	parts.direction = Vector2(0, -1); parts.spread = 180.0
	parts.initial_velocity_min = 60.0; parts.initial_velocity_max = 170.0
	parts.gravity = Vector2(0, 260); parts.scale_amount_min = 2.0; parts.scale_amount_max = 4.0
	parts.color = GOLD2
	add_child(parts)
	rain = CPUParticles2D.new()
	rain.emitting = false; rain.amount = 60; rain.lifetime = 2.4
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(450, 4)
	rain.direction = Vector2(0, 1); rain.spread = 18.0
	rain.initial_velocity_min = 90.0; rain.initial_velocity_max = 190.0
	rain.scale_amount_min = 2.0; rain.scale_amount_max = 5.0
	rain.color = GOLD2
	add_child(rain)

func _has_point(p: Vector2) -> bool:
	return visible and area.grow(8).has_point(p)

# ---------- state ----------
func want() -> bool:
	if G == null or G.S.is_empty() or G.S.get("stage", "") != "v8" or G.S.get("m") == null: return false
	if G.intro_on or (world != null and world.stood): return false
	return true

func sync() -> void:
	var w := want()
	if not w:
		if shown: _hide()
		return
	var M: Dictionary = G.S.m
	var E = G.TG.E(M.kind)
	var mi: int = G._mi()
	var key := "%s|%d" % [M.kind, int(G.S.get("day", 0))]
	if key != mykey:
		mykey = key; prev = {}; born = {}; flash = {}; first = true; over = false; over_t = 0.0; rain.emitting = false
	var bd: Dictionary = E.board(M.st, mi, M.get("sel", []))
	kind = str(M.kind)
	cells = bd.cells
	title = str(E.TITLE)
	var info: Array = bd.get("info", [])
	head = str(info[0]) if info.size() > 0 else ""
	var tn: Array = E.turn(M.st)
	my_turn = mi >= 0 and not M.st.over and tn.has(mi)
	lit_any = false
	if my_turn:
		for c in cells:
			if str(c.get("act", "")) != "" or str(c.get("sel", "")) != "": lit_any = true; break
	players = []
	for i in int(M.st.n):
		var nm: String = str(M.st.players[i].name)
		var inf := ""
		if E.has_method("seat_info"): inf = str(E.seat_info(M.st, i))
		if inf.begins_with(nm): inf = inf.substr(nm.length()).strip_edges()
		players.append({"name": nm, "info": inf, "on": tn.has(i) and not M.st.over and (tn.size() <= 2 or i == mi), "me": i == mi})
	_diff()
	if M.st.over and not over:
		over = true; over_t = 0.0
		rain.emitting = true
		rain.position = Vector2(area.position.x + area.size.x * 0.5, area.position.y)
	_layout()
	if not shown: _show()
	hov = -1
	queue_redraw()

func _show() -> void:
	shown = true
	visible = true
	pivot_offset = size * 0.5
	modulate.a = 0.0; scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.5)
	tw.tween_property(self, "scale", Vector2.ONE, 0.5)

func _hide() -> void:
	shown = false
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_property(self, "scale", Vector2(1.03, 1.03), 0.4)
	tw.chain().tween_callback(func(): if not shown: visible = false)

func _ckey(c: Dictionary) -> String:
	return "%d,%d,%d,%d" % [roundi(float(c.x) * 1000.0), roundi(float(c.z) * 1000.0), roundi(float(c.w) * 1000.0), roundi(float(c.d) * 1000.0)]

func _stone(c: Dictionary) -> bool:
	return float(c.w) <= 0.2 and absf(float(c.w) - float(c.d)) < 0.01 and float(c.get("h", 0.01)) >= 0.035
func _card(c: Dictionary) -> bool:
	var t: String = str(c.get("txt", "")).strip_edges()
	var fd: bool = bool(c.get("down", false)) or t == "?" or t == "??" or t == "#"
	return not _stone(c) and float(c.get("h", 0.01)) <= 0.03 and float(c.w) >= 0.05 and float(c.w) <= 0.2 and float(c.d) >= 0.05 and float(c.d) <= 0.3 and (t != "" or fd or c.has("gl"))
func _tile(c: Dictionary) -> bool:
	return not _stone(c) and float(c.get("h", 0.01)) >= 0.02 and float(c.w) <= 0.2 and float(c.d) <= 0.2 and str(c.get("txt", "")) != ""

func _diff() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cur := {}
	var gone: Array = []
	for c in cells: cur[_ckey(c)] = c
	for k in prev:
		if not cur.has(k): gone.append(prev[k])
	var bursts := 0
	var idx := 0
	var big: bool = cells.size() > 260
	for c in cells:
		var k := _ckey(c)
		idx += 1
		if first:
			if not big: born[k] = {"t0": now + minf(float(idx) * 0.012, 0.5), "from": Vector2.ZERO}
			continue
		if not prev.has(k):
			var src := Vector2.ZERO
			if _stone(c) or _card(c):
				for g in gone:
					if str(g.col) == str(c.col) and _stone(g) == _stone(c):
						src = Vector2(float(g.x), float(g.z)); gone.erase(g); break
			born[k] = {"t0": now, "from": src}
			if bursts < 5 and not big and (_stone(c) or _card(c)):
				bursts += 1
				_burst(Vector2(float(c.x), float(c.z)))
		else:
			var p: Dictionary = prev[k]
			if str(p.col) != str(c.col) or str(p.get("txt", "")) != str(c.get("txt", "")):
				flash[k] = now
	prev = cur
	first = false

func _burst(m: Vector2) -> void:
	if not layout.has("s"): return
	parts.position = _px(m)
	parts.restart(); parts.emitting = true

# ---------- layout ----------
func _layout() -> void:
	var vs := get_viewport_rect().size
	var rows: int = 1 if players.size() <= 8 else 2
	var strip_h := 40.0 * rows
	strip_y = vs.y - 100.0 - strip_h
	area = Rect2(20, 54, vs.x - 480.0, strip_y - 54.0 - 8.0)
	area.size.x = maxf(area.size.x, 300.0)
	if cells.is_empty(): return
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for c in cells:
		x0 = minf(x0, float(c.x) - float(c.w) * 0.5); x1 = maxf(x1, float(c.x) + float(c.w) * 0.5)
		z0 = minf(z0, float(c.z) - float(c.d) * 0.5); z1 = maxf(z1, float(c.z) + float(c.d) * 0.5)
	var bw := maxf(x1 - x0, 0.1); var bh := maxf(z1 - z0, 0.1)
	var pad := 0.06
	var inner := area.grow(-46.0)
	inner.position.y += 18.0; inner.size.y -= 18.0
	var s := minf(inner.size.x / (bw + pad * 2.0), inner.size.y / (bh + pad * 2.0))
	s = minf(s, 1500.0)
	var c0 := inner.get_center()
	layout = {"s": s, "ox": c0.x - (x0 + bw * 0.5) * s, "oy": c0.y - (z0 + bh * 0.5) * s, "x0": x0, "x1": x1, "z0": z0, "z1": z1, "pad": pad}

func _px(m: Vector2) -> Vector2:
	return Vector2(float(layout.ox) + m.x * float(layout.s), float(layout.oy) + m.y * float(layout.s))

func _rect(c: Dictionary) -> Rect2:
	var s: float = layout.s
	var cc := _px(Vector2(float(c.x), float(c.z)))
	var sz := Vector2(float(c.w), float(c.d)) * s
	return Rect2(cc - sz * 0.5, sz)

# ---------- input ----------
func _hit(p: Vector2, only_lit: bool) -> int:
	if cells.is_empty() or not layout.has("s"): return -1
	var best := -1
	var bd := 1e9
	for k in cells.size():
		var c: Dictionary = cells[k]
		var lit: bool = str(c.get("act", "")) != "" or str(c.get("sel", "")) != ""
		if only_lit and not lit: continue
		var r := _rect(c).grow(3.0)
		if r.has_point(p):
			var d := (r.get_center() - p).length()
			if d <= bd: bd = d; best = k
	return best

func _tok(c: Dictionary) -> String:
	return str(c.act) if str(c.get("act", "")) != "" else str(c.get("sel", ""))

func _gui_input(ev: InputEvent) -> void:
	if not shown: return
	if ev is InputEventMouseMotion:
		var p: Vector2 = (ev as InputEventMouseMotion).position
		if dragging: held_pos = p
		elif p.distance_to(press_pos) > 10.0 and not drag_src.is_empty(): dragging = true; held_pos = p
		var h := _hit(p, false)
		if h != hov:
			hov = h
			var c: Dictionary = cells[h] if h >= 0 else {}
			tip_txt = str(c.get("tip", c.get("txt", ""))).strip_edges() if h >= 0 else ""
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (h >= 0 and _tok(c) != "" and my_turn) else Control.CURSOR_ARROW
		queue_redraw()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var p2: Vector2 = (ev as InputEventMouseButton).position
		if (ev as InputEventMouseButton).pressed:
			var k := _hit(p2, true)
			if k < 0: return
			var c: Dictionary = cells[k]
			press_pos = p2
			drag_src = c.duplicate() if str(c.get("act", "")) == "" and str(c.get("sel", "")) != "" else {}
			G.snd("stone") if G.has_method("snd") else null
			G.v8_pick(_tok(c))
		else:
			if dragging and not drag_src.is_empty():
				var k2 := _hit(p2, true)
				var ok := false
				if k2 >= 0:
					var c2: Dictionary = cells[k2]
					if _ckey(c2) != _ckey(drag_src):
						G.v8_pick(_tok(c2)); ok = true
				if not ok: G.v8_back()
			dragging = false; drag_src = {}
			queue_redraw()

func _process(delta: float) -> void:
	if not visible: return
	if over: over_t += delta
	_acc += delta
	var busy := not born.is_empty() or not flash.is_empty() or my_turn or over or dragging
	if busy and _acc >= 0.033:
		_acc = 0.0
		var now := Time.get_ticks_msec() / 1000.0
		for k in born.keys():
			if now - float(born[k].t0) > 0.8: born.erase(k)
		for k in flash.keys():
			if now - float(flash[k]) > 0.7: flash.erase(k)
		queue_redraw()

# ---------- drawing ----------
func _sb(fill: Color, border: Color, bw: int, rad: int, shadow: int = 0) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d|%d" % [fill.to_html(), border.to_html(), bw, rad, shadow]
	if boxes.has(key): return boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(rad)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	if shadow > 0:
		sb.shadow_size = shadow; sb.shadow_color = Color(0, 0, 0, 0.4); sb.shadow_offset = Vector2(0, shadow * 0.4)
	boxes[key] = sb
	return sb

func _font() -> Font:
	return get_theme_default_font()

## draw text centred in a rect, wrapped on spaces, font shrinks to fit, with a soft outline
func _text(r: Rect2, t: String, col: Color, maxf_: int = 26, minf_: int = 8) -> void:
	if t == "": return
	var f := _font()
	var lines: PackedStringArray = t.split("\n")
	var fs := maxf_
	var out: Array = []
	while fs >= minf_:
		out = []
		for ln in lines:
			var cur := ""
			for wd in ln.split(" "):
				var trial := wd if cur == "" else cur + " " + wd
				if cur != "" and f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x:
					out.append(cur); cur = wd
				else: cur = trial
			out.append(cur)
		var ok := float(out.size()) * float(fs) * 1.15 <= r.size.y
		for o in out:
			if f.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x + 1.0: ok = false
		if ok: break
		fs -= 1
	fs = maxi(fs, minf_)
	var lh := float(fs) * 1.15
	var y0 := r.position.y + (r.size.y - lh * out.size()) * 0.5 + float(fs) * 0.92
	var oc := Color(0, 0, 0, 0.55) if col.get_luminance() > 0.5 else Color(1, 1, 1, 0.35)
	for i in out.size():
		var w := f.get_string_size(out[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := Vector2(r.position.x + (r.size.x - w) * 0.5, y0 + lh * i)
		if fs >= 12: draw_string_outline(f, pos, out[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, oc)
		draw_string(f, pos, out[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _ink(base: Color) -> Color:
	return Color("#f6f0e4") if base.get_luminance() < 0.42 else Color("#1a1012")

func _draw() -> void:
	if not visible or cells.is_empty() or not layout.has("s"): return
	var vs := get_viewport_rect().size
	var now := Time.get_ticks_msec() / 1000.0
	# backdrop: deep purple wash with a vignette, the studio fades behind it
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.055, 0.04, 0.085, 1.0))
	for i in 7:
		var a := 0.05 - float(i) * 0.006
		draw_circle(Vector2(area.get_center().x, area.get_center().y), area.size.x * (0.55 - float(i) * 0.07), Color(0.42, 0.3, 0.62, maxf(a, 0.0)))
	draw_rect(Rect2(0, 0, vs.x, 52), Color(0, 0, 0, 0.0))
	# header: game title and the state line
	var f := _font()
	draw_string(f, Vector2(area.position.x + 8, area.position.y + 10), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
	if head != "":
		var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, Vector2(area.end.x - 8 - hw, area.position.y + 10), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	_plate()
	var s: float = layout.s
	# dim everything that cannot be used while it is your move
	for k in cells.size():
		var c: Dictionary = cells[k]
		var ck := _ckey(c)
		var r := _rect(c)
		var a := 1.0
		var sc := 1.0
		var off := Vector2.ZERO
		if born.has(ck):
			var u := clampf((now - float(born[ck].t0)) / 0.38, 0.0, 1.0)
			if u <= 0.0 and Vector2(born[ck].from) == Vector2.ZERO: a = 0.0
			var e := 1.0 + 1.70158 * pow(u - 1.0, 3.0) + 2.70158 * pow(u - 1.0, 2.0) if u < 1.0 else 1.0   # easeOutBack
			if Vector2(born[ck].from) != Vector2.ZERO:
				var fp: Vector2 = _px(born[ck].from)
				off = (fp - r.get_center()) * (1.0 - clampf(u * 1.15, 0.0, 1.0))
				off.y -= sin(u * PI) * 10.0
			else:
				sc = maxf(e, 0.0)
		if a <= 0.0 or sc <= 0.0: continue
		var rr := Rect2(r.get_center() - r.size * 0.5 * sc + off, r.size * sc)
		var lit: bool = my_turn and (str(c.get("act", "")) != "" or str(c.get("sel", "")) != "")
		var dim: bool = lit_any and not lit
		var fl := 0.0
		if flash.has(ck): fl = 1.0 - clampf((now - float(flash[ck])) / 0.6, 0.0, 1.0)
		_cell(c, rr, lit, dim, fl, k == hov and not dragging)
	# hover tip
	if hov >= 0 and hov < cells.size() and tip_txt != "" and not dragging:
		var r2 := _rect(cells[hov])
		var tw := f.get_string_size(tip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18
		var tr_ := Rect2(Vector2(clampf(r2.get_center().x - tw * 0.5, 4.0, vs.x - tw - 4.0), maxf(r2.position.y - 34.0, 4.0)), Vector2(tw, 26))
		draw_style_box(_sb(Color(0.06, 0.04, 0.07, 0.94), GOLD, 1, 6, 6), tr_)
		draw_string(f, tr_.position + Vector2(9, 18), tip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	# the piece in hand follows the cursor
	if dragging and not drag_src.is_empty():
		var hr := Rect2(held_pos - Vector2(float(drag_src.w), float(drag_src.d)) * s * 0.5, Vector2(float(drag_src.w), float(drag_src.d)) * s)
		_cell(drag_src, hr.grow(4), true, false, 0.0, false)
	_strip()
	# a quiet reminder when it is not your move
	if over:
		var u := clampf(over_t / 0.6, 0.0, 1.0)
		var ft := "FINISHED"
		var fw := f.get_string_size(ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(f, Vector2(area.get_center().x - fw * 0.5, area.position.y + 38), ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(GOLD2, u))

func _plate() -> void:
	var s: float = layout.s
	var pad := float(layout.pad) * s
	var pr := Rect2(_px(Vector2(layout.x0, layout.z0)) - Vector2(pad, pad), Vector2(float(layout.x1) - float(layout.x0), float(layout.z1) - float(layout.z0)) * s + Vector2(pad, pad) * 2.0)
	var look: Array = world.V8_LOOK.get(kind, ["felt", 0x1c2a2e]) if world != null else ["felt", 0x1c2a2e]
	var base := Color.hex((int(look[1]) << 8) | 0xff)
	var rad := int(clampf(pad * 0.9, 8.0, 26.0))
	draw_style_box(_sb(Color(0.78, 0.62, 0.3), Color(0.98, 0.86, 0.5), 2, rad + 5, 22), pr.grow(7))
	draw_style_box(_sb(base.darkened(0.15), base.lightened(0.18), 2, rad, 0), pr)
	# surface: a soft light from above, felt grain, wood grain or marble veins
	var n := 14
	for i in n:
		var u := float(i) / float(n)
		draw_rect(Rect2(pr.position.x + 4, pr.position.y + 4 + pr.size.y * u * 0.5, pr.size.x - 8, pr.size.y * 0.5 / float(n) + 1), Color(1, 1, 1, 0.045 * (1.0 - u)))
	var mat := str(look[0])
	if mat == "wood":
		var yy := pr.position.y + 10
		var j := 0
		while yy < pr.end.y - 8:
			draw_line(Vector2(pr.position.x + 8, yy), Vector2(pr.end.x - 8, yy + sin(float(j) * 1.7) * 3.0), Color(0, 0, 0, 0.13), 1.5, true)
			yy += 9.0 + float(j % 3) * 4.0; j += 1
	elif mat == "marble":
		for j in 7:
			var p0 := pr.position + Vector2(pr.size.x * (0.1 + 0.13 * float(j)), 0)
			draw_polyline(PackedVector2Array([p0, p0 + Vector2(pr.size.x * 0.12, pr.size.y * 0.35), p0 + Vector2(-pr.size.x * 0.05, pr.size.y * 0.7), p0 + Vector2(pr.size.x * 0.1, pr.size.y)]), Color(1, 1, 1, 0.06), 2.0, true)
	else:
		var gx := pr.position.x + 8
		while gx < pr.end.x - 8:
			draw_line(Vector2(gx, pr.position.y + 6), Vector2(gx, pr.end.y - 6), Color(1, 1, 1, 0.022), 1.0)
			gx += 7.0
	# brass inlay line and corner studs
	draw_style_box(_sb(Color(0, 0, 0, 0), Color(GOLD, 0.7), 1, maxi(rad - 3, 3), 0), pr.grow(-5))
	for q in [pr.position + Vector2(9, 9), Vector2(pr.end.x - 9, pr.position.y + 9), Vector2(pr.position.x + 9, pr.end.y - 9), pr.end - Vector2(9, 9)]:
		draw_circle(q, 3.2, GOLD2); draw_circle(q, 1.4, Color(0.4, 0.3, 0.1))

func _cell(c: Dictionary, r: Rect2, lit: bool, dim: bool, fl: float, hover: bool) -> void:
	var base := Color(str(c.col))
	if dim: base = base.darkened(0.25)
	var t: String = str(c.get("txt", "")).strip_edges()
	var ctr := r.get_center()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 4.2)
	var small: bool = cells.size() > 260
	if str(c.get("gl", "")) == "ring":
		_ring(r)
		return
	if str(c.get("gl", "")) == "seat":
		_seat(c, r, lit, dim, fl, hover, pulse)
		return
	if _stone(c):
		var rad := minf(r.size.x, r.size.y) * 0.5 * 0.94
		if not small:
			draw_circle(ctr + Vector2(2, 3.5), rad, Color(0, 0, 0, 0.38))
		# gold rim, notched edge, body, groove, highlight
		draw_circle(ctr, rad, Color("#c9a24a") if not dim else Color("#8a7234"))
		draw_circle(ctr, rad * 0.88, Color("#f1d48a") if not dim else Color("#a89050"))
		if not small:
			for i in 12:
				var a := float(i) * TAU / 12.0
				draw_arc(ctr, rad * 0.94, a, a + 0.2, 4, Color(0.45, 0.33, 0.1, 0.8), maxf(rad * 0.1, 1.0))
		draw_circle(ctr, rad * 0.74, base)
		draw_arc(ctr, rad * 0.58, 0, TAU, 28, Color(0, 0, 0, 0.3), maxf(rad * 0.06, 1.0), true)
		draw_arc(ctr, rad * 0.8, PI * 1.05, PI * 1.55, 12, Color(1, 1, 1, 0.45), maxf(rad * 0.07, 1.0), true)
		_text(Rect2(ctr - Vector2(rad, rad) * 0.62, Vector2(rad, rad) * 1.24), t, _ink(base), 24, 8)
		if bool(c.get("mine", false)): draw_arc(ctr, rad + 2.0, 0, TAU, 32, TEAL, 2.5, true)
		if lit: _glow_circle(ctr, rad + 3.0, pulse)
		elif hover: draw_arc(ctr, rad + 2.0, 0, TAU, 32, Color(1, 1, 1, 0.7), 2.0, true)
		if fl > 0.0: draw_circle(ctr, rad * (1.0 + (1.0 - fl) * 0.7), Color(1, 1, 1, fl * 0.45))
		return
	if str(c.get("gl", "")) == "morris":
		_morris(r)
		return
	if str(c.get("gl", "")) == "mpoint":
		_mpoint(r, lit, hover, fl, pulse, str(c.get("gt2", "")) == "hint")
		return
	if str(c.get("gl", "")) == "knight":
		_knight(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "stack":
		_stack(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "dish":
		_dish(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "pip":
		_pip(c, r)
		return
	if str(c.get("gl", "")) == "numcard":
		_numcard(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "stock":
		_stock(c, r, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "monster":
		_monster(c, r, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "die":
		_die(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "stand":
		_stand(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "hex":
		_hex(c, r, base, lit, dim, fl, hover, pulse)
		return
	if str(c.get("gl", "")) == "fence":
		_fence(c, r, lit, dim, fl, hover, pulse)
		return
	var rad_px := int(clampf(minf(r.size.x, r.size.y) * 0.14, 2.0, 12.0))
	if c.has("ar") and not small:
		draw_style_box(_sb(base, base.lightened(0.25), 1, rad_px, 4), r)
		var d := Vector2(float(c.ar[0]), float(c.ar[1]))
		if d.length() > 0.001:
			d = d.normalized()
			var ln := minf(r.size.x, r.size.y) * 0.4
			var nrm := Vector2(-d.y, d.x)
			var tipp := ctr + d * ln
			var tail := ctr - d * ln * 0.7
			draw_colored_polygon(PackedVector2Array([tipp, ctr + d * ln * 0.1 + nrm * ln * 0.62, ctr + d * ln * 0.1 - nrm * ln * 0.62]), Color("#f4efe2"))
			draw_line(tail, ctr + d * ln * 0.1, Color("#f4efe2"), maxf(ln * 0.22, 2.0), true)
		if lit: _glow_rect(r, rad_px, pulse)
		elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.8), 2, rad_px, 0), r)
		return
	var fd: bool = bool(c.get("down", false)) or t == "?" or t == "??" or t == "#"
	if _card(c):
		# a playing card: pale border, inset face, face-down backs carry a diamond lattice
		draw_style_box(_sb(Color("#efe6d2") if not dim else Color("#a8a090"), Color(0, 0, 0, 0.25), 1, rad_px + 2, 0 if small else 7), r)
		var inner := r.grow(-maxf(r.size.x * 0.06, 2.0))
		draw_style_box(_sb(base, base.darkened(0.3), 1, rad_px, 0), inner)
		if fd:
			var dc := base.lightened(0.28)
			var hx := inner.size.x * 0.5; var hy := inner.size.y * 0.5
			for q in 3:
				var m := 1.0 - float(q) * 0.3
				draw_polyline(PackedVector2Array([ctr + Vector2(0, -hy * m), ctr + Vector2(hx * m, 0), ctr + Vector2(0, hy * m), ctr + Vector2(-hx * m, 0), ctr + Vector2(0, -hy * m)]), Color(dc, 0.7), 1.5, true)
			var bn := str(c.get("gt", ""))
			if bn != "":
				var br := minf(inner.size.x, inner.size.y) * 0.3
				draw_circle(ctr + Vector2(1, 2), br, Color(0, 0, 0, 0.35))
				draw_circle(ctr, br, Color("#c9a24a")); draw_circle(ctr, br * 0.84, Color("#f1d48a"))
				_text(Rect2(ctr - Vector2(br, br) * 0.8, Vector2(br, br) * 1.6), bn, Color("#3a2a0c"), 22, 8)
		elif c.has("gl"):
			if t != "":
				_glyph(str(c.gl), Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.72)), base, dim, str(c.get("gt", "")))
				_text(Rect2(inner.position.x, inner.position.y + inner.size.y * 0.72, inner.size.x, inner.size.y * 0.28), t, _ink(base), 18, 7)
			else:
				_glyph(str(c.gl), inner.grow(-1), base, dim, str(c.get("gt", "")))
		else:
			_text(inner.grow(-3), t, _ink(base), 26, 8)
	elif _tile(c):
		draw_style_box(_sb(base.lightened(0.12), base.darkened(0.45), 1, rad_px, 0 if small else 5), r)
		draw_style_box(_sb(base.darkened(0.1), base.darkened(0.25), 1, maxi(rad_px - 1, 2), 0), r.grow(-maxf(r.size.x * 0.1, 2.0)))
		_text(r.grow(-3), t, _ink(base), 26, 8)
	else:
		# board cell: satin square with a lit top edge
		if small:
			draw_rect(r, base)
			draw_rect(r, base.darkened(0.45), false, 1.0)
		else:
			draw_style_box(_sb(base, base.lightened(0.16) if not dim else base.lightened(0.05), 1, rad_px, 0), r)
			draw_line(r.position + Vector2(rad_px, 1.5), Vector2(r.end.x - rad_px, r.position.y + 1.5), Color(1, 1, 1, 0.18), 1.5, true)
		if c.has("gl"):
			var gr := r.grow(-2)
			if t != "":
				_glyph(str(c.gl), Rect2(gr.position, Vector2(gr.size.x, gr.size.y * 0.6)), base, dim, str(c.get("gt", "")))
				_text(Rect2(gr.position.x, gr.position.y + gr.size.y * 0.6, gr.size.x, gr.size.y * 0.4), t, _ink(base), 22, 8)
			else:
				_glyph(str(c.gl), gr, base, dim, str(c.get("gt", "")))
		else:
			_text(r.grow(-2), t, _ink(base), 24, 8)
	if bool(c.get("mine", false)): draw_style_box(_sb(Color(0, 0, 0, 0), TEAL, 3, rad_px, 0), r.grow(1.5))
	if lit: _glow_rect(r, rad_px, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad_px, 0), r)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.5), Color(0, 0, 0, 0), 0, rad_px, 0), r)

# a pointy-top hexagon tile for Hexagon: gold rim, bevelled body, big text, small corner label in gt
func _hex_pts(ctr: Vector2, rad: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 6:
		var a := -PI * 0.5 + float(i) * TAU / 6.0
		p.append(ctr + Vector2(cos(a), sin(a)) * rad)
	return p

func _hex(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var ctr := r.get_center()
	var rad := r.size.x / sqrt(3.0) * 0.98
	var sh := PackedVector2Array()
	for q in _hex_pts(ctr, rad): sh.append(q + Vector2(2, 3.5))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.4))
	var rim := Color("#c9a24a") if not dim else Color("#8a7234")
	draw_colored_polygon(_hex_pts(ctr, rad), rim)
	draw_colored_polygon(_hex_pts(ctr, rad * 0.9), Color("#f1d48a") if not dim else Color("#a89050"))
	draw_colored_polygon(_hex_pts(ctr, rad * 0.8), base)
	# upper half a touch lighter, like a lit bevel
	var top := PackedVector2Array([ctr + Vector2(0, -rad * 0.8), ctr + Vector2(rad * 0.69, -rad * 0.4), ctr + Vector2(rad * 0.69, 0), ctr + Vector2(-rad * 0.69, 0), ctr + Vector2(-rad * 0.69, -rad * 0.4)])
	draw_colored_polygon(top, Color(1, 1, 1, 0.07))
	draw_polyline(PackedVector2Array([ctr + Vector2(-rad * 0.69, -rad * 0.4), ctr + Vector2(0, -rad * 0.8), ctr + Vector2(rad * 0.69, -rad * 0.4)]), Color(1, 1, 1, 0.4), maxf(rad * 0.05, 1.0), true)
	var t: String = str(c.get("txt", "")).strip_edges()
	var small := str(c.get("gt", ""))
	var ink := _ink(base)
	if small != "":
		_text(Rect2(ctr + Vector2(-rad * 0.5, -rad * 0.62), Vector2(rad, rad * 0.4)), small, Color(ink, 0.75), 16, 7)
		_text(Rect2(ctr + Vector2(-rad * 0.6, -rad * 0.2), Vector2(rad * 1.2, rad * 0.95)), t, ink, 40, 10)
	else:
		_text(Rect2(ctr - Vector2(rad, rad) * 0.62, Vector2(rad, rad) * 1.24), t, ink, 44, 10)
	if bool(c.get("mine", false)): draw_polyline(PackedVector2Array(_hex_pts(ctr, rad + 2.0) + PackedVector2Array([_hex_pts(ctr, rad + 2.0)[0]])), TEAL, 3.0, true)
	if lit:
		var pl := PackedVector2Array(_hex_pts(ctr, rad + 3.0))
		pl.append(pl[0])
		draw_polyline(pl, Color(GOLD2, 0.5 + 0.5 * pulse), 3.0, true)
	elif hover:
		var ph := PackedVector2Array(_hex_pts(ctr, rad + 2.0))
		ph.append(ph[0])
		draw_polyline(ph, Color(1, 1, 1, 0.8), 2.0, true)
	if fl > 0.0: draw_colored_polygon(_hex_pts(ctr, rad), Color(1, 1, 1, fl * 0.5))

# a wall segment: gold-capped timber rail with posts; a slot (sel) is a glowing ghost of the same rail
func _fence(c: Dictionary, r: Rect2, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var horiz: bool = r.size.x >= r.size.y
	var ghost: bool = str(c.get("sel", "")) != "" and str(c.get("gt", "")) == "slot"
	var th := minf(r.size.x, r.size.y)
	var ctr := r.get_center()
	var rr := Rect2(ctr - (Vector2(r.size.x, maxf(th, 8.0)) if horiz else Vector2(maxf(th, 8.0), r.size.y)) * 0.5, Vector2(r.size.x, maxf(th, 8.0)) if horiz else Vector2(maxf(th, 8.0), r.size.y))
	if ghost:
		draw_style_box(_sb(Color(GOLD2, 0.18 + 0.22 * pulse), Color(GOLD2, 0.9), 2, 4, 0), rr.grow(3))
		return
	draw_style_box(_sb(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 4, 0), Rect2(rr.position + Vector2(2, 3), rr.size))
	var wood := Color("#b97c3c") if not dim else Color("#7a5530")
	draw_style_box(_sb(wood, Color("#5a3414"), 1, 4, 0), rr)
	if horiz:
		draw_line(rr.position + Vector2(4, rr.size.y * 0.3), Vector2(rr.end.x - 4, rr.position.y + rr.size.y * 0.3), Color(1, 1, 1, 0.3), 1.5)
		for ex in [rr.position.x + 1.0, rr.end.x - 1.0]:
			draw_circle(Vector2(ex, ctr.y), rr.size.y * 0.75, Color("#f1d48a")); draw_circle(Vector2(ex, ctr.y), rr.size.y * 0.35, Color("#6a4c14"))
	else:
		draw_line(rr.position + Vector2(rr.size.x * 0.3, 4), Vector2(rr.position.x + rr.size.x * 0.3, rr.end.y - 4), Color(1, 1, 1, 0.3), 1.5)
		for ey in [rr.position.y + 1.0, rr.end.y - 1.0]:
			draw_circle(Vector2(ctr.x, ey), rr.size.x * 0.75, Color("#f1d48a")); draw_circle(Vector2(ctr.x, ey), rr.size.x * 0.35, Color("#6a4c14"))
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.6), Color(0, 0, 0, 0), 0, 4, 0), rr)

# a six-sided die: ivory or coloured body, drop shadow, pips (or a question mark when hidden)
# a porter stand for Heavy 13: header, stacked rocks and a gauge up to the limit; gt is "total:rocks:limit"
func _stand(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var parts_: PackedStringArray = str(c.get("gt", "0:0:13")).split(":")
	var tot := int(parts_[0]); var cubes := int(parts_[1]); var lim := maxi(int(parts_[2]), 1)
	var rad := int(clampf(r.size.x * 0.08, 3.0, 12.0))
	var b := base.darkened(0.25) if dim else base
	draw_style_box(_sb(Color(0, 0, 0, 0.4), Color(0, 0, 0, 0), 0, rad, 0), Rect2(r.position + Vector2(2, 4), r.size))
	draw_style_box(_sb(b.darkened(0.35), b.lightened(0.3), 2, rad, 0), r)
	var head := Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.22)
	draw_style_box(_sb(b, b.lightened(0.2), 1, rad, 0), head.grow(-3))
	_text(head.grow(-5), str(c.get("txt", "")), _ink(b), 22, 8)
	var body := Rect2(r.position.x + r.size.x * 0.08, head.end.y + r.size.y * 0.03, r.size.x * 0.84, r.size.y * 0.72)
	var gw := body.size.x * 0.24
	var gauge := Rect2(body.end.x - gw, body.position.y, gw, body.size.y)
	var rocks := Rect2(body.position.x, body.position.y, body.size.x - gw - 6.0, body.size.y)
	# rocks stack from the base, as many as the stand holds
	var n := mini(cubes, 9)
	var rh := rocks.size.y / 9.0
	for k in n:
		var rr := Rect2(rocks.position.x + 4.0 + float((k * 7) % 5) * 1.5, rocks.end.y - rh * float(k + 1) + 1.0, rocks.size.x - 10.0, rh - 2.0)
		var g := Color("#b8b0a0").darkened(0.06 * float(k % 3))
		draw_style_box(_sb(g, g.darkened(0.45), 1, 3, 0), rr)
		draw_line(rr.position + Vector2(4, 2), Vector2(rr.end.x - 4, rr.position.y + 2), Color(1, 1, 1, 0.35), 1.5, true)
	if cubes > 9: _text(Rect2(rocks.position.x, rocks.position.y, rocks.size.x, rh), "+%d" % (cubes - 9), Color("#f6f0e4"), 18, 8)
	# gauge: filled to the total, red when close to the limit
	draw_rect(gauge, Color(0, 0, 0, 0.5))
	var fh := gauge.size.y * clampf(float(tot) / float(lim), 0.0, 1.0)
	var near := tot >= lim - 2
	var fc := Color("#e0503c") if near else Color("#f1d48a")
	if fh > 0.0: draw_rect(Rect2(gauge.position.x + 2, gauge.end.y - fh, gauge.size.x - 4, fh), fc)
	for q in lim + 1:
		var yy := gauge.end.y - gauge.size.y * float(q) / float(lim)
		draw_line(Vector2(gauge.position.x, yy), Vector2(gauge.position.x + (gauge.size.x * 0.5 if q % 5 else gauge.size.x), yy), Color(1, 1, 1, 0.45), 1.0)
	draw_rect(gauge, Color("#f1d48a"), false, 1.5)
	if lit: _glow_rect(r, rad, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad, 0), r)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.5), Color(0, 0, 0, 0), 0, rad, 0), r)

# Knight Run: a gold chip carrying a horse-head silhouette (gt "k"), or a small gold hint dot on a reachable square (gt "hint")
func _knight(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var rad_px := int(clampf(minf(r.size.x, r.size.y) * 0.14, 2.0, 12.0))
	var ctr := r.get_center()
	draw_style_box(_sb(base, base.lightened(0.16), 1, rad_px, 0), r)
	draw_line(r.position + Vector2(rad_px, 1.5), Vector2(r.end.x - rad_px, r.position.y + 1.5), Color(1, 1, 1, 0.18), 1.5, true)
	var gt := str(c.get("gt", ""))
	var u := minf(r.size.x, r.size.y) * 0.5
	if gt == "k":
		draw_circle(ctr + Vector2(2, 3.5), u * 0.8, Color(0, 0, 0, 0.4))
		draw_circle(ctr, u * 0.8, Color("#c9a24a")); draw_circle(ctr, u * 0.68, Color("#f1d48a"))
		var pts := [[-0.30, 0.46], [-0.22, 0.0], [-0.34, -0.12], [-0.26, -0.40], [-0.06, -0.56], [0.04, -0.70], [0.14, -0.52], [0.34, -0.22], [0.40, -0.04], [0.22, 0.04], [0.14, -0.12], [0.06, 0.02], [0.14, 0.20], [0.30, 0.46]]
		var P := PackedVector2Array()
		for q in pts: P.append(ctr + Vector2(float(q[0]), float(q[1])) * u * 1.1)
		draw_colored_polygon(P, Color("#3a2a0c"))
		draw_circle(ctr + Vector2(0.06, -0.34) * u * 1.1, maxf(u * 0.05, 1.5), Color("#f1d48a"))
	elif gt == "hint":
		var rr := u * (0.2 + 0.05 * pulse)
		draw_circle(ctr, rr, Color(0.95, 0.83, 0.5, 0.85))
		draw_arc(ctr, rr + 2.0, 0, TAU, 20, Color(1, 1, 1, 0.35), 1.5, true)
	if lit: _glow_rect(r, rad_px, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad_px, 0), r)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.5), Color(0, 0, 0, 0), 0, rad_px, 0), r)

# Line of Four: a square with up to three gold-rimmed chips stacked bottom to top; gt is the colour hex list, bottom first
func _stack(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var rad_px := int(clampf(minf(r.size.x, r.size.y) * 0.1, 3.0, 12.0))
	var ctr := r.get_center()
	draw_style_box(_sb(base.darkened(0.1), base.lightened(0.2), 1, rad_px, 4), r)
	draw_line(r.position + Vector2(rad_px, 1.5), Vector2(r.end.x - rad_px, r.position.y + 1.5), Color(1, 1, 1, 0.2), 1.5, true)
	var cols: PackedStringArray = str(c.get("gt", "")).split(",", false)
	var u := minf(r.size.x, r.size.y) * 0.5
	var rad := u * 0.62
	var step := u * 0.3
	var y0 := ctr.y + u * 0.2 - step * float(maxi(cols.size() - 1, 0)) * 0.5
	for k in cols.size():
		var cc := Color(cols[k])
		if dim: cc = cc.darkened(0.25)
		var p := Vector2(ctr.x, y0 - step * float(k) + (0.0 if fl <= 0.0 or k < cols.size() - 1 else -fl * u * 0.25))
		draw_circle(p + Vector2(2, 3.5), rad, Color(0, 0, 0, 0.35))
		draw_circle(p + Vector2(0, step * 0.5), rad, Color("#8a6c24"))
		draw_rect(Rect2(p.x - rad, p.y, rad * 2.0, step * 0.5), Color("#8a6c24"))
		draw_circle(p, rad, Color("#c9a24a")); draw_circle(p, rad * 0.9, Color("#f1d48a"))
		draw_circle(p, rad * 0.74, cc)
		draw_arc(p, rad * 0.56, 0, TAU, 24, Color(0, 0, 0, 0.3), maxf(rad * 0.06, 1.0), true)
		draw_arc(p, rad * 0.8, PI * 1.05, PI * 1.55, 10, Color(1, 1, 1, 0.45), maxf(rad * 0.07, 1.0), true)
		if k == cols.size() - 1 and bool(c.get("mine", false)):
			draw_arc(p, rad + 2.5, 0, TAU, 28, TEAL, 2.5, true)
	if str(c.get("gt2", "")) == "hint" and cols.is_empty():
		var hr := u * (0.16 + 0.04 * pulse)
		draw_circle(ctr, hr, Color(0.95, 0.83, 0.5, 0.8))
	if lit: _glow_rect(r, rad_px, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad_px, 0), r)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.35), Color(0, 0, 0, 0), 0, rad_px, 0), r)

# Morris board: engraved nested squares on a satin panel; the 7x7 lattice spans the middle 0.9 of the cell width
func _morris(r: Rect2) -> void:
	draw_style_box(_sb(Color("#7a6648"), Color("#d6b25e"), 2, 16, 10), r)
	draw_style_box(_sb(Color("#8a7454"), Color("#5a4630"), 1, 12, 0), r.grow(-8))
	var u := r.size.x / 1.06 * 0.15
	var o := r.get_center() - Vector2(u * 3.0, u * 3.0)
	var ink := Color("#2a1a0c")
	for q in 3:
		var a := o + Vector2(u, u) * float(q)
		var sz := Vector2(u, u) * float(6 - 2 * q)
		draw_rect(Rect2(a + Vector2(1.5, 2.0), sz), Color(1, 1, 1, 0.16), false, 3.0)
		draw_rect(Rect2(a, sz), ink, false, 3.0)
	for e in [[Vector2(3, 0), Vector2(3, 2)], [Vector2(3, 4), Vector2(3, 6)], [Vector2(0, 3), Vector2(2, 3)], [Vector2(4, 3), Vector2(6, 3)]]:
		draw_line(o + (e[0] as Vector2) * u + Vector2(1.5, 2.0), o + (e[1] as Vector2) * u + Vector2(1.5, 2.0), Color(1, 1, 1, 0.16), 3.0, true)
		draw_line(o + (e[0] as Vector2) * u, o + (e[1] as Vector2) * u, ink, 3.0, true)

func _ring(r: Rect2) -> void:
	var ctr := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.5
	draw_circle(ctr + Vector2(0, 5), rad, Color(0, 0, 0, 0.35))
	draw_circle(ctr, rad, Color("#d6b25e"))
	draw_circle(ctr, rad * 0.975, Color("#2c2438"))
	draw_circle(ctr, rad * 0.8, Color("#241d2e"))
	draw_arc(ctr, rad * 0.8, 0, TAU, 64, Color("#d6b25e", 0.6), 2.0, true)
	draw_arc(ctr, rad * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.08), 2.0, true)
	var t := Time.get_ticks_msec() / 1000.0
	for k in 3:
		var a := t * 0.35 + float(k) * TAU / 3.0
		draw_arc(ctr, rad * 0.3, a, a + 1.4, 16, Color("#8fd16a", 0.35), 3.0, true)
	_text(Rect2(ctr - Vector2(rad, rad) * 0.3, Vector2(rad, rad) * 0.6), "THE OUTBREAK", Color(GOLD, 0.7), 18, 8)

func _seat(c: Dictionary, r: Rect2, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var st: String = str(c.get("gs", ""))
	var dead: bool = st == "dead"
	var rad := minf(r.size.x * 0.5, r.size.y * 0.36)
	var ctr := Vector2(r.get_center().x, r.position.y + rad + 1.0)
	var base := Color(str(c.col))
	if dead: base = Color("#3a3232")
	elif dim: base = base.darkened(0.3)
	draw_circle(ctr + Vector2(2, 3.5), rad, Color(0, 0, 0, 0.4))
	draw_circle(ctr, rad, Color("#c9a24a") if not dead else Color("#6a5a3a"))
	draw_circle(ctr, rad * 0.88, Color("#f1d48a") if not dead else Color("#8a7a5a"))
	draw_circle(ctr, rad * 0.74, base)
	draw_arc(ctr, rad * 0.58, 0, TAU, 28, Color(0, 0, 0, 0.3), maxf(rad * 0.06, 1.0), true)
	if not dead: draw_arc(ctr, rad * 0.8, PI * 1.05, PI * 1.55, 12, Color(1, 1, 1, 0.45), maxf(rad * 0.07, 1.0), true)
	_text(Rect2(ctr - Vector2(rad, rad) * 0.6, Vector2(rad, rad) * 1.2), str(c.get("gt", "")), _ink(base), 26, 8)
	if dead:
		var d := rad * 0.62
		draw_line(ctr + Vector2(-d, -d), ctr + Vector2(d, d), Color("#c0463a"), 3.5, true)
		draw_line(ctr + Vector2(d, -d), ctr + Vector2(-d, d), Color("#c0463a"), 3.5, true)
	if bool(c.get("mine", false)): draw_arc(ctr, rad + 2.5, 0, TAU, 32, TEAL, 3.0, true)
	if st == "sick":
		draw_arc(ctr, rad + 2.5, 0, TAU, 32, Color("#8fd16a", 0.5 + 0.4 * pulse), 3.5, true)
	var bd: String = str(c.get("ex", ""))
	if bd != "":
		var rc := {"T": "#b3382e", "O": "#3a6aa8", "S": "#3f8a54", "P": "#c9a24a", "F": "#7a4a9a", "C": "#6a6a72"}
		var bp := ctr + Vector2(rad * 0.8, -rad * 0.72)
		var br := rad * 0.42
		draw_circle(bp, br + 1.5, Color("#f6f0e4"))
		draw_circle(bp, br, Color(str(rc.get(bd, "#6a6a72"))))
		_text(Rect2(bp - Vector2(br, br) * 0.9, Vector2(br, br) * 1.8), bd, Color.WHITE, 16, 7)
	var nr := Rect2(r.position.x - 4.0, ctr.y + rad + 2.0, r.size.x + 8.0, maxf(r.end.y - ctr.y - rad - 2.0, 10.0))
	_text(nr, str(c.get("txt", "")), Color("#8a7e72") if (dead or dim) else INK, 15, 8)
	if lit:
		_glow_circle(ctr, rad + 4.0, pulse)
	elif hover:
		draw_arc(ctr, rad + 3.0, 0, TAU, 32, Color(1, 1, 1, 0.75), 2.0, true)
	if fl > 0.0: draw_circle(ctr, rad * (1.0 + (1.0 - fl) * 0.6), Color(1, 1, 1, fl * 0.45))

func _mpoint(r: Rect2, lit: bool, hover: bool, fl: float, pulse: float, hint: bool) -> void:
	var ctr := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.5
	draw_circle(ctr, rad * 0.34, Color("#2a1a0c"))
	draw_circle(ctr, rad * 0.2, Color("#a08a60"))
	if lit:
		draw_circle(ctr, rad * (0.5 + 0.12 * pulse), Color(0.95, 0.83, 0.5, 0.28))
		draw_arc(ctr, rad * (0.62 + 0.08 * pulse), 0, TAU, 28, GOLD2, 2.5, true)
		if hint: draw_circle(ctr, rad * 0.24, Color(0.95, 0.83, 0.5, 0.9))
	elif hover:
		draw_arc(ctr, rad * 0.6, 0, TAU, 28, Color(1, 1, 1, 0.6), 2.0, true)
	if fl > 0.0: draw_circle(ctr, rad * 0.7, Color(1, 1, 1, fl * 0.4))

func _dish(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var ctr := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.5
	draw_circle(ctr + Vector2(2, 4), rad, Color(0, 0, 0, 0.4))
	draw_circle(ctr, rad, Color("#c9a24a") if not dim else Color("#8a7234"))
	draw_circle(ctr, rad * 0.9, base)
	draw_arc(ctr, rad * 0.9, PI * 1.05, PI * 1.55, 12, Color(1, 1, 1, 0.4), maxf(rad * 0.06, 1.0), true)
	var lab: String = str(c.get("txt", ""))
	var ink := _ink(base)
	# label on the top rim, counters in a small grid below it
	_text(Rect2(ctr.x - rad * 0.8, ctr.y - rad * 0.86, rad * 1.6, rad * 0.5), lab, ink, 20, 8)
	var cols: PackedStringArray = str(c.get("gt", "")).split(",", false)
	var mine: String = str(c.get("gm", ""))
	var n := cols.size()
	var shown := mini(n, 9)
	var cr := rad * 0.2
	for k in shown:
		var gx := float(k % 3) - 1.0
		var gy := float(int(k / 3))
		var p := ctr + Vector2(gx * cr * 2.25, rad * 0.02 + gy * cr * 2.1)
		var cc := Color(cols[k])
		if dim: cc = cc.darkened(0.25)
		draw_circle(p + Vector2(1, 2), cr, Color(0, 0, 0, 0.4))
		draw_circle(p, cr, Color("#f1d48a"))
		draw_circle(p, cr * 0.75, cc)
		if k < mine.length() and mine[k] == "1":
			draw_arc(p, cr + 1.5, 0, TAU, 14, TEAL, 2.0, true)
	if n > shown:
		_text(Rect2(ctr.x + rad * 0.3, ctr.y + rad * 0.45, rad * 0.6, rad * 0.4), "+%d" % (n - shown), ink, 16, 8)
	if lit: _glow_circle(ctr, rad + 3.0, pulse)
	elif hover: draw_arc(ctr, rad + 2.0, 0, TAU, 32, Color(1, 1, 1, 0.75), 2.0, true)
	if fl > 0.0: draw_circle(ctr, rad * (1.0 + (1.0 - fl) * 0.5), Color(1, 1, 1, fl * 0.4))

func _die(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var u := minf(r.size.x, r.size.y)
	var sel_up: bool = bool(c.get("mine", false))
	var ctr := r.get_center() + Vector2(0, -u * 0.08 if sel_up else 0.0)
	var body := Rect2(ctr - Vector2(u, u) * 0.5, Vector2(u, u))
	var rad := int(u * 0.22)
	if str(c.get("txt", "")) == "" and str(c.get("gt", "")) == "":
		draw_style_box(_sb(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.06), 1, rad, 0), body)
		return
	draw_style_box(_sb(Color(0, 0, 0, 0.4), Color(0, 0, 0, 0), 0, rad, 0), Rect2(body.position + Vector2(2, u * 0.08 + 3), body.size))
	draw_style_box(_sb(base.darkened(0.25 if dim else 0.0), base.darkened(0.45), 1, rad, 0), body)
	draw_style_box(_sb(base.lightened(0.14).darkened(0.25 if dim else 0.0), Color(0, 0, 0, 0), 0, maxi(rad - 2, 2), 0), Rect2(body.position + Vector2(u * 0.06, u * 0.05), body.size * 0.88))
	draw_line(body.position + Vector2(rad, 1.5), Vector2(body.end.x - rad, body.position.y + 1.5), Color(1, 1, 1, 0.35), 1.5, true)
	var gt := str(c.get("gt", ""))
	var ink := Color("#241418") if base.get_luminance() > 0.4 else Color("#f6f0e4")
	if gt == "?" or gt == "" or not gt.is_valid_int():
		_text(body.grow(-u * 0.2), "?" if gt == "" or gt == "?" else gt, ink, 26, 8)
	else:
		var v := int(gt)
		var o := u * 0.25
		var pl := {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]], 4: [[-1, -1], [1, -1], [-1, 1], [1, 1]], 5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]], 6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]]}
		var pr := u * (0.11 if v != 1 else 0.14)
		for q in pl.get(v, []):
			var pp := ctr + Vector2(float(q[0]) * o, float(q[1]) * o)
			draw_circle(pp + Vector2(0.6, 0.9), pr, Color(0, 0, 0, 0.25))
			draw_circle(pp, pr, ink if v != 1 or base.get_luminance() < 0.4 else Color("#a3202c"))
	if sel_up: draw_style_box(_sb(Color(0, 0, 0, 0), TEAL, 3, rad, 0), body.grow(2))
	if lit: _glow_rect(body, rad, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad, 0), body)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.5), Color(0, 0, 0, 0), 0, rad, 0), body)

# a big number card for Lowest Alone: ivory face, gold chip with the number, corner pips; gs = hand, pick, lock, spent, play, win
func _numcard(c: Dictionary, r: Rect2, base: Color, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var gs := str(c.get("gs", "hand"))
	var v := str(c.get("gt", ""))
	var rad := int(minf(r.size.x, r.size.y) * 0.12)
	if gs == "spent":
		draw_style_box(_sb(Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.07), 1, rad, 0), r)
		return
	var body := r
	if gs == "pick": body.position.y -= r.size.y * 0.1
	if gs == "win": body = body.grow(r.size.x * 0.04)
	draw_style_box(_sb(Color(0, 0, 0, 0.42), Color(0, 0, 0, 0), 0, rad, 0), Rect2(body.position + Vector2(2, 4), body.size))
	var face := Color("#efe6d2")
	if gs == "lock": face = Color("#8a8272")
	elif gs == "win": face = Color("#f6e3a4")
	elif dim: face = face.darkened(0.25)
	draw_style_box(_sb(face, Color("#6b5a34") if gs != "win" else Color("#c9a24a"), 2, rad, 0), body)
	var inner := body.grow(-maxf(body.size.x * 0.07, 3.0))
	draw_style_box(_sb(face.darkened(0.06), face.darkened(0.3), 1, maxi(rad - 2, 2), 0), inner)
	var u := minf(inner.size.x, inner.size.y)
	var ctr := inner.get_center()
	var cr := minf(inner.size.x * 0.36, inner.size.y * 0.3)
	draw_circle(ctr + Vector2(1, 2.5), cr, Color(0, 0, 0, 0.3))
	draw_circle(ctr, cr, Color("#c9a24a") if gs != "lock" else Color("#6e6448"))
	draw_circle(ctr, cr * 0.86, Color("#f1d48a") if gs != "lock" else Color("#8c805c"))
	draw_arc(ctr, cr * 0.62, 0, TAU, 28, Color(0, 0, 0, 0.25), maxf(cr * 0.05, 1.0), true)
	draw_arc(ctr, cr * 0.8, PI * 1.05, PI * 1.55, 12, Color(1, 1, 1, 0.5), maxf(cr * 0.06, 1.0), true)
	_text(Rect2(ctr - Vector2(cr, cr) * 0.62, Vector2(cr, cr) * 1.24), v, Color("#3a2a0c"), 64, 8)
	var cs := Vector2(inner.size.x * 0.3, inner.size.y * 0.16)
	_text(Rect2(inner.position + Vector2(2, 1), cs), v, Color("#5a4420"), 20, 6)
	if str(c.get("txt", "")) == "": _text(Rect2(inner.end - cs - Vector2(2, 1), cs), v, Color("#5a4420"), 20, 6)
	var cap := str(c.get("txt", ""))
	if cap != "":
		_text(Rect2(inner.position.x, inner.end.y - inner.size.y * 0.26, inner.size.x, inner.size.y * 0.2), cap, Color("#3a2a0c"), 18, 7)
	if gs == "lock":
		draw_line(inner.position + Vector2(4, 4), inner.end - Vector2(4, 4), Color(0.1, 0.05, 0.05, 0.55), 3.0, true)
		_text(Rect2(inner.position.x, inner.end.y - inner.size.y * 0.24, inner.size.x, inner.size.y * 0.2), "locked", Color("#2a1010"), 16, 7)
	if gs == "pick" or bool(c.get("mine", false)): draw_style_box(_sb(Color(0, 0, 0, 0), TEAL, 3, rad, 0), body.grow(2))
	if gs == "win": draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 0.9, 0.5, 0.5 + 0.5 * pulse), 3, rad, 0), body.grow(3))
	if lit: _glow_rect(body, rad, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad, 0), body)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.5), Color(0, 0, 0, 0), 0, rad, 0), body)

# a stock monitor for Mystery Stock Market: name, price, change triangle, price chart (hist, -1 = hidden), holding chip.
# txt = name, gt = price text, gs = up, down, flat or hide, dt = change text, hist = Array of ints, ex = holding text
func _stock(c: Dictionary, r: Rect2, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var gs := str(c.get("gs", "flat"))
	var rad := int(clampf(r.size.x * 0.08, 3.0, 10.0))
	var up_c := Color("#5fd08a"); var dn_c := Color("#e0626a"); var fl_c := Color("#b8b0a2")
	var tc := up_c if gs == "up" else (dn_c if gs == "down" else fl_c)
	draw_style_box(_sb(Color(0, 0, 0, 0.42), Color(0, 0, 0, 0), 0, rad, 0), Rect2(r.position + Vector2(2, 4), r.size))
	var bg := Color("#1b2030") if not dim else Color("#151824")
	draw_style_box(_sb(bg, Color("#c9a24a") if not dim else Color("#8a7234"), 2, rad, 0), r)
	var inn := r.grow(-3.0)
	var w := inn.size.x; var h := inn.size.y
	# name bar
	var nb := Rect2(inn.position, Vector2(w, h * 0.12))
	draw_style_box(_sb(Color("#2c3350"), Color(0, 0, 0, 0), 0, maxi(rad - 2, 2), 0), nb)
	_text(nb.grow(-2), str(c.get("txt", "")), GOLD2, 18, 8)
	# price and change
	_text(Rect2(inn.position.x, inn.position.y + h * 0.14, w, h * 0.12), str(c.get("gt", "")), Color("#f6f0e4"), 26, 9)
	var dt := str(c.get("dt", ""))
	if dt != "":
		var dr := Rect2(inn.position.x + w * 0.22, inn.position.y + h * 0.27, w * 0.76, h * 0.07)
		var tp := Vector2(inn.position.x + w * 0.14, dr.get_center().y)
		var ts := minf(h * 0.03, w * 0.07)
		if gs == "up": draw_colored_polygon(PackedVector2Array([tp + Vector2(0, -ts), tp + Vector2(ts, ts), tp + Vector2(-ts, ts)]), tc)
		elif gs == "down": draw_colored_polygon(PackedVector2Array([tp + Vector2(0, ts), tp + Vector2(ts, -ts), tp + Vector2(-ts, -ts)]), tc)
		else: draw_line(tp - Vector2(ts, 0), tp + Vector2(ts, 0), tc, 2.0, true)
		_text(dr, dt, tc, 15, 7)
	# chart
	var ch := Rect2(inn.position.x + w * 0.06, inn.position.y + h * 0.37, w * 0.88, h * 0.4)
	draw_rect(ch, Color("#10131f"))
	for g in 3:
		var gy := ch.position.y + ch.size.y * float(g + 1) / 4.0
		draw_line(Vector2(ch.position.x, gy), Vector2(ch.end.x, gy), Color(1, 1, 1, 0.07), 1.0)
	var hs: Array = c.get("hist", [])
	if gs == "hide":
		for q in 6:
			var qx := ch.position.x + ch.size.x * float(q) / 5.0
			draw_line(Vector2(qx, ch.end.y), Vector2(qx + ch.size.x * 0.25, ch.position.y), Color(1, 1, 1, 0.1), 1.5)
		_text(ch, "hidden", Color("#9d9186"), 14, 7)
	elif hs.size() >= 2:
		var lo := 1e9; var hi := -1e9
		for v in hs:
			if float(v) < 0.0: continue
			lo = minf(lo, float(v)); hi = maxf(hi, float(v))
		if hi - lo < 200.0: hi = lo + 200.0
		var pts := PackedVector2Array()
		var seg: Array = []
		var n := hs.size()
		for k in n:
			if float(hs[k]) < 0.0:
				if pts.size() > 0: seg.append(pts); pts = PackedVector2Array()
				continue
			pts.append(Vector2(ch.position.x + ch.size.x * (0.04 + 0.92 * float(k) / float(n - 1)), ch.end.y - ch.size.y * (0.08 + 0.84 * (float(hs[k]) - lo) / (hi - lo))))
		if pts.size() > 0: seg.append(pts)
		for sp in seg:
			var pp: PackedVector2Array = sp
			if pp.size() >= 2:
				var poly := PackedVector2Array(pp)
				poly.append(Vector2(pp[pp.size() - 1].x, ch.end.y)); poly.append(Vector2(pp[0].x, ch.end.y))
				draw_colored_polygon(poly, Color(tc, 0.14))
				draw_polyline(pp, tc, 2.0, true)
		if seg.size() > 0:
			var last: PackedVector2Array = seg[seg.size() - 1]
			var lp := last[last.size() - 1]
			draw_circle(lp, 4.5 + 1.5 * pulse, Color(tc, 0.35))
			draw_circle(lp, 3.0, Color("#f6f0e4"))
	draw_rect(ch, Color(1, 1, 1, 0.12), false, 1.0)
	# holding chip
	var ex := str(c.get("ex", ""))
	if ex != "":
		var cr := Vector2(inn.position.x + w * 0.5, inn.position.y + h * 0.89)
		var pw := w * 0.84; var ph := h * 0.1
		var pr := Rect2(cr - Vector2(pw, ph) * 0.5, Vector2(pw, ph))
		var held := not ex.ends_with(" 0")
		draw_style_box(_sb(Color("#5a4420") if held else Color("#232838"), Color("#c9a24a") if held else Color("#3a4058"), 1, int(ph * 0.5), 0), pr)
		_text(pr.grow(-2), ex, Color("#f1d48a") if held else MUT, 15, 7)
	if bool(c.get("mine", false)): draw_style_box(_sb(Color(0, 0, 0, 0), TEAL, 3, rad, 0), r.grow(2))
	if lit: _glow_rect(r, rad, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad, 0), r)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.5), Color(0, 0, 0, 0), 0, rad, 0), r)

# a monster card for Monster Night: gold-rimmed dark card, a drawn monster face, name bar, a life chip (gt, "?" when hidden) and loot dots (ex)
# gs = field, queue, empty or boss; txt = name; mine marks the card you chose
func _monster(c: Dictionary, r: Rect2, lit: bool, dim: bool, fl: float, hover: bool, pulse: float) -> void:
	var gs := str(c.get("gs", "field"))
	var rad := int(clampf(r.size.x * 0.09, 3.0, 10.0))
	var nm := str(c.get("txt", ""))
	draw_style_box(_sb(Color(0, 0, 0, 0.42), Color(0, 0, 0, 0), 0, rad, 0), Rect2(r.position + Vector2(2, 4), r.size))
	var bg := Color("#1d1a24") if gs != "boss" else Color("#2a1418")
	if dim: bg = bg.darkened(0.2)
	draw_style_box(_sb(bg, Color("#c9a24a") if gs != "boss" else Color("#d05a4a"), 2, rad, 0), r)
	var inn := r.grow(-4.0)
	if gs == "empty":
		draw_arc(inn.get_center(), minf(inn.size.x, inn.size.y) * 0.22, 0, TAU, 24, Color(1, 1, 1, 0.18), 2.0, true)
		_text(Rect2(inn.position.x, inn.end.y - inn.size.y * 0.22, inn.size.x, inn.size.y * 0.2), "Empty", MUT, 16, 7)
	else:
		var hv := absi(nm.hash())
		var hue := float(hv % 360) / 360.0
		var body := Color.from_hsv(hue, 0.45, 0.62)
		if gs == "boss": body = Color("#7a2a30")
		var fc := Vector2(inn.get_center().x, inn.position.y + inn.size.y * 0.4)
		var fr := minf(inn.size.x * 0.34, inn.size.y * 0.25)
		draw_circle(fc + Vector2(0, 2), fr, Color(0, 0, 0, 0.35))
		draw_circle(fc, fr, body)
		draw_arc(fc, fr * 0.9, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.3), maxf(fr * 0.08, 1.0), true)
		# horns or ears vary with the name
		var hn := hv % 3
		for sg in [-1.0, 1.0]:
			var bx: float = fc.x + sg * fr * 0.62
			if hn == 0: draw_colored_polygon(PackedVector2Array([Vector2(fc.x + sg * fr * 0.3, fc.y - fr * 0.8), Vector2(fc.x + sg * fr * 0.9, fc.y - fr * 0.4), Vector2(fc.x + sg * fr * 1.0, fc.y - fr * 1.4)]), body.darkened(0.25))
			elif hn == 1: draw_circle(Vector2(bx, fc.y - fr * 0.85), fr * 0.28, body.darkened(0.2))
		# eyes and mouth
		var eyc := Color("#fff3c4")
		for sg2 in [-1.0, 1.0]:
			var ep := fc + Vector2(sg2 * fr * 0.38, -fr * 0.12)
			draw_circle(ep, fr * 0.24, eyc)
			draw_circle(ep + Vector2(0, fr * 0.04), fr * 0.1, Color("#1a1210"))
		var mw := fr * 0.7
		var my := fc.y + fr * 0.38
		draw_rect(Rect2(fc.x - mw * 0.5, my - fr * 0.1, mw, fr * 0.3), Color("#1a1210"))
		for q in 4:
			var tx := fc.x - mw * 0.5 + mw * (float(q) + 0.5) / 4.0
			draw_colored_polygon(PackedVector2Array([Vector2(tx - mw * 0.1, my - fr * 0.1), Vector2(tx + mw * 0.1, my - fr * 0.1), Vector2(tx, my + fr * 0.08)]), Color("#f4efe2"))
		# name bar
		var nb := Rect2(inn.position.x, inn.position.y + inn.size.y * 0.7, inn.size.x, inn.size.y * 0.16)
		draw_style_box(_sb(Color("#2c3350"), Color(0, 0, 0, 0), 0, 3, 0), nb)
		_text(nb.grow(-2), nm, GOLD2, 16, 7)
		# life chip
		var cr := minf(inn.size.x * 0.17, inn.size.y * 0.1)
		var cp := Vector2(inn.end.x - cr - 1, inn.position.y + cr + 1)
		draw_circle(cp + Vector2(1, 2), cr, Color(0, 0, 0, 0.35))
		draw_circle(cp, cr, Color("#c9a24a")); draw_circle(cp, cr * 0.84, Color("#f1d48a"))
		_text(Rect2(cp - Vector2(cr, cr) * 0.8, Vector2(cr, cr) * 1.6), str(c.get("gt", "")), Color("#3a2a0c"), 18, 7)
		# loot dots
		var lt := str(c.get("ex", ""))
		if lt != "":
			_text(Rect2(inn.position.x, inn.position.y + inn.size.y * 0.87, inn.size.x, inn.size.y * 0.13), lt, MUT, 12, 6)
	if bool(c.get("mine", false)): draw_style_box(_sb(Color(0, 0, 0, 0), TEAL, 3, rad, 0), r.grow(1.5))
	if lit: _glow_rect(r, rad, pulse)
	elif hover: draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.75), 2, rad, 0), r)
	if fl > 0.0: draw_style_box(_sb(Color(1, 1, 1, fl * 0.4), Color(0, 0, 0, 0), 0, rad, 0), r)

# a small round counter on the round track: gl "pip", gs = done, now, next; gt marks a safe round
func _pip(c: Dictionary, r: Rect2) -> void:
	var gs := str(c.get("gs", "next"))
	var ctr := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.5
	var gold := Color("#d8b45a")
	if gs == "now":
		draw_circle(ctr, rad * 1.15, Color(gold, 0.25 + 0.2 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 4.2))))
		draw_circle(ctr, rad, gold)
	elif gs == "done":
		draw_circle(ctr, rad, Color("#6b5a34"))
	else:
		draw_circle(ctr, rad, Color(1, 1, 1, 0.08))
		draw_arc(ctr, rad, 0, TAU, 20, Color(gold, 0.5), 1.5, true)
	if str(c.get("gt", "")) == "safe":
		draw_arc(ctr, rad * 1.22, 0, TAU, 24, Color("#7ad0e8"), 2.0, true)
	_text(Rect2(ctr - Vector2(rad, rad) * 0.8, Vector2(rad, rad) * 1.6), str(c.get("txt", "")), Color("#241a08") if gs == "now" else Color("#e9dfc6"), 20, 6)

# a drawn symbol inside a cell: tri, circle, star or a gold coin carrying a value
func _glyph(kind: String, r: Rect2, base: Color, dim: bool, val: String) -> void:
	var ctr := r.get_center()
	var u := minf(r.size.x, r.size.y) * 0.5 * 0.78
	var ink := Color("#f6f0e4") if base.get_luminance() < 0.5 else Color("#241418")
	var edge := Color(0, 0, 0, 0.45)
	if kind == "coin":
		draw_circle(ctr + Vector2(1, 2), u, Color(0, 0, 0, 0.4))
		draw_circle(ctr, u, Color("#c9a24a") if not dim else Color("#8a7234"))
		draw_circle(ctr, u * 0.86, Color("#f1d48a") if not dim else Color("#a89050"))
		draw_arc(ctr, u * 0.62, 0, TAU, 24, Color(0.45, 0.33, 0.1, 0.8), maxf(u * 0.07, 1.0), true)
		_text(Rect2(ctr - Vector2(u, u) * 0.62, Vector2(u, u) * 1.24), val, Color("#3a2a0c"), 22, 8)
		return
	if kind == "stack":
		# a tower of cubes: val is the height, drawn as up to 5 stacked blocks with the count on top
		var hn := clampi(int(val) if val.is_valid_int() else 1, 0, 9)
		var bw := u * 1.15
		var bh := u * 0.42
		var y0 := r.get_center().y + u * 1.05
		draw_circle(Vector2(ctr.x, y0 + 2), bw * 0.8, Color(0, 0, 0, 0.0))
		for q in mini(hn, 6):
			var by := y0 - float(q + 1) * bh
			var shade := 0.0 if q % 2 == 0 else 0.1
			draw_rect(Rect2(ctr.x - bw * 0.5 + 1.5, by + 2, bw, bh), Color(0, 0, 0, 0.3))
			draw_rect(Rect2(ctr.x - bw * 0.5, by, bw, bh), Color("#d8b25a").lightened(shade) if not dim else Color("#8a7234"))
			draw_rect(Rect2(ctr.x - bw * 0.5, by, bw, bh), Color("#6a4c14"), false, 1.2)
			draw_line(Vector2(ctr.x - bw * 0.5 + 1, by + 1.5), Vector2(ctr.x + bw * 0.5 - 1, by + 1.5), Color(1, 1, 1, 0.45), 1.2)
		if hn > 0:
			_text(Rect2(r.position.x + 2, r.position.y + 1, r.size.x * 0.4, r.size.y * 0.3), str(hn), Color(INK, 0.9), 16, 8)
		return
	if kind == "tree":
		u *= 1.35
		draw_circle(ctr + Vector2(1.5, u * 0.7), u * 0.6, Color(0, 0, 0, 0.3))
		draw_rect(Rect2(ctr.x - u * 0.1, ctr.y + u * 0.1, u * 0.2, u * 0.6), Color("#6b4423"))
		draw_circle(ctr + Vector2(0, -u * 0.1), u * 0.62, Color("#1f6a34"))
		draw_circle(ctr + Vector2(-u * 0.25, u * 0.05), u * 0.4, Color("#2c8444"))
		draw_circle(ctr + Vector2(u * 0.28, 0), u * 0.38, Color("#2c8444"))
		draw_arc(ctr + Vector2(0, -u * 0.1), u * 0.62, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.3), 2.0, true)
		return
	if kind == "man":
		draw_circle(ctr + Vector2(1, 2), u, Color(0, 0, 0, 0.35))
		draw_circle(ctr, u, Color("#555a63")); draw_circle(ctr, u * 0.82, Color("#7b818c"))
		for q in 3:
			draw_arc(ctr, u * (0.3 + 0.17 * float(q)), 0, TAU, 20, Color(0, 0, 0, 0.3), 1.2, true)
		_text(Rect2(ctr - Vector2(u, u) * 0.6, Vector2(u, u) * 1.2), val, Color("#fff4cc"), 22, 8)
		return
	if kind == "animal":
		_animal(ctr, u * 1.15, base, val)
		return
	if kind == "gem":
		_gem(ctr, u * 1.1, val)
		return
	if kind == "circle":
		draw_circle(ctr + Vector2(1.5, 2), u, edge)
		draw_circle(ctr, u, ink)
		draw_circle(ctr, u * 0.62, base.darkened(0.15))
		return
	var pts := PackedVector2Array()
	if kind == "tri":
		for i in 3:
			var a := -PI * 0.5 + float(i) * TAU / 3.0
			pts.append(ctr + Vector2(cos(a), sin(a)) * u * 1.08 + Vector2(0, u * 0.12))
	else:
		for i in 10:
			var a := -PI * 0.5 + float(i) * TAU / 10.0
			pts.append(ctr + Vector2(cos(a), sin(a)) * u * (1.1 if i % 2 == 0 else 0.46))
	var sh := PackedVector2Array()
	for q in pts: sh.append(q + Vector2(1.5, 2))
	draw_colored_polygon(sh, edge)
	draw_colored_polygon(pts, ink)
	var inn := PackedVector2Array()
	for q in pts: inn.append(ctr + (q - ctr) * 0.55)
	draw_colored_polygon(inn, base.darkened(0.15))

func _glow_rect(r: Rect2, rad: int, pulse: float) -> void:
	draw_style_box(_sb(Color(GOLD2, 0.10 + 0.14 * pulse), Color(GOLD2, 0.25 + 0.25 * pulse), 5, rad + 3, 0), r.grow(3))
	draw_style_box(_sb(Color(0, 0, 0, 0), GOLD2, 2, rad, 0), r)

func _glow_circle(ctr: Vector2, rad: float, pulse: float) -> void:
	draw_arc(ctr, rad + 3.0, 0, TAU, 36, Color(GOLD2, 0.25 + 0.25 * pulse), 6.0, true)
	draw_arc(ctr, rad, 0, TAU, 36, GOLD2, 2.5, true)

func _strip() -> void:
	var n := players.size()
	if n == 0: return
	var f := _font()
	var per_row: int = n if n <= 8 else int(ceil(float(n) / 2.0))
	var w := (area.size.x) / float(per_row)
	var now := Time.get_ticks_msec() / 1000.0
	for i in n:
		var p: Dictionary = players[i]
		var row := i / per_row
		var col := i % per_row
		var r := Rect2(area.position.x + w * col + 2, strip_y + 40.0 * row, w - 4, 36)
		var on: bool = p.on
		var pulse := 0.5 + 0.5 * sin(now * 4.0)
		if on:
			draw_style_box(_sb(Color(GOLD2, 0.12 + 0.1 * pulse), Color(GOLD2, 0.3 + 0.3 * pulse), 4, 10, 0), r.grow(3))
		draw_style_box(_sb(Color(0.12, 0.09, 0.16, 0.95) if not bool(p.me) else Color(0.1, 0.2, 0.2, 0.95), GOLD2 if on else Color(GOLD, 0.35), 2 if on else 1, 8, 0), r)
		var nm: String = str(p.name)
		var fs := 12
		draw_string(f, r.position + Vector2(8, 14), nm, HORIZONTAL_ALIGNMENT_LEFT, int(r.size.x - 12), fs, GOLD2 if on else INK)
		var inf: String = str(p.info).replace("\n", " ")
		var fs2 := 10
		var tw: float = f.get_string_size(inf, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		while tw > r.size.x - 14.0 and fs2 > 8:
			fs2 -= 1; tw = f.get_string_size(inf, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		draw_string(f, r.position + Vector2(8, 29), inf, HORIZONTAL_ALIGNMENT_LEFT, int(r.size.x - 12), fs2, Color(INK, 0.75), 0)

# flat cream silhouettes of the five garden animals on the animal's colour; val is S, P, E, L or M
func _animal(ctr: Vector2, u: float, base: Color, val: String) -> void:
	var cr := Color("#f3ead2")
	var dk := base.darkened(0.55)
	var sh := Color(0, 0, 0, 0.3)
	if val == "S":
		var pts := PackedVector2Array()
		for i in 15:
			var t := float(i) / 14.0
			pts.append(ctr + Vector2(sin(t * TAU * 1.25 + 0.4) * u * 0.55, (t - 0.5) * u * 1.7))
		var sp := PackedVector2Array()
		for q in pts: sp.append(q + Vector2(1.5, 2))
		draw_polyline(sp, sh, u * 0.3, true)
		draw_polyline(pts, cr, u * 0.3, true)
		var hd: Vector2 = pts[pts.size() - 1]
		draw_circle(hd, u * 0.24, cr)
		draw_circle(hd + Vector2(u * 0.07, -u * 0.05), u * 0.05, dk)
		draw_line(hd + Vector2(0, u * 0.22), hd + Vector2(u * 0.05, u * 0.42), Color("#c43c3c"), maxf(u * 0.05, 1.0), true)
	elif val == "P":
		draw_circle(ctr + Vector2(1.5, 2), u * 0.55, sh)
		draw_line(ctr + Vector2(-u * 0.2, u * 0.3), ctr + Vector2(-u * 0.55, u * 0.85), cr.darkened(0.15), u * 0.2, true)
		draw_line(ctr + Vector2(-u * 0.05, u * 0.35), ctr + Vector2(-u * 0.25, u * 0.9), cr.darkened(0.3), u * 0.16, true)
		draw_circle(ctr + Vector2(0, u * 0.08), u * 0.5, cr)
		draw_circle(ctr + Vector2(u * 0.1, -u * 0.38), u * 0.3, cr)
		draw_colored_polygon(PackedVector2Array([ctr + Vector2(u * 0.3, -u * 0.5), ctr + Vector2(u * 0.7, -u * 0.3), ctr + Vector2(u * 0.3, -u * 0.18)]), Color("#e8a23a"))
		draw_circle(ctr + Vector2(u * 0.16, -u * 0.42), u * 0.06, dk)
		draw_arc(ctr + Vector2(-u * 0.08, u * 0.12), u * 0.3, PI * 0.9, PI * 1.9, 10, dk, maxf(u * 0.05, 1.0), true)
	elif val == "E":
		draw_circle(ctr + Vector2(-u * 0.5, -u * 0.05), u * 0.4, cr.darkened(0.12))
		draw_circle(ctr + Vector2(u * 0.5, -u * 0.05), u * 0.4, cr.darkened(0.12))
		draw_circle(ctr + Vector2(1.5, 2), u * 0.5, sh)
		draw_circle(ctr + Vector2(0, -u * 0.1), u * 0.5, cr)
		var tr_ := PackedVector2Array([ctr + Vector2(0, u * 0.1), ctr + Vector2(u * 0.05, u * 0.5), ctr + Vector2(-u * 0.12, u * 0.85), ctr + Vector2(-u * 0.34, u * 0.82)])
		draw_polyline(tr_, cr, u * 0.24, true)
		draw_circle(ctr + Vector2(-u * 0.2, -u * 0.2), u * 0.06, dk)
		draw_circle(ctr + Vector2(u * 0.2, -u * 0.2), u * 0.06, dk)
		draw_line(ctr + Vector2(-u * 0.3, u * 0.2), ctr + Vector2(-u * 0.42, u * 0.5), Color("#ffffff"), maxf(u * 0.08, 1.0), true)
		draw_line(ctr + Vector2(u * 0.3, u * 0.2), ctr + Vector2(u * 0.42, u * 0.5), Color("#ffffff"), maxf(u * 0.08, 1.0), true)
	elif val == "L":
		draw_circle(ctr + Vector2(1.5, 2), u * 0.85, sh)
		for i in 12:
			var a := float(i) * TAU / 12.0
			draw_circle(ctr + Vector2(cos(a), sin(a)) * u * 0.6, u * 0.28, cr.darkened(0.25))
		draw_circle(ctr, u * 0.55, cr)
		draw_circle(ctr + Vector2(-u * 0.2, -u * 0.12), u * 0.07, dk)
		draw_circle(ctr + Vector2(u * 0.2, -u * 0.12), u * 0.07, dk)
		draw_colored_polygon(PackedVector2Array([ctr + Vector2(-u * 0.1, u * 0.05), ctr + Vector2(u * 0.1, u * 0.05), ctr + Vector2(0, u * 0.18)]), dk)
		draw_arc(ctr + Vector2(0, u * 0.12), u * 0.16, 0.2, PI - 0.2, 8, dk, maxf(u * 0.05, 1.0), true)
	elif val == "M":
		draw_circle(ctr + Vector2(1.5, 2), u * 0.6, sh)
		draw_circle(ctr + Vector2(-u * 0.62, -u * 0.05), u * 0.26, cr.darkened(0.15))
		draw_circle(ctr + Vector2(u * 0.62, -u * 0.05), u * 0.26, cr.darkened(0.15))
		draw_circle(ctr, u * 0.6, cr)
		draw_circle(ctr + Vector2(0, u * 0.18), u * 0.34, Color("#d9b48a"))
		draw_circle(ctr + Vector2(-u * 0.22, -u * 0.12), u * 0.08, dk)
		draw_circle(ctr + Vector2(u * 0.22, -u * 0.12), u * 0.08, dk)
		draw_circle(ctr + Vector2(-u * 0.07, u * 0.14), u * 0.035, dk)
		draw_circle(ctr + Vector2(u * 0.07, u * 0.14), u * 0.035, dk)
		draw_arc(ctr + Vector2(0, u * 0.22), u * 0.14, 0.3, PI - 0.3, 8, dk, maxf(u * 0.04, 1.0), true)

# faceted gem for Gem Black Market; val is "kind:number" with kind 1 bronze, 2 silver, 3 gold, 4 diamond, 9 bomb
func _gem(ctr: Vector2, u: float, val: String) -> void:
	var k := int(val.get_slice(":", 0))
	var n := val.get_slice(":", 1)
	if k == 9:
		draw_circle(ctr + Vector2(1.5, 2.5), u * 0.8, Color(0, 0, 0, 0.35))
		draw_circle(ctr + Vector2(0, u * 0.1), u * 0.78, Color("#1d1d22"))
		draw_circle(ctr + Vector2(-u * 0.25, -u * 0.15), u * 0.22, Color(1, 1, 1, 0.18))
		draw_line(ctr + Vector2(u * 0.3, -u * 0.55), ctr + Vector2(u * 0.55, -u * 0.95), Color("#c9a24a"), 2.0, true)
		draw_circle(ctr + Vector2(u * 0.58, -u * 1.0), u * 0.14, Color("#ff6a3a"))
		_text(Rect2(ctr + Vector2(-u * 0.6, -u * 0.35), Vector2(u * 1.2, u * 0.9)), "-" + n, Color("#f6f0e4"), 22, 8)
		return
	var cols := {1: Color("#b0693a"), 2: Color("#b8c0cc"), 3: Color("#e2b43c"), 4: Color("#8fe0f2")}
	var c: Color = cols.get(k, Color.GRAY)
	var top := ctr + Vector2(0, -u * 0.85)
	var pts := PackedVector2Array([ctr + Vector2(-u * 0.55, -u * 0.5), ctr + Vector2(u * 0.55, -u * 0.5), ctr + Vector2(u * 0.95, -u * 0.05), ctr + Vector2(0, u * 0.9), ctr + Vector2(-u * 0.95, -u * 0.05)])
	var sh := PackedVector2Array()
	for q in pts: sh.append(q + Vector2(1.5, 2.5))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
	draw_colored_polygon(pts, c)
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2], pts[4]]), c.lightened(0.25))
	draw_colored_polygon(PackedVector2Array([pts[4], pts[2], pts[3]]), c.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([ctr + Vector2(-u * 0.2, -u * 0.5), ctr + Vector2(u * 0.2, -u * 0.5), ctr + Vector2(0, u * 0.9)]), c.darkened(0.08))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[0]]), c.darkened(0.5), 1.4, true)
	draw_line(pts[0], pts[3], Color(1, 1, 1, 0.25), 1.0, true)
	draw_line(pts[1], pts[3], Color(1, 1, 1, 0.25), 1.0, true)
	draw_line(ctr + Vector2(-u * 0.35, -u * 0.38), ctr + Vector2(-u * 0.05, -u * 0.38), Color(1, 1, 1, 0.85), 2.0, true)
	_text(Rect2(ctr + Vector2(-u * 0.5, -u * 0.38), Vector2(u, u * 0.9)), n, Color("#1c1408"), 22, 8)
