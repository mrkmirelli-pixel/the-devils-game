extends CanvasLayer
## Clean HTML-style overlay: top bar (day, location, match, phase, Pieces, countdown), phase steps, players and table
## talk on the left with the rules paper always visible, Your move and the controls on the right, a turn banner, host
## subtitles that are always on, Tab leaderboard, N notebook with page flips, Rules with picture guides.

const Lang := preload("res://scripts/lang.gd")
const Seasons := preload("res://scripts/seasons.gd")
const Looks := preload("res://scripts/looks.gd")
const SG := preload("res://scripts/showgfx.gd")
const GOLD := Color("#d6b25e")
const GOLD2 := Color("#f1d48a")
const CRIM := Color("#a3202c")
const INK := Color("#f2ebe0")
const MUT := Color("#9d9186")
const BAD := Color("#ff7b84")
const GOOD := Color("#8fe39b")
const BLUE := Color("#7fd0ff")
const NOTE_PATH := "user://notebook_v1.json"
const NOTE_PAGES := 8

var world
var b2d
var root: Control
var top: PanelContainer
var crumbs := {}
var crumb_lbl: Label
var rules_tab: PanelContainer
var rules_head: Button
var rules_open_ := false
var rules_pinned := false
var rules_key := ""
var move_card: PanelContainer
var move_scroll: ScrollContainer
var page_nb: VBoxContainer
var page_nb_head: Label
var page_nb_edit: TextEdit
var page_btn: Button
var page_full := false
var page_hide_key := ""
var page_pref := true
var fades := {}
var host_who: Label
var voice
var sub_panel: VBoxContainer
var sub_who: Label
var sub_lbl: Label
var sub_t := 0.0
var pcs_lbl: Label
var timer_lbl: Label
var steps_box: HBoxContainer
var left: VBoxContainer
var right: VBoxContainer
var roster_box: VBoxContainer
var feed_box: VBoxContainer
var rules_box: VBoxContainer
var move_lbl: Label
var actions: VBoxContainer
var turn_panel: PanelContainer
var turn_lbl: Label
var host_panel: PanelContainer
var host_lbl: Label
var banner: Label
var prompt_lbl: PanelContainer
var prompt_txt: Label
var fade: ColorRect
var ov_dim: ColorRect
var ov_panel: PanelContainer
var ov_kind := ""
var title_layer: Control
var notes: Array = []
var note_page := 0
var note_edit: TextEdit
var note_head: Label
var note_card: Control
var shown_pcs := -1
var muted := false
var chat_name := ""
var chat_reply := ""
var chat_sub := ""
var theme_: Theme

var dealer_btn: Button
func _ready() -> void:
	layer = 5
	B.fonts()
	Lang.setup()
	theme_ = _make_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_
	add_child(root)
	var tg = preload("res://scripts/tags.gd").new()
	tg.world = world
	root.add_child(tg)
	b2d = preload("res://scripts/board2d.gd").new()
	b2d.world = world
	root.add_child(b2d)
	_load_notes()
	_build()
	tg.hud = [top, move_card, turn_panel, sub_panel, host_panel, prompt_lbl, rules_tab, left, right]
	# first launch only, and never over a running game or a screenshot run
	var cu := OS.get_cmdline_user_args()
	var shooting := false
	for a in cu:
		if str(a).begins_with("--shoot") or str(a) == "--director": shooting = true
	if not Lang.has_saved() and not G.AUTO and not shooting: open_lang(true)
	G.changed.connect(refresh)
	G.host_line.connect(_on_host)
	G.intro_line.connect(_on_intro)
	G.sfx.connect(func(_k): pass)

func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = B.font_ui
	th.default_font_size = 14
	var bp := _sb(Color("#7a1d26"), GOLD, 1, 8)
	var bh := _sb(Color("#962533"), GOLD2, 1, 8)
	var bd := _sb(Color("#2a2224"), Color("#4a3a30"), 1, 8)
	th.set_stylebox("normal", "Button", bp)
	th.set_stylebox("hover", "Button", bh)
	th.set_stylebox("pressed", "Button", _sb(Color("#5a141c"), GOLD2, 1, 8))
	th.set_stylebox("disabled", "Button", bd)
	th.set_stylebox("focus", "Button", _sb(Color(0, 0, 0, 0), GOLD2, 1, 8))
	th.set_color("font_color", "Button", INK)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("#6d625a"))
	th.set_font_size("font_size", "Button", 14)
	th.set_stylebox("normal", "OptionButton", _sb(Color("#1a1214"), Color("#5a4636"), 1, 6))
	th.set_stylebox("hover", "OptionButton", _sb(Color("#241a1c"), GOLD, 1, 6))
	th.set_stylebox("pressed", "OptionButton", _sb(Color("#241a1c"), GOLD, 1, 6))
	th.set_stylebox("focus", "OptionButton", _sb(Color(0, 0, 0, 0), GOLD, 1, 6))
	th.set_stylebox("panel", "PopupMenu", _sb(Color("#141012"), GOLD, 1, 6))
	th.set_color("font_color", "Label", INK)
	th.set_stylebox("normal", "LineEdit", _sb(Color("#1a1214"), Color("#5a4636"), 1, 6))
	th.set_stylebox("focus", "LineEdit", _sb(Color("#1a1214"), GOLD, 1, 6))
	th.set_stylebox("normal", "TextEdit", _sb(Color("#efe6d2"), Color("#b89b62"), 1, 4))
	th.set_stylebox("focus", "TextEdit", _sb(Color("#f3ebd9"), GOLD, 1, 4))
	th.set_color("font_color", "TextEdit", Color("#2a1a14"))
	th.set_color("caret_color", "TextEdit", Color("#7a1d26"))
	th.set_color("font_color", "CheckBox", INK)
	th.set_stylebox("panel", "TooltipPanel", _sb(Color("#141012"), GOLD, 1, 6))
	return th

func _sb(bg: Color, border: Color, bw: int = 1, rad: int = 10, pad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = pad + 4
	s.content_margin_right = pad + 4
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

# ---------------------------------------------------------------- layout
func _build() -> void:
	# a thin, translucent strip: where you are on the left, pieces and the clock on the right; nothing else up top
	top = PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.03, 0.02, 0.025, 0.55)
	tsb.content_margin_left = 22
	tsb.content_margin_right = 18
	tsb.content_margin_top = 6
	tsb.content_margin_bottom = 6
	tsb.border_width_bottom = 1
	tsb.border_color = Color(0.84, 0.7, 0.37, 0.18)
	top.add_theme_stylebox_override("panel", tsb)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 46)
	root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	top.add_child(hb)
	var brand := _lab(hb, G.TITLE.to_upper(), 15, Color(GOLD, 0.8), false, B.font_serif)
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for k in ["Day", "Location", "Match", "Phase"]:
		crumbs[k] = Label.new()
	crumb_lbl = _lab(hb, "", 13, INK, false)
	crumb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crumb_lbl.add_theme_color_override("font_color", Color(INK, 0.82))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp2)
	for b in [["Settings", open_settings]]:
		var gb := _btn(hb, b[0], b[1], "ghost")
		gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pv := HBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	hb.add_child(pv)
	_lab(pv, "PIECES", 10, MUT, false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pcs_lbl = _lab(pv, "4", 20, GOLD2, false)
	var tv := HBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	hb.add_child(tv)
	_lab(tv, "TIME", 10, MUT, false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timer_lbl = _lab(tv, "--:--", 20, INK, false)
	timer_lbl.custom_minimum_size = Vector2(62, 0)
	steps_box = HBoxContainer.new()
	# the step strip sits at the top right, under the clock, clear of the big screen in the middle
	steps_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	steps_box.offset_left = -620; steps_box.offset_right = -24
	steps_box.offset_top = 46; steps_box.offset_bottom = 66
	steps_box.alignment = BoxContainer.ALIGNMENT_END
	steps_box.add_theme_constant_override("separation", 14)
	steps_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(steps_box)
	# kept for the Tab board and the notebook; not drawn over the room
	left = VBoxContainer.new()
	left.visible = false
	root.add_child(left)
	roster_box = VBoxContainer.new()
	left.add_child(roster_box)
	feed_box = VBoxContainer.new()
	left.add_child(feed_box)
	# the rules paper folds into a small corner tab; click (or hover) to open it, it opens by itself for a new match
	rules_tab = PanelContainer.new()
	rules_tab.add_theme_stylebox_override("panel", _sb(Color("#e9dfc8"), Color("#b89b62"), 1, 6, 8))
	rules_tab.anchor_top = 1.0
	rules_tab.anchor_bottom = 1.0
	rules_tab.anchor_left = 1.0
	rules_tab.anchor_right = 1.0
	rules_tab.offset_right = -18
	rules_tab.offset_left = -138
	rules_tab.offset_bottom = -14
	rules_tab.grow_vertical = Control.GROW_DIRECTION_BEGIN
	rules_tab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rules_tab.custom_minimum_size = Vector2(120, 0)
	rules_tab.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(rules_tab)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rules_tab.add_child(rv)
	rules_head = Button.new()
	rules_head.flat = true
	rules_head.focus_mode = Control.FOCUS_NONE
	rules_head.text = "RULES   R"
	rules_head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	rules_head.add_theme_color_override("font_color", Color("#7a1d26"))
	rules_head.add_theme_color_override("font_hover_color", Color("#a3202c"))
	rules_head.add_theme_font_size_override("font_size", 12)
	rules_head.pressed.connect(func(): _rules_open(not rules_open_, false))
	rv.add_child(rules_head)
	rules_box = VBoxContainer.new()
	rules_box.add_theme_constant_override("separation", 3)
	rules_box.custom_minimum_size = Vector2(280, 0)
	rules_box.visible = false
	rv.add_child(rules_box)
	# the notebook tab mirrors it in the other corner
	notes_tab = PanelContainer.new()
	notes_tab.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.05, 0.055, 0.82), Color(GOLD, 0.55), 1, 6, 8))
	notes_tab.anchor_top = 1.0
	notes_tab.anchor_bottom = 1.0
	notes_tab.offset_left = 18
	notes_tab.offset_bottom = -14
	notes_tab.grow_vertical = Control.GROW_DIRECTION_BEGIN
	notes_tab.custom_minimum_size = Vector2(120, 0)
	notes_tab.visible = false
	root.add_child(notes_tab)
	var nb := Button.new()
	nb.flat = true
	nb.focus_mode = Control.FOCUS_NONE
	nb.text = "NOTES   N"
	nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nb.add_theme_color_override("font_color", GOLD)
	nb.add_theme_color_override("font_hover_color", GOLD2)
	nb.add_theme_font_size_override("font_size", 12)
	nb.pressed.connect(open_notes)
	var nvb := VBoxContainer.new()
	notes_tab.add_child(nvb)
	nvb.add_child(nb)
	dealer_btn = Button.new()
	dealer_btn.flat = true
	dealer_btn.focus_mode = Control.FOCUS_NONE
	dealer_btn.text = "ASK DEALER"
	dealer_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	dealer_btn.add_theme_color_override("font_color", GOLD)
	dealer_btn.add_theme_color_override("font_hover_color", GOLD2)
	dealer_btn.add_theme_font_size_override("font_size", 12)
	dealer_btn.pressed.connect(func(): G.dealer_ask("what can i do now"))
	nvb.add_child(dealer_btn)
	# your move: one quiet card on the right that is only there when there is something to decide
	right = VBoxContainer.new()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_top = 1.0
	right.anchor_bottom = 1.0
	right.offset_left = -318
	right.offset_right = -18
	right.offset_top = -18
	right.offset_bottom = -62
	right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	right.add_theme_constant_override("separation", 8)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	var mvp := PanelContainer.new()
	mvp.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.035, 0.04, 0.78), Color(0.84, 0.7, 0.37, 0.35), 1, 12, 12))
	mvp.size_flags_vertical = Control.SIZE_SHRINK_END
	right.add_child(mvp)
	move_card = mvp
	var mhb := HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 22)
	mhb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mvp.add_child(mhb)
	# the notebook sits beside the full page, so you can write while you decide
	page_nb = VBoxContainer.new()
	page_nb.custom_minimum_size = Vector2(300, 0)
	page_nb.add_theme_constant_override("separation", 8)
	page_nb.visible = false
	mhb.add_child(page_nb)
	page_nb_head = _lab(page_nb, "NOTEBOOK", 10, Color(GOLD, 0.85), false)
	var pnc := PanelContainer.new()
	pnc.add_theme_stylebox_override("panel", _sb(Color("#e9dfc8"), Color("#b89b62"), 1, 4, 6))
	pnc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_nb.add_child(pnc)
	page_nb_edit = TextEdit.new()
	page_nb_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	page_nb_edit.add_theme_font_override("font", B.font_serif)
	page_nb_edit.add_theme_font_size_override("font_size", 18)
	page_nb_edit.placeholder_text = "Private notes. Saved on this computer."
	page_nb_edit.text_changed.connect(func(): notes[note_page] = page_nb_edit.text; _save_notes())
	pnc.add_child(page_nb_edit)
	var pnr := HBoxContainer.new(); page_nb.add_child(pnr)
	_btn(pnr, "Prev page", func(): _page_flip(-1), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(pnr, "Next page", func(): _page_flip(1), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mhb.add_child(mv)
	var mh := HBoxContainer.new(); mv.add_child(mh)
	var ml := _lab(mh, "YOUR MOVE", 10, Color(GOLD, 0.85), false)
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_btn = _btn(mh, "View the table   V", func(): _page_toggle(), "g")
	page_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	page_btn.custom_minimum_size = Vector2(150, 26)
	page_btn.add_theme_font_size_override("font_size", 11)
	move_lbl = _lab(mv, "", 14, INK)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.custom_minimum_size = Vector2(0, 0)
	mv.add_child(sc)
	move_scroll = sc
	actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 7)
	sc.add_child(actions)
	# turn banner, host subtitles, prompt, room banner. Words live in a soft band along the bottom edge, never over the table.
	var band := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.0)); gr.set_color(1, Color(0, 0, 0, 0.72))
	gt.gradient = gr; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 4; gt.height = 64
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.anchor_left = 0.0; band.anchor_right = 1.0; band.anchor_top = 1.0; band.anchor_bottom = 1.0
	band.offset_top = -118; band.offset_bottom = 0
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)
	root.move_child(band, 1)
	# and a darker strip along the top, so the status line never sits on top of the big screen's own words
	var tband := TextureRect.new()
	var gt2 := GradientTexture2D.new()
	var gr2 := Gradient.new()
	gr2.set_color(0, Color(0.02, 0.012, 0.015, 0.9)); gr2.set_color(1, Color(0, 0, 0, 0.0))
	gt2.gradient = gr2; gt2.fill_from = Vector2(0, 0); gt2.fill_to = Vector2(0, 1); gt2.width = 4; gt2.height = 64
	tband.texture = gt2
	tband.stretch_mode = TextureRect.STRETCH_SCALE
	tband.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tband.anchor_left = 0.0; tband.anchor_right = 1.0; tband.anchor_top = 0.0; tband.anchor_bottom = 0.0
	tband.offset_top = 0; tband.offset_bottom = 78
	tband.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tband)
	root.move_child(tband, 1)
	turn_panel = PanelContainer.new()
	turn_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.02, 0.025, 0.62), Color(0.84, 0.7, 0.37, 0.25), 1, 18, 6))
	turn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_panel.anchor_left = 0.5
	turn_panel.anchor_right = 0.5
	turn_panel.anchor_top = 1.0
	turn_panel.anchor_bottom = 1.0
	turn_panel.offset_left = -330
	turn_panel.offset_right = 330
	turn_panel.offset_top = -44
	turn_panel.offset_bottom = -14
	turn_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(turn_panel)
	turn_lbl = _lab(turn_panel, "", 13, Color(GOLD2, 0.95), false)
	turn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_panel = PanelContainer.new()
	host_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	host_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_panel.anchor_left = 0.5
	host_panel.anchor_right = 0.5
	host_panel.anchor_top = 1.0
	host_panel.anchor_bottom = 1.0
	host_panel.offset_left = -360
	host_panel.offset_right = 360
	host_panel.offset_top = -112
	host_panel.offset_bottom = -50
	host_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(host_panel)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_END
	hv.add_theme_constant_override("separation", 2)
	host_panel.add_child(hv)
	host_who = _lab(hv, "THE HOST", 10, Color(GOLD, 0.9), false)
	host_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_lbl = _lab(hv, "", 17, INK, true, B.font_italic)
	host_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	host_lbl.add_theme_constant_override("outline_size", 6)
	host_panel.visible = false
	# bot subtitles: one quiet line, the speaker's name in their colour
	sub_panel = VBoxContainer.new()
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_panel.anchor_left = 0.5
	sub_panel.anchor_right = 0.5
	sub_panel.anchor_top = 1.0
	sub_panel.anchor_bottom = 1.0
	sub_panel.offset_left = -340
	sub_panel.offset_right = 340
	sub_panel.offset_top = -110
	sub_panel.offset_bottom = -50
	sub_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sub_panel.alignment = BoxContainer.ALIGNMENT_END
	sub_panel.add_theme_constant_override("separation", 1)
	root.add_child(sub_panel)
	sub_who = _lab(sub_panel, "", 10, GOLD, false)
	sub_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl = _lab(sub_panel, "", 15, INK, true)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l in [sub_who, sub_lbl]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 6)
	sub_panel.visible = false
	prompt_lbl = PanelContainer.new()
	prompt_lbl.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.05, 0.05, 0.92), GOLD, 1, 14, 6))
	prompt_lbl.anchor_left = 0.5
	prompt_lbl.anchor_right = 0.5
	prompt_lbl.anchor_top = 1.0
	prompt_lbl.anchor_bottom = 1.0
	prompt_lbl.offset_left = -130
	prompt_lbl.offset_right = 130
	prompt_lbl.offset_top = -156
	prompt_lbl.offset_bottom = -122
	root.add_child(prompt_lbl)
	prompt_txt = _lab(prompt_lbl, "", 15, GOLD2, false)
	prompt_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.visible = false
	banner = Label.new()
	banner.add_theme_font_override("font", B.font_serif)
	banner.add_theme_font_size_override("font_size", 40)
	banner.add_theme_color_override("font_color", GOLD2)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	banner.add_theme_constant_override("outline_size", 8)
	banner.anchor_left = 0.5
	banner.anchor_right = 0.5
	banner.offset_left = -300
	banner.offset_right = 300
	banner.offset_top = 112
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	ov_dim = ColorRect.new()
	ov_dim.color = Color(0, 0, 0, 0.62)
	ov_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov_dim.visible = false
	root.add_child(ov_dim)
	ov_panel = PanelContainer.new()
	ov_panel.add_theme_stylebox_override("panel", _sb(Color("#120d0e"), GOLD, 1, 12, 16))
	ov_panel.anchor_left = 0.5
	ov_panel.anchor_right = 0.5
	ov_panel.anchor_top = 0.5
	ov_panel.anchor_bottom = 0.5
	ov_panel.visible = false
	root.add_child(ov_panel)

