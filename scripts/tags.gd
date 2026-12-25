extends Control
## Name tags for the players, drawn in 2D over the 3D view and under the panels. Each tag is projected from the
## player's head, then nudged so no two tags overlap (closest players win their spot first), with a thin leader line
## back to the head when a tag had to move. Speech is drawn as a small bubble above the tag.

var world
var hud: Array = []  ## HUD controls whose rectangles tags must stay clear of
const PAD := Vector2(8, 3)
const GOLD := Color("#d6b25e")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_d: float) -> void:
	queue_redraw()

func _overlaps(r: Rect2, placed: Array) -> Rect2:
	for p in placed:
		if r.intersects(p):
			return p
	return Rect2()

func _draw() -> void:
	if world == null or G.S.is_empty():
		return
	var font: Font = B.font_ui
	var list: Array = world.tags()
	list.sort_custom(func(a, b): return a.dist < b.dist)
	var placed: Array = []
	for hc in hud:
		if is_instance_valid(hc) and hc.is_visible_in_tree():
			var hr: Rect2 = hc.get_global_rect()
			if hr.size.x > 0 and hr.size.y > 0 and hr.size.x < get_viewport_rect().size.x * 0.6:
				placed.append(hr)
	var bubs: Array = []
	var vp := get_viewport_rect().size
	var scale_f := clampf(vp.y / 800.0, 0.8, 1.6)
	for tg in list:
		var name_s: String = tg.text
		var sub_s: String = tg.sub
		var bub_s: String = tg.bub
		var speak: bool = tg.get("speak", false)
		if speak and name_s == "": name_s = tg.name
		# quiet by default: just the name; the details only for the active player or the one under the mouse
		var mp := get_viewport().get_mouse_position()
		if not tg.active and mp.distance_to(tg.pos) > 110.0:
			sub_s = ""
		if name_s == "" and sub_s == "" and bub_s == "":
			continue
		var fs := int(15 * scale_f)
		var fs2 := int(12 * scale_f)
		var w1 := font.get_string_size(name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if name_s != "" else 0.0
		var w2 := font.get_string_size(sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x if sub_s != "" else 0.0
		var w := maxf(w1, w2) + PAD.x * 2
		var h := (fs + 4 if name_s != "" else 0) + (fs2 + 4 if sub_s != "" else 0) + PAD.y * 2
		if name_s == "" and sub_s == "":
			w = 0.0; h = 0.0
		var anchor: Vector2 = tg.pos
		# a head off the edge of the screen gets no tag rather than one pinned to the border
		if anchor.x < 0 or anchor.x > vp.x or anchor.y < 40 or anchor.y > vp.y:
			continue
		var r := Rect2(anchor.x - w / 2, anchor.y - h - 6, w, h)
		r.position.x = clampf(r.position.x, 8, maxf(8, vp.x - 8 - r.size.x))
		# a head right under the wall screen would put its tag over the screen names: use the chest instead
		if r.position.y < 135 and anchor.y < 175:
			r.position.y = anchor.y + 75
		r.position.y = maxf(60, r.position.y)
		# push the tag up or down until it is clear of tags already placed, alternating sides, a few tries
		var tries := 0
		var up := true
		var base_r := r
		var step := 0
		var clear := true
		while w > 0 and tries < 4:
			var hit := _overlaps(r.grow(2), placed)
			if hit.size == Vector2.ZERO:
				clear = true
				break
			clear = false
			step += 1
			var off: float = (h + 4) * ceil(step / 2.0)
			r = base_r
			r.position.y += -off if (step % 2 == 1) else off
			if r.position.y < 60:
				r.position.y = base_r.position.y + off
			tries += 1
		if w > 0 and tries >= 4 and _overlaps(r.grow(2), placed).size != Vector2.ZERO:
			clear = false
		# a tag that cannot find a clear spot near its head is dropped, unless it is the player who holds the turn
		if w > 0 and not clear and not tg.active:
			continue
		if w > 0:
			r.position.x = clampf(r.position.x, 8, maxf(8, vp.x - 8 - r.size.x))
			placed.append(r)
			var moved := absf(r.position.y - base_r.position.y) > 4 or absf(r.get_center().x - anchor.x) > r.size.x * 0.6
			if moved:
				var tip := Vector2(r.get_center().x, r.end.y if r.end.y < anchor.y else r.position.y)
				draw_line(tip, anchor, Color(0.85, 0.75, 0.5, 0.22), 1.0, true)
			var active: bool = tg.active
			var subtle: bool = world.cam_mode == "fp" or world.roam
			# one style for every tag: dark pill, thin border, cream name; the active player gets a gold border
			var bg := Color(0.05, 0.035, 0.04, 0.5 if subtle else 0.72)
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.border_color = GOLD if active else Color(0.35, 0.26, 0.22, 0.5 if subtle else 0.9)
			sb.set_border_width_all(2 if active else 1)
			sb.set_corner_radius_all(6)
			draw_style_box(sb, r)
			var y := r.position.y + PAD.y
			if name_s != "":
				var col: Color = GOLD if active else Color("#efe6d2")
				draw_string_outline(font, Vector2(r.position.x, y + fs), name_s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 4, Color(0, 0, 0, 0.55))
				draw_string(font, Vector2(r.position.x, y + fs), name_s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)
				y += fs + 4
			if sub_s != "":
				draw_string(font, Vector2(r.position.x, y + fs2), sub_s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs2, Color("#cbbfa9"))
		if speak and w > 0:
			# three bars that bob while this person talks
			var tt := Time.get_ticks_msec() * 0.008
			for bi in 3:
				var bh2 := 4.0 + 7.0 * absf(sin(tt + bi * 1.7))
				draw_rect(Rect2(r.get_center().x - 9 + bi * 7, r.position.y - 4 - bh2, 4, bh2), GOLD)
		if bub_s != "":
			bubs.append({"s": bub_s, "anchor": anchor, "top": (r.position.y if w > 0 else anchor.y)})
	# speech bubbles last, so they sit on top and dodge every tag
	for bj in bubs:
		var bub_s: String = bj.s
		var anchor: Vector2 = bj.anchor
		var fs := int(15 * scale_f)
		if true:
			var bw := minf(360.0 * scale_f, font.get_string_size(bub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20)
			var lines := font.get_multiline_string_size(bub_s, HORIZONTAL_ALIGNMENT_LEFT, bw - 20, fs)
			var bh := lines.y + 14
			var top_y := float(bj.top) - bh - 8
			var br := Rect2(clampf(anchor.x - bw / 2, 8, maxf(8, vp.x - 8 - bw)), maxf(60, top_y), bw, bh)
			var tries2 := 0
			while tries2 < 8:
				var hit2 := _overlaps(br.grow(2), placed)
				if hit2.size == Vector2.ZERO: break
				br.position.y = hit2.position.y - bh - 6
				if br.position.y < 60:
					br.position.y = maxf(hit2.end.y + 6, 60)
				tries2 += 1
			placed.append(br)
			var sb2 := StyleBoxFlat.new()
			sb2.bg_color = Color(0.96, 0.93, 0.87, 0.95)
			sb2.set_corner_radius_all(10)
			draw_style_box(sb2, br)
			var tri := PackedVector2Array([Vector2(br.get_center().x - 7, br.end.y), Vector2(br.get_center().x + 7, br.end.y), Vector2(clampf(anchor.x, br.position.x + 8, br.end.x - 8), br.end.y + 7)])
			draw_colored_polygon(tri, sb2.bg_color)
			draw_multiline_string(font, br.position + Vector2(10, 7 + fs * 0.85), bub_s, HORIZONTAL_ALIGNMENT_LEFT, bw - 20, fs, -1, Color("#1a1012"))

	# the host is only a picture on the screen, so his bars sit at the top of the view while his clip plays
	if world.voice != null and world.voice.host_cur != null:
		var hx := vp.x / 2
		var tt2 := Time.get_ticks_msec() * 0.008
		draw_string(font, Vector2(hx - 60, 84), tr("Host"), HORIZONTAL_ALIGNMENT_LEFT, 120, int(14 * scale_f), GOLD)
		for bi in 3:
			var bh3 := 4.0 + 7.0 * absf(sin(tt2 + bi * 1.7))
			draw_rect(Rect2(hx + 6 + bi * 7, 80 - bh3, 4, bh3), GOLD)
