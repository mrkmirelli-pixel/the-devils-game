extends Control
## Labelled picture guides for the big screens and the Rules panel. Drawn with plain shapes, never real show art.

const GOLD := Color("#d6b25e")
const CRIM := Color("#a3202c")
const INK := Color("#f2ebe0")
const MUT := Color("#9d9186")
const BG := Color("#0d0809")
const SYMC := [Color("#e8c25a"), Color("#a9c4e8"), Color("#f4ecd0"), Color("#4f8fd6"), Color("#6fae63"), Color("#e2683a")]
var kind := "title"
var vp: SubViewport

func setup(v: SubViewport) -> void:
	vp = v
	size = Vector2(v.size)

func set_kind(k: String) -> void:
	kind = k
	queue_redraw()
	if vp: vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func refresh() -> void:
	queue_redraw()
	if vp: vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _t(txt: String, pos: Vector2, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, w := -1.0, f: Font = null) -> void:
	B.fonts()
	var font: Font = f if f != null else B.font_ui
	var width := w if w > 0 else size.x
	var x := pos.x - width / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else pos.x
	draw_string(font, Vector2(x, pos.y), txt, align, width, sz, col)

func _head(title: String, sub: String) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	draw_rect(Rect2(10, 10, size.x - 20, size.y - 20), GOLD, false, 3.0)
	_t(title.to_upper(), Vector2(size.x / 2, 62), 34, GOLD)
	_t(sub, Vector2(size.x / 2, 98), 22, MUT)

func sym_icon(c: Vector2, s: int, r: float) -> void:
	var col: Color = SYMC[s]
	match s:
		0:
			draw_circle(c, r * 0.55, col)
			for k in 8:
				var a := k * TAU / 8
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.7, c + Vector2(cos(a), sin(a)) * r, col, 3.0)
		1:
			draw_circle(c, r * 0.8, col)
			draw_circle(c + Vector2(r * 0.35, -r * 0.2), r * 0.7, Color("#f2ebe0"))
		2:
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI / 2 + k * TAU / 10
				var rr := r if k % 2 == 0 else r * 0.42
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, col.darkened(0.15))
		3:
			for k in 3:
				var pts2 := PackedVector2Array()
				for i in 13:
					var x := -r + i * (2 * r / 12.0)
					pts2.append(c + Vector2(x, -r * 0.45 + k * r * 0.45 + sin(i * 0.9) * r * 0.15))
				draw_polyline(pts2, col, 3.0)
		4:
			var pts3 := PackedVector2Array()
			for k in 24:
				var a := k * TAU / 24
				pts3.append(c + Vector2(cos(a) * r * 0.45, sin(a) * r * 0.9).rotated(0.6))
			draw_colored_polygon(pts3, col)
			draw_line(c + Vector2(-r * 0.4, r * 0.6), c + Vector2(r * 0.4, -r * 0.6), Color("#2e4d2a"), 2.0)
		5:
			var pts4 := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.6, 0), c + Vector2(r * 0.45, r * 0.7), c + Vector2(-r * 0.45, r * 0.7), c + Vector2(-r * 0.6, 0)])
			draw_colored_polygon(pts4, col)
			draw_circle(c + Vector2(0, r * 0.35), r * 0.3, Color("#f6c24a"))

func _draw() -> void:
	if G.S.is_empty():
		_head(G.TITLE, "Seven days. Eight players. One leaves every night.")
		return
	match kind:
		"cage": _cage()
		"exile": _exile()
		"choice": _choice()
		"vault": _vault()
		"house": _house()
		"jury": _jury()
		"v8": _v8()
		_: _lobby()

func _lobby() -> void:
	var d: int = G.S.day
	_head("Day %d of 7" % d, "The host will call")
	var x0 := 70.0
	for k in 7:
		var dd := k + 1
		var r := Rect2(x0 + k * 128, 150, 112, 150)
		var on := dd == d
		draw_rect(r, Color("#1a1214") if not on else Color("#3a1d14"))
		draw_rect(r, GOLD if on else Color("#4a3a30"), false, 3.0 if on else 1.5)
		_t("Day %d" % dd, Vector2(r.position.x + 56, 185), 20, GOLD if on else INK, HORIZONTAL_ALIGNMENT_CENTER, 112)
		# future matches stay hidden: only days already played show their name
		var mm: String = G.MATCHES[G.match_of(dd)].name.replace("The ", "") if dd < d else "?"
		_t(mm, Vector2(r.position.x + 56, 220), 18, INK if dd < d else MUT, HORIZONTAL_ALIGNMENT_CENTER, 112)
		var tag := "Played" if dd < d else ""
		_t(tag, Vector2(r.position.x + 56, 262), 15, MUT, HORIZONTAL_ALIGNMENT_CENTER, 112)
	_t("The host will announce the match. Wait for the call, then follow the gold arrows to the Main Hall.", Vector2(size.x / 2, 360), 22, INK)

func _jury() -> void:
	var F = G.S.get("fin")
	if F == null:
		_head("The Final", "")
		return
	var ph: String = F.phase
	_head("The Jury", "Closing speeches" if ph == "speech" else "The vote")
	var fl: Array = G.finalists()
	var tl: Dictionary = F.get("tally", {})
	for k in fl.size():
		var n: String = fl[k]
		var x: float = size.x * (0.3 + 0.4 * k)
		_t(n, Vector2(x, 190), 34, GOLD if F.winner == n else INK)
		_t("Edge: one vote" if F.edge == n else "", Vector2(x, 232), 18, MUT)
		if not tl.is_empty(): _t("%d votes" % int(tl.get(n, 0)), Vector2(x, 290), 30, GOLD if F.winner == n else INK)
	var jn: Array = G.jury().map(func(p): return "you" if p.human else p.name)
	_t("Jury: " + ", ".join(jn), Vector2(size.x / 2, 360), 18, MUT)
	if F.winner != "": _t("%s wins the season." % F.winner, Vector2(size.x / 2, 410), 24, GOLD)