func _card(parent: Control, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.04, 0.045, 0.86), Color("#3a2a24"), 1, 10))
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pc.add_child(v)
	if title != "":
		_lab(v, title.to_upper(), 11, GOLD, false)
	return v

func _paper(parent: Control) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _sb(Color("#e9dfc8"), Color("#b89b62"), 1, 4, 8))
	pc.custom_minimum_size = Vector2(0, 150)
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	return v

func _lab(parent: Control, text: String, size: int = 14, col: Color = INK, wrap: bool = true, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font != null:
		l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func _btn(parent: Control, text: String, cb: Callable, kind: String = "p", disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if kind == "ghost":
		var g0 := StyleBoxFlat.new()
		g0.bg_color = Color(0, 0, 0, 0)
		g0.content_margin_left = 8; g0.content_margin_right = 8; g0.content_margin_top = 3; g0.content_margin_bottom = 3
		var g1 := g0.duplicate()
		g1.bg_color = Color(1, 1, 1, 0.06)
		g1.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", g0)
		b.add_theme_stylebox_override("hover", g1)
		b.add_theme_stylebox_override("pressed", g1)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color(INK, 0.7))
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
	elif kind == "wheel":
		b.add_theme_stylebox_override("normal", _sb(Color(0.05, 0.035, 0.04, 0.8), Color(0.84, 0.7, 0.37, 0.4), 1, 20, 6))
		b.add_theme_stylebox_override("hover", _sb(Color(0.33, 0.08, 0.1, 0.92), GOLD2, 1, 20, 6))
		b.add_theme_stylebox_override("pressed", _sb(Color(0.4, 0.1, 0.12, 0.95), GOLD2, 1, 20, 6))
		b.add_theme_font_size_override("font_size", 13)
	elif kind == "g":
		b.add_theme_stylebox_override("normal", _sb(Color("#1a1214"), GOLD, 1, 8))
		b.add_theme_stylebox_override("hover", _sb(Color("#2a1c1e"), GOLD2, 1, 8))
	elif kind == "bl":
		b.add_theme_stylebox_override("normal", _sb(Color("#123060"), BLUE, 1, 8))
		b.add_theme_stylebox_override("hover", _sb(Color("#1a4080"), BLUE, 1, 8))
	elif kind == "sel":
		b.add_theme_stylebox_override("normal", _sb(Color("#3a2a10"), GOLD2, 2, 8))
		b.add_theme_stylebox_override("hover", _sb(Color("#4a3614"), GOLD2, 2, 8))
	if b.autowrap_mode != TextServer.AUTOWRAP_OFF and text.length() > 0:
		# autowrap buttons collapse to one letter in boxes with no spare room: reserve the text width, capped
		var fnt := b.get_theme_font("font")
		var fs := b.get_theme_font_size("font_size")
		var w := fnt.get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0
		b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, minf(w, 220.0))
	b.pressed.connect(func():
		_click()
		cb.call())
	parent.add_child(b)
	return b

func _opt(parent: Control, items: Array, sel: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		o.add_item(str(items[i]), i)
	o.select(clampi(sel, 0, items.size() - 1))
	o.item_selected.connect(cb)
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size = Vector2(40, 0)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(o)
	return o

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _click() -> void:
	G.sfx.emit("click")

# ---------------------------------------------------------------- per frame
var page_t := 0.0
var cd_lbl: Label = null
var move_clock: Label = null  ## big countdown inside the Your move card
func _process(_d: float) -> void:
	_process_chat()
	_hl_tick(_d)
	if G.S.is_empty():
		return
	page_t += _d
	if page_t > 0.2:
		page_t = 0.0
		if move_card.visible: _page_layout(true)
	timer_lbl.text = G.cd_text() if G.cd_kind != "" else G.fmt_time()
	if cd_lbl != null and is_instance_valid(cd_lbl): cd_lbl.text = "%s  %s" % [("Preparation left" if G.cd_kind == "prep" else "Time left"), G.cd_text()]
	if sub_t > 0.0:
		sub_t -= _d
		if sub_t <= 0.0 or host_panel.visible:
			sub_t = 0.0
			_fade(sub_panel, false, 0.35)
	timer_lbl.add_theme_color_override("font_color", BAD if (G.timer_key != "" and G.TL < 10) else INK)
	if move_clock != null and is_instance_valid(move_clock):
		move_clock.text = G.fmt_time()
		move_clock.add_theme_color_override("font_color", BAD if (G.timer_key != "" and G.TL < 10) else GOLD2)
	if world and world.walk != null:
		turn_lbl.text = "Walking up to the Main Hall  |  Space to skip"

func show_sub(who: String, text: String, dur: float) -> void:
	var p := G.by_name(who) if not G.S.is_empty() else {}
	sub_who.text = who.to_upper()
	sub_who.add_theme_color_override("font_color", B.hexc(p.col).lightened(0.25) if not p.is_empty() else GOLD)
	sub_lbl.text = text
	sub_t = dur
	_stack_subs()
	_fade(sub_panel, true, 0.2)

func _on_host(text: String) -> void:
	if text != "":
		host_lbl.text = text
	_stack_subs(text != "")
	_fade(host_panel, text != "", 0.25)

## The bot subtitle and the host line never draw on top of each other: while the host speaks, the bot line sits above it.
func _stack_subs(host_on: bool = false) -> void:
	var up: bool = host_on or (host_panel.visible and host_panel.modulate.a > 0.5 and host_lbl.text != "")
	sub_panel.offset_top = -205 if up else -110
	sub_panel.offset_bottom = -165 if up else -50

## Soft show/hide for any panel: fades instead of popping.
func _fade(n: CanvasItem, on: bool, dur: float = 0.3) -> void:
	if n == null:
		return
	var key := n.get_instance_id()
	var cur = fades.get(key)
	if on and n.visible and n.modulate.a > 0.99 and cur == null:
		return
	if not on and not n.visible:
		return
	if cur != null and cur.is_valid():
		cur.kill()
	if G.AUTO and DisplayServer.get_name() == "headless":
		n.visible = on
		n.modulate.a = 1.0
		return
	if on and not n.visible:
		n.modulate.a = 0.0
		n.visible = true
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(n, "modulate:a", 1.0 if on else 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not on:
		tw.tween_callback(func(): n.visible = false)
	tw.tween_callback(func(): fades.erase(key))
	fades[key] = tw

var notes_tab: PanelContainer
var rules_tw: Tween
func _rules_open(on: bool, pin: bool) -> void:
	if on == rules_open_ and rules_box.visible == on:
		return
	rules_open_ = on
	rules_pinned = on and pin
	rules_head.text = "RULES   R" if not on else "RULES   (R or Esc to close)"
	# the move card steps aside while the rules are open, and comes back after
	if right: _fade(right, not on, 0.25)
	if rules_tw: rules_tw.kill()
	if on and not rules_box.visible:
		rules_box.modulate.a = 0.0
		rules_box.visible = true
		rules_tab.offset_bottom = 10
		rules_tw = create_tween().set_parallel(true)
		rules_tw.tween_property(rules_box, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
		rules_tw.tween_property(rules_tab, "offset_bottom", -14.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif not on and rules_box.visible:
		rules_tw = create_tween()
		rules_tw.tween_property(rules_box, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
		rules_tw.tween_callback(func(): if not rules_open_: rules_box.visible = false)

func show_banner(t: String) -> void:
	if t == "":
		return
	banner.text = t
	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.35)
	tw.tween_interval(1.6)
	tw.tween_property(banner, "modulate:a", 0.0, 0.6)
	if not G.AUTO:
		var tf := create_tween()
		fade.color.a = 0.85
		tf.tween_property(fade, "color:a", 0.0, 0.6)

func show_prompt(t: String) -> void:
	prompt_lbl.visible = t != "" and ov_kind == ""
	prompt_txt.text = t

# ---------------------------------------------------------------- refresh
func refresh() -> void:
	if G.S.is_empty():
		return
	if title_layer and not menu_up:
		title_layer.queue_free()
		title_layer = null
	if not menu_up:
		right.visible = true
		pcs_lbl.visible = not G.SPECT
		pcs_lbl.get_parent().visible = not G.SPECT
		timer_lbl.visible = true
	if notes_tab and not notes_tab.visible: _fade(notes_tab, true, 0.4)
	if dealer_btn: dealer_btn.visible = G.S.get("m") != null
	var v := view()
	crumbs.Day.text = "%d of %d" % [mini(G.S.day, G.DAYS), G.DAYS]
	crumbs.Location.text = v.loc
	crumbs.Match.text = v.match
	crumbs.Match.add_theme_color_override("font_color", GOLD2 if v.match != "None" else INK)
	crumbs.Phase.text = v.phase
	crumbs.Phase.add_theme_color_override("font_color", GOLD2)
	var parts: Array = [tr("Day %d of %d") % [mini(G.S.day, G.DAYS), G.DAYS], v.loc]
	if v.match != "None": parts.append(v.match)
	if str(v.phase) != "": parts.append(v.phase)
	crumb_lbl.text = "   \u00b7   ".join(parts)
	if b2d != null: b2d.sync()
	_pieces()
	_clear(steps_box)
	var steps: Array = v.get("steps", [])
	for k in steps.size():
		var on: int = v.get("on", 0)
		var sl := _lab(steps_box, steps[k].to_upper(), 10, GOLD2 if k == on else (Color(INK, 0.55) if k < on else Color(MUT, 0.5)), false)
		sl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		sl.add_theme_constant_override("outline_size", 4)
		if k == on:
			sl.add_theme_font_size_override("font_size", 11)
	_roster()
	_feed()
	_rules_paper(v.rules)
	move_lbl.text = v.move
	_clear(actions)
	_actions()
	var need := actions.get_child_count() > 0 or str(v.move) != ""
	_fade(move_card, need)
	_page_layout(need)
	var tt: String = v.turn
	if G.reveal_cur != null:
		tt = "Revealed one at a time  |  " + G.reveal_cur.text
	turn_lbl.text = tt
	_fade(turn_panel, tt != "")
	if ov_kind == "lb":
		_show_lb()
	_coach()

## One clean full-screen page whenever it is your turn to decide; V folds it to a small card so you can watch the table.
func _page_key() -> String:
	var d: Dictionary = G.decision()
	return str(d.get("key", "")) if not d.is_empty() else ""

func _page_layout(need: bool) -> void:
	var k := _page_key()
	var want := need and page_pref and k != "" and k != page_hide_key and not G.busy() and G.host_cur == "" and ov_kind == ""
	var vs := get_viewport().get_visible_rect().size
	if want != page_full:
		page_full = want
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if want:
			right.anchor_left = 0.0; right.anchor_top = 0.0
			right.offset_left = vs.x - 318; right.offset_top = vs.y - 18
			var two: bool = b2d != null and b2d.shown
			tw.tween_property(right, "offset_left", (vs.x - 446.0) if two else 60.0, 0.38)
			tw.tween_property(right, "offset_top", 56.0, 0.38)
			right.offset_right = -14 if two else -60; right.offset_bottom = -100 if two else -215
			move_card.add_theme_stylebox_override("panel", _sb(Color(0.045, 0.032, 0.036, 0.975), Color(0.84, 0.7, 0.37, 0.45), 1, 14, 22))
		else:
			right.anchor_left = 1.0; right.anchor_top = 1.0
			right.offset_left = -318 - vs.x * 0.4; right.offset_top = -18
			tw.tween_property(right, "offset_left", -318.0, 0.32)
			right.offset_right = -18; right.offset_bottom = -62
			move_card.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.035, 0.04, 0.78), Color(0.84, 0.7, 0.37, 0.35), 1, 12, 12))
	page_nb.visible = page_full and not (b2d != null and b2d.shown)
	if world: world.cursor_need = page_full
	move_card.size_flags_vertical = Control.SIZE_EXPAND_FILL if page_full else Control.SIZE_SHRINK_END
	move_lbl.add_theme_font_size_override("font_size", 18 if page_full else 14)
	page_btn.visible = k != ""
	page_btn.text = "View the table   V" if page_full else "Open your move   V"
	if page_full:
		page_nb_head.text = "NOTEBOOK  |  PAGE %d OF %d" % [note_page + 1, NOTE_PAGES]
		if not page_nb_edit.has_focus(): page_nb_edit.text = notes[note_page]
		move_scroll.custom_minimum_size.y = 0.0
		move_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		move_scroll.size_flags_vertical = Control.SIZE_FILL
		move_scroll.custom_minimum_size.y = minf(actions.get_combined_minimum_size().y, vs.y - 420.0)

func _page_toggle() -> void:
	var k := _page_key()
	if k == "": return
	if page_full: page_hide_key = k
	else: page_hide_key = ""; page_pref = true
	G.sfx.emit("page")
	_page_layout(move_card.visible)

func _page_flip(d: int) -> void:
	notes[note_page] = page_nb_edit.text
	note_page = clampi(note_page + d, 0, NOTE_PAGES - 1)
	page_nb_edit.text = notes[note_page]
	page_nb_head.text = "NOTEBOOK  |  PAGE %d OF %d" % [note_page + 1, NOTE_PAGES]
	G.sfx.emit("page")

const COACH := {
	"lobby": "This is the house. Walk with W A S D and look with the mouse. Talk to anyone with E. The host will call everyone to the game room when the clock runs out.",
	"lie": "Your move page opens whenever you have a choice. Read your two clues first and write them in the notebook beside the page. A lie no one catches pays +3.",
	"house": "Free time. Make a pact with someone you trust: a pact partner can shield you from the cage. Press Tab to see who is low.",
	"sundown": "Sundown. The lowest player enters the cage and picks an opponent. Each turn one of you takes stones and the other tries to guess the take and block it.",
	"tally": "The Tally. A target, three signs and two shared cards are up; your two private cards are the first two buttons. Click your cards in the order you want them in the sign row, read left to right. Then check, call, raise or fold. Closest number takes the pot.",
	"ledger": "The Ledger. Pick one Object, one Room and one Hour and Ask: the first player round the table holding any of them shows you one in secret. Cards you hold or have seen are marked. Accuse only when you are sure.",
	"recall": "The Recall. Look hard at your two tiles: they turn back over. Then bid for each tile in turn. A tile someone else peeked at and bids hard on is probably good.",
	"pairs": "The Pairs. The lowest on Pieces picks a partner first. Each round your team lays one card each; get close to the target without going over. At the end, Share or Take.",
	"night": "Night. Visit one bedroom for a private word, listen at a wall, or record a confessional by the landing. Your bed ends the night.",
	"choice": "Someone is out. They choose a door that changes the next days.",
}
var coach_panel: PanelContainer
func _coach() -> void:
	var st: String = G.S.get("stage", "")
	var on: bool = bool(G.S.get("tut", false)) and (int(G.S.day) <= 2 or st in ["tally", "ledger", "recall", "pairs"]) and COACH.has(st) and not G.S.get("tut_seen", {}).has(st) and not menu_up
	if coach_panel == null:
		coach_panel = PanelContainer.new()
		coach_panel.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.06, 0.03, 0.92), GOLD, 1, 10, 14))
		coach_panel.anchor_left = 0.5; coach_panel.anchor_right = 0.5
		coach_panel.offset_left = -300; coach_panel.offset_right = 300; coach_panel.offset_top = 52
		coach_panel.visible = false
		root.add_child(coach_panel)
	if not on:
		if coach_panel.visible: _fade(coach_panel, false, 0.25)
		return
	_clear(coach_panel)
	var v := VBoxContainer.new(); coach_panel.add_child(v)
	_lab(v, "TUTORIAL", 10, GOLD, false)
	_lab(v, COACH[st], 14, INK)
	_btn(v, "Got it", func(): G.S.tut_seen[st] = true; _coach(), "g")
	if not coach_panel.visible: _fade(coach_panel, true, 0.35)

func _pieces() -> void:
	var to: int = G.me().pieces
	if shown_pcs < 0 or G.AUTO:
		shown_pcs = to
		pcs_lbl.text = str(to)
		return
	if to != shown_pcs:
		var from := shown_pcs
		shown_pcs = to
		var tw := create_tween()
		tw.tween_method(func(x): pcs_lbl.text = str(roundi(x)), float(from), float(to), 0.7)
		pcs_lbl.add_theme_color_override("font_color", GOOD if to > from else BAD)
		tw.tween_callback(func(): pcs_lbl.add_theme_color_override("font_color", GOLD2))
		G.sfx.emit("good" if to > from else "bad")

