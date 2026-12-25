extends Control
## Show-style graphics: a stack of Piece coins (PieceStack) and a staged ranking board (ranking_board).
## Pure drawing, no game state. Colours match ui.gd.

const GOLD := Color("#d6b25e")
const GOLD2 := Color("#f1d48a")
const INK := Color("#f2ebe0")
const MUT := Color("#9d9186")
const GOOD := Color("#8fe39b")
const BAD := Color("#ff7b84")

## a column of flat gold coins: one coin per Piece up to cap, a plus label beyond
class PieceStack extends Control:
	var n := 0
	var cap := 10
	var tint := Color("#d6b25e")
	func _init(count: int = 0, max_coins: int = 10) -> void:
		n = count
		cap = max_coins
		custom_minimum_size = Vector2(18 + 4 * mini(count, max_coins), 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var k := mini(n, cap)
		for i in k:
			# gold rectangular Piece with a central groove, shingled to the right
			var r := Rect2(2 + 4 * i, 3, 14, 10)
			draw_rect(Rect2(r.position + Vector2(0, 1.5), r.size), Color(0.25, 0.17, 0.05))
			draw_rect(r, tint)
			draw_rect(Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), Color(1, 0.94, 0.7, 0.35), false, 1.0)
			draw_rect(Rect2(r.position.x + 6, r.position.y + 1, 2, r.size.y - 2), Color(0.3, 0.21, 0.06))
		if n > cap:
			draw_string(ThemeDB.fallback_font, Vector2(20 + 4 * k, 14), "+%d" % (n - cap), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD2)

static func stack(count: int, max_coins: int = 10) -> Control:
	return PieceStack.new(count, max_coins)

## rows: Array of {rank:int, name:String, col:Color, pieces:int, delta:int, me:bool, info:String}, best first.
## Returns a panel whose rows slide in from the last place up to first, one every step seconds.
## on_row(row) is called as each row appears (last place first); a row may carry `hold` seconds to wait before the next one, so the board follows a spoken line. lead delays the first row.
static func ranking_board(rows: Array, title: String, font: Font, step: float = 0.45, on_row: Callable = Callable(), lead: float = 0.0) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.035, 0.94)
	sb.border_color = GOLD
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.set_content_margin_all(16)
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var t := Label.new()
	t.text = title.to_upper()
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", GOLD2)
	if font != null: t.add_theme_font_override("font", font)
	v.add_child(t)
	v.add_child(HSeparator.new())
	var rv: Array = []
	for r in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.custom_minimum_size = Vector2(380, 28)
		var num := Label.new()
		num.text = str(r.rank)
		num.custom_minimum_size = Vector2(26, 0)
		num.add_theme_font_size_override("font_size", 20)
		num.add_theme_color_override("font_color", GOLD2 if int(r.rank) == 1 else MUT)
		h.add_child(num)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(6, 22)
		dot.color = r.col
		h.add_child(dot)
		var nm := Label.new()
		nm.text = str(r.name)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", GOLD2 if r.me else INK)
		h.add_child(nm)
		if str(r.get("info", "")) != "":
			var inf := Label.new()
			inf.text = str(r.info)
			inf.add_theme_font_size_override("font_size", 12)
			inf.add_theme_color_override("font_color", MUT)
			h.add_child(inf)
		h.add_child(stack(int(r.pieces), 8))
		var d := Label.new()
		var dv: int = int(r.delta)
		d.text = ("%+d" % dv) if dv != 0 else "0"
		d.custom_minimum_size = Vector2(34, 0)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d.add_theme_font_size_override("font_size", 16)
		d.add_theme_color_override("font_color", GOOD if dv > 0 else (BAD if dv < 0 else MUT))
		h.add_child(d)
		h.modulate.a = 0.0
		v.add_child(h)
		rv.append(h)
	# reveal from the bottom of the table to the top, like the show
	var tw := pc.create_tween()
	if lead > 0.0: tw.tween_interval(lead)
	for i in range(rv.size() - 1, -1, -1):
		var row: Dictionary = rows[i]
		if on_row.is_valid(): tw.tween_callback(on_row.bind(row))
		tw.tween_property(rv[i], "modulate:a", 1.0, 0.25)
		tw.tween_interval(maxf(step, float(row.get("hold", 0.0))))
	return pc