func _house() -> void:
	_head("Free time", "Day %d. Sundown is coming." % G.S.day)
	var al := G.ranked()
	var dn := G.danger_names()
	var y := 150.0
	for k in al.size():
		var p: Dictionary = al[k]
		var c := CRIM.lightened(0.2) if dn.has(p.name) else INK
		_t("%d.  %s" % [k + 1, G.disp(p)], Vector2(260, y + k * 34), 22, c, HORIZONTAL_ALIGNMENT_LEFT, 400)
		_t("%d Pieces" % p.pieces, Vector2(600, y + k * 34), 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 200)
	_t("Red names are in danger at sundown.", Vector2(size.x / 2, size.y - 40), 18, MUT)

func _cage() -> void:
	var C = G.S.cg
	if C == null:
		return _lobby()
	var fin: bool = C.final
	_head("The Final" if fin else "The Last Stone", C.tw.txt)
	var n: int = C.stones if C.b != "" else G.stones_for(G.S.day)
	for k in n:
		var c := Vector2(size.x / 2 - (mini(n, 16) - 1) * 18 + (k % 16) * 36, 160 + int(k / 16) * 36)
		draw_circle(c, 13, GOLD)
		draw_arc(c, 13, 0, TAU, 20, Color("#7a5a20"), 2.0)
	var y := 290.0
	_t("1  The taker seals a number of stones to take.", Vector2(120, y), 21, INK, HORIZONTAL_ALIGNMENT_LEFT, 800)
	_t("2  The other player secretly seals a block.", Vector2(120, y + 36), 21, INK, HORIZONTAL_ALIGNMENT_LEFT, 800)
	_t("3  Same number: nothing is taken. You cannot block the same number twice in a row.", Vector2(120, y + 72), 21, INK, HORIZONTAL_ALIGNMENT_LEFT, 860)
	_t("%d stones left" % n, Vector2(size.x / 2, y + 120), 22, GOLD)

func _exile() -> void:
	_head("The Exile Area", "Code Break: four different digits, 1 to 7. Seven guesses.")
	var X = G.S.xg
	for k in 4:
		var r := Rect2(232 + k * 150, 140, 120, 140)
		draw_rect(r, Color("#0a1424"))
		draw_rect(r, Color("#2f7bff"), false, 3.0)
		var v := "?" if X == null or not X.done else str(X.code[k])
		_t(v, Vector2(r.get_center().x, r.get_center().y + 26), 72, Color("#cfe4ff"), HORIZONTAL_ALIGNMENT_CENTER, 120)
	draw_circle(Vector2(330, 340), 12, Color("#7de39b"))
	_t("placed: right digit, right place", Vector2(352, 347), 20, INK, HORIZONTAL_ALIGNMENT_LEFT, 500)
	draw_circle(Vector2(330, 382), 12, Color("#e8c25a"))
	_t("misplaced: in the code, wrong place", Vector2(352, 389), 20, INK, HORIZONTAL_ALIGNMENT_LEFT, 500)
	_t("Solved in n guesses scores 10 minus n. The leader returns on day 5.", Vector2(size.x / 2, 430), 18, MUT)

func _choice() -> void:
	_head("The Choice Room", "Every eliminated player stands here once.")
	draw_rect(Rect2(170, 140, 260, 250), Color("#0d1a33"))
	draw_rect(Rect2(170, 140, 260, 250), Color("#2f7bff"), false, 4.0)
	_t("BLUE DOOR", Vector2(300, 250), 30, Color("#7fd0ff"), HORIZONTAL_ALIGNMENT_CENTER, 260)
	_t("Leave the game", Vector2(300, 290), 20, INK, HORIZONTAL_ALIGNMENT_CENTER, 260)
	draw_rect(Rect2(594, 140, 260, 250), Color("#330d12"))
	draw_rect(Rect2(594, 140, 260, 250), Color("#ff2a3a"), false, 4.0)
	_t("RED DOOR", Vector2(724, 250), 30, Color("#ff6b75"), HORIZONTAL_ALIGNMENT_CENTER, 260)
	_t("Exile Area" if G.exile_open() else "Closed", Vector2(724, 290), 20, INK, HORIZONTAL_ALIGNMENT_CENTER, 260)

func _vault() -> void:
	_head("The Vault", "Four digits. Two tries.")
	for k in 4:
		_t(G.VAULT_RIDDLE[k + 1], Vector2(size.x / 2, 170 + k * 36), 22, INK, HORIZONTAL_ALIGNMENT_CENTER, -1, B.font_italic)
	_t("Prize +4 Pieces now.  Curse -5 at day 6 sundown unless you are in the top half.", Vector2(size.x / 2, 340), 20, GOLD)

## v8 table games: the title, the table state and the standing, from the engine
func _v8() -> void:
	var m = G.S.m
	if m == null or not G.TG.has(str(m.get("kind", ""))): return _lobby()
	var E = G.TG.E(m.kind)
	var st: Dictionary = m.st
	_head(E.TITLE, str(E.INTRO[1]) if E.INTRO.size() > 1 else "")
	var bd: Dictionary = E.board(st, -1, [])
	var y := 180.0
	for l in bd.info:
		_t(str(l), Vector2(size.x / 2, y), 26, Color("#f2ebe0"), HORIZONTAL_ALIGNMENT_CENTER, 900)
		y += 36
	y += 10
	for rr in E.ranking(st).slice(0, 8):
		_t("%s   %s" % [rr.name, E.seat_info(st, rr.i)], Vector2(size.x / 2, y), 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 900)
		y += 30