func _tag(p: Dictionary) -> String:
	if p.human: return ""
	if p.out: return "Exile" if (p.exiled and not p.gone) else "Out day %d" % p.out
	var t := G.trust_of(p, "Mark")
	if G.pacted(p.name, "Mark"): return "Pact"
	if t >= 2: return "Ally +%d" % t
	if t <= -2: return "Grudge %d" % t
	return "Trust %s%d" % ["+" if t > 0 else "", t]

func _roster() -> void:
	_clear(roster_box)
	_lab(roster_box, "PLAYERS", 11, GOLD, false)
	var ps: Array = G.S.players.duplicate()
	ps.sort_custom(func(a, b):
		if bool(a.out) != bool(b.out): return not a.out
		return a.pieces > b.pieces)
	var dn := G.danger_names() if G.S.stage == "house" else []
	for p in ps:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		roster_box.add_child(h)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.color = B.hexc(p.col) if not p.out else Color("#3a3330")
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var nm := _lab(h, G.disp(p), 13, (MUT if p.out else (BAD if dn.has(p.name) else (GOLD2 if p.human else INK))), false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		_lab(h, _tag(p), 11, MUT if p.out else (GOOD if G.pacted(p.name, "Mark") else (BAD if G.trust_of(p, "Mark") <= -2 else MUT)), false)
		if not p.out: h.add_child(SG.stack(int(p.pieces), 6))
		_lab(h, "" if p.out else str(p.pieces), 13, GOLD2, false).custom_minimum_size = Vector2(22, 0)

func _feed() -> void:
	_clear(feed_box)
	_lab(feed_box, "TABLE TALK", 11, GOLD, false)
	if G.S.feed.is_empty():
		_lab(feed_box, "Quiet for now.", 12, MUT)
	for f in G.S.feed.slice(0, 7):
		var l := _lab(feed_box, "%s: %s" % [f.n, f.t], 12, INK)
		l.add_theme_color_override("font_color", GOLD if f.n == "House" else INK)

var rules_seen := {}
func _rules_paper(rules: Array) -> void:
	_clear(rules_box)
	rules_tab.visible = not rules.is_empty()
	var key := str(rules.hash())
	if key != rules_key:
		rules_key = key
		# the paper unfolds by itself only the first time a set of rules appears, then folds back into its tab
		if not rules.is_empty() and not G.AUTO and not rules_seen.has(key) and not OS.get_cmdline_user_args().has("--director"):
			rules_seen[key] = true
			# new rules: the tab glows twice instead of covering the room
			var gt := create_tween()
			for i in 2:
				gt.tween_property(rules_tab, "modulate", Color(1.35, 1.25, 1.0), 0.45).set_trans(Tween.TRANS_SINE)
				gt.tween_property(rules_tab, "modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE)
	for i in rules.size():
		_lab(rules_box, "%d. %s" % [i + 1, rules[i]], 11, Color("#2a1a14"))
	var pg := Button.new()
	pg.flat = true
	pg.focus_mode = Control.FOCUS_NONE
	pg.text = "Open the picture guide"
	pg.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pg.add_theme_color_override("font_color", Color("#7a1d26"))
	pg.add_theme_font_size_override("font_size", 11)
	pg.pressed.connect(func():
		_rules_open(false, false)
		open_rules())
	rules_box.add_child(pg)

# ---------------------------------------------------------------- what the player sees as their move
func view() -> Dictionary:
	var S: Dictionary = G.S
	var st: String = S.stage
	var v := {"match": "None", "phase": "", "loc": "The House", "move": "", "turn": "", "rules": [], "steps": [], "on": 0}
	match st:
		"lobby":
			v.phase = "Morning"
			v.loc = "The Study" if (world and world.study_who != "") else "Upstairs" if (world and world.room == "upstairs") else "The Living Room"
			v.move = "Day %d. %d players remain. The host will announce the match. Walk with WASD, talk to the others, and wait for the call.%s" % [S.day, G.alive().size(), " Finale stakes: places pay double Pieces tonight." if S.day >= 6 else ""]
			v.turn = "Free time in the house"
			v.rules = ["Each day: a match in the Main Hall, free time in the House, then sundown.", "Matches pay Pieces by place: 1st +3, 2nd +2, 3rd +1, bottom quarter -1.", "Rivals remember pacts, betrayals and accusations.", "Walk up to a player and press E to talk."]
		"v8":
			var vst: Dictionary = S.m.st
			var VE = G.TG.E(S.m.kind)
			v.match = VE.TITLE; v.loc = "The Main Hall"; v.steps = ["Play", "Results"]; v.on = 1 if vst.over else 0; v.rules = VE.RULES
			if vst.over:
				v.phase = "Results"; v.move = "The match is over. Read the results, then go to the House."; v.turn = _finish_line()
			elif G._mi() >= 0 and VE.turn(vst).has(G._mi()):
				v.phase = tr("Your move"); v.move = tr("Click a lit spot on the table, or choose below. A move with several steps (counter, then square, then wall) builds up one click at a time."); v.turn = tr("Your move")
			else:
				var who: Array = G.v8_who.filter(func(n): return n != "Mark")
				var nm := ", ".join(who) if who.size() <= 2 else tr("The table")
				v.phase = tr("Waiting")
				if G._mi() >= 0 and VE.turn(vst).has(G._mi()):
					v.move = tr("Your move is in. The others are still choosing.")
					v.turn = tr("Waiting for the others")
				elif who.is_empty():
					v.move = tr("Watch the table."); v.turn = tr("Watching")
				else:
					v.move = tr("%s is choosing. Watch the table, nothing is hidden from you that the rules keep public.") % nm
					v.turn = tr("%s is choosing") % nm
		"night":
			v.phase = "Night"
			v.loc = "Upstairs"
			var NT: Dictionary = S.nt
			v.move = "The house is dark. Visit one bedroom for a private word, put your ear to a wall, or record a confessional by the landing. Your bed ends the night."
			if NT.invite != "": v.move = "%s asked you to come to their room. " % NT.invite + v.move
			v.turn = tr("Night  |  Day %d") % S.day
			v.rules = ["One private conversation per night: secrets, plots against someone, pacts, promises.", "A plot makes your partner go after the target at the next sundown.", "Listening at the wall tells you real plans. Sharp ears may catch you, and they will remember.", "A promise broken in the cage is a betrayal everyone hears about.", "Confessionals play back at the end of the season."]
		"house":
			v.phase = "Free time"
			v.loc = "The Study" if (world and world.study_who != "") else "The Vault" if (world and world.vault_mode) else ("Upstairs" if (world and world.room == "upstairs") else "The Living Room")
			var HD = S.hd
			v.move = "Answer the deal offer, talk to anyone (walk up and press E), then go to sundown." if (HD != null and HD.state == "open" and HD.from != "") else "Walk around, talk to anyone (E), then go to sundown when you are ready."
			if G.vault_available() and not (world and world.vault_mode):
				v.move += " Something glows by the bar: the vault door is open to guesses today."
			if world and world.vault_mode:
				v.move = "The vault. Solve the riddle on the wall. Three tries before the lock seizes."
			v.turn = "Free time  |  Sundown when you are ready"
			v.rules = G.CAGE_RULES
		"final" when S.get("fin") != null and S.fin.phase in ["speech", "vote"]:
			v.match = "The Final"; v.loc = "The Main Hall"; v.steps = G.FSTEPS; v.on = 2 if S.fin.phase == "speech" else 3
			v.phase = G.FSTEPS[v.on]
			v.move = "Make your case to the jury, out loud. Then rest your case." if S.fin.phase == "speech" else "The jury has voted."
			v.turn = v.phase
			v.rules = ["Semi-final: second against third, the loser joins the jury.", "Duel: the last two, 21 stones. The winner takes the edge: one jury vote.", "The jury is everyone eliminated this season. They vote on the whole season: who sent them home, who broke their word, who they trust, who won, and whether your case was true."]
		"sundown", "final":
			var C: Dictionary = S.cg
			var fin: bool = st == "final"
			v.match = "The Final" if fin else "The Cage"
			v.loc = "The Cage"
			v.steps = ["Order", "Duel", "Result"] if fin else ["Sundown", "Pick", "Order", "Duel", "Result"]
			v.on = (2 if C.done else (0 if C.first == "" else 1)) if fin else (4 if C.done else (1 if C.b == "" else (2 if C.first == "" else 3)))
			v.phase = v.steps[v.on]
			v.rules = (["The two players at the top meet in one last duel.", "21 stones. The taker seals 1 to 3, the other secretly seals a block.", "If they match, nothing is taken. You cannot block the same number twice in a row.", "Whoever takes the last stone wins the season.", "The player with more Pieces chooses who moves first."] if fin else G.CAGE_RULES)
			_cage_view(v, C, fin)
		"choice":
			var p := G.by_name(S.ch.name)
			var mine: bool = p.human and S.ch.door == ""
			v.phase = "Choice Room"; v.loc = "The Choice Room"
			v.move = "Choose a door. Blue ends your journey. Red sends you to the Exile Area." if mine else "%s chose the %s door. Continue when you are ready." % ["You" if p.human else p.name, S.ch.door]
			v.turn = "Your choice" if mine else "%s in the Choice Room" % p.name
			v.rules = ["Every eliminated player stands here once.", "Blue: leave the game for good.", "Red: enter the Exile Area and play exile games each day. On day 5, the exile leader returns to the main game."]
		"exile":
			var X: Dictionary = S.xg
			v.match = "Exile games"; v.loc = "The Exile Area"; v.steps = ["Code Break", "Day complete"]; v.on = 1 if X.done else 0
			v.phase = "Day complete" if X.done else "Code Break"
			v.move = ("Your score today: %d. End the day to see what happened in the house." % X.pts) if X.done else ("Find the four-digit code. %d guesses left. Each digit is 1 to 7 and appears once." % (G.GMAX - X.hist.size()))
			v.turn = "Exile  |  Day complete" if X.done else "Your guess  |  %d left" % (8 - X.hist.size())
			v.rules = G.XRULES2
		"ret":
			var R: Dictionary = S.ret
			var pp := G.by_name(R.name)
			v.phase = "The Return"; v.loc = "The Exile Area"
			v.move = ("You won your way back. You return with %d Pieces. Continue to day 5." % pp.pieces) if pp.human else "An exile has returned. Continue to day 5."
			v.turn = "Day 5  |  The return"
			v.rules = ["The exile with the best average score returns on day 5.", "The returner comes back with their average score in Pieces, never less than 3.", "The returner holds a grudge of -3 trust against whoever sent them to the cage.", "Every other exile leaves the game for good."]
		"spect_house":
			v.phase = "Free time"; v.loc = "The House"
			v.move = "You are watching. Walk up to a group to listen in, or switch to the free camera."
			v.turn = tr("Spectating  |  Day %d") % int(S.day)
		"ending":
			var E: Dictionary = G.ending_text()
			v.phase = "Season over" if E.fin else "Eliminated"; v.loc = "The Main Hall"
			v.move = "The season is over. Start a new game when you are ready." if E.fin else "Your season is over. Watch how it ends, or start a new game."
			v.turn = E.head
			v.rules = ["The top three after day 7 play a semi-final and a duel; then the jury of eliminated players votes on the season.", "Start a new game from Settings or the title screen."]
	if G.SPECT and st != "ending" and st != "spect_house":
		v.move = "You are watching. " + ("Speed it up, skip to the next match, or fly the free camera." if st != "final" else "The finale.")
		v.turn = tr("Spectating  |  Day %d") % int(S.day)
	return v

func _finish_line() -> String:
	var r = G.S.m.get("res")
	if r == null: return ""
	var k := 0
	for i in r.rows.size():
		if r.rows[i].i == 0: k = i
	return "You finished %d of %d" % [k + 1, r.rows.size()]

func _cage_view(v: Dictionary, C: Dictionary, fin: bool) -> void:
	var A := G.by_name(C.a)
	var Bp := G.by_name(C.b) if C.b != "" else {}
	if C.zero.size():
		v.move = "%s reached 0 Pieces and %s eliminated. No cage tonight." % [" and ".join(C.zero), "are" if C.zero.size() > 1 else "is"]
		v.turn = "Sundown  |  0 Pieces"
	elif C.b == "":
		v.move = "You are lowest on Pieces. Choose who you take into the cage." + (" A pact partner cannot be picked." if C.cands.size() < 2 else "")
		v.turn = "Your turn  |  Pick an opponent"
	elif C.first == "":
		if A.human:
			v.move = ("You lead on Pieces. You choose who moves first. " if fin else "") + "Tonight's twist: %s The pile has %d stones. You choose who moves first." % [C.tw.txt, C.stones]
			v.turn = "Your turn  |  Choose the order"
		else:
			v.move = "%s chooses who moves first." % C.a
			v.turn = "%s chooses the order" % C.a
	elif not C.done:
		var mine: bool = G.by_name(C.turn).human
		var blk: bool = not mine and G.by_name(G.other(C, C.turn)).human
		if mine:
			v.move = "Your take. Pick how many stones to take. %s is secretly blocking one number: if you pick it, you take nothing." % G.other(C, C.turn)
			v.turn = "Your take  |  %d stones" % C.stones
		elif blk:
			v.move = "Your block. %s is choosing a take. Seal the number you think they want." % C.turn + ((" You cannot block %d again." % int(C.lb.Mark)) if C.lb.get("Mark") != null else "")
			v.turn = "Your block  |  %d stones" % C.stones
		else:
			v.move = "You are safe tonight. Watch %s and %s read each other." % [C.a, C.b]
			v.turn = "%s takes, %s blocks  |  %d stones" % [C.turn, G.other(C, C.turn), C.stones]
	else:
		if fin:
			v.move = "%s wins the final. %s is runner up." % [C.winner, G.other(C, C.winner)]
		else:
			v.move = "%s survives the cage. %s is eliminated." % [C.winner, G.other(C, C.winner)]
		v.turn = ("The Final  |  " if fin else "Sundown  |  ") + ("%s wins" % C.winner if fin else "The cage is closed")

# ---------------------------------------------------------------- action panels
func _actions() -> void:
	var S: Dictionary = G.S
	if G.SPECT and S.stage != "final" and S.stage != "ending":
		_a_spect()
		return
	if G.busy():
		var c := _card(actions, "Revealing turns")
		_lab(c, "Each move is shown one at a time on the table. Space skips ahead.", 13, MUT)
		_btn(actions, "Skip ahead (Space)", G.skip_reveals, "g")
		return
	match S.stage:
		"lobby": _a_lobby()
		"v8": _a_v8()
		"house": _a_house()
		"night": _a_night()
		"sundown": _a_cage()
		"final":
			if S.get("fin") != null and S.fin.phase in ["speech", "vote"]: _a_jury()
			else: _a_cage()
		"choice": _a_choice()
		"exile": _a_exile()
		"ret":
			var c2 := _card(actions, "The Exile Area closes")
			var R: Dictionary = S.ret
			_lab(c2, "%s led the exiles with an average of %.1f. %s" % [R.name, R.avg, (", ".join(R.others) + " leave the game for good.") if R.others.size() else ""], 13, INK)
			if R.by != "" and not G.by_name(R.name).human:
				_lab(c2, "\"%s, I remember the cage.\"" % R.by, 17, GOLD2, true, B.font_italic)
			_btn(actions, "Continue", G.ret_continue)
		"ending": _a_end()

func _a_lobby() -> void:
	var c := _card(actions, "The host has spoken")
	var gk: String = G.S.get("gate", "")
	_lab(c, {"sundown": "The prison match begins soon. Make your way to the cage.", "exile": "The Exile Area opens soon.", "final": "The final match begins soon. Make your way to the game room."}.get(gk, "The main match begins soon. Make your way to the game room."), 13, INK)
	cd_lbl = _lab(c, "Time left  %s" % G.cd_text(), 20, GOLD2)
	_lab(c, "Until then you are free in the house: talk, make a pact, plan. When the clock reaches zero everyone is taken to the room.", 12, MUT)
	_btn(actions, "Skip the wait", G.cd_skip, "g")

func _a_house() -> void:
	var S: Dictionary = G.S
	if world and world.vault_mode:
		_a_vault()
		return
	var HD = S.hd
	if HD != null and HD.from != "":
		var pr := G.by_name(HD.from)
		var c := _card(actions, "Deal offer")
		_lab(c, "%s  |  %s  |  %d Pieces  |  Trust %d" % [pr.name, G.label(pr), pr.pieces, G.trust_of(pr, "Mark")], 12, MUT)
		_lab(c, "\"Mark, let us stand together. Neither of us sends the other into the cage, and we deal fairly with each other in the next match.\" Terms: 1 Piece bond each, returned when the pact ends. A first place passes 1 Piece to the partner. Break it and your bond goes to them.", 15, INK, true, B.font_italic)
		if HD.state == "open":
			_btn(c, "Accept the pact", func(): G.house_deal("accept"))
			var r := HBoxContainer.new(); c.add_child(r)
			_btn(r, "Decline", func(): G.house_deal("decline"), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_btn(r, "Counter: 1 Piece", func(): G.house_deal("counter"), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			_lab(c, HD.msg, 13, MUT)
	else:
		var c0 := _card(actions, "Deal offer")
		_lab(c0, "No one wants to deal with you tonight. You can still walk up to someone and propose a pact.", 13, MUT)
	_a_twist()
	var c2 := _card(actions, "Standings")
	var al := G.ranked()
	var dn := G.danger_names()
	for k in al.size():
		var p: Dictionary = al[k]
		var pay := ("%+d" % p.lastPay) if p.lastPay != 0 else ""
		_lab(c2, "%d. %s  %d Pieces  %s%s" % [k + 1, G.disp(p), p.pieces, pay, ("  clues -%d" % p.spent) if p.spent else ""], 12, BAD if dn.has(p.name) else (GOLD2 if p.human else INK))
	_lab(c2, ("Bottom %d are in danger. The lowest enters the cage unless a pact partner shields them." % G.cage_line()) if G.cage_line() else "Two remain. Sundown is the final cage.", 11, MUT)
	var rel: Array = []
	for x in S.pacts: rel.append("Pact: %s and %s" % ["You" if x.a == "Mark" else x.a, x.b])
	for b in S.hist.betray.slice(-3): rel.append("Betrayal: %s broke a pact with %s on day %d" % [b.a, b.b, b.d])
	if rel.size():
		var c3 := _card(actions, "Alliances and grudges")
		for r2 in rel: _lab(c3, r2, 12, INK)
	if S.curse != null and not S.curse.done:
		_lab(actions, "Vault curse: at day 6 sundown you lose 5 Pieces unless you are in the top half.", 12, BAD)
	if G.exile_pool().size() or S.exileClosed:
		var c4 := _card(actions, "Exile Area")
		if S.exileClosed: _lab(c4, "Closed.", 12, MUT)
		for p2 in G.exile_rows(): _lab(c4, "%s  avg %.1f over %d games" % [p2.name, G.ex_avg(S.exl[p2.name]), S.exl[p2.name].g], 12, BLUE)
	_btn(actions, "Go to sundown", G.sundown_start)

func _a_vault() -> void:
	var V = G.S.vault
	var c := _card(actions, "The Vault")
	_lab(c, "\"" + " ".join(G.VAULT_RIDDLE) + "\"", 14, INK, true, B.font_italic)
	if V != null and V.state == "open":
		var c2 := _card(actions, "A prize. And a price.")
		_lab(c2, "Prize: +4 Pieces now.", 15, GOOD)
		_lab(c2, "Curse: at sundown on day 6, if you are not in the top half by Pieces, the curse takes 5 Pieces.", 13, BAD)
		_btn(c2, "Take the prize and the curse", func(): G.vault_take(true))
		_btn(c2, "Leave it sealed", func(): G.vault_take(false), "g")
	elif V == null or V.state == "":
		var sel: Array = world.get_meta("vsel", [0, 0, 0, 0]) if world else [0, 0, 0, 0]
		var r := HBoxContainer.new(); c.add_child(r)
		var digits: Array = []
		for d in 10: digits.append(str(d))
		for k in 4:
			var kk := k
			_opt(r, digits, sel[k], func(i):
				sel[kk] = i
				world.set_meta("vsel", sel)
				world.vault_dials_show(sel))
		_btn(c, "Try the lock", func(): G.vault_try(sel.duplicate()))
		_lab(c, V.msg if V != null and V.msg != "" else "Two tries before the lock seizes.", 12, MUT)
	else:
		_lab(c, V.msg if V.msg != "" else ("You took the prize." if V.state == "taken" else "The vault is sealed."), 13, MUT)
	_btn(actions, "Leave the vault", func(): world.enter_vault(false); refresh(), "g")

func _a_cage() -> void:
	var C: Dictionary = G.S.cg
	var fin: bool = G.S.stage == "final"
	var c := _card(actions, "The Final" if fin else "The Last Stone")
	_lab(c, ("Final: " if fin else "Day %d twist: " % G.S.day) + C.tw.txt, 13, GOLD2)
	if C.shield != null:
		_lab(c, "%s used a pact to shield %s." % [C.shield.by, C.shield.low], 12, GOOD)
	for l in C.log.slice(0, 4): _lab(c, l, 12, MUT)
	if C.zero.size() or C.done:
		_btn(actions, "Continue", G.after_final if fin else G.after_sundown)
		return
	if C.b == "":
		var c2 := _card(actions, "Pick an opponent")
		for n in C.cands:
			var p := G.by_name(n)
			var nn: String = n
			_btn(c2, "%s  |  %s  |  %d Pieces" % [n, G.label(p), p.pieces], func(): G.cage_pick(nn), "g")
		return
	if C.first == "":
		if G.by_name(C.a).human:
			_btn(actions, "I move first", func(): G.cage_order("me"))
			_btn(actions, "%s moves first" % C.b, func(): G.cage_order("them"), "g")
		return
	var mine: bool = G.by_name(C.turn).human
	var blk: bool = not mine and G.by_name(G.other(C, C.turn)).human
	if mine or blk:
		var c3 := _card(actions, "Seal your take" if mine else "Seal your block")
		var r := HBoxContainer.new(); c3.add_child(r)
		var ok: Array = G.takes_ok(C) if mine else G.blocks_ok(C, "Mark")
		for k in range(1, int(C.tw.max) + 1):
			var kk := k
			var b := _btn(r, str(k), func(): G.cage_me(kk), "p" if mine else "g", not ok.has(k))
			b.custom_minimum_size = Vector2(52, 44)
			b.add_theme_font_size_override("font_size", 20)
		_lab(c3, "%d stones on the pedestal." % C.stones, 12, MUT)

func _a_choice() -> void:
	var CH: Dictionary = G.S.ch
	var p := G.by_name(CH.name)
	var mine: bool = p.human and CH.door == ""
	var c := _card(actions, "Blue door")
	_lab(c, "Your journey ends here. Walk through, and you leave the game for good.", 13, INK)
	if mine: _btn(c, "Open the blue door", func(): G.pick_door("blue"), "bl")
	var c2 := _card(actions, "Red door")
	_lab(c2, "The Exile Area. Another chance, if you have the patience and the genius for it. Only one exile returns." if G.exile_open() else "The Exile Area has closed. This door no longer opens.", 13, INK)
	if mine and G.exile_open(): _btn(c2, "Open the red door", func(): G.pick_door("red"))
	if CH.door != "": _btn(actions, "Continue", G.choice_next)

func _a_exile() -> void:
	var X: Dictionary = G.S.xg
	var c := _card(actions, "Exile standings")
	var rows := G.exile_rows()
	for k in rows.size():
		var p: Dictionary = rows[k]
		_lab(c, "%s%s  avg %.1f  (%d games)" % ["Leads: " if k == 0 else "", G.disp(p), G.ex_avg(G.S.exl[p.name]), G.S.exl[p.name].g], 12, GOLD2 if p.human else INK)
	if str(X.get("v8", "")) != "":
		_lab(_card(actions, "Today's exile game"), "The exiles played %s at one table. Points by rank, 10 for first." % G.TG.E(X.v8).TITLE, 12, INK)
		if X.done: _btn(actions, "End the day", G.exile_end)
		return
	var c2 := _card(actions, "Your guesses")
	if X.hist.is_empty(): _lab(c2, "No guesses yet.", 12, MUT)
	for i in X.hist.size():
		var h: Dictionary = X.hist[i]
		_lab(c2, "%d.  %d %d %d %d   %d placed, %d misplaced" % [i + 1, h.g[0], h.g[1], h.g[2], h.g[3], h.f[0], h.f[1]], 13, GOOD if h.f[0] == G.CLEN else INK)
	if X.done:
		_btn(actions, "End the day", G.exile_end)
		return
	var c3 := _card(actions, "Your guess")
	var r := HBoxContainer.new(); c3.add_child(r)
	for k in G.CLEN:
		var kk := k
		_opt(r, ["1", "2", "3", "4", "5", "6", "7"], int(X.sel[k]) - 1, func(i): X.sel[kk] = i + 1; refresh())
	var seen := {}
	for d in X.sel: seen[d] = 1
	var ok := seen.size() == G.CLEN
	_lab(c3, "%d of %d guesses used." % [X.hist.size(), G.GMAX], 11, MUT)
	if not ok: _lab(c3, "Use four different digits.", 12, BAD)
	_btn(actions, "Submit guess", func(): G.exile_guess(X.sel.duplicate()), "p", not ok)

func _a_night() -> void:
	var NT: Dictionary = G.S.nt
	var c := _card(actions, "Tonight")
	if NT.invite != "": _lab(c, "Invitation: %s wants a word in private." % NT.invite, 13, GOLD2)
	_lab(c, ("Private word: %s" % NT.met) if NT.met != "" else "No private conversation yet.", 12, INK if NT.met != "" else MUT)
	_lab(c, ("You listened at the wall." + (" You were heard." if NT.caught else "")) if int(NT.spied) else "You have not listened at the walls.", 12, MUT)
	if NT.heard != "": _lab(c, "\"%s\"" % NT.heard, 14, INK, true, B.font_italic)
	var r := HBoxContainer.new(); actions.add_child(r)
	_btn(r, "Listen at the wall", night_listen, "g", int(NT.spied) != 0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(r, "Confessional", open_confessional, "g", bool(NT.conf)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if NT.met == "":
		var c2 := _card(actions, "Knock on a door")
		for p in G.alive():
			if p.human: continue
			var nn: String = p.name
			_btn(c2, "%s%s" % [nn, "  (invited you)" if nn == NT.invite else ""], func():
				if world and AV_has(nn): world.walk_near(nn)
				open_chat(nn), "sel" if nn == NT.invite else "g")
	if world == null or not world.roam: _btn(actions, "Go to sleep", G.night_sleep)
	else: _lab(actions, "Your bed ends the night: walk to it and press E.", 12, MUT)

func AV_has(n: String) -> bool:
	return world != null and world.AV.has(n)

func night_listen() -> void:
	var h: String = G.night_listen()
	refresh()
	if h != "" and world: world.cam_kick(0.002)

## The confessional: sit in the booth and say something to the camera. Picked lines are spoken in your voice;
## typed lines are kept as text. Everything plays back at the end of the season.
func open_confessional() -> void:
	if world:
		world.conf_mode = true
		world.conf_who = "Mark"
		world.sync()
	var v := _open_ov("conf", 420, 560)
	# the card sits at the side so the booth camera's picture of you stays clear
	var vs := get_viewport().get_visible_rect().size
	ov_panel.offset_left = vs.x / 2 - 450; ov_panel.offset_right = vs.x / 2 - 20
	ov_dim.color = Color(0, 0, 0, 0.0)
	if right: _fade(right, false, 0.2)
	_lab(v, "THE CONFESSIONAL", 13, GOLD, false)
	_lab(v, "Pick something to say to the camera, or type your own.", 13, MUT)
	for t in G.CONF_MARK:
		var tt: String = t
		_btn(v, tt, func(): _conf_say(tt), "g")
	var le := LineEdit.new()
	le.placeholder_text = "Or type it here, then press Enter"
	le.max_length = 140
	le.text_submitted.connect(func(x): if x.strip_edges() != "": _conf_say(x.strip_edges()))
	v.add_child(le)
	_btn(v, "Leave the booth   Esc", close_ov)

func _conf_say(t: String) -> void:
	G.mark_confess(t)
	if voice: voice.say("Mark", t, true)
	show_sub("Mark", t, 4.0)
	close_ov()

func play_confessionals() -> void:
	var clips: Array = G.S.get("conf", [])
	if clips.is_empty() or world == null: return
	close_ov()
	world.conf_mode = true
	conf_q = clips.duplicate()
	_conf_next()

var conf_q: Array = []
func _conf_next() -> void:
	if conf_q.is_empty():
		world.conf_mode = false
		world.conf_who = ""
		world.crossfade(0.8)
		world.sync()
		return
	var c: Dictionary = conf_q.pop_front()
	world.conf_who = c.who
	world.crossfade(0.6)
	world.sync()
	if voice: voice.say(c.who, c.t, c.who == "Mark" and not c.get("typed", false))
	show_sub(c.who, "Day %d. %s" % [c.d, c.t], 5.0)
	var dur := 4.5
	if voice and voice.has_method("dur"): dur = maxf(3.0, float(voice.dur(c.who, c.t)) + 1.0)
	get_tree().create_timer(dur).timeout.connect(_conf_next)

func _a_end() -> void:
	var E: Dictionary = G.ending_text()
	var c := _card(actions, "Season over" if E.fin else "The door closes")
	_lab(c, E.head, 22, GOLD2, true, B.font_serif)
	_lab(c, E.sub, 13, INK)
	var c2 := _card(actions, "Final order")
	var al: Array = G.S.players.duplicate()
	var W := G.winner()
	al.sort_custom(func(a, b):
		if a.name == W.get("name", ""): return true
		if b.name == W.get("name", ""): return false
		if bool(a.out) != bool(b.out): return not a.out
		if a.out != b.out: return a.out > b.out
		return a.pieces > b.pieces)
	for k in al.size():
		var p: Dictionary = al[k]
		_lab(c2, "%d. %s  %s" % [k + 1, G.disp(p), ("Out day %d" % p.out) if (p.out and p.name != W.get("name", "")) else ("Winner" if p.name == W.get("name", "") and E.fin else "Still in")], 12, GOLD2 if p.human else INK)
	if G.spect_can(): _btn(actions, "Keep watching the season", G.spect_start)
	_btn(actions, "Season highlights", highlights_start, "g")
	var c4 := _card(actions, "Season recap")
	for r in G.S.hist.get("days", []):
		_lab(c4, tr("Day %d, %s: you %+d. %s") % [r.d, r.match, r.mark, day_line(r)], 12, INK)
	var c3 := _card(actions, "Season log")
	for e in G.S.hist.elim: _lab(c3, tr("Day %d: %s %s") % [e.d, e.name, tr(str(e.why))], 11, MUT)
	for b in G.S.hist.betray: _lab(c3, tr("Day %d: %s betrayed %s") % [b.d, b.a, b.b], 11, MUT)
	if not E.fin: _btn(actions, "See how the season ends", G.sim_rest, "g")
	if not G.S.get("conf", []).is_empty(): _btn(actions, "Play the confessionals (%d)" % G.S.conf.size(), play_confessionals, "g")
	_btn(actions, "New game", _confirm_new)

# ---------------------------------------------------------------- overlays
func _open_ov(kind: String, w: float, h: float) -> VBoxContainer:
	_clear(ov_panel)
	ov_kind = kind
	ov_panel.offset_left = -w / 2
	ov_panel.offset_right = w / 2
	ov_panel.offset_top = -h / 2
	ov_panel.offset_bottom = h / 2
	ov_dim.color = Color(0, 0, 0, 0.62)
	ov_panel.add_theme_stylebox_override("panel", _sb(Color("#120d0e"), GOLD, 1, 12, 16))
	root.move_child(ov_dim, -1)
	root.move_child(ov_panel, -1)
	_fade(ov_dim, true, 0.22)
	_fade(ov_panel, true, 0.22)
	# panels rise a little as they fade in
	ov_panel.offset_top += 22
	ov_panel.offset_bottom += 22
	var st := create_tween().set_parallel(true)
	st.tween_property(ov_panel, "offset_top", -h / 2, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	st.tween_property(ov_panel, "offset_bottom", h / 2, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	G.paused = true
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	ov_panel.add_child(v)
	return v

func close_ov() -> void:
	if ov_kind == "notes":
		_save_notes()
	if ov_kind == "conf" and right: _fade(right, true, 0.2)
	if ov_kind == "conf" and world:
		world.conf_mode = false
		world.conf_who = ""
		world.sync()
		refresh()
	if ov_kind == "chat":
		if world:
			world.talk_to("")
			world.end_private()
		G.S["priv"] = ""
		if asr and asr.listening: asr.stop()
		chat_level = null
		chat_status = null
		if right: _fade(right, true, 0.2)
	ov_kind = ""
	_fade(ov_dim, false, 0.18)
	_fade(ov_panel, false, 0.18)
	G.paused = menu_up
	chat_name = ""

func _show_lb() -> void:
	var v := _open_ov("lb", 620, 440)
	_lab(v, "LEADERBOARD  |  DAY %d" % mini(G.S.day, G.DAYS), 13, GOLD, false)
	var g := GridContainer.new(); g.columns = 5
	g.add_theme_constant_override("h_separation", 24)
	v.add_child(g)
	for h in ["#", "Player", "Style", "Pieces", "Trust in you"]: _lab(g, h, 12, MUT, false)
	var ps: Array = G.S.players.duplicate()
	ps.sort_custom(func(a, b):
		if bool(a.out) != bool(b.out): return not a.out
		return a.pieces > b.pieces)
	for k in ps.size():
		var p: Dictionary = ps[k]
		var col := MUT if p.out else (GOLD2 if p.human else INK)
		_lab(g, str(k + 1), 15, col, false); _lab(g, G.disp(p), 15, col, false); _lab(g, G.label(p), 15, col, false)
		_lab(g, ("Out day %d" % p.out) if p.out else str(p.pieces), 15, col, false)
		_lab(g, "" if (p.human or p.out) else str(G.trust_of(p, "Mark")), 15, col, false)
	_lab(v, "Release Tab to close.", 11, MUT, false)

const EXAMPLES := {
	"lie": "Your clues say the sun is in slot 2 and the key is not in slot 5. Ines states the key is in slot 5. You know that is false, so you spend your token: +2 to you, -2 to her. At the end you place the sun in slot 2 and guess the rest: three right slots pay +6.",
	"exchange": "Round 2. Lot B holds two keys, which complete your set. You seal 5 credits on it. Kang seals 4, Jun 5, but you are ahead in turn order, so the tie is yours. In the trade step you swap a spare coin token with Amara for the last piece of your set.",
	"gavel": "The prize is +5. You expect Theo and Kang to fight with 8 and 9, so you seal 7. They both play 9, cancel out, and your 7 is the highest unmatched bid: +5 for 7. Later a -3 comes up; you throw your 2, Priya throws 1, so the lowest unmatched card is hers and she eats the -3.",
	"tally": "Target 40, signs x + -. You hold 6 and 4; the table shows 9 and 3. Read left to right: 6 x 9 = 54, + 3 = 57, - 4 = 53. Better: 4 x 9 = 36, + 6 = 42, - 3 = 39, one away. You raise; Kang, whose best is 46, folds, and the pot is yours.",
	"inside": "You are Crew. Heist 1 has you, Jun and Ines. The bag shows one Sabotage, so it was Jun or Ines. On heist 2 Jun leads, leaves Ines out, and it comes back clean. At the vote, Ines has been on both failed teams: you vote her. If she is the Insider, everyone who named her gets +4.",
	"courier": "Theo inspects. You pack 1 legal and 2 contraband, declare it all legal and offer a 1 coin bribe. If he waves you through you bank 1 + 3 + 3 = 7. If he opens it, two contraband crates are seized and you pay 2 each.",
	"ledger": "You ask Key, Cellar, Midnight. Theo cannot show; Amara shows you Cellar. Now you know Theo holds none of the three, and the room is not the Cellar. Later Jun shows Kang a card for Ring, Attic, Ten: Jun holds at least one of those. When only one Object, Room and Hour are left, you accuse.",
	"recall": "You peeked tile 3 (+6) and tile 7 (-2). On tile 3 only you and Kang peeked. You bid 6 of your 10 chips: +6 for 3 points of chips is a good trade. On tile 7 Kang bids 2; you know it is -2 and let him have it.",
	"pairs": "Targets 7, 5 and 9. You pick Ines. Round 1 she lays 4; you add 3 for exactly 7. Another team also makes 7: both jammed, both bust. Next time you aim for 6 instead. At the end you both Share and take +2 each.",
	"cage": "You are in the cage with Callum, 10 stones, take up to 3. You seal a take of 3; he blocks 3, so nothing moves. Next you seal 3 again: he cannot block 3 twice in a row, so all 3 come off. Leave him on a multiple of 4 and he cannot reach the last stone first.",
}

func _example_key() -> String:
	var st: String = G.S.get("stage", "")
	if st in ["sundown", "final"]: return "cage"
	if EXAMPLES.has(st): return st
	return G.match_of(int(G.S.get("day", 1))) if not G.S.is_empty() else "lie"

# ---------------- rulebook: a booklet with a cover, sections, numbered steps, a board page and page turns ----------------
const BK_SCORE := ["Piece", "rank", "score", "wins", "winner", "eliminat", "earn", "tie", "points", "payout", "cut"]
const BK_NOTE := ["stand-in", "Stand-in", "stand in", "engine", "namu", "Namu", "not used", "bots"]
var bk_pages: Array = []
var bk_i := 0
var bk_body: VBoxContainer
var bk_cnt: Label

## Splits the engine RULES paragraphs into sentences and files each under a heading. Pure text work, no engine change.
static func _bk_sort(rules: Array) -> Dictionary:
	var out := {"aim": [], "play": [], "score": [], "note": []}
	var first := true
	for para in rules:
		var t := str(para)
		var sents: Array = []
		var cur := ""
		for k in t.length():
			cur += t[k]
			var ends := t[k] == "." and (k + 2 < t.length()) and t[k + 1] == " " and t[k + 2] == t[k + 2].to_upper() and t[k + 2] != t[k + 2].to_lower()
			if ends:
				sents.append(cur.strip_edges()); cur = ""
		if cur.strip_edges() != "": sents.append(cur.strip_edges())
		for sn in sents:
			var st := str(sn)
			var kind := "play"
			if first: kind = "aim"
			else:
				for w in BK_NOTE:
					if st.contains(w): kind = "note"; break
				if kind == "play":
					for w in BK_SCORE:
						if st.contains(w): kind = "score"; break
			first = false
			out[kind].append(st)
	return out

func _bk_build() -> void:
	bk_pages = []
	var VE = G.TG.E(G.S.m.kind)
	var sec := _bk_sort(VE.RULES)
	bk_pages.append({"t": "cover"})
	if not sec.aim.is_empty(): bk_pages.append({"t": "list", "head": tr("Objective"), "lines": sec.aim, "num": false})
	var pl: Array = sec.play
	var n := 0
	while n < pl.size():
		var chunk: Array = pl.slice(n, n + 5)
		bk_pages.append({"t": "list", "head": tr("How it plays") + ("" if pl.size() <= 5 else "  %d" % (n / 5 + 1)), "lines": chunk, "num": true, "from": n})
		n += 5
	bk_pages.append({"t": "dia"})
	n = 0
	while n < sec.score.size():
		bk_pages.append({"t": "list", "head": tr("Scoring and winning") + ("" if sec.score.size() <= 5 else "  %d" % (n / 5 + 1)), "lines": sec.score.slice(n, n + 5), "num": false})
		n += 5
	n = 0
	while n < sec.note.size():
		bk_pages.append({"t": "list", "head": tr("Special rules and stand-ins") + ("" if sec.note.size() <= 5 else "  %d" % (n / 5 + 1)), "lines": sec.note.slice(n, n + 5), "num": false})
		n += 5
	bk_pages.append({"t": "list", "head": tr("Sundown"), "lines": G.CAGE_RULES, "num": true, "from": 0})

func open_book(back_pause := false) -> void:
	var v := _open_ov("rules", 760, 640)
	if G.S.is_empty() or G.S.get("m") == null:
		_lab(v, "No match is open.", 14, MUT)
		_btn(v, tr("Close"), close_ov, "g")
		return
	_bk_build()
	bk_i = clampi(bk_i, 0, bk_pages.size() - 1) if bk_pages.size() > 0 else 0
	bk_body = VBoxContainer.new()
	bk_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bk_body.add_theme_constant_override("separation", 8)
	v.add_child(bk_body)
	var bar := HBoxContainer.new(); v.add_child(bar)
	_btn(bar, tr("Previous page"), func(): _bk_turn(-1), "g")
	bk_cnt = _lab(bar, "", 12, MUT, false)
	bk_cnt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bk_cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(bar, tr("Next page"), func(): _bk_turn(1), "g")
	_btn(bar, tr("Back") if back_pause else tr("Close"), open_pause if back_pause else close_ov, "g")
	_bk_show(false)

func _bk_turn(d: int) -> void:
	if bk_pages.is_empty() or bk_body == null: return
	var j := clampi(bk_i + d, 0, bk_pages.size() - 1)
	if j == bk_i: return
	bk_i = j
	G.sfx.emit("page")
	_bk_show(true)

func _bk_show(anim: bool) -> void:
	_clear(bk_body)
	var pg: Dictionary = bk_pages[bk_i]
	var VE = G.TG.E(G.S.m.kind)
	bk_cnt.text = "%s %d / %d" % [tr("Page"), bk_i + 1, bk_pages.size()]
	match pg.t:
		"cover":
			var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 110); bk_body.add_child(sp)
			var a := _lab(bk_body, tr("THE DEVIL'S GAME"), 13, GOLD, false); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var ti := _lab(bk_body, str(VE.TITLE), 38, GOLD2, true); ti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var line := ColorRect.new(); line.color = GOLD; line.custom_minimum_size = Vector2(0, 1); bk_body.add_child(line)
			var sub := _lab(bk_body, tr("Rulebook"), 18, INK, false); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var ct := "%s: %s" % [tr("Players at this table"), str(G.S.m.st.get("n", G.alive().size()))] if G.S.m.st is Dictionary and G.S.m.st.has("n") else ""
			if ct != "":
				var c := _lab(bk_body, ct, 13, MUT, false); c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var ix := _lab(bk_body, tr("Turn the page to begin."), 12, MUT, false); ix.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		"dia":
			_lab(bk_body, tr("The table at the start"), 15, GOLD, false)
			var d := Control.new()
			d.custom_minimum_size = Vector2(700, 330)
			d.size_flags_vertical = Control.SIZE_EXPAND_FILL
			d.draw.connect(func(): _draw_dia(d))
			bk_body.add_child(d)
			_lab(bk_body, tr("A flat plan of the real opening board. Lit cells on the phone are the same cells you click on the table."), 12, MUT)
		_:
			_lab(bk_body, str(pg.head).to_upper(), 15, GOLD, false)
			var line2 := ColorRect.new(); line2.color = Color(GOLD, 0.5); line2.custom_minimum_size = Vector2(0, 1); bk_body.add_child(line2)
			var sc := ScrollContainer.new()
			sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			bk_body.add_child(sc)
			var vb := VBoxContainer.new()
			vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb.add_theme_constant_override("separation", 10)
			sc.add_child(vb)
			var base: int = int(pg.get("from", 0))
			for k in pg.lines.size():
				var tx := str(pg.lines[k])
				_lab(vb, ("%d.  %s" % [base + k + 1, tx]) if pg.num else tx, 14, INK)
	if anim:
		bk_body.modulate.a = 0.0
		create_tween().tween_property(bk_body, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)

func open_rules() -> void:
	if G.S.get("stage", "") == "v8" and G.S.get("m") != null:
		open_book()
		return
	var v := _open_ov("rules", 760, 640)
	var rv: Array = view().rules
	_lab(v, "RULES", 13, GOLD, false)
	var tr_ := TextureRect.new()
	tr_.texture = world.guide_tex if world else null
	tr_.custom_minimum_size = Vector2(700, 300)
	tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(tr_)
	var rsc := ScrollContainer.new()
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rsc.custom_minimum_size = Vector2(0, 200)
	v.add_child(rsc)
	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rsc.add_child(rvb)
	for i in rv.size(): _lab(rvb, "%d. %s" % [i + 1, rv[i]], 13, INK)
	var ek := _example_key()
	if EXAMPLES.has(ek):
		_lab(rvb, "WORKED EXAMPLE", 12, GOLD, false)
		_lab(rvb, EXAMPLES[ek], 13, Color(INK, 0.85))
	if G.S.stage != "sundown" and G.S.stage != "final" and rv != G.CAGE_RULES:
		_lab(rvb, "SUNDOWN", 12, GOLD, false)
		for i in G.CAGE_RULES.size(): _lab(rvb, "%d. %s" % [i + 1, G.CAGE_RULES[i]], 12, MUT)
	_lab(v, "Keys: WASD walk, Q and the arrow keys turn the camera (or drag with the right mouse button), E interact, Tab leaderboard, N notebook, Space skips the host.", 12, MUT)
	_btn(v, "Close (Esc)", close_ov, "g")

## language list: shown on first launch (nothing saved yet) and from Settings; each name is in its own language
func open_lang(first: bool = false) -> void:
	var v := _open_ov("lang", 420, 600)
	_lab(v, "Choose your language", 16, GOLD, false)
	for l in Lang.LANGS:
		var code: String = l[0]
		_btn(v, str(l[1]), func():
			Lang.set_lang(code)
			if first:
				close_ov()
				if title_layer: title_layer.visible = true
			else: open_settings(), "g" if code != Lang.cur else "p")
	_lab(v, "You can change this later in Settings.", 12, MUT)
	if not first: _btn(v, "Back", open_settings, "g")

func open_settings() -> void:
	var vp_h: float = get_viewport().get_visible_rect().size.y
	var outer := _open_ov("settings", 480, minf(640.0, vp_h - 40.0))
	var hd := HBoxContainer.new(); outer.add_child(hd)
	var ht := _lab(hd, "SETTINGS", 13, GOLD, false); ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(hd, "Back (Esc)", close_ov, "g")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	var li: int = Lang.LANGS.map(func(x): return x[0]).find(Lang.cur)
	_btn(v, tr("Language") + ": " + str(Lang.LANGS[maxi(li, 0)][1]), func(): open_lang(), "g")
	_btn(v, "Edit your look", open_look.bind(open_settings, true), "g")
	var s3 := Seasons.unlocked()
	_lab(v, tr("Season 3 games: unlocked") if s3 else tr("Season 3 games: locked"), 13, INK if s3 else MUT, false)
	_btn(v, tr("Lock Season 3 (test)") if s3 else tr("Unlock Season 3"), func(): Seasons.set_unlocked(not s3); open_settings(), "g")
	var cb := CheckBox.new()
	cb.text = "Sound effects"
	cb.button_pressed = not muted
	cb.toggled.connect(func(b): muted = not b; get_tree().call_group("sfx", "set_muted", muted))
	v.add_child(cb)
	var vcb := CheckBox.new()
	vcb.text = "Voice chat"
	vcb.button_pressed = asr == null or asr.voice_on
	vcb.toggled.connect(func(b):
		if asr: asr.set_voice_on(b)
		open_settings())
	v.add_child(vcb)
	if asr != null and asr.mic_denied:
		_lab(v, "The browser blocked the microphone, so voice chat was switched off. Allow the mic for this page, then turn Voice chat on again.", 12, BAD)
	_lab(v, "Off: the microphone is never used, you cannot talk to bots or players, and mic buttons are hidden. Bots and the host still speak." if asr != null and not asr.voice_on else "On: the mic is always open. Just talk to a bot or, online, to other players.", 12, MUT)
	var qh := HBoxContainer.new(); v.add_child(qh)
	var ql := _lab(qh, "Graphics quality", 14, INK, false); ql.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur: int = (world.quality_mode + 1) if world else 0
	_opt(qh, ["Auto", "Low", "Medium", "High"], cur, func(i):
		if world: world.set_quality_mode(i - 1)
		open_settings())
	_lab(v, "Now: %s. Auto picks from your graphics chip and steps down by itself if the frame rate drops. High adds screen-space reflections, indirect light, soft shadows and light haze." % (world.quality_text() if world else "-"), 12, MUT)
	var mh := HBoxContainer.new(); v.add_child(mh)
	var mlb := _lab(mh, "Mouse look sensitivity", 14, INK, false); mlb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sl := HSlider.new()
	sl.min_value = 0.3; sl.max_value = 2.5; sl.step = 0.05
	sl.value = world.sens if world else 1.0
	sl.custom_minimum_size = Vector2(170, 0)
	sl.value_changed.connect(func(x): if world: world.set_sens(x))
	mh.add_child(sl)
	_lab(v, "Bot chat AI (optional, OpenAI-compatible). Leave empty to use the built-in answers. Your key stays on this device.", 12, MUT)
	var lc: Dictionary = Chatx.llm_cfg()
	var lf: Array = []
	for ph in [["Endpoint URL", "url"], ["Model", "model"], ["API key", "key"]]:
		var le := LineEdit.new(); le.placeholder_text = ph[0]; le.text = str(lc.get(ph[1], "")); le.secret = ph[1] == "key"
		v.add_child(le); lf.append(le)
	_btn(v, "Save chat AI", func(): Chatx.llm_save(lf[0].text, lf[2].text, lf[1].text), "g")
	_lab(v, "The game saves itself after every step. Esc opens the pause menu for save slots.", 12, MUT)
	_btn(v, "New game", _confirm_new, "g")
	var ft := HBoxContainer.new(); outer.add_child(ft)
	_btn(ft, "Close (Esc)", close_ov, "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _confirm_new() -> void:
	var v := _open_ov("confirm", 420, 180)
	_lab(v, "Start a new game? Your current save will be replaced.", 15, INK)
	var r := HBoxContainer.new(); v.add_child(r)
	_btn(r, "New game", func(): close_ov(); _go(func(): G.new_game())).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(r, "Cancel", close_ov, "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL

# notebook with page flips, saved to disk
func _load_notes() -> void:
	notes = []
	for i in NOTE_PAGES: notes.append("")
	if FileAccess.file_exists(NOTE_PATH):
		var f := FileAccess.open(NOTE_PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if d is Array:
			for i in mini(NOTE_PAGES, d.size()): notes[i] = str(d[i])

func _save_notes() -> void:
	if note_edit and is_instance_valid(note_edit):
		notes[note_page] = note_edit.text
	var f := FileAccess.open(NOTE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(notes))

func open_notes() -> void:
	if ov_kind == "notes":
		close_ov()
		return
	var v := _open_ov("notes", 560, 560)
	note_head = _lab(v, "", 13, GOLD, false)
	note_card = PanelContainer.new()
	note_card.add_theme_stylebox_override("panel", _sb(Color("#e9dfc8"), Color("#b89b62"), 1, 4, 6))
	note_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note_card.pivot_offset = Vector2(264, 200)
	v.add_child(note_card)
	note_edit = TextEdit.new()
	note_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	note_edit.add_theme_font_override("font", B.font_serif)
	note_edit.add_theme_font_size_override("font_size", 20)
	note_edit.placeholder_text = "Private notes. Saved on this computer."
	note_edit.text_changed.connect(func(): notes[note_page] = note_edit.text; _save_notes())
	note_card.add_child(note_edit)
	var r := HBoxContainer.new(); v.add_child(r)
	_btn(r, "Previous page", func(): _flip(-1), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(r, "Next page", func(): _flip(1), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(v, "Close (Esc)", close_ov, "g")
	_note_show()
	note_edit.grab_focus()

## PIECES PANEL: give, ask or pay Pieces to another player (hotkey P)
var pc_who := ""
var pc_n := 1
func open_pieces() -> void:
	if ov_kind == "pieces":
		close_ov()
		return
	if ov_kind != "": return
	var v := _open_ov("pieces", 460, 520)
	_lab(v, "PIECES", 13, GOLD, false)
	_lab(v, "You hold %d Pieces. Pick a player, an amount and what you want." % int(G.me().pieces), 13, MUT)
	var others: Array = G.alive().filter(func(p): return not p.human)
	if pc_who == "" or G.by_name(pc_who).is_empty() or G.by_name(pc_who).out:
		pc_who = others[0].name if others.size() > 0 else ""
	for of in G.piece_offers():
		var orow := HBoxContainer.new(); v.add_child(orow)
		var ol := _lab(orow, of.text, 12, INK); ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_btn(orow, "Accept", func(): G.post("House", G.piece_answer(of, true)); open_pieces_refresh(), "p")
		_btn(orow, "Decline", func(): G.post("House", G.piece_answer(of, false)); open_pieces_refresh(), "g")
	var r1 := HBoxContainer.new(); v.add_child(r1)
	for o in others:
		var nm: String = o.name
		var b := _btn(r1, nm, func(): pc_who = nm; open_pieces_refresh(), "p" if nm == pc_who else "g")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r2 := HBoxContainer.new(); v.add_child(r2)
	_btn(r2, "-", func(): pc_n = maxi(1, pc_n - 1); open_pieces_refresh(), "g")
	var nl := _lab(r2, "%d Piece%s" % [pc_n, "" if pc_n == 1 else "s"], 16, GOLD, false)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(r2, "+", func(): pc_n = mini(9, pc_n + 1); open_pieces_refresh(), "g")
	var res := _lab(v, "", 14, INK)
	_btn(v, "Give them as a gift", func(): _pc_do(res, "give"), "g")
	_btn(v, "Ask them for a loan", func(): _pc_do(res, "ask"), "g")
	_btn(v, "Pay them for a pact", func(): _pc_do(res, "buy"), "g")
	if G.S.m != null and int(G.S.m.paid) == 0:
		_btn(v, "Bet you finish ahead of them in this match", func(): _pc_do(res, "bet"), "g")
	_btn(v, "Close (Esc)", close_ov, "g")

func open_pieces_refresh() -> void:
	close_ov(); open_pieces()

func _pc_do(res: Label, kind: String) -> void:
	if pc_who == "": return
	res.text = G.wager_offer(pc_who, pc_n) if kind == "bet" else G.piece_trade(pc_who, kind, pc_n)
	if world: world.sync()

func _note_show() -> void:
	note_head.text = "NOTEBOOK  |  PAGE %d OF %d" % [note_page + 1, NOTE_PAGES]
	note_edit.text = notes[note_page]

func _flip(d: int) -> void:
	var np := clampi(note_page + d, 0, NOTE_PAGES - 1)
	if np == note_page: return
	notes[note_page] = note_edit.text
	_save_notes()
	G.sfx.emit("page")
	var tw := create_tween()
	tw.tween_property(note_card, "scale:x", 0.02, 0.14)
	tw.tween_callback(func(): note_page = np; _note_show())
	tw.tween_property(note_card, "scale:x", 1.0, 0.16)

# talking to a bot in the house: by voice only (open mic)
var asr
var chat_log: Array = []
var chat_state := "idle"
var chat_status: Label
var chat_level: ColorRect
var chat_mic: Button
var force_mic_ui := false
func open_chat(name: String, priv: bool = false) -> void:
	chat_name = name
	chat_log = []
	if G.S.get("stage", "") == "night" and G.S.nt != null:
		if G.S.nt.met == "": G.S.nt.met = name
		if world: world.walk_near(name)
	chat_sub = ""
	if right: _fade(right, false, 0.2)
	if priv and world and G.S.get("stage", "") in ["house", "lobby"]:
		G.paused = true
		show_prompt("")
		world.walk_private(name, func():
			chat_reply = Talk.ask(G, name, "greet")
			chat_log.append([name, chat_reply])
			_chat_draw())
		return
	chat_reply = Talk.ask(G, name, "greet")
	chat_log.append([name, chat_reply])
	if world: world.talk_to(name)
	_chat_draw()

func _mic_ready() -> bool:
	if asr != null and not asr.voice_on: return false
	return force_mic_ui or (asr != null and asr.available())

func _chat_draw() -> void:
	var p := G.by_name(chat_name)
	if p.is_empty(): return
	_clear(ov_panel)
	ov_kind = "chat"
	G.paused = true
	show_prompt("")
	var W := 620.0
	var vs := get_viewport().get_visible_rect().size
	ov_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.035, 0.04, 0.88), Color(B.hexc(p.col), 0.7), 1, 12, 12))
	# low on the screen, under their face; it grows upward with what is said
	ov_panel.offset_left = -W / 2; ov_panel.offset_right = W / 2
	ov_panel.offset_bottom = vs.y / 2 - 64; ov_panel.offset_top = ov_panel.offset_bottom - 10
	ov_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ov_dim.color = Color(0, 0, 0, 0.0)
	_fade(ov_dim, true, 0.2)
	_fade(ov_panel, true, 0.2)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	ov_panel.add_child(v)
	var hr := HBoxContainer.new(); v.add_child(hr)
	_lab(hr, p.name, 20, B.hexc(p.col).lightened(0.3), false, B.font_serif)
	_lab(hr, "  " + G.label(p), 12, MUT, false)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hr.add_child(sp)
	var tags: Array = ["Trust %d" % G.trust_of(p, "Mark"), "%d Pieces" % p.pieces]
	if G.pacted(chat_name, "Mark"): tags.append("Pact")
	if Talk.is_private(G, chat_name): tags.append("Private")
	_lab(hr, "   ".join(tags), 12, GOLD2 if Talk.is_private(G, chat_name) else INK, false)
	# what was said, newest at the bottom
	var lg := VBoxContainer.new(); lg.add_theme_constant_override("separation", 2); v.add_child(lg)
	for e in chat_log.slice(-3):
		var who: String = e[0]
		var l := _lab(lg, ("You: " if who == "Mark" else who + ": ") + String(e[1]), 14, INK if who == "Mark" else Color("#f1d48a"), true, B.font_italic if who != "Mark" else null)
		l.custom_minimum_size.x = W - 40
	var ov: Dictionary = G.S.get("overheard", {})
	if not ov.is_empty() and int(ov.get("d", 0)) == int(G.S.day) and chat_log.size() > 1:
		_lab(v, "%s heard that." % " and ".join(ov.by), 12, Color("#e07a6a"))
		G.S.erase("overheard")
	var mr := HBoxContainer.new(); mr.add_theme_constant_override("separation", 10); v.add_child(mr)
	var vo: bool = asr == null or asr.voice_on
	if not vo:
		var vn := _lab(mr, "Voice chat is off. Turn it on in Settings to talk to them.", 13, Color("#e07a6a"), true)
		vn.custom_minimum_size.x = W - 40
	elif _mic_ready():
		# open mic by default: no button to hold, you just talk
		if asr != null and not asr.open_mic: asr.set_open_mic(true)
		var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mr.add_child(col)
		chat_status = _lab(col, _chat_status_text(), 13, INK, false)
		var lvb := ColorRect.new(); lvb.color = Color(1, 1, 1, 0.08); lvb.custom_minimum_size = Vector2(300, 6); col.add_child(lvb)
		chat_level = ColorRect.new(); chat_level.color = GOLD; chat_level.size = Vector2(0, 6); lvb.add_child(chat_level)
	else:
		# voice only: there is no typed way to talk to a bot
		var nm := _lab(mr, "No microphone found. Connect one and allow access, then walk up to them again. Talking to the others is by voice only.", 13, Color("#e07a6a"), true)
		nm.custom_minimum_size.x = W - 40
	if vo: _lab(v, "Speak freely: offer a pact, ask their plan, who they trust or vote for, trade what you know, call out a lie. Say goodbye to leave.", 11, MUT)
	var br := HBoxContainer.new(); v.add_child(br)
	if not Talk.is_private(G, chat_name) and G.S.get("stage", "") in ["house", "lobby"]:
		_btn(br, "Talk privately", _chat_private, "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(br, "Leave   Esc", close_ov).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _chat_status_text() -> String:
	match chat_state:
		"listening": return "Listening..."
		"thinking": return "..."
	return "The mic is open. Just talk."

var _mic_t := 0.0
func _process_chat() -> void:
	# open mic by default: once a run is on, the mic stays open whenever voice chat is On (no push to talk)
	_mic_t -= get_process_delta_time()
	if _mic_t <= 0.0:
		_mic_t = 1.0
		if asr != null and asr.voice_on and not G.S.is_empty() and not asr.open_mic and asr.available():
			asr.set_open_mic(true)
	if asr != null: asr.gate_on = voice != null and (voice.busy() or voice.host_cur != null)
	if world and asr != null:
		world.mic_live = asr.speaking_now or (asr.listening and asr.level > 0.03)
	if ov_kind != "chat" or chat_level == null or not is_instance_valid(chat_level): return
	var lv: float = asr.level if (asr != null and chat_state == "listening") else 0.0
	chat_level.size.x = lerpf(chat_level.size.x, clampf(lv * 600.0, 0.0, 300.0), 0.3)

func _ptt(on: bool) -> void:
	if asr == null or not asr.available(): return
	if on: asr.start()
	else: asr.stop()

func _on_asr_state(s: String) -> void:
	chat_state = s
	if chat_status and is_instance_valid(chat_status): chat_status.text = _chat_status_text()

## Mark said something (heard by the recogniser, or typed): work out what he meant and let them answer aloud
func _chat_heard(text: String) -> void:
	# the jury speech uses the same push-to-talk
	if G.S.get("stage", "") == "final" and G.S.get("fin") != null and G.S.fin.phase == "speech" and ov_kind != "chat":
		if text.strip_edges() != "": G.fin_speak("Mark", text)
		refresh()
		return
	if ov_kind != "chat" and G.S.get("m") != null and text.strip_edges() != "":
		G.dealer_ask(text.strip_edges())
		return
	if ov_kind != "chat" or chat_name == "": return
	var t := text.strip_edges()
	# how it was said: the recogniser's delivery numbers, or nothing for typed words
	if asr == null:
		G.last_tone = {"dur": 1.0}
	else:
		G.last_tone = asr.last_tone.duplicate()
		var dur: float = maxf(0.3, float(G.last_tone.get("dur", 1.0)))
		G.last_tone["rate"] = t.split(" ", false).size() / dur
	if t == "":
		if chat_status and is_instance_valid(chat_status): chat_status.text = "Did not catch that. Say it again."
		return
	chat_log.append(["Mark", t])
	var R: Dictionary = Chatx.reply(G, chat_name, t)
	var topic: String = R.topic
	chat_reply = R.reply
	if Chatx.llm_cfg().size() > 0 and chat_reply != "" and topic != "bye":
		var who := chat_name
		var lr: String = await Chatx.llm_ask(self, G, who, t, chat_reply)
		if lr != "" and ov_kind == "chat" and chat_name == who: chat_reply = lr
	if chat_reply != "": chat_log.append([chat_name, chat_reply])
	if world: world.talk_react(chat_name, topic, chat_reply)
	if topic == "bye":
		_chat_draw()
		get_tree().create_timer(1.6).timeout.connect(func(): if ov_kind == "chat": close_ov())
		return
	_chat_draw()

func _chat_private() -> void:
	var n := chat_name
	_clear(ov_panel)
	_fade(ov_panel, false, 0.15)
	ov_kind = ""
	chat_name = ""
	if world: world.talk_to("")
	open_chat(n, true)

# title screen
const DIFFS := ["Normal", "Hard", "Genius"]
const DIFF_NOTE := ["Bots slip now and then. You start with 6 Pieces.", "Sharp bots with the odd slip. You start with 5 Pieces.", "Every bot plays its best line. You start with 4 Pieces."]
const CONTROLS := [["W A S D", "Walk"], ["Mouse", "Look around (always on)"], ["Shift", "Walk faster"], ["E", "Talk, use, interact"], ["F", "Stand up in a match: walk the hall, climb the stairs to the balcony, talk or deal; sit back down or wait for the next game"], ["V", "Your move page or the table"], ["N", "Notebook"], ["P", "Pieces: give, ask for or pay Pieces to another player"], ["R", "Rules card"], ["Tab (hold)", "Leaderboard"], ["Space", "Skip the host or a reveal"], ["Click (web) or Alt+click", "While standing: walk to the spot you click"], ["Alt (hold)", "Free the cursor while walking"], ["Esc", "Close a panel, or pause"]]

func _menu_shell(w: float, h: float) -> VBoxContainer:
	if title_layer: title_layer.queue_free()
	title_layer = ColorRect.new()
	title_layer.color = Color(0.02, 0.015, 0.018, 0.78)
	title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_layer)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.offset_left = -w / 2; v.offset_right = w / 2; v.offset_top = -h / 2; v.offset_bottom = h / 2
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	title_layer.add_child(v)
	menu_up = true
	G.paused = true
	for n in [right, rules_tab, notes_tab, turn_panel, pcs_lbl, timer_lbl]:
		if n: n.visible = false
	title_layer.modulate.a = 0.0
	create_tween().tween_property(title_layer, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	return v

var menu_up := false
func _go(cb: Callable) -> void:
	menu_up = false
	G.paused = false
	cb.call()

## the character editor, from the title, the waiting rooms and Settings
func open_look(back: Callable, in_overlay: bool = false) -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var w := minf(820.0, vs.x - 24.0)
	var h := minf(680.0, vs.y - 24.0)
	var v: VBoxContainer = _open_ov("look", w, h) if in_overlay else _menu_shell(w, h)
	var ed: Control = load("res://scripts/look_editor.gd").new()
	ed.open(self, v, w, h, func():
		_look_saved()
		back.call())

## a new look was saved: rebuild the player's avatar and, when online, send the look with the lobby data
func _look_saved() -> void:
	if world: world.refresh_looks()
	if net_node != null and is_instance_valid(net_node):
		net_node.set_look(Looks.mine() if Looks.has_saved() else {})

func show_title() -> void:
	if not Looks.seat_looks.is_empty():
		if world: world.refresh_looks()
		Looks.seat_looks = {}
	var v := _menu_shell(440, 560)
	var t := _lab(v, G.TITLE, 60, GOLD, false, B.font_serif)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := _lab(v, "Seven days. Eight players. One leaves the house every night.", 15, INK, false)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 10); v.add_child(sp)
	var sv := G.load_save()
	var can_cont: bool = not sv.is_empty() and sv.stage != "ending"
	if can_cont:
		_btn(v, tr("Continue    Day %d of 7, %d Pieces, %s") % [sv.day, sv.players[0].pieces, tr(DIFFS[clampi(int(sv.get("diff", 2)), 0, 2)])], _go.bind(G.cont_game))
	_btn(v, "New Season", _menu_new, "g" if can_cont else "p")
	_btn(v, "Play with others", _menu_room, "g")
	_btn(v, "Play online", _menu_online, "g")
	_btn(v, "Your look", open_look.bind(show_title), "g")
	_btn(v, "Load a saved game", _menu_slots.bind(false), "g")
	_btn(v, "Controls", _menu_controls, "g")
	_btn(v, "Settings", open_settings, "g")
	var li: int = Lang.LANGS.map(func(x): return x[0]).find(Lang.cur)
	var lr := HBoxContainer.new(); v.add_child(lr)
	_btn(lr, tr("Language") + ": " + str(Lang.LANGS[maxi(li, 0)][1]), func(): open_lang(), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(lr, tr("Sound off") if not muted else tr("Sound on"), func(): _set_mute(not muted); show_title(), "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s3 := Seasons.unlocked()
	_lab(v, tr("Season 3 games: unlocked") if s3 else tr("Season 3 games: locked"), 12, MUT, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not s3: _btn(v, "Unlock Season 3", func(): Seasons.set_unlocked(true); show_title(), "g")
	if not OS.has_feature("web"): _btn(v, "Quit", G.quit_clean, "g")
	# first-run language picker is open: keep the menu hidden until a language is chosen
	if ov_kind == "lang" and title_layer: title_layer.visible = false

func _set_mute(m: bool) -> void:
	muted = m
	get_tree().call_group("sfx", "set_muted", muted)

## waiting room: seats with Ready buttons. Network play is not built, so open seats are filled by bots that ready up on their own
var room_ready := {}
func _menu_room() -> void:
	var v := _menu_shell(480, 600)
	_lab(v, "WAITING ROOM", 13, GOLD, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lab(v, "Online connections are not built yet. Open seats are filled by bots, who ready up in a moment.", 12, MUT)
	if not room_ready.has("You"): room_ready = {"You": false}
	for i in G.NAMES.size():
		var nm: String = G.NAMES[i][0]
		var r := HBoxContainer.new(); v.add_child(r)
		var who := tr("You") if i == 0 else nm + "  " + tr("(bot)")
		var l := _lab(r, who, 14, INK, false); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rd: bool = bool(room_ready.get(nm if i > 0 else "You", false))
		if i == 0: _btn(r, "Ready" if not rd else "Ready, tap to undo", func(): room_ready["You"] = not rd; _menu_room(), "sel" if rd else "g")
		else: _lab(r, "Ready" if rd else "Waiting", 13, GOLD2 if rd else MUT, false)
	var all: bool = G.NAMES.size() > 0
	for k in room_ready: all = all and room_ready[k]
	all = all and room_ready.size() == G.NAMES.size()
	_btn(v, "Your look", open_look.bind(_menu_room), "g")
	_btn(v, "Start the season", _go.bind(func(): room_ready = {}; G.new_game()), "p", not all)
	_btn(v, "Back", func(): room_ready = {}; show_title(), "g")
	# bots ready one by one
	var nxt := -1
	for i in range(1, G.NAMES.size()):
		if not room_ready.has(G.NAMES[i][0]): nxt = i; break
	if nxt > 0:
		var tm := get_tree().create_timer(0.35)
		tm.timeout.connect(func():
			if menu_up and title_layer and is_instance_valid(title_layer) and not room_ready.is_empty():
				room_ready[G.NAMES[nxt][0]] = true
				_menu_room())

## online lobby: host a room or join by address, Ready flags sync through net.gd. Lobby only: moves are not synced yet
var net_node: Node = null
func _net() -> Node:
	if net_node == null or not is_instance_valid(net_node):
		net_node = load("res://scripts/net.gd").new()
		get_tree().root.add_child(net_node)
		G.net_hook(net_node)
		net_node.roster_changed.connect(func(): if menu_up and net_node.up: _menu_online())
		net_node.failed.connect(func(m): net_msg = m; if menu_up: _menu_online())
		if asr != null and not asr.voice_chunk.is_connected(net_node.send_voice): asr.voice_chunk.connect(net_node.send_voice)
		net_node.my_look = Looks.mine() if Looks.has_saved() else {}
		net_node.started.connect(func(sd, _seats):
			Looks.set_seats(net_node.roster)
			if world: world.refresh_looks()
			_go(func(): G.new_game(sd)))
		net_node.voice_gain = _voice_gain
	return net_node
var net_msg := ""
var net_addr := "127.0.0.1"
func _menu_online() -> void:
	var n := _net()
	var v := _menu_shell(480, 600)
	_lab(v, "ONLINE ROOM", 13, GOLD, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if net_msg != "": _lab(v, net_msg, 12, MUT)
	if not n.up:
		_lab(v, "Host a room, or type the host address to join. Remote players take seats in matches.", 12, MUT)
		var le := LineEdit.new(); le.text = net_addr; le.placeholder_text = "Host address"
		le.text_changed.connect(func(t): net_addr = t)
		v.add_child(le)
		_btn(v, "Host a room", func(): net_msg = ""; n.host_room(G.NAMES[0][0]); _menu_online())
		_btn(v, "Join", func(): net_msg = ""; n.join_room(net_addr, G.NAMES[0][0]); _menu_online(), "g")
		_btn(v, "Back", show_title, "g")
		return
	var me := "1" if n.is_host else str(n.multiplayer.get_unique_id())
	for k in n.roster:
		var r := HBoxContainer.new(); v.add_child(r)
		var l := _lab(r, str(n.roster[k].name) + (" (" + tr("You") + ")" if k == me else ""), 14, INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rd: bool = n.roster[k].ready
		if k == me: _btn(r, "Ready" if not rd else "Ready, tap to undo", func(): n.set_ready(not rd), "sel" if rd else "g")
		else: _lab(r, "Ready" if rd else "Waiting", 13, GOLD2 if rd else MUT, false)
	_lab(v, "Open seats are filled by bots.", 12, MUT)
	if asr != null and not asr.voice_on:
		_lab(v, "Voice chat is off in Settings.", 12, MUT)
	elif asr != null and asr.voice_tx_ok():
		if not _vo_init:
			_vo_init = true
			voice_open = true
			asr.set_voice_tx(true)
		var vc := CheckBox.new()
		vc.text = "Mic open for the other players"
		vc.button_pressed = voice_open
		vc.toggled.connect(func(b): voice_open = b; asr.set_voice_tx(b))
		v.add_child(vc)
	else:
		_lab(v, "Voice chat needs a microphone and permission to use it.", 12, MUT)
	_btn(v, "Your look", open_look.bind(_menu_online), "g")
	if n.is_host:
		_btn(v, "Start the season", func(): n.start(int(Time.get_unix_time_from_system()) % 1000000007), "p", not n.all_ready())
	_btn(v, "Leave", func(): n.leave(); voice_open = false; _vo_init = false; if asr != null: asr.set_voice_tx(false); show_title(), "g")

## Human voice chat: held key T (push to talk) or the open box. Proximity: in the house a voice fades out between 3 m and 14 m,
## at the match table everyone is heard at full volume.
var voice_open := false
var _vo_init := false
func _voice_gain(seat: int) -> float:
	if G.S.is_empty() or world == null or G.S.get("m") != null: return 1.0
	var pl: Array = G.S.get("players", [])
	if seat < 0 or seat >= pl.size(): return 1.0
	var a = world.AV.get(str(pl[seat].name))
	if a == null or world.player == null: return 1.0
	var d: float = (a.root as Node3D).global_position.distance_to(world.player.global_position)
	return clampf(1.0 - (d - 3.0) / 11.0, 0.0, 1.0)

func _menu_new() -> void:
	var v := _menu_shell(460, 520)
	_lab(v, "NEW SEASON", 13, GOLD, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lab(v, "Difficulty", 14, INK, false)
	var r := HBoxContainer.new(); v.add_child(r)
	for k in 3:
		var bt := _btn(r, DIFFS[k], func(): G.DIFF = k; _menu_new(), "sel" if G.DIFF == k else "g")
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lab(v, DIFF_NOTE[G.DIFF], 12, MUT)
	_lab(v, "Season", 14, INK, false)
	var sr := HBoxContainer.new(); v.add_child(sr)
	for m in 4:
		var lock: bool = m == 3 and not Seasons.unlocked()
		var nm: String = Seasons.mode_name(m) + (" (locked)" if lock else "")
		var sb := _btn(sr, nm, func(): G.SEASON = m; _menu_new(), "sel" if G.SEASON == m else "g", lock)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lab(v, "Mixed draws games from every season. A season run uses only that season's games." if G.SEASON == 0 else "Every game in this run comes from Season %d." % G.SEASON, 12, MUT)
	var cnt := [0, 0, 0, 0]
	for k in G.TG.ENG.keys(): cnt[Seasons.season_of(k)] += 1
	_lab(v, "Games: Season 1 %d, Season 2 %d, Season 3 %d" % [cnt[1], cnt[2], cnt[3]], 12, MUT)
	var cb := CheckBox.new()
	cb.text = "Tutorial day: a coach explains each step on day 1"
	cb.button_pressed = G.TUT
	cb.toggled.connect(func(b2): G.TUT = b2)
	v.add_child(cb)
	_btn(v, "Start the season", _go.bind(func(): G.new_game()))
	_btn(v, "Back", show_title, "g")

func _menu_controls() -> void:
	var v := _menu_shell(480, 560)
	_controls_into(v)
	_btn(v, "Back", show_title, "g")

func _controls_into(v: VBoxContainer) -> void:
	_lab(v, "CONTROLS", 13, GOLD, false)
	var gc := GridContainer.new(); gc.columns = 2
	gc.add_theme_constant_override("h_separation", 26); gc.add_theme_constant_override("v_separation", 6)
	v.add_child(gc)
	for c in CONTROLS:
		var k := _lab(gc, tr(c[0]), 13, GOLD2, false)
		k.custom_minimum_size = Vector2(120, 0)
		_lab(gc, c[1], 13, INK, false)

func _menu_slots(saving: bool) -> void:
	var v: VBoxContainer
	if saving: v = _open_ov("slots", 460, 380)
	else: v = _menu_shell(460, 420)
	_lab(v, "SAVE TO A SLOT" if saving else "LOAD A GAME", 13, GOLD, false)
	for k in range(0 if not saving else 1, 4):
		var inf := G.slot_info(k)
		var nm := tr("Auto-save") if k == 0 else "%s %d" % [tr("Slot"), k]
		var txt := nm + ("    " + tr("empty") if inf.is_empty() else tr("    Day %d, %d Pieces, %s") % [inf.day, inf.players[0].pieces, tr(DIFFS[clampi(int(inf.get("diff", 2)), 0, 2)])])
		if saving:
			_btn(v, txt, func(): G.save_slot(k); G.sfx.emit("page"); _menu_slots(true), "g")
		else:
			_btn(v, txt, _go.bind(func(): G.load_slot(k)), "g", inf.is_empty())
	_lab(v, "The game also saves itself after every step.", 12, MUT)
	_btn(v, "Back", close_ov if saving else show_title, "g")

func open_pause() -> void:
	var v := _open_ov("pause", 380, 380)
	_lab(v, "PAUSED", 13, GOLD, false)
	_btn(v, "Resume", close_ov)
	_btn(v, "Settings", open_settings, "g")
	if G.S.get("stage", "") == "v8" and G.S.get("m") != null: _btn(v, tr("Rulebook"), open_book.bind(true), "g")
	_btn(v, "Save", _menu_slots.bind(true), "g")
	_btn(v, "Controls", func(): var c := _open_ov("controls", 480, 470); _controls_into(c); _btn(c, "Back", open_pause, "g"), "g")
	_btn(v, "Quit to the main menu", func(): G.save(); close_ov(); show_title(), "g")
	if not OS.has_feature("web"): _btn(v, "Quit the game", G.quit_clean, "g")

# ---------------------------------------------------------------- keys
var title_skip: Callable = Callable()

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	if title_skip.is_valid() and ev.pressed and not ev.echo and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		title_skip.call()
		title_skip = Callable()
		get_viewport().set_input_as_handled()
		return
	var typing := get_viewport().gui_get_focus_owner() is TextEdit or get_viewport().gui_get_focus_owner() is LineEdit
	if ev.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		if G.S.is_empty(): return
		if ev.pressed and ov_kind == "":
			_show_lb()
		elif not ev.pressed and ov_kind == "lb":
			close_ov()
		return
	if not ev.pressed or ev.echo:
		return
	if ev.keycode == KEY_ESCAPE:
		if ov_kind != "": close_ov()
		elif rules_open_: _rules_open(false, false)
		elif not menu_up and not G.S.is_empty(): open_pause()
		get_viewport().set_input_as_handled()
		return
	if typing:
		return
	if ev.keycode == KEY_N and not G.S.is_empty():
		open_notes()
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_P and not G.S.is_empty():
		open_pieces()
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_V and not G.S.is_empty():
		_page_toggle()
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_R and rules_tab.visible:
		_rules_open(not rules_open_, true)
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_SPACE:
		G.skip_host()
		if G.busy(): G.skip_reveals()
		if world: world.skip_walk()
		get_viewport().set_input_as_handled()

# ---------------- The Ledger ----------------
func enter_match() -> void:
	G.cd_kind = ""
	G.cd_enter_room()
	refresh()

func _a_prep() -> void:
	var c := _card(actions, tr("Preparation"))
	_lab(c, tr("The host has finished the rules. Use this time in the side rooms: talk, make deals and alliances. Play starts when the clock runs out."), 12, MUT)
	cd_lbl = _lab(c, "%s  %s" % [tr("Preparation left"), G.cd_text()], 20, GOLD2)
	var t := _card(actions, tr("Talk to"))
	for k in G.S.m.mp:
		var q: Dictionary = G.S.players[k]
		if q.human or q.out: continue
		var qn: String = q.name
		_btn(t, qn, func(): open_chat(qn), "g")
	_btn(actions, tr("Skip the wait"), G.prep_end, "g")

func _a_v8() -> void:
	if G.prep_on:
		_a_prep()
		return
	var VM: Dictionary = G.S.m
	var st: Dictionary = VM.st
	var VE = G.TG.E(VM.kind)
	var mi: int = G._mi()
	var bd: Dictionary = VE.board(st, mi, VM.sel)
	var ic := _card(actions, VE.TITLE)
	# calm screen: the first line is the instruction, only a few state lines follow
	var il: int = 0
	for l in bd.info:
		il += 1
		if il > 4 and not st.over: break
		_lab(ic, str(l), 15 if il == 1 else 13, GOLD2 if il == 1 else INK)
	if not st.over and mi >= 0 and VE.turn(st).has(mi):
		var M: Array = VE.moves(st, mi)
		var sel: Array = VM.sel
		var opts: Array = []
		for m in M:
			var pr: Array = m.parts
			if pr.size() > sel.size() and pr.slice(0, sel.size()) == sel and not opts.has(pr[sel.size()]): opts.append(pr[sel.size()])
		var mc := _card(actions, tr("Your move") + ("  |  " + "  ".join(sel) if sel.size() else ""))
		move_clock = _lab(mc, G.fmt_time(), 34, GOLD2, false, B.font_serif)
		_lab(mc, tr("Choose one button below."), 12, MUT)
		var g := GridContainer.new(); g.columns = (6 if page_full else 3) if opts.size() > 6 else (3 if page_full else 2); mc.add_child(g)
		g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6)
		for o in opts.slice(0, 60):
			var oo: String = o
			var b := _btn(g, oo.replace("Counter at ", "").replace("Place at ", "").replace("Remove at ", "Take "), func(): G.v8_pick(oo), "g")
			b.custom_minimum_size = Vector2(110 if page_full else 60, 30)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if opts.size() > 60: _lab(mc, tr("More choices: click the table."), 11, MUT)
		if sel.size(): _btn(mc, tr("Back"), G.v8_back, "g")
		# the buttons come first so the full page never hides them under the long info card
		actions.move_child(mc.get_parent(), ic.get_parent().get_index())
	elif not st.over and mi >= 0:
		var wc := _card(actions, tr("Not your move"))
		_lab(wc, tr("The board is locked for you until it is your turn. You can still stand up and talk."), 11, MUT)
	if not st.over and G.v8_busy and not G.v8_who.is_empty():
		var who2: Array = G.v8_who.filter(func(n): return n != "Mark")
		if not who2.is_empty(): _lab(_card(actions, tr("Now")), tr("%s is thinking...") % ", ".join(who2), 13, GOLD2)
	if world != null and mi >= 0 and not st.over:
		var up: bool = world.stood
		_btn(actions, tr("Table view (B)") if world.board_view else tr("Board view from above (B)"), func(): world.board_toggle(); refresh(), "g")
		_btn(actions, tr("Sit down (F)") if up else tr("Stand up and walk (F)"), func(): world.stand_toggle(); refresh(), "g")
		_btn(actions, "Pieces (P)", func(): open_pieces(), "g")
		var dc := _card(actions, tr("Ask the dealer"))
		_btn(dc, tr("What can I do now"), func(): G.dealer_ask("what can i do now"), "g")
		_btn(dc, tr("How do I play"), func(): G.dealer_ask("how do i play"), "g")
		_btn(dc, tr("How am I doing"), func(): G.dealer_ask("how am i doing"), "g")
		if up: _lab(actions, tr("Walk with W A S D, press E near a player to talk, Esc frees the cursor for these buttons. Your turn timer keeps running."), 11, MUT)
	if not st.over:
		var lc := _card(actions, tr("Move feed"))
		for l in (VM.log as Array).slice(-3): _lab(lc, str(l), 12, INK)
	var sc := _card(actions, tr("Standing") if not st.over else tr("Results"))
	for rr in VE.ranking(st):
		var d := ""
		if st.over and VM.has("res"): d = "  %+d Pieces" % (int(VM.res.delta[rr.i]) * (2 if G.S.day >= 6 else 1))
		_lab(sc, "%s  %s%s" % [rr.name, VE.seat_info(st, rr.i), d], 12, GOLD2 if rr.i == mi else INK)
	if st.over: _rank_board(VE, st, VM, mi)
	else: _rank_clear()
	if st.over:
		if VM.get("cage", 0): _btn(actions, tr("Continue"), G.cage_leave)
		elif VM.get("exile", 0): _btn(actions, tr("Continue"), G.exile_leave)
		else: _btn(actions, tr("Go to the House"), G.house)

func _rank_line(rank: int, n: int, nm: String, _delta: int) -> String:
	# two short sentences so voice.say can chain the shared place clip and the name clip
	var ord := {1: "First", 2: "Second", 3: "Third", 4: "Fourth", 5: "Fifth", 6: "Sixth", 7: "Seventh", 8: "Eighth"}
	var w: String = "Last place." if rank == n and n > 1 else str(ord.get(rank, "Place %d" % rank)) + " place."
	return "%s %s." % [w, nm]

var rank_ov: Control
var rank_key := ""
func _rank_clear() -> void:
	if rank_ov != null and is_instance_valid(rank_ov): rank_ov.queue_free()
	rank_ov = null
	rank_key = ""

## show-style ranking board over the 3D view when a match ends: last place appears first, first place last
func _rank_board(VE, st: Dictionary, VM: Dictionary, mi: int) -> void:
	var key := "%s_%d" % [VM.kind, hash(str(VE.ranking(st)))]
	if key == rank_key and rank_ov != null and is_instance_valid(rank_ov): return
	_rank_clear()
	rank_key = key
	var rows: Array = []
	var k := 0
	for rr in VE.ranking(st):
		k += 1
		var d := 0
		if VM.has("res"): d = int(VM.res.delta[rr.i]) * (2 if G.S.day >= 6 else 1)
		var pl: Dictionary = G.S.players[VM.mp[rr.i]] if VM.has("mp") and rr.i < VM.mp.size() else {}
		rows.append({rank = k, name = rr.name, col = B.hexc(pl.col) if pl.has("col") else GOLD, pieces = int(pl.get("pieces", 0)), delta = d, me = rr.i == mi, info = str(VE.seat_info(st, rr.i))})
	# the dealer reads the table out from last place to first; each row waits for its line
	var n := rows.size()
	for r in rows:
		r["line"] = _rank_line(int(r.rank), n, str(r.name), int(r.delta))
		var vd := 0.0
		for part in str(r.line).split(". "):
			var pt: String = part if part.ends_with(".") else part + "."
			vd += maxf(0.0, float(G.voice_dur.call("Dealer", pt))) if G.voice_dur.is_valid() else 0.0
		r["hold"] = vd + 0.6 if vd > 0.0 else 0.9 + 0.07 * str(r.line).length()
	var bd := SG.ranking_board(rows, tr("Results"), B.font_serif, 0.45, func(r): G.dealer_act.emit("reveal"); G.spoke.emit("Dealer", str(r.line)), 2.2)
	bd.set_anchors_preset(Control.PRESET_CENTER)
	bd.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bd.grow_vertical = Control.GROW_DIRECTION_BOTH
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bd)
	rank_ov = bd
	var total := 2.2 + 8.0
	for r in rows: total += maxf(0.7, float(r.hold))
	get_tree().create_timer(total).timeout.connect(func(): if rank_ov == bd: _fade(bd, false, 0.6))

# ---------------- The Pairs ----------------
func _a_jury() -> void:
	var F: Dictionary = G.S.fin
	var fl: Array = G.finalists()
	var jn: Array = G.jury().map(func(p): return tr("you") if p.human else p.name)
	var c := _card(actions, "The jury" if F.phase == "vote" else "Make your case")
	_lab(c, tr("Finalists: %s. Jury: %s.%s") % [tr(" and ").join(fl.map(func(n): return tr("you") if n == "Mark" else n)), ", ".join(jn) if jn.size() else tr("nobody"), (tr(" Edge: %s.") % F.edge) if F.edge != "" else ""], 12, MUT)
	if F.phase == "speech":
		if fl.has("Mark"):
			if asr != null and not asr.voice_on:
				_lab(c, "Voice chat is off in Settings. Turn it on to speak to the jury.", 12, BAD)
			else:
				if asr != null and asr.available() and not asr.open_mic: asr.set_open_mic(true)
				_lab(c, "The mic is open, just speak to the jury. Talk about matches you won, promises you kept, the cage, your opponent's broken word, or speak to a juror by name. They know the season: claims that are not true cost you.", 12, INK)
			var vo2: bool = asr == null or asr.voice_on
			if vo2 and (asr == null or not asr.available()):
				_lab(c, "No microphone found. Speaking to the jury is by voice only.", 12, BAD)
			var sp = F.speech.get("Mark")
			if sp != null:
				for pt in sp.pts:
					var k: String = pt.k
					var nm: String = (tr("speaking to %s") % k.substr(7)) if k.begins_with("appeal:") else k
					_lab(c, "%s  -  %s" % [nm, tr("the record backs you") if pt.ok else tr("the jury knows that is not true")], 12, GOOD if pt.ok else BAD)
			_btn(actions, "Rest my case", func():
				G.after_final())
		else:
			var me_j: bool = G.jury().any(func(p): return p.human)
			if me_j:
				_lab(c, "You sit on the jury. Cast your vote.", 13, INK)
				for n in fl:
					var nn: String = n
					_btn(c, tr("Vote for %s") % n, func(): G.S["mark_jury"] = nn; G.after_final(), "g")
			else:
				_btn(actions, "Hear the votes", G.after_final)
		for n in fl:
			if n == "Mark": continue
			var sp2 = F.speech.get(n)
			if sp2 != null: _lab(c, tr("%s: \"%s\"") % [n, sp2.text], 12, INK, true, B.font_italic)
	else:
		for j in F.votes:
			_lab(c, (tr("You vote for %s.") % (tr("yourself") if F.votes[j] == "Mark" else F.votes[j])) if j == "Mark" else tr("%s votes for %s.") % [j, tr("you") if F.votes[j] == "Mark" else F.votes[j]], 12, INK)
		if F.has("tally"):
			_lab(c, tr("Votes: %s%s") % [", ".join(fl.map(func(n): return "%s %d" % [n, int(F.tally.get(n, 0))])), tr("  (edge counted)") if F.edge != "" else ""], 13, GOLD2)
		_lab(c, tr("%s wins the season.") % (tr("You win") if F.winner == "Mark" else F.winner), 18, GOLD2, false, B.font_serif)
		_btn(actions, "Continue", G.after_final)

## the season twist and the day-4 reckoning, shown in the house
func _a_twist() -> void:
	var tw = G.S.get("twist")
	if tw == null: return
	var c := _card(actions, "Season twist")
	_lab(c, Mind.twist_intro(G), 12, INK)
	var mine := Mind.twist_mine(G)
	if mine != "": _lab(c, mine, 13, GOLD2)
	if tw.kind == "saboteur" and G.S.day == 4 and not tw.reck:
		_lab(c, "Tonight the house names a suspect. Your pick:", 12, MUT)
		var g := GridContainer.new(); g.columns = 4; c.add_child(g)
		for p in G.alive():
			if p.human: continue
			var nn: String = p.name
			_btn(g, nn, func(): G.S["reck_vote"] = nn; refresh(), "sel" if G.S.get("reck_vote", "") == nn else "g")
	if tw.kind == "saboteur" and tw.reck:
		_lab(c, tr("The house voted.") + " " + (tr("The Saboteur was %s.") % tw.who if tw.exposed else tr("The Saboteur is still hidden.")), 12, MUT)
	var ca: Array = G.S.get("caught", [])
	if ca.size():
		_lab(c, tr("Caught: %s compared notes on day %d and found you told them different stories.") % [tr(" and ").join(ca[-1].by), int(ca[-1].d)], 12, BAD)

# ---------------- spectator ----------------
var spect_msg := ""
var spect_day := -1
func _a_spect() -> void:
	var S: Dictionary = G.S
	if spect_day != int(S.day):
		spect_day = int(S.day); spect_msg = ""
	var st: String = S.stage
	var c := _card(actions, "Watching the season")
	var what := ""
	if st == "spect_house": what = tr("Day %d, free time. Walk up to a group to hear what they are saying, or fly the free camera.") % int(S.day)
	elif G.MATCHES.has(st): what = tr("Day %d: %s, move by move.") % [int(S.day), G.MATCHES[st].name]
	elif st == "v8" and S.m != null: what = tr("Day %d: %s, move by move.") % [int(S.day), G.TG.E(S.m.kind).TITLE]
	elif st == "sundown": what = tr("Sundown: %s against %s in the cage.") % [S.cg.a, S.cg.b] if S.cg != null and S.cg.b != "" else tr("Sundown.")
	_lab(c, what, 13, INK)
	if spect_msg != "": _lab(c, spect_msg, 12, GOLD2)
	var r := HBoxContainer.new(); c.add_child(r)
	_lab(r, "Speed", 12, MUT, false)
	for x in [1, 2, 4]:
		var xx: int = x
		_btn(r, "%dx" % x, func(): G.spect_speed(xx), "sel" if int(S.spect.speed) == x else "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r2 := HBoxContainer.new(); c.add_child(r2)
	_btn(r2, "First person", func(): G.spect_cam("fp"); world.set_freecam(false), "sel" if S.spect.cam == "fp" else "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(r2, "Free camera", func(): G.spect_cam("free"); world.set_freecam(true), "sel" if S.spect.cam == "free" else "g").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if S.spect.cam == "free": _lab(c, "W A S D fly, mouse looks, E up, Q down, Shift faster.", 11, MUT)
	if st == "spect_house":
		_btn(c, "Listen in", func():
			var w: String = world.listen_in()
			spect_msg = (tr("Listening to %s.") % w) if w != "" else tr("You have heard every group today.")
			refresh(), "g")
	var can_go: bool = not G.busy() and (st != "sundown" or S.cg == null or S.cg.done)
	var nxt: String = {"spect_house": tr("Go to the match"), "sundown": tr("Next day")}.get(st, tr("Go to sundown"))
	_btn(actions, nxt, G.spect_next, "p", not can_go)
	_btn(actions, "Skip to the next match", G.spect_skip, "g")
	var c2 := _card(actions, "Standings")
	for p in G.ranked():
		_lab(c2, tr("%s  %d Pieces%s") % [p.name, int(p.pieces), tr("  (leader)") if p.name == Mind.leader(G) else ""], 12, INK)
	_btn(actions, "Stop watching", func(): G.spect_stop(); G.S.end = {"kind": "spectated"}; G.ending(), "ghost")

func on_overheard(names: String) -> void:
	spect_msg = tr("You overhear %s.") % names
	show_banner(tr("You overhear %s") % names)

# ---------------- season highlights ----------------
var hl_items: Array = []
var hl_k := -1
## One recap line per day, as a translated sentence (old saves without lk fall back to the stored English line).
func day_line(r: Dictionary) -> String:
	var a: Array = r.get("la", [])
	match str(r.get("lk", "")):
		"pact": return tr("%s broke a pact with %s.") % a
		"left": return tr("%s left the game: %s.") % [a[0], tr(str(a[1]))]
		"took": return tr("%s took %+d in %s.") % a
	return str(r.get("line", ""))
var hl_t := 0.0
var hl_panel: PanelContainer
var hl_lab: Label
func highlights_start() -> void:
	hl_items = []
	var tw = G.S.get("twist")
	if tw != null:
		hl_items.append({"h": tr("The twist"), "t": (tr("The Saboteur was %s, hunting %s.") % [tw.who, tw.target]) if tw.kind == "saboteur" else (tr("%s had a private goal: %s %s") % [tw.who, tw.goal_txt, tr("Reached.") if tw.done else tr("Missed.")]), "who": tw.who})
	for r in G.S.hist.get("days", []):
		hl_items.append({"h": tr("Day %d  |  %s") % [int(r.d), r.match], "t": day_line(r), "who": r.who})
	for b in G.S.hist.betray.slice(-3):
		hl_items.append({"h": tr("Day %d  |  Betrayal") % int(b.d), "t": (tr("%s turned on %s at the Share or Take.") if b.get("kind", "") == "take" else tr("%s turned on %s.")) % [b.a, b.b], "who": b.a})
	for cg in G.S.get("caught", []).slice(-2):
		hl_items.append({"h": tr("Day %d  |  Caught") % int(cg.d), "t": tr("%s compared notes and found Mark told them different stories.") % tr(" and ").join(cg.by), "who": cg.by[0]})
	var F = G.S.get("fin")
	if F != null and F.winner != "":
		hl_items.append({"h": tr("The jury"), "t": tr("%s wins the season.") % F.winner + " " + ", ".join(F.get("tally", {}).keys().map(func(n): return tr("%s %d votes") % [n, int(F.tally[n])])), "who": F.winner})
	if hl_items.is_empty(): return
	if hl_panel == null:
		hl_panel = PanelContainer.new()
		hl_panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.03, 0.035, 0.9), GOLD, 1, 10, 14))
		hl_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		hl_panel.position = Vector2(-330, 96)
		hl_panel.custom_minimum_size = Vector2(660, 90)
		hl_lab = Label.new()
		hl_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl_lab.add_theme_font_size_override("font_size", 18)
		hl_lab.add_theme_color_override("font_color", INK)
		hl_panel.add_child(hl_lab)
		root.add_child(hl_panel)
	hl_panel.visible = true
	hl_k = -1
	hl_t = 0.0
	_hl_next()

func _hl_next() -> void:
	hl_k += 1
	if hl_k >= hl_items.size():
		hl_panel.visible = false
		hl_k = -1
		return
	var it: Dictionary = hl_items[hl_k]
	hl_lab.text = "%s  %d / %d   %s\n%s" % [tr("HIGHLIGHTS"), hl_k + 1, hl_items.size(), String(it.h).to_upper(), it.t]
	hl_t = 4.2
	if world and world.AV.has(it.who):
		world.cine_push(world.AV[it.who].rig.head.global_position, 3.6, 34.0, 0.35)

func _hl_tick(d: float) -> void:
	if hl_k < 0: return
	hl_t -= d
	if hl_t <= 0.0: _hl_next()


# ---------------- rules intro: the host close up, rule steps and a board diagram beside him ----------------
var intro_ov: Control
var intro_steps: VBoxContainer
var intro_sig := ""
var intro_cnt: Label
var intro_dia: Control
var intro_sel := -1
func _build_intro() -> void:
	intro_ov = Control.new()
	intro_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_ov.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(intro_ov)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.025, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_ov.add_child(dim)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 40; hb.offset_right = -40; hb.offset_top = 30; hb.offset_bottom = -30
	hb.add_theme_constant_override("separation", 28)
	intro_ov.add_child(hb)
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 1), GOLD, 2, 6, 4))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.7
	hb.add_child(left)
	var tr_ := TextureRect.new()
	tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr_.texture = world.host_tex if world else null
	left.add_child(tr_)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	hb.add_child(right)
	_lab(right, "THE HOST EXPLAINS", 11, Color(GOLD, 0.9), false)
	var ttl := _lab(right, "", 24, INK, true, B.font_italic)
	ttl.name = "ttl"
	intro_dia = Control.new()
	intro_dia.custom_minimum_size = Vector2(0, 210)
	intro_dia.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_dia.draw.connect(_draw_intro_dia)
	right.add_child(intro_dia)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	intro_steps = VBoxContainer.new()
	intro_steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_steps.add_theme_constant_override("separation", 5)
	sc.add_child(intro_steps)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	right.add_child(bar)
	intro_cnt = _lab(bar, "", 12, MUT, false)
	intro_cnt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(bar, "Back", func(): G.intro_move(-1), "g")
	_btn(bar, "Replay line", func(): G.intro_move(0), "g")
	_btn(bar, "Next", func(): G.intro_move(1), "g")
	_btn(bar, "Skip to the table", func(): G.intro_end(), "p")
	intro_ov.visible = false

## short title card before the host speaks: black, the game name, a gold rule; fades in and out, a click skips it
func _title_card(ttl: String) -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.modulate.a = 0.0
	root.add_child(c)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.015, 0.02, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	c.add_child(vb)
	var a := _lab(vb, tr("The next game"), 12, Color(GOLD, 0.85), false)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t := _lab(vb, ttl, 38, INK, false, B.font_italic)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.color = Color(GOLD, 0.7)
	rule.custom_minimum_size = Vector2(160, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(rule)
	var tw := create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(2.6)
	tw.tween_property(c, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	var done := func():
		title_skip = Callable()
		if is_instance_valid(c): c.queue_free()
	tw.tween_callback(done)
	title_skip = func(): tw.kill(); done.call()
	c.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: tw.kill(); done.call())

func _on_intro(i: int, n: int) -> void:
	if intro_ov == null: _build_intro()
	if i == 0 and not G.AUTO and not G.FAST and G.S.m != null:
		_title_card(G.TG.E(G.S.m.kind).TITLE)
	if i < 0:
		_fade(intro_ov, false, 0.5)
		return
	var sig := str(G.TG.E(G.S.m.kind).TITLE) + "|" + str(G.intro_lines)
	if intro_steps.get_child_count() != n or intro_sig != sig:
		intro_sig = sig
		for c in intro_steps.get_children():
			intro_steps.remove_child(c)
			c.queue_free()
		for k in n:
			var l := _lab(intro_steps, "%d.  %s" % [k + 1, str(G.intro_lines[k])], 16, MUT)
			l.name = "s%d" % k
		(intro_ov.find_child("ttl", true, false) as Label).text = G.TG.E(G.S.m.kind).TITLE
	for k in n:
		var l := intro_steps.get_node("s%d" % k) as Label
		l.add_theme_color_override("font_color", INK if k == i else (Color(MUT, 0.55) if k > i else MUT))
		l.add_theme_font_size_override("font_size", 16 if k == i else 13)
	var cur := intro_steps.get_node("s%d" % i) as Control
	await get_tree().process_frame
	(intro_steps.get_parent() as ScrollContainer).scroll_vertical = int(cur.position.y) - 20
	intro_cnt.text = "Line %d of %d   (Space: next)" % [i + 1, n]
	intro_dia.queue_redraw()
	_fade(intro_ov, true, 0.5)

## the opening board of this very match, drawn flat: the host points at it while he explains
func _draw_intro_dia() -> void:
	_draw_dia(intro_dia)

func _draw_dia(intro_dia: Control) -> void:
	if G.S.is_empty() or G.S.m == null: return
	var VE = G.TG.E(G.S.m.kind)
	var bd: Dictionary = VE.board(G.S.m.st, maxi(0, G._mi()), [])
	var cells: Array = bd.cells
	var sz := intro_dia.size
	intro_dia.draw_rect(Rect2(Vector2.ZERO, sz), Color("#1a1214"))
	intro_dia.draw_rect(Rect2(Vector2.ZERO, sz), GOLD, false, 1.0)
	if cells.is_empty():
		intro_dia.draw_string(B.font_ui, Vector2(14, sz.y * 0.5), "Cards and counters appear on the table", HORIZONTAL_ALIGNMENT_LEFT, sz.x - 28, 14, MUT)
		return
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for c in cells:
		x0 = minf(x0, float(c.x) - float(c.w) * 0.5); x1 = maxf(x1, float(c.x) + float(c.w) * 0.5)
		z0 = minf(z0, float(c.z) - float(c.d) * 0.5); z1 = maxf(z1, float(c.z) + float(c.d) * 0.5)
	var k := minf((sz.x - 24.0) / maxf(0.01, x1 - x0), (sz.y - 24.0) / maxf(0.01, z1 - z0))
	var off := Vector2((sz.x - (x1 - x0) * k) * 0.5, (sz.y - (z1 - z0) * k) * 0.5)
	for c in cells:
		var r := Rect2(off + Vector2((float(c.x) - float(c.w) * 0.5 - x0) * k, (float(c.z) - float(c.d) * 0.5 - z0) * k), Vector2(float(c.w), float(c.d)) * k)
		intro_dia.draw_rect(r, Color(str(c.get("col", "#888888"))))
		intro_dia.draw_rect(r, Color(0, 0, 0, 0.5), false, 1.0)
		var t := str(c.get("txt", ""))
		if t != "" and r.size.x > 12:
			intro_dia.draw_string(B.font_ui, r.position + Vector2(2, r.size.y * 0.5 + 5), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4, clampi(int(r.size.y * 0.5), 9, 18), Color("#1a1214"))
